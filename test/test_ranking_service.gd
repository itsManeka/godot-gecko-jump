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
		if modo == "rank12":
			return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {"rank": 12, "score": 40}}))
		return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {}}))


# f674 T3: duplo do apagar. Responde ao DELETE /v1/me pela fila `respostas` (vazia = 200 `deleted:true`), ao signUp com
# uma sessao nova e ao refresh com 400 (token rejeitado). `segurar` suspende o DELETE ate `liberar`.
class DuploApagar:
	extends ChumGamesHttp
	signal liberar
	var respostas: Array[ChumGamesHttpResponse] = []
	var segurar: bool = false
	var chamadas: Array[Dictionary] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk2", "refreshToken": "rt2", "localId": "uid-novo", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		if method != "DELETE":
			return ChumGamesHttpResponse.from_status(400, "{}")
		if segurar:
			await liberar
		if respostas.is_empty():
			return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {"deleted": true}}))
		return respostas.pop_front()

	func deletes() -> int:
		var n := 0
		for chamada: Dictionary in chamadas:
			if chamada["method"] == "DELETE":
				n += 1
		return n


const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")
const BEST_PRESERVADO := "user://best_score_puro.cfg"
const SENTINELA_BEST := "[sentinela]\nvalor=\"best\"\n"
# "Ja enviado" do teste do apagar: dentro de user:// (a guarda de caminho so apaga la).
const ENVIADO_USER := "user://gecko_t3_enviado_teste.cfg"
const SENTINELA_FORA := "user://gecko_t3_sentinela_fora.cfg"
# Cache do apelido do teste (f671 T3): dentro de user:// (a limpeza do apagar so age la).
const APELIDO_USER := "user://gecko_t3_apelido_teste.cfg"

var _best_original: Variant = null
var _best_guardado: bool = false
var _sinais_apagado: Array[int] = [0]
var _sinais_apelido: Array[String] = []


func before_each() -> void:
	_dir =OS.get_temp_dir().path_join("gecko_t5_svc_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_avisos.clear()
	_sinais_apelido.clear()


func after_each():
	ChumGames.configure(null)
	# O teardown do addon libera o duplo com queue_free: espera o frame para ele nao sobrar como orfao.
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)
	_restaurar_best()
	for caminho: String in [APELIDO_USER, APELIDO_USER + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	for caminho: String in [ENVIADO_USER, ENVIADO_USER + ".tmp", ProjectSettings.globalize_path(SENTINELA_FORA), ProjectSettings.globalize_path(SENTINELA_FORA) + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	for caminho: String in [RecordePeriodoScript.caminho_padrao(), RecordePeriodoScript.caminho_padrao() + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)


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


func test_consultar_posicao_emite_a_posicao_do_servidor_e_desligado_devolve_zero_sem_rede() -> void:
	var duplo := DuploHttp.new()
	duplo.modo = "rank12"
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_eq(await servico.consultar_posicao("classico", "daily"), 0, "desligado: posicao 0")
	assert_true(servico.usar(_config(), duplo, _caminhos()), "config valida liga")
	var recebidos: Array = []
	servico.posicao_obtida.connect(func(modo: String, posicao: int) -> void: recebidos.append([modo, posicao]))
	var posicao: int = await servico.consultar_posicao("classico", "daily")
	assert_eq(posicao, 12, "resposta com rank 12 devolve 12")
	assert_eq(recebidos, [["classico", 12]], "posicao_obtida emitida 1 vez com modo e posicao")
	duplo.modo = "ok"
	assert_eq(await servico.consultar_posicao("classico", "daily"), 0, "resposta sem rank devolve 0")
	assert_eq(recebidos.size(), 1, "sem posicao nao emite o sinal")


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


func test_c2100_ranking_desligado_por_automacao_e_caminhos_padrao_sao_os_do_addon_novo() -> void:
	assert_false(RankingService.ligado, "C2100: o autoload nasce DESLIGADO sob automacao")
	assert_eq(RankingService.flush_disparos, 0, "C2100: nenhum flush (sem rede)")
	assert_false(ChumGames.is_configured(), "C2100: o addon ficou sem client")
	var padrao: Dictionary = RankingService.caminhos_padrao()
	assert_eq(padrao["sessao"], ChumGamesAuth.DEFAULT_SESSION_PATH, "C2100: caminho padrao da sessao e o do addon")
	assert_eq(padrao["fila"], ChumGamesQueue.DEFAULT_PATH, "C2100: caminho padrao da fila e o do addon")
	assert_eq(ChumGamesAuth.DEFAULT_SESSION_PATH, "user://chumgames_auth.cfg", "C2100: constante de sessao resolve na versao nova")
	assert_eq(ChumGamesQueue.DEFAULT_PATH, "user://chumgames_queue.json", "C2100: constante de fila resolve na versao nova")
	assert_not_null(ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "k", "gecko-jump"), "C2100: ChumGamesConfig resolve")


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


# ---- f674 T3: apagar_meus_dados ----


func _resposta(status: int, corpo: String = "{}") -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.from_status(status, corpo)


func _falha(tipo: ChumGamesHttpResponse.ErrorKind) -> ChumGamesHttpResponse:
	return ChumGamesHttpResponse.failure(tipo, "falha de teste")


# Sessao valida em disco (o addon a carrega sem rede), fila com 1 item, e os arquivos do jogo ligados ao ranking.
func _montar(duplo: DuploApagar) -> Node:
	_sinais_apagado[0] = 0
	var cfg := ConfigFile.new()
	cfg.set_value("session", "id_token", "tk")
	cfg.set_value("session", "refresh_token", "rt")
	cfg.set_value("session", "uid", "uid-teste")
	cfg.set_value("session", "expires_at", Time.get_unix_time_from_system() + 3600.0)
	cfg.save(_caminhos()["sessao"])
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "servico liga com o duplo")
	servico.caminho_enviado = ENVIADO_USER
	servico.relogio_dia = func() -> int: return 20000
	servico.dados_apagados.connect(func() -> void: _sinais_apagado[0] += 1)
	assert_true(ChumGames.client.queue.enqueue("gecko-jump", "classico", 5, 1000, null, ""), "fila com 1 item")
	servico.marcar_enviado_hoje()
	RecordePeriodoScript.new().registrar("classico", "2026-12-01", "2026-W49", 25)
	_best_guardado = true
	_best_original = FileAccess.get_file_as_bytes(BEST_PRESERVADO) if FileAccess.file_exists(BEST_PRESERVADO) else null
	var f := FileAccess.open(BEST_PRESERVADO, FileAccess.WRITE)
	f.store_string(SENTINELA_BEST)
	f.close()
	return servico


func _restaurar_best() -> void:
	if not _best_guardado:
		return
	_best_guardado = false
	if FileAccess.file_exists(BEST_PRESERVADO):
		DirAccess.remove_absolute(BEST_PRESERVADO)
	if _best_original != null:
		var f := FileAccess.open(BEST_PRESERVADO, FileAccess.WRITE)
		f.store_buffer(_best_original as PackedByteArray)
		f.close()


# Estado local: sessao e fila do addon, os dois arquivos do jogo e o recorde geral.
func _local(servico: Node) -> Dictionary:
	return {
		"sessao": FileAccess.file_exists(_caminhos()["sessao"]),
		"fila": not ChumGames.client.queue.is_empty(),
		"recorde_periodo": FileAccess.file_exists(RecordePeriodoScript.caminho_padrao()),
		"envio": FileAccess.file_exists(servico.caminho_enviado),
		"best": FileAccess.get_file_as_string(BEST_PRESERVADO),
	}


func _assert_local_intacto(servico: Node, msg: String) -> void:
	var estado := _local(servico)
	assert_true(estado["sessao"], "%s: sessao do addon intacta" % msg)
	assert_true(estado["fila"], "%s: fila do addon intacta" % msg)
	assert_true(estado["recorde_periodo"], "%s: recorde_periodo.cfg intacto" % msg)
	assert_true(estado["envio"], "%s: ranking_envio_diario.cfg intacto" % msg)
	assert_eq(estado["best"], SENTINELA_BEST, "%s: best_score intacto" % msg)
	assert_eq(_sinais_apagado[0], 0, "%s: sem sinal dados_apagados" % msg)


func _rodar(servico: Node, saida: Array) -> void:
	saida[0] = await servico.apagar_meus_dados()


func _timers() -> int:
	return get_tree().root.find_children("*", "Timer", true, false).size()


func test_c1248_200_deleted_true_vira_apagado_e_limpa_sessao_fila_e_arquivos_do_jogo() -> void:
	var duplo := DuploApagar.new()
	var servico := _montar(duplo)
	_assert_local_intacto(servico, "antes")
	var resultado: int = await servico.apagar_meus_dados()
	assert_eq(resultado, ServicoScript.ResultadoApagar.APAGADO, "C1248: 200 deleted:true -> APAGADO")
	var estado := _local(servico)
	assert_false(estado["sessao"], "C1248: sessao do addon removida")
	assert_false(estado["fila"], "C1248: fila do addon vazia")
	assert_false(estado["recorde_periodo"], "C1248: recorde_periodo.cfg removido")
	assert_false(estado["envio"], "C1248: ranking_envio_diario.cfg removido")
	assert_eq(estado["best"], SENTINELA_BEST, "C1248: best_score intacto")
	assert_eq(_sinais_apagado[0], 1, "C1248: dados_apagados emitido 1x")


func test_c1249_offline_timeout_e_cancelado_viram_sem_conexao_com_tudo_intacto_e_sem_sinal() -> void:
	var duplo := DuploApagar.new()
	duplo.respostas = [
		_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE),
		_falha(ChumGamesHttpResponse.ErrorKind.TIMEOUT),
		_falha(ChumGamesHttpResponse.ErrorKind.CANCELLED),
	]
	var servico := _montar(duplo)
	for nome: String in ["OFFLINE", "TIMEOUT", "CANCELLED"]:
		var resultado: int = await servico.apagar_meus_dados()
		assert_eq(resultado, ServicoScript.ResultadoApagar.SEM_CONEXAO, "C1249: %s -> SEM_CONEXAO" % nome)
		_assert_local_intacto(servico, "C1249 %s" % nome)


func test_c1250_500_e_200_sem_deleted_viram_erro_servidor_com_tudo_intacto() -> void:
	var duplo := DuploApagar.new()
	duplo.respostas = [_resposta(500), _resposta(200, JSON.stringify({"data": {}}))]
	var servico := _montar(duplo)
	for nome: String in ["500", "200 sem deleted"]:
		var resultado: int = await servico.apagar_meus_dados()
		assert_eq(resultado, ServicoScript.ResultadoApagar.ERRO_SERVIDOR, "C1250: %s -> ERRO_SERVIDOR" % nome)
		_assert_local_intacto(servico, "C1250 %s" % nome)


func test_c1251_falha_seguida_de_sucesso_apaga_sem_reconfirmar() -> void:
	var duplo := DuploApagar.new()
	duplo.respostas = [_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE)]
	var servico := _montar(duplo)
	var primeiro: int = await servico.apagar_meus_dados()
	assert_eq(primeiro, ServicoScript.ResultadoApagar.SEM_CONEXAO, "C1251: 1a chamada falha")
	_assert_local_intacto(servico, "C1251 apos a falha")
	var segundo: int = await servico.apagar_meus_dados()
	assert_eq(segundo, ServicoScript.ResultadoApagar.APAGADO, "C1251: nova chamada com sucesso -> APAGADO")
	assert_eq(duplo.deletes(), 2, "C1251: 2 DELETE no total")
	var estado := _local(servico)
	assert_false(estado["recorde_periodo"], "C1251: recorde_periodo.cfg removido no retry")
	assert_false(estado["envio"], "C1251: ranking_envio_diario.cfg removido no retry")
	assert_eq(_sinais_apagado[0], 1, "C1251: sinal so no sucesso")


func test_c1252_401_seguido_de_deleted_no_retry_vira_apagado() -> void:
	var duplo := DuploApagar.new()
	duplo.respostas = [_resposta(401, JSON.stringify({"error": {"code": "UNAUTHORIZED"}}))]
	var servico := _montar(duplo)
	var resultado: int = await servico.apagar_meus_dados()
	assert_eq(resultado, ServicoScript.ResultadoApagar.APAGADO, "C1252: 401 e depois deleted:true -> APAGADO")
	assert_eq(duplo.deletes(), 2, "C1252: DELETE, conta nova, DELETE")
	assert_eq(_sinais_apagado[0], 1, "C1252: sinal emitido 1x")
	assert_false(_local(servico)["recorde_periodo"], "C1252: local limpo")


func test_c1253_servico_desligado_devolve_desligado_sem_nenhuma_requisicao() -> void:
	var duplo := DuploApagar.new()
	# O addon tem client (e o duplo), mas o servico esta desligado: so o guarda do servico impede a requisicao.
	assert_true(ChumGames.configure(_config(), duplo, _caminho("sessao.cfg"), _caminho("fila.json")), "addon com duplo")
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_false(servico.ligado, "servico desligado")
	var resultado: int = await servico.apagar_meus_dados()
	assert_eq(resultado, ServicoScript.ResultadoApagar.DESLIGADO, "C1253: desligado -> DESLIGADO")
	assert_eq(duplo.chamadas.size(), 0, "C1253: nenhuma requisicao ao duplo")


func test_c1254_nenhum_push_error_em_nenhum_caso() -> void:
	var duplo := DuploApagar.new()
	duplo.respostas = [
		_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE),
		_falha(ChumGamesHttpResponse.ErrorKind.TIMEOUT),
		_resposta(500),
		_resposta(200, JSON.stringify({"data": {}})),
		_resposta(401),
	]
	var servico := _montar(duplo)
	for i in 4:
		await servico.apagar_meus_dados()
	var apos_401: int = await servico.apagar_meus_dados()
	assert_eq(apos_401, ServicoScript.ResultadoApagar.APAGADO, "C1254: 401 e retry -> APAGADO")
	var desligado := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	desligado.ligado = false
	assert_eq(await desligado.apagar_meus_dados(), ServicoScript.ResultadoApagar.DESLIGADO, "C1254: desligado")
	assert_push_error_count(0, "C1254: nenhum push_error em nenhum dos casos")


func test_c1255_prazo_e_do_transporte_e_o_servico_nao_cria_timer() -> void:
	assert_eq(ChumGamesHttp.DEFAULT_TIMEOUT_SECONDS, 10.0, "C1255: prazo do transporte = 10 s")
	var duplo := DuploApagar.new()
	duplo.segurar = true
	duplo.respostas = [_falha(ChumGamesHttpResponse.ErrorKind.TIMEOUT)]
	var servico := _montar(duplo)
	await wait_process_frames(1)
	var antes := _timers()
	var saida: Array = [-1]
	_rodar.call_deferred(servico, saida)
	await wait_process_frames(3)
	assert_eq(duplo.deletes(), 1, "C1255: o DELETE esta em voo")
	assert_eq(saida[0], -1, "C1255: servico espera o transporte")
	assert_eq(_timers(), antes, "C1255: nenhum Timer proprio durante o await")
	duplo.liberar.emit()
	await wait_until(func() -> bool: return saida[0] != -1, 5.0)
	assert_eq(saida[0], ServicoScript.ResultadoApagar.SEM_CONEXAO, "C1255: TIMEOUT do transporte -> SEM_CONEXAO")
	assert_eq(_timers(), antes, "C1255: nenhum Timer proprio depois")


func test_apagar_nao_remove_caminho_enviado_fora_de_user_nem_o_tmp_dele() -> void:
	var duplo := DuploApagar.new()
	var servico := _montar(duplo)
	var fora := ProjectSettings.globalize_path(SENTINELA_FORA)
	for caminho: String in [fora, fora + ".tmp"]:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_string("sentinela")
		f.close()
	servico.caminho_enviado = fora
	var resultado: int = await servico.apagar_meus_dados()
	assert_eq(resultado, ServicoScript.ResultadoApagar.APAGADO, "apagar com caminho_enviado adversario segue APAGADO")
	assert_true(FileAccess.file_exists(fora), "caminho_enviado fora de user:// intacto (guarda no ponto de uso)")
	assert_true(FileAccess.file_exists(fora + ".tmp"), ".tmp do caminho_enviado fora de user:// intacto")
	assert_false(_local(servico)["recorde_periodo"], "o resto do local foi limpo mesmo assim")


func test_c1256_sucesso_atrasado_depois_do_chamador_desistir_ainda_limpa_e_emite() -> void:
	var duplo := DuploApagar.new()
	duplo.segurar = true
	var servico := _montar(duplo)
	var saida: Array = [-1]
	_rodar.call_deferred(servico, saida)
	await wait_process_frames(3)
	assert_eq(duplo.deletes(), 1, "C1256: o DELETE esta em voo")
	_assert_local_intacto(servico, "C1256 antes da resposta")
	# O chamador (dialogo) foi cancelado e nao olha mais: a resposta chega depois.
	duplo.liberar.emit()
	await wait_until(func() -> bool: return _sinais_apagado[0] > 0, 5.0)
	assert_eq(_sinais_apagado[0], 1, "C1256: dados_apagados emitido 1x")
	assert_false(_local(servico)["recorde_periodo"], "C1256: recorde_periodo.cfg removido")
	assert_false(_local(servico)["envio"], "C1256: ranking_envio_diario.cfg removido")
	assert_eq(saida[0], ServicoScript.ResultadoApagar.APAGADO, "C1256: resultado APAGADO")


# ---- f671 T3: apelido ----


# Duplo do apelido: responde ao PUT /v1/me/nickname, ao GET /v1/me e ao DELETE /v1/me pela fila `respostas` (vazia no
# DELETE = 200 `deleted:true`; vazia nos demais = 400), e ao signUp com uma sessao nova.
class DuploApelido:
	extends ChumGamesHttp
	signal liberar
	var respostas: Array[ChumGamesHttpResponse] = []
	var chamadas: Array[Dictionary] = []
	# Resposta por metodo (PUT/GET) com prioridade sobre `respostas`; o metodo em `segurados` espera `liberar`.
	var por_metodo: Dictionary = {}
	var segurados: Array[String] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk2", "refreshToken": "rt2", "localId": "uid-novo", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		if por_metodo.has(method):
			if segurados.has(method):
				await liberar
			return por_metodo[method]
		if not respostas.is_empty():
			return respostas.pop_front()
		if method == "DELETE":
			return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {"deleted": true}}))
		return ChumGamesHttpResponse.from_status(400, "{}")

	func nickname_puts() -> Array[Dictionary]:
		var puts: Array[Dictionary] = []
		for chamada: Dictionary in chamadas:
			if chamada["method"] == "PUT":
				puts.append(chamada)
		return puts


func _ok_apelido(nickname: Variant) -> ChumGamesHttpResponse:
	return _resposta(200, JSON.stringify({"data": {"uid": "uid-teste", "nickname": nickname}}))


func _erro_api(status: int, codigo: String) -> ChumGamesHttpResponse:
	return _resposta(status, JSON.stringify({"error": {"code": codigo}}))


# Servico ligado ao duplo, com sessao valida em disco, o cache do apelido em user:// de teste e o sinal contado.
func _montar_apelido(duplo: DuploApelido) -> Node:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "id_token", "tk")
	cfg.set_value("session", "refresh_token", "rt")
	cfg.set_value("session", "uid", "uid-teste")
	cfg.set_value("session", "expires_at", Time.get_unix_time_from_system() + 3600.0)
	cfg.save(_caminhos()["sessao"])
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "servico liga com o duplo")
	servico.caminho_apelido = APELIDO_USER
	servico.apelido_alterado.connect(func(nome: String) -> void: _sinais_apelido.append(nome))
	return servico


func _gravar_apelido_previo(nome: String) -> void:
	assert_true(RankingApelidoStore.new(APELIDO_USER).gravar(nome), "apelido previo gravado no cache")


func test_c1288_cache_guarda_o_nickname_devolvido_e_nao_o_digitado() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [_ok_apelido("Ana Bia")]
	var servico := _montar_apelido(duplo)
	var resultado: int = await servico.definir_apelido("  Ana   B ")
	assert_eq(resultado, RankingApelido.ResultadoApelido.SALVO, "C1288: 200 -> SALVO")
	assert_eq(duplo.nickname_puts().size(), 1, "C1288: 1 PUT")
	var corpo: Dictionary = JSON.parse_string(str(duplo.nickname_puts()[0]["body"]))
	assert_eq(str(corpo.get("nickname")), "Ana B", "C1288: corpo enviado normalizado")
	assert_eq(servico.apelido_local(), "Ana Bia", "C1288: cache guarda o nickname devolvido pelo servidor")
	assert_eq(_sinais_apelido, ["Ana Bia"] as Array[String], "C1288: sinal com o nickname devolvido")


func test_c1289_requisicao_e_put_v1_me_nickname_com_corpo_so_com_nickname() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [_ok_apelido("Ana")]
	var servico := _montar_apelido(duplo)
	await servico.definir_apelido("Ana")
	assert_eq(duplo.nickname_puts().size(), 1, "C1289: 1 PUT")
	var put: Dictionary = duplo.nickname_puts()[0]
	assert_true(str(put["url"]).ends_with("/v1/me/nickname"), "C1289: rota /v1/me/nickname")
	var corpo: Dictionary = JSON.parse_string(str(put["body"]))
	assert_eq(corpo.keys(), ["nickname"], "C1289: corpo so com a chave nickname")
	assert_eq(str(corpo["nickname"]), "Ana", "C1289: valor do nickname")


func test_c1290_recusado_e_invalido_deixam_cache_e_sinal_inalterados() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [_erro_api(422, "PROFANE_NICKNAME"), _erro_api(400, "INVALID_NICKNAME")]
	var servico := _montar_apelido(duplo)
	_gravar_apelido_previo("Zeca")
	var recusado: int = await servico.definir_apelido("Palavrao")
	assert_eq(recusado, RankingApelido.ResultadoApelido.RECUSADO, "C1290: 422 PROFANE_NICKNAME -> RECUSADO")
	assert_eq(servico.apelido_local(), "Zeca", "C1290: cache inalterado apos RECUSADO")
	var invalido: int = await servico.definir_apelido("@@@")
	assert_eq(invalido, RankingApelido.ResultadoApelido.INVALIDO, "C1290: 400 INVALID_NICKNAME -> INVALIDO")
	assert_eq(servico.apelido_local(), "Zeca", "C1290: cache inalterado apos INVALIDO")
	assert_eq(_sinais_apelido.size(), 0, "C1290: nenhuma emissao de apelido_alterado")


func test_c1291_offline_e_timeout_viram_sem_conexao_sem_gravar_e_o_retry_salva() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [
		_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE),
		_falha(ChumGamesHttpResponse.ErrorKind.TIMEOUT),
		_ok_apelido("Ana"),
	]
	var servico := _montar_apelido(duplo)
	for nome: String in ["OFFLINE", "TIMEOUT"]:
		var resultado: int = await servico.definir_apelido("Ana")
		assert_eq(resultado, RankingApelido.ResultadoApelido.SEM_CONEXAO, "C1291: %s -> SEM_CONEXAO" % nome)
		assert_false(FileAccess.file_exists(APELIDO_USER), "C1291: %s nao cria o arquivo do apelido" % nome)
		assert_eq(_sinais_apelido.size(), 0, "C1291: %s sem sinal" % nome)
	var retry: int = await servico.definir_apelido("Ana")
	assert_eq(retry, RankingApelido.ResultadoApelido.SALVO, "C1291: repetir com conexao -> SALVO")
	assert_eq(servico.apelido_local(), "Ana", "C1291: retry grava o cache")


func test_c1292_500_e_envelope_sem_data_viram_erro_servidor_com_cache_inalterado() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [_resposta(500), _resposta(200, JSON.stringify({"ok": true}))]
	var servico := _montar_apelido(duplo)
	_gravar_apelido_previo("Zeca")
	for nome: String in ["500", "200 sem data"]:
		var resultado: int = await servico.definir_apelido("Ana")
		assert_eq(resultado, RankingApelido.ResultadoApelido.ERRO_SERVIDOR, "C1292: %s -> ERRO_SERVIDOR" % nome)
		assert_eq(servico.apelido_local(), "Zeca", "C1292: %s deixa o cache" % nome)
	assert_eq(_sinais_apelido.size(), 0, "C1292: sem sinal")


func test_c1293_desligado_devolve_desligado_sem_requisicao_e_sem_arquivo() -> void:
	var duplo := DuploApelido.new()
	# O addon tem client (e o duplo), mas o servico esta desligado: so o guarda do servico impede a requisicao.
	assert_true(ChumGames.configure(_config(), duplo, _caminho("sessao.cfg"), _caminho("fila.json")), "addon com duplo")
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	servico.caminho_apelido = APELIDO_USER
	assert_false(servico.ligado, "servico desligado")
	var resultado: int = await servico.definir_apelido("Ana")
	assert_eq(resultado, RankingApelido.ResultadoApelido.DESLIGADO, "C1293: desligado -> DESLIGADO")
	assert_eq(duplo.chamadas.size(), 0, "C1293: nenhuma requisicao ao duplo")
	assert_false(FileAccess.file_exists(APELIDO_USER), "C1293: nenhum arquivo do apelido")


func test_c1294_apagar_com_sucesso_limpa_o_apelido_e_emite_vazio_e_com_falha_mantem() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [_resposta(500)]
	var servico := _montar_apelido(duplo)
	servico.caminho_enviado = ENVIADO_USER
	servico.relogio_dia = func() -> int: return 20000
	_gravar_apelido_previo("Zeca")
	var falha: int = await servico.apagar_meus_dados()
	assert_eq(falha, ServicoScript.ResultadoApagar.ERRO_SERVIDOR, "C1294: DELETE 500 -> ERRO_SERVIDOR")
	assert_eq(servico.apelido_local(), "Zeca", "C1294: falha mantem o cache")
	assert_eq(_sinais_apelido.size(), 0, "C1294: falha sem sinal")
	var sucesso: int = await servico.apagar_meus_dados()
	assert_eq(sucesso, ServicoScript.ResultadoApagar.APAGADO, "C1294: DELETE ok -> APAGADO")
	assert_eq(servico.apelido_local(), "", "C1294: sucesso limpa o apelido local")
	assert_eq(_sinais_apelido, [""] as Array[String], "C1294: apelido_alterado(\"\") emitido")


func test_c1295_carregar_apelido_grava_limpa_e_ignora_falha_de_rede() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [
		_ok_apelido("Zeca"),
		_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE),
		_ok_apelido(null),
	]
	var servico := _montar_apelido(duplo)
	var gravou: int = await servico.carregar_apelido()
	assert_eq(gravou, RankingApelido.ResultadoApelido.SALVO, "C1295: nickname Zeca -> SALVO")
	assert_eq(servico.apelido_local(), "Zeca", "C1295: nickname Zeca grava o cache")
	assert_eq(_sinais_apelido, ["Zeca"] as Array[String], "C1295: sinal com Zeca")
	var falhou: int = await servico.carregar_apelido()
	assert_eq(falhou, RankingApelido.ResultadoApelido.SEM_CONEXAO, "C1295: falha de rede -> SEM_CONEXAO")
	assert_eq(servico.apelido_local(), "Zeca", "C1295: falha de rede nao mexe no cache")
	assert_eq(_sinais_apelido.size(), 1, "C1295: falha de rede sem sinal")
	await servico.carregar_apelido()
	assert_eq(servico.apelido_local(), "", "C1295: nickname null limpa o cache")
	assert_eq(_sinais_apelido, ["Zeca", ""] as Array[String], "C1295: nickname null emite vazio")
	assert_eq(duplo.chamadas.filter(func(c: Dictionary) -> bool: return c["method"] == "GET").size(), 3, "C1295: GET /v1/me")


func _definir_em_voo(servico: Node, nome: String, saida: Array) -> void:
	saida[0] = await servico.definir_apelido(nome)


func _carregar_em_voo(servico: Node, saida: Array) -> void:
	saida[0] = await servico.carregar_apelido()


# Servico com o apagar configurado (caminhos do jogo em user:// de teste) e o metodo `metodo` segurado no duplo.
func _montar_com_metodo_segurado(duplo: DuploApelido, metodo: String, resposta: ChumGamesHttpResponse) -> Node:
	duplo.por_metodo[metodo] = resposta
	duplo.segurados = [metodo] as Array[String]
	var servico := _montar_apelido(duplo)
	servico.caminho_enviado = ENVIADO_USER
	servico.relogio_dia = func() -> int: return 20000
	return servico


func test_definir_apelido_em_voo_nao_regrava_o_cache_depois_de_um_apagar_bem_sucedido() -> void:
	var duplo := DuploApelido.new()
	var servico := _montar_com_metodo_segurado(duplo, "PUT", _ok_apelido("Ana"))
	var saida: Array = [-1]
	_definir_em_voo.call_deferred(servico, "Ana", saida)
	await wait_process_frames(3)
	assert_eq(duplo.nickname_puts().size(), 1, "T3.corr1: o PUT do apelido esta em voo")
	var apagou: int = await servico.apagar_meus_dados()
	assert_eq(apagou, ServicoScript.ResultadoApagar.APAGADO, "T3.corr1: apagar com sucesso durante o voo")
	assert_eq(_sinais_apelido, [""] as Array[String], "T3.corr1: so o vazio do apagar foi emitido ate aqui")
	duplo.liberar.emit()
	await wait_until(func() -> bool: return saida[0] != -1, 5.0)
	assert_eq(servico.apelido_local(), "", "T3.corr1: resposta tardia nao regrava o cache apagado")
	assert_false(FileAccess.file_exists(APELIDO_USER), "T3.corr1: arquivo do apelido continua inexistente")
	assert_eq(_sinais_apelido, [""] as Array[String], "T3.corr1: nenhum apelido_alterado(Ana) depois do vazio")
	assert_eq(saida[0], RankingApelido.ResultadoApelido.ERRO_SERVIDOR, "T3.corr1: resposta descartada -> ERRO_SERVIDOR")


func test_carregar_apelido_em_voo_nao_regrava_o_cache_depois_de_um_apagar_bem_sucedido() -> void:
	var duplo := DuploApelido.new()
	var servico := _montar_com_metodo_segurado(duplo, "GET", _ok_apelido("Zeca"))
	var saida: Array = [-1]
	_carregar_em_voo.call_deferred(servico, saida)
	await wait_process_frames(3)
	assert_eq(duplo.chamadas.filter(func(c: Dictionary) -> bool: return c["method"] == "GET").size(), 1, "T3.corr1: o GET esta em voo")
	var apagou: int = await servico.apagar_meus_dados()
	assert_eq(apagou, ServicoScript.ResultadoApagar.APAGADO, "T3.corr1: apagar com sucesso durante o voo")
	duplo.liberar.emit()
	await wait_until(func() -> bool: return saida[0] != -1, 5.0)
	assert_eq(servico.apelido_local(), "", "T3.corr1: perfil tardio nao regrava o cache apagado")
	assert_false(FileAccess.file_exists(APELIDO_USER), "T3.corr1: arquivo do apelido continua inexistente (GET)")
	assert_eq(_sinais_apelido, [""] as Array[String], "T3.corr1: nenhum apelido_alterado(Zeca) depois do vazio")
	assert_eq(saida[0], RankingApelido.ResultadoApelido.ERRO_SERVIDOR, "T3.corr1: perfil descartado -> ERRO_SERVIDOR")


func test_c1296_nenhuma_chamada_do_apelido_gera_push_error_nem_timer() -> void:
	var duplo := DuploApelido.new()
	duplo.respostas = [
		_ok_apelido("Ana"),
		_erro_api(422, "PROFANE_NICKNAME"),
		_erro_api(400, "INVALID_NICKNAME"),
		_falha(ChumGamesHttpResponse.ErrorKind.OFFLINE),
		_resposta(500),
		_ok_apelido("Zeca"),
		_ok_apelido(null),
	]
	var servico := _montar_apelido(duplo)
	await wait_process_frames(1)
	var antes := _timers()
	for i in 5:
		await servico.definir_apelido("Ana")
	await servico.carregar_apelido()
	await servico.carregar_apelido()
	var desligado := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_eq(await desligado.definir_apelido("Ana"), RankingApelido.ResultadoApelido.DESLIGADO, "C1296: desligado")
	assert_eq(_timers(), antes, "C1296: nenhum Timer proprio")
	assert_push_error_count(0, "C1296: nenhum push_error em nenhum dos casos")


# ---- f693 T2: envio_da_partida_concluido (desfecho atribuido a UMA partida) ----


# Duplo que responde ao POST de score com `status_score` (signUp sempre 200).
class DuploEstado:
	extends ChumGamesHttp
	var status_score: int = 200
	var chamadas: Array[Dictionary] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk", "refreshToken": "rt", "localId": "uid-teste", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		return ChumGamesHttpResponse.from_status(status_score, JSON.stringify({"data": {}}))


func _servico_com_duplo(duplo: ChumGamesHttp) -> Node:
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_true(servico.usar(_config(), duplo, _caminhos()), "config valida liga")
	return servico


func _ouvir_partida(servico: Node) -> Array:
	var recebidos: Array = []
	servico.envio_da_partida_concluido.connect(
		func(id: int, estado: int, codigo: String) -> void: recebidos.append([id, estado, codigo])
	)
	return recebidos


func test_c1415_sem_esperar_devolve_id_distinto_por_chamada_e_o_sinal_traz_o_id_da_propria_chamada() -> void:
	var servico := _servico_com_duplo(DuploEstado.new())
	var recebidos := _ouvir_partida(servico)
	var id_a: int = servico.enviar_partida_sem_esperar("classico", 5, 1000, 1)
	var id_b: int = servico.enviar_partida_sem_esperar("puro", 6, 1000, 2)
	assert_ne(id_a, id_b, "C1415: 2 chamadas seguidas devolvem ids diferentes")
	await wait_until(func() -> bool: return recebidos.size() >= 2, 5.0)
	assert_eq(recebidos.size(), 2, "C1415: 1 sinal por chamada")
	var ids: Array = recebidos.map(func(r: Array) -> int: return r[0])
	ids.sort()
	var esperados: Array = [id_a, id_b]
	esperados.sort()
	assert_eq(ids, esperados, "C1415: cada sinal traz o id devolvido a sua chamada")


func test_c1415_o_sinal_de_cada_chamada_traz_o_id_correspondente_e_nao_o_da_outra() -> void:
	var servico := _servico_com_duplo(DuploEstado.new())
	var recebidos := _ouvir_partida(servico)
	var id_a: int = servico.enviar_partida_sem_esperar("classico", 5, 1000, 1)
	await wait_until(func() -> bool: return recebidos.size() >= 1, 5.0)
	assert_eq(recebidos[0][0], id_a, "C1415: o 1o sinal e o id da 1a chamada")
	var id_b: int = servico.enviar_partida_sem_esperar("classico", 7, 1000, 1)
	await wait_until(func() -> bool: return recebidos.size() >= 2, 5.0)
	assert_eq(recebidos[1][0], id_b, "C1415: o 2o sinal e o id da 2a chamada")
	assert_ne(recebidos[0][0], recebidos[1][0], "C1415: ids diferentes entre os sinais")


func test_c1416_sent_dropped_e_erro_chegam_ao_sinal_com_o_estado_certo_e_codigo_so_em_erro() -> void:
	var duplo := DuploEstado.new()
	var servico := _servico_com_duplo(duplo)
	var recebidos := _ouvir_partida(servico)
	await servico.enviar_partida("classico", 5, 1000, 1, -1, 11)
	assert_eq(recebidos, [[11, int(ChumGamesClient.SubmitState.SENT), ""]], "C1416: SENT com codigo vazio")
	recebidos.clear()
	duplo.status_score = 404
	await servico.enviar_partida("puro", 5, 1000, 1, -1, 12)
	assert_eq(recebidos, [[12, int(ChumGamesClient.SubmitState.DROPPED), ""]], "C1416: DROPPED com codigo vazio")
	recebidos.clear()
	await servico.enviar_partida("", 5, 1000, 1, -1, 13)
	assert_eq(recebidos.size(), 1, "C1416: ERROR emite 1 sinal")
	assert_eq(recebidos[0][0], 13, "C1416: ERROR com o id da chamada")
	assert_eq(recebidos[0][1], int(ChumGamesClient.SubmitState.ERROR), "C1416: estado ERROR")
	assert_ne(recebidos[0][2], "", "C1416: ERROR leva o error_code")


func test_c1416_queued_chega_ao_sinal_com_codigo_vazio() -> void:
	var duplo := DuploHttp.new()
	duplo.modo = "offline"
	var servico := _servico_com_duplo(duplo)
	var recebidos := _ouvir_partida(servico)
	await servico.enviar_partida("classico", 5, 1000, 1, -1, 21)
	assert_eq(recebidos, [[21, int(ChumGamesClient.SubmitState.QUEUED), ""]], "C1416: QUEUED com codigo vazio")


func test_c1417_desligado_emite_erro_not_configured_com_o_id_da_chamada_sem_escuta_ligada() -> void:
	var servico := _servico(SINAIS_LIVRES, _caminho("nao_existe.cfg"))
	assert_false(servico.ligado, "servico desligado")
	var recebidos := _ouvir_partida(servico)
	var id: int = servico.enviar_partida_sem_esperar("classico", 5, 1000, 1)
	await wait_until(func() -> bool: return recebidos.size() >= 1, 5.0)
	assert_eq(recebidos, [[id, int(ChumGamesClient.SubmitState.ERROR), "NOT_CONFIGURED"]], "C1417: ERROR/NOT_CONFIGURED com o id da chamada")
