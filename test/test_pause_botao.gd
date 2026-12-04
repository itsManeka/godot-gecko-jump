extends GutTest

# Botao de pausa por toque (PauseBotao): retangulo do handoff 7.1, visibilidade do predicado 7.2 e arbitragem
# do toque 7.3 (aciona ao soltar dentro; fora/entrada por arraste/saida por arraste nao pausam).
# Valores esperados vem do handoff, nunca da formula do codigo. Layout injetado, sem janela.
const PEQUENA := Vector2(360.0, 640.0)
const STAGE_SCRIPT := "res://scenes/Stage.gd"


class FakePlayer:
	extends Node
	var fim: bool = false

	func is_end() -> bool:
		return fim


var _fake: FakePlayer
var _pedidos: int = 0


func before_each() -> void:
	Global.iniciado = false
	_pedidos = 0


func after_each() -> void:
	Global.iniciado = false


func _novo_botao(safe: Rect2 = Rect2(Vector2.ZERO, PEQUENA)) -> PauseBotao:
	_fake = FakePlayer.new()
	add_child_autofree(_fake)
	var b := PauseBotao.new()
	b.player = _fake
	add_child_autofree(b)
	b.aplicar_layout(PEQUENA, safe)
	b.pausar_pedido.connect(func() -> void: _pedidos += 1)
	return b


func _ativo(b: PauseBotao) -> void:
	Global.iniciado = true
	_fake.fim = false
	b.atualizar_visibilidade()


func _toque(pos: Vector2, pressionado: bool, idx: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressionado
	return e


func _arraste(pos: Vector2, idx: int = 0) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	return e


# C832: PauseBotao 48x48 em (4, 4 + s_top)
func test_c832_retangulo_sem_safe_area_e_48x48_em_4_4() -> void:
	var b := _novo_botao()
	var r := b.rect_botao()
	assert_eq(r.position, Vector2(4.0, 4.0), "origem do retangulo com s_* = 0 deve ser (4, 4)")
	assert_eq(r.size, Vector2(48.0, 48.0), "tamanho do retangulo deve ser 48x48")
	assert_eq(r.end, Vector2(52.0, 52.0), "fim do retangulo com s_* = 0 deve ser (52, 52)")


func test_c832_retangulo_com_s_top_40_e_y44_92() -> void:
	var b := _novo_botao(Rect2(0.0, 40.0, 360.0, 600.0))
	var r := b.rect_botao()
	assert_eq(r.position, Vector2(4.0, 44.0), "origem com s_top = 40 deve ser (4, 44)")
	assert_eq(r.end, Vector2(52.0, 92.0), "fim com s_top = 40 deve ser (52, 92)")


func test_retangulo_com_s_left_soma_no_x() -> void:
	var b := _novo_botao(Rect2(20.0, 0.0, 340.0, 640.0))
	var r := b.rect_botao()
	assert_eq(r.position.x, 24.0, "x inicial com s_left = 20 deve ser 24")
	assert_eq(r.end.x, 72.0, "x final com s_left = 20 deve ser 72")


func test_folga_de_30_px_ate_o_placar() -> void:
	var b := _novo_botao()
	var stage = load(STAGE_SCRIPT)
	var placar_x: float = 360.0 - stage.HUD_RIGHT_MARGIN - stage.POINTS_WIDTH
	assert_eq(placar_x - b.rect_botao().end.x, 30.0, "folga ate o placar com s_* = 0 deve ser 30 px")


func test_oculto_no_menu() -> void:
	var b := _novo_botao()
	Global.iniciado = false
	b.atualizar_visibilidade()
	assert_false(b.visible, "no menu (nao iniciado) o botao deve estar oculto")


func test_visivel_so_em_partida_ativa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_true(b.visible, "em partida ativa o botao deve estar visivel")


func test_oculto_na_derrota_e_na_animacao_de_derrota() -> void:
	var b := _novo_botao()
	_ativo(b)
	_fake.fim = true
	b.atualizar_visibilidade()
	assert_false(b.visible, "com end ja true (animacao de derrota) o botao deve estar oculto")
	assert_false(b.tratar_evento(_toque(Vector2(10.0, 10.0), true)), "botao oculto nao recebe toque")


func test_soltar_dentro_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_true(b.tratar_evento(_toque(Vector2(10.0, 10.0), true)), "pressionar dentro pertence ao botao")
	assert_eq(_pedidos, 0, "pressionar nao pausa, so ativa o estado pressed")
	assert_true(b.esta_pressionado(), "pressionar dentro ativa o estado pressed")
	b.tratar_evento(_toque(Vector2(12.0, 12.0), false))
	assert_eq(_pedidos, 1, "soltar dentro do retangulo deve pausar 1 vez")
	assert_false(b.esta_pressionado(), "soltar limpa o estado pressed")


func test_soltar_fora_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	b.tratar_evento(_toque(Vector2(10.0, 10.0), true))
	b.tratar_evento(_toque(Vector2(100.0, 100.0), false))
	assert_eq(_pedidos, 0, "soltar fora do retangulo nao deve pausar")


func test_arrastar_de_fora_para_dentro_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_false(b.tratar_evento(_toque(Vector2(100.0, 100.0), true)), "toque que comeca fora nao e do botao")
	assert_false(b.tratar_evento(_arraste(Vector2(10.0, 10.0))), "arraste de fora entrando nao e do botao")
	assert_false(b.tratar_evento(_toque(Vector2(10.0, 10.0), false)), "soltar dentro de toque que veio de fora nao e do botao")
	assert_eq(_pedidos, 0, "toque que comecou fora e entrou no retangulo nao deve pausar")


func test_arrastar_de_dentro_para_fora_cancela() -> void:
	var b := _novo_botao()
	_ativo(b)
	b.tratar_evento(_toque(Vector2(10.0, 10.0), true))
	b.tratar_evento(_arraste(Vector2(100.0, 100.0)))
	assert_false(b.esta_pressionado(), "sair do retangulo cancela o estado pressed")
	b.tratar_evento(_toque(Vector2(10.0, 10.0), false))
	assert_eq(_pedidos, 0, "arrastar para fora e voltar a soltar dentro nao deve pausar")


func _clique(pos: Vector2, pressed: bool, device: int = 0, button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.pressed = pressed
	e.button_index = button
	e.device = device
	return e


func test_clique_de_mouse_dentro_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_true(b.tratar_evento(_clique(Vector2(10.0, 10.0), true)), "pressionar dentro com mouse pertence ao botao")
	assert_eq(_pedidos, 0, "pressionar com mouse nao pausa")
	b.tratar_evento(_clique(Vector2(12.0, 12.0), false))
	assert_eq(_pedidos, 1, "clique de mouse dentro do retangulo deve pausar 1 vez")


func test_clique_de_mouse_emulado_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_false(b.tratar_evento(_clique(Vector2(10.0, 10.0), true, InputEvent.DEVICE_ID_EMULATION)), "mouse emulado nao e do botao")
	assert_false(b.tratar_evento(_clique(Vector2(10.0, 10.0), false, InputEvent.DEVICE_ID_EMULATION)), "soltar mouse emulado nao e do botao")
	assert_eq(_pedidos, 0, "mouse emulado a partir do toque nao deve pausar")


func test_clique_de_mouse_soltar_fora_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	b.tratar_evento(_clique(Vector2(10.0, 10.0), true))
	b.tratar_evento(_clique(Vector2(100.0, 100.0), false))
	assert_eq(_pedidos, 0, "pressionar dentro e soltar fora com mouse nao deve pausar")
	assert_false(b.esta_pressionado(), "soltar fora com mouse limpa o estado pressed")


func test_cancelar_zera_pressed_e_release_posterior_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	b.tratar_evento(_toque(Vector2(10.0, 10.0), true))
	assert_true(b.esta_pressionado(), "precondicao: dedo pressionado no botao")
	b.cancelar()
	assert_false(b.esta_pressionado(), "cancelar() deixa o botao nao pressionado")
	b.tratar_evento(_toque(Vector2(12.0, 12.0), false))
	assert_eq(_pedidos, 0, "release posterior do mesmo dedo apos cancelar() nao deve pausar")


func test_clique_direito_de_mouse_dentro_nao_pausa() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_false(b.tratar_evento(_clique(Vector2(10.0, 10.0), true, 0, MOUSE_BUTTON_RIGHT)), "pressionar dentro com botao direito nao pertence ao botao")
	assert_false(b.esta_pressionado(), "botao direito nao ativa o estado pressed")
	assert_false(b.tratar_evento(_clique(Vector2(12.0, 12.0), false, 0, MOUSE_BUTTON_RIGHT)), "soltar dentro com botao direito nao pertence ao botao")
	assert_eq(_pedidos, 0, "clique direito dentro do retangulo nao deve pausar")


# Todo Control com estilo flat em override de tema (Panel sem override cai no tema padrao, que e flat)
func _achados_flat(raiz: Node) -> Array[String]:
	var achados: Array[String] = []
	var fila: Array[Node] = [raiz]
	while not fila.is_empty():
		var n: Node = fila.pop_back()
		fila.append_array(n.get_children())
		if not n is Control:
			continue
		var c := n as Control
		if c is Panel and not c.has_theme_stylebox_override("panel"):
			achados.append("%s sem override de panel" % c.name)
		for nome in ["panel", "normal", "pressed", "hover", "focus", "disabled"]:
			if c.has_theme_stylebox_override(nome) and c.get_theme_stylebox(nome) is StyleBoxFlat:
				achados.append("%s: %s" % [c.name, nome])
	return achados


# C1121: base 48x48, glifo TextureRect 20x22 desce `rotulo_desce` (3) px Y no apertado, oculto fora de partida; a pausa nunca mexe em Global.iniciado (ADR 0008)
func test_c1121_base_48x48_glifo_20x22_desce_3_px_no_pressed_e_pausa_nao_altera_iniciado() -> void:
	var b := _novo_botao()
	b.atualizar_visibilidade()
	assert_false(b.visible, "C1121: oculto fora de partida")
	assert_false(Global.iniciado, "C1121: ocultar nao liga Global.iniciado")
	_ativo(b)
	assert_eq(b._desenho.size, Vector2(48.0, 48.0), "C1121: base 48x48")
	assert_true(b._glifo is TextureRect, "C1121: glifo e TextureRect")
	assert_eq(b._glifo.size, Vector2(20.0, 22.0), "C1121: glifo 20x22")
	assert_eq(b._glifo.texture, UiHelpers.kit().icone_texturas("pausa")[0], "C1121: glifo usa o icone-pausa do kit")
	var y_repouso: float = b._glifo.position.y
	var base_normal := b._desenho.get_theme_stylebox("panel") as StyleBoxTexture
	assert_eq(base_normal.texture, UiHelpers.kit().textura_peca("botao_hud", "normal"), "C1121: base normal do kit")
	b.tratar_evento(_toque(Vector2(10.0, 10.0), true))
	assert_eq(b._glifo.position.y, y_repouso + 3.0, "C1121: glifo desce 3 px Y no apertado")
	var base_pressed := b._desenho.get_theme_stylebox("panel") as StyleBoxTexture
	assert_eq(base_pressed.texture, UiHelpers.kit().textura_peca("botao_hud", "apertado"), "C1121: base apertado do kit")
	b.tratar_evento(_toque(Vector2(12.0, 12.0), false))
	assert_eq(_pedidos, 1, "C1121: soltar dentro pausa")
	assert_eq(b._glifo.position.y, y_repouso - 1.0, "C1121: soltar passa 1 px acima (solta)")
	await wait_process_frames(80)
	assert_eq(b._glifo.position.y, y_repouso, "C1121: soltar devolve o glifo")
	assert_true(Global.iniciado, "C1121: pausar nao altera Global.iniciado (ADR 0008)")


# C1526: PauseBotao usa botao_hud 48x48 e icone-pausa 20x22; o clique [28,28] do roteiro cai dentro do retangulo do botao
func test_c1526_usa_botao_hud_48x48_e_icone_pausa_20x22_com_ponto_28_28_dentro() -> void:
	var b := _novo_botao()
	_ativo(b)
	var kit := UiHelpers.kit()
	assert_true(kit.tem_peca("botao_hud"), "C1526: o kit tem a peca botao_hud")
	assert_eq(b._desenho.size, Vector2(48.0, 48.0), "C1526: botao_hud esticado a 48x48")
	var base := b._desenho.get_theme_stylebox("panel") as StyleBoxTexture
	assert_eq(base.texture, kit.textura_peca("botao_hud", "normal"), "C1526: base e a peca botao_hud")
	assert_eq(b._glifo.texture.get_size(), Vector2(20.0, 22.0), "C1526: icone-pausa 20x22")
	assert_eq(b._glifo.texture, kit.icone_texturas("pausa")[0], "C1526: glifo e o icone-pausa")
	assert_true(b.rect_botao().has_point(Vector2(28.0, 28.0)), "C1526: [28,28] dentro do retangulo do botao")
	assert_true(b.tratar_evento(_toque(Vector2(28.0, 28.0), true)), "C1526: toque em [28,28] pertence ao botao")
	b.tratar_evento(_toque(Vector2(28.0, 28.0), false))
	assert_eq(_pedidos, 1, "C1526: soltar em [28,28] pausa")


# C1124: PauseBotao sem StyleBoxFlat (nos nem fonte)
func test_c1124_pause_botao_sem_style_box_flat() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_eq(_achados_flat(b), [] as Array[String], "C1124: nenhum flat nos nodes")
	b.tratar_evento(_toque(Vector2(10.0, 10.0), true))
	assert_eq(_achados_flat(b), [] as Array[String], "C1124: nenhum flat no pressed")
	var fonte := FileAccess.get_file_as_string("res://scenes/PauseBotao.gd")
	assert_false(fonte.contains("StyleBoxFlat"), "C1124: fonte sem StyleBoxFlat")
	assert_false(fonte.contains("UiHelpers.estilo("), "C1124: fonte sem UiHelpers.estilo flat")


func test_toque_e_mouse_misturados_dentro_nao_pausam() -> void:
	var b := _novo_botao()
	_ativo(b)
	assert_true(b.tratar_evento(_toque(Vector2(10.0, 10.0), true)), "toque pressionado dentro pertence ao botao")
	assert_false(b.tratar_evento(_clique(Vector2(12.0, 12.0), false)), "soltar mouse esquerdo de outro ponteiro nao e consumido")
	assert_eq(_pedidos, 0, "toque pressionado + mouse solto dentro nao deve pausar")
	b.cancelar()
	assert_true(b.tratar_evento(_clique(Vector2(10.0, 10.0), true)), "mouse esquerdo pressionado dentro pertence ao botao")
	assert_false(b.tratar_evento(_toque(Vector2(12.0, 12.0), false)), "soltar toque de outro ponteiro nao e consumido")
	assert_eq(_pedidos, 0, "mouse pressionado + toque solto dentro nao deve pausar")
