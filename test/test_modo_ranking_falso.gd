extends GutTest

# f752 T16: seam de debug `?ranking=falso` (ModoRankingFalso), servico ligado pelo seam e transporte falso
# (RankingBackendFalso). Nenhuma rede, nenhum HTTPRequest, nada no user:// real do jogador: caminhos de teste proprios.
# Cenarios C1728 a C1732.

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_AUTOMACAO := {"gut": true, "display": "windows", "game_bot_spec": "", "webdriver": true}
const APELIDO_USER := "user://gecko_t16_apelido_teste.cfg"
const ENVIADO_USER := "user://gecko_t16_enviado_teste.cfg"
const SENTINELA := "[sentinela]\nvalor=\"jogador\"\n"
const URL_API := "https://ranking-falso.exemplo.test/api"
const GAME := "/v1/games/gecko-jump"
# Arquivo extra da lista de dados locais do jogador (`RankingDadosLocais`): um apagar comum o removeria
const EXTRA_USER := "user://gecko_t16_extra_teste.cfg"

var _dir: String = ""
var _sentinelas: Array[String] = []


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t16_falso_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_sentinelas.clear()


func after_each() -> void:
	ChumGames.configure(null)
	# O teardown do addon libera o backend com queue_free: espera o frame para ele nao sobrar como orfao.
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)
	for caminho: String in [APELIDO_USER, APELIDO_USER + ".tmp", ENVIADO_USER, ENVIADO_USER + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	for caminho: String in _sentinelas:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	RankingDadosLocais.restaurar_lista()


# Servico novo na arvore com o seam e os caminhos injetados (o `_ready` roda no add_child).
func _servico(raw: Variant, debug: bool) -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_AUTOMACAO
	servico.fonte_modo_falso = func() -> Variant: return raw
	servico.is_debug = debug
	servico.caminho_config = _dir.path_join("nao_existe.cfg")
	servico.caminhos_iniciais = {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	servico.caminho_apelido = APELIDO_USER
	servico.caminho_enviado = ENVIADO_USER
	servico.aviso = func(_mensagem: String) -> void: pass
	add_child_autofree(servico)
	return servico


func _backend() -> RankingBackendFalso:
	var backend := RankingBackendFalso.new()
	autofree(backend)
	return backend


func _pedir(backend: RankingBackendFalso, metodo: String, caminho: String, corpo: String = "") -> ChumGamesHttpResponse:
	return await backend.request(metodo, URL_API + caminho, PackedStringArray(), corpo)


func _escrever_sentinela(caminho: String) -> void:
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string(SENTINELA)
	arquivo.close()
	_sentinelas.append(caminho)


func test_c1728_falso_em_debug_liga_e_em_release_nunca() -> void:
	assert_true(ModoRankingFalso.decide("falso", true), "C1728: falso em debug liga")
	assert_false(ModoRankingFalso.decide("falso", false), "C1728: release nunca liga, mesmo com falso")
	assert_eq(ModoRankingFalso.VALOR_LIGADO, "falso", "C1728: o valor do parametro e contrato dos roteiros")


func test_c1729_valores_nao_reconhecidos_nao_ligam() -> void:
	var invalidos: Array = [null, "", "Falso", "FALSO", "falso ", " falso", "1", "true", "falso|x", 1, 1.0, true, ["falso"]]
	for raw in invalidos:
		assert_false(ModoRankingFalso.decide(raw, true), "C1729: %s nao liga" % str(raw))
	assert_true(ModoRankingFalso.decide("falso", true), "C1729: so a string exata liga")


func test_c1730_servico_liga_com_o_seam_sob_automacao_e_sem_ele_segue_desligado() -> void:
	var com_seam := _servico("falso", true)
	assert_true(com_seam.ligado, "C1730: com o seam e sinais de automacao o servico liga")
	assert_eq(com_seam.motivo_desligado, "", "C1730: ligado pelo seam, motivo_desligado vazio")
	assert_true(com_seam.ligado_falso, "C1730: marcado como ligado pelo backend falso")
	var sem_seam := _servico(null, true)
	assert_false(sem_seam.ligado, "C1730: sem o seam os mesmos sinais mantem desligado")
	assert_eq(sem_seam.motivo_desligado, RankingDesligamento.MOTIVO_GUT, "C1730: sem o seam o motivo e o do decisor (gut)")
	var release := _servico("falso", false)
	assert_false(release.ligado, "C1730: em release o seam nao liga")
	assert_false(release.motivo_desligado.is_empty(), "C1730: em release o motivo do decisor segue")
	assert_false(release.ligado_falso, "C1730: release nunca usa o backend falso")


func test_c1731_transporte_falso_responde_sem_rede_campo_a_campo() -> void:
	var backend := _backend()
	var sessao := await _pedir(backend, "POST", "/identitytoolkit/v1/accounts:signUp?key=x")
	assert_true(sessao.ok, "C1731: signUp ok")
	assert_eq(String((sessao.json as Dictionary)["localId"]), RankingBackendFalso.UID, "C1731: signUp devolve o uid falso")
	var salvo := await _pedir(backend, "PUT", "/v1/me/nickname", JSON.stringify({"nickname": "gecko"}))
	assert_true(salvo.ok, "C1731: apelido valido ok")
	assert_eq(salvo.status, 200, "C1731: apelido valido 200")
	assert_eq(String(((salvo.json as Dictionary)["data"] as Dictionary)["nickname"]), "gecko", "C1731: o apelido volta no data")
	var recusado := await _pedir(backend, "PUT", "/v1/me/nickname", JSON.stringify({"nickname": RankingBackendFalso.APELIDO_RECUSADO}))
	assert_false(recusado.ok, "C1731: apelido recusado nao e ok")
	assert_eq(recusado.status, 422, "C1731: apelido recusado 422")
	assert_eq(String(((recusado.json as Dictionary)["error"] as Dictionary)["code"]), "PROFANE_NICKNAME", "C1731: codigo PROFANE_NICKNAME")
	var lista := await _pedir(backend, "GET", GAME + "/leaderboard?modeId=classico&scope=all&limit=20")
	var itens: Array = ((lista.json as Dictionary)["data"] as Dictionary)["items"]
	assert_eq(itens.size(), 6, "C1731: a lista tem 6 linhas")
	var do_jogador: Array = itens.filter(func(item: Dictionary) -> bool: return int(item["rank"]) == RankingBackendFalso.POSICAO_JOGADOR)
	assert_eq(do_jogador.size(), 1, "C1731: 1 linha na posicao fixa do jogador")
	assert_eq(String((do_jogador[0] as Dictionary)["nickname"]), "gecko", "C1731: a lista traz o apelido do jogador")
	assert_eq(int((do_jogador[0] as Dictionary)["score"]), RankingBackendFalso.PONTOS_JOGADOR, "C1731: pontos fixos do jogador")
	var meu := await _pedir(backend, "GET", GAME + "/leaderboard/me?modeId=classico&scope=weekly")
	var meu_data: Dictionary = (meu.json as Dictionary)["data"]
	assert_eq(int(meu_data["rank"]), RankingBackendFalso.POSICAO_JOGADOR, "C1731: my_rank na mesma posicao da lista")
	assert_eq(String(meu_data["scope"]), "weekly", "C1731: o escopo pedido volta no my_rank")
	var apagado := await _pedir(backend, "DELETE", "/v1/me")
	assert_true(apagado.ok, "C1731: apagar ok")
	assert_eq((((apagado.json as Dictionary)["data"]) as Dictionary)["deleted"], true, "C1731: deleted true")
	assert_eq(backend.apelido, "", "C1731: apagar limpa o apelido do backend")
	assert_eq(backend.chamadas.size(), 6, "C1731: todas as chamadas ficaram so no espiao do backend")
	assert_eq(backend.get_child_count(), 0, "C1731: nenhum HTTPRequest criado (filhos do transporte)")
	assert_eq(backend.pending_count(), 0, "C1731: nenhuma chamada de rede pendente")
	# Pelo servico real (addon por cima do backend): sucesso e recusa mapeados pela UI do apelido
	var servico := _servico("falso", true)
	assert_eq(await servico.definir_apelido("gecko"), RankingApelido.ResultadoApelido.SALVO, "C1731: servico salva o apelido")
	assert_eq(await servico.definir_apelido(RankingBackendFalso.APELIDO_RECUSADO), RankingApelido.ResultadoApelido.RECUSADO, "C1731: servico recebe a recusa previsivel")


func test_c1732_lista_marca_1_linha_do_jogador_e_apagar_nao_toca_o_user_real() -> void:
	var servico := _servico("falso", true)
	assert_true(servico.ligado, "fixture: servico ligado pelo seam")
	var tela := RankingTela.new()
	add_child_autofree(tela)
	tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	tela.configurar_ranking(true)
	tela.configurar_ja_enviado(false)
	tela.abrir("classico", "all")
	for _i in 30:
		if tela.estado_atual() == RankingTelaDados.Estado.LISTA:
			break
		await get_tree().process_frame
	assert_eq(tela.estado_atual(), RankingTelaDados.Estado.LISTA, "C1732: a tela chegou na lista")
	var em_foco: int = 0
	for i in tela.total_linhas():
		if tela.estado_linha(i) == "foco":
			em_foco += 1
	assert_eq(em_foco, 1, "C1732: exatamente 1 linha do jogador em foco")
	assert_eq(tela.linhas_em_foco(), 1, "C1732: linhas_em_foco da tela = 1")
	tela.fechar(true)
	# Apagar: sucesso, o cache do apelido do servico (caminho de teste) sai e os arquivos padrao do jogador ficam
	# Sentinela na lista de dados locais (so o seam a preserva); o apelido padrao so entra se o GUT o isolou do real
	RankingDadosLocais.acrescentar_caminho(EXTRA_USER)
	_escrever_sentinela(EXTRA_USER)
	var apelido_padrao_isolado: bool = RankingApelidoStore.caminho_padrao() != RankingApelidoStore.CAMINHO_PADRAO
	if apelido_padrao_isolado:
		_escrever_sentinela(RankingApelidoStore.caminho_padrao())
	assert_eq(await servico.definir_apelido("gecko"), RankingApelido.ResultadoApelido.SALVO, "fixture: apelido salvo")
	assert_eq(servico.apelido_local(), "gecko", "fixture: cache do apelido de teste gravado")
	var resultado: int = await servico.apagar_meus_dados()
	assert_eq(resultado, RankingService.ResultadoApagar.APAGADO, "C1732: apagar devolve sucesso")
	assert_eq(servico.apelido_local(), "", "C1732: o cache de teste do apelido foi limpo")
	assert_true(FileAccess.file_exists(EXTRA_USER), "C1732: o arquivo da lista de dados do jogador nao foi tocado")
	if apelido_padrao_isolado:
		assert_true(FileAccess.file_exists(RankingApelidoStore.caminho_padrao()), "C1732: o apelido padrao do jogador nao foi tocado")
