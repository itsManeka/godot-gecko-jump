extends GutTest

# f848 T2: harness debug da prova da ponte Google nativa. Plugin, transporte e sessao sao falsos (seams da cena).

const CENA := "res://scenes/ProvaGoogleNativo.tscn"
const FONTE := "res://scripts/ProvaGoogleNativo.gd"
const CAMINHO_CFG := "user://prova_google_teste.cfg"
const TOKEN := "TOKEN-SENTINELA-123"
const EMAIL := "sentinela@exemplo.test"
const REFRESH := "REFRESH-SENTINELA-456"
const UID_ANTES := "abcdef1111"


class PluginFalso:
	extends RefCounted
	signal sign_in_success(id_token: String)
	signal sign_in_failed(code: String)
	var token: String = ""
	var codigo_falha: String = ""
	var chamadas: Array = []

	func signIn(client_id: String, nonce: String) -> void:
		chamadas.append([client_id, nonce])
		if codigo_falha.is_empty():
			sign_in_success.emit(token)
		else:
			sign_in_failed.emit(codigo_falha)


class HttpFalso:
	extends RefCounted
	var respostas: Array = []
	var pedidos: Array = []

	func request(method: String, url: String, _cabecalhos: PackedStringArray, corpo: String) -> ChumGamesHttpResponse:
		pedidos.append({"method": method, "url": url, "corpo": corpo})
		return respostas.pop_front()


class AuthFalso:
	extends RefCounted
	var uid: String = ""
	var config: ChumGamesConfig = null

	func ensure_session() -> String:
		return "sessao-anonima-sentinela"


var _plugin: PluginFalso
var _http: HttpFalso
var _auth: AuthFalso


func before_each() -> void:
	_plugin = PluginFalso.new()
	_plugin.token = TOKEN
	_http = HttpFalso.new()
	_auth = AuthFalso.new()
	_auth.uid = UID_ANTES
	_auth.config = ChumGamesConfig.for_dev("https://chumgames-dev.web.app/api", "chave-falsa", "gecko-jump")


func after_each() -> void:
	if FileAccess.file_exists(CAMINHO_CFG):
		DirAccess.remove_absolute(CAMINHO_CFG)


func _bytes_fixos() -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	for i: int in range(ProvaGoogleNativo.BYTES_NONCE):
		bytes.append(0xA0 + (i % 16))
	return bytes


func _prova(client_id: String = "client-id-falso") -> ProvaGoogleNativo:
	var prova: ProvaGoogleNativo = (load(CENA) as PackedScene).instantiate()
	prova.plugin = _plugin
	prova.auth = _auth
	prova.http = _http
	prova.fonte_client_id = func() -> String: return client_id
	prova.fonte_bytes = func() -> PackedByteArray: return _bytes_fixos()
	add_child_autofree(prova)
	return prova


func _resposta(status: int, corpo: Dictionary) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_transport(
		HTTPRequest.RESULT_SUCCESS, status, JSON.stringify(corpo).to_utf8_buffer()
	)


func _sucesso(local_id: String) -> ChumGamesHttpResponse:
	return _resposta(200, {"localId": local_id, "idToken": TOKEN, "refreshToken": REFRESH, "email": EMAIL})


func _nonce_fixo() -> String:
	return ProvaGoogleNativo.gerar_nonce(_bytes_fixos())


# ---- C2203 ----


func test_c2203_decisao_uid_igual_ou_diferente() -> void:
	assert_true(ProvaGoogleNativo.mesmo_uid("abc", "abc"), "uid igual deve ser sim")
	assert_false(ProvaGoogleNativo.mesmo_uid("abc", "abd"), "uid diferente deve ser nao")
	assert_false(ProvaGoogleNativo.mesmo_uid("", ""), "uid vazio nao conta como igual")
	assert_false(ProvaGoogleNativo.mesmo_uid("abc", ""), "depois vazio nao conta como igual")
	assert_false(ProvaGoogleNativo.mesmo_uid("", "abc"), "antes vazio nao conta como igual")
	# Mesmo prefixo de 6 caracteres: a comparacao usa o uid inteiro, a tela so mostra o prefixo.
	assert_false(ProvaGoogleNativo.mesmo_uid("abcdef1", "abcdef2"), "prefixo igual com uid diferente deve ser nao")

	_http.respostas = [_sucesso(UID_ANTES)]
	var igual: ProvaGoogleNativo = _prova()
	await igual.entrar()
	assert_string_contains(igual.texto_da_tela(), "mesmo uid: sim", "uid antes == depois deve mostrar sim")

	_http.respostas = [_sucesso("abcdef2222")]
	var diferente: ProvaGoogleNativo = _prova()
	await diferente.entrar()
	assert_string_contains(diferente.texto_da_tela(), "mesmo uid: nao", "uid depois diferente deve mostrar nao")
	assert_string_contains(diferente.texto_da_tela(), "uid antes: abcdef", "uid antes aparece so com 6 caracteres")
	assert_false(diferente.texto_da_tela().contains(UID_ANTES), "uid inteiro nao vai para a tela")


func test_uid_depois_vazio_mostra_nao() -> void:
	_http.respostas = [_resposta(200, {"outro": "campo"})]
	var prova: ProvaGoogleNativo = _prova()
	await prova.entrar()
	assert_string_contains(prova.texto_da_tela(), "mesmo uid: nao", "sem localId o uid depois e vazio e nao conta como igual")


# ---- C2204 ----


func test_c2204_erro_tipado_do_plugin_aparece_como_o_proprio_codigo() -> void:
	for codigo: String in ["cancelled", "no_credential", "unsupported", "network", "unknown"]:
		_plugin.codigo_falha = codigo
		var prova: ProvaGoogleNativo = _prova()
		await prova.entrar()
		assert_string_contains(prova.texto_da_tela(), "erro: %s" % codigo, "o codigo %s deve aparecer como esta" % codigo)
		assert_eq(ProvaGoogleNativo.codigo_de_erro(codigo), codigo, "codigo_de_erro(%s)" % codigo)
	_plugin.codigo_falha = "codigo_que_nao_existe"
	var desconhecido: ProvaGoogleNativo = _prova()
	await desconhecido.entrar()
	assert_string_contains(desconhecido.texto_da_tela(), "erro: unknown", "codigo desconhecido deve virar unknown")
	assert_false(desconhecido.texto_da_tela().contains("codigo_que_nao_existe"), "codigo desconhecido nao vai para a tela")
	assert_eq(_http.pedidos.size(), 0, "falha do plugin nao chama o servidor")


# ---- C2205 ----


func test_c2205_tela_e_saida_nunca_contem_token_nonce_nem_email() -> void:
	_http.respostas = [_sucesso("abcdef2222")]
	var sucesso: ProvaGoogleNativo = _prova()
	await sucesso.entrar()
	var nonce: String = _nonce_fixo()
	var textos: Array[String] = [sucesso.texto_da_tela()]

	_http.respostas = [
		_resposta(400, {"error": {"message": "INVALID_IDP_RESPONSE : %s %s" % [TOKEN, EMAIL]}})
	]
	var recusado: ProvaGoogleNativo = _prova()
	await recusado.entrar()
	textos.append(recusado.texto_da_tela())

	_plugin.codigo_falha = "network"
	var falha: ProvaGoogleNativo = _prova()
	await falha.entrar()
	textos.append(falha.texto_da_tela())

	for texto: String in textos:
		assert_false(texto.contains(TOKEN), "o ID token nao pode aparecer na tela")
		assert_false(texto.contains(nonce), "o nonce nao pode aparecer na tela")
		assert_false(texto.contains(EMAIL), "o e-mail nao pode aparecer na tela")
		assert_false(texto.contains(REFRESH), "o refresh token nao pode aparecer na tela")
	var estado: String = ProvaGoogleNativo.montar_texto(
		{"uid_antes": UID_ANTES, "uid_depois": "xyz", "servidor": "OK", "erro": "network", "aviso": "sem client ID"}
	)
	assert_false(estado.contains(TOKEN) or estado.contains(nonce) or estado.contains(EMAIL), "montar_texto so tem uids curtos e codigos")
	var fonte: String = FileAccess.get_file_as_string(FONTE)
	for proibido: String in ["print(", "printerr(", "push_warning(", "push_error(", "printraw("]:
		assert_false(fonte.contains(proibido), "o harness nao imprime nada (%s)" % proibido)


# ---- fluxo ----


func test_nonce_igual_no_plugin_e_no_post_body_e_sessao_nao_gravada() -> void:
	_http.respostas = [_sucesso("abcdef2222")]
	var prova: ProvaGoogleNativo = _prova()
	await prova.entrar()
	var nonce: String = _nonce_fixo()
	assert_eq(nonce.length(), ProvaGoogleNativo.BYTES_NONCE * 2, "32 bytes em hex")
	assert_eq(_plugin.chamadas.size(), 1, "uma chamada ao plugin")
	assert_eq(_plugin.chamadas[0][0], "client-id-falso", "o client ID vai ao plugin")
	assert_eq(_plugin.chamadas[0][1], nonce, "o nonce vai em claro ao plugin")
	assert_eq(_http.pedidos.size(), 1, "uma chamada a signInWithIdp")
	var pedido: Dictionary = _http.pedidos[0]
	assert_true(String(pedido["url"]).contains("/accounts:signInWithIdp?key=chave-falsa"), "endpoint do Identity Toolkit")
	var carga: Dictionary = JSON.parse_string(pedido["corpo"])
	assert_eq(carga["postBody"], "id_token=%s&providerId=google.com&nonce=%s" % [TOKEN, nonce], "mesmo nonce em claro no postBody")
	assert_eq(carga["idToken"], "sessao-anonima-sentinela", "a 1a chamada leva o idToken da sessao atual")
	assert_true(carga["returnSecureToken"] == true and carga["returnIdpCredential"] == true, "pede token e credencial")
	assert_string_contains(prova.texto_da_tela(), "servidor: OK", "200 sem recusa")


func test_google_ja_ligado_faz_segunda_chamada_sem_id_token() -> void:
	_http.respostas = [
		_resposta(400, {"error": {"message": "FEDERATED_USER_ID_ALREADY_LINKED : detalhe"}}),
		_sucesso("zzzzzz9999"),
	]
	var prova: ProvaGoogleNativo = _prova()
	await prova.entrar()
	assert_eq(_http.pedidos.size(), 2, "segunda chamada para separar nonce recusado de Google ja ligado")
	assert_false(JSON.parse_string(_http.pedidos[1]["corpo"]).has("idToken"), "a 2a chamada vai sem idToken")
	var texto: String = prova.texto_da_tela()
	assert_string_contains(texto, "servidor: FEDERATED_USER_ID_ALREADY_LINKED", "codigo do servidor (so antes de ' : ')")
	assert_string_contains(texto, "conta ja existente: zzzzzz", "uid da conta que ja tem o Google")
	assert_string_contains(texto, "mesmo uid: nao", "outra conta")


func test_codigo_do_servidor_de_erro_de_200_e_vazio() -> void:
	assert_eq(ProvaGoogleNativo.codigo_do_servidor({"error": {"message": "INVALID_IDP_RESPONSE : x"}}), "INVALID_IDP_RESPONSE", "error.message")
	assert_eq(ProvaGoogleNativo.codigo_do_servidor({"errorMessage": "EMAIL_EXISTS"}), "EMAIL_EXISTS", "errorMessage de um 200")
	assert_eq(ProvaGoogleNativo.codigo_do_servidor({"localId": "a"}), "", "sucesso sem codigo")
	assert_eq(ProvaGoogleNativo.codigo_do_servidor("lixo"), "", "corpo que nao e objeto")
	assert_eq(ProvaGoogleNativo.codigo_do_servidor(null), "", "corpo nulo")


func test_sem_client_id_mostra_aviso_e_nao_chama_nada() -> void:
	var prova: ProvaGoogleNativo = _prova("")
	await prova.entrar()
	assert_string_contains(prova.texto_da_tela(), "sem client ID", "client ID ausente")
	assert_eq(_plugin.chamadas.size(), 0, "sem client ID o plugin nao e chamado")
	assert_eq(_http.pedidos.size(), 0, "sem client ID o servidor nao e chamado")


func test_ler_client_id_do_cfg_local() -> void:
	assert_eq(ProvaGoogleNativo.ler_client_id("user://nao_existe_prova_google.cfg"), "", "arquivo ausente")
	var arquivo: FileAccess = FileAccess.open(CAMINHO_CFG, FileAccess.WRITE)
	arquivo.store_string("[ranking]\ngoogle_web_client_id=\"id-de-teste\"\n")
	arquivo.close()
	assert_eq(ProvaGoogleNativo.ler_client_id(CAMINHO_CFG), "id-de-teste", "chave da secao ranking")


func test_registrar_so_com_debug_e_singleton() -> void:
	var pai: Node = autofree(Node.new())
	assert_null(ProvaGoogleNativo.registrar(pai, true, false), "sem singleton nada aparece")
	assert_null(ProvaGoogleNativo.registrar(pai, false, true), "release nada aparece")
	assert_null(ProvaGoogleNativo.registrar(null, true, true), "sem pai nada aparece")
	assert_eq(pai.get_child_count(), 0, "nenhuma camada criada")
	assert_null(ProvaGoogleNativo.registrar(pai), "no GUT (sem o singleton) o padrao nao cria nada")
	var botao: Button = ProvaGoogleNativo.registrar(pai, true, true)
	assert_not_null(botao, "debug com singleton cria o botao")
	assert_eq(pai.get_child_count(), 1, "uma camada")
	assert_gte(botao.custom_minimum_size.y, 52.0, "alvo de toque")


func test_botoes_da_cena_tem_pelo_menos_52_px() -> void:
	var prova: ProvaGoogleNativo = _prova()
	await wait_process_frames(2)
	assert_gte(prova.get_node("Coluna/Entrar").size.y, 52.0, "Entrar com Google")
	assert_gte(prova.get_node("Coluna/Fechar").size.y, 52.0, "Fechar")
