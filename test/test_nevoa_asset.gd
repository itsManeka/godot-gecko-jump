extends GutTest

# f619 T6: o assets/nevoa.png real (= ref aprovada, opaco; a opacidade vem so do modulate da faixa). Largura = periodo do
# loop, altura = altura do regime, pixel visivel todo na cor branco_texto da paleta com alfa 255 e costura em x sem salto
# maior que o da propria crista. Altura e periodo saem das constantes / da cena; a cor sai da paleta de trabalho.
const CAMINHO_PNG: String = "res://assets/nevoa.png"
const CAMINHO_PALETA: String = "res://assets/src/palette.gpl"
const NOME_COR: String = "branco_texto"
const LARGURA_TELA: int = 360


func _imagem() -> Image:
	var textura: Texture2D = load(CAMINHO_PNG) as Texture2D
	assert_not_null(textura, "C961: o asset existe e importa como Texture2D")
	var imagem: Image = textura.get_image()
	if imagem.get_format() != Image.FORMAT_RGBA8:
		imagem.convert(Image.FORMAT_RGBA8)
	return imagem


# Cor da paleta pelo nome (linha `R G B<TAB>nome`); Color.TRANSPARENT quando o nome nao existe
func _cor_da_paleta(nome: String) -> Color:
	for linha in FileAccess.get_file_as_string(CAMINHO_PALETA).split("\n"):
		var texto: String = linha.strip_edges()
		if texto.begins_with("#") or not texto.ends_with(nome):
			continue
		var partes: PackedStringArray = texto.replace("\t", " ").split(" ", false)
		if partes.size() >= 4 and partes[3] == nome:
			return Color8(int(partes[0]), int(partes[1]), int(partes[2]))
	return Color.TRANSPARENT


# Topo (y da 1a linha com alfa > 0) de cada coluna; coluna sem pixel visivel = altura
func _topos(imagem: Image) -> Array[int]:
	var topos: Array[int] = []
	for x in imagem.get_width():
		var topo: int = imagem.get_height()
		for y in imagem.get_height():
			if imagem.get_pixel(x, y).a8 > 0:
				topo = y
				break
		topos.append(topo)
	return topos


# C961
func test_c961_largura_e_altura_do_asset_batem_com_periodo_e_regime() -> void:
	var imagem: Image = _imagem()
	assert_eq(imagem.get_width(), LARGURA_TELA, "C961: largura do asset = periodo do loop (largura da tela)")
	assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_SEGURA, "C961: altura do asset = altura segura do regime")
	assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_MENU, "C961: altura do asset = altura de menu do regime")
	assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_PERIGO, "C961: altura do asset = altura de perigo do regime")


# C961
func test_c961_todo_pixel_visivel_e_opaco_e_branco_texto() -> void:
	var imagem: Image = _imagem()
	var esperada: Color = _cor_da_paleta(NOME_COR)
	assert_gt(esperada.a, 0.0, "C961: %s existe na paleta" % NOME_COR)
	var visiveis: int = 0
	var fora_do_alfa: int = 0
	var fora_da_cor: int = 0
	for y in imagem.get_height():
		for x in imagem.get_width():
			var pixel: Color = imagem.get_pixel(x, y)
			if pixel.a8 == 0:
				continue
			visiveis += 1
			if pixel.a8 != 255:
				fora_do_alfa += 1
			if pixel.r8 != esperada.r8 or pixel.g8 != esperada.g8 or pixel.b8 != esperada.b8:
				fora_da_cor += 1
	assert_gt(visiveis, 0, "C961: o asset tem pixels visiveis")
	assert_eq(fora_do_alfa, 0, "C961: pixels visiveis com alfa diferente de 255")
	assert_eq(fora_da_cor, 0, "C961: pixels visiveis fora da cor %s da paleta" % NOME_COR)


# C961
func test_c961_costura_em_x_nao_tem_salto_maior_que_o_degrau_interno() -> void:
	var topos: Array[int] = _topos(_imagem())
	var maior_degrau: int = 0
	for i in range(1, topos.size()):
		maior_degrau = maxi(maior_degrau, absi(topos[i] - topos[i - 1]))
	var salto_da_costura: int = absi(topos[0] - topos[topos.size() - 1])
	assert_lte(salto_da_costura, maior_degrau, "C961: salto de topo entre a coluna 0 e a ultima acima do maior degrau interno (%d)" % maior_degrau)
