extends GutTest

# f847 T9: roteamento do envio retido por conta na derrota. Stage real, RankingService (autoload) ligado ao transporte falso
# com o seam `?conta=` (anonima, nao-verificada, sem-apelido, real): o bloqueio chega pelo `envio_bloqueado`, o resumo vai a
# "precisa de conta" (distinto de `NA_FILA`), a acao abre a tela do destino e a derrota segue acionavel. Nenhuma rede.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const UNIX_FIXO := 1766000000.0
const SENHA := "S3nh4-Un1ca!"
const Estado = RankingResumoDerrota.Estado

class EspiaoLista:
	extends RefCounted
	var listas: int = 0
	var posicoes: int = 0

	func get_leaderboard(_modo: String, _escopo: String, _limite: int, _fresco: bool = false) -> ChumGamesClient.Result:
		listas += 1
		var itens: Array = []
		for i in 3:
			itens.append({"rank": i + 1, "nickname": "Jog%d" % (i + 1), "score": 5000 - i * 10, "updatedAt": "2026-12-01"})
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = {"items": itens}
		return r

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		posicoes += 1
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = null
		return r


# Falso que segura o POST do envio de score ate `liberar_post` (o reenvio do recorde fica em voo, como na rede) e registra a ordem
# dos pedidos do ranking: POST_inicio, POST_fim e GET_lista.
class FalsoPostSegurado:
	extends RankingBackendFalso
	signal liberar_post
	var segurar_post: bool = false
	var eventos: Array[String] = []

	func request(method: String, url: String, headers: PackedStringArray, body: String) -> ChumGamesHttpResponse:
		var caminho := url.split("?")[0]
		var verbo := method.to_upper()
		if verbo == "GET" and caminho.ends_with("/leaderboard"):
			eventos.append("GET_lista")
		if verbo == "POST" and caminho.ends_with("/scores"):
			eventos.append("POST_inicio")
			if segurar_post:
				await liberar_post
			eventos.append("POST_fim")
		return super.request(method, url, headers, body)


var _dir: String = ""
var _recordes: RecordePeriodoStore = null
var _stages: Array[Node] = []
var _recargas: int = 0
var _modo_original: StringName
var _dia_inicial_original: int
var _teste_habilitado_original: bool
var _espelho_original: bool
var _sem_derrota_original: bool
var _flags_originais: Dictionary = {}
var _motivo_original: String
var _flush_original: int


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t9_conta_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_recargas = 0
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
	_recordes = RecordePeriodoStore.new(_dir.path_join("periodo.cfg"))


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
	RankingService.fonte_conta = Callable()
	RankingService.fonte_stores = Callable()
	RankingService._uid_conhecido = ""
	RankingService._reenvios_em_voo = 0
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	await get_tree().process_frame
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


# Liga o autoload ao transporte falso com o estado de conta pedido (o mesmo do `?conta=` dos smokes).
func _ligar_falso(modo: String) -> void:
	RankingService.caminhos_iniciais = {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	RankingService.caminho_apelido = _dir.path_join("apelido.cfg")
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	RankingService._ligar_falso(modo)
	assert_true(RankingService.ligado, "fixture: o servico ligou no transporte falso (%s)" % modo)


func _stage(id: StringName = GameModes.ID_CLASSICO) -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(id, false)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: _recargas += 1
	stage.recorde_periodo = _recordes
	stage.relogio_ranking = func() -> float: return UNIX_FIXO
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	return stage


# Derrota por queda com `pontos` e a placa aberta (o envio fica deferido ate o proximo frame).
func _derrotar(stage: Node, pontos: int = 10) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage.tempo_partida = 0.0
	stage._encerrar_partida(stage.player)
	stage._abrir_derrota_overlay()


func _esperar_estado(stage: Node, estado: int, max_frames: int = 180) -> void:
	var n := 0
	while stage.resumo_derrota_estado() != estado and n < max_frames:
		await wait_process_frames(1)
		n += 1


func _entrar_em_conta_real() -> void:
	var resultado: ChumGamesAuth.AccountResult = await RankingService.entrar_email(
		RankingBackendFalso.CONTA_EXISTENTE_EMAIL, RankingBackendFalso.CONTA_EXISTENTE_SENHA
	)
	assert_true(resultado.ok, "fixture: entrar na conta existente do falso")


func _tocar_no_centro(stage: Node, r: Rect2) -> void:
	var overlay: DerrotaOverlay = stage.derrota_overlay
	for pressionado in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressionado
		ev.position = r.get_center()
		overlay.tratar_evento(ev)


func test_c2149_account_required_vira_precisa_de_conta_distinto_de_na_fila_e_a_acao_abre_conta() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	_derrotar(stage)
	await _esperar_estado(stage, Estado.PRECISA_CONTA)
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "C2149: ACCOUNT_REQUIRED leva ao estado precisa de conta")
	assert_ne(stage.resumo_derrota_estado(), Estado.NA_FILA, "C2149: o estado e distinto de Na fila")
	assert_eq(stage.resumo_derrota_linhas()[0], "Entre para ir ao ranking", "C2149: linha 1 do estado")
	assert_true(stage.derrota_overlay.precisa_conta(), "C2149: o overlay mostra o botao de conta")
	assert_eq(stage.derrota_overlay.rect_entrar().size, Vector2(312.0, 48.0), "C2149: botao de conta 312x48")
	assert_null(stage.conta_tela, "C2149: nenhuma tela de conta antes de pedir")
	_tocar_no_centro(stage, stage.derrota_overlay.rect_entrar())
	assert_not_null(stage.conta_tela, "C2149: a acao abre a tela de conta")
	assert_true(stage.conta_tela.esta_aberta(), "C2149: tela de conta aberta")
	assert_eq(stage.conta_tela.passo(), ContaFluxo.Passo.CONTA, "C2149: ACCOUNT_REQUIRED abre o menu Conta")


func test_c2179_email_not_verified_abre_verificar_email() -> void:
	_ligar_falso("nao-verificada")
	var stage := _stage()
	_derrotar(stage)
	await _esperar_estado(stage, Estado.PRECISA_CONTA)
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "C2179: EMAIL_NOT_VERIFIED leva ao estado precisa de conta")
	assert_eq(stage.resumo_derrota_linhas()[0], "Confirme seu e-mail", "C2179: texto do destino Verificar e-mail")
	stage.derrota_overlay.conta_pedida.emit()
	assert_true(stage.conta_tela != null and stage.conta_tela.esta_aberta(), "C2179: a acao abre a tela de conta")
	assert_eq(stage.conta_tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2179: o destino e Verificar e-mail")


func test_c2180_nickname_required_abre_o_dialogo_de_apelido() -> void:
	_ligar_falso("sem-apelido")
	var stage := _stage()
	_derrotar(stage)
	await _esperar_estado(stage, Estado.PRECISA_CONTA)
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "C2180: NICKNAME_REQUIRED leva ao estado precisa de conta")
	assert_eq(stage.resumo_derrota_linhas()[0], "Escolha um apelido", "C2180: texto do destino Apelido")
	stage.derrota_overlay.conta_pedida.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C2180: a acao abre o dialogo de apelido")
	assert_null(stage.conta_tela, "C2180: nenhuma tela de conta e instanciada")


func test_c2150_queued_por_rede_nao_mostra_a_acao_nem_abre_tela_de_conta() -> void:
	_ligar_falso("real")
	var stage := _stage()
	_derrotar(stage)
	# O mesmo desfecho que a rede sem conexao produz: QUEUED sem `blocked_by` (nenhum `envio_bloqueado`)
	RankingService.envio_da_partida_concluido.emit(
		RankingService._ultimo_id_partida, int(ChumGamesClient.SubmitState.QUEUED), ""
	)
	# e mesmo que um codigo de rede chegasse ao sinal de bloqueio, ele nao tem destino de conta
	RankingService.envio_bloqueado.emit("OFFLINE")
	await wait_process_frames(30)
	assert_eq(stage.resumo_derrota_estado(), Estado.NA_FILA, "C2150: sem conexao o resumo e Na fila")
	assert_false(stage.derrota_overlay.precisa_conta(), "C2150: a acao de conta nao aparece")
	assert_eq(stage.derrota_overlay.rect_entrar(), Rect2(), "C2150: sem retangulo do botao de conta")
	assert_null(stage.conta_tela, "C2150: nenhuma tela de conta e aberta")


func test_c2151_jogar_de_novo_e_menu_seguem_acionaveis_com_o_estado_precisa_de_conta() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	_derrotar(stage)
	await _esperar_estado(stage, Estado.PRECISA_CONTA)
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "fixture: derrota retida por conta")
	assert_true(stage.derrota_overlay.esta_aberto(), "C2151: a derrota nao espera nem fecha por causa do bloqueio")
	assert_eq(stage.derrota_overlay.rect_jogar_de_novo().position.y, stage.derrota_overlay.rect_conteudo().position.y + 256.0, "C2151: Jogar de novo em y=256 da placa")
	_tocar_no_centro(stage, stage.derrota_overlay.rect_jogar_de_novo())
	assert_eq(_recargas, 1, "C2151: Jogar de novo recarrega a Stage (continuar sem conta)")
	var outra := _stage()
	_derrotar(outra, 12)
	await _esperar_estado(outra, Estado.PRECISA_CONTA)
	_tocar_no_centro(outra, outra.derrota_overlay.rect_menu())
	assert_eq(_recargas, 2, "C2151: Menu recarrega a Stage (continuar sem conta)")


func test_c2152_depois_do_login_o_envio_retido_sai_e_o_resumo_atualiza_para_enviado() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	_derrotar(stage)
	await _esperar_estado(stage, Estado.PRECISA_CONTA)
	assert_eq(stage.resumo_derrota_estado(), Estado.PRECISA_CONTA, "fixture: derrota retida por conta")
	# Criar conta converte a sessao anonima mantendo o `uid` (o addon guarda o retido); a conta nasce sem apelido, e o do
	# dialogo (fluxo da ContaTela) libera o envio retido
	var resultado: ChumGamesAuth.AccountResult = await RankingService.criar_conta_email("novo@falso.test", SENHA)
	assert_true(resultado.ok, "C2152: o login (criar conta) no falso deu certo")
	assert_eq(await RankingService.definir_apelido("gecko"), RankingService.ResultadoApelido.SALVO, "C2152: apelido salvo")
	# O e-mail da conta nova nasce nao verificado: o jogador abre o link (o falso marca verificado) e "Ja verifiquei" (relê a
	# conta) libera o envio retido
	RankingService.backend_falso.marcar_verificado()
	var conferida: ChumGamesAuth.AccountResult = await RankingService.conferir_verificacao()
	assert_true(conferida.ok, "C2152: a verificacao foi conferida")
	await _esperar_estado(stage, Estado.ENVIADO, 900)
	assert_eq(stage.resumo_derrota_estado(), Estado.ENVIADO, "C2152: o envio retido saiu e o resumo foi a enviado")
	assert_false(stage.derrota_overlay.precisa_conta(), "C2152: o botao de conta saiu da derrota")
	assert_eq(stage.derrota_overlay.rect_conteudo().size.y, 456.0, "C2152: a placa volta ao layout de sempre")


# ---- f847 T9.corr2: so conta real com e-mail verificado tem apelido (o servidor recusa a anonima e a nao verificada) ----

# Tira o apelido que o seam alinhou no cache local: a abertura automatica do Ranking so dispara com apelido vazio
func _limpar_apelido_local() -> void:
	RankingApelidoStore.new(RankingService.caminho_apelido).limpar()
	assert_eq(RankingService.apelido_local(), "", "fixture: sem apelido local")


func _confere_roteado_para_a_conta(stage: Node, passo: int, rotulo: String) -> void:
	assert_false(stage.apelido_dialogo.esta_aberto(), "%s: o dialogo de apelido nao abre" % rotulo)
	assert_not_null(stage.conta_tela, "%s: a ContaTela abre" % rotulo)
	assert_true(stage.conta_tela != null and stage.conta_tela.esta_aberta(), "%s: ContaTela aberta" % rotulo)
	assert_eq(stage.conta_tela.passo(), passo, "%s: no passo da conta que resolve" % rotulo)


func test_t9c2_abertura_do_ranking_sem_conta_real_nao_abre_o_dialogo_de_apelido() -> void:
	_ligar_falso("anonima")
	_limpar_apelido_local()
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	assert_true(stage.ranking_tela.esta_aberta(), "T9.corr2: o ranking abre com a lista e o convite")
	assert_true(stage.ranking_tela.ranking_ligado, "fixture: ranking ligado (sem conta real)")
	assert_false(stage.apelido_dialogo.esta_aberto(), "T9.corr2: sem conta real nada abre sozinho (o servidor recusaria o apelido)")
	assert_null(stage.conta_tela, "T9.corr2: nenhuma ContaTela na abertura do ranking")
	assert_false(stage.ranking_tela.entrada_suspensa, "T9.corr2: a lista segue acionavel")


func test_t9c2_abertura_do_ranking_com_conta_real_nao_verificada_nao_abre_o_dialogo_de_apelido() -> void:
	_ligar_falso("nao-verificada")
	_limpar_apelido_local()
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	assert_true(stage.ranking_tela.esta_aberta(), "T9.corr2: o ranking abre")
	assert_false(stage.apelido_dialogo.esta_aberto(), "T9.corr2: conta real nao verificada nao abre o dialogo sozinho")
	assert_null(stage.conta_tela, "T9.corr2: nem abre a ContaTela sozinho")


func test_t9c2_abertura_do_ranking_com_conta_real_verificada_sem_apelido_abre_o_dialogo() -> void:
	_ligar_falso("sem-apelido")
	_limpar_apelido_local()
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	assert_true(stage.apelido_dialogo.esta_aberto(), "T9.corr2: conta real verificada sem apelido abre o dialogo")
	assert_null(stage.conta_tela, "T9.corr2: sem ContaTela")


func test_t9c2_botao_de_apelido_do_ranking_sem_conta_real_abre_a_conta_no_passo_conta() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	stage.ranking_tela.apelido_pedido.emit()
	_confere_roteado_para_a_conta(stage, ContaFluxo.Passo.CONTA, "T9.corr2 ranking sem conta")
	assert_true(stage.ranking_tela.entrada_suspensa, "T9.corr2: o ranking nao consome a entrada por baixo")


func test_t9c2_botao_de_apelido_do_ranking_com_conta_nao_verificada_abre_verificar_email() -> void:
	_ligar_falso("nao-verificada")
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	stage.ranking_tela.apelido_pedido.emit()
	_confere_roteado_para_a_conta(stage, ContaFluxo.Passo.VERIFICAR_EMAIL, "T9.corr2 ranking nao verificada")


func test_t9c2_botao_de_apelido_do_ranking_com_conta_verificada_abre_o_dialogo() -> void:
	_ligar_falso("sem-apelido")
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	stage.apelido_dialogo.fechar(true)
	stage.ranking_tela.apelido_pedido.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "T9.corr2: conta real verificada abre o dialogo pelo botao")
	assert_null(stage.conta_tela, "T9.corr2: sem ContaTela")


func test_t9c2_apelido_da_privacidade_sem_conta_real_abre_a_conta_no_passo_conta() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	stage.privacidade_screen.apelido_pedido.emit()
	_confere_roteado_para_a_conta(stage, ContaFluxo.Passo.CONTA, "T9.corr2 privacidade sem conta")
	assert_true(stage.privacidade_screen.entrada_suspensa, "T9.corr2: a Privacidade nao consome a entrada por baixo")


func test_t9c2_apelido_da_privacidade_com_conta_nao_verificada_abre_verificar_email() -> void:
	_ligar_falso("nao-verificada")
	var stage := _stage()
	stage.privacidade_screen.apelido_pedido.emit()
	_confere_roteado_para_a_conta(stage, ContaFluxo.Passo.VERIFICAR_EMAIL, "T9.corr2 privacidade nao verificada")


func test_t9c2_apelido_da_privacidade_com_conta_verificada_abre_o_dialogo() -> void:
	_ligar_falso("sem-apelido")
	var stage := _stage()
	stage.privacidade_screen.apelido_pedido.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "T9.corr2: conta real verificada abre o dialogo pela Privacidade")
	assert_null(stage.conta_tela, "T9.corr2: sem ContaTela")


# Ranking aberto: a conta real que muda de valor recarrega a lista e a posicao do modo/escopo aberto; a mesma conta nao
func _ranking_com_espiao() -> Array:
	var stage := _stage()
	var espiao := EspiaoLista.new()
	stage.ranking_tela.cliente = espiao
	stage.abrir_ranking("classico", "all")
	await wait_process_frames(3)
	assert_eq(espiao.listas, 1, "fixture: a abertura pediu a lista 1x")
	assert_eq(espiao.posicoes, 1, "fixture: a abertura pediu a posicao 1x")
	return [stage, espiao]


func test_t9c2_conta_que_vira_real_com_o_ranking_aberto_recarrega_a_lista_e_a_posicao() -> void:
	_ligar_falso("anonima")
	var par := await _ranking_com_espiao()
	var stage: Node = par[0]
	var espiao: EspiaoLista = par[1]
	await _entrar_em_conta_real()
	stage.ranking_tela.atualizar_conta()
	await wait_process_frames(3)
	assert_true(stage.ranking_tela.conta_real, "fixture: a tela leu a conta real")
	assert_eq(espiao.listas, 2, "T9.corr2: virar conta real pede a lista de novo")
	assert_eq(espiao.posicoes, 2, "T9.corr2: virar conta real pede a posicao (get_my_rank) de novo")


func test_t9c2_sair_da_conta_com_o_ranking_aberto_recarrega_a_lista_e_a_posicao() -> void:
	_ligar_falso("real")
	var par := await _ranking_com_espiao()
	var stage: Node = par[0]
	var espiao: EspiaoLista = par[1]
	stage.sair_da_conta()
	await wait_process_frames(3)
	assert_false(stage.ranking_tela.conta_real, "fixture: a tela leu a conta nao real")
	assert_eq(espiao.listas, 2, "T9.corr2: sair da conta pede a lista de novo")
	assert_eq(espiao.posicoes, 2, "T9.corr2: sair da conta pede a posicao (get_my_rank) de novo")


func test_t9c2_conta_sem_mudanca_de_real_nao_recarrega_o_ranking() -> void:
	_ligar_falso("real")
	var par := await _ranking_com_espiao()
	var stage: Node = par[0]
	var espiao: EspiaoLista = par[1]
	stage.ranking_tela.atualizar_conta()
	RankingService.conta_alterada.emit()
	await wait_process_frames(3)
	assert_true(stage.ranking_tela.conta_real, "fixture: segue conta real")
	assert_eq(espiao.listas, 1, "T9.corr2: a mesma conta nao pede a lista de novo")
	assert_eq(espiao.posicoes, 1, "T9.corr2: a mesma conta nao pede a posicao de novo")


# ---- f847 T9.corr3 ----

# 09 linha 45: o convite do rodape do ranking leva ao passo certo (Verificar e-mail para a conta real nao verificada)
func test_t9_corr3_convite_verificar_email_do_ranking_abre_a_conta_no_passo_verificar_email() -> void:
	_ligar_falso("nao-verificada")
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	await wait_process_frames(3)
	assert_true(stage.ranking_tela.convite_visivel(), "o convite aparece no rodape")
	assert_eq(stage.ranking_tela.texto_item(RankingTela.Item.CONVITE), "Verificar e-mail", "o convite da conta nao verificada")
	stage.ranking_tela.convite_pedido.emit()
	assert_true(stage.conta_tela != null and stage.conta_tela.esta_aberta(), "o convite abre a tela de conta")
	assert_eq(stage.conta_tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "leva ao passo Verificar e-mail")
	assert_true(stage.ranking_tela.entrada_suspensa, "o ranking nao consome a entrada por baixo")


func test_t9_corr3_convite_entrar_do_ranking_segue_no_passo_conta() -> void:
	_ligar_falso("anonima")
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	await wait_process_frames(3)
	assert_eq(stage.ranking_tela.texto_item(RankingTela.Item.CONVITE), "Entrar para aparecer", "o convite sem conta")
	stage.ranking_tela.convite_pedido.emit()
	assert_eq(stage.conta_tela.passo(), ContaFluxo.Passo.CONTA, "sem conta o convite leva ao passo Conta")


# 09 linha 44, ponta a ponta: servico real + falso dinamico + Stage real. O recorde local (6) e maior que o do servidor (4); ao
# entrar na conta o POST do reenvio sai antes do GET da lista e a 1a lista depois do login ja traz o 6, sem trocar de aba.
func test_t9_corr3_c2188_entrar_em_conta_com_recorde_local_maior_a_primeira_lista_ja_traz_o_recorde_local() -> void:
	var backend := FalsoPostSegurado.new()
	# Conta existente do falso com apelido e 4 pontos no servidor; o recorde local do jogador e 6
	backend.aplicar_modo_conta("anonima")
	backend.apelido = "Gecko"
	backend.aplicar_lista_dinamica(true)
	backend._scores[backend._chave_score("classico", RankingBackendFalso.CONTA_EXISTENTE_UID)] = 4
	RankingService.caminho_apelido = _dir.path_join("apelido.cfg")
	RankingService.caminho_enviado = _dir.path_join("enviado.cfg")
	var config := ChumGamesConfig.for_dev(RankingService.URL_FALSA, RankingService.CHAVE_FALSA, RankingConfigJogo.GAME_ID)
	var caminhos := {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	assert_true(RankingService.usar(config, backend, caminhos), "fixture: o servico ligou no transporte falso dinamico")
	var store := BestScoreStore.new(_dir.path_join("best_classico.cfg"))
	store.save_best(6)
	RankingService.fonte_stores = func() -> Dictionary: return {"classico": store}
	var stage := _stage()
	stage.abrir_ranking("classico", "all")
	var n := 0
	while stage.ranking_tela.estado_atual() != RankingTelaDados.Estado.LISTA and n < 600:
		await wait_process_frames(1)
		n += 1
	assert_eq(stage.ranking_tela.estado_atual(), RankingTelaDados.Estado.LISTA, "fixture: a 1a lista (sem conta) chegou")
	assert_false(stage.ranking_tela.conta_real, "fixture: a tela abriu sem conta real")
	# Entra na conta existente pelo login de verdade: o reenvio do recorde (POST) fica em voo, retido pelo falso
	backend.eventos.clear()
	backend.segurar_post = true
	var resultado: ChumGamesAuth.AccountResult = await RankingService.entrar_email(
		RankingBackendFalso.CONTA_EXISTENTE_EMAIL, RankingBackendFalso.CONTA_EXISTENTE_SENHA
	)
	assert_true(resultado.ok, "fixture: entrou na conta existente")
	await wait_process_frames(10)
	assert_true(stage.ranking_tela.conta_real, "fixture: a tela leu a conta real")
	assert_true(RankingService.reenvio_pendente(), "C2188: o reenvio do recorde local esta em voo")
	assert_true(backend.eventos.has("POST_inicio"), "C2188: o POST do reenvio saiu")
	assert_false(backend.eventos.has("GET_lista"), "C2188: com o reenvio em voo a lista NAO e pedida (nenhum GET antes do POST)")
	backend.liberar_post.emit()
	n = 0
	while stage.ranking_tela.estado_atual() != RankingTelaDados.Estado.LISTA and n < 600:
		await wait_process_frames(1)
		n += 1
	await wait_process_frames(5)
	assert_eq(stage.ranking_tela.estado_atual(), RankingTelaDados.Estado.LISTA, "C2188: a lista chegou depois do reenvio")
	var ordem: Array = backend.eventos.filter(func(e: String) -> bool: return e == "POST_fim" or e == "GET_lista")
	assert_eq(ordem.size(), 2, "C2188: um POST concluido e UM GET da lista depois do login")
	assert_eq(String(ordem[0]), "POST_fim", "C2188: o GET da lista sai depois do fim do POST")
	var meu: ChumGamesClient.Result = stage.ranking_tela.resultado_meu_rank()
	assert_not_null(meu, "C2188: a posicao veio com a lista")
	assert_eq(int((meu.data as Dictionary)["score"]), 6, "C2188: a 1a lista apos o login ja traz o recorde local maior (6, nao o 4 do servidor)")


func test_c2157_sair_volta_a_sem_conta_com_o_recorde_local_e_apagar_dados_termina_sem_conta() -> void:
	_ligar_falso("anonima")
	Global.keeper_do_modo(GameModes.ID_CLASSICO).set_score(50)
	var melhor_antes: int = Global.get_best_score()
	var stage := _stage()
	await _entrar_em_conta_real()
	assert_true(ContaAcoes.conta_real(RankingService.conta()), "fixture: entrou em conta real")
	stage.sair_da_conta()
	assert_false(ContaAcoes.conta_real(RankingService.conta()), "C2157: Sair volta a sem conta")
	assert_eq(Global.get_best_score(), melhor_antes, "C2157: o recorde local permanece depois de Sair")
	await _entrar_em_conta_real()
	assert_true(ContaAcoes.conta_real(RankingService.conta()), "fixture: de novo com conta real")
	var apagou: int = await RankingService.apagar_meus_dados()
	assert_eq(apagou, RankingService.ResultadoApagar.APAGADO, "C2157: apagar os dados deu certo")
	assert_false(ContaAcoes.conta_real(RankingService.conta()), "C2157: apagar meus dados com conta real termina em sem conta")
