extends GutTest

# f670 T6: ligacao do fim da partida ao ranking. Stage real com a recarga espiada (`recarregar_cena`), os melhores de
# periodo num arquivo temporario (`recorde_periodo`), o relogio do ranking fixado (`relogio_ranking`) e o RankingService
# real ligado a um transporte duplo (nenhuma rede, nenhum usuario anonimo, nenhum arquivo em user:// real). O espiao
# e a lista de chamadas do duplo: so o POST de score conta como envio.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const UNIX_FIXO := 1766000000.0
const DIA_FORCADO := 20000

var _dir: String = ""
var _duplo: DuploHttp = null
var _recordes: RecordePeriodoStore = null
var _recargas: Array = []
var _stages: Array[Node] = []
var _modo_original: StringName
var _dia_inicial_original: int
var _teste_habilitado_original: bool
var _espelho_original: bool
var _sem_derrota_original: bool
var _flags_originais: Dictionary = {}
var _motivo_original: String
var _flush_original: int


# Transporte duplo (README do addon): grava as chamadas e responde por modo.
class DuploHttp:
	extends ChumGamesHttp
	signal nunca
	var modo: String = "ok"
	var chamadas: Array[Dictionary] = []

	func request(
		method: String, url: String, headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		if modo == "nunca":
			await nunca
			return null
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
	_dir = OS.get_temp_dir().path_join("gecko_t6_stage_%d" % Time.get_ticks_usec())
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
	_duplo = DuploHttp.new()
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo.cfg"))
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	var caminhos := {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	assert_true(RankingService.usar(_config(), _duplo, caminhos), "fixture: o servico ligou com o duplo")


func after_each() -> void:
	get_tree().paused = false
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
	_stages.append(stage)
	return stage


# Derrota por queda: partida iniciada com `pontos` e o relogio da partida fixado; o envio e fire-and-forget.
func _derrotar(stage: Node, pontos: int, tempo: float = 0.0) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = tempo
	stage._encerrar_partida(stage.player)
	await wait_process_frames(3)


# Saida pela pausa (Sair) com `pontos` na partida em curso.
func _sair(stage: Node, pontos: int) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._sair_da_pausa()
	await wait_process_frames(3)


func _semear_geral(id: StringName, melhor: int) -> void:
	Global.keeper_do_modo(id).set_score(melhor)


func _semear_periodo(id: StringName, melhor: int) -> void:
	_recordes.registrar(
		String(id), RankingPeriodo.chave_dia(UNIX_FIXO), RankingPeriodo.chave_semana(UNIX_FIXO), melhor
	)


func _posts() -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for chamada: Dictionary in _duplo.chamadas:
		if str(chamada["url"]).ends_with("/v1/games/gecko-jump/scores"):
			posts.append(JSON.parse_string(str(chamada["body"])) as Dictionary)
	return posts


func test_ordem_melhor_geral_lido_antes_do_set_score_envia_uma_vez() -> void:
	_semear_geral(GameModes.ID_CLASSICO, 5)
	_semear_periodo(GameModes.ID_CLASSICO, 20)
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 1, "C1218: bate so o geral anterior (5): 1 envio, lido antes do set_score")
	assert_eq(Global.get_best_score(), 10, "C1218: o recorde geral foi gravado depois da decisao")


func test_classico_que_bate_so_o_melhor_da_semana_envia_uma_vez() -> void:
	_semear_geral(GameModes.ID_CLASSICO, 50)
	_semear_periodo(GameModes.ID_CLASSICO, 5)
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 1, "C1219: nao bate o geral (50) mas bate a semana (5): exatamente 1 envio")
	var chave_semana := RankingPeriodo.chave_semana(UNIX_FIXO)
	assert_eq(_recordes.melhor_da_semana("classico", chave_semana), 10, "C1219: melhor da semana atualizado")


func test_partida_que_nao_bate_nada_nao_envia_e_nao_rebaixa_o_periodo() -> void:
	_semear_geral(GameModes.ID_CLASSICO, 50)
	_semear_periodo(GameModes.ID_CLASSICO, 20)
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 0, "C1220: 10 nao bate geral (50), semana (20) nem dia (20): 0 envios")
	assert_eq(_recordes.melhor_do_dia("classico", RankingPeriodo.chave_dia(UNIX_FIXO)), 20, "C1220: dia nao rebaixado")
	assert_eq(
		_recordes.melhor_da_semana("classico", RankingPeriodo.chave_semana(UNIX_FIXO)), 20, "C1220: semana nao rebaixada"
	)


func test_zen_e_modo_teste_nao_enviam_no_fim_da_partida() -> void:
	await _derrotar(_stage(GameModes.ID_ZEN), 10)
	assert_eq(_posts().size(), 0, "C1221: Zen nao envia")
	Global.modos_teste_habilitado = true
	var stage := _stage(&"teste")
	assert_eq(Global.get_modo_jogo(), &"teste", "fixture: o modo teste ficou ativo")
	await _derrotar(stage, 10)
	assert_eq(_posts().size(), 0, "C1221: modo teste nao envia")


func test_partida_com_flag_de_debug_nao_envia_nem_atualiza_o_periodo() -> void:
	Global.sem_derrota = true
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(_posts().size(), 0, "C1222: sem_derrota (debug) nao envia")
	assert_eq(
		_recordes.melhor_da_semana("classico", RankingPeriodo.chave_semana(UNIX_FIXO)),
		0,
		"C1222: debug nao atualiza o melhor da semana (H4)"
	)
	assert_eq(_recordes.melhor_do_dia("classico", RankingPeriodo.chave_dia(UNIX_FIXO)), 0, "C1222: nem o do dia")


func test_saida_pela_pausa_envia_so_com_regra_que_grava_e_pontos_positivos() -> void:
	await _sair(_stage(GameModes.ID_CLASSICO), 7)
	assert_eq(_posts().size(), 1, "C1223: Sair no Classico com recorde batido (7 > 0): 1 envio")
	assert_eq(_recargas.size(), 1, "C1223: a recarga foi pedida")
	await _sair(_stage(GameModes.ID_DIARIO), 7)
	assert_eq(_posts().size(), 1, "C1223: Sair no Diario (nao grava recorde) nao envia: o total segue 1")
	Global.iniciado = false
	await _sair(_stage(GameModes.ID_PURO), -1)
	assert_eq(_posts().size(), 1, "C1223: pontos ainda -1 (maxi(0, ...) = 0) nao envia: o total segue 1")


func test_modo_id_enviado_no_classico_e_classico() -> void:
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10)
	assert_eq(str(_posts()[0].get("modeId")), "classico", "C1224: modeId do classico")


func test_modo_id_enviado_no_puro_e_puro() -> void:
	await _derrotar(_stage(GameModes.ID_PURO), 10)
	assert_eq(str(_posts()[0].get("modeId")), "puro", "C1237: modeId do puro")


func test_modo_id_enviado_no_tempo_e_tempo() -> void:
	await _derrotar(_stage(GameModes.ID_TEMPO), 10)
	assert_eq(str(_posts()[0].get("modeId")), "tempo", "C1238: modeId do tempo")


func test_modo_id_enviado_no_diario_e_diario() -> void:
	await _derrotar(_stage(GameModes.ID_DIARIO), 10)
	assert_eq(str(_posts()[0].get("modeId")), "diario", "C1239: modeId do diario")


func test_duracao_arredondada_e_seed_nula_nos_modos_sem_seed() -> void:
	await _derrotar(_stage(GameModes.ID_CLASSICO), 10, 12.3456)
	var corpo: Dictionary = _posts()[0]
	assert_eq(int(corpo.get("durationMs")), 12346, "C1225: durationMs = round(12.3456 * 1000)")
	assert_eq(corpo.get("seed"), null, "C1225: classico sem seed valida envia seed nula")


func test_diario_envia_a_seed_do_dia_da_stage_mesmo_com_virada_do_dia() -> void:
	Global.aplicar_dia_inicial(str(DIA_FORCADO), true)
	var stage := _stage(GameModes.ID_DIARIO)
	stage._on_Play_button_down()
	# O relogio avanca: o dia vigente na derrota e o do sistema, nunca o dia que a Stage guardou ao nascer
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	var vigente: int = DiaUtc.new().dia_atual()
	assert_ne(vigente, DIA_FORCADO, "fixture: o dia vigente mudou")
	stage.points = 10
	stage._encerrar_partida(stage.player)
	await wait_process_frames(3)
	assert_eq(_posts().size(), 1, "C1226: o Diario enviou")
	assert_eq(int(_posts()[0].get("seed")), DIA_FORCADO, "C1226: seed = dia UTC da Stage, nao o vigente")


func test_diario_que_cruza_a_virada_marca_o_dia_da_stage_e_nao_o_do_envio() -> void:
	Global.aplicar_dia_inicial(str(DIA_FORCADO), true)
	var stage := _stage(GameModes.ID_DIARIO)
	stage._on_Play_button_down()
	# O relogio avanca: a partida do dia D termina em outro dia (o do sistema)
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	stage.points = 10
	stage._encerrar_partida(stage.player)
	await wait_process_frames(3)
	assert_eq(_posts().size(), 1, "C1227: o Diario enviou")
	var store := EnvioDiarioStore.new(_dir.path_join("enviado.cfg"))
	assert_true(store.ja_enviado(DIA_FORCADO), "C1227: o dia marcado e o da Stage (o da seed)")
	assert_false(RankingService.ja_enviado_hoje(), "C1227: o dia vigente (D+1) segue liberado para o proprio envio")


func test_ja_enviado_hoje_grava_o_dia_so_com_envio_aceito_e_libera_na_virada() -> void:
	var dia: Array = [DIA_FORCADO]
	RankingService.relogio_dia = func() -> int: return dia[0]
	var enviado := _dir.path_join("enviado.cfg")
	var r_sent: ChumGamesClient.Result = await RankingService.enviar_partida("diario", 5, 1000, DIA_FORCADO)
	assert_eq(r_sent.state, ChumGamesClient.SubmitState.SENT, "fixture: duplo 200 = SENT")
	assert_true(RankingService.ja_enviado_hoje(), "C1227: SENT grava o dia")
	dia[0] = DIA_FORCADO + 1
	assert_false(RankingService.ja_enviado_hoje(), "C1227: a virada do dia UTC libera")
	DirAccess.remove_absolute(enviado)
	dia[0] = DIA_FORCADO
	_duplo.modo = "offline"
	var r_queued: ChumGamesClient.Result = await RankingService.enviar_partida("diario", 5, 1000, DIA_FORCADO)
	assert_eq(r_queued.state, ChumGamesClient.SubmitState.QUEUED, "fixture: offline = QUEUED")
	assert_true(RankingService.ja_enviado_hoje(), "C1227: QUEUED grava o dia")
	DirAccess.remove_absolute(enviado)
	_duplo.modo = "negado"
	var r_dropped: ChumGamesClient.Result = await RankingService.enviar_partida("diario", 5, 1000, DIA_FORCADO)
	assert_eq(r_dropped.state, ChumGamesClient.SubmitState.DROPPED, "fixture: 404 GAME_NOT_FOUND = DROPPED")
	assert_false(RankingService.ja_enviado_hoje(), "C1227: DROPPED nao grava o dia")
	DirAccess.remove_absolute(enviado)
	RankingService.ligado = false
	var r_erro: ChumGamesClient.Result = await RankingService.enviar_partida("diario", 5, 1000, DIA_FORCADO)
	assert_eq(r_erro.state, ChumGamesClient.SubmitState.ERROR, "fixture: servico desligado = ERROR")
	assert_false(RankingService.ja_enviado_hoje(), "C1227: ERROR nao grava o dia")


func test_derrota_e_recarga_nao_esperam_a_rede_com_http_que_nunca_responde() -> void:
	_duplo.modo = "nunca"
	var derrota := _stage(GameModes.ID_CLASSICO)
	derrota._on_Play_button_down()
	derrota.points = 10
	derrota._encerrar_partida(derrota.player)
	assert_eq(derrota.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1228: a derrota concluiu sem a rede")
	assert_eq(String(derrota.animation.current_animation), "lose_animation", "C1228: a animacao de derrota tocou")
	await wait_process_frames(2)
	assert_gt(_duplo.chamadas.size(), 0, "fixture: o envio chegou ao transporte que nunca responde")
	Global.iniciado = false
	var pausa := _stage(GameModes.ID_PURO)
	pausa._on_Play_button_down()
	pausa.points = 10
	assert_true(pausa._pausar(), "fixture: a pausa abriu")
	pausa._sair_da_pausa()
	assert_eq(_recargas.size(), 1, "C1228: a recarga da saida pela pausa foi pedida sem esperar a rede")


func test_diario_com_score_zero_nao_envia_e_nao_marca_o_dia() -> void:
	await _derrotar(_stage(GameModes.ID_DIARIO), 0)
	assert_eq(_posts().size(), 0, "C1229: score 0 no Diario nao envia")
	assert_false(RankingService.ja_enviado_hoje(), "C1229: score 0 nao marca o dia como enviado (H5)")


func test_diario_so_envia_a_primeira_partida_do_dia() -> void:
	await _derrotar(_stage(GameModes.ID_DIARIO), 10)
	assert_eq(_posts().size(), 1, "a 1a partida do dia envia")
	assert_true(RankingService.ja_enviado_hoje(), "o envio aceito marcou o dia")
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	Global.iniciado = false
	await _derrotar(_stage(GameModes.ID_DIARIO), 12)
	assert_eq(_posts().size(), 1, "a 2a partida do mesmo dia nao envia")
