class_name RankingBackendFalso
extends ChumGamesHttp

## Transporte falso do ranking online (so debug, ligado por `ModoRankingFalso` / `?ranking=falso`): responde na hora, sem
## `HTTPRequest`, sem rede e sem usuario anonimo no servidor. E um duplo do `ChumGamesHttp` do addon (sobrescreve so
## `request`), entao o addon e o `RankingService` rodam de verdade por cima dele. Estado so em memoria (apelido).
## Rotas: `accounts:signUp`, `PUT /v1/me/nickname`, `GET /v1/me`, `DELETE /v1/me`, `GET .../leaderboard`,
## `GET .../leaderboard/me` e `POST .../scores`; o resto responde 404.
## A lista traz o jogador sempre na mesma posicao (`POSICAO_JOGADOR`) e o `/leaderboard/me` devolve esse mesmo rank, entao
## exatamente 1 linha vira a do jogador (estado `foco`). O apelido `APELIDO_RECUSADO` volta como `PROFANE_NICKNAME`.

const UID: String = "uid-falso"
const POSICAO_JOGADOR: int = 3
const PONTOS_JOGADOR: int = 1240
const APELIDO_SEM_NOME: String = "Jogador"
const APELIDO_RECUSADO: String = "proibido"
const CODIGO_RECUSADO: String = "PROFANE_NICKNAME"
const OUTROS: Array[Dictionary] = [
	{"nickname": "Pixel", "score": 2100},
	{"nickname": "Lagarto", "score": 1800},
	{"nickname": "Nuvem", "score": 980},
	{"nickname": "Folha", "score": 700},
	{"nickname": "Brisa", "score": 410},
]

# Apelido aceito (so em memoria); "" = sem apelido.
var apelido: String = ""
var chamadas: Array[Dictionary] = []


func request(method: String, url: String, headers: PackedStringArray, body: String) -> ChumGamesHttpResponse:
	chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
	var verbo := method.to_upper()
	var caminho := url.split("?")[0]
	if url.contains("accounts:signUp"):
		var sessao := {"idToken": "tk-falso", "refreshToken": "rt-falso", "localId": UID, "expiresIn": "3600"}
		return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
	if verbo == "PUT" and caminho.ends_with("/v1/me/nickname"):
		return _definir_apelido(body)
	if verbo == "GET" and caminho.ends_with("/v1/me"):
		return _ok({"nickname": apelido if not apelido.is_empty() else null})
	if verbo == "DELETE" and caminho.ends_with("/v1/me"):
		apelido = ""
		return _ok({"deleted": true})
	if verbo == "GET" and caminho.ends_with("/leaderboard/me"):
		return _ok(_meu_rank(url))
	if verbo == "GET" and caminho.ends_with("/leaderboard"):
		return _ok({"items": _itens()})
	if verbo == "POST" and caminho.ends_with("/scores"):
		return _ok({})
	return _erro(404, "NOT_FOUND", "rota desconhecida do ranking falso")


func _definir_apelido(body: String) -> ChumGamesHttpResponse:
	var dados: Variant = JSON.parse_string(body)
	var nome: String = ""
	if dados is Dictionary and (dados as Dictionary).get("nickname", null) is String:
		nome = (dados as Dictionary)["nickname"]
	if nome.strip_edges().is_empty():
		return _erro(422, "INVALID_NICKNAME", "apelido invalido")
	if nome.to_lower() == APELIDO_RECUSADO:
		return _erro(422, CODIGO_RECUSADO, "apelido nao permitido")
	apelido = nome
	return _ok({"nickname": apelido})


# Lista do ranking: os outros jogadores em volta e o jogador em `POSICAO_JOGADOR` (rank 1..6, sem repeticao).
func _itens() -> Array:
	var itens: Array = []
	var proximo := 0
	for rank in range(1, OUTROS.size() + 2):
		if rank == POSICAO_JOGADOR:
			var nome := apelido if not apelido.is_empty() else APELIDO_SEM_NOME
			itens.append({"rank": rank, "nickname": nome, "score": PONTOS_JOGADOR, "updatedAt": "2026-12-07T12:00:00Z"})
			continue
		var outro: Dictionary = OUTROS[proximo]
		proximo += 1
		itens.append({"rank": rank, "nickname": outro["nickname"], "score": outro["score"], "updatedAt": "2026-12-07T12:00:00Z"})
	return itens


func _meu_rank(url: String) -> Dictionary:
	var escopo := "all"
	for parte in url.split("?")[-1].split("&"):
		if parte.begins_with("scope="):
			escopo = parte.substr("scope=".length())
	return {
		"rank": POSICAO_JOGADOR,
		"score": PONTOS_JOGADOR,
		"nickname": apelido if not apelido.is_empty() else APELIDO_SEM_NOME,
		"scope": escopo,
		"periodKey": "falso",
	}


func _ok(dados: Variant) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": dados}))


func _erro(status: int, codigo: String, mensagem: String) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_status(status, JSON.stringify({"error": {"code": codigo, "message": mensagem}}))
