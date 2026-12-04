class_name TutorialCard
extends CanvasLayer

# Card do tutorial da 1a partida (handoff 12): fundo preto a 60%, titulo, botao Pular, regra de cor, amostras
# "igual"/"diferente", legenda das 4 cores e a linha de controle. Montado por codigo; a Stage o instancia, injeta o
# layout (`aplicar_layout`) e abre com `abrir(variante, modo)`.
# Modo PARTIDA: nao modal; so o botao Pular recebe toque (aciona ao soltar dentro, 7.3); o resto atravessa
# (`tratar_evento` devolve false) e o botao nao entra na cadeia de foco. Quem fecha o card e a Stage (`fechar`).
# Modo REABERTURA (12.5): modal, consome todo toque; o botao vira "Voltar", com foco inicial (`>`); `ui_accept` aciona
# e Esc/P (acao `pause`) tambem. process_mode ALWAYS: recebe entrada com a arvore pausada.

# Emitido ao soltar o dedo dentro do botao no modo PARTIDA.
signal pular
# Emitido quando o fade termina e o card fica oculto.
signal fechado
# Emitido por Voltar, `ui_accept` e acao `pause` no modo REABERTURA.
signal voltar

enum Variante { TOQUE, TECLADO }
enum Modo { PARTIDA, REABERTURA }

const COR_FUNDO: Color = UiHelpers.COR_FUNDO_OVERLAY
# Entre a dica (0) e o botao de pausa (2) na partida; acima de Opcoes (11) na reabertura
const CAMADA_PARTIDA: int = 1
const CAMADA_REABERTURA: int = 12
# Fade-out ao fechar: proposta provisoria (handoff 12.1)
const FADE_S: float = 0.3

# Medidas em px logicos (handoff 12.2/12.3); `y` sem o `s_top`
const FUNDO: Rect2 = Rect2(16.0, 76.0, 328.0, 344.0)
const BOTAO: Rect2 = Rect2(216.0, 88.0, 112.0, 48.0)
const TITULO: Rect2 = Rect2(32.0, 88.0, 180.0, 48.0)
const LARGURA_CONTEUDO: float = 296.0
const CONTEUDO_X: float = 32.0
const LINHA_ALTURA: float = 34.0
const REGRA_Y: float = 144.0
const AMOSTRAS_Y: float = 214.0
const LEGENDA_Y: float = 344.0
const CONTROLE_Y: float = 474.0
# `CONTROLE_Y` do card original (1a linha de controle sem o miolo de arte); o fundo cresce a diferenca
const CONTROLE_Y_BASE: float = 374.0
const CELULA_LARGURA: float = 148.0
const CELULAS_X: Array[float] = [32.0, 180.0]
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const CONTORNO_TEXTO: int = 2
# Mini-sprites em escala 1x (f561 T9): gecko = 1 frame da folha (64x64), plataforma = peca final 96x40
const GECKO_TAMANHO: Vector2 = Vector2(64.0, 64.0)
const GECKO_REGIAO: Rect2 = Rect2(0.0, 0.0, 64.0, 64.0)
const GECKO_ARQUIVO: String = "res://assets/gecko-amarelo.png"
const PLATAFORMA_TAMANHO: Vector2 = Vector2(96.0, 40.0)
# Linha de uma amostra (gecko 64 + folga) e de uma linha da legenda (plataforma 40 + nome 24)
const AMOSTRA_ALTURA: float = 64.0
const LEGENDA_ALTURA: float = 64.0
const LEGENDA_NOME_ALTURA: float = 24.0

const TEXTO_TITULO: String = "Como jogar"
const TEXTO_PULAR: String = "Pular"
const TEXTO_VOLTAR: String = "Voltar"
const TEXTO_REGRA: Array[String] = ["Pise na cor dele.", "Pouso troca a cor."]
# Linhas de controle do toque por modo (coerentes com a dica da TouchHint); cada linha cabe em 296 px.
# Sem a 1a linha: ela e sempre `TouchMode.rotulo(modo)` ("Toque: <nome>"), montada em `linhas_controle_toque`.
const TEXTO_CONTROLE_TOQUE_A: Array[String] = ["Arraste anda, flick pula", "Sensibilidade: Opcoes"]
const TEXTO_CONTROLE_TOQUE_B: Array[String] = ["Esquerda segura: anda", "Direita toca: pula"]
# Indice = TouchMode.Modo (resto das linhas, depois do rotulo)
const TEXTO_CONTROLE_TOQUE_POR_MODO: Array[Array] = [TEXTO_CONTROLE_TOQUE_A, TEXTO_CONTROLE_TOQUE_B]
const LINHAS_CONTROLE_MAX: int = 3
const TEXTO_CONTROLE_TECLADO: String = "Setas e espaco"
const NOMES_LEGENDA: Array[String] = ["amarelo", "verde", "azul", "vermelho"]
const INDICE_AMARELO: int = 0
const INDICE_AZUL: int = 2

var _raiz: Control
# Fundo de tela cheia (#000000 a 60%, handoff 9.2) so na reabertura: cobre a partida congelada e o botao de pausa
var _tela: ColorRect
var _fundo: Panel
var _botao_painel: Panel
var _botao_rotulo: Label
var _moldura: Panel
var _controle: Label
var _controles_extra: Array[Label] = []
var _n_linhas: int = 1
var _variante: int = Variante.TOQUE
var _modo: int = Modo.PARTIDA
var _s_top: float = 0.0
var _tamanho_tela: Vector2 = Vector2(360.0, 640.0)
var _aberto: bool = false
# index do dedo que comecou o toque dentro do botao
var _toques: Dictionary = {}
var _pressionado: bool = false
var _fade: Tween = null


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	layer = CAMADA_PARTIDA
	visible = false
	_tela = ColorRect.new()
	_tela.name = "Tela"
	_tela.color = COR_FUNDO
	_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tela.focus_mode = Control.FOCUS_NONE
	_tela.visible = false
	_tela.size = _tamanho_tela
	add_child(_tela)
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	# Painel 9-slice do kit (f561 T8); ocupa exatamente `rect_fundo()`
	_fundo = _novo_panel("Fundo", UiHelpers.estilo_painel())
	_fundo.position = FUNDO.position
	_fundo.size = FUNDO.size
	_raiz.add_child(_fundo)
	_texto("Titulo", TEXTO_TITULO, TITULO, HORIZONTAL_ALIGNMENT_LEFT)
	_montar_botao()
	for i in TEXTO_REGRA.size():
		_texto(
			"Regra%d" % i,
			TEXTO_REGRA[i],
			Rect2(CONTEUDO_X, REGRA_Y + LINHA_ALTURA * i, LARGURA_CONTEUDO, LINHA_ALTURA),
			HORIZONTAL_ALIGNMENT_LEFT
		)
	_montar_amostra(0, "=", "igual", INDICE_AMARELO)
	_montar_amostra(1, "X", "diferente", INDICE_AZUL)
	for i in NOMES_LEGENDA.size():
		_montar_legenda(i)
	_controle = _texto(
		"Controle", "", Rect2(CONTEUDO_X, CONTROLE_Y, LARGURA_CONTEUDO, LINHA_ALTURA), HORIZONTAL_ALIGNMENT_LEFT
	)
	for i in range(1, LINHAS_CONTROLE_MAX):
		_controles_extra.append(
			_texto(
				"Controle%d" % i,
				"",
				Rect2(CONTEUDO_X, CONTROLE_Y + LINHA_ALTURA * i, LARGURA_CONTEUDO, LINHA_ALTURA),
				HORIZONTAL_ALIGNMENT_LEFT
			)
		)
	_atualizar_textos()
	_atualizar_botao()


func _input(event: InputEvent) -> void:
	# `voltar`/`pular` podem tirar este no da arvore: guarda o viewport antes e ignora evento tardio apos a saida.
	if not is_inside_tree():
		return
	var vp := get_viewport()
	if tratar_evento(event) and vp != null:
		vp.set_input_as_handled()


# Largura (px) de um texto na fonte e tamanho do card.
static func largura_texto(texto: String) -> float:
	return UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO).x


# Processa um evento; devolve true se foi consumido. Partida: so o toque que comeca no botao (e o que se segue dele);
# reabertura: todo toque e as acoes de Voltar.
func tratar_evento(event: InputEvent) -> bool:
	if not _aberto:
		return false
	# Partida com a arvore pausada: o overlay de pausa e quem recebe o toque
	if _modo == Modo.PARTIDA and is_inside_tree() and get_tree().paused:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		return _tratar_ponteiro(toque.index, toque.pressed, toque.position)
	if event is InputEventScreenDrag:
		var arrasto := event as InputEventScreenDrag
		return _arrastar(arrasto.index, arrasto.position)
	if event is InputEventMouseButton:
		var clique := event as InputEventMouseButton
		if clique.device == InputEvent.DEVICE_ID_EMULATION or clique.button_index != MOUSE_BUTTON_LEFT:
			return false
		return _tratar_ponteiro(UiHelpers.DEDO_MOUSE, clique.pressed, clique.position)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		if mov.device == InputEvent.DEVICE_ID_EMULATION:
			return false
		return _arrastar(UiHelpers.DEDO_MOUSE, mov.position)
	if _modo == Modo.REABERTURA and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction):
		return _tratar_acao(event)
	return false


# Posiciona o card a partir do tamanho visivel e da safe area (coordenadas logicas); so `s_top` desloca o card.
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_s_top = safe.position.y
	_tamanho_tela = visible_size
	if _tela != null:
		_tela.size = visible_size
	if _raiz != null:
		_raiz.position = Vector2(0.0, _s_top)


# Abre o card na variante (toque x teclado) e no modo dados; a reabertura sobe de camada e ganha o foco em Voltar.
func abrir(variante: int, modo: int = Modo.PARTIDA) -> void:
	_cancelar_fade()
	_variante = variante
	_modo = modo
	_aberto = true
	_toques.clear()
	_pressionado = false
	layer = CAMADA_REABERTURA if modo == Modo.REABERTURA else CAMADA_PARTIDA
	if _raiz != null:
		_raiz.modulate.a = 1.0
	if _tela != null:
		_tela.visible = modo == Modo.REABERTURA
	visible = true
	_atualizar_textos()
	_atualizar_botao()


# Fecha com fade de 0.3 s e emite `fechado` ao terminar; `imediato` oculta no mesmo frame.
func fechar(imediato: bool = false) -> void:
	if not _aberto:
		return
	_aberto = false
	_toques.clear()
	_pressionado = false
	_atualizar_botao()
	if imediato or not is_inside_tree() or _raiz == null:
		_ocultar()
		return
	_cancelar_fade()
	_fade = create_tween()
	_fade.tween_property(_raiz, "modulate:a", 0.0, FADE_S)
	_fade.tween_callback(_ocultar)


# Retangulo do botao Pular/Voltar (coordenadas logicas, com `s_top`).
func rect_pular() -> Rect2:
	return Rect2(BOTAO.position + Vector2(0.0, _s_top), BOTAO.size)


# Retangulo do fundo do card (coordenadas logicas, com `s_top`).
func rect_fundo() -> Rect2:
	return Rect2(FUNDO.position + Vector2(0.0, _s_top), _tamanho_fundo())


# O fundo cresce uma linha de altura por linha de controle alem da 1a.
func _tamanho_fundo() -> Vector2:
	return FUNDO.size + Vector2(0.0, (CONTROLE_Y - CONTROLE_Y_BASE) + LINHA_ALTURA * (_n_linhas - 1))


func esta_aberto() -> bool:
	return _aberto


# Fundo de tela cheia visivel (so na reabertura aberta).
func tela_visivel() -> bool:
	return visible and _tela != null and _tela.visible


# Variante em uso (enum Variante).
func variante() -> int:
	return _variante


# Modo em uso (enum Modo).
func modo() -> int:
	return _modo


func _cancelar_fade() -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = null


func _ocultar() -> void:
	_fade = null
	visible = false
	fechado.emit()


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	var modal := _modo == Modo.REABERTURA
	var dentro := rect_pular().has_point(pos)
	if pressionado:
		if dentro:
			_toques[dedo] = true
			_pressionado = true
			_atualizar_botao()
			return true
		return modal
	var comecou := _toques.has(dedo)
	_toques.erase(dedo)
	_pressionado = not _toques.is_empty()
	_atualizar_botao()
	if comecou and dentro:
		_acionar()
	return comecou or modal


# Dedo que comecou no botao e saiu dele solta o visual de pressionado; o toque so aciona ao soltar dentro.
func _arrastar(dedo: int, pos: Vector2) -> bool:
	if not _toques.has(dedo):
		return false
	var dentro := rect_pular().has_point(pos)
	if dentro != _pressionado:
		_pressionado = dentro
		_atualizar_botao()
	return true


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null and key.echo:
		return false
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_accept"):
		voltar.emit()
		return true
	return false


func _acionar() -> void:
	if _modo == Modo.REABERTURA:
		# f562 T7: Voltar toca o `ui_back` na Stage (`_fechar_tutorial_revisao`)
		voltar.emit()
	else:
		UiSfx.click()
		pular.emit()


func _atualizar_textos() -> void:
	if _controle == null:
		return
	var linhas: Array[String] = (
		[TEXTO_CONTROLE_TECLADO] as Array[String] if _variante == Variante.TECLADO else linhas_controle_toque(Global.get_touch_mode())
	)
	_n_linhas = linhas.size()
	_controle.text = linhas[0]
	for i in _controles_extra.size():
		var l := _controles_extra[i]
		l.text = linhas[i + 1] if i + 1 < linhas.size() else ""
		l.visible = i + 1 < linhas.size()
	if _fundo != null:
		_fundo.size = _tamanho_fundo()


# Linhas de controle no toque para o modo dado (fora da faixa, vale o padrao): 1a = TouchMode.rotulo, depois o resto.
static func linhas_controle_toque(modo: int) -> Array[String]:
	var out: Array[String] = [TouchMode.rotulo(modo)]
	out.append_array(TEXTO_CONTROLE_TOQUE_POR_MODO[TouchMode.de_valor(modo)])
	return out


# Texto de controle no toque para o modo dado, linhas separadas por quebra.
static func texto_controle_toque(modo: int) -> String:
	return "\n".join(linhas_controle_toque(modo))


func _atualizar_botao() -> void:
	if _botao_painel == null:
		return
	var reabertura := _modo == Modo.REABERTURA
	_moldura.visible = reabertura
	var estado := "apertado" if _pressionado else "normal"
	_botao_painel.add_theme_stylebox_override("panel", UiHelpers.estilo_botao(estado))
	_botao_rotulo.text = ("> " + TEXTO_VOLTAR) if reabertura else TEXTO_PULAR
	_botao_rotulo.position = UiHelpers.deslocamento_rotulo(estado)


func _montar_botao() -> void:
	# Moldura de foco do kit (mesmo corpo do botao; o anel desenha na folga do kit alem do retangulo)
	_moldura = _novo_panel("Moldura", UiHelpers.estilo_botao("foco"))
	_moldura.position = BOTAO.position
	_moldura.size = BOTAO.size
	_raiz.add_child(_moldura)
	_botao_painel = _novo_panel("Pular", UiHelpers.estilo_botao())
	_botao_painel.position = BOTAO.position
	_botao_painel.size = BOTAO.size
	_raiz.add_child(_botao_painel)
	_botao_rotulo = UiHelpers.novo_rotulo_botao(TEXTO_PULAR, TAMANHO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	_botao_rotulo.size = BOTAO.size
	_botao_painel.add_child(_botao_rotulo)


# Imagem da peca final da plataforma da cor `indice` (ordem de NOMES_LEGENDA); a marca da cor vem pintada nela.
static func _textura_plataforma(indice: int) -> Texture2D:
	return load("res://assets/plataforma-%s.png" % NOMES_LEGENDA[indice]) as Texture2D


# Frame de repouso do gecko amarelo (celula 64x64 da folha) em escala 1x.
static func _textura_gecko() -> Texture2D:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(GECKO_ARQUIVO) as Texture2D
	atlas.region = GECKO_REGIAO
	return atlas


# Linha de amostra de 296 px: gecko 64x64, marca (20 de largura), plataforma 96x40 e rotulo, em escala 1x (f561 T9).
func _montar_amostra(i: int, marca: String, rotulo: String, indice_plataforma: int) -> void:
	var cx: float = CONTEUDO_X
	var y: float = AMOSTRAS_Y + AMOSTRA_ALTURA * i
	_novo_textura("Amostra%dGecko" % i, _textura_gecko(), Vector2(cx, y), GECKO_TAMANHO)
	_texto("Amostra%dMarca" % i, marca, Rect2(cx + 68.0, y + 14.0, 20.0, 36.0), HORIZONTAL_ALIGNMENT_CENTER)
	_novo_textura("Amostra%dPlataforma" % i, _textura_plataforma(indice_plataforma), Vector2(cx + 92.0, y + 12.0), PLATAFORMA_TAMANHO)
	_texto("Amostra%dRotulo" % i, rotulo, Rect2(cx + 192.0, y + 15.0, 96.0, LINHA_ALTURA), HORIZONTAL_ALIGNMENT_LEFT)


# Legenda 2 colunas x 2 linhas: a plataforma 96x40 da cor (marca propria) e o nome por escrito embaixo.
func _montar_legenda(i: int) -> void:
	var cx: float = CELULAS_X[i % 2]
	var cy: float = LEGENDA_Y + LEGENDA_ALTURA * floori(i / 2.0)
	_novo_textura("Legenda%dQuadro" % i, _textura_plataforma(i), Vector2(cx, cy), PLATAFORMA_TAMANHO)
	_texto("Legenda%dNome" % i, NOMES_LEGENDA[i], Rect2(cx, cy + 40.0, CELULA_LARGURA, LEGENDA_NOME_ALTURA), HORIZONTAL_ALIGNMENT_LEFT)


# Imagem fixa na escala 1x: tamanho minimo = tamanho (nunca 9-slice nem escala).
func _novo_textura(nome: String, textura: Texture2D, pos: Vector2, tamanho: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.name = nome
	r.texture = textura
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = tamanho
	r.position = pos
	r.size = tamanho
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.focus_mode = Control.FOCUS_NONE
	_raiz.add_child(r)
	return r


func _texto(nome: String, texto: String, r: Rect2, alinhamento: HorizontalAlignment) -> Label:
	var l := UiHelpers.novo_label(texto, TAMANHO_TEXTO, CONTORNO_TEXTO, alinhamento)
	l.name = nome
	# Sem clip o Label cresce ate o minimo da fonte e a caixa passa da medida do handoff
	l.clip_text = true
	l.position = r.position
	l.size = r.size
	_raiz.add_child(l)
	return l


func _novo_panel(nome: String, estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.name = nome
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
