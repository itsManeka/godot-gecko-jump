class_name ModosScreen
extends CanvasLayer

# Tela Modos (carrossel) no layout de `modos.yaml` da esteira (f751 T3): veu #052018 a 85% sobre a partida, titulo, setas
# (peca `botao` 48x48 com o icone `seta_esq`/`seta_dir`), placa 136x136 com a imagem 128x128 do modo por id, nome, descricao
# inteira (ate LINHAS_DESC_MAX linhas, sem corte), N marcas de paginacao (`icone-marca` 20x20, quadro 1 na atual) e o OK
# (peca `cta` 200x72). O yaml ancora tudo no centro vertical da tela (`ancora: meio`): o bloco e centrado na altura util.
# Montada por codigo; a Stage a instancia e injeta o layout (`aplicar_layout`). O modo exibido ja e o selecionado: OK so
# fecha (sinal `fechado` com o modo). Troca por seta ou por arrasto horizontal >= LIMIAR_ARRASTO iniciado na faixa do
# carrossel (sinal `modo_mudou`). Todo toque/clique com a tela aberta e consumido (nao vaza ao Play). So abre com o jogo
# nao iniciado.

# Emitido quando o modo exibido muda (nao emite no ciclo de lista de 1).
signal modo_mudou(modo: GameMode)
# Emitido por OK e pela acao `pause`, com o modo exibido.
signal fechado(modo: GameMode)

# Veu do yaml (`veu #052018 opacidade 0.85`); o veu de 70% de UiHelpers e das outras telas.
const COR_FUNDO: Color = Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.85)
const CAMADA: int = 11

# Medidas em px logicos do yaml. Y e relativo ao centro vertical do bloco (`ancora: meio`), X e absoluto em 360 de largura.
const LARGURA: float = 360.0
const TITULO_X: float = 80.0
const TITULO_Y: float = -248.0
const TITULO_LARGURA: float = 200.0
const TITULO_ALTURA: float = 48.0
const PLACA_X: float = 112.0
const PLACA_Y: float = -176.0
const PLACA_LADO: float = 136.0
const IMAGEM_LADO: float = 128.0
const IMAGEM_X: float = 116.0
const SETA_LADO: float = 48.0
const SETA_Y: float = -132.0
const SETA_ESQ_X: float = 8.0
const SETA_DIR_X: float = 304.0
const TEXTO_X: float = 8.0
const TEXTO_LARGURA: float = 344.0
const NOME_Y: float = -28.0
const NOME_ALTURA: float = 44.0
const DESC_Y: float = 24.0
# Teto de linhas da descricao: a altura reservada e LINHAS_DESC_MAX * altura da linha da fonte real, sem clip_text
const LINHAS_DESC_MAX: int = 3
# Marcas (yaml y=128, com o teto de 3 linhas de descricao): so descem se o teto de linhas deixar de caber ate y=128
const MARCA_Y_MIN: float = 128.0
const MARCA_LADO: float = 20.0
const DESC_FOLGA_MARCA: float = 8.0
# OK (yaml y=176): desce o necessario para ficar a MARCA_FOLGA_OK das marcas
const OK_X: float = 80.0
const OK_Y_MIN: float = 176.0
const OK_LARGURA: float = 200.0
const OK_ALTURA: float = 72.0
const MARCA_FOLGA_OK: float = 8.0
# Faixa do carrossel onde o arrasto vale (entre as setas, da placa ao fim da descricao) e deslocamento horizontal
# minimo que troca o modo
const FAIXA_X: float = 72.0
const FAIXA_LARGURA: float = 216.0
const LIMIAR_ARRASTO: float = 32.0

const TEXTO_TITULO: String = "Modos"
const TEXTO_OK: String = "OK"

enum Alvo { FUNDO, SETA_ESQ, SETA_DIR, OK, FAIXA }

var _fundo: ColorRect
# Raiz do conteudo (tudo menos o veu): `entra_tela` desloca e `sai_tela` apaga so ela (f751 T7)
var _raiz: Control
# Tweens da entrada/saida em curso; abrir/fechar os mata e devolve a raiz ao repouso antes de iniciar o seguinte
var _tweens: Array[Tween] = []
var _placa: Panel
var _titulo: Label
var _imagem_tex: TextureRect
var _seta_esq: Panel
var _seta_dir: Panel
var _ok: Panel
var _nome_lbl: Label
var _desc_lbl: Label
var _marcas_nos: Array[TextureRect] = []
var _rect_titulo: Rect2 = Rect2()
var _rect_placa: Rect2 = Rect2()
var _rect_imagem: Rect2 = Rect2()
var _rect_seta_esq: Rect2 = Rect2()
var _rect_seta_dir: Rect2 = Rect2()
var _rect_nome: Rect2 = Rect2()
var _rect_descricao: Rect2 = Rect2()
var _rect_ok: Rect2 = Rect2()
var _rect_faixa: Rect2 = Rect2()
var _marcas: Array[Rect2] = []
var _tamanho: Vector2 = Vector2(LARGURA, 640.0)
# Centro vertical do bloco (o `meio` do yaml)
var _yc: float = 0.0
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
	return maxf(MARCA_Y_MIN, DESC_Y + altura_descricao() + DESC_FOLGA_MARCA)


static func _ok_y() -> float:
	return maxf(OK_Y_MIN, _marca_y() + MARCA_LADO + MARCA_FOLGA_OK)


# Altura do conteudo (do topo do titulo ao fim do OK).
static func altura_conteudo() -> float:
	return _ok_y() + OK_ALTURA - TITULO_Y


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
	# Conteudo numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado (f751 T7)
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_titulo = _novo_texto(TEXTO_TITULO, "titulo")
	_raiz.add_child(_titulo)
	_seta_esq = _novo_botao_icone("seta_esq")
	_seta_dir = _novo_botao_icone("seta_dir")
	# Placa 136x136 atras da imagem do modo (peca `placa`, 9-slice do kit)
	_placa = _novo_panel(UiHelpers.estilo_painel())
	_raiz.add_child(_placa)
	# Ilustracao do modo por id (`GameModes.imagem`): Nearest, 1:1 (128x128 = escala 1x); sem arquivo (modo de teste) a
	# textura fica nula e a placa aparece vazia
	_imagem_tex = TextureRect.new()
	_imagem_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagem_tex.focus_mode = Control.FOCUS_NONE
	_imagem_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_imagem_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagem_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_raiz.add_child(_imagem_tex)
	_nome_lbl = _novo_texto("", "titulo")
	_raiz.add_child(_nome_lbl)
	_desc_lbl = _novo_texto("", "texto")
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.clip_text = false
	# Teto de linhas: texto que passaria dele nunca invade as marcas e o OK (nenhum modo real chega la)
	_desc_lbl.max_lines_visible = LINHAS_DESC_MAX
	(_desc_lbl.label_settings as LabelSettings).line_spacing = 0.0
	_raiz.add_child(_desc_lbl)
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


# Posiciona o bloco centrado na altura util da safe area (coordenadas logicas); o centro do bloco arredondado ao pixel.
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	_yc = roundf(s_top + (util - altura_conteudo()) / 2.0) - TITULO_Y
	_rect_titulo = Rect2(TITULO_X, _yc + TITULO_Y, TITULO_LARGURA, TITULO_ALTURA)
	_rect_placa = Rect2(PLACA_X, _yc + PLACA_Y, PLACA_LADO, PLACA_LADO)
	_rect_imagem = Rect2(IMAGEM_X, _yc + PLACA_Y + (PLACA_LADO - IMAGEM_LADO) / 2.0, IMAGEM_LADO, IMAGEM_LADO)
	_rect_seta_esq = Rect2(SETA_ESQ_X, _yc + SETA_Y, SETA_LADO, SETA_LADO)
	_rect_seta_dir = Rect2(SETA_DIR_X, _yc + SETA_Y, SETA_LADO, SETA_LADO)
	_rect_nome = Rect2(TEXTO_X, _yc + NOME_Y, TEXTO_LARGURA, NOME_ALTURA)
	_rect_descricao = Rect2(TEXTO_X, _yc + DESC_Y, TEXTO_LARGURA, altura_descricao())
	_rect_ok = Rect2(OK_X, _yc + _ok_y(), OK_LARGURA, OK_ALTURA)
	_rect_faixa = Rect2(FAIXA_X, _yc + PLACA_Y, FAIXA_LARGURA, DESC_Y + altura_descricao() - PLACA_Y)
	_calcular_marcas()
	_posicionar()


func rect_titulo() -> Rect2:
	return _rect_titulo


# Placa (peca `placa`) 136x136 atras da imagem do modo.
func rect_placa() -> Rect2:
	return _rect_placa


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


# Retangulos das N marcas do indicador (20x20 cada; a do modo exibido usa o quadro 1 do icone `marca`).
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
	_parar_tweens()
	visible = true
	_posicionar()
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f751 T7); o consumo de toque vale desde o 1o frame (`_aberta`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)
	return true


# Fecha na hora (toque e teclado param) e deixa o conteudo apagar em `sai_tela.ms`; so depois some.
func fechar() -> void:
	var estava_visivel := visible
	_aberta = false
	_toques.clear()
	_pressionado = Alvo.FUNDO
	_parar_tweens()
	if not estava_visivel:
		return
	_tweens = UiHelpers.tela_sai(_raiz, _fundo)
	if _tweens.is_empty():
		_terminar_saida()
	else:
		_tweens[0].finished.connect(_terminar_saida)


func _parar_tweens() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	UiHelpers.tela_repouso(_raiz, _fundo)


func _terminar_saida() -> void:
	if _aberta:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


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


# Marcas centradas na largura: N = tamanho da lista, todas 20x20 (a atual so troca de quadro no icone).
func _calcular_marcas() -> void:
	_marcas.clear()
	var n := _modos.size()
	if n == 0:
		return
	var x := floorf((LARGURA - float(n) * MARCA_LADO) / 2.0)
	for i in n:
		_marcas.append(Rect2(x, _yc + _marca_y(), MARCA_LADO, MARCA_LADO))
		x += MARCA_LADO


func _posicionar() -> void:
	if _fundo == null:
		return
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_placa.position = _rect_placa.position
	_placa.size = _rect_placa.size
	_imagem_tex.position = _rect_imagem.position
	_imagem_tex.size = _rect_imagem.size
	_colocar_botao(_seta_esq, _rect_seta_esq)
	_colocar_botao(_seta_dir, _rect_seta_dir)
	_colocar_botao(_ok, _rect_ok)
	_nome_lbl.position = _rect_nome.position
	_nome_lbl.size = _rect_nome.size
	_desc_lbl.position = _rect_descricao.position
	_desc_lbl.size = _rect_descricao.size
	for no in _marcas_nos:
		_raiz.remove_child(no)
		no.queue_free()
	_marcas_nos.clear()
	var quadros := UiHelpers.kit().icone_texturas("marca")
	for i in _marcas.size():
		var marca := TextureRect.new()
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marca.focus_mode = Control.FOCUS_NONE
		marca.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		marca.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		marca.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		# Quadro 1 = marca atual; quadro 0 = as demais (icone `marca`, 2 quadros)
		var quadro := 1 if i == _indice else 0
		if quadro < quadros.size():
			marca.texture = quadros[quadro]
		marca.position = _marcas[i].position
		marca.size = _marcas[i].size
		_raiz.add_child(marca)
		_marcas_nos.append(marca)


func _atualizar_visual() -> void:
	if _nome_lbl == null:
		return
	var modo := modo_exibido()
	_nome_lbl.text = modo.nome
	_desc_lbl.text = modo.descricao
	_imagem_tex.texture = GameModes.imagem(modo)
	_estilizar_botao(_seta_esq, _pressionado == Alvo.SETA_ESQ, "botao")
	_estilizar_botao(_seta_dir, _pressionado == Alvo.SETA_DIR, "botao")
	_estilizar_botao(_ok, _pressionado == Alvo.OK, "cta")


# Texto do kit (estilo do `ui.json`: `titulo` ou `texto`): fonte, cor, contorno e sombra do LabelSettings.
func _novo_texto(texto: String, estilo: String) -> Label:
	var l := UiHelpers.novo_label(texto, UiHelpers.kit().tamanho_fonte(estilo), 0, HORIZONTAL_ALIGNMENT_CENTER)
	l.label_settings = UiHelpers.kit().label_settings(estilo)
	return l


# OK: peca `cta` do kit com o rotulo `rotulo_cta`; a pele troca em `_estilizar_botao`.
func _novo_botao(texto: String) -> Panel:
	var painel := _novo_panel(UiHelpers.estilo_cta())
	_raiz.add_child(painel)
	var rotulo := UiHelpers.novo_rotulo_botao(texto, UiHelpers.kit().tamanho_fonte("rotulo_cta"), HORIZONTAL_ALIGNMENT_CENTER)
	painel.add_child(rotulo)
	return painel


# Seta: peca `botao` do kit com o icone do kit centrado (sem texto); o icone faz o papel do rotulo no `animar_pressao`.
func _novo_botao_icone(icone: String) -> Panel:
	var painel := _novo_panel(UiHelpers.estilo_botao())
	_raiz.add_child(painel)
	var tex := TextureRect.new()
	tex.name = "Icone"
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.focus_mode = Control.FOCUS_NONE
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var texturas := UiHelpers.kit().icone_texturas(icone)
	if not texturas.is_empty():
		tex.texture = texturas[0]
	painel.add_child(tex)
	return painel


func _colocar_botao(painel: Panel, r: Rect2) -> void:
	painel.position = r.position
	painel.size = r.size
	(painel.get_child(0) as Control).size = r.size


# Setas (48x48, peca `botao`) e OK (200x72, peca `cta`). Apertado = pele `apertado` e conteudo `rotulo_desce` px abaixo.
func _estilizar_botao(painel: Panel, pressionado: bool, peca: String) -> void:
	var estado := "apertado" if pressionado else "normal"
	var estilo := UiHelpers.estilo_cta(estado) if peca == "cta" else UiHelpers.estilo_botao(estado)
	painel.add_theme_stylebox_override("panel", estilo)
	UiHelpers.animar_pressao(painel.get_child(0) as Control, estado, peca)


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
