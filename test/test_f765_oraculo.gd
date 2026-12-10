extends GutTest
## Lab f765 (T2): oraculo O1-O3 (OraculoF765) com fixtures sinteticas e o criterios.json. Sai junto do lab (T8/T9).

const CAMINHO_CRITERIOS := "res://lab/f765-luz/criterios.json"
const LIMITE_O1 := 0.5
const MINIMO_O2 := 99.5

var _verde := Color8(0x4a, 0xae, 0x5f)
var _azul := Color8(0x16, 0x6b, 0xd4)
var _fora := Color8(0x01, 0x02, 0x03)
var _paleta: Dictionary


func before_each() -> void:
	var cores: Array[Color] = [_verde, _azul]
	_paleta = OraculoF765.conjunto_da_paleta(cores)


func _imagem(largura: int, altura: int, cor: Color) -> Image:
	var imagem := Image.create(largura, altura, false, Image.FORMAT_RGBA8)
	imagem.fill(cor)
	return imagem


func _mascara(largura: int, altura: int, marcados: Array[Vector2i]) -> Image:
	var mascara := _imagem(largura, altura, Color.BLACK)
	for p in marcados:
		mascara.set_pixel(p.x, p.y, Color.WHITE)
	return mascara


func test_o1_imagem_toda_na_paleta_da_zero_e_passa() -> void:
	var imagem := _imagem(10, 10, _verde)
	imagem.set_pixel(3, 3, _azul)
	var r := OraculoF765.avaliar_o1(imagem, _paleta, null, LIMITE_O1)
	assert_eq(r["fora"], 0, "pixels fora da paleta numa imagem 100% na paleta")
	assert_eq(r["o1_pct"], 0.0, "O1 da imagem 100% na paleta")
	assert_eq(r["codigo"], OraculoF765.CODIGO_OK, "exit code de O1 = 0")


func test_o1_um_pixel_fora_em_n_opacos_da_um_sobre_n_e_reprova_acima_do_limiar() -> void:
	var imagem := _imagem(10, 10, _verde)
	imagem.set_pixel(5, 5, _fora)
	var r := OraculoF765.avaliar_o1(imagem, _paleta, null, LIMITE_O1)
	assert_eq(r["opacos"], 100, "N opacos")
	assert_eq(r["o1_pct"], 1.0, "O1 = 1/N (1 em 100 = 1%)")
	assert_eq(r["codigo"], OraculoF765.CODIGO_REPROVADO, "1% acima de 0,5% reprova com exit 1")
	var grande := _imagem(40, 25, _verde)
	grande.set_pixel(0, 0, _fora)
	var ok := OraculoF765.avaliar_o1(grande, _paleta, null, LIMITE_O1)
	assert_eq(ok["o1_pct"], 0.1, "O1 = 1/1000 = 0,1%")
	assert_eq(ok["codigo"], OraculoF765.CODIGO_OK, "0,1% abaixo do limiar passa com exit 0")


func test_o1_pixel_transparente_fora_da_paleta_nao_conta_nem_entra_no_denominador() -> void:
	var imagem := _imagem(10, 10, _verde)
	imagem.set_pixel(2, 2, Color8(1, 2, 3, 0))
	var r := OraculoF765.avaliar_o1(imagem, _paleta, null, LIMITE_O1)
	assert_eq(r["fora"], 0, "pixel de alfa 0 fora da paleta contado")
	assert_eq(r["opacos"], 99, "denominador deve ser so os opacos")
	assert_eq(r["o1_pct"], 0.0, "O1 com o transparente")


func test_o1_mascara_exclui_pixel_fora_da_paleta_so_dentro_da_regiao() -> void:
	var imagem := _imagem(10, 10, _verde)
	imagem.set_pixel(1, 1, _fora)
	var mascara := _mascara(10, 10, [Vector2i(1, 1)] as Array[Vector2i])
	var dentro := OraculoF765.avaliar_o1(imagem, _paleta, mascara, LIMITE_O1)
	assert_eq(dentro["fora"], 0, "pixel fora da paleta dentro da mascara contado")
	assert_eq(dentro["opacos"], 99, "pixel mascarado fora do denominador")
	imagem.set_pixel(8, 8, _fora)
	var fora_da_mascara := OraculoF765.avaliar_o1(imagem, _paleta, mascara, LIMITE_O1)
	assert_eq(fora_da_mascara["fora"], 1, "pixel fora da paleta fora da mascara nao contado")
	var errada := OraculoF765.avaliar_o1(imagem, _paleta, _mascara(5, 5, [] as Array[Vector2i]), LIMITE_O1)
	assert_eq(errada["codigo"], OraculoF765.CODIGO_ERRO, "mascara de outro tamanho deve ser erro (exit 2)")


func test_o2_zona_morta_identica_da_100_e_um_pixel_alterado_reduz_o_esperado() -> void:
	var base := _imagem(20, 10, _verde)
	var zona := _mascara(20, 10, [] as Array[Vector2i])
	zona.fill(Color.WHITE)
	var igual := OraculoF765.avaliar_o2(base, base.duplicate() as Image, zona, MINIMO_O2)
	assert_eq(igual["o2_pct"], 100.0, "O2 de imagens identicas")
	assert_eq(igual["codigo"], OraculoF765.CODIGO_OK, "O2 = 100% passa")
	var captura := base.duplicate() as Image
	captura.set_pixel(4, 4, _azul)
	var um := OraculoF765.avaliar_o2(base, captura, zona, MINIMO_O2)
	assert_eq(um["o2_pct"], 99.5, "1 pixel alterado em 200 da zona morta = 99,5%")
	assert_eq(um["codigo"], OraculoF765.CODIGO_OK, "99,5% no limite passa")
	captura.set_pixel(5, 4, _azul)
	var dois := OraculoF765.avaliar_o2(base, captura, zona, MINIMO_O2)
	assert_eq(dois["o2_pct"], 99.0, "2 pixels alterados em 200 = 99%")
	assert_eq(dois["codigo"], OraculoF765.CODIGO_REPROVADO, "99% abaixo de 99,5% reprova com exit 1")
	var so_metade := _mascara(20, 10, [] as Array[Vector2i])
	for x in 10:
		for y in 10:
			so_metade.set_pixel(x, y, Color.WHITE)
	var captura_fora := base.duplicate() as Image
	captura_fora.set_pixel(15, 4, _azul)
	captura_fora.set_pixel(16, 4, _azul)
	var fora_da_zona := OraculoF765.avaliar_o2(base, captura_fora, so_metade, MINIMO_O2)
	assert_eq(fora_da_zona["zona"], 100, "so os pixels da zona morta entram")
	assert_eq(fora_da_zona["o2_pct"], 100.0, "alteracao fora da zona morta nao reduz O2")


func test_o3_imagens_identicas_zero_e_branco_x_preto_um() -> void:
	var a := _imagem(4, 4, _verde)
	var igual := OraculoF765.avaliar_o3(a, a.duplicate() as Image, null, 0.08)
	assert_eq(igual["o3_delta_e"], 0.0, "delta E OKLab de imagens identicas")
	# OKLab (Ottosson): preto L = 0, branco L = 1, a = b = 0; a diferenca e a distancia 1,0 da tabela
	var branco := OraculoF765.avaliar_o3(_imagem(4, 4, Color.WHITE), _imagem(4, 4, Color.BLACK), null, 0.08)
	assert_almost_eq(float(branco["o3_delta_e"]), 1.0, 0.0001, "delta E OKLab branco x preto (delta L = 1)")
	assert_eq(branco["codigo"], OraculoF765.CODIGO_REPROVADO, "delta E 1,0 acima do limite reprova")
	assert_almost_eq(OraculoF765.delta_e_oklab(Color.WHITE, Color.BLACK), 1.0, 0.0001, "delta_e_oklab branco x preto")


func test_criterios_json_tem_o1_o2_o3_e_custo_numericos() -> void:
	var arquivo := FileAccess.open(CAMINHO_CRITERIOS, FileAccess.READ)
	assert_not_null(arquivo, "criterios.json existe")
	var c: Dictionary = JSON.parse_string(arquivo.get_as_text())
	for par: Array in [["O1", "max_pct_fora_paleta", 0.5], ["O2", "min_pct_identico_zona_morta", 99.5], ["custo", "max_delta_mediana_ms", 2.0], ["custo", "max_delta_p95_ms", 4.0]]:
		var valor: Variant = c[par[0]][par[1]]
		assert_true(valor is float, "%s.%s numerico" % [par[0], par[1]])
		assert_eq(valor, par[2], "%s.%s ratificado no G1" % [par[0], par[1]])
	var o3: Variant = c["O3"]["max_delta_e_oklab_medio"]
	assert_true(o3 is float, "O3 numerico (nao nulo)")
	assert_gt(float(o3), 0.0, "O3 definido (> 0)")
	assert_lt(float(o3), 1.0, "O3 menor que a distancia branco x preto")
