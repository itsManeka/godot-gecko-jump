extends GutTest

# f750 T2: UiKit le o ui.json do kit como dado (pecas, estados, estilos de texto, movimento).

const PASTA_KIT := "res://assets/ui/kit/"
const USER_JSON := "user://ui_kit_leitor_teste.json"
const PECAS: Array[String] = ["aba", "botao", "botao_hud", "campo", "cheio", "cta", "linha", "placa", "trilho"]
const ESTADOS: Array[String] = ["normal", "apertado", "desligado", "foco"]

var _kit: UiKit


func before_each() -> void:
	_kit = UiKit.carregar(PASTA_KIT + "ui.json")


func after_each() -> void:
	if FileAccess.file_exists(USER_JSON):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_JSON))


func _imagem(caminho: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path(caminho))


func _margens(s: StyleBoxTexture) -> Array[int]:
	return [
		int(s.texture_margin_left),
		int(s.texture_margin_right),
		int(s.texture_margin_top),
		int(s.texture_margin_bottom)
	]


## Grava em user:// o ui.json do kit depois de `mutar` e devolve o kit carregado dali.
func _kit_adulterado(mutar: Callable) -> UiKit:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PASTA_KIT + "ui.json"))
	mutar.call(dados)
	var arq := FileAccess.open(USER_JSON, FileAccess.WRITE)
	arq.store_string(JSON.stringify(dados))
	arq.close()
	return UiKit.carregar(USER_JSON, PASTA_KIT)


func test_kit_padrao_carrega_com_9_pecas() -> void:
	assert_true(_kit.ok, "kit carrega: %s" % _kit.erro)
	assert_eq(_kit.pecas().size(), 10, "10 pecas")
	assert_true(UiKit.padrao().ok, "kit padrao carrega")


func test_c1506_foco_mede_o_png_real_46x50_com_folga_3_do_json() -> void:
	for peca in ["botao", "aba", "botao_hud"]:
		var png := _imagem("%s%s-foco.png" % [PASTA_KIT, peca])
		assert_eq(png.get_size(), Vector2i(46, 50), "%s-foco.png real = 40x44 + 3 px por lado" % peca)
		var s := _kit.estilo_peca(peca, "foco")
		assert_eq(Vector2i(s.texture.get_size()), png.get_size(), "%s foco: textura do estilo = PNG real" % peca)
		assert_eq(_kit.folga(peca), 3, "%s: folga lida do JSON" % peca)
		assert_eq(s.expand_margin_left, 3.0, "%s foco: expand_margin esq = folga 3 (nunca 2)" % peca)
		assert_eq(s.expand_margin_right, 3.0, "%s foco: expand_margin dir = folga 3 (nunca 2)" % peca)
		assert_eq(s.expand_margin_top, 3.0, "%s foco: expand_margin cima = folga 3 (nunca 2)" % peca)
		assert_eq(s.expand_margin_bottom, 3.0, "%s foco: expand_margin baixo = folga 3 (nunca 2)" % peca)
		assert_eq(
			Vector2i(s.texture.get_size()),
			_kit.tamanho(peca) + Vector2i(2, 2) * _kit.folga(peca),
			"%s foco: PNG = peca + 2 x folga" % peca
		)
		var normal_png := _imagem("%s%s-normal.png" % [PASTA_KIT, peca])
		assert_eq(normal_png.get_size(), Vector2i(46, 50), "%s-normal.png tambem tem a folga (borda transparente)" % peca)
		assert_eq(_kit.estilo_peca(peca, "normal").expand_margin_left, 3.0, "%s normal: corpo alinhado ao do foco" % peca)
	assert_eq(_kit.estilo_peca("placa", "foco").expand_margin_left, 0.0, "placa: folga 0 no JSON, sem expand")
	assert_false(UiKit.new().get_script().get_script_constant_map().has("FOCO_FOLGA"), "UiKit nao tem FOCO_FOLGA")


func test_c1506_folga_vem_do_json_nao_de_constante() -> void:
	var kit := _kit_adulterado(func(d: Dictionary) -> void: d["pecas"]["botao"]["folga"] = 5)
	assert_true(kit.ok, "kit adulterado carrega: %s" % kit.erro)
	assert_eq(kit.estilo_peca("botao", "foco").expand_margin_left, 5.0, "expand_margin segue o folga do JSON")


func test_todas_as_pecas_e_estados_batem_com_o_json() -> void:
	for peca in PECAS:
		var m := _kit.margens(peca)
		var folga := _kit.folga(peca)
		for estado in ESTADOS:
			var s := _kit.estilo_peca(peca, estado)
			assert_not_null(s, "%s-%s: estilo" % [peca, estado])
			assert_eq(
				_margens(s),
				[int(m["esquerda"]), int(m["direita"]), int(m["cima"]), int(m["baixo"])],
				"%s-%s: margens = as do JSON" % [peca, estado]
			)
			var esperado := _kit.tamanho(peca) + Vector2i(2, 2) * folga
			assert_lt(_margens(s)[0] + _margens(s)[1], esperado.x, "%s-%s: esq+dir cabem na largura do PNG" % [peca, estado])
			assert_lt(_margens(s)[2] + _margens(s)[3], esperado.y, "%s-%s: cima+baixo cabem na altura do PNG" % [peca, estado])
			assert_eq(Vector2i(s.texture.get_size()), esperado, "%s-%s: tamanho da textura" % [peca, estado])
			assert_eq(s.expand_margin_left, float(folga), "%s-%s: expand = folga" % [peca, estado])


func test_c1507_margens_de_botao_cta_e_placa_lidas_do_json() -> void:
	var botao := _margens(_kit.estilo_peca("botao"))
	assert_eq("%d/%d/%d/%d" % botao, "17/17/17/19", "botao margens")
	var cta := _margens(_kit.estilo_peca("cta"))
	assert_eq("%d/%d/%d/%d" % cta, "23/23/23/27", "cta margens")
	var placa := _margens(_kit.estilo_peca("placa"))
	assert_eq("%d/%d/%d/%d" % placa, "14/14/14/14", "placa margens")
	var kit := _kit_adulterado(func(d: Dictionary) -> void: d["pecas"]["botao"]["margens"]["cima"] = 9)
	assert_eq(_margens(kit.estilo_peca("botao"))[2], 9, "margem cima segue o JSON, nao constante")


func test_c1506_borda_de_folga_dos_estados_sem_foco_e_transparente() -> void:
	for peca in ["botao", "aba", "botao_hud", "cta", "campo", "linha"]:
		var folga := _kit.folga(peca)
		var corpo := Rect2i(Vector2i(folga, folga), _kit.tamanho(peca))
		for estado in ["normal", "apertado", "desligado"]:
			var usado := _imagem("%s%s-%s.png" % [PASTA_KIT, peca, estado]).get_used_rect()
			assert_true(corpo.encloses(usado), "%s-%s: pixel visivel %s dentro do corpo %s" % [peca, estado, usado, corpo])


func test_c1508_estado_fora_dos_quatro_devolve_normal() -> void:
	var normal := _kit.estilo_peca("botao", "normal")
	for ruim in ["pressed", "disabled", "focus", "", "APERTADO"]:
		var s := _kit.estilo_peca("botao", ruim)
		assert_eq(s.texture.resource_path, normal.texture.resource_path, "estado '%s' cai em normal" % ruim)
		assert_eq(s.expand_margin_left, normal.expand_margin_left, "estado '%s' = mesma folga do normal" % ruim)
	assert_ne(_kit.estilo_peca("botao", "apertado").texture, normal.texture, "apertado e outra textura")


func test_c1509_ui_json_ausente_falha_alto() -> void:
	var kit := UiKit.carregar("user://nao_existe_ui_kit.json")
	assert_false(kit.ok, "kit sem arquivo nao fica ok")
	assert_true(kit.erro.contains("nao encontrado"), "erro explicito: %s" % kit.erro)
	assert_null(kit.estilo_peca("botao"), "sem default silencioso: estilo null")
	assert_eq(kit.pecas().size(), 0, "sem pecas inventadas")


func test_c1509_chave_obrigatoria_faltando_falha_alto() -> void:
	var sem_margens := _kit_adulterado(func(d: Dictionary) -> void: (d["pecas"]["botao"] as Dictionary).erase("margens"))
	assert_false(sem_margens.ok, "sem 'margens' nao fica ok")
	assert_true(sem_margens.erro.contains("margens"), "erro cita a chave: %s" % sem_margens.erro)
	assert_null(sem_margens.estilo_peca("botao"), "estilo null, sem default")
	var sem_escala := _kit_adulterado(func(d: Dictionary) -> void: (d["estilos"]["rotulo"] as Dictionary).erase("escala"))
	assert_false(sem_escala.ok, "sem 'escala' nao fica ok")
	assert_true(sem_escala.erro.contains("escala"), "erro cita a chave: %s" % sem_escala.erro)
	var sem_movimento := _kit_adulterado(func(d: Dictionary) -> void: d.erase("movimento"))
	assert_false(sem_movimento.ok, "sem 'movimento' nao fica ok")
	assert_true(sem_movimento.erro.contains("movimento"), "erro cita a chave: %s" % sem_movimento.erro)


func test_movimento_pop_px_vazio_falha_alto() -> void:
	var kit := _kit_adulterado(func(d: Dictionary) -> void: d["movimento"]["pop"]["px"] = [])
	assert_false(kit.ok, "pop.px vazio nao fica ok (dividiria por zero no UiMovimento.pop)")
	assert_true(kit.erro.contains("pop.px"), "erro cita a chave: %s" % kit.erro)


func test_movimento_pop_px_que_nao_e_lista_falha_alto() -> void:
	var kit := _kit_adulterado(func(d: Dictionary) -> void: d["movimento"]["pop"]["px"] = 3)
	assert_false(kit.ok, "pop.px nao-Array nao fica ok")
	assert_true(kit.erro.contains("pop.px"), "erro cita a chave: %s" % kit.erro)


func test_movimento_aperta_segura_ms_ausente_falha_alto() -> void:
	var kit := _kit_adulterado(func(d: Dictionary) -> void: (d["movimento"]["aperta"] as Dictionary).erase("segura_ms"))
	assert_false(kit.ok, "sem aperta.segura_ms nao fica ok")
	assert_true(kit.erro.contains("segura_ms"), "erro cita a chave: %s" % kit.erro)


func test_movimento_solta_ausente_falha_alto() -> void:
	var kit := _kit_adulterado(func(d: Dictionary) -> void: (d["movimento"] as Dictionary).erase("solta"))
	assert_false(kit.ok, "sem solta nao fica ok")
	assert_true(kit.erro.contains("solta"), "erro cita o bloco: %s" % kit.erro)


func test_movimento_do_kit_real_valida_e_o_movimento_fica_pronto() -> void:
	assert_true(UiKit.padrao().ok, "o ui.json real passa na validacao de movimento: %s" % UiKit.padrao().erro)
	assert_true(_kit.ok, "kit carregado do ui.json real: %s" % _kit.erro)
	assert_true(UiMovimento.new().pronto(), "UiMovimento sobre o kit padrao fica pronto")
	assert_gt(UiMovimento.new().passos_pop().size(), 0, "pop.px real tem passos")


func test_c1509_json_invalido_falha_alto() -> void:
	var arq := FileAccess.open(USER_JSON, FileAccess.WRITE)
	arq.store_string("{ nao e json")
	arq.close()
	var kit := UiKit.carregar(USER_JSON)
	assert_false(kit.ok, "JSON invalido nao fica ok")
	assert_true(kit.erro.contains("invalido"), "erro explicito: %s" % kit.erro)


func test_c1510_tamanho_do_texto_e_escala_vezes_nativo_inteiro() -> void:
	assert_eq(_kit.tamanho_fonte("texto"), 27, "escala 1 x 27")
	assert_eq(_kit.tamanho_fonte("titulo"), 54, "escala 2 x 27")
	assert_eq(_kit.tamanho_fonte("numero_placa"), 81, "escala 3 x 27")
	for nome in ["titulo", "texto", "rotulo", "rotulo_cta", "placa", "titulo_placa", "numero_placa", "nome", "placa_sec", "placa_esq"]:
		assert_eq(_kit.tamanho_fonte(nome) % 27, 0, "%s: multiplo inteiro do nativo" % nome)
		assert_eq(_kit.label_settings(nome).font_size, _kit.tamanho_fonte(nome), "%s: LabelSettings usa o mesmo tamanho" % nome)
	var kit := _kit_adulterado(func(d: Dictionary) -> void: d["fontes"]["pixel"]["nativo"] = 10)
	assert_eq(kit.tamanho_fonte("titulo"), 20, "nativo vem do JSON")


func test_c1510_estilo_rotulo_traz_cor_sombra_e_cor_contorno_do_json() -> void:
	var ls := _kit.label_settings("rotulo")
	assert_eq(ls.font_color, Color.html("#fffdf5"), "rotulo: cor #fffdf5")
	assert_eq(ls.shadow_color, Color.html("#3a1f10"), "rotulo: cor da sombra = cor_contorno")
	assert_eq(ls.shadow_offset, Vector2(0, 2), "rotulo: sombra 2")
	assert_eq(ls.outline_size, 0, "rotulo: sem contorno")
	assert_eq(ls.outline_color, Color.html("#3a1f10"), "rotulo: cor_contorno")
	assert_not_null(ls.font, "rotulo: fonte Jersey carregada")
	assert_eq(_kit.cor_desligado("rotulo"), Color.html("#e4e8ee"), "rotulo: cor_desligado")
	var texto := _kit.label_settings("texto")
	assert_eq(texto.outline_size, 2 * UiKit.OUTLINE_POR_PX, "texto: contorno 2 px por lado x fator do stroker")
	assert_eq(texto.outline_color, Color.html("#052018"), "texto: cor_contorno")
	assert_eq(_kit.alinha("placa_esq"), "esq", "alinha lido do JSON")
	assert_null(_kit.label_settings("estilo_que_nao_existe"), "estilo desconhecido = null")


# T2.corr2 (09 #7): `contorno` do ui.json e px POR LADO; o `outline_size` do kit faz o glifo crescer 2 x contorno (2 lados)
# no TextServer, em TODO estilo com contorno (a lista vem do proprio JSON do kit)
func test_corr2_todo_estilo_com_contorno_cresce_o_glifo_2_x_contorno_px() -> void:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PASTA_KIT + "ui.json"))
	var estilos := dados["estilos"] as Dictionary
	var servidor := TextServerManager.get_primary_interface()
	var com_contorno: Array[String] = []
	for nome: String in estilos:
		if int((estilos[nome] as Dictionary).get("contorno", 0)) > 0:
			com_contorno.append(nome)
	assert_gt(com_contorno.size(), 0, "o ui.json tem estilo com contorno")
	for nome in com_contorno:
		var contorno := int((estilos[nome] as Dictionary)["contorno"])
		var ls := _kit.label_settings(nome)
		var rid: RID = ls.font.get_rids()[0]
		var glifo: int = servidor.font_get_glyph_index(rid, ls.font_size, ord("H"), 0)
		var sem: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, 0), glifo)
		var com: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, ls.outline_size), glifo)
		assert_eq(com.x - sem.x, 2.0 * contorno, "%s: glifo cresce 2 x contorno (%d) px na largura" % [nome, contorno])
		assert_eq(com.y - sem.y, 2.0 * contorno, "%s: glifo cresce 2 x contorno (%d) px na altura" % [nome, contorno])


func test_c1511_rotulo_desce_por_peca_e_movimento_cru() -> void:
	assert_eq(_kit.rotulo_desce("botao"), 3, "botao desce 3")
	assert_eq(_kit.rotulo_desce("cta"), 4, "cta desce 4")
	assert_eq(_kit.rotulo_sobe("botao"), 2, "botao sobe 2")
	assert_eq(_kit.rotulo_sobe("cta"), 3, "cta sobe 3")
	var mov := _kit.movimento()
	assert_eq(float(mov["aperta"]["segura_ms"]), 120.0, "aperta.segura_ms")
	assert_eq(float(mov["solta"]["ms"]), 90.0, "solta.ms")
	assert_eq(float(mov["solta"]["passa"]), 1.0, "solta.passa")
	assert_eq(float(mov["entra_tela"]["px"]), 16.0, "entra_tela.px")
	assert_eq(float(mov["sai_tela"]["ms"]), 120.0, "sai_tela.ms")
	assert_eq((mov["pop"]["px"] as Array).size(), 4, "pop.px tem 4 passos")
	assert_eq(float(mov["pop"]["px"][1]), -4.0, "pop.px[1]")
	assert_eq(float(mov["recorde"]["vezes"]), 3.0, "recorde.vezes")


func test_icones_expoem_dimensao_e_quadros() -> void:
	assert_eq(_kit.icone("pausa"), {"largura": 20, "altura": 22, "quadros": 1}, "icone pausa")
	assert_eq(_kit.icone_texturas("som").size(), 2, "som tem 2 quadros (icone-som.png e icone-som-1.png)")
	assert_eq(_kit.icone_texturas("recorde").size(), 6, "recorde tem 6 quadros")
	assert_eq(_kit.icone("nao_existe"), {}, "icone desconhecido = {}")
