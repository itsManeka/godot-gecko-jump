extends GutTest

# Fiacao da subtela Privacidade na Stage real: Opcoes -> Privacidade -> Voltar nas duas origens (menu e pausa) e o cache
# de periodo da Stage descartado quando os dados do ranking sao apagados.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const MODO := "classico"
const DIA_ANTIGO := "2026-01-01"
const SEMANA_ANTIGA := "2026-W01"


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_limpar_recorde()


func after_each() -> void:
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false
	_limpar_recorde()


func _limpar_recorde() -> void:
	for p in [RecordePeriodoStore.caminho_padrao(), RecordePeriodoStore.caminho_padrao() + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _novo_stage_no_menu() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	return stage


func _novo_stage_pausado() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage._on_Play_button_down()
	await wait_frames(2)
	stage._pausar()
	return stage


func test_menu_opcoes_privacidade_voltar_devolve_opcoes_e_depois_o_menu_com_foco_em_opcoes() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	assert_false(stage.options_screen.esta_aberta(), "Opcoes fechada enquanto a subtela esta aberta")
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela Privacidade aberta")
	stage.privacidade_screen.voltar.emit()
	assert_false(stage.privacidade_screen.esta_aberta(), "subtela fechada ao voltar")
	assert_true(stage.options_screen.esta_aberta(), "Opcoes reaberta")
	assert_eq(stage.options_screen.foco_atual(), OptionsScreen.Item.PRIVACIDADE, "foco em Privacidade")
	stage.options_screen.voltar.emit()
	assert_false(stage.options_screen.esta_aberta(), "Opcoes fechada")
	assert_true(stage.playbutton.visible, "menu de volta")
	assert_true(stage.opcoes_botao.tem_foco(),"foco no botao Opcoes do menu")


func test_pausa_opcoes_privacidade_voltar_devolve_o_overlay_ainda_pausado_e_continuar_retoma() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	stage.options_screen.privacidade.emit()
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela aberta na pausa")
	assert_true(get_tree().paused, "arvore pausada com a subtela")
	stage.privacidade_screen.voltar.emit()
	assert_true(stage.options_screen.esta_aberta(), "Opcoes reaberta")
	assert_eq(stage.options_screen.foco_atual(), OptionsScreen.Item.PRIVACIDADE, "foco em Privacidade")
	assert_true(get_tree().paused, "segue pausada")
	stage.options_screen.voltar.emit()
	assert_true(stage.pause_overlay.visible, "overlay de pausa de volta")
	assert_eq(stage.pause_overlay.foco_atual(), PauseOverlay.Botao.OPCOES, "foco em Opcoes")
	assert_true(get_tree().paused, "ainda pausado")
	stage.pause_overlay.retomar.emit()
	assert_false(get_tree().paused, "Continuar retoma como antes")
	assert_false(stage.privacidade_screen.esta_aberta(), "subtela fechada")


func test_dados_apagados_descarta_o_cache_e_o_proximo_registrar_so_grava_a_partida_nova() -> void:
	var stage := await _novo_stage_no_menu()
	var store: RecordePeriodoStore = stage._store_recorde_periodo()
	store.registrar(MODO, DIA_ANTIGO, SEMANA_ANTIGA, 100)
	RankingService.dados_apagados.emit()
	assert_false(FileAccess.file_exists(store.caminho), "arquivo do periodo apagado")
	stage._store_recorde_periodo().registrar(MODO, DIA_ANTIGO, SEMANA_ANTIGA, 30)
	var lido := RecordePeriodoStore.new()
	assert_eq(lido.melhor_do_dia(MODO, DIA_ANTIGO), 30, "so a partida nova no arquivo (cache descartado)")
	assert_eq(lido.melhor_da_semana(MODO, SEMANA_ANTIGA), 30, "semana so com a partida nova")


class DuploApagar:
	extends RefCounted
	var chamadas: int = 0

	func apagar_meus_dados() -> int:
		chamadas += 1
		return RankingService.ResultadoApagar.APAGADO


# Tecla real (pressed + released) pelo roteamento global: o dialogo (camada 13) e a subtela (12) dividem ui_up/ui_accept.
func _tecla(keycode: Key) -> void:
	for pressionada in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressionada
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	await wait_process_frames(1)


# Menu -> Opcoes -> Privacidade com o ranking ligado (injetado), foco em Apagar meus dados, sem abrir o dialogo.
func _ir_para_apagar(stage: Node, duplo: DuploApagar) -> void:
	stage.privacidade_screen.configurar_ranking(true, "dev")
	stage.apagar_dialogo.servico = duplo
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	for _i in 4:
		if stage.privacidade_screen.foco_atual() == PrivacidadeScreen.Item.APAGAR:
			break
		await _tecla(KEY_DOWN)


func test_cancelar_e_ok_do_dialogo_devolvem_o_foco_e_as_teclas_a_subtela_privacidade() -> void:
	var stage := await _novo_stage_no_menu()
	var duplo := DuploApagar.new()
	await _ir_para_apagar(stage, duplo)
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APAGAR, "foco em Apagar meus dados")
	await _tecla(KEY_ENTER)
	assert_true(stage.apagar_dialogo.esta_aberta(), "ui_accept em Apagar abre o dialogo")
	# Cancelar (foco inicial do dialogo)
	await _tecla(KEY_ENTER)
	assert_false(stage.apagar_dialogo.esta_aberta(), "Cancelar fecha o dialogo")
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela segue aberta apos Cancelar")
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APAGAR, "foco segue em Apagar apos Cancelar")
	await _tecla(KEY_UP)
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.VER_POLITICA, "ui_up atua na subtela")
	await _tecla(KEY_DOWN)
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APAGAR, "ui_down volta a Apagar")
	await _tecla(KEY_ENTER)
	assert_true(stage.apagar_dialogo.esta_aberta(), "ui_accept seguinte atua na subtela e reabre o dialogo")
	# Continuar -> Apagar mesmo -> sucesso -> OK
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await wait_process_frames(2)
	assert_eq(duplo.chamadas, 1, "o duplo recebeu 1 pedido")
	assert_eq(stage.apagar_dialogo.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "dialogo em sucesso")
	await _tecla(KEY_ENTER)
	assert_false(stage.apagar_dialogo.esta_aberta(), "OK fecha o dialogo")
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela segue aberta apos OK")
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APAGAR, "foco em Apagar apos OK")
	await _tecla(KEY_UP)
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.VER_POLITICA, "ui_up apos OK atua na subtela")
	assert_eq(duplo.chamadas, 1, "nenhum pedido a mais")


func test_stage_fora_da_arvore_desconecta_dados_apagados_e_o_sinal_seguinte_nao_da_erro() -> void:
	var stage: Node = load(STAGE_SCENE).instantiate()
	add_child(stage)
	await wait_frames(2)
	assert_true(RankingService.dados_apagados.is_connected(stage._on_dados_apagados), "conectado com a Stage na arvore")
	remove_child(stage)
	assert_false(RankingService.dados_apagados.is_connected(stage._on_dados_apagados), "desconectado ao sair da arvore")
	stage.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	RankingService.dados_apagados.emit()
	assert_push_error_count(0, "emitir apos liberar a Stage nao gera erro")


func test_abrir_a_subtela_com_ranking_desligado_nao_produz_erro_e_apagar_fica_desabilitado() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela aberta com ranking desligado")
	assert_false(stage.privacidade_screen.item_habilitado(PrivacidadeScreen.Item.APAGAR), "Apagar desabilitado")
	assert_false(stage.apagar_dialogo.esta_aberta(), "dialogo fechado")
