extends Node

# f563 T3: musica em loop por estagio. Autoload sem logica de cena: cria 1 AudioStreamPlayer no bus Music com um
# AudioStreamInteractive de 4 clipes (e0..e3) e troca o clipe por `switch_to_clip_by_name`. A Stage so chama a API
# (`definir_estagio`), nunca conhece o backend. `process_mode = ALWAYS`: toca com a arvore pausada.
# Clipes de duracao diferente: toda transicao e imediata, comeca do inicio do clipe novo e faz crossfade
# (nunca NEXT_BEAT/NEXT_BAR, que esperariam um compasso que as faixas nao compartilham).

const BUS: StringName = &"Music"
const NOMES_CLIPES: Array[StringName] = [&"e0", &"e1", &"e2", &"e3"]
const CAMINHOS_CLIPES: Array[String] = [
	"res://sounds/music_e0_floresta.ogg",
	"res://sounds/music_e1_ceu_nuvens.ogg",
	"res://sounds/music_e2_por_do_sol.ogg",
	"res://sounds/music_e3_noite_aurora.ogg",
]
# O Interactive converte o fade (em beats) em segundos pelo bpm do clipe; sem bpm o fade sairia 0 (corte seco).
# Bpm nominal so para essa conversao: 120 bpm = 0,5 s por beat.
const BPM_NOMINAL: float = 120.0
# Espera do encerramento para o mixer soltar o playback (ms)
const ESPERA_MIXER_MS: int = 100

# Streams dos 4 clipes injetados (teste); vazio = carrega os .ogg de `sounds/`
var streams_injetados: Array[AudioStream] = []
# false = nao toca no `_ready` (teste do pedido feito com o player parado)
var iniciar_ao_carregar: bool = true
# Export web: o WebAudio so libera no 1o gesto, entao nao toca no `_ready` e espera o gesto (injetavel para teste)
var modo_web: bool = OS.has_feature("web")

var _player: AudioStreamPlayer = null
var _interativo: AudioStreamInteractive = null
var _clip_atual: int = 0
var _trocas: int = 0
var _pausado: bool = false
var _sem_foco: bool = false
var _tween: Tween = null
var _ja_tocou: bool = false
var _inicios: int = 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_interativo = _montar_interativo(_streams_dos_clipes())
	_player = AudioStreamPlayer.new()
	_player.stream = _interativo
	_player.bus = BUS
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	set_process_input(modo_web)
	if iniciar_ao_carregar and not modo_web:
		tocar()


# Solta o stream ao sair da arvore (o autoload vai embora no encerramento): sem isso o engine acusa recursos em uso
func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _player != null:
		_player.stop()
		_player.stream = null
		if not _ja_tocou:
			_interativo = null
			return
		# O playback so e liberado no proximo passo do mixer (fade de saida): sem essa espera, no encerramento os
		# .ogg ainda estao em uso e o engine imprime `ERROR: N resources still in use at exit`
		OS.delay_msec(ESPERA_MIXER_MS)
	_interativo = null


# Estagio da dificuldade -> clipe (clamp em MusicRules). Repetir o clipe atual nao reinicia; com o player parado o
# pedido fica pendente como clipe inicial e o 1o `tocar()` comeca nele (o playback so existe com o player tocando).
func definir_estagio(estagio: int) -> void:
	var clip: int = MusicRules.clip_para_estagio(estagio)
	if clip == _clip_atual:
		return
	_clip_atual = clip
	_trocas += 1
	var playback := _playback()
	if playback != null:
		playback.switch_to_clip_by_name(NOMES_CLIPES[clip])
	else:
		_interativo.initial_clip = clip


# Pausa do jogo: atenua so o volume_db do player (-12 dB) com fade; nunca toca o bus Music nem o OptionsStore
# (o slider das Opcoes continua mandando no bus). O player segue tocando.
func definir_pausado(pausado: bool) -> void:
	_pausado = pausado
	_aplicar_volume_alvo()


# Foco do app (aba oculta, janela sem foco, app em segundo plano): silencia; ao voltar restaura o nivel anterior
# (0 dB, ou -12 dB se o jogo segue pausado). Escuta tambem o foco da janela (o runtime web so notifica por ele).
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			_sem_foco = true
			_aplicar_volume_alvo()
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			_sem_foco = false
			_aplicar_volume_alvo()


# Fade do volume_db do player ate o alvo. Tween da arvore (nao do no) com TWEEN_PAUSE_PROCESS: avanca com a arvore pausada.
func _aplicar_volume_alvo() -> void:
	if _player == null or not is_inside_tree():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = get_tree().create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_player, "volume_db", MusicRules.db_alvo(_pausado, _sem_foco), MusicRules.DURACAO_FADE_PAUSA)


# Escuta o 1o gesto (so no web, ver `_ready`). O evento nunca e consumido: segue para a Stage/UI.
func _input(event: InputEvent) -> void:
	if _e_gesto(event):
		notificar_gesto_usuario()


func _e_gesto(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventKey:
		return (event as InputEventKey).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


# 1o gesto do usuario (Web): desliga o listener e comeca a tocar se ainda nao toca; nunca reinicia o que ja toca
func notificar_gesto_usuario() -> void:
	set_process_input(false)
	tocar()


# Comeca a musica; idempotente (com o player tocando nao reinicia)
func tocar() -> void:
	if _player == null or _player.playing:
		return
	_ja_tocou = true
	_inicios += 1
	_player.play()


func estagio_atual() -> int:
	return _clip_atual


func esta_atenuado() -> bool:
	return _pausado


# Quantas trocas de clipe foram aceitas (repetir o clipe atual nao conta)
func trocas() -> int:
	return _trocas


# Quantas vezes o player comecou a tocar (gesto repetido nao conta)
func inicios() -> int:
	return _inicios


func player_musica() -> AudioStreamPlayer:
	return _player


func stream_interativo() -> AudioStreamInteractive:
	return _interativo


func _playback() -> AudioStreamPlaybackInteractive:
	if _player == null or not _player.playing:
		return null
	return _player.get_stream_playback() as AudioStreamPlaybackInteractive


func _streams_dos_clipes() -> Array[AudioStream]:
	if streams_injetados.size() == NOMES_CLIPES.size():
		return streams_injetados
	var streams: Array[AudioStream] = []
	for caminho in CAMINHOS_CLIPES:
		streams.append(load(caminho) as AudioStream)
	return streams


func _montar_interativo(streams: Array[AudioStream]) -> AudioStreamInteractive:
	var interativo := AudioStreamInteractive.new()
	interativo.clip_count = NOMES_CLIPES.size()
	for i in NOMES_CLIPES.size():
		var stream: AudioStream = streams[i]
		if stream != null and "bpm" in stream and float(stream.get("bpm")) <= 0.0:
			stream.set("bpm", BPM_NOMINAL)
		interativo.set_clip_name(i, NOMES_CLIPES[i])
		interativo.set_clip_stream(i, stream)
	var fade_beats: float = MusicRules.DURACAO_CROSSFADE * BPM_NOMINAL / 60.0
	for de in NOMES_CLIPES.size():
		for para in NOMES_CLIPES.size():
			if de == para:
				continue
			interativo.add_transition(
				de,
				para,
				AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE,
				AudioStreamInteractive.TRANSITION_TO_TIME_START,
				AudioStreamInteractive.FADE_CROSS,
				fade_beats
			)
	interativo.initial_clip = _clip_atual
	return interativo
