extends GutTest

# f847 T11: o jogo sem conta e sem rede. Boot com o falso offline e com o ranking desligado vai ao menu sem tela de conta, sem
# espera de rede e sem `push_error`; a derrota sem conta grava o recorde local e nada e aceito pelo servidor; o `_ready` do
# servico nao tem `await`; o estado da conta e leitura local (`conta()`). Nenhuma rede, nenhum arquivo em `user://` real.

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_LIVRES := {"gut": false, "display": "windows", "game_bot_spec": "", "webdriver": false}
const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const UNIX_FIXO := 1766000000.0
const Estado = RankingResumoDerrota.Estado

var _dir: String = ""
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
var _enviados: Array[int] = []
var _enviados_da_partida: Array[int] = []


# Falso offline: a rede simulada falha em toda requisicao e cada uma fica registrada em `chamadas`.
class FalsoOffline:
	extends RankingBackendFalso

	func request(method: String, url: String, headers: PackedStringArray, body: String) -> ChumGamesHttpResponse:
		chamadas.append({"method": method, "url": url, "headers": headers, "body": body})
		return ChumGamesHttpResponse.failure(ChumGamesHttpResponse.ErrorKind.OFFLINE, "sem rede")


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t11_boot_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_enviados = []
	_enviados_da_partida = []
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
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stages = []
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo.cfg"))
	RankingService.ligado = false
	RankingService.ligado_falso = false
	RankingService.backend_falso = null


func after_each() -> void:
	get_tree().paused = false
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	_stages = []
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
	RankingService.ligado_falso = false
	RankingService.backend_falso = null
	RankingService.caminhos_iniciais = {}
	RankingService.caminho_apelido = ""
	RankingService.caminho_enviado = ""
	RankingService.motivo_desligado = _motivo_original
	RankingService.flush_disparos = _flush_original
	RankingService.ultimo_codigo_erro = ""
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	await get_tree().process_frame
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


func _caminhos() -> Dictionary:
	return {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}


func _config() -> ChumGamesConfig:
	return ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")


func _cfg_valido() -> String:
	var caminho := _dir.path_join("ranking_local.cfg")
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string('[ranking]\nambiente="dev"\napi_base_url="https://chumgames-dev.web.app/api"\nfirebase_api_key="chave-de-teste"\n')
	arquivo.close()
	return caminho


func _stage() -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: pass
	stage.recorde_periodo = _recordes
	stage.relogio_ranking = func() -> float: return UNIX_FIXO
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	return stage


func _contar_telas_de_conta(raiz: Node) -> int:
	var total := 0
	for no: Node in raiz.find_children("*", "", true, false):
		if no is ContaTela:
			total += 1
	return total


func _derrotar(stage: Node, pontos: int) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = 0.0
	stage._encerrar_partida(stage.player)
	stage._abrir_derrota_overlay()


func _ao_enviar(estado: int, _modo_id: String) -> void:
	_enviados.append(estado)


func _ao_concluir_da_partida(_id_partida: int, estado: int, _codigo: String) -> void:
	_enviados_da_partida.append(estado)


func test_c2166_boot_com_falso_offline_e_com_ranking_desligado_mostra_o_menu_sem_tela_de_conta_nem_rede_no_ready() -> void:
	var erros_antes: int = get_logger().get_errors().size()
	# Ranking desligado: o menu nasce, nenhuma tela de conta, `conta()` vazia sem tocar nada.
	var desligado := _stage()
	assert_false(Global.iniciado, "C2166: desligado, o jogo abre no menu (partida nao iniciada)")
	assert_null(desligado.conta_tela, "C2166: desligado, nenhuma tela de conta no boot")
	assert_eq(_contar_telas_de_conta(desligado), 0, "C2166: desligado, 0 ContaTela na arvore")
	assert_true(RankingService.conta().is_empty(), "C2166: desligado, a conta e vazia")

	# Servico novo, falso offline, fila vazia: o `_ready` termina no mesmo frame e nao faz nenhuma requisicao.
	var falso := FalsoOffline.new()
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_LIVRES
	servico.caminho_config = _cfg_valido()
	servico.http_inicial = falso
	servico.caminhos_iniciais = _caminhos()
	add_child_autofree(servico)
	assert_true(servico.ready_concluido, "C2166: o _ready terminou no mesmo frame, offline")
	assert_true(servico.ligado, "C2166: o servico ligou mesmo sem rede")
	assert_eq(falso.chamadas.size(), 0, "C2166: nenhuma requisicao no _ready (sessao nao e pedida no boot)")
	ChumGames.configure(null)

	# Menu com o falso offline ligado no autoload: 0 telas de conta, 0 requisicoes ate aqui.
	var falso_stage := FalsoOffline.new()
	assert_true(RankingService.usar(_config(), falso_stage, _caminhos()), "fixture: autoload ligado ao falso offline")
	var offline := _stage()
	assert_false(Global.iniciado, "C2166: offline, o jogo abre no menu (partida nao iniciada)")
	assert_null(offline.conta_tela, "C2166: offline, nenhuma tela de conta no boot")
	assert_eq(_contar_telas_de_conta(offline), 0, "C2166: offline, 0 ContaTela na arvore")
	assert_eq(falso_stage.chamadas.size(), 0, "C2166: offline, o boot do menu nao pediu sessao nem rede")
	await wait_process_frames(2)
	assert_eq(get_logger().get_errors().size(), erros_antes, "C2166: 0 push_error no boot")


func test_c2167_derrota_sem_conta_grava_o_recorde_local_e_o_servidor_falso_nao_aceita_envio() -> void:
	RankingService.caminhos_iniciais = _caminhos()
	RankingService.caminho_apelido = _dir.path_join("apelido.cfg")
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	RankingService._ligar_falso("anonima")
	assert_true(RankingService.ligado, "fixture: servico ligado no falso, sessao anonima")
	assert_false(ContaAcoes.conta_real(RankingService.conta()), "fixture: sem conta real")
	RankingService.envio_concluido.connect(_ao_enviar)
	RankingService.envio_da_partida_concluido.connect(_ao_concluir_da_partida)
	var melhor_antes: int = Global.get_best_score()
	var stage := _stage()
	_derrotar(stage, 10)
	var n := 0
	while stage.resumo_derrota_estado() != Estado.PRECISA_CONTA and n < 180:
		await wait_process_frames(1)
		n += 1
	RankingService.envio_concluido.disconnect(_ao_enviar)
	RankingService.envio_da_partida_concluido.disconnect(_ao_concluir_da_partida)
	assert_eq(Global.get_best_score(), maxi(melhor_antes, 10), "C2167: a derrota sem conta grava o recorde local (BestScoreStore)")
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "C2167: o envio ficou retido por falta de conta")
	assert_false(_enviados.has(int(ChumGamesClient.SubmitState.SENT)), "C2167: 0 scores aceitos pelo servidor falso (nenhum SENT)")
	assert_false(
		_enviados_da_partida.has(int(ChumGamesClient.SubmitState.SENT)), "C2167: 0 scores aceitos pelo servidor falso na partida"
	)


func test_c2168_ready_do_ranking_service_nao_tem_await() -> void:
	var fonte: String = FileAccess.get_file_as_string("res://scripts/RankingService.gd")
	var inicio: int = fonte.find("func _ready() -> void:")
	assert_gt(inicio, -1, "fixture: _ready encontrado no fonte")
	var fim: int = fonte.find("\nfunc ", inicio + 1)
	assert_gt(fim, inicio, "fixture: fim do _ready encontrado")
	var corpo: String = fonte.substr(inicio, fim - inicio)
	assert_eq(corpo.count("await"), 0, "C2168: RankingService._ready nao tem nenhum await no corpo")


func test_c2169_estado_da_conta_e_leitura_local_e_nao_espera_a_rede_offline() -> void:
	var falso := FalsoOffline.new()
	assert_true(RankingService.usar(_config(), falso, _caminhos()), "fixture: autoload ligado ao falso offline")
	var antes: int = falso.chamadas.size()
	var dados: Dictionary = {}
	for i in 3:
		dados = RankingService.conta()
	assert_eq(falso.chamadas.size(), antes, "C2169: ler a conta nao faz requisicao (leitura local, nao espera a rede)")
	assert_true(dados is Dictionary, "C2169: a conta e um Dictionary de leitura local")
	assert_false(ContaAcoes.conta_real(dados), "C2169: offline e sem sessao, o estado e sem conta real")
