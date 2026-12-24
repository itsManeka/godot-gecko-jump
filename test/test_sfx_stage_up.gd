extends GutTest

# f562 T4: cue stage_up (aviso de subida de estagio) ligado em Stage._on_estagio_mudou / _encerrar_partida.
const STAGE := "res://scenes/Stage.tscn"
const WAV := "res://sounds/stage_up.wav"
const SFX_JSON := "res://sounds/stage_up.sfx.json"

var _stage: Node
var _p: Node
var _espiao: Espiao
var _keeper_original: ScoreKeeper


# Substituto do StageUpAudio: conta play()/stop() e mantem `playing` como o AudioStreamPlayer real
class Espiao:
	extends Node
	var playing: bool = false
	var plays: int = 0
	var stops: int = 0

	func play(_from_position: float = 0.0) -> void:
		plays += 1
		playing = true

	func stop() -> void:
		stops += 1
		playing = false


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.pontuacao = _keeper_original


func _spawn_stage() -> void:
	_stage = load(STAGE).instantiate()
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false
	Global.platforms = []
	_espiao = Espiao.new()
	add_child_autofree(_espiao)
	_stage.stageupaudio = _espiao


# O cue so toca na troca de bioma: indice do 1o estagio do bioma 1 na curva da Stage
func _primeiro_do_bioma_1() -> int:
	var curva: DifficultyCurve = _stage.curva_dificuldade
	var indice: int = 0
	while curva.bioma_do_estagio(indice) != 1:
		indice += 1
	return indice


# C976
func test_c976_estagio_mudou_em_partida_aciona_o_cue_uma_vez() -> void:
	_spawn_stage()
	_stage.ultimo_estado = {"state": GameState.STATE_PLAYING}
	_stage._on_estagio_mudou(_primeiro_do_bioma_1())
	assert_eq(_espiao.plays, 1, "C976: estagio_mudou em playing aciona o stage_up 1 vez")


# C977
func test_c977_estagio_mudou_com_state_lost_nao_aciona_o_cue() -> void:
	_spawn_stage()
	_stage.ultimo_estado = {"state": GameState.STATE_LOST}
	_stage._on_estagio_mudou(_primeiro_do_bioma_1())
	assert_eq(_espiao.plays, 0, "C977: com STATE_LOST o stage_up nao toca")


# C978
func test_c978_encerrar_partida_com_o_cue_tocando_chama_stop() -> void:
	_spawn_stage()
	_espiao.play()
	assert_true(_espiao.playing, "fixture: o cue esta tocando")
	_stage._encerrar_partida(_p)
	assert_eq(_espiao.stops, 1, "C978: _encerrar_partida interrompe o stage_up")
	assert_false(_espiao.playing, "C978: o cue deixou de tocar")


# C979
func test_c979_stage_up_no_bus_sfx_com_duracao_e_sfx_json_par() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var audio: AudioStreamPlayer = stage.get_node("StageUpAudio")
	assert_eq(audio.bus, &"SFX", "C979: StageUpAudio deve tocar no bus SFX")
	assert_not_null(audio.stream, "C979: StageUpAudio sem stream")
	var wav: AudioStreamWAV = load(WAV) as AudioStreamWAV
	assert_not_null(wav, "stage_up.wav importado como AudioStreamWAV")
	assert_between(wav.get_length(), 0.45, 0.55, "C979: duracao do stage_up fora de 0,45-0,55 s")
	assert_true(FileAccess.file_exists(SFX_JSON), "C979: stage_up.sfx.json par do wav")
