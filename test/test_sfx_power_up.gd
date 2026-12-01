extends GutTest

# f562 T6: cues powerup_collect (coleta), powerup_expire (expiracao do temporizado) e second_chance_save (resgate).
const STAGE := "res://scenes/Stage.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const WAV_COLLECT := "res://sounds/powerup_collect.wav"
const WAV_EXPIRE := "res://sounds/powerup_expire.wav"
const WAV_SAVE := "res://sounds/second_chance_save.wav"

var _stage: Node
var _p: Node
var _keeper_original: ScoreKeeper
var _sem_derrota_original: bool
var _power_up_inicial_original: String


# Substituto de um AudioStreamPlayer: conta os play() e guarda a carga do estado no instante de cada um
class Espiao:
	extends Node
	var plays: int = 0
	var estado: PowerUpState = null
	var cargas: Array = []

	func play(_from_position: float = 0.0) -> void:
		plays += 1
		cargas.append(-1 if estado == null else estado.carga())


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_sem_derrota_original = Global.sem_derrota
	_power_up_inicial_original = Global.power_up_inicial
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = _sem_derrota_original
	Global.power_up_inicial = _power_up_inicial_original
	Global.pontuacao = _keeper_original


func _spawn_stage(regra: GameModeRule = null, habilitados: bool = true) -> void:
	_stage = load(STAGE).instantiate()
	if regra != null:
		_stage.regra = regra
	_stage.power_ups_habilitados = habilitados
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false
	Global.platforms = []


func _espiao_para(propriedade: String) -> Espiao:
	var espiao := Espiao.new()
	espiao.estado = _stage.power_up_estado
	add_child_autofree(espiao)
	_stage.set(propriedade, espiao)
	return espiao


# Plataforma sob o gecko + candidata na linha de cima (saida do reaparecimento), como em test_sfx_land_point
func _montar_candidata() -> void:
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	plataforma.global_position = Vector2(190.0, 400.0)
	var acima: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	acima.global_position = Vector2(190.0, plataforma.global_position.y - InitialRows.ESPACAMENTO)
	Global.platforms = [plataforma, acima]


func _contar_expirou(estado: PowerUpState) -> Array:
	var contagem: Array = [0]
	estado.expirou.connect(func(_pu: PowerUp) -> void: contagem[0] += 1)
	return contagem


# C985
func test_c985_coleta_com_modo_habilitado_e_tipo_valido_toca_collect_uma_vez() -> void:
	_spawn_stage()
	var collect := _espiao_para("powerupcollectaudio")
	_stage._coletar_power_up(&"camaleao")
	assert_eq(collect.plays, 1, "C985: coleta valida aciona powerup_collect 1 vez")
	assert_ne(_stage.power_up_estado.ativo(), null, "fixture: o power-up foi coletado")


# C986
func test_c986_modo_sem_power_up_e_tipo_desconhecido_nao_tocam_collect() -> void:  # 2 fixtures na mesma Stage
	_spawn_stage(null, false)
	var collect := _espiao_para("powerupcollectaudio")
	_stage._coletar_power_up(&"camaleao")
	assert_eq(collect.plays, 0, "C986: power_ups_habilitados == false: zero disparo")
	assert_eq(_stage.power_up_estado.ativo(), null, "fixture: coleta ignorada no modo sem power-up")
	_stage.power_ups_habilitados = true
	assert_null(PowerUps.resolver(&"inexistente"), "fixture: tipo desconhecido nao resolve")
	_stage._coletar_power_up(&"inexistente")
	assert_eq(collect.plays, 0, "C986: tipo desconhecido com o modo habilitado: zero disparo")
	assert_eq(_stage.power_up_estado.ativo(), null, "fixture: tipo desconhecido nao ativa nada")


# C987
func test_c987_power_up_inicial_de_debug_nao_toca_collect() -> void:
	_spawn_stage()
	var collect := _espiao_para("powerupcollectaudio")
	Global.power_up_inicial = "camaleao"
	_stage._ativar_power_up_inicial()
	assert_ne(_stage.power_up_estado.ativo(), null, "fixture: o power-up inicial foi ativado")
	assert_eq(collect.plays, 0, "C987: ?powerup= nao dispara powerup_collect")


# C988
func test_c988_tick_emite_expirou_uma_vez_na_borda_do_zero() -> void:
	for nome in [&"camaleao", &"desacelera"]:
		var estado := PowerUpState.new()
		var contagem := _contar_expirou(estado)
		var power_up: PowerUp = PowerUps.resolver(nome)
		estado.coletar(power_up)
		estado.tick(power_up.duracao - 1.0)
		assert_eq(contagem[0], 0, "C988: %s no tick anterior ao zero nao emite" % nome)
		estado.tick(1.5)
		assert_eq(contagem[0], 1, "C988: %s emite 1 vez na borda do zero" % nome)
		estado.tick(1.0)
		assert_eq(contagem[0], 1, "C988: %s nao emite de novo depois de expirar" % nome)


# C989
func test_c989_troca_de_temporizado_e_segunda_chance_nao_emitem_expirou() -> void:
	var estado := PowerUpState.new()
	var contagem := _contar_expirou(estado)
	estado.coletar(PowerUps.resolver(&"camaleao"))
	estado.coletar(PowerUps.resolver(&"desacelera"))
	assert_eq(contagem[0], 0, "C989: a troca de temporizado (ao_encerrar do anterior) nao emite")
	estado.coletar(PowerUps.resolver(&"segunda_chance"))
	assert_eq(estado.carga(), 1, "fixture: carga da Segunda chance guardada")
	assert_true(estado.consumir_carga(), "fixture: carga consumida")
	assert_eq(contagem[0], 0, "C989: a Segunda chance (carga) nao emite")


# C990
func test_c990_stage_toca_expire_so_em_playing() -> void:
	_spawn_stage()
	var expire := _espiao_para("powerupexpireaudio")
	var camaleao: PowerUp = PowerUps.resolver(&"camaleao")
	assert_eq(_stage.ultimo_estado.get("state", ""), GameState.STATE_MENU, "fixture: a Stage nasce no menu")
	_stage.power_up_estado.expirou.emit(camaleao)
	assert_eq(expire.plays, 0, "C990: no menu nao toca")
	_stage._publicar_estado(GameState.STATE_LOST, false)
	_stage.power_up_estado.expirou.emit(camaleao)
	assert_eq(expire.plays, 0, "C990: em STATE_LOST nao toca")
	_stage._publicar_estado(GameState.STATE_PLAYING, true)
	_stage.power_up_estado.expirou.emit(camaleao)
	assert_eq(expire.plays, 1, "C990: em STATE_PLAYING toca 1 vez")


# C990: caminho real (tick do estado da Stage zera o temporizado)
func test_c990_expiracao_real_por_tick_em_playing_toca_uma_vez() -> void:
	_spawn_stage()
	var expire := _espiao_para("powerupexpireaudio")
	_stage._publicar_estado(GameState.STATE_PLAYING, true)
	var power_up: PowerUp = PowerUps.resolver(&"desacelera")
	_stage.power_up_estado.coletar(power_up)
	_stage.power_up_estado.tick(power_up.duracao + 0.5)
	assert_eq(expire.plays, 1, "C990: o tick que zera o temporizado em playing toca powerup_expire 1 vez")


# C991
func test_c991_reaparecimento_com_carga_e_candidata_toca_save_depois_de_consumir() -> void:
	_spawn_stage()
	var save := _espiao_para("secondchancesaveaudio")
	_montar_candidata()
	_stage.power_up_estado.coletar(PowerUps.resolver(&"segunda_chance"))
	assert_eq(_stage.power_up_estado.carga(), 1, "fixture: carga guardada")
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(save.plays, 1, "C991: reaparecimento com carga e candidata toca second_chance_save 1 vez")
	assert_eq(save.cargas[0], 0, "C991: o cue toca depois de consumir_carga (carga 0 no instante do play)")
	assert_false(_p.is_end(), "C991: o reaparecimento substitui a derrota")


# C991
func test_c991_sem_carga_nao_toca_save() -> void:
	_spawn_stage()
	var save := _espiao_para("secondchancesaveaudio")
	_montar_candidata()
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(save.plays, 0, "C991: sem carga nao toca second_chance_save")


# C991: sem candidata a carga fica guardada, nada toca de save e o lose segue sendo o cue da derrota
func test_c991_sem_candidata_nao_toca_save_e_lose_segue_tocando() -> void:
	_spawn_stage()
	var save := _espiao_para("secondchancesaveaudio")
	var lose := _espiao_para("loseaudio")
	_stage.power_up_estado.coletar(PowerUps.resolver(&"segunda_chance"))
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(save.plays, 0, "C991: sem candidata nao toca second_chance_save")
	assert_eq(_stage.power_up_estado.carga(), 1, "C991: a carga segue guardada sem candidata")
	assert_eq(lose.plays, 1, "C991: sem candidata a derrota padrao toca lose")


# C991
func test_c991_reposicionamento_do_zen_nao_toca_save() -> void:
	_spawn_stage(ZenRule.new())
	var save := _espiao_para("secondchancesaveaudio")
	var plataforma: Platform = add_child_autofree(load(PLATAFORMA).instantiate())
	plataforma.global_position = Vector2(190.0, 400.0)
	_stage._ultima_plataforma = plataforma
	_stage.power_up_estado.coletar(PowerUps.resolver(&"segunda_chance"))
	_stage.points = 3
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_p.actual_platform, plataforma, "fixture: o gecko foi reposicionado pelo Zen")
	assert_eq(save.plays, 0, "C991: o Zen nao toca second_chance_save")


# C992
func test_c992_cues_no_bus_sfx_com_duracao_na_faixa() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var cues := {
		"PowerUpCollectAudio": [WAV_COLLECT, 0.20, 0.26],
		"PowerUpExpireAudio": [WAV_EXPIRE, 0.15, 0.20],
		"SecondChanceSaveAudio": [WAV_SAVE, 0.28, 0.38],
	}
	for no in cues:
		var audio: AudioStreamPlayer = stage.get_node(no)
		assert_eq(audio.bus, &"SFX", "C992: %s no bus SFX" % no)
		assert_not_null(audio.stream, "C992: %s sem stream" % no)
		var wav: AudioStreamWAV = load(cues[no][0]) as AudioStreamWAV
		assert_not_null(wav, "%s importado como AudioStreamWAV" % cues[no][0])
		assert_between(wav.get_length(), cues[no][1], cues[no][2], "C992: duracao de %s fora da faixa" % no)
