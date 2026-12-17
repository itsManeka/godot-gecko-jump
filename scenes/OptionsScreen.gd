class_name OptionsScreen
extends CanvasLayer

# Tela de Opcoes no layout de `opcoes.yaml` (f752): fundo COR_VEU, `placa` 328 de largura centrada na safe area, titulo "Opções"
# (`titulo_placa`), sliders Musica/Efeitos/Sensibilidade, botoes do kit e Voltar `cta`. Montada por codigo; a Stage a instancia
# e injeta o layout (`aplicar_layout`).
# `process_mode = ALWAYS`: recebe entrada com a arvore pausada. Todo toque/clique e consumido (fundo nao faz nada).
# O toque pertence ao slider desde o pressionar na area e se mantem fora dela, com x limitado (eixo vertical ignorado).
# Voltar aciona ao soltar com o dedo dentro do retangulo. Esc/P (acao `pause`) = Voltar, nunca retoma a partida.
# Layout por lista de itens (TIPOS/NOMES): as contas de y (`_calcular`) seguem a lista visivel, todas relativas ao topo da
# placa (yaml: titulo +16, 1o slider +88, passo de slider 76, botoes 288x52 passo 60, Voltar 288x72, base +24).
# Sliders: rotulo `placa_esq` e valor `placa` colados ao trilho (x 48..312, 12 de altura); a area de toque tem 48 de altura
# centrada no trilho e 328 de largura. Sensibilidade so no modo A (Flick): em B (Joy invisivel) o bloco recompoe sem buraco
# e a ordem de foco pula o item.
# Botoes: Toque (alterna o modo Flick <-> Joy invisivel pelo Global; decisao P2 A da f752: fica entre o ultimo slider e Ver
# tutorial, fora do yaml, a placa cresce 60), Ver tutorial (sinal `ver_tutorial`), "Conta e privacidade" (item `PRIVACIDADE`, sinal `privacidade`; 09 linha 42) e Voltar.
# `rect_bloco()` = a propria placa.

# Emitido por Voltar e pela acao `pause` com a tela aberta.
signal voltar
# Emitido por Ver tutorial (toque solto dentro ou `ui_accept` com o foco nele).
signal ver_tutorial
# Emitido por Privacidade (toque solto dentro ou `ui_accept` com o foco nele).
signal privacidade

enum Item { MUSIC, SFX, SENSIBILIDADE, TOQUE, VER_TUTORIAL, PRIVACIDADE, VOLTAR }
enum Tipo { SLIDER, BOTAO }

const COR_FUNDO: Color = UiHelpers.COR_VEU
# Acima do overlay de pausa (PauseOverlay.CAMADA = 10)
const CAMADA: int = 11

# Itens na ordem de foco e de cima para baixo
const TIPOS: Array[int] = [Tipo.SLIDER, Tipo.SLIDER, Tipo.SLIDER, Tipo.BOTAO, Tipo.BOTAO, Tipo.BOTAO, Tipo.BOTAO]
const NOMES: Array[String] = ["Música", "Efeitos", "Sensibilidade", "Toque", "Ver tutorial", "Conta e privacidade", "Voltar"]

# Medidas em px logicos de 360x640 (`opcoes.yaml`); os y sao relativos ao topo da placa (yaml: placa y 50, titulo 66, trilho 170)
const LARGURA: float = 360.0
const PLACA_X: float = 16.0
const PLACA_LARGURA: float = 328.0
const TITULO_Y: float = 16.0
const TITULO_ALTURA: float = 56.0
# Slider: grupo de 76 px de passo; rotulo/valor 24 de altura no topo do grupo, trilho 32 abaixo do topo
const SLIDER_INICIO: float = 88.0
const SLIDER_PASSO: float = 76.0
const ROTULO_X: float = 36.0
const ROTULO_LARGURA: float = 180.0
const VALOR_X: float = 220.0
const VALOR_LARGURA: float = 104.0
const ROTULO_ALTURA: float = 24.0
const TRILHA_DY: float = 32.0
const TRILHA_ALTURA: float = 12.0
# Area de toque do slider: 48 px (ADR 0015), centrada no trilho, 328 de largura (alcanca o puxador nas pontas)
const AREA_X: float = 16.0
const AREA_LARGURA: float = 328.0
const AREA_ALTURA: float = 48.0
const AREA_DY: float = TRILHA_DY + TRILHA_ALTURA / 2.0 - AREA_ALTURA / 2.0
# Folga entre o ultimo slider e o 1o botao; botoes 288x52 passo 60; Voltar `cta` 288x72 (8 a mais de vao antes dele); base +24
const SLIDER_VAO_FIM: float = 2.0
const BOTAO_X: float = 36.0
const BOTAO_LARGURA: float = 288.0
# Alvo interativo >= 48 px (ADR 0015)
const BOTAO_ALTURA: float = 52.0
const BOTAO_PASSO: float = 60.0
const CTA_ALTURA: float = 72.0
const CTA_VAO_EXTRA: float = 8.0
const PLACA_BASE: float = 24.0
# Altura da placa: o yaml desenha 542 SEM o item Toque; a placa real tem o Toque (decisao P2 A da f752, +60) e mede 602 com os 3
# sliders (modo A). Quando a safe area util e menor que a placa (aparelho com entalhe), `aplicar_layout` compacta os passos ate o
# minimo de alvo 48 + vao 8 (medidas `*_COMPACTO`): 534 no modo A, 478 no modo B; sem entalhe a geometria acima nao muda.
const SLIDER_PASSO_COMPACTO: float = 56.0
# Passo compacto 56 + vao 14 = 70 = fim da area de toque do ultimo slider (14 + 48 = 62) + 8 ate o 1o botao
const SLIDER_VAO_FIM_COMPACTO: float = 14.0
const BOTAO_ALTURA_COMPACTO: float = 48.0
const BOTAO_PASSO_COMPACTO: float = 56.0
const CTA_VAO_EXTRA_COMPACTO: float = 0.0
# Cursor = icone `puxador` 24x32 do kit, no repouso e arrastando (o `aperta` do movimento e a T6b)
const CURSOR_NORMAL: Vector2 = Vector2(24.0, 32.0)
const TAMANHO_TITULO: int = UiHelpers.TAMANHO_TITULO
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO

const TEXTO_TITULO: String = "Opções"

var _fundo: ColorRect
var _raiz: Control
var _tweens: Array[Tween] = []
var _painel: Panel
var _titulo: Label
var _molduras: Array[Panel] = []
var _nomes: Array[Label] = []
var _valores_lbl: Array[Label] = []
var _trilhas: Array[Panel] = []
var _preenchimentos: Array[Panel] = []
var _cursores: Array[Panel] = []
# Painel e rotulo por item (null nos sliders)
var _botao_paineis: Array[Panel] = []
var _botao_rotulos: Array[Label] = []
# Area de toque do slider ou retangulo do botao, por item
var _rects: Array[Rect2] = []
# y do topo do grupo (rotulo e valor) de cada slider no ultimo layout, por item (0 nos botoes)
var _topos: Array[float] = []
# Valor 0-100 por item (so os sliders usam; Sensibilidade = posicao na faixa de TouchTuning)
var _valores: Array[int] = [100, 100, 50, 0, 0, 0, 0]
var _foco: int = Item.MUSIC
var _aberta: bool = false
# Ultimo layout aplicado: a troca de modo recalcula as alturas (o item de Sensibilidade aparece/some).
var _tamanho: Vector2 = Vector2.ZERO
var _safe: Rect2 = Rect2()
var _layout_aplicado: bool = false
# Retangulo da placa (= o bloco inteiro) do ultimo layout; base do teste de safe area.
var _bloco: Rect2 = Rect2()
# index do dedo -> item em que o toque comecou (-1 = fundo)
var _toques: Dictionary = {}
var _pressionado: int = -1
# Valores aplicados no bus/Global durante o arrasto e ainda nao gravados no cfg (gravam ao soltar, ao fechar ou na saida
# do app). Uma flag por grupo: arrastar um volume so grava os volumes; arrastar a Sensibilidade so grava a sensibilidade.
# Sem estado por dedo: no multitoque, os volumes pendentes gravam juntos (`salvar_volumes` grava os dois).
var _pendente_volumes: bool = false
var _pendente_sensibilidade: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in TIPOS.size():
		_rects.append(Rect2())
		_topos.append(0.0)


func _ready() -> void:
	layer = CAMADA
	visible = false
	_fundo = ColorRect.new()
	_fundo.color = COR_FUNDO
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.focus_mode = Control.FOCUS_NONE
	add_child(_fundo)
	# Conteudo (placa, titulo, sliders, botoes) numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado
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
	for i in TIPOS.size():
		var moldura := _novo_panel(_estilo_botao(i, "foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		_botao_paineis.append(null)
		_botao_rotulos.append(null)
		if TIPOS[i] == Tipo.SLIDER:
			var nome := UiHelpers.novo_label_placa(NOMES[i], "placa_esq")
			_raiz.add_child(nome)
			_nomes.append(nome)
			var valor := UiHelpers.novo_label_placa("", "placa", HORIZONTAL_ALIGNMENT_RIGHT)
			_raiz.add_child(valor)
			_valores_lbl.append(valor)
			var trilha := _novo_panel(UiHelpers.estilo_trilho())
			_raiz.add_child(trilha)
			_trilhas.append(trilha)
			var fill := _novo_panel(UiHelpers.estilo_preenchimento())
			_raiz.add_child(fill)
			_preenchimentos.append(fill)
			var cursor := _novo_panel(UiHelpers.estilo_cursor(false))
			_raiz.add_child(cursor)
			_cursores.append(cursor)
		else:
			var painel := _novo_panel(_estilo_botao(i, "normal"))
			_raiz.add_child(painel)
			var rotulo := UiHelpers.novo_rotulo_botao(NOMES[i], _tamanho_rotulo(i))
			painel.add_child(rotulo)
			_botao_paineis[i] = painel
			_botao_rotulos[i] = rotulo
	_atualizar_visual()


# Saida do app com o gesto em andamento (janela fechada, app em segundo plano, foco perdido, cena destruida):
# grava o que o arrasto aplicou no bus. Sem pendencia nao faz nada.
func _notification(what: int) -> void:
	if (
		what == NOTIFICATION_WM_CLOSE_REQUEST
		or what == NOTIFICATION_APPLICATION_PAUSED
		or what == NOTIFICATION_APPLICATION_FOCUS_OUT
		or what == NOTIFICATION_EXIT_TREE
	):
		_persistir_pendente()


# Troca de modo por qualquer caminho (seletor da tela ou `?toque=`): mostra/oculta a Sensibilidade na hora.
# Mesmo padrao de `TouchControls.gd`: conecta ao entrar na arvore e solta o sinal do autoload ao sair.
func _enter_tree() -> void:
	if not Global.touch_mode_changed.is_connected(_modo_mudou):
		Global.touch_mode_changed.connect(_modo_mudou)


func _exit_tree() -> void:
	if Global.touch_mode_changed.is_connected(_modo_mudou):
		Global.touch_mode_changed.disconnect(_modo_mudou)


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		# "Ver tutorial" da pausa recarrega a Stage dentro do proprio toque: a tela ja saiu da arvore e nao tem viewport
		var viewport: Viewport = get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


# Processa um evento de entrada; devolve true se foi consumido (tela aberta consome todo toque).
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
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		return _tratar_movimento(event as InputEventMouseMotion)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Posiciona fundo, titulo, sliders e botao a partir do tamanho visivel e da safe area (coordenadas logicas).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_safe = safe
	_layout_aplicado = true
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	var altura := _calcular(0.0, false)
	var compacto := altura > util
	if compacto:
		altura = _calcular(0.0, true)
	# Nunca acima do topo da safe area (se nem compactada cabe, a placa comeca no topo e perde a base)
	var y0 := maxf(s_top, s_top + (util - altura) / 2.0)
	_calcular(y0, compacto)
	_bloco = Rect2(PLACA_X, y0, PLACA_LARGURA, altura)
	if _fundo == null:
		return
	_painel.position = _bloco.position
	_painel.size = _bloco.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, visible_size.y)
	_titulo.position = Vector2(PLACA_X, y0 + TITULO_Y)
	_titulo.size = Vector2(PLACA_LARGURA, TITULO_ALTURA)
	var s := 0
	for i in TIPOS.size():
		var r: Rect2 = _rects[i]
		# A moldura de foco desenha a folga do kit alem do retangulo (expand margin do estilo)
		_molduras[i].position = r.position
		_molduras[i].size = r.size
		if TIPOS[i] == Tipo.SLIDER:
			# O indice s acompanha os sliders (inclusive o escondido); so o visivel tem topo para posicionar.
			if _visivel(i):
				_alinhar_no_retangulo(_nomes[s], rect_rotulo(i))
				_alinhar_no_retangulo(_valores_lbl[s], rect_valor(i))
				_trilhas[s].position = Vector2(SliderMath.X_MIN, _topos[i] + TRILHA_DY)
				_trilhas[s].size = Vector2(SliderMath.LARGURA_TRILHA, TRILHA_ALTURA)
			s += 1
		else:
			_botao_paineis[i].position = r.position
			_botao_paineis[i].size = r.size
			_botao_rotulos[i].size = r.size
	_atualizar_visual()


# Caixa do rotulo do slider (x 36, 180x24 do yaml; vazia com o item escondido). O `Label` nao encolhe abaixo da altura da linha da
# fonte (27), entao fica centrado nessa caixa (`_alinhar_no_retangulo`).
func rect_rotulo(canal: int) -> Rect2:
	return Rect2(ROTULO_X, _topos[canal], ROTULO_LARGURA, ROTULO_ALTURA) if _visivel(canal) else Rect2()


# Caixa do valor do slider (x 220, 104x24 do yaml, alinhado a direita); vazia com o item escondido.
func rect_valor(canal: int) -> Rect2:
	return Rect2(VALOR_X, _topos[canal], VALOR_LARGURA, ROTULO_ALTURA) if _visivel(canal) else Rect2()


# Largura da caixa e centro vertical dela; a altura do no e a minima do texto (posicao inteira, para a fonte pixel nao borrar).
static func _alinhar_no_retangulo(rotulo: Label, caixa: Rect2) -> void:
	rotulo.size = caixa.size
	rotulo.position = Vector2(caixa.position.x, floorf(caixa.position.y + (caixa.size.y - rotulo.size.y) / 2.0))


# Preenche `_rects`/`_topos` da lista visivel com a placa comecando em `topo` e devolve a altura da placa (yaml: 542 sem o
# Toque e sem o item escondido; cada slider visivel soma 76, o Toque 60). `compacto` usa os passos minimos (alvo 48 + vao 8).
func _calcular(topo: float, compacto: bool) -> float:
	var passo_slider := SLIDER_PASSO_COMPACTO if compacto else SLIDER_PASSO
	var vao_fim := SLIDER_VAO_FIM_COMPACTO if compacto else SLIDER_VAO_FIM
	var botao_altura := BOTAO_ALTURA_COMPACTO if compacto else BOTAO_ALTURA
	var cta_vao := CTA_VAO_EXTRA_COMPACTO if compacto else CTA_VAO_EXTRA
	var y := topo + SLIDER_INICIO
	var ultimo_slider := false
	for i in TIPOS.size():
		# Item escondido nao ocupa linha nem espaco
		if not _visivel(i):
			_rects[i] = Rect2()
			_topos[i] = 0.0
			continue
		if TIPOS[i] == Tipo.SLIDER:
			_topos[i] = y
			_rects[i] = Rect2(AREA_X, y + AREA_DY, AREA_LARGURA, AREA_ALTURA)
			y += passo_slider
			ultimo_slider = true
			continue
		if ultimo_slider:
			y += vao_fim
			ultimo_slider = false
		if i == Item.VOLTAR:
			y += cta_vao
			_rects[i] = Rect2(BOTAO_X, y, BOTAO_LARGURA, CTA_ALTURA)
			y += CTA_ALTURA
		else:
			_rects[i] = Rect2(BOTAO_X, y, BOTAO_LARGURA, botao_altura)
			y += BOTAO_PASSO if not compacto else BOTAO_PASSO_COMPACTO
	return y + PLACA_BASE - topo


# Retangulo da area de toque do slider (0 = Music, 1 = SFX, 2 = Sensibilidade).
func rect_slider(canal: int) -> Rect2:
	return _rects[canal]


# Retangulo da placa atras do bloco.
func rect_painel() -> Rect2:
	return Rect2(_painel.position, _painel.size)


func rect_music() -> Rect2:
	return _rects[Item.MUSIC]


func rect_sfx() -> Rect2:
	return _rects[Item.SFX]


# Area de toque do slider de Sensibilidade (vazia com o modo Joy invisivel (B) ativo: o item nao aparece).
func rect_sensibilidade() -> Rect2:
	return _rects[Item.SENSIBILIDADE]


# Retangulo do bloco inteiro (a placa: titulo + itens visiveis) do ultimo layout.
func rect_bloco() -> Rect2:
	return _bloco


func rect_toque() -> Rect2:
	return _rects[Item.TOQUE]


# Texto do seletor de modo de toque sem o marcador de foco ("Toque: Flick").
func texto_toque() -> String:
	return _texto_item(Item.TOQUE)


func rect_ver_tutorial() -> Rect2:
	return _rects[Item.VER_TUTORIAL]


func rect_privacidade() -> Rect2:
	return _rects[Item.PRIVACIDADE]


func rect_voltar() -> Rect2:
	return _rects[Item.VOLTAR]


# Item com foco (enum Item).
func foco_atual() -> int:
	return _foco


# Item desenhado agora (o slider de Sensibilidade so no modo Flick (A)).
func item_visivel(item: int) -> bool:
	if _nomes.is_empty():
		return _visivel(item)
	if TIPOS[item] == Tipo.SLIDER:
		return _nomes[_indice_slider(item)].visible
	return _botao_paineis[item].visible


# Valor 0-100 exibido no slider (0 = Music, 1 = SFX, 2 = Sensibilidade).
func valor_slider(canal: int) -> int:
	return _valores[canal]


func esta_aberta() -> bool:
	return _aberta


func abrir(foco: int = Item.MUSIC) -> void:
	_aberta = true
	_foco = foco if _visivel(foco) else _proximo_foco(foco, 1)
	_toques.clear()
	_pressionado = -1
	_pendente_volumes = false
	_pendente_sensibilidade = false
	_valores[Item.MUSIC] = roundi(Global.get_volume_music() * SliderMath.VALOR_MAX)
	_valores[Item.SFX] = roundi(Global.get_volume_sfx() * SliderMath.VALOR_MAX)
	_valores[Item.SENSIBILIDADE] = valor_da_sensibilidade(Global.get_touch_sensibilidade())
	_parar_tweens()
	visible = true
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f752 T6); o consumo de toque vale desde o 1o frame (`_aberta`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)


# Fecha na hora (entrada, foco e toque param) e deixa o conteudo apagar em `sai_tela.ms`; so depois some.
# `imediato` = some na hora, sem a saida.
func fechar(imediato: bool = false) -> void:
	_persistir_pendente()
	var estava_visivel := visible
	_aberta = false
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
	if _aberta:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


# Item aparece na tela: o slider de Sensibilidade so com o modo Flick (A) ativo (decisao 2a do G1). Em Joy invisivel (B) a placa
# encolhe 76 px sem vao e a ordem de foco passa de SFX direto a Toque.
func _visivel(item: int) -> bool:
	return item != Item.SENSIBILIDADE or Global.get_touch_mode() == TouchMode.Modo.A


# Indice do slider do item nas listas de nos (ordem dos sliders em TIPOS, escondido inclusive).
func _indice_slider(item: int) -> int:
	var s := 0
	for i in item:
		if TIPOS[i] == Tipo.SLIDER:
			s += 1
	return s


# Proximo item visivel a partir do atual, no passo +1 (ui_down) ou -1 (ui_up).
func _proximo_foco(atual: int, passo: int) -> int:
	var i := atual
	for _n in TIPOS.size():
		i = (i + passo + TIPOS.size()) % TIPOS.size()
		if _visivel(i):
			return i
	return atual


# Foco preso num item escondido (trocar para B com foco em Sensibilidade): volta ao vizinho visivel de cima.
func _normalizar_foco() -> void:
	if _visivel(_foco):
		return
	_foco = _proximo_foco(_foco, -1)


# Troca de modo de toque (seletor da tela ou de fora): reaproveita o ultimo layout com a lista visivel nova.
func _modo_mudou(_modo: int) -> void:
	_normalizar_foco()
	if _layout_aplicado:
		aplicar_layout(_tamanho, _safe)
	else:
		_atualizar_visual()


# Valor 0-100 do slider de Sensibilidade -> multiplicador de TouchTuning. Geometrico: o padrao 1,0x fica no meio da
# trilha (0,5x * 2x = 1,0x * 1,0x) e cada passo anda a mesma razao de px nos dois sentidos.
static func sensibilidade_do_valor(valor: int) -> float:
	var t := float(clampi(valor, 0, SliderMath.VALOR_MAX)) / float(SliderMath.VALOR_MAX)
	return TouchTuning.sensibilidade_de_valor(
		TouchTuning.SENSIBILIDADE_MIN * pow(TouchTuning.SENSIBILIDADE_MAX / TouchTuning.SENSIBILIDADE_MIN, t)
	)


# Inverso do mapeamento: sensibilidade salva -> posicao 0-100 do slider (valor invalido cai no padrao).
static func valor_da_sensibilidade(sensibilidade: float) -> int:
	var s := TouchTuning.sensibilidade_de_valor(sensibilidade)
	var razao := TouchTuning.SENSIBILIDADE_MAX / TouchTuning.SENSIBILIDADE_MIN
	var t := log(s / TouchTuning.SENSIBILIDADE_MIN) / log(razao)
	return clampi(roundi(t * float(SliderMath.VALOR_MAX)), 0, SliderMath.VALOR_MAX)


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	var repetido := key != null and key.echo
	if TIPOS[_foco] == Tipo.SLIDER:
		if event.is_action_pressed("ui_left", true):
			_definir_valor(_foco, SliderMath.passo(_valores[_foco], -1), true)
			return true
		if event.is_action_pressed("ui_right", true):
			_definir_valor(_foco, SliderMath.passo(_valores[_foco], 1), true)
			return true
	if repetido:
		return false
	if event.is_action_pressed("pause"):
		voltar.emit()
		return true
	if event.is_action_pressed("ui_down"):
		_mover_foco(1)
		return true
	if event.is_action_pressed("ui_up"):
		_mover_foco(-1)
		return true
	if event.is_action_pressed("ui_accept"):
		if TIPOS[_foco] == Tipo.BOTAO:
			_acionar(_foco)
		return true
	return false


# Move o foco (+1 ui_down, -1 ui_up); so toca o cue quando o item muda (f562 T35)
func _mover_foco(passo: int) -> void:
	var antes := _foco
	_foco = _proximo_foco(_foco, passo)
	if _foco != antes:
		UiSfx.focus()
	_atualizar_visual()


# Clique de mouse esquerdo real (nao emulado a partir do toque) tem a mesma arbitragem do toque. Botao direito e
# mouse emulado nao sao da tela: devolvem false (nao consumidos).
func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	_tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)
	return true


# Arrasto com o botao esquerdo apertado: so conta se o clique comecou na tela (mouse emulado nao e da tela).
func _tratar_movimento(mov: InputEventMouseMotion) -> bool:
	if mov.device == InputEvent.DEVICE_ID_EMULATION or not _toques.has(UiHelpers.DEDO_MOUSE):
		return false
	_arrastar(UiHelpers.DEDO_MOUSE, mov.position)
	return true


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> void:
	if pressionado:
		var item := _item_em(pos)
		_toques[dedo] = item
		if item != -1 and TIPOS[item] == Tipo.SLIDER:
			_definir_valor(item, SliderMath.valor_de_x(pos.x), false)
		else:
			_pressionado = item
		_atualizar_visual()
		return
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	if inicio != -1 and TIPOS[inicio] == Tipo.SLIDER:
		_persistir_pendente()
	_atualizar_visual()
	if inicio != -1 and TIPOS[inicio] == Tipo.BOTAO and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)


func _acionar(item: int) -> void:
	# f562 T7: Voltar toca o `ui_back` na Stage (`_voltar_opcoes`, tambem o caminho da acao `pause`)
	if item == Item.VER_TUTORIAL:
		UiSfx.click()
		ver_tutorial.emit()
	elif item == Item.PRIVACIDADE:
		UiSfx.click()
		privacidade.emit()
	elif item == Item.TOQUE:
		UiSfx.click()
		_alternar_modo_toque()
	else:
		voltar.emit()


# Alterna Flick <-> Joy invisivel (A <-> B): o Global grava no store e avisa (TouchControls cancela o gesto e o sinal
# `touch_mode_changed` refaz o layout daqui, mostrando/ocultando a Sensibilidade).
func _alternar_modo_toque() -> void:
	var proximo := (int(Global.get_touch_mode()) + 1) % TouchMode.NOMES.size()
	Global.set_touch_mode(proximo)


func _texto_item(item: int) -> String:
	if item == Item.TOQUE:
		return "%s: %s" % [NOMES[item], TouchMode.nome(Global.get_touch_mode())]
	return NOMES[item]


# Arrasto de um dedo que comecou num slider: so o eixo horizontal conta, x limitado pela conta do valor.
func _arrastar(dedo: int, pos: Vector2) -> void:
	var item: int = _toques.get(dedo, -1)
	if item != -1 and TIPOS[item] == Tipo.SLIDER:
		_definir_valor(item, SliderMath.valor_de_x(pos.x), false)


func _item_em(pos: Vector2) -> int:
	for i in TIPOS.size():
		if (_rects[i] as Rect2).has_point(pos):
			return i
	return -1


# Muda o valor do slider e aplica no Global (bus nos volumes, valor do A na sensibilidade); grava no cfg so com
# `persistir` (teclado). No arrasto fica pendente e grava ao soltar ou ao fechar. Sem mudanca nao faz nada.
func _definir_valor(item: int, valor: int, persistir: bool) -> void:
	if valor == _valores[item]:
		return
	_valores[item] = valor
	# f562 T7: ajuste discreto do slider (o cooldown do helper segura o arrasto)
	UiSfx.click()
	if item == Item.SENSIBILIDADE:
		Global.set_touch_sensibilidade(sensibilidade_do_valor(valor), persistir)
	elif item == Item.MUSIC:
		Global.set_volume_music(float(valor) / SliderMath.VALOR_MAX, persistir)
	else:
		Global.set_volume_sfx(float(valor) / SliderMath.VALOR_MAX, persistir)
	if not persistir:
		if item == Item.SENSIBILIDADE:
			_pendente_sensibilidade = true
		else:
			_pendente_volumes = true
	_atualizar_visual()


# Grava so o que ficou pendente no arrasto: os volumes (se algum mudou) e/ou a sensibilidade (se ela mudou).
func _persistir_pendente() -> void:
	if _pendente_volumes:
		_pendente_volumes = false
		Global.salvar_volumes()
	if _pendente_sensibilidade:
		_pendente_sensibilidade = false
		Global.salvar_sensibilidade()


func _atualizar_visual() -> void:
	if _molduras.is_empty():
		return
	var s := 0
	for i in TIPOS.size():
		var vis := _visivel(i)
		# Slider (48 px de area) nao comporta a moldura 9-slice (margens de 26 px): o foco dele e o prefixo "> "
		_molduras[i].visible = vis and _foco == i and TIPOS[i] == Tipo.BOTAO
		var r: Rect2 = _rects[i]
		if TIPOS[i] == Tipo.SLIDER:
			var arrastando := _toques.values().has(i)
			_nomes[s].visible = vis
			_valores_lbl[s].visible = vis
			_trilhas[s].visible = vis
			_cursores[s].visible = vis
			_nomes[s].text = ("> " if _foco == i else "") + NOMES[i]
			_valores_lbl[s].text = SliderMath.rotulo(_valores[i])
			var cx := SliderMath.x_do_valor(_valores[i])
			var cy := r.position.y + r.size.y / 2.0
			var tam := CURSOR_NORMAL
			_cursores[s].add_theme_stylebox_override("panel", UiHelpers.estilo_cursor(arrastando))
			_cursores[s].size = tam
			# Q2: arrastando, o puxador usa o `aperta` do movimento. O puxador e um icone, nao uma peca do kit: nao tem
			# `rotulo_desce` proprio, entao os 3 px de descida vem do `rotulo_desce` da peca `botao` (decisao Q2 do plano);
			# soltar passa e assenta
			UiHelpers.animar_pressao(_cursores[s], "apertado" if arrastando else "normal", "botao", Vector2(cx - tam.x / 2.0, cy - tam.y / 2.0))
			_preenchimentos[s].position = Vector2(SliderMath.X_MIN, cy - TRILHA_ALTURA / 2.0)
			_preenchimentos[s].size = Vector2(cx - SliderMath.X_MIN, TRILHA_ALTURA)
			# Valor 0: preenchimento sem largura nao desenha (a 9-slice tem 12 px de margens)
			_preenchimentos[s].visible = vis and cx > SliderMath.X_MIN
			s += 1
		else:
			var estado := "apertado" if _pressionado == i else "normal"
			_botao_paineis[i].visible = vis
			_botao_paineis[i].add_theme_stylebox_override("panel", _estilo_botao(i, estado))
			_botao_rotulos[i].text = ("> " if _foco == i else "") + _texto_item(i)
			UiHelpers.animar_pressao(_botao_rotulos[i], estado, _peca_botao(i))


# Peca do kit do botao: o Voltar e o `cta`, os demais `botao`.
func _peca_botao(item: int) -> String:
	return "cta" if item == Item.VOLTAR else "botao"


func _estilo_botao(item: int, estado: String) -> StyleBoxTexture:
	return UiHelpers.estilo_cta(estado) if item == Item.VOLTAR else UiHelpers.estilo_botao(estado)


func _tamanho_rotulo(item: int) -> int:
	return UiHelpers.kit().tamanho_fonte("rotulo_cta") if item == Item.VOLTAR else TAMANHO_TEXTO


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
