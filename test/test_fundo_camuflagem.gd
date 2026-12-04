extends GutTest

# f749 T6: camuflagem do fundo contra as 4 cores do jogo (medida em scripts/FundoCamuflagem.gd; limites em
# esteira-sprites/jogos/gecko-jump/ui.yaml:10-12). Mede, por PNG de camada (ceu, c0, c1, c2), folha de particula e
# base-0/base-1 de cada bioma, a fracao de pixels visiveis (alfa > 0) com dE < 12 de alguma das 4 cores do jogo.
const RAIZ := "res://assets/cenarios/"
const RAIZ_PARTICULAS := "res://assets/particulas/"
const NOMES: Array[String] = ["manha", "ceu", "por_do_sol", "noite"]
const CAMADAS: Array[String] = ["ceu", "c0", "c1", "c2", "base-0", "base-1"]


func _carregar(caminho: String) -> Image:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(caminho))
	assert_not_null(img, "pre-condicao: PNG legivel em %s" % caminho)
	return img


func _bioma_sem_camuflagem(indice: int) -> void:
	var pasta: String = NOMES[indice]
	var falhas: Array[String] = []
	for camada in CAMADAS:
		falhas.append_array(_avaliar_png(pasta, camada, RAIZ + pasta + "/" + camada + ".png"))
	var el: String = FundoBiomas.particulas_el(indice)
	assert_ne(el, "", "pre-condicao: %s tem particulas.el no cena.json" % pasta)
	falhas.append_array(_avaliar_png(pasta, "particula(" + el + ")", RAIZ_PARTICULAS + el + "/" + el + ".png"))
	assert_eq(falhas.size(), 0, "camuflagem no bioma %s: %s" % [pasta, "; ".join(falhas)])


func _avaliar_png(pasta: String, camada: String, caminho: String) -> Array[String]:
	var img: Image = _carregar(caminho)
	if img == null:
		return ["bioma %s, camada %s: PNG ilegivel (%s)" % [pasta, camada, caminho]]
	var msg: String = FundoCamuflagem.avaliar(pasta, camada, img)
	var retorno: Array[String] = []
	if msg != "":
		retorno.append(msg)
	return retorno


func _imagem_com(largura: int, altura: int, cores: Array) -> Image:
	# cores: lista de [x, y, Color]; o resto fica transparente (alfa 0)
	var img: Image = Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for item: Array in cores:
		img.set_pixel(int(item[0]), int(item[1]), item[2])
	return img


# --- C1494 a C1497: PNG reais que entraram no jogo ---


func test_bioma_manha_nao_camufla_com_as_4_cores_do_jogo() -> void:
	_bioma_sem_camuflagem(0)


func test_bioma_ceu_nao_camufla_com_as_4_cores_do_jogo() -> void:
	_bioma_sem_camuflagem(1)


func test_bioma_por_do_sol_nao_camufla_com_as_4_cores_do_jogo() -> void:
	_bioma_sem_camuflagem(2)


func test_bioma_noite_nao_camufla_com_as_4_cores_do_jogo() -> void:
	_bioma_sem_camuflagem(3)


# --- C1498: fixture sintetica, limite inclusivo e alfa 0 fora do denominador ---


func test_fixture_6_de_100_reprova_5_de_100_passa_e_alfa_zero_nao_conta() -> void:
	var verde: Color = Color.html("#79cf5a")
	var fundo: Color = Color8(255, 255, 255, 255)
	# 100 visiveis (10x10), N verdes; ao lado 10x10 transparentes (alfa 0) com a mesma cor do verde por baixo
	for camuflados in [6, 5]:
		var img: Image = Image.create(20, 10, false, Image.FORMAT_RGBA8)
		img.fill(Color(verde.r, verde.g, verde.b, 0.0))
		for y in range(10):
			for x in range(10):
				var n: int = y * 10 + x
				img.set_pixel(x, y, verde if n < camuflados else fundo)
		var contagem: Array[int] = FundoCamuflagem.contar(img)
		assert_eq(contagem[0], 100, "alfa 0 nao entra no denominador (visiveis = 100, com %d camuflados)" % camuflados)
		assert_eq(contagem[1], camuflados, "contagem de camuflados com %d verdes" % camuflados)
		assert_almost_eq(FundoCamuflagem.fracao(img), camuflados / 100.0, 0.0000001, "fracao com %d de 100" % camuflados)
		var msg: String = FundoCamuflagem.avaliar("manha", "c0", img)
		if camuflados == 6:
			assert_ne(msg, "", "6 de 100 (0.06) reprova")
			assert_string_contains(msg, "manha", "a falha cita o bioma")
			assert_string_contains(msg, "c0", "a falha cita a camada")
			assert_string_contains(msg, "0.0600", "a falha cita a fracao")
		else:
			assert_eq(msg, "", "5 de 100 (0.05) passa: limite inclusivo")
	assert_eq(FundoCamuflagem.fracao(_imagem_com(4, 4, [])), 0.0, "imagem sem pixel visivel vale 0 (nao divide por zero)")


# --- C1499: dE simetrico entre as 4 cores ---


func test_de_e_simetrico_e_cada_cor_de_jogo_e_detectada_como_camuflada() -> void:
	var cores: Array[Color] = []
	for hex in FundoCamuflagem.CORES_DE_JOGO:
		cores.append(Color.html(hex))
	for i in range(4):
		var hex_i: String = FundoCamuflagem.CORES_DE_JOGO[i]
		assert_almost_eq(FundoCamuflagem.de(cores[i], cores[i]), 0.0, 0.0000001, "dE da cor %s contra si mesma e 0" % hex_i)
		var img: Image = _imagem_com(2, 2, [[0, 0, cores[i]]])
		assert_eq(FundoCamuflagem.fracao(img), 1.0, "a cor %s exata e detectada como camuflada" % hex_i)
		for j in range(4):
			assert_almost_eq(FundoCamuflagem.de(cores[i], cores[j]), FundoCamuflagem.de(cores[j], cores[i]), 0.0000001, "dE %s <-> %s simetrico" % [hex_i, FundoCamuflagem.CORES_DE_JOGO[j]])
	for longe: Color in [Color8(255, 255, 255), Color8(0, 0, 0), Color8(5, 24, 32)]:
		for c in cores:
			assert_gte(FundoCamuflagem.de(longe, c), FundoCamuflagem.DE_LIMIAR, "pre-condicao: %s a dE >= 12 de %s" % [longe.to_html(false), c.to_html(false)])
		assert_eq(FundoCamuflagem.fracao(_imagem_com(2, 2, [[0, 0, longe]])), 0.0, "%s (dE >= 12 das 4) nao e camuflada" % longe.to_html(false))
