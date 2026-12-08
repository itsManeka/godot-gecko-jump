extends GutTest

# f753 T5: eventos de Stage e de Player pelo barramento TutorialEventos (ADR 0019).
#   Stage:  aula_comeca e pontuou_3.
#   Player: cruzou_a_borda e saiu_da_que_racha.
# Cada evento sai 1x na condicao e 0x fora dela. Nada aqui depende de tempo_de_pulo/janela de cor (f769): o pouso e o da
# fisica e a cor so e lida como valida.
const STAGE := "res://scenes/Stage.tscn"
const PLAYER := "res://scenes/Player.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const TICK := 1.0 / 60.0
const Y_BAIXO := 200.0

var _sv: SubViewport
var _stage: Node
var _p: Node
var _eventos: TutorialEventos
var _vistos: Array[StringName]


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.tutorial_forcado_visto = false
	Global.platforms = []
	Global.iniciado = false
	_vistos = []


func after_each() -> void:
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Input.action_release("jump")
	get_tree().paused = false
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false


func _contar(nome: StringName) -> int:
	return _vistos.count(nome)


func _ouvir(barramento: TutorialEventos) -> void:
	barramento.evento.connect(func(nome: StringName) -> void: _vistos.append(nome))


# --- Stage ---------------------------------------------------------------------------------------------------------


# Stage real em SubViewport 360x640, sem o gerador rolando. Global.platforms zerada: so as plataformas do teste contam.
func _spawn_stage() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, 640)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_sv.add_child(_stage)
	_stage.get_node("ScrollLevel").set_physics_process(false)
	_p = _stage.get_node("Node2D/Player")
	await wait_process_frames(1)
	Global.platforms = []
	_ouvir(_stage.tutorial_eventos)


func test_topo_global_e_o_topo_da_colisao() -> void:
	var pl: Platform = load(PLATAFORMA).instantiate()
	add_child_autofree(pl)
	pl.global_position = Vector2(180.0, 300.0)
	var forma: RectangleShape2D = pl.shape.shape as RectangleShape2D
	assert_almost_eq(pl.topo_global(), 300.0 + pl.shape.position.y - forma.size.y / 2.0, 0.001, "topo = y + offset do shape - meia altura")


func test_aula_comeca_emite_1x_ao_iniciar_a_partida_em_modo_aula() -> void:
	await _spawn_stage()
	_stage.aula_ativa = true
	_stage._on_Play_button_down()
	assert_eq(_contar(&"aula_comeca"), 1, "partida em modo aula: 1 aula_comeca")
	_stage._on_Play_button_down()
	assert_eq(_contar(&"aula_comeca"), 1, "Play de novo com a partida ja iniciada nao repete")


func test_aula_comeca_nao_emite_sem_aula() -> void:
	await _spawn_stage()
	assert_false(_stage.aula_ativa, "padrao: sem aula")
	_stage._on_Play_button_down()
	assert_true(_stage.started, "controle: a partida iniciou")
	assert_eq(_contar(&"aula_comeca"), 0, "sem aula: 0 aula_comeca")


func test_pontuou_3_emite_no_3o_pouso_seguido_com_scroll_ativo() -> void:
	await _spawn_stage()
	assert_gt(_p.scroll_efetivo(), 0.0, "controle: o scroll anda")
	_p.add_point.emit()
	_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 0, "2 pousos seguidos: 0 pontuou_3")
	_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 1, "3o pouso seguido: 1 pontuou_3")
	_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 1, "o 4o pouso nao repete")


func test_pontuou_3_nao_emite_com_o_mundo_parado() -> void:
	await _spawn_stage()
	_p.fator_scroll_forcado = 0.0
	assert_eq(_p.scroll_efetivo(), 0.0, "controle: mundo parado (fator forcado 0.0)")
	for i in 5:
		_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 0, "pousos com o mundo parado nao contam: 0 pontuou_3")


# A queda e no Zen (reposiciona, sem derrota nem recorde): o handler real roda sem encerrar a partida do teste.
func test_pontuou_3_zera_a_contagem_quando_o_gecko_cai_antes_do_3o() -> void:
	await _spawn_stage()
	_stage.regra = ZenRule.new()
	_p.jumping = false
	_p.add_point.emit()
	_p.add_point.emit()
	_stage._on_CheckPlayer_body_exited(_p)
	_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 0, "2 pousos + queda + 1 pouso = 0 pontuou_3 (a sequencia recomecou)")
	_p.add_point.emit()
	_p.add_point.emit()
	assert_eq(_contar(&"pontuou_3"), 1, "3 pousos seguidos depois da queda: 1 pontuou_3")


# --- Player --------------------------------------------------------------------------------------------------------


# Player quieto: a fisica e dirigida a mao (_physics_process(delta)); sem input, o x so muda pelo que o teste faz.
func _spawn_jogador_quieto() -> void:
	Global.iniciado = true
	_eventos = TutorialEventos.new()
	_ouvir(_eventos)
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.set_physics_process(false)
	_p.set_process(false)
	_p.position = Vector2(180.0, 100.0)
	_p.tutorial_eventos = _eventos


func _tick_em_x(x: float) -> void:
	_p.position.x = x
	_p._physics_process(TICK)


func test_cruzou_a_borda_emite_1x_ao_atravessar_para_o_lado_oposto() -> void:
	_spawn_jogador_quieto()
	_tick_em_x(PlayArea.LARGURA + 1.0)
	assert_eq(_contar(&"cruzou_a_borda"), 1, "passou da lateral direita e reapareceu na esquerda: 1 cruzou_a_borda")
	assert_almost_eq(_p.position.x, 1.0, 0.001, "controle: o wrap levou o gecko ao lado oposto")
	_tick_em_x(-1.0)
	assert_eq(_contar(&"cruzou_a_borda"), 2, "e no sentido contrario: 2 cruzou_a_borda")


func test_cruzou_a_borda_nao_emite_ao_so_chegar_perto() -> void:
	_spawn_jogador_quieto()
	_tick_em_x(PlayArea.LARGURA)
	_tick_em_x(5.0)
	_tick_em_x(0.0)
	assert_eq(_contar(&"cruzou_a_borda"), 0, "chegar perto (ate a linha, sem atravessar): 0 cruzou_a_borda")


func test_sem_barramento_nao_emite_nem_quebra_cruzou() -> void:
	Global.iniciado = true
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.set_physics_process(false)
	_p.set_process(false)
	_p.position = Vector2(PlayArea.LARGURA + 1.0, 100.0)
	_p._physics_process(TICK)
	assert_null(_p.tutorial_eventos, "padrao: sem barramento")
	assert_almost_eq(_p.position.x, 1.0, 0.001, "o wrap segue funcionando sem barramento")


func _plataforma_baixa() -> Platform:
	var pl: Platform = load(PLATAFORMA).instantiate()
	add_child_autofree(pl)
	pl.position = Vector2(180.0, Y_BAIXO)
	pl.set_color(Enums.COR_INICIAL)
	return pl


# Player na fisica real acima de uma plataforma da cor dele; `racha` faz o pouso cair numa plataforma ja rachando.
func _spawn_sobre_plataforma(racha: bool) -> Platform:
	Global.iniciado = true
	_eventos = TutorialEventos.new()
	_ouvir(_eventos)
	var base := _plataforma_baixa()
	if racha:
		base.iniciar_desmoronamento(10.0)
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.position = Vector2(180.0, Y_BAIXO - 60.0)
	_p.rng = RandomNumberGenerator.new()
	_p.rng.seed = 3
	_p.tutorial_eventos = _eventos
	return base


func test_saiu_da_que_racha_emite_1x_ao_sair_da_plataforma_rachada_pisada() -> void:
	_spawn_sobre_plataforma(true)
	await wait_physics_frames(90)
	assert_true(_p.is_on_floor(), "controle: o gecko pousou na rachada")
	assert_eq(_contar(&"saiu_da_que_racha"), 0, "ainda em cima da rachada: 0 saiu_da_que_racha")
	Input.action_press("jump")
	await wait_physics_frames(6)
	assert_eq(_contar(&"saiu_da_que_racha"), 1, "pulou da rachada: 1 saiu_da_que_racha")
	await wait_physics_frames(6)
	assert_eq(_contar(&"saiu_da_que_racha"), 1, "no ar, sem nova plataforma: nao repete")


func test_saiu_da_que_racha_nao_emite_ao_sair_de_plataforma_normal() -> void:
	_spawn_sobre_plataforma(false)
	await wait_physics_frames(90)
	assert_true(_p.is_on_floor(), "controle: o gecko pousou na plataforma normal")
	Input.action_press("jump")
	await wait_physics_frames(12)
	assert_lt(_p.velocity.y, 0.0, "controle: o gecko decolou")
	assert_eq(_contar(&"saiu_da_que_racha"), 0, "sair de plataforma normal: 0 saiu_da_que_racha")


func test_saiu_da_que_racha_nao_emite_sem_nunca_ter_pisado_na_rachada() -> void:
	_spawn_jogador_quieto()
	var rachada := _plataforma_baixa()
	rachada.iniciar_desmoronamento(10.0)
	assert_true(rachada.esta_desmoronando(), "controle: a plataforma esta rachando")
	_p.actual_platform = rachada
	_p.velocity.y = -300.0
	_p._physics_process(TICK)
	assert_null(_p.actual_platform, "controle: o gecko saiu da plataforma (subindo)")
	assert_eq(_contar(&"saiu_da_que_racha"), 0, "nunca pousou na rachada: 0 saiu_da_que_racha")
