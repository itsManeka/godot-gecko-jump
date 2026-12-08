extends GutTest

# Stage abre/fecha a aula do tutorial (f754 T3) e grava a flag "visto". O store da flag e um de caminho temporario
# (Global.opcoes trocado por teste e restaurado depois); nenhum teste toca user://options.cfg real. A aula so abre com toque
# (D2 b): os testes ligam `Global.toque_detectado` (o seam de `?dica=1`) e o desligam no teste que prova a ausencia.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial.cfg"

var _opcoes_anteriores: OptionsStore = null
var _cor_original: Enums.COLOR


func before_each() -> void:
	_limpar()
	_opcoes_anteriores = Global.opcoes
	_cor_original = Global.cor_gecko
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = true
	Global.platforms = []
	Global.iniciado = false
	TutorialFlag.limpar_espelho_mecanicas()


func after_each() -> void:
	get_tree().paused = false
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = false
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = _cor_original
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


func _visto_no_cfg() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK:
		return false
	return cfg.get_value("tutorial", "visto", false) == true


func _perder(stage: Node) -> void:
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)


func test_c203_sem_flag_iniciar_abre_aula_e_partida_ja_iniciada() -> void:
	var stage := await _novo_stage()
	assert_false(stage.aula_aberta(), "no menu a aula nao esta aberta")
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "sem flag a aula abre ao iniciar")
	assert_true(stage.tutorial_aula.visible, "aula visivel")
	assert_true(Global.is_iniciado(), "partida iniciada no mesmo frame, sem esperar a aula")


func test_c203_pausa_funciona_com_aula_aberta() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta())
	assert_true(stage._pausar(), "_pausar() funciona com a aula aberta")
	assert_true(get_tree().paused, "arvore pausada")
	assert_true(stage.aula_aberta(), "pausar nao fecha a aula")
	assert_false(_visto_no_cfg(), "pausar nao grava a flag")


# C1848 [mutacao]: pausa esconde a aula (o predicado de aula aberta segue verdadeiro) e retomar a mostra; o HUD de power-up
# some com a aula aberta (inclusive na pausa, que so esconde a aula) e volta ao fechar
func test_c1848_pausa_esconde_a_aula_e_retomar_a_mostra_e_o_hud_de_power_up_segue_a_aula() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var power_up := PowerUp.new()
	power_up.nome = &"fake_aula_hud"
	power_up.duracao = 10.0
	stage.power_up_estado.coletar(power_up)
	stage.power_up_hud.atualizar()
	assert_true(stage.tutorial_aula.visible, "fixture: aula visivel antes da pausa")
	assert_false(stage.power_up_hud.pastilha_visivel(), "C1848: aula aberta: o HUD de power-up fica oculto")
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage.power_up_hud.atualizar()
	assert_false(stage.tutorial_aula.visible, "C1848: pausada, a aula fica escondida")
	assert_true(stage.aula_aberta(), "C1848: a aula segue aberta durante a pausa")
	assert_false(stage.power_up_hud.pastilha_visivel(), "C1848: pausa nao devolve o HUD com a aula aberta")
	stage._retomar()
	assert_true(stage.tutorial_aula.visible, "C1848: retomar mostra a aula")
	assert_true(stage.aula_aberta(), "C1848: a aula segue aberta ao retomar")
	stage.tutorial_aula.pular_pressionado.emit()
	stage.power_up_hud.atualizar()
	assert_true(stage.power_up_hud.pastilha_visivel(), "C1848: fechada a aula, o HUD de power-up volta")


func test_c205_pontos_do_palco_nao_fecham_a_aula_nem_gravam() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_eq(stage.points, -1, "fixture: o palco comeca sem pontos")
	stage.player.add_point.emit()
	stage.player.add_point.emit()
	assert_true(stage.aula_aberta(), "pontos de pouso no palco nao fecham a aula")
	assert_false(_visto_no_cfg(), "pontos de pouso no palco nao gravam a flag")
	assert_false(Global.tutorial_visto_espelho, "pontos de pouso no palco nao ligam o espelho")


func test_c205_pouso_inicial_com_fisica_real_mantem_a_aula_aberta() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	await wait_physics_frames(30)
	assert_true(Global.is_iniciado(), "partida iniciada")
	assert_true(stage.aula_aberta(), "gecko parado na plataforma do palco: aula segue aberta")
	assert_false(_visto_no_cfg(), "gecko parado na plataforma do palco: flag nao gravada")


func test_c206_queda_na_aula_reposiciona_nao_grava_e_stage_seguinte_abre() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta())
	_perder(stage)
	# f753 T6 (D8): a 1a partida e a aula, que usa a regra do Zen: cair com a aula aberta reposiciona, nao derrota
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "aula Zen: a queda nao derrota")
	assert_true(stage.aula_aberta(), "a partida segue, a aula segue aberta")
	assert_false(_visto_no_cfg(), "a queda nao grava a flag no cfg")
	assert_false(Global.tutorial_visto_espelho, "derrota nao liga o espelho")
	remove_child(stage)
	stage.free()
	var nova := await _novo_stage()
	nova._on_Play_button_down()
	assert_true(nova.aula_aberta(), "Stage seguinte abre a aula de novo")


func test_c207_flag_corrompida_abre_aula_sem_crash() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("@@ nao e cfg")
	f.close()
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "flag corrompida = nao vista: a aula abre")


func test_c207_flag_gravada_nenhuma_aula_aberta() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("tutorial", "visto", true)
	cfg.save(TEST_PATH)
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_false(stage.aula_aberta(), "flag gravada: a aula nao abre")
	assert_false(stage.tutorial_aula.visible, "flag gravada: a aula nao aparece")


func test_c208_aula_oculta_no_menu_e_na_derrota() -> void:
	var stage := await _novo_stage()
	assert_false(stage.tutorial_aula.visible, "oculta no menu")
	stage._on_Play_button_down()
	assert_true(stage.tutorial_aula.visible)
	_perder(stage)
	# f753 T6 (D8): na aula (regra do Zen) a queda reposiciona; a derrota vem do fim da partida por outro caminho
	assert_true(stage.tutorial_aula.visible, "aula Zen: a queda reposiciona e a aula segue visivel")
	stage._encerrar_partida(stage.player)
	assert_false(stage.tutorial_aula.visible, "oculta na animacao de derrota")
	assert_false(stage.aula_aberta())


func test_c209_ponte_publica_tutorial_aberto_e_fechado() -> void:
	var stage := await _novo_stage()
	assert_eq(stage.ultimo_estado["tutorial"], "fechado", "menu: fechado")
	stage._on_Play_button_down()
	assert_eq(stage.ultimo_estado["tutorial"], "aberto", "partida iniciada sem flag: aberto")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_eq(stage.ultimo_estado["tutorial"], "fechado", "apos Pular: fechado")


# Estado apos a aula (04-plan): partida normal comeca limpa. O palco congela a dificuldade, o relogio da partida e o power-up
func test_a_partida_normal_comeca_limpa_depois_da_aula() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.palco_montado(), "fixture: palco montado na aula")
	var power_up := PowerUp.new()
	power_up.nome = &"fake_aula"
	power_up.duracao = 10.0
	stage.power_up_estado.coletar(power_up)
	for i in 30:
		stage._physics_process(0.5)
	assert_eq(stage.tempo_partida, 0.0, "relogio da partida parado com o palco montado")
	assert_eq(stage.dificuldade._segundos, 0.0, "dificuldade parada com o palco montado")
	assert_eq(stage.power_up_estado.restante(), 10.0, "power-up parado com o palco montado")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_false(stage.palco_montado(), "fixture: Pular devolveu o mundo")
	assert_eq(stage.points, -1, "a aula nao deixa pontos")
	stage._physics_process(0.5)
	assert_almost_eq(stage.tempo_partida, 0.5, 0.0001, "depois da aula o relogio da partida volta a contar")
	assert_almost_eq(stage.dificuldade._segundos, 0.5, 0.0001, "depois da aula a dificuldade volta a contar")
	assert_almost_eq(stage.power_up_estado.restante(), 9.5, 0.0001, "depois da aula o power-up volta a contar")
