class_name ChumGamesClient
extends RefCounted
## Cliente da API de ranking: junta `ChumGamesConfig`, `ChumGamesAuth`,
## `ChumGamesQueue` e `ChumGamesHttp` (todos injetados; o `Http` e duplo nos testes).
##
## Nunca lanca: todo metodo devolve um `Result` (`ok`, `data`, `error_code`,
## `status`). `submit_score` nunca perde pontuacao: persiste na fila e tenta
## enviar; falha transitoria (offline, timeout, 5xx, 429) deixa o item na fila.
## O flush roda ao autenticar (`signed_in`) e a cada envio, em ordem, e para no
## primeiro item que deve ser retentado. Item com validade vencida nunca e enviado: sai da fila com
## `score_dropped(..., "EXPIRED")`.

signal score_submitted(result: ChumGamesClient.Result)
signal score_flushed(game_id: String, mode_id: String, score: int)
signal score_dropped(game_id: String, mode_id: String, error_code: String)
## Repassados do Auth: sessao aberta, falha de sessao/conta e mudanca no estado da conta.
signal signed_in(uid: String)
signal auth_failed(reason: String)
signal account_changed
## O login Google ja tem codigo para mostrar (`display_code` = `ABCDEFG-HJKMNPQ`) e abriu `url`.
signal google_code_ready(display_code: String, url: String)
## `check_google_login_now()` acordou a consulta da reserva / a resposta dela chegou (sempre em par).
signal google_check_started
signal google_check_finished
## Interno: o flush em andamento terminou (para quem espera); carrega o `error.code` do RETAIN que o parou (`""` se nenhum).
signal _flush_finished(retain_code: String)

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
const CODE_EXPIRED: String = "EXPIRED"

var config: ChumGamesConfig = null
var auth: ChumGamesAuth = null
var queue: ChumGamesQueue = null
var http: ChumGamesHttp = null

var _flushing: bool = false
## Contador de pedidos frescos: junto de `Time.get_ticks_usec()`, torna a query unica mesmo no mesmo tick.
var _fresh_seq: int = 0
var _google: ChumGamesGoogleLogin = null
## Ultimo resultado de envio por chave `game_id|mode_id` (lido por `submit_score`).
var _results: Dictionary = {}
## Um registro por `submit_score` em andamento: recebe o resultado do envio do item dele.
var _pending: Array[PendingSubmit] = []
## Item cujo POST esta em andamento (`{}` se nenhum): a resposta decide o sinal dele, nao a fila.
var _in_flight: Dictionary = {}
## O `enqueue` em curso vai recusar uma entrada ja vencida: o sinal e dela, mesmo igual ao item em voo.
var _refusing_entry: bool = false


## Chamada de `submit_score` em andamento (comparada por referencia).
class PendingSubmit:
	extends RefCounted
	## Item que representa a chamada na fila (`{}` se nenhum).
	var item: Dictionary = {}
	var result: ChumGamesClient.Result = null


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
	## So em `submit_score` QUEUED: `error.code` do envio barrado por conta que retem a fila
	## (item proprio ou da frente da fila); `""` quando nada barrou (offline, retry).
	var blocked_by: String = ""


func _init(
	p_config: ChumGamesConfig, p_auth: ChumGamesAuth, p_queue: ChumGamesQueue, p_http: ChumGamesHttp
) -> void:
	config = p_config
	auth = p_auth
	queue = p_queue
	http = p_http
	auth.signed_in.connect(_on_signed_in)
	auth.auth_failed.connect(_on_auth_failed)
	auth.account_changed.connect(_on_account_changed)
	queue.clock = Callable(auth, "now_unix")
	queue.item_expired.connect(_on_item_expired)


## Enfileira (persistindo) e tenta enviar. Estados: SENT, QUEUED (fica na fila),
## DROPPED (rejeicao permanente do servidor, ou `EXPIRED`) ou ERROR (entrada local invalida).
## `expires_at` (segundos Unix UTC; 0 ou menos = sem validade): a partir dele o item nao e mais enviado.
## Item que ja entra vencido devolve sempre `EXPIRED`; o resto da fila segue sendo enviado.
func submit_score(
	mode_id: String, score: int, duration_ms: int, seed: Variant = null, expires_at: int = 0
) -> ChumGamesClient.Result:
	var game_id: String = config.game_id
	if game_id.strip_edges().is_empty():
		return _submit_local_error(CODE_INVALID_CONFIG, "game_id vazio")
	if mode_id.strip_edges().is_empty():
		return _submit_local_error(CODE_INVALID_MODE, "mode_id vazio")
	var key: String = _key(game_id, mode_id)
	_results.erase(key)
	# dono da sessao em disco: le `user://` antes de ler uid/real (sem rede).
	auth.restore_session()
	var born_expired: bool = queue.is_expired(expires_at)
	_refusing_entry = born_expired
	var accepted: bool = queue.enqueue(
		game_id, mode_id, score, duration_ms, seed, auth.uid, auth.is_real_account, expires_at
	)
	_refusing_entry = false
	if not accepted:
		return _submit_local_error(CODE_INVALID_ENTRY, "seed, game_id ou mode_id acima do teto")
	var pending: PendingSubmit = PendingSubmit.new()
	if not born_expired:
		pending.item = _queued_item(auth.uid, game_id, mode_id, maxi(0, expires_at))
	_pending.append(pending)
	while _flushing:
		await _flush_finished
	var retain_code: String = await flush_queue()
	_pending.erase(pending)
	var answered: bool = (
		expires_at > 0 and pending.result != null and pending.result.state != SubmitState.QUEUED
	)
	var result: ChumGamesClient.Result = null
	if born_expired:
		result = _expired_result()
	elif answered:
		result = pending.result
	elif queue.is_expired(expires_at):
		result = _expired_result()
	elif _results.has(key):
		result = _results[key]
	else:
		result = ChumGamesClient.Result.new()
		if _queue_has(game_id, mode_id):
			result.state = SubmitState.QUEUED
			result.error_code = "QUEUED"
		else:
			result.state = SubmitState.ERROR
			result.error_code = CODE_UNKNOWN
	if result.state == SubmitState.QUEUED:
		result.blocked_by = retain_code
	score_submitted.emit(result)
	return result


## Envia a fila em ordem. DROP remove e segue; RETRY/401 mantem o item e para. Vencidos saem antes de
## cada envio (depois das esperas) e ao fim.
## Chamadas concorrentes cedem a que ja esta em andamento. Devolve o `error.code` do RETAIN
## que parou este flush (`""` se nenhum): o valor e local a chamada, nao e um campo compartilhado.
func flush_queue() -> String:
	if _flushing:
		return ""
	_flushing = true
	var retain_code: String = ""
	var budget: int = queue.max_items * 2
	# itens de conta real de outro uid ficam na fila e sao pulados (por chave), sem travar os demais.
	var skipped: Dictionary = {}
	while budget > 0:
		budget -= 1
		queue.drop_expired()
		var item: Dictionary = _next_pending(skipped)
		if item.is_empty():
			break
		var token: String = await auth.ensure_session()
		# a espera pode ter vencido itens, inclusive este.
		queue.drop_expired()
		if queue.is_expired(item["expires_at"]):
			continue
		var resp: ChumGamesHttpResponse = null
		if token.is_empty():
			resp = _no_session_failure()
		else:
			var owner_uid: String = auth.uid
			var item_uid: String = String(item.get("uid", ""))
			if not item_uid.is_empty() and item_uid != owner_uid:
				# item de outra sessao: nunca e enviado sob o uid atual.
				if item.get("real", false) == true:
					# dono de conta real: o score espera o login dele, nao e descartado.
					skipped[_item_key(item)] = true
					continue
				queue.remove(String(item["game_id"]), String(item["mode_id"]), item_uid)
				score_dropped.emit(
					String(item["game_id"]), String(item["mode_id"]), CODE_SESSION_CHANGED
				)
				continue
			if item_uid.is_empty():
				item = queue.adopt(
					String(item["game_id"]), String(item["mode_id"]), owner_uid, auth.is_real_account
				)
				if item.is_empty():
					continue
			_in_flight = item
			resp = await _send_item(item)
			_in_flight = {}
		var game_id: String = item["game_id"]
		var mode_id: String = item["mode_id"]
		var key: String = _key(game_id, mode_id)
		# `null` = venceu antes do (re)envio; sem resposta definitiva, o vencido tambem sai.
		var outcome: ChumGamesQueue.Outcome = ChumGamesQueue.Outcome.RETRY
		if resp != null:
			outcome = ChumGamesQueue.classify(resp)
		var answered: bool = (
			outcome == ChumGamesQueue.Outcome.SENT or outcome == ChumGamesQueue.Outcome.DROP
		)
		if not answered and queue.is_expired(item["expires_at"]):
			_store_result(key, item, _expired_result())
			_remove_if_same(item)
			score_dropped.emit(game_id, mode_id, CODE_EXPIRED)
			if resp == null:
				continue
			if outcome == ChumGamesQueue.Outcome.RETAIN:
				retain_code = _error_code(resp)
			break
		_store_result(key, item, _submit_result(resp, outcome))
		if outcome == ChumGamesQueue.Outcome.SENT:
			_remove_if_same(item)
			score_flushed.emit(game_id, mode_id, int(item["score"]))
		elif outcome == ChumGamesQueue.Outcome.DROP:
			_remove_if_same(item)
			score_dropped.emit(game_id, mode_id, _error_code(resp))
		else:
			# RETAIN (barrado por conta), RETRY e 401: o item fica e o flush para.
			if outcome == ChumGamesQueue.Outcome.RETAIN:
				retain_code = _error_code(resp)
			break
	queue.drop_expired()
	_flushing = false
	_flush_finished.emit(retain_code)
	return retain_code


## Ranking publico (sem autenticacao). `scope` em all|daily|weekly; `limit` em 1..50.
## `fresh = true` acrescenta `&_=<unico>` a URL: navegador e CDN guardam por URL, entao a query nova
## fura o cache. Usar so depois do proprio envio; o resto aproveita o cache de 15 s/30 s.
func get_leaderboard(
	mode_id: String, scope: String = "all", limit: int = 20, fresh: bool = false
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
	if fresh:
		_fresh_seq += 1
		path += "&_=%d_%d" % [Time.get_ticks_usec(), _fresh_seq]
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


## Apelido definido com sucesso destrava os envios retidos por `NICKNAME_REQUIRED`: o flush roda em seguida.
func set_nickname(nickname: String) -> ChumGamesClient.Result:
	var body: String = JSON.stringify({"nickname": nickname})
	var resp: ChumGamesHttpResponse = await _authed_request("PUT", "/v1/me/nickname", body)
	var result: ChumGamesClient.Result = _to_result(resp)
	if result.ok:
		await flush_queue()
	return result


func get_profile() -> ChumGamesClient.Result:
	var resp: ChumGamesHttpResponse = await _authed_request("GET", "/v1/me", "")
	return _to_result(resp)


## LGPD: `DELETE /v1/me`. So depois de `200` com `deleted:true` limpa a sessao e a
## fila locais; qualquer falha mantem os dois para retentar. Com troca de conta no meio, saem so
## os itens do `uid` apagado e os sem dono, e a sessao so cai se ainda for desse `uid`.
func delete_my_data() -> ChumGamesClient.Result:
	# le `user://` antes de anotar o contador (sem rede).
	auth.restore_session()
	var epoch: int = auth.account_epoch
	var sent_uids: Array[String] = []
	var resp: ChumGamesHttpResponse = await _authed_request("DELETE", "/v1/me", "", 0, sent_uids)
	var result: ChumGamesClient.Result = _to_result(resp)
	if not result.ok:
		return result
	var confirmed: bool = result.data is Dictionary and (result.data as Dictionary).get("deleted", false) == true
	if not confirmed:
		result.ok = false
		result.error_code = CODE_INVALID_RESPONSE
		result.message = "resposta sem deleted:true"
		return result
	if auth.account_epoch == epoch:
		auth.clear_session()
		queue.clear()
	else:
		# o servidor apagou o `uid` do ultimo envio, nao a conta aberta agora.
		_forget_deleted_account(sent_uids.back())
	return result


func _forget_deleted_account(deleted_uid: String) -> void:
	for item: Dictionary in queue.items():
		var owner_uid: String = String(item["uid"])
		if owner_uid.is_empty() or owner_uid == deleted_uid:
			queue.remove(String(item["game_id"]), String(item["mode_id"]), owner_uid)
	if auth.uid == deleted_uid:
		auth.clear_session()


## Conta por e-mail: so delega ao Auth (que nunca lanca e nunca expoe e-mail/senha em erro).
func sign_up_email(email: String, password: String) -> ChumGamesAuth.AccountResult:
	return await auth.sign_up_email(email, password)


func sign_in_email(email: String, password: String) -> ChumGamesAuth.AccountResult:
	return await auth.sign_in_email(email, password)


## Limpa a sessao local (o proximo envio cria uma sessao anonima). A fila local fica.
func sign_out() -> void:
	auth.sign_out()


func send_password_reset(email: String) -> ChumGamesAuth.AccountResult:
	return await auth.send_password_reset(email)


func send_verification_email() -> ChumGamesAuth.AccountResult:
	return await auth.send_verification_email()


## E-mail verificado destrava os envios retidos por `EMAIL_NOT_VERIFIED`: o flush roda em seguida.
func refresh_account_state() -> ChumGamesAuth.AccountResult:
	var result: ChumGamesAuth.AccountResult = await auth.refresh_account_state()
	if result.ok and auth.email_verified:
		await flush_queue()
	return result


## Login Google por codigo: devolve so no fim (sucesso, erro ou `cancel_google_login`); o jogo mostra o
## codigo ao receber `google_code_ready`. Sem `web_base_url` na config: `NOT_CONFIGURED`.
func start_google_login() -> ChumGamesAuth.AccountResult:
	return await google_login().start()


## Login Google com o ID token e o nonce ja obtidos pelo jogo (sem navegador nem codigo).
func sign_in_with_google_token(id_token: String, nonce: String) -> ChumGamesAuth.AccountResult:
	return await google_login().sign_in_with_google_token(id_token, nonce)


func cancel_google_login() -> void:
	if _google != null:
		_google.cancel()


## Consulta a reserva do login por codigo ja (ex.: o jogador voltou do navegador); no-op sem login por codigo esperando.
func check_google_login_now() -> void:
	if _google != null:
		_google.check_now()


## Instancia do login Google (criada na 1a chamada; refeita se o Auth foi trocado).
func google_login() -> ChumGamesGoogleLogin:
	if _google == null or _google.auth != auth:
		_google = ChumGamesGoogleLogin.new(auth, http)
		_google.code_ready.connect(_on_google_code_ready)
		_google.check_started.connect(_on_google_check_started)
		_google.check_finished.connect(_on_google_check_finished)
	return _google


## Estado da conta sem token: `uid`, `email`, `provider`, `email_verified`,
## `is_real_account` e `is_authenticated`. Sem sessao carregada, tudo vazio/false.
func account() -> Dictionary:
	auth.restore_session()
	return {
		"uid": auth.uid,
		"email": auth.email,
		"provider": auth.provider,
		"email_verified": auth.email_verified,
		"is_real_account": auth.is_real_account,
		"is_authenticated": auth.is_authenticated,
	}


func _on_signed_in(uid: String) -> void:
	signed_in.emit(uid)
	flush_queue()


func _on_auth_failed(reason: String) -> void:
	auth_failed.emit(reason)


func _on_account_changed() -> void:
	account_changed.emit()


func _on_google_code_ready(display_code: String, url: String) -> void:
	google_code_ready.emit(display_code, url)


func _on_google_check_started() -> void:
	google_check_started.emit()


func _on_google_check_finished() -> void:
	google_check_finished.emit()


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
	return await _authed_request("POST", path, body, int(item["expires_at"]))


## Requisicao autenticada: `401` -> `handle_unauthorized` + exatamente 1 retry.
## Sem sessao (offline/auth falhou) devolve falha OFFLINE, sem chamar a API. Com `expires_at` vencido
## depois de uma espera, nao (re)envia e devolve `null`.
## Troca de conta (`auth.account_epoch`) desde o comeco: nao envia (falha `SESSION_CHANGED`, `status` 0)
## e, ja enviada, nao renova nem repete (devolve o proprio 401).
## `sent_uids` (saida) recebe o `uid` de cada envio, na ordem.
func _authed_request(
	method: String, path: String, body: String, expires_at: int = 0, sent_uids: Array[String] = []
) -> ChumGamesHttpResponse:
	# le `user://` antes de anotar o contador (sem rede).
	auth.restore_session()
	var epoch: int = auth.account_epoch
	var token: String = await auth.ensure_session()
	if auth.account_epoch != epoch:
		return _session_changed_failure()
	if token.is_empty():
		return _no_session_failure()
	if queue.is_expired(expires_at):
		return null
	sent_uids.append(auth.uid)
	var resp: ChumGamesHttpResponse = await _call(method, path, body, token)
	if resp.error == ChumGamesHttpResponse.ErrorKind.HTTP and resp.status == 401:
		# conferido no cliente: o token que o Auth devolve pode ser o de outra conta.
		if auth.account_epoch != epoch:
			return resp
		var fresh: String = await auth.handle_unauthorized()
		if fresh.is_empty() or auth.account_epoch != epoch:
			return resp
		if queue.is_expired(expires_at):
			return null
		sent_uids.append(auth.uid)
		resp = await _call(method, path, body, fresh)
	return resp


## Falha OFFLINE de "sem sessao" (unico ponto de verdade do flush e do `_authed_request`).
func _no_session_failure() -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.failure(
		ChumGamesHttpResponse.ErrorKind.OFFLINE, "sessao indisponivel: %s" % auth.last_error
	)


## Requisicao nao enviada porque a conta trocou durante a espera: transitoria (a fila mantem o item).
func _session_changed_failure() -> ChumGamesHttpResponse:
	var response: ChumGamesHttpResponse = ChumGamesHttpResponse.failure(
		ChumGamesHttpResponse.ErrorKind.OFFLINE, "conta trocada: requisicao nao enviada"
	)
	response.json = {"error": {"code": CODE_SESSION_CHANGED}}
	return response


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


func _item_key(item: Dictionary) -> Array:
	return [item["uid"], item["game_id"], item["mode_id"]]


## Primeiro item da fila fora de `skipped` (`{}` se nao ha).
func _next_pending(skipped: Dictionary) -> Dictionary:
	for item: Dictionary in queue.items():
		if not skipped.has(_item_key(item)):
			return item
	return {}


## Item da chave `(uid, game_id, mode_id)` com a validade dada (`{}` se nao ha).
func _queued_item(uid: String, game_id: String, mode_id: String, expires_at: int) -> Dictionary:
	for item: Dictionary in queue.items():
		if (
			item["uid"] == uid
			and item["game_id"] == game_id
			and item["mode_id"] == mode_id
			and item["expires_at"] == expires_at
		):
			return item
	return {}


## Guarda o resultado do envio de `sent` por chave e nas chamadas que ele representa. Chamada que ja tem
## resposta definitiva fica com ela: um item identico enviado depois e de outra chamada.
func _store_result(key: String, sent: Dictionary, result: ChumGamesClient.Result) -> void:
	_results[key] = result
	for pending: PendingSubmit in _pending:
		if pending.result != null and pending.result.state != SubmitState.QUEUED:
			continue
		if not pending.item.is_empty() and _represents(pending.item, sent):
			pending.result = result


## `same_item`, aceitando que o item sem dono tenha sido adotado antes do envio.
func _represents(queued: Dictionary, sent: Dictionary) -> bool:
	var probe: Dictionary = queued.duplicate()
	if String(probe["uid"]).is_empty():
		probe["uid"] = sent.get("uid", "")
	return ChumGamesQueue.same_item(probe, sent)


func _expired_result() -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = _local_error(CODE_EXPIRED, "validade do envio vencida")
	result.state = SubmitState.DROPPED
	return result


func _on_item_expired(item: Dictionary) -> void:
	var refused: bool = _refusing_entry
	_refusing_entry = false
	if not refused and not _in_flight.is_empty() and ChumGamesQueue.same_item(item, _in_flight):
		return
	score_dropped.emit(String(item["game_id"]), String(item["mode_id"]), CODE_EXPIRED)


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
