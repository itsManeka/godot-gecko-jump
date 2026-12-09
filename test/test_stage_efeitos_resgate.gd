extends GutTest

# f748 T8 (C1668-C1670): `poeira` no colapso da plataforma e clipe `hurt` do gecko no resgate da Segunda chance, na Stage
# real (sem ScrollLevel: so as plataformas do teste). A queda entra pelo handler da linha (padrao test_stage_segunda_chance).

const STAGE_SCENE := "res://scenes/Stage.tscn"
const PLATFORM_SCENE := "res://scenes/Platform.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const X_QUEDA := 40.0
const Y_QUEDA := 720.0

var _stage: Node = null
var _p: Node = null
var _plataformas_original: Array = []
var _iniciado_original := false
var _tutorial_espelho_original := false
var _sem_derrota_original := false
var _cor_original: Enums.COLOR
var _cor_livre_original := false
var _keeper_original: ScoreKeeper


func before_each() -> void:
	_plataformas_original = Global.platforms
	_iniciado_original = Global.iniciado
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	_sem_derrota_original = Global.sem_derrota
	_cor_original = Global.cor_gecko
	_cor_livre_original = Global.cor_livre
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	Global.cor_livre = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	PowerUps.restaurar_padrao()
	_stage = load(STAGE_SCENE).instantiate()
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	await wait_frames(2)
	_stage.apply_layout(VISIVEL, SAFE)
	Global.platforms = []
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	get_tree().paused = false
	Global.platforms = _plataformas_original
	Global.iniciado = _iniciado_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.sem_derrota = _sem_derrota_original
	Global.cor_gecko = _cor_original
	Global.cor_livre = _cor_livre_original
	Global.pontuacao = _keeper_original
	PowerUps.restaurar_padrao()
	_stage = null
	_p = null


func _efeitos() -> Node:
	return _stage.get("efeitos") as Node


func _plataforma(cor: Enums.COLOR, x: float, y: float) -> Platform:
	var plat: Platform = load(PLATFORM_SCENE).instantiate()
	plat.set_color(cor)
	add_child_autofree(plat)
	plat.global_position = Vector2(x, y)
	return plat


# Plataforma de candidatura do resgate: com a linha de cima oculta por piscar (a candidata precisa da propria cor la)
func _candidata(cor: Enums.COLOR, x: float, y: float) -> Platform:
	var plat := _plataforma(cor, x, y)
	var teto := _plataforma(cor, x, y - InitialRows.ESPACAMENTO)
	teto.set("_pisca_oculta", true)
	return plat


# Faz a plataforma colapsar de verdade: inicia o desmoronamento e avanca o relogio dele alem do atraso
func _colapsar(plat: Platform) -> void:
	plat.iniciar_desmoronamento(0.05)
	plat._avancar_desmoronamento(0.1)


func _resgatar() -> void:
	_stage.call("_on_Play_button_down")
	_stage.call("_coletar_power_up", &"segunda_chance")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)


func test_colapso_dispara_1_poeira_no_ponto_da_plataforma_e_so_nela() -> void:
	var colapsa := _plataforma(Enums.COLOR.AZUL, 150.0, 300.0)
	var firme := _plataforma(Enums.COLOR.VERDE, 250.0, 400.0)
	assert_true(is_instance_valid(firme), "fixture: a plataforma que nao colapsa existe")
	assert_eq(_efeitos().get_child_count(), 0, "fixture: nenhum efeito antes do colapso")
	_colapsar(colapsa)
	assert_true(colapsa.desmoronada, "fixture: a plataforma colapsou")
	assert_eq(_efeitos().get_child_count(), 1, "o colapso dispara 1 poeira (a que nao colapsa nao dispara)")
	var poeira: Node2D = _efeitos().get_child(0) as Node2D
	assert_eq(poeira.global_position, Vector2(150.0, 300.0), "poeira no ponto da plataforma que colapsou")
	# colapso repetido na mesma plataforma nao dispara de novo
	colapsa._avancar_desmoronamento(0.1)
	assert_eq(_efeitos().get_child_count(), 1, "plataforma ja colapsada nao dispara de novo")


# f769 T3 C1929: a derrota por queda (sem carga) encerra o gecko; plataforma que colapsa depois dela nao poe poeira no mundo.
func test_c1929_colapso_depois_da_derrota_nao_dispara_poeira_e_na_partida_viva_dispara_1() -> void:
	var viva := _plataforma(Enums.COLOR.AZUL, 150.0, 300.0)
	var tardia := _plataforma(Enums.COLOR.VERDE, 250.0, 400.0)
	_stage.call("_on_Play_button_down")
	assert_false(_p.is_end(), "fixture: partida viva")
	_colapsar(viva)
	assert_true(viva.desmoronada, "fixture: a 1a plataforma colapsou")
	assert_eq(_efeitos().get_child_count(), 1, "partida viva: o colapso dispara 1 poeira")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_true(_p.is_end(), "fixture: a queda encerrou a partida")
	for filho in _efeitos().get_children():
		filho.free()
	_colapsar(tardia)
	assert_true(tardia.desmoronada, "fixture: a plataforma colapsou depois da derrota")
	assert_eq(_efeitos().get_child_count(), 0, "depois da derrota: 0 poeira no container do mundo")


func test_colapso_com_sem_derrota_nao_dispara_poeira() -> void:
	Global.sem_derrota = true
	var colapsa := _plataforma(Enums.COLOR.AZUL, 150.0, 300.0)
	_colapsar(colapsa)
	assert_true(colapsa.desmoronada, "fixture: a plataforma colapsou")
	assert_eq(_efeitos().get_child_count(), 0, "sem_derrota: 0 poeira")


func test_resgate_da_segunda_chance_toca_hurt_sem_mexer_em_posicao_e_velocity() -> void:
	var plat := _candidata(Global.cor_gecko, 180.0, 120.0)
	_resgatar()
	assert_eq(_p.actual_platform, plat, "fixture: o gecko foi resgatado para a plataforma")
	assert_eq(_p.sprite.animation, &"hurt", "o resgate toca o clipe hurt apos reaparecer_sobre")
	assert_true(_p._land_ativa, "o hurt segura o idle ate o fim")
	assert_eq(_p.global_position.x, plat.global_position.x, "x da plataforma alvo intacto")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(plat), 0.01, "y no topo da plataforma intacto")
	assert_eq(_p.velocity, Vector2.ZERO, "velocity do reaparecimento intacta")
	assert_false(_p.is_end(), "o gecko segue vivo")
	# fim do clipe: volta ao idle e libera a flag
	_p._on_sprite_animation_finished()
	assert_eq(_p.sprite.animation, &"idle", "ao fim do hurt o gecko volta ao idle")
	assert_false(_p._land_ativa, "flag liberada ao fim do hurt")


func test_sem_resgate_hurt_nao_toca() -> void:
	# queda sem carga: derrota padrao, nunca hurt
	_candidata(Global.cor_gecko, 180.0, 120.0)
	_stage.call("_on_Play_button_down")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_true(_p.is_end(), "fixture: sem carga a partida encerrou")
	assert_ne(_p.sprite.animation, &"hurt", "sem resgate (sem carga) o hurt nao toca")


func test_carga_sem_candidata_visivel_nao_toca_hurt() -> void:
	# Q3: carga guardada sem candidata = derrota padrao, sem hurt
	_stage.call("_on_Play_button_down")
	_stage.call("_coletar_power_up", &"segunda_chance")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_true(_p.is_end(), "fixture: sem candidata a partida encerrou")
	assert_ne(_p.sprite.animation, &"hurt", "sem resgate (sem candidata) o hurt nao toca")


func test_hurt_interrompido_por_walk_jump_fall_lose_nao_prende_a_flag() -> void:
	for interrupcao in [&"walk", &"jump", &"fall"]:
		_p.tocar_hurt()
		assert_true(_p._land_ativa, "%s: hurt ativo" % interrupcao)
		_p._tocar(interrupcao)
		assert_false(_p._land_ativa, "%s: a interrupcao limpa a flag" % interrupcao)
	_p.tocar_hurt()
	_p.lose_game()
	assert_false(_p._land_ativa, "lose limpa a flag")
	assert_eq(_p.sprite.animation, &"lose", "lose interrompe o hurt")
	_p.tocar_hurt()
	assert_eq(_p.sprite.animation, &"lose", "gecko encerrado nao toca hurt")
