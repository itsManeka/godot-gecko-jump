extends GutTest
## Lab f765 (T3): LUT 3D da paleta (LutF765, espelho em GDScript do shader LutB). Sai junto do lab (T8/T9).

const CAMINHO_PALETA := "res://lab/f765-luz/paleta.json"
const CONTORNO := Color("#052018")

var _paleta: Array[Color] = []
var _lut: Image


func before_all() -> void:
	_paleta = LutF765.carregar_paleta(CAMINHO_PALETA)
	_lut = LutF765.construir(_paleta)


func _chave(c: Color) -> int:
	return (c.r8 << 16) | (c.g8 << 8) | c.b8


func _conjunto_da_paleta() -> Dictionary:
	var conjunto := {}
	for c in _paleta:
		conjunto[_chave(c)] = true
	return conjunto


func _em_colisao() -> Dictionary:
	var conjunto := {}
	for c in LutF765.cores_em_colisao(_paleta):
		conjunto[_chave(c)] = true
	return conjunto


func test_paleta_carregada_tem_contorno_e_so_o_par_conhecido_em_colisao() -> void:
	assert_gt(_paleta.size(), 100, "paleta.json carregada")
	assert_true(_conjunto_da_paleta().has(_chave(CONTORNO)), "contorno #052018 esta na paleta")
	# unico par da paleta real que cai na mesma celula 4x4x4 (1 unidade de vermelho de diferenca)
	assert_eq(_em_colisao().keys().size(), 2, "cores em colisao de celula")
	assert_true(_em_colisao().has(_chave(Color8(0x3e, 0x4e, 0x89))), "par conhecido #3e4e89/#3f4e89")
	assert_true(_em_colisao().has(_chave(Color8(0x3f, 0x4e, 0x89))), "par conhecido #3e4e89/#3f4e89")


func test_lut_so_tem_entradas_da_paleta() -> void:
	var conjunto := _conjunto_da_paleta()
	var fora := 0
	for b in LutF765.N:
		for g in LutF765.N:
			for r in LutF765.N:
				var c := _lut.get_pixel(b * LutF765.N + r, g)
				if not conjunto.has(_chave(c)):
					fora += 1
	assert_eq(fora, 0, "entradas da LUT fora da paleta")


func test_cor_da_paleta_passa_pela_lut_inalterada_inclusive_contorno() -> void:
	var diferentes := 0
	var da_paleta := _conjunto_da_paleta()
	var colisao := _em_colisao()
	for c in _paleta:
		for y in 4:
			for x in 4:
				var saida := LutF765.mapear(_lut, c, x, y)
				if colisao.has(_chave(c)):
					# par quase identico: sai o irmao da celula (ainda da paleta), nunca cor de fora
					if not da_paleta.has(_chave(saida)):
						diferentes += 1
				elif _chave(saida) != _chave(c):
					diferentes += 1
	assert_eq(diferentes, 0, "cor da paleta alterada pela LUT (cor x posicao)")
	assert_eq(_chave(LutF765.mapear(_lut, CONTORNO, 1, 2)), _chave(CONTORNO), "contorno #052018 alterado")


func test_zona_morta_luz_zero_deixa_toda_a_imagem_igual() -> void:
	# luz = 0: a tela so tem cores da paleta; o dither nao pode pontilhar nenhum pixel
	var lado := 16
	var imagem := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var colisao := _em_colisao()
	var sem_colisao: Array[Color] = []
	for c in _paleta:
		if not colisao.has(_chave(c)):
			sem_colisao.append(c)
	for i in lado * lado:
		imagem.set_pixel(i % lado, i / lado, sem_colisao[(i * 7) % sem_colisao.size()])
	var saida := LutF765.mapear_imagem(_lut, imagem)
	var diferentes := 0
	for y in lado:
		for x in lado:
			if _chave(saida.get_pixel(x, y)) != _chave(imagem.get_pixel(x, y)):
				diferentes += 1
	assert_eq(diferentes, 0, "pixels alterados na zona morta (luz = 0)")


func test_dither_ordenado_e_deterministico() -> void:
	# cor fora da paleta (meio-tom): mesma cor + mesma posicao = mesma saida, em 2 execucoes
	var divergencias := 0
	var maior_variacao := 0
	var da_paleta := _conjunto_da_paleta()
	for meio: Color in [Color8(100, 140, 90), Color8(60, 90, 60), Color8(180, 160, 120), Color8(120, 120, 200), Color8(200, 90, 90)]:
		assert_false(da_paleta.has(_chave(meio)), "fixture: meio-tom fora da paleta")
		var distintas := {}
		for y in 8:
			for x in 8:
				var a := LutF765.mapear(_lut, meio, x, y)
				var b := LutF765.mapear(_lut, meio, x, y)
				if _chave(a) != _chave(b):
					divergencias += 1
				distintas[_chave(a)] = true
		maior_variacao = maxi(maior_variacao, distintas.size())
	assert_eq(divergencias, 0, "mesma entrada e mesma posicao com saidas diferentes")
	assert_gt(maior_variacao, 1, "dither inerte: nenhuma posicao muda a saida de nenhum meio-tom")


func test_lut_b_nao_desfaz_a_troca_de_cor_do_gecko_azul() -> void:
	var frames := GeckoFrames.da_cor(Enums.COLOR.AZUL)
	var clipe: StringName = frames.get_animation_names()[0]
	var imagem := frames.get_frame_texture(clipe, 0).get_image()
	var saida := LutF765.mapear_imagem(_lut, imagem)
	var azuis := GeckoVariantes.tons(Enums.COLOR.AZUL)
	var verdes := GeckoVariantes.tons(Enums.COLOR.VERDE)
	var azul_antes := _contar(imagem, azuis)
	assert_gt(azul_antes, 0, "fixture: o frame azul tem pixels de corpo azul")
	assert_eq(_contar(saida, azuis), azul_antes, "pixels de corpo azul perdidos depois da LUT B")
	assert_eq(_contar(saida, verdes), 0, "corpo voltou ao verde depois da LUT B")


func _contar(imagem: Image, cores: Array[Color]) -> int:
	var chaves := {}
	for c in cores:
		chaves[_chave(c)] = true
	var total := 0
	for y in imagem.get_height():
		for x in imagem.get_width():
			var p := imagem.get_pixel(x, y)
			if p.a > 0.0 and chaves.has(_chave(p)):
				total += 1
	return total
