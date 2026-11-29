extends GutTest

# f562 T3: cue land_point (pouso que pontua). Predicado puro (SfxRegras.pontua_som) + ligacao na Stage.
const STAGE := "res://scenes/Stage.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const WAV := "res://sounds/land_point.wav"

var _stage: Node
var _p: Node
var _espiao: Espiao
var _keeper_original: ScoreKeeper
var _sem_derrota_original: bool
var _tempo: Array = [0]


# Substituto do LandPointAudio: conta o play() e guarda o volume_db do instante de cada chamada
class Espiao:
	extends Node
	var volume_db: float = 0.0
	var chamadas: int = 0
	var volumes: Array = []

	func play(_from_position: float = 0.0) -> void:
		chamadas += 1
		volumes.append(volume_db)


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_sem_derrota_original = Global.sem_derrota
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = _sem_derrota_original
	Global.pontuacao = _keeper_original


func _spawn_stage(regra: GameModeRule = null) -> void:
	_stage = load(STAGE).instantiate()
	if regra != null:
		_stage.regra = regra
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
	_stage.landpointaudio = _espiao
	# Relogio que avanca 1 s por consulta: nenhum pouso do teste cai no cooldown de 40 ms do anterior
	_tempo = [0]
	_stage.relogio_ms = func() -> int:
		_tempo[0] += 1000
		return _tempo[0]


# Relogio manual: o teste decide o instante de cada pouso
func _relogio_manual(agora: Array) -> void:
	_stage.relogio_ms = func() -> int: return agora[0]


# C968
func test_c968_pontua_som_verdadeiro_em_0_para_1_e_1_para_2() -> void:
	assert_true(SfxRegras.pontua_som(0, GameState.STATE_PLAYING), "C968: 0 -> 1 pontua com som")
	assert_true(SfxRegras.pontua_som(1, GameState.STATE_PLAYING), "C968: 1 -> 2 pontua com som")


# C969
func test_c969_pontua_som_falso_no_pouso_inicial() -> void:
	assert_false(SfxRegras.pontua_som(-1, GameState.STATE_PLAYING), "C969: -1 -> 0 (pouso inicial) nao toca")


# C970
func test_c970_pontua_som_falso_com_estado_lost() -> void:
	assert_false(SfxRegras.pontua_som(1, GameState.STATE_LOST), "C970: com STATE_LOST nao toca")


func test_add_point_toca_o_cue_uma_vez_em_0_para_1() -> void:
	_spawn_stage()
	_stage.add_point()
	assert_eq(_espiao.chamadas, 0, "pouso inicial (-1 -> 0) nao toca")
	_stage.add_point()
	assert_eq(_espiao.chamadas, 1, "0 -> 1 toca 1 vez")
	_stage.add_point()
	assert_eq(_espiao.chamadas, 2, "1 -> 2 toca de novo")


func test_add_point_depois_da_derrota_nao_toca() -> void:
	_spawn_stage()
	_stage.points = 2
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "partida perdida")
	_stage.add_point()
	assert_eq(_espiao.chamadas, 0, "ponto tardio com STATE_LOST nao toca")


# C971: reposicionamento do Zen (pontos >= 0: o predicado puro daria true se o caminho chamasse o cue)
func test_c971_reposicionamento_do_zen_nao_toca_o_cue() -> void:
	_spawn_stage(ZenRule.new())
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	plataforma.global_position = Vector2(190.0, 400.0)
	_stage._ultima_plataforma = plataforma
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_p.actual_platform, plataforma, "C971: o gecko foi reposicionado na ultima plataforma")
	assert_eq(_espiao.chamadas, 0, "C971: reposicionamento do Zen nao toca land_point")


# C971: reaparecimento da Segunda chance
func test_c971_reaparecimento_da_segunda_chance_nao_toca_o_cue() -> void:
	_spawn_stage()
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	plataforma.global_position = Vector2(190.0, 400.0)
	# A candidata exige plataforma da mesma cor na linha de cima (saida do reaparecimento)
	var acima: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	acima.global_position = Vector2(190.0, plataforma.global_position.y - InitialRows.ESPACAMENTO)
	Global.platforms = [plataforma, acima]
	_stage.power_up_estado.coletar(PowerUps.resolver(&"segunda_chance"))
	assert_eq(_stage.power_up_estado.carga(), 1, "fixture: carga da Segunda chance guardada")
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_stage.power_up_estado.carga(), 0, "C971: o reaparecimento consumiu a carga")
	assert_false(_p.is_end(), "C971: reaparecimento substitui a derrota")
	assert_eq(_espiao.chamadas, 0, "C971: reaparecimento da Segunda chance nao toca land_point")


# C972
func test_c972_pouso_com_coleta_atenua_6_db_e_sem_coleta_volta_a_0_db() -> void:
	_spawn_stage()
	_stage.points = 1
	_p.power_up_coletado.emit(&"camaleao")
	_p.add_point.emit()
	assert_eq(_espiao.chamadas, 1, "C972: pouso com coleta toca 1 vez (atenuado, nao suprimido)")
	assert_eq(_espiao.volumes[0], -6.0, "C972: volume_db = -6 no pouso com power_up_coletado")
	_p.add_point.emit()
	assert_eq(_espiao.chamadas, 2, "C972: pouso seguinte sem coleta toca")
	assert_eq(_espiao.volumes[1], 0.0, "C972: volume_db = 0 no pouso sem coleta")


func test_cooldown_livre_regra_pura_40_ms_exatos_libera() -> void:
	assert_false(SfxRegras.cooldown_livre(1039, 1000, 40), "39 ms depois ainda e cooldown")
	assert_true(SfxRegras.cooldown_livre(1040, 1000, 40), "40 ms exatos liberam")
	assert_true(SfxRegras.cooldown_livre(0, -1000000, 40), "sentinela inicial libera com o relogio em 0")


func test_cooldown_dois_pousos_que_pontuam_com_39_ms_tocam_uma_vez() -> void:
	_spawn_stage()
	var agora: Array = [1000]
	_relogio_manual(agora)
	_stage.points = 0
	_stage.add_point()
	assert_eq(_espiao.chamadas, 1, "fixture: 1o pouso que pontua toca")
	agora[0] = 1039
	_stage.add_point()
	assert_eq(_espiao.chamadas, 1, "cooldown: 2o pouso 39 ms depois nao toca")


func test_cooldown_dois_pousos_com_40_ms_exatos_tocam_duas_vezes() -> void:
	_spawn_stage()
	var agora: Array = [1000]
	_relogio_manual(agora)
	_stage.points = 0
	_stage.add_point()
	agora[0] = 1040
	_stage.add_point()
	assert_eq(_espiao.chamadas, 2, "cooldown: 40 ms exatos tocam de novo")


func test_cooldown_primeiro_pouso_que_pontua_toca_com_relogio_em_zero() -> void:
	_spawn_stage()
	var agora: Array = [0]
	_relogio_manual(agora)
	_stage.points = 0
	_stage.add_point()
	assert_eq(_espiao.chamadas, 1, "sentinela: 1o play da partida passa com o relogio em 0")


func test_cooldown_pouso_suprimido_nao_mexe_no_espiao_e_consome_a_coleta() -> void:
	_spawn_stage()
	var agora: Array = [1000]
	_relogio_manual(agora)
	_stage.points = 0
	_stage.add_point()
	assert_eq(_espiao.volumes[0], 0.0, "fixture: 1o pouso sem coleta a 0 dB")
	agora[0] = 1010
	_p.power_up_coletado.emit(&"camaleao")
	_p.add_point.emit()
	assert_eq(_espiao.chamadas, 1, "pouso suprimido com coleta nao toca")
	assert_eq(_espiao.volume_db, 0.0, "pouso suprimido nao altera o volume_db")
	assert_false(_stage._coleta_no_pouso, "a flag de coleta e consumida no add_point mesmo suprimido")
	agora[0] = 1100
	_stage.add_point()
	assert_eq(_espiao.chamadas, 2, "pouso seguinte fora do cooldown toca")
	assert_eq(_espiao.volumes[1], 0.0, "pouso seguinte sem coleta volta a 0 dB (a coleta suprimida nao vaza)")


# C973
func test_c973_land_point_audio_no_bus_sfx_com_stream_e_duracao() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var audio: AudioStreamPlayer = stage.get_node("LandPointAudio")
	assert_eq(audio.bus, &"SFX", "C973: LandPointAudio deve tocar no bus SFX")
	assert_not_null(audio.stream, "C973: LandPointAudio sem stream")
	var wav: AudioStreamWAV = load(WAV) as AudioStreamWAV
	assert_not_null(wav, "land_point.wav importado como AudioStreamWAV")
	assert_between(wav.get_length(), 0.09, 0.13, "C973: duracao do land_point fora de 0,09-0,13 s")
