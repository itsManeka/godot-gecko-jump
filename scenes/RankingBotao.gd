class_name RankingBotao
extends CanvasLayer

# Botao "Ranking" do menu (direcao de arte 5.3): 296x52 no slot reservado abaixo do Opcoes, visivel em todos os modos
# (Zen incluso) e so com o jogo nao iniciado. Espelha o OpcoesBotao: aciona ao soltar com o dedo dentro do retangulo,
# `ui_accept` com foco aciona, marcador `> ` + moldura de foco. O foco chega aqui pelo `ui_down` do Opcoes (a Stage
# liga `focar(true)` ao sinal `foco_adiante` dele) e volta ao Opcoes por `ui_up` (a Stage escuta `foco_voltou`).
# A Stage controla a visibilidade.

# Disparado ao soltar o dedo dentro do retangulo, ou por `ui_accept` com o foco no botao.
signal acionado
# `ui_up` tirou o foco daqui. A seta para cima tambem e `jump`: a Stage usa o sinal para nao iniciar a partida.
signal foco_por_tecla
# `ui_up` devolve o foco ao Opcoes (o botao anterior da ordem; a Stage faz `opcoes.focar(true)`).
signal foco_voltou

const FONTE: Font = preload("res://fonts/Jersey15-Regular.ttf")
# Mesma camada do HUD da Stage
const CAMADA: int = 1

const LARGURA: float = MenuLayout.RANKING_TAMANHO.x
const ALTURA: float = MenuLayout.RANKING_TAMANHO.y
const TOPO: float = MenuLayout.Y_RANKING
const LARGURA_TELA: float = 360.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const TEXTO: String = "Ranking"
# Icone do kit (menu.yaml): agrupado com o rotulo no centro do botao
const ICONE: String = "trofeu"

var _rect: Rect2 = MenuLayout.slot_ranking(Vector2(LARGURA_TELA, 640.0), Rect2(0.0, 0.0, LARGURA_TELA, 640.0))
var _moldura: Panel
var _painel: Panel
var _rotulo: Label
var _icone: TextureRect
var _dedo: int = -1
var _pressed: bool = false
var _foco: bool = false


func _ready() -> void:
	layer = CAMADA
	_moldura = Panel.new()
	_moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moldura.focus_mode = Control.FOCUS_NONE
	_moldura.add_theme_stylebox_override("panel", UiHelpers.estilo_botao("foco"))
	add_child(_moldura)
	_painel = Panel.new()
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.focus_mode = Control.FOCUS_NONE
	add_child(_painel)
	_rotulo = UiHelpers.novo_rotulo_botao("", TAMANHO_TEXTO)
	_painel.add_child(_rotulo)
	_icone = UiHelpers.novo_icone_botao(_painel, ICONE)
	_aplicar_rect()


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Posiciona o botao: x centrado na largura visivel, y de 360x640 deslocado por safe.position.y.
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_rect = MenuLayout.slot_ranking(visible_size, safe)
	if _painel != null:
		_aplicar_rect()


# Retangulo do botao e da area de toque.
func rect_botao() -> Rect2:
	return _rect


func tem_foco() -> bool:
	return _foco


# Texto exibido (com o marcador `> ` quando o foco esta no botao).
func texto() -> String:
	return _rotulo.text


func esta_pressionado() -> bool:
	return _pressed


# Define o foco do teclado/joypad no botao.
func focar(valor: bool) -> void:
	_foco = valor
	_atualizar_visual()


# Tira o botao de cena do menu: oculta e zera foco e toque em curso.
func ocultar() -> void:
	cancelar()
	_foco = false
	visible = false
	_atualizar_visual()


func mostrar() -> void:
	visible = true


# Processa um evento; devolve true se pertence ao botao (consumido). Oculto ignora tudo.
func tratar_evento(event: InputEvent) -> bool:
	if not visible:
		return false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		return _ponteiro(t.index, t.pressed, t.position)
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _dedo:
			return false
		if not _rect.has_point(d.position):
			cancelar()
		return true
	if event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if m.device == InputEvent.DEVICE_ID_EMULATION or m.button_index != MOUSE_BUTTON_LEFT:
			return false
		return _ponteiro(UiHelpers.DEDO_MOUSE, m.pressed, m.position)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Cancela o toque em curso (saida do retangulo, tela aberta, partida iniciada).
func cancelar() -> void:
	_dedo = -1
	if _pressed:
		_pressed = false
		_atualizar_visual()


func _tratar_acao(event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).echo:
		return false
	# Sem foco o botao ignora tudo: o foco chega pelo `ui_down` do Opcoes.
	if not _foco:
		return false
	# A seta para cima e `ui_up` e `jump` ao mesmo tempo: trata antes da guarda de `jump`.
	if event.is_action_pressed("ui_up"):
		UiSfx.focus()
		focar(false)
		foco_voltou.emit()
		foco_por_tecla.emit()
		return true
	# Espaco e `jump` e `ui_accept` ao mesmo tempo: com foco no botao ele inicia a partida (Stage).
	if event.is_action("jump"):
		return false
	if event.is_action_pressed("ui_accept"):
		UiSfx.click()
		acionado.emit()
		return true
	return false


func _ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	if pressionado:
		if not _rect.has_point(pos):
			return false
		_dedo = dedo
		_pressed = true
		_atualizar_visual()
		return true
	if dedo != _dedo:
		return false
	var dentro := _rect.has_point(pos)
	cancelar()
	if dentro:
		UiSfx.click()
		acionado.emit()
	return true


func _aplicar_rect() -> void:
	_painel.position = _rect.position
	_painel.size = _rect.size
	_moldura.position = _rect.position
	_moldura.size = _rect.size
	_atualizar_visual()


func _atualizar_visual() -> void:
	if _painel == null:
		return
	var estado := "apertado" if _pressed else "normal"
	_painel.add_theme_stylebox_override("panel", UiHelpers.estilo_botao(estado))
	_moldura.visible = _foco
	_rotulo.text = ("> " if _foco else "") + TEXTO
	UiHelpers.atualizar_grupo_icone(_rotulo, _icone, _rect.size, estado)
	UiHelpers.animar_pressao(_rotulo, estado)
