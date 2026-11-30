extends GutTest

# Origem menu da tela de Opcoes na Stage real: botao Opcoes entre Play e Last, inicio suspenso com a tela aberta,
# Voltar devolve o menu com foco no botao. Valores de layout do handoff (secao 11), nunca recalculados da implementacao.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const SAFE_COM_TOPO := Rect2(0.0, 40.0, 360.0, 588.0)


var _modo_original: TouchMode.Modo = TouchMode.padrao()


func before_each() -> void:
	_modo_original = Global.get_touch_mode()
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	Global.set_touch_mode(_modo_original)
	Input.action_release("jump")
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false


func _novo_stage(safe: Rect2 = SAFE_TOTAL) -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.apply_layout(VISIVEL, safe)
	return stage


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


# Toque real pela cadeia de entrada do Godot (ordem dos filhos da Stage)
func _toque_real(pressionado: bool, pos: Vector2) -> void:
	Input.parse_input_event(_toque(pressionado, pos))
	Input.flush_buffered_events()
	await wait_frames(2)


func _acao(nome: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	return ev


func _abrir_pelo_botao(stage: Node) -> void:
	var centro: Vector2 = stage.opcoes_botao.rect_botao().get_center()
	stage.opcoes_botao.tratar_evento(_toque(true, centro))
	stage.opcoes_botao.tratar_evento(_toque(false, centro))


func test_acionar_opcoes_no_menu_abre_a_tela_sem_iniciar_e_oculta_o_menu() -> void:
	var stage := await _novo_stage()
	assert_true(stage.opcoes_botao.visible, "botao visivel no menu")
	_abrir_pelo_botao(stage)
	assert_false(stage.started, "partida nao inicia")
	assert_true(stage.options_screen.esta_aberta(), "tela aberta")
	assert_false(stage.playbutton.visible, "Play oculto")
	assert_false(stage.lastscore.visible, "Last oculto")
	assert_false(stage.bestscore.visible, "Best oculto")
	assert_false(stage.opcoes_botao.visible, "botao Opcoes oculto")
	assert_false(get_tree().paused, "menu nao pausa a arvore")
	await wait_process_frames(3)
	assert_true(stage.options_screen.esta_aberta(), "tela segue aberta (nao fecha por falta de pausa)")


func test_com_a_tela_aberta_jump_e_toque_nao_iniciam() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	Input.action_press("jump")
	await wait_process_frames(3)
	assert_false(stage.started, "jump nao inicia com a tela aberta")
	Input.action_release("jump")
	stage._input(_toque(true, Vector2(40.0, 200.0)))
	assert_false(stage.started, "toque na Stage nao inicia com a tela aberta")
	await _toque_real(true, Vector2(40.0, 200.0))
	assert_false(stage.started, "toque real nao inicia com a tela aberta")


func test_voltar_restaura_o_menu_com_foco_no_botao_e_o_inicio_volta() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	stage.options_screen.voltar.emit()
	assert_false(stage.options_screen.esta_aberta(), "tela fechada")
	assert_true(stage.playbutton.visible, "Play visivel")
	assert_true(stage.lastscore.visible, "Last visivel")
	assert_true(stage.bestscore.visible, "Best visivel")
	assert_true(stage.opcoes_botao.visible, "botao visivel")
	assert_true(stage.opcoes_botao.tem_foco(), "foco no botao Opcoes")
	assert_false(stage.started, "voltar nao inicia")
	Input.action_press("jump")
	await wait_process_frames(3)
	assert_true(stage.started, "jump volta a iniciar a partida")


func test_toque_real_em_ver_tutorial_abre_o_tutorial_reaberto_sem_iniciar() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	assert_true(stage.options_screen.rect_ver_tutorial() == Rect2(68, 436, 224, 64), "Ver tutorial y[436,500] em 360x640")
	var centro: Vector2 = stage.options_screen.rect_ver_tutorial().get_center()
	await _toque_real(true, centro)
	await _toque_real(false, centro)
	assert_true(stage.tutorial_revisao.esta_aberto(), "Ver tutorial abre o card reaberto")
	assert_false(stage.options_screen.esta_aberta(), "Opcoes some enquanto o tutorial esta aberto")
	assert_false(stage.started, "o toque em Ver tutorial nao inicia a partida")


func test_c413_toque_no_seletor_no_menu_nao_inicia_aplica_o_modo_e_rearma_so_a_dica() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	Global.dica_toque_mostrada = true
	var centro: Vector2 = stage.options_screen.rect_toque().get_center()
	await _toque_real(true, centro)
	await _toque_real(false, centro)
	assert_false(stage.started, "o toque no seletor nao inicia a partida")
	assert_false(Input.is_action_pressed("jump"), "o toque no seletor nao vaza ao jogo")
	assert_true(stage.options_screen.esta_aberta(), "a tela segue aberta")
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.B, "o modo foi aplicado de imediato")
	assert_false(Global.dica_toque_mostrada, "trocar o modo rearma a dica (Q8)")
	assert_true(Global.tutorial_visto_espelho, "trocar o modo nao rearma o tutorial")


func test_play_volta_a_iniciar_depois_de_voltar() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	stage.options_screen.voltar.emit()
	stage._on_Play_button_down()
	assert_true(stage.started, "Play inicia depois de voltar")


func test_botao_some_ao_iniciar_e_nao_aparece_apos_a_derrota() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_false(stage.opcoes_botao.visible, "botao some ao iniciar")
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)
	await wait_frames(2)
	assert_true(stage.started, "started segue true na derrota")
	assert_false(stage.opcoes_botao.visible, "botao nao aparece na derrota")
	stage._abrir_opcoes_do_menu()
	assert_false(stage.options_screen.esta_aberta(), "tela nao abre com a partida iniciada")


func test_retangulo_do_botao_bate_com_o_handoff_e_a_folga_ate_play_e_last() -> void:
	var stage := await _novo_stage()
	var r: Rect2 = stage.opcoes_botao.rect_botao()
	assert_eq(r.position, Vector2(48.0, 418.0), "origem em 360x640")
	assert_eq(r.end, Vector2(312.0, 470.0), "fim em 360x640")
	assert_eq(r.position.y - 398.0, 20.0, "folga ate o card do placar (y 314..398)")
	var play := Rect2(56.0, 158.0, 248.0, 72.0)
	assert_false(r.intersects(play), "sem sobrepor o Play")
	var card := Rect2(16.0, 314.0, 328.0, 84.0)
	assert_false(r.intersects(card), "sem sobrepor o card do placar")
	var hint: TouchHint = stage.touch_hint
	# A dica de toque (y 440..560, so durante a partida) cruza o Opcoes no layout 5.3; no menu ela nao aparece
	assert_false(hint.visible, "dica de toque oculta no menu, onde o botao Opcoes esta")
	stage.apply_layout(VISIVEL, SAFE_COM_TOPO)
	var rs: Rect2 = stage.opcoes_botao.rect_botao()
	assert_eq(rs.position, Vector2(48.0, 432.0), "origem com s_top 40")
	assert_eq(rs.end, Vector2(312.0, 484.0), "fim com s_top 40")


func test_toque_no_retangulo_do_botao_nao_inicia_a_partida() -> void:
	var stage := await _novo_stage()
	var centro: Vector2 = stage.opcoes_botao.rect_botao().get_center()
	await _toque_real(true, centro)
	assert_false(stage.started, "toque no botao nao inicia a partida")
	await _toque_real(false, centro)
	assert_false(stage.started, "soltar no botao nao inicia")
	assert_true(stage.options_screen.esta_aberta(), "soltar dentro abre a tela")


func test_toque_que_fecha_a_tela_nao_conta_como_inicio() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	var voltar: Vector2 = stage.options_screen.rect_voltar().get_center()
	await _toque_real(true, voltar)
	await _toque_real(false, voltar)
	assert_false(stage.options_screen.esta_aberta(), "Voltar fechou a tela")
	assert_false(stage.started, "o toque do Voltar nao inicia a partida")


func _tecla(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func test_espaco_com_foco_no_botao_nao_reabre_a_tela_e_enter_abre() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	stage.options_screen.voltar.emit()
	assert_true(stage.opcoes_botao.tem_foco(), "foco no botao Opcoes depois de voltar")
	var consumido: bool = stage.opcoes_botao.tratar_evento(_tecla(KEY_SPACE))
	assert_false(consumido, "Espaco (jump) com foco no botao nao e consumido")
	assert_false(stage.options_screen.esta_aberta(), "Espaco nao reabre a tela de Opcoes")
	stage.opcoes_botao.tratar_evento(_tecla(KEY_ENTER))
	assert_true(stage.options_screen.esta_aberta(), "Enter com foco abre a tela de Opcoes")


func test_espaco_real_com_foco_no_botao_inicia_a_partida() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	stage.options_screen.voltar.emit()
	Input.parse_input_event(_tecla(KEY_SPACE))
	Input.flush_buffered_events()
	await wait_frames(3)
	assert_false(stage.options_screen.esta_aberta(), "Espaco real nao reabre a tela")
	assert_true(stage.started, "Espaco real inicia a partida")


func test_ui_down_leva_o_foco_para_opcoes_e_ui_accept_abre_a_tela() -> void:
	var stage := await _novo_stage()
	assert_false(stage.opcoes_botao.tem_foco(), "foco inicial no Play")
	assert_false(stage.opcoes_botao.tratar_evento(_acao("ui_down")), "ui_down do Play nao e do Opcoes (vai ao Modo)")
	assert_false(stage.opcoes_botao.tem_foco(), "Opcoes nao toma o foco direto do Play")
	var consumido: bool = stage.modo_botao.tratar_evento(_acao("ui_down"))
	assert_true(consumido, "ui_down do Play consumido pelo Modo")
	assert_true(stage.modo_botao.tem_foco(), "foco no Modo")
	stage.modo_botao.tratar_evento(_acao("ui_down"))
	assert_false(stage.modo_botao.tem_foco(), "Modo solta o foco")
	assert_true(stage.opcoes_botao.tem_foco(), "foco em Opcoes")
	assert_eq(stage.opcoes_botao.texto(), "> Opcoes", "marcador > no botao")
	assert_false(stage.options_screen.esta_aberta(), "ainda nao abriu")
	stage.opcoes_botao.tratar_evento(_acao("ui_accept"))
	assert_true(stage.options_screen.esta_aberta(), "ui_accept abre a tela")
	assert_false(stage.started, "nao inicia")
