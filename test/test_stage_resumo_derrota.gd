extends GutTest

# f673 T3: a Stage guarda o resumo do envio ao ranking para o overlay de derrota. O envio vive no autoload e o transporte
# duplo nunca responde (`nunca`): o unico sinal `envio_da_partida_concluido` que a Stage ve e o que o teste emite. O prazo de 10 s
# usa tempo simulado (`_avancar_prazo_resumo`). O overlay (T4/T5) nao entra aqui: o estado e as linhas expostos pela
# Stage sao o que ele le.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const UNIX_FIXO := 1766000000.0
const Estado = RankingResumoDerrota.Estado

var _dir: String = ""
var _duplo: DuploHttp = null
var _recordes: RecordePeriodoStore = null
var _stages: Array[Node] = []
var _modo_original: StringName
var _dia_inicial_original: int
var _teste_habilitado_original: bool
var _espelho_original: bool
var _sem_derrota_original: bool
var _flags_originais: Dictionary = {}
var _motivo_original: String
var _flush_original: int


# Transporte duplo que nunca responde: nenhum envio conclui sozinho. f673 T3b: `rank` != "nunca" faz so o GET da posicao
# (`get_my_rank`) responder ("12" = posicao 12, "nula" = `data` nula, "erro" = sem rede); o resto segue sem resposta.
class DuploHttp:
	extends ChumGamesHttp
	signal nunca
	var rank: String = "nunca"
	var gets: Array[String] = []

	func request(
		method: String, url: String, _headers: PackedStringArray, _body: String
	) -> ChumGamesHttpResponse:
		if rank != "nunca" and url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk", "refreshToken": "rt", "localId": "uid-teste", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		if rank != "nunca" and method == "GET":
			gets.append(url)
			if rank == "12":
				return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {"rank": 12, "score": 10}}))
			if rank == "nula":
				return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": null}))
			return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, "sem rede")
		await nunca
		return null


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t3_resumo_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_modo_original = Global.get_modo_jogo()
	_dia_inicial_original = Global.dia_inicial
	_teste_habilitado_original = Global.modos_teste_habilitado
	_espelho_original = Global.tutorial_visto_espelho
	_sem_derrota_original = Global.sem_derrota
	_motivo_original = RankingService.motivo_desligado
	_flush_original = RankingService.flush_disparos
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	Global.isolar_recordes()
	_flags_originais = {
		"progresso_inicial": Global.progresso_inicial,
		"power_up_inicial": Global.power_up_inicial,
		"tempo_inicial_s": Global.tempo_inicial_s,
		"moldura_fixa": Global.moldura_fixa,
		"moldura_lenta": Global.moldura_lenta,
		"seed_forcada": Global.seed_forcada,
	}
	Global.progresso_inicial = 0.0
	Global.power_up_inicial = ""
	Global.tempo_inicial_s = 0.0
	Global.moldura_fixa = false
	Global.moldura_lenta = false
	Global.seed_forcada = false
	Global.modos_teste_habilitado = false
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	Global.sem_derrota = false
	assert_false(Global.partida_de_debug(), "fixture: nenhuma flag de debug ligada")
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stages = []
	_duplo = DuploHttp.new()
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo.cfg"))
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	RankingService.ultimo_codigo_erro = ""
	var caminhos := {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	assert_true(RankingService.usar(_config(), _duplo, caminhos), "fixture: o servico ligou com o duplo")


func after_each() -> void:
	get_tree().paused = false
	_liberar_stages()
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
	Global.ranking_ao_nascer_modo = ""
	Global.set_modo_jogo(_modo_original, false)
	Global.dia_inicial = _dia_inicial_original
	Global.modos_teste_habilitado = _teste_habilitado_original
	Global.tutorial_visto_espelho = _espelho_original
	Global.sem_derrota = _sem_derrota_original
	Global.progresso_inicial = _flags_originais["progresso_inicial"]
	Global.power_up_inicial = _flags_originais["power_up_inicial"]
	Global.tempo_inicial_s = _flags_originais["tempo_inicial_s"]
	Global.moldura_fixa = _flags_originais["moldura_fixa"]
	Global.moldura_lenta = _flags_originais["moldura_lenta"]
	Global.seed_forcada = _flags_originais["seed_forcada"]
	Global.platforms = []
	MusicManager.definir_pausado(false)
	ChumGames.configure(null)
	RankingService.ligado = false
	RankingService.motivo_desligado = _motivo_original
	RankingService.flush_disparos = _flush_original
	RankingService.caminho_enviado = ""
	RankingService.ultimo_codigo_erro = ""
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	# O teardown do addon libera o duplo com queue_free: espera o frame para ele nao sobrar como orfao.
	await get_tree().process_frame
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


func _liberar_stages() -> void:
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	_stages = []


func _config() -> ChumGamesConfig:
	return ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")


func _stage(id: StringName) -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(id, false)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: pass
	stage.recorde_periodo = _recordes
	stage.relogio_ranking = func() -> float: return UNIX_FIXO
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	return stage


# Derrota por queda com `pontos` (o envio fica deferido; nenhum sinal sai sozinho).
func _derrotar(stage: Node, pontos: int = 10) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = 0.0
	stage._encerrar_partida(stage.player)


# Uma derrota grava o recorde geral e o de periodo: a partida seguinte do mesmo teste parte de recordes zerados (senao
# vira `sem_recorde`).
func _zerar_recordes() -> void:
	Global.isolar_recordes()
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo_%d.cfg" % Time.get_ticks_usec()))


# f693 T2b: o resumo ouve so o desfecho do envio da propria partida (`envio_da_partida_concluido`). O id da Stage em
# teste e o ultimo entregue pelo servico; `delta_id` != 0 emite o sinal de outro envio (antes do disparo, o proximo id).
# O codigo do erro viaja no proprio sinal; `ultimo_codigo_erro` fica vazio de proposito (a Stage nao o le mais).
func _emitir(estado_envio: int, codigo: String = "", delta_id: int = 0) -> void:
	RankingService.ultimo_codigo_erro = ""
	RankingService.envio_da_partida_concluido.emit(RankingService._ultimo_id_partida + delta_id, estado_envio, codigo)


func test_c1388_ranking_desligado_resolve_na_hora_sem_sinal() -> void:
	RankingService.ligado = false
	var stage := _stage(GameModes.ID_CLASSICO)
	var mudancas: Array = []
	stage.resumo_derrota_mudou.connect(func() -> void: mudancas.append(1))
	_derrotar(stage)
	assert_eq(stage.resumo_derrota_estado(), Estado.OCULTO, "C1388: desligado resolve OCULTO sem esperar sinal")
	assert_ne(stage.resumo_derrota_estado(), Estado.ENVIANDO, "C1388: nunca fica Enviando com o servico desligado")
	assert_eq(stage.resumo_derrota_linhas(), ["", ""] as Array[String], "C1388: as 2 linhas ficam vazias")
	assert_eq(mudancas.size(), 0, "C1388: OCULTO ja e o estado inicial, sem mudanca anunciada")


func test_c1389_sem_recorde_e_diario_ja_enviado_resolvem_na_hora_com_estado_proprio() -> void:
	Global.keeper_do_modo(GameModes.ID_CLASSICO).set_score(50)
	_recordes.registrar(
		"classico", RankingPeriodo.chave_dia(UNIX_FIXO), RankingPeriodo.chave_semana(UNIX_FIXO), 20
	)
	var sem_recorde := _stage(GameModes.ID_CLASSICO)
	_derrotar(sem_recorde, 10)
	assert_eq(sem_recorde.resumo_derrota_estado(), Estado.SEM_RECORDE, "C1389: sem_recorde -> estado proprio")
	assert_eq(sem_recorde.resumo_derrota_linhas()[0], "Nao foi recorde hoje", "C1389: texto de sem recorde")
	_liberar_stages()
	RankingService.marcar_enviado_hoje()
	var diario := _stage(GameModes.ID_DIARIO)
	_derrotar(diario, 10)
	assert_eq(diario.resumo_derrota_estado(), Estado.DIARIO_JA_ENVIADO, "C1389: diario ja enviado -> estado proprio")
	assert_eq(diario.resumo_derrota_linhas()[0], "Ja enviado hoje", "C1389: texto de diario ja enviado")


func _esperado_por_envio() -> Array[Dictionary]:
	var itens: Array[Dictionary] = [
		{"estado": ChumGamesClient.SubmitState.SENT, "codigo": "", "esperado": Estado.ENVIADO},
		{"estado": ChumGamesClient.SubmitState.QUEUED, "codigo": "", "esperado": Estado.NA_FILA},
		{"estado": ChumGamesClient.SubmitState.DROPPED, "codigo": "", "esperado": Estado.DESCARTADO},
		{"estado": ChumGamesClient.SubmitState.ERROR, "codigo": "OFFLINE", "esperado": Estado.NA_FILA},
	]
	return itens


func test_c1390_sinal_antes_da_abertura_do_overlay_abre_com_o_estado_final() -> void:
	for item: Dictionary in _esperado_por_envio():
		_zerar_recordes()
		var stage := _stage(GameModes.ID_CLASSICO)
		_derrotar(stage)
		assert_eq(stage.resumo_derrota_estado(), Estado.ENVIANDO, "C1390: ate o sinal o resumo e Enviando")
		_emitir(int(item["estado"]), String(item["codigo"]))
		stage._on_animacao_derrota_terminou()
		assert_eq(
			stage.resumo_derrota_estado(), int(item["esperado"]), "C1390: estado %s ja resolvido na abertura" % item["estado"]
		)
		_liberar_stages()


func test_c1391_sinal_depois_da_abertura_muda_o_texto_no_mesmo_lugar() -> void:
	for item: Dictionary in _esperado_por_envio():
		_zerar_recordes()
		var stage := _stage(GameModes.ID_CLASSICO)
		_derrotar(stage)
		stage._on_animacao_derrota_terminou()
		var mudancas: Array = []
		stage.resumo_derrota_mudou.connect(func() -> void: mudancas.append(1))
		assert_eq(stage.resumo_derrota_linhas()[0], "Enviando...", "C1391: o overlay abre em Enviando")
		_emitir(int(item["estado"]), String(item["codigo"]))
		assert_eq(
			stage.resumo_derrota_estado(), int(item["esperado"]), "C1391: estado %s apos a abertura" % item["estado"]
		)
		assert_ne(stage.resumo_derrota_linhas()[0], "Enviando...", "C1391: a linha 1 mudou depois da abertura")
		assert_eq(mudancas.size(), 1, "C1391: uma mudanca anunciada ao overlay aberto")
		_liberar_stages()


func test_c1392_sinal_de_outro_modo_e_anterior_ao_disparo_sao_ignorados() -> void:
	var antes := _stage(GameModes.ID_CLASSICO)
	_emitir(int(ChumGamesClient.SubmitState.SENT), "", 1)
	_derrotar(antes)
	assert_eq(antes.resumo_derrota_estado(), Estado.ENVIANDO, "C1392: sinal anterior ao disparo ignorado")
	_liberar_stages()
	_zerar_recordes()
	var outro := _stage(GameModes.ID_CLASSICO)
	_derrotar(outro)
	_emitir(int(ChumGamesClient.SubmitState.SENT), "", 1)
	assert_eq(outro.resumo_derrota_estado(), Estado.ENVIANDO, "C1392: sinal de outro id ignorado")
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	assert_eq(outro.resumo_derrota_estado(), Estado.ENVIADO, "C1392: o sinal do modo da partida vale")


func test_c1393_prazo_de_10_s_cai_em_na_fila_e_sinal_tardio_ainda_atualiza() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	_derrotar(stage)
	stage._avancar_prazo_resumo(9.0)
	assert_eq(stage.resumo_derrota_linhas()[0], "Enviando...", "C1393: com 9 s o texto segue Enviando...")
	stage._avancar_prazo_resumo(1.5)
	assert_eq(stage.resumo_derrota_estado(), Estado.NA_FILA, "C1393: passados os 10 s cai em Na fila")
	assert_eq(
		stage.resumo_derrota_linhas(), ["Sem conexao", "Envio ao reconectar."] as Array[String], "C1393: textos de Na fila"
	)
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	assert_eq(stage.resumo_derrota_estado(), Estado.ENVIADO, "C1393: SENT tardio ainda atualiza para Enviado")


func test_c1394_segunda_stage_nao_herda_o_resumo_e_exit_tree_desconecta_o_sinal() -> void:
	var base: int = RankingService.envio_da_partida_concluido.get_connections().size()
	var primeira := _stage(GameModes.ID_CLASSICO)
	_derrotar(primeira)
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	assert_eq(primeira.resumo_derrota_estado(), Estado.ENVIADO, "fixture: a 1a Stage chegou a Enviado")
	_liberar_stages()
	assert_eq(RankingService.envio_da_partida_concluido.get_connections().size(), base, "C1394: conexao = 0 apos free")
	var segunda := _stage(GameModes.ID_CLASSICO)
	assert_eq(segunda.resumo_derrota_estado(), Estado.OCULTO, "C1394: a 2a Stage nao herda o resumo")
	assert_eq(segunda.resumo_derrota_linhas(), ["", ""] as Array[String], "C1394: sem linhas herdadas")
	assert_eq(
		RankingService.envio_da_partida_concluido.get_connections().size(), base, "C1394: Stage sem derrota nao conecta"
	)


# f673 T3b (D1 = A): depois do SENT, 1 consulta `get_my_rank(modo, "daily")` em segundo plano atualiza so a linha 1.
func test_c1407_sent_seguido_de_posicao_12_mostra_hash_12_hoje() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	_derrotar(stage)
	stage._on_animacao_derrota_terminou()
	_duplo.rank = "12"
	var mudancas: Array = []
	stage.resumo_derrota_mudou.connect(func() -> void: mudancas.append(1))
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	assert_eq(stage.resumo_derrota_linhas()[0], "Enviado!", "C1407: o SENT mostra Enviado! antes da posicao chegar")
	await wait_until(func() -> bool: return stage.resumo_derrota_linhas()[0] == "#12 hoje", 3.0)
	assert_eq(stage.resumo_derrota_linhas()[0], "#12 hoje", "C1407: posicao 12 vira a linha 1 #12 hoje")
	assert_eq(stage.resumo_derrota_linhas()[1], "Recorde enviado!", "C1407: a linha 2 nao muda")
	assert_eq(mudancas.size(), 2, "C1407: ENVIADO e a posicao, 1 mudanca anunciada cada")
	assert_eq(_duplo.gets.size(), 1, "C1407: exatamente 1 consulta de posicao")
	assert_true(String(_duplo.gets[0]).contains("daily"), "C1407: a consulta usa o escopo do dia")


func test_c1408_posicao_com_data_nula_deixa_enviado_sem_numero() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	_derrotar(stage)
	_duplo.rank = "nula"
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	assert_eq(_duplo.gets.size(), 1, "C1408: a consulta de posicao foi feita")
	assert_eq(stage.resumo_derrota_linhas()[0], "Enviado!", "C1408: data nula -> Enviado! sem numero")


func test_c1409_erro_ou_sem_resposta_deixa_enviado_e_os_tres_botoes_acionaveis() -> void:
	for rank: String in ["erro", "nunca"]:
		for saida: String in ["jogar_de_novo", "ver_ranking", "menu"]:
			_zerar_recordes()
			_duplo.rank = rank
			_duplo.gets.clear()
			var stage := _stage(GameModes.ID_CLASSICO)
			var recargas: Array = []
			stage.recarregar_cena = func() -> void: recargas.append(1)
			_derrotar(stage)
			stage._on_animacao_derrota_terminou()
			_emitir(int(ChumGamesClient.SubmitState.SENT))
			await wait_process_frames(4)
			assert_eq(stage.resumo_derrota_linhas()[0], "Enviado!", "C1409: %s deixa Enviado! (%s)" % [rank, saida])
			assert_true(stage.derrota_overlay.esta_aberto(), "C1409: o overlay segue aberto (%s %s)" % [rank, saida])
			stage.derrota_overlay.get(saida).emit()
			assert_eq(recargas.size(), 1, "C1409: o botao %s aciona com a posicao em %s" % [saida, rank])
			_liberar_stages()


func test_c1410_posicao_tardia_depois_de_jogar_de_novo_nao_toca_a_stage_nova() -> void:
	var base: int = RankingService.posicao_obtida.get_connections().size()
	var velha := _stage(GameModes.ID_CLASSICO)
	_derrotar(velha)
	_emitir(int(ChumGamesClient.SubmitState.SENT))
	velha._jogar_de_novo_da_derrota()
	_liberar_stages()
	assert_eq(RankingService.posicao_obtida.get_connections().size(), base, "C1410: conexao da posicao = 0 apos free")
	var nova := _stage(GameModes.ID_CLASSICO)
	RankingService.posicao_obtida.emit("classico", 12)
	assert_eq(nova.resumo_derrota_estado(), Estado.OCULTO, "C1410: a Stage nova nao muda de estado")
	assert_eq(nova.resumo_derrota_linhas(), ["", ""] as Array[String], "C1410: a resposta tardia nao escreve na Stage nova")
