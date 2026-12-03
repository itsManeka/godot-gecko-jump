extends GutTest

## Agregador puro de FPS (FpsMedicao) e o decisor do flag `--fps`. Sem ambiente, sem arvore de cena.


func _quadros(n: int, ms: float) -> PackedFloat64Array:
	var quadros := PackedFloat64Array()
	for i in n:
		quadros.append(ms)
	return quadros


func test_600_quadros_de_16_6_ms_dao_fps_e_pior_quadro_exatos() -> void:
	var r: Dictionary = FpsMedicao.agregar(_quadros(600, 16.6))
	assert_true(r["ok"], "600 quadros validos dao resultado ok")
	assert_eq(r["quadros"], 600, "contagem de quadros")
	assert_almost_eq(float(r["fps_medio"]), 1000.0 / 16.6, 0.001, "fps medio = 1000 / 16.6")
	assert_almost_eq(float(r["pior_ms"]), 16.6, 0.0001, "pior quadro = 16.6 ms")


func test_um_quadro_lento_aparece_no_pior_e_nao_some_na_media() -> void:
	var tempos: PackedFloat64Array = _quadros(299, 16.6)
	tempos.append(50.0)
	tempos.append_array(_quadros(300, 16.6))
	assert_eq(tempos.size(), 600, "fixture: 599 normais + 1 lento")
	var r: Dictionary = FpsMedicao.agregar(tempos)
	assert_almost_eq(float(r["pior_ms"]), 50.0, 0.0001, "pior quadro = 50 ms exato")
	assert_almost_eq(float(r["pior_fps"]), 20.0, 0.0001, "pior FPS = 20")
	var esperado: float = 600.0 * 1000.0 / (599.0 * 16.6 + 50.0)
	assert_almost_eq(float(r["fps_medio"]), esperado, 0.001, "media pelo tempo total inclui o quadro lento")
	assert_lt(float(r["fps_medio"]), 1000.0 / 16.6, "a media sente o quadro lento (menor que 60,2)")


func test_lista_vazia_e_erro_explicito_sem_divisao_por_zero() -> void:
	var r: Dictionary = FpsMedicao.agregar(PackedFloat64Array())
	assert_false(r["ok"], "lista vazia nao e ok")
	assert_eq(r["erro"], "sem quadros", "motivo explicito")
	assert_eq(r["quadros"], 0, "nenhum quadro")
	assert_eq(FpsMedicao.linha(r), "FPS_MEDICAO erro=sem quadros", "a linha tambem carrega o erro")


func test_tempos_nao_positivos_sao_descartados() -> void:
	var r: Dictionary = FpsMedicao.agregar(PackedFloat64Array([0.0, -5.0]))
	assert_false(r["ok"], "so valores <= 0 equivale a lista vazia")
	var r2: Dictionary = FpsMedicao.agregar(PackedFloat64Array([0.0, 20.0]))
	assert_eq(r2["quadros"], 1, "o zero nao conta")
	assert_almost_eq(float(r2["fps_medio"]), 50.0, 0.0001, "20 ms = 50 FPS")


func test_linha_parseavel_do_resultado() -> void:
	var r: Dictionary = FpsMedicao.agregar(PackedFloat64Array([20.0, 20.0, 50.0]))
	assert_eq(
		FpsMedicao.linha(r),
		"FPS_MEDICAO fps_medio=33.33 pior_ms=50.00 pior_fps=20.00 quadros=3",
		"linha de 1 linha com 2 casas"
	)


func test_decide_duracao_release_e_invalidos_desligam() -> void:
	assert_eq(FpsMedicao.decide_duracao("5", false), 0.0, "release nunca mede")
	assert_eq(FpsMedicao.decide_duracao(null, true), 0.0, "ausente desliga")
	assert_eq(FpsMedicao.decide_duracao("abc", true), 0.0, "texto invalido desliga")
	assert_eq(FpsMedicao.decide_duracao("0", true), 0.0, "zero desliga")
	assert_eq(FpsMedicao.decide_duracao("500", true), 0.0, "acima do maximo desliga")


func test_decide_duracao_valida_e_padrao() -> void:
	assert_eq(FpsMedicao.decide_duracao("", true), 10.0, "--fps sem valor = 10 s")
	assert_eq(FpsMedicao.decide_duracao("2.5", true), 2.5, "valor decimal")


func test_read_raw_sem_args_devolve_null() -> void:
	assert_true(FpsMedicao.read_raw() == null, "runner GUT sem --fps devolve null")
