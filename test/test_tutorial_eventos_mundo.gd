extends GutTest

# f753 T5: eventos de plataforma e de Stage pelo barramento TutorialEventos (ADR 0019).
#   Stage:  aula_comeca, pontuou_3 e os *_a_vista (power_up, racha, muda_cor, pisca): varredura de Global.platforms.
#   Player: perto_da_borda, cruzou_a_borda e saiu_da_que_racha.
# Cada evento sai 1x na condicao e 0x fora dela. Nada aqui depende de tempo_de_pulo/janela de cor (f769): o pouso e o da
# fisica e a cor so e lida como valida. Os `*_a_vista` e o `perto_da_borda` (acao:false) saem sem nenhum input.
const STAGE := "res://scenes/Stage.tscn"
const PLAYER := "res://scenes/Player.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const PLAYER_SCRIPT := preload("res://scenes/Player.gd")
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


# Plataforma na arvore do teste com os modificadores/power-up pedidos e o topo da colisao em `topo_y` (y global).
func _plataforma_com_topo(topo_y: float, modificadores: Array = [], tipo: StringName = &"") -> Platform:
	var pl: Platform = load(PLATAFORMA).instantiate()
	if not modificadores.is_empty():
		pl.definir_modificadores(modificadores, null)
	add_child_autofree(pl)
	if tipo != &"":
		pl.definir_power_up(tipo)
	# Colisao de 120x20 centrada no corpo: a folga do topo (-10) e exata em float, entao o topo cai exatamente em `topo_y`
	var forma := RectangleShape2D.new()
	forma.size = Vector2(120.0, 20.0)
	pl.shape.shape = forma
	pl.shape.position = Vector2.ZERO
	_mover_topo(pl, topo_y)
	return pl


func _mover_topo(pl: Platform, topo_y: float) -> void:
	pl.global_position = Vector2(180.0, topo_y + 10.0)
	assert_eq(pl.topo_global(), topo_y, "controle: o topo ficou exatamente em y = %s" % topo_y)


# Modificador de piscar ativo (3,0 s visivel / 1,2 s invisivel / 0,6 s de aviso, fase sorteada com semente fixa)
func _pisca_ativo() -> PlatformBlink:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pisca := PlatformBlink.new()
	pisca.iniciar(rng, 3.0, 1.2, 0.6)
	return pisca


func _varrer() -> void:
	_stage.started = true
	_stage._observar_plataformas_a_vista()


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


func test_power_up_a_vista_emite_1x_na_1a_plataforma_com_power_up_a_vista() -> void:
	await _spawn_stage()
	var primeira := _plataforma_com_topo(-100.0, [], &"desacelerar")
	var segunda := _plataforma_com_topo(-300.0, [], &"desacelerar")
	_varrer()
	assert_eq(_contar(&"power_up_a_vista"), 0, "ambas acima da area: 0 power_up_a_vista")
	_mover_topo(primeira, 50.0)
	_varrer()
	assert_eq(_contar(&"power_up_a_vista"), 1, "a 1a entrou na area: 1 power_up_a_vista")
	_mover_topo(segunda, 120.0)
	_varrer()
	assert_eq(_contar(&"power_up_a_vista"), 1, "a 2a plataforma da partida nao repete")


func test_power_up_a_vista_nao_emite_para_plataforma_sem_power_up() -> void:
	await _spawn_stage()
	_plataforma_com_topo(100.0)
	_varrer()
	assert_eq(_contar(&"power_up_a_vista"), 0, "plataforma sem power-up a vista: 0 power_up_a_vista")


func test_racha_a_vista_emite_1x_na_1a_plataforma_rachada_a_vista() -> void:
	await _spawn_stage()
	var normal := _plataforma_com_topo(100.0)
	assert_false(normal.e_que_racha(), "controle: plataforma normal nao racha")
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 0, "plataforma normal a vista: 0 racha_a_vista")
	var primeira := _plataforma_com_topo(80.0, [PlatformCrumble.new()])
	assert_true(primeira.e_que_racha(), "controle: o modificador de desmoronamento marca a plataforma")
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 1, "1a rachada a vista: 1 racha_a_vista")
	_plataforma_com_topo(60.0, [PlatformCrumble.new()])
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 1, "2a rachada da mesma partida: 0 novos")


func test_muda_cor_a_vista_emite_1x_mesmo_sem_consumidor() -> void:
	await _spawn_stage()
	_plataforma_com_topo(100.0, [PlatformColorCycle.new()])
	_varrer()
	assert_eq(_contar(&"muda_cor_a_vista"), 1, "plataforma que muda de cor a vista: 1 muda_cor_a_vista")
	_plataforma_com_topo(70.0, [PlatformColorCycle.new()])
	_varrer()
	assert_eq(_contar(&"muda_cor_a_vista"), 1, "so a 1a do tipo")


func test_pisca_a_vista_emite_1x_mesmo_sem_consumidor() -> void:
	await _spawn_stage()
	_plataforma_com_topo(100.0, [_pisca_ativo()])
	_varrer()
	assert_eq(_contar(&"pisca_a_vista"), 1, "plataforma que pisca a vista: 1 pisca_a_vista")
	_plataforma_com_topo(70.0, [_pisca_ativo()])
	_varrer()
	assert_eq(_contar(&"pisca_a_vista"), 1, "so a 1a do tipo")


func test_pisca_a_vista_nao_emite_para_piscante_neutralizada() -> void:
	await _spawn_stage()
	var inerte := PlatformBlink.new()
	assert_false(inerte.esta_ativo(), "controle: piscante sem iniciar e inerte (sempre visivel)")
	_plataforma_com_topo(100.0, [inerte])
	_varrer()
	assert_eq(_contar(&"pisca_a_vista"), 0, "piscante inerte a vista: 0 pisca_a_vista")
	_plataforma_com_topo(80.0, [_pisca_ativo()])
	_varrer()
	assert_eq(_contar(&"pisca_a_vista"), 1, "a piscante ativa seguinte ainda emite 1x")


func test_a_vista_e_topo_com_y_maior_ou_igual_a_zero_sem_nenhum_input() -> void:
	await _spawn_stage()
	for acao in ["ui_right", "ui_left", "jump"]:
		assert_false(Input.is_action_pressed(acao), "controle: sem input (%s)" % acao)
	var pl := _plataforma_com_topo(-1.0, [PlatformCrumble.new()])
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 0, "topo em y = -1 (acima da area): 0 racha_a_vista")
	_mover_topo(pl, 0.0)
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 1, "topo em y = 0: 1 racha_a_vista, sem input")


# A varredura roda sozinha no _physics_process da Stage com a partida em curso (nenhuma chamada direta, nenhum input)
func test_a_vista_chega_pelo_physics_process_da_stage_sem_input() -> void:
	await _spawn_stage()
	_plataforma_com_topo(100.0, [PlatformCrumble.new()])
	_stage._on_Play_button_down()
	await wait_physics_frames(3)
	assert_eq(_contar(&"racha_a_vista"), 1, "partida em curso: a Stage varre sozinha e emite 1 racha_a_vista")


func test_a_vista_nao_repete_ao_rolar_a_mesma_plataforma_pela_borda_de_novo() -> void:
	await _spawn_stage()
	var pl := _plataforma_com_topo(100.0, [PlatformCrumble.new()], &"desacelerar")
	_varrer()
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 1, "varreduras repetidas com a plataforma a vista: 1 racha_a_vista")
	assert_eq(_contar(&"power_up_a_vista"), 1, "varreduras repetidas: 1 power_up_a_vista")
	_mover_topo(pl, -50.0)
	_varrer()
	_mover_topo(pl, 100.0)
	_varrer()
	assert_eq(_contar(&"racha_a_vista"), 1, "saiu pela borda de cima e voltou: nenhum racha_a_vista novo")
	assert_eq(_contar(&"power_up_a_vista"), 1, "saiu pela borda de cima e voltou: nenhum power_up_a_vista novo")


func test_a_vista_nao_emite_fora_de_partida_em_curso() -> void:
	await _spawn_stage()
	_plataforma_com_topo(100.0, [PlatformCrumble.new()])
	_stage._observar_plataformas_a_vista()
	assert_eq(_contar(&"racha_a_vista"), 0, "no menu (partida nao iniciada): 0 racha_a_vista")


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


func test_perto_da_borda_emite_1x_com_o_centro_a_menos_de_48_px_de_uma_lateral() -> void:
	assert_eq(PLAYER_SCRIPT.MARGEM_PERTO_BORDA_PX, 48.0, "D3: margem de perto_da_borda = 48 px")
	_spawn_jogador_quieto()
	_tick_em_x(180.0)
	assert_eq(_contar(&"perto_da_borda"), 0, "no meio da area: 0 perto_da_borda")
	_tick_em_x(47.5)
	assert_eq(_contar(&"perto_da_borda"), 1, "a 47,5 px da lateral esquerda: 1 perto_da_borda, sem input")
	_tick_em_x(PlayArea.LARGURA - 47.5)
	_tick_em_x(PlayArea.LARGURA - 47.5)
	assert_eq(_contar(&"perto_da_borda"), 1, "ficar perto (e ir de uma faixa a outra) nao repete enquanto permanece perto")


func test_perto_da_borda_nao_emite_a_48_px_ou_mais() -> void:
	_spawn_jogador_quieto()
	_tick_em_x(48.0)
	assert_eq(_contar(&"perto_da_borda"), 0, "a exatamente 48 px da esquerda: 0")
	_tick_em_x(PlayArea.LARGURA - 48.0)
	assert_eq(_contar(&"perto_da_borda"), 0, "a exatamente 48 px da direita: 0")
	_tick_em_x(PlayArea.LARGURA - 47.5)
	assert_eq(_contar(&"perto_da_borda"), 1, "a 47,5 px da direita: 1")


func test_perto_da_borda_volta_a_emitir_depois_de_sair_da_faixa() -> void:
	_spawn_jogador_quieto()
	_tick_em_x(20.0)
	_tick_em_x(200.0)
	_tick_em_x(20.0)
	assert_eq(_contar(&"perto_da_borda"), 2, "saiu da faixa e voltou: 2 perto_da_borda")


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
	assert_gt(_contar(&"perto_da_borda"), 0, "controle: estava perto")


func test_sem_barramento_nao_emite_nem_quebra_perto_e_cruzou() -> void:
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
