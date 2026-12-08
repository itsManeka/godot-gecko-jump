extends GutTest

# Arbitragem de toque com o card do tutorial aberto (handoff 7.3, 12.4): zona morta do Pular na camada de toque e o
# seam `?dica=1` escolhendo a variante de toque do card. Os toques entram direto em `_input` de TouchControls (o card
# consumiria o toque no Pular antes, via cadeia de entrada): o que se prova aqui e a regra da propria camada, nao so a
# ordem dos nos.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_toque.cfg"

var _opcoes_anteriores: OptionsStore = null


func before_each() -> void:
	_limpar()
	_opcoes_anteriores = Global.opcoes
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	Global.set_touch_mode(TouchMode.padrao(), false)
	get_tree().paused = false
	for acao in ["jump", "ui_left", "ui_right"]:
		Input.action_release(acao)
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = false
	Global.platforms = []
	Global.iniciado = false
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# Stage em partida em curso (card aberto se a flag "visto" esta ausente)
func _stage_em_curso() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage._on_Play_button_down()
	await wait_process_frames(2)
	return stage


func _toque(pos: Vector2, pressionado: bool = true) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = pos
	e.pressed = pressionado
	return e


func test_c210_toque_no_pular_com_card_aberto_nao_vira_gesto() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.tutorial_card.esta_aberto(), "card aberto")
	var pos: Vector2 = stage.tutorial_card.rect_pular().get_center()
	stage.touch_controls._input(_toque(pos))
	assert_false(stage.touch_controls.gesto_ativo(), "o toque no Pular e zona morta: nao vira pulo nem andar")


func test_c211_toque_no_resto_do_card_vira_tap() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.tutorial_card.esta_aberto(), "card aberto")
	var pos: Vector2 = stage.tutorial_card.rect_fundo().position + Vector2(24.0, 200.0)
	assert_false(stage.tutorial_card.rect_pular().has_point(pos), "ponto fora do Pular")
	stage.touch_controls._input(_toque(pos))
	assert_true(stage.touch_controls.gesto_ativo(), "o toque no card chega ao esquema do modo (card nao modal)")
	stage.touch_controls._input(_toque(pos, false))
	assert_false(stage.touch_controls.gesto_ativo(), "soltar o dedo encerra o gesto")


func test_c212_apos_fechar_o_card_o_pular_volta_a_ser_toque_de_jogo() -> void:
	var stage := await _stage_em_curso()
	var pular: Rect2 = stage.tutorial_card.rect_pular()
	assert_true(stage.touch_controls.zonas_mortas.has(pular), "aberto: Pular e zona morta")
	stage.tutorial_card.pular.emit()
	assert_false(stage.tutorial_card.esta_aberto(), "card fechado")
	assert_false(stage.touch_controls.zonas_mortas.has(pular), "fechado: Pular deixa de ser zona morta")
	assert_eq(stage.touch_controls.zonas_mortas.size(), 1, "so o botao de pausa segue morto")
	stage.touch_controls._input(_toque(pular.get_center()))
	assert_true(stage.touch_controls.gesto_ativo(), "toque no antigo Pular agora e toque de jogo")


func test_c212_zona_morta_do_pular_acompanha_s_top_no_layout() -> void:
	var stage := await _stage_em_curso()
	stage.apply_layout(Vector2(360.0, 640.0), Rect2(Vector2(20.0, 48.0), Vector2(320.0, 560.0)))
	var pular: Rect2 = stage.tutorial_card.rect_pular()
	assert_eq(pular.position.y, 88.0 + 48.0, "Pular deslocado por s_top")
	assert_true(stage.touch_controls.zonas_mortas.has(pular), "zona morta recalculada no layout")


func test_c213_pausa_com_card_aberto_overlay_consome_o_pular_e_o_card_volta_ao_retomar() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.tutorial_card.esta_aberto(), "card aberto")
	var pos: Vector2 = stage.tutorial_card.rect_pular().get_center()
	assert_true(stage._pausar(), "pausa com o card aberto")
	assert_false(stage.tutorial_card.tratar_evento(_toque(pos)), "pausado: o card nao consome o Pular")
	assert_true(stage.pause_overlay.tratar_evento(_toque(pos)), "o overlay consome tambem o toque no Pular")
	assert_true(stage.tutorial_card.esta_aberto(), "o card segue aberto na pausa")
	assert_false(stage.tutorial_card.visible, "pausado: o card fica escondido pelo fundo da pausa (12.5)")
	stage._abrir_opcoes_da_pausa()
	assert_false(stage.tutorial_card.visible, "Opcoes da pausa: o card segue oculto")
	stage._abrir_tutorial_revisao()
	stage._fechar_tutorial_revisao()
	assert_true(get_tree().paused, "a volta da reabertura segue pausada")
	assert_false(stage.tutorial_card.visible, "volta da reabertura a Opcoes da pausa: o card segue oculto")
	assert_true(stage.tutorial_card.esta_aberto(), "o card segue aberto (nao fechou)")
	stage._retomar()
	assert_false(get_tree().paused, "retomou")
	assert_true(stage.tutorial_card.esta_aberto(), "o card volta ao estado anterior")
	assert_true(stage.tutorial_card.visible, "retomou: o card volta visivel")
	assert_true(stage.tutorial_card.tratar_evento(_toque(pos)), "apos retomar o Pular volta a ser do card")
	assert_true(stage.touch_controls.zonas_mortas.has(stage.tutorial_card.rect_pular()), "zona morta mantida")


func test_c213_card_fechado_antes_da_pausa_segue_invisivel_ao_retomar() -> void:
	var stage := await _stage_em_curso()
	stage.tutorial_card.fechar(true)
	assert_true(stage._pausar(), "pausa com o card fechado")
	assert_false(stage.tutorial_card.visible, "pausado: sem card")
	stage._retomar()
	assert_false(stage.tutorial_card.esta_aberto(), "segue fechado")
	assert_false(stage.tutorial_card.visible, "retomou: o card fechado nao reaparece")


func test_c214_tutorial_visto_sem_card() -> void:
	Global.tutorial_visto_espelho = true
	var stage := await _stage_em_curso()
	assert_false(stage.tutorial_card.esta_aberto(), "tutorial visto: sem card")


func test_c419_card_da_stage_com_toque_mostra_o_texto_do_modo() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var stage := await _stage_em_curso()
	var controle := stage.tutorial_card.find_child("Controle", true, false) as Label
	assert_eq(controle.text, TutorialCard.linhas_controle_toque(TouchMode.Modo.B)[0], "card com o texto do modo B")
	Global.set_touch_mode(TouchMode.padrao(), false)


# C1833 [mutacao]: `?dica=1` (aplicar_modo_dica em debug) liga toque_detectado e a Stage abre o card na variante de
# toque mesmo sem touchscreen; sem o seam o card sai na variante de teclado.
func test_c1833_seam_dica_1_faz_a_stage_escolher_o_roteiro_de_toque() -> void:
	Global.toque_detectado = false
	Global.aplicar_modo_dica("1", true)
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.touchscreen_disponivel = func() -> bool: return false
	stage._on_Play_button_down()
	await wait_process_frames(2)
	assert_eq(stage.tutorial_card.variante(), TutorialCard.Variante.TOQUE, "C1833: ?dica=1 escolhe a variante de toque")


# C1834: a dica de toque saiu da Stage e do Global; a 1a partida monta sem acessar o que sumiu
func test_c1834_stage_sem_touch_hint_e_global_sem_dica_toque_mostrada() -> void:
	var stage := await _stage_em_curso()
	assert_false("touch_hint" in stage, "C1834: Stage sem touch_hint")
	assert_false("dica_toque_mostrada" in Global, "C1834: Global sem dica_toque_mostrada")
	assert_true(stage.tutorial_card.esta_aberto(), "C1834: a 1a partida monta e abre o card")
