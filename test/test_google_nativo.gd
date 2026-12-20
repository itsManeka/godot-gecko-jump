extends GutTest

# f848 T9: ponte GDScript do plugin Android `GeckoGoogle` (`GoogleNativo`). Plugin falso por seam: nenhum singleton real,
# nenhuma plataforma real, nenhum arquivo de config real.

const CAMINHO_SCRIPT := "res://scripts/GoogleNativo.gd"
const CLIENT_ID_TESTE := "123456789-abcdef.apps.googleusercontent.com"
const TOKEN_SENTINELA := "id-token-sentinela-t9"


# Plugin falso: `resposta` = [] nao responde (fica pendente); [true, token] ou [false, codigo] responde DENTRO do `signIn`.
class PluginFalso:
	extends RefCounted
	signal sign_in_success(id_token: String)
	signal sign_in_failed(codigo: String)
	var chamadas: Array[Array] = []
	var resposta: Array = []

	func signIn(client_id: String, nonce: String) -> void:
		chamadas.append([client_id, nonce])
		if resposta.is_empty():
			return
		if bool(resposta[0]):
			sign_in_success.emit(str(resposta[1]))
		else:
			sign_in_failed.emit(str(resposta[1]))


func _nativo(plugin: PluginFalso, android: bool = true, client_id: String = CLIENT_ID_TESTE) -> GoogleNativo:
	var nativo := GoogleNativo.new()
	nativo.fonte_android = func() -> bool: return android
	nativo.fonte_singleton = func() -> Object: return plugin
	nativo.fonte_client_id = func() -> String: return client_id
	return nativo


func _disparar(nativo: GoogleNativo, saida: Array) -> void:
	saida.append(await nativo.entrar())


func test_c2206_disponivel_so_com_android_singleton_e_client_id() -> void:
	var plugin := PluginFalso.new()
	assert_true(_nativo(plugin).disponivel(), "C2206: android + singleton + client ID = disponivel")
	assert_false(_nativo(plugin, false).disponivel(), "C2206: web/desktop (nao Android) nunca e disponivel")
	assert_false(_nativo(plugin, true, "").disponivel(), "C2206: sem client ID nao e disponivel")
	var sem_plugin := GoogleNativo.new()
	sem_plugin.fonte_android = func() -> bool: return true
	sem_plugin.fonte_singleton = func() -> Object: return null
	sem_plugin.fonte_client_id = func() -> String: return CLIENT_ID_TESTE
	assert_false(sem_plugin.disponivel(), "C2206: sem singleton do plugin nao e disponivel")
	assert_false(GoogleNativo.new().disponivel(), "C2206: sem seams (desktop do GUT, sem singleton) nao e disponivel")


func test_c2206_entrar_sem_disponibilidade_nao_toca_o_plugin() -> void:
	var plugin := PluginFalso.new()
	plugin.resposta = [true, TOKEN_SENTINELA]
	var resultado: GoogleNativo.Resultado = await _nativo(plugin, false).entrar()
	assert_false(resultado.ok, "indisponivel: nao ok")
	assert_eq(resultado.codigo, "unsupported", "indisponivel: codigo unsupported")
	assert_eq(plugin.chamadas.size(), 0, "indisponivel: 0 chamadas ao plugin")


func test_resposta_sincrona_de_sucesso_devolve_token_e_o_nonce_enviado_ao_plugin() -> void:
	var plugin := PluginFalso.new()
	plugin.resposta = [true, TOKEN_SENTINELA]
	var resultado: GoogleNativo.Resultado = await _nativo(plugin).entrar()
	assert_true(resultado.ok, "sucesso sincrono: ok")
	assert_eq(resultado.id_token, TOKEN_SENTINELA, "sucesso: o token do plugin")
	assert_eq(plugin.chamadas.size(), 1, "1 chamada ao plugin")
	assert_eq(plugin.chamadas[0][0], CLIENT_ID_TESTE, "o client ID vai ao plugin")
	assert_eq(resultado.nonce, plugin.chamadas[0][1], "o nonce do resultado e o enviado ao plugin")


func test_resposta_assincrona_de_sucesso_e_esperada() -> void:
	var plugin := PluginFalso.new()
	var saida: Array = []
	var nativo := _nativo(plugin)
	_disparar(nativo, saida)
	assert_eq(saida.size(), 0, "plugin pendente: ainda sem resultado")
	assert_true(nativo.em_andamento(), "plugin pendente: em andamento")
	plugin.sign_in_success.emit(TOKEN_SENTINELA)
	assert_eq(saida.size(), 1, "resposta chegou: resultado entregue")
	assert_true((saida[0] as GoogleNativo.Resultado).ok, "sucesso assincrono: ok")
	assert_false(nativo.em_andamento(), "depois da resposta a trava solta")


func test_c2207_nonce_tem_32_bytes_de_crypto_e_muda_a_cada_chamada() -> void:
	var plugin := PluginFalso.new()
	plugin.resposta = [true, TOKEN_SENTINELA]
	var nativo := _nativo(plugin)
	var pedidos: Array[int] = []
	nativo.fonte_bytes = func(quantidade: int) -> PackedByteArray:
		pedidos.append(quantidade)
		var bytes := PackedByteArray()
		bytes.resize(quantidade)
		bytes.fill(171)
		return bytes
	var com_seam: GoogleNativo.Resultado = await nativo.entrar()
	assert_eq(pedidos, [32], "C2207: pede 32 bytes aleatorios")
	assert_eq(com_seam.nonce, "ab".repeat(32), "C2207: o nonce e o hex dos bytes pedidos")
	var real_a: GoogleNativo.Resultado = await _nativo(plugin).entrar()
	var real_b: GoogleNativo.Resultado = await _nativo(plugin).entrar()
	assert_gte(real_a.nonce.length(), 64, "C2207: nonce real com 32+ bytes (64+ hex)")
	assert_true(real_a.nonce.is_valid_hex_number(), "C2207: nonce em hex")
	assert_ne(real_a.nonce, real_b.nonce, "C2207: cada chamada gera um nonce novo")


func test_codigos_do_plugin_chegam_tipados_e_o_resto_vira_unknown() -> void:
	for codigo: String in ["cancelled", "no_credential", "unsupported", "network", "unknown"]:
		var plugin := PluginFalso.new()
		plugin.resposta = [false, codigo]
		var resultado: GoogleNativo.Resultado = await _nativo(plugin).entrar()
		assert_false(resultado.ok, "%s: nao ok" % codigo)
		assert_eq(resultado.codigo, codigo, "%s: codigo tipado intacto" % codigo)
		assert_eq(resultado.id_token, "", "%s: sem token" % codigo)
	var estranho := PluginFalso.new()
	estranho.resposta = [false, "qualquer-coisa"]
	var resultado_estranho: GoogleNativo.Resultado = await _nativo(estranho).entrar()
	assert_eq(resultado_estranho.codigo, "unknown", "codigo fora da lista vira unknown")
	var vazio := PluginFalso.new()
	vazio.resposta = [true, ""]
	var resultado_vazio: GoogleNativo.Resultado = await _nativo(vazio).entrar()
	assert_false(resultado_vazio.ok, "sucesso sem token nao e sucesso")


func test_segunda_entrar_com_outra_em_andamento_nao_toca_o_plugin() -> void:
	var plugin := PluginFalso.new()
	var nativo := _nativo(plugin)
	var primeira: Array = []
	_disparar(nativo, primeira)
	var segunda: GoogleNativo.Resultado = await nativo.entrar()
	assert_false(segunda.ok, "2a chamada: nao ok")
	assert_eq(segunda.codigo, "LOGIN_IN_PROGRESS", "2a chamada: LOGIN_IN_PROGRESS")
	assert_eq(plugin.chamadas.size(), 1, "2a chamada nao chamou o plugin")
	plugin.sign_in_success.emit(TOKEN_SENTINELA)
	assert_true((primeira[0] as GoogleNativo.Resultado).ok, "a 1a segue e termina em sucesso")


func test_abandonar_devolve_cancelled_mas_a_trava_so_solta_quando_o_plugin_responde() -> void:
	var plugin := PluginFalso.new()
	var nativo := _nativo(plugin)
	var primeira: Array = []
	_disparar(nativo, primeira)
	nativo.abandonar()
	assert_eq(primeira.size(), 1, "abandonar: a 1a volta na hora")
	assert_eq((primeira[0] as GoogleNativo.Resultado).codigo, "cancelled", "abandonar: cancelled")
	assert_true(nativo.em_andamento(), "abandonar: a trava segue ate o plugin responder")
	var durante: GoogleNativo.Resultado = await nativo.entrar()
	assert_eq(durante.codigo, "LOGIN_IN_PROGRESS", "com a folha ainda aberta a nova tentativa e barrada")
	assert_eq(plugin.chamadas.size(), 1, "a nova tentativa nao chamou o plugin")
	plugin.sign_in_success.emit(TOKEN_SENTINELA)
	assert_false(nativo.em_andamento(), "o plugin respondeu: trava solta")
	assert_eq(primeira.size(), 1, "o token tardio nao gera 2o resultado")
	plugin.resposta = [true, "outro-token"]
	var depois: GoogleNativo.Resultado = await nativo.entrar()
	assert_true(depois.ok, "depois da trava solta uma nova tentativa funciona")
	assert_eq(depois.id_token, "outro-token", "a nova tentativa usa o token novo, nunca o descartado")


func test_depois_do_retorno_token_e_nonce_nao_ficam_na_instancia() -> void:
	var plugin := PluginFalso.new()
	plugin.resposta = [true, TOKEN_SENTINELA]
	var nativo := _nativo(plugin)
	var resultado: GoogleNativo.Resultado = await nativo.entrar()
	var nomes: Array[String] = []
	for propriedade: Dictionary in nativo.get_script().get_script_property_list():
		nomes.append(String(propriedade["name"]))
	for nome: String in nomes:
		var valor: String = str(nativo.get(nome))
		assert_false(valor.contains(TOKEN_SENTINELA), "token fora da instancia (%s)" % nome)
		assert_false(valor.contains(resultado.nonce), "nonce fora da instancia (%s)" % nome)


func test_c2212_fonte_nao_manda_token_nonce_nem_email_para_print_ou_push() -> void:
	var texto: String = FileAccess.get_file_as_string(CAMINHO_SCRIPT)
	assert_false(texto.is_empty(), "C2212: GoogleNativo.gd legivel")
	var chamadas_de_log: Array[String] = ["print(", "prints(", "printerr(", "print_debug(", "print_rich(", "push_error(", "push_warning("]
	var segredos: Array[String] = ["token", "nonce", "email", "e_mail"]
	var linhas_de_log: int = 0
	for linha_crua: String in texto.split("\n"):
		var linha: String = linha_crua.strip_edges().to_lower()
		if linha.begins_with("#"):
			continue
		for chamada: String in chamadas_de_log:
			if not linha.contains(chamada):
				continue
			linhas_de_log += 1
			for segredo: String in segredos:
				assert_false(linha.contains(segredo), "C2212: log com %s: %s" % [segredo, linha])
	assert_eq(linhas_de_log, 0, "C2212: a ponte nao escreve em log nenhum")


func test_fonte_nao_usa_sorteio_de_jogo_para_o_nonce() -> void:
	var texto: String = FileAccess.get_file_as_string(CAMINHO_SCRIPT)
	for proibido: String in ["rand" + "i(", "rand" + "f(", "rand" + "omize("]:
		assert_false(texto.contains(proibido), "nonce so por Crypto, nunca %s" % proibido)
	assert_true(texto.contains("Crypto"), "o nonce vem de Crypto")
