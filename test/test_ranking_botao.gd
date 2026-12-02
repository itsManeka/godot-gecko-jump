extends GutTest

# Botao Ranking do menu isolado (sem Stage). Retangulos esperados escritos a mao (direcao de arte 5.3), nunca
# recalculados da implementacao: 360x640 safe cheia = (32, 420, 296, 52).
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const VISIVEL := Vector2(360.0, 640.0)


func _novo(visivel: Vector2 = VISIVEL, safe: Rect2 = SAFE_TOTAL) -> RankingBotao:
	var botao := RankingBotao.new()
	add_child_autofree(botao)
	botao.aplicar_layout(visivel, safe)
	return botao


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _acao(nome: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	return ev


func _tecla(codigo: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = codigo
	ev.physical_keycode = codigo
	ev.pressed = true
	return ev


func test_c1365_retangulo_bate_com_o_slot_ranking_em_360x640_e_com_safe_recortada() -> void:
	var r: Rect2 = _novo().rect_botao()
	assert_eq(r, Rect2(32.0, 420.0, 296.0, 52.0), "360x640 safe cheia = (32, 420, 296, 52)")
	assert_eq(r, MenuLayout.slot_ranking(VISIVEL, SAFE_TOTAL), "mesmo retangulo do MenuLayout.slot_ranking")
	var safe := Rect2(0.0, 40.0, 360.0, 588.0)
	var recorte: Rect2 = _novo(VISIVEL, safe).rect_botao()
	assert_eq(recorte, MenuLayout.slot_ranking(VISIVEL, safe), "com recorte segue o slot_ranking")
	assert_eq(recorte.position.y, 408.0, "recorte desloca o Y (Play em 260 -> Ranking em 408)")
	assert_eq(recorte.size, Vector2(296.0, 52.0), "tamanho 296x52 com recorte")


func test_c1366_soltar_dentro_aciona_e_soltar_fora_cancela() -> void:
	var botao := _novo()
	var disparos: Array[int] = [0]
	botao.acionado.connect(func() -> void: disparos[0] += 1)
	var centro: Vector2 = botao.rect_botao().get_center()
	assert_true(botao.tratar_evento(_toque(true, centro)), "toque dentro e consumido")
	assert_true(botao.esta_pressionado(), "pressionado ao tocar dentro")
	assert_true(botao.tratar_evento(_toque(false, centro)), "soltar dentro e consumido")
	assert_eq(disparos[0], 1, "soltar dentro aciona")
	botao.tratar_evento(_toque(true, centro))
	botao.tratar_evento(_toque(false, Vector2(10.0, 10.0)))
	assert_eq(disparos[0], 1, "soltar fora cancela e nao emite")
	assert_false(botao.esta_pressionado(), "soltar fora desfaz o pressed")
	assert_false(botao.tratar_evento(_toque(true, Vector2(5.0, 5.0))), "toque fora nao e consumido")


func test_c1367_cadeia_de_foco_play_opcoes_ranking_com_ui_down_e_ui_up() -> void:
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(VISIVEL, SAFE_TOTAL)
	var botao := _novo()
	opcoes.foco_adiante.connect(func() -> void: botao.focar(true))
	botao.foco_voltou.connect(func() -> void: opcoes.focar(true))
	# foco inicial no Play: ui_down leva a Opcoes, nao ao Ranking
	assert_false(botao.tratar_evento(_acao("ui_down")), "Ranking sem foco ignora o ui_down do Play")
	assert_true(opcoes.tratar_evento(_acao("ui_down")), "ui_down do Play e consumido pelo Opcoes")
	assert_true(opcoes.tem_foco(), "ui_down do Play leva a Opcoes")
	assert_false(botao.tem_foco(), "ui_down do Play nao leva ao Ranking")
	# ui_down com foco em Opcoes leva ao Ranking
	assert_true(opcoes.tratar_evento(_acao("ui_down")), "ui_down do Opcoes consumido")
	assert_false(opcoes.tem_foco(), "Opcoes perde o foco")
	assert_true(botao.tem_foco(), "ui_down de Opcoes leva ao Ranking")
	assert_eq(botao.texto(), "> Ranking", "marcador de foco no rotulo")
	# ui_up do Ranking volta a Opcoes (nao ao Play)
	assert_true(botao.tratar_evento(_acao("ui_up")), "ui_up do Ranking consumido")
	assert_false(botao.tem_foco(), "Ranking perde o foco")
	assert_true(opcoes.tem_foco(), "ui_up do Ranking volta a Opcoes, nao ao Play")


func test_c1368_jump_com_foco_nao_e_consumido_e_ui_accept_aciona() -> void:
	var botao := _novo()
	botao.focar(true)
	var disparos: Array[int] = [0]
	botao.acionado.connect(func() -> void: disparos[0] += 1)
	assert_false(botao.tratar_evento(_acao("jump")), "jump nao e consumido (inicia a partida)")
	assert_false(botao.tratar_evento(_tecla(KEY_SPACE)), "Espaco com foco nao e consumido (inicia a partida)")
	assert_eq(disparos[0], 0, "Espaco nao aciona o Ranking")
	assert_true(botao.tratar_evento(_acao("ui_accept")), "ui_accept e consumido")
	assert_eq(disparos[0], 1, "ui_accept aciona")


func test_c1369_oculto_ignora_toque_ui_accept_e_foco() -> void:
	var botao := _novo()
	botao.focar(true)
	botao.ocultar()
	watch_signals(botao)
	var centro: Vector2 = botao.rect_botao().get_center()
	assert_false(botao.tem_foco(), "ocultar zera o foco")
	assert_false(botao.tratar_evento(_toque(true, centro)), "toque oculto nao e consumido")
	assert_false(botao.tratar_evento(_toque(false, centro)), "soltar oculto nao e consumido")
	assert_false(botao.tratar_evento(_acao("ui_accept")), "ui_accept oculto nao e consumido")
	assert_false(botao.tratar_evento(_acao("ui_up")), "ui_up oculto nao e consumido")
	assert_signal_emit_count(botao, "acionado", 0, "oculto nunca aciona")
	botao.mostrar()
	assert_false(botao.tratar_evento(_acao("ui_accept")), "ao reexibir segue sem foco: ui_accept ignorado")


func test_c1370_nao_sobrepoe_play_opcoes_remover_nem_card() -> void:
	var r: Rect2 = _novo().rect_botao()
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(VISIVEL, SAFE_TOTAL)
	assert_false(r.intersects(MenuLayout.play(VISIVEL, SAFE_TOTAL)), "sem sobrepor o Play")
	assert_false(r.intersects(opcoes.rect_botao()), "sem sobrepor o Opcoes")
	assert_false(r.intersects(MenuLayout.slot_remover(VISIVEL, SAFE_TOTAL)), "sem sobrepor o slot Remover")
	assert_false(r.intersects(MenuLayout.faixa_placar(VISIVEL, SAFE_TOTAL)), "sem sobrepor o card do placar")
