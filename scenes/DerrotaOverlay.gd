class_name DerrotaOverlay
extends CanvasLayer

# Overlay de derrota (handoff 7): "Fim de jogo", Pontos, resumo do envio ao ranking em 2 linhas prontas (o modelo puro e
# `RankingResumoDerrota`) e os botoes Jogar de novo / Ver ranking / Menu. Montado por codigo no molde do `PauseOverlay`;
# a Stage o instancia, injeta o layout e o predicado `permite_jogar_de_novo` (`regra.permite_reiniciar_pela_pausa()`,
# falso no Diario: botao oculto nao ocupa lugar, foco nem toque). A rede nunca bloqueia: nenhum botao espera o envio e
# o overlay nao fecha sozinho. `process_mode = ALWAYS`; todo toque e consumido, toque no fundo nao aciona nada e cada
# botao aciona ao soltar com o dedo dentro do retangulo. Esc/P (acao `pause`) = Menu.

signal jogar_de_novo
signal ver_ranking
signal menu

enum Botao { JOGAR_DE_NOVO, VER_RANKING, MENU }

const COR_FUNDO: Color = UiHelpers.COR_FUNDO_OVERLAY

# Medidas em px logicos (handoff 7.3): conteudo de 296 px, 12 px entre blocos
const LARGURA: float = 360.0
const CONTEUDO_LARGURA: float = 296.0
const FOLGA: float = 12.0
const TITULO_ALTURA: float = 60.0
const PONTOS_ALTURA: float = 34.0
const RESUMO_LINHA_ALTURA: float = 34.0
const RESUMO_LINHAS: int = 2
const CTA_ALTURA: float = float(UiHelpers.CTA_TAMANHO.y)
const BOTAO_ALTURA: float = float(UiHelpers.BOTAO_TAMANHO.y)
const TAMANHO_TITULO: int = UiHelpers.TAMANHO_TITULO
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const CONTORNO_TITULO: int = 4
const CONTORNO_TEXTO: int = 2
# Acima do PauseOverlay (10) e abaixo das telas (12-14); nunca coexiste com outro overlay
const CAMADA: int = 11

const TEXTO_TITULO: String = "Fim de jogo"
const PREFIXO_PONTOS: String = "Pontos: "
const TEXTOS: Array[String] = ["Jogar de novo", "Ver ranking", "Menu"]
const TODOS: Array[int] = [Botao.JOGAR_DE_NOVO, Botao.VER_RANKING, Botao.MENU]

var _fundo: ColorRect
var _painel: Panel
var _titulo: Label
var _pontos: Label
var _linhas: Array[Label] = []
var _paineis: Array[Panel] = []
var _rotulos: Array[Label] = []
var _molduras: Array[Panel] = []
var _rects: Array[Rect2] = [Rect2(), Rect2(), Rect2()]
var _rect_titulo: Rect2 = Rect2()
var _rect_pontos: Rect2 = Rect2()
var _rect_resumo: Rect2 = Rect2()
var _conteudo: Rect2 = Rect2()
# Injetado pela Stage (`regra.permite_reiniciar_pela_pausa()`); o mesmo flag arbitra foco, toque e acao
var permite_jogar_de_novo: bool = false
var _tamanho_layout: Vector2 = Vector2.ZERO
var _safe_layout: Rect2 = Rect2()
var _foco: int = Botao.VER_RANKING
var _aberto: bool = false
# index do dedo -> botao em que o toque comecou (-1 = fundo)
var _toques: Dictionary = {}
var _pressionado: int = -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	layer = CAMADA
	visible = false
	_fundo = ColorRect.new()
	_fundo.color = COR_FUNDO
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.focus_mode = Control.FOCUS_NONE
	add_child(_fundo)
	_painel = Panel.new()
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.focus_mode = Control.FOCUS_NONE
	_painel.add_theme_stylebox_override("panel", UiHelpers.estilo_painel())
	add_child(_painel)
	_titulo = UiHelpers.novo_label(TEXTO_TITULO, TAMANHO_TITULO, CONTORNO_TITULO)
	add_child(_titulo)
	_pontos = UiHelpers.novo_label(PREFIXO_PONTOS + "0", TAMANHO_TEXTO, CONTORNO_TEXTO)
	add_child(_pontos)
	for i in RESUMO_LINHAS:
		var linha := UiHelpers.novo_label("", TAMANHO_TEXTO, CONTORNO_TEXTO)
		add_child(linha)
		_linhas.append(linha)
	for b in TODOS:
		var moldura := Panel.new()
		moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.focus_mode = Control.FOCUS_NONE
		moldura.add_theme_stylebox_override("panel", _estilo(b, "foco"))
		add_child(moldura)
		_molduras.append(moldura)
		var painel := Panel.new()
		painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		painel.focus_mode = Control.FOCUS_NONE
		painel.add_theme_stylebox_override("panel", _estilo(b, "normal"))
		add_child(painel)
		_paineis.append(painel)
		var rotulo := UiHelpers.novo_rotulo_botao(
			TEXTOS[b],
			TAMANHO_TEXTO,
			HORIZONTAL_ALIGNMENT_CENTER,
			"rotulo_cta" if b == Botao.JOGAR_DE_NOVO else "rotulo"
		)
		painel.add_child(rotulo)
		_rotulos.append(rotulo)
	if _tamanho_layout != Vector2.ZERO:
		aplicar_layout(_tamanho_layout, _safe_layout)
	_atualizar_visual()


func _input(event: InputEvent) -> void:
	# Viewport capturado antes: um botao pode recarregar a cena e tirar o overlay da arvore (get_viewport() viraria null)
	var vp := get_viewport()
	if tratar_evento(event) and vp != null:
		vp.set_input_as_handled()


# Processa um evento de entrada; devolve true se foi consumido (overlay aberto consome todo toque).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberto:
		return false
	if event is InputEventScreenTouch:
		_tratar_toque(event as InputEventScreenTouch)
		return true
	if event is InputEventScreenDrag:
		return true
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Posiciona fundo, painel, textos e botoes a partir do tamanho visivel e da safe area (coordenadas logicas).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho_layout = visible_size
	_safe_layout = safe
	var altura := _altura_bloco()
	var s_top := safe.position.y
	var s_left := safe.position.x
	var s_bottom := visible_size.y - safe.end.y
	var s_right := visible_size.x - safe.end.x
	var util := visible_size.y - s_top - s_bottom
	var y0 := s_top + floorf((util - altura) / 2.0)
	var x0 := s_left + (LARGURA - s_left - s_right - CONTEUDO_LARGURA) / 2.0
	var y := y0
	_rect_titulo = Rect2(x0, y, CONTEUDO_LARGURA, TITULO_ALTURA)
	y += TITULO_ALTURA + FOLGA
	_rect_pontos = Rect2(x0, y, CONTEUDO_LARGURA, PONTOS_ALTURA)
	y += PONTOS_ALTURA + FOLGA
	_rect_resumo = Rect2(x0, y, CONTEUDO_LARGURA, RESUMO_LINHA_ALTURA * RESUMO_LINHAS)
	y += _rect_resumo.size.y + FOLGA
	for b in TODOS:
		if _visivel(b):
			var h := _altura_botao(b)
			_rects[b] = Rect2(x0, y, CONTEUDO_LARGURA, h)
			y += h + FOLGA
		else:
			_rects[b] = Rect2()
	_conteudo = Rect2(x0, y0, CONTEUDO_LARGURA, altura)
	if _fundo == null:
		return
	var caixa := UiHelpers.rect_painel(_conteudo)
	_painel.position = caixa.position
	_painel.size = caixa.size
	_fundo.position = Vector2.ZERO
	_fundo.size = visible_size
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_pontos.position = _rect_pontos.position
	_pontos.size = _rect_pontos.size
	for i in RESUMO_LINHAS:
		_linhas[i].position = _rect_resumo.position + Vector2(0.0, RESUMO_LINHA_ALTURA * i)
		_linhas[i].size = Vector2(CONTEUDO_LARGURA, RESUMO_LINHA_ALTURA)
	for b in TODOS:
		var r: Rect2 = _rects[b]
		_paineis[b].position = r.position
		_paineis[b].size = r.size
		# A moldura de foco desenha a folga do kit alem do retangulo (expand margin do estilo)
		_molduras[b].position = r.position
		_molduras[b].size = r.size
		_rotulos[b].size = r.size
	_atualizar_visual()


func rect_painel() -> Rect2:
	return Rect2(_painel.position, _painel.size)


func rect_conteudo() -> Rect2:
	return _conteudo


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_pontos() -> Rect2:
	return _rect_pontos


# Retangulo das 2 linhas do resumo (68 px); fixo: trocar o texto nao move nada
func rect_resumo() -> Rect2:
	return _rect_resumo


# Retangulo de uma das 2 linhas do resumo (34 px cada)
func rect_resumo_linha(i: int) -> Rect2:
	return Rect2(_rect_resumo.position + Vector2(0.0, RESUMO_LINHA_ALTURA * i), Vector2(CONTEUDO_LARGURA, RESUMO_LINHA_ALTURA))


# Vazio quando a regra do modo nao permite (Diario): botao oculto
func rect_jogar_de_novo() -> Rect2:
	return _rects[Botao.JOGAR_DE_NOVO]


func rect_ver_ranking() -> Rect2:
	return _rects[Botao.VER_RANKING]


func rect_menu() -> Rect2:
	return _rects[Botao.MENU]


# Botao com foco (enum Botao).
func foco_atual() -> int:
	return _foco


func esta_aberto() -> bool:
	return _aberto


# Texto das 2 linhas do resumo (ja prontas, de `RankingResumoDerrota.linhas`); nao move nenhum retangulo.
func definir_resumo(linhas: Array[String]) -> void:
	if _linhas.is_empty():
		return
	for i in RESUMO_LINHAS:
		_linhas[i].text = linhas[i] if i < linhas.size() else ""


# `texto` = pontuacao ja formatada como o HUD ("1.240"); o rotulo ganha o prefixo "Pontos: ".
func definir_pontos(texto: String) -> void:
	if _pontos != null:
		_pontos.text = PREFIXO_PONTOS + texto


# Abre com o foco no primeiro botao visivel.
func abrir() -> void:
	_aberto = true
	_foco = _primeiro_visivel()
	_toques.clear()
	_pressionado = -1
	visible = true
	_atualizar_visual()


func fechar() -> void:
	_aberto = false
	_toques.clear()
	_pressionado = -1
	visible = false


# A Stage injeta `regra.permite_reiniciar_pela_pausa()`; reaplica o layout (o bloco muda de altura e fica centrado).
func definir_permite_jogar_de_novo(valor: bool) -> void:
	permite_jogar_de_novo = valor
	if not _visivel(_foco):
		_foco = _primeiro_visivel()
	if _fundo != null and _tamanho_layout != Vector2.ZERO:
		aplicar_layout(_tamanho_layout, _safe_layout)
	_atualizar_visual()


func _tratar_acao(event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	if event.is_action_pressed("pause"):
		menu.emit()
		return true
	if event.is_action_pressed("ui_down"):
		_foco = _foco_vizinho(1)
		UiSfx.focus()
		_atualizar_visual()
		return true
	if event.is_action_pressed("ui_up"):
		_foco = _foco_vizinho(-1)
		UiSfx.focus()
		_atualizar_visual()
		return true
	if event.is_action_pressed("ui_accept"):
		_acionar(_foco)
		return true
	return false


func _tratar_toque(toque: InputEventScreenTouch) -> void:
	_tratar_ponteiro(toque.index, toque.pressed, toque.position)


# Clique de mouse esquerdo real (nao emulado a partir do toque) tem a mesma arbitragem do toque.
func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	_tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)
	return true


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> void:
	if pressionado:
		var b := _botao_em(pos)
		_toques[dedo] = b
		_pressionado = b
		_atualizar_visual()
		return
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	_atualizar_visual()
	if inicio != -1 and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)


func _botao_em(pos: Vector2) -> int:
	for b in TODOS:
		if not _visivel(b):
			continue
		if (_rects[b] as Rect2).has_point(pos):
			return b
	return -1


# O mesmo predicado da visibilidade arbitra a acao: botao oculto nunca aciona nem toca o cue.
func _acionar(botao: int) -> void:
	if not _visivel(botao):
		return
	UiSfx.click()
	if botao == Botao.JOGAR_DE_NOVO:
		jogar_de_novo.emit()
	elif botao == Botao.VER_RANKING:
		ver_ranking.emit()
	elif botao == Botao.MENU:
		menu.emit()


func _atualizar_visual() -> void:
	if _paineis.is_empty():
		return
	for b in TODOS:
		var visivel: bool = _visivel(b)
		_paineis[b].visible = visivel
		_rotulos[b].visible = visivel
		if not visivel:
			_molduras[b].visible = false
			continue
		var estado := "apertado" if _pressionado == b else "normal"
		_paineis[b].add_theme_stylebox_override("panel", _estilo(b, estado))
		_molduras[b].visible = _foco == b
		_rotulos[b].text = ("> " if _foco == b else "") + TEXTOS[b]
		_rotulos[b].position = UiHelpers.deslocamento_rotulo(estado, "cta" if b == Botao.JOGAR_DE_NOVO else "botao")


# CTA (Jogar de novo) usa a pele do CTA; os demais, a do botao
func _estilo(b: int, estado: String) -> StyleBoxTexture:
	if b == Botao.JOGAR_DE_NOVO:
		return UiHelpers.estilo_cta(estado)
	return UiHelpers.estilo_botao(estado)


func _altura_botao(b: int) -> float:
	return CTA_ALTURA if b == Botao.JOGAR_DE_NOVO else BOTAO_ALTURA


# Altura do conteudo (handoff 7.3): titulo + pontos + resumo + botoes visiveis, 12 px entre blocos: 398 com os 3
# botoes, 314 sem `Jogar de novo`.
func _altura_bloco() -> float:
	var h := TITULO_ALTURA + FOLGA + PONTOS_ALTURA + FOLGA + RESUMO_LINHA_ALTURA * RESUMO_LINHAS
	for b in TODOS:
		if _visivel(b):
			h += FOLGA + _altura_botao(b)
	return h


func _visivel(b: int) -> bool:
	if b == Botao.JOGAR_DE_NOVO:
		return permite_jogar_de_novo
	return true


func _primeiro_visivel() -> int:
	for b in TODOS:
		if _visivel(b):
			return b
	return Botao.VER_RANKING


# Proximo botao visivel a partir do foco, em ciclo (`passo` 1 = ui_down, -1 = ui_up); nunca para num oculto
func _foco_vizinho(passo: int) -> int:
	var n := Botao.size()
	var f := _foco
	for i in n:
		f = (f + passo + n) % n
		if _visivel(f):
			return f
	return _primeiro_visivel()
