extends GutTest
## Kit de UI em pixel art (assets/ui): dimensao, paleta, import sem compressao e estilos 9-slice do UiHelpers.

const PASTA: String = "res://assets/ui/"
const CAMINHO_PALETA: String = "res://assets/src/palette.gpl"
## logo.png e o export da esteira (esteira-sprites/jogos/gecko-jump/export/ilustracoes/logo.png), arte aprovada pelo dono no
## portao T10 da f751: usa a paleta da esteira, nao a paleta de trabalho antiga (palette.gpl). Isenta so ele da checagem de paleta.
const ISENTOS_DA_PALETA: Array[String] = ["logo"]

## Arquivo -> tamanho exato (px logicos) dos PNG que ficam em assets/ui/ (logo e icone-ad; o kit novo vive em assets/ui/kit/).
const DIMENSOES: Dictionary = {
	"logo": Vector2i(312, 128),
	"icone-ad": Vector2i(24, 24),
}


func _imagem(nome: String) -> Image:
	var textura: Texture2D = load(PASTA + nome + ".png") as Texture2D
	assert_not_null(textura, "%s importa como Texture2D" % nome)
	if textura == null:
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var imagem: Image = textura.get_image()
	if imagem.get_format() != Image.FORMAT_RGBA8:
		imagem.convert(Image.FORMAT_RGBA8)
	return imagem


func _chave(c: Color) -> int:
	return (c.r8 << 16) | (c.g8 << 8) | c.b8


## Conjunto das chaves RGB da paleta de trabalho (linhas `R G B<TAB>nome`).
func _paleta() -> Dictionary:
	var cores: Dictionary = {}
	for linha in FileAccess.get_file_as_string(CAMINHO_PALETA).split("\n"):
		var texto: String = linha.strip_edges().replace("\t", " ")
		if texto.begins_with("#"):
			continue
		var partes: PackedStringArray = texto.split(" ", false)
		if partes.size() >= 4 and partes[0].is_valid_int():
			cores[_chave(Color8(int(partes[0]), int(partes[1]), int(partes[2])))] = partes[3]
	return cores


## Quantos pixels visiveis (alfa > 0) tem cor fora da paleta.
func _fora_da_paleta(imagem: Image, paleta: Dictionary) -> int:
	var fora: int = 0
	for y in imagem.get_height():
		for x in imagem.get_width():
			var c: Color = imagem.get_pixel(x, y)
			if c.a8 > 0 and not paleta.has(_chave(c)):
				fora += 1
	return fora


func _todos() -> Array[String]:
	var nomes: Array[String] = []
	for k in DIMENSOES.keys():
		nomes.append(k)
	return nomes


func test_c1106_dimensao_exata_de_cada_png_fora_do_kit() -> void:
	for nome in DIMENSOES.keys():
		var imagem: Image = _imagem(nome)
		var esperado: Vector2i = DIMENSOES[nome]
		assert_eq(Vector2i(imagem.get_width(), imagem.get_height()), esperado, "%s: dimensao" % nome)


func test_c1107_paleta_de_trabalho_tem_24_cores_ou_mais() -> void:
	assert_gte(_paleta().size(), 24, "paleta lida do palette.gpl")


func test_c1107_png_de_assets_ui_so_usa_cores_da_paleta() -> void:
	var paleta: Dictionary = _paleta()
	for nome in _todos():
		if nome in ISENTOS_DA_PALETA:
			continue
		assert_eq(_fora_da_paleta(_imagem(nome), paleta), 0, "%s: pixels fora da paleta" % nome)


## Cores (hex) visiveis da imagem que nao estao na paleta, sem repetir (para a mensagem de falha dizer qual cor falta).
func _cores_fora(imagem: Image, paleta: Dictionary) -> PackedStringArray:
	var vistas: Dictionary = {}
	for y in imagem.get_height():
		for x in imagem.get_width():
			var c: Color = imagem.get_pixel(x, y)
			if c.a8 > 0 and not paleta.has(_chave(c)):
				vistas["#%02x%02x%02x" % [c.r8, c.g8, c.b8]] = true
	var saida := PackedStringArray()
	for hex in vistas.keys():
		saida.append(hex)
	return saida


# Todo PNG do kit novo (pecas e icones em assets/ui/kit/) usa so cores da paleta de trabalho (palette.gpl).
func test_c1107_png_do_kit_novo_so_usa_cores_da_paleta() -> void:
	var paleta: Dictionary = _paleta()
	var lidos := 0
	for nome in DirAccess.get_files_at(PASTA_KIT):
		if nome.get_extension() != "png":
			continue
		lidos += 1
		var textura: Texture2D = load(PASTA_KIT + nome) as Texture2D
		assert_not_null(textura, "%s importa como Texture2D" % nome)
		if textura == null:
			continue
		var imagem: Image = textura.get_image()
		if imagem.get_format() != Image.FORMAT_RGBA8:
			imagem.convert(Image.FORMAT_RGBA8)
		var fora := _cores_fora(imagem, paleta)
		assert_eq(fora.size(), 0, "%s: cores fora de palette.gpl: %s" % [nome, ", ".join(fora)])
	assert_gt(lidos, 60, "a varredura leu os PNG do kit novo (36 pecas + icones)")


func test_c1107_pixel_fora_da_paleta_e_detectado() -> void:
	var paleta: Dictionary = _paleta()
	var imagem: Image = Image.create(2, 1, false, Image.FORMAT_RGBA8)
	imagem.set_pixel(0, 0, Color8(5, 32, 24, 255))
	assert_eq(_fora_da_paleta(imagem, paleta), 0, "pixel da paleta nao conta")
	imagem.set_pixel(1, 0, Color8(1, 2, 3, 255))
	assert_eq(_fora_da_paleta(imagem, paleta), 1, "1 pixel fora da paleta deve contar")


func test_c1108_import_sem_compressao_e_sem_mipmaps() -> void:
	for nome in _todos():
		var texto: String = FileAccess.get_file_as_string(PASTA + nome + ".png.import")
		assert_true(texto.contains("compress/mode=0\n"), "%s: compress/mode=0" % nome)
		assert_true(texto.contains("mipmaps/generate=false\n"), "%s: mipmaps/generate=false" % nome)


func test_c1108_filtro_do_projeto_e_nearest() -> void:
	var filtro: int = ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter", 1)
	assert_eq(filtro, 0, "default_texture_filter Nearest (StyleBoxTexture nao tem filtro proprio)")


func _margens(s: StyleBoxTexture) -> Array[int]:
	return [
		int(s.texture_margin_left),
		int(s.texture_margin_right),
		int(s.texture_margin_top),
		int(s.texture_margin_bottom)
	]


const PASTA_KIT: String = "res://assets/ui/kit/"
const UI_JSON: String = "res://assets/ui/kit/ui.json"
const PASTAS_VARREDURA: Array[String] = ["res://scenes", "res://scripts"]


func _peca_do_json(peca: String) -> Dictionary:
	var dados := JSON.parse_string(FileAccess.get_file_as_string(UI_JSON)) as Dictionary
	return (dados["pecas"] as Dictionary)[peca] as Dictionary


## Margens esperadas (esquerda, direita, cima, baixo), lidas do ui.json do export e nunca de literal.
func _margens_do_json(peca: String) -> Array[int]:
	var m := _peca_do_json(peca)["margens"] as Dictionary
	return [int(m["esquerda"]), int(m["direita"]), int(m["cima"]), int(m["baixo"])]


## Botao e CTA no `estado`: textura do export (`<peca>-<estado>.png` em assets/ui/kit), margens do ui.json e a folga do
## ui.json como unica margem de expansao (igual em todos os estados, `foco` inclusive: sem `FOCO_FOLGA`).
func _confere_estado_do_kit(estado: String) -> void:
	var casos: Array = [["botao", UiHelpers.estilo_botao(estado)], ["cta", UiHelpers.estilo_cta(estado)]]
	for caso in casos:
		var peca: String = caso[0]
		var s: StyleBoxTexture = caso[1]
		var json := _peca_do_json(peca)
		assert_not_null(s.texture, "%s %s: textura" % [peca, estado])
		assert_eq(s.texture.resource_path, "%s%s-%s.png" % [PASTA_KIT, peca, estado], "%s %s: textura do export" % [peca, estado])
		assert_eq(_margens(s), _margens_do_json(peca), "%s %s: margens do ui.json" % [peca, estado])
		assert_eq(s.expand_margin_left, float(json["folga"]), "%s %s: folga do ui.json (nao 2)" % [peca, estado])
		assert_eq(s.expand_margin_bottom, float(json["folga"]), "%s %s: folga embaixo igual" % [peca, estado])
		# O PNG tem a peca canonica mais `folga` px em cada lado, igual em todo estado
		assert_eq(
			s.texture.get_size(),
			Vector2(float(json["largura"]) + 2.0 * float(json["folga"]), float(json["altura"]) + 2.0 * float(json["folga"])),
			"%s %s: PNG = peca + folga dos dois lados" % [peca, estado]
		)


# C1519 [mutacao]: estado `normal` de botao e CTA = textura do export e margens do ui.json (botao 17/17/17/19, cta 23/23/23/27)
func test_c1519_botao_e_cta_normal_usam_textura_do_export_e_margens_do_ui_json() -> void:
	_confere_estado_do_kit("normal")
	assert_eq(_margens_do_json("botao"), [17, 17, 17, 19] as Array[int], "botao: margens do export")
	assert_eq(_margens_do_json("cta"), [23, 23, 23, 27] as Array[int], "cta: margens do export")


# C1538 [mutacao]: estado `apertado`
func test_c1538_botao_e_cta_apertado_usam_textura_do_export_e_margens_do_ui_json() -> void:
	_confere_estado_do_kit("apertado")


# C1539 [mutacao]: estado `desligado`
func test_c1539_botao_e_cta_desligado_usam_textura_do_export_e_margens_do_ui_json() -> void:
	_confere_estado_do_kit("desligado")


# C1540 [mutacao]: estado `foco`, com o mesmo tamanho de conteudo dos demais e sem `FOCO_FOLGA`
func test_c1540_botao_e_cta_foco_usam_textura_do_export_e_margens_do_ui_json_com_o_mesmo_tamanho() -> void:
	_confere_estado_do_kit("foco")
	for fabrica in [UiHelpers.estilo_botao, UiHelpers.estilo_cta]:
		var normal: StyleBoxTexture = fabrica.call("normal")
		var foco: StyleBoxTexture = fabrica.call("foco")
		assert_eq(foco.texture.get_size(), normal.texture.get_size(), "foco com o mesmo tamanho de PNG que normal")
		assert_eq(foco.get_minimum_size(), normal.get_minimum_size(), "foco com o mesmo conteudo minimo que normal")
		assert_eq(foco.expand_margin_left, normal.expand_margin_left, "foco sem folga extra sobre normal")
		assert_ne(foco.expand_margin_left, 2.0, "FOCO_FOLGA = 2 nao existe mais")
	assert_eq(UiHelpers.estilo_botao("invalido").texture, UiHelpers.estilo_botao("normal").texture, "estado ruim = normal")
	for antigo in ["pressed", "disabled", "focus"]:
		assert_eq(UiHelpers.estilo_botao(antigo).texture, UiHelpers.estilo_botao("normal").texture, "'%s' (nome antigo) cai em normal" % antigo)


# C1520 [mutacao]: grep zero de "pressed"/"disabled"/"focus" como estado de botao do kit em scenes/ e scripts/. As unicas
# ocorrencias permitidas sao nomes de estilo do proprio Godot (`add_theme_stylebox_override("focus", ...)` do LineEdit e as
# chaves do Button do Stage, na linha que traz "hover").
func test_c1520_nenhum_estado_antigo_pressed_disabled_focus_em_scenes_e_scripts() -> void:
	var re := RegEx.create_from_string("\"(pressed|disabled|focus)\"")
	var achados: Array[String] = []
	var lidos := 0
	for pasta in PASTAS_VARREDURA:
		for nome in DirAccess.get_files_at(pasta):
			if not nome.ends_with(".gd"):
				continue
			lidos += 1
			var linhas := FileAccess.get_file_as_string(pasta.path_join(nome)).split("\n")
			for i in linhas.size():
				var linha: String = linhas[i]
				if re.search(linha) == null:
					continue
				if linha.contains("add_theme_stylebox_override(\"focus\"") or linha.contains("\"hover\":"):
					continue
				achados.append("%s:%d" % [nome, i + 1])
	assert_gt(lidos, 30, "a varredura leu os .gd de scenes/ e scripts/")
	assert_eq(achados.size(), 0, "estado antigo ainda em: %s" % ", ".join(achados))
	assert_false(FileAccess.get_file_as_string("res://scenes/ModosScreen.gd").contains("\"disabled\""), "ModosScreen:127 usa `desligado`")


# Placa, trilho, cheio e puxador do ui.json nos estilos do UiHelpers
func test_c1108_estilos_de_painel_slider() -> void:
	assert_eq(_margens(UiHelpers.estilo_painel()), _margens_do_json("placa"), "painel = placa do ui.json")
	assert_eq(_margens(UiHelpers.estilo_trilho()), _margens_do_json("trilho"), "trilho do ui.json")
	assert_eq(_margens(UiHelpers.estilo_preenchimento()), _margens_do_json("cheio"), "cheio do ui.json")
	assert_eq(UiHelpers.estilo_cursor(false).texture.get_size(), Vector2(24, 32), "cursor = puxador 24x32")
	assert_eq(UiHelpers.estilo_cursor(true).texture.get_size(), Vector2(24, 32), "cursor arrastando = o mesmo puxador")


# C1527 [mutacao]: nenhum PNG antigo da pausa (base normal/pressed e glifo) e citado em scenes/, scripts/ e test/. Os nomes
# sao montados aqui por concatenacao para o proprio teste nao ser achado pela varredura.
func test_c1527_nenhuma_referencia_aos_png_antigos_da_pausa() -> void:
	var prefixo := "pausa" + "-"
	var antigos: Array[String] = [prefixo + "normal", prefixo + "pressed", prefixo + "glifo"]
	var achados: Array[String] = []
	var lidos := 0
	for pasta in ["res://scenes/", "res://scripts/", "res://test/"]:
		for nome in DirAccess.get_files_at(pasta):
			if not (nome.ends_with(".gd") or nome.ends_with(".tscn")):
				continue
			lidos += 1
			var texto := FileAccess.get_file_as_string(pasta.path_join(nome))
			for antigo in antigos:
				if texto.contains(antigo):
					achados.append("%s%s: %s" % [pasta, nome, antigo])
	assert_gt(lidos, 30, "a varredura leu os .gd/.tscn das tres pastas")
	assert_eq(achados.size(), 0, "PNG antigo da pausa ainda citado em: %s" % ", ".join(achados))
