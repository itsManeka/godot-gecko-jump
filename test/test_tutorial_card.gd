extends GutTest

# Card do tutorial (TutorialCard): medidas do handoff 12.2 (valores literais da tabela, nao da formula do codigo),
# texto dentro de 148 px medido com a fonte real, variantes toque x teclado, amostras e legenda (12.3), botao Pular
# (aciona ao soltar dentro; 12.4) e reabertura modal com Voltar (12.5).
const PEQUENA := Vector2(360.0, 640.0)
const GRANDE := Vector2(360.0, 800.0)

var _pulou: int = 0
var _voltou: int = 0


func before_each() -> void:
	_pulou = 0
	_voltou = 0


func _novo(
	variante: int = TutorialCard.Variante.TOQUE,
	modo: int = TutorialCard.Modo.PARTIDA,
	tamanho: Vector2 = PEQUENA,
	s_top: float = 0.0
) -> TutorialCard:
	var c := TutorialCard.new()
	add_child_autofree(c)
	c.aplicar_layout(tamanho, Rect2(0.0, s_top, tamanho.x, tamanho.y - s_top))
	c.pular.connect(func() -> void: _pulou += 1)
	c.voltar.connect(func() -> void: _voltou += 1)
	c.abrir(variante, modo)
	return c


func _toque(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = index
	return e


func _arrasto(pos: Vector2, index: int = 0) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = index
	return e


func _clique(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.pressed = pressed
	e.button_index = MOUSE_BUTTON_LEFT
	return e


func _tecla(keycode: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.pressed = true
	return e


func _labels(no: Node) -> Array[Label]:
	var out: Array[Label] = []
	for filho in no.get_children():
		if filho is Label:
			out.append(filho)
		out.append_array(_labels(filho))
	return out


func _textos(c: TutorialCard) -> Array[String]:
	var out: Array[String] = []
	for l in _labels(c):
		out.append(l.text)
	return out


func _controles(no: Node) -> Array[Control]:
	var out: Array[Control] = []
	for filho in no.get_children():
		if filho is Control:
			out.append(filho)
		out.append_array(_controles(filho))
	return out


func test_c195_fundo_do_card_328x444_termina_em_y_520_nas_duas_alturas() -> void:
	# Teclado: 1 linha de controle; f561 T9: mini-sprites 1x (gecko 64, plataforma 96x40) crescem o card em 100 px
	for tamanho in [PEQUENA, GRANDE]:
		var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.PARTIDA, tamanho)
		var r := c.rect_fundo()
		assert_eq(r, Rect2(16, 76, 328, 444), "fundo x[16,344] y[76,520] em %s" % [tamanho])
		assert_eq(r.end.y, 520.0, "termina em y = 520")


func test_c195_toque_cresce_34_px_por_linha_de_controle_extra() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE)
		assert_eq(c.rect_fundo(), Rect2(16, 76, 328, 512), "3 linhas de controle: termina em y = 588")
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c195_s_top_soma_ao_y_do_card_e_do_botao() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.PARTIDA, PEQUENA, 40.0)
	assert_eq(c.rect_fundo(), Rect2(16, 116, 328, 444), "fundo desce s_top")
	assert_eq(c.rect_pular(), Rect2(216, 128, 112, 48), "Pular desce s_top")
	var fundo := c.find_child("Fundo", true, false) as Control
	assert_eq(fundo.global_position.y, 116.0, "o no desenhado desce s_top")


func test_c196_rect_pular_bate_com_o_handoff() -> void:
	var c := _novo()
	var r := c.rect_pular()
	assert_eq(r.position.x, 216.0, "x inicial")
	assert_eq(r.end.x, 328.0, "x final")
	assert_eq(r.position.y, 88.0, "y inicial")
	assert_eq(r.end.y, 136.0, "y final")


func test_c835_zona_do_botao_pular_e_216_88_112_48_e_card_dentro_de_360x640() -> void:
	var c := _novo(TutorialCard.Variante.TOQUE)
	assert_eq(c.rect_pular(), Rect2(216, 88, 112, 48), "zona do Pular em 360x640")
	assert_true(Rect2(Vector2.ZERO, PEQUENA).encloses(c.rect_fundo()), "fundo %s dentro de 360x640" % c.rect_fundo())
	var s := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA, PEQUENA, 48.0)
	assert_eq(s.rect_pular().position.y, 88.0 + 48.0, "Pular respeita safe.position.y")
	assert_eq(s.rect_fundo().position.y, 76.0 + 48.0, "fundo respeita safe.position.y")


func test_c197_nenhuma_linha_de_texto_estoura_296_px_nas_duas_variantes() -> void:
	for variante in [TutorialCard.Variante.TOQUE, TutorialCard.Variante.TECLADO]:
		var c := _novo(variante)
		var textos := _labels(c)
		assert_gt(textos.size(), 10, "o card tem as linhas esperadas")
		for l in textos:
			var largura := TutorialCard.largura_texto(l.text)
			assert_lte(largura, l.size.x, "'%s' cabe na caixa de %s px" % [l.text, l.size.x])
			assert_lte(l.size.x, 296.0, "caixa de '%s' dentro da area de 296" % l.text)
			assert_lte(l.position.x + l.size.x, 328.0, "caixa de '%s' (texto %s px, pos %s, size %s) termina em x <= 328" % [l.text, largura, l.position, l.size])


func test_c198_variante_teclado_mostra_setas_e_espaco() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO)
	assert_eq(c.variante(), TutorialCard.Variante.TECLADO, "variante guardada")
	assert_true(_textos(c).has("Setas e espaco"), "teclado mostra 'Setas e espaco'")
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		for texto in TutorialCard.linhas_controle_toque(modo):
			assert_false(_textos(c).has(texto), "teclado nao mostra o texto de toque '%s'" % texto)
	for texto in _textos(c):
		assert_false(texto.begins_with("Toque:"), "teclado nao mostra o nome do modo: '%s'" % texto)
		assert_false(texto.contains("Flick") or texto.contains("Joy"), "teclado nao cita nome de modo: '%s'" % texto)


func _texto_controle(c: TutorialCard) -> Array[String]:
	var out: Array[String] = []
	for nome in ["Controle", "Controle1", "Controle2"]:
		var l := c.find_child(nome, true, false) as Label
		if l.visible:
			out.append(l.text)
	return out


func test_c419_variante_toque_mostra_o_texto_do_modo_e_so_ele() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE)
		assert_eq(c.variante(), TutorialCard.Variante.TOQUE, "variante guardada")
		assert_eq(_texto_controle(c), TutorialCard.linhas_controle_toque(modo), "modo %s mostra as linhas dele" % TouchMode.nome(modo))
		var outro: int = TouchMode.Modo.B if modo == TouchMode.Modo.A else TouchMode.Modo.A
		for texto in TutorialCard.linhas_controle_toque(outro):
			assert_false(_textos(c).has(texto), "modo %s nao mostra '%s' do outro" % [TouchMode.nome(modo), texto])
		assert_false(_textos(c).has("Setas e espaco"), "toque nao mostra o texto de teclado")
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c476_texto_de_controle_de_a_difere_do_de_b_e_nenhum_e_vazio() -> void:
	var a := TutorialCard.linhas_controle_toque(TouchMode.Modo.A)
	var b := TutorialCard.linhas_controle_toque(TouchMode.Modo.B)
	assert_gt(a.size(), 0, "A tem texto")
	assert_gt(b.size(), 0, "B tem texto")
	assert_ne(a, b, "A difere de B")
	for linha in a + b:
		assert_ne(linha.strip_edges(), "", "linha de controle nao vazia")


func test_c477_cada_linha_de_controle_cabe_em_296_px_nos_dois_modos() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		for linha in TutorialCard.linhas_controle_toque(modo):
			assert_lte(TutorialCard.largura_texto(linha), TutorialCard.LARGURA_CONTEUDO, "'%s' cabe em 296 px" % linha)


func test_c520_primeira_linha_do_card_e_o_rotulo_do_modo() -> void:
	assert_eq(TutorialCard.linhas_controle_toque(TouchMode.Modo.A)[0], "Toque: Flick", "A: 1a linha = rotulo")
	assert_eq(TutorialCard.linhas_controle_toque(TouchMode.Modo.B)[0], "Toque: Joy invisivel", "B: 1a linha = rotulo")
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		assert_eq(TutorialCard.linhas_controle_toque(modo)[0], TouchMode.rotulo(modo), "fonte unica TouchMode.rotulo")
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE)
		assert_eq((c.find_child("Controle", true, false) as Label).text, TouchMode.rotulo(modo), "Controle renderiza o rotulo")
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c521_card_tem_no_maximo_3_linhas_e_renderiza_exatamente_elas() -> void:
	assert_eq(TutorialCard.LINHAS_CONTROLE_MAX, 3, "teto de 3 linhas")
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		var linhas := TutorialCard.linhas_controle_toque(modo)
		assert_lte(linhas.size(), TutorialCard.LINHAS_CONTROLE_MAX, "modo %s cabe no teto" % TouchMode.nome(modo))
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE)
		assert_eq(_texto_controle(c), linhas, "card renderiza exatamente as linhas do modo %s" % TouchMode.nome(modo))
		assert_eq(_texto_controle(c).size(), linhas.size(), "Controle, Controle1, Controle2 visiveis")
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c522_toda_linha_com_o_nome_cabe_em_296_px_e_o_fundo_segue_em_360x640() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		for linha in TutorialCard.linhas_controle_toque(modo):
			assert_lte(TutorialCard.largura_texto(linha), 296.0, "'%s' cabe em 296 px" % linha)
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE)
		assert_true(Rect2(0.0, 0.0, 360.0, 640.0).encloses(c.rect_fundo()), "fundo %s dentro de 360x640 com 3 linhas" % c.rect_fundo())
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c523_b_nao_mostra_zonas_invisiveis_e_a_mantem_sensibilidade() -> void:
	var a := TutorialCard.linhas_controle_toque(TouchMode.Modo.A)
	var b := TutorialCard.linhas_controle_toque(TouchMode.Modo.B)
	assert_eq(a, ["Toque: Flick", "Arraste anda, flick pula", "Sensibilidade: Opcoes"] as Array[String], "linhas do A")
	assert_eq(b, ["Toque: Joy invisivel", "Esquerda segura: anda", "Direita toca: pula"] as Array[String], "linhas do B")
	assert_false(b.has("Zonas invisiveis"), "B sem 'Zonas invisiveis'")
	assert_true(a.has("Sensibilidade: Opcoes"), "A mantem a Sensibilidade")


func test_c528_modo_fora_da_faixa_cai_no_rotulo_do_padrao_no_card() -> void:
	assert_eq(TutorialCard.linhas_controle_toque(2)[0], "Toque: Joy invisivel", "valor 2 cai em B")
	assert_eq(TutorialCard.linhas_controle_toque(99)[0], TouchMode.rotulo(TouchMode.padrao()), "valor 99 cai no padrao")


func test_c478_fundo_dentro_de_360_x_altura_util_com_safe_area_topo() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		for tamanho in [PEQUENA, GRANDE]:
			var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA, tamanho, 48.0)
			var util := Rect2(0.0, 0.0, tamanho.x, tamanho.y)
			assert_true(util.encloses(c.rect_fundo()), "fundo %s dentro de %s no modo %s" % [c.rect_fundo(), util, TouchMode.nome(modo)])
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c479_modo_forcado_altera_o_texto_e_valor_fora_da_faixa_cai_em_b() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	assert_eq(_texto_controle(_novo()), TutorialCard.linhas_controle_toque(TouchMode.Modo.A), "A forcado")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	assert_eq(_texto_controle(_novo()), TutorialCard.linhas_controle_toque(TouchMode.Modo.B), "B forcado")
	Global.set_touch_mode(99, false)
	assert_eq(_texto_controle(_novo()), TutorialCard.linhas_controle_toque(TouchMode.Modo.B), "fora da faixa cai em B")
	assert_eq(TutorialCard.linhas_controle_toque(2), TutorialCard.linhas_controle_toque(TouchMode.Modo.B), "valor 2 cai em B")
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c480_pular_nao_intersecta_as_linhas_de_controle() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var c := _novo()
		for nome in ["Controle", "Controle1", "Controle2"]:
			var l := c.find_child(nome, true, false) as Label
			var r := Rect2(l.position + Vector2(0.0, c.rect_fundo().position.y - 76.0), l.size)
			assert_false(c.rect_pular().intersects(r), "Pular fora da linha %s no modo %s" % [nome, TouchMode.nome(modo)])
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c199_amostras_diferem_por_marca_e_rotulo_nao_so_por_cor() -> void:
	var c := _novo()
	assert_eq((c.find_child("Amostra0Marca", true, false) as Label).text, "=", "marca da amostra igual")
	assert_eq((c.find_child("Amostra1Marca", true, false) as Label).text, "X", "marca da amostra diferente")
	assert_eq((c.find_child("Amostra0Rotulo", true, false) as Label).text, "igual", "rotulo igual")
	assert_eq((c.find_child("Amostra1Rotulo", true, false) as Label).text, "diferente", "rotulo diferente")
	for i in 2:
		var g := c.find_child("Amostra%dGecko" % i, true, false) as TextureRect
		var atlas := g.texture as AtlasTexture
		assert_not_null(atlas, "gecko %d e AtlasTexture" % i)
		assert_eq(atlas.region, Rect2(0, 0, 64, 64), "gecko %d: frame 64x64 da folha" % i)
		assert_eq(atlas.atlas.resource_path, "res://assets/gecko-amarelo.png", "gecko %d amarelo" % i)
		assert_eq(g.size, Vector2(64, 64), "gecko %d em escala 1x" % i)
	assert_eq((c.find_child("Amostra0Plataforma", true, false) as TextureRect).texture.resource_path, "res://assets/plataforma-amarelo.png", "plataforma igual amarela")
	assert_eq((c.find_child("Amostra1Plataforma", true, false) as TextureRect).texture.resource_path, "res://assets/plataforma-azul.png", "plataforma diferente azul")


func _imagem_legenda(c: TutorialCard, i: int) -> Image:
	return ((c.find_child("Legenda%dQuadro" % i, true, false) as TextureRect).texture as Texture2D).get_image()


func test_c1189_quatro_legendas_com_textura_distinta_e_o_nome_da_propria_cor() -> void:
	var c := _novo()
	var nomes := ["amarelo", "verde", "azul", "vermelho"]
	for i in 4:
		assert_eq((c.find_child("Legenda%dNome" % i, true, false) as Label).text, nomes[i], "nome %d" % i)
		var q := c.find_child("Legenda%dQuadro" % i, true, false) as TextureRect
		assert_eq(q.texture.resource_path, "res://assets/plataforma-%s.png" % nomes[i], "textura %d = plataforma-%s" % [i, nomes[i]])
	for a in 4:
		for b in range(a + 1, 4):
			assert_true(_imagem_legenda(c, a).get_data() != _imagem_legenda(c, b).get_data(), "legendas %d e %d com imagem diferente" % [a, b])
	var q0 := c.find_child("Legenda0Quadro", true, false) as Control
	var q3 := c.find_child("Legenda3Quadro", true, false) as Control
	assert_eq(q0.position, Vector2(32, 344), "amarelo na 1a coluna, 1a linha")
	assert_eq(q3.position, Vector2(180, 408), "vermelho na 2a coluna, 2a linha")


func test_c1190_amostras_igual_e_diferente_com_gecko_amarelo_em_atlas_e_sinais_por_escrito() -> void:
	var c := _novo()
	assert_eq((c.find_child("Amostra0Marca", true, false) as Label).text, "=", "sinal da amostra igual")
	assert_eq((c.find_child("Amostra1Marca", true, false) as Label).text, "X", "sinal da amostra diferente")
	for i in 2:
		var atlas := (c.find_child("Amostra%dGecko" % i, true, false) as TextureRect).texture as AtlasTexture
		assert_not_null(atlas, "gecko %d e AtlasTexture" % i)
		assert_eq(atlas.region, Rect2(0, 0, 64, 64), "gecko %d: regiao 0,0,64,64" % i)
		assert_eq(atlas.atlas.resource_path, "res://assets/gecko-amarelo.png", "gecko %d da folha amarela" % i)


func test_c1191_plataforma_em_escala_1x_96x40_e_caixas_dentro_da_celula_e_do_fundo() -> void:
	for tamanho in [PEQUENA, GRANDE]:
		var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA, tamanho, 0.0)
		var fundo := c.rect_fundo()
		var plataformas: Array[TextureRect] = []
		for nome in ["Amostra0Plataforma", "Amostra1Plataforma", "Legenda0Quadro", "Legenda1Quadro", "Legenda2Quadro", "Legenda3Quadro"]:
			plataformas.append(c.find_child(nome, true, false) as TextureRect)
		for p in plataformas:
			assert_eq(p.get_class(), "TextureRect", "%s e TextureRect (nunca NinePatchRect)" % p.name)
			assert_eq(p.custom_minimum_size, Vector2(96, 40), "%s custom_minimum_size nativo" % p.name)
			assert_eq(p.size, Vector2(96, 40), "%s size nativo 96x40" % p.name)
			assert_eq(p.texture.get_size(), p.size, "%s imagem do tamanho da caixa (sem escala)" % p.name)
			assert_eq(p.scale, Vector2.ONE, "%s sem escala" % p.name)
		var filhos := (c.get_child(1) as Control).get_children()
		assert_gt(filhos.size(), 6, "[%s] o card monta painel, botao, amostras e legendas" % tamanho)
		for no in filhos:
			var ctrl := no as Control
			assert_true(fundo.encloses(ctrl.get_global_rect()), "[%s] %s %s dentro do fundo %s" % [tamanho, ctrl.name, ctrl.get_global_rect(), fundo])
			if ctrl.name == "Fundo" or ctrl.name == "Moldura" or ctrl.name == "Pular":
				continue
			assert_lte(ctrl.size.x, TutorialCard.LARGURA_CONTEUDO, "%s cabe em 296" % ctrl.name)
			assert_lte(ctrl.position.x + ctrl.size.x, TutorialCard.CONTEUDO_X + TutorialCard.LARGURA_CONTEUDO, "%s termina em x <= 328" % ctrl.name)
		for i in 4:
			var cx: float = TutorialCard.CELULAS_X[i % 2]
			var nome := c.find_child("Legenda%dNome" % i, true, false) as Label
			assert_lte(TutorialCard.largura_texto(nome.text), nome.size.x, "'%s' cabe na caixa do nome" % nome.text)
			assert_lte(nome.position.x + nome.size.x, cx + TutorialCard.CELULA_LARGURA, "nome %d dentro da celula de 148" % i)


func test_c1192_card_mais_alto_cabe_em_360x640_e_amostras_e_legendas_sao_textura() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA, PEQUENA, 24.0)
		var seguro := Rect2(0.0, 24.0, 360.0, 616.0)
		assert_true(seguro.encloses(c.rect_fundo()), "fundo %s dentro da safe area %s no modo %s" % [c.rect_fundo(), seguro, TouchMode.nome(modo)])
	Global.set_touch_mode(TouchMode.padrao(), false)
	var d := _novo()
	for nome in ["Amostra0Gecko", "Amostra1Gecko", "Amostra0Plataforma", "Amostra1Plataforma", "Legenda0Quadro", "Legenda1Quadro", "Legenda2Quadro", "Legenda3Quadro"]:
		var no := d.find_child(nome, true, false)
		assert_true(no is TextureRect, "%s e TextureRect" % nome)
		assert_false(no is Panel, "%s deixou de ser Panel" % nome)


func test_c1193_as_quatro_marcas_diferem_tambem_em_cinza() -> void:
	var c := _novo()
	var cinzas: Array[PackedByteArray] = []
	for i in 4:
		var img := _imagem_legenda(c, i)
		img.convert(Image.FORMAT_LA8)
		cinzas.append(img.get_data())
	for a in 4:
		for b in range(a + 1, 4):
			assert_true(cinzas[a] != cinzas[b], "legendas %d e %d diferem em cinza" % [a, b])


func test_c200_pular_so_aciona_ao_soltar_dentro_do_retangulo() -> void:
	var c := _novo()
	var dentro := Vector2(260, 112)
	assert_true(c.tratar_evento(_toque(dentro, true)), "pressionar dentro e do botao")
	assert_eq(_pulou, 0, "pressionar nao aciona")
	assert_true(c.tratar_evento(_toque(dentro, false)), "soltar dentro consome")
	assert_eq(_pulou, 1, "soltar dentro aciona uma vez")


func test_c200_soltar_fora_ou_arrastar_para_fora_nao_aciona() -> void:
	var c := _novo()
	var dentro := Vector2(260, 112)
	var fora := Vector2(40, 150)
	c.tratar_evento(_toque(dentro, true))
	c.tratar_evento(_toque(fora, false))
	assert_eq(_pulou, 0, "pressionar dentro e soltar fora nao aciona")
	c.tratar_evento(_toque(dentro, true))
	c.tratar_evento(_arrasto(fora))
	c.tratar_evento(_toque(fora, false))
	assert_eq(_pulou, 0, "arrastar para fora e soltar nao aciona")
	c.tratar_evento(_toque(fora, true))
	c.tratar_evento(_toque(dentro, false))
	assert_eq(_pulou, 0, "comecar fora e soltar dentro nao aciona")


func test_c200_clique_de_mouse_tem_a_mesma_regra_do_toque() -> void:
	var c := _novo()
	c.tratar_evento(_clique(Vector2(260, 112), true))
	c.tratar_evento(_clique(Vector2(260, 112), false))
	assert_eq(_pulou, 1, "clique solto dentro aciona")
	c.tratar_evento(_clique(Vector2(260, 112), true))
	c.tratar_evento(_clique(Vector2(10, 300), false))
	assert_eq(_pulou, 1, "clique solto fora nao aciona")


func test_c201_partida_devolve_false_para_toque_fora_de_pular() -> void:
	var c := _novo()
	var fora := Vector2(40, 150)
	assert_false(c.tratar_evento(_toque(fora, true)), "toque no resto do card atravessa")
	assert_false(c.tratar_evento(_toque(fora, false)), "soltar fora atravessa")
	assert_false(c.tratar_evento(_arrasto(fora)), "arrasto fora atravessa")
	assert_false(c.tratar_evento(_tecla(KEY_ENTER)), "tecla nao e do card na partida")


func test_c201_reabertura_consome_todo_toque_fora_do_botao() -> void:
	var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.REABERTURA)
	var fora := Vector2(40, 250)
	assert_true(c.tratar_evento(_toque(fora, true)), "pressionar fora e consumido")
	assert_true(c.tratar_evento(_toque(fora, false)), "soltar fora e consumido")
	assert_eq(_voltou, 0, "toque fora nao aciona Voltar")
	assert_true(c.tratar_evento(_toque(Vector2(260, 112), true)), "pressionar no botao e consumido")
	assert_true(c.tratar_evento(_toque(Vector2(260, 112), false)), "soltar no botao e consumido")
	assert_eq(_voltou, 1, "soltar dentro aciona Voltar")
	assert_eq(_pulou, 0, "reabertura nao emite pular")


func test_c201_pular_nao_e_focavel() -> void:
	var c := _novo()
	for ctrl in _controles(c):
		assert_eq(ctrl.focus_mode, Control.FOCUS_NONE, "%s fora da cadeia de foco" % ctrl.name)
		assert_eq(ctrl.mouse_filter, Control.MOUSE_FILTER_IGNORE, "%s sem area de toque propria" % ctrl.name)


func test_c202_reabertura_comeca_com_foco_em_voltar_marcado_com_seta() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	var rotulo := (c.find_child("Pular", true, false) as Control).get_child(0) as Label
	assert_eq(rotulo.text, "> Voltar", "marcador > antes do rotulo")
	assert_true((c.find_child("Moldura", true, false) as Control).visible, "moldura de foco visivel")
	assert_lte(TutorialCard.largura_texto(rotulo.text), 112.0, "'> Voltar' cabe no botao de 112 px")
	assert_eq(c.rect_pular(), Rect2(216, 88, 112, 48), "Voltar tem a medida do Pular")


func test_c202_partida_mostra_pular_sem_marcador_nem_moldura() -> void:
	var c := _novo()
	var rotulo := (c.find_child("Pular", true, false) as Control).get_child(0) as Label
	assert_eq(rotulo.text, "Pular", "rotulo Pular")
	assert_false((c.find_child("Moldura", true, false) as Control).visible, "sem moldura de foco")


func test_c202_ui_accept_aciona_voltar_com_tecla_real() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	assert_true(c.tratar_evento(_tecla(KEY_ENTER)), "Enter consumido")
	assert_eq(_voltou, 1, "ui_accept aciona voltar")
	assert_true(c.tratar_evento(_tecla(KEY_SPACE)), "Espaco (ui_accept) consumido")
	assert_eq(_voltou, 2, "Espaco tambem aciona voltar")


func test_c202_esc_e_p_voltam() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	assert_true(c.tratar_evento(_tecla(KEY_ESCAPE)), "Esc consumido")
	assert_true(c.tratar_evento(_tecla(KEY_P)), "P consumido")
	assert_eq(_voltou, 2, "Esc e P acionam voltar")


func test_card_fechado_nao_consome_nada_e_fechar_emite_fechado_apos_o_fade() -> void:
	var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.REABERTURA)
	watch_signals(c)
	c.fechar()
	assert_false(c.esta_aberto(), "fechar marca como fechado")
	assert_false(c.tratar_evento(_toque(Vector2(260, 112), true)), "fechado nao consome")
	await wait_seconds(TutorialCard.FADE_S + 0.2)
	assert_false(c.visible, "oculto depois do fade")
	assert_signal_emit_count(c, "fechado", 1)


func test_fechar_imediato_oculta_no_mesmo_frame() -> void:
	var c := _novo()
	c.fechar(true)
	assert_false(c.visible, "oculto sem fade")
	assert_false(c.esta_aberto(), "fechado")


# f561 T8: card no kit UI

# Combinacoes variante x modo x altura (TOQUE modos A e B, TECLADO)
func _combinacoes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for altura in [640.0, 800.0]:
		for modo in [TutorialCard.Modo.PARTIDA, TutorialCard.Modo.REABERTURA]:
			for toque_modo in [TouchMode.Modo.A, TouchMode.Modo.B, -1]:
				out.append({"altura": altura, "modo": modo, "toque_modo": toque_modo})
	return out


func _nome_combinacao(comb: Dictionary) -> String:
	var variante := "TECLADO" if int(comb["toque_modo"]) < 0 else "TOQUE-%s" % TouchMode.nome(int(comb["toque_modo"]))
	var modo := "REABERTURA" if int(comb["modo"]) == TutorialCard.Modo.REABERTURA else "PARTIDA"
	return "%s/%s/360x%d" % [variante, modo, int(comb["altura"])]


func test_c1182_texto_botao_e_painel_dentro_do_fundo_e_da_safe_area_em_todas_as_combinacoes() -> void:
	for comb in _combinacoes():
		var nome := _nome_combinacao(comb)
		var toque_modo := int(comb["toque_modo"])
		var variante := TutorialCard.Variante.TECLADO if toque_modo < 0 else TutorialCard.Variante.TOQUE
		if toque_modo >= 0:
			Global.set_touch_mode(toque_modo, false)
		var tamanho := Vector2(360.0, float(comb["altura"]))
		var s_top := 24.0
		var c := _novo(variante, int(comb["modo"]), tamanho, s_top)
		var seguro := Rect2(0.0, s_top, tamanho.x, tamanho.y - s_top)
		var fundo := c.rect_fundo()
		assert_true(seguro.encloses(fundo), "[%s] fundo %s dentro da safe area %s" % [nome, fundo, seguro])
		var painel := c.find_child("Fundo", true, false) as Control
		assert_true(fundo.encloses(painel.get_global_rect()), "[%s] painel %s dentro do fundo %s" % [nome, painel.get_global_rect(), fundo])
		var pular := c.find_child("Pular", true, false) as Control
		var folga := float(UiHelpers.kit().folga("botao"))
		assert_true(fundo.encloses(pular.get_global_rect().grow(folga)), "[%s] botao %s (com moldura) dentro do fundo %s" % [nome, pular.get_global_rect(), fundo])
		var textos_vistos := 0
		for l in _labels(c):
			if not l.is_visible_in_tree():
				continue
			textos_vistos += 1
			assert_true(fundo.encloses(l.get_global_rect()), "[%s] texto '%s' %s dentro do fundo %s" % [nome, l.text, l.get_global_rect(), fundo])
		assert_gt(textos_vistos, 0, "[%s] ao menos um texto visivel conferido" % nome)
	Global.set_touch_mode(TouchMode.padrao(), false)


func test_c1183_alvo_do_botao_tem_24x24_com_folga_de_2_px_e_mantem_a_medida() -> void:
	for comb in _combinacoes():
		var nome := _nome_combinacao(comb)
		var toque_modo := int(comb["toque_modo"])
		if toque_modo >= 0:
			Global.set_touch_mode(toque_modo, false)
		var tamanho := Vector2(360.0, float(comb["altura"]))
		var c := _novo(TutorialCard.Variante.TECLADO if toque_modo < 0 else TutorialCard.Variante.TOQUE, int(comb["modo"]), tamanho)
		var r := c.rect_pular()
		assert_eq(r, Rect2(216, 88, 112, 48), "[%s] BOTAO preservado (smoke clica em [272,112])" % nome)
		assert_true(r.has_point(Vector2(272, 112)), "[%s] clique do smoke cai no botao" % nome)
		assert_gte(r.size.x, 24.0, "[%s] alvo >= 24 de largura" % nome)
		assert_gte(r.size.y, 24.0, "[%s] alvo >= 24 de altura" % nome)
		var folga := minf(
			minf(r.position.x - c.rect_fundo().position.x, c.rect_fundo().end.x - r.end.x),
			minf(r.position.y - c.rect_fundo().position.y, c.rect_fundo().end.y - r.end.y)
		)
		assert_gte(folga, 2.0, "[%s] folga do botao ate a borda do painel >= 2 px (%s)" % [nome, folga])
	Global.set_touch_mode(TouchMode.padrao(), false)


func _estilos_do_botao(c: TutorialCard) -> Array[StyleBox]:
	var out: Array[StyleBox] = []
	for nome in ["Fundo", "Pular", "Moldura"]:
		out.append((c.find_child(nome, true, false) as Panel).get_theme_stylebox("panel"))
	return out


func test_c1184_botao_e_painel_usam_textura_do_kit_sem_stylebox_flat_verde() -> void:
	var c := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.REABERTURA)
	for estilo in _estilos_do_botao(c):
		assert_false(estilo is StyleBoxFlat, "fundo, botao e moldura sem StyleBoxFlat")
		assert_true(estilo is StyleBoxTexture, "fundo, botao e moldura em textura do kit")
	var fundo := c.find_child("Fundo", true, false) as Panel
	var kit := UiHelpers.kit()
	assert_eq((fundo.get_theme_stylebox("panel") as StyleBoxTexture).texture, kit.textura_peca("placa"), "painel do kit (placa)")
	var botao := c.find_child("Pular", true, false) as Panel
	assert_eq((botao.get_theme_stylebox("panel") as StyleBoxTexture).texture, kit.textura_peca("botao", "normal"), "estado normal")
	var moldura := c.find_child("Moldura", true, false) as Panel
	assert_eq((moldura.get_theme_stylebox("panel") as StyleBoxTexture).texture, kit.textura_peca("botao", "foco"), "estado foco")
	c.tratar_evento(_toque(Vector2(260, 112), true))
	assert_eq((botao.get_theme_stylebox("panel") as StyleBoxTexture).texture, kit.textura_peca("botao", "apertado"), "estado apertado")
	var fonte := FileAccess.get_file_as_string("res://scenes/TutorialCard.gd")
	for proibido in ["estilo_opcoes", "COR_BOTAO", "StyleBoxFlat"]:
		assert_false(fonte.contains(proibido), "TutorialCard.gd sem '%s' no botao/painel" % proibido)


func test_c1185_partida_nao_e_modal_e_reabertura_consome_e_fecha_por_ui_accept_e_pause() -> void:
	var p := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA)
	var fora := Vector2(40, 250)
	assert_false(p.tratar_evento(_toque(fora, true)), "partida: toque fora passa ao jogo")
	assert_false(p.tratar_evento(_toque(fora, false)), "partida: soltar fora passa ao jogo")
	assert_false(p.tratar_evento(_clique(fora, true)), "partida: clique fora passa ao jogo")
	assert_true(p.tratar_evento(_toque(Vector2(260, 112), true)), "partida: so o Pular recebe o toque")
	p.tratar_evento(_toque(Vector2(260, 112), false))
	assert_eq(_pulou, 1, "partida: Pular aciona")
	var r := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	assert_true(r.tratar_evento(_toque(fora, true)), "reabertura: toque fora consumido")
	assert_true(r.tratar_evento(_clique(fora, true)), "reabertura: clique fora consumido")
	assert_true(r.tratar_evento(_tecla(KEY_ENTER)), "reabertura: ui_accept consumido")
	assert_true(r.tratar_evento(_tecla(KEY_ESCAPE)), "reabertura: pause consumido")
	assert_eq(_voltou, 2, "reabertura: ui_accept e pause fecham")


func test_c1186_fade_leva_alpha_a_zero_em_fade_s_e_so_entao_emite_fechado() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	var raiz := c.get_child(1) as Control
	var fechou: Array[int] = [0]
	c.fechado.connect(func() -> void: fechou[0] += 1)
	c.fechar()
	assert_eq(fechou[0], 0, "fechado nao sai no mesmo frame")
	# Tempos literais (0.3 s do handoff): wait_seconds(0) pendura o GUT se alguem zerar FADE_S
	await wait_seconds(0.12)
	assert_eq(fechou[0], 0, "fechado nao sai antes do fim do fade de 0.3 s")
	assert_gt(raiz.modulate.a, 0.0, "alpha ainda positivo no meio do fade")
	assert_lt(raiz.modulate.a, 1.0, "alpha ja caiu no meio do fade")
	await wait_seconds(0.3)
	assert_eq(raiz.modulate.a, 0.0, "alpha chega a 0 ao fim do fade")
	assert_eq(fechou[0], 1, "fechado emitido uma vez no fim do fade")
	var d := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	var imediato: Array[int] = [0]
	d.fechado.connect(func() -> void: imediato[0] += 1)
	d.fechar(true)
	assert_eq(imediato[0], 1, "imediato emite fechado no mesmo frame")


func test_c1187_camadas_1_e_12_preservadas_e_moldura_de_foco_na_reabertura() -> void:
	var p := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.PARTIDA)
	assert_eq(p.layer, 1, "partida na camada 1")
	assert_false((p.find_child("Moldura", true, false) as Control).visible, "partida sem moldura de foco")
	var r := _novo(TutorialCard.Variante.TOQUE, TutorialCard.Modo.REABERTURA)
	assert_eq(r.layer, 12, "reabertura na camada 12")
	var moldura := r.find_child("Moldura", true, false) as Panel
	assert_true(moldura.visible, "reabertura mostra a moldura de foco do kit")
	assert_eq((moldura.get_theme_stylebox("panel") as StyleBoxTexture).texture, UiHelpers.kit().textura_peca("botao", "foco"), "moldura = textura foco do kit")


func test_c1188_ui_accept_em_reabertura_fecha_e_evento_tardio_apos_remove_child_nao_erra() -> void:
	var c := _novo(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	var pai := c.get_parent()
	c.voltar.connect(func() -> void: pai.remove_child(c))
	c._input(_tecla(KEY_ENTER))
	assert_eq(_voltou, 1,"ui_accept em reabertura emite voltar uma vez")
	assert_false(c.is_inside_tree(), "no liberado da arvore pelo handler")
	c._input(_tecla(KEY_ENTER))
	c._input(_toque(Vector2(40, 250), true))
	assert_eq(_voltou, 1, "evento tardio fora da arvore e ignorado")
