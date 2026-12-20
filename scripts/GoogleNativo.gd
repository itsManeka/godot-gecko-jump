class_name GoogleNativo
extends RefCounted

# f848 T9: ponte GDScript do plugin Android `GeckoGoogle` (Credential Manager). Sem autoload, sem cena. `disponivel()` =
# Android E singleton do plugin E client ID web configurado. `entrar()` gera um nonce (Crypto), chama o plugin e devolve
# um `Resultado` tipado. O plugin responde por sinal, possivelmente SINCRONO: a resposta e conferida antes do `await`.
# Uma chamada ao plugin por vez: a 2a `entrar()` com outra em andamento nao toca o plugin (ele emitiria `sign_in_failed`
# a todos os ouvintes e derrubaria a 1a) e devolve `LOGIN_IN_PROGRESS`. Token, nonce e e-mail nunca vao para log, aviso
# nem variavel de instancia depois do retorno.

signal _respondeu

const NOME_PLUGIN := "GeckoGoogle"
const BYTES_NONCE := 32
const CODIGO_CANCELADO := "cancelled"
const CODIGO_NAO_SUPORTADO := "unsupported"
const CODIGO_DESCONHECIDO := "unknown"
const CODIGO_EM_ANDAMENTO := "LOGIN_IN_PROGRESS"
const CODIGOS_PLUGIN: Array[String] = ["cancelled", "no_credential", "unsupported", "network", "unknown"]

# Seams de teste (invalido = o de producao).
# Callable() -> bool: a plataforma e Android; invalido = `OS.get_name() == "Android"`.
var fonte_android: Callable = Callable()
# Callable() -> Object (null = sem plugin); invalido = o singleton `GeckoGoogle` da engine, se existir.
var fonte_singleton: Callable = Callable()
# Callable() -> String; invalido = `RankingConfigJogo.google_web_client_id_de()`.
var fonte_client_id: Callable = Callable()
# Callable(quantidade: int) -> PackedByteArray; invalido = `Crypto.generate_random_bytes`.
var fonte_bytes: Callable = Callable()

var _em_andamento: bool = false
# A tentativa corrente foi abandonada (`abandonar`): a trava so solta quando o plugin responder, e a resposta e descartada.
var _abandonada: bool = false
var _plugin_ativo: Object = null
# [ok: bool, id_token_ou_codigo: String] da resposta ainda nao consumida; vazio = sem resposta.
var _resposta: Array = []


# Desfecho de `entrar()`: `ok` com `id_token` e `nonce`; senao `codigo` (os do plugin ou `LOGIN_IN_PROGRESS`).
class Resultado:
	extends RefCounted
	var ok: bool = false
	var codigo: String = ""
	var id_token: String = ""
	var nonce: String = ""

	static func sucesso(token: String, nonce_usado: String) -> Resultado:
		var r := Resultado.new()
		r.ok = true
		r.id_token = token
		r.nonce = nonce_usado
		return r

	static func falha(codigo_erro: String) -> Resultado:
		var r := Resultado.new()
		r.codigo = codigo_erro
		return r


func disponivel() -> bool:
	return _android() and _singleton() != null and not _client_id().is_empty()


# Ha uma chamada ao plugin em andamento (inclusive a abandonada, que ainda espera o plugin responder).
func em_andamento() -> bool:
	return _em_andamento


func entrar() -> Resultado:
	if _em_andamento:
		return Resultado.falha(CODIGO_EM_ANDAMENTO)
	if not disponivel():
		return Resultado.falha(CODIGO_NAO_SUPORTADO)
	var plugin: Object = _singleton()
	var client_id: String = _client_id()
	var nonce: String = _gerar_nonce()
	_em_andamento = true
	_abandonada = false
	_resposta = []
	_plugin_ativo = plugin
	plugin.connect("sign_in_success", _on_sucesso)
	plugin.connect("sign_in_failed", _on_falha)
	plugin.call("signIn", client_id, nonce)
	if _resposta.is_empty() and not _abandonada:
		await _respondeu
	if _abandonada:
		return Resultado.falha(CODIGO_CANCELADO)
	var resposta: Array = _resposta
	_resposta = []
	_encerrar()
	if resposta.size() == 2 and bool(resposta[0]) and not str(resposta[1]).is_empty():
		return Resultado.sucesso(str(resposta[1]), nonce)
	if resposta.size() == 2 and not bool(resposta[0]):
		return Resultado.falha(codigo_de_erro(resposta[1]))
	return Resultado.falha(CODIGO_DESCONHECIDO)


# O jogador cancelou do lado do jogo: a `entrar()` pendente volta como cancelada na hora, mas a trava so solta quando o
# plugin responder; o token que chegar depois e descartado.
func abandonar() -> void:
	if not _em_andamento or _abandonada:
		return
	_abandonada = true
	_respondeu.emit()


# Codigo tipado do plugin; qualquer outro valor vira `unknown`.
static func codigo_de_erro(codigo: Variant) -> String:
	var texto: String = str(codigo)
	return texto if CODIGOS_PLUGIN.has(texto) else CODIGO_DESCONHECIDO


func _on_sucesso(id_token: String) -> void:
	_receber([true, id_token])


func _on_falha(codigo: String) -> void:
	_receber([false, codigo])


func _receber(resposta: Array) -> void:
	if _abandonada:
		_encerrar()
		return
	_resposta = resposta
	_respondeu.emit()


func _encerrar() -> void:
	if is_instance_valid(_plugin_ativo):
		if _plugin_ativo.is_connected("sign_in_success", _on_sucesso):
			_plugin_ativo.disconnect("sign_in_success", _on_sucesso)
		if _plugin_ativo.is_connected("sign_in_failed", _on_falha):
			_plugin_ativo.disconnect("sign_in_failed", _on_falha)
	_plugin_ativo = null
	_em_andamento = false
	_abandonada = false


func _android() -> bool:
	if fonte_android.is_valid():
		return bool(fonte_android.call())
	return OS.get_name() == "Android"


func _singleton() -> Object:
	if fonte_singleton.is_valid():
		return fonte_singleton.call()
	if Engine.has_singleton(NOME_PLUGIN):
		return Engine.get_singleton(NOME_PLUGIN)
	return null


func _client_id() -> String:
	if fonte_client_id.is_valid():
		return str(fonte_client_id.call()).strip_edges()
	return RankingConfigJogo.google_web_client_id_de()


func _gerar_nonce() -> String:
	var bytes: PackedByteArray
	if fonte_bytes.is_valid():
		bytes = fonte_bytes.call(BYTES_NONCE)
	else:
		bytes = Crypto.new().generate_random_bytes(BYTES_NONCE)
	return bytes.hex_encode()
