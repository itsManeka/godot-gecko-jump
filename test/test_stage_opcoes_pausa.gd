extends GutTest

# Origem pausa da tela de Opcoes na Stage real: Pausa -> Opcoes -> Voltar devolve ao overlay com foco em Opcoes,
# sem nunca retomar a partida.
const STAGE_SCENE := "res://scenes/Stage.tscn"

var _retomadas: int = 0


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_retomadas = 0


func after_each() -> void:
	get_tree().paused = false
	Input.action_release("pause")
	Global.platforms = []
	Global.iniciado = false


func _novo_stage_pausado() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage._on_Play_button_down()
	await wait_frames(2)
	stage._pausar()
	return stage


func _acao_pause() -> void:
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_frames(2)


func _contar_retomada() -> void:
	_retomadas += 1


func test_opcoes_abre_a_tela_oculta_o_overlay_e_mantem_a_pausa() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	assert_true(stage.options_screen.esta_aberta(), "tela de Opcoes aberta")
	assert_false(stage.pause_overlay.visible, "overlay de pausa oculto")
	assert_true(get_tree().paused, "arvore segue pausada")
	assert_true(Global.is_iniciado(), "Global.is_iniciado segue true")


func test_voltar_devolve_o_overlay_com_foco_em_opcoes_e_continuar_retoma() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	stage.options_screen.voltar.emit()
	assert_false(stage.options_screen.esta_aberta(), "tela de Opcoes fechada")
	assert_true(stage.pause_overlay.visible, "overlay visivel")
	assert_eq(stage.pause_overlay.foco_atual(), PauseOverlay.Botao.OPCOES, "foco em Opcoes")
	assert_true(get_tree().paused, "ainda pausado")
	stage.pause_overlay.retomar.emit()
	assert_false(get_tree().paused, "Continuar retoma")


func test_ver_tutorial_na_pausa_fecha_opcoes_e_reinicia_a_partida_em_aula() -> void:
	var stage := await _novo_stage_pausado()
	var reinicios: Array[int] = [0]
	stage.recarregar_cena = func() -> void: reinicios[0] += 1
	stage.pause_overlay.opcoes.emit()
	stage.options_screen.ver_tutorial.emit()
	assert_false(stage.options_screen.esta_aberta(), "Opcoes fecha ao pedir o tutorial")
	assert_false(get_tree().paused, "a partida descartada devolve a arvore")
	assert_eq(reinicios[0], 1, "a Stage e recarregada para reiniciar em aula")
	assert_true(Global.aula_ao_nascer, "a Stage nova nasce em aula")
	Global.aula_ao_nascer = false
	Global.iniciar_ao_nascer = false


func _toque(posicao: Vector2, apertado: bool) -> InputEventScreenTouch:
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = apertado
	toque.position = posicao
	return toque


# O reload da Stage tira a tela de Opcoes da arvore dentro do proprio `_input` (a seam `recarregar_cena` injeta essa saida).
# Sem o guard de viewport nulo a linha `set_input_as_handled` acusa SCRIPT ERROR em runtime.
func test_ver_tutorial_que_tira_a_tela_da_arvore_no_proprio_input_nao_da_erro() -> void:
	var stage := await _novo_stage_pausado()
	var tela: OptionsScreen = stage.options_screen
	stage.recarregar_cena = func() -> void: stage.remove_child(tela)
	stage.pause_overlay.opcoes.emit()
	var centro: Vector2 = tela.rect_ver_tutorial().get_center()
	tela._input(_toque(centro, true))
	assert_true(tela.is_inside_tree(), "o toque apertado ainda nao pede o tutorial")
	tela._input(_toque(centro, false))
	assert_false(tela.is_inside_tree(), "a tela saiu da arvore dentro do proprio _input")
	assert_true(Global.aula_ao_nascer, "o pedido de Ver tutorial foi tratado")
	# Devolve a tela para a Stage liberar tudo no fim do teste
	stage.add_child(tela)
	Global.aula_ao_nascer = false
	Global.iniciar_ao_nascer = false


func test_toque_comum_na_tela_aberta_segue_consumido_sem_sair_da_arvore() -> void:
	var stage := await _novo_stage_pausado()
	var tela: OptionsScreen = stage.options_screen
	stage.pause_overlay.opcoes.emit()
	var centro: Vector2 = tela.rect_voltar().get_center()
	tela._input(_toque(centro, true))
	assert_true(tela.is_inside_tree(), "tela segue na arvore")
	assert_true(tela.esta_aberta(), "tela segue aberta")


func test_pause_com_a_tela_aberta_nao_retoma() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	await _acao_pause()
	assert_true(get_tree().paused, "pause com Opcoes aberta nao retoma")
	assert_true(Global.is_iniciado(), "partida segue iniciada")
	assert_true(stage.pause_overlay.visible, "pause fechou Opcoes e devolveu o overlay")


func test_overlay_nao_processa_entrada_com_a_tela_aberta() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.retomar.connect(_contar_retomada)
	stage.pause_overlay.opcoes.emit()
	var centro: Vector2 = stage.pause_overlay.rect_continuar().get_center()
	var toque := InputEventScreenTouch.new()
	toque.index = 0
	toque.pressed = true
	toque.position = centro
	var consumido_ao_apertar: bool = stage.pause_overlay.tratar_evento(toque)
	toque.pressed = false
	var consumido_ao_soltar: bool = stage.pause_overlay.tratar_evento(toque)
	assert_false(consumido_ao_apertar or consumido_ao_soltar, "overlay nao consome entrada")
	assert_eq(_retomadas, 0, "toque em Continuar nao retoma")
	assert_true(get_tree().paused, "segue pausado")


func test_pausa_terminada_por_outro_caminho_fecha_a_tela_de_opcoes() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	get_tree().paused = false
	await wait_frames(2)
	assert_false(stage.options_screen.esta_aberta(), "tela de Opcoes fechada sozinha")


func test_abrir_do_overlay_sem_argumento_foca_continuar() -> void:
	var overlay: PauseOverlay = add_child_autofree(PauseOverlay.new())
	overlay.abrir(PauseOverlay.Botao.OPCOES)
	overlay.abrir()
	assert_eq(overlay.foco_atual(), PauseOverlay.Botao.CONTINUAR, "abrir() sem argumento foca Continuar")
