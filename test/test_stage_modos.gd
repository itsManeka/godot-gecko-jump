extends GutTest

# f523 T8: botao Modo e tela Modos na Stage real. Valores de layout da direcao de arte 5.3 em 360x640 sem entalhe
# (Play y158-230, Modo y246-298, card do placar y314-398, Opcoes y418-470), nunca recalculados da implementacao.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const ALTO := Vector2(360.0, 800.0)
const SAFE_ALTO := Rect2(0.0, 0.0, 360.0, 800.0)
const PLAY_CENTRO := Vector2(180.0, 194.0)
# Card FaixaPlacar do HUD (5.3): 328x84, x 16..344, y 314..398
const FAIXA_PLACAR := Rect2(16.0, 314.0, 328.0, 84.0)
# Play 248x72 (5.3): x 56..304, y 158..230
const PLAY_RECT := Rect2(56.0, 158.0, 248.0, 72.0)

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
	stage._input(_toque(true, Vector2(20.0, 100.0)))
	assert_false(stage.started, "toque no fundo da Stage nao inicia com a tela aberta")
	await _toque_real(true, PLAY_CENTRO)
	assert_false(stage.started, "toque real na area do Play nao inicia com a tela aberta")


func test_c604_ok_com_outro_modo_aplica_e_mostra_best_e_last_do_modo() -> void:
	var stage := await _novo_stage()
	assert_eq(stage.bestscore.text, "Best Score: 4", "Best do Classico no menu")
	_abrir_pelo_botao(stage)
	var passos := 0
	while stage.modos_screen.modo_exibido().id != GameModeTeste.ID and passos < 10:
		stage.modos_screen.tratar_evento(_tecla(KEY_RIGHT))
		passos += 1
	assert_eq(stage.modos_screen.modo_exibido().id, GameModeTeste.ID, "carrossel chega ao modo de teste pelo id")
	_apertar_ok(stage)
	assert_eq(Global.modo_jogo, GameModeTeste.ID, "Global.modo_jogo novo")
	assert_false(stage.modos_screen.esta_aberta(), "OK fecha a tela")
	assert_eq(stage.bestscore.text, "Best Score: 9", "Best do menu = recorde do modo escolhido")
	assert_eq(stage.lastscore.text, "Last Score: 7", "Last do modo escolhido")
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
	await _toque_real(true, PLAY_CENTRO)
	assert_true(stage.started, "toque no Play (y 158-230) inicia a partida depois de fechar")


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
# em x = 180 sem tocar o card FaixaPlacar (y 314..398)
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
	assert_eq(modo_botao.rect_botao().get_center().y, 272.0, "C831: Modo com centro visual em y = 272")
	assert_eq(opcoes.rect_botao().get_center().y, 444.0, "C831: Opcoes com centro visual em y = 444")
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


func test_ui_up_com_foco_no_opcoes_sobe_ao_modo_e_depois_ao_play() -> void:
	var stage := await _novo_stage()
	stage.modo_botao.focar(false)
	stage.opcoes_botao.focar(true)
	await _acao_real("ui_up")
	assert_false(stage.opcoes_botao.tem_foco(), "ui_up tira o foco do Opcoes")
	assert_true(stage.modo_botao.tem_foco(), "ui_up do Opcoes leva o foco ao Modo")
	await _acao_real("ui_up")
	assert_false(stage.modo_botao.tem_foco(), "ui_up do Modo devolve o foco ao Play")
	assert_false(stage.opcoes_botao.tem_foco(), "Opcoes segue sem foco")


# C1117/C1118 na Stage real: ordem Play -> Modo -> Opcoes pela cadeia de entrada, e o retorno do seletor e das Opcoes
func test_c1118_retorno_do_seletor_e_das_opcoes_devolve_o_foco_ao_botao_certo_na_ordem_nova() -> void:
	var stage := await _novo_stage()
	await _acao_real("ui_down")
	assert_true(stage.modo_botao.tem_foco(), "ui_down do Play vai ao Modo")
	await _acao_real("ui_down")
	assert_true(stage.opcoes_botao.tem_foco(), "ui_down do Modo vai ao Opcoes")
	assert_false(stage.modo_botao.tem_foco(), "Modo perde o foco ao descer")
	# Voltar das Opcoes (menu): foco no Opcoes; ui_up sobe ao Modo
	stage.opcoes_botao.focar(false)
	stage._abrir_opcoes_do_menu()
	stage.options_screen.voltar.emit()
	assert_true(stage.opcoes_botao.tem_foco(), "Voltar das Opcoes devolve o foco ao Opcoes")
	await _acao_real("ui_up")
	assert_true(stage.modo_botao.tem_foco(), "ui_up do Opcoes vai ao Modo")
	# OK do seletor: foco no Modo; ui_down desce ao Opcoes
	stage.modo_botao.focar(false)
	_abrir_pelo_botao(stage)
	_apertar_ok(stage)
	assert_true(stage.modo_botao.tem_foco(), "OK do seletor devolve o foco ao Modo")
	assert_false(stage.opcoes_botao.tem_foco(), "so um botao com foco")
	await _acao_real("ui_down")
	assert_true(stage.opcoes_botao.tem_foco(), "ui_down do Modo vai ao Opcoes")


func test_c607_ordem_dos_filhos_nao_rouba_o_play_e_layout_repassado_aos_dois() -> void:
	var stage := await _novo_stage()
	var opcoes_i: int = stage.opcoes_botao.get_index()
	var modo_i: int = stage.modo_botao.get_index()
	var modos_i: int = stage.modos_screen.get_index()
	assert_gt(modo_i, opcoes_i, "ModoBotao depois do botao Opcoes")
	assert_gt(modos_i, modo_i, "ModosScreen depois do ModoBotao")
	assert_lt(modos_i, stage.options_screen.get_index(), "ModosScreen antes da tela de Opcoes")
	assert_lt(modos_i, stage.tutorial_revisao.get_index(), "ModosScreen antes da revisao do tutorial")
	assert_false(stage.modo_botao.rect_botao().intersects(PLAY_RECT), "botao Modo nao cobre o Play")
	stage.apply_layout(ALTO, SAFE_ALTO)
	assert_eq(stage.modo_botao.rect_botao(), Rect2(32.0, 326.0, 296.0, 52.0), "botao Modo com 360x800 (bloco centrado)")
	assert_eq(stage.modos_screen.rect_ok(), Rect2(68.0, 565.0, 224.0, 64.0), "OK da tela com 360x800 (bloco centrado)")
	await _toque_real(true, PLAY_CENTRO)
	assert_true(stage.started, "o toque no Play nao e roubado pelo botao Modo")
