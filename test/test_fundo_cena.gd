extends GutTest

# f749 T2: FundoBiomas le o cena.json de cada bioma (tabela, fatores, particulas, base). Fixtures em memoria para o que
# precisa mudar; o resto confere os JSON/PNG reais de assets/cenarios/.
const RAIZ := "res://assets/cenarios/"
const NOMES: Array[String] = ["manha", "ceu", "por_do_sol", "noite"]
const LARGURA := 360


func _cena_fixture(fator_c0: float = 0.05) -> Dictionary:
	return {
		"nome": "fixture",
		"largura": 360,
		"ceu": {"arquivo": "ceu.png", "altura": 1034},
		"camadas":
		[
			{"arquivo": "c0.png", "fator": fator_c0, "altura": 1100},
			{"arquivo": "c1.png", "fator": 0.15, "altura": 1240},
			{"arquivo": "c2.png", "fator": 0.3, "altura": 1420},
		],
		"particulas": {"el": "folha", "n": 9},
		"base": [{"arquivo": "base-0.png", "velocidade": 6.0, "altura": 80, "periodo": 360}],
	}


func _json_real(pasta: String) -> Dictionary:
	var lido: Dictionary = FundoBiomas.carregar(RAIZ + pasta + "/cena.json")
	assert_true(bool(lido["ok"]), "pre-condicao: %s/cena.json valido (%s)" % [pasta, lido["erro"]])
	return lido["cena"]


# --- C1465 ---


func test_tabela_na_ordem_manha_ceu_por_do_sol_noite_com_clamp() -> void:
	assert_eq(FundoBiomas.QUANTIDADE, 4, "C1465: 4 biomas")
	for bioma in range(4):
		var do_json: String = str(_json_real(NOMES[bioma])["nome"])
		assert_eq(FundoBiomas.nome(bioma), do_json, "C1465: bioma %d tem o nome lido do cena.json da pasta %s" % [bioma, NOMES[bioma]])
		assert_eq(do_json, NOMES[bioma], "C1465: bioma %d = %s" % [bioma, NOMES[bioma]])
		assert_eq(FundoBiomas.texturas(bioma).size(), 4, "C1465: bioma %d tem [ceu, c0, c1, c2]" % bioma)
	assert_eq(FundoBiomas.texturas(-1), FundoBiomas.texturas(0), "C1465: indice -1 vale o bioma 0")
	assert_eq(FundoBiomas.texturas(9), FundoBiomas.texturas(3), "C1465: indice 9 vale o bioma 3")
	assert_eq(FundoBiomas.nome(9), "noite", "C1465: nome(9) vale a noite")


# --- C1466 ---


func test_fatores_de_parallax_vem_do_json_e_nao_de_constante_do_jogo() -> void:
	var lido: Dictionary = FundoBiomas.parse(_cena_fixture(0.5))
	assert_true(bool(lido["ok"]), "C1466: fixture valida")
	var camadas: Array = (lido["cena"] as Dictionary)["camadas"]
	assert_eq(float((camadas[0] as Dictionary)["fator"]), 0.5, "C1466: o fator lido de c0 e 0.5 (do JSON)")
	assert_ne(0.5, FundoBiomas.fatores(0)[0], "C1466: pre-condicao, 0.5 nao e o fator real do manha.json")
	var reais: Array[float] = FundoBiomas.fatores(0)
	assert_eq(reais.size(), 3, "C1466: 3 fatores por bioma")
	assert_almost_eq(reais[0], 0.05, 0.0001, "C1466: c0 do manha.json = 0.05")
	assert_almost_eq(reais[1], 0.15, 0.0001, "C1466: c1 do manha.json = 0.15")
	assert_almost_eq(reais[2], 0.3, 0.0001, "C1466: c2 do manha.json = 0.3")


func test_particulas_do_json_e_noite_com_12() -> void:
	var esperado_el: Array[String] = ["folha", "fiapo", "cisco", "cintila"]
	for bioma in range(4):
		assert_eq(FundoBiomas.particulas_el(bioma), esperado_el[bioma], "particulas.el do bioma %d vem do JSON" % bioma)
		assert_eq(FundoBiomas.particulas_n_json(bioma), 9, "particulas.n do JSON do bioma %d" % bioma)
	for bioma in range(3):
		assert_eq(FundoBiomas.particulas_n(bioma), 9, "bioma %d usa o n do JSON" % bioma)
	assert_eq(FundoBiomas.particulas_n(3), 12, "a noite usa a constante do jogo (12), nao o n do JSON")


# --- C1467 ---


func test_json_ausente_ou_corrompido_da_erro_explicito() -> void:
	var ausente: Dictionary = FundoBiomas.carregar(RAIZ + "nao_existe/cena.json")
	assert_false(bool(ausente["ok"]), "C1467: arquivo inexistente falha")
	assert_string_contains(str(ausente["erro"]), "JSON nao encontrado", "C1467: o erro diz que o arquivo nao existe")
	assert_eq((ausente["cena"] as Dictionary).size(), 0, "C1467: nenhuma tabela parcial")

	var sem_camadas: Dictionary = _cena_fixture()
	sem_camadas.erase("camadas")
	var lido: Dictionary = FundoBiomas.parse(sem_camadas)
	assert_false(bool(lido["ok"]), "C1467: chave 'camadas' faltando falha")
	assert_string_contains(str(lido["erro"]), "camadas", "C1467: o erro cita 'camadas'")
	assert_eq((lido["cena"] as Dictionary).size(), 0, "C1467: sem camadas nao ha cena parcial")

	var sem_fator: Dictionary = _cena_fixture()
	(sem_fator["camadas"] as Array)[1] = {"arquivo": "c1.png", "altura": 1240}
	assert_false(bool(FundoBiomas.parse(sem_fator)["ok"]), "C1467: camada sem fator falha")

	var sem_particulas: Dictionary = _cena_fixture()
	sem_particulas.erase("particulas")
	assert_false(bool(FundoBiomas.parse(sem_particulas)["ok"]), "C1467: sem 'particulas' falha")

	var sem_base: Dictionary = _cena_fixture()
	sem_base.erase("base")
	assert_false(bool(FundoBiomas.parse(sem_base)["ok"]), "C1467: sem 'base' falha")


# --- C1468 ---


func test_guarda_de_fator_unico_cita_o_offset_compartilhado_do_crossfade() -> void:
	var cenas: Array = []
	for bioma in range(4):
		cenas.append(_json_real(NOMES[bioma]))
	assert_eq(FundoBiomas.verificar_fator_unico(cenas), "", "C1468: os 4 JSON reais tem o mesmo fator")
	var divergente: Array = [_cena_fixture(), _cena_fixture(), _cena_fixture(0.07), _cena_fixture()]
	var mensagem: String = FundoBiomas.verificar_fator_unico(divergente)
	assert_ne(mensagem, "", "C1468: fator do bioma 2 diferente do bioma 0 reprova")
	assert_string_contains(mensagem, "offset do crossfade e compartilhado", "C1468: a mensagem explica o offset compartilhado")
	assert_string_contains(mensagem, "C908", "C1468: a mensagem cita o C908")
	assert_string_contains(mensagem, "bioma 2", "C1468: a mensagem aponta o bioma divergente")


# --- C1469 ---


func test_alturas_reais_dos_png_batem_com_o_json() -> void:
	for bioma in range(4):
		var cena: Dictionary = _json_real(NOMES[bioma])
		assert_eq(int(cena["largura"]), LARGURA, "C1469: largura do JSON do bioma %d" % bioma)
		var texturas: Array = FundoBiomas.texturas(bioma)
		assert_eq(texturas.size(), 4, "C1469: bioma %d tem 4 texturas" % bioma)
		assert_eq(int((cena["ceu"] as Dictionary)["altura"]), 1034, "C1469: ceu do JSON tem 1034")
		assert_eq(texturas[0].get_height(), 1034, "C1469: PNG do ceu do bioma %d tem 1034" % bioma)
		assert_eq(texturas[0].get_width(), LARGURA, "C1469: largura do ceu do bioma %d" % bioma)
		var esperado: Array[int] = [1100, 1240, 1420]
		for i in range(3):
			var altura_json: int = int(((cena["camadas"] as Array)[i] as Dictionary)["altura"])
			assert_eq(altura_json, esperado[i], "C1469: c%d do JSON do bioma %d" % [i, bioma])
			assert_eq(texturas[i + 1].get_height(), altura_json, "C1469: PNG de c%d do bioma %d com a altura do JSON" % [i, bioma])
			assert_gte(texturas[i + 1].get_height(), 960, "C1469: c%d do bioma %d >= 960" % [i, bioma])
			assert_eq(texturas[i + 1].get_width(), LARGURA, "C1469: largura de c%d do bioma %d" % [i, bioma])
		assert_eq(FundoBiomas.alturas(bioma), [1034, 1100, 1240, 1420] as Array[int], "C1469: alturas() expoe as do JSON (bioma %d)" % bioma)


# --- C1470 ---


func test_base_lida_do_json_tem_2_faixas_6_14_altura_80_periodo_360() -> void:
	var lido: Dictionary = FundoBiomas.carregar_base(RAIZ + "base/cena.json")
	assert_true(bool(lido["ok"]), "C1470: base/cena.json valido (%s)" % lido["erro"])
	var faixas: Array = FundoBiomas.base()
	assert_eq(faixas.size(), 2, "C1470: 2 faixas")
	assert_eq(faixas.size(), (lido["faixas"] as Array).size(), "C1470: FundoBiomas expoe as faixas do JSON")
	assert_eq(float((faixas[0] as Dictionary)["velocidade"]), 6.0, "C1470: faixa 0 a 6.0")
	assert_eq(float((faixas[1] as Dictionary)["velocidade"]), 14.0, "C1470: faixa 1 a 14.0")
	for i in range(2):
		var faixa: Dictionary = faixas[i]
		assert_eq(int(faixa["altura"]), 80, "C1470: faixa %d com altura 80" % i)
		assert_eq(int(faixa["periodo"]), 360, "C1470: faixa %d com periodo 360" % i)
		assert_eq(str(faixa["arquivo"]), "base-%d.png" % i, "C1470: arquivo da faixa %d" % i)
		assert_eq(float((lido["faixas"] as Array)[i]["velocidade"]), float(faixa["velocidade"]), "C1470: velocidade da faixa %d igual a do JSON" % i)
