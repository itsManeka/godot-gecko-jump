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
## Interno: resultado da operacao de sessao em voo, para as chamadas que esperam.
signal _op_finished(result: String)

enum RefreshOutcome { OK, REJECTED, UNAVAILABLE }

const DEFAULT_SESSION_PATH: String = "user://chumgames_auth.cfg"
const DEFAULT_REFRESH_MARGIN_SECONDS: float = 60.0
const SESSION_SECTION: String = "session"
const JSON_HEADER: String = "Content-Type: application/json"
const FORM_HEADER: String = "Content-Type: application/x-www-form-urlencoded"
const SECTION_LINE_PATTERN: String = "^\\[[a-z_]+\\]$"
const VALUE_LINE_PATTERN: String = "^[a-z_]+=(\"[^\"\\\\]*\"|-?[0-9][0-9.e+-]*)$"

## Compilados uma vez por carga do script (nao a cada `_is_well_formed`).
static var _section_re: RegEx = RegEx.create_from_string(SECTION_LINE_PATTERN)
static var _value_re: RegEx = RegEx.create_from_string(VALUE_LINE_PATTERN)

## Config com as URLs e a chave de API; trocar por `for_emulator()` basta para o emulador.
var config: ChumGamesConfig = null
## Janela antes do vencimento em que `ensure_session` ja renova o token.
var refresh_margin_seconds: float = DEFAULT_REFRESH_MARGIN_SECONDS
## Motivo da ultima falha (vazio depois de um sucesso).
var last_error: String = ""

var uid: String:
	get:
		return _uid
var id_token: String:
	get:
		return _id_token
var expires_at: float:
	get:
		return _expires_at
var is_authenticated: bool:
	get:
		return not _id_token.is_empty()

var _http: ChumGamesHttp = null
var _session_path: String = DEFAULT_SESSION_PATH
var _clock: Callable = Callable()
var _uid: String = ""
var _id_token: String = ""
var _refresh_token: String = ""
var _expires_at: float = 0.0
var _op_in_flight: bool = false


func _init(
	p_config: ChumGamesConfig,
	p_http: ChumGamesHttp,
	p_session_path: String = DEFAULT_SESSION_PATH,
	p_clock: Callable = Callable()
) -> void:
	config = p_config
	_http = p_http
	_session_path = p_session_path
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


## Renova o token com o `refresh_token` atual (1 tentativa).
func refresh() -> String:
	return await _guarded(_do_refresh)


## Uma unica operacao de sessao em voo por vez: chamadas concorrentes aguardam o
## resultado da primeira (sem 2o signUp/refresh). A guarda e liberada em sucesso
## e em falha, antes de acordar quem esperava.
func _guarded(operation: Callable) -> String:
	if _op_in_flight:
		return await _op_finished
	_op_in_flight = true
	var result: String = await operation.call()
	_op_in_flight = false
	_op_finished.emit(result)
	return result


func _do_ensure_session() -> String:
	_load_if_needed()
	if _refresh_token.is_empty():
		return await sign_in_anonymously()
	if not _id_token.is_empty() and _now() < _expires_at - refresh_margin_seconds:
		return _id_token
	return await _renew()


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


## Cria uma conta anonima; emite `signed_in(uid)` no sucesso.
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
	var resp: ChumGamesHttpResponse = await _http.request(
		"POST", url, PackedStringArray([JSON_HEADER]), body
	)
	if not resp.ok:
		return _fail("signUp falhou: %s" % resp.error_message)
	if not (resp.json is Dictionary):
		return _fail("signUp: resposta invalida")
	var data: Dictionary = resp.json
	var new_token: String = str(data.get("idToken", ""))
	var new_refresh: String = str(data.get("refreshToken", ""))
	var new_uid: String = str(data.get("localId", ""))
	if new_token.is_empty() or new_refresh.is_empty() or new_uid.is_empty():
		return _fail("signUp: resposta sem idToken/refreshToken/localId")
	_id_token = new_token
	_refresh_token = new_refresh
	_uid = new_uid
	_expires_at = _now() + _seconds(data.get("expiresIn", ""))
	last_error = ""
	_save_session()
	signed_in.emit(_uid)
	return _id_token


## Zera a memoria e apaga o arquivo da sessao e o temporario.
func clear_session() -> void:
	_uid = ""
	_id_token = ""
	_refresh_token = ""
	_expires_at = 0.0
	_remove_quietly(_session_path)
	_remove_quietly(_session_path + ".tmp")


func _renew() -> String:
	var outcome: RefreshOutcome = await _request_refresh()
	match outcome:
		RefreshOutcome.OK:
			return _id_token
		RefreshOutcome.REJECTED:
			return await sign_in_anonymously()
	return _fail(last_error)


func _request_refresh() -> RefreshOutcome:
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
	var resp: ChumGamesHttpResponse = await _http.request(
		"POST", url, PackedStringArray([FORM_HEADER]), body
	)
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
	_id_token = new_token
	var new_refresh: String = str(data.get("refresh_token", ""))
	if not new_refresh.is_empty():
		_refresh_token = new_refresh
	var new_uid: String = str(data.get("user_id", ""))
	if not new_uid.is_empty():
		_uid = new_uid
	_expires_at = _now() + _seconds(data.get("expires_in", ""))
	last_error = ""
	_save_session()
	return RefreshOutcome.OK


func _fail(reason: String) -> String:
	last_error = reason
	push_warning("ChumGamesAuth: %s" % reason)
	auth_failed.emit(reason)
	return ""


func _now() -> float:
	var value: Variant = _clock.call()
	return float(value)


func _seconds(value: Variant) -> float:
	return str(value).to_float()


func _load_if_needed() -> void:
	if _refresh_token.is_empty():
		_load_session()


## Le `user://`; arquivo ausente, corrompido ou sem `refresh_token` = sem sessao.
func _load_session() -> void:
	if not FileAccess.file_exists(_session_path):
		return
	var text: String = FileAccess.get_file_as_string(_session_path)
	if not _is_well_formed(text):
		push_warning("ChumGamesAuth: arquivo de sessao corrompido, ignorado")
		return
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.parse(text) != OK:
		return
	var stored_refresh: String = str(cfg.get_value(SESSION_SECTION, "refresh_token", ""))
	if stored_refresh.is_empty():
		return
	_refresh_token = stored_refresh
	_id_token = str(cfg.get_value(SESSION_SECTION, "id_token", ""))
	_uid = str(cfg.get_value(SESSION_SECTION, "uid", ""))
	_expires_at = str(cfg.get_value(SESSION_SECTION, "expires_at", "0")).to_float()


## So o formato que `_save_session` grava passa: evita o `ERROR:` do parser do
## `ConfigFile` diante de bytes arbitrarios.
func _is_well_formed(text: String) -> bool:
	for raw_line: String in text.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";"):
			continue
		if _section_re.search(line) == null and _value_re.search(line) == null:
			return false
	return true


## Grava em `<path>.tmp` e promove com rename: o arquivo anterior so e
## substituido por um arquivo completo. Falha de escrita nao derruba o jogo.
func _save_session() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value(SESSION_SECTION, "id_token", _id_token)
	cfg.set_value(SESSION_SECTION, "refresh_token", _refresh_token)
	cfg.set_value(SESSION_SECTION, "uid", _uid)
	cfg.set_value(SESSION_SECTION, "expires_at", _expires_at)
	var tmp_path: String = _session_path + ".tmp"
	var err: Error = cfg.save(tmp_path)
	if err != OK:
		push_warning("ChumGamesAuth: falha ao gravar a sessao (erro %d)" % err)
		_remove_quietly(tmp_path)
		return false
	err = DirAccess.rename_absolute(tmp_path, _session_path)
	if err != OK:
		push_warning("ChumGamesAuth: falha ao promover a sessao (erro %d)" % err)
		_remove_quietly(tmp_path)
		return false
	return true


func _remove_quietly(path: String) -> void:
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)
