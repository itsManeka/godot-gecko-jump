extends GutTest

# Opcoes > Ver tutorial sobre o runner (f754 T6, D6): fecha Opcoes e abre a aula agora, por pedido explicito. Do menu inicia a
# partida em aula; da pausa descarta a partida (sem recorde) e a Stage recarregada nasce jogando em aula; em Zen/Tempo/Diario a
# aula roda como Classico so nessa partida; abre mesmo sem touchscreen. A flag `tutorial/visto` nao muda. A recarga da cena e
# injetada (`recarregar_cena`): o GUT nao pode trocar a cena do proprio runner.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_revisao.cfg"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const AULA_ATE_SUBIR: Array[StringName] = [
	&"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up", &"saiu_da_que_racha",
	&"pousou_na_cor", &"pousou_na_cor"
]

var _opcoes_anteriores: OptionsStore = null
var _cor_original: Enums.COLOR
var _modo_original: StringName = GameModes.ID_CLASSICO


func before_each() -> void:
	_limpar()
	_opcoes_anteriores = Global.opcoes
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	_cor_original = Global.cor_gecko
	_modo_original = Global.get_modo_jogo()
	Global.iniciado = false
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = true
	Global.platforms = []
	Global.aula_ao_nascer = false
	Global.iniciar_ao_nascer = false


func after_each() -> void:
	get_tree().paused = false
	Global.iniciado = false
	Global.aula_ao_nascer = false
	Global.iniciar_ao_nascer = false
	Global.set_modo_jogo(_modo_original, false)
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = false
	Global.platforms = []
	Global.cor_gecko = _cor_original
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# `visto` ja gravado: a aula so abre por pedido explicito
func _gravar_visto() -> void:
	Global.opcoes.save_value("tutorial", "visto", true)
	Global.tutorial_visto_espelho = true


func _flag_gravada() -> Variant:
	return Global.opcoes.load_value("tutorial", "visto", null)


# Stage no menu com a recarga de cena contada em `reinicios[0]`
func _stage_no_menu(reinicios: Array[int]) -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.apply_layout(VISIVEL, SAFE_TOTAL)
	stage.recarregar_cena = func() -> void: reinicios[0] += 1
	return stage


# Partida em curso e pausada, com `visto` gravado (a aula da 1a partida nao abre); recarga de cena contada
func _stage_pausado(reinicios: Array[int]) -> Node:
	var stage: Node = await _stage_no_menu(reinicios)
	stage._on_Play_button_down()
	await wait_process_frames(2)
	stage._pausar()
	return stage


# Libera a Stage no meio do teste (a seguinte do mesmo teste nasce com o estado global que a anterior deixou)
func _liberar(stage: Node) -> void:
	get_tree().paused = false
	remove_child(stage)
	stage.free()
	Global.iniciado = false
	Global.platforms = []


# Cada evento entra e o relogio da Stage vence o `check` pendente (a troca de palco)
func _emitir(stage: Node, eventos: Array[StringName]) -> void:
	for evento in eventos:
		stage.tutorial_eventos.emitir(evento)
		stage.avancar_check(stage.DURACAO_CHECK_S)


func _perder(stage: Node) -> void:
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)


# C1858 [mutacao]: do menu, "Ver tutorial" fecha Opcoes e inicia a partida em aula (mesmo com `visto` gravado); concluir a aula
# nao muda a flag
func test_c1858_ver_tutorial_do_menu_fecha_opcoes_inicia_a_aula_e_concluir_nao_muda_visto() -> void:
	_gravar_visto()
	var reinicios: Array[int] = [0]
	var stage := await _stage_no_menu(reinicios)
	stage._abrir_opcoes_do_menu()
	assert_true(stage.options_screen.esta_aberta(), "fixture: Opcoes aberta pelo menu")
	assert_false(stage.started, "fixture: partida nao iniciada")
	stage.options_screen.ver_tutorial.emit()
	assert_false(stage.options_screen.esta_aberta(), "C1858: Opcoes fecha")
	assert_true(stage.started, "C1858: a partida inicia")
	assert_true(stage.aula_ativa, "C1858: a partida inicia em aula (visto ja gravado nao impede o pedido)")
	assert_true(stage.aula_aberta(), "C1858: a apresentacao da aula esta aberta")
	assert_eq(reinicios[0], 0, "C1858: em Classico a partida inicia no lugar, sem recarregar a Stage")
	assert_eq(_flag_gravada(), true, "C1858: abrir a aula nao mexe em `visto`")
	_emitir(stage, AULA_ATE_SUBIR)
	_emitir(stage, [&"pontuou_3"])
	assert_false(stage.aula_aberta(), "C1858: concluir fecha a aula")
	assert_eq(_flag_gravada(), true, "C1858: concluir deixa `visto` como estava")


# C1858 (Pular): pular a aula reaberta tambem deixa `visto` como estava
func test_c1858_pular_a_aula_reaberta_deixa_visto_como_estava() -> void:
	_gravar_visto()
	var reinicios: Array[int] = [0]
	var stage := await _stage_no_menu(reinicios)
	stage._abrir_opcoes_do_menu()
	stage.options_screen.ver_tutorial.emit()
	assert_true(stage.aula_aberta(), "fixture: aula reaberta")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_false(stage.aula_aberta(), "Pular fecha a aula")
	assert_eq(_flag_gravada(), true, "C1858: Pular deixa `visto` como estava")
	assert_true(stage.tutorial_flag.visto(), "C1858: a flag segue vista")


# C1859 [mutacao]: da pausa, "Ver tutorial" descarta a partida sem registrar recorde e a Stage recarregada nasce em aula
func test_c1859_ver_tutorial_da_pausa_reinicia_em_aula_e_descarta_a_partida_sem_recorde() -> void:
	_gravar_visto()
	var reinicios: Array[int] = [0]
	var stage := await _stage_pausado(reinicios)
	var melhor_antes: int = Global.get_best_score()
	var ultima_antes: int = Global.get_last_score()
	stage.points = melhor_antes + 10
	stage.pause_overlay.opcoes.emit()
	assert_true(stage.options_screen.esta_aberta(), "fixture: Opcoes aberta pela pausa")
	stage.options_screen.ver_tutorial.emit()
	assert_eq(reinicios[0], 1, "C1859: a Stage e recarregada uma vez")
	assert_true(Global.aula_ao_nascer, "C1859: a Stage nova nasce pedindo a aula")
	assert_true(Global.iniciar_ao_nascer, "C1859: a Stage nova nasce jogando")
	assert_eq(Global.get_best_score(), melhor_antes, "C1859: a partida descartada nao grava o recorde")
	assert_eq(Global.get_last_score(), ultima_antes, "C1859: a partida descartada nao grava a ultima pontuacao")
	assert_false(stage.options_screen.esta_aberta(), "C1859: Opcoes fecha")
	assert_false(get_tree().paused, "C1859: a arvore volta a rodar")
	_liberar(stage)
	var nova := await _stage_no_menu(reinicios)
	assert_true(nova.started, "C1859: a Stage recarregada nasce jogando")
	assert_true(nova.aula_ativa, "C1859: a Stage recarregada nasce em aula (visto ja gravado)")
	assert_true(nova.aula_aberta(), "C1859: a apresentacao da aula esta aberta")
	assert_false(Global.aula_ao_nascer, "C1859: a flag foi consumida pela Stage nova")
	assert_false(Global.iniciar_ao_nascer, "C1859: a flag de iniciar foi consumida")
	assert_eq(_flag_gravada(), true, "C1859: `visto` segue como estava")


# C1860 [mutacao]: em Zen/Tempo/Diario a aula roda como Classico so nessa partida e o modo salvo nao muda
func test_c1860_em_zen_tempo_e_diario_a_aula_roda_como_classico_e_o_modo_salvo_nao_muda() -> void:
	for modo: StringName in [GameModes.ID_ZEN, GameModes.ID_TEMPO, GameModes.ID_DIARIO]:
		Global.set_modo_jogo(modo, false)
		var reinicios: Array[int] = [0]
		var stage := await _stage_no_menu(reinicios)
		stage._abrir_opcoes_do_menu()
		stage.options_screen.ver_tutorial.emit()
		assert_eq(reinicios[0], 1, "C1860: %s: a Stage recarrega com a regra do Classico" % modo)
		assert_true(Global.aula_ao_nascer, "C1860: %s: a Stage nova nasce pedindo a aula" % modo)
		assert_eq(Global.get_modo_jogo(), modo, "C1860: %s: o modo salvo nao muda ao pedir" % modo)
		_liberar(stage)
		var nova := await _stage_no_menu(reinicios)
		assert_true(nova.started, "C1860: %s: a partida em aula inicia" % modo)
		assert_true(nova.aula_aberta(), "C1860: %s: a aula abre" % modo)
		assert_eq(Global.get_modo_jogo(), modo, "C1860: %s: o modo salvo segue o mesmo em partida" % modo)
		nova.tutorial_aula.pular_pressionado.emit()
		assert_true(nova.regra is ClassicoRule, "C1860: %s: depois da aula a partida segue como Classico" % modo)
		var melhor_antes: int = Global.get_best_score()
		nova.points = melhor_antes + 25
		_perder(nova)
		assert_eq(nova.ultimo_estado["state"], GameState.STATE_LOST, "C1860: %s: a partida emprestada perde como Classico" % modo)
		assert_eq(Global.get_best_score(), melhor_antes, "C1860: %s: a partida emprestada nao grava recorde do modo salvo" % modo)
		assert_true(nova._decisao_ranking.is_empty(), "C1860: %s: a partida emprestada nao vai ao ranking" % modo)
		assert_eq(Global.get_modo_jogo(), modo, "C1860: %s: o modo salvo nao mudou" % modo)
		_liberar(nova)
		Global.set_modo_jogo(GameModes.ID_CLASSICO, false)


# C1861 [mutacao]: pedido explicito abre a aula de toque mesmo sem touchscreen (D2 b vale so para a abertura automatica)
func test_c1861_ver_tutorial_abre_a_aula_de_toque_mesmo_sem_touchscreen() -> void:
	Global.toque_detectado = false
	var reinicios: Array[int] = [0]
	var stage := await _stage_no_menu(reinicios)
	stage.touchscreen_disponivel = func() -> bool: return false
	stage._on_Play_button_down()
	# f776 T5 (D5): a abertura automatica sem toque agora abre a aula de teclado (antes nao abria)
	assert_true(stage.aula_aberta(), "controle: sem toque a abertura automatica abre a aula de teclado")
	assert_eq(stage.aula_nome, "primeira_partida_teclado", "controle: sem toque a aula automatica e a de teclado")
	_liberar(stage)
	var pedido := await _stage_no_menu(reinicios)
	pedido.touchscreen_disponivel = func() -> bool: return false
	pedido._abrir_opcoes_do_menu()
	pedido.options_screen.ver_tutorial.emit()
	assert_true(pedido.started, "C1861: a partida inicia")
	assert_true(pedido.aula_aberta(), "C1861: Ver tutorial abre a aula sem touchscreen")
	assert_eq(pedido.aula_nome, "primeira_partida_teclado", "C1861: Ver tutorial sem touchscreen abre a aula de teclado (D2)")
	assert_null(Global.opcoes.load_value("tutorial", "visto", null), "C1861: abrir a aula nao grava `visto`")
