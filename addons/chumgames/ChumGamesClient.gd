class_name ChumGamesClient
extends RefCounted
## Cliente da API de ranking: junta `ChumGamesConfig`, `ChumGamesAuth`,
## `ChumGamesQueue` e `ChumGamesHttp` (todos injetados; o `Http` e duplo nos testes).
##
## Nunca lanca: todo metodo devolve um `Result` (`ok`, `data`, `error_code`,
## `status`). `submit_score` nunca perde pontuacao: persiste na fila e tenta
## enviar; falha transitoria (offline, timeout, 5xx, 429) deixa o item na fila.
## O flush roda ao autenticar (`signed_in`) e a cada envio, em ordem, e para no
## primeiro item que deve ser retentado.

signal score_submitted(result: ChumGamesClient.Result)
signal score_flushed(game_id: String, mode_id: String, score: int)
signal score_dropped(game_id: String, mode_id: String, error_code: String)
## Interno: o flush em andamento terminou (para quem espera).
signal _flush_finished

enum SubmitState { NONE, SENT, QUEUED, DROPPED, ERROR }

const VALID_SCOPES: PackedStringArray = ["all", "daily", "weekly"]
const MIN_LIMIT: int = 1
const MAX_LIMIT: int = 50
const JSON_HEADER: String = "Content-Type: application/json"
const BEARER_PREFIX: String = "Authorization: Bearer "
const CODE_INVALID_CONFIG: String = "INVALID_CONFIG"
const CODE_INVALID_MODE: String = "INVALID_MODE"
const CODE_INVALID_SCOPE: String = "INVALID_SCOPE"
const CODE_INVALID_LIMIT: String = "INVALID_LIMIT"
const CODE_INVALID_ENTRY: String = "INVALID_ENTRY"
const CODE_INVALID_RESPONSE: String = "INVALID_RESPONSE"
const CODE_UNKNOWN: String = "UNKNOWN"
const CODE_SESSION_CHANGED: String = "SESSION_CHANGED"

var config: ChumGamesConfig = null
var auth: ChumGamesAuth = null
var queue: ChumGamesQueue = null
var http: ChumGamesHttp = null

var _flushing: bool = false
## Ultimo resultado de envio por chave `game_id|mode_id` (lido por `submit_score`).
var _results: Dictionary = {}


## Resultado unico dos metodos publicos.
class Result:
	extends RefCounted
	var ok: bool = false
	## Corpo `data` do envelope de sucesso (null em `get_my_rank` sem ranking).
	var data: Variant = null
	## Codigo do envelope `{error:{code}}` ou um codigo local (`OFFLINE`, `TIMEOUT`, `HTTP_<n>`...).
	var error_code: String = ""
	var status: int = 0
	var message: String = ""
	## So preenchido por `submit_score`.
	var state: ChumGamesClient.SubmitState = ChumGamesClient.SubmitState.NONE


func _init(
	p_config: ChumGamesConfig, p_auth: ChumGamesAuth, p_queue: ChumGamesQueue, p_http: ChumGamesHttp
) -> void:
	config = p_config
	auth = p_auth
	queue = p_queue
	http = p_http
	auth.signed_in.connect(_on_signed_in)


## Enfileira (persistindo) e tenta enviar. Estados: SENT, QUEUED (fica na fila),
## DROPPED (rejeicao permanente do servidor) ou ERROR (entrada local invalida).
func submit_score(
	mode_id: String, score: int, duration_ms: int, seed: Variant = null
) -> ChumGamesClient.Result:
	var game_id: String = config.game_id
	if game_id.strip_edges().is_empty():
		return _submit_local_error(CODE_INVALID_CONFIG, "game_id vazio")
	if mode_id.strip_edges().is_empty():
		return _submit_local_error(CODE_INVALID_MODE, "mode_id vazio")
	var key: String = _key(game_id, mode_id)
	_results.erase(key)
	if not queue.enqueue(game_id, mode_id, score, duration_ms, seed, auth.uid):
		return _submit_local_error(CODE_INVALID_ENTRY, "seed, game_id ou mode_id acima do teto")
	while _flushing:
		await _flush_finished
	await flush_queue()
	var result: ChumGamesClient.Result = null
	if _results.has(key):
		result = _results[key]
	else:
		result = ChumGamesClient.Result.new()
		if _queue_has(game_id, mode_id):
			result.state = SubmitState.QUEUED
			result.error_code = "QUEUED"
		else:
			result.state = SubmitState.ERROR
			result.error_code = CODE_UNKNOWN
	score_submitted.emit(result)
	return result


## Envia a fila em ordem. DROP remove e segue; RETRY/401 mantem o item e para.
## Chamadas concorrentes cedem a que ja esta em andamento.
func flush_queue() -> void:
	if _flushing:
		return
	_flushing = true
	var budget: int = queue.max_items * 2
	while budget > 0 and not queue.is_empty():
		budget -= 1
		var pending: Array[Dictionary] = queue.items()
		var item: Dictionary = pending[0]
		var token: String = await auth.ensure_session()
		var resp: ChumGamesHttpResponse = null
		if token.is_empty():
			resp = _no_session_failure()
		else:
			var owner_uid: String = auth.uid
			var item_uid: String = String(item.get("uid", ""))
			if not item_uid.is_empty() and item_uid != owner_uid:
				# item de outra sessao: nunca e enviado sob o uid atual.
				queue.remove(String(item["game_id"]), String(item["mode_id"]), item_uid)
				score_dropped.emit(
					String(item["game_id"]), String(item["mode_id"]), CODE_SESSION_CHANGED
				)
				continue
			if item_uid.is_empty():
				item = queue.adopt(String(item["game_id"]), String(item["mode_id"]), owner_uid)
				if item.is_empty():
					continue
			resp = await _send_item(item)
		var outcome: ChumGamesQueue.Outcome = ChumGamesQueue.classify(resp)
		var game_id: String = item["game_id"]
		var mode_id: String = item["mode_id"]
		_results[_key(game_id, mode_id)] = _submit_result(resp, outcome)
		if outcome == ChumGamesQueue.Outcome.SENT:
			_remove_if_same(item)
			score_flushed.emit(game_id, mode_id, int(item["score"]))
		elif outcome == ChumGamesQueue.Outcome.DROP:
			_remove_if_same(item)
			score_dropped.emit(game_id, mode_id, _error_code(resp))
		else:
			break
	_flushing = false
	_flush_finished.emit()


## Ranking publico (sem autenticacao). `scope` em all|daily|weekly; `limit` em 1..50.
func get_leaderboard(
	mode_id: String, scope: String = "all", limit: int = 20
) -> ChumGamesClient.Result:
	var invalid: ChumGamesClient.Result = _validate_query(mode_id, scope)
	if invalid != null:
		return invalid
	if limit < MIN_LIMIT or limit > MAX_LIMIT:
		return _local_error(CODE_INVALID_LIMIT, "limit fora de 1..50")
	var path: String = (
		"%s/leaderboard?modeId=%s&scope=%s&limit=%d"
		% [_game_path(config.game_id), mode_id.uri_encode(), scope, limit]
	)
	var resp: ChumGamesHttpResponse = await _call("GET", path, "", "")
	return _to_result(resp)


## Posicao do jogador. `data` null = ainda sem ranking (`ok` continua true).
func get_my_rank(mode_id: String, scope: String = "all") -> ChumGamesClient.Result:
	var invalid: ChumGamesClient.Result = _validate_query(mode_id, scope)
	if invalid != null:
		return invalid
	var path: String = (
		"%s/leaderboard/me?modeId=%s&scope=%s"
		% [_game_path(config.game_id), mode_id.uri_encode(), scope]
	)
	var resp: ChumGamesHttpResponse = await _authed_request("GET", path, "")
	return _to_result(resp)


func set_nickname(nickname: String) -> ChumGamesClient.Result:
	var body: String = JSON.stringify({"nickname": nickname})
	var resp: ChumGamesHttpResponse = await _authed_request("PUT", "/v1/me/nickname", body)
	return _to_result(resp)


func get_profile() -> ChumGamesClient.Result:
	var resp: ChumGamesHttpResponse = await _authed_request("GET", "/v1/me", "")
	return _to_result(resp)


## LGPD: `DELETE /v1/me`. So depois de `200` com `deleted:true` limpa a sessao e a
## fila locais; qualquer falha mantem os dois para retentar.
func delete_my_data() -> ChumGamesClient.Result:
	var resp: ChumGamesHttpResponse = await _authed_request("DELETE", "/v1/me", "")
	var result: ChumGamesClient.Result = _to_result(resp)
	if not result.ok:
		return result
	var confirmed: bool = result.data is Dictionary and (result.data as Dictionary).get("deleted", false) == true
	if not confirmed:
		result.ok = false
		result.error_code = CODE_INVALID_RESPONSE
		result.message = "resposta sem deleted:true"
		return result
	auth.clear_session()
	queue.clear()
	return result


func _on_signed_in(_uid: String) -> void:
	flush_queue()


func _validate_query(mode_id: String, scope: String) -> ChumGamesClient.Result:
	if config.game_id.strip_edges().is_empty():
		return _local_error(CODE_INVALID_CONFIG, "game_id vazio")
	if mode_id.strip_edges().is_empty():
		return _local_error(CODE_INVALID_MODE, "mode_id vazio")
	if not VALID_SCOPES.has(scope):
		return _local_error(CODE_INVALID_SCOPE, "scope invalido: %s" % scope)
	return null


func _send_item(item: Dictionary) -> ChumGamesHttpResponse:
	var path: String = "%s/scores" % _game_path(String(item["game_id"]))
	var body: String = JSON.stringify(ChumGamesQueue.to_body(item))
	return await _authed_request("POST", path, body)


## Requisicao autenticada: `401` -> `handle_unauthorized` + exatamente 1 retry.
## Sem sessao (offline/auth falhou) devolve falha OFFLINE, sem chamar a API.
func _authed_request(method: String, path: String, body: String) -> ChumGamesHttpResponse:
	var token: String = await auth.ensure_session()
	if token.is_empty():
		return _no_session_failure()
	var resp: ChumGamesHttpResponse = await _call(method, path, body, token)
	if resp.error == ChumGamesHttpResponse.ErrorKind.HTTP and resp.status == 401:
		var fresh: String = await auth.handle_unauthorized()
		if fresh.is_empty():
			return resp
		resp = await _call(method, path, body, fresh)
	return resp


## Falha OFFLINE de "sem sessao" (unico ponto de verdade do flush e do `_authed_request`).
func _no_session_failure() -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.failure(
		ChumGamesHttpResponse.ErrorKind.OFFLINE, "sessao indisponivel: %s" % auth.last_error
	)


func _call(method: String, path: String, body: String, token: String) -> ChumGamesHttpResponse:
	var headers: PackedStringArray = PackedStringArray()
	if not token.is_empty():
		headers.append(BEARER_PREFIX + token)
	if not body.is_empty():
		headers.append(JSON_HEADER)
	var url: String = config.api_base_url.strip_edges().trim_suffix("/") + path
	var resp: ChumGamesHttpResponse = await http.request(method, url, headers, body)
	# defesa contra duplo/transporte customizado; o ChumGamesHttp real nunca devolve null.
	if resp == null:
		return ChumGamesHttpResponse.failure(
			ChumGamesHttpResponse.ErrorKind.OFFLINE, "transporte sem resposta"
		)
	return resp


func _game_path(game_id: String) -> String:
	return "/v1/games/%s" % game_id.uri_encode()


func _key(game_id: String, mode_id: String) -> String:
	return "%s|%s" % [game_id, mode_id]


func _queue_has(game_id: String, mode_id: String) -> bool:
	for item: Dictionary in queue.items():
		if item["game_id"] == game_id and item["mode_id"] == mode_id:
			return true
	return false


## Remove o item enviado so se a fila ainda guarda exatamente ele (um envio
## melhor da mesma chave que chegou durante o flush fica).
func _remove_if_same(item: Dictionary) -> void:
	for current: Dictionary in queue.items():
		if ChumGamesQueue.same_item(current, item):
			queue.remove(
				String(item["game_id"]), String(item["mode_id"]), String(item.get("uid", ""))
			)
			return


func _submit_result(
	resp: ChumGamesHttpResponse, outcome: ChumGamesQueue.Outcome
) -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = _to_result(resp)
	if outcome == ChumGamesQueue.Outcome.SENT:
		result.state = SubmitState.SENT if result.ok else SubmitState.ERROR
	elif outcome == ChumGamesQueue.Outcome.DROP:
		result.state = SubmitState.DROPPED
	else:
		result.state = SubmitState.QUEUED
	return result


## Sucesso exige envelope `{data}`; JSON invalido ou sem `data` = erro tratado.
func _to_result(resp: ChumGamesHttpResponse) -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = ChumGamesClient.Result.new()
	result.status = resp.status
	result.message = resp.error_message
	if not resp.ok:
		result.error_code = _error_code(resp)
		return result
	var payload: Variant = resp.json
	if not (payload is Dictionary) or not (payload as Dictionary).has("data"):
		result.error_code = CODE_INVALID_RESPONSE
		result.message = "resposta sem data"
		return result
	result.ok = true
	result.data = (payload as Dictionary)["data"]
	return result


## `error.code` do envelope; sem ele, o tipo de falha ou `HTTP_<status>`.
func _error_code(resp: ChumGamesHttpResponse) -> String:
	var payload: Variant = resp.json
	if payload is Dictionary:
		var envelope: Variant = (payload as Dictionary).get("error", null)
		if envelope is Dictionary:
			var code: Variant = (envelope as Dictionary).get("code", null)
			if code is String and not (code as String).is_empty():
				return code as String
	match resp.error:
		ChumGamesHttpResponse.ErrorKind.OFFLINE:
			return "OFFLINE"
		ChumGamesHttpResponse.ErrorKind.TIMEOUT:
			return "TIMEOUT"
		ChumGamesHttpResponse.ErrorKind.CANCELLED:
			return "CANCELLED"
	return "HTTP_%d" % resp.status


func _local_error(code: String, message: String) -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = ChumGamesClient.Result.new()
	result.error_code = code
	result.message = message
	return result


func _submit_local_error(code: String, message: String) -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = _local_error(code, message)
	result.state = SubmitState.ERROR
	score_submitted.emit(result)
	return result
