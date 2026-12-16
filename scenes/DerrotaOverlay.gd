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
# Botao de conta do recorde retido (`definir_precisa_conta`): quem integra roteia pelo codigo do bloqueio
signal conta_pedida

# ENTRAR so existe com o recorde retido por falta de conta e fica acima de Jogar de novo na tela (ORDEM_VISUAL); os
# valores antigos nao mudam
enum Botao { JOGAR_DE_NOVO, VER_RANKING, MENU, ENTRAR }

const COR_FUNDO: Color = UiHelpers.COR_VEU

# Layout de `derrota.yaml` (f752 T4), em px logicos. Offsets relativos ao topo da placa; a placa fica centrada na vertical
# da safe area (640: y=92; 800: y=172) e na horizontal da largura util. Faixas largas (titulo, rotulo, numero, resumo) =
# 344 px (x=8 em 360); botoes = 312 px (x=24).
const LARGURA: float = 360.0
const PLACA_LARGURA: float = 336.0
const FAIXA_LARGURA: float = 344.0
const BOTAO_LARGURA: float = 312.0
const PLACA_MARGEM_BASE: float = 20.0
const TITULO_Y: float = 16.0
const TITULO_ALTURA: float = 48.0
const ROTULO_PONTOS_Y: float = 72.0
const ROTULO_PONTOS_ALTURA: float = 24.0
const NUMERO_Y: float = 96.0
const NUMERO_ALTURA: float = 64.0
const RESUMO_Y: float = 166.0
const RESUMO_LINHA_ALTURA: float = 28.0
const RESUMO_LINHAS: int = 2
const BOTOES_Y: float = 236.0
# Vao depois do CTA (16) e entre os botoes comuns (8)
const VAO_CTA: float = 16.0
const VAO_BOTAO: float = 8.0
const CTA_ALTURA: float = float(UiHelpers.CTA_TAMANHO.y)
const BOTAO_ALTURA: float = float(UiHelpers.BOTAO_TAMANHO.y)
# Icones `recorde` (quadro 2 do kit) nos lados do numero: 56x56, x=48 e x=256 numa placa de 360 de largura util
const ICONE_RECORDE: String = "recorde"
const ICONE_RECORDE_QUADRO: int = 2
const ICONE_RECORDE_LADO: float = 56.0
const ICONE_RECORDE_X_ESQ: float = 48.0
const ICONE_RECORDE_X_DIR: float = 256.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
# Acima do PauseOverlay (10) e abaixo das telas (12-14); nunca coexiste com outro overlay
const CAMADA: int = 11

const TEXTO_TITULO: String = "Fim de jogo"
const TEXTO_PONTOS: String = "Pontos"
const TEXTOS: Array[String] = ["Jogar de novo", "Ver ranking", "Menu", "Entrar ou criar conta"]
const ICONES: Array[String] = ["", "trofeu", "casa", ""]
const TODOS: Array[int] = [Botao.JOGAR_DE_NOVO, Botao.VER_RANKING, Botao.MENU, Botao.ENTRAR]
# De cima para baixo na tela (e na ordem do foco por teclado)
const ORDEM_VISUAL: Array[int] = [Botao.ENTRAR, Botao.JOGAR_DE_NOVO, Botao.VER_RANKING, Botao.MENU]
# Recorde retido por falta de conta (`derrota_conta.yaml`): o botao de conta ocupa o lugar da 2a linha do resumo (y=198, 48 de
# altura), Jogar de novo desce para 256 e Ver ranking/Menu viram botoes de 48 com vao de 8 (336 e 392), na mesma placa de 456.
const CONTA_BOTOES_Y: float = 198.0
const CONTA_BOTAO_ALTURA: float = 48.0
const CONTA_VAO_ENTRAR: float = 10.0
const CONTA_PLACA_MARGEM_BASE: float = 16.0

var _fundo: ColorRect
var _raiz: Control
var _tweens: Array[Tween] = []
# Pop do numero (`pop` do movimento) em curso e a posicao de repouso do numero no layout (ao que o pop sempre volta)
var _pop_tween: Tween = null
var _numero_repouso: Vector2 = Vector2.ZERO
var _painel: Panel
var _titulo: Label
var _pontos: Label
var _numero: Label
var _linhas: Array[Label] = []
var _icones_recorde: Array[TextureRect] = []
var _recorde_novo: bool = false
var _paineis: Array[Panel] = []
var _rotulos: Array[Label] = []
var _icones: Array[TextureRect] = []
var _molduras: Array[Panel] = []
var _rects: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _rect_titulo: Rect2 = Rect2()
var _rect_rotulo_pontos: Rect2 = Rect2()
var _rect_pontos: Rect2 = Rect2()
var _rect_resumo: Rect2 = Rect2()
var _conteudo: Rect2 = Rect2()
# Injetado pela Stage (`regra.permite_reiniciar_pela_pausa()`); o mesmo flag arbitra foco, toque e acao
var permite_jogar_de_novo: bool = false
# Dialogo/tela de conta aberto por cima: o overlay nao trata nem consome entrada (o toque no campo precisa chegar ao `LineEdit`)
var entrada_suspensa: bool = false
# Recorde retido por falta de conta: mostra o botao de conta (`definir_precisa_conta`)
var _precisa_conta: bool = false
var _texto_entrar: String = TEXTOS[Botao.ENTRAR]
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
	# Conteudo numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_painel = Panel.new()
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.focus_mode = Control.FOCUS_NONE
	_painel.add_theme_stylebox_override("panel", UiHelpers.estilo_painel())
	_raiz.add_child(_painel)
	_titulo = UiHelpers.novo_label_placa(TEXTO_TITULO, "titulo_placa")
	_raiz.add_child(_titulo)
	_pontos = UiHelpers.novo_label_placa(TEXTO_PONTOS, "placa_sec")
	_raiz.add_child(_pontos)
	_numero = UiHelpers.novo_label_placa("0", "numero_placa")
	_raiz.add_child(_numero)
	for i in RESUMO_LINHAS:
		var linha := UiHelpers.novo_label_placa("", "placa" if i == 0 else "placa_sec")
		_raiz.add_child(linha)
		_linhas.append(linha)
	var quadros := UiHelpers.kit().icone_texturas(ICONE_RECORDE)
	for i in 2:
		var icone := TextureRect.new()
		icone.texture = quadros[ICONE_RECORDE_QUADRO] if quadros.size() > ICONE_RECORDE_QUADRO else null
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icone.focus_mode = Control.FOCUS_NONE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.size = Vector2(ICONE_RECORDE_LADO, ICONE_RECORDE_LADO)
		icone.visible = _recorde_novo
		_raiz.add_child(icone)
		_icones_recorde.append(icone)
	for b in TODOS:
		var moldura := Panel.new()
		moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		moldura.focus_mode = Control.FOCUS_NONE
		moldura.add_theme_stylebox_override("panel", _estilo(b, "foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		var painel := Panel.new()
		painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		painel.focus_mode = Control.FOCUS_NONE
		painel.add_theme_stylebox_override("panel", _estilo(b, "normal"))
		_raiz.add_child(painel)
		_paineis.append(painel)
		var rotulo := UiHelpers.novo_rotulo_botao(
			TEXTOS[b],
			TAMANHO_TEXTO,
			HORIZONTAL_ALIGNMENT_CENTER,
			"rotulo_cta" if b == Botao.JOGAR_DE_NOVO else "rotulo"
		)
		painel.add_child(rotulo)
		_rotulos.append(rotulo)
		_icones.append(UiHelpers.novo_icone_botao(painel, ICONES[b]))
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
	if not _aberto or entrada_suspensa:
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
	var altura := _altura_placa()
	var s_top := safe.position.y
	var s_left := safe.position.x
	var s_bottom := visible_size.y - safe.end.y
	var s_right := visible_size.x - safe.end.x
	var util := visible_size.y - s_top - s_bottom
	var y0 := s_top + floorf((util - altura) / 2.0)
	var cx := s_left + (LARGURA - s_left - s_right) / 2.0
	var x_placa := cx - PLACA_LARGURA / 2.0
	var x_faixa := cx - FAIXA_LARGURA / 2.0
	var x_botao := cx - BOTAO_LARGURA / 2.0
	_conteudo = Rect2(x_placa, y0, PLACA_LARGURA, altura)
	_rect_titulo = Rect2(x_faixa, y0 + TITULO_Y, FAIXA_LARGURA, TITULO_ALTURA)
	_rect_rotulo_pontos = Rect2(x_faixa, y0 + ROTULO_PONTOS_Y, FAIXA_LARGURA, ROTULO_PONTOS_ALTURA)
	_rect_pontos = Rect2(x_faixa, y0 + NUMERO_Y, FAIXA_LARGURA, NUMERO_ALTURA)
	_rect_resumo = Rect2(x_faixa, y0 + RESUMO_Y, FAIXA_LARGURA, RESUMO_LINHA_ALTURA * RESUMO_LINHAS)
	var y := y0 + _y_botoes()
	for b in ORDEM_VISUAL:
		if _visivel(b):
			var h := _altura_botao(b)
			_rects[b] = Rect2(x_botao, y, BOTAO_LARGURA, h)
			y += h + _vao_depois(b)
		else:
			_rects[b] = Rect2()
	if _fundo == null:
		return
	_painel.position = _conteudo.position
	_painel.size = _conteudo.size
	_fundo.position = Vector2.ZERO
	_fundo.size = visible_size
	_centrar(_titulo, _rect_titulo)
	_centrar(_pontos, _rect_rotulo_pontos)
	_parar_pop()
	_centrar(_numero, _rect_pontos)
	_numero_repouso = _numero.position
	for i in RESUMO_LINHAS:
		_centrar(_linhas[i], rect_resumo_linha(i))
	# Icones de recorde: centrados na vertical no numero, x relativo ao centro (48 e 256 numa largura de 360)
	var y_icone := _rect_pontos.get_center().y - ICONE_RECORDE_LADO / 2.0
	var x_icones: Array[float] = [ICONE_RECORDE_X_ESQ, ICONE_RECORDE_X_DIR]
	for i in _icones_recorde.size():
		_icones_recorde[i].position = Vector2(cx - LARGURA / 2.0 + x_icones[i], y_icone)
		_icones_recorde[i].size = Vector2(ICONE_RECORDE_LADO, ICONE_RECORDE_LADO)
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


## Retangulo do numero de pontos (contrato do `recorde` da f748: `Stage._disparar_recorde` le o centro). Coordenadas da
## CanvasLayer; os 2 icones de recorde ficam fora dele.
func rect_pontos() -> Rect2:
	return _rect_pontos


# Retangulo do rotulo "Pontos" (acima do numero)
func rect_rotulo_pontos() -> Rect2:
	return _rect_rotulo_pontos


# Retangulo do icone de recorde `i` (0 = esquerdo, 1 = direito); existe mesmo oculto
func rect_icone_recorde(i: int) -> Rect2:
	return Rect2(_icones_recorde[i].position, _icones_recorde[i].size) if i >= 0 and i < _icones_recorde.size() else Rect2()


# Os 2 icones de recorde estao visiveis (so com recorde novo)
func icones_recorde_visiveis() -> bool:
	return not _icones_recorde.is_empty() and _icones_recorde[0].visible and _icones_recorde[1].visible


# Retangulo das 2 linhas do resumo (56 px); fixo: trocar o texto nao move nada
func rect_resumo() -> Rect2:
	return _rect_resumo


# Retangulo de uma das 2 linhas do resumo (28 px cada)
func rect_resumo_linha(i: int) -> Rect2:
	return Rect2(_rect_resumo.position + Vector2(0.0, RESUMO_LINHA_ALTURA * i), Vector2(FAIXA_LARGURA, RESUMO_LINHA_ALTURA))


# Vazio quando a regra do modo nao permite (Diario): botao oculto
func rect_jogar_de_novo() -> Rect2:
	return _rects[Botao.JOGAR_DE_NOVO]


func rect_ver_ranking() -> Rect2:
	return _rects[Botao.VER_RANKING]


func rect_menu() -> Rect2:
	return _rects[Botao.MENU]


# Botao de conta do recorde retido; vazio sem `definir_precisa_conta(true)`
func rect_entrar() -> Rect2:
	return _rects[Botao.ENTRAR]


func precisa_conta() -> bool:
	return _precisa_conta


# Recorde retido por falta de conta: o botao de conta aparece (com o rotulo do destino) e a placa se reorganiza; o resto da
# derrota segue acionavel (Jogar de novo, Ver ranking, Menu). `rotulo` vazio = o texto padrao.
func definir_precisa_conta(valor: bool, rotulo: String = "") -> void:
	_precisa_conta = valor
	_texto_entrar = rotulo if not rotulo.is_empty() else TEXTOS[Botao.ENTRAR]
	if not _visivel(_foco):
		_foco = _primeiro_visivel()
	if _fundo != null and _tamanho_layout != Vector2.ZERO:
		aplicar_layout(_tamanho_layout, _safe_layout)
	_atualizar_visual()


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


# `texto` = pontuacao ja formatada como o HUD ("1.240"); vai sozinha no numero (o rotulo "Pontos" e outro no).
func definir_pontos(texto: String) -> void:
	if _numero != null:
		var mudou := _numero.text != texto
		_numero.text = texto
		if mudou and _aberto:
			_pop_numero()


# Recorde novo (mesmo predicado de `Stage._disparar_recorde`): mostra os 2 icones `recorde` ao lado do numero. Nao move nada.
func definir_recorde_novo(valor: bool) -> void:
	_recorde_novo = valor
	for icone in _icones_recorde:
		icone.visible = valor


# Abre com o foco no primeiro botao visivel.
func abrir() -> void:
	_aberto = true
	_foco = _primeiro_visivel()
	_toques.clear()
	_pressionado = -1
	_parar_tweens()
	visible = true
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f752 T6); o consumo de toque vale desde o 1o frame (`_aberto`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)
	_pop_numero()


# Fecha na hora (entrada, foco e toque param) e deixa o conteudo apagar em `sai_tela.ms`; so depois some.
# `imediato` = some na hora, sem a saida.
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
	_parar_pop()
	UiHelpers.tela_repouso(_raiz, _fundo)


func _terminar_saida() -> void:
	if _aberto:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


# Pop do numero de pontos: sempre parte do repouso do layout (pop em curso e encerrado antes) e termina nele; so move a
# posicao do `Label` (nunca `rect_pontos()`, que e o retangulo do layout).
func _pop_numero() -> void:
	_parar_pop()
	var mov := UiHelpers.movimento()
	if _numero == null or not mov.pronto():
		return
	_pop_tween = mov.pop(_numero)
	if _pop_tween != null:
		_pop_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)


func _parar_pop() -> void:
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = null
	if _numero != null:
		_numero.position = _numero_repouso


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
	elif botao == Botao.ENTRAR:
		conta_pedida.emit()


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
		_rotulos[b].text = ("> " if _foco == b else "") + (_texto_entrar if b == Botao.ENTRAR else TEXTOS[b])
		var peca := "cta" if b == Botao.JOGAR_DE_NOVO else "botao"
		UiHelpers.atualizar_grupo_icone(_rotulos[b], _icones[b], (_rects[b] as Rect2).size, estado, peca)
		UiHelpers.animar_pressao(_rotulos[b], estado, peca)


# CTA (Jogar de novo) usa a pele do CTA; os demais, a do botao
func _estilo(b: int, estado: String) -> StyleBoxTexture:
	if b == Botao.JOGAR_DE_NOVO:
		return UiHelpers.estilo_cta(estado)
	return UiHelpers.estilo_botao(estado)


func _altura_botao(b: int) -> float:
	if b == Botao.JOGAR_DE_NOVO:
		return CTA_ALTURA
	return CONTA_BOTAO_ALTURA if _precisa_conta else BOTAO_ALTURA


# Topo do 1o botao: sem bloqueio, depois das 2 linhas do resumo; com ele, no lugar da 2a linha
func _y_botoes() -> float:
	return CONTA_BOTOES_Y if _precisa_conta else BOTOES_Y


# Um Label nao encolhe abaixo da altura da linha da fonte (o numero em 3x passa dos 64 px): o no cresce e fica centrado
# no retangulo do layout, assim o texto cai no centro de `rect_pontos` e nao desce.
func _centrar(rotulo: Label, r: Rect2) -> void:
	rotulo.size = r.size
	rotulo.position = (r.get_center() - rotulo.size / 2.0).floor()


func _vao_depois(b: int) -> float:
	if b == Botao.ENTRAR:
		return CONTA_VAO_ENTRAR
	if b == Botao.JOGAR_DE_NOVO and not _precisa_conta:
		return VAO_CTA
	return VAO_BOTAO


# Altura da placa: do topo ate o fim do ultimo botao visivel + a margem de base. 456 com os 3 botoes, 368 sem
# `Jogar de novo` (Diario: o bloco encolhe e re-centra). Com o recorde retido por falta de conta a placa tambem mede 456.
func _altura_placa() -> float:
	var y := _y_botoes()
	var fim := y
	for b in ORDEM_VISUAL:
		if _visivel(b):
			fim = y + _altura_botao(b)
			y = fim + _vao_depois(b)
	return fim + (CONTA_PLACA_MARGEM_BASE if _precisa_conta else PLACA_MARGEM_BASE)


func _visivel(b: int) -> bool:
	if b == Botao.JOGAR_DE_NOVO:
		return permite_jogar_de_novo
	if b == Botao.ENTRAR:
		return _precisa_conta
	return true


func _primeiro_visivel() -> int:
	for b in TODOS:
		if _visivel(b):
			return b
	return Botao.VER_RANKING


# Proximo botao visivel a partir do foco, em ciclo (`passo` 1 = ui_down, -1 = ui_up); nunca para num oculto
func _foco_vizinho(passo: int) -> int:
	var n := ORDEM_VISUAL.size()
	var i := ORDEM_VISUAL.find(_foco)
	for _k in n:
		i = (i + passo + n) % n
		if _visivel(ORDEM_VISUAL[i]):
			return ORDEM_VISUAL[i]
	return _primeiro_visivel()
