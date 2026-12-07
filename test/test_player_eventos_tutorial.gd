extends GutTest

# f753 T4: eventos de jogo do Player pelo barramento TutorialEventos (ADR 0019): andou, pulou, pousou_na_cor, pegou_power_up.
# Cada evento sai 1x na condicao e 0x fora dela; sem barramento (null, padrao) nada emite e nada quebra.
# Nada aqui depende de tempo_de_pulo/janela de cor (f769): o pouso e o da fisica, a cor so e lida como valida.
const PLAYER := "res://scenes/Player.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const PLAYER_SCRIPT := preload("res://scenes/Player.gd")
const TICK := 1.0 / 60.0
const Y_BAIXO := 200.0

var _p: Node
var _eventos: TutorialEventos
var _vistos: Array[StringName]


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = true
	_vistos = []
	_eventos = TutorialEventos.new()
	_eventos.evento.connect(func(nome: StringName) -> void: _vistos.append(nome))


func after_each() -> void:
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Input.action_release("jump")
	Global.platforms = []
	Global.iniciado = false


# Player quieto: a fisica e dirigida a mao (_physics_process(delta)), entao cada leitura e determinista.
func _spawn_quieto(com_barramento: bool = true) -> void:
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.set_physics_process(false)
	_p.set_process(false)
	_p.position = Vector2(180.0, 100.0)
	if com_barramento:
		_p.tutorial_eventos = _eventos


func _contar(nome: StringName) -> int:
	return _vistos.count(nome)


func _plataforma(y: float, x: float, cor: int) -> Platform:
	var pl: Platform = load(PLATAFORMA).instantiate()
	add_child_autofree(pl)
	pl.position = Vector2(x, y)
	pl.set_color(cor)
	return pl


# Player na fisica real acima de uma plataforma da cor dele; devolve a plataforma.
func _spawn_sobre_plataforma(com_barramento: bool = true) -> Platform:
	var base := _plataforma(Y_BAIXO, 180.0, Enums.COR_INICIAL)
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.position = Vector2(180.0, Y_BAIXO - 60.0)
	_p.rng = RandomNumberGenerator.new()
	_p.rng.seed = 3
	if com_barramento:
		_p.tutorial_eventos = _eventos
	return base


func test_andou_emite_1x_ao_acumular_o_limiar_por_comando_do_jogador() -> void:
	_spawn_quieto()
	Input.action_press("ui_right")
	for i in 8:
		_p._physics_process(TICK)
	assert_eq(_contar(&"andou"), 0, "8 ticks de SPEED = 21,3 px: abaixo do limiar, 0 andou")
	_p._physics_process(TICK)
	assert_eq(_contar(&"andou"), 1, "9 ticks de SPEED = 24 px: 1 andou")
	for i in 8:
		_p._physics_process(TICK)
	assert_eq(_contar(&"andou"), 1, "mais 8 ticks (21,3 px) nao fecham o proximo limiar: segue 1")
	_p._physics_process(TICK)
	assert_eq(_contar(&"andou"), 2, "o proximo limiar de 24 px emite o 2o andou")


func test_andou_limiar_travado_em_24_px() -> void:
	assert_eq(PLAYER_SCRIPT.LIMIAR_ANDOU_PX, 24.0, "D3: limiar de andou = 24 px (~0,15 s a SPEED 160)")
	_spawn_quieto()
	Input.action_press("ui_left")
	_p._physics_process(23.5 / float(PLAYER_SCRIPT.SPEED))
	assert_eq(_contar(&"andou"), 0, "23,5 px por comando (esquerda): abaixo de 24, 0 andou")
	_p._physics_process(1.0 / float(PLAYER_SCRIPT.SPEED))
	assert_eq(_contar(&"andou"), 1, "24,5 px acumulados: 1 andou")


func test_andou_nao_emite_por_empurrao_queda_ou_rolagem_sem_input() -> void:
	_spawn_quieto()
	for i in 40:
		_p.velocity.x = PLAYER_SCRIPT.SPEED
		_p._physics_process(TICK)
	assert_eq(_contar(&"andou"), 0, "velocidade horizontal sem tecla (empurrao) nao e comando: 0 andou")
	assert_gt(_p.velocity.y, 0.0, "controle: o gecko caiu durante o laco")


func test_pulou_emite_1x_na_decolagem_mesmo_com_a_tecla_segurada() -> void:
	_spawn_quieto()
	Input.action_press("jump")
	for i in 6:
		_p.on_ground = true
		_p._physics_process(TICK)
	assert_eq(_contar(&"pulou"), 1, "tecla segurada por varios ticks = 1 pulou (a subida barra o reimpulso)")


func test_pulou_dois_saltos_emitem_dois() -> void:
	_spawn_quieto()
	Input.action_press("jump")
	_p.on_ground = true
	_p._physics_process(TICK)
	assert_eq(_contar(&"pulou"), 1, "1o salto")
	_p.velocity.y = 0.0
	_p.on_ground = true
	_p._physics_process(TICK)
	assert_eq(_contar(&"pulou"), 2, "2o salto: 2 pulou")


func test_pulou_nao_emite_sem_chao_nem_sem_tecla() -> void:
	_spawn_quieto()
	Input.action_press("jump")
	_p.on_ground = false
	_p._physics_process(TICK)
	assert_eq(_contar(&"pulou"), 0, "tecla no ar (sem chao): 0 pulou")
	Input.action_release("jump")
	_p.on_ground = true
	_p._physics_process(TICK)
	assert_eq(_contar(&"pulou"), 0, "no chao sem tecla: 0 pulou")


func test_pousou_na_cor_emite_1x_junto_do_add_point() -> void:
	_spawn_sobre_plataforma()
	Global.iniciado = true
	watch_signals(_p)
	await wait_physics_frames(90)
	assert_true(_p.is_on_floor(), "controle: o gecko pousou")
	assert_signal_emit_count(_p, "add_point", 1, "o pouso deu 1 ponto")
	assert_eq(_contar(&"pousou_na_cor"), 1, "1 pousou_na_cor junto do add_point")


func test_pousou_na_cor_nao_emite_em_pouso_de_cor_errada() -> void:
	var base := _plataforma(Y_BAIXO, 180.0, Enums.COLOR.AZUL)
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.color = Enums.COLOR.AMARELO
	_p.position = Vector2(180.0, Y_BAIXO - 60.0)
	_p.tutorial_eventos = _eventos
	base.player_color_changed(Enums.COLOR.AMARELO)
	watch_signals(_p)
	await wait_physics_frames(60)
	assert_gt(_p.position.y, Y_BAIXO, "controle: a plataforma de outra cor e atravessada")
	assert_signal_emit_count(_p, "add_point", 0, "sem pouso, sem ponto")
	assert_eq(_contar(&"pousou_na_cor"), 0, "cor errada: 0 pousou_na_cor")


func test_pousou_na_cor_nao_emite_no_reaparecimento_da_regra() -> void:
	var base := _plataforma(Y_BAIXO, 180.0, Enums.COR_INICIAL)
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.tutorial_eventos = _eventos
	_p.reaparecer_sobre(base)
	_p._on_DetectorPlataforma_body_entered(base)
	assert_true(_p.can_change_color, "controle: o detector rearmou a troca de cor")
	watch_signals(_p)
	await wait_physics_frames(10)
	assert_true(_p.is_on_floor(), "controle: o gecko esta apoiado na plataforma do reaparecimento")
	assert_signal_emit_count(_p, "add_point", 0, "reaparecimento nao e pouso: sem ponto")
	assert_eq(_contar(&"pousou_na_cor"), 0, "reaparecimento (_guarda_reaparecimento): 0 pousou_na_cor")


func test_pegou_power_up_emite_1x_junto_do_power_up_coletado() -> void:
	var base := _spawn_sobre_plataforma()
	base.definir_power_up(&"desacelerar")
	watch_signals(_p)
	await wait_physics_frames(90)
	assert_signal_emit_count(_p, "power_up_coletado", 1, "o pouso coletou o power-up")
	assert_eq(_contar(&"pegou_power_up"), 1, "1 pegou_power_up junto do power_up_coletado")
	assert_eq(_contar(&"pousou_na_cor"), 1, "o mesmo pouso tambem e 1 pousou_na_cor")


func test_pegou_power_up_nao_emite_sem_coleta() -> void:
	_spawn_sobre_plataforma()
	watch_signals(_p)
	await wait_physics_frames(90)
	assert_signal_emit_count(_p, "add_point", 1, "controle: pousou")
	assert_signal_emit_count(_p, "power_up_coletado", 0, "plataforma sem power-up: nada coletado")
	assert_eq(_contar(&"pegou_power_up"), 0, "sem coleta: 0 pegou_power_up")


func test_sem_barramento_nao_emite_e_nao_quebra_nos_quatro_caminhos() -> void:
	var novo: Node = autofree(load(PLAYER).instantiate())
	assert_null(novo.tutorial_eventos, "padrao: tutorial_eventos null")
	# andou e pulou (fisica dirigida a mao)
	_spawn_quieto(false)
	Input.action_press("ui_right")
	Input.action_press("jump")
	for i in 12:
		_p.on_ground = true
		_p._physics_process(TICK)
	assert_gt(_p.velocity.y, PLAYER_SCRIPT.JUMP_POWER, "controle: o pulo e o movimento rodaram sem barramento")
	Input.action_release("ui_right")
	Input.action_release("jump")
	_p.queue_free()
	await get_tree().process_frame
	# pousou_na_cor e pegou_power_up (fisica real)
	var base := _spawn_sobre_plataforma(false)
	base.definir_power_up(&"desacelerar")
	watch_signals(_p)
	await wait_physics_frames(90)
	assert_signal_emit_count(_p, "add_point", 1, "sem barramento o pouso segue dando ponto")
	assert_signal_emit_count(_p, "power_up_coletado", 1, "sem barramento a coleta segue")
	assert_eq(_vistos.size(), 0, "nenhum evento chegou ao barramento nao injetado")


func test_sinais_add_point_e_power_up_coletado_mantem_a_assinatura() -> void:
	var base := _spawn_sobre_plataforma()
	base.definir_power_up(&"desacelerar")
	var recebidos: Array = []
	_p.add_point.connect(func() -> void: recebidos.append(&"add_point"))
	_p.power_up_coletado.connect(func(tipo) -> void: recebidos.append(tipo))
	await wait_physics_frames(90)
	assert_eq(recebidos, [&"desacelerar", &"add_point"], "power_up_coletado(tipo) sem args extras e add_point sem argumento, na ordem de antes")
