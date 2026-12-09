extends GutTest

# f769 T1 (C1917-C1922): os efeitos do mundo (`efeitos` da Stage) acompanham a rolagem do `running_platforms` (scroll da curva e
# `avancar_camera`); o `respingo` (`efeitos_fixos`) fica parado. Stage real em SubViewport 360x640 com o ScrollLevel de verdade
# e o Player sem fisica. O efeito de teste nao avanca o clipe (`set_process(false)`): nao se libera no meio da medida.
# Plataforma de referencia = no filho de `running_platforms` no mesmo ponto onde o efeito nasce.

const STAGE := "res://scenes/Stage.tscn"
const ALTURA := 640
const PONTO := Vector2(100.0, 300.0)
const TICKS := 12

var _sv: SubViewport
var _stage: Node
var _scroll: ScrollLevel
var _p: Node
var _ref: Node2D
var _cor_original: Enums.COLOR
var _keeper_original: ScoreKeeper


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.tutorial_forcado_visto = false
	Global.platforms = []
	Global.iniciado = false
	_cor_original = Global.cor_gecko
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = _cor_original
	Global.pontuacao = _keeper_original


func _spawn() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, ALTURA)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_stage.regra = GameModes.de_id(GameModes.ID_CLASSICO).regra
	_sv.add_child(_stage)
	_scroll = _stage.get_node("ScrollLevel") as ScrollLevel
	_p = _stage.get_node("Node2D/Player")
	await wait_process_frames(1)
	_p.set_physics_process(false)
	# Referencia: um no que rola com as plataformas, no mesmo ponto onde o efeito vai nascer
	_ref = Node2D.new()
	_scroll.running_platforms.add_child(_ref)
	_ref.global_position = PONTO


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _poeira_parada(container: Node) -> EfeitoOneShot:
	var efeito := EfeitoOneShot.disparar(container, "poeira", PONTO)
	assert_not_null(efeito, "fixture: a poeira nasceu")
	efeito.set_process(false)
	return efeito


# C1917 [mutacao]
func test_C1917_poeira_do_mundo_acompanha_o_scroll_da_curva() -> void:
	await _spawn()
	var poeira := _poeira_parada(_stage.efeitos)
	var y_antes: float = _scroll.running_platforms.position.y
	_stage._on_Play_button_down()
	await _ticks(TICKS)
	var rolou: float = _scroll.running_platforms.position.y - y_antes
	assert_gt(rolou, 0.0, "fixture: a curva rolou as plataformas")
	assert_eq(poeira.global_position.y - _ref.global_position.y, 0.0, "C1917: a poeira do mundo acompanha a plataforma de referencia (0 px de diferenca)")
	assert_almost_eq(poeira.global_position.y, PONTO.y + rolou, 0.01, "C1917: o y da poeira cresceu o delta acumulado da plataforma")


# C1918 [mutacao]
func test_C1918_poeira_do_mundo_acompanha_o_avancar_camera() -> void:
	await _spawn()
	var poeira := _poeira_parada(_stage.efeitos)
	_stage._on_Play_button_down()
	_scroll.fator_forcado = 0.0
	_p.global_position.y = _stage._limite_camera - 120.0
	var y_antes: float = _scroll.running_platforms.position.y
	await _ticks(TICKS)
	var rolou: float = _scroll.running_platforms.position.y - y_antes
	assert_gt(rolou, 0.0, "fixture: so a camera rolou as plataformas (curva zerada)")
	assert_eq(poeira.global_position.y - _ref.global_position.y, 0.0, "C1918: a poeira acompanha a plataforma de referencia pela parcela da camera (0 px)")
	assert_almost_eq(poeira.global_position.y, PONTO.y + rolou, 0.01, "C1918: o y da poeira cresceu o delta acumulado da camera")


# C1919 [mutacao]
func test_C1919_respingo_fica_parado_enquanto_a_plataforma_rola() -> void:
	await _spawn()
	_stage._disparar_respingo_da_queda(_p)
	var respingo := _stage.efeitos_fixos.get_child(0) as EfeitoOneShot
	assert_not_null(respingo, "fixture: o respingo nasceu no EfeitosFixos")
	respingo.set_process(false)
	var y_respingo: float = respingo.global_position.y
	var y_ref: float = _ref.global_position.y
	_stage._on_Play_button_down()
	await _ticks(TICKS)
	assert_gt(_ref.global_position.y, y_ref, "fixture: a plataforma de referencia se deslocou")
	assert_eq(respingo.global_position.y, y_respingo, "C1919: o respingo ficou no mesmo y (o container fixo nao rola)")


# C1920 [mutacao]
func test_C1920_teto_de_12_vale_no_container_do_mundo() -> void:
	await _spawn()
	var nascidos := 0
	for i in 13:
		var efeito := EfeitoOneShot.disparar(_stage.efeitos, "poeira", PONTO)
		if efeito != null:
			efeito.set_process(false)
			nascidos += 1
	assert_eq(nascidos, EfeitoOneShot.LIMITE_VIVOS, "C1920: so 12 dos 13 disparos nascem (o 13o e recusado)")
	assert_eq(EfeitoOneShot.vivos(_stage.efeitos), 12, "C1920: o container do mundo tem 12 vivos")


# C1921
func test_C1921_brilho_visivel_com_o_scroll_level_suspenso_pela_aula() -> void:
	await _spawn()
	_scroll.suspender()
	var brilho := EfeitoOneShot.disparar(_stage.efeitos, "brilho", PONTO)
	assert_not_null(brilho, "fixture: o brilho nasceu")
	brilho.set_process(false)
	assert_false(_scroll.visible, "fixture: o ScrollLevel esta escondido")
	assert_true(brilho.is_visible_in_tree(), "C1921: o brilho segue visivel (o container e irmao do ScrollLevel)")
	assert_eq(brilho.global_position, PONTO, "C1921: o brilho nasceu na posicao pedida")
	await _ticks(TICKS)
	assert_eq(brilho.global_position, PONTO, "C1921: suspenso, o brilho permanece na posicao")


# C1922
func test_C1922_efeito_do_mundo_nao_anda_com_a_rolagem_parada() -> void:
	await _spawn()
	var poeira := _poeira_parada(_stage.efeitos)
	var y_ref: float = _ref.global_position.y
	await _ticks(TICKS)
	assert_eq(_ref.global_position.y, y_ref, "fixture: a plataforma de referencia nao rolou (partida nao iniciada)")
	assert_eq(poeira.global_position.y, PONTO.y, "C1922: sem rolagem o y do efeito nao muda")
