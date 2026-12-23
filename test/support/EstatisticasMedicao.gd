class_name EstatisticasMedicao
extends RefCounted
# Agregacao do lote de medicao: funcoes puras sobre os resultados das partidas, sempre separados por curva e perfil.
# Uma partida = {"curva", "perfil", "pontos", "duracao_s", "cortada", "estagios", "mecanicas"}, com os dois ultimos no
# formato do ObservadorPartida. Aceita tambem o que voltou do JSON (chaves de estagio em texto, numeros em float).

const PERCENTIS: Array[int] = [10, 25, 75, 90]


## `universos` = curva -> {"estagios": <quantos a curva tem>, "mecanicas": <nomes>}. Saida: curva -> perfil -> grupo.
static func agregar(partidas: Array, universos: Dictionary) -> Dictionary:
	var grupos: Dictionary = {}
	for partida: Dictionary in partidas:
		var curva := String(partida["curva"])
		var perfil := String(partida["perfil"])
		if not grupos.has(curva):
			grupos[curva] = {}
		if not grupos[curva].has(perfil):
			grupos[curva][perfil] = []
		grupos[curva][perfil].append(partida)
	for curva: String in grupos:
		for perfil: String in grupos[curva]:
			var universo: Dictionary = universos[curva]
			grupos[curva][perfil] = agregar_grupo(grupos[curva][perfil], universo["estagios"], universo["mecanicas"])
	return grupos


## Um grupo de uma curva e um perfil. O estagio 0 nao tem limiar e nao entra.
static func agregar_grupo(partidas: Array, total_estagios: int, nomes_mecanicas: Array) -> Dictionary:
	var n: int = partidas.size()
	var cortadas := 0
	var pontos: Array = []
	var duracoes: Array = []
	for partida: Dictionary in partidas:
		cortadas += 1 if partida["cortada"] else 0
		pontos.append(float(partida["pontos"]))
		duracoes.append(float(partida["duracao_s"]))
	var estagios: Dictionary = {}
	for indice in range(1, total_estagios):
		var chave := str(indice)
		var anotacoes: Array = _anotacoes(partidas, "estagios", chave)
		var alcance: Dictionary = _alcance(anotacoes, n)
		alcance[String(ObservadorPartida.LIMIAR_PONTOS)] = _quantos(anotacoes, ObservadorPartida.LIMIAR_PONTOS)
		alcance[String(ObservadorPartida.LIMIAR_TEMPO)] = _quantos(anotacoes, ObservadorPartida.LIMIAR_TEMPO)
		estagios[chave] = alcance
	var mecanicas: Dictionary = {}
	for nome in nomes_mecanicas:
		mecanicas[String(nome)] = _alcance(_anotacoes(partidas, "mecanicas", String(nome)), n)
	return {
		"n": n,
		"cortadas": cortadas,
		"pontos": resumo(pontos),
		"duracao_s": resumo(duracoes),
		"estagios": estagios,
		"mecanicas": mecanicas,
	}


## Mediana (N par = media dos dois centrais), melhor e percentis por posto mais proximo. Lista vazia = zeros.
static func resumo(valores: Array) -> Dictionary:
	var ordenados: Array = valores.duplicate()
	ordenados.sort()
	var saida := {"mediana": mediana(ordenados), "melhor": 0.0 if ordenados.is_empty() else float(ordenados[-1])}
	for percentil in PERCENTIS:
		var posto: int = ceili(percentil * ordenados.size() / 100.0)
		saida["p%d" % percentil] = 0.0 if ordenados.is_empty() else float(ordenados[posto - 1])
	return saida


static func mediana(valores: Array) -> float:
	if valores.is_empty():
		return 0.0
	var ordenados: Array = valores.duplicate()
	ordenados.sort()
	var meio: int = ordenados.size() >> 1
	if ordenados.size() % 2 == 1:
		return float(ordenados[meio])
	return (float(ordenados[meio - 1]) + float(ordenados[meio])) / 2.0


# A anotacao de `chave` de cada partida que a tem, com as chaves do dicionario comparadas como texto
static func _anotacoes(partidas: Array, campo: String, chave: String) -> Array:
	var achadas: Array = []
	for partida: Dictionary in partidas:
		var anotadas: Dictionary = partida[campo]
		for existente in anotadas:
			if str(existente) == chave:
				achadas.append(anotadas[existente])
	return achadas


static func _alcance(anotacoes: Array, n: int) -> Dictionary:
	var pontos: Array = []
	var segundos: Array = []
	for anotacao: Dictionary in anotacoes:
		pontos.append(float(anotacao["pontos"]))
		segundos.append(float(anotacao["segundos"]))
	return {
		"taxa": anotacoes.size() / float(n) if n > 0 else 0.0,
		"mediana_pontos": mediana(pontos),
		"mediana_segundos": mediana(segundos),
	}


static func _quantos(anotacoes: Array, limiar: StringName) -> int:
	var quantas := 0
	for anotacao: Dictionary in anotacoes:
		quantas += 1 if StringName(anotacao["limiar"]) == limiar else 0
	return quantas
