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


# Estado do autoload `RankingService`/`ChumGames` guardado por `_salvar_estado_ranking` (vazio = o teste nao mexeu).
var _estado_ranking_salvo: Dictionary = {}


func after_each() -> void:
	_restaurar_estado_ranking()
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false
	_limpar_recorde()


func _salvar_estado_ranking() -> void:
	_estado_ranking_salvo = {
		"ligado": RankingService.ligado,
		"flush_disparos": RankingService.flush_disparos,
		"motivo_desligado": RankingService.motivo_desligado,
		"config_error": ChumGames._config_error,
	}


# Idempotente: so restaura se o teste chamou `_salvar_estado_ranking`. Limitacao: se o `ChumGames` ja estava configurado
# antes, o cliente original nao e remontado (a suite roda com o ranking desligado, entao o estado real e "sem config").
func _restaurar_estado_ranking() -> void:
	if _estado_ranking_salvo.is_empty():
		return
	var salvo := _estado_ranking_salvo
	_estado_ranking_salvo = {}
	ChumGames.configure(null)
	ChumGames._config_error = salvo["config_error"]
	RankingService.ligado = salvo["ligado"]
	RankingService.flush_disparos = salvo["flush_disparos"]
	RankingService.motivo_desligado = salvo["motivo_desligado"]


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


func test_t6_corr1_opcoes_para_privacidade_oculta_as_opcoes_na_hora_sem_esperar_a_saida() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	await wait_process_frames(2)
	stage.options_screen.privacidade.emit()
	assert_true(stage.privacidade_screen.visible, "T6.corr1: a Privacidade ja abriu")
	assert_false(stage.options_screen.visible, "T6.corr1: Opcoes -> Privacidade: as Opcoes ja estao ocultas, sem esperar 120 ms")


func test_t6_corr1_privacidade_para_opcoes_oculta_a_privacidade_na_hora_sem_esperar_a_saida() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	await wait_process_frames(2)
	stage.privacidade_screen.voltar.emit()
	assert_true(stage.options_screen.visible, "T6.corr1: as Opcoes reabriram")
	assert_false(stage.privacidade_screen.visible, "T6.corr1: Privacidade -> Opcoes: a Privacidade ja esta oculta, sem esperar 120 ms")


func test_t6_corr1_fechar_as_opcoes_sozinha_pelo_menu_ainda_roda_a_saida_animada() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	await wait_process_frames(2)
	stage.options_screen.voltar.emit()
	assert_true(stage.options_screen.visible, "T6.corr1: voltar ao menu: as Opcoes seguem visiveis durante a saida animada")
	await wait_process_frames(100)
	assert_false(stage.options_screen.visible, "T6.corr1: a saida animada termina com as Opcoes fechadas")


func test_t6_corr1_voltar_das_opcoes_abertas_pela_pausa_oculta_as_opcoes_na_hora_e_mostra_o_overlay() -> void:
	var stage := await _novo_stage_pausado()
	stage.pause_overlay.opcoes.emit()
	await get_tree().process_frame
	stage.options_screen.voltar.emit()
	assert_false(stage.options_screen.visible, "T6.corr1: Opcoes da pausa -> voltar: as Opcoes ja estao ocultas, sem esperar 120 ms")
	assert_true(stage.pause_overlay.visible, "T6.corr1: o overlay de pausa esta visivel")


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


class DuploApelido:
	extends RefCounted
	var chamadas: int = 0
	var devolve: String = ""

	func definir_apelido(_nome: String) -> int:
		chamadas += 1
		return RankingApelido.ResultadoApelido.SALVO

	func apelido_local() -> String:
		return devolve


# Replica o efeito do servico no sucesso (limpa o cache local e avisa); `ok = false` = falha do servidor, nada muda.
class DuploApagarLimpando:
	extends DuploApagar
	var ok: bool = true

	func apagar_meus_dados() -> int:
		chamadas += 1
		if not ok:
			return RankingService.ResultadoApagar.ERRO_SERVIDOR
		RankingDadosLocais.limpar()
		RankingService.apelido_alterado.emit("")
		return RankingService.ResultadoApagar.APAGADO


func _limpar_apelido() -> void:
	RankingApelidoStore.new().limpar()


# Menu -> Opcoes -> Privacidade com o ranking ligado (injetado); foco inicial em Apelido.
func _ir_para_apelido(stage: Node, duplo: DuploApelido) -> void:
	stage.privacidade_screen.configurar_ranking(true, "dev")
	stage.apelido_dialogo.servico = duplo
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar_no_dialogo(stage: Node, r: Rect2) -> void:
	stage.apelido_dialogo.tratar_evento(_toque(r.get_center(), true))
	stage.apelido_dialogo.tratar_evento(_toque(r.get_center(), false))


# Digita no `LineEdit` do dialogo e avisa a mudanca como a digitacao real faz.
func _digitar_apelido(stage: Node, texto: String) -> void:
	stage.apelido_dialogo.campo().text = texto
	stage.apelido_dialogo.campo().text_changed.emit(texto)


# Como `_tecla`, mas espera so o sinal da arvore (a pausa congela os frames contados pelo GUT).
func _tecla_na_arvore(keycode: Key) -> void:
	for pressionada in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressionada
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	await get_tree().process_frame


func test_c1316_acionar_apelido_abre_o_dialogo_esc_fecha_so_o_dialogo_e_depois_volta_as_opcoes() -> void:
	var stage := await _novo_stage_no_menu()
	var duplo := DuploApelido.new()
	_ir_para_apelido(stage, duplo)
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APELIDO, "C1316: foco inicial em Apelido")
	await _tecla(KEY_ENTER)
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1316: ui_accept em Apelido abre o dialogo")
	assert_true(stage.privacidade_screen.esta_aberta(), "C1316: subtela segue aberta por baixo")
	await _tecla(KEY_ESCAPE)
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1316: Esc fecha o dialogo")
	assert_true(stage.privacidade_screen.esta_aberta(), "C1316: Esc no dialogo nao fecha a subtela")
	assert_false(stage.options_screen.esta_aberta(), "C1316: Esc no dialogo nao reabre as Opcoes")
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APELIDO, "C1316: foco volta a Apelido")
	assert_false(stage.privacidade_screen.entrada_suspensa, "C1316: a subtela volta a tratar entrada")
	await _tecla(KEY_ESCAPE)
	assert_false(stage.privacidade_screen.esta_aberta(), "C1316: Esc com o dialogo fechado fecha a subtela")
	assert_true(stage.options_screen.esta_aberta(), "C1316: e volta as Opcoes")
	# Toque na linha: abre o dialogo
	stage.options_screen.privacidade.emit()
	var r: Rect2 = stage.privacidade_screen.rect_apelido()
	stage.privacidade_screen.tratar_evento(_toque(r.get_center(), true))
	stage.privacidade_screen.tratar_evento(_toque(r.get_center(), false))
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1316: toque na linha de apelido abre o dialogo")


func test_toque_no_campo_do_dialogo_nao_e_consumido_pela_subtela_nem_pelo_dialogo() -> void:
	var stage := await _novo_stage_no_menu()
	_ir_para_apelido(stage, DuploApelido.new())
	stage.privacidade_screen.apelido_pedido.emit()
	var dentro: Vector2 = stage.apelido_dialogo.rect_campo().get_center()
	assert_false(stage.apelido_dialogo.tratar_evento(_toque(dentro, true)), "o dialogo deixa o toque no campo passar")
	assert_false(stage.privacidade_screen.tratar_evento(_toque(dentro, true)), "a subtela aberta por baixo tambem nao o consome")


func test_c1317_salvar_ana_mostra_apelido_ana_nome_longo_corta_e_cancelar_nao_muda() -> void:
	var stage := await _novo_stage_no_menu()
	var duplo := DuploApelido.new()
	duplo.devolve = "Ana"
	_ir_para_apelido(stage, duplo)
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "C1317: sem apelido")
	stage.privacidade_screen.apelido_pedido.emit()
	_digitar_apelido(stage, "Zzz")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_cancelar())
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1317: Cancelar fecha")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "C1317: cancelar nao muda o rotulo")
	assert_eq(duplo.chamadas, 0, "C1317: cancelar nao chama o servico")
	stage.privacidade_screen.apelido_pedido.emit()
	_digitar_apelido(stage, "Ana")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_salvar())
	await wait_process_frames(2)
	assert_eq(duplo.chamadas, 1, "C1317: servico falso recebeu o pedido")
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1317: salvar com sucesso fecha o dialogo direto (sem passo OK)")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Ana", "C1317: rotulo com o apelido salvo")
	assert_eq(stage.privacidade_screen.foco_atual(), PrivacidadeScreen.Item.APELIDO, "C1317: foco em Apelido")
	# Nome acima de 10 caracteres: 7 + "..."
	duplo.devolve = "Abcdefghijkl"
	stage.privacidade_screen.apelido_pedido.emit()
	_digitar_apelido(stage, "Abcdefghijkl")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_salvar())
	await wait_process_frames(2)
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Abcdefg...", "C1317: 12 caracteres cortam em 7 + ...")


func test_c1318_cache_zeca_aparece_ao_abrir_a_subtela_sem_requisicao_e_sem_cache_mostra_definir_apelido() -> void:
	_limpar_apelido()
	var stage := await _novo_stage_no_menu()
	var duplo := DuploApelido.new()
	_ir_para_apelido(stage, duplo)
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "C1318: sem cache")
	stage.privacidade_screen.voltar.emit()
	assert_true(RankingApelidoStore.new().gravar("Zeca"), "C1318: cache gravado")
	stage.options_screen.privacidade.emit()
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Zeca", "C1318: cache Zeca no rotulo")
	assert_eq(duplo.chamadas, 0, "C1318: nenhuma requisicao ao abrir")
	_limpar_apelido()


func test_c1319_apagar_dados_com_sucesso_apaga_o_cache_e_o_rotulo_e_com_falha_ficam() -> void:
	_limpar_apelido()
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage_no_menu()
	var duplo := DuploApagarLimpando.new()
	duplo.ok = false
	await _ir_para_apagar(stage, duplo)
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Zeca", "C1319: rotulo com o cache")
	await _tecla(KEY_ENTER)
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await wait_process_frames(2)
	assert_eq(duplo.chamadas, 1, "C1319: o pedido de apagar foi feito")
	assert_ne(stage.apagar_dialogo.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "C1319: falha nao e sucesso")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Zeca", "C1319: falha mantem o rotulo")
	assert_eq(RankingApelidoStore.new().ler(), "Zeca", "C1319: falha mantem o cache")
	# Sucesso na tentativa seguinte
	duplo.ok = true
	stage.apagar_dialogo.fechar()
	stage.apagar_dialogo.abrir()
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await _tecla(KEY_DOWN)
	await _tecla(KEY_ENTER)
	await wait_process_frames(2)
	assert_eq(stage.apagar_dialogo.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "C1319: sucesso mostrado")
	assert_eq(RankingApelidoStore.new().ler(), "", "C1319: sucesso apaga o cache")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "C1319: rotulo volta a Definir apelido")
	_limpar_apelido()


func test_c1320_dialogo_com_a_arvore_pausada_nao_despausa_nem_muda_o_pause_state_e_processa_entrada() -> void:
	var stage := await _novo_stage_pausado()
	stage.privacidade_screen.configurar_ranking(true, "dev")
	stage.apelido_dialogo.servico = DuploApelido.new()
	stage.pause_overlay.opcoes.emit()
	stage.options_screen.privacidade.emit()
	assert_true(get_tree().paused, "C1320: pausada com a subtela")
	stage.privacidade_screen.apelido_pedido.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1320: dialogo aberto na pausa")
	assert_true(get_tree().paused, "C1320: a arvore segue pausada com o dialogo aberto")
	assert_true(stage.pause_state.esta_pausado(), "C1320: PauseState inalterado com o dialogo aberto")
	assert_eq(stage.apelido_dialogo.process_mode, Node.PROCESS_MODE_ALWAYS, "C1320: dialogo processa pausado")
	await _tecla_na_arvore(KEY_ESCAPE)
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1320: o dialogo recebeu o Esc com a arvore pausada")
	assert_true(get_tree().paused, "C1320: fechar o dialogo nao despausa")
	assert_true(stage.pause_state.esta_pausado(), "C1320: PauseState inalterado apos fechar")
	assert_true(stage.privacidade_screen.esta_aberta(), "C1320: subtela segue aberta")


func test_c1321_esc_com_dialogo_e_subtela_nao_dispara_voltar_e_fechar_a_subtela_fecha_o_dialogo() -> void:
	var stage := await _novo_stage_no_menu()
	_ir_para_apelido(stage, DuploApelido.new())
	var voltas: Array[int] = [0]
	stage.privacidade_screen.voltar.connect(func() -> void: voltas[0] += 1)
	stage.privacidade_screen.apelido_pedido.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1321: dialogo aberto sobre a subtela")
	await _tecla(KEY_ESCAPE)
	assert_eq(voltas[0], 0, "C1321: Esc com o dialogo aberto nao dispara voltar da subtela")
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1321: o dialogo consumiu o Esc")
	stage.privacidade_screen.apelido_pedido.emit()
	stage._fechar_privacidade_e_dialogo()
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1321: fechar a subtela fecha o dialogo junto")
	assert_false(stage.privacidade_screen.esta_aberta(), "C1321: subtela fechada")
	assert_false(stage.privacidade_screen.entrada_suspensa, "C1321: entrada da subtela liberada")


# T6.corr1: transporte duplo do `ChumGamesHttp` (mesmo padrao de `test_ranking_service.gd`) que segura o PUT do apelido
# ate `liberar` e responde 200 com o `nickname` configurado; o resto (signUp, GET) responde como la.
class DuploHttpApelido:
	extends ChumGamesHttp
	signal liberar
	var nickname: String = "Ana"
	var puts: int = 0

	func request(
		method: String, url: String, _headers: PackedStringArray, _body: String
	) -> ChumGamesHttpResponse:
		if method == "PUT":
			puts += 1
			await liberar
			var corpo := {"data": {"uid": "uid-teste", "nickname": nickname}}
			return ChumGamesHttpResponse.from_status(200, JSON.stringify(corpo))
		return ChumGamesHttpResponse.from_status(400, "{}")


# `id_token` (JWT sem assinatura) de conta real com e-mail verificado: so ela pode ter apelido (f847 T9.corr2), e a Stage
# manda as outras para a tela de conta antes do dialogo
func _id_token_de_conta_verificada() -> String:
	var corpo := JSON.stringify({"firebase": {"sign_in_provider": "password"}, "email_verified": true})
	var payload := Marshalls.utf8_to_base64(corpo).replace("+", "-").replace("/", "_").replace("=", "")
	return "e30.%s.assinatura" % payload


# Liga o autoload `RankingService` real ao duplo (seam `usar`), com sessao valida em disco temporario.
func _ligar_servico_real(duplo: DuploHttpApelido, dir: String, conta_verificada: bool = false) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "id_token", _id_token_de_conta_verificada() if conta_verificada else "tk")
	cfg.set_value("session", "refresh_token", "rt")
	cfg.set_value("session", "uid", "uid-teste")
	cfg.set_value("session", "expires_at", Time.get_unix_time_from_system() + 3600.0)
	var sessao := dir.path_join("sessao.cfg")
	cfg.save(sessao)
	var config := ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")
	var caminhos := {"sessao": sessao, "fila": dir.path_join("fila.json")}
	assert_true(RankingService.usar(config, duplo, caminhos), "T6.corr1: o servico real liga com o duplo")


func test_cancelar_com_pedido_em_voo_e_servidor_aceitando_depois_grava_o_cache_e_atualiza_o_rotulo_sem_reabrir() -> void:
	_limpar_apelido()
	_salvar_estado_ranking()
	var dir := OS.get_temp_dir().path_join("gecko_t6_stage_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(dir)
	var stage := await _novo_stage_no_menu()
	var duplo := DuploHttpApelido.new()
	_ligar_servico_real(duplo, dir, true)
	var fechamentos: Array = []
	stage.apelido_dialogo.fechado.connect(func(salvo: bool, nome: String) -> void: fechamentos.append([salvo, nome]))
	stage.privacidade_screen.configurar_ranking(true, "dev")
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	stage.privacidade_screen.apelido_pedido.emit()
	_digitar_apelido(stage, "Ana")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_salvar())
	await wait_process_frames(3)
	assert_eq(stage.apelido_dialogo.estado_atual(), ApelidoDialogo.Estado.VALIDANDO, "T6.corr1: Verificando durante o voo")
	assert_eq(duplo.puts, 1, "T6.corr1: o PUT do apelido esta em voo no servico real")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_cancelar())
	assert_false(stage.apelido_dialogo.esta_aberto(), "T6.corr1: Cancelar fecha o dialogo com o pedido em voo")
	assert_eq(fechamentos, [[false, ""]], "T6.corr1: 1 fechado, o do cancelamento")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "T6.corr1: rotulo ainda sem apelido")
	duplo.liberar.emit()
	await wait_until(func() -> bool: return RankingApelidoStore.new().ler() == "Ana", 5.0)
	assert_eq(RankingApelidoStore.new().ler(), "Ana", "T6.corr1: o servidor aceitou: o cache guarda Ana")
	assert_eq(stage.privacidade_screen.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Ana", "T6.corr1: rotulo reflete o aceite tardio")
	assert_false(stage.apelido_dialogo.esta_aberto(), "T6.corr1: o dialogo continua fechado")
	assert_eq(fechamentos.size(), 1, "T6.corr1: nenhum 2o fechado depois da resposta tardia")
	# O autoload volta ao estado original no `after_each` (`_restaurar_estado_ranking`), mesmo com assercao falha acima.
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nome))
	DirAccess.remove_absolute(dir)
	_limpar_apelido()


func test_abrir_a_subtela_com_ranking_desligado_nao_produz_erro_e_apagar_fica_desabilitado() -> void:
	var stage := await _novo_stage_no_menu()
	stage._abrir_opcoes_do_menu()
	stage.options_screen.privacidade.emit()
	assert_true(stage.privacidade_screen.esta_aberta(), "subtela aberta com ranking desligado")
	assert_false(stage.privacidade_screen.item_habilitado(PrivacidadeScreen.Item.APAGAR), "Apagar desabilitado")
	assert_false(stage.apagar_dialogo.esta_aberta(), "dialogo fechado")
