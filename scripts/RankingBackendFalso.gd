class_name RankingBackendFalso
extends ChumGamesHttp

## Transporte falso do ranking online (so debug, ligado por `ModoRankingFalso` / `?ranking=falso`): responde na hora, sem
## `HTTPRequest`, sem rede e sem usuario anonimo no servidor. E um duplo do `ChumGamesHttp` do addon (sobrescreve so
## `request`), entao o addon e o `RankingService` rodam de verdade por cima dele. Estado so em memoria (apelido).
## Rotas: `accounts:signUp`, `PUT /v1/me/nickname`, `GET /v1/me`, `DELETE /v1/me`, `GET .../leaderboard`,
## `GET .../leaderboard/me` e `POST .../scores`; o resto responde 404.
## A lista traz o jogador sempre na mesma posicao (`POSICAO_JOGADOR`) e o `/leaderboard/me` devolve esse mesmo rank, entao
## exatamente 1 linha vira a do jogador (estado `foco`). O apelido `APELIDO_RECUSADO` volta como `PROFANE_NICKNAME`.

## f847 T4: contas simuladas. Sem o seam `?conta=` (`aplicar_modo_conta`) o envio de score aceita tudo, como antes. Com ele,
## a sessao inicial nasce no estado pedido (anonima, real, sem apelido, nao verificada) e `POST scores` aplica as regras do
## servidor: `403 ACCOUNT_REQUIRED`, `403 EMAIL_NOT_VERIFIED`, `409 NICKNAME_REQUIRED`. Identity Toolkit (signUp, signInWithPassword,
## signInWithIdp, sendOobCode, lookup, securetoken) e o login por codigo do Google (`login-codes`, `redeem`) respondem em memoria.
## Com o seam, o `PUT nickname` devolve `409 NICKNAME_TAKEN` para um apelido dos outros jogadores da lista.
const UID: String = "uid-falso"
const TOKEN_LEGADO: String = "tk-falso"
const CONTA_EXISTENTE_EMAIL: String = "conta@falso.test"
const CONTA_EXISTENTE_SENHA: String = "senha123"
const CONTA_EXISTENTE_UID: String = "uid-conta-existente"
const EMAIL_REAL: String = "real@falso.test"
const EMAIL_GOOGLE: String = "google@falso.test"
const UID_GOOGLE: String = "uid-google-falso"
const APELIDO_CONTA: String = "Gecko"
const CODIGO_GOOGLE: String = "ABCDEFGHJKMNPQ"
const CODIGO_GOOGLE_EXIBIDO: String = "ABCDEFG-HJKMNPQ"
const SEGREDO_GOOGLE: String = "segredo-falso"
const TOKEN_GOOGLE: String = "google-id-token-falso"
const CONSULTAS_PARA_RESGATE_PADRAO: int = 2
const SENHA_MINIMA: int = 6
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
## Seam `?lista=dinamica` (`aplicar_lista_dinamica`): o falso guarda o maior score aceito por modo e conta (uid) e monta a lista
## e o `/leaderboard/me` a partir dele. `TOPO_DINAMICO` corta a lista (menor que o total possivel: um score baixo do jogador cai
## FORA do topo); `SCORE_INICIAL_DINAMICO` e o score que o servidor ja guarda da conta real com apelido (abaixo de todos os OUTROS).
const TOPO_DINAMICO: int = 5
const SCORE_INICIAL_DINAMICO: int = 4
const MODOS_SCORE_INICIAL: Array[StringName] = [GameModes.ID_CLASSICO, GameModes.ID_PURO, GameModes.ID_TEMPO]

# Apelido aceito (so em memoria); "" = sem apelido.
var apelido: String = ""
var chamadas: Array[Dictionary] = []
# Seam `?conta=`: "" = comportamento de sempre (aceita todo envio); senao um valor de `ModoContaFalso.VALORES`.
var modo_conta: String = ""
# Seam `?lista=dinamica`: false = lista estatica de sempre.
var lista_dinamica: bool = false
# "<modo>|<uid>" -> maior score aceito (so com `lista_dinamica`).
var _scores: Dictionary = {}
# Consultas ao `redeem` do login Google que voltam pendentes antes do resgate.
var consultas_para_resgate: int = CONSULTAS_PARA_RESGATE_PADRAO
var login_cancelado: bool = false
var consultas_resgate: int = 0
# Teste: o `accounts:signInWithIdp` devolve a resposta que o Identity Toolkit deu ao dono (200 com `errorMessage`
# `FEDERATED_USER_ID_ALREADY_LINKED` e sem `idToken`/`localId`/`refreshToken`). Nao e seam de URL (ADR 0023): so propriedade.
var troca_google_sem_sessao: bool = false
var oob_enviados: Array[String] = []

# Sessao simulada ("" = anonima legada, token `tk-falso`; "anonymous", "password", "google.com").
var _provider: String = ""
var _email: String = ""
var _verificado: bool = false
var _uid_sessao: String = UID
var _sessao_inicial_pendente: bool = true
var _contas_criadas: int = 0
# email -> {"senha": String, "uid": String, "verificado": bool}
var _contas: Dictionary = {}


func _init() -> void:
	_contas[CONTA_EXISTENTE_EMAIL] = {"senha": CONTA_EXISTENTE_SENHA, "uid": CONTA_EXISTENTE_UID, "verificado": true}


## Liga o seam `?conta=`: define a sessao inicial e passa a aplicar as regras de conta no `POST scores`. Valor fora da lista = ignorado.
func aplicar_modo_conta(modo: String) -> void:
	if not ModoContaFalso.VALORES.has(modo):
		return
	modo_conta = modo
	_uid_sessao = UID
	if modo == "anonima":
		_provider = "anonymous"
		_email = ""
		_verificado = false
		return
	_provider = "password"
	_email = EMAIL_REAL
	_verificado = modo != "nao-verificada"
	apelido = "" if modo == "sem-apelido" else APELIDO_CONTA


## Liga o seam `?lista=dinamica`. Chamar DEPOIS de `aplicar_modo_conta`: com conta real com apelido o jogador ja comeca com
## `SCORE_INICIAL_DINAMICO` guardado em cada modo (servidor atras do recorde local); sem conta real nao ha score inicial.
func aplicar_lista_dinamica(ligada: bool) -> void:
	lista_dinamica = ligada
	_scores.clear()
	if not ligada or not _conta_real() or apelido.is_empty():
		return
	for modo_id: StringName in MODOS_SCORE_INICIAL:
		_scores[_chave_score(String(modo_id), _uid_sessao)] = SCORE_INICIAL_DINAMICO


## Sessao inicial do seam `?conta=` ja pronta (campos do `signUp`), para o servico adota-la no addon ANTES da 1a tela, sem
## esperar o 1o `accounts:signUp`. So para os estados de conta real: a anonima nasce no `signUp` de sempre. Entrega 1 vez
## ({} depois, ou se o `signUp` ja a consumiu) e marca a sessao inicial como consumida.
func adotar_sessao_inicial() -> Dictionary:
	if not _sessao_inicial_pendente or modo_conta.is_empty() or modo_conta == "anonima":
		return {}
	_sessao_inicial_pendente = false
	var sessao: Dictionary = _corpo_sessao()
	return {
		"uid": _uid_sessao,
		"id_token": String(sessao["idToken"]),
		"refresh_token": String(sessao["refreshToken"]),
		"expires_in": str(sessao["expiresIn"]).to_float(),
	}


## O jogador abriu o link do e-mail: a proxima consulta (`lookup`) e o refresh do token ja o veem verificado.
func marcar_verificado() -> void:
	_verificado = true
	for email: Variant in _contas.keys():
		if (_contas[email] as Dictionary)["uid"] == _uid_sessao:
			(_contas[email] as Dictionary)["verificado"] = true


## O jogo cancelou o login Google: o codigo deixa de valer e o resgate seguinte nunca devolve sessao.
func cancelar_login() -> void:
	login_cancelado = true


func request(method: String, url: String, headers: PackedStringArray, body: String) -> ChumGamesHttpResponse:
	chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
	var verbo := method.to_upper()
	var caminho := url.split("?")[0]
	if url.contains("accounts:signUp"):
		return _sign_up(body)
	if url.contains("accounts:signInWithPassword"):
		return _entrar_com_senha(body)
	if url.contains("accounts:signInWithIdp"):
		return _entrar_com_google(body)
	if url.contains("accounts:sendOobCode"):
		return _enviar_oob(body)
	if url.contains("accounts:lookup"):
		return _sessao_json({"users": [{"localId": _uid_sessao, "email": _email, "emailVerified": _verificado}]})
	if url.contains("securetoken") or caminho.ends_with("/token"):
		return _sessao_json(
			{"id_token": _token(), "refresh_token": "rt-falso", "user_id": _uid_sessao, "expires_in": "3600"}
		)
	if verbo == "POST" and caminho.ends_with("/v1/auth/login-codes/redeem"):
		return _resgatar_login(body)
	if verbo == "POST" and caminho.ends_with("/v1/auth/login-codes"):
		return _criar_login()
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
		return _ok({"items": _itens(url)})
	if verbo == "POST" and caminho.ends_with("/scores"):
		return _receber_score(body)
	return _erro(404, "NOT_FOUND", "rota desconhecida do ranking falso")


# `POST scores`: sem o seam aceita tudo; com ele aplica as regras de conta do servidor.
func _receber_score(body: String) -> ChumGamesHttpResponse:
	if modo_conta.is_empty():
		_guardar_score(body)
		return _ok({})
	if not _conta_real():
		return _erro(403, "ACCOUNT_REQUIRED", "entre ou crie uma conta")
	if not _verificado:
		return _erro(403, "EMAIL_NOT_VERIFIED", "verifique o e-mail")
	if apelido.is_empty():
		return _erro(409, "NICKNAME_REQUIRED", "defina um apelido")
	_guardar_score(body)
	return _ok({})


func _chave_score(modo_id: String, uid: String) -> String:
	return "%s|%s" % [modo_id, uid]


# Lista dinamica: guarda o MAIOR score aceito do modo para o uid da sessao (envio menor depois de um maior nao rebaixa).
func _guardar_score(body: String) -> void:
	if not lista_dinamica:
		return
	var dados: Dictionary = _corpo(body)
	if not (dados.get("score", null) is float or dados.get("score", null) is int):
		return
	var chave: String = _chave_score(str(dados.get("modeId", "")), _uid_sessao)
	_scores[chave] = maxi(int(_scores.get(chave, 0)), int(dados["score"]))


func _conta_real() -> bool:
	return _provider == "password" or _provider == "google.com"


func _sign_up(body: String) -> ChumGamesHttpResponse:
	var dados: Dictionary = _corpo(body)
	var email: String = str(dados.get("email", ""))
	if email.is_empty():
		# Sessao anonima: a 1a do processo nasce no estado do seam; as seguintes (depois de sair) sao anonimas comuns.
		if not _sessao_inicial_pendente:
			_provider = "anonymous" if not modo_conta.is_empty() else ""
			_email = ""
			_verificado = false
			_uid_sessao = UID
		_sessao_inicial_pendente = false
		return _sessao_json(_corpo_sessao())
	_sessao_inicial_pendente = false
	if not email.contains("@"):
		return _erro_identidade("INVALID_EMAIL")
	if _contas.has(email):
		return _erro_identidade("EMAIL_EXISTS")
	var senha: String = str(dados.get("password", ""))
	if senha.length() < SENHA_MINIMA:
		return _erro_identidade("WEAK_PASSWORD")
	# Com o `idToken` da sessao anonima a conta e convertida e o `uid` se mantem; sem ele nasce uma conta nova.
	if not dados.has("idToken"):
		_contas_criadas += 1
		_uid_sessao = "uid-conta-%d" % _contas_criadas
		apelido = ""
	_contas[email] = {"senha": senha, "uid": _uid_sessao, "verificado": false}
	_provider = "password"
	_email = email
	_verificado = false
	return _sessao_json(_corpo_sessao())


func _entrar_com_senha(body: String) -> ChumGamesHttpResponse:
	var dados: Dictionary = _corpo(body)
	var email: String = str(dados.get("email", ""))
	if not _contas.has(email) or (_contas[email] as Dictionary)["senha"] != str(dados.get("password", "")):
		return _erro_identidade("INVALID_LOGIN_CREDENTIALS")
	var conta: Dictionary = _contas[email]
	_sessao_inicial_pendente = false
	_provider = "password"
	_email = email
	_verificado = bool(conta["verificado"])
	_uid_sessao = str(conta["uid"])
	return _sessao_json(_corpo_sessao())


func _entrar_com_google(body: String) -> ChumGamesHttpResponse:
	var dados: Dictionary = _corpo(body)
	_sessao_inicial_pendente = false
	if troca_google_sem_sessao:
		return _sessao_json(
			{
				"kind": "identitytoolkit#VerifyAssertionResponse",
				"errorMessage": "FEDERATED_USER_ID_ALREADY_LINKED",
				"federatedId": "https://accounts.google.com/uid-google-falso",
				"providerId": "google.com",
				"oauthIdToken": TOKEN_GOOGLE,
			}
		)
	if not dados.has("idToken"):
		_uid_sessao = UID_GOOGLE
	_provider = "google.com"
	_email = EMAIL_GOOGLE
	_verificado = true
	return _sessao_json(_corpo_sessao())


func _enviar_oob(body: String) -> ChumGamesHttpResponse:
	oob_enviados.append(str(_corpo(body).get("requestType", "")))
	return _sessao_json({"email": _email})


func _criar_login() -> ChumGamesHttpResponse:
	login_cancelado = false
	consultas_resgate = 0
	var expira: String = Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + 300)
	return _sessao_json({"code": CODIGO_GOOGLE, "secret": SEGREDO_GOOGLE, "expiresAt": expira + "Z"})


func _resgatar_login(body: String) -> ChumGamesHttpResponse:
	var dados: Dictionary = _corpo(body)
	if str(dados.get("code", "")) != CODIGO_GOOGLE or str(dados.get("secret", "")) != SEGREDO_GOOGLE:
		return _erro(404, "LOGIN_CODE_INVALID", "codigo desconhecido")
	if login_cancelado:
		return _erro(410, "LOGIN_CODE_EXPIRED", "codigo cancelado")
	consultas_resgate += 1
	if consultas_resgate < consultas_para_resgate:
		return _sessao_json({"status": "pending"})
	return _sessao_json({"status": "ready", "idToken": TOKEN_GOOGLE})


func _corpo(body: String) -> Dictionary:
	if body.strip_edges().is_empty():
		return {}
	var dados: Variant = JSON.parse_string(body)
	return dados if dados is Dictionary else {}


func _corpo_sessao() -> Dictionary:
	return {"idToken": _token(), "refreshToken": "rt-falso", "localId": _uid_sessao, "expiresIn": "3600"}


# Token da sessao: o legado (`tk-falso`) sem seam/conta; senao um JWT sem assinatura com os claims que o addon le.
func _token() -> String:
	if _provider.is_empty():
		return TOKEN_LEGADO
	var claims := {
		"user_id": _uid_sessao,
		"email": _email,
		"email_verified": _verificado,
		"firebase": {"sign_in_provider": _provider},
	}
	return "%s.%s.assinatura" % [_base64url('{"alg":"none"}'), _base64url(JSON.stringify(claims))]


func _base64url(texto: String) -> String:
	return Marshalls.raw_to_base64(texto.to_utf8_buffer()).replace("+", "-").replace("/", "_").replace("=", "")


# Resposta crua (sem o envelope `data`) do Identity Toolkit e do login por codigo.
func _sessao_json(dados: Dictionary) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_status(200, JSON.stringify(dados))


# Erro do Identity Toolkit: `{"error": {"code": 400, "message": <mensagem>}}`.
func _erro_identidade(mensagem: String) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_status(400, JSON.stringify({"error": {"code": 400, "message": mensagem}}))


func _definir_apelido(body: String) -> ChumGamesHttpResponse:
	var dados: Variant = JSON.parse_string(body)
	var nome: String = ""
	if dados is Dictionary and (dados as Dictionary).get("nickname", null) is String:
		nome = (dados as Dictionary)["nickname"]
	if nome.strip_edges().is_empty():
		return _erro(422, "INVALID_NICKNAME", "apelido invalido")
	if nome.to_lower() == APELIDO_RECUSADO:
		return _erro(422, CODIGO_RECUSADO, "apelido nao permitido")
	if _apelido_em_uso(nome):
		return _erro(409, "NICKNAME_TAKEN", "apelido ja em uso")
	apelido = nome
	return _ok({"nickname": apelido})


# Apelido ja usado por outro jogador do estado simulado (os da lista); o proprio apelido do jogador nao conta. So com o
# seam `?conta=`: o falso puro aceita qualquer apelido valido, como antes.
func _apelido_em_uso(nome: String) -> bool:
	if modo_conta.is_empty():
		return false
	if nome.to_lower() == apelido.to_lower():
		return false
	for outro: Dictionary in OUTROS:
		if String(outro["nickname"]).to_lower() == nome.to_lower():
			return true
	return false


# Lista do ranking: os outros jogadores em volta e o jogador em `POSICAO_JOGADOR` (rank 1..6, sem repeticao).
func _itens(url: String = "") -> Array:
	if lista_dinamica:
		return _itens_dinamicos(url)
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


# Lista dinamica: os OUTROS + o jogador (so com score guardado no modo pedido) ordenados por score (empate: os outros antes),
# rank recalculado e corte em `mini(limit do cliente, TOPO_DINAMICO)`.
func _itens_dinamicos(url: String) -> Array:
	var linhas: Array[Dictionary] = []
	for outro: Dictionary in OUTROS:
		linhas.append({"nickname": outro["nickname"], "score": int(outro["score"]), "jogador": false})
	var meu: Variant = _score_do_jogador(_parametro(url, "modeId", "classico"))
	if meu != null:
		linhas.append({"nickname": _nome_do_jogador(), "score": int(meu), "jogador": true})
	linhas.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			if a["score"] != b["score"]:
				return a["score"] > b["score"]
			return not a["jogador"] and b["jogador"]
	)
	var limite: int = mini(int(_parametro(url, "limit", str(TOPO_DINAMICO))), TOPO_DINAMICO)
	var itens: Array = []
	for i in mini(linhas.size(), maxi(limite, 0)):
		var linha: Dictionary = linhas[i]
		itens.append({"rank": i + 1, "nickname": linha["nickname"], "score": linha["score"], "updatedAt": "2026-12-07T12:00:00Z"})
	return itens


# Score guardado do jogador (uid da sessao) no modo; null = nunca enviou.
func _score_do_jogador(modo_id: String) -> Variant:
	return _scores.get(_chave_score(modo_id, _uid_sessao), null)


func _nome_do_jogador() -> String:
	return apelido if not apelido.is_empty() else APELIDO_SEM_NOME


func _parametro(url: String, nome: String, padrao: String) -> String:
	var partes := url.split("?")
	if partes.size() < 2:
		return padrao
	for parte in partes[-1].split("&"):
		if parte.begins_with(nome + "="):
			return parte.substr(nome.length() + 1).uri_decode()
	return padrao


# `data` null = ainda sem ranking (o addon devolve `ok` com `data` null; `RankingTelaDados.rank_do_jogador` le 0).
func _meu_rank(url: String) -> Variant:
	var escopo := "all"
	for parte in url.split("?")[-1].split("&"):
		if parte.begins_with("scope="):
			escopo = parte.substr("scope=".length())
	if lista_dinamica:
		var meu: Variant = _score_do_jogador(_parametro(url, "modeId", "classico"))
		if meu == null:
			return null
		var acima: int = 0
		for outro: Dictionary in OUTROS:
			if int(outro["score"]) >= int(meu):
				acima += 1
		return {
			"rank": acima + 1,
			"score": int(meu),
			"nickname": _nome_do_jogador(),
			"scope": escopo,
			"periodKey": "falso",
		}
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
