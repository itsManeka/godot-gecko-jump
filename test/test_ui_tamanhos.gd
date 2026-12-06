extends GutTest
## Escala de fontes da UI (multiplos do nativo da Jersey 15, 27): import da fonte, varredura de tamanhos literais e layout.

const FONTE_CAMINHO: String = "res://fonts/Jersey15-Regular.ttf"
const FONTE_IMPORT: String = "res://fonts/Jersey15-Regular.ttf.import"
const UI_JSON: String = "res://assets/ui/kit/ui.json"
const PASTAS_VARREDURA: Array[String] = ["res://scenes", "res://scripts"]
const STAGE: String = "res://scenes/Stage.tscn"
const LARGURA_TELA: float = 360.0
const ALTURA_TELA: float = 640.0

var _re_tscn: RegEx
var _re_override: RegEx
var _re_const: RegEx


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_re_tscn = RegEx.create_from_string("theme_override_font_sizes/\\w+\\s*=\\s*(\\d+)")
	_re_override = RegEx.create_from_string("add_theme_font_size_override\\(\\s*\"[^\"]*\"\\s*,\\s*(\\d+)\\s*\\)")
	_re_const = RegEx.create_from_string("const\\s+(?:TAMANHO_\\w+|FONT_SIZE)\\s*:\\s*int\\s*=\\s*(\\d+)")


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _arquivos(pasta: String, extensao: String) -> Array[String]:
	var achados: Array[String] = []
	for nome in DirAccess.get_files_at(pasta):
		if nome.ends_with(extensao):
			achados.append(pasta.path_join(nome))
	return achados


# Retangulo que o Stage.tscn declara para o Play (offsets do texto da cena; o apply_layout mexe nos da instancia).
func _offsets_do_play() -> Rect2:
	var texto := FileAccess.get_file_as_string(STAGE)
	var inicio := texto.find("[node name=\"Play\"")
	var bloco := texto.substr(inicio, texto.find("[node name=", inicio + 1) - inicio)
	var re := RegEx.create_from_string("offset_(left|top|right|bottom) = ([0-9.]+)")
	var v: Dictionary = {}
	for m in re.search_all(bloco):
		v[m.get_string(1)] = float(m.get_string(2))
	return Rect2(v["left"], v["top"], v["right"] - v["left"], v["bottom"] - v["top"])


# Todo tamanho de fonte literal (cena e script) como "arquivo: valor".
func _tamanhos_literais() -> Dictionary:
	var achados: Dictionary = {}
	var fontes: Array[String] = []
	fontes.append_array(_arquivos("res://scenes", ".tscn"))
	fontes.append_array(_arquivos("res://scenes", ".gd"))
	fontes.append_array(_arquivos("res://scripts", ".gd"))
	for caminho in fontes:
		var texto := FileAccess.get_file_as_string(caminho)
		for re in [_re_tscn, _re_override, _re_const]:
			for m in (re as RegEx).search_all(texto):
				achados["%s#%d" % [caminho, m.get_start()]] = int(m.get_string(1))
	return achados


# Tamanhos validos = escala x nativo de cada estilo de texto do `ui.json` (27, 54 e 81), lidos do arquivo.
func _tamanhos_do_json() -> Array[int]:
	var dados := JSON.parse_string(FileAccess.get_file_as_string(UI_JSON)) as Dictionary
	var fontes := dados["fontes"] as Dictionary
	var validos: Array[int] = []
	for nome: String in dados["estilos"]:
		var estilo := (dados["estilos"] as Dictionary)[nome] as Dictionary
		var tamanho := int(estilo["escala"]) * int((fontes[estilo["fonte"]] as Dictionary)["nativo"])
		if not validos.has(tamanho):
			validos.append(tamanho)
	validos.sort()
	return validos


# C1512 [mutacao]: todo `TAMANHO_*`/`font_size` literal de scenes/ e scripts/ e multiplo inteiro do nativo (27) e consta
# nas escalas do `ui.json` ({27, 54, 81}); um 32 ou 64 sobrando reprova.
func test_c1512_todo_font_size_literal_e_multiplo_de_27_e_consta_no_ui_json() -> void:
	var validos := _tamanhos_do_json()
	assert_eq(validos, [27, 54, 81] as Array[int], "as escalas do ui.json sao 27, 54 e 81")
	var nativo := int(((JSON.parse_string(FileAccess.get_file_as_string(UI_JSON)) as Dictionary)["fontes"] as Dictionary)["pixel"]["nativo"])
	var achados := _tamanhos_literais()
	assert_gte(achados.size(), 4, "a varredura achou os 4 tamanhos do Stage.tscn")
	for chave in achados:
		assert_eq(int(achados[chave]) % nativo, 0, "%s = %d nao e multiplo inteiro de %d" % [chave, achados[chave], nativo])
		assert_true(validos.has(achados[chave]), "%s = %d fora das escalas do ui.json %s" % [chave, achados[chave], str(validos)])
	for tamanho in UiHelpers.TAMANHOS_UI:
		assert_true(validos.has(tamanho), "UiHelpers.TAMANHOS_UI %d consta no ui.json" % tamanho)


func test_c344_stage_tscn_tem_quatro_tamanhos_da_escala() -> void:
	var texto := FileAccess.get_file_as_string(STAGE)
	var valores: Array[int] = []
	for m in _re_tscn.search_all(texto):
		valores.append(int(m.get_string(1)))
	assert_eq(valores, [54, 54, 27, 27] as Array[int], "Pontos, Play, Last, Best")


# C1513 [mutacao]: nenhum arquivo de scenes/, scripts/ nem o Stage.tscn cita a fonte antiga, nem em comentario.
# O nome da fonte antiga sai montado em duas partes: o proprio teste nao pode conter o termo que varre.
func test_c1513_nenhum_arquivo_de_scenes_e_scripts_cita_a_m5x7() -> void:
	var termo := "m5" + "x7"
	var citam: Array[String] = []
	var lidos := 0
	for pasta in PASTAS_VARREDURA:
		for caminho in _arquivos(pasta, ".gd") + _arquivos(pasta, ".tscn"):
			lidos += 1
			if FileAccess.get_file_as_string(caminho).to_lower().contains(termo):
				citam.append(caminho)
	assert_gt(lidos, 30, "a varredura leu os arquivos de scenes/ e scripts/ (e o Stage.tscn)")
	assert_true(FileAccess.file_exists(STAGE), "Stage.tscn existe")
	assert_eq(citam.size(), 0, "arquivos que ainda citam a fonte antiga: %s" % ", ".join(citam))


# C346: import da fonte com os valores provados (sem hinting nem subpixel, oversampling 1).
func test_c346_import_da_fonte_sem_hinting_nem_subpixel() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(FONTE_IMPORT), OK)
	assert_eq(int(cfg.get_value("params", "hinting")), 0)
	assert_eq(int(cfg.get_value("params", "subpixel_positioning")), 0)
	assert_almost_eq(float(cfg.get_value("params", "oversampling")), 1.0, 0.0001)
	assert_eq(int(cfg.get_value("params", "antialiasing")), 0)


# C1104: cada chave do import da Jersey tem o valor provado (um assert por chave).
func test_c1104_import_da_jersey_mantem_cada_chave_pixel_perfeita() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(FONTE_IMPORT), OK, "carrega o .import da Jersey")
	assert_eq(int(cfg.get_value("params", "antialiasing")), 0, "antialiasing = 0")
	assert_eq(int(cfg.get_value("params", "hinting")), 0, "hinting = 0")
	assert_eq(int(cfg.get_value("params", "subpixel_positioning")), 0, "subpixel_positioning = 0")
	assert_almost_eq(float(cfg.get_value("params", "oversampling")), 1.0, 0.0001, "oversampling = 1.0")
	assert_false(bool(cfg.get_value("params", "generate_mipmaps")), "generate_mipmaps = false")


# C1105: os 5 preloads e o ext_resource da Stage apontam para a Jersey (um assert por consumidor).
func test_c1105_consumidores_da_fonte_apontam_para_a_jersey() -> void:
	var alvo := FONTE_CAMINHO
	assert_eq(UiHelpers.FONTE.resource_path, alvo, "UiHelpers.FONTE")
	for caminho in ["res://scenes/ModoBotao.gd", "res://scenes/OpcoesBotao.gd", "res://scenes/RankingBotao.gd", "res://scenes/TouchHint.gd"]:
		var texto := FileAccess.get_file_as_string(caminho)
		assert_true(texto.contains("preload(\"%s\")" % alvo), "%s precarrega a Jersey" % caminho)
	assert_eq(ModoBotao.FONTE.resource_path, alvo, "ModoBotao.FONTE")
	assert_eq(OpcoesBotao.FONTE.resource_path, alvo, "OpcoesBotao.FONTE")
	assert_eq(RankingBotao.FONTE.resource_path, alvo, "RankingBotao.FONTE")
	assert_eq(TouchHint.FONTE.resource_path, alvo, "TouchHint.FONTE")
	assert_true(FileAccess.get_file_as_string(STAGE).contains("[ext_resource path=\"%s\" type=\"FontFile\"" % alvo), "Stage.tscn aponta para a Jersey")
	var kit := UiKit.padrao()
	assert_eq((kit.fonte("texto") as Font).resource_path, alvo, "a fonte do estilo `texto` do UiKit e a mesma Jersey")


# C347: com a fonte em 16 o texto mais longo cabe e nenhum retangulo passa da viewport.
func test_c347_tutorial_e_dica_cabem_na_viewport_180x320() -> void:
	var card: TutorialCard = add_child_autofree(TutorialCard.new())
	card.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	var textos: Array[String] = ["Pise na cor dele.", "Pouso troca a cor.", "Setas e espaco", "diferente"]
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		textos.append_array(TutorialCard.linhas_controle_toque(modo))
	for t in textos:
		assert_lte(TutorialCard.largura_texto(t), TutorialCard.LARGURA_CONTEUDO, "'%s' cabe em 296 px" % t)
	var tela := Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA)
	assert_true(tela.encloses(card.rect_fundo()), "card dentro de 180x320")
	assert_true(tela.encloses(card.rect_pular()), "botao Pular dentro de 180x320")
	var hint: TouchHint = add_child_autofree(TouchHint.new())
	hint.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	for lado in [TouchHint.Lado.ESQUERDA, TouchHint.Lado.DIREITA]:
		var r := hint.rect_bloco(lado)
		assert_true(tela.encloses(r), "bloco da dica %d dentro de 180x320" % lado)
		for modo in [TouchMode.Modo.B]:
			for t in TouchHint.textos_bloco(modo, lado):
				assert_lte(TouchHint.largura_texto(t), r.size.x, "'%s' cabe no bloco" % t)
	var centro := hint.rect_bloco(TouchHint.Lado.CENTRO)
	assert_true(tela.encloses(centro), "bloco central da dica dentro de 180x320")
	for t in TouchHint.textos_bloco(TouchMode.Modo.A, TouchHint.Lado.CENTRO):
		assert_lte(TouchHint.largura_texto(t), centro.size.x, "'%s' cabe no bloco central" % t)


# C348: botoes comportam o rotulo (fonte real) sem corte em 180x320.
func test_c348_play_e_botoes_de_menu_comportam_o_rotulo() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = stage.get_node("ScrollLevel")
	stage.remove_child(scroll)
	scroll.free()
	stage.apply_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	var play := stage.get_node("CanvasLayer/Play") as Control
	var largura_play := UiHelpers.FONTE.get_string_size("Jogar", HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_BOTAO).x
	assert_lte(largura_play, play.get_global_rect().size.x, "'Jogar' cabe no botao")
	var texto_play: Control = stage._play_mov
	assert_gte(play.get_global_rect().size.y, texto_play.get_minimum_size().y, "altura do Play comporta a fonte de 54 px")
	# O Button cresce sozinho ate o minimo do texto; o que a cena declara (offsets) tem de comportar o rotulo por si
	var declarado := _offsets_do_play()
	assert_gte(declarado.size.x, largura_play, "largura declarada do Play comporta 'Jogar'")
	assert_gte(declarado.size.y, texto_play.get_minimum_size().y, "altura declarada do Play comporta a fonte")

	var pausa: PauseOverlay = add_child_autofree(PauseOverlay.new())
	pausa.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	for par in [["> Continuar", pausa.rect_continuar(), PauseOverlay.TAMANHO_CONTINUAR], ["> Opcoes", pausa.rect_opcoes(), UiHelpers.TAMANHO_TEXTO]]:
		var l := UiHelpers.FONTE.get_string_size(par[0], HORIZONTAL_ALIGNMENT_LEFT, -1, par[2]).x
		assert_lte(l, (par[1] as Rect2).size.x, "'%s' cabe no botao da pausa" % par[0])
	# f527 T6 (D5): o terceiro botao do Zen no mesmo estilo dos atuais e o rotulo cabe nele
	pausa.definir_permite_sair(true)
	assert_eq(pausa.rect_sair().size, Vector2(248.0, 52.0), "Sair no estilo 248x52 dos botoes atuais")
	assert_eq(pausa.rect_sair().size, pausa.rect_opcoes().size, "Sair do mesmo tamanho que Opcoes")
	var l_sair := UiHelpers.FONTE.get_string_size("> Sair", HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
	assert_lte(l_sair, pausa.rect_sair().size.x, "'> Sair' cabe no botao da pausa")
	# f665 T2: o quarto botao (Reiniciar) no mesmo estilo 248x52 e o rotulo cabe nele
	pausa.definir_permite_reiniciar(true)
	assert_eq(pausa.rect_reiniciar().size, Vector2(248.0, 52.0), "Reiniciar no estilo 248x52 dos botoes atuais")
	var l_reiniciar := UiHelpers.FONTE.get_string_size("> Reiniciar", HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
	assert_lte(l_reiniciar, pausa.rect_reiniciar().size.x, "'> Reiniciar' cabe no botao da pausa")

	var botao: OpcoesBotao = add_child_autofree(OpcoesBotao.new())
	botao.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	var l_opcoes := UiHelpers.FONTE.get_string_size("> Opcoes", HORIZONTAL_ALIGNMENT_LEFT, -1, OpcoesBotao.TAMANHO_TEXTO).x
	assert_lte(l_opcoes, botao.rect_botao().size.x, "'> Opcoes' cabe no botao do menu")

	var opcoes: OptionsScreen = add_child_autofree(OptionsScreen.new())
	opcoes.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	var l_tutorial := UiHelpers.FONTE.get_string_size("> Ver tutorial", HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TEXTO).x
	assert_lte(l_tutorial, opcoes.rect_ver_tutorial().size.x, "'> Ver tutorial' cabe no botao")
	for nome in TouchMode.NOMES:
		var l_toque := UiHelpers.FONTE.get_string_size("> Toque: %s" % nome, HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TEXTO).x
		assert_lte(l_toque, opcoes.rect_toque().size.x, "'> Toque: %s' cabe no botao" % nome)
	assert_true(Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA).encloses(opcoes.rect_voltar()), "Voltar dentro de 180x320 com 5 itens")


# C516: o rotulo "> Toque: <nome>" de cada nome de NOMES cabe no botao Toque (rect_toque, 112 px) e nos 180 px da tela.
func test_c516_rotulo_do_toque_de_cada_nome_cabe_no_botao_e_na_tela() -> void:
	var opcoes: OptionsScreen = add_child_autofree(OptionsScreen.new())
	opcoes.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	assert_eq(opcoes.rect_toque().size.x, 224.0, "botao Toque tem 224 px de largura")
	assert_gt(TouchMode.NOMES.size(), 0, "ha pelo menos um nome de modo de toque")
	for nome in TouchMode.NOMES:
		var largura := UiHelpers.FONTE.get_string_size("> Toque: %s" % nome, HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TEXTO).x
		assert_lte(largura, opcoes.rect_toque().size.x, "'> Toque: %s' cabe nos 224 px do botao" % nome)
		assert_lte(largura, LARGURA_TELA, "'> Toque: %s' cabe nos 360 px da tela" % nome)


# C1517 [mutacao]: rotulos medidos na Jersey (27 px; Continuar no cta a 54 px) cabem nos 248 px dos botoes da pausa e nos
# 224 px dos das Opcoes.
func test_c1517_rotulos_medidos_de_botao_cabem_em_224_px() -> void:
	var pausa: PauseOverlay = add_child_autofree(PauseOverlay.new())
	pausa.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	pausa.definir_permite_sair(true)
	pausa.definir_permite_reiniciar(true)
	var opcoes: OptionsScreen = add_child_autofree(OptionsScreen.new())
	opcoes.aplicar_layout(Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA))
	var casos: Array = [
		["> Reiniciar", pausa.rect_reiniciar(), UiHelpers.TAMANHO_TEXTO, 248.0],
		["> Continuar", pausa.rect_continuar(), PauseOverlay.TAMANHO_CONTINUAR, 248.0],
		["> Sair", pausa.rect_sair(), UiHelpers.TAMANHO_TEXTO, 248.0],
		["> Ver tutorial", opcoes.rect_ver_tutorial(), UiHelpers.TAMANHO_TEXTO, 224.0]
	]
	for nome in TouchMode.NOMES:
		casos.append(["> Toque: %s" % nome, opcoes.rect_toque(), UiHelpers.TAMANHO_TEXTO, 224.0])
	for caso in casos:
		var largura := UiHelpers.FONTE.get_string_size(caso[0], HORIZONTAL_ALIGNMENT_LEFT, -1, caso[2]).x
		assert_eq((caso[1] as Rect2).size.x, caso[3], "'%s': o botao tem %s px" % [caso[0], str(caso[3])])
		assert_lte(largura, caso[3], "'%s' mede %s px na Jersey e cabe em %s px" % [caso[0], str(largura), str(caso[3])])


# T2 corr1: o Play da Stage usa o papel TAMANHO_BOTAO da escala.
func test_c348_play_da_stage_usa_tamanho_botao() -> void:
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var play := stage.get_node("CanvasLayer/Play") as Button
	assert_eq(play.get_theme_font_size("font_size"), UiHelpers.TAMANHO_BOTAO, "Play = TAMANHO_BOTAO")


# C349: placar com valores de 4 digitos a 16 px cabe nos 180 px do Last/Best.
func test_c349_ultima_e_melhor_pontuacao_de_4_digitos_cabem_em_180() -> void:
	for texto in ["Ultima pontuacao: 1000", "Melhor pontuacao: 1000", "Melhor pontuacao: 9999"]:
		var l := UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
		assert_lte(l, LARGURA_TELA, "'%s' cabe em 180 px sem quebra" % texto)


# C474: com o slider de Sensibilidade (A) o bloco das Opcoes soma 311 px; sem ele (B) segue 260 px. Nenhum retangulo
# do bloco passa da safe area: 180x320 sem recuo (311 px exige a tela inteira) e 180x400 com safe area no topo.
func test_c474_bloco_das_opcoes_cabe_na_safe_area_com_e_sem_sensibilidade() -> void:
	var casos: Array = [
		[Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA)],
		[Vector2(LARGURA_TELA, 800.0), Rect2(0.0, 40.0, LARGURA_TELA, 748.0)],
	]
	for caso in casos:
		for modo in [TouchMode.Modo.B, TouchMode.Modo.A]:
			Global.set_touch_mode(modo, false)
			var o: OptionsScreen = add_child_autofree(OptionsScreen.new())
			var tamanho: Vector2 = caso[0]
			var safe: Rect2 = caso[1]
			o.aplicar_layout(tamanho, safe)
			var altura := 602.0 if modo == TouchMode.Modo.A else 512.0
			assert_almost_eq(o.rect_bloco().size.y, altura, 0.0001, "%s modo %d: bloco de %s px" % [str(tamanho), modo, str(altura)])
			assert_true(safe.encloses(o.rect_bloco()), "%s modo %d: bloco inteiro dentro da safe area" % [str(tamanho), modo])
			var rets: Array[Rect2] = [
				o.rect_music(), o.rect_sfx(), o.rect_sensibilidade(), o.rect_toque(), o.rect_ver_tutorial(), o.rect_privacidade(), o.rect_voltar()
			]
			for r in rets:
				if r.size == Vector2.ZERO:
					continue
				assert_true(safe.encloses(r), "%s modo %d: %s dentro da safe area" % [str(tamanho), modo, str(r)])
			assert_eq(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), modo == TouchMode.Modo.A, "%s: Sensibilidade so no A" % str(tamanho))
	Global.set_touch_mode(TouchMode.Modo.B, false)


# Luminancia relativa WCAG de uma cor sRGB.
func _luminancia(c: Color) -> float:
	var lin: Array[float] = []
	for canal: float in [c.r, c.g, c.b]:
		lin.append(canal / 12.92 if canal <= 0.03928 else pow((canal + 0.055) / 1.055, 2.4))
	return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]


func _contraste(a: Color, b: Color) -> float:
	var la := _luminancia(a)
	var lb := _luminancia(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


# Cor do miolo da textura do kit (o fundo real sob o rotulo).
func _miolo(tex: Texture2D) -> Color:
	var img := tex.get_image()
	return img.get_pixel(img.get_width() / 2, img.get_height() / 2)


# C1168: setas (48x48) e OK >= 24x24 com folga >= 2 px da borda e da safe area; contraste AA >= 4.5:1 do texto sobre a
# pele do kit (miolo medido na textura real: branco no painel, tinta do botao no botao e na base da seta).
func test_c1168_alvos_da_modos_screen_tem_tamanho_folga_e_contraste_aa() -> void:
	var tela: ModosScreen = add_child_autofree(ModosScreen.new())
	var casos: Array = [
		[Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 0.0, LARGURA_TELA, ALTURA_TELA)],
		[Vector2(LARGURA_TELA, ALTURA_TELA), Rect2(0.0, 40.0, LARGURA_TELA, 588.0)],
		[Vector2(LARGURA_TELA, 800.0), Rect2(0.0, 0.0, LARGURA_TELA, 800.0)],
	]
	for caso in casos:
		var tamanho: Vector2 = caso[0]
		var safe: Rect2 = caso[1]
		tela.aplicar_layout(tamanho, safe)
		for par in [["seta esq", tela.rect_seta_esq(), 48.0], ["seta dir", tela.rect_seta_dir(), 48.0], ["OK", tela.rect_ok(), 24.0]]:
			var r: Rect2 = par[1]
			assert_gte(r.size.x, par[2], "C1168: %s largura >= %s em %s" % [par[0], par[2], str(safe)])
			assert_gte(r.size.y, par[2], "C1168: %s altura >= %s em %s" % [par[0], par[2], str(safe)])
			assert_true(safe.grow(-2.0).encloses(r), "C1168: %s com folga de 2 px da safe area %s (%s)" % [par[0], str(safe), str(r)])
			assert_true(Rect2(Vector2.ZERO, tamanho).grow(-2.0).encloses(r), "C1168: %s com folga de 2 px da borda da tela %s" % [par[0], str(tamanho)])
	# Cores lidas do estilo do ui.json (nao de constante): texto da placa sobre a placa, rotulo (#fffdf5) sobre o botao
	# normal e apertado (OK e setas usam a peca `botao`)
	var kit := UiHelpers.kit()
	var rotulo := kit.label_settings("rotulo").font_color
	assert_gte(_contraste(UiHelpers.cor_texto_campo(), _miolo(kit.textura_peca("placa"))), 4.5, "C1168: texto da placa sobre a placa AA")
	assert_gte(_contraste(rotulo, _miolo(kit.textura_peca("botao", "normal"))), 4.5, "C1168: rotulo do OK AA")
	assert_gte(_contraste(rotulo, _miolo(kit.textura_peca("botao", "apertado"))), 4.5, "C1168: rotulo do OK pressionado AA")
	assert_gte(_contraste(rotulo, _miolo(kit.textura_peca("botao", "normal"))), 4.5, "C1168: rotulo da seta AA")
	assert_gte(_contraste(rotulo, _miolo(kit.textura_peca("botao", "apertado"))), 4.5, "C1168: rotulo da seta pressionada AA")


# C1524 [mutacao]: contraste do rotulo (#fffdf5) sobre o miolo do botao e da cor desligada (#e4e8ee) sobre o miolo do
# botao desligado, ambas lidas do estilo `rotulo` do ui.json (nao de constante removida)
func test_c1524_contraste_do_rotulo_normal_e_desligado_lido_do_estilo() -> void:
	var kit := UiHelpers.kit()
	var rotulo := kit.label_settings("rotulo").font_color
	assert_eq(rotulo, Color.html("#fffdf5"), "cor do rotulo = #fffdf5 do estilo")
	var desligado := kit.cor_desligado("rotulo") as Color
	assert_eq(desligado, Color.html("#e4e8ee"), "cor desligada = #e4e8ee do estilo")
	assert_gte(_contraste(rotulo, _miolo(kit.textura_peca("botao", "normal"))), 4.5, "C1524: #fffdf5 sobre o miolo do botao normal AA")
	# Estado desligado + texto de 27 px (>= 24 px = texto grande do WCAG): limite de 3:1 (medido 3,45:1)
	assert_gte(_contraste(desligado, _miolo(kit.textura_peca("botao", "desligado"))), 3.0, "C1524: #e4e8ee sobre o miolo do botao desligado (texto grande, 3:1)")
