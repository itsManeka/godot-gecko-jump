extends GutTest

# Integracao do ranking online: Stage real + RankingService real + addon `ChumGames` real, so o transporte HTTP e
# duplo (nenhuma rede, nenhum usuario anonimo, nada em user:// real). A fila e a sessao do addon vivem num diretorio
# temporario (`chumgames_queue.json`). O espiao e a lista de chamadas do duplo: so o POST de score conta como envio.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const UNIX_FIXO := 1766000000.0
const DIA_FORCADO := 20000

var _dir: String = ""
var _fila: String = ""
var _duplo: DuploHttp = null
var _recordes: RecordePeriodoStore = null
var _recargas: Array = []
var _stages: Array[Node] = []
var _submetidos: Array[ChumGamesClient.Result] = []
var _reenviados: Array[Dictionary] = []
var _descartados: Array[Dictionary] = []
var _dia: Array = [DIA_FORCADO]
var _modo_original: StringName
var _dia_inicial_original: int
var _teste_habilitado_original: bool
var _espelho_original: bool
var _sem_derrota_original: bool
var _flags_originais: Dictionary = {}
var _motivo_original: String
var _flush_original: int


# Transporte duplo (README do addon): grava as chamadas e responde por modo (ok, offline, negado).
class DuploHttp:
	extends ChumGamesHttp
	var modo: String = "ok"
	var chamadas: Array[Dictionary] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if modo == "offline":
			return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, "sem rede")
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk", "refreshToken": "rt", "localId": "uid-teste", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		if modo == "negado":
			var erro := {"error": {"code": "GAME_NOT_FOUND", "message": "jogo desconhecido"}}
			return ChumGamesHttpResponse.from_status(404, JSON.stringify(erro))
		return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {}}))


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t7_integracao_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_fila = _dir.path_join("chumgames_queue.json")
	_modo_original = Global.get_modo_jogo()
	_dia_inicial_original = Global.dia_inicial
	_teste_habilitado_original = Global.modos_teste_habilitado
	_espelho_original = Global.tutorial_visto_espelho
	_sem_derrota_original = Global.sem_derrota
	_motivo_original = RankingService.motivo_desligado
	_flush_original = RankingService.flush_disparos
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	Global.isolar_recordes()
	# Nenhuma flag de debug herdada de outro arquivo da suite: partida_de_debug() agrega todas e bloquearia o envio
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
	_recargas = []
	_stages = []
	_submetidos = []
	_reenviados = []
	_descartados = []
	_dia = [DIA_FORCADO]
	_duplo = DuploHttp.new()
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo.cfg"))
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	RankingService.relogio_dia = func() -> int: return _dia[0]
	ChumGames.score_submitted.connect(_on_submetido)
	ChumGames.score_flushed.connect(_on_reenviado)
	ChumGames.score_dropped.connect(_on_descartado)
	var caminhos := {"sessao": _dir.path_join("sessao.cfg"), "fila": _fila}
	assert_true(RankingService.usar(_config(), _duplo, caminhos), "fixture: o servico ligou com o duplo")


func after_each() -> void:
	get_tree().paused = false
	ChumGames.score_submitted.disconnect(_on_submetido)
	ChumGames.score_flushed.disconnect(_on_reenviado)
	ChumGames.score_dropped.disconnect(_on_descartado)
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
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
	# Os recordes por modo vivem em memoria no Global: zera os keepers que as partidas deste arquivo gravaram
	Global.isolar_recordes()
	MusicManager.definir_pausado(false)
	ChumGames.configure(null)
	RankingService.ligado = false
	RankingService.motivo_desligado = _motivo_original
	RankingService.flush_disparos = _flush_original
	RankingService.caminho_enviado = ""
	RankingService.relogio_dia = Callable()
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	# O teardown do addon libera o duplo com queue_free: espera o frame para ele nao sobrar como orfao.
	await get_tree().process_frame
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


func _on_submetido(resultado: ChumGamesClient.Result) -> void:
	_submetidos.append(resultado)


func _on_reenviado(game_id: String, modo_id: String, pontos: int) -> void:
	_reenviados.append({"game_id": game_id, "modo_id": modo_id, "pontos": pontos})


func _on_descartado(game_id: String, modo_id: String, codigo: String) -> void:
	_descartados.append({"game_id": game_id, "modo_id": modo_id, "codigo": codigo})


func _config() -> ChumGamesConfig:
	return ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")


func _stage(id: StringName) -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(id, false)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: _recargas.append("recarga")
	stage.recorde_periodo = _recordes
	stage.relogio_ranking = func() -> float: return UNIX_FIXO
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	# A Stage ja guardou o dia forcado ao nascer; o override do dia e flag de debug e bloquearia o envio da partida
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	_stages.append(stage)
	return stage


# Derrota por queda: partida iniciada com `pontos`; o envio e fire-and-forget (adiado para o fim do frame).
func _derrotar(stage: Node, pontos: int) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = 0.0
	stage._encerrar_partida(stage.player)
	await wait_process_frames(4)


# Saida pela pausa (Sair): pede a recarga da Stage sem passar pela animacao de derrota.
func _sair(stage: Node, pontos: int) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._sair_da_pausa()
	await wait_process_frames(4)


# Dia UTC vigente do envio e da Stage do Diario (a seed do dia), com a tentativa diaria local liberada.
func _virar_para_o_dia(dia: int) -> void:
	_dia[0] = dia
	Global.aplicar_dia_inicial(str(dia), true)
	DirAccess.remove_absolute(CAMINHO_DIARIO)


func _semear_geral(id: StringName, melhor: int) -> void:
	Global.keeper_do_modo(id).set_score(melhor)


func _posts() -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for chamada: Dictionary in _duplo.chamadas:
		if str(chamada["url"]).ends_with("/v1/games/gecko-jump/scores"):
			posts.append(JSON.parse_string(str(chamada["body"])) as Dictionary)
	return posts


func _itens_da_fila() -> Array[Dictionary]:
	return ChumGamesQueue.new(_fila).items()


func test_envio_aceito_emite_sent_esvazia_a_fila_e_marca_o_diario() -> void:
	_virar_para_o_dia(DIA_FORCADO)
	await _derrotar(_stage(GameModes.ID_DIARIO), 10)
	assert_eq(_posts().size(), 1, "C1230: o duplo recebeu 1 POST de score")
	assert_eq(_submetidos.size(), 1, "C1230: score_submitted emitido 1 vez")
	assert_eq(_submetidos[0].state, ChumGamesClient.SubmitState.SENT, "C1230: o resultado e SENT")
	assert_eq(_reenviados.size(), 1, "C1230: o item saiu da fila pelo score_flushed")
	assert_eq(_itens_da_fila().size(), 0, "C1230: a fila ficou vazia")
	assert_true(RankingService.ja_enviado_hoje(), "C1230: o Diario conta como enviado hoje")


func test_offline_enfileira_um_item_por_modo_e_reenvia_quando_a_rede_volta() -> void:
	_duplo.modo = "offline"
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_submetidos.size(), 1, "C1231: score_submitted emitido offline")
	assert_eq(_submetidos[0].state, ChumGamesClient.SubmitState.QUEUED, "C1231: offline = QUEUED")
	assert_eq(_itens_da_fila().size(), 1, "C1231: 1 item na fila apos a 1a partida")
	await _derrotar(_stage(GameModes.ID_CLASSICO), 15)
	var itens := _itens_da_fila()
	assert_eq(itens.size(), 1, "C1231: a fila guarda 1 item por modo")
	assert_eq(int(itens[0]["score"]), 15, "C1231: o item do modo e o de maior score")
	await _derrotar(_stage(GameModes.ID_PURO), 7)
	assert_eq(_itens_da_fila().size(), 2, "C1231: outro modo ganha o proprio item")
	assert_eq(_reenviados.size(), 0, "fixture: nada foi reenviado sem rede")
	_duplo.modo = "ok"
	await ChumGames.flush_queue()
	assert_eq(_reenviados.size(), 2, "C1231: score_flushed para cada item reenviado")
	assert_eq(int(_reenviados[0]["pontos"]), 15, "C1231: o reenvio do Classico leva o maior score (15)")
	assert_eq(_reenviados[0]["modo_id"], "classico", "C1231: o 1o reenvio e o do Classico")
	assert_eq(_itens_da_fila().size(), 0, "C1231: a fila esvaziou depois do reenvio")


func test_proxima_partida_com_rede_reenvia_o_que_ficou_na_fila() -> void:
	_duplo.modo = "offline"
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_itens_da_fila().size(), 1, "fixture: a partida offline ficou na fila")
	_duplo.modo = "ok"
	await _derrotar(_stage(GameModes.ID_CLASSICO), 20)
	assert_eq(_reenviados.size(), 1, "C1231: a proxima partida reenviou o item (o de maior score)")
	assert_eq(int(_reenviados[0]["pontos"]), 20, "C1231: o item da fila subiu para 20 antes do envio")
	assert_eq(_itens_da_fila().size(), 0, "C1231: fila vazia")


func test_envio_negado_emite_dropped_nao_marca_o_diario_e_a_partida_encerra() -> void:
	_virar_para_o_dia(DIA_FORCADO)
	_duplo.modo = "negado"
	var stage := _stage(GameModes.ID_DIARIO)
	await _derrotar(stage, 10)
	assert_eq(_descartados.size(), 1, "C1232: score_dropped emitido")
	assert_eq(_descartados[0]["codigo"], "GAME_NOT_FOUND", "C1232: o codigo do servidor chega ao sinal")
	assert_eq(_submetidos[0].state, ChumGamesClient.SubmitState.DROPPED, "C1232: o resultado e DROPPED")
	assert_false(RankingService.ja_enviado_hoje(), "C1232: DROPPED nao marca enviado hoje")
	assert_eq(_itens_da_fila().size(), 0, "C1232: o item descartado saiu da fila")
	assert_eq(stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1232: a partida encerrou sem crash")


func test_diario_envia_a_1a_partida_com_seed_nao_a_2a_e_envia_no_dia_seguinte() -> void:
	_virar_para_o_dia(DIA_FORCADO)
	await _derrotar(_stage(GameModes.ID_DIARIO), 10)
	assert_eq(_posts().size(), 1, "C1233: a 1a partida do dia envia")
	assert_eq(int(_posts()[0].get("seed")), DIA_FORCADO, "C1233: a seed enviada e o dia da Stage")
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	await _derrotar(_stage(GameModes.ID_DIARIO), 12)
	assert_eq(_posts().size(), 1, "C1233: a 2a partida do mesmo dia nao envia (o duplo recebeu 1 chamada)")
	_virar_para_o_dia(DIA_FORCADO + 1)
	await _derrotar(_stage(GameModes.ID_DIARIO), 8)
	assert_eq(_posts().size(), 2, "C1233: o dia seguinte envia de novo")
	assert_eq(int(_posts()[1].get("seed")), DIA_FORCADO + 1, "C1233: a seed do dia seguinte")


func test_recorde_de_periodo_envia_uma_vez_e_a_igual_seguinte_nao() -> void:
	_semear_geral(GameModes.ID_CLASSICO, 50)
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 1, "C1234: nao bate o geral (50) mas bate a semana (0): envia")
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 1, "C1234: a seguinte, igual, nao bate geral, semana nem dia: nao envia")


func test_ranking_desligado_nao_atrapalha_a_derrota_nem_a_recarga() -> void:
	RankingService.ligado = false
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	assert_eq(stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1235: a derrota concluiu desligado")
	assert_eq(String(stage.animation.current_animation), "lose_animation", "C1235: a animacao de derrota tocou")
	await _sair(_stage(GameModes.ID_PURO), 10)
	assert_eq(_recargas.size(), 1, "C1235: a recarga foi pedida desligado")
	assert_eq(_duplo.chamadas.size(), 0, "C1235: desligado nao toca o transporte")
	var resultado: ChumGamesClient.Result = await RankingService.enviar_partida("classico", 5, 1000)
	assert_eq(resultado.error_code, RankingService.CODIGO_NAO_CONFIGURADO, "C1235: devolve NOT_CONFIGURED sem excecao")


func test_config_invalida_nao_atrapalha_a_derrota_nem_a_recarga() -> void:
	var invalida := ChumGamesConfig.for_dev("", "", "gecko-jump")
	# O addon refaz tudo ao reconfigurar (e libera o duplo da fixture): o espiao desta prova e outro, nunca ligado
	var espiao := DuploHttp.new()
	assert_false(RankingService.usar(invalida, espiao, {}), "C1235: a config invalida nao liga o servico")
	assert_false(RankingService.ligado, "C1235: o servico ficou desligado")
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	assert_eq(stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1235: a derrota concluiu com config invalida")
	await _sair(_stage(GameModes.ID_TEMPO), 10)
	assert_eq(_recargas.size(), 1, "C1235: a recarga foi pedida com config invalida")
	assert_eq(espiao.chamadas.size(), 0, "C1235: config invalida nao toca o transporte")
	espiao.free()


func test_zen_e_partida_com_flag_de_debug_nao_tocam_o_transporte() -> void:
	assert_eq(_duplo.chamadas.size(), 0, "fixture: nenhuma requisicao antes das partidas")
	await _derrotar(_stage(GameModes.ID_ZEN), 10)
	assert_eq(_duplo.chamadas.size(), 0, "C1236: o Zen nao faz nenhuma requisicao")
	Global.sem_derrota = true
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_duplo.chamadas.size(), 0, "C1236: partida com flag de debug nao faz nenhuma requisicao")
