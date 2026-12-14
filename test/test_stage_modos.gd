extends GutTest

# f523 T8: botao Modo e tela Modos na Stage real. Valores de layout da direcao de arte 5.3 em 360x640 sem entalhe
# (Modo y196-248, Play y260-332, Opcoes y344-396, card do placar y548-632), nunca recalculados da implementacao.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const ALTO := Vector2(360.0, 800.0)
const SAFE_ALTO := Rect2(0.0, 0.0, 360.0, 800.0)
const PLAY_CENTRO := Vector2(180.0, 308.0)
# Card FaixaPlacar do HUD (5.3): 328x84, x 16..344, y 548..632
const FAIXA_PLACAR := Rect2(16.0, 548.0, 328.0, 84.0)
# Play 296x72 (5.3): x 32..328, y 260..332
const PLAY_RECT := Rect2(32.0, 260.0, 296.0, 72.0)

var _modo_original: StringName = GameModes.ID_CLASSICO
var _teste_original: bool = false


func before_each() -> void:
	_modo_original = Global.get_modo_jogo()
	_teste_original = Global.modos_teste_habilitado
	Global.modos_teste_habilitado = true
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	# Recordes distintos por modo (e distintos de 0): Best/Last do menu seguem o modo escolhido
	var classico := Global.keeper_do_modo(GameModes.ID_CLASSICO)
	classico.load_best(4)
	classico.set_score(2)
	var teste := Global.keeper_do_modo(GameModeTeste.ID)
	teste.load_best(9)
	teste.set_score(7)


func after_each() -> void:
	# Teclas reais do teste (seta para cima e Espaco): solta no Input global para nao vazar aos arquivos seguintes
	for tecla in [KEY_UP, KEY_SPACE]:
		var solta := InputEventKey.new()
		solta.keycode = tecla
		solta.pressed = false
		Input.parse_input_event(solta)
	Input.flush_buffered_events()
	for acao in ["jump", "ui_up", "ui_down"]:
		Input.action_release(acao)
	Input.action_release("jump")
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false
	Global.modos_teste_habilitado = _teste_original
	Global.set_modo_jogo(_modo_original, false)


func _novo_stage() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.apply_layout(VISIVEL, SAFE_TOTAL)
	return stage


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _toque_real(pressionado: bool, pos: Vector2) -> void:
	Input.parse_input_event(_toque(pressionado, pos))
	Input.flush_buffered_events()
	await wait_frames(2)


func _tecla(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func _abrir_pelo_botao(stage: Node) -> void:
	var centro: Vector2 = stage.modo_botao.rect_botao().get_center()
	stage.modo_botao.tratar_evento(_toque(true, centro))
	stage.modo_botao.tratar_evento(_toque(false, centro))


func _apertar_ok(stage: Node) -> void:
	var centro: Vector2 = stage.modos_screen.rect_ok().get_center()
	stage.modos_screen.tratar_evento(_toque(true, centro))
	stage.modos_screen.tratar_evento(_toque(false, centro))


func test_c603_botao_modo_abre_a_tela_oculta_o_menu_e_suspende_o_inicio() -> void:
	var stage := await _novo_stage()
	assert_true(stage.modo_botao.visible, "botao Modo visivel no menu")
	_abrir_pelo_botao(stage)
	assert_true(stage.modos_screen.esta_aberta(), "tela Modos aberta")
	assert_false(stage.playbutton.visible, "Play oculto")
	assert_false(stage.lastscore.visible, "Last oculto")
	assert_false(stage.bestscore.visible, "Best oculto")
	assert_false(stage.opcoes_botao.visible, "botao Opcoes oculto")
	assert_false(stage.modo_botao.visible, "botao Modo oculto")
	assert_false(stage.started, "abrir a tela nao inicia a partida")
	Input.action_press("jump")
	await wait_process_frames(3)
	assert_false(stage.started, "jump nao inicia com a tela aberta")
	Input.action_release("jump")
	await _toque_real(true, Vector2(20.0, 100.0))
	assert_false(stage.started, "toque no fundo da Stage nao inicia com a tela aberta")
	await _toque_real(true, PLAY_CENTRO)
	assert_false(stage.started, "toque real na area do Play nao inicia com a tela aberta")


func test_c604_ok_com_outro_modo_aplica_e_mostra_best_e_last_do_modo() -> void:
	var stage := await _novo_stage()
	assert_eq(stage.bestscore.text, "Melhor pontuação: 4", "Best do Classico no menu")
	_abrir_pelo_botao(stage)
	var passos := 0
	while stage.modos_screen.modo_exibido().id != GameModeTeste.ID and passos < 10:
		stage.modos_screen.tratar_evento(_tecla(KEY_RIGHT))
		passos += 1
	assert_eq(stage.modos_screen.modo_exibido().id, GameModeTeste.ID, "carrossel chega ao modo de teste pelo id")
	_apertar_ok(stage)
	assert_eq(Global.modo_jogo, GameModeTeste.ID, "Global.modo_jogo novo")
	assert_false(stage.modos_screen.esta_aberta(), "OK fecha a tela")
	assert_eq(stage.bestscore.text, "Melhor pontuação: 9", "Best do menu = recorde do modo escolhido")
	assert_eq(stage.lastscore.text, "Última pontuação: 7", "Last do modo escolhido")
	assert_true(stage.bestscore.visible, "Best volta ao menu")
	assert_eq(stage.ultimo_estado.get("modo"), "teste", "ponte republicada com o modo novo")


func test_c605_play_inicia_apos_fechar_e_toque_no_modo_nao_inicia() -> void:
	var stage := await _novo_stage()
	var modo_centro: Vector2 = stage.modo_botao.rect_botao().get_center()
	await _toque_real(true, modo_centro)
	assert_false(stage.started, "apertar o Modo nao inicia a partida")
	await _toque_real(false, modo_centro)
	assert_false(stage.started, "soltar o Modo nao inicia a partida")
	assert_true(stage.modos_screen.esta_aberta(), "soltar dentro abre a tela")
	_apertar_ok(stage)
	assert_false(stage.modos_screen.esta_aberta(), "OK fechou a tela")
	assert_false(stage.started, "fechar a tela nao inicia")
	assert_false(stage.modo_botao.tratar_evento(_toque(true, PLAY_CENTRO)), "o toque no Play (y 260-332) nao e do Modo")
	# A janela raiz do GUT headless nao faz o hit-test da GUI: o toque no Play vira button_down emitido direto
	stage.playbutton.button_down.emit()
	assert_true(stage.started, "o Play inicia a partida depois de fechar")


func test_c606_telas_modos_e_opcoes_se_excluem_e_modos_nao_abre_com_started() -> void:
	var stage := await _novo_stage()
	_abrir_pelo_botao(stage)
	stage._abrir_opcoes_do_menu()
	assert_false(stage.options_screen.esta_aberta(), "Opcoes nao abre com Modos aberta")
	assert_true(stage.modos_screen.esta_aberta(), "Modos segue aberta")
	_apertar_ok(stage)
	stage._abrir_opcoes_do_menu()
	assert_true(stage.options_screen.esta_aberta(), "Opcoes abre com Modos fechada")
	stage._abrir_modos_do_menu()
	assert_false(stage.modos_screen.esta_aberta(), "Modos nao abre com Opcoes aberta")
	stage.options_screen.voltar.emit()
	stage._on_Play_button_down()
	stage._abrir_modos_do_menu()
	assert_false(stage.modos_screen.esta_aberta(), "Modos nao abre com a partida iniciada")


# C831: "Modo: <nome>" de todos os modos cabe em ModoBotao.LARGURA (fonte 32 medida) e os botoes ficam centrados
# em x = 180 sem tocar o card FaixaPlacar (y 548..632)
func test_c831_rotulos_de_modo_cabem_no_botao_e_botoes_centrados_sem_sobrepor_a_faixa_placar() -> void:
	assert_eq(ModoBotao.LARGURA, 296.0, "C831: ModoBotao.LARGURA = 296")
	for modo in GameModes.lista(true):
		var texto: String = "> " + ModoBotao.PREFIXO + modo.rotulo
		var largura := UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, ModoBotao.TAMANHO_TEXTO).x
		assert_lte(largura, ModoBotao.LARGURA, "C831: '%s' (%s px) cabe em 296" % [texto, largura])
	var modo_botao := ModoBotao.new()
	add_child_autofree(modo_botao)
	modo_botao.aplicar_layout(VISIVEL, SAFE_TOTAL)
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	opcoes.aplicar_layout(VISIVEL, SAFE_TOTAL)
	assert_eq(modo_botao.rect_botao().get_center().x, 180.0, "C831: Modo centrado em x = 180")
	assert_eq(opcoes.rect_botao().get_center().x, 180.0, "C831: Opcoes centrado em x = 180")
	assert_eq(modo_botao.rect_botao().get_center().y, 222.0, "C831: Modo com centro visual em y = 222")
	assert_eq(opcoes.rect_botao().get_center().y, 370.0, "C831: Opcoes com centro visual em y = 370")
	assert_false(modo_botao.rect_botao().intersects(FAIXA_PLACAR), "C831: Modo nao sobrepoe a FaixaPlacar")
	assert_false(opcoes.rect_botao().intersects(FAIXA_PLACAR), "C831: Opcoes nao sobrepoe a FaixaPlacar")


func _acao_real(nome: String) -> void:
	# Acao `ui_*` (a seta para cima tambem e `jump` e iniciaria a partida): passa pelo `_input` dos filhos na ordem real
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_frames(2)


# Tecla real (keycode do project.godot), entregue pelo roteamento do Input: atualiza `Input.is_action_pressed` e passa
# pelo `_input` dos botoes. A seta para cima e `ui_up` e `jump` ao mesmo tempo.
func _tecla_real(keycode: Key, pressionada: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressionada
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_frames(3)


func test_seta_para_cima_real_no_play_vai_ao_modo_e_nao_inicia_enquanto_segura_nem_ao_soltar() -> void:
	var stage := await _novo_stage()
	await _tecla_real(KEY_UP, true)
	assert_true(Input.is_action_pressed("jump"), "fixture: a seta real liga a acao jump")
	assert_true(stage.modo_botao.tem_foco(), "seta para cima do Play leva o foco ao Modo")
	assert_false(stage.started, "a partida nao inicia enquanto a seta esta segurada")
	await _tecla_real(KEY_UP, false)
	assert_false(stage.started, "a partida nao inicia ao soltar a seta")
	assert_true(stage.modo_botao.tem_foco(), "o foco segue no Modo")


func test_seta_para_cima_real_no_opcoes_devolve_o_foco_ao_play_e_nao_inicia() -> void:
	var stage := await _novo_stage()
	stage.modo_botao.focar(false)
	stage.opcoes_botao.focar(true)
	await _tecla_real(KEY_UP, true)
	assert_true(Input.is_action_pressed("jump"), "fixture: a seta real liga a acao jump")
	assert_false(stage.opcoes_botao.tem_foco(), "seta para cima do Opcoes devolve o foco ao Play")
	assert_false(stage.modo_botao.tem_foco(), "a seta do Opcoes nao leva ao Modo")
	assert_false(stage.started, "a partida nao inicia enquanto a seta esta segurada")
	await _tecla_real(KEY_UP, false)
	assert_false(stage.started, "a partida nao inicia ao soltar a seta")


func test_seta_para_cima_real_com_foco_no_modo_nao_inicia_a_partida() -> void:
	var stage := await _novo_stage()
	stage.modo_botao.focar(true)
	await _tecla_real(KEY_UP, true)
	assert_false(stage.started, "a seta com o foco no Modo nao inicia a partida")
	await _tecla_real(KEY_UP, false)
	assert_false(stage.started, "nem ao soltar")
	assert_true(stage.modo_botao.tem_foco(), "o foco segue no Modo")


func test_espaco_real_com_o_foco_no_play_inicia_a_partida_depois_de_soltar_a_seta() -> void:
	var stage := await _novo_stage()
	await _tecla_real(KEY_UP, true)
	await _tecla_real(KEY_UP, false)
	stage.modo_botao.focar(false)
	assert_false(stage.started, "fixture: seta solta sem iniciar")
	await _tecla_real(KEY_SPACE, true)
	assert_true(stage.started, "Espaco (jump) inicia a partida com o foco no Play")
	await _tecla_real(KEY_SPACE, false)


func test_ui_up_com_foco_no_opcoes_devolve_o_foco_ao_play_sem_passar_pelo_modo() -> void:
	var stage := await _novo_stage()
	stage.modo_botao.focar(false)
	stage.opcoes_botao.focar(true)
	await _acao_real("ui_up")
	assert_false(stage.opcoes_botao.tem_foco(), "ui_up tira o foco do Opcoes")
	assert_false(stage.modo_botao.tem_foco(), "ui_up do Opcoes devolve o foco ao Play, nao ao Modo")


# C1117/C1118 na Stage real: ordem visual Modo -> Play -> Opcoes pela cadeia de entrada, e o retorno do seletor e das Opcoes
func test_c1118_retorno_do_seletor_e_das_opcoes_devolve_o_foco_ao_botao_certo_na_ordem_nova() -> void:
	var stage := await _novo_stage()
	await _acao_real("ui_up")
	assert_true(stage.modo_botao.tem_foco(), "ui_up do Play vai ao Modo")
	await _acao_real("ui_down")
	assert_false(stage.modo_botao.tem_foco(), "ui_down do Modo devolve o foco ao Play")
	assert_false(stage.opcoes_botao.tem_foco(), "ui_down do Modo nao pula o Play para o Opcoes")
	await _acao_real("ui_down")
	assert_true(stage.opcoes_botao.tem_foco(), "ui_down do Play vai ao Opcoes")
	assert_false(stage.modo_botao.tem_foco(), "so um botao com foco")
	# Cadeia Modo -> Play -> Opcoes -> Ranking pelo roteamento real: ui_down de Opcoes leva ao Ranking
	await _acao_real("ui_down")
	assert_false(stage.opcoes_botao.tem_foco(), "ui_down de Opcoes tira o foco de Opcoes")
	assert_true(stage.ranking_botao.tem_foco(), "ui_down de Opcoes leva o foco ao Ranking")
	assert_false(stage.modo_botao.tem_foco(), "so um botao com foco (Ranking)")
	assert_false(stage.started, "ui_down ate o Ranking nao inicia a partida")
	await _acao_real("ui_up")
	assert_false(stage.ranking_botao.tem_foco(), "ui_up do Ranking tira o foco do Ranking")
	assert_true(stage.opcoes_botao.tem_foco(), "ui_up do Ranking devolve o foco a Opcoes, nao ao Play")
	assert_false(stage.started, "ui_up ate Opcoes nao inicia a partida")
	# Voltar das Opcoes (menu): o foco volta ao Opcoes; ui_up devolve ao Play
	stage.opcoes_botao.focar(false)
	stage._abrir_opcoes_do_menu()
	stage.options_screen.voltar.emit()
	assert_true(stage.opcoes_botao.tem_foco(), "Voltar das Opcoes devolve o foco ao Opcoes")
	await _acao_real("ui_up")
	assert_false(stage.opcoes_botao.tem_foco(), "ui_up do Opcoes devolve o foco ao Play")
	assert_false(stage.modo_botao.tem_foco(), "ui_up do Opcoes nao leva ao Modo")
	# OK do seletor: o foco volta ao Modo
	_abrir_pelo_botao(stage)
	_apertar_ok(stage)
	assert_true(stage.modo_botao.tem_foco(), "OK do seletor devolve o foco ao Modo")
	assert_false(stage.opcoes_botao.tem_foco(), "so um botao com foco")


func test_c607_ordem_dos_filhos_nao_rouba_o_play_e_layout_repassado_aos_dois() -> void:
	var stage := await _novo_stage()
	var opcoes_i: int = stage.opcoes_botao.get_index()
	var modo_i: int = stage.modo_botao.get_index()
	var modos_i: int = stage.modos_screen.get_index()
	assert_gt(modo_i, opcoes_i, "ModoBotao depois do botao Opcoes")
	assert_gt(modos_i, modo_i, "ModosScreen depois do ModoBotao")
	assert_lt(modos_i, stage.options_screen.get_index(), "ModosScreen antes da tela de Opcoes")
	assert_lt(modos_i, stage.apelido_dialogo.get_index(), "ModosScreen antes do dialogo de apelido (ultimo filho)")
	assert_false(stage.modo_botao.rect_botao().intersects(PLAY_RECT), "botao Modo nao cobre o Play")
	stage.apply_layout(ALTO, SAFE_ALTO)
	assert_eq(stage.modo_botao.rect_botao(), Rect2(32.0, 300.0, 296.0, 52.0), "botao Modo com 360x800 (Play centrado)")
	var ok_alto: Rect2 = stage.modos_screen.rect_ok()
	assert_eq(ok_alto.size, Vector2(200.0, 72.0), "OK da tela com 360x800 (peca cta do kit, 200x72 do modos.yaml)")
	assert_eq(ok_alto.position.x, 80.0, "OK centrado na largura em 360x800")
	assert_almost_eq((stage.modos_screen.rect_titulo().position.y + ok_alto.end.y) / 2.0, 400.0, 1.0, "bloco da tela (titulo ao OK) centrado em 360x800")
	assert_true(SAFE_ALTO.encloses(ok_alto), "OK dentro da safe area em 360x800")
	var centro_play_alto := Vector2(180.0, 400.0)
	assert_eq(stage.playbutton.get_global_rect().get_center(), centro_play_alto, "fixture: centro do Play em 360x800")
	assert_false(stage.modo_botao.tratar_evento(_toque(true, centro_play_alto)), "o toque no Play nao e roubado pelo botao Modo")
	assert_false(stage.opcoes_botao.tratar_evento(_toque(true, centro_play_alto)), "nem pelo botao Opcoes")
	stage.playbutton.button_down.emit()
	assert_true(stage.started, "o Play inicia a partida")
