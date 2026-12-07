extends GutTest

# f753 T6: a Stage liga o runner da aula (`primeira_partida`) e das dicas ao barramento de eventos (ADR 0019). A aula usa a
# regra do Zen ate o passo `subir`; flags gravadas em `user://` de um arquivo temporario (Global.opcoes trocado por teste e
# restaurado depois). Os eventos de jogo entram pelo barramento da Stage (`tutorial_eventos.emitir`), sem depender de fisica.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_aula.cfg"
const AULA_ATE_SUBIR: Array[StringName] = [&"andou", &"pulou", &"pousou_na_cor", &"pousou_na_cor"]

var _opcoes_anteriores: OptionsStore = null


func before_each() -> void:
	_limpar()
	Global.iniciado = false
	_opcoes_anteriores = Global.opcoes
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = false
	Global.platforms = []
	TutorialFlag.limpar_espelho_mecanicas()


func after_each() -> void:
	get_tree().paused = false
	Global.iniciado = false
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = false
	Global.platforms = []
	TutorialFlag.limpar_espelho_mecanicas()
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _novo_stage() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	return stage


# Libera a Stage no meio do teste e zera o estado de partida que ela deixou (para a Stage seguinte do mesmo teste)
func _liberar(stage: Node) -> void:
	remove_child(stage)
	stage.free()
	Global.iniciado = false
	Global.tutorial_visto_espelho = false
	Global.platforms = []
	TutorialFlag.limpar_espelho_mecanicas()


func _semear(chave: String, valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(TEST_PATH)
	cfg.set_value("tutorial", chave, valor)
	cfg.save(TEST_PATH)


func _valor_no_cfg(chave: String) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK:
		return null
	return cfg.get_value("tutorial", chave, null)


func _chaves_de_dica_no_cfg() -> Array[String]:
	var achadas: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK or not cfg.has_section("tutorial"):
		return achadas
	for chave in cfg.get_section_keys("tutorial"):
		if chave.begins_with(TutorialFlag.PREFIXO_MECANICA):
			achadas.append(chave)
	return achadas


func _perder(stage: Node) -> void:
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)


func _emitir(stage: Node, eventos: Array[StringName]) -> void:
	for evento in eventos:
		stage.tutorial_eventos.emitir(evento)


func _contar_controles(no: Node) -> int:
	var total: int = 1 if no is Control else 0
	for filho in no.get_children():
		total += _contar_controles(filho)
	return total


func test_c1774_aula_cair_reposiciona_sem_derrota_sem_game_over_e_sem_recorde() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_ativa, "controle: 1a partida em Classico abre a aula")
	assert_true(stage.regra is ZenRule, "controle: a regra efetiva da aula e a do Zen")
	var melhor_antes: int = Global.get_best_score()
	var ultima_antes: int = Global.get_last_score()
	_perder(stage)
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "aula: cair nao derrota")
	assert_false(stage.player.is_end(), "o gecko segue vivo")
	assert_ne(stage.animation.current_animation, "lose_animation", "sem animacao de game over")
	assert_eq(Global.get_best_score(), melhor_antes, "sem recorde gravado")
	assert_eq(Global.get_last_score(), ultima_antes, "sem ultima pontuacao gravada")


func test_c1775_mundo_parado_ate_subir_e_depois_a_regra_do_modo_volta() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var scroll_level: ScrollLevel = stage.get_node("ScrollLevel") as ScrollLevel
	assert_eq(stage.player.fator_scroll_forcado, 0.0, "aula: mundo parado no Player")
	assert_eq(scroll_level.fator_forcado, 0.0, "aula: mundo parado no ScrollLevel")
	_emitir(stage, [&"andou", &"pulou", &"pousou_na_cor"])
	assert_eq(stage.player.fator_scroll_forcado, 0.0, "antes do passo subir o mundo segue parado")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "controle: o passo subir ativou")
	assert_false(stage.regra is ZenRule, "no passo subir a regra volta a do modo")
	assert_eq(stage.player.fator_scroll_forcado, 1.0, "a tela desce (fator do Classico) no Player")
	assert_eq(scroll_level.fator_forcado, 1.0, "a tela desce (fator do Classico) no ScrollLevel")
	_perder(stage)
	assert_eq(stage.ultimo_estado["state"], GameState.STATE_LOST, "no passo subir cair e derrota de verdade")


func test_c1776_concluir_a_aula_grava_visto() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	assert_null(_valor_no_cfg("visto"), "antes do ultimo passo concluir nada foi gravado")
	stage.tutorial_eventos.emitir(&"pontuou_3")
	assert_eq(_valor_no_cfg("visto"), true, "pontuou_3 conclui a aula e grava tutorial/visto")
	assert_false(stage.aula_ativa, "aula encerrada")
	assert_false(stage.tutorial_runner_ativo(), "sem passo ativo depois da aula")


func test_c1776_abandonar_a_aula_no_meio_nao_grava() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou"])
	_perder(stage)
	_liberar(stage)
	assert_null(_valor_no_cfg("visto"), "abandonar a aula no meio nao grava tutorial/visto")


# Inicia a partida no modo pedido (Stage nova) e devolve o que a aula fez: aula ligada, runner criado e regra trocada
func _jogar_no_modo(modo: StringName) -> Dictionary:
	Global.set_modo_jogo(modo, false)
	var stage := await _novo_stage()
	var regra_do_modo: GameModeRule = stage.regra
	stage._on_Play_button_down()
	var achado := {
		"iniciou": stage.started,
		"aula": stage.aula_ativa,
		"runner": stage._runner_aula != null,
		"regra_trocada": stage.regra != regra_do_modo,
	}
	_liberar(stage)
	return achado


func test_c1777_aula_so_abre_em_classico_e_puro() -> void:
	var classico := await _jogar_no_modo(GameModes.ID_CLASSICO)
	assert_true(classico["aula"], "classico: a aula abre")
	assert_true(classico["regra_trocada"], "classico: a regra efetiva da aula e a do Zen")
	var puro := await _jogar_no_modo(GameModes.ID_PURO)
	assert_true(puro["aula"], "puro: a aula abre")
	var zen := await _jogar_no_modo(GameModes.ID_ZEN)
	assert_true(zen["iniciou"], "controle: o zen inicia a partida")
	assert_false(zen["aula"], "zen: a aula nao abre")
	assert_false(zen["runner"], "zen: o runner da aula nao liga")
	assert_false(zen["regra_trocada"], "zen: a regra do modo nao muda")
	var tempo := await _jogar_no_modo(GameModes.ID_TEMPO)
	assert_true(tempo["iniciou"], "controle: o tempo inicia a partida")
	assert_false(tempo["aula"], "tempo: a aula nao abre")
	assert_false(tempo["runner"], "tempo: o runner da aula nao liga")
	assert_false(tempo["regra_trocada"], "tempo: a regra do modo nao muda")
	# Diario: sem Play (nao gasta a tentativa do dia); a decisao do inicio da partida e a mesma
	Global.set_modo_jogo(GameModes.ID_DIARIO, false)
	var diario := await _novo_stage()
	var regra_do_diario: GameModeRule = diario.regra
	diario._preparar_tutorial_da_partida()
	assert_false(diario.aula_ativa, "diario: a aula nao abre")
	assert_null(diario._runner_aula, "diario: o runner da aula nao liga")
	assert_same(diario.regra, regra_do_diario, "diario: a regra do modo nao muda")


func test_c1778_dica_concluida_grava_flag_com_a_chave_ligada_e_sobrevive_a_reabertura() -> void:
	var stage := await _novo_stage()
	stage.dicas_gravam_flag = true
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	stage.tutorial_eventos.emitir(&"pontuou_3")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(stage.tutorial_runner_ativo(), "controle: dica racha ativa depois da aula")
	_emitir(stage, [&"saiu_da_que_racha"])
	assert_false(stage.tutorial_runner_ativo(), "dica concluida")
	assert_eq(_valor_no_cfg("dica_racha"), true, "dica concluida grava tutorial/dica_racha")
	_liberar(stage)
	# Reabertura: um OptionsStore novo sobre o mesmo arquivo le as flags (o espelho foi zerado acima)
	var flag := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	assert_true(flag.visto_mecanica("racha"), "reabertura: a flag da dica sobreviveu")
	assert_true(flag.visto(), "reabertura: o visto da aula sobreviveu")
	assert_false(flag.visto_mecanica("power_up"), "reabertura: outra mecanica segue nao vista")
	var nova := await _novo_stage()
	nova.dicas_gravam_flag = true
	nova._on_Play_button_down()
	assert_false(nova.aula_ativa, "reabertura: aula ja vista nao abre")
	_emitir(nova, [&"racha_a_vista"])
	assert_false(nova.tutorial_runner_ativo(), "reabertura: a dica racha nao reabre")
	_emitir(nova, [&"power_up_a_vista"])
	assert_true(nova.tutorial_runner_ativo(), "controle: a dica de outra mecanica ainda abre")


func test_c1779_sem_a_chave_dica_concluida_nao_grava_nem_reabre_na_mesma_partida() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	assert_false(stage.dicas_gravam_flag, "padrao: dicas nao gravam flag")
	stage._on_Play_button_down()
	_emitir(stage, [&"racha_a_vista"])
	assert_true(stage.tutorial_runner_ativo(), "controle: a dica abriu")
	_emitir(stage, [&"saiu_da_que_racha"])
	assert_false(stage.tutorial_runner_ativo(), "dica concluida")
	assert_eq(_chaves_de_dica_no_cfg().size(), 0, "nenhuma dica_* gravada em user://")
	_emitir(stage, [&"racha_a_vista"])
	assert_false(stage.tutorial_runner_ativo(), "a dica concluida nao reabre sozinha na mesma partida")


func test_c1780_seam_tutorial_visto_nao_abre_aula_nem_dicas_e_nao_grava() -> void:
	Global.aplicar_modo_tutorial("visto", true)
	assert_true(Global.tutorial_visto_espelho, "controle: o seam ligou o espelho")
	var stage := await _novo_stage()
	stage.dicas_gravam_flag = true
	stage._abrir_tutorial_revisao()
	stage._on_Play_button_down()
	assert_true(stage.started, "controle: a partida iniciou")
	assert_false(stage.aula_ativa, "seam: a aula nao abre (nem com Ver tutorial)")
	assert_null(stage._runner_aula, "seam: sem runner da aula")
	_emitir(stage, [&"racha_a_vista", &"power_up_a_vista", &"perto_da_borda"])
	assert_false(stage.tutorial_runner_ativo(), "seam: nenhuma dica abre")
	_emitir(stage, [&"saiu_da_que_racha"])
	assert_null(_valor_no_cfg("visto"), "seam: nenhuma flag de aula gravada")
	assert_eq(_chaves_de_dica_no_cfg().size(), 0, "seam: nenhuma flag de dica gravada")


func test_c1781_aula_vista_nao_abre_mas_a_dica_dispara_e_a_dica_gravada_nao() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_false(stage.aula_ativa, "visto=true: a aula nao abre")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(stage.tutorial_runner_ativo(), "visto=true: a dica da mecanica ainda dispara no 1o encontro (D2)")
	_liberar(stage)
	_semear("dica_racha", true)
	var nova := await _novo_stage()
	nova._on_Play_button_down()
	_emitir(nova, [&"racha_a_vista"])
	assert_false(nova.tutorial_runner_ativo(), "flag da mecanica gravada: a dica nao dispara")
	_emitir(nova, [&"perto_da_borda"])
	assert_true(nova.tutorial_runner_ativo(), "controle: a dica da borda (sem flag) dispara")


func test_c1782_dica_durante_a_aula_fica_suprimida_e_nao_gasta_a_flag() -> void:
	var stage := await _novo_stage()
	stage.dicas_gravam_flag = true
	stage._on_Play_button_down()
	_emitir(stage, [&"racha_a_vista", &"saiu_da_que_racha"])
	assert_null(_valor_no_cfg("dica_racha"), "a dica suprimida nao gastou a flag")
	assert_true(stage._runners_dica.has("racha"), "aula ativa: a dica nao concluiu (o runner dela segue esperando)")
	var dica: TutorialRunner = stage._runners_dica["racha"]
	assert_false(dica.aberto(), "aula ativa: a dica nao abre")
	assert_false(dica.concluido(), "aula ativa: a dica nao conclui")
	_emitir(stage, AULA_ATE_SUBIR)
	stage.tutorial_eventos.emitir(&"pontuou_3")
	assert_false(stage.aula_ativa, "controle: a aula acabou")
	_emitir(stage, [&"racha_a_vista"])
	assert_true((stage._runners_dica["racha"] as TutorialRunner).aberto(), "depois da aula a dica dispara no proximo encontro")
	_emitir(stage, [&"saiu_da_que_racha"])
	assert_eq(_valor_no_cfg("dica_racha"), true, "agora a dica gasta a flag")


func test_c1783_ver_tutorial_reabre_a_aula_mesmo_com_visto() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	stage._abrir_tutorial_revisao()
	stage._on_Play_button_down()
	assert_true(stage.aula_ativa, "Ver tutorial reabre a aula com visto=true")
	assert_true(stage.tutorial_runner_ativo(), "a aula tem passo ativo")
	assert_true(stage.regra is ZenRule, "a aula reaberta usa a regra do Zen")
	_liberar(stage)
	var sem_pedido := await _novo_stage()
	sem_pedido._on_Play_button_down()
	assert_false(sem_pedido.aula_ativa, "controle: sem Ver tutorial a aula vista nao abre")


func test_c1784_card_e_hint_seguem_e_a_aula_nao_cria_controle_novo() -> void:
	# Baseline = a propria Stage no menu (a mesma arvore, sem partida): iniciar a aula nao pode somar nenhum Control
	var stage := await _novo_stage()
	var controles_base: int = _contar_controles(stage)
	stage._on_Play_button_down()
	assert_true(stage.aula_ativa, "controle: a aula abriu")
	assert_true(stage.tutorial_card.esta_aberto(), "TutorialCard segue aberto como hoje")
	assert_true(stage.tutorial_card.visible, "TutorialCard segue visivel")
	assert_not_null(stage.touch_hint, "TouchHint segue na Stage")
	assert_eq(_contar_controles(stage), controles_base, "a aula nao criou nenhum Control alem do baseline")


func test_c1786_runner_ativo_com_passo_ativo_e_a_ponte_segue_o_card() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_false(stage.tutorial_runner_ativo(), "sem aula e sem dica aberta: false")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(stage.tutorial_runner_ativo(), "dica com passo ativo: true")
	stage._republicar_estado()
	assert_eq(stage.ultimo_estado["tutorial"], "fechado", "a ponte segue o card (fechado), nao o runner")
	_emitir(stage, [&"saiu_da_que_racha"])
	assert_false(stage.tutorial_runner_ativo(), "dica concluida: false")
	_liberar(stage)
	_limpar()
	var aula := await _novo_stage()
	aula._on_Play_button_down()
	assert_true(aula.tutorial_runner_ativo(), "aula com passo ativo: true")
	assert_eq(aula.ultimo_estado["tutorial"], "aberto", "a ponte espelha o card aberto")
	aula.tutorial_card.pular.emit()
	assert_true(aula.tutorial_runner_ativo(), "Pular fecha o card, a aula segue")
	assert_eq(aula.ultimo_estado["tutorial"], "fechado", "a ponte espelha o card fechado")
