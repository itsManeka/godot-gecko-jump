extends GutTest

# f847 T4: seam `?conta=` (ModoContaFalso) e as contas simuladas do transporte falso (RankingBackendFalso): regras do
# `POST scores`, apelido em uso, Identity Toolkit e login Google por codigo. Nenhuma rede; caminhos de teste proprios.
# Cenarios C2118 a C2125 e C2174 a C2176. Os testes de `test_modo_ranking_falso.gd` seguem como estavam (C2118).

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_AUTOMACAO := {"gut": true, "display": "windows", "game_bot_spec": "", "webdriver": true}
const APELIDO_USER := "user://gecko_t4_apelido_teste.cfg"
const ENVIADO_USER := "user://gecko_t4_enviado_teste.cfg"
const URL_API := "https://ranking-falso.exemplo.test/api"
const TOOLKIT := "/identitytoolkit/v1/accounts:"
const GAME := "/v1/games/gecko-jump"
const PADRAO_CODIGO_GOOGLE := "^[2-9ABCDEFGHJKMNPQRSTVWXYZ]{7}-[2-9ABCDEFGHJKMNPQRSTVWXYZ]{7}$"

var _dir: String = ""


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t4_conta_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)


func after_each() -> void:
	ChumGames.configure(null)
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)
	for caminho: String in [APELIDO_USER, APELIDO_USER + ".tmp", ENVIADO_USER, ENVIADO_USER + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	RankingDadosLocais.restaurar_lista()


func _servico(raw_conta: Variant, debug: bool = true) -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_AUTOMACAO
	servico.fonte_modo_falso = func() -> Variant: return "falso"
	servico.fonte_modo_conta = func() -> Variant: return raw_conta
	servico.is_debug = debug
	servico.caminho_config = _dir.path_join("nao_existe.cfg")
	servico.caminhos_iniciais = {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	servico.caminho_apelido = APELIDO_USER
	servico.caminho_enviado = ENVIADO_USER
	servico.aviso = func(_mensagem: String) -> void: pass
	add_child_autofree(servico)
	return servico


func _backend(modo: String = "") -> RankingBackendFalso:
	var backend := RankingBackendFalso.new()
	autofree(backend)
	if not modo.is_empty():
		backend.aplicar_modo_conta(modo)
	return backend


func _pedir(backend: RankingBackendFalso, metodo: String, caminho: String, corpo: Variant = {}) -> ChumGamesHttpResponse:
	return await backend.request(metodo, URL_API + caminho, PackedStringArray(), JSON.stringify(corpo))


func _enviar_score(backend: RankingBackendFalso) -> ChumGamesHttpResponse:
	return await _pedir(backend, "POST", GAME + "/scores", {"modeId": "classico", "score": 10, "durationMs": 5000})


func _codigo_do_erro(resposta: ChumGamesHttpResponse) -> String:
	return String(((resposta.json as Dictionary)["error"] as Dictionary)["code"])


func _mensagem_do_erro(resposta: ChumGamesHttpResponse) -> String:
	return String(((resposta.json as Dictionary)["error"] as Dictionary)["message"])


func _claims(resposta: ChumGamesHttpResponse) -> Dictionary:
	return ChumGamesSessionStore.claims_of(String((resposta.json as Dictionary)["idToken"]))


func _provedor(resposta: ChumGamesHttpResponse) -> String:
	return String(((_claims(resposta)["firebase"]) as Dictionary)["sign_in_provider"])


func test_c2118_ranking_falso_puro_aceita_o_envio_como_hoje() -> void:
	var backend := _backend()
	var resposta := await _enviar_score(backend)
	assert_true(resposta.ok, "C2118: sem o seam de conta o POST scores aceita (como antes)")
	assert_eq(backend.modo_conta, "", "C2118: sem seam o modo de conta fica vazio")
	var servico := _servico(null)
	assert_true(servico.ligado_falso, "C2118: servico ligado pelo falso sem o seam de conta")
	assert_eq(servico.backend_falso.modo_conta, "", "C2118: backend do servico sem regras de conta")
	var resultado: ChumGamesClient.Result = await servico.enviar_partida("classico", 10, 5000)
	assert_ne(resultado.state, ChumGamesClient.SubmitState.QUEUED, "C2118: o envio nao fica retido por conta")
	assert_eq(resultado.blocked_by, "", "C2118: nada barra o envio no falso puro")


func test_c2119_conta_anonima_barra_o_envio_com_account_required() -> void:
	var backend := _backend("anonima")
	var resposta := await _enviar_score(backend)
	assert_false(resposta.ok, "C2119: anonima nao envia")
	assert_eq(resposta.status, 403, "C2119: 403 para conta anonima")
	assert_eq(_codigo_do_erro(resposta), "ACCOUNT_REQUIRED", "C2119: codigo ACCOUNT_REQUIRED")
	var servico := _servico("anonima")
	var resultado: ChumGamesClient.Result = await servico.enviar_partida("classico", 10, 5000)
	assert_eq(resultado.blocked_by, "ACCOUNT_REQUIRED", "C2119: pelo servico o envio fica retido por falta de conta")


func test_c2174_conta_nao_verificada_barra_o_envio_com_email_not_verified() -> void:
	var resposta := await _enviar_score(_backend("nao-verificada"))
	assert_eq(resposta.status, 403, "C2174: 403 para e-mail nao verificado")
	assert_eq(_codigo_do_erro(resposta), "EMAIL_NOT_VERIFIED", "C2174: codigo EMAIL_NOT_VERIFIED")


func test_c2175_conta_sem_apelido_barra_o_envio_com_nickname_required() -> void:
	var backend := _backend("sem-apelido")
	var resposta := await _enviar_score(backend)
	assert_eq(resposta.status, 409, "C2175: 409 sem apelido")
	assert_eq(_codigo_do_erro(resposta), "NICKNAME_REQUIRED", "C2175: codigo NICKNAME_REQUIRED")
	await _pedir(backend, "PUT", "/v1/me/nickname", {"nickname": "gecko"})
	assert_true((await _enviar_score(backend)).ok, "C2175: definido o apelido o envio passa")


func test_c2176_conta_real_aceita_o_envio() -> void:
	var resposta := await _enviar_score(_backend("real"))
	assert_true(resposta.ok, "C2176: conta real aceita o envio")
	assert_eq(resposta.status, 200, "C2176: 200 para conta real")


func test_com_o_seam_real_logo_apos_ligar_a_conta_ja_e_real_com_o_email_do_falso() -> void:
	var servico := _servico("real")
	assert_eq(servico.backend_falso.chamadas.size(), 0, "A1: ligar nao faz nenhum request")
	var conta: Dictionary = servico.conta()
	assert_true(bool(conta.get("is_real_account", false)), "A1: com o seam real a conta ja e real na abertura")
	assert_eq(str(conta.get("email", "")), RankingBackendFalso.EMAIL_REAL, "A1: o e-mail e o do falso")
	assert_true(bool(conta.get("email_verified", false)), "A1: real nasce verificada")
	assert_eq(servico._uid_conhecido, RankingBackendFalso.UID, "A1: o uid conhecido ja e o da sessao adotada")


func test_com_o_seam_nao_verificada_logo_apos_ligar_a_conta_ja_e_real_sem_verificacao() -> void:
	var servico := _servico("nao-verificada")
	assert_eq(servico.backend_falso.chamadas.size(), 0, "A1: ligar nao faz nenhum request")
	var conta: Dictionary = servico.conta()
	assert_true(bool(conta.get("is_real_account", false)), "A1: nao-verificada tambem e conta real na abertura")
	assert_eq(str(conta.get("email", "")), RankingBackendFalso.EMAIL_REAL, "A1: o e-mail e o do falso")
	assert_false(bool(conta.get("email_verified", true)), "A1: nao-verificada nasce sem verificacao")


func test_falso_puro_e_anonima_nao_nascem_com_sessao_adotada() -> void:
	var puro := _servico(null)
	assert_false(bool(puro.conta().get("is_real_account", false)), "A1: falso puro sem conta real na abertura")
	assert_eq(puro.backend_falso.chamadas.size(), 0, "A1: falso puro sem request ao ligar")
	var anonima := _servico("anonima")
	assert_false(bool(anonima.conta().get("is_real_account", false)), "A1: anonima segue sem conta real")
	assert_false(bool(anonima.conta().get("is_authenticated", false)), "A1: anonima nao tem sessao pre-adotada")


func test_c2120_apelido_em_uso_volta_409_e_livre_passa() -> void:
	var backend := _backend("sem-apelido")
	var usado := await _pedir(backend, "PUT", "/v1/me/nickname", {"nickname": "Pixel"})
	assert_eq(usado.status, 409, "C2120: apelido ja usado = 409")
	assert_eq(_codigo_do_erro(usado), "NICKNAME_TAKEN", "C2120: codigo NICKNAME_TAKEN")
	assert_eq(backend.apelido, "", "C2120: apelido recusado nao grava")
	var livre := await _pedir(backend, "PUT", "/v1/me/nickname", {"nickname": "gecko"})
	assert_true(livre.ok, "C2120: apelido livre passa")
	assert_eq(String(((livre.json as Dictionary)["data"] as Dictionary)["nickname"]), "gecko", "C2120: o apelido volta no data")
	var de_novo := await _pedir(backend, "PUT", "/v1/me/nickname", {"nickname": "gecko"})
	assert_true(de_novo.ok, "C2120: o proprio apelido do jogador nao conta como em uso")


func test_falso_puro_aceita_apelido_dos_outros_e_com_modo_de_conta_recusa() -> void:
	var puro := _backend()
	var aceito := await _pedir(puro, "PUT", "/v1/me/nickname", {"nickname": "Pixel"})
	assert_eq(aceito.status, 200, "falso puro: apelido da lista de outros e aceito")
	assert_eq(puro.apelido, "Pixel", "falso puro: o apelido fica salvo")
	var com_conta := _backend("real")
	var recusado := await _pedir(com_conta, "PUT", "/v1/me/nickname", {"nickname": "Pixel"})
	assert_eq(_codigo_do_erro(recusado), "NICKNAME_TAKEN", "com modo de conta: Pixel volta NICKNAME_TAKEN")


func test_c2121_entrar_com_senha_certa_abre_sessao_real_e_errada_recusa() -> void:
	var backend := _backend()
	var certa := await _pedir(
		backend, "POST", TOOLKIT + "signInWithPassword?key=x",
		{"email": RankingBackendFalso.CONTA_EXISTENTE_EMAIL, "password": RankingBackendFalso.CONTA_EXISTENTE_SENHA}
	)
	assert_true(certa.ok, "C2121: senha certa entra")
	assert_eq(String((certa.json as Dictionary)["localId"]), RankingBackendFalso.CONTA_EXISTENTE_UID, "C2121: uid da conta existente")
	assert_eq(_provedor(certa), "password", "C2121: sessao de conta real (provedor password)")
	assert_eq(_claims(certa)["email"], RankingBackendFalso.CONTA_EXISTENTE_EMAIL, "C2121: o e-mail vai nos claims")
	var errada := await _pedir(
		backend, "POST", TOOLKIT + "signInWithPassword?key=x",
		{"email": RankingBackendFalso.CONTA_EXISTENTE_EMAIL, "password": "errada"}
	)
	assert_false(errada.ok, "C2121: senha errada recusa")
	assert_eq(_mensagem_do_erro(errada), "INVALID_LOGIN_CREDENTIALS", "C2121: INVALID_LOGIN_CREDENTIALS")


func test_c2122_cadastro_com_sessao_anonima_converte_mantendo_o_uid() -> void:
	var backend := _backend("anonima")
	var anonima := await _pedir(backend, "POST", TOOLKIT + "signUp?key=x", {"returnSecureToken": true})
	assert_eq(_provedor(anonima), "anonymous", "C2122: a sessao inicial e anonima")
	var uid_anonimo: String = String((anonima.json as Dictionary)["localId"])
	var convertida := await _pedir(
		backend, "POST", TOOLKIT + "signUp?key=x",
		{"email": "novo@falso.test", "password": "segredo1", "idToken": (anonima.json as Dictionary)["idToken"], "returnSecureToken": true}
	)
	assert_true(convertida.ok, "C2122: cadastro com sessao ativa passa")
	assert_eq(String((convertida.json as Dictionary)["localId"]), uid_anonimo, "C2122: a conversao mantem o uid")
	assert_eq(_provedor(convertida), "password", "C2122: depois da conversao a conta e real")
	var sem_sessao := await _pedir(_backend(), "POST", TOOLKIT + "signUp?key=x", {"email": "outro@falso.test", "password": "segredo1"})
	assert_true(sem_sessao.ok, "C2122: cadastro sem sessao passa")
	assert_ne(String((sem_sessao.json as Dictionary)["localId"]), RankingBackendFalso.UID, "C2122: sem sessao nasce um uid novo")
	var repetido := await _pedir(backend, "POST", TOOLKIT + "signUp?key=x", {"email": "novo@falso.test", "password": "segredo1"})
	assert_eq(_mensagem_do_erro(repetido), "EMAIL_EXISTS", "C2122: e-mail repetido volta EMAIL_EXISTS")


func test_c2123_codigo_google_no_formato_e_resgate_so_apos_n_consultas() -> void:
	var backend := _backend()
	backend.consultas_para_resgate = 3
	var criado := await _pedir(backend, "POST", "/v1/auth/login-codes")
	var dados: Dictionary = criado.json
	var codigo: String = String(dados["code"])
	assert_eq(codigo.length(), ChumGamesGoogleLogin.CODE_LENGTH, "C2123: codigo de 14 caracteres")
	var exibido: String = codigo.substr(0, 7) + "-" + codigo.substr(7, 7)
	var regex := RegEx.create_from_string(PADRAO_CODIGO_GOOGLE)
	assert_not_null(regex.search(exibido), "C2123: o codigo exibido casa com o formato 7-7 do charset do addon")
	assert_eq(exibido.length(), 15, "C2123: 15 caracteres")
	assert_eq(exibido[7], "-", "C2123: hifen na posicao 8")
	assert_eq(exibido, RankingBackendFalso.CODIGO_GOOGLE_EXIBIDO, "C2123: codigo fixo do falso")
	var corpo := {"code": codigo, "secret": dados["secret"]}
	for i in 2:
		var pendente := await _pedir(backend, "POST", "/v1/auth/login-codes/redeem", corpo)
		assert_eq(String((pendente.json as Dictionary)["status"]), "pending", "C2123: consulta %d ainda pendente" % (i + 1))
		assert_false((pendente.json as Dictionary).has("idToken"), "C2123: pendente nao traz token")
	var pronta := await _pedir(backend, "POST", "/v1/auth/login-codes/redeem", corpo)
	assert_eq(String((pronta.json as Dictionary)["status"]), "ready", "C2123: na consulta N o resgate sucede")
	assert_false(String((pronta.json as Dictionary)["idToken"]).is_empty(), "C2123: pronto traz o token do Google")


func test_c2124_cancelar_o_login_interrompe_o_resgate() -> void:
	var backend := _backend()
	backend.consultas_para_resgate = 1
	var criado := await _pedir(backend, "POST", "/v1/auth/login-codes")
	var dados: Dictionary = criado.json
	var corpo := {"code": dados["code"], "secret": dados["secret"]}
	backend.cancelar_login()
	var resposta := await _pedir(backend, "POST", "/v1/auth/login-codes/redeem", corpo)
	assert_false(resposta.ok, "C2124: depois de cancelar o resgate nao sucede")
	assert_eq(resposta.status, 410, "C2124: codigo cancelado = 410")
	assert_eq(_codigo_do_erro(resposta), "LOGIN_CODE_EXPIRED", "C2124: LOGIN_CODE_EXPIRED, nunca sessao")
	var novo := await _pedir(backend, "POST", "/v1/auth/login-codes")
	assert_true(novo.ok, "C2124: um novo login gera outro codigo")
	var servico := _servico(null)
	servico.cancelar_google()
	assert_true(servico.backend_falso.login_cancelado, "C2124: cancelar_google do servico invalida o codigo no falso")


func test_seam_com_apelido_no_servidor_ja_nasce_com_o_apelido_no_cache_local() -> void:
	for modo: String in ["real", "nao-verificada"]:
		RankingApelidoStore.new(APELIDO_USER).limpar()
		var servico := _servico(modo)
		assert_eq(servico.apelido_local(), RankingBackendFalso.APELIDO_CONTA, "A2: %s abre com o apelido do servidor no cache" % modo)


func test_seam_sem_apelido_ou_anonimo_limpa_o_apelido_velho_do_cache_e_o_falso_puro_nao_mexe() -> void:
	for modo: String in ["sem-apelido", "anonima"]:
		RankingApelidoStore.new(APELIDO_USER).gravar("Antigo")
		var servico := _servico(modo)
		assert_eq(servico.apelido_local(), "", "A2: %s nao herda o apelido de uma execucao anterior" % modo)
	RankingApelidoStore.new(APELIDO_USER).gravar("Mantido")
	var puro := _servico(null)
	assert_eq(puro.apelido_local(), "Mantido", "A2: sem o seam de conta o cache do jogador fica como esta")


func test_c2125_seam_so_vale_exato_e_em_debug() -> void:
	for valor: String in ModoContaFalso.VALORES:
		assert_eq(ModoContaFalso.decide(valor, true), valor, "C2125: %s liga em debug" % valor)
		assert_eq(ModoContaFalso.decide(valor, false), "", "C2125: release ignora %s" % valor)
	var invalidos: Array = [null, "", "Real", "REAL", "real ", " real", "real%20", "anonimo", "real|x", 1, true, ["real"]]
	for raw in invalidos:
		assert_eq(ModoContaFalso.decide(raw, true), "", "C2125: %s e ignorado" % str(raw))
	var ignorado := _servico("Real")
	assert_true(ignorado.ligado_falso, "C2125: o falso liga mesmo com a conta ignorada")
	assert_eq(ignorado.backend_falso.modo_conta, "", "C2125: valor fora da lista = comportamento do falso puro")
	assert_true((await _enviar_score(ignorado.backend_falso)).ok, "C2125: o envio segue aceito")
	var release := _servico("real", false)
	assert_false(release.ligado, "C2125: em release nada liga")
	assert_null(release.backend_falso, "C2125: em release nao ha backend falso")
