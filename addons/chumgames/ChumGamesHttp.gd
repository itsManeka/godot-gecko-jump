class_name ChumGamesHttp
extends Node
## Transporte HTTP do addon. Contrato unico:
##   `var resp: ChumGamesHttpResponse = await http.request(method, url, headers, body)`
##
## Substituivel por injecao: um duplo de teste sobrescreve `request` (ou so
## `_transport`, mantendo a classificacao) sem tocar em `HTTPRequest`.

const DEFAULT_TIMEOUT_SECONDS: float = 10.0
## Teto do corpo de resposta (1 MiB): resposta maior falha em vez de encher a memoria.
const MAX_BODY_BYTES: int = 1048576
## Teto de um quadro no prazo: quadro longo e tempo congelado (aba oculta), em que a resposta nao foi lida.
const MAX_STEP_SECONDS: float = 0.25
## Quadro acima disto conta como congelado. A engine ja corta o `delta` do quadro que segue um congelamento
## (`max_physics_steps_per_frame` passos de fisica: 0,133 a 0,15 s no padrao), entao o limite fica abaixo do corte.
const FROZEN_FRAME_SECONDS: float = 0.1

## Usado so para o timeout; opcional (sem Config vale o padrao).
var config: ChumGamesConfig = null

var _pending: Array[PendingCall] = []


## Chamada em voo: o sinal `done` devolve o resultado cru do transporte.
class PendingCall:
	extends RefCounted
	signal done(raw: Dictionary)
	var http: HTTPRequest = null
	var finished: bool = false
	var released: bool = false
	## Prazo lido no inicio do pedido e tempo ja contado contra ele.
	var timeout_seconds: float = 0.0
	var elapsed_seconds: float = 0.0
	## A folga para ler a resposta depois de um congelamento e dada uma unica vez.
	var froze_near_deadline: bool = false

	func complete(raw: Dictionary) -> void:
		if finished:
			return
		finished = true
		done.emit(raw)


## Processa com a arvore pausada: o jogo pode pausar enquanto o addon fala com a rede, e um
## `HTTPRequest` pausado nao termina (nem o prazo, contado em `_process`, avancaria).
func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	cancel()


## Conta o prazo de cada pedido; o `timeout` do `HTTPRequest` venceria na volta de um
## congelamento e descartaria a resposta ja recebida. Este no processa antes dos filhos:
## quadro congelado perto do prazo deixa `MAX_STEP_SECONDS` para o `HTTPRequest` ler.
func _process(delta: float) -> void:
	var step: float = minf(delta, MAX_STEP_SECONDS)
	# Copia: `complete` retoma a corrotina, que apaga o pedido de `_pending`.
	for pending: PendingCall in _pending.duplicate():
		if pending.finished:
			continue
		pending.elapsed_seconds += step
		var grace_start: float = pending.timeout_seconds - MAX_STEP_SECONDS
		if (
			delta > FROZEN_FRAME_SECONDS
			and not pending.froze_near_deadline
			and pending.elapsed_seconds > grace_start
		):
			pending.froze_near_deadline = true
			pending.elapsed_seconds = grace_start
		if pending.elapsed_seconds >= pending.timeout_seconds:
			_release(pending)
			pending.complete(
				{"result": HTTPRequest.RESULT_TIMEOUT, "status": 0, "body": PackedByteArray()}
			)


## Executa a requisicao; nunca lanca nem bloqueia alem do timeout.
func request(
	method: String, url: String, headers: PackedStringArray, body: String
) -> ChumGamesHttpResponse:
	var raw: Dictionary = await _transport(method, url, headers, body)
	var cancelled: bool = raw.get("cancelled", false)
	if cancelled:
		return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.CANCELLED, "cancelado")
	var invalid_reason: String = raw.get("invalid", "")
	if not invalid_reason.is_empty():
		return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, invalid_reason)
	var result: int = raw.get("result", HTTPRequest.RESULT_CANT_CONNECT)
	var status: int = raw.get("status", 0)
	var response_body: PackedByteArray = raw.get("body", PackedByteArray())
	return ChumGamesHttpResponse.from_transport(result, status, response_body)


## Cancela todas as chamadas pendentes: cada uma retorna CANCELLED e nenhum
## `HTTPRequest` filho fica na arvore.
func cancel() -> void:
	for pending: PendingCall in _pending.duplicate():
		_release(pending)
		pending.complete({"cancelled": true})
	_pending.clear()


func pending_count() -> int:
	return _pending.size()


## Unica funcao de transporte real (sobre `HTTPRequest`). Devolve
## `{result, status, body}`, `{cancelled}` ou `{invalid}`.
func _transport(
	method: String, url: String, headers: PackedStringArray, body: String
) -> Dictionary:
	var method_id: int = _method_from_string(method)
	if method_id < 0:
		return {"invalid": "metodo HTTP invalido: %s" % method}
	if not is_inside_tree():
		push_warning("ChumGamesHttp fora da arvore: requisicao nao enviada")
		return {"invalid": "ChumGamesHttp fora da arvore"}
	var http: HTTPRequest = _new_http_request()
	add_child(http)
	var pending: PendingCall = PendingCall.new()
	pending.http = http
	pending.timeout_seconds = _timeout_seconds()
	_pending.append(pending)
	http.request_completed.connect(_on_request_completed.bind(pending))
	var err: Error = http.request(url, headers, method_id as HTTPClient.Method, body)
	if err != OK:
		_release(pending)
		_pending.erase(pending)
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "status": 0, "body": PackedByteArray()}
	var raw: Dictionary = await pending.done
	_release(pending)
	_pending.erase(pending)
	return raw


## Cria o `HTTPRequest` com teto de corpo e sem timeout proprio (ainda fora da arvore).
func _new_http_request() -> HTTPRequest:
	var http: HTTPRequest = HTTPRequest.new()
	http.timeout = 0.0
	http.body_size_limit = MAX_BODY_BYTES
	http.accept_gzip = _accept_gzip_for(OS.has_feature("web"))
	return http


## Gzip fica desligado no web: o navegador ja descomprime o corpo e o `HTTPRequest`
## falha com result 8 (`RESULT_BODY_DECOMPRESS_FAILED`) ao tentar descomprimir de novo.
## Nativo mantem o gzip. Funcao estatica: o teste exercita o ramo web com `is_web = true`.
static func _accept_gzip_for(is_web: bool) -> bool:
	return not is_web


func _on_request_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	response_body: PackedByteArray,
	pending: PendingCall
) -> void:
	pending.complete({"result": result, "status": response_code, "body": response_body})


func _release(pending: PendingCall) -> void:
	if pending.released:
		return
	pending.released = true
	var http: HTTPRequest = pending.http
	pending.http = null
	if http == null or not is_instance_valid(http):
		return
	if http.request_completed.is_connected(_on_request_completed.bind(pending)):
		http.request_completed.disconnect(_on_request_completed.bind(pending))
	http.cancel_request()
	if http.get_parent() == self:
		remove_child(http)
	http.queue_free()


func _timeout_seconds() -> float:
	if config != null and config.timeout_seconds > 0.0:
		return config.timeout_seconds
	return DEFAULT_TIMEOUT_SECONDS


func _method_from_string(method: String) -> int:
	match method.to_upper():
		"GET":
			return HTTPClient.METHOD_GET
		"POST":
			return HTTPClient.METHOD_POST
		"PUT":
			return HTTPClient.METHOD_PUT
		"PATCH":
			return HTTPClient.METHOD_PATCH
		"DELETE":
			return HTTPClient.METHOD_DELETE
	return -1
