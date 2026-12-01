class_name ChumGamesHttpResponse
extends RefCounted
## Resultado unico de `ChumGamesHttp.request`. Nunca lanca: falha de rede,
## timeout e cancelamento viram `error` classificado.

enum ErrorKind { NONE, OFFLINE, TIMEOUT, CANCELLED, HTTP }

var ok: bool = false
var status: int = 0
var body_text: String = ""
## Corpo ja decodificado quando e JSON valido; null caso contrario.
var json: Variant = null
var error: ErrorKind = ErrorKind.NONE
var error_message: String = ""


## Resposta com status HTTP (2xx = ok; demais = ErrorKind.HTTP).
static func from_status(p_status: int, p_body_text: String) -> ChumGamesHttpResponse:
	var response: ChumGamesHttpResponse = ChumGamesHttpResponse.new()
	response.status = p_status
	response.body_text = p_body_text
	response.json = _parse_json(p_body_text)
	if p_status >= 200 and p_status < 300:
		response.ok = true
		response.error = ErrorKind.NONE
	else:
		response.ok = false
		response.error = ErrorKind.HTTP
		response.error_message = "HTTP %d" % p_status
	return response


## Falha sem resposta HTTP (OFFLINE, TIMEOUT ou CANCELLED).
static func failure(p_kind: ErrorKind, p_message: String = "") -> ChumGamesHttpResponse:
	var response: ChumGamesHttpResponse = ChumGamesHttpResponse.new()
	response.ok = false
	response.error = p_kind
	response.error_message = p_message
	return response


## Classifica o resultado cru do `HTTPRequest` (`result`, codigo, corpo).
static func from_transport(
	p_result: int, p_status: int, p_body: PackedByteArray
) -> ChumGamesHttpResponse:
	if p_result == HTTPRequest.RESULT_SUCCESS:
		return from_status(p_status, p_body.get_string_from_utf8())
	if p_result == HTTPRequest.RESULT_TIMEOUT:
		return failure(ErrorKind.TIMEOUT, "timeout")
	return failure(ErrorKind.OFFLINE, "sem conexao (HTTPRequest result %d)" % p_result)


static func _parse_json(text: String) -> Variant:
	if text.strip_edges().is_empty():
		return null
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return null
	return parser.data
