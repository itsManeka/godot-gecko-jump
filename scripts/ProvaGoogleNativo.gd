class_name ProvaGoogleNativo
extends Control

# f848 T2: harness SO DEBUG da prova da ponte Google nativa (T4 em aparelho). Descartavel: sai na T13.
# Gera um nonce (Crypto), chama o plugin `GeckoGoogle` e, com o ID token, chama `accounts:signInWithIdp` direto sobre a
# sessao anonima do addon. Mostra na tela SO: uid antes/depois (6 primeiros caracteres), "mesmo uid: sim/nao", o codigo do
# servidor e o codigo tipado do plugin. Nunca mostra, imprime nem grava token, nonce nem e-mail; nao grava a sessao nova.
# Acesso: `registrar(pai)` poe um botao so em build debug COM o singleton do plugin (no PC, na web e no GUT nada aparece).

signal _plugin_respondeu

const CAMINHO_CONFIG := "res://ranking_local.cfg"
const SECAO := "ranking"
const CHAVE_CLIENT_ID := "google_web_client_id"
const NOME_PLUGIN := "GeckoGoogle"
const CENA := "res://scenes/ProvaGoogleNativo.tscn"
const CODIGOS_PLUGIN: Array[String] = ["cancelled", "no_credential", "unsupported", "network", "unknown"]
const CODIGO_DESCONHECIDO := "unknown"
const CODIGO_JA_LIGADO := "FEDERATED_USER_ID_ALREADY_LINKED"
const TAMANHO_UID := 6
const BYTES_NONCE := 32
const TAMANHO_MAX_CODIGO := 60
const ALTURA_BOTAO := 56.0
const CAMADA_REGISTRO := 100

# Seams de teste (null/invalido = o de producao).
var plugin: Object = null
# `ChumGamesAuth` (ensure_session, uid, config); null = `ChumGames.client.auth`.
var auth: Object = null
# Transporte com `request(method, url, headers, body)`; null = um `ChumGamesHttp` proprio.
var http: Object = null
var fonte_client_id: Callable = Callable()
var fonte_bytes: Callable = Callable()

var _estado: Dictionary = {}
var _em_andamento: bool = false
var _resposta: Array = []

@onready var _texto: Label = $Coluna/Texto
@onready var _entrar: Button = $Coluna/Entrar
@onready var _fechar: Button = $Coluna/Fechar


func _ready() -> void:
	_entrar.pressed.connect(entrar)
	_fechar.pressed.connect(_voltar_ao_jogo)
	_texto.text = "Prova da ponte Google\ntoque em Entrar com Google"


# Botao de acesso por cima do menu: so debug + singleton do plugin; senao nao cria nada e devolve null.
static func registrar(
	pai: Node, debug: bool = OS.is_debug_build(), singleton: bool = Engine.has_singleton(NOME_PLUGIN)
) -> Button:
	if pai == null or not debug or not singleton:
		return null
	var camada := CanvasLayer.new()
	camada.layer = CAMADA_REGISTRO
	var botao := Button.new()
	botao.text = "Prova Google"
	botao.custom_minimum_size = Vector2(140.0, ALTURA_BOTAO)
	botao.position = Vector2(4.0, 4.0)
	# Cena propria, e nao por cima do menu: o `_input` da Stage receberia o mesmo toque.
	botao.pressed.connect(func() -> void: pai.get_tree().change_scene_to_file(CENA))
	camada.add_child(botao)
	pai.add_child(camada)
	return botao


func _voltar_ao_jogo() -> void:
	get_tree().change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))


# ---- decisoes puras (testadas) ----


# uid vazio nunca conta como igual (sem sessao nao ha o que comparar); compara o uid inteiro.
static func mesmo_uid(antes: String, depois: String) -> bool:
	return not antes.is_empty() and not depois.is_empty() and antes == depois


# Codigo tipado do plugin como aparece na tela; qualquer outro valor vira `unknown`.
static func codigo_de_erro(codigo: Variant) -> String:
	var texto: String = str(codigo)
	return texto if CODIGOS_PLUGIN.has(texto) else CODIGO_DESCONHECIDO


static func uid_curto(uid: String) -> String:
	return "-" if uid.is_empty() else uid.substr(0, TAMANHO_UID)


static func gerar_nonce(bytes: PackedByteArray) -> String:
	return bytes.hex_encode()


static func montar_post_body(id_token: String, nonce: String) -> String:
	return "id_token=%s&providerId=google.com&nonce=%s" % [id_token.uri_encode(), nonce.uri_encode()]


# `error.message` (erro) ou `errorMessage` do topo (200 com recusa), so a parte antes de " : " e so letras, digitos e `_`.
static func codigo_do_servidor(json: Variant) -> String:
	if not (json is Dictionary):
		return ""
	var corpo: Dictionary = json
	var erro: Variant = corpo.get("error", {})
	if erro is Dictionary:
		var mensagem: String = _limpar((erro as Dictionary).get("message", ""))
		if not mensagem.is_empty():
			return mensagem
	return _limpar(corpo.get("errorMessage", ""))


static func ler_client_id(caminho: String = CAMINHO_CONFIG) -> String:
	if not FileAccess.file_exists(caminho):
		return ""
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return ""
	return str(cfg.get_value(SECAO, CHAVE_CLIENT_ID, "")).strip_edges()


# Texto da tela a partir do estado: so uids curtos e codigos; nunca token, nonce nem e-mail.
static func montar_texto(estado: Dictionary) -> String:
	var antes: String = str(estado.get("uid_antes", ""))
	var depois: String = str(estado.get("uid_depois", ""))
	var linhas: PackedStringArray = PackedStringArray()
	if estado.has("aviso"):
		linhas.append(str(estado["aviso"]))
	linhas.append("uid antes: %s" % uid_curto(antes))
	linhas.append("uid depois: %s" % uid_curto(depois))
	linhas.append("mesmo uid: %s" % ("sim" if mesmo_uid(antes, depois) else "nao"))
	if estado.has("servidor"):
		linhas.append("servidor: %s" % str(estado["servidor"]))
	if estado.has("conta_existente"):
		linhas.append("conta ja existente: %s" % uid_curto(str(estado["conta_existente"])))
	if estado.has("erro"):
		linhas.append("erro: %s" % str(estado["erro"]))
	return "\n".join(linhas)


static func _limpar(bruto: Variant) -> String:
	var texto: String = str(bruto).split(" : ")[0].strip_edges()
	var saida: String = ""
	for i: int in range(texto.length()):
		var c: String = texto[i]
		if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_":
			saida += c
	return saida.substr(0, TAMANHO_MAX_CODIGO)


# ---- fluxo ----


func entrar() -> void:
	if _em_andamento:
		return
	_em_andamento = true
	_estado = {}
	if _entrar != null:
		_entrar.disabled = true
	_mostrar("aguardando o Google...")
	await _executar()
	_em_andamento = false
	if is_instance_valid(_entrar):
		_entrar.disabled = false
	_mostrar(montar_texto(_estado))


# Texto atual da tela (so o que o jogador/dono ve).
func texto_da_tela() -> String:
	return _texto.text if _texto != null else ""


func _mostrar(texto: String) -> void:
	if _texto != null:
		_texto.text = texto


func _executar() -> void:
	var client_id: String = fonte_client_id.call() if fonte_client_id.is_valid() else ler_client_id()
	if client_id.is_empty():
		_estado["aviso"] = "sem client ID"
		return
	var singleton: Object = plugin if plugin != null else _singleton_do_plugin()
	if singleton == null:
		_estado["aviso"] = "plugin ausente"
		return
	var conta: Object = auth if auth != null else _auth_do_addon()
	if conta == null:
		_estado["aviso"] = "ranking desligado"
		return
	var token_sessao: String = await conta.ensure_session()
	if token_sessao.is_empty():
		_estado["aviso"] = "sem sessao"
		return
	_estado["uid_antes"] = str(conta.uid)
	var bytes: PackedByteArray = fonte_bytes.call() if fonte_bytes.is_valid() else Crypto.new().generate_random_bytes(BYTES_NONCE)
	var nonce: String = gerar_nonce(bytes)
	var retorno: Array = await _pedir_token(singleton, client_id, nonce)
	if not bool(retorno[0]):
		_estado["erro"] = codigo_de_erro(retorno[1])
		return
	var id_token: String = str(retorno[1])
	var primeira: Object = await _entrar_com_idp(conta, id_token, nonce, token_sessao)
	var codigo: String = codigo_do_servidor(primeira.json)
	var uid_depois: String = ""
	if primeira.ok and codigo.is_empty():
		uid_depois = _local_id(primeira.json)
		_estado["servidor"] = "OK"
	else:
		_estado["servidor"] = codigo if not codigo.is_empty() else "HTTP_%d" % int(primeira.status)
	if codigo == CODIGO_JA_LIGADO:
		var segunda: Object = await _entrar_com_idp(conta, id_token, nonce, "")
		if segunda.ok and codigo_do_servidor(segunda.json).is_empty():
			uid_depois = _local_id(segunda.json)
			_estado["conta_existente"] = uid_depois
	_estado["uid_depois"] = uid_depois


# Espera `sign_in_success`/`sign_in_failed` (sincrono ou depois): [true, id_token] ou [false, codigo].
func _pedir_token(singleton: Object, client_id: String, nonce: String) -> Array:
	_resposta = []
	singleton.connect("sign_in_success", _on_plugin_sucesso)
	singleton.connect("sign_in_failed", _on_plugin_falha)
	singleton.signIn(client_id, nonce)
	if _resposta.is_empty():
		await _plugin_respondeu
	if singleton.is_connected("sign_in_success", _on_plugin_sucesso):
		singleton.disconnect("sign_in_success", _on_plugin_sucesso)
	if singleton.is_connected("sign_in_failed", _on_plugin_falha):
		singleton.disconnect("sign_in_failed", _on_plugin_falha)
	return _resposta


func _on_plugin_sucesso(id_token: String) -> void:
	_resposta = [true, id_token]
	_plugin_respondeu.emit()


func _on_plugin_falha(codigo: String) -> void:
	_resposta = [false, codigo]
	_plugin_respondeu.emit()


# `signInWithIdp`; `idToken` da sessao so na 1a chamada (a 2a, sem ele, entra na conta que ja tem o Google).
func _entrar_com_idp(conta: Object, id_token: String, nonce: String, token_sessao: String) -> Object:
	var config: Object = conta.config
	var carga: Dictionary = {
		"requestUri": "http://localhost",
		"postBody": montar_post_body(id_token, nonce),
		"returnSecureToken": true,
		"returnIdpCredential": true,
	}
	if not token_sessao.is_empty():
		carga["idToken"] = token_sessao
	var url: String = (
		"%s/accounts:signInWithIdp?key=%s"
		% [str(config.identity_toolkit_url).strip_edges(), str(config.firebase_api_key).uri_encode()]
	)
	var cabecalhos: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	return await _transporte(config).request("POST", url, cabecalhos, JSON.stringify(carga))


func _transporte(config: Object) -> Object:
	if http == null:
		var proprio := ChumGamesHttp.new()
		proprio.config = config as ChumGamesConfig
		add_child(proprio)
		http = proprio
	return http


func _local_id(json: Variant) -> String:
	if json is Dictionary:
		return str((json as Dictionary).get("localId", ""))
	return ""


func _singleton_do_plugin() -> Object:
	if Engine.has_singleton(NOME_PLUGIN):
		return Engine.get_singleton(NOME_PLUGIN)
	return null


func _auth_do_addon() -> Object:
	if ChumGames.client == null:
		return null
	return ChumGames.client.auth
