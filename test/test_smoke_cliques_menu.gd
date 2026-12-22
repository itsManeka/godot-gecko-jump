extends GutTest
## Entradas por coordenada dos roteiros de smoke (test/smoke/*.smoke.json) no menu x retangulos reais do Stage instanciado
## no viewport de cada roteiro (Modo, Opcoes e Play pelos nodes, nunca pela MenuLayout nem por literal). Entrada de overlay
## (seletor de modos, pausa, opcoes, card do tutorial) tem coordenadas proprias e fica fora da conferencia do menu.
##
## Viewport (px) -> espaco logico: stretch `viewport`, `keep_width`, escala inteira (project.godot): escala = menor entre
## floor(w / 360) e floor(h / 640), minimo 1; logico = (360, h / escala); sobra de janela vira barra centrada. Os roteiros
## que tocam o menu usam 360x640 (escala 1) e 720x1280 (escala 2), sem barra; os que iniciam por click no Play tambem usam
## 1080x2400 e 1080x2772 (escala 3, sem barra); 1170x2532 (escala 3, barra de 45 px nas laterais), 1280x720 (escala 1, barra de
## 460 px) e 1920x1080 (escala 1, barra de 780 px) tambem iniciam por click no Play, conferido pelo `_para_logico` abaixo.

const STAGE: String = "res://scenes/Stage.tscn"
const PASTA: String = "res://test/smoke/"
const LARGURA_LOGICA: float = 360.0
const ALTURA_LOGICA_BASE: float = 640.0
const TOLERANCIA_CENTRO: float = 1.0
const VIEWPORTS_DOS_SMOKES: Array[Vector2i] = [
	Vector2i(360, 640), Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1080, 2772), Vector2i(1170, 2532),
	Vector2i(1280, 720), Vector2i(1920, 1080),
]

# Roteiro -> alvos do menu que ele toca (cada um tem de ser tocado ao menos 1x; toque em outro alvo reprova)
const ALVOS_POR_ROTEIRO: Dictionary = {
	"modos": ["modo", "play"],
	"modo-zen": ["modo", "play"],
	"gecko-troca-de-cor": ["modo"],
	"modo-diario": ["modo", "play"],
	"modo-puro": ["modo", "play"],
	"modo-tempo": ["modo", "play"],
	"opcoes": ["opcoes", "play"],
	"ranking": ["ranking", "play"],
	"ranking-foco": ["ranking"],
	"opcoes-persistencia": ["opcoes"],
	"privacidade": ["opcoes", "play"],
	"tutorial-reabertura": ["opcoes"],
	"pausa-diario": ["modo", "play"],
	"fundo-nevoa": ["modo", "play"],
	"apagar-dados": ["play"],
	"apelido": ["play"],
	"derrota-ranking": ["play"],
	"derrota-ver-ranking": ["play"],
	"derrota-convite-sem-conta": ["ranking", "play"],
	"conta-google": ["play"],
	"conta-entrada": ["play"],
	"fundo-e3": ["play"],
	"pausa-foco": ["play"],
	"pausa-retomada": ["play"],
	"pausa-sair-reiniciar": ["play"],
	"toque": ["play"],
	"toque-modo-a": ["play"],
	"toque-modo-b": ["play"],
	"camera-cruza-limite": ["play"],
	"tutorial": ["play"],
	"tutorial-teclado": ["play"],
	"segunda-chance": ["play"],
	"retrato-720x1280": ["play"],
	"retrato-queda-720x1280": ["play"],
	"retrato-1080x2400": ["play"],
	"camaleao": ["play"],
	"desacelera": ["play"],
	"estagio": ["play"],
	"estagio-1": ["play"],
	"estagio-2": ["play"],
	"estagio-alto": ["play"],
	"estagio-aviso": ["play"],
	"estagio-aviso-3": ["play"],
	"estagio-aviso-fixa": ["play"],
	"estagio-aviso-lenta": ["play"],
	"musica": ["play"],
	"power-up": ["play"],
	"power-up-efeito": ["play"],
	"power-up-efeito-relogio": ["play"],
	"retrato-1080x2772": ["play"],
	"retrato-pontua-1080x2772": ["play"],
	"retrato-1170x2532": ["play"],
	"janela-larga-1280x720": ["play"],
	"estagio-aviso-fixa-1280x720": ["play"],
	"estagio-aviso-lenta-1280x720": ["play"],
	"estagio-aviso-fixa-1920x1080": ["play"],
	"estagio-aviso-lenta-1920x1080": ["play"],
}
# Roteiros que iniciam a partida pelo menu com toque/clique (os demais iniciam pela tecla `jump`)
const INICIAM_POR_TOQUE: Array[String] = [
	"toque", "toque-modo-a", "toque-modo-b", "camera-cruza-limite", "tutorial", "tutorial-teclado",
	"apagar-dados", "apelido", "derrota-ranking", "derrota-ver-ranking", "derrota-convite-sem-conta", "conta-google",
	"conta-entrada", "fundo-e3", "fundo-nevoa", "modo-diario", "modo-puro",
	"modo-tempo", "modo-zen", "modos", "opcoes", "pausa-diario", "pausa-foco", "pausa-retomada", "pausa-sair-reiniciar",
	"privacidade", "ranking",
	"segunda-chance", "retrato-720x1280", "retrato-queda-720x1280", "retrato-1080x2400", "camaleao", "desacelera", "estagio",
	"estagio-1", "estagio-2", "estagio-alto", "estagio-aviso", "estagio-aviso-3", "estagio-aviso-fixa", "estagio-aviso-lenta",
	"musica", "power-up", "power-up-efeito", "power-up-efeito-relogio", "retrato-1080x2772", "retrato-pontua-1080x2772",
	"retrato-1170x2532", "janela-larga-1280x720", "estagio-aviso-fixa-1280x720", "estagio-aviso-lenta-1280x720",
	"estagio-aviso-fixa-1920x1080", "estagio-aviso-lenta-1920x1080",
]
# Roteiros que nao tocam o menu: nenhuma entrada deles no menu pode cair em Modo, Opcoes ou Play (`pausa-foco` e
# `pausa-retomada` iniciam por click no Play e constam em ALVOS_POR_ROTEIRO; `gecko` inicia pelo teclado)
const ROTEIROS_SEM_MENU: Array[String] = ["gecko"]
# Overlays: os cliques vem de `_cliques_de_overlay` (rects reais no Stage 360x640, f693 T3); seta e OK do seletor de modos de
# `_cliques_do_seletor` (rects reais da ModosScreen, f561 T1). Toque no slider de SFX: a 4 px da borda esquerda e 6 px do topo
# (o roteiro zera o volume em x = 20; so precisa cair dentro da area).
const SLIDER_TOQUE_OFFSET: Vector2 = Vector2(4.0, 6.0)

# Ordem dos `click` de cada roteiro que passa pelas Opcoes (modo de toque B, o padrao): alvo de cada um. "sfx" e slider
# (toque em x = 20 zera o volume: so precisa cair dentro da area); os demais caem no centro do botao.
const ALVOS_OPCOES_POR_ROTEIRO: Dictionary = {
	"opcoes": ["opcoes_menu", "sfx", "voltar", "play", "pausa_opcoes", "voltar", "pausa_continuar"],
	"opcoes-persistencia": ["opcoes_menu", "sfx", "voltar"],
	"privacidade": ["opcoes_menu", "privacidade", "privacidade_voltar", "voltar", "play"],
	"tutorial-reabertura": ["opcoes_menu", "ver_tutorial", "pular_aula", "pausa_opcoes", "ver_tutorial", "pular_aula"],
}

var _rects_por_viewport: Dictionary = {}
var _cliques_de_overlay_cache: Dictionary = {}


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_rects_por_viewport = {}
	_cliques_de_overlay_cache = {}


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _geometria(vp: Vector2i) -> Dictionary:
	var escala: int = maxi(1, mini(int(floorf(float(vp.x) / LARGURA_LOGICA)), int(floorf(float(vp.y) / ALTURA_LOGICA_BASE))))
	var logico := Vector2(LARGURA_LOGICA, floorf(float(vp.y) / float(escala)))
	var origem := (Vector2(vp) - logico * float(escala)) / 2.0
	return {"escala": float(escala), "logico": logico, "origem": origem}


func _para_logico(vp: Vector2i, px: Vector2) -> Vector2:
	var g: Dictionary = _geometria(vp)
	return (px - (g["origem"] as Vector2)) / (g["escala"] as float)


func _nova_stage(vp: Vector2i) -> Node:
	var logico: Vector2 = _geometria(vp)["logico"]
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = stage.get_node("ScrollLevel")
	stage.remove_child(scroll)
	scroll.free()
	stage.apply_layout(logico, Rect2(Vector2.ZERO, logico))
	return stage


# Retangulo do Pular da aula (f754 T6): a aula so monta o passo (e o retangulo) com a partida em curso, entao este Stage (com o
# mundo) inicia a aula por pedido explicito e o devolve; o Stage de `_nova_stage` nao inicia partida
func _rect_pular_da_aula(vp: Vector2i) -> Rect2:
	var logico: Vector2 = _geometria(vp)["logico"]
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	stage.apply_layout(logico, Rect2(Vector2.ZERO, logico))
	stage._aula_reaberta = true
	stage._on_Play_button_down()
	var rect: Rect2 = stage.tutorial_aula.rect_pular()
	remove_child(stage)
	stage.free()
	Global.iniciado = false
	Global.platforms = []
	return rect


func _rects(vp: Vector2i) -> Dictionary:
	if _rects_por_viewport.has(vp):
		return _rects_por_viewport[vp]
	var stage: Node = _nova_stage(vp)
	var rects: Dictionary = {
		"modo": stage.modo_botao.rect_botao(),
		"opcoes": stage.opcoes_botao.rect_botao(),
		"play": (stage.get_node("CanvasLayer/Play") as Control).get_global_rect(),
		"ranking": stage.ranking_botao.rect_botao(),
	}
	_rects_por_viewport[vp] = rects
	return rects


func _nomes_dos_smokes() -> Array[String]:
	var saida: Array[String] = []
	var dir := DirAccess.open(PASTA)
	assert_not_null(dir, "pasta de roteiros abre")
	if dir == null:
		return saida
	for arquivo in dir.get_files():
		if arquivo.ends_with(".smoke.json"):
			saida.append(arquivo.trim_suffix(".smoke.json"))
	saida.sort()
	return saida


func _spec(nome: String) -> Dictionary:
	var arquivo := FileAccess.open(PASTA + nome + ".smoke.json", FileAccess.READ)
	assert_not_null(arquivo, "roteiro %s abre" % nome)
	if arquivo == null:
		return {}
	var spec: Variant = JSON.parse_string(arquivo.get_as_text())
	assert_true(spec is Dictionary, "roteiro %s parseia como objeto" % nome)
	if not (spec is Dictionary):
		return {}
	return spec as Dictionary


func _viewport_do(spec: Dictionary) -> Vector2i:
	var v: Array = spec.get("viewport", [])
	return Vector2i(int(v[0]), int(v[1]))


## Pontos de tela (px do viewport do roteiro) que um passo toca: click/tap/hold = 1 ponto; drag = inicio e fim; touches = `from` de cada dedo.
func _pontos(passo: Dictionary) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	for chave in ["click", "tap", "hold"]:
		if passo.has(chave):
			var c: Array = passo[chave]
			saida.append(Vector2(float(c[0]), float(c[1])))
	if passo.has("drag"):
		var d: Array = passo["drag"]
		saida.append(Vector2(float(d[0]), float(d[1])))
		saida.append(Vector2(float(d[2]), float(d[3])))
	if passo.has("touches"):
		for dedo in passo["touches"]:
			var f: Array = (dedo as Dictionary)["from"]
			saida.append(Vector2(float(f[0]), float(f[1])))
	return saida


func _acao(passo: Dictionary) -> String:
	for chave in ["click", "tap", "hold", "drag", "touches"]:
		if passo.has(chave):
			return chave
	return ""


## Entradas de ponteiro feitas com o jogo no menu (antes do 1o `state playing`, e de novo depois de `state menu`/`reload`).
func _entradas_de_menu(spec: Dictionary) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	var em_menu: bool = true
	var passos: Array = spec.get("steps", [])
	for i in passos.size():
		var passo: Dictionary = passos[i]
		if passo.has("expect"):
			var estado: Variant = (passo["expect"] as Dictionary).get("state", null)
			if estado is String and estado == "menu":
				em_menu = true
			elif estado is String and (estado == "playing" or estado == "lost"):
				em_menu = false
			continue
		if passo.has("reload"):
			em_menu = true
			continue
		if not em_menu:
			continue
		for p in _pontos(passo):
			saida.append({"i": i, "acao": _acao(passo), "px": p})
	return saida


# Centros (seta direita e OK) do seletor de modos em 360x640, lidos dos rects da ModosScreen.
func _cliques_do_seletor() -> Array[Vector2i]:
	var tela := ModosScreen.new()
	tela.aplicar_layout(Vector2(LARGURA_LOGICA, ALTURA_LOGICA_BASE), Rect2(0.0, 0.0, LARGURA_LOGICA, ALTURA_LOGICA_BASE))
	var centros: Array[Vector2i] = [Vector2i(tela.rect_seta_dir().get_center().round()), Vector2i(tela.rect_ok().get_center().round())]
	tela.free()
	return centros


# Retangulos reais dos overlays no Stage 360x640 (720x1280 cai no mesmo espaco logico), no estado em que os roteiros os tocam:
# Opcoes em modo B (sem slider de Sensibilidade), pausa do Classico (placa de 4) e do Diario (sem Reiniciar, placa de 3).
func _rects_de_overlay(vp: Vector2i) -> Dictionary:
	var modo_antes: int = Global.get_touch_mode()
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var pular_aula: Rect2 = _rect_pular_da_aula(vp)
	var stage: Node = _nova_stage(vp)
	var opcoes: OptionsScreen = stage.options_screen
	var pausa: PauseOverlay = stage.pause_overlay
	pausa.definir_permite_sair(true)
	pausa.definir_permite_reiniciar(true)
	# Dialogo de apelido (Salvar e OK dividem o retangulo): `ranking-foco` o toca com o Ranking aberto do menu
	var apelido := ApelidoDialogo.new()
	var conta: ContaTela = add_child_autofree(ContaTela.new())
	conta.aplicar_layout(Vector2(LARGURA_LOGICA, ALTURA_LOGICA_BASE), Rect2(0.0, 0.0, LARGURA_LOGICA, ALTURA_LOGICA_BASE))
	var rects: Dictionary = {
		"apelido_salvar": apelido.rect_salvar(),
		"sfx": opcoes.rect_sfx(),
		"voltar": opcoes.rect_voltar(),
		"ver_tutorial": opcoes.rect_ver_tutorial(),
		"privacidade": opcoes.rect_privacidade(),
		"privacidade_voltar": stage.privacidade_screen.rect_voltar(),
		# f754 T6: o Pular da aula (JSON, 308,32), lido da aula aberta (`_rect_pular_da_aula`); `tutorial-reabertura` o toca
		"pular_aula": pular_aula,
		"pausa_continuar": pausa.rect_continuar(),
		"pausa_reiniciar": pausa.rect_reiniciar(),
		"pausa_opcoes": pausa.rect_opcoes(),
		"pausa_sair": pausa.rect_sair(),
		"botao_pausa": stage.pause_botao.rect_botao(),
		"ranking_voltar": stage.ranking_tela.rect_item(RankingTela.Item.VOLTAR),
		# f847 T12: o convite do rodape do Ranking e o Voltar ("continuar sem conta") do menu Conta, que `derrota-convite-sem-conta` toca
		"ranking_convite": stage.ranking_tela.rect_item(RankingTela.Item.CONVITE),
		"conta_voltar": conta.rect_acao(ContaTela.Acao.VOLTAR),
	}
	pausa.definir_permite_reiniciar(false)
	rects["pausa_sair_de_3"] = pausa.rect_sair()
	apelido.free()
	Global.set_touch_mode(modo_antes, false)
	return rects


func _cliques_de_overlay(vp: Vector2i) -> Array[Vector2i]:
	if not _cliques_de_overlay_cache.has(vp):
		var cliques: Array[Vector2i] = []
		var rects: Dictionary = _rects_de_overlay(vp)
		for nome in rects:
			var r: Rect2 = rects[nome]
			var alvo := Vector2i(r.get_center().round())
			if nome == "sfx":
				alvo = Vector2i((r.position + SLIDER_TOQUE_OFFSET).round())
			if not cliques.has(alvo):
				cliques.append(alvo)
		_cliques_de_overlay_cache[vp] = cliques
	return _cliques_de_overlay_cache[vp]


func _e_overlay(entrada: Dictionary, vp: Vector2i) -> bool:
	if entrada["acao"] != "click":
		return false
	# Nos viewports 1080x* o centro do Play (180, h/2 em logico) cai num dos centros de `_cliques_de_overlay` e o clique de
	# inicio era descartado como overlay (nenhuma entrada no alvo play). O clique no centro do Play real e entrada de menu.
	var ponto: Vector2 = _para_logico(vp, entrada["px"] as Vector2)
	if _alvo_no_centro({"play": _rects(vp)["play"]}, ponto) == "play":
		return false
	var logico := Vector2i(ponto.round())
	return _cliques_de_overlay(vp).has(logico) or _cliques_do_seletor().has(logico)


## Alvo do menu cujo retangulo real contem o ponto E cujo centro esta a no maximo TOLERANCIA_CENTRO dele; "" se nenhum.
## So estar dentro nao basta: o (180,250) antigo do Modo ainda cai dentro do botao novo, mas longe do centro.
func _alvo_no_centro(rects: Dictionary, p: Vector2) -> String:
	for nome in rects:
		var r: Rect2 = rects[nome]
		var centro: Vector2 = r.get_center()
		if r.has_point(p) and absf(p.x - centro.x) <= TOLERANCIA_CENTRO and absf(p.y - centro.y) <= TOLERANCIA_CENTRO:
			return nome
	return ""


func _alvo_que_contem(rects: Dictionary, p: Vector2) -> String:
	for nome in rects:
		if (rects[nome] as Rect2).has_point(p):
			return nome
	return ""


## Entrada que inicia a partida: o ultimo passo de entrada (ponteiro ou tecla) antes do 1o `state playing`, se for toque/clique
## fora de overlay. {} quando a partida inicia pela tecla (ou nao ha entrada antes).
func _entrada_que_inicia(spec: Dictionary) -> Dictionary:
	var passos: Array = spec.get("steps", [])
	var i_playing: int = -1
	for i in passos.size():
		var passo: Dictionary = passos[i]
		if passo.has("expect"):
			var estado: Variant = (passo["expect"] as Dictionary).get("state", null)
			if estado is String and estado == "playing":
				i_playing = i
				break
	if i_playing < 0:
		return {}
	var vp: Vector2i = _viewport_do(spec)
	for i in range(i_playing - 1, -1, -1):
		var passo: Dictionary = passos[i]
		if passo.has("down") or passo.has("press"):
			return {}
		if passo.has("click") or passo.has("tap"):
			var entrada: Dictionary = {"i": i, "acao": _acao(passo), "px": _pontos(passo)[0]}
			if _e_overlay(entrada, vp):
				return {}
			return entrada
	return {}


# C1130: cada click/tap/drag de menu de TODOS os roteiros, no viewport de cada um, cai no retangulo real do botao do Stage
# instanciado naquele viewport (e no seu centro); a coordenada da ordem anterior (Modo (180,260)) falha.
func test_c1130_cada_click_de_menu_dos_smokes_cai_no_retangulo_real_do_botao() -> void:
	var smokes: Array[String] = _nomes_dos_smokes()
	assert_gt(smokes.size(), 40, "a pasta tem os roteiros de smoke")
	var viewports_vistos: Array[Vector2i] = []
	for nome in smokes:
		var spec: Dictionary = _spec(nome)
		var vp: Vector2i = _viewport_do(spec)
		if not viewports_vistos.has(vp):
			viewports_vistos.append(vp)
		var rects: Dictionary = _rects(vp)
		var alvos_tocados: Array[String] = []
		for entrada in _entradas_de_menu(spec):
			if _e_overlay(entrada, vp):
				continue
			var p: Vector2 = _para_logico(vp, entrada["px"] as Vector2)
			var alvo: String = _alvo_no_centro(rects, p)
			assert_ne(alvo, "", "%s (%dx%d): %s %s (logico %s) fora do centro de Modo, Opcoes e Play" % [nome, vp.x, vp.y, entrada["acao"], entrada["px"], p])
			if alvo != "":
				var esperados: Array = ALVOS_POR_ROTEIRO.get(nome, [])
				assert_true(esperados.has(alvo), "%s: %s em %s, alvo nao esperado do roteiro (%s)" % [nome, entrada["acao"], alvo, str(esperados)])
				alvos_tocados.append(alvo)
		for esperado in ALVOS_POR_ROTEIRO.get(nome, []):
			assert_true(alvos_tocados.has(esperado), "%s: nenhuma entrada no alvo %s" % [nome, esperado])
	for vp in VIEWPORTS_DOS_SMOKES:
		assert_true(viewports_vistos.has(vp), "algum roteiro usa o viewport %dx%d" % [vp.x, vp.y])
	assert_eq(viewports_vistos.size(), VIEWPORTS_DOS_SMOKES.size(), "nenhum roteiro usa viewport fora da lista conferida")


# C1131: o click do Play do Diario cai no Play real; cliques de seletor/pausa seguem validos (geometria mantida): o seletor
# nao cai em botao do menu e a pausa so existe com o menu oculto; roteiros sem menu nao tocam Modo, Opcoes nem Play.
func test_c1131_cliques_do_play_do_diario_caem_no_play_real_e_os_de_pausa_nao_tocam_o_menu() -> void:
	var vp: Vector2i = Vector2i(360, 640)
	var stage: Node = _nova_stage(vp)
	stage._ui_dia_bloqueada = true
	stage.apply_layout(Vector2(vp), Rect2(Vector2.ZERO, Vector2(vp)))
	var play: Rect2 = (stage.get_node("CanvasLayer/Play") as Control).get_global_rect()
	assert_eq(play.size, Vector2(296.0, 72.0), "Play do Diario ja jogado tem a largura de Modo/Opcoes (296x72)")
	var no_play: int = 0
	for entrada in _entradas_de_menu(_spec("modo-diario")):
		var p: Vector2 = _para_logico(vp, entrada["px"] as Vector2)
		if not _e_overlay(entrada, vp) and play.has_point(p) and absf(p.x - play.get_center().x) <= TOLERANCIA_CENTRO and absf(p.y - play.get_center().y) <= TOLERANCIA_CENTRO:
			no_play += 1
	assert_gte(no_play, 1, "modo-diario clica no centro do Play real %s" % play)
	stage._ui_dia_bloqueada = false
	stage.apply_layout(Vector2(vp), Rect2(Vector2.ZERO, Vector2(vp)))
	var rects: Dictionary = _rects(vp)
	for c in _cliques_do_seletor():
		# A seta do seletor (312,230) cai dentro do retangulo do Modo (a tela aberta consome o toque e oculta o menu), mas
		# nunca no centro de um botao do menu: o roteiro nao a confunde com a entrada do Modo.
		assert_eq(_alvo_no_centro(rects, Vector2(c)), "", "clique de seletor %s nao cai no centro de botao do menu" % c)
	# Pausa so existe com a partida em curso: o menu (Play, Modo, Opcoes) esta oculto, o clique (180,326) nao o toca
	stage._mostrar_menu(false)
	assert_false((stage.get_node("CanvasLayer/Play") as Control).visible, "pausa: Play oculto")
	for nome in ROTEIROS_SEM_MENU:
		var spec: Dictionary = _spec(nome)
		var vp_sem: Vector2i = _viewport_do(spec)
		var rects_sem: Dictionary = _rects(vp_sem)
		for entrada in _entradas_de_menu(spec):
			if _e_overlay(entrada, vp_sem):
				continue
			var p_sem: Vector2 = _para_logico(vp_sem, entrada["px"] as Vector2)
			assert_eq(_alvo_que_contem(rects_sem, p_sem), "", "%s: %s %s cai em botao do menu" % [nome, entrada["acao"], p_sem])


# Cada click dos roteiros de Opcoes (menu e pausa) cai no retangulo real do botao-alvo, no estado em que acontece
# (Opcoes em modo B: sem o slider de Sensibilidade); a geometria antiga (Voltar em y 516, SFX em y 320, Ver tutorial em 452) falha.
func test_cliques_dos_roteiros_de_opcoes_e_pausa_caem_no_botao_alvo_real() -> void:
	var modo_antes: int = Global.get_touch_mode()
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var vp: Vector2i = Vector2i(360, 640)
	var pular_aula: Rect2 = _rect_pular_da_aula(vp)
	var stage: Node = _nova_stage(vp)
	var opcoes: OptionsScreen = stage.options_screen
	# Pausa como a Stage a abre (`_pausar`): botoes conforme a regra do modo (Classico: Reiniciar e Sair, bloco de 4)
	stage.pause_overlay.definir_permite_sair(stage.regra.permite_sair_pela_pausa())
	stage.pause_overlay.definir_permite_reiniciar(stage.regra.permite_reiniciar_pela_pausa())
	assert_eq(stage.pause_overlay.rect_conteudo().size.y, 396.0, "pausa do Classico: bloco de 4 botoes")
	var alvos: Dictionary = {
		"opcoes_menu": stage.opcoes_botao.rect_botao(),
		"play": (stage.get_node("CanvasLayer/Play") as Control).get_global_rect(),
		"sfx": opcoes.rect_sfx(),
		"voltar": opcoes.rect_voltar(),
		"ver_tutorial": opcoes.rect_ver_tutorial(),
		"pular_aula": pular_aula,
		"pausa_opcoes": stage.pause_overlay.rect_opcoes(),
		"pausa_continuar": stage.pause_overlay.rect_continuar(),
			"privacidade": opcoes.rect_privacidade(),
			"privacidade_voltar": stage.privacidade_screen.rect_voltar(),
	}
	for nome in ALVOS_OPCOES_POR_ROTEIRO:
		var esperados: Array = ALVOS_OPCOES_POR_ROTEIRO[nome]
		var cliques: Array[Vector2] = []
		for passo in _spec(nome).get("steps", []):
			if (passo as Dictionary).has("click"):
				cliques.append_array(_pontos(passo as Dictionary))
		assert_eq(cliques.size(), esperados.size(), "%s: quantidade de cliques do roteiro" % nome)
		for i in mini(cliques.size(), esperados.size()):
			var p: Vector2 = _para_logico(vp, cliques[i])
			var r: Rect2 = alvos[esperados[i]]
			var dentro: bool = r.has_point(p)
			if esperados[i] != "sfx":
				dentro = dentro and absf(p.x - r.get_center().x) <= TOLERANCIA_CENTRO and absf(p.y - r.get_center().y) <= TOLERANCIA_CENTRO
			assert_true(dentro, "%s: clique %d %s (logico %s) fora de %s %s" % [nome, i, cliques[i], p, esperados[i], r])
	Global.set_touch_mode(modo_antes, false)


# f665 T4: cliques da pausa (depois do 1o `state playing`) dos roteiros novos caem no centro do botao real da pausa do modo:
# Classico com 4 botoes (Reiniciar e Sair); Diario com 3 (Sair, sem Reiniciar: o clique no vao nao cai em botao algum)
func test_f665_cliques_de_pausa_dos_roteiros_novos_caem_no_botao_real_do_modo() -> void:
	var vp: Vector2i = Vector2i(360, 640)
	var stage: Node = _nova_stage(vp)
	var pausa: PauseOverlay = stage.pause_overlay
	pausa.definir_permite_sair(true)
	pausa.definir_permite_reiniciar(true)
	var classico: Dictionary = {"reiniciar": pausa.rect_reiniciar(), "sair": pausa.rect_sair()}
	pausa.definir_permite_reiniciar(false)
	var diario: Dictionary = {"sair": pausa.rect_sair()}
	var cliques_c: Array[Vector2] = _cliques_de_pausa("pausa-sair-reiniciar")
	assert_eq(cliques_c.size(), 2, "pausa-sair-reiniciar: Reiniciar e Sair")
	if cliques_c.size() == 2:
		assert_eq(_alvo_no_centro(classico, cliques_c[0]), "reiniciar", "pausa-sair-reiniciar: 1o clique no centro de Reiniciar")
		assert_eq(_alvo_no_centro(classico, cliques_c[1]), "sair", "pausa-sair-reiniciar: 2o clique no centro de Sair")
	var cliques_d: Array[Vector2] = _cliques_de_pausa("pausa-diario")
	assert_eq(cliques_d.size(), 2, "pausa-diario: vao e Sair")
	if cliques_d.size() == 2:
		assert_eq(_alvo_que_contem(diario, cliques_d[0]), "", "pausa-diario: o vao nao cai em botao (sem Reiniciar)")
		assert_false(pausa.rect_reiniciar().has_point(cliques_d[0]), "pausa-diario: Reiniciar oculto nao tem retangulo")
		assert_eq(_alvo_no_centro(diario, cliques_d[1]), "sair", "pausa-diario: 2o clique no centro de Sair do bloco de 3")


# C1429: cada clique de overlay vem de um retangulo real (nada literal) e cada retangulo tem area; a conferencia dos roteiros
# (C1130) usa estes pontos, entao retangulo movido deixa o clique do roteiro sem par e o teste reprova.
func test_cada_retangulo_de_overlay_recebe_clique_de_roteiro_no_viewport_de_menu() -> void:
	var sem_clique: Array[String] = []
	# 720x1280 (escala 2) cai no mesmo espaco logico 360x640: os cliques derivados dos dois viewports coincidem
	assert_eq(_cliques_de_overlay(Vector2i(720, 1280)), _cliques_de_overlay(Vector2i(360, 640)), "overlay em 720x1280 = overlay em 360x640 (logico)")
	# Nenhum roteiro de 720x1280 clica em overlay hoje: so o 360x640 exige click de roteiro no retangulo
	for vp in [Vector2i(360, 640)]:
		var rects: Dictionary = _rects_de_overlay(vp)
		assert_eq(rects.size(), 16, "%dx%d: 16 entradas de overlay" % [vp.x, vp.y])
		var cliques: Array[Vector2] = []
		for nome_roteiro in _nomes_dos_smokes():
			var spec: Dictionary = _spec(nome_roteiro)
			if _viewport_do(spec) != vp:
				continue
			for passo in spec.get("steps", []):
				if (passo as Dictionary).has("click"):
					cliques.append(_para_logico(vp, _pontos(passo as Dictionary)[0]))
		for nome in rects:
			var r: Rect2 = rects[nome]
			assert_gt(r.size.x * r.size.y, 0.0, "%dx%d: overlay %s tem retangulo real" % [vp.x, vp.y, nome])
			var acertos: int = 0
			for p in cliques:
				if nome == "sfx":
					acertos += 1 if p == (r.position + SLIDER_TOQUE_OFFSET).round() else 0
				else:
					acertos += 1 if absf(p.x - r.get_center().x) <= TOLERANCIA_CENTRO and absf(p.y - r.get_center().y) <= TOLERANCIA_CENTRO else 0
			if acertos == 0:
				sem_clique.append("%s@%dx%d" % [nome, vp.x, vp.y])
	assert_eq(sem_clique, [], "overlay sem nenhum click de roteiro no centro do retangulo real")


# C1862: `tutorial-reabertura` clica o retangulo real do Pular da aula nova (centro), nunca o (272,112) do card antigo
func test_c1862_tutorial_reabertura_clica_no_retangulo_real_do_pular_da_aula_nova() -> void:
	var vp: Vector2i = Vector2i(360, 640)
	var pular: Rect2 = _rect_pular_da_aula(vp)
	assert_gt(pular.size.x * pular.size.y, 0.0, "C1862: a aula aberta tem retangulo de Pular")
	assert_false(pular.has_point(Vector2(272.0, 112.0)), "C1862: o (272,112) do card reaberto nao e o Pular da aula nova")
	var no_centro: int = 0
	for passo in _spec("tutorial-reabertura").get("steps", []):
		if not (passo as Dictionary).has("click"):
			continue
		var p: Vector2 = _para_logico(vp, _pontos(passo as Dictionary)[0])
		assert_ne(p, Vector2(272.0, 112.0), "C1862: nenhum clique no (272,112) do card antigo")
		if absf(p.x - pular.get_center().x) <= TOLERANCIA_CENTRO and absf(p.y - pular.get_center().y) <= TOLERANCIA_CENTRO:
			no_centro += 1
	assert_eq(no_centro, 2, "C1862: o roteiro clica o centro do Pular da aula nas duas origens (menu e pausa)")


# C2173: cada roteiro das telas de conta existe na pasta e esta no registro de alvos e na lista de quem inicia pelo Play
func test_c2173_roteiros_de_conta_estao_registrados_nos_alvos_e_no_inicio_por_toque() -> void:
	var smokes: Array[String] = _nomes_dos_smokes()
	for nome in ["derrota-convite-sem-conta", "conta-google", "conta-entrada"]:
		assert_true(smokes.has(nome), "C2173: o roteiro %s existe em test/smoke" % nome)
		assert_true(ALVOS_POR_ROTEIRO.has(nome), "C2173: %s esta em ALVOS_POR_ROTEIRO" % nome)
		assert_true((ALVOS_POR_ROTEIRO[nome] as Array).has("play"), "C2173: %s inicia a partida pelo Play" % nome)
		assert_true(INICIAM_POR_TOQUE.has(nome), "C2173: %s esta em INICIAM_POR_TOQUE" % nome)


func _cliques_de_pausa(nome: String) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	var em_jogo: bool = false
	for passo in _spec(nome).get("steps", []):
		var p: Dictionary = passo
		if p.has("expect") and (p["expect"] as Dictionary).get("state", null) == "playing":
			em_jogo = true
		elif em_jogo and p.has("click"):
			saida.append_array(_pontos(p))
	return saida


# C1429: roteiros de 360x640 e 720x1280 seguem aceitos sem edicao: toda entrada de menu e overlay derivado ou centro de botao do menu.
func test_c1429_roteiros_de_menu_seguem_aceitos_com_overlay_derivado_dos_retangulos() -> void:
	var aceitos: int = 0
	for nome in _nomes_dos_smokes():
		var spec: Dictionary = _spec(nome)
		var vp: Vector2i = _viewport_do(spec)
		if vp != Vector2i(360, 640) and vp != Vector2i(720, 1280):
			continue
		for entrada in _entradas_de_menu(spec):
			var p: Vector2 = _para_logico(vp, entrada["px"] as Vector2)
			var overlay: bool = _e_overlay(entrada, vp)
			var no_menu: bool = _alvo_no_centro(_rects(vp), p) != ""
			assert_true(overlay or no_menu, "%s (%dx%d): %s logico %s nem overlay derivado nem centro de botao do menu" % [nome, vp.x, vp.y, entrada["acao"], p])
			aceitos += 1
	assert_gt(aceitos, 20, "entradas de menu conferidas nos viewports 360x640 e 720x1280")


# C1135: o 1o input de cada roteiro que inicia a partida pelo menu por toque/clique cai no centro do Play real, no viewport do
# roteiro; roteiro que inicia pela tecla `jump` nao tem entrada de ponteiro iniciando a partida.
func test_c1135_o_primeiro_input_que_inicia_a_partida_pelo_menu_cai_no_play_real() -> void:
	var iniciam: Array[String] = []
	for nome in _nomes_dos_smokes():
		var spec: Dictionary = _spec(nome)
		var vp: Vector2i = _viewport_do(spec)
		var entrada: Dictionary = _entrada_que_inicia(spec)
		if entrada.is_empty():
			continue
		iniciam.append(nome)
		var p: Vector2 = _para_logico(vp, entrada["px"] as Vector2)
		assert_eq(_alvo_no_centro(_rects(vp), p), "play", "%s (%dx%d): %s %s (logico %s) que inicia a partida fora do centro do Play" % [nome, vp.x, vp.y, entrada["acao"], entrada["px"], p])
	iniciam.sort()
	var esperados: Array[String] = INICIAM_POR_TOQUE.duplicate()
	esperados.sort()
	assert_eq(iniciam, esperados, "roteiros que iniciam a partida por toque/clique")
