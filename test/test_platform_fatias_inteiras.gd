extends GutTest

# Fatias da Platform em pixel inteiro: PontaEsq, Miolo e PontaDir encostam sem vao (a fracao deixava um risco vazio no
# render) e a largura visual e roundi(largura), simetrica em torno de x = 0. A colisao segue a largura pedida (sem arredondar).
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
# largura pedida -> largura visual esperada (roundi: .5 arredonda para longe de zero)
const LARGURAS := {120.0: 120, 112.0: 112, 100.0: 100, 88.0: 88, 117.4: 117, 103.5: 104, 99.6: 100, 88.5: 89}

var _cor_original: Enums.COLOR


func before_each() -> void:
	_cor_original = Global.cor_gecko
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	Global.cor_gecko = _cor_original
	Global.platforms = []
	# set_largura menor libera repeticoes do miolo com queue_free (fim do frame): sem este frame o GUT as conta como orfaos
	await get_tree().process_frame


func _nova(cor: Enums.COLOR, largura: float) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	add_child_autofree(p)
	p.set_largura(largura)
	return p


func _fatias(p: Platform) -> Array:
	return [p.get_node("Visual/PontaEsq"), p.get_node("Visual/Miolo"), p.get_node("Visual/PontaDir")]


func _e_inteiro(v: float) -> bool:
	return v == roundf(v)


# C1960
func test_posicoes_tamanhos_e_bordas_das_fatias_sao_inteiros_nas_4_familias_e_larguras_fracionarias() -> void:
	for cor in Enums.COLOR.values():
		for largura in LARGURAS:
			var p := _nova(cor, largura)
			for fatia in _fatias(p):
				var rotulo := "cor %d largura %s %s" % [cor, largura, fatia.name]
				assert_true(_e_inteiro(fatia.position.x), "%s: position.x inteiro (%s)" % [rotulo, fatia.position.x])
				assert_true(_e_inteiro(fatia.size.x), "%s: size.x inteiro (%s)" % [rotulo, fatia.size.x])
				assert_true(_e_inteiro(fatia.position.x + fatia.size.x), "%s: borda direita inteira" % rotulo)


# C1961
func test_bordas_das_fatias_encostam_sem_vao_com_desvio_exato_zero() -> void:
	for cor in Enums.COLOR.values():
		for largura in LARGURAS:
			var p := _nova(cor, largura)
			var f := _fatias(p)
			var dir_ponta_esq: float = f[0].position.x + f[0].size.x
			var dir_miolo: float = f[1].position.x + f[1].size.x
			assert_eq(dir_ponta_esq - f[1].position.x, 0.0, "cor %d largura %s: vao entre PontaEsq e Miolo" % [cor, largura])
			assert_eq(dir_miolo - f[2].position.x, 0.0, "cor %d largura %s: vao entre Miolo e PontaDir" % [cor, largura])


# C1962
func test_largura_visual_e_o_roundi_da_largura_e_simetrica_em_torno_de_zero() -> void:
	for cor in Enums.COLOR.values():
		for largura in LARGURAS:
			var p := _nova(cor, largura)
			var f := _fatias(p)
			var esq: float = f[0].position.x + Platform.FOLGA_PX
			var dir: float = f[2].position.x + Platform.PONTA_PX
			assert_eq(roundi(largura), int(LARGURAS[largura]), "fixture: roundi(%s)" % largura)
			assert_eq(int(dir - esq), int(LARGURAS[largura]), "cor %d largura %s: largura visual total" % [cor, largura])
			assert_lte(absf(esq + dir), 1.0, "cor %d largura %s: simetria em torno de x = 0 (esq %s, dir %s)" % [cor, largura, esq, dir])


# C1963
func test_colisao_segue_a_largura_pedida_e_o_visual_difere_no_maximo_meio_pixel_por_lado() -> void:
	for largura in LARGURAS:
		var p := _nova(Enums.COLOR.VERDE, largura)
		var forma := p.shape.shape as RectangleShape2D
		assert_almost_eq(forma.size.x, largura, 0.001, "largura %s: colisao sem arredondar" % largura)
		var f := _fatias(p)
		var esq: float = f[0].position.x + Platform.FOLGA_PX
		var dir: float = f[2].position.x + Platform.PONTA_PX
		# 0.5 px do arredondamento da largura + 0.5 px de a borda inteira nao poder ficar centrada (esq e dir inteiros,
		# |esq + dir| <= 1): o pior lado desvia ate 1 px da colisao (ex.: 117.4 -> bordas -59/58, colisao -58.7/58.7)
		assert_lte(absf(esq - (-largura / 2.0)), 1.0, "largura %s: borda esquerda visual x colisao" % largura)
		assert_lte(absf(dir - largura / 2.0), 1.0, "largura %s: borda direita visual x colisao" % largura)
		assert_lte(absf((dir - esq) - largura), 0.5, "largura %s: largura visual x colisao" % largura)


# C1964
func test_set_largura_repetido_nao_acumula_drift_e_volta_aos_mesmos_inteiros() -> void:
	var p := _nova(Enums.COLOR.VERDE, 88.0)
	var primeiro: Array = []
	for fatia in _fatias(p):
		primeiro.append([fatia.position.x, fatia.size.x])
	for largura in [120.0, 117.4, 88.0]:
		p.set_largura(largura)
	var f := _fatias(p)
	for i in 3:
		assert_eq(f[i].position.x, primeiro[i][0], "%s: position.x volta ao do 1o 88" % f[i].name)
		assert_eq(f[i].size.x, primeiro[i][1], "%s: size.x volta ao do 1o 88" % f[i].name)


# C1965
func test_soma_das_fatias_e_a_largura_arredondada_em_88_120_e_nas_fracionarias() -> void:
	for largura in LARGURAS:
		var p := _nova(Enums.COLOR.VERDE, largura)
		var f := _fatias(p)
		var corpo: float = (f[0].size.x - Platform.FOLGA_PX) + f[1].size.x + (f[2].size.x - Platform.FOLGA_PX)
		assert_eq(corpo, float(LARGURAS[largura]), "largura %s: as fatias somam o valor arredondado" % largura)
	var p88 := _nova(Enums.COLOR.VERDE, 88.0)
	assert_eq((p88.get_node("Visual/PontaEsq") as TextureRect).position.x, -88.0 / 2.0 - Platform.FOLGA_PX, "88: folga da ponta esquerda")
