extends GutTest

# f754 T2: TutorialAula (pecas visuais da aula). Passos reais lidos de assets/tutorial/primeira_partida.json via
# TutorialPassoDados; tempos e deslocamentos esperados escritos aqui a partir do JSON (gestos.toque/arrasta), nao lidos
# da peca. O palco e da Stage (T20/T3): aqui o alvo entra como Vector2 ou null ("sem alvo").

const CAMINHO := "res://assets/tutorial/primeira_partida.json"
const SEM_ALVO = null


func _json() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CAMINHO)) as Dictionary


func _dado_passo(id: String) -> Dictionary:
	for p: Variant in (_json()["passos"] as Array):
		if (p as Dictionary)["id"] == id:
			var r := TutorialPassoDados.de_passo(p as Dictionary)
			assert_true(r["ok"], "passo %s vira dado: %s" % [id, str(r.get("erro", ""))])
			return r.get("dado", {})
	fail_test("passo %s nao existe no JSON" % id)
	return {}


func _nova(dado: Dictionary, alvo: Variant = SEM_ALVO, viewport: Vector2 = Vector2(360, 640), safe: Rect2 = Rect2()) -> TutorialAula:
	var aula := TutorialAula.new()
	add_child_autofree(aula)
	assert_true(aula.montar(dado, alvo, viewport, safe), "montar: %s" % aula.erro)
	aula.congelar(true)
	return aula


func _controles(no: Node, saida: Array[Control]) -> void:
	for filho: Node in no.get_children():
		if filho is Control:
			saida.append(filho as Control)
		_controles(filho, saida)


# C1835 [mutacao]
func test_nenhuma_peca_rouba_toque_so_o_pular_e_stop() -> void:
	var aula := _nova(_dado_passo("andar"), Vector2(96, 420))
	aula.mostrar_check(Vector2(180, 500))
	var todos: Array[Control] = [aula]
	_controles(aula, todos)
	var stops := 0
	for c: Control in todos:
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			stops += 1
			assert_true(c == aula.pular, "so o Pular e STOP, achei %s" % c.get_class())
		else:
			assert_eq(c.mouse_filter, Control.MOUSE_FILTER_IGNORE, "peca %s ignora o mouse" % c.get_class())
	assert_eq(stops, 1, "exatamente 1 peca STOP (o Pular)")
	assert_true(aula.pular.visible, "o passo andar tem Pular")
	for peca: Control in [aula.veu, aula.frase, aula.dedo, aula.aponta, aula.check]:
		assert_eq(peca.mouse_filter, Control.MOUSE_FILTER_IGNORE, "veu/frase/dedo/aponta/check IGNORE")


# C1836 [mutacao]
func test_sem_alvo_o_aponta_fica_invisivel_nao_em_0_0() -> void:
	var sem := _nova(_dado_passo("andar"), SEM_ALVO)
	assert_false(sem.aponta.visible, "sem alvo: aponta invisivel")
	assert_false(sem.rects().has("aponta"), "sem alvo: aponta fora dos retangulos visiveis")
	var com := _nova(_dado_passo("cor"), Vector2(96, 420))
	assert_true(com.aponta.visible, "com alvo: aponta visivel")
	assert_true(com.aponta.position != Vector2.ZERO, "com alvo: aponta fora de (0,0)")
	assert_true(com.aponta.position.y + com.aponta.size.y <= 420.0, "aponta fica acima do topo do alvo (y=420)")
	assert_almost_eq(com.aponta.position.x + com.aponta.size.x / 2.0, 96.0, 1.0, "aponta centrado no x do alvo")


# C1837
func test_gesto_toque_anima_o_dedo_dois_quadros_alternam() -> void:
	var aula := _nova(_dado_passo("pular"))
	var quadros := UiHelpers.kit().icone_texturas("dedo")
	assert_eq(quadros.size(), 2, "o kit tem 2 quadros de dedo")
	assert_true(quadros[0] != quadros[1], "os 2 quadros sao diferentes")
	assert_true(aula.dedo.visible, "passo pular mostra o dedo")
	# gestos.toque do JSON: 350 ms quadro 0, 200 ms quadro 1, 250 ms quadro 0
	assert_eq(aula.dedo.texture, quadros[0], "t=0: quadro 0")
	aula.avancar(400.0)
	assert_eq(aula.dedo.texture, quadros[1], "t=400: quadro 1")
	aula.avancar(200.0)
	assert_eq(aula.dedo.texture, quadros[0], "t=600: volta ao quadro 0")
	aula.avancar(800.0)
	assert_eq(aula.dedo.texture, quadros[0], "t=1400 = 200 do proximo ciclo (laco): quadro 0")
	aula.avancar(550.0)
	assert_eq(aula.dedo.texture, quadros[1], "t=1950 = 350 do 3o ciclo (laco): quadro 1")


# C1838
func test_gesto_arrasta_move_o_dedo_na_direcao_dele() -> void:
	var aula := _nova(_dado_passo("andar"))
	# gesto em [56,440], ponta [15,11]: a ponta do dedo fica em `em`
	assert_eq(aula.dedo.position, Vector2(56 - 15, 440 - 11), "t=0: ponta do dedo sobre o ponto do gesto")
	aula.avancar(1000.0)
	# gestos.arrasta: 250+150 parados, 600 ms com move [44,0]
	assert_eq(aula.dedo.position.x - (56 - 15), 44.0, "arrasta: dedo andou 44 px para a direita")
	assert_eq(aula.dedo.position.y, 440.0 - 11.0, "arrasta: sem deslocamento vertical")


# C1839
func test_gesto_arrasta_esq_move_o_dedo_na_direcao_oposta_de_arrasta() -> void:
	var dado := _dado_passo("andar")
	dado["gesto"] = "arrasta_esq"
	var aula := _nova(dado)
	assert_eq(aula.dedo.position.x, 56.0 - 15.0, "arrasta_esq: mesma origem do gesto")
	aula.avancar(1000.0)
	assert_eq(aula.dedo.position.x - (56 - 15), -44.0, "arrasta_esq: dedo andou 44 px para a esquerda")
	assert_eq(aula.dedo.position.y, 440.0 - 11.0, "arrasta_esq: sem deslocamento vertical")


func test_congelar_para_a_animacao_no_repouso() -> void:
	var aula := _nova(_dado_passo("andar"), Vector2(96, 420))
	aula.avancar(1000.0)
	aula.congelar(true)
	var repouso := aula.dedo.position
	assert_eq(repouso, Vector2(56 - 15, 440 - 11), "congelar leva o dedo ao repouso (t=0)")
	aula._process(0.7)
	assert_eq(aula.dedo.position, repouso, "congelado: _process nao anima")
	aula.congelar(false)
	aula._process(1.0)
	assert_ne(aula.dedo.position, repouso, "descongelado: _process anima")


func test_passo_sem_gesto_nem_veu_nao_mostra_dedo_nem_veu() -> void:
	var aula := _nova(_dado_passo("cor"), Vector2(96, 420))
	assert_false(aula.dedo.visible, "cor: sem gesto, sem dedo")
	assert_false(aula.veu.visible, "cor: sem veu")
	assert_true(aula.frase.visible, "cor: frase")
	assert_eq(aula.frase.text, "Pise na sua cor", "frase do JSON")
	assert_false(aula.check.visible, "check nasce escondido")
	aula.mostrar_check(Vector2(180, 500))
	assert_true(aula.check.visible, "mostrar_check mostra")
	assert_true(aula.check.position.y + aula.check.size.y <= 500.0, "check fica sobre o jogador")
	aula.esconder_check()
	assert_false(aula.check.visible, "esconder_check esconde")


func test_pular_emite_sinal_e_rect_pular() -> void:
	var aula := _nova(_dado_passo("andar"))
	var avisos: Array[int] = []
	aula.pular_pressionado.connect(func() -> void: avisos.append(1))
	aula.pular.pressed.emit()
	assert_eq(avisos.size(), 1, "Pular emite pular_pressionado")
	# nos do JSON: botao Pular x 264, y 8, w 88, h 48
	assert_eq(aula.rect_pular(), Rect2(264, 8, 88, 48), "rect_pular = retangulo do JSON")


# C1840 [mutacao]
func test_layout_cabe_em_360x640_e_nos_retratos_do_safe() -> void:
	var viewports: Array[Vector2] = [Vector2(360, 640), Vector2(360, 800), Vector2(360, 924), Vector2(360, 779)]
	var passos := _json()["passos"] as Array
	for vp: Vector2 in viewports:
		var tela := Rect2(Vector2.ZERO, vp)
		var janela := vp * 3.0
		var seguro := VisibleArea.safe_rect(vp, Rect2(0, 99, janela.x, janela.y - 99 - 60), janela)
		for safe: Rect2 in [Rect2(), seguro]:
			var area := tela if safe.size == Vector2.ZERO else safe
			for p: Variant in passos:
				var dado := _dado_passo(String((p as Dictionary)["id"]))
				var aula := _nova(dado, Vector2(96, 420), vp, safe)
				aula.mostrar_check(Vector2(180, 500))
				var rs := aula.rects()
				var onde := "%s viewport %s safe %s" % [dado["id"], vp, safe]
				for nome: String in rs:
					assert_true(tela.encloses(rs[nome] as Rect2), "%s dentro da viewport: %s %s" % [nome, rs[nome], onde])
				for nome: String in ["frase", "pular"]:
					assert_true(area.encloses(rs[nome] as Rect2), "%s dentro do safe: %s %s" % [nome, rs[nome], onde])
				# y do JSON (Pular 8, frase 84) desce o recorte do safe (entalhe), nao fica colado no topo dele
				assert_eq((rs["pular"] as Rect2).position.y, 8.0 + area.position.y, "pular desce o recuo do safe: %s" % onde)
				# a caixa do JSON (y 84, h 40) cresce igual para cima e para baixo quando a linha e mais alta que ela (corr1 #5)
				var frase_r := rs["frase"] as Rect2
				assert_eq(frase_r.position.y + floorf((frase_r.size.y - 40.0) / 2.0), 84.0 + area.position.y, "frase desce o recuo do safe: %s" % onde)
	var longa := ""
	for p: Variant in passos:
		var frase := String((p as Dictionary)["texto"])
		if frase.split(" ", false).size() == 4 and frase.length() > longa.length():
			longa = frase
	assert_eq(longa, "Pise na sua cor", "frase de 4 palavras mais longa do JSON")
	var dado_longo := _dado_passo("cor")
	assert_eq(dado_longo["frase"], longa, "passo cor traz a frase mais longa")
	var aula_longa := _nova(dado_longo, Vector2(96, 420))
	assert_true(aula_longa.frase.get_minimum_size().x <= 360.0, "frase de 4 palavras nao passa da largura 360")
	assert_true(aula_longa.frase.get_minimum_size().x <= aula_longa.frase.size.x, "frase cabe na caixa do JSON")


# C1877 [mutacao]: o `check` do passo N some ao montar o passo N+1 (`montar` esconde o `check`)
func test_c1877_montar_o_passo_seguinte_esconde_o_check_do_anterior() -> void:
	var aula := _nova(_dado_passo("andar"), Vector2(96, 420))
	aula.mostrar_check(Vector2(180, 500))
	assert_true(aula.check.visible, "fixture: o check do passo andar esta na tela")
	assert_true(aula.montar(_dado_passo("pular"), SEM_ALVO), "montar o passo seguinte: %s" % aula.erro)
	assert_false(aula.check.visible, "C1877: montar o passo N+1 esconde o check do passo N")
	assert_false(aula.rects().has("check"), "C1877: o check fora dos retangulos visiveis")


# C5552 [mutacao]: o check do passo de toque esconde o `dedo` (e o `aponta`), como ja escondia o `aponta`
func test_c5552_mostrar_check_esconde_dedo_e_aponta_fora_dos_rects() -> void:
	var aula := _nova(_dado_passo("pular"), Vector2(96, 420))
	assert_true(aula.dedo.visible, "pre-condicao: o passo de toque monta com o dedo visivel")
	aula.mostrar_check(Vector2(180, 500))
	assert_false(aula.dedo.visible, "C5552: mostrar_check esconde o dedo")
	assert_false(aula.aponta.visible, "C5552: mostrar_check esconde o aponta")
	assert_false(aula.rects().has("dedo"), "C5552: o dedo fora dos retangulos visiveis")
	assert_false(aula.rects().has("aponta"), "C5552: o aponta fora dos retangulos visiveis")


# C5553: o `montar` do passo de toque seguinte (depois de um check) traz o `dedo` de volta
func test_c5553_montar_o_passo_de_toque_seguinte_traz_o_dedo_de_volta() -> void:
	var aula := _nova(_dado_passo("andar"), Vector2(96, 420))
	aula.mostrar_check(Vector2(180, 500))
	assert_false(aula.dedo.visible, "fixture: o check escondeu o dedo do passo andar")
	assert_true(aula.montar(_dado_passo("pular"), SEM_ALVO), "montar o passo de toque seguinte: %s" % aula.erro)
	assert_true(aula.dedo.visible, "C5553: o passo de toque seguinte mostra o dedo de novo")
	assert_true(aula.rects().has("dedo"), "C5553: o dedo volta aos retangulos visiveis")


func _caixa_da_frase(dado: Dictionary) -> Dictionary:
	for no: Variant in (dado["nos"] as Array):
		if (no as Dictionary).get("tipo") == "texto":
			return no as Dictionary
	fail_test("passo sem no de texto")
	return {}


# T2.corr1 (09 #5): contorno da frase = `contorno` do kit em px POR LADO (como o storyboard da esteira). O `outline_size` do
# Godot e 1/4 disso; o kit (`UiKit.label_settings`) ja multiplica, entao a frase herda e o crescimento medido do glifo no
# TextServer (2 lados) deve ser 2 x 2 px.
func test_corr1_frase_tem_o_contorno_do_kit_em_px_por_lado_como_o_storyboard() -> void:
	var aula := _nova(_dado_passo("andar"))
	var ls := aula.frase.label_settings
	var servidor := TextServerManager.get_primary_interface()
	var rid: RID = ls.font.get_rids()[0]
	var glifo: int = servidor.font_get_glyph_index(rid, ls.font_size, ord("H"), 0)
	var sem_contorno: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, 0), glifo)
	var com_contorno: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, ls.outline_size), glifo)
	assert_eq(com_contorno.x - sem_contorno.x, 4.0, "contorno da frase: 2 px por lado (nome.contorno do ui.json)")
	assert_eq(com_contorno.y - sem_contorno.y, 4.0, "contorno da frase: 2 px por lado na altura tambem")
	var outros := UiHelpers.kit().label_settings("nome")
	assert_eq(outros.outline_size, 8, "o kit inteiro da contorno x 4 no outline_size (T2.corr2)")
	assert_eq(ls.outline_size, outros.outline_size, "a frase usa o mesmo outline_size do kit")


# T2.corr1 (09 #5): a linha da frase fica com o centro das maiusculas no centro da caixa do JSON (storyboard), nao no topo dela
func test_corr1_frase_centra_as_maiusculas_na_caixa_do_json() -> void:
	var dado := _dado_passo("andar")
	var caixa := _caixa_da_frase(dado)
	var aula := _nova(dado)
	var ls := aula.frase.label_settings
	var servidor := TextServerManager.get_primary_interface()
	var rid: RID = ls.font.get_rids()[0]
	var glifo: int = servidor.font_get_glyph_index(rid, ls.font_size, ord("H"), 0)
	var tamanho: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, 0), glifo)
	var deslocamento: Vector2 = servidor.font_get_glyph_offset(rid, Vector2i(ls.font_size, 0), glifo)
	var topo_da_linha: float = aula.frase.position.y + (aula.frase.size.y - aula.frase.get_minimum_size().y) / 2.0
	var base: float = topo_da_linha + ls.font.get_ascent(ls.font_size)
	var centro_maiuscula: float = base + deslocamento.y + tamanho.y / 2.0
	var centro_caixa: float = float(caixa["y"]) + float(caixa["h"]) / 2.0
	assert_almost_eq(centro_maiuscula, centro_caixa, 1.5, "maiusculas centradas na caixa do JSON (y %s h %s)" % [caixa["y"], caixa["h"]])


# C1841 [mutacao]
func test_veu_na_zona_com_opacidade_e_cor_lidas_do_dado_do_passo() -> void:
	var andar := _nova(_dado_passo("andar"))
	# nos do passo andar: veu #fffdf5 0.14 em x 0, y 64, w 180
	assert_true(andar.veu.visible, "andar tem veu")
	assert_eq(Color(andar.veu.color, 1.0), Color.html("#fffdf5"), "veu cor #fffdf5 do JSON")
	assert_almost_eq(andar.veu.color.a, 0.14, 0.001, "veu opacidade 0.14 do JSON")
	assert_eq(andar.veu.position.x, 0.0, "veu do andar na zona esquerda")
	assert_eq(andar.veu.size.x, 180.0, "veu do andar com 180 de largura")
	var pular := _nova(_dado_passo("pular"))
	assert_eq(pular.veu.position.x, 180.0, "veu do pular na zona direita")
	assert_almost_eq(pular.veu.color.a, 0.14, 0.001, "veu do pular: opacidade 0.14")
	var sintetico := _dado_passo("andar")
	sintetico["veu"] = {"tipo": "veu", "cor": "#102030", "opacidade": 0.5, "x": 10, "y": 20, "w": 100, "h": 200}
	var outro := _nova(sintetico)
	assert_eq(Color(outro.veu.color, 1.0), Color.html("#102030"), "veu segue a cor do dado, nao constante")
	assert_almost_eq(outro.veu.color.a, 0.5, 0.001, "veu segue a opacidade do dado, nao constante")
	assert_eq(Rect2(outro.veu.position, outro.veu.size), Rect2(10, 20, 100, 200), "veu segue o retangulo do dado")


# f776 T5: roteiro de teclado real (`primeira_partida_teclado.json`, 10 passos, nos `tecla` com `ancora: base`)
const CAMINHO_TECLADO := "res://assets/tutorial/primeira_partida_teclado.json"


func _passo_teclado(id: String) -> Dictionary:
	var json := JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_TECLADO)) as Dictionary
	for p: Variant in (json["passos"] as Array):
		if (p as Dictionary)["id"] == id:
			var r := TutorialPassoDados.de_passo(p as Dictionary)
			assert_true(r["ok"], "passo de teclado %s vira dado: %s" % [id, str(r.get("erro", ""))])
			return r.get("dado", {})
	fail_test("passo de teclado %s nao existe no JSON" % id)
	return {}


func _nos_tecla(dado: Dictionary) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	for no: Variant in (dado["nos"] as Array):
		if (no as Dictionary).get("peca") == "tecla":
			saida.append(no as Dictionary)
	return saida


# C2016 [mutacao]: o no `ESPAÇO` (`botao` com `texto`) nao vira Pular; o Pular fica no `botao_hud` e so ele recebe o clique
func test_c2016_espaco_nao_vira_pular_o_pular_e_o_botao_hud_e_so_ele_fecha_a_aula() -> void:
	var dado := _passo_teclado("pular")
	assert_eq(_nos_tecla(dado).size(), 1, "fixture: o passo pular de teclado tem a tecla ESPAÇO")
	assert_eq(String(_nos_tecla(dado)[0]["texto"]), "ESPAÇO", "fixture: a tecla do passo pular e a ESPAÇO")
	var aula := _nova(dado)
	assert_true(aula.pular.visible, "C2016: o passo de teclado tem Pular")
	assert_eq(aula.rect_pular(), Rect2(264, 8, 88, 48), "C2016: o Pular fica em x 264 y 8 w 88 h 48 (nao na tecla ESPAÇO)")
	var espaco := aula.rects_teclas()["tecla_espaco"] as Rect2
	assert_ne(aula.rect_pular(), espaco, "C2016: o Pular nao e o retangulo da tecla ESPAÇO")
	var fechou: Array[int] = []
	aula.pular_pressionado.connect(func() -> void: fechou.append(1))
	aula.pular.pressed.emit()
	assert_eq(fechou.size(), 1, "C2016: o Pular emite o sinal que fecha a aula")
	var todos: Array[Control] = [aula]
	_controles(aula, todos)
	for c: Control in todos:
		if c != aula.pular and c.mouse_filter == Control.MOUSE_FILTER_STOP:
			fail_test("C2016: so o Pular recebe clique, mas %s tambem e STOP" % c.get_class())


# C2017: as teclas do passo vem do JSON real (contagem, posicao, estado `normal`) e nenhuma intercepta input
func test_c2017_teclas_do_passo_vem_do_json_real_no_estado_normal_e_nao_interceptam_input() -> void:
	var json := JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_TECLADO)) as Dictionary
	var total := 0
	for p: Variant in (json["passos"] as Array):
		var id := String((p as Dictionary)["id"])
		var dado := _passo_teclado(id)
		var esperadas := _nos_tecla(dado)
		var aula := _nova(dado)
		assert_eq(aula.teclas.size(), esperadas.size(), "C2017: %s: contagem de teclas = a do JSON" % id)
		var rects := aula.rects_teclas()
		for no: Dictionary in esperadas:
			total += 1
			# ancora base em viewport 360x640: o y do JSON vale como esta
			assert_eq(rects[String(no["id"])], Rect2(float(no["x"]), float(no["y"]), float(no["w"]), float(no["h"])), "C2017: %s: %s na posicao do JSON" % [id, no["id"]])
		for t: Control in aula.teclas:
			assert_eq(t.get_meta(&"estado"), "normal", "C2017: %s: tecla no estado normal" % id)
			assert_true(t.visible, "C2017: %s: tecla visivel" % id)
			assert_eq(t.mouse_filter, Control.MOUSE_FILTER_IGNORE, "C2017: %s: a tecla nao intercepta input" % id)
		var todos: Array[Control] = [aula]
		_controles(aula, todos)
		for c: Control in todos:
			if c.mouse_filter == Control.MOUSE_FILTER_STOP:
				assert_true(c == aula.pular, "C2017: %s: so o Pular e STOP" % id)
	assert_gt(total, 10, "fixture: o JSON de teclado tem teclas em varios passos")


# C2017: a base do JSON (ancora base) acompanha o fundo do viewport/safe maior; a tecla nunca sai da tela
func test_c2017_teclas_ancoradas_na_base_acompanham_o_fundo_e_cabem_na_tela() -> void:
	for vp: Vector2 in [Vector2(360, 640), Vector2(360, 800), Vector2(360, 924)]:
		var aula := _nova(_passo_teclado("cor"), Vector2(96, 420), vp)
		var tela := Rect2(Vector2.ZERO, vp)
		for id: String in aula.rects_teclas():
			var r := aula.rects_teclas()[id] as Rect2
			assert_true(tela.encloses(r), "tecla %s dentro da viewport %s: %s" % [id, vp, r])
			assert_eq(r.end.y, vp.y - 8.0, "tecla %s a 8 px do fundo em %s" % [id, vp])
	var troca := _nova(_passo_teclado("andar"))
	var antes := troca.teclas.size()
	troca.montar(_passo_teclado("pular"), SEM_ALVO)
	assert_eq(antes, 2, "fixture: andar tem 2 setas")
	assert_eq(troca.teclas.size(), 1, "montar o passo seguinte troca as teclas (nao acumula)")
