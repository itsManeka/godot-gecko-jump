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

var _player: AudioStreamPlayer = null
var _interativo: AudioStreamInteractive = null
var _clip_atual: int = 0
var _trocas: int = 0
var _pausado: bool = false
var _ja_tocou: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_interativo = _montar_interativo(_streams_dos_clipes())
	_player = AudioStreamPlayer.new()
	_player.stream = _interativo
	_player.bus = BUS
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	if iniciar_ao_carregar:
		tocar()


# Solta o stream ao sair da arvore (o autoload vai embora no encerramento): sem isso o engine acusa recursos em uso
func _exit_tree() -> void:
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


# Pausa do jogo: so guarda o estado (a atenuacao do volume e da T5)
func definir_pausado(pausado: bool) -> void:
	_pausado = pausado


# 1o gesto do usuario (Web): comeca a tocar se ainda nao toca; nunca reinicia o que ja toca
func notificar_gesto_usuario() -> void:
	tocar()


# Comeca a musica; idempotente (com o player tocando nao reinicia)
func tocar() -> void:
	if _player == null or _player.playing:
		return
	_ja_tocou = true
	_player.play()


func estagio_atual() -> int:
	return _clip_atual


func esta_atenuado() -> bool:
	return _pausado


# Quantas trocas de clipe foram aceitas (repetir o clipe atual nao conta)
func trocas() -> int:
	return _trocas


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
