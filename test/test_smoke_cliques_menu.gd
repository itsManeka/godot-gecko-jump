extends GutTest
## Cliques por coordenada dos roteiros de smoke (test/smoke/*.smoke.json) x retangulos reais do menu do Stage instanciado
## em 360x640 sem entalhe (Modo, Opcoes e Play pelos nodes, nunca pela MenuLayout nem por literal). Clique de overlay
## (seletor de modos, pausa, opcoes, card do tutorial) tem coordenadas proprias e fica fora da conferencia do menu.

const STAGE: String = "res://scenes/Stage.tscn"
const PASTA: String = "res://test/smoke/"
const VISIVEL: Vector2 = Vector2(360.0, 640.0)
const SAFE: Rect2 = Rect2(0.0, 0.0, 360.0, 640.0)
const TOLERANCIA_CENTRO: float = 1.0

# Roteiro -> alvos do menu que ele clica (cada um tem de ser clicado ao menos 1x; clique em outro alvo reprova)
const ROTEIROS_DE_MENU: Dictionary = {
	"modos": ["modo"],
	"modo-zen": ["modo"],
	"modo-diario": ["modo", "play"],
	"modo-puro": ["modo"],
	"modo-tempo": ["modo"],
	"opcoes": ["opcoes"],
	"opcoes-persistencia": ["opcoes"],
	"tutorial-reabertura": ["opcoes"],
	"fundo-nevoa": ["modo"],
}
# Roteiros que nao clicam no menu: nenhum clique deles pode cair em Modo, Opcoes ou Play
const ROTEIROS_SEM_MENU: Array[String] = ["pausa-foco", "pausa-retomada", "tutorial", "dica-toque", "dica-toque-a"]
# Overlays (geometria mantida): seta e OK do seletor, slider/Voltar/Ver tutorial das Opcoes, Pular do card, Retomar,
# Opcoes e Sair da pausa, botao de pausa
const CLIQUES_DE_OVERLAY: Array[Vector2i] = [
	Vector2i(328, 240), Vector2i(180, 518), Vector2i(20, 308), Vector2i(180, 548), Vector2i(180, 468),
	Vector2i(272, 112), Vector2i(180, 326), Vector2i(180, 406), Vector2i(180, 446), Vector2i(28, 28),
]

var _stage: Node
var _rects: Dictionary = {}


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	_stage.apply_layout(VISIVEL, SAFE)
	_rects = {
		"modo": _stage.modo_botao.rect_botao(),
		"opcoes": _stage.opcoes_botao.rect_botao(),
	}
	# Play no estado do Diario ja jogado (estendido, 296x72): o rect real vem do node apos o layout
	_stage._ui_dia_bloqueada = true
	_stage.apply_layout(VISIVEL, SAFE)
	_rects["play"] = (_stage.get_node("CanvasLayer/Play") as Control).get_global_rect()
	_stage._ui_dia_bloqueada = false
	_stage.apply_layout(VISIVEL, SAFE)


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _cliques(nome: String) -> Array[Vector2i]:
	var arquivo := FileAccess.open(PASTA + nome + ".smoke.json", FileAccess.READ)
	assert_not_null(arquivo, "roteiro %s abre" % nome)
	var saida: Array[Vector2i] = []
	if arquivo == null:
		return saida
	var spec: Variant = JSON.parse_string(arquivo.get_as_text())
	assert_true(spec is Dictionary, "roteiro %s parseia como objeto" % nome)
	if not (spec is Dictionary):
		return saida
	for passo in (spec as Dictionary).get("steps", []):
		if passo is Dictionary and (passo as Dictionary).has("click"):
			var c: Array = (passo as Dictionary)["click"]
			saida.append(Vector2i(int(c[0]), int(c[1])))
	return saida


func _cliques_de_menu(nome: String) -> Array[Vector2i]:
	var saida: Array[Vector2i] = []
	for c in _cliques(nome):
		if not CLIQUES_DE_OVERLAY.has(c):
			saida.append(c)
	return saida


## Alvo do menu cujo retangulo real contem o clique E cujo centro esta a no maximo TOLERANCIA_CENTRO dele; "" se nenhum.
## So estar dentro nao basta: o (180,250) antigo do Modo ainda cai dentro do botao novo, mas longe do centro.
func _alvo_no_centro(clique: Vector2i) -> String:
	var p := Vector2(clique)
	for nome in _rects:
		var r: Rect2 = _rects[nome]
		var centro: Vector2 = r.get_center()
		if r.has_point(p) and absf(p.x - centro.x) <= TOLERANCIA_CENTRO and absf(p.y - centro.y) <= TOLERANCIA_CENTRO:
			return nome
	return ""


func _alvo_que_contem(p: Vector2) -> String:
	for nome in _rects:
		if (_rects[nome] as Rect2).has_point(p):
			return nome
	return ""


# C1130: cada click de menu dos roteiros cai no retangulo real do botao instanciado (e no seu centro); (180,250) antigo falha.
func test_c1130_cada_click_de_menu_dos_smokes_cai_no_retangulo_real_do_botao() -> void:
	for nome in ROTEIROS_DE_MENU:
		var esperados: Array = ROTEIROS_DE_MENU[nome]
		var cliques: Array[Vector2i] = _cliques_de_menu(nome)
		assert_gt(cliques.size(), 0, "%s: o roteiro tem click de menu" % nome)
		var alvos_clicados: Array[String] = []
		for c in cliques:
			var alvo: String = _alvo_no_centro(c)
			assert_ne(alvo, "", "%s: click %s fora do centro de Modo, Opcoes e Play" % [nome, c])
			if alvo != "":
				assert_true(esperados.has(alvo), "%s: click %s cai em %s, alvo nao esperado do roteiro (%s)" % [nome, c, alvo, str(esperados)])
				alvos_clicados.append(alvo)
		for esperado in esperados:
			assert_true(alvos_clicados.has(esperado), "%s: nenhum click no alvo %s" % [nome, esperado])


# C1131: o click do Play do Diario cai no Play real (estendido); cliques de seletor/pausa seguem fora dos botoes do menu e
# roteiros sem menu nao clicam em Modo, Opcoes nem Play.
func test_c1131_cliques_do_play_do_diario_caem_no_play_real_e_os_de_pausa_nao_tocam_o_menu() -> void:
	var play: Rect2 = _rects["play"]
	assert_eq(play.size, Vector2(296.0, 72.0), "Play do Diario ja jogado e o estendido 296x72")
	var no_play: int = 0
	for c in _cliques_de_menu("modo-diario"):
		if play.has_point(Vector2(c)):
			no_play += 1
	assert_gte(no_play, 1, "modo-diario clica no Play real %s" % play)
	for c in [Vector2i(328, 240), Vector2i(180, 518), Vector2i(180, 326)]:
		assert_eq(_alvo_que_contem(Vector2(c)), "", "clique de seletor/pausa %s nao cai em botao do menu" % c)
	for nome in ROTEIROS_SEM_MENU:
		for c in _cliques(nome):
			if CLIQUES_DE_OVERLAY.has(c) or c.x >= VISIVEL.x or c.y >= VISIVEL.y:
				continue
			assert_eq(_alvo_que_contem(Vector2(c)), "", "%s: click %s cai em botao do menu" % [nome, c])
