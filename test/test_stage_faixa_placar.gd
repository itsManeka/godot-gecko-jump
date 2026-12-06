extends GutTest
## f472 T3: faixa de fundo atras do bloco Last/Best do menu (legibilidade sobre as plataformas da paleta).

const STAGE: String = "res://scenes/Stage.tscn"
const LIMIAR_AA: float = 4.5
# Paleta de plataformas (Enums.gd / CLAUDE.md do eco); amarelo e o pior caso
const PLATAFORMAS: Array[String] = ["#f6db61", "#79cf5a", "#166bd4", "#ec4848"]

var _stage: Node


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	_stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _no(nome: String) -> Control:
	return _stage.get_node("CanvasLayer/" + nome) as Control


func _canal_linear(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


# Luminancia relativa WCAG
func _luminancia(c: Color) -> float:
	return 0.2126 * _canal_linear(c.r) + 0.7152 * _canal_linear(c.g) + 0.0722 * _canal_linear(c.b)


func _razao(a: Color, b: Color) -> float:
	var la := _luminancia(a)
	var lb := _luminancia(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


# Cor da faixa composta (alfa) sobre a plataforma
func _composta(faixa: Color, plataforma: Color) -> Color:
	return Color(
		faixa.r * faixa.a + plataforma.r * (1.0 - faixa.a),
		faixa.g * faixa.a + plataforma.g * (1.0 - faixa.a),
		faixa.b * faixa.a + plataforma.b * (1.0 - faixa.a),
		1.0
	)


# Cor do miolo chapado do painel (pixel central do PNG do kit, lido da textura real)
func _cor_do_painel() -> Color:
	var img: Image = UiHelpers.kit().textura_peca("placa").get_image()
	return img.get_pixel(img.get_width() / 2, img.get_height() / 2)


# C350: a faixa existe, e painel texturizado do kit (nao ColorRect) e cobre Last e Best.
func test_c350_faixa_existe_como_painel_do_kit_e_cobre_last_e_best() -> void:
	var faixa := _stage.get_node_or_null("CanvasLayer/FaixaPlacar") as Panel
	assert_not_null(faixa, "faixa de fundo do placar existe como Panel")
	var estilo: StyleBox = faixa.get_theme_stylebox("panel") if faixa != null else null
	assert_true(estilo is StyleBoxTexture, "estilo da faixa e StyleBoxTexture")
	if estilo is StyleBoxTexture:
		assert_eq((estilo as StyleBoxTexture).texture, UiHelpers.kit().textura_peca("placa"), "textura da faixa = placa do kit")
	var r: Rect2 = faixa.get_global_rect() if faixa != null else Rect2()
	assert_true(r.encloses(_no("Last").get_global_rect()), "faixa cobre Last")
	assert_true(r.encloses(_no("Best").get_global_rect()), "faixa cobre Best")


# C351: contraste texto x miolo do painel composto sobre cada plataforma >= 4.5:1 (WCAG AA); amarelo e o pior caso.
func test_c351_contraste_do_texto_sobre_a_faixa_em_cada_plataforma() -> void:
	var cor_painel: Color = _cor_do_painel()
	var texto: Color = _no("Last").get_theme_color("font_color")
	for hex in PLATAFORMAS:
		var fundo := _composta(cor_painel, Color(hex))
		var razao := _razao(texto, fundo)
		assert_gte(razao, LIMIAR_AA, "contraste %s (razao %.2f)" % [hex, razao])


# C352 (f751 T2.corr1, D5): texto do card no estilo `placa` do kit: SEM contorno (menu.yaml), fonte 27 e as 2 linhas
# separadas pelo passo do estilo `placa` (altura de linha da fonte do kit, nao literal), centradas no card de 84.
func test_c352_texto_do_card_sem_contorno_e_com_o_passo_do_estilo_placa() -> void:
	var placa: LabelSettings = UiHelpers.kit().label_settings("placa")
	assert_eq(placa.outline_size, 0, "pre-condicao: o estilo placa do ui.json nao tem contorno")
	for nome in ["Last", "Best"]:
		var l := _no(nome)
		assert_eq(l.get_theme_constant("outline_size"), 0, "%s sem contorno (outline_size efetivo 0)" % nome)
		assert_eq(l.get_theme_font_size("font_size"), UiHelpers.TAMANHO_TEXTO, "%s fonte 27 px" % nome)
	var passo: float = placa.font.get_height(placa.font_size)
	var card: Rect2 = _no("FaixaPlacar").get_global_rect()
	var last: Rect2 = _no("Last").get_global_rect()
	var best: Rect2 = _no("Best").get_global_rect()
	assert_eq(best.position.y - last.position.y, passo, "passo entre as linhas = altura de linha do estilo placa (%s)" % passo)
	assert_eq(last.position.y - card.position.y, card.end.y - best.end.y, "as 2 linhas ficam centradas no card de 84")


# C353: a faixa nao intercepta toque e nao encosta no Play nem no botao Opcoes.
func test_c353_faixa_ignora_mouse_e_nao_sobrepoe_play_nem_opcoes() -> void:
	var faixa := _no("FaixaPlacar")
	assert_eq(faixa.mouse_filter, Control.MOUSE_FILTER_IGNORE, "faixa ignora mouse/toque")
	var r := faixa.get_global_rect()
	assert_false(r.intersects(_no("Play").get_global_rect()), "faixa x Play")
	assert_true(_no("Play").visible, "Play segue visivel")
	assert_false(r.intersects(_stage.opcoes_botao.rect_botao()), "faixa x botao Opcoes")


func _stylebox_flat_em(no: Node, achados: Array[String]) -> void:
	if no is Control:
		var c := no as Control
		for nome in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled", "panel"]:
			if c.has_theme_stylebox_override(nome) and c.get_theme_stylebox(nome) is StyleBoxFlat:
				achados.append("%s/%s" % [c.name, nome])
	for filho in no.get_children():
		_stylebox_flat_em(filho, achados)


# C1120: nenhum node do menu (Play, Modo, Opcoes, FaixaPlacar) usa StyleBoxFlat nos theme overrides.
func test_c1120_nenhum_node_de_menu_tem_stylebox_flat_em_theme_override() -> void:
	var achados: Array[String] = []
	for no in [_no("Play"), _stage.modo_botao, _stage.opcoes_botao, _no("FaixaPlacar")]:
		assert_not_null(no, "node de menu existe")
		_stylebox_flat_em(no, achados)
	assert_eq(achados, [] as Array[String], "StyleBoxFlat em theme override do menu: %s" % str(achados))


# C1114: Logo nao intercepta toque; FaixaPlacar e painel texturizado; Button.tres nao existe nem e citado pela cena.
func test_c1114_logo_ignora_mouse_faixa_e_painel_e_button_tres_saiu() -> void:
	var logo := _no("Logo") as TextureRect
	assert_not_null(logo, "Logo e um TextureRect")
	assert_eq(logo.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Logo ignora mouse/toque")
	assert_eq(logo.get_global_rect(), MenuLayout.logo(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0)), "Logo = MenuLayout.logo (360x640, x[24,336] y[34,162])")
	assert_false(_no("FaixaPlacar") is ColorRect, "FaixaPlacar nao e ColorRect")
	assert_true(_no("FaixaPlacar").get_theme_stylebox("panel") is StyleBoxTexture, "FaixaPlacar e painel texturizado")
	assert_false(FileAccess.get_file_as_string(STAGE).contains("Button.tres"), "Stage.tscn nao referencia Button.tres")
	assert_false(FileAccess.file_exists("res://ressources/Button.tres"), "Button.tres nao existe")


# C1114: o Play do menu nao usa StyleBoxFlat em nenhum estado
func test_c1114_play_do_menu_sem_stylebox_flat() -> void:
	for estado in ["normal", "hover", "pressed", "disabled", "focus"]:
		var estilo: StyleBox = _no("Play").get_theme_stylebox(estado)
		assert_true(estilo is StyleBoxTexture, "Play %s e StyleBoxTexture" % estado)


# C1115 / C1596 [mutacao]: Zen sem Best: o card nao se move e Last/Best seguem 280x27 dentro do card 296x84.
func test_c1115_zen_nao_move_o_card_e_mantem_last_best_280x27() -> void:
	var antes: Rect2 = _no("FaixaPlacar").get_global_rect()
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_ZEN))
	assert_false(_stage.bestscore.visible, "C1596: Zen oculta Melhor")
	assert_eq(_no("FaixaPlacar").get_global_rect(), antes, "C1596: o card nao se move no Zen (identico ao dos outros modos)")
	assert_eq(antes.size, Vector2(296.0, 84.0), "card 296x84")
	for nome in ["Last", "Best"]:
		var r: Rect2 = _no(nome).get_global_rect()
		assert_eq(r.size, Vector2(280.0, 27.0), "%s 280 de largura e 1 passo do estilo placa de altura (27)" % nome)
		assert_true(antes.encloses(r), "%s dentro do card" % nome)


# C1595 [mutacao]: textos do placar em portugues com acento, nunca "Last"/"Best"
func test_c1595_texto_do_placar_em_portugues_sem_last_nem_best() -> void:
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_CLASSICO))
	assert_true(_stage.lastscore.text.begins_with("Última pontuação: "), "C1595: rotulo 'Última pontuação: N'")
	assert_true(_stage.bestscore.text.begins_with("Melhor pontuação: "), "C1595: rotulo 'Melhor pontuação: N'")
	for texto in [_stage.lastscore.text, _stage.bestscore.text]:
		assert_false(String(texto).contains("Last"), "C1595: sem 'Last' em '%s'" % texto)
		assert_false(String(texto).contains("Best"), "C1595: sem 'Best' em '%s'" % texto)
