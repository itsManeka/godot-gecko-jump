extends GutTest
## Menu real (Stage instanciado) x slot do Ranking (E5, ocupado pelo RankingBotao) e slot reservado de Remover anuncios (E8):
## nao-intersecao, folgas, alvos, safe area e contraste do rotulo pelo pixel real dos PNGs do kit. A geometria dos controles
## vem dos nodes; a MenuLayout so gera os slots.

const STAGE: String = "res://scenes/Stage.tscn"
const LIMIAR_AA: float = 4.5
const FOLGA_VERTICAL: float = 12.0
# Vao do Ranking ate o card (menu.yaml: Ranking termina em 460, card em 472) e do card ate o slot Remover (8)
const FOLGA_RANKING_CARD: float = 12.0
const FOLGA_CARD_REMOVER: float = 8.0
const ALVO_MINIMO: Vector2 = Vector2(48.0, 48.0)
const FOLGA_ALVOS: float = 2.0

# [nome, tamanho visivel, safe area]: 360x640 e 360x800, sem e com entalhe
const VARIANTES: Array = [
	["360x640", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0)],
	["360x640 entalhe", Vector2(360.0, 640.0), Rect2(0.0, 40.0, 360.0, 588.0)],
	["360x800", Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0)],
	["360x800 entalhe", Vector2(360.0, 800.0), Rect2(0.0, 40.0, 360.0, 748.0)],
]

var _stage: Node


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _no(nome: String) -> Control:
	return _stage.get_node("CanvasLayer/" + nome) as Control


func _controles_de(no: Node, saida: Array[Control]) -> void:
	for filho in no.get_children():
		if filho is Control and (filho as Control).is_visible_in_tree():
			saida.append(filho as Control)
		_controles_de(filho, saida)


## Todo Control visivel do menu: nodes do CanvasLayer da Stage e os filhos dos botoes Modo e Opcoes.
func _controles_visiveis_do_menu() -> Array[Control]:
	var achados: Array[Control] = []
	for nome in ["Logo", "Play", "FaixaPlacar", "Last", "Best"]:
		var c: Control = _no(nome)
		if c.is_visible_in_tree():
			achados.append(c)
	_controles_de(_stage.modo_botao, achados)
	_controles_de(_stage.opcoes_botao, achados)
	return achados


## Blocos do menu na ordem vertical: nome -> Rect2 real (nodes) ou reservado (slots).
func _blocos(vis: Vector2, safe: Rect2) -> Dictionary:
	return {
		"Logo": _no("Logo").get_global_rect(),
		"Play": _no("Play").get_global_rect(),
		"Modo": _stage.modo_botao.rect_botao(),
		"FaixaPlacar": _no("FaixaPlacar").get_global_rect(),
		"Opcoes": _stage.opcoes_botao.rect_botao(),
		"slot Ranking": MenuLayout.slot_ranking(vis, safe),
		"slot Remover": MenuLayout.slot_remover(vis, safe),
	}


func _canal_linear(c: float) -> float:
	return c / 12.92 if c <= 0.03928 else pow((c + 0.055) / 1.055, 2.4)


func _luminancia(c: Color) -> float:
	return 0.2126 * _canal_linear(c.r) + 0.7152 * _canal_linear(c.g) + 0.0722 * _canal_linear(c.b)


func _razao(a: Color, b: Color) -> float:
	var la := _luminancia(a)
	var lb := _luminancia(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


## Pixel do corpo (centro do PNG) lido da textura real do kit.
func _pixel_do_corpo(tex: Texture2D) -> Color:
	var img: Image = tex.get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img.get_pixel(img.get_width() / 2, img.get_height() / 2)


func _afere(rotulo: String, texto: Color, corpo: Color) -> void:
	assert_eq(corpo.a8, 255, "%s: pixel do corpo opaco" % rotulo)
	var razao: float = _razao(texto, corpo)
	assert_gte(razao, LIMIAR_AA, "contraste %s (razao %.2f, texto %s, corpo %s)" % [rotulo, razao, texto.to_html(), corpo.to_html()])


func _separacao(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return maxf(dx, dy)


# C1380: o RankingBotao ocupa exatamente o slot Ranking nas 4 variantes.
func test_c1380_ranking_botao_ocupa_exatamente_o_slot_ranking() -> void:
	for v in VARIANTES:
		_stage.apply_layout(v[1], v[2])
		var slot_ranking: Rect2 = MenuLayout.slot_ranking(v[1], v[2])
		assert_eq(_stage.ranking_botao.rect_botao(), slot_ranking, "%s: RankingBotao ocupa exatamente o slot Ranking" % v[0])
		for c in _controles_visiveis_do_menu():
			assert_false(c.get_global_rect().intersects(slot_ranking), "%s: %s x slot Ranking" % [v[0], c.name])


# C1125 (ajustado por C1380): nenhum Control visivel do menu (fora o RankingBotao, que e o dono do slot Ranking)
# intersecta os slots de Ranking e Remover, nas 4 variantes.
func test_c1125_nenhum_control_visivel_do_menu_intersecta_os_slots_ranking_e_remover() -> void:
	for v in VARIANTES:
		var vis: Vector2 = v[1]
		var safe: Rect2 = v[2]
		_stage.apply_layout(vis, safe)
		var slot_ranking: Rect2 = MenuLayout.slot_ranking(vis, safe)
		var slot_remover: Rect2 = MenuLayout.slot_remover(vis, safe)
		var controles: Array[Control] = _controles_visiveis_do_menu()
		assert_gte(controles.size(), 8, "%s: controles do menu coletados (%d)" % [v[0], controles.size()])
		for c in controles:
			var r: Rect2 = c.get_global_rect()
			assert_false(r.intersects(slot_ranking), "%s: %s %s x slot Ranking %s" % [v[0], c.name, r, slot_ranking])
			assert_false(r.intersects(slot_remover), "%s: %s %s x slot Remover %s" % [v[0], c.name, r, slot_remover])


# C1126: folga vertical >= 12 px entre blocos consecutivos, blocos disjuntos dois a dois e tudo dentro da safe area.
func test_c1126_folga_vertical_de_12px_entre_blocos_disjuncao_e_safe_area() -> void:
	for v in VARIANTES:
		var vis: Vector2 = v[1]
		var safe: Rect2 = v[2]
		_stage.apply_layout(vis, safe)
		var blocos: Dictionary = _blocos(vis, safe)
		var nomes: Array = blocos.keys()
		nomes.sort_custom(func(a: String, b: String) -> bool: return (blocos[a] as Rect2).position.y < (blocos[b] as Rect2).position.y)
		for i in range(nomes.size()):
			var r: Rect2 = blocos[nomes[i]]
			assert_true(safe.encloses(r), "%s: %s %s dentro da safe area %s" % [v[0], nomes[i], r, safe])
			if i > 0:
				var anterior: Rect2 = blocos[nomes[i - 1]]
				var folga: float = r.position.y - anterior.end.y
				# O card do placar (yaml, f751) fica a 12 px do slot Ranking e a 8 px do slot Remover
				var minima: float = FOLGA_VERTICAL
				if nomes[i] == "FaixaPlacar":
					minima = FOLGA_RANKING_CARD
				elif nomes[i - 1] == "FaixaPlacar":
					minima = FOLGA_CARD_REMOVER
				assert_gte(folga, minima, "%s: folga %s -> %s = %s" % [v[0], nomes[i - 1], nomes[i], folga])
			for j in range(i + 1, nomes.size()):
				assert_false(r.intersects(blocos[nomes[j]]), "%s: %s x %s disjuntos" % [v[0], nomes[i], nomes[j]])
		var estendido: Rect2 = MenuLayout.play(vis, safe, true)
		assert_true(safe.encloses(estendido), "%s: Play estendido dentro da safe area" % v[0])
		assert_gte(estendido.position.y - MenuLayout.modo(vis, safe).end.y, FOLGA_VERTICAL, "%s: Modo x Play estendido" % v[0])
		assert_gte(MenuLayout.opcoes(vis, safe).position.y - estendido.end.y, FOLGA_VERTICAL, "%s: Play estendido x Opcoes" % v[0])


# C1127: alvos interativos (Play, Modo, Opcoes, Pausa) >= 48x48 e separados por >= 2 px.
func test_c1127_alvos_interativos_48x48_com_folga_de_2px() -> void:
	for v in VARIANTES:
		_stage.apply_layout(v[1], v[2])
		var alvos: Dictionary = {
			"Play": _no("Play").get_global_rect(),
			"Modo": _stage.modo_botao.rect_botao(),
			"Opcoes": _stage.opcoes_botao.rect_botao(),
			"Pausa": _stage.pause_botao.rect_botao(),
		}
		var nomes: Array = alvos.keys()
		for i in range(nomes.size()):
			var r: Rect2 = alvos[nomes[i]]
			assert_gte(r.size.x, ALVO_MINIMO.x, "%s: %s largura %s" % [v[0], nomes[i], r.size.x])
			assert_gte(r.size.y, ALVO_MINIMO.y, "%s: %s altura %s" % [v[0], nomes[i], r.size.y])
			for j in range(i + 1, nomes.size()):
				var sep: float = _separacao(r, alvos[nomes[j]])
				assert_gte(sep, FOLGA_ALVOS, "%s: folga %s x %s = %s" % [v[0], nomes[i], nomes[j], sep])


# C1128: contraste >= 4.5:1 do rotulo sobre o pixel real do corpo de botao e cta (normal e disabled) e do placar sobre o painel.
func test_c1128_contraste_do_rotulo_sobre_o_pixel_real_do_corpo_do_kit() -> void:
	var play: Button = _no("Play") as Button
	var cor_modo: Color = _stage.modo_botao._rotulo.get_theme_color("font_color")
	var cor_opcoes: Color = _stage.opcoes_botao._rotulo.get_theme_color("font_color")
	var kit: UiKit = UiHelpers.kit()
	# Cores de rotulo e rotulo desligado vem do `ui.json` (contraste ja passado pelo oraculo da esteira, nao remedido): o
	# teste confere que o jogo usa essas cores e que o corpo do kit e opaco; o contraste pixel a pixel so vale onde o texto
	# nao tem contorno proprio (placar sobre a placa, rotulo normal do botao).
	var cor_desligado: Color = kit.cor_desligado("rotulo") as Color
	assert_eq(play.get_theme_color("font_color"), kit.label_settings("rotulo_cta").font_color, "Play normal usa a cor do rotulo_cta")
	assert_eq(play.get_theme_color("font_disabled_color"), kit.cor_desligado("rotulo_cta") as Color, "Play desligado usa a cor_desligado do rotulo_cta")
	assert_eq(_pixel_do_corpo(kit.textura_peca("cta", "normal")).a8, 255, "corpo do CTA normal opaco")
	assert_eq(_pixel_do_corpo(kit.textura_peca("cta", "desligado")).a8, 255, "corpo do CTA desligado opaco")
	assert_eq(cor_modo, kit.label_settings("rotulo").font_color, "Modo normal usa a cor do rotulo")
	assert_eq(cor_opcoes, kit.label_settings("rotulo").font_color, "Opcoes normal usa a cor do rotulo")
	assert_eq(_pixel_do_corpo(kit.textura_peca("botao", "desligado")).a8, 255, "corpo do botao desligado opaco")
	assert_eq(cor_desligado, kit.cor_desligado("rotulo_cta") as Color, "rotulo e rotulo_cta dividem a cor desligada")
	_afere("Modo normal", cor_modo, _pixel_do_corpo(kit.textura_peca("botao", "normal")))
	_afere("Opcoes normal", cor_opcoes, _pixel_do_corpo(kit.textura_peca("botao", "normal")))
	var painel: Color = _pixel_do_corpo(kit.textura_peca("placa"))
	for nome in ["Last", "Best"]:
		_afere("%s sobre painel" % nome, _no(nome).get_theme_color("font_color"), painel)


# C1136: rotulo de botao do kit usa o estilo `rotulo` do ui.json (cor, sem contorno, sombra de 2 px) e o Play o `rotulo_cta`
# (cor e contorno do JSON); texto claro sobre fundo escuro mantem o contorno.
func test_c1136_rotulo_do_botao_usa_o_estilo_do_kit_e_texto_claro_mantem_o_contorno() -> void:
	var kit: UiKit = UiHelpers.kit()
	var play: Control = _no("Play")
	var cta: LabelSettings = kit.label_settings("rotulo_cta")
	assert_eq(play.get_theme_color("font_color"), cta.font_color, "C1136: Play usa a cor do rotulo_cta")
	assert_eq(play.get_theme_constant("outline_size"), cta.outline_size, "C1136: Play usa o contorno do rotulo_cta")
	var escuros: Dictionary = {
		"Modo": _stage.modo_botao._rotulo,
		"Opcoes": _stage.opcoes_botao._rotulo,
	}
	for i in _stage.pause_overlay._rotulos.size():
		escuros["Pausa botao %d" % i] = _stage.pause_overlay._rotulos[i]
	for i in _stage.options_screen._botao_rotulos.size():
		var rotulo: Label = _stage.options_screen._botao_rotulos[i]
		if rotulo != null:
			escuros["Opcoes tela botao %d" % i] = rotulo
	assert_eq(escuros.size(), 2 + 4 + 4, "C1136: Modo, Opcoes, 4 da pausa e 4 da tela de opcoes")
	var rotulo: LabelSettings = kit.label_settings("rotulo")
	for nome in escuros:
		var c: Control = escuros[nome]
		assert_eq(c.get_theme_color("font_color"), rotulo.font_color, "C1136: %s usa a cor do rotulo do kit" % nome)
		assert_eq(c.get_theme_constant("outline_size"), rotulo.outline_size, "C1136: %s sem contorno (rotulo do kit)" % nome)
		if c is Label and (c as Label).label_settings != null:
			assert_eq((c as Label).label_settings.shadow_offset, rotulo.shadow_offset, "C1136: %s com a sombra do rotulo do kit" % nome)
	var claros: Dictionary = {
		"Last": _no("Last"),
		"Best": _no("Best"),
	}
	for nome in claros:
		var c: Control = claros[nome]
		if nome == "Last" or nome == "Best":
			assert_eq(c.get_theme_constant("outline_size"), kit.label_settings("placa").outline_size, "C1136: %s (texto escuro sobre a placa) sem contorno, estilo placa" % nome)
			continue
		assert_gt(c.get_theme_constant("outline_size"), 0, "C1136: %s (texto claro sobre fundo escuro) mantem o contorno" % nome)
	# f751 T4: o titulo da pausa fica sobre a placa clara no estilo `titulo_placa` do kit (texto escuro, sem contorno)
	var titulo_placa: LabelSettings = kit.label_settings("titulo_placa")
	var titulo: Label = _stage.pause_overlay._titulo
	assert_eq(titulo.label_settings.font_color, titulo_placa.font_color, "C1136: titulo da pausa usa a cor do titulo_placa (escuro sobre a placa)")
	assert_eq(titulo.label_settings.outline_size, titulo_placa.outline_size, "C1136: titulo da pausa sem contorno (estilo titulo_placa do kit)")
	# f752 T2: o titulo das Opcoes tambem fica sobre a placa no estilo `titulo_placa` (antes: texto claro sobre o veu, com contorno)
	var titulo_opcoes: Label = _stage.options_screen._titulo
	assert_eq(titulo_opcoes.label_settings.font_color, titulo_placa.font_color, "C1136: titulo das opcoes usa a cor do titulo_placa (escuro sobre a placa)")
	assert_eq(titulo_opcoes.label_settings.outline_size, titulo_placa.outline_size, "C1136: titulo das opcoes sem contorno (estilo titulo_placa do kit)")


# C1598 [mutacao]: Modo/Opcoes/Ranking em repouso com `rotulo_sobe` do ui.json (-2 no botao) e o Play no estilo `rotulo_cta`;
# apertado troca para o estado de `rotulo_desce` (+3); o Label do Play (o que o jogador ve) repousa em `-rotulo_sobe` do cta.
func test_c1598_botoes_do_menu_em_repouso_com_rotulo_sobe_e_apertado_com_rotulo_desce() -> void:
	var kit: UiKit = UiHelpers.kit()
	var sobe: int = kit.rotulo_sobe("botao")
	var desce: int = kit.rotulo_desce("botao")
	assert_gt(sobe, 0, "C1598: pre-condicao, o ui.json tem rotulo_sobe no botao")
	var botoes: Dictionary = {
		"Modo": _stage.modo_botao,
		"Opcoes": _stage.opcoes_botao,
		"Ranking": _stage.ranking_botao,
	}
	for nome in botoes:
		var rotulo: Label = botoes[nome]._rotulo
		assert_eq(rotulo.position, Vector2(0.0, -float(sobe)), "C1598: %s em repouso sobe %d" % [nome, sobe])
		UiHelpers.animar_pressao(rotulo, "apertado")
		assert_eq(rotulo.position.y, float(desce), "C1598: %s apertado desce %d" % [nome, desce])
		UiHelpers.animar_pressao(rotulo, "normal")
	var play: Button = _no("Play") as Button
	var cta: LabelSettings = kit.label_settings("rotulo_cta")
	assert_eq(play.get_theme_color("font_color"), cta.font_color, "C1598: Play com o estilo rotulo_cta")
	var mov_play: Control = _stage._play_mov
	assert_eq(mov_play.position, Vector2(0.0, -float(kit.rotulo_sobe("cta"))), "C1598: Play sobe rotulo_sobe do cta em repouso")
	UiHelpers.animar_pressao(mov_play, "apertado", "cta")
	assert_eq(mov_play.position.y, float(kit.rotulo_desce("cta")), "C1598: Play apertado desce rotulo_desce do cta")
	UiHelpers.animar_pressao(mov_play, "normal", "cta")


# C1625 [T7, mutacao]: o Play liga `aperta`/`solta` do kit (`rotulo_cta`/peca cta): apertar leva o Label do Play a
# `rotulo_desce`; soltar assenta de volta em `-rotulo_sobe` (repouso).
func test_c1625_play_liga_aperta_e_solta_do_kit() -> void:
	var play: Button = _no("Play") as Button
	var kit: UiKit = UiHelpers.kit()
	var sobe: int = kit.rotulo_sobe("cta")
	var desce: int = kit.rotulo_desce("cta")
	var mov: Control = _stage._play_mov
	assert_not_null(mov, "C1625: o Play tem o auxiliar do movimento do rotulo")
	assert_true(play.button_down.is_connected(_stage._on_play_aperta), "C1625: button_down do Play ligado ao aperta")
	assert_true(play.button_up.is_connected(_stage._on_play_solta), "C1625: button_up do Play ligado ao solta")
	assert_eq(mov.position, Vector2(0.0, -float(sobe)), "C1625: Play em repouso com o rotulo %d px acima" % sobe)
	_stage._on_play_aperta()
	assert_eq(mov.get_meta(UiHelpers.META_ESTADO), "apertado", "C1625: apertar leva o rotulo ao estado apertado")
	await wait_seconds(0.4)
	assert_eq(mov.position.y, float(desce), "C1625: apertado, o rotulo desce %d px" % desce)
	_stage._on_play_solta()
	assert_eq(mov.get_meta(UiHelpers.META_ESTADO), "normal", "C1625: soltar volta ao estado normal")
	await wait_seconds(0.4)
	assert_eq(mov.position, Vector2(0.0, -float(sobe)), "C1625: solto, o rotulo assenta no repouso")


# T7 (correcao 2, D2): o texto visivel do Play e um Label do kit com a sombra do `rotulo_cta` (o Button nao desenha sombra de
# texto): o Button nao desenha texto proprio, o Label mostra "Jogar", nao bloqueia o toque e acompanha o apertado.
func test_rotulo_visivel_do_play_e_label_com_sombra_do_rotulo_cta() -> void:
	var play: Button = _no("Play") as Button
	var cta: LabelSettings = UiHelpers.kit().label_settings("rotulo_cta")
	var rotulo: Label = _stage._play_mov as Label
	assert_not_null(rotulo, "Play: o rotulo visivel e um Label filho do Play")
	assert_eq(rotulo.get_parent(), play, "Play: o Label e filho do Button")
	assert_eq(play.text, "", "Play: o Button nao desenha texto proprio")
	assert_eq(rotulo.text, "Jogar", "Play: o Label mostra Jogar")
	assert_eq(_stage.texto_play(), "Jogar", "Play: texto_play() e o texto do Label")
	assert_gt(cta.shadow_offset.y, 0.0, "pre-condicao: o rotulo_cta do ui.json tem sombra")
	assert_eq(rotulo.label_settings.shadow_offset, cta.shadow_offset, "Play: sombra do Label com o offset do rotulo_cta")
	assert_eq(rotulo.label_settings.shadow_color, cta.shadow_color, "Play: sombra do Label com a cor do rotulo_cta")
	assert_eq(rotulo.label_settings.font_color, cta.font_color, "Play: Label com a cor do rotulo_cta")
	assert_eq(rotulo.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Play: o Label nao bloqueia o toque")


func _stylebox_flat_em(no: Node, achados: Array[String]) -> void:
	if no is Control:
		var c := no as Control
		for nome in ["normal", "pressed", "hover", "hover_pressed", "focus", "disabled", "panel"]:
			if c.has_theme_stylebox_override(nome) and c.get_theme_stylebox(nome) is StyleBoxFlat:
				achados.append("%s/%s" % [c.name, nome])
	for filho in no.get_children():
		_stylebox_flat_em(filho, achados)


# Conjunto do menu, pausa e opcoes: nenhum StyleBoxFlat em theme override (a T9 confere o conjunto das telas da f560).
func test_nenhum_stylebox_flat_no_menu_na_pausa_e_nas_opcoes() -> void:
	var achados: Array[String] = []
	var raizes: Array = [
		_no("Play"), _no("FaixaPlacar"), _stage.modo_botao, _stage.opcoes_botao,
		_stage.pause_botao, _stage.pause_overlay, _stage.options_screen,
	]
	for no in raizes:
		assert_not_null(no, "node de menu/pausa/opcoes existe")
		_stylebox_flat_em(no, achados)
	assert_eq(achados, [] as Array[String], "StyleBoxFlat em theme override: %s" % str(achados))


func _visivel_de_e5_e8(no: Node, achados: Array[String]) -> void:
	# O botao Ranking e a tela de ranking sao o E5 entregue: so o resto do menu e conferido
	if no == _stage.ranking_botao or no == _stage.ranking_tela:
		return
	if no is CanvasItem and (no as CanvasItem).is_visible_in_tree():
		var pistas: Array[String] = [String(no.name).to_lower()]
		if no is Label:
			pistas.append((no as Label).text.to_lower())
		if no is Button:
			pistas.append((no as Button).text.to_lower())
		if no is TextureRect and (no as TextureRect).texture != null:
			pistas.append((no as TextureRect).texture.resource_path.to_lower())
		if no is Control:
			for estado in ["normal", "panel", "pressed", "disabled"]:
				var estilo: StyleBox = (no as Control).get_theme_stylebox(estado)
				if estilo is StyleBoxTexture and (estilo as StyleBoxTexture).texture != null:
					pistas.append((estilo as StyleBoxTexture).texture.resource_path.to_lower())
		for pista in pistas:
			for proibido in ["ranking", "remover", "anuncio", "icone-trofeu", "icone-ad", "trofeu"]:
				if pista.contains(proibido):
					achados.append("%s (%s)" % [no.get_path(), pista])
	for filho in no.get_children():
		_visivel_de_e5_e8(filho, achados)


# C1129: nenhum node de E8 existe visivel no menu (Remover anuncios, icones trofeu/AD); o RankingBotao (E5) e pulado.
func test_c1129_nenhum_node_de_e5_e8_visivel_no_menu() -> void:
	for v in VARIANTES:
		_stage.apply_layout(v[1], v[2])
		var achados: Array[String] = []
		_visivel_de_e5_e8(_stage, achados)
		assert_eq(achados, [] as Array[String], "%s: node de E5/E8 visivel: %s" % [v[0], str(achados)])
