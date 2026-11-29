extends Node

# f562 T7: cues de UI (ui_click e ui_back) num helper unico, autoload sem logica de cena. As telas o chamam no ponto de
# acao (a funcao que decide), nunca por node-path. `process_mode = ALWAYS`: toca com a arvore pausada (pausa, Opcoes).
# `ui_click` tem cooldown de 70 ms (arrasto/ajuste de slider dispara varios por segundo); `ui_back` nao tem.

const COOLDOWN_CLICK_MS: int = 70
const SEM_CLICK_MS: int = -1000000
const BUS: StringName = &"SFX"
const WAV_CLICK: AudioStream = preload("res://sounds/ui_click.wav")
const WAV_BACK: AudioStream = preload("res://sounds/ui_back.wav")

# Relogio em ms injetavel (teste): Callable() -> int; invalido = Time.get_ticks_msec()
var relogio_ms: Callable = Callable()

# Sem tipo: o teste troca por um espiao com `play()`
var _click = null
var _back = null
var _ultimo_click_ms: int = SEM_CLICK_MS


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_click = _novo_player(WAV_CLICK, 2)
	_back = _novo_player(WAV_BACK, 1)


# Cue de acionamento (botao, seta, ajuste discreto de slider); 2 acionamentos em < 70 ms tocam 1 vez
func click() -> void:
	var agora: int = _agora_ms()
	var decorrido: int = agora - _ultimo_click_ms
	if decorrido < COOLDOWN_CLICK_MS:
		return
	_ultimo_click_ms = agora
	_click.play()


# Cue de voltar/fechar (Opcoes, Modos, revisao do tutorial)
func back() -> void:
	_back.play()


# Zera o cooldown do click (teste e troca de cena)
func resetar() -> void:
	_ultimo_click_ms = SEM_CLICK_MS


func _agora_ms() -> int:
	if relogio_ms.is_valid():
		return int(relogio_ms.call())
	return Time.get_ticks_msec()


func _novo_player(stream: AudioStream, polifonia: int) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUS
	player.max_polyphony = polifonia
	add_child(player)
	return player
