extends GutTest

# Agregacao do lote de medicao (test/support/EstatisticasMedicao.gd): listas de resultados escritas a mao, sem Stage.

const NOMES: Array[StringName] = [&"cicladora", &"vai_e_vem", &"ninguem"]


func _partida(
	curva: String, perfil: String, pontos: int, duracao: float, estagios: Dictionary = {},
	mecanicas: Dictionary = {}, cortada: bool = false
) -> Dictionary:
	return {
		"curva": curva,
		"perfil": perfil,
		"pontos": pontos,
		"duracao_s": duracao,
		"cortada": cortada,
		"estagios": estagios,
		"mecanicas": mecanicas,
	}


func _limiar(limiar: String, pontos: int = 10, segundos: float = 5.0) -> Dictionary:
	return {"limiar": limiar, "pontos": pontos, "segundos": segundos}


func _universos() -> Dictionary:
	return {"a": {"estagios": 4, "mecanicas": NOMES}, "b": {"estagios": 3, "mecanicas": NOMES}}


func test_saida_separa_os_grupos_por_curva_e_perfil() -> void:
	var partidas := [
		_partida("a", "dono", 10, 1.0),
		_partida("a", "casual", 20, 2.0),
		_partida("b", "dono", 30, 3.0),
		_partida("b", "casual", 40, 4.0),
	]
	var saida: Dictionary = EstatisticasMedicao.agregar(partidas, _universos())
	assert_eq(saida.keys(), ["a", "b"], "so as curvas no topo, sem agregado geral")
	var esperado := {"a": {"dono": 10, "casual": 20}, "b": {"dono": 30, "casual": 40}}
	for curva in esperado:
		var perfis: Array = (saida[curva] as Dictionary).keys()
		perfis.sort()
		assert_eq(perfis, ["casual", "dono"], "so perfis dentro da curva %s" % curva)
		for perfil in esperado[curva]:
			var grupo: Dictionary = saida[curva][perfil]
			assert_eq(grupo["n"], 1, "%s/%s: n" % [curva, perfil])
			assert_eq(grupo["pontos"]["mediana"], float(esperado[curva][perfil]), "%s/%s: mediana" % [curva, perfil])


func test_mediana_melhor_e_percentis_por_posto_mais_proximo() -> void:
	var pontos := [70, 10, 100, 40, 90, 20, 60, 30, 80, 50]
	var partidas: Array = []
	for p in pontos:
		partidas.append(_partida("a", "dono", p, p / 2.0))
	var par: Dictionary = EstatisticasMedicao.agregar_grupo(partidas, 4, NOMES)
	assert_eq(par["pontos"]["mediana"], 55.0, "N par: media dos dois centrais")
	assert_eq(par["pontos"]["melhor"], 100.0, "melhor")
	assert_eq(par["pontos"]["p10"], 10.0, "p10 de 10 = 1o")
	assert_eq(par["pontos"]["p25"], 30.0, "p25 de 10 = 3o")
	assert_eq(par["pontos"]["p75"], 80.0, "p75 de 10 = 8o")
	assert_eq(par["pontos"]["p90"], 90.0, "p90 de 10 = 9o")
	assert_eq(par["duracao_s"]["mediana"], 27.5, "duracao: mediana")
	assert_eq(par["duracao_s"]["melhor"], 50.0, "duracao: melhor")
	assert_eq(par["duracao_s"]["p90"], 45.0, "duracao: p90")
	assert_eq(partidas[0]["pontos"], 70, "a entrada nao e reordenada")
	partidas.pop_back()
	var impar: Dictionary = EstatisticasMedicao.agregar_grupo(partidas, 4, NOMES)
	# Restam 70,10,100,40,90,20,60,30,80
	assert_eq(impar["pontos"]["mediana"], 60.0, "N impar: o central")
	assert_eq(impar["pontos"]["p90"], 100.0, "p90 de 9 = 9o")
	assert_eq(impar["duracao_s"]["mediana"], 30.0, "duracao: N impar")


func test_taxas_sobre_o_total_e_zero_para_quem_ninguem_alcancou() -> void:
	var partidas := [
		_partida("a", "dono", 1, 1.0, {1: _limiar("pontos")}, {&"cicladora": {"pontos": 30, "segundos": 40.0}}),
		_partida("a", "dono", 2, 1.0, {1: _limiar("tempo"), 2: _limiar("tempo")}),
		_partida("a", "dono", 3, 1.0),
		_partida("a", "dono", 4, 1.0),
	]
	var grupo: Dictionary = EstatisticasMedicao.agregar_grupo(partidas, 4, NOMES)
	assert_eq(grupo["estagios"].keys(), ["1", "2", "3"], "todos os estagios da curva")
	assert_eq(grupo["estagios"]["1"]["taxa"], 0.5, "2 de 4")
	assert_eq(grupo["estagios"]["2"]["taxa"], 0.25, "1 de 4")
	assert_eq(grupo["estagios"]["3"]["taxa"], 0.0, "ninguem: 0")
	assert_eq(grupo["mecanicas"].keys(), ["cicladora", "vai_e_vem", "ninguem"], "todas as mecanicas")
	assert_eq(grupo["mecanicas"]["cicladora"]["taxa"], 0.25, "1 de 4")
	assert_eq(grupo["mecanicas"]["cicladora"]["mediana_pontos"], 30.0, "pontos ate a estreia")
	assert_eq(grupo["mecanicas"]["cicladora"]["mediana_segundos"], 40.0, "tempo ate a estreia")
	assert_eq(grupo["mecanicas"]["ninguem"]["taxa"], 0.0, "ninguem: 0")


func test_conta_por_limiar_em_cada_estagio() -> void:
	var partidas := [
		_partida("a", "dono", 1, 1.0, {1: _limiar("pontos")}),
		_partida("a", "dono", 2, 1.0, {1: _limiar("pontos")}),
		_partida("a", "dono", 3, 1.0, {1: _limiar("pontos")}),
		_partida("a", "dono", 4, 1.0, {1: _limiar("tempo")}),
		_partida("a", "dono", 5, 1.0, {1: _limiar("tempo")}),
	]
	# O lote grava as fatias em JSON: chaves dos estagios viram texto e numeros viram float
	var lidas: Array = JSON.parse_string(JSON.stringify(partidas))
	for entrada: Array in [partidas, lidas]:
		var grupo: Dictionary = EstatisticasMedicao.agregar_grupo(entrada, 4, NOMES)
		assert_eq(grupo["estagios"]["1"]["pontos"], 3, "pelo limiar de pontos")
		assert_eq(grupo["estagios"]["1"]["tempo"], 2, "pelo limiar de tempo")
		assert_eq(grupo["estagios"]["1"]["taxa"], 1.0, "todos chegaram")


func test_cortadas_entram_no_n_e_grupo_vazio_nao_divide_por_zero() -> void:
	var partidas := [
		_partida("a", "dono", 200, 240.0, {1: _limiar("pontos")}, {}, true),
		_partida("a", "dono", 4, 3.0),
	]
	var grupo: Dictionary = EstatisticasMedicao.agregar_grupo(partidas, 4, NOMES)
	assert_eq(grupo["n"], 2, "a cortada entra no N")
	assert_eq(grupo["cortadas"], 1, "e e contada")
	assert_eq(grupo["estagios"]["1"]["taxa"], 0.5, "entra nas taxas")
	assert_eq(grupo["pontos"]["melhor"], 200.0, "entra nos pontos")
	var vazio: Dictionary = EstatisticasMedicao.agregar_grupo([], 4, NOMES)
	assert_eq(vazio["n"], 0, "grupo vazio")
	assert_eq(vazio["cortadas"], 0, "sem cortadas")
	assert_eq(vazio["estagios"]["1"]["taxa"], 0.0, "taxa 0, sem divisao por zero")
	assert_eq(vazio["mecanicas"]["cicladora"]["taxa"], 0.0, "mecanica 0")
	assert_eq(vazio["pontos"]["mediana"], 0.0, "mediana 0")
