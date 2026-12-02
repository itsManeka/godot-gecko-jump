extends GutTest

# f693 T2b: o resumo da derrota atribui o desfecho so ao envio DESTA partida (id devolvido por
# `enviar_partida_sem_esperar`). Cenario do repro: `fila.json` com item antigo do modo (envio pendente de uma sessao
# anterior), o flush do `_ligar` o envia (POST retido ate `liberar`) e a Stage derrotada no mesmo modo enfileira o novo.
# O `score_flushed` real do addon para o item antigo NAO pode fechar o resumo. Stage real, RankingService real ligado ao
# transporte duplo (nenhuma rede, nenhum arquivo em user:// real).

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


# Transporte duplo: o POST de `/scores` fica retido ate `liberar` (um status por POST, na ordem: `respostas`; 200 por
# padrao); o GET da posicao responde na hora com a posicao 12. `posts` = POSTs de score ja iniciados.
class DuploHttp:
	extends ChumGamesHttp
	signal liberar
	var retem: bool = true
	var respostas: Array[int] = []
	var posts: Array[Dictionary] = []
	var gets: Array[String] = []

	func request(
		method: String, url: String, _headers: PackedStringArray, body: String
	) -> ChumGamesHttpResponse:
		if url.contains("accounts:signUp"):
			var sessao := {"idToken": "tk", "refreshToken": "rt", "localId": "uid-teste", "expiresIn": "3600"}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(sessao))
		if method == "GET":
			gets.append(url)
			return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {"rank": 12, "score": 10}}))
		posts.append(JSON.parse_string(body) as Dictionary)
		var indice: int = posts.size() - 1
		if retem:
			await liberar
		var status: int = respostas[indice] if indice < respostas.size() else 200
		if status == 200:
			return ChumGamesHttpResponse.from_status(200, JSON.stringify({"data": {}}))
		var erro := {"error": {"code": "GAME_NOT_FOUND", "message": "jogo desconhecido"}}
		return ChumGamesHttpResponse.from_status(status, JSON.stringify(erro))


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t2b_fila_antiga_%d" % Time.get_ticks_usec())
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


func after_each() -> void:
	get_tree().paused = false
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	_stages = []
	# POST ainda retido: solta (sem reter os seguintes) para o flush terminar antes do teardown do addon.
	_duplo.retem = false
	_duplo.liberar.emit()
	await wait_process_frames(3)
	# Duplo que o servico nunca recebeu (cenario desligado): ninguem o libera no teardown do addon.
	if not RankingService.ligado and _duplo.get_parent() == null:
		_duplo.free()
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


func _config() -> ChumGamesConfig:
	return ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")


# Liga o servico com a fila de uma sessao anterior (`antigo` > 0 = item antigo do modo `classico`; 0 = fila vazia). O
# flush do `_ligar` envia o item antigo: espera o POST dele retido.
func _ligar(antigo: int, respostas: Array[int] = []) -> void:
	var caminho_fila: String = _dir.path_join("fila.json")
	var itens: Array = []
	if antigo > 0:
		itens.append(
			{
				"uid": "",
				"game_id": "gecko-jump",
				"mode_id": "classico",
				"score": antigo,
				"duration_ms": 1000,
				"seed_type": "null",
				"seed": null
			}
		)
	var arquivo := FileAccess.open(caminho_fila, FileAccess.WRITE)
	arquivo.store_string(JSON.stringify({"version": 2, "items": itens}))
	arquivo.close()
	_duplo.respostas = respostas
	_duplo.retem = antigo > 0
	var caminhos := {"sessao": _dir.path_join("sessao.cfg"), "fila": caminho_fila}
	assert_true(RankingService.usar(_config(), _duplo, caminhos), "fixture: o servico ligou com o duplo")
	if antigo > 0:
		await wait_until(func() -> bool: return _duplo.posts.size() == 1, 3.0)
		assert_eq(_duplo.posts.size(), 1, "fixture: o POST do item antigo esta retido")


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


# Derrota por queda com `pontos`; o envio deferido roda nos frames de espera (enfileira e espera o flush em voo).
func _derrotar(stage: Node, pontos: int = 10) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = 0.0
	stage._encerrar_partida(stage.player)
	await wait_process_frames(3)


func _estado(stage: Node) -> int:
	return stage.resumo_derrota_estado()


func _libera_o_post() -> void:
	_duplo.liberar.emit()
	await wait_process_frames(3)


func _espera_estado(stage: Node, esperado: int) -> void:
	await wait_until(func() -> bool: return _estado(stage) == esperado, 3.0)


# Sonda: estado da Stage no instante do `score_flushed` do item antigo (o servico, ligado antes, ja o repassou). O SENT
# do flush ainda nao e o desfecho DESTA partida (o `Result` dela so volta depois do fim do flush): tem de estar Enviando.
func _sondar_estado_no_flush(stage: Node, vistos: Array[int]) -> Callable:
	var sonda := func(_game: String, _modo: String, _pontos: int) -> void: vistos.append(_estado(stage))
	ChumGames.score_flushed.connect(sonda)
	return sonda


func test_c1419_antigo_maior_descarta_o_novo_e_o_resumo_so_fecha_no_envio_desta_partida() -> void:
	await _ligar(50)
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	var vistos: Array[int] = []
	var sonda: Callable = _sondar_estado_no_flush(stage, vistos)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1419: antes de liberar o POST o resumo e Enviando")
	assert_eq(_duplo.gets.size(), 0, "C1419: antes de liberar o POST nenhuma posicao foi pedida")
	RankingService.envio_da_partida_concluido.emit(
		RankingService._ultimo_id_partida + 1, int(ChumGamesClient.SubmitState.SENT), ""
	)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1419: SENT de outro id com a escuta ativa e ignorado")
	await _libera_o_post()
	await _espera_estado(stage, Estado.ENVIADO)
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	ChumGames.score_flushed.disconnect(sonda)
	assert_eq(vistos.size(), 1, "C1419: 1 score_flushed (o do item antigo)")
	assert_eq(
		vistos.front() if not vistos.is_empty() else -1, Estado.ENVIANDO, "C1419: o SENT do item antigo ainda nao fecha o resumo"
	)
	assert_eq(_estado(stage), Estado.ENVIADO, "C1419: liberado o unico POST o resumo vira Enviado")
	assert_eq(_duplo.gets.size(), 1, "C1419: exatamente 1 consulta de posicao")
	assert_eq(_duplo.posts.size(), 1, "C1419: so o POST do item antigo saiu (o novo foi descartado pela fila)")


func test_c1420_antigo_igual_ao_novo_tem_o_mesmo_resultado_do_antigo_maior() -> void:
	await _ligar(10)
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	var vistos: Array[int] = []
	var sonda: Callable = _sondar_estado_no_flush(stage, vistos)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1420: empate (10 = 10): antes de liberar o POST e Enviando")
	assert_eq(_duplo.gets.size(), 0, "C1420: empate: nenhuma posicao antes do envio")
	await _libera_o_post()
	await _espera_estado(stage, Estado.ENVIADO)
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	ChumGames.score_flushed.disconnect(sonda)
	assert_eq(vistos.size(), 1, "C1420: empate: 1 score_flushed (o do item antigo)")
	assert_eq(
		vistos.front() if not vistos.is_empty() else -1,
		Estado.ENVIANDO,
		"C1420: empate: o SENT do item antigo ainda nao fecha o resumo"
	)
	assert_eq(_estado(stage), Estado.ENVIADO, "C1420: empate nao vira NA_FILA nem estado novo")
	assert_eq(_duplo.gets.size(), 1, "C1420: empate: 1 consulta de posicao")
	assert_eq(_duplo.posts.size(), 1, "C1420: empate: 1 POST")


func test_c1421_antigo_menor_o_sent_do_flush_em_voo_nao_fecha_o_resumo() -> void:
	await _ligar(5)
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1421: antes de liberar o POST antigo o resumo e Enviando")
	await _libera_o_post()
	await wait_until(func() -> bool: return _duplo.posts.size() == 2, 3.0)
	assert_eq(_duplo.posts.size(), 2, "C1421: o POST do score novo saiu depois do antigo")
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1421: o SENT do score antigo (5) nao fecha o resumo")
	assert_eq(_duplo.gets.size(), 0, "C1421: sem posicao pedida pelo SENT do score antigo")
	# Um desfecho com o id do envio do flush antigo (outro id que o desta partida) tambem nao a fecha.
	var id_desta: int = RankingService._ultimo_id_partida
	RankingService.envio_da_partida_concluido.emit(id_desta - 1, int(ChumGamesClient.SubmitState.SENT), "")
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1421: SENT de outro id com o POST novo em voo e ignorado")
	assert_eq(_duplo.gets.size(), 0, "C1421: SENT de outro id nao pede a posicao")
	await _libera_o_post()
	await _espera_estado(stage, Estado.ENVIADO)
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	assert_eq(_estado(stage), Estado.ENVIADO, "C1421: com o POST novo liberado o resumo vira Enviado")
	assert_eq(_duplo.gets.size(), 1, "C1421: 1 consulta de posicao, so depois do POST novo")
	assert_eq(_duplo.posts.size(), 2, "C1421: 2 POSTs (antigo e novo)")


func test_c1422_antigo_descartado_sem_troca_resume_descartado_sem_consulta() -> void:
	await _ligar(50, [404] as Array[int])
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	await _libera_o_post()
	await _espera_estado(stage, Estado.DESCARTADO)
	await wait_process_frames(3)
	assert_eq(_estado(stage), Estado.DESCARTADO, "C1422: o servidor recusou a chave: Descartado, nunca Enviado")
	assert_eq(_duplo.gets.size(), 0, "C1422: descartado nao consulta a posicao")


func test_c1423_antigo_descartado_com_troca_mostra_o_desfecho_do_post_novo() -> void:
	await _ligar(5, [404, 200] as Array[int])
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	await _libera_o_post()
	await wait_until(func() -> bool: return _duplo.posts.size() == 2, 3.0)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1423: o DROPPED do antigo nao vira o resumo desta partida")
	await _libera_o_post()
	await _espera_estado(stage, Estado.ENVIADO)
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	assert_eq(_estado(stage), Estado.ENVIADO, "C1423: o desfecho do POST novo (SENT) vira Enviado")
	assert_eq(_duplo.gets.size(), 1, "C1423: 1 consulta de posicao")


func test_c1424_sinal_de_outro_id_e_ignorado_com_a_escuta_ativa() -> void:
	await _ligar(50)
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	var id_desta: int = RankingService._ultimo_id_partida
	assert_gt(id_desta, 0, "fixture: o envio desta partida tem id")
	RankingService.envio_da_partida_concluido.emit(id_desta + 1, int(ChumGamesClient.SubmitState.SENT), "")
	RankingService.envio_da_partida_concluido.emit(0, int(ChumGamesClient.SubmitState.SENT), "")
	RankingService.envio_concluido.emit(int(ChumGamesClient.SubmitState.SENT), "classico")
	await wait_process_frames(3)
	assert_eq(_estado(stage), Estado.ENVIANDO, "C1424: SENT de outro id (ou sem id) nao fecha o resumo")
	assert_eq(_duplo.gets.size(), 0, "C1424: sinal de outro id nao pede a posicao")


func test_c1425_sent_normal_error_com_codigo_e_queued_desta_partida_produzem_seus_estados() -> void:
	await _ligar(0)
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	await _espera_estado(stage, Estado.ENVIADO)
	await wait_until(func() -> bool: return _duplo.gets.size() >= 1, 3.0)
	await wait_process_frames(3)
	assert_eq(_estado(stage), Estado.ENVIADO, "C1425: SENT normal (fila vazia) = Enviado")
	assert_eq(_duplo.gets.size(), 1, "C1425: SENT normal = 1 consulta de posicao")
	var id_desta: int = RankingService._ultimo_id_partida
	_liberar_stages()
	var itens: Array[Dictionary] = [
		{"estado": ChumGamesClient.SubmitState.QUEUED, "codigo": "", "esperado": Estado.NA_FILA},
		{"estado": ChumGamesClient.SubmitState.ERROR, "codigo": "OFFLINE", "esperado": Estado.NA_FILA},
	]
	for item: Dictionary in itens:
		Global.isolar_recordes()
		_recordes = RecordePeriodoStore.new(_dir.path_join("periodo_%d.cfg" % Time.get_ticks_usec()))
		_duplo.retem = true
		_duplo.posts.clear()
		var nova := _stage(GameModes.ID_CLASSICO)
		await _derrotar(nova, 10)
		id_desta = RankingService._ultimo_id_partida
		RankingService.ultimo_codigo_erro = ""
		RankingService.envio_da_partida_concluido.emit(id_desta, int(item["estado"]), String(item["codigo"]))
		assert_eq(_estado(nova), int(item["esperado"]), "C1425: estado %s desta partida (codigo lido do sinal)" % item["estado"])
		_liberar_stages()


func test_c1426_ranking_desligado_resolve_na_hora_sem_escuta() -> void:
	RankingService.ligado = false
	var base: int = RankingService.envio_da_partida_concluido.get_connections().size()
	var stage := _stage(GameModes.ID_CLASSICO)
	await _derrotar(stage, 10)
	assert_eq(_estado(stage), Estado.OCULTO, "C1426: desligado resolve na hora (Oculto), sem esperar sinal")
	assert_eq(
		RankingService.envio_da_partida_concluido.get_connections().size(), base, "C1426: sem escuta, nenhuma conexao do sinal novo"
	)


func _liberar_stages() -> void:
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	_stages = []
