extends GutTest

# f562 T5: cues platform_crack (na Platform) e platform_break (no player da Stage, acionado pelo sinal `colapsou`).
const STAGE := "res://scenes/Stage.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const WAV_CRACK := "res://sounds/platform_crack.wav"
const WAV_BREAK := "res://sounds/platform_break.wav"

var _stage: Node
var _p: Node
var _keeper_original: ScoreKeeper


# Substituto de um AudioStreamPlayer: conta os play()
class Espiao:
	extends Node
	var plays: int = 0

	func play(_from_position: float = 0.0) -> void:
		plays += 1


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	Global.pontuacao = _keeper_original


func _spawn_stage() -> Espiao:
	_stage = load(STAGE).instantiate()
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false
	Global.platforms = []
	var espiao := Espiao.new()
	add_child_autofree(espiao)
	_stage.platformbreakaudio = espiao
	return espiao


# Platform filha do Stage (como o gerador a monta), com o cue de rachadura trocado por um espiao
func _plataforma_no_stage() -> Array:
	var plataforma: Platform = load(PLATAFORMA).instantiate()
	plataforma.position = Vector2(100.0, 50.0)
	_stage.add_child(plataforma)
	var crack := Espiao.new()
	add_child_autofree(crack)
	plataforma.crackaudio = crack
	return [plataforma, crack]


func _colapsar(plataforma: Platform) -> void:
	plataforma.iniciar_desmoronamento(0.05)
	plataforma._physics_process(0.06)


# C980
func test_c980_iniciar_desmoronamento_duas_vezes_dispara_um_crack() -> void:
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	var crack := Espiao.new()
	add_child_autofree(crack)
	plataforma.crackaudio = crack
	plataforma.iniciar_desmoronamento(1.0)
	plataforma.iniciar_desmoronamento(1.0)
	assert_eq(crack.plays, 1, "C980: 2 chamadas de iniciar_desmoronamento = 1 crack")


# C981
func test_c981_sem_derrota_na_propria_platform_nao_dispara_crack_nem_break() -> void:
	var break_espiao := _spawn_stage()
	var par := _plataforma_no_stage()
	var plataforma: Platform = par[0]
	var crack: Espiao = par[1]
	Global.sem_derrota = true
	_colapsar(plataforma)
	assert_true(plataforma.desmoronada, "fixture: a plataforma colapsou")
	assert_eq(crack.plays, 0, "C981: com sem_derrota o crack nao toca")
	assert_eq(break_espiao.plays, 0, "C981: com sem_derrota o break nao toca")


# C982
func test_c982_colapso_dispara_um_break_no_player_do_stage_que_sobrevive_a_plataforma() -> void:
	var break_espiao := _spawn_stage()
	var par := _plataforma_no_stage()
	var plataforma: Platform = par[0]
	_colapsar(plataforma)
	assert_eq(break_espiao.plays, 1, "C982: o colapso dispara 1 platform_break")
	assert_false(plataforma.is_queued_for_deletion(), "durante o break a plataforma segue viva")
	plataforma._avancar_clipe(1.0)  # bem alem da soma das duracoes do break
	await get_tree().process_frame
	assert_false(is_instance_valid(plataforma) and plataforma.is_inside_tree(), "a plataforma foi liberada")
	assert_true(is_instance_valid(break_espiao), "o player do break segue valido apos o queue_free")
	assert_eq(break_espiao.plays, 1, "C982: segue 1 disparo depois da liberacao")


# C983
func test_c983_platform_sem_ouvinte_colapsa_sem_erro() -> void:
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	assert_eq(plataforma.colapsou.get_connections().size(), 0, "fixture: sem ouvinte")
	_colapsar(plataforma)
	assert_true(plataforma.desmoronada, "C983: colapsou sem ouvinte e sem erro")


func test_crack_audio_tem_polifonia_2() -> void:
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	var crack_audio: AudioStreamPlayer = plataforma.get_node("CrackAudio")
	assert_eq(crack_audio.max_polyphony, 2, "CrackAudio deve ter max_polyphony = 2 (T5)")


# C984
func test_c984_cues_no_bus_sfx_com_duracao_na_faixa() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var break_audio: AudioStreamPlayer = stage.get_node("PlatformBreakAudio")
	assert_eq(break_audio.bus, &"SFX", "C984: PlatformBreakAudio no bus SFX")
	assert_not_null(break_audio.stream, "C984: PlatformBreakAudio sem stream")
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	var crack_audio: AudioStreamPlayer = plataforma.get_node("CrackAudio")
	assert_eq(crack_audio.bus, &"SFX", "C984: CrackAudio no bus SFX")
	assert_not_null(crack_audio.stream, "C984: CrackAudio sem stream")
	var crack: AudioStreamWAV = load(WAV_CRACK) as AudioStreamWAV
	var quebra: AudioStreamWAV = load(WAV_BREAK) as AudioStreamWAV
	assert_not_null(crack, "platform_crack.wav importado como AudioStreamWAV")
	assert_not_null(quebra, "platform_break.wav importado como AudioStreamWAV")
	assert_between(crack.get_length(), 0.12, 0.18, "C984: duracao do platform_crack fora de 0,12-0,18 s")
	assert_between(quebra.get_length(), 0.15, 0.22, "C984: duracao do platform_break fora de 0,15-0,22 s")
