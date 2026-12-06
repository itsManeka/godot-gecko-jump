extends GutTest

# Botao Modo do menu isolado (sem Stage). Valores de layout do handoff-power-ups-e-modos.md:133, nunca recalculados
# da implementacao.
const STAGE_SCRIPT := preload("res://scenes/Stage.gd")
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)


func _novo(visivel: Vector2 = Vector2(360.0, 640.0), safe: Rect2 = SAFE_TOTAL) -> ModoBotao:
	var botao := ModoBotao.new()
	add_child_autofree(botao)
	botao.aplicar_layout(visivel, safe)
	return botao


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _arrasto(pos: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	return ev


func _acao(nome: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	return ev


func _modo(rotulo: String) -> GameMode:
	return GameMode.new(StringName(rotulo.to_lower()), rotulo, rotulo, "descricao", ClassicoRule.new())


func test_c592_retangulo_do_botao_bate_com_o_handoff_em_360x640_e_360x800() -> void:
	var r: Rect2 = _novo().rect_botao()
	assert_eq(r.position, Vector2(32.0, 196.0), "origem em 360x640")
	assert_eq(r.end, Vector2(328.0, 248.0), "fim em 360x640")
	var alto: Rect2 = _novo(Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0)).rect_botao()
	assert_eq(alto.position, Vector2(32.0, 300.0), "origem em 360x800 (Play centrado)")
	assert_eq(alto.end, Vector2(328.0, 352.0), "fim em 360x800 (Play centrado)")
	var com_topo: Rect2 = _novo(Vector2(360.0, 640.0), Rect2(0.0, 40.0, 360.0, 588.0)).rect_botao()
	assert_eq(com_topo.position.y, 184.0, "y deslocado pelo entalhe (Play em 248)")


func test_c593_botao_nao_intersecta_play_nem_opcoes_e_a_folga_ate_o_play_e_12() -> void:
	var r: Rect2 = _novo().rect_botao()
	var play: Rect2 = MenuLayout.play(Vector2(360.0, 640.0), SAFE_TOTAL)
	assert_false(r.intersects(play), "sem sobrepor o Play")
	assert_eq(play.position.y - r.end.y, 12.0, "folga de 12 px entre o Modo (acima) e o Play (spec 5.3)")
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(Vector2(360.0, 640.0), SAFE_TOTAL)
	assert_false(r.intersects(opcoes.rect_botao()), "sem sobrepor o botao Opcoes")


func test_c594_soltar_dentro_dispara_e_fora_ou_arrasto_para_fora_nao() -> void:
	var botao := _novo()
	var disparos: Array[int] = [0]
	botao.acionado.connect(func() -> void: disparos[0] += 1)
	var centro: Vector2 = botao.rect_botao().get_center()
	assert_true(botao.tratar_evento(_toque(true, centro)), "toque dentro e consumido")
	assert_true(botao.tratar_evento(_toque(false, centro)), "soltar dentro e consumido")
	assert_eq(disparos[0], 1, "soltar dentro dispara")
	botao.tratar_evento(_toque(true, centro))
	botao.tratar_evento(_toque(false, Vector2(10.0, 10.0)))
	assert_eq(disparos[0], 1, "soltar fora nao dispara")
	botao.tratar_evento(_toque(true, centro))
	botao.tratar_evento(_arrasto(Vector2(10.0, 10.0)))
	botao.tratar_evento(_toque(false, centro))
	assert_eq(disparos[0], 1, "arrasto que saiu do retangulo nao dispara")
	assert_false(botao.tratar_evento(_toque(true, Vector2(5.0, 5.0))), "toque fora nao e consumido")


func test_c595_botao_oculto_ignora_todo_toque_e_nao_consome() -> void:
	var botao := _novo()
	watch_signals(botao)
	botao.ocultar()
	var centro: Vector2 = botao.rect_botao().get_center()
	assert_false(botao.tratar_evento(_toque(true, centro)), "toque oculto nao e consumido")
	assert_false(botao.tratar_evento(_toque(false, centro)), "soltar oculto nao e consumido")
	assert_false(botao.tratar_evento(_arrasto(centro)), "arrasto oculto nao e consumido")
	assert_false(botao.tratar_evento(_acao("ui_up")), "tecla oculta nao e consumida")
	assert_signal_emit_count(botao, "acionado", 0, "oculto nunca dispara")


func test_c596_texto_muda_com_o_modo_exibido_e_nao_fala_em_toque() -> void:
	var botao := _novo()
	assert_eq(botao.texto(), "Modo: Clássico", "modo padrao")
	botao.definir_modo(_modo("Tempo"))
	assert_eq(botao.texto(), "Modo: Tempo", "texto acompanha o modo exibido")
	botao.definir_modo(_modo("Diario"))
	assert_eq(botao.texto(), "Modo: Diario", "texto acompanha o novo modo")
	assert_false(botao.texto().to_lower().contains("toque"), "texto nao fala em toque")
	botao.focar(true)
	assert_eq(botao.texto(), "> Modo: Diario", "marcador de foco antes do texto")


func test_c1117_foco_play_ui_up_vai_ao_modo_ui_down_vai_a_opcoes_e_cada_um_devolve_ao_play() -> void:
	var botao := _novo()
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(Vector2(360.0, 640.0), SAFE_TOTAL)
	# a Stage liga o `foco_alheio` dos dois; o slot Ranking (E5) e o Remover (E8) sao vazios e nao entram na cadeia
	botao.foco_alheio = opcoes.tem_foco
	opcoes.foco_alheio = botao.tem_foco
	assert_false(botao.tem_foco(), "foco inicial no Play: Modo sem foco")
	assert_false(opcoes.tem_foco(), "foco inicial no Play: Opcoes sem foco")
	assert_false(opcoes.tratar_evento(_acao("ui_up")), "ui_up do Play nao e do Opcoes")
	assert_true(botao.tratar_evento(_acao("ui_up")), "ui_up do Play consumido pelo Modo")
	assert_true(botao.tem_foco(), "foco no Modo")
	assert_false(opcoes.tem_foco(), "Opcoes sem foco")
	assert_true(botao.tratar_evento(_acao("ui_down")), "ui_down do Modo consumido")
	assert_false(botao.tem_foco(), "ui_down do Modo devolve o foco ao Play")
	assert_false(opcoes.tem_foco(), "ui_down do Modo nao pula o Play para o Opcoes")
	assert_false(botao.tratar_evento(_acao("ui_down")), "Modo sem foco ignora ui_down")
	assert_true(opcoes.tratar_evento(_acao("ui_down")), "ui_down do Play consumido pelo Opcoes")
	assert_true(opcoes.tem_foco(), "foco em Opcoes")
	assert_false(botao.tratar_evento(_acao("ui_up")), "Modo ignora o ui_up com o foco no Opcoes")
	var avancos: Array[int] = [0]
	opcoes.foco_adiante.connect(func() -> void: avancos[0] += 1)
	assert_true(opcoes.tratar_evento(_acao("ui_down")), "ui_down do Opcoes com foco e consumido (leva ao Ranking)")
	assert_eq(avancos[0], 1, "ui_down do Opcoes com foco avisa que o foco avancou ao Ranking")
	assert_false(opcoes.tem_foco(), "Opcoes perde o foco ao avancar ao Ranking")
	opcoes.focar(true)
	assert_true(opcoes.tratar_evento(_acao("ui_up")), "ui_up do Opcoes consumido")
	assert_false(opcoes.tem_foco(), "ui_up do Opcoes devolve o foco ao Play")
	assert_false(botao.tem_foco(), "ui_up do Opcoes nao leva ao Modo")


func test_c1119_botoes_do_menu_tem_tamanho_do_layout_pele_de_textura_apertado_e_foco() -> void:
	var modo := _novo()
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(Vector2(360.0, 640.0), SAFE_TOTAL)
	assert_eq(modo.rect_botao().size, Vector2(296.0, 52.0), "ModoBotao 296x52")
	assert_eq(opcoes.rect_botao().size, Vector2(296.0, 52.0), "OpcoesBotao 296x52")
	assert_eq(ModoBotao.TOPO, MenuLayout.Y_MODO, "TOPO do Modo vem do MenuLayout")
	assert_eq(OpcoesBotao.TOPO, MenuLayout.Y_OPCOES, "TOPO do Opcoes vem do MenuLayout")
	assert_eq(modo.rect_botao(), MenuLayout.modo(Vector2(360.0, 640.0), SAFE_TOTAL), "Modo no rect do MenuLayout")
	assert_eq(opcoes.rect_botao(), MenuLayout.opcoes(Vector2(360.0, 640.0), SAFE_TOTAL), "Opcoes no rect do MenuLayout")
	for botao in [modo, opcoes]:
		var painel: Panel = botao._painel
		var moldura: Panel = botao._moldura
		var rotulo: Label = botao._rotulo
		var normal := painel.get_theme_stylebox("panel") as StyleBoxTexture
		assert_not_null(normal, "painel com StyleBoxTexture")
		assert_eq(normal.texture, UiHelpers.kit().textura_peca("botao", "normal"), "estado normal usa a textura normal")
		assert_eq(rotulo.position.y, 0.0, "rotulo em repouso em y 0")
		assert_false(moldura.visible, "sem foco a moldura esta oculta")
		var centro: Vector2 = botao.rect_botao().get_center()
		botao.tratar_evento(_toque(true, centro))
		var apertado := painel.get_theme_stylebox("panel") as StyleBoxTexture
		assert_eq(apertado.texture, UiHelpers.kit().textura_peca("botao", "apertado"), "apertado usa a textura apertado")
		assert_eq(rotulo.position.y, float(UiHelpers.kit().rotulo_desce("botao")), "apertado move o rotulo rotulo_desce px em Y")
		botao.tratar_evento(_toque(false, Vector2(1.0, 1.0)))
		assert_eq(rotulo.position.y, -1.0, "soltar fora passa 1 px acima do repouso (solta)")
		await wait_process_frames(80)
		assert_eq(rotulo.position.y, 0.0, "soltar fora volta o rotulo ao repouso")
		botao.focar(true)
		var foco := moldura.get_theme_stylebox("panel") as StyleBoxTexture
		assert_eq(foco.texture, UiHelpers.kit().textura_peca("botao", "foco"), "foco usa a textura foco")
		assert_true(moldura.visible, "foco mostra a moldura")
		assert_true(rotulo.text.begins_with("> "), "foco usa o prefixo '> '")
