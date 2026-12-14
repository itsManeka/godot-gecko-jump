extends GutTest

# f769 T7: palco da aula extraido do Stage.gd para `PalcoDaAula` (scripts/PalcoDaAula.gd). A Stage guarda a API publica
# (`montar_palco`, `desmontar_palco`, `restaurar_mundo`, `palco_montado`) e as constantes `*_PALCO_S`, delegando ao script.
# Descritores escritos a mao (nao o JSON da aula): o esperado e o valor do descritor, nao o da implementacao.

const STAGE := "res://scenes/Stage.tscn"
const CHAO_X := 150.0
const CHAO_Y := 500.0
const CHAO_W := 120.0
const ALTA_X := 240.0
const ALTA_Y := 420.0
const ALTA_W := 80.0

var _sv: SubViewport
var _stage: Node
var _cor_original: Enums.COLOR
var _keeper_original: ScoreKeeper


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.tutorial_forcado_visto = false
	Global.platforms = []
	Global.iniciado = false
	_cor_original = Global.cor_gecko
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()


func after_each() -> void:
	if is_instance_valid(_stage):
		_stage.get_node("Node2D/Player").end = true
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = _cor_original
	Global.pontuacao = _keeper_original


func _spawn() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, 640)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_stage.regra = ZenRule.new()
	_sv.add_child(_stage)
	await wait_process_frames(1)
	_stage._on_Play_button_down()
	_stage.get_node("Node2D/Player").set_physics_process(false)


func _descritores() -> Array:
	return [
		{"id": "chao", "tipo": TutorialPalco.TIPO_PLATAFORMA, "cor": int(Enums.COLOR.VERDE), "x": CHAO_X, "y": CHAO_Y, "w": CHAO_W, "racha": false},
		{"id": "alta", "tipo": TutorialPalco.TIPO_PLATAFORMA, "cor": int(Enums.COLOR.AZUL), "x": ALTA_X, "y": ALTA_Y, "w": ALTA_W, "racha": false},
		{"id": "g", "tipo": TutorialPalco.TIPO_GECKO, "cor": int(Enums.COLOR.VERDE), "x": CHAO_X, "y": CHAO_Y},
	]


func _no_palco(x: float, y: float) -> Platform:
	for plataforma in Global.platforms:
		if is_instance_valid(plataforma) and absf(plataforma.global_position.x - x) < 0.01 and absf(plataforma.topo_global() - y) < 0.01:
			return plataforma
	return null


# C1938
func test_C1938_montar_e_restaurar_o_mundo_devolve_ao_estado_anterior() -> void:
	await _spawn()
	var scroll_level: ScrollLevel = _stage.get_node("ScrollLevel")
	var visivel_antes: bool = scroll_level.visible
	var modo_antes: int = scroll_level.process_mode
	var mundo: Array = Global.platforms.duplicate()
	assert_gt(mundo.size(), 0, "fixture: o mundo real tem plataformas antes do palco")
	var resultado: Dictionary = _stage.montar_palco(_descritores())
	assert_true(resultado["ok"], "montar_palco: %s" % str(resultado.get("erro", "")))
	var no_palco: Node = _stage.get_node("PalcoAula")
	assert_true(_stage.palco_montado(), "fixture: palco montado")
	_stage.restaurar_mundo()
	assert_eq(scroll_level.visible, visivel_antes, "C1938: ScrollLevel.visible volta ao de antes")
	assert_eq(int(scroll_level.process_mode), modo_antes, "C1938: ScrollLevel.process_mode volta ao de antes")
	assert_eq(Global.platforms.size(), mundo.size(), "C1938: Global.platforms volta com o mesmo numero de plataformas")
	var ausentes: int = mundo.filter(func(p: Variant) -> bool: return not Global.platforms.has(p)).size()
	assert_eq(ausentes, 0, "C1938: plataformas do mundo real ausentes de Global.platforms")
	assert_false(_stage.palco_montado(), "C1938: palco_montado() volta a false")
	assert_null(_stage.get_node_or_null("PalcoAula"), "C1938: o no PalcoAula saiu da Stage")
	assert_false(no_palco.is_inside_tree(), "C1938: o no PalcoAula ficou fora da arvore")


# C1939
func test_C1939_montar_poe_o_palco_na_stage_e_a_api_delega_ao_script_extraido() -> void:
	await _spawn()
	var resultado: Dictionary = _stage.montar_palco(_descritores())
	assert_true(resultado["ok"], "montar_palco: %s" % str(resultado.get("erro", "")))
	var no_palco: Node = _stage.get_node_or_null("PalcoAula")
	assert_not_null(no_palco, "C1939: PalcoAula existe")
	assert_eq(no_palco.get_parent(), _stage, "C1939: PalcoAula e filho da Stage")
	assert_ne(no_palco.get_parent(), _stage.get_node("ScrollLevel"), "C1939: PalcoAula nao e filho do ScrollLevel")
	assert_true(_stage.palco_montado(), "C1939: palco_montado() true")
	var script_extraido: PalcoDaAula = _stage._palco_aula
	assert_true(script_extraido.suspenso, "C1939: o script extraido guarda o estado suspenso que a Stage le")
	assert_eq(script_extraido.no, no_palco, "C1939: o no montado e o do script extraido")
	var chao := _no_palco(CHAO_X, CHAO_Y)
	var alta := _no_palco(ALTA_X, ALTA_Y)
	assert_not_null(chao, "C1939: chao em x/y do descritor")
	assert_not_null(alta, "C1939: alta em x/y do descritor")
	assert_eq(Global.platforms.size(), 2, "C1939: Global.platforms so com as 2 plataformas do descritor")
	_stage.desmontar_palco()
	assert_true(_stage.palco_montado(), "C1939: desmontar_palco nao restaura o mundo")
	assert_null(_stage.get_node_or_null("PalcoAula"), "C1939: desmontar_palco libera o no")
	_stage.restaurar_mundo()
	assert_false(_stage.palco_montado(), "C1939: restaurar_mundo desfaz a suspensao")


# C1940
func test_C1940_palco_base_e_o_chao_e_as_constantes_do_palco_seguem_com_o_valor_de_antes() -> void:
	await _spawn()
	_stage.montar_palco(_descritores())
	var chao := _no_palco(CHAO_X, CHAO_Y)
	assert_not_null(chao, "fixture: chao montado")
	assert_same(_stage._palco_base, chao, "C1940: Stage._palco_base e a plataforma sob o gecko (chao)")
	assert_eq(_stage.PALCO_NO, "PalcoAula", "C1940: PALCO_NO")
	assert_eq(_stage.ATRASO_RACHA_PALCO_S, 1.0, "C1940: ATRASO_RACHA_PALCO_S")
	assert_eq(_stage.PERIODO_CICLO_PALCO_S, 3.0, "C1940: PERIODO_CICLO_PALCO_S")
	assert_eq(_stage.DURACAO_VISIVEL_PALCO_S, 3.0, "C1940: DURACAO_VISIVEL_PALCO_S")
	assert_eq(_stage.DURACAO_INVISIVEL_PALCO_S, 1.2, "C1940: DURACAO_INVISIVEL_PALCO_S")
	assert_eq(_stage.AVISO_PISCA_PALCO_S, 0.6, "C1940: AVISO_PISCA_PALCO_S")
	assert_eq(_stage.FASE_PISCA_PALCO_S, 2.0, "C1940: FASE_PISCA_PALCO_S")
