class_name ChumGamesGoogleLogin
extends RefCounted
## Login Google por codigo (ver `architecture/login-por-codigo.md`).
##
## `start()` pede um codigo (`POST /v1/auth/login-codes`, sem `Authorization`, corpo
## direto sem envelope), expoe `display_code` (`ABCDEFG-HJKMNPQ`) em `code_ready`,
## abre `<web_base_url>/entrar?c=<code>` e consulta `.../redeem` a cada 3 s ate `ready`.
## Entao troca o ID token do Google por uma sessao (`accounts:signInWithIdp`) sobre a
## sessao atual (a anonima vira Google com o mesmo `uid`).
##
## O `secret` vive so em memoria (nunca em URL, log, sinal ou arquivo). Nunca lanca:
## `start()` devolve um `AccountResult`; a sessao anterior so troca no sucesso.
## Um unico login por instancia: `start()` com um em andamento devolve
## `LOGIN_IN_PROGRESS` (nao cria segundo codigo nem segundo polling).
##
## Codigos de erro: `NOT_CONFIGURED`, `NO_SESSION`, `RATE_LIMITED`, `OFFLINE`, `TIMEOUT`,
## `INVALID_RESPONSE`, `LOGIN_CODE_INVALID`, `LOGIN_CODE_EXPIRED`, `VALIDATION_ERROR`,
## `ACCOUNT_EXISTS`, `GOOGLE_ALREADY_LINKED`, `GOOGLE_EXCHANGE_FAILED`, `CANCELLED`,
## `LOGIN_IN_PROGRESS`, `HTTP_<n>`.

## O codigo ja pode ser mostrado ao jogador (`display_code` no formato do contrato).
signal code_ready(display_code: String, url: String)
## Fim do login (sucesso, erro ou `cancel()`).
signal finished(result: ChumGamesAuth.AccountResult)

## Texto de instrucao que o jogo deve mostrar junto do codigo (contra o link forcado).
const INSTRUCTION_TEXT: String = (
	"Confira se o codigo na pagina e igual a este. So continue se voce abriu a pagina pelo jogo agora."
)
const POLL_INTERVAL_SECONDS: float = 3.0
## Janela extra, depois de `expiresAt`, para o resgate (o `complete` reabre 2 min).
const REDEEM_GRACE_SECONDS: float = 120.0
## Prazo usado se `expiresAt` nao puder ser lido (5 min do codigo + a janela de resgate).
const FALLBACK_LIFETIME_SECONDS: float = 420.0
## Teto de consultas ao `redeem` (~7,5 min a 3 s): protege do relogio local atrasado, que
## estenderia o prazo por `expiresAt` indefinidamente.
const MAX_REDEEM_ATTEMPTS: int = 150
const CODE_LENGTH: int = 14
const CODE_CHARSET: String = "23456789ABCDEFGHJKMNPQRSTVWXYZ"
const JSON_HEADER: String = "Content-Type: application/json"
const REQUEST_URI: String = "http://localhost"

var auth: ChumGamesAuth = null
## Segundos entre consultas ao `redeem`.
var poll_interval: float = POLL_INTERVAL_SECONDS
## Relogio em segundos Unix (injetavel nos testes).
var clock: Callable = Callable()
## `func(seconds: float)`, pode ser corrotina; padrao = timer da arvore (sem `Thread`).
var waiter: Callable = Callable()
## `func(url: String)`; padrao = `OS.shell_open`.
var url_opener: Callable = Callable()
var is_active: bool:
	get:
		return _active

var _http: ChumGamesHttp = null
var _active: bool = false
var _run_id: int = 0
var _secret: String = ""


func _init(p_auth: ChumGamesAuth, p_http: ChumGamesHttp) -> void:
	auth = p_auth
	_http = p_http
	clock = Callable(Time, "get_unix_time_from_system")
	waiter = Callable(self, "_default_wait")
	url_opener = Callable(OS, "shell_open")


## Executa o login inteiro e devolve o resultado final. O jogo escuta `code_ready` para
## mostrar o codigo enquanto isto espera (chamar sem `await` tambem funciona).
func start() -> ChumGamesAuth.AccountResult:
	if _active:
		return ChumGamesAuth.AccountResult.failure("LOGIN_IN_PROGRESS")
	var problem: String = _config_problem()
	if not problem.is_empty():
		var unconfigured: ChumGamesAuth.AccountResult = ChumGamesAuth.AccountResult.failure(
			"NOT_CONFIGURED"
		)
		unconfigured.message = problem
		return unconfigured
	_run_id += 1
	var run_id: int = _run_id
	_active = true
	var result: ChumGamesAuth.AccountResult = await _run(run_id)
	if run_id != _run_id:
		return result
	_active = false
	_secret = ""
	_report(result)
	return result


## Interrompe o login em andamento: nenhuma requisicao depois, sem `signed_in`.
func cancel() -> void:
	if not _active:
		return
	_run_id += 1
	_active = false
	_secret = ""
	finished.emit(ChumGamesAuth.AccountResult.failure("CANCELLED"))


func _run(run_id: int) -> ChumGamesAuth.AccountResult:
	var token: String = await auth.ensure_session()
	if run_id != _run_id:
		return _failure("CANCELLED")
	if token.is_empty():
		return _failure("NO_SESSION")
	var api: String = auth.config.api_base_url.strip_edges().trim_suffix("/")
	var created: ChumGamesHttpResponse = await _http.request(
		"POST", api + "/v1/auth/login-codes", PackedStringArray([JSON_HEADER]), "{}"
	)
	if run_id != _run_id:
		return _failure("CANCELLED")
	if not created.ok:
		return _failure(_error_code_of(created, {429: "RATE_LIMITED"}))
	var code: String = _read_created(created.json)
	if code.is_empty():
		return _failure("INVALID_RESPONSE")
	var deadline: float = _deadline_of((created.json as Dictionary).get("expiresAt", ""))
	var url: String = auth.config.web_base_url.strip_edges().trim_suffix("/") + "/entrar?c=" + code
	var display_code: String = code.substr(0, 7) + "-" + code.substr(7, 7)
	var opened: Variant = url_opener.call(url)
	if opened is int and opened != OK:
		push_warning("ChumGamesGoogleLogin: nao foi possivel abrir o navegador")
	code_ready.emit(display_code, url)
	return await _poll(run_id, api, code, deadline)


func _poll(run_id: int, api: String, code: String, deadline: float) -> ChumGamesAuth.AccountResult:
	var attempts: int = 0
	while true:
		await waiter.call(poll_interval)
		if run_id != _run_id:
			return _failure("CANCELLED")
		if _now() > deadline:
			return _failure("LOGIN_CODE_EXPIRED")
		if attempts >= MAX_REDEEM_ATTEMPTS:
			return _failure("LOGIN_CODE_EXPIRED")
		attempts += 1
		var resp: ChumGamesHttpResponse = await _http.request(
			"POST",
			api + "/v1/auth/login-codes/redeem",
			PackedStringArray([JSON_HEADER]),
			JSON.stringify({"code": code, "secret": _secret})
		)
		if run_id != _run_id:
			return _failure("CANCELLED")
		if not resp.ok:
			var verdict: String = _redeem_failure(resp)
			if not verdict.is_empty():
				return _failure(verdict)
			continue
		if not (resp.json is Dictionary):
			return _failure("INVALID_RESPONSE")
		var data: Dictionary = resp.json
		var status: String = str(data.get("status", ""))
		if status == "pending":
			continue
		var google_token: String = str(data.get("idToken", ""))
		if status != "ready" or google_token.is_empty():
			return _failure("INVALID_RESPONSE")
		_secret = ""
		return await _exchange(run_id, code, google_token)
	return _failure("INVALID_RESPONSE")


## Falha do `redeem`: `""` = transitoria (rede, 429, 5xx), segue ate o prazo.
func _redeem_failure(resp: ChumGamesHttpResponse) -> String:
	match resp.error:
		ChumGamesHttpResponse.ErrorKind.OFFLINE, ChumGamesHttpResponse.ErrorKind.TIMEOUT:
			return ""
		ChumGamesHttpResponse.ErrorKind.CANCELLED:
			return "CANCELLED"
	if resp.status == 429 or resp.status >= 500:
		return ""
	return _error_code_of(
		resp, {404: "LOGIN_CODE_INVALID", 410: "LOGIN_CODE_EXPIRED", 400: "VALIDATION_ERROR"}
	)


## `idToken` do Google (uso unico) -> sessao. Falha transitoria nao reaproveita o codigo.
func _exchange(run_id: int, code: String, google_token: String) -> ChumGamesAuth.AccountResult:
	var session_token: String = await auth.ensure_session()
	if run_id != _run_id:
		return _failure("CANCELLED")
	if session_token.is_empty():
		return _failure("GOOGLE_EXCHANGE_FAILED")
	var first: ChumGamesHttpResponse = await _sign_in_idp(google_token, code, session_token)
	if run_id != _run_id:
		return _failure("CANCELLED")
	if first.ok:
		if _needs_confirmation(first.json):
			return _failure("ACCOUNT_EXISTS")
		# 200 sem `errorMessage` e o sucesso comum; com ele, o servidor recusou (ver abaixo).
		if _server_message_of(first).is_empty():
			return _adopt(first.json, "GOOGLE_EXCHANGE_FAILED")
	match _server_message_of(first):
		"EMAIL_EXISTS":
			return _failure("ACCOUNT_EXISTS")
		"FEDERATED_USER_ID_ALREADY_LINKED":
			# Google ja vinculado a outra conta: entra nela (sem `idToken`), o uid muda.
			var second: ChumGamesHttpResponse = await _sign_in_idp(google_token, code, "")
			if run_id != _run_id:
				return _failure("CANCELLED")
			if second.ok and _server_message_of(second).is_empty() and not _needs_confirmation(second.json):
				return _adopt(second.json, "GOOGLE_ALREADY_LINKED")
			return _failure("GOOGLE_ALREADY_LINKED")
	return _failure("GOOGLE_EXCHANGE_FAILED")


func _sign_in_idp(
	google_token: String, code: String, session_token: String
) -> ChumGamesHttpResponse:
	var post_body: String = "id_token=%s&providerId=google.com&nonce=%s" % [google_token.uri_encode(), code]
	var payload: Dictionary = {
		"requestUri": REQUEST_URI,
		"postBody": post_body,
		"returnSecureToken": true,
		"returnIdpCredential": true,
	}
	if not session_token.is_empty():
		payload["idToken"] = session_token
	var url: String = (
		"%s/accounts:signInWithIdp?key=%s"
		% [auth.config.identity_toolkit_url.strip_edges(), auth.config.firebase_api_key.uri_encode()]
	)
	return await _http.request("POST", url, PackedStringArray([JSON_HEADER]), JSON.stringify(payload))


## Grava a sessao devolvida (so no sucesso); `fallback_code` se faltar campo ou a gravacao falhar.
func _adopt(data: Variant, fallback_code: String) -> ChumGamesAuth.AccountResult:
	if not (data is Dictionary):
		return _failure(fallback_code)
	var fields: Dictionary = data
	var new_token: String = str(fields.get("idToken", ""))
	var new_refresh: String = str(fields.get("refreshToken", ""))
	var new_uid: String = str(fields.get("localId", ""))
	if new_token.is_empty() or new_refresh.is_empty() or new_uid.is_empty():
		return _failure(fallback_code)
	var expires_at: float = _now() + str(fields.get("expiresIn", "")).to_float()
	if not auth.store_session(new_uid, new_token, new_refresh, expires_at):
		return _failure(fallback_code)
	return ChumGamesAuth.AccountResult.success()


func _needs_confirmation(data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get("needConfirmation", false) == true


## Sucesso: avisa o jogo (`signed_in`, `account_changed`). Falha: so o codigo vai a log/sinal.
func _report(result: ChumGamesAuth.AccountResult) -> void:
	if result.ok:
		auth.signed_in.emit(auth.uid)
		auth.account_changed.emit()
	elif result.error_code != "CANCELLED":
		push_warning("ChumGamesGoogleLogin: login falhou (%s)" % result.error_code)
		# `NO_SESSION` ja foi avisado pelo Auth (`ensure_session`).
		if result.error_code != "NO_SESSION":
			auth.auth_failed.emit(result.error_code)
	finished.emit(result)


func _failure(code: String) -> ChumGamesAuth.AccountResult:
	return ChumGamesAuth.AccountResult.failure(code)


## `code` valido da resposta do create (e guarda o `secret`); `""` se a resposta nao serve.
func _read_created(data: Variant) -> String:
	if not (data is Dictionary):
		return ""
	var fields: Dictionary = data
	var code: String = str(fields.get("code", ""))
	var secret: String = str(fields.get("secret", ""))
	if code.length() != CODE_LENGTH or secret.is_empty():
		return ""
	for i: int in range(code.length()):
		if not CODE_CHARSET.contains(code[i]):
			return ""
	_secret = secret
	return code


## Fim do prazo de resgate: `expiresAt` (UTC) + 2 min; sem data legivel, prazo padrao.
func _deadline_of(expires_at: Variant) -> float:
	var text: String = str(expires_at).strip_edges()
	if text.length() >= 19:
		var unix: int = Time.get_unix_time_from_datetime_string(text.substr(0, 19))
		if unix > 0:
			return float(unix) + REDEEM_GRACE_SECONDS
	return _now() + FALLBACK_LIFETIME_SECONDS


## Codigo estavel de uma resposta que falhou: rede, `error.code` do envelope ou `by_status`.
func _error_code_of(resp: ChumGamesHttpResponse, by_status: Dictionary) -> String:
	match resp.error:
		ChumGamesHttpResponse.ErrorKind.OFFLINE:
			return "OFFLINE"
		ChumGamesHttpResponse.ErrorKind.TIMEOUT:
			return "TIMEOUT"
		ChumGamesHttpResponse.ErrorKind.CANCELLED:
			return "CANCELLED"
	if by_status.has(resp.status):
		return str(by_status[resp.status])
	if resp.json is Dictionary:
		var envelope: Variant = (resp.json as Dictionary).get("error", null)
		if envelope is Dictionary:
			var code: String = str((envelope as Dictionary).get("code", ""))
			if not code.is_empty():
				return code
	return "HTTP_%d" % resp.status


## Codigo do Identity Toolkit: `error.message` (erro) ou `errorMessage` do topo (200 com recusa),
## sem o sufixo ` : detalhe`; `""` se nao ha.
func _server_message_of(resp: ChumGamesHttpResponse) -> String:
	if not (resp.json is Dictionary):
		return ""
	var body: Dictionary = resp.json
	var err: Variant = body.get("error", {})
	if err is Dictionary:
		var message: String = _clean_message((err as Dictionary).get("message", ""))
		if not message.is_empty():
			return message
	return _clean_message(body.get("errorMessage", ""))


func _clean_message(raw: Variant) -> String:
	return str(raw).split(" : ")[0].strip_edges()


func _config_problem() -> String:
	if auth == null or auth.config == null:
		return "config ausente"
	if auth.config.web_base_url.strip_edges().is_empty():
		return "ChumGamesConfig: web_base_url ausente (necessaria para o login Google)"
	if not auth.config.is_valid():
		return auth.config.validate()
	return ""


func _now() -> float:
	return float(clock.call())


func _default_wait(seconds: float) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null:
		await tree.create_timer(seconds).timeout
