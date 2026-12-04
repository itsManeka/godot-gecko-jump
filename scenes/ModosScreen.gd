class_name ModosScreen
extends CanvasLayer

# Tela Modos (carrossel) no kit de UI (f561 T1): fundo escuro, painel 9-slice do kit, titulo, imagem 128x128 do modo (slot
# neutro ate a f561 T7), setas (base do botao de pausa), nome, descricao inteira (ate LINHAS_DESC_MAX linhas, sem corte),
# indicador de N marcas e botao OK (pele do botao do kit), centrados na altura util. Montada por codigo; a Stage a
# instancia e injeta o layout (`aplicar_layout`). O modo exibido ja e o selecionado: OK so fecha (sinal `fechado` com o
# modo). Troca por seta ou por arrasto horizontal >= LIMIAR_ARRASTO iniciado na faixa do carrossel (sinal `modo_mudou`).
# Todo toque/clique com a tela aberta e consumido (nao vaza ao Play). So abre com o jogo nao iniciado.

# Emitido quando o modo exibido muda (nao emite no ciclo de lista de 1).
signal modo_mudou(modo: GameMode)
# Emitido por OK e pela acao `pause`, com o modo exibido.
signal fechado(modo: GameMode)

const COR_FUNDO: Color = UiHelpers.COR_FUNDO_TELA
const COR_MARCA: Color = Color(1.0, 1.0, 1.0, 1.0)
const CAMADA: int = 11

# Medidas em px logicos, relativas ao topo do conteudo (o titulo); o painel envolve o conteudo com as margens do kit.
const LARGURA: float = 360.0
const CONTEUDO_X: float = 24.0
const CONTEUDO_LARGURA: float = 312.0
const TITULO_ALTURA: float = 60.0
const IMAGEM_Y: float = 64.0
const IMAGEM_LADO: float = 128.0
const IMAGEM_X: float = 116.0
const SETA_LADO: float = 48.0
const SETA_Y: float = 104.0
const NOME_Y: float = 200.0
const NOME_ALTURA: float = 34.0
const DESC_Y: float = 238.0
# Teto de linhas da descricao: a altura reservada e LINHAS_DESC_MAX * altura da linha da fonte real, sem clip_text
const LINHAS_DESC_MAX: int = 4
const DESC_FOLGA_MARCA: float = 12.0
const MARCA_ALTURA: float = 8.0
const MARCA_LARGURA: float = 8.0
const MARCA_ATUAL_LARGURA: float = 16.0
const MARCA_ESPACO: float = 8.0
const MARCA_FOLGA_OK: float = 16.0
const OK_X: float = 68.0
const OK_LARGURA: float = 224.0
const OK_ALTURA: float = 56.0
# Faixa do carrossel onde o arrasto vale (entre as setas, da imagem ao fim da descricao) e deslocamento horizontal
# minimo que troca o modo
const FAIXA_X: float = 72.0
const FAIXA_LARGURA: float = 216.0
const LIMIAR_ARRASTO: float = 32.0

const TEXTO_TITULO: String = "Modos"
const TEXTO_OK: String = "OK"

enum Alvo { FUNDO, SETA_ESQ, SETA_DIR, OK, FAIXA }

var _fundo: ColorRect
var _painel: Panel
var _titulo: Label
var _imagem: Panel
var _imagem_tex: TextureRect
var _seta_esq: Panel
var _seta_dir: Panel
var _ok: Panel
var _nome_lbl: Label
var _desc_lbl: Label
var _marcas_nos: Array[ColorRect] = []
var _rect_painel: Rect2 = Rect2()
var _rect_titulo: Rect2 = Rect2()
var _rect_imagem: Rect2 = Rect2()
var _rect_seta_esq: Rect2 = Rect2()
var _rect_seta_dir: Rect2 = Rect2()
var _rect_nome: Rect2 = Rect2()
var _rect_descricao: Rect2 = Rect2()
var _rect_ok: Rect2 = Rect2()
var _rect_faixa: Rect2 = Rect2()
var _marcas: Array[Rect2] = []
var _tamanho: Vector2 = Vector2(LARGURA, 640.0)
var _y0: float = 0.0
var _modos: Array[GameMode] = []
var _indice: int = 0
var _aberta: bool = false
# dedo -> {"alvo": Alvo, "x0": float, "trocou": bool}
var _toques: Dictionary = {}
var _pressionado: int = Alvo.FUNDO


# Altura de uma linha da descricao na fonte real (a mesma que o Label usa, sem espacamento extra entre linhas).
static func altura_linha_descricao() -> float:
	return ceilf(UiHelpers.FONTE.get_height(UiHelpers.TAMANHO_TEXTO))


# Altura reservada da descricao: o teto de linhas, fixo para o OK nao andar de um modo para outro.
static func altura_descricao() -> float:
	return float(LINHAS_DESC_MAX) * altura_linha_descricao()


static func _marca_y() -> float:
	return DESC_Y + altura_descricao() + DESC_FOLGA_MARCA


static func _ok_y() -> float:
	return _marca_y() + MARCA_ALTURA + MARCA_FOLGA_OK


# Altura do conteudo (do topo do titulo ao fim do OK); o painel soma as margens do kit.
static func altura_conteudo() -> float:
	return _ok_y() + OK_ALTURA


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	aplicar_layout(Vector2(LARGURA, 640.0), Rect2(0.0, 0.0, LARGURA, 640.0))


func _ready() -> void:
	layer = CAMADA
	visible = false
	_fundo = ColorRect.new()
	_fundo.color = COR_FUNDO
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.focus_mode = Control.FOCUS_NONE
	add_child(_fundo)
	_painel = _novo_panel(UiHelpers.estilo_painel())
	add_child(_painel)
	_titulo = UiHelpers.novo_label(TEXTO_TITULO, UiHelpers.TAMANHO_TITULO, 4, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_titulo)
	# Slot neutro 128x128 do kit (pele `desligado` do botao) ate as ilustracoes entrarem (T7)
	_imagem = _novo_panel(UiHelpers.estilo_botao("desligado"))
	add_child(_imagem)
	# Ilustracao do modo (T7): Nearest, 1:1 (128x128 = escala 1x); sem arquivo (modo de teste) a textura fica nula e o slot aparece
	_imagem_tex = TextureRect.new()
	_imagem_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagem_tex.focus_mode = Control.FOCUS_NONE
	_imagem_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagem_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagem_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_imagem.add_child(_imagem_tex)
	_seta_esq = _novo_botao("<")
	_seta_dir = _novo_botao(">")
	_nome_lbl = UiHelpers.novo_label("", UiHelpers.TAMANHO_TEXTO, 2, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_nome_lbl)
	_desc_lbl = UiHelpers.novo_label("", UiHelpers.TAMANHO_TEXTO, 2, HORIZONTAL_ALIGNMENT_CENTER)
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.clip_text = false
	# Teto de linhas: texto que passaria dele nunca invade as marcas e o OK (nenhum modo real chega la)
	_desc_lbl.max_lines_visible = LINHAS_DESC_MAX
	_desc_lbl.add_theme_constant_override("line_spacing", 0)
	add_child(_desc_lbl)
	_ok = _novo_botao(TEXTO_OK)
	_posicionar()
	_atualizar_visual()


func _input(event: InputEvent) -> void:
	# O OK pode recarregar a Stage e tirar este no da arvore: guarda o viewport antes de tratar o evento e ignora o
	# evento tardio entregue depois da saida.
	if not is_inside_tree():
		return
	var vp := get_viewport()
	if tratar_evento(event) and vp != null:
		vp.set_input_as_handled()


# Processa um evento; devolve true se foi consumido (tela aberta consome todo toque/clique).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberta:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		_tratar_ponteiro(toque.index, toque.pressed, toque.position)
		return true
	if event is InputEventScreenDrag:
		var arrasto := event as InputEventScreenDrag
		_arrastar(arrasto.index, arrasto.position)
		return true
	if event is InputEventMouseButton:
		var botao := event as InputEventMouseButton
		if botao.device == InputEvent.DEVICE_ID_EMULATION or botao.button_index != MOUSE_BUTTON_LEFT:
			return false
		_tratar_ponteiro(UiHelpers.DEDO_MOUSE, botao.pressed, botao.position)
		return true
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		if mov.device == InputEvent.DEVICE_ID_EMULATION or not _toques.has(UiHelpers.DEDO_MOUSE):
			return false
		_arrastar(UiHelpers.DEDO_MOUSE, mov.position)
		return true
	if event is InputEventKey:
		return _tratar_tecla(event as InputEventKey)
	return false


# Posiciona o painel a partir do tamanho visivel e da safe area (coordenadas logicas); y0 arredondado ao pixel.
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	var altura_painel := altura_conteudo() + UiHelpers.PAINEL_TOPO + UiHelpers.PAINEL_BASE
	# O painel e simetrico (topo = base); o -1 mantem o conteudo onde estava (geometria atual das telas, Q4)
	_y0 = roundf(s_top + (util - altura_painel) / 2.0 + UiHelpers.PAINEL_TOPO) - 1.0
	_rect_painel = UiHelpers.rect_painel(Rect2(CONTEUDO_X, _y0, CONTEUDO_LARGURA, altura_conteudo()))
	_rect_titulo = Rect2(0.0, _y0, LARGURA, TITULO_ALTURA)
	_rect_imagem = Rect2(IMAGEM_X, _y0 + IMAGEM_Y, IMAGEM_LADO, IMAGEM_LADO)
	_rect_seta_esq = Rect2(CONTEUDO_X, _y0 + SETA_Y, SETA_LADO, SETA_LADO)
	_rect_seta_dir = Rect2(CONTEUDO_X + CONTEUDO_LARGURA - SETA_LADO, _y0 + SETA_Y, SETA_LADO, SETA_LADO)
	_rect_nome = Rect2(0.0, _y0 + NOME_Y, LARGURA, NOME_ALTURA)
	_rect_descricao = Rect2(CONTEUDO_X, _y0 + DESC_Y, CONTEUDO_LARGURA, altura_descricao())
	_rect_ok = Rect2(OK_X, _y0 + _ok_y(), OK_LARGURA, OK_ALTURA)
	_rect_faixa = Rect2(FAIXA_X, _y0 + IMAGEM_Y, FAIXA_LARGURA, DESC_Y + altura_descricao() - IMAGEM_Y)
	_calcular_marcas()
	_posicionar()


# Painel 9-slice do kit que envolve o conteudo (fonte unica: UiHelpers.rect_painel).
func rect_painel() -> Rect2:
	return _rect_painel


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_imagem() -> Rect2:
	return _rect_imagem


func rect_seta_esq() -> Rect2:
	return _rect_seta_esq


func rect_seta_dir() -> Rect2:
	return _rect_seta_dir


func rect_nome() -> Rect2:
	return _rect_nome


func rect_descricao() -> Rect2:
	return _rect_descricao


func rect_ok() -> Rect2:
	return _rect_ok


# Faixa onde um arrasto horizontal troca o modo.
func rect_faixa_arrasto() -> Rect2:
	return _rect_faixa


# Retangulos das N marcas do indicador (a do modo exibido tem 16x8, as demais 8x8).
func rect_marcas() -> Array[Rect2]:
	return _marcas


# Rotulo da descricao do modo exibido (so existe depois do _ready); os testes medem linhas e corte nele.
func rotulo_descricao() -> Label:
	return _desc_lbl


# TextureRect da ilustracao do modo exibido (so existe depois do _ready); os testes leem textura e filtro nele.
func imagem_modo() -> TextureRect:
	return _imagem_tex


func modo_exibido() -> GameMode:
	if _modos.is_empty():
		return GameModes.padrao()
	return _modos[_indice]


func esta_aberta() -> bool:
	return _aberta


# Abre com `atual` exibido; `modos` vazio = lista do registro (com o modo de teste so com a flag de debug).
# Recusada (false) com a partida iniciada.
func abrir(atual: GameMode, modos: Array[GameMode] = []) -> bool:
	if Global.is_iniciado():
		return false
	_modos = modos if not modos.is_empty() else GameModes.lista(Global.modos_teste_habilitado)
	_indice = _indice_de(atual)
	_aberta = true
	_toques.clear()
	_pressionado = Alvo.FUNDO
	_calcular_marcas()
	visible = true
	_posicionar()
	_atualizar_visual()
	return true


func fechar() -> void:
	_aberta = false
	_toques.clear()
	_pressionado = Alvo.FUNDO
	visible = false


func _indice_de(modo: GameMode) -> int:
	for i in _modos.size():
		if _modos[i].id == modo.id:
			return i
	return 0


func _trocar(passo: int) -> void:
	if _modos.is_empty():
		return
	var antes := modo_exibido()
	var depois := GameModes.proximo(antes, _modos) if passo > 0 else GameModes.anterior(antes, _modos)
	_indice = _indice_de(depois)
	_calcular_marcas()
	_posicionar()
	_atualizar_visual()
	if depois.id != antes.id:
		modo_mudou.emit(depois)


func _tratar_tecla(key: InputEventKey) -> bool:
	if key.echo:
		return false
	if key.is_action_pressed("ui_left"):
		_focus_se_troca()
		_trocar(-1)
		return true
	if key.is_action_pressed("ui_right"):
		_focus_se_troca()
		_trocar(1)
		return true
	if key.is_action_pressed("ui_accept") or key.is_action_pressed("pause"):
		fechado.emit(modo_exibido())
		return true
	return false


# Cue de foco da troca por teclado (f562 T35): so com mais de 1 modo na lista
func _focus_se_troca() -> void:
	if _modos.size() > 1:
		UiSfx.focus()


func _alvo_em(pos: Vector2) -> int:
	if _rect_ok.has_point(pos):
		return Alvo.OK
	if _rect_seta_esq.has_point(pos):
		return Alvo.SETA_ESQ
	if _rect_seta_dir.has_point(pos):
		return Alvo.SETA_DIR
	if _rect_faixa.has_point(pos):
		return Alvo.FAIXA
	return Alvo.FUNDO


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> void:
	if pressionado:
		var alvo := _alvo_em(pos)
		_toques[dedo] = {"alvo": alvo, "x0": pos.x, "trocou": false}
		_pressionado = alvo
		_atualizar_visual()
		return
	var toque: Dictionary = _toques.get(dedo, {})
	_toques.erase(dedo)
	_pressionado = Alvo.FUNDO
	_atualizar_visual()
	if toque.is_empty():
		return
	var alvo: int = toque["alvo"]
	if alvo == Alvo.FAIXA:
		_verificar_arrasto(toque, pos)
	elif alvo == Alvo.SETA_ESQ and _rect_seta_esq.has_point(pos):
		UiSfx.click()
		_trocar(-1)
	elif alvo == Alvo.SETA_DIR and _rect_seta_dir.has_point(pos):
		UiSfx.click()
		_trocar(1)
	elif alvo == Alvo.OK and _rect_ok.has_point(pos):
		# f562 T7: OK toca o `ui_back` na Stage (`_fechar_modos`)
		fechado.emit(modo_exibido())


func _arrastar(dedo: int, pos: Vector2) -> void:
	var toque: Dictionary = _toques.get(dedo, {})
	if toque.is_empty() or int(toque["alvo"]) != Alvo.FAIXA:
		return
	_verificar_arrasto(toque, pos)


# Um gesto troca uma vez: deslocamento horizontal >= limiar; arrastar para a esquerda avanca, para a direita volta.
func _verificar_arrasto(toque: Dictionary, pos: Vector2) -> void:
	if bool(toque["trocou"]):
		return
	var dx := pos.x - float(toque["x0"])
	if absf(dx) < LIMIAR_ARRASTO:
		return
	toque["trocou"] = true
	UiSfx.click()
	_trocar(1 if dx < 0.0 else -1)


# Marcas centradas na largura: N = tamanho da lista, a atual 16x8 e as demais 8x8.
func _calcular_marcas() -> void:
	_marcas.clear()
	var n := _modos.size()
	if n == 0:
		return
	var total := MARCA_ATUAL_LARGURA + float(n - 1) * (MARCA_LARGURA + MARCA_ESPACO)
	var x := floorf((LARGURA - total) / 2.0)
	for i in n:
		var largura := MARCA_ATUAL_LARGURA if i == _indice else MARCA_LARGURA
		_marcas.append(Rect2(x, _y0 + _marca_y(), largura, MARCA_ALTURA))
		x += largura + MARCA_ESPACO


func _posicionar() -> void:
	if _fundo == null:
		return
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_imagem.position = _rect_imagem.position
	_imagem.size = _rect_imagem.size
	_imagem_tex.position = Vector2.ZERO
	_imagem_tex.size = _rect_imagem.size
	_colocar_botao(_seta_esq, _rect_seta_esq)
	_colocar_botao(_seta_dir, _rect_seta_dir)
	_colocar_botao(_ok, _rect_ok)
	_nome_lbl.position = _rect_nome.position
	_nome_lbl.size = _rect_nome.size
	_desc_lbl.position = _rect_descricao.position
	_desc_lbl.size = _rect_descricao.size
	for no in _marcas_nos:
		no.queue_free()
	_marcas_nos.clear()
	for r in _marcas:
		var marca := ColorRect.new()
		marca.color = COR_MARCA
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marca.focus_mode = Control.FOCUS_NONE
		marca.position = r.position
		marca.size = r.size
		add_child(marca)
		_marcas_nos.append(marca)


func _atualizar_visual() -> void:
	if _nome_lbl == null:
		return
	var modo := modo_exibido()
	_nome_lbl.text = modo.nome
	_desc_lbl.text = modo.descricao
	_imagem_tex.texture = GameModes.imagem(modo)
	_estilizar_botao(_seta_esq, _pressionado == Alvo.SETA_ESQ, true)
	_estilizar_botao(_seta_dir, _pressionado == Alvo.SETA_DIR, true)
	_estilizar_botao(_ok, _pressionado == Alvo.OK, false)


# Botao do kit: base + rotulo escuro do kit (`novo_rotulo_botao`); a pele troca em `_estilizar_botao`.
func _novo_botao(texto: String) -> Panel:
	var painel := _novo_panel(UiHelpers.estilo_botao())
	add_child(painel)
	var rotulo := UiHelpers.novo_rotulo_botao(texto, UiHelpers.TAMANHO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	painel.add_child(rotulo)
	return painel


func _colocar_botao(painel: Panel, r: Rect2) -> void:
	painel.position = r.position
	painel.size = r.size
	(painel.get_child(0) as Label).size = r.size


# Setas (48x48) e OK usam a peca `botao` do kit (a base circular da pausa tem rotulo claro ilegivel; a T5 poe o icone da
# seta). Apertado = pele `apertado` e rotulo `rotulo_desce` px abaixo.
func _estilizar_botao(painel: Panel, pressionado: bool, _e_seta: bool) -> void:
	var estado := "apertado" if pressionado else "normal"
	painel.add_theme_stylebox_override("panel", UiHelpers.estilo_botao(estado))
	(painel.get_child(0) as Label).position = UiHelpers.deslocamento_rotulo(estado)


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
