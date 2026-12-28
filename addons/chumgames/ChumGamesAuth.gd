class_name ChumGamesAuth
extends RefCounted
## Sessao anonima do Firebase Auth (Identity Toolkit + securetoken), com
## persistencia atomica em `user://`. Todas as URLs vem do `ChumGamesConfig`.
##
## Nunca lanca nem bloqueia alem do timeout do transporte: falha offline/timeout
## devolve `""`, emite `auth_failed(reason)` e usa `push_warning` (nunca
## `push_error`). A sessao persistida so e trocada quando uma nova e gravada.

signal signed_in(uid: String)
signal auth_failed(reason: String)
## Emitido quando o estado da conta muda (entrar, criar, sair, e-mail verificado).
signal account_changed
## Interno: resultado da operacao de sessao em voo, para as chamadas que esperam; `was_discarded`
## avisa que a resposta chegou depois de uma troca de conta.
signal _op_finished(result: String, was_discarded: bool)

## `STALE`: houve troca de conta durante a requisicao; a resposta e descartada.
enum RefreshOutcome { OK, REJECTED, UNAVAILABLE, STALE }


## Resultado das operacoes de conta por e-mail. Nunca carrega e-mail nem senha:
## `message` e sempre um texto generico derivado do `error_code`.
class AccountResult:
	extends RefCounted
	var ok: bool = false
	## Codigo estavel (`EMAIL_EXISTS`, `INVALID_LOGIN_CREDENTIALS`, `WEAK_PASSWORD`,
	## `INVALID_EMAIL`, `TOO_MANY_ATTEMPTS`, `USER_DISABLED`, `OFFLINE`, `TIMEOUT`,
	## `SESSION_EXPIRED`, `SESSION_NOT_SAVED`, `SESSION_CHANGED`, `NO_SESSION`, `NOT_CONFIGURED`,
	## `INVALID_RESPONSE`, `UNKNOWN`); vazio em sucesso.
	var error_code: String = ""
	var message: String = ""

	static func success() -> AccountResult:
		var result: AccountResult = AccountResult.new()
		result.ok = true
		return result

	static func failure(p_code: String) -> AccountResult:
		var result: AccountResult = AccountResult.new()
		result.error_code = p_code
		result.message = "Operacao de conta falhou: %s" % p_code
		return result


const DEFAULT_SESSION_PATH: String = "user://chumgames_auth.cfg"
const DEFAULT_REFRESH_MARGIN_SECONDS: float = 60.0
const JSON_HEADER: String = "Content-Type: application/json"
const FORM_HEADER: String = "Content-Type: application/x-www-form-urlencoded"

## Config com as URLs e a chave de API; trocar por `for_emulator()` basta para o emulador.
var config: ChumGamesConfig = null
## Janela antes do vencimento em que `ensure_session` ja renova o token.
var refresh_margin_seconds: float = DEFAULT_REFRESH_MARGIN_SECONDS
## Motivo da ultima falha (vazio depois de um sucesso).
var last_error: String = ""
## Codigo estavel da ultima falha de sessao (`OFFLINE`, `TIMEOUT`, `UNKNOWN`...); so vale logo
## depois de `ensure_session()` devolver `""`.
var last_code: String:
	get:
		return _last_code

var uid: String:
	get:
		return _uid
## Contador de trocas de conta: avanca em login/cadastro gravado (mesmo com o `uid` igual), em
## `clear_session` e quando uma conta real vira anonima; renovar o token nao avanca.
var account_epoch: int:
	get:
		return _account_epoch
var id_token: String:
	get:
		return _id_token
var expires_at: float:
	get:
		return _expires_at
var is_authenticated: bool:
	get:
		return not _id_token.is_empty()
## Provedor do login (`password`, `google.com`, `anonymous`), lido dos claims do
## `id_token` (`firebase.sign_in_provider`); `""` sem sessao.
var provider: String:
	get:
		var firebase: Variant = ChumGamesSessionStore.claims_of(_id_token).get("firebase", {})
		if firebase is Dictionary:
			return str((firebase as Dictionary).get("sign_in_provider", ""))
		return ""
## Claim `email_verified` do `id_token`; so vira `true` depois de um refresh do
## token posterior a verificacao do e-mail.
var email_verified: bool:
	get:
		return ChumGamesSessionStore.claims_of(_id_token).get("email_verified", false) == true
## `true` com sessao de conta real (provedor diferente de `anonymous`).
var is_real_account: bool:
	get:
		var current: String = provider
		return not current.is_empty() and current != "anonymous"
## Claim `email` do `id_token`; `""` sem sessao ou em sessao anonima.
var email: String:
	get:
		return str(ChumGamesSessionStore.claims_of(_id_token).get("email", ""))

var _http: ChumGamesHttp = null
var _store: ChumGamesSessionStore = null
var _clock: Callable = Callable()
var _uid: String = ""
var _id_token: String = ""
var _refresh_token: String = ""
var _expires_at: float = 0.0
var _op_in_flight: bool = false
## A operacao em voo terminou descartada (zerado a cada operacao).
var _op_discarded: bool = false
var _account_epoch: int = 0
## Codigo estavel da ultima falha de sessao (para as operacoes de conta).
var _last_code: String = ""
var _refresh_code: String = "UNKNOWN"


func _init(
	p_config: ChumGamesConfig,
	p_http: ChumGamesHttp,
	p_session_path: String = DEFAULT_SESSION_PATH,
	p_clock: Callable = Callable()
) -> void:
	config = p_config
	_http = p_http
	_store = ChumGamesSessionStore.new(p_session_path)
	_clock = p_clock
	if not _clock.is_valid():
		_clock = Callable(Time, "get_unix_time_from_system")


## Devolve um `idToken` valido ou `""` em falha. Carrega a sessao de `user://`,
## faz signUp se nao ha sessao e renova quando falta menos que a margem.
func ensure_session() -> String:
	return await _guarded(_do_ensure_session)


## Chamar apos um `401` do consumidor: forca exatamente 1 refresh (sem laco).
func handle_unauthorized() -> String:
	return await _guarded(_do_handle_unauthorized)


## Carrega a sessao de `user://` se ainda nao foi carregada. So le o disco (sem rede) e e
## idempotente: chamar de novo sem sessao no disco nao muda nada.
func restore_session() -> void:
	_load_if_needed()


## Agora em segundos Unix UTC, pelo relogio injetado (a fila usa para a validade dos itens).
func now_unix() -> float:
	return _now()


## Renova o token com o `refresh_token` atual (1 tentativa).
func refresh() -> String:
	return await _guarded(_do_refresh)


## Uma unica operacao de sessao em voo por vez: chamadas concorrentes aguardam o
## resultado da primeira (sem 2o signUp/refresh). A guarda e liberada em sucesso
## e em falha, antes de acordar quem esperava.
##
## Operacao descartada nao serve a quem esperava: se a conta trocou desde a chamada dele, recebe o
## token atual (`""` se nao ha) sem rede; se chamou depois da troca, roda a propria.
func _guarded(operation: Callable) -> String:
	var epoch: int = _account_epoch
	while _op_in_flight:
		var finished: Array = await _op_finished
		var shared: String = finished[0]
		var was_discarded: bool = finished[1]
		if not was_discarded:
			return shared
		if epoch != _account_epoch:
			return _discarded()
	_op_in_flight = true
	_op_discarded = false
	var result: String = await operation.call()
	_op_in_flight = false
	# copia local: um membro vai no sinal por referencia, e a operacao que um ouvinte inicia o zera
	# antes de os ouvintes seguintes o lerem.
	var discard_mark: bool = _op_discarded
	_op_finished.emit(result, discard_mark)
	return result


func _do_ensure_session() -> String:
	_load_if_needed()
	if _refresh_token.is_empty():
		return await sign_in_anonymously()
	if not _id_token.is_empty() and _now() < _expires_at - refresh_margin_seconds:
		return _id_token
	var fresh: String = await _renew()
	# refresh antecipado (margem) que nao gravou: o token atual ainda vale, entao e devolvido; o aviso segue.
	if fresh.is_empty() and _refresh_code == "SESSION_NOT_SAVED" and not _id_token.is_empty() and _now() < _expires_at:
		return _id_token
	return fresh


func _do_handle_unauthorized() -> String:
	_load_if_needed()
	if _refresh_token.is_empty():
		return await sign_in_anonymously()
	return await _renew()


func _do_refresh() -> String:
	_load_if_needed()
	if _refresh_token.is_empty():
		return _fail("sem refresh_token para renovar")
	return await _renew()


## Cria uma conta anonima; emite `signed_in(uid)` no sucesso. Se houver troca de conta durante a
## requisicao, a resposta e descartada e volta o token atual (`""` se nao ha sessao).
func sign_in_anonymously() -> String:
	if config == null or config.identity_toolkit_url.is_empty():
		return _fail("config sem identity_toolkit_url")
	if not config.is_valid():
		return _fail(config.validate())
	var url: String = (
		"%s/accounts:signUp?key=%s"
		% [config.identity_toolkit_url.strip_edges(), config.firebase_api_key.uri_encode()]
	)
	var body: String = JSON.stringify({"returnSecureToken": true})
	_load_if_needed()
	var epoch: int = _account_epoch
	var resp: ChumGamesHttpResponse = await _http.request(
		"POST", url, PackedStringArray([JSON_HEADER]), body
	)
	if epoch != _account_epoch:
		return _discard_operation()
	if not resp.ok:
		return _fail("signUp falhou: %s" % resp.error_message, _error_code_of(resp))
	if not (resp.json is Dictionary) or not _has_session_fields(resp.json):
		return _fail("signUp: resposta sem idToken/refreshToken/localId")
	var replaces_real_account: bool = is_real_account
	if not _apply_session(resp.json, false):
		return _fail("signUp: sessao nao gravada", "SESSION_NOT_SAVED")
	if replaces_real_account:
		_account_epoch += 1
	signed_in.emit(_uid)
	return _id_token


## Cria a conta por e-mail e senha. Com sessao (anonima) enviada o `idToken` dela
## no `signUp`: o Firebase converte a conta e mantem o `uid`. Sem sessao, `signUp`
## sem token. Nunca lanca; falha emite `auth_failed(error_code)` e preserva a sessao.
func sign_up_email(p_email: String, p_password: String) -> AccountResult:
	var problem: String = _config_problem()
	if not problem.is_empty():
		return _failed("NOT_CONFIGURED", problem)
	_load_if_needed()
	var payload: Dictionary = {"email": p_email, "password": p_password, "returnSecureToken": true}
	if not _refresh_token.is_empty():
		var token: String = await ensure_session()
		if token.is_empty():
			return AccountResult.failure(_last_code if not _last_code.is_empty() else "OFFLINE")
		payload["idToken"] = token
	return await _credential_call("signUp", payload)


## Entra numa conta existente (`accounts:signInWithPassword`); a sessao troca so no sucesso.
func sign_in_email(p_email: String, p_password: String) -> AccountResult:
	var problem: String = _config_problem()
	if not problem.is_empty():
		return _failed("NOT_CONFIGURED", problem)
	var payload: Dictionary = {"email": p_email, "password": p_password, "returnSecureToken": true}
	return await _credential_call("signInWithPassword", payload)


## Limpa a sessao local; o proximo `ensure_session` cria uma sessao anonima.
func sign_out() -> void:
	clear_session()
	last_error = ""
	account_changed.emit()


## Pede o e-mail de verificacao (`sendOobCode` `VERIFY_EMAIL`) para a conta da sessao.
func send_verification_email() -> AccountResult:
	var problem: String = _config_problem()
	if not problem.is_empty():
		return _failed("NOT_CONFIGURED", problem)
	var token: String = await _session_token_for_account_call()
	if token.is_empty():
		return AccountResult.failure(_last_code if not _last_code.is_empty() else "NO_SESSION")
	var resp: ChumGamesHttpResponse = await _post_identity(
		"sendOobCode", {"requestType": "VERIFY_EMAIL", "idToken": token}
	)
	if not resp.ok:
		return _failed(_error_code_of(resp))
	return AccountResult.success()


## Pede o e-mail de redefinicao de senha (`sendOobCode` `PASSWORD_RESET`). E-mail
## inexistente devolve `ok` como o existente (sem enumeracao de contas).
func send_password_reset(p_email: String) -> AccountResult:
	var problem: String = _config_problem()
	if not problem.is_empty():
		return _failed("NOT_CONFIGURED", problem)
	var resp: ChumGamesHttpResponse = await _post_identity(
		"sendOobCode", {"requestType": "PASSWORD_RESET", "email": p_email}
	)
	if not resp.ok:
		if _server_message_of(resp) == "EMAIL_NOT_FOUND":
			return AccountResult.success()
		return _failed(_error_code_of(resp))
	return AccountResult.success()


## Confere o e-mail verificado (`accounts:lookup`) e, se ja verificado mas o claim
## do token ainda nao, renova o token (o claim `email_verified` so muda no refresh).
## Emite `account_changed` quando `email_verified` passa a `true`.
func refresh_account_state() -> AccountResult:
	var problem: String = _config_problem()
	if not problem.is_empty():
		return _failed("NOT_CONFIGURED", problem)
	var token: String = await _session_token_for_account_call()
	if token.is_empty():
		return AccountResult.failure(_last_code if not _last_code.is_empty() else "NO_SESSION")
	var resp: ChumGamesHttpResponse = await _post_identity("lookup", {"idToken": token})
	if not resp.ok:
		return _failed(_error_code_of(resp))
	var verified: bool = _lookup_email_verified(resp.json)
	if not verified or email_verified:
		return AccountResult.success()
	if (await refresh()).is_empty():
		return AccountResult.failure(_last_code)
	if email_verified:
		account_changed.emit()
	return AccountResult.success()


## Zera a memoria e apaga o arquivo da sessao, o temporario e a chave.
func clear_session() -> void:
	_uid = ""
	_id_token = ""
	_refresh_token = ""
	_expires_at = 0.0
	_store.clear()
	_account_epoch += 1


## Adota uma sessao pronta (ja autenticada fora do Auth): grava cifrada e passa a
## usa-la. Devolve `false` (e mantem a sessao anterior) se a gravacao falhar. Conta como troca
## de conta (avanca `account_epoch`), mesmo com o `uid` igual.
func store_session(
	p_uid: String, p_id_token: String, p_refresh_token: String, p_expires_at: float
) -> bool:
	if not _write_session(p_uid, p_id_token, p_refresh_token, p_expires_at):
		return false
	_account_epoch += 1
	return true


## Grava e adota sem contar como troca de conta (renovacao e sessao anonima).
func _write_session(
	p_uid: String, p_id_token: String, p_refresh_token: String, p_expires_at: float
) -> bool:
	if not _store.save_session(p_uid, p_id_token, p_refresh_token, p_expires_at):
		return false
	_uid = p_uid
	_id_token = p_id_token
	_refresh_token = p_refresh_token
	_expires_at = p_expires_at
	return true


func _renew() -> String:
	var outcome: RefreshOutcome = await _request_refresh()
	match outcome:
		RefreshOutcome.OK:
			return _id_token
		RefreshOutcome.REJECTED:
			if is_real_account:
				return _expire_session()
			return await sign_in_anonymously()
		RefreshOutcome.STALE:
			return _discard_operation()
	return _fail(last_error, _refresh_code)


## A operacao em voo chegou atrasada: marca o descarte para quem esperava por ela.
func _discard_operation() -> String:
	_op_discarded = true
	return _discarded()


## Fim de uma chamada atrasada: nada e gravado, apagado ou avisado; volta o token atual.
func _discarded() -> String:
	if _id_token.is_empty():
		_last_code = "SESSION_CHANGED"
	return _id_token


## Sessao de conta real que o servidor rejeitou: nao vira anonima em silencio.
## Limpa a sessao e avisa o jogo (`auth_failed("SESSION_EXPIRED")`) para pedir novo login.
func _expire_session() -> String:
	clear_session()
	return _fail("SESSION_EXPIRED", "SESSION_EXPIRED")


func _request_refresh() -> RefreshOutcome:
	_refresh_code = "UNKNOWN"
	if config == null or config.secure_token_url.is_empty():
		last_error = "config sem secure_token_url"
		return RefreshOutcome.UNAVAILABLE
	if not config.is_valid():
		last_error = config.validate()
		return RefreshOutcome.UNAVAILABLE
	var url: String = (
		"%s?key=%s" % [config.secure_token_url.strip_edges(), config.firebase_api_key.uri_encode()]
	)
	var body: String = "grant_type=refresh_token&refresh_token=%s" % _refresh_token.uri_encode()
	var epoch: int = _account_epoch
	var resp: ChumGamesHttpResponse = await _http.request(
		"POST", url, PackedStringArray([FORM_HEADER]), body
	)
	if epoch != _account_epoch:
		return RefreshOutcome.STALE
	if not resp.ok:
		var rejected: bool = (
			resp.error == ChumGamesHttpResponse.ErrorKind.HTTP
			and resp.status >= 400
			and resp.status < 500
			and resp.status != 429
		)
		if rejected:
			last_error = "refresh rejeitado (HTTP %d)" % resp.status
			return RefreshOutcome.REJECTED
		_refresh_code = _error_code_of(resp)
		last_error = "refresh indisponivel: %s" % resp.error_message
		return RefreshOutcome.UNAVAILABLE
	if not (resp.json is Dictionary):
		last_error = "refresh: resposta invalida"
		return RefreshOutcome.UNAVAILABLE
	var data: Dictionary = resp.json
	var new_token: String = str(data.get("id_token", ""))
	if new_token.is_empty():
		last_error = "refresh: resposta sem id_token"
		return RefreshOutcome.UNAVAILABLE
	var new_refresh: String = str(data.get("refresh_token", ""))
	if new_refresh.is_empty():
		new_refresh = _refresh_token
	var new_uid: String = str(data.get("user_id", ""))
	if new_uid.is_empty():
		new_uid = _uid
	var expires_at: float = _now() + _seconds(data.get("expires_in", ""))
	# grava antes de trocar a memoria: falha de gravacao mantem a sessao anterior.
	if not _write_session(new_uid, new_token, new_refresh, expires_at):
		_refresh_code = "SESSION_NOT_SAVED"
		last_error = "refresh: sessao nao gravada"
		return RefreshOutcome.UNAVAILABLE
	last_error = ""
	return RefreshOutcome.OK


func _fail(reason: String, code: String = "UNKNOWN") -> String:
	last_error = reason
	_last_code = code
	push_warning("ChumGamesAuth: %s" % reason)
	auth_failed.emit(reason)
	return ""


## Falha de operacao de conta: so o codigo estavel vai a log/sinal (nunca e-mail/senha).
func _failed(code: String, reason: String = "") -> AccountResult:
	_fail(reason if not reason.is_empty() else code, code)
	return AccountResult.failure(code)


## Problema de configuracao (vazio = ok) antes de qualquer chamada ao Identity Toolkit.
func _config_problem() -> String:
	if config == null or config.identity_toolkit_url.is_empty():
		return "config sem identity_toolkit_url"
	if not config.is_valid():
		return config.validate()
	return ""


func _post_identity(action: String, payload: Dictionary) -> ChumGamesHttpResponse:
	var url: String = (
		"%s/accounts:%s?key=%s"
		% [config.identity_toolkit_url.strip_edges(), action, config.firebase_api_key.uri_encode()]
	)
	return await _http.request("POST", url, PackedStringArray([JSON_HEADER]), JSON.stringify(payload))


## signUp/signInWithPassword: adota a sessao devolvida so no sucesso.
func _credential_call(action: String, payload: Dictionary) -> AccountResult:
	var resp: ChumGamesHttpResponse = await _post_identity(action, payload)
	if not resp.ok:
		return _failed(_error_code_of(resp))
	if not (resp.json is Dictionary) or not _has_session_fields(resp.json):
		return _failed("INVALID_RESPONSE")
	if not _apply_session(resp.json, true):
		return _failed("SESSION_NOT_SAVED")
	signed_in.emit(_uid)
	account_changed.emit()
	return AccountResult.success()


func _has_session_fields(data: Dictionary) -> bool:
	return (
		not str(data.get("idToken", "")).is_empty()
		and not str(data.get("refreshToken", "")).is_empty()
		and not str(data.get("localId", "")).is_empty()
	)


## Adota `idToken`/`refreshToken`/`localId`/`expiresIn`: grava antes de trocar a memoria.
## `false` (memoria e disco intactos) se faltar campo ou se a gravacao falhar. Com
## `p_account_change` (login/cadastro) a sessao conta como troca de conta.
func _apply_session(data: Dictionary, p_account_change: bool) -> bool:
	if not _has_session_fields(data):
		return false
	var expires_at: float = _now() + _seconds(data.get("expiresIn", ""))
	var save: Callable = store_session if p_account_change else _write_session
	if not save.call(str(data["localId"]), str(data["idToken"]), str(data["refreshToken"]), expires_at):
		return false
	last_error = ""
	return true


## `idToken` valido da sessao atual (renovando se preciso); `""` sem sessao ou em falha.
func _session_token_for_account_call() -> String:
	_load_if_needed()
	if _refresh_token.is_empty():
		_last_code = "NO_SESSION"
		return ""
	return await ensure_session()


func _lookup_email_verified(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var users: Variant = (data as Dictionary).get("users", [])
	if not (users is Array) or (users as Array).is_empty():
		return false
	var first: Variant = (users as Array)[0]
	return first is Dictionary and (first as Dictionary).get("emailVerified", false) == true


## Mensagem crua do servidor (`error.message`, sem o sufixo ` : detalhe`); `""` se nao ha.
func _server_message_of(resp: ChumGamesHttpResponse) -> String:
	if not (resp.json is Dictionary):
		return ""
	var err: Variant = (resp.json as Dictionary).get("error", {})
	if not (err is Dictionary):
		return ""
	return str((err as Dictionary).get("message", "")).split(" : ")[0].strip_edges()


## Codigo estavel do addon para uma resposta que falhou.
func _error_code_of(resp: ChumGamesHttpResponse) -> String:
	match resp.error:
		ChumGamesHttpResponse.ErrorKind.OFFLINE:
			return "OFFLINE"
		ChumGamesHttpResponse.ErrorKind.TIMEOUT:
			return "TIMEOUT"
		ChumGamesHttpResponse.ErrorKind.CANCELLED:
			return "CANCELLED"
	match _server_message_of(resp):
		"EMAIL_EXISTS", "WEAK_PASSWORD", "INVALID_EMAIL", "USER_DISABLED", "INVALID_LOGIN_CREDENTIALS":
			return _server_message_of(resp)
		"EMAIL_NOT_FOUND", "INVALID_PASSWORD":
			return "INVALID_LOGIN_CREDENTIALS"
		"TOO_MANY_ATTEMPTS_TRY_LATER":
			return "TOO_MANY_ATTEMPTS"
		"INVALID_ID_TOKEN", "TOKEN_EXPIRED", "USER_NOT_FOUND":
			return "SESSION_EXPIRED"
	if resp.status == 429:
		return "TOO_MANY_ATTEMPTS"
	return "UNKNOWN"


func _now() -> float:
	var value: Variant = _clock.call()
	return float(value)


func _seconds(value: Variant) -> float:
	return str(value).to_float()


func _load_if_needed() -> void:
	if _refresh_token.is_empty():
		_load_session()


## Le `user://` (cifrado; o formato antigo em texto plano e migrado pelo store);
## ausente, ilegivel ou sem `refresh_token` = sem sessao.
func _load_session() -> void:
	var data: Dictionary = _store.load_session()
	if data.is_empty():
		return
	_refresh_token = str(data.get("refresh_token", ""))
	_id_token = str(data.get("id_token", ""))
	_uid = str(data.get("uid", ""))
	_expires_at = float(data.get("expires_at", 0.0))