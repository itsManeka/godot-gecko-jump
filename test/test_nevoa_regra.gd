extends GutTest

# f619 T1: regra pura da nevoa (NevoaRegra + NevoaRegime). Esperados calculados das constantes de NevoaRegime (sem
# literal de regime no teste: a T6 troca os valores). Altura da tela sempre passada como argumento.
const ALTURA := 640.0
const EPS := 0.0001


func _y_seguro(h: float) -> float:
	return h - NevoaRegime.DISTANCIA_SEGURA


func _y_perigo(h: float) -> float:
	return h - NevoaRegime.DISTANCIA_PERIGO


func _esperado(seguro: float, perigo: float, p: float) -> float:
	return seguro + (perigo - seguro) * p


# C938
func test_menu_usa_o_regime_de_menu_mesmo_com_y_na_faixa_de_aproximacao() -> void:
	var y_na_faixa: float = _y_perigo(ALTURA)
	assert_almost_eq(NevoaRegra.opacidade(false, y_na_faixa, ALTURA), NevoaRegime.OPACIDADE_MENU, EPS, "C938: menu opacidade do regime de menu")
	assert_almost_eq(NevoaRegra.altura(false, y_na_faixa, ALTURA), NevoaRegime.ALTURA_MENU, EPS, "C938: menu altura do regime de menu")
	assert_ne(NevoaRegra.opacidade(true, y_na_faixa, ALTURA), NevoaRegra.opacidade(false, y_na_faixa, ALTURA), "C938: com a partida iniciada o mesmo y muda a opacidade")


# C939
func test_zona_segura_retorna_altura_e_alfa_seguros() -> void:
	for y in [0.0, 100.0, _y_seguro(ALTURA) - 1.0]:
		assert_almost_eq(NevoaRegra.opacidade(true, y, ALTURA), NevoaRegime.OPACIDADE_SEGURA, EPS, "C939: opacidade segura em y=%.1f" % y)
		assert_almost_eq(NevoaRegra.altura(true, y, ALTURA), NevoaRegime.ALTURA_SEGURA, EPS, "C939: altura segura em y=%.1f" % y)


# C940
func test_aproximacao_p0_e_igual_a_segura_e_p1_e_igual_a_perigo() -> void:
	assert_almost_eq(NevoaRegra.perigo(_y_seguro(ALTURA), ALTURA), 0.0, EPS, "C940: y no limiar seguro = p 0")
	assert_almost_eq(NevoaRegra.perigo(_y_perigo(ALTURA), ALTURA), 1.0, EPS, "C940: y no limiar de perigo = p 1")
	assert_almost_eq(NevoaRegra.opacidade(true, _y_seguro(ALTURA), ALTURA), NevoaRegime.OPACIDADE_SEGURA, EPS, "C940: p=0 opacidade segura")
	assert_almost_eq(NevoaRegra.altura(true, _y_seguro(ALTURA), ALTURA), NevoaRegime.ALTURA_SEGURA, EPS, "C940: p=0 altura segura")
	assert_almost_eq(NevoaRegra.opacidade(true, _y_perigo(ALTURA), ALTURA), NevoaRegime.OPACIDADE_PERIGO, EPS, "C940: p=1 opacidade de perigo")
	assert_almost_eq(NevoaRegra.altura(true, _y_perigo(ALTURA), ALTURA), NevoaRegime.ALTURA_PERIGO, EPS, "C940: p=1 altura de perigo")


# C941
func test_p_meio_interpola_linear_entre_segura_e_perigo() -> void:
	for h in [ALTURA, 800.0]:
		var y_meio: float = (_y_seguro(h) + _y_perigo(h)) / 2.0
		assert_almost_eq(NevoaRegra.perigo(y_meio, h), 0.5, EPS, "C941: ponto medio = p 0.5 (H=%d)" % int(h))
		assert_almost_eq(NevoaRegra.opacidade(true, y_meio, h), _esperado(NevoaRegime.OPACIDADE_SEGURA, NevoaRegime.OPACIDADE_PERIGO, 0.5), EPS, "C941: opacidade linear (H=%d)" % int(h))
		assert_almost_eq(NevoaRegra.altura(true, y_meio, h), _esperado(NevoaRegime.ALTURA_SEGURA, NevoaRegime.ALTURA_PERIGO, 0.5), EPS, "C941: altura linear (H=%d)" % int(h))
	var y_quarto: float = _y_seguro(ALTURA) + (_y_perigo(ALTURA) - _y_seguro(ALTURA)) * 0.25
	assert_almost_eq(NevoaRegra.opacidade(true, y_quarto, ALTURA), _esperado(NevoaRegime.OPACIDADE_SEGURA, NevoaRegime.OPACIDADE_PERIGO, 0.25), EPS, "C941: p=0.25 tambem linear (sem curva)")


# C942
func test_y_fora_da_faixa_clampa_em_p0_e_p1() -> void:
	assert_almost_eq(NevoaRegra.perigo(100000.0, ALTURA), 1.0, EPS, "C942: y muito grande clampa em p 1")
	assert_almost_eq(NevoaRegra.perigo(-500.0, ALTURA), 0.0, EPS, "C942: y negativo clampa em p 0")
	assert_almost_eq(NevoaRegra.opacidade(true, 100000.0, ALTURA), NevoaRegime.OPACIDADE_PERIGO, EPS, "C942: y muito grande nao extrapola a opacidade")
	assert_almost_eq(NevoaRegra.opacidade(true, -500.0, ALTURA), NevoaRegime.OPACIDADE_SEGURA, EPS, "C942: y negativo nao extrapola a opacidade")
	assert_almost_eq(NevoaRegra.altura(true, 100000.0, ALTURA), NevoaRegime.ALTURA_PERIGO, EPS, "C942: y muito grande nao extrapola a altura")
	assert_almost_eq(NevoaRegra.altura(true, -500.0, ALTURA), NevoaRegime.ALTURA_SEGURA, EPS, "C942: y negativo nao extrapola a altura")


# C943
func test_monotonia_opacidade_e_altura_nao_diminuem_com_y_crescente() -> void:
	var op_anterior: float = -1.0
	var alt_anterior: float = -1.0
	var violacoes: int = 0
	var y: float = -100.0
	while y <= ALTURA + 200.0:
		var op: float = NevoaRegra.opacidade(true, y, ALTURA)
		var alt: float = NevoaRegra.altura(true, y, ALTURA)
		if op < op_anterior - EPS or alt < alt_anterior - EPS:
			violacoes += 1
		op_anterior = op
		alt_anterior = alt
		y += 4.0
	assert_eq(violacoes, 0, "C943: passos de y em que opacidade ou altura diminuiram")
	assert_gt(NevoaRegra.opacidade(true, _y_perigo(ALTURA), ALTURA), NevoaRegra.opacidade(true, _y_seguro(ALTURA), ALTURA), "C943: o perigo e mais opaco que a zona segura")


# C962
func test_valores_finais_respeitam_o_teto_de_opacidade_efetiva_e_a_altura_maxima() -> void:
	var maximo: float = 0.0
	var maior_altura: float = 0.0
	var y: float = -100.0
	while y <= ALTURA + 200.0:
		maximo = maxf(maximo, NevoaRegra.opacidade_efetiva(NevoaRegra.opacidade(true, y, ALTURA)))
		maior_altura = maxf(maior_altura, NevoaRegra.altura(true, y, ALTURA))
		y += 4.0
	assert_lte(maximo, NevoaRegime.TETO_OPACIDADE_EFETIVA + EPS, "C962: alfa efetivo maximo sobre a faixa de y acima do teto")
	assert_lte(maior_altura, NevoaRegime.ALTURA_MAXIMA + EPS, "C962: altura sobre a faixa de y acima da altura maxima aprovada")
	assert_lte(NevoaRegime.ALTURA_PERIGO, NevoaRegime.ALTURA_MAXIMA, "C962: altura de perigo acima da altura maxima aprovada")
	assert_lte(NevoaRegra.opacidade_efetiva(NevoaRegime.OPACIDADE_PERIGO), NevoaRegime.TETO_OPACIDADE_EFETIVA + EPS, "C962: alfa de perigo acima do teto efetivo")


# C1487
func test_c1487_duas_camadas_e_opacidade_efetiva_das_tres_faixas_de_perigo_no_teto() -> void:
	assert_eq(NevoaRegime.CAMADAS, 2, "C1487: a nuvem tem 2 camadas")
	assert_almost_eq(NevoaRegime.TETO_OPACIDADE_EFETIVA, 0.70, EPS, "C1487: teto efetivo 0.70")
	assert_eq(NevoaRegime.DISTANCIA_SEGURA, 176.0, "C1487: distancia segura inalterada")
	assert_eq(NevoaRegime.DISTANCIA_PERIGO, 32.0, "C1487: distancia de perigo inalterada")
	var por_regime: Dictionary = {
		"menu": NevoaRegime.OPACIDADE_MENU,
		"segura": NevoaRegime.OPACIDADE_SEGURA,
		"perigo": NevoaRegime.OPACIDADE_PERIGO,
	}
	for regime in por_regime:
		var efetiva: float = NevoaRegra.opacidade_efetiva(por_regime[regime])
		assert_lte(efetiva, NevoaRegime.TETO_OPACIDADE_EFETIVA + EPS, "C1487: opacidade efetiva de 2 faixas no regime %s acima do teto" % regime)
		assert_almost_eq(efetiva, 1.0 - pow(1.0 - float(por_regime[regime]), 2.0), EPS, "C1487: efetiva no regime %s soma 2 faixas" % regime)
	assert_gt(NevoaRegra.opacidade_efetiva(NevoaRegime.OPACIDADE_PERIGO), NevoaRegra.opacidade_efetiva(NevoaRegime.OPACIDADE_SEGURA), "C1487: perigo mais opaco que a zona segura")


# C944
func test_opacidade_efetiva_combinada_e_o_maximo_respeita_o_teto() -> void:
	assert_almost_eq(NevoaRegra.opacidade_efetiva(0.5, 1), 0.5, EPS, "C944: n=1 devolve a propria opacidade")
	assert_almost_eq(NevoaRegra.opacidade_efetiva(0.5, 2), 0.75, EPS, "C944: n=2 combina 1-(1-a)^2")
	var a: float = 0.4
	assert_almost_eq(NevoaRegra.opacidade_efetiva(a), 1.0 - pow(1.0 - a, float(NevoaRegime.CAMADAS)), EPS, "C944: padrao usa n da constante")
	var maximo: float = 0.0
	var y: float = -100.0
	while y <= ALTURA + 200.0:
		maximo = maxf(maximo, NevoaRegra.opacidade_efetiva(NevoaRegra.opacidade(true, y, ALTURA)))
		y += 4.0
	maximo = maxf(maximo, NevoaRegra.opacidade_efetiva(NevoaRegime.OPACIDADE_PERIGO))
	assert_lte(maximo, NevoaRegime.TETO_OPACIDADE_EFETIVA + EPS, "C944: opacidade efetiva maxima acima do teto")
