extends GutTest
## Kit de UI em pixel art (assets/ui): dimensao, paleta, import sem compressao e estilos 9-slice do UiHelpers.

const PASTA: String = "res://assets/ui/"
const CAMINHO_PALETA: String = "res://assets/src/palette.gpl"

## Arquivo -> tamanho exato (px logicos). Fonte: plano T3a-T5b e direcao de arte 5.2.
const DIMENSOES: Dictionary = {
	"logo": Vector2i(312, 96),
	"botao-normal": Vector2i(296, 52),
	"botao-pressed": Vector2i(296, 52),
	"botao-disabled": Vector2i(296, 52),
	"botao-focus": Vector2i(300, 56),
	"cta-normal": Vector2i(296, 72),
	"cta-pressed": Vector2i(296, 72),
	"cta-disabled": Vector2i(296, 72),
	"cta-focus": Vector2i(300, 76),
	"slider-trilho": Vector2i(296, 12),
	"slider-preenchimento": Vector2i(296, 12),
	"slider-cursor": Vector2i(24, 32),
	"slider-cursor-arrastando": Vector2i(28, 40),
	"pausa-normal": Vector2i(48, 48),
	"pausa-pressed": Vector2i(48, 48),
	"pausa-glifo": Vector2i(20, 24),
	"icone-trofeu": Vector2i(24, 24),
	"icone-ad": Vector2i(24, 24),
}
## painel e 9-slice: so o minimo (soma das margens) e conferido, o tamanho nativo e livre.
const ARQUIVOS_EXTRAS: Array[String] = ["painel"]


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
	nomes.append_array(ARQUIVOS_EXTRAS)
	return nomes


func test_c1106_dimensao_exata_de_cada_png_do_kit() -> void:
	for nome in DIMENSOES.keys():
		var imagem: Image = _imagem(nome)
		var esperado: Vector2i = DIMENSOES[nome]
		assert_eq(Vector2i(imagem.get_width(), imagem.get_height()), esperado, "%s: dimensao" % nome)


func test_c1106_painel_cabe_as_margens_do_9_slice() -> void:
	var imagem: Image = _imagem("painel")
	assert_gt(imagem.get_width(), 27 + 16, "painel: largura maior que margens esq+dir")
	assert_gt(imagem.get_height(), 16 + 18, "painel: altura maior que margens topo+base")


func test_c1107_paleta_de_trabalho_tem_24_cores_ou_mais() -> void:
	assert_gte(_paleta().size(), 24, "paleta lida do palette.gpl")


func test_c1107_png_do_kit_so_usa_cores_da_paleta() -> void:
	var paleta: Dictionary = _paleta()
	for nome in _todos():
		assert_eq(_fora_da_paleta(_imagem(nome), paleta), 0, "%s: pixels fora da paleta" % nome)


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


func test_c1108_estilo_botao_e_stylebox_texture_com_margens_32_32_26_26() -> void:
	for estado in UiHelpers.ESTADOS_BOTAO:
		var s: StyleBoxTexture = UiHelpers.estilo_botao(estado)
		assert_not_null(s.texture, "botao %s: textura" % estado)
		assert_eq(_margens(s), [32, 32, 26, 26], "botao %s: margens" % estado)
		assert_eq(s.texture.get_size(), Vector2(DIMENSOES["botao-" + estado]), "botao %s: textura certa" % estado)
	assert_eq(UiHelpers.estilo_botao("focus").expand_margin_left, 2.0, "focus desenha 2 px alem")
	assert_eq(UiHelpers.estilo_botao("normal").expand_margin_left, 0.0, "normal sem folga")
	assert_eq(UiHelpers.estilo_botao("invalido").texture, UiHelpers.estilo_botao("normal").texture, "estado ruim = normal")


func test_c1108_estilo_cta_margens_36_36_30_30() -> void:
	for estado in UiHelpers.ESTADOS_BOTAO:
		var s: StyleBoxTexture = UiHelpers.estilo_cta(estado)
		assert_eq(_margens(s), [36, 36, 30, 30], "cta %s: margens" % estado)
		assert_eq(s.texture.get_size(), Vector2(DIMENSOES["cta-" + estado]), "cta %s: textura certa" % estado)
	assert_eq(UiHelpers.estilo_cta("focus").expand_margin_top, 2.0, "focus desenha 2 px alem")


func test_c1108_estilos_de_painel_slider_e_pausa() -> void:
	assert_eq(_margens(UiHelpers.estilo_painel()), [27, 16, 16, 18], "painel")
	assert_eq(_margens(UiHelpers.estilo_trilho()), [6, 6, 0, 0], "trilho")
	assert_eq(_margens(UiHelpers.estilo_preenchimento()), [6, 6, 0, 0], "preenchimento")
	assert_eq(UiHelpers.estilo_cursor(false).texture.get_size(), Vector2(24, 32), "cursor")
	assert_eq(UiHelpers.estilo_cursor(true).texture.get_size(), Vector2(28, 40), "cursor arrastando")
	assert_eq(UiHelpers.estilo_pausa(false).texture.get_size(), Vector2(48, 48), "pausa normal")
	assert_eq(UiHelpers.estilo_pausa(true).texture.get_size(), Vector2(48, 48), "pausa pressed")
	assert_ne(UiHelpers.estilo_pausa(true).texture, UiHelpers.estilo_pausa(false).texture, "pressed e outra textura")
