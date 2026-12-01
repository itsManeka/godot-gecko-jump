extends GutTest

# f670 T5: autoload RankingService (decisor de desligamento, wiring com o addon, sinais). Tudo com transporte duplo e
# caminhos temporarios: nenhuma rede, nenhum usuario anonimo, nenhum arquivo em user:// real.

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_LIVRES := {"gut": false, "display": "windows", "game_bot_spec": "", "webdriver": false}

var _dir: String = ""
var _avisos: Array[String] = []


# Transporte duplo (README do addon): grava as chamadas e responde por modo.
class DuploHttp:
	extends ChumGamesHttp
	signal nunca
	signal liberar
	var modo: String = "ok"
	var chamadas: Array[Dictionary] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if modo == "nunca":
			await nunca
			return null
		if modo == "offline_segurado":
			# Segura a resposta ate `liberar`: o envio fica suspenso e outro pode comecar (concorrencia real).
			await liberar
			return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, "sem rede")
		if modo == "offline":
			return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, "sem rede")
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk", "refreshToken": "rt", "localId": "uid-teste", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {}}))


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t5_svc_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_avisos.clear()


func after_each():
	ChumGames.configure(null)
	# O teardown do addon libera o duplo com queue_free: espera o frame para ele nao sobrar como orfao.
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)


func _caminho(nome: String) -> String:
	return _dir.path_join(nome)


func _caminhos() -> Dictionary:
	return {"sessao": _caminho("sessao.cfg"), "fila": _caminho("fila.json")}


func _cfg_valido(url: String = "https://chumgames-dev.web.app/api") -> String:
	var caminho := _caminho("ranking_local.cfg")
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string('[ranking]\nambiente="dev"\napi_base_url="%s"\nfirebase_api_key="chave-de-teste"\n' % url)
	arquivo.close()
	return caminho


func _config() -> ChumGamesConfig:
	return ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")


func _aviso(mensagem: String) -> void:
	_avisos.append(mensagem)


# Servico novo na arvore com os sinais e o arquivo injetados (o `_ready` roda no add_child).
func _servico(sinais: Dictionary, caminho_cfg: String, duplo: DuploHttp = null) -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return sinais
	servico.caminho_config = caminho_cfg
	servico.aviso = _aviso
	servico.http_inicial = duplo
	servico.caminhos_iniciais = _caminhos()
	add_child_autofree(servico)
	return servico


func test_servico_com_config_nula_ou_invalida_nao_da_erro_e_devolve_nao_configurado() -> void:
	var sem_arquivo := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_false(sem_arquivo.ligado, "sem arquivo: desligado")
	var r1: ChumGamesClient.Result = await sem_arquivo.enviar_partida("classico", 5, 1000, 1)
	assert_eq(r1.error_code, "NOT_CONFIGURED", "sem arquivo: NOT_CONFIGURED")
	var invalido := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_false(invalido.usar(null), "config nula nao liga")
	assert_false(invalido.usar(ChumGamesConfig.new()), "config invalida nao liga")
	var r2: ChumGamesClient.Result = await invalido.enviar_partida("classico", 5, 1000, 1)
	assert_eq(r2.error_code, "NOT_CONFIGURED", "config invalida: NOT_CONFIGURED")
	assert_eq(r2.state, ChumGamesClient.SubmitState.ERROR, "NOT_CONFIGURED e estado ERROR")


func test_enviar_partida_chega_ao_duplo_com_modo_pontos_duracao_e_seed() -> void:
	var duplo := DuploHttp.new()
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "config valida liga")
	var resultado: ChumGamesClient.Result = await servico.enviar_partida("tempo", 7, 4321, 99)
	assert_eq(resultado.state, ChumGamesClient.SubmitState.SENT, "duplo 200: SENT")
	var posts: Array[Dictionary] = []
	for chamada: Dictionary in duplo.chamadas:
		if str(chamada["url"]).ends_with("/v1/games/gecko-jump/scores"):
			posts.append(chamada)
	assert_eq(posts.size(), 1, "1 POST de score")
	var corpo: Dictionary = JSON.parse_string(str(posts[0]["body"]))
	assert_eq(str(corpo.get("modeId")), "tempo", "modeId do envio")
	assert_eq(int(corpo.get("score")), 7, "score do envio")
	assert_eq(int(corpo.get("durationMs")), 4321, "durationMs do envio")
	assert_eq(int(corpo.get("seed")), 99, "seed do envio")


func test_ready_nao_espera_a_rede_e_dispara_flush_uma_vez() -> void:
	var fila := ChumGamesQueue.new(_caminhos()["fila"])
	assert_true(fila.enqueue("gecko-jump", "classico", 5, 1000, null, ""), "item na fila para o flush ter o que enviar")
	var duplo := DuploHttp.new()
	duplo.modo = "nunca"
	var servico := _servico(SINAIS_LIVRES, _cfg_valido(), duplo)
	assert_true(servico.ready_concluido, "_ready terminou no mesmo frame, sem esperar o duplo que nunca responde")
	assert_eq(servico.flush_disparos, 1, "flush_queue disparado 1 vez")
	assert_eq(duplo.chamadas.size(), 1, "o flush chegou a pedir a sessao ao duplo (nao ficou so no contador)")


func test_sinais_do_addon_viram_envio_concluido_com_o_estado_certo() -> void:
	var duplo := DuploHttp.new()
	duplo.modo = "offline"
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "config valida liga")
	var recebidos: Array = []
	servico.envio_concluido.connect(func(estado: int, modo: String) -> void: recebidos.append([estado, modo]))
	await servico.enviar_partida("classico", 5, 1000, 1)
	assert_eq(recebidos.size(), 1, "offline: 1 envio_concluido")
	assert_eq(recebidos[0][0], ChumGamesClient.SubmitState.QUEUED, "offline: score_submitted vira QUEUED")
	assert_eq(recebidos[0][1], "classico", "offline: modo do score_submitted")
	recebidos.clear()
	ChumGames.score_flushed.emit("gecko-jump", "puro", 10)
	assert_eq(recebidos.size(), 1, "score_flushed: 1 envio_concluido")
	assert_eq(recebidos[0][0], ChumGamesClient.SubmitState.SENT, "score_flushed vira SENT")
	assert_eq(recebidos[0][1], "puro", "score_flushed: modo vem do sinal")
	recebidos.clear()
	ChumGames.score_dropped.emit("gecko-jump", "tempo", "GAME_NOT_FOUND")
	assert_eq(recebidos.size(), 1, "score_dropped: 1 envio_concluido")
	assert_eq(recebidos[0][0], ChumGamesClient.SubmitState.DROPPED, "score_dropped vira DROPPED")
	assert_eq(recebidos[0][1], "tempo", "score_dropped: modo vem do sinal")


func test_dois_envios_concorrentes_emitem_cada_um_com_o_modo_da_propria_chamada() -> void:
	var duplo := DuploHttp.new()
	duplo.modo = "offline_segurado"
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "config valida liga")
	var recebidos: Array = []
	servico.envio_concluido.connect(func(estado: int, modo: String) -> void: recebidos.append([estado, modo]))
	# Sem await no primeiro: o 2o envio comeca enquanto o 1o espera a rede (o duplo segura a resposta).
	servico.enviar_partida.call_deferred("classico", 5, 1000, 1)
	servico.enviar_partida.call_deferred("puro", 6, 1000, 2)
	await wait_process_frames(3)
	await wait_until(func() -> bool:
		duplo.liberar.emit()
		return recebidos.size() >= 2, 5.0)
	assert_eq(recebidos.size(), 2, "2 envios concorrentes: 2 envio_concluido")
	var modos: Array = []
	for r: Array in recebidos:
		assert_eq(r[0], ChumGamesClient.SubmitState.QUEUED, "offline: cada envio vira QUEUED")
		modos.append(r[1])
	modos.sort()
	assert_eq(",".join(modos), "classico,puro", "cada envio_concluido traz o modo da propria chamada, sem sobrescrita")


func test_host_alheio_no_arquivo_deixa_o_servico_desligado_e_sem_chamada_http() -> void:
	var duplo := DuploHttp.new()
	var servico := _servico(SINAIS_LIVRES, _cfg_valido("https://evil.invalid/api"), duplo)
	assert_false(servico.ligado, "host fora da allowlist: servico DESLIGADO")
	assert_false(ChumGames.is_configured(), "o addon nao recebeu a config do host alheio")
	var r: ChumGamesClient.Result = await servico.enviar_partida("classico", 5, 1000, 1)
	assert_eq(r.error_code, "NOT_CONFIGURED", "desligado devolve NOT_CONFIGURED")
	assert_eq(duplo.chamadas.size(), 0, "nenhuma chamada HTTP (a chave nao sai para o host alheio)")
	# O addon nao adotou o duplo (servico desligado): libera aqui para nao sobrar como orfao.
	duplo.free()


func test_sob_gut_o_servico_real_esta_desligado_e_nao_toca_disco_nem_rede() -> void:
	assert_false(RankingService.ligado, "o autoload nasce DESLIGADO sob GUT")
	assert_ne(RankingService.motivo_desligado, "", "ha um motivo de desligamento")
	assert_eq(RankingService.flush_disparos, 0, "nenhum flush")
	assert_false(ChumGames.is_configured(), "o addon ficou sem client")
	assert_eq(ChumGames.get_child_count(), 0, "nenhum ChumGamesHttp criado (nenhuma conexao possivel)")
	var inicio := Time.get_unix_time_from_system() - Time.get_ticks_msec() / 1000.0 - 2.0
	for caminho: String in [ChumGamesQueue.DEFAULT_PATH, ChumGamesAuth.DEFAULT_SESSION_PATH]:
		var criado := FileAccess.file_exists(caminho) and FileAccess.get_modified_time(caminho) >= inicio
		assert_false(criado, "%s nao pode ser criado nesta execucao" % caminho)


func test_decisor_headless_desliga_mesmo_com_arquivo_valido() -> void:
	var sinais := SINAIS_LIVRES.duplicate()
	sinais["display"] = "headless"
	assert_eq(RankingDesligamento.motivo(sinais), RankingDesligamento.MOTIVO_HEADLESS, "headless: motivo")
	var servico := _servico(sinais, _cfg_valido())
	assert_false(servico.ligado, "headless com arquivo valido: DESLIGADO")
	assert_eq(RankingDesligamento.coletar()["display"], DisplayServer.get_name(), "coletar le o DisplayServer real")


func test_decisor_gut_desliga_mesmo_com_arquivo_valido() -> void:
	var sinais := SINAIS_LIVRES.duplicate()
	sinais["gut"] = true
	assert_eq(RankingDesligamento.motivo(sinais), RankingDesligamento.MOTIVO_GUT, "gut: motivo")
	var servico := _servico(sinais, _cfg_valido())
	assert_false(servico.ligado, "gut com arquivo valido: DESLIGADO")
	assert_true(RankingDesligamento.coletar()["gut"], "esta execucao e detectada como GUT")


func test_decisor_game_bot_spec_nao_vazia_desliga_e_vazia_nao() -> void:
	var com_bot := SINAIS_LIVRES.duplicate()
	com_bot["game_bot_spec"] = "test/smoke/gecko.smoke.json"
	assert_eq(RankingDesligamento.motivo(com_bot), RankingDesligamento.MOTIVO_BOT, "GAME_BOT_SPEC nao vazia: motivo")
	var servico := _servico(com_bot, _cfg_valido())
	assert_false(servico.ligado, "bot nativo com arquivo valido: DESLIGADO")
	assert_eq(RankingDesligamento.motivo(SINAIS_LIVRES), "", "GAME_BOT_SPEC vazia nao desliga")
	OS.set_environment("GAME_BOT_SPEC", "roteiro.json")
	var coletado := RankingDesligamento.coletar()
	OS.unset_environment("GAME_BOT_SPEC")
	assert_eq(coletado["game_bot_spec"], "roteiro.json", "coletar le a env GAME_BOT_SPEC")
	assert_eq(RankingDesligamento.coletar()["game_bot_spec"], "", "sem a env, coletar devolve vazio")


func test_ja_enviado_hoje_vale_so_no_dia_marcado() -> void:
	var dia := [20000]
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	servico.relogio_dia = func() -> int: return dia[0]
	servico.caminho_enviado = _caminho("enviado.cfg")
	assert_false(servico.ja_enviado_hoje(), "antes de marcar: nao enviado")
	servico.marcar_enviado_hoje()
	assert_true(servico.ja_enviado_hoje(), "depois de marcar: enviado hoje")
	dia[0] = 20001
	assert_false(servico.ja_enviado_hoje(), "virada do dia UTC libera")


func test_decisor_webdriver_desliga() -> void:
	var sinais := SINAIS_LIVRES.duplicate()
	sinais["webdriver"] = true
	assert_eq(RankingDesligamento.motivo(sinais), RankingDesligamento.MOTIVO_WEBDRIVER, "navigator.webdriver: motivo")
	var servico := _servico(sinais, _cfg_valido())
	assert_false(servico.ligado, "smoke Playwright com arquivo valido: DESLIGADO")


func test_sem_sinal_de_automacao_e_arquivo_valido_liga() -> void:
	assert_eq(RankingDesligamento.motivo(SINAIS_LIVRES), "", "sem sinais: sem motivo")
	var servico := _servico(SINAIS_LIVRES, _cfg_valido(), DuploHttp.new())
	assert_true(servico.ligado, "sem automacao e arquivo valido: LIGADO")
	assert_true(ChumGames.is_configured(), "o addon recebeu a config")
	assert_eq(servico.motivo_desligado, "", "ligado nao guarda motivo")


func test_ambiente_vazio_desligado_e_dev_quando_ligado_pelo_arquivo() -> void:
	var desligado := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_eq(desligado.ambiente, "", "desligado: ambiente vazio")
	var ligado := _servico(SINAIS_LIVRES, _cfg_valido(), DuploHttp.new())
	assert_true(ligado.ligado, "arquivo dev valido liga")
	assert_eq(ligado.ambiente, "dev", "ligado por cfg dev: ambiente dev")


func test_arquivo_invalido_emite_um_aviso_e_enviar_partida_nao_repete() -> void:
	var caminho := _caminho("ranking_local.cfg")
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string('[ranking]\nambiente="dev"\napi_base_url="http://inseguro.exemplo.test"\nfirebase_api_key="x"\n')
	arquivo.close()
	var servico := _servico(SINAIS_LIVRES, caminho)
	for i in 3:
		await servico.enviar_partida("classico", 1, 1000, 1)
	assert_eq(_avisos.size(), 1, "aviso unico no _ready, nao a cada enviar_partida")
	assert_false(servico.ligado, "arquivo invalido: desligado")
