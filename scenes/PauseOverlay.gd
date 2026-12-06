class_name PauseOverlay
extends CanvasLayer

# Overlay de pausa no layout de `pausa.yaml` (f751 T4): veu COR_VEU (#052018 a 0.7), placa 296 px de largura que se
# fecha no conteudo (396 com os 4 botoes), titulo "Pausado" (estilo `titulo_placa`), Continuar na peca `cta` 248x72 e
# Opcoes/Reiniciar/Sair na peca `botao` 248x52 com os icones engrenagem/reiniciar/casa. O que destroi (Reiniciar, Sair)
# vem depois de um vao maior (28 px) e os demais espacos sao de 16 px. Botao oculto (`permite_sair`,
# `permite_reiniciar`) nao ocupa lugar, foco, toque nem aciona, e a placa encolhe. Rotulo com `rotulo_sobe` em repouso e
# `rotulo_desce` no apertado (`UiHelpers.animar_pressao`). Montado por codigo; a Stage o instancia e injeta o layout
# (`aplicar_layout`). `process_mode = ALWAYS`: recebe entrada com a arvore pausada. Todo toque e consumido; toque no
# fundo nao retoma; cada botao aciona ao soltar com o dedo dentro do retangulo (9.3, 7.3). Esc/P (acao `pause`) =
# Continuar. O foco por teclado percorre os botoes visiveis na ordem do enum (igual ao baseline).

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

const COR_FUNDO: Color = UiHelpers.COR_VEU

# Medidas em px logicos (`pausa.yaml`): a altura da placa deriva dos botoes visiveis
# (topo + titulo + espaco + botoes e vaos + base: 396 com 4, 316 com 3, 236 com 2)
const PLACA_LARGURA: float = 296.0
const PLACA_TOPO: float = 16.0
const PLACA_BASE: float = 24.0
const PLACA_BASE_ENCOLHIDA: float = 12.0
const TITULO_ALTURA: float = 56.0
const TITULO_ESPACO: float = 12.0
const CONTINUAR_ALTURA: float = 72.0
const BOTAO_ALTURA: float = 52.0
const BOTAO_LARGURA: float = 248.0
const BOTAO_ESPACO: float = 16.0
const VAO_DESTRUTIVO: float = 28.0
const ICONE_MARGEM: float = 16.0
const LARGURA: float = 360.0
const TAMANHO_TITULO: int = 54
const TAMANHO_CONTINUAR: int = UiHelpers.TAMANHO_BOTAO
const TAMANHO_OPCOES: int = UiHelpers.TAMANHO_TEXTO
# Acima do botao de pausa (7.4)
const CAMADA: int = 10

const TEXTO_TITULO: String = "Pausado"
const TEXTOS: Array[String] = ["Continuar", "Reiniciar", "Opções", "Sair"]
const TODOS: Array[int] = [Botao.CONTINUAR, Botao.REINICIAR, Botao.OPCOES, Botao.SAIR]
# Ordem na tela (de cima para baixo) e do foco por teclado; o enum fica como indice dos arrays
const ORDEM: Array[int] = [Botao.CONTINUAR, Botao.OPCOES, Botao.REINICIAR, Botao.SAIR]
# Peca do kit de cada botao (indexado pelo enum) e icone (vazio = sem icone)
const PECAS: Array[String] = ["cta", "botao", "botao", "botao"]
const ICONES: Array[String] = ["", "reiniciar", "engrenagem", "casa"]

var _fundo: ColorRect
# Raiz do conteudo (tudo menos o veu): `entra_tela` desloca e `sai_tela` apaga so ela (f751 T7)
var _raiz: Control
# Tweens da entrada/saida em curso; abrir/fechar os mata e devolve a raiz ao repouso antes de iniciar o seguinte
var _tweens: Array[Tween] = []
var _painel: Panel
# Placa do ultimo layout (envolve titulo e botoes)
var _conteudo: Rect2 = Rect2()
var _titulo: Label
var _paineis: Array[Panel] = []
var _rotulos: Array[Label] = []
var _icones: Array[TextureRect] = []
var _molduras: Array[Panel] = []
var _rects: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
# f527 T6: Sair visivel so quando a regra do modo permite (a Stage injeta ao abrir o overlay); o mesmo flag
# arbitra a acao: botao oculto nao recebe foco, toque nem clique.
var permite_sair: bool = false
# f665 T2: idem para Reiniciar (nasce oculto; a Stage injeta `regra.permite_reiniciar_pela_pausa()`)
var permite_reiniciar: bool = false
# Ultimo layout recebido: refeito quando `permite_sair` muda sem resize (a placa muda de altura)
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
	# Conteudo (placa, titulo, botoes) numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_painel = Panel.new()
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.focus_mode = Control.FOCUS_NONE
	_painel.add_theme_stylebox_override("panel", UiHelpers.estilo_painel())
	_raiz.add_child(_painel)
	_titulo = _novo_titulo()
	_raiz.add_child(_titulo)
	for b in TODOS:
		var peca: String = PECAS[b]
		var moldura := Panel.new()
		moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.focus_mode = Control.FOCUS_NONE
		moldura.add_theme_stylebox_override("panel", UiHelpers.kit().estilo_peca(peca, "foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		var painel := Panel.new()
		painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		painel.focus_mode = Control.FOCUS_NONE
		painel.add_theme_stylebox_override("panel", UiHelpers.kit().estilo_peca(peca, "normal"))
		_raiz.add_child(painel)
		_paineis.append(painel)
		var tamanho := TAMANHO_CONTINUAR if b == Botao.CONTINUAR else TAMANHO_OPCOES
		var rotulo := UiHelpers.novo_rotulo_botao(TEXTOS[b], tamanho)
		painel.add_child(rotulo)
		UiHelpers.repouso_com_sobe(rotulo, peca)
		_rotulos.append(rotulo)
		_icones.append(_novo_icone(painel, ICONES[b]))
	_atualizar_visual()


# Titulo no estilo `titulo_placa` do kit (cor escura sobre a placa), sem contorno.
func _novo_titulo() -> Label:
	var l := UiHelpers.novo_label(TEXTO_TITULO, TAMANHO_TITULO, 0)
	var ls := UiHelpers.kit().label_settings("titulo_placa")
	l.label_settings = ls
	l.add_theme_color_override("font_color", ls.font_color)
	return l


# Icone do kit dentro do painel do botao (nulo para botao sem icone); acompanha o rotulo ao apertar.
func _novo_icone(painel: Panel, nome: String) -> TextureRect:
	if nome == "":
		return null
	var icone := TextureRect.new()
	var texturas := UiHelpers.kit().icone_texturas(nome)
	icone.texture = texturas[0] if not texturas.is_empty() else null
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.focus_mode = Control.FOCUS_NONE
	icone.stretch_mode = TextureRect.STRETCH_KEEP
	var dados := UiHelpers.kit().icone(nome)
	icone.size = Vector2(float(dados.get("largura", 0)), float(dados.get("altura", 0)))
	painel.add_child(icone)
	return icone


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


# Posiciona fundo, placa, titulo e botoes a partir do tamanho visivel e da safe area (coordenadas logicas).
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
	var x0 := s_left + (LARGURA - s_left - s_right - PLACA_LARGURA) / 2.0
	var xb := x0 + (PLACA_LARGURA - BOTAO_LARGURA) / 2.0
	var y := y0 + PLACA_TOPO + TITULO_ALTURA + TITULO_ESPACO
	var anterior := -1
	for b in ORDEM:
		if not _visivel(b):
			_rects[b] = Rect2()
			continue
		if anterior != -1:
			y += _vao_antes(b)
		var h := _altura_botao(b)
		_rects[b] = Rect2(xb, y, BOTAO_LARGURA, h)
		y += h
		anterior = b
	_conteudo = Rect2(x0, y0, PLACA_LARGURA, altura)
	if _fundo == null:
		return
	_painel.position = _conteudo.position
	_painel.size = _conteudo.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, visible_size.y)
	_titulo.position = Vector2(x0, y0 + PLACA_TOPO)
	_titulo.size = Vector2(PLACA_LARGURA, TITULO_ALTURA)
	for b in TODOS:
		var r: Rect2 = _rects[b]
		_paineis[b].position = r.position
		_paineis[b].size = r.size
		# A moldura de foco desenha a folga do kit alem do retangulo (expand margin do estilo)
		_molduras[b].position = r.position
		_molduras[b].size = r.size
		_rotulos[b].size = r.size
	_atualizar_visual()


# Retangulo da placa atras do bloco (titulo + botoes).
func rect_painel() -> Rect2:
	return Rect2(_painel.position, _painel.size)


# Retangulo da placa do ultimo layout (= `rect_painel`: a placa fecha no conteudo).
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
	_parar_tweens()
	visible = true
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f751 T7); o consumo de toque vale desde o 1o frame (`_aberto`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)


# Fecha na hora (entrada, foco e toque param) e deixa o conteudo apagar em `sai_tela.ms`; so depois some.
# `imediato` = some na hora, sem a saida (a Stage o usa quando outra tela toma o lugar: Opcoes pela pausa).
func fechar(imediato: bool = false) -> void:
	var estava_visivel := visible
	_aberto = false
	_toques.clear()
	_pressionado = -1
	_parar_tweens()
	if not estava_visivel:
		return
	if imediato:
		_terminar_saida()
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
	if _aberto:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


# f527 T6 (D5): Sair visivel so quando a regra do modo permite (a Stage injeta `regra.permite_sair_pela_pausa()`).
# Reaplica o ultimo layout: com Sair a placa cresce e o conjunto fica centrado igual.
func definir_permite_sair(valor: bool) -> void:
	permite_sair = valor
	# Sair oculto nao pode ficar com o foco (alcancavel com o overlay aberto)
	_refazer_apos_visibilidade()


# f665 T2: Reiniciar visivel so quando a regra do modo permite (a Stage injeta `regra.permite_reiniciar_pela_pausa()`).
func definir_permite_reiniciar(valor: bool) -> void:
	permite_reiniciar = valor
	_refazer_apos_visibilidade()


# Foco que cairia num botao oculto volta a Continuar; a placa refaz o layout (muda de altura) e o visual.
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
	for b in TODOS:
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
	for b in TODOS:
		var visivel: bool = _visivel(b)
		_paineis[b].visible = visivel
		_rotulos[b].visible = visivel
		if not visivel:
			_molduras[b].visible = false
			continue
		var peca: String = PECAS[b]
		var estado := "apertado" if _pressionado == b else "normal"
		_paineis[b].add_theme_stylebox_override("panel", UiHelpers.kit().estilo_peca(peca, estado))
		_molduras[b].visible = _foco == b
		_rotulos[b].text = ("> " if _foco == b else "") + TEXTOS[b]
		UiHelpers.animar_pressao(_rotulos[b], estado, peca)
		var icone: TextureRect = _icones[b]
		if icone != null:
			icone.visible = true
			UiHelpers.animar_pressao(icone, estado, peca, _repouso_icone(b))


# Posicao do icone em repouso dentro do painel do botao: margem a esquerda, centrado na vertical e com o mesmo
# `rotulo_sobe` do rotulo.
func _repouso_icone(b: int) -> Vector2:
	var icone: TextureRect = _icones[b]
	var r: Rect2 = _rects[b]
	var sobe := float(UiHelpers.kit().rotulo_sobe(PECAS[b]))
	return Vector2(ICONE_MARGEM, (r.size.y - icone.size.y) / 2.0 - sobe)


# Altura da placa, derivada dos botoes visiveis: 396 com 4, 316 com 3, 236 com 2
func _altura_bloco() -> float:
	var h := PLACA_TOPO + TITULO_ALTURA + TITULO_ESPACO + _base_placa()
	var anterior := -1
	for b in ORDEM:
		if not _visivel(b):
			continue
		if anterior != -1:
			h += _vao_antes(b)
		h += _altura_botao(b)
		anterior = b
	return h


# Vao entre o botao anterior (visivel) e `b`: 28 antes do primeiro destrutivo, 16 entre os demais. Continuar e Opcoes
# vem antes de qualquer destrutivo; o vao vale para o primeiro destrutivo visivel e se repete so em 16.
func _vao_antes(b: int) -> float:
	if _e_destrutivo(b) and not _destrutivo_antes(b):
		return VAO_DESTRUTIVO
	return BOTAO_ESPACO


func _e_destrutivo(b: int) -> bool:
	return b == Botao.REINICIAR or b == Botao.SAIR


# Ha botao destrutivo visivel acima de `b` na tela.
func _destrutivo_antes(b: int) -> bool:
	for outro in ORDEM:
		if outro == b:
			return false
		if _e_destrutivo(outro) and _visivel(outro):
			return true
	return false


# Margem abaixo do ultimo botao: 24 com os dois destrutivos; com algum oculto a placa encolhe 80 por botao oculto
# (396, 316, 236), o que deixa 12 de margem.
func _base_placa() -> float:
	return PLACA_BASE if (permite_sair and permite_reiniciar) else PLACA_BASE_ENCOLHIDA


func _altura_botao(b: int) -> float:
	return CONTINUAR_ALTURA if b == Botao.CONTINUAR else BOTAO_ALTURA


func _visivel(b: int) -> bool:
	if b == Botao.REINICIAR:
		return permite_reiniciar
	if b == Botao.SAIR:
		return permite_sair
	return b == Botao.CONTINUAR or b == Botao.OPCOES


# Proximo botao visivel a partir do foco, na ordem da tela e em ciclo (`passo` 1 = ui_down, -1 = ui_up); nunca para
# num oculto
func _foco_vizinho(passo: int) -> int:
	var n := Botao.size()
	var f := _foco
	for i in n:
		f = (f + passo + n) % n
		if _visivel(f):
			return f
	return Botao.CONTINUAR
