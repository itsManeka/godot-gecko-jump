extends GutTest

# Dica visual das zonas de toque (TouchHint): visibilidade (toque x teclado, menu/derrota, 1a partida, fade-out),
# sem entrada, geometria do handoff 8.2 e coexistencia com a classificacao do TouchControls.
# O estado de dica vive no Global: before_each/after_each o devolvem ao padrao (nao vaza entre arquivos).
const STAGE := "res://scenes/Stage.tscn"
const GRANDE := Vector2(360.0, 800.0)
const PEQUENA := Vector2(360.0, 640.0)
const BLOCO_LARGURA_MAX := 152.0


class FakePlayer:
	extends Node
	var fim: bool = false

	func is_end() -> bool:
		return fim


var _fim_fake: FakePlayer


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.toque_detectado = false
	Global.dica_toque_mostrada = false
	Global.set_touch_mode(TouchMode.padrao(), false)


func after_each() -> void:
	Global.set_touch_mode(TouchMode.padrao(), false)
	Global.platforms = []
	Global.iniciado = false
	Global.toque_detectado = false
	Global.dica_toque_mostrada = false


func _nova_dica(touchscreen: bool = false) -> TouchHint:
	_fim_fake = FakePlayer.new()
	add_child_autofree(_fim_fake)
	var h := TouchHint.new()
	h.player = _fim_fake
	h.touchscreen_disponivel = func() -> bool: return touchscreen
	add_child_autofree(h)
	h.aplicar_layout(PEQUENA, Rect2(Vector2.ZERO, PEQUENA))
	return h


func _toque(pressionado: bool = true) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = Vector2(40.0, 400.0)
	e.pressed = pressionado
	return e


func _controles(no: Node) -> Array:
	var out: Array = []
	for filho in no.get_children():
		if filho is Control:
			out.append(filho)
		out.append_array(_controles(filho))
	return out


func test_c168_toque_detectado_em_partida_em_curso_mostra_a_dica() -> void:
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(h.visible, "dispositivo de toque + partida em curso + 1a partida = dica visivel")


func test_c168_primeiro_toque_antes_da_partida_detecta_e_mostra_ao_iniciar() -> void:
	var h := _nova_dica(false)
	h._input(_toque())
	assert_true(Global.toque_detectado, "o primeiro InputEventScreenTouch marca toque detectado")
	assert_false(h.visible, "no menu a dica segue oculta mesmo com o toque")
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(h.visible, "partida em curso apos o 1o toque = visivel")
	assert_true(h.esta_mostrando(), "a dica nao some com o toque que iniciou a partida")


func test_c169_somente_teclado_oculta_e_nao_marca_a_flag() -> void:
	var h := _nova_dica(false)
	Global.iniciado = true
	await wait_process_frames(3)
	assert_false(h.visible, "sem toque a dica fica oculta")
	assert_false(Global.dica_toque_mostrada, "sem toque a flag da dica nao e marcada")
	assert_false(Global.toque_detectado, "sem toque o toque nao e marcado como detectado")


func test_c170_menu_oculta_mesmo_com_toque_detectado() -> void:
	var h := _nova_dica(true)
	Global.toque_detectado = true
	await wait_process_frames(3)
	assert_false(h.visible, "menu (partida nao iniciada) = dica oculta")
	assert_false(Global.dica_toque_mostrada, "oculta no menu nao marca a flag")


func test_c170_derrota_oculta_mesmo_com_toque_detectado() -> void:
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(h.visible, "pre-condicao: dica visivel na partida")
	_fim_fake.fim = true
	await wait_process_frames(2)
	assert_false(h.visible, "derrota (player is_end) oculta a dica")
	var h2 := _nova_dica(true)
	Global.dica_toque_mostrada = false
	_fim_fake.fim = true
	await wait_process_frames(2)
	assert_false(h2.visible, "partida que ja nasce em derrota nunca mostra a dica")


func test_c171_primeiro_toque_de_jogo_esconde_com_fade_de_0_3_s() -> void:
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(h.visible, "pre-condicao: visivel antes do toque")
	h._input(_toque())
	await wait_seconds(0.15)
	var alpha: float = h.get_child(0).modulate.a
	assert_true(h.visible, "durante o fade a dica segue visivel")
	assert_lt(alpha, 1.0, "durante o fade o alpha decresce")
	assert_gt(alpha, 0.0, "no meio do fade o alpha ainda nao zerou")
	await wait_seconds(0.4)
	assert_false(h.visible, "apos o fade (0.3 s) a dica fica oculta")
	assert_false(h.esta_mostrando(), "apos o fade a dica deixa de estar mostrando")


func test_c172_segunda_partida_com_flag_marcada_fica_oculta() -> void:
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(Global.dica_toque_mostrada, "a 1a partida marca a flag")
	h.free()
	var h2 := _nova_dica(true)
	await wait_process_frames(3)
	assert_true(Global.dica_toque_mostrada, "a flag sobrevive a recriacao da dica (Stage recriada)")
	assert_false(h2.visible, "2a partida = dica oculta")


func test_c172_after_each_devolve_o_global_ao_padrao() -> void:
	Global.dica_toque_mostrada = true
	Global.toque_detectado = true
	after_each()
	assert_false(Global.dica_toque_mostrada, "after_each limpa a flag")
	assert_false(Global.toque_detectado, "after_each limpa o toque detectado")


func test_c173_nenhum_no_da_dica_filtra_mouse() -> void:
	var h := _nova_dica(true)
	var todos := _controles(h)
	assert_gt(todos.size(), 6, "a dica monta linha, blocos, setas e textos")
	for c in todos:
		var ctl := c as Control
		assert_eq(ctl.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s ignora o mouse" % ctl.get_class())
		assert_eq(ctl.focus_mode, Control.FOCUS_NONE, "%s sem foco" % ctl.get_class())


func test_f472_faixa_de_fundo_atras_dos_textos_de_cada_bloco() -> void:
	var h := _nova_dica(false)
	for bloco in [h._bloco_esq, h._bloco_dir]:
		var faixas: Array = []
		var labels: Array = []
		for filho in (bloco as Control).get_children():
			if filho is ColorRect:
				faixas.append(filho)
			elif filho is Label:
				labels.append(filho)
		assert_eq(faixas.size(), 1, "uma faixa por bloco")
		assert_eq(labels.size(), 2, "pula e segura: anda")
		var faixa := faixas[0] as ColorRect
		assert_eq(faixa.color, UiHelpers.COR_FUNDO_OVERLAY, "faixa usa a cor do fundo do overlay")
		assert_eq(faixa.mouse_filter, Control.MOUSE_FILTER_IGNORE, "faixa nao recebe mouse")
		assert_eq(faixa.get_index(), 0, "faixa fica atras dos textos")
		for l in labels:
			assert_true(faixa.get_global_rect().encloses((l as Label).get_global_rect()), "faixa cobre '%s'" % l.text)


func test_c174_geometria_em_360x640() -> void:
	var h := _nova_dica(false)
	h.aplicar_layout(PEQUENA, Rect2(Vector2.ZERO, PEQUENA))
	assert_eq(h.rect_bloco(TouchHint.Lado.ESQUERDA), Rect2(14.0, 440.0, 152.0, 120.0), "bloco esquerdo x[14,166] y[440,560]")
	assert_eq(h.rect_bloco(TouchHint.Lado.DIREITA), Rect2(194.0, 440.0, 152.0, 120.0), "bloco direito x[194,346] y[440,560]")
	assert_eq(h.rect_linha().position.x, 180.0, "linha divisoria em x = 180")
	assert_eq(h.rect_linha().position.y, 64.0, "linha comeca em y = 64")
	assert_eq(h.rect_linha().end.y, 640.0, "linha vai ate a base")


func test_c174_geometria_em_360x800() -> void:
	var h := _nova_dica(false)
	h.aplicar_layout(GRANDE, Rect2(Vector2.ZERO, GRANDE))
	assert_eq(h.rect_bloco(TouchHint.Lado.ESQUERDA), Rect2(14.0, 600.0, 152.0, 120.0), "bloco esquerdo x[14,166] y[600,720]")
	assert_eq(h.rect_bloco(TouchHint.Lado.DIREITA), Rect2(194.0, 600.0, 152.0, 120.0), "bloco direito x[194,346] y[600,720]")
	assert_eq(h.rect_linha().position.x, 180.0, "linha divisoria em x = 180")
	assert_eq(h.rect_linha().end.y, 800.0, "linha vai ate a base")


func test_c835_dica_respeita_safe_top_e_fica_dentro_de_360x640() -> void:
	var h := _nova_dica(false)
	var safe := Rect2(0.0, 48.0, 360.0, 592.0)
	h.aplicar_layout(PEQUENA, safe)
	assert_eq(h.rect_linha().position.y, safe.position.y + 64.0, "linha desce o s_top da safe area")
	var tela := Rect2(Vector2.ZERO, PEQUENA)
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA, TouchHint.Lado.CENTRO]:
		var r: Rect2 = h.rect_bloco(lado)
		assert_true(tela.encloses(r), "bloco %s dentro de 360x640" % r)
		assert_gte(r.position.y, safe.position.y, "bloco %s abaixo do topo da safe area" % r)
	assert_false(h.rect_bloco(TouchHint.Lado.ESQUERDA).intersects(h.rect_bloco(TouchHint.Lado.DIREITA)), "blocos laterais nao se sobrepoem")


func _rect_hud(c: Control) -> Rect2:
	return Rect2(c.offset_left, c.offset_top, c.offset_right - c.offset_left, c.offset_bottom - c.offset_top)


func test_c175_blocos_nao_cobrem_placar_nem_hud_nos_dois_tamanhos() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	await wait_process_frames(2)
	for tam in [PEQUENA, GRANDE]:
		stage.apply_layout(tam, Rect2(Vector2.ZERO, tam))
		var hud: Array = [_rect_hud(stage.pointslabel), _rect_hud(stage.playbutton)]
		for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA]:
			var bloco: Rect2 = stage.touch_hint.rect_bloco(lado)
			assert_gt(bloco.size.x, 0.0, "bloco com area em %s" % tam)
			for r in hud:
				assert_false(bloco.intersects(r), "bloco %s nao intersecta o HUD %s em %s" % [bloco, r, tam])
		var placar: Rect2 = _rect_hud(stage.pointslabel)
		assert_gte(stage.touch_hint.rect_linha().position.y, placar.end.y + 2.0, "linha comeca abaixo do placar")


func test_c176_textos_de_cada_modo_cabem_no_bloco_com_a_fonte_real() -> void:
	for modo in [TouchMode.Modo.B]:
		for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA]:
			for t in TouchHint.textos_bloco(modo, lado):
				assert_lte(TouchHint.largura_texto(t), BLOCO_LARGURA_MAX, "'%s' cabe em 152 px" % t)
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(false)
	var centro: float = h.rect_bloco(TouchHint.Lado.CENTRO).size.x
	for t in TouchHint.textos_bloco(TouchMode.Modo.A, TouchHint.Lado.CENTRO):
		assert_lte(TouchHint.largura_texto(t), centro, "'%s' cabe no bloco central" % t)
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA, TouchHint.Lado.CENTRO]:
		var largura: float = h.rect_bloco(lado).size.x
		for filho in h._bloco_de(lado).get_children():
			if filho is Label and filho.text != "":
				assert_lte((filho as Label).get_minimum_size().x, largura, "label '%s' cabe no bloco" % filho.text)


func _todos_os_textos(h: TouchHint) -> Array[String]:
	var out: Array[String] = []
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA, TouchHint.Lado.CENTRO]:
		out.append_array(h.textos_atuais(lado))
	return out


func test_c415_modo_a_mostra_o_texto_curto_e_nao_desenha_zonas() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	assert_eq(h.textos_atuais(TouchHint.Lado.CENTRO), ["Toque: Flick", "arraste anda, flick pula"] as Array[String], "bloco central com o texto do modo A")
	assert_true(h.bloco_visivel(TouchHint.Lado.CENTRO), "bloco central visivel")
	assert_false(h.bloco_visivel(TouchHint.Lado.ESQUERDA), "sem bloco esquerdo")
	assert_false(h.bloco_visivel(TouchHint.Lado.DIREITA), "sem bloco direito")
	assert_false(h._linha.visible, "sem linha divisoria")
	assert_eq(h.rect_linha(), Rect2(), "modo A nao tem zona: retangulo da linha vazio")


func test_c416_modo_b_mostra_linha_em_x_180_e_blocos_com_texto_do_modo_b() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var h := _nova_dica(true)
	assert_eq(h.rect_linha().position.x, 180.0, "linha divisoria em x = 180")
	assert_true(h._linha.visible, "linha visivel")
	assert_eq(h.textos_atuais(TouchHint.Lado.ESQUERDA), ["anda", "segura aqui"], "bloco esquerdo com o texto do modo B")
	assert_eq(h.textos_atuais(TouchHint.Lado.DIREITA), ["pula", "toque aqui"], "bloco direito com o texto do modo B")
	assert_true(h.bloco_visivel(TouchHint.Lado.ESQUERDA) and h.bloco_visivel(TouchHint.Lado.DIREITA), "blocos laterais visiveis")
	assert_false(h.bloco_visivel(TouchHint.Lado.CENTRO), "sem bloco central")


func test_c417_padrao_sem_store_mostra_o_layout_do_modo_b() -> void:
	var h := _nova_dica(true)
	assert_eq(h.modo_exibido(), TouchMode.Modo.B, "store vazio exibe o modo B")
	assert_eq(h.textos_atuais(TouchHint.Lado.ESQUERDA), ["anda", "segura aqui"], "bloco esquerdo do B")
	assert_eq(h.textos_atuais(TouchHint.Lado.DIREITA), ["pula", "toque aqui"], "bloco direito do B")
	assert_false(h.bloco_visivel(TouchHint.Lado.CENTRO), "sem bloco central")


func test_c418_textos_renderizados_diferem_entre_os_modos_e_sem_o_esquema_velho() -> void:
	var vistos: Array = []
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var h := _nova_dica(true)
		var textos := _todos_os_textos(h)
		assert_false(textos.has("segura: anda"), "texto antigo 'segura: anda' ausente no modo %s" % TouchMode.nome(modo))
		var visiveis: Array[String] = []
		for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA, TouchHint.Lado.CENTRO]:
			if h.bloco_visivel(lado):
				visiveis.append_array(h.textos_atuais(lado))
		assert_false(vistos.has(visiveis), "modo %s renderiza textos diferentes dos outros" % TouchMode.nome(modo))
		vistos.append(visiveis)
	assert_eq(vistos.size(), 2, "2 modos, 2 conjuntos de textos")


func test_c524_dica_a_mostra_o_nome_e_o_texto_curto_no_centro() -> void:
	assert_eq(TouchHint.textos_bloco(TouchMode.Modo.A, TouchHint.Lado.CENTRO), ["Toque: Flick", "arraste anda, flick pula"] as Array[String], "textos_bloco A centro")
	assert_eq(TouchHint.textos_bloco(TouchMode.Modo.A, TouchHint.Lado.CENTRO)[0], TouchMode.rotulo(TouchMode.Modo.A), "1a linha vem de TouchMode.rotulo")
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	assert_eq(h.textos_atuais(TouchHint.Lado.CENTRO), ["Toque: Flick", "arraste anda, flick pula"] as Array[String], "textos_atuais no modo A")


func test_c525_textos_do_centro_cabem_no_bloco_com_a_fonte_real() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(false)
	var largura: float = h.rect_bloco(TouchHint.Lado.CENTRO).size.x
	assert_eq(largura, 332.0, "bloco central tem 332 px")
	for t in TouchHint.textos_bloco(TouchMode.Modo.A, TouchHint.Lado.CENTRO):
		assert_lte(TouchHint.largura_texto(t), largura, "'%s' cabe no bloco central" % t)
	for filho in h._bloco_de(TouchHint.Lado.CENTRO).get_children():
		if filho is Label:
			assert_lte((filho as Label).get_minimum_size().x, largura, "label '%s' cabe no bloco" % filho.text)


func test_c526_dica_b_laterais_sem_nome_e_dentro_de_152_px() -> void:
	assert_eq(TouchHint.textos_bloco(TouchMode.Modo.B, TouchHint.Lado.ESQUERDA), ["anda", "segura aqui"] as Array[String], "esquerda do B")
	assert_eq(TouchHint.textos_bloco(TouchMode.Modo.B, TouchHint.Lado.DIREITA), ["pula", "toque aqui"] as Array[String], "direita do B")
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA]:
		for t in TouchHint.textos_bloco(TouchMode.Modo.B, lado):
			assert_false(t.contains("Toque:") or t.contains("Joy") or t.contains("Flick"), "'%s' sem nome de modo" % t)
			assert_lte(TouchHint.largura_texto(t), BLOCO_LARGURA_MAX, "'%s' cabe em 152 px" % t)


func test_c527_troca_a_b_a_reescreve_os_textos_e_rearma_a_dica() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	Global.dica_toque_mostrada = true
	Global.set_touch_mode(TouchMode.Modo.B, false)
	assert_false(Global.dica_toque_mostrada, "A->B rearma a dica")
	assert_eq(h.textos_atuais(TouchHint.Lado.ESQUERDA), ["anda", "segura aqui"] as Array[String], "B: esquerda sem nome")
	assert_eq(h.textos_atuais(TouchHint.Lado.DIREITA), ["pula", "toque aqui"] as Array[String], "B: direita sem nome")
	Global.dica_toque_mostrada = true
	Global.set_touch_mode(TouchMode.Modo.A, false)
	assert_false(Global.dica_toque_mostrada, "B->A rearma a dica")
	assert_eq(h.textos_atuais(TouchHint.Lado.CENTRO), ["Toque: Flick", "arraste anda, flick pula"] as Array[String], "A volta com o nome no centro")


func test_c528_modo_fora_da_faixa_nao_tem_bloco_e_o_nome_cai_no_padrao() -> void:
	assert_true(TouchHint.textos_bloco(2, TouchHint.Lado.CENTRO).is_empty(), "textos_bloco(2, CENTRO) vazio")
	assert_eq(TouchMode.rotulo(2), "Toque: Joy invisivel", "rotulo fora da faixa cai no padrao")


func test_c481_b_mostra_dois_blocos_laterais_e_linha_sem_central() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var h := _nova_dica(true)
	assert_true(h.bloco_visivel(TouchHint.Lado.ESQUERDA), "bloco esquerdo visivel no B")
	assert_true(h.bloco_visivel(TouchHint.Lado.DIREITA), "bloco direito visivel no B")
	assert_false(h.bloco_visivel(TouchHint.Lado.CENTRO), "sem bloco central no B")
	assert_true(h._linha.visible, "linha divisoria visivel no B")
	assert_eq(h.rect_linha().position.x, 180.0, "linha divisoria em x = 180 no B")


func test_c482_a_mostra_so_o_central_e_rect_linha_vazio() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	assert_true(h.bloco_visivel(TouchHint.Lado.CENTRO), "bloco central visivel no A")
	assert_false(h.bloco_visivel(TouchHint.Lado.ESQUERDA), "sem bloco esquerdo no A")
	assert_false(h.bloco_visivel(TouchHint.Lado.DIREITA), "sem bloco direito no A")
	assert_eq(h.rect_linha(), Rect2(), "modo A: rect_linha() vazio")


func test_c483_cada_texto_cabe_na_largura_do_seu_bloco() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var h := _nova_dica(false)
	assert_eq(h.rect_bloco(TouchHint.Lado.ESQUERDA).size.x, 152.0, "bloco lateral esquerdo tem 152 px")
	assert_eq(h.rect_bloco(TouchHint.Lado.DIREITA).size.x, 152.0, "bloco lateral direito tem 152 px")
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA]:
		for t in h.textos_atuais(lado):
			assert_lte(TouchHint.largura_texto(t), 152.0, "'%s' cabe no bloco lateral" % t)
	Global.set_touch_mode(TouchMode.Modo.A, false)
	h = _nova_dica(false)
	assert_eq(h.rect_bloco(TouchHint.Lado.CENTRO).size.x, 332.0, "bloco central tem 332 px")
	for t in h.textos_atuais(TouchHint.Lado.CENTRO):
		assert_lte(TouchHint.largura_texto(t), 332.0, "'%s' cabe no bloco central" % t)


func test_c484_padrao_mostra_layout_do_b_e_troca_de_modo_rearma_a_dica() -> void:
	assert_eq(TouchMode.padrao(), TouchMode.Modo.B, "padrao do store vazio e o modo B")
	var h := _nova_dica(true)
	assert_eq(h.modo_exibido(), TouchMode.Modo.B, "padrao exibe o modo B")
	assert_false(h.bloco_visivel(TouchHint.Lado.CENTRO), "padrao: sem bloco central")
	Global.iniciado = true
	await wait_process_frames(2)
	h._input(_toque())
	await wait_seconds(0.6)
	assert_true(Global.dica_toque_mostrada, "pre-condicao: flag marcada apos a dica")
	Global.set_touch_mode(TouchMode.Modo.A, false)
	assert_false(Global.dica_toque_mostrada, "troca de modo rearma a dica")
	assert_eq(h.modo_exibido(), TouchMode.Modo.A, "dica passa a exibir o modo A")


func test_c420_fade_preservado_nos_2_modos() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		Global.dica_toque_mostrada = false
		Global.iniciado = true
		var h := _nova_dica(true)
		await wait_process_frames(2)
		assert_true(h.visible, "modo %s: dica visivel" % TouchMode.nome(modo))
		h._input(_toque())
		await wait_seconds(0.15)
		assert_true(h.visible, "modo %s: durante o fade segue visivel" % TouchMode.nome(modo))
		assert_lt(h.get_child(0).modulate.a, 1.0, "modo %s: alpha decresce" % TouchMode.nome(modo))
		await wait_seconds(0.4)
		assert_false(h.visible, "modo %s: apos o fade a dica fica oculta" % TouchMode.nome(modo))
		h.free()


func test_c420_trocar_o_modo_rearma_a_dica_ja_mostrada() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	h._input(_toque())
	await wait_seconds(0.6)
	assert_false(h.visible, "pre-condicao: dica oculta apos o fade")
	assert_true(Global.dica_toque_mostrada, "pre-condicao: flag marcada")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	assert_false(Global.dica_toque_mostrada, "trocar o modo rearma a flag")
	await wait_process_frames(2)
	assert_true(h.visible, "a dica reaparece na partida em curso")
	assert_eq(h.textos_atuais(TouchHint.Lado.ESQUERDA), TouchHint.TEXTOS_B_ESQ, "reaparece com o texto do modo novo")


func test_corr_hint_desconecta_o_sinal_ao_sair_da_arvore() -> void:
	var h := _nova_dica(false)
	assert_true(Global.touch_mode_changed.is_connected(h._ao_trocar_modo), "pre-condicao: conectado na arvore")
	remove_child(h)
	assert_false(Global.touch_mode_changed.is_connected(h._ao_trocar_modo), "fora da arvore: sinal desconectado")
	add_child(h)
	assert_true(Global.touch_mode_changed.is_connected(h._ao_trocar_modo), "de volta na arvore: reconectado uma vez")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	assert_eq(h.modo_exibido(), TouchMode.Modo.B, "reconectado: segue a troca de modo")


func test_corr_hint_volta_a_arvore_com_o_modo_trocado_enquanto_fora() -> void:
	var h := _nova_dica(false)
	assert_eq(h.modo_exibido(), TouchMode.padrao(), "pre-condicao: modo padrao exibido")
	var novo: int = TouchMode.Modo.A
	Global.dica_toque_mostrada = true
	remove_child(h)
	Global.set_touch_mode(novo, false)
	assert_eq(h.modo_exibido(), TouchMode.padrao(), "fora da arvore: a dica nao ouve a troca")
	add_child(h)
	assert_eq(h.modo_exibido(), novo, "de volta na arvore: alcanca o modo trocado enquanto fora")
	assert_eq(h.textos_atuais(TouchHint.Lado.CENTRO), TouchHint.textos_bloco(novo, TouchHint.Lado.CENTRO), "texto do modo novo")
	assert_false(Global.dica_toque_mostrada, "a dica e rearmada como o sinal ao vivo faria")


func _texturas(bloco: Control) -> Array:
	var out: Array = []
	for filho in bloco.get_children():
		if filho is TextureRect:
			out.append(filho)
	return out


func test_c1194_modo_a_so_bloco_central_sem_setas_e_sem_linha() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var h := _nova_dica(true)
	assert_true(h.bloco_visivel(TouchHint.Lado.CENTRO), "A: bloco central visivel")
	assert_false(h.bloco_visivel(TouchHint.Lado.ESQUERDA), "A: sem bloco esquerdo (sem seta)")
	assert_false(h.bloco_visivel(TouchHint.Lado.DIREITA), "A: sem bloco direito (sem seta)")
	assert_eq(_texturas(h._bloco_de(TouchHint.Lado.CENTRO)).size(), 0, "A: o bloco central nao tem seta")
	assert_false(h._linha.visible, "A: linha divisoria oculta")
	assert_eq(h.rect_linha(), Rect2(), "A: rect_linha() vazio (Rect2())")


func test_c1195_modo_b_linha_em_x_180_com_largura_e_dois_blocos_laterais() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var h := _nova_dica(true)
	assert_eq(h.rect_linha().position.x, 180.0, "B: linha em x = 180 (handoff 8.2)")
	assert_eq(h.rect_linha().size.x, 2.0, "B: linha com 2 px de largura")
	assert_eq(h._linha.position.x, 180.0, "B: o no da linha esta em x = 180")
	assert_true(h._linha.visible, "B: linha visivel")
	assert_true(h.bloco_visivel(TouchHint.Lado.ESQUERDA), "B: bloco esquerdo visivel")
	assert_true(h.bloco_visivel(TouchHint.Lado.DIREITA), "B: bloco direito visivel")
	assert_false(h.bloco_visivel(TouchHint.Lado.CENTRO), "B: sem bloco central")


func test_c1196_fade_de_0_3_s_so_emite_ocultada_ao_terminar() -> void:
	assert_eq(TouchHint.FADE_S, 0.3, "o fade dura 0.3 s")
	var h := _nova_dica(true)
	Global.iniciado = true
	await wait_process_frames(2)
	assert_true(h.visible, "pre-condicao: dica visivel")
	watch_signals(h)
	h._input(_toque())
	await wait_seconds(0.1)
	assert_signal_not_emitted(h, "ocultada", "durante o fade a dica ainda nao emitiu ocultada")
	assert_true(h.visible, "durante o fade segue visivel")
	await wait_seconds(0.5)
	assert_signal_emit_count(h, "ocultada", 1, "terminado o fade ocultada e emitida 1x")
	assert_false(h.visible, "terminado o fade a dica fica oculta")


func test_c1197_layout_dentro_da_safe_area_em_360x640_e_360x800() -> void:
	for tam in [PEQUENA, GRANDE]:
		var safe := Rect2(0.0, 24.0, tam.x, tam.y - 24.0 - 16.0)
		var h := _nova_dica(false)
		h.aplicar_layout(tam, safe)
		for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA, TouchHint.Lado.CENTRO]:
			var r: Rect2 = h.rect_bloco(lado)
			assert_true(safe.encloses(r), "bloco %s dentro da safe area %s em %s" % [r, safe, tam])
		var linha: Rect2 = h.rect_linha()
		assert_true(safe.encloses(linha), "linha %s dentro da safe area %s em %s" % [linha, safe, tam])


func test_c1198_sem_desenho_por_codigo_e_nenhum_no_recebe_entrada() -> void:
	var f := FileAccess.open("res://scenes/TouchHint.gd", FileAccess.READ)
	assert_not_null(f, "TouchHint.gd legivel")
	var fonte := f.get_as_text()
	f.close()
	assert_false(fonte.contains("draw_polyline"), "sem draw_polyline")
	assert_false(fonte.contains("_desenhar_seta"), "sem _desenhar_seta")
	assert_false(fonte.contains("_desenhar_linha"), "sem _desenhar_linha")
	var h := _nova_dica(true)
	var todos := _controles(h)
	assert_gt(todos.size(), 6, "a dica monta linha, blocos, setas e textos")
	for c in todos:
		var ctl := c as Control
		assert_eq(ctl.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s ignora o mouse" % ctl.get_class())
		assert_eq(ctl.focus_mode, Control.FOCUS_NONE, "%s sem foco" % ctl.get_class())


func test_c1199_seta_direita_e_a_mesma_textura_da_esquerda_com_flip_h() -> void:
	var h := _nova_dica(false)
	var esq := _texturas(h._bloco_de(TouchHint.Lado.ESQUERDA))
	var dir := _texturas(h._bloco_de(TouchHint.Lado.DIREITA))
	assert_eq(esq.size(), 1, "uma seta no bloco esquerdo")
	assert_eq(dir.size(), 1, "uma seta no bloco direito")
	var seta_e: TextureRect = esq[0]
	var seta_d: TextureRect = dir[0]
	assert_not_null(seta_e.texture, "a seta tem textura")
	assert_same(seta_d.texture, seta_e.texture, "as duas setas usam o mesmo Texture2D")
	assert_false(seta_e.flip_h, "seta esquerda sem flip_h")
	assert_true(seta_d.flip_h, "seta direita com flip_h")
	assert_eq(seta_e.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "seta esquerda com filtro Nearest")
	assert_eq(seta_d.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "seta direita com filtro Nearest")


func test_c1200_linha_repete_o_tile_cobrindo_a_altura_do_rect_linha() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var h := _nova_dica(false)
	assert_true(h._linha is TextureRect, "a linha e uma TextureRect")
	var linha := h._linha as TextureRect
	assert_eq(linha.stretch_mode, TextureRect.STRETCH_TILE, "a linha repete o tile (stretch tile)")
	assert_eq(linha.texture_repeat, CanvasItem.TEXTURE_REPEAT_ENABLED, "repeat ligado")
	assert_eq(linha.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "filtro Nearest")
	assert_gte(linha.size.y, h.rect_linha().size.y, "a linha cobre a altura de rect_linha()")
	assert_eq(linha.size.x, 2.0, "a linha tem 2 px de largura")
	assert_eq(linha.texture.get_height(), 8, "tile de 8 px (traco 4 + vazio 4)")


func test_c177_dica_visivel_nao_muda_a_classificacao_do_toque() -> void:
	var sem := await _classificar_tap(false)
	var com := await _classificar_tap(true)
	assert_eq(sem.size(), 3, "o tap gera as 3 acoes lidas apos o press")
	assert_true(sem.has(true), "o toque aciona alguma acao sem a dica")
	assert_eq(com, sem, "mesmo toque, mesmas acoes com a dica visivel")


func _classificar_tap(com_dica: bool) -> Array:
	Global.iniciado = true
	Global.dica_toque_mostrada = false
	var t: Array = [0]
	var c := TouchControls.new()
	c.relogio = func() -> int: return t[0]
	c.largura_visivel_fixa = 360.0
	var ator := FakePlayer.new()
	c.player = ator
	add_child_autofree(ator)
	add_child_autofree(c)
	var h: TouchHint = null
	if com_dica:
		h = _nova_dica(true)
		await wait_process_frames(2)
		assert_true(h.visible, "pre-condicao: dica visivel")
	var e := _toque(true)
	e.position = Vector2(320.0, 400.0)
	c._input(e)
	var visto: Array = []
	for acao in ["ui_left", "ui_right", "jump"]:
		visto.append(Input.is_action_pressed(acao))
	t[0] = 50
	c._input(_toque(false))
	for acao in ["ui_left", "ui_right", "jump"]:
		Input.action_release(acao)
	if h != null:
		h._input(e)
	return visto
