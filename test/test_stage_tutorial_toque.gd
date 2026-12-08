extends GutTest

# Arbitragem de toque com a aula do tutorial aberta (f754 T3; handoff 7.3, 12.4): zona morta do Pular na camada de toque e o
# seam `?dica=1` abrindo a aula de toque sem touchscreen. Os toques entram direto em `_input` de TouchControls (a aula so
# recebe toque no Pular, via GUI): o que se prova aqui e a regra da propria camada, nao so a ordem dos nos.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_toque.cfg"

var _opcoes_anteriores: OptionsStore = null
var _cor_original: Enums.COLOR


func before_each() -> void:
	_limpar()
	_opcoes_anteriores = Global.opcoes
	_cor_original = Global.cor_gecko
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = true
	Global.platforms = []
	Global.iniciado = false
	TutorialFlag.limpar_espelho_mecanicas()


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
	Global.cor_gecko = _cor_original
	TutorialFlag.limpar_espelho_mecanicas()
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


# Stage em partida em curso (aula aberta se a flag "visto" esta ausente)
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


func test_c210_toque_no_pular_com_aula_aberta_nao_vira_gesto() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.aula_aberta(), "aula aberta")
	var pos: Vector2 = stage.tutorial_aula.rect_pular().get_center()
	stage.touch_controls._input(_toque(pos))
	assert_false(stage.touch_controls.gesto_ativo(), "o toque no Pular e zona morta: nao vira pulo nem andar")


func test_c211_toque_no_resto_da_aula_vira_tap() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.aula_aberta(), "aula aberta")
	var pos := Vector2(290.0, 440.0)
	assert_false(stage.tutorial_aula.rect_pular().has_point(pos), "ponto fora do Pular")
	stage.touch_controls._input(_toque(pos))
	assert_true(stage.touch_controls.gesto_ativo(), "o toque na aula chega ao esquema do modo (aula nao modal)")
	stage.touch_controls._input(_toque(pos, false))
	assert_false(stage.touch_controls.gesto_ativo(), "soltar o dedo encerra o gesto")


# C1847 [mutacao]: a zona morta e o botao de pausa + o retangulo do Pular, e so eles; end-exclusivo de Rect2.has_point: 1 px
# a esquerda do Pular ja e toque de jogo
func test_c1847_zona_morta_inclui_o_retangulo_do_pular_e_so_ele() -> void:
	var stage := await _stage_em_curso()
	var pular: Rect2 = stage.tutorial_aula.rect_pular()
	assert_gt(pular.size.x, 0.0, "fixture: o passo tem Pular")
	assert_eq(stage.touch_controls.zonas_mortas.size(), 2, "C1847: so o botao de pausa e o Pular sao zona morta")
	assert_true(stage.touch_controls.zonas_mortas.has(pular), "C1847: o retangulo do Pular e zona morta")
	stage.touch_controls._input(_toque(pular.get_center()))
	assert_false(stage.touch_controls.gesto_ativo(), "C1847: toque dentro do retangulo do Pular nao move o gecko")
	stage.touch_controls._input(_toque(pular.get_center(), false))
	stage.touch_controls._input(_toque(Vector2(pular.position.x - 1.0, pular.get_center().y)))
	assert_true(stage.touch_controls.gesto_ativo(), "C1847: toque 1 px fora do Pular move o gecko")
	stage.touch_controls._input(_toque(Vector2(pular.position.x - 1.0, pular.get_center().y), false))


func test_c212_apos_concluir_a_aula_o_pular_volta_a_ser_toque_de_jogo() -> void:
	var stage := await _stage_em_curso()
	var pular: Rect2 = stage.tutorial_aula.rect_pular()
	assert_true(stage.touch_controls.zonas_mortas.has(pular), "aberta: Pular e zona morta")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_false(stage.aula_aberta(), "aula concluida pelo Pular")
	assert_false(stage.touch_controls.zonas_mortas.has(pular), "fechada: Pular deixa de ser zona morta")
	assert_eq(stage.touch_controls.zonas_mortas.size(), 1, "so o botao de pausa segue morto")
	stage.touch_controls._input(_toque(pular.get_center()))
	assert_true(stage.touch_controls.gesto_ativo(), "toque no antigo Pular agora e toque de jogo")


func test_c212_zona_morta_do_pular_acompanha_s_top_no_layout() -> void:
	var stage := await _stage_em_curso()
	stage.apply_layout(Vector2(360.0, 640.0), Rect2(Vector2(20.0, 48.0), Vector2(320.0, 560.0)))
	var pular: Rect2 = stage.tutorial_aula.rect_pular()
	assert_eq(pular.position.y, 8.0 + 48.0, "Pular deslocado por s_top")
	assert_true(stage.touch_controls.zonas_mortas.has(pular), "zona morta recalculada no layout")


func test_c213_pausa_com_aula_aberta_overlay_consome_o_pular_e_a_aula_volta_ao_retomar() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.aula_aberta(), "aula aberta")
	var pos: Vector2 = stage.tutorial_aula.rect_pular().get_center()
	assert_true(stage._pausar(), "pausa com a aula aberta")
	assert_true(stage.pause_overlay.tratar_evento(_toque(pos)), "o overlay consome tambem o toque no Pular")
	assert_true(stage.aula_aberta(), "a aula segue aberta na pausa")
	assert_false(stage.tutorial_aula.visible, "pausado: a aula fica escondida pelo fundo da pausa (12.5)")
	stage._abrir_opcoes_da_pausa()
	assert_false(stage.tutorial_aula.visible, "Opcoes da pausa: a aula segue oculta")
	stage._abrir_tutorial_revisao()
	stage._fechar_tutorial_revisao()
	assert_true(get_tree().paused, "a volta da reabertura segue pausada")
	assert_false(stage.tutorial_aula.visible, "volta da reabertura a Opcoes da pausa: a aula segue oculta")
	assert_true(stage.aula_aberta(), "a aula segue aberta (nao fechou)")
	stage._retomar()
	assert_false(get_tree().paused, "retomou")
	assert_true(stage.aula_aberta(), "a aula volta ao estado anterior")
	assert_true(stage.tutorial_aula.visible, "retomou: a aula volta visivel")
	assert_true(stage.touch_controls.zonas_mortas.has(stage.tutorial_aula.rect_pular()), "zona morta mantida")


func test_c213_aula_concluida_antes_da_pausa_segue_invisivel_ao_retomar() -> void:
	var stage := await _stage_em_curso()
	stage.tutorial_aula.pular_pressionado.emit()
	assert_true(stage._pausar(), "pausa com a aula concluida")
	assert_false(stage.tutorial_aula.visible, "pausado: sem aula")
	stage._retomar()
	assert_false(stage.aula_aberta(), "segue fechada")
	assert_false(stage.tutorial_aula.visible, "retomou: a aula concluida nao reaparece")


func test_c214_tutorial_visto_sem_aula() -> void:
	Global.tutorial_visto_espelho = true
	var stage := await _stage_em_curso()
	assert_false(stage.aula_aberta(), "tutorial visto: sem aula")


# C1833 [mutacao]: `?dica=1` (aplicar_modo_dica em debug) liga toque_detectado e a Stage abre a aula de toque mesmo sem
# touchscreen; sem o seam a aula nao abre (D2 b).
func test_c1833_seam_dica_1_faz_a_stage_escolher_o_roteiro_de_toque() -> void:
	Global.toque_detectado = false
	Global.aplicar_modo_dica("1", true)
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.touchscreen_disponivel = func() -> bool: return false
	stage._on_Play_button_down()
	await wait_process_frames(2)
	assert_true(stage.aula_aberta(), "C1833: ?dica=1 abre a aula de toque sem touchscreen")


# C1834: a dica de toque saiu da Stage e do Global; a 1a partida monta sem acessar o que sumiu
func test_c1834_stage_sem_touch_hint_e_global_sem_dica_toque_mostrada() -> void:
	var stage := await _stage_em_curso()
	assert_false("touch_hint" in stage, "C1834: Stage sem touch_hint")
	assert_false("dica_toque_mostrada" in Global, "C1834: Global sem dica_toque_mostrada")
	assert_true(stage.aula_aberta(), "C1834: a 1a partida monta e abre a aula")
