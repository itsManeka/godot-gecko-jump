extends GutTest

# f749 T4: as 2 texturas reais da nuvem da base (assets/cenarios/manha/base-0.png e base-1.png, export da esteira, tinta do
# bioma 0). Largura = periodo do loop (largura da tela), altura = altura do regime, costura em x sem salto maior que o
# degrau interno. Sem premissa de cor nem de alfa: a nuvem e semitransparente e a opacidade final sai do modulate.
const PASTA: String = "res://assets/cenarios/manha/"
const ARQUIVOS: Array[String] = ["base-0.png", "base-1.png"]
const LARGURA_TELA: int = 360


func _imagem(arquivo: String) -> Image:
	var textura: Texture2D = load(PASTA + arquivo) as Texture2D
	assert_not_null(textura, "C1489: %s existe e importa como Texture2D" % arquivo)
	var imagem: Image = textura.get_image()
	if imagem.get_format() != Image.FORMAT_RGBA8:
		imagem.convert(Image.FORMAT_RGBA8)
	return imagem


# Soma de alfa (0..255) de cada coluna: o perfil que a costura em x tem de manter continuo
func _perfil(imagem: Image) -> Array[int]:
	var perfil: Array[int] = []
	for x in imagem.get_width():
		var soma: int = 0
		for y in imagem.get_height():
			soma += imagem.get_pixel(x, y).a8
		perfil.append(soma)
	return perfil


# C1489
func test_c1489_cada_faixa_tem_largura_do_periodo_e_altura_do_regime() -> void:
	for arquivo in ARQUIVOS:
		var imagem: Image = _imagem(arquivo)
		assert_eq(imagem.get_width(), LARGURA_TELA, "C1489: largura de %s = periodo do loop (largura da tela)" % arquivo)
		assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_SEGURA, "C1489: altura de %s = altura segura do regime" % arquivo)
		assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_MENU, "C1489: altura de %s = altura de menu do regime" % arquivo)
		assert_eq(float(imagem.get_height()), NevoaRegime.ALTURA_PERIGO, "C1489: altura de %s = altura de perigo do regime" % arquivo)


# C1489
func test_c1489_periodo_e_altura_do_json_batem_com_as_texturas() -> void:
	var faixas: Array = FundoBiomas.base()
	assert_eq(faixas.size(), ARQUIVOS.size(), "C1489: o JSON da base tem uma faixa por textura")
	for i in range(faixas.size()):
		var imagem: Image = _imagem(str(faixas[i]["arquivo"]))
		assert_eq(imagem.get_width(), int(faixas[i]["periodo"]), "C1489: periodo do JSON = largura da textura %d" % i)
		assert_eq(imagem.get_height(), int(faixas[i]["altura"]), "C1489: altura do JSON = altura da textura %d" % i)


# C1489
func test_c1489_costura_em_x_nao_tem_salto_maior_que_o_degrau_interno() -> void:
	for arquivo in ARQUIVOS:
		var perfil: Array[int] = _perfil(_imagem(arquivo))
		var maior_degrau: int = 0
		for i in range(1, perfil.size()):
			maior_degrau = maxi(maior_degrau, absi(perfil[i] - perfil[i - 1]))
		var salto_da_costura: int = absi(perfil[0] - perfil[perfil.size() - 1])
		assert_lte(salto_da_costura, maior_degrau, "C1489: %s: salto entre a coluna 0 e a ultima acima do maior degrau interno (%d)" % [arquivo, maior_degrau])
