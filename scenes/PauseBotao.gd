class_name PauseBotao
extends CanvasLayer

# Botao de pausa por toque (handoff 7, 2x): 48x48 no canto superior esquerdo, peca `botao_hud` e `icone-pausa` do kit.
# Montado por codigo; a Stage o instancia depois de touch_controls/touch_hint (ordem de `_input`), injeta `player`
# e o layout (`aplicar_layout`) e liga `pausar_pedido` ao PauseState. Visivel so em partida ativa (7.2): oculto,
# nao desabilitado. Fora da cadeia de foco. Aciona ao soltar com o dedo dentro do retangulo (7.3).

# Disparado ao soltar o dedo dentro do retangulo, com o botao visivel.
signal pausar_pedido

# Acima da dica de toque (layer 0) e do HUD (layer 1); abaixo do overlay de pausa (7.4).
const CAMADA: int = 2
const TAMANHO: float = 48.0
const OFFSET: float = 4.0
# Peca do kit e icone da pausa (`icone-pausa`, 20x22), centrado na base de 48x48 (14, 13); desce `rotulo_desce` no apertado.
const PECA: String = "botao_hud"
const ICONE: String = "pausa"
const GLIFO_X: float = 14.0
const GLIFO_Y: float = 13.0

var player: Node = null

var _rect: Rect2 = Rect2(OFFSET, OFFSET, TAMANHO, TAMANHO)
var _desenho: Panel
var _glifo: TextureRect
var _dedo: int = -1
var _pressed: bool = false


func _ready() -> void:
	layer = CAMADA
	visible = false
	_desenho = Panel.new()
	_desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desenho.focus_mode = Control.FOCUS_NONE
	add_child(_desenho)
	_glifo = TextureRect.new()
	var texturas := UiHelpers.kit().icone_texturas(ICONE)
	_glifo.texture = texturas[0] if not texturas.is_empty() else null
	_glifo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glifo.focus_mode = Control.FOCUS_NONE
	_glifo.stretch_mode = TextureRect.STRETCH_KEEP
	var dados := UiHelpers.kit().icone(ICONE)
	_glifo.size = Vector2(float(dados.get("largura", 0)), float(dados.get("altura", 0)))
	_desenho.add_child(_glifo)
	_aplicar_rect()
	_atualizar_visual()


func _process(_delta: float) -> void:
	atualizar_visibilidade()


func _input(event: InputEvent) -> void:
	tratar_evento(event)


# Posiciona o botao pela safe area (coordenadas logicas); chamavel de novo.
func aplicar_layout(_visible_size: Vector2, safe: Rect2) -> void:
	_rect = Rect2(safe.position.x + OFFSET, safe.position.y + OFFSET, TAMANHO, TAMANHO)
	if _desenho != null:
		_aplicar_rect()


# Retangulo do botao e da area de toque; e tambem a zona morta do toque de jogo (7.1, 7.3).
func rect_botao() -> Rect2:
	return _rect


# Predicado de partida ativa (7.2): iniciada e sem derrota.
func partida_ativa() -> bool:
	var fim: bool = player != null and bool(player.is_end())
	return PauseState.partida_ativa(Global.is_iniciado(), fim)


func atualizar_visibilidade() -> void:
	var ativa := partida_ativa()
	if not ativa:
		cancelar()
	visible = ativa


func esta_pressionado() -> bool:
	return _pressed


# Trata toque, arraste e clique de mouse esquerdo real (nao emulado). Retorna true se o evento pertence ao botao
# (e foi consumido). O mouse tem a mesma arbitragem do toque: pressionar dentro + soltar dentro pausa.
func tratar_evento(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		return _ponteiro(t.index, t.pressed, t.position)
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _dedo:
			return false
		if not _rect.has_point(d.position):
			cancelar()
		_consumir()
		return true
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.device == InputEvent.DEVICE_ID_EMULATION or m.button_index != MOUSE_BUTTON_LEFT:
			return false
		return _ponteiro(UiHelpers.DEDO_MOUSE, m.pressed, m.position)
	return false


func _ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	if pressionado:
		if not visible or not _rect.has_point(pos):
			return false
		_dedo = dedo
		_definir_pressed(true)
		_consumir()
		return true
	if dedo != _dedo:
		return false
	var dentro := visible and _rect.has_point(pos)
	cancelar()
	_consumir()
	if dentro:
		UiSfx.click()
		pausar_pedido.emit()
	return true


# Cancela o toque em curso e zera o estado pressed (pausa com o dedo sobre o botao, saida do retangulo, predicado falso).
func cancelar() -> void:
	_dedo = -1
	_definir_pressed(false)


func _definir_pressed(valor: bool) -> void:
	if _pressed == valor:
		return
	_pressed = valor
	_atualizar_visual()


func _consumir() -> void:
	if is_inside_tree():
		get_viewport().set_input_as_handled()


func _aplicar_rect() -> void:
	_desenho.position = _rect.position
	_desenho.size = _rect.size


# Peca `botao_hud` (normal/apertado) e icone 20x22; o icone desce `rotulo_desce` px Y no apertado.
func _atualizar_visual() -> void:
	if _desenho == null:
		return
	var estado := "apertado" if _pressed else "normal"
	_desenho.add_theme_stylebox_override("panel", UiHelpers.kit().estilo_peca(PECA, estado))
	_glifo.position = Vector2(GLIFO_X, GLIFO_Y) + UiHelpers.deslocamento_rotulo(estado, PECA)
