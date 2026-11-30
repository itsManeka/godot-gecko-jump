class_name PauseOverlay
extends CanvasLayer

# Overlay de pausa (handoff 9): fundo COR_FUNDO_TELA, botoes do kit, titulo "Pausado" e botoes Continuar/Opcoes num bloco
# de 236 px centrado na safe area; f527 T6 (D5): com a regra do modo permitindo saida o bloco cresce para 316 px e
# ganha o botao `Sair`; f665 T2: `Reiniciar` (entre Continuar e Opcoes) leva o bloco a 396 px com os 4 (mesmo estilo
# 224x64 e espaco de 16 px; botao oculto nao ocupa lugar, foco, toque nem aciona). O painel (UiHelpers.rect_painel) envolve o
# bloco com margens iguais dos dois lados. Montado por codigo; a Stage o instancia e injeta o layout (`aplicar_layout`).
# `process_mode = ALWAYS`: recebe entrada com a arvore pausada. Todo toque e consumido; toque no fundo nao retoma;
# cada botao aciona ao soltar com o dedo dentro do retangulo (9.3, 7.3). Esc/P (acao `pause`) = Continuar.

# Emitido por Continuar e pela acao `pause` com o overlay aberto.
signal retomar
# Emitido por Opcoes (a tela de Opcoes e de outra entrega).
signal opcoes
# Emitido por Sair (f527 T6): despausa e volta ao menu; so com `permite_sair`, o predicado da regra injetado
# pela Stage (`regra.permite_sair_pela_pausa()`).
signal sair
# Emitido por Reiniciar (f665 T2): recria a partida do modo; so com `permite_reiniciar`, o predicado da regra injetado
# pela Stage (`regra.permite_reiniciar_pela_pausa()`; falso no Diario).
signal reiniciar

enum Botao { CONTINUAR, REINICIAR, OPCOES, SAIR }

const COR_FUNDO: Color = UiHelpers.COR_FUNDO_TELA

# Medidas em px logicos (handoff 9.2); f665 T2: a altura do bloco deriva da quantidade de botoes visiveis
# (titulo + n x botao + (n - 1) x espaco: 236 com 2, 316 com 3, 396 com 4)
const TITULO_ALTURA: float = 60.0
const TITULO_ESPACO: float = 32.0
const BOTAO_ALTURA: float = 64.0
const BOTAO_LARGURA: float = 224.0
const BOTAO_ESPACO: float = 16.0
const LARGURA: float = 360.0
const TAMANHO_TITULO: int = UiHelpers.TAMANHO_TITULO
const TAMANHO_CONTINUAR: int = UiHelpers.TAMANHO_TEXTO
const TAMANHO_OPCOES: int = UiHelpers.TAMANHO_TEXTO
const CONTORNO_TITULO: int = 4
# Acima do botao de pausa (7.4)
const CAMADA: int = 10

const TEXTO_TITULO: String = "Pausado"
const TEXTOS: Array[String] = ["Continuar", "Reiniciar", "Opcoes", "Sair"]
const TODOS: Array[int] = [Botao.CONTINUAR, Botao.REINICIAR, Botao.OPCOES, Botao.SAIR]

var _fundo: ColorRect
var _painel: Panel
# Bloco de conteudo (titulo + botoes) do ultimo layout; o painel o envolve pelas margens 9-slice
var _conteudo: Rect2 = Rect2()
var _titulo: Label
var _paineis: Array[Panel] = []
var _rotulos: Array[Label] = []
var _molduras: Array[Panel] = []
var _rects: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
# f527 T6: Sair visivel so quando a regra do modo permite (a Stage injeta ao abrir o overlay); o mesmo flag
# arbitra a acao: botao oculto nao recebe foco, toque nem clique.
var permite_sair: bool = false
# f665 T2: idem para Reiniciar (nasce oculto; a Stage injeta `regra.permite_reiniciar_pela_pausa()`)
var permite_reiniciar: bool = false
# Ultimo layout recebido: refeito quando `permite_sair` muda sem resize (o bloco muda de altura)
var _tamanho_layout: Vector2 = Vector2.ZERO
var _safe_layout: Rect2 = Rect2()
var _foco: int = Botao.CONTINUAR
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
	for b in [Botao.CONTINUAR, Botao.REINICIAR, Botao.OPCOES, Botao.SAIR]:
		var moldura := Panel.new()
		moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.focus_mode = Control.FOCUS_NONE
		moldura.add_theme_stylebox_override("panel", UiHelpers.estilo_botao("focus"))
		add_child(moldura)
		_molduras.append(moldura)
		var painel := Panel.new()
		painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		painel.focus_mode = Control.FOCUS_NONE
		painel.add_theme_stylebox_override("panel", UiHelpers.estilo_botao("normal"))
		add_child(painel)
		_paineis.append(painel)
		var tamanho := TAMANHO_CONTINUAR if b == Botao.CONTINUAR else TAMANHO_OPCOES
		var rotulo := UiHelpers.novo_rotulo_botao(TEXTOS[b], tamanho)
		painel.add_child(rotulo)
		_rotulos.append(rotulo)
	_atualizar_visual()


func _input(event: InputEvent) -> void:
	# Viewport capturado antes: Sair pode recarregar a cena e tirar o overlay da arvore (get_viewport() viraria null)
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


# Posiciona fundo, titulo e botoes a partir do tamanho visivel e da safe area (coordenadas logicas).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho_layout = visible_size
	_safe_layout = safe
	var altura := _altura_bloco()
	var s_top := safe.position.y
	var s_left := safe.position.x
	var s_bottom := visible_size.y - safe.end.y
	var s_right := visible_size.x - safe.end.x
	var util := visible_size.y - s_top - s_bottom
	var y0 := s_top + (util - altura) / 2.0
	var x0 := s_left + (LARGURA - s_left - s_right - BOTAO_LARGURA) / 2.0
	var y := y0 + TITULO_ALTURA + TITULO_ESPACO
	for b in _todos():
		if _visivel(b):
			_rects[b] = Rect2(x0, y, BOTAO_LARGURA, BOTAO_ALTURA)
			y += BOTAO_ALTURA + BOTAO_ESPACO
		else:
			_rects[b] = Rect2()
	_conteudo = Rect2(x0, y0, BOTAO_LARGURA, altura)
	if _fundo == null:
		return
	var caixa := UiHelpers.rect_painel(_conteudo)
	_painel.position = caixa.position
	_painel.size = caixa.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, visible_size.y)
	_titulo.position = Vector2(0.0, y0)
	_titulo.size = Vector2(LARGURA, TITULO_ALTURA)
	for b in _todos():
		var r: Rect2 = _rects[b]
		_paineis[b].position = r.position
		_paineis[b].size = r.size
		# A moldura de foco desenha FOCO_FOLGA px alem do retangulo (expand margin do estilo)
		_molduras[b].position = r.position
		_molduras[b].size = r.size
		_rotulos[b].size = r.size
	_atualizar_visual()


# Retangulo do painel atras do bloco (conteudo + margens de `UiHelpers.rect_painel`).
func rect_painel() -> Rect2:
	return Rect2(_painel.position, _painel.size)


# Retangulo do bloco de conteudo (titulo + botoes) do ultimo layout.
func rect_conteudo() -> Rect2:
	return _conteudo


func rect_continuar() -> Rect2:
	return _rects[Botao.CONTINUAR]


func rect_opcoes() -> Rect2:
	return _rects[Botao.OPCOES]


# Retangulo do botao Reiniciar (f665 T2; vazio quando a regra do modo nao permite: botao oculto)
func rect_reiniciar() -> Rect2:
	return _rects[Botao.REINICIAR]


# Retangulo do botao Sair (f527 T6; vazio quando a regra do modo nao permite: botao oculto)
func rect_sair() -> Rect2:
	return _rects[Botao.SAIR]


# Botao com foco (enum Botao).
func foco_atual() -> int:
	return _foco


func esta_aberto() -> bool:
	return _aberto


func abrir(foco: int = Botao.CONTINUAR) -> void:
	_aberto = true
	_foco = foco
	_toques.clear()
	_pressionado = -1
	visible = true
	_atualizar_visual()


func fechar() -> void:
	_aberto = false
	_toques.clear()
	_pressionado = -1
	visible = false


# f527 T6 (D5): Sair visivel so quando a regra do modo permite (a Stage injeta `regra.permite_sair_pela_pausa()`).
# Reaplica o ultimo layout: com Sair o bloco cresce de 118 para 158 px e o conjunto fica centrado igual.
func definir_permite_sair(valor: bool) -> void:
	permite_sair = valor
	# Sair oculto nao pode ficar com o foco (alcancavel com o overlay aberto)
	_refazer_apos_visibilidade()


# f665 T2: Reiniciar visivel so quando a regra do modo permite (a Stage injeta `regra.permite_reiniciar_pela_pausa()`).
func definir_permite_reiniciar(valor: bool) -> void:
	permite_reiniciar = valor
	_refazer_apos_visibilidade()


# Foco que cairia num botao oculto volta a Continuar; o bloco refaz o layout (muda de altura) e o visual.
func _refazer_apos_visibilidade() -> void:
	if not _visivel(_foco):
		_foco = Botao.CONTINUAR
	if _fundo != null and _tamanho_layout != Vector2.ZERO:
		aplicar_layout(_tamanho_layout, _safe_layout)
	_atualizar_visual()


func _tratar_acao(event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	if event.is_action_pressed("pause"):
		retomar.emit()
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


# Clique de mouse esquerdo real (nao emulado a partir do toque) tem a mesma arbitragem do toque. Botao direito e
# mouse emulado nao sao do overlay: devolvem false (nao consumidos).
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
	for b in _todos():
		if not _visivel(b):
			continue
		if (_rects[b] as Rect2).has_point(pos):
			return b
	return -1


# O mesmo predicado da visibilidade arbitra a acao: botao oculto (Sair/Reiniciar) nunca aciona nem toca o cue.
func _acionar(botao: int) -> void:
	# f562 T7: cue so de botao acionavel
	if not _visivel(botao):
		return
	UiSfx.click()
	if botao == Botao.CONTINUAR:
		retomar.emit()
	elif botao == Botao.REINICIAR:
		reiniciar.emit()
	elif botao == Botao.OPCOES:
		opcoes.emit()
	elif botao == Botao.SAIR:
		sair.emit()


func _atualizar_visual() -> void:
	if _paineis.is_empty():
		return
	for b in _todos():
		var visivel: bool = _visivel(b)
		_paineis[b].visible = visivel
		_rotulos[b].visible = visivel
		if not visivel:
			_molduras[b].visible = false
			continue
		var pressed: bool = _pressionado == b
		_paineis[b].add_theme_stylebox_override("panel", UiHelpers.estilo_botao("pressed" if pressed else "normal"))
		_molduras[b].visible = _foco == b
		_rotulos[b].text = ("> " if _foco == b else "") + TEXTOS[b]
		_rotulos[b].position = Vector2(0.0, 2.0 if pressed else 0.0)


# Altura do bloco (handoff 9.2, 2x), derivada dos botoes visiveis: 236 com 2, 316 com 3, 396 com 4
func _altura_bloco() -> float:
	var n := float(_total_botoes())
	return TITULO_ALTURA + TITULO_ESPACO + n * BOTAO_ALTURA + (n - 1.0) * BOTAO_ESPACO


# Botoes que recebem foco, toque e clique (Continuar e Opcoes sempre; Reiniciar e Sair conforme a regra do modo)
func _total_botoes() -> int:
	var n := 0
	for b in _todos():
		if _visivel(b):
			n += 1
	return n


func _todos() -> Array[int]:
	return TODOS


func _visivel(b: int) -> bool:
	if b == Botao.REINICIAR:
		return permite_reiniciar
	if b == Botao.SAIR:
		return permite_sair
	return b == Botao.CONTINUAR or b == Botao.OPCOES


# Proximo botao visivel a partir do foco, em ciclo (`passo` 1 = ui_down, -1 = ui_up); nunca para num oculto
func _foco_vizinho(passo: int) -> int:
	var n := Botao.size()
	var f := _foco
	for i in n:
		f = (f + passo + n) % n
		if _visivel(f):
			return f
	return Botao.CONTINUAR
