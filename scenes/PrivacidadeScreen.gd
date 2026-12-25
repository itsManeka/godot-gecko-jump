class_name PrivacidadeScreen
extends CanvasLayer

# Subtela Privacidade das Opcoes (f752 T3, `privacidade.yaml` da esteira): placa 328x492 centrada na altura visivel com
# titulo (`titulo_placa`), "Apelido: <nome>" (`placa_esq`), Definir apelido e Ver politica (`botao` 288x52), aviso de 2
# linhas (`placa_sec`), Apagar meus dados (`botao` 288x52) e Voltar (`cta` 288x72), sobre o fundo COR_VEU. Movimento (f752 T6):
# o conteudo mora em `_raiz` (`entra_tela`/`sai_tela`, veu parado) e os botoes fazem `aperta`/`solta`.
# Montada por codigo (a Stage a instancia e injeta o layout: `aplicar_layout`). `process_mode = ALWAYS`: recebe entrada com
# a arvore pausada. Todo toque/clique e consumido e o fundo nao fecha nada. Botao aciona ao soltar com o dedo dentro do
# retangulo; Esc/P (acao `pause`) = Voltar. Texto sem acento.
# Estados dos botoes (pele `disabled` e fora da ordem de foco): Apelido e Apagar meus dados com o ranking desligado (a
# Stage escuta `apelido_pedido`, abre o dialogo de apelido e chama `definir_apelido`); Ver politica sem URL para o
# ambiente. Voltar nunca fica desabilitado. Com o dialogo de apelido aberto por cima, `entrada_suspensa` deixa a tela
# sem consumir entrada: o toque no campo do dialogo precisa chegar ao `LineEdit`.
# Ranking ligado e ambiente vem do autoload `RankingService` ao abrir; `configurar_ranking` os injeta (testes, Stage).

# Emitido por Voltar e pela acao `pause` com a tela aberta.
signal voltar
# Emitido pela linha de apelido quando habilitada.
signal apelido_pedido
# Emitido por Apagar meus dados quando habilitado.
signal apagar_pedido
# Emitido pela linha Conta quando habilitada (so com o ranking ligado): a Stage abre a `ContaTela`.
signal conta_pedida

# CONTA fica por ultimo no enum (os valores antigos nao mudam); a ordem na tela e do foco e `ORDEM`.
enum Item { APELIDO, VER_POLITICA, APAGAR, VOLTAR, CONTA }

# Acima das Opcoes (OptionsScreen.CAMADA = 11)
const CAMADA: int = 12
const COR_FUNDO: Color = UiHelpers.COR_VEU

const NOMES: Array[String] = ["Definir apelido", "Ver política", "Apagar meus dados", "Voltar", "Conta"]
# De cima para baixo na tela (e na ordem do foco por teclado)
const ORDEM: Array[int] = [Item.CONTA, Item.APELIDO, Item.VER_POLITICA, Item.APAGAR, Item.VOLTAR]
const TEXTO_TITULO: String = "Privacidade"
const TEXTO_AVISO: String = "Só dados do ranking.\nSeu recorde fica aqui."
const TEXTO_APELIDO_VAZIO: String = "Definir apelido"
const PREFIXO_APELIDO: String = "Apelido: "
# Regra 4.1: acima de 10 caracteres vira os 7 primeiros + "..."
const APELIDO_MAX: int = 10
const APELIDO_CORTE: int = 7

# Medidas em px logicos de 360x640 de `esteira-sprites/jogos/gecko-jump/telas/privacidade.yaml` (y do yaml - (-246), o topo
# da placa, = offset relativo ao topo da placa `y0`; `ancora: meio`, `x: centro` de 288 = 36).
const LARGURA: float = 360.0
const PLACA_X: float = 16.0
const PLACA_LARGURA: float = 328.0
const PLACA_ALTURA: float = 492.0
const X: float = 36.0
const CONTEUDO_LARGURA: float = 288.0
const TITULO_Y: float = 16.0
const TITULO_ALTURA: float = 56.0
const APELIDO_TEXTO_Y: float = 80.0
const APELIDO_TEXTO_ALTURA: float = 28.0
const BOTAO_ALTURA: float = 52.0
const VOLTAR_ALTURA: float = 72.0
# Y de Definir apelido, Ver politica, Apagar meus dados e Voltar (yaml: -130, -70, 70, 150); a linha Conta (so com o ranking
# ligado, `privacidade_conta.yaml`) toma o y de Definir apelido (116) e empurra o resto 60 px: placa de 552, aviso em 316.
# Indexado pelo enum `Item` (Conta por ultimo).
const OFFSETS_Y: Array[float] = [116.0, 176.0, 316.0, 396.0, 116.0]
const OFFSETS_Y_COM_CONTA: Array[float] = [176.0, 236.0, 376.0, 456.0, 116.0]
const PLACA_ALTURA_COM_CONTA: float = 552.0
const AVISO_Y_COM_CONTA: float = 316.0
const AVISO_Y: float = 256.0
const AVISO_ALTURA: float = 56.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const TAMANHO_CTA: int = UiHelpers.TAMANHO_BOTAO

# Dialogo de apelido aberto por cima: a tela nao trata nem consome entrada (a Stage liga e desliga).
var entrada_suspensa: bool = false
# Seam de teste: abre a URL (Callable(String)); vazio = RankingPrivacidade.abrir_url.
var abridor: Callable = Callable()
# Estado do ranking lido por `abrir()` do autoload, salvo quando `configurar_ranking` foi chamado.
var ranking_ligado: bool = false
var ambiente: String = ""

var _ranking_injetado: bool = false
var _texto_apelido: String = TEXTO_APELIDO_VAZIO
var _fundo: ColorRect
var _raiz: Control
var _tweens: Array[Tween] = []
var _painel: Panel
var _titulo: Label
var _apelido_texto: Label
var _aviso: Label
var _molduras: Array[Panel] = []
var _botao_paineis: Array[Panel] = []
var _botao_rotulos: Array[Label] = []
var _rects: Array[Rect2] = []
var _rect_titulo: Rect2 = Rect2()
var _rect_apelido_texto: Rect2 = Rect2()
var _rect_aviso: Rect2 = Rect2()
var _rect_painel: Rect2 = Rect2()
var _tamanho: Vector2 = Vector2.ZERO
var _safe: Rect2 = Rect2()
var _layout_aplicado: bool = false
var _foco: int = Item.VOLTAR
var _aberta: bool = false
var _toques: Dictionary = {}
var _pressionado: int = -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in NOMES.size():
		_rects.append(Rect2())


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
	_painel = _novo_panel(UiHelpers.estilo_painel())
	_raiz.add_child(_painel)
	_titulo = UiHelpers.novo_label_placa(TEXTO_TITULO, "titulo_placa")
	_raiz.add_child(_titulo)
	_apelido_texto = UiHelpers.novo_label_placa(_texto_apelido, "placa_esq")
	_raiz.add_child(_apelido_texto)
	for i in NOMES.size():
		var cta := i == Item.VOLTAR
		var moldura := _novo_panel(UiHelpers.estilo_cta("foco") if cta else UiHelpers.estilo_botao("foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		var painel := _novo_panel(UiHelpers.estilo_cta("normal") if cta else UiHelpers.estilo_botao("normal"))
		_raiz.add_child(painel)
		var rotulo := UiHelpers.novo_rotulo_botao(NOMES[i], TAMANHO_CTA if cta else TAMANHO_TEXTO)
		painel.add_child(rotulo)
		_botao_paineis.append(painel)
		_botao_rotulos.append(rotulo)
	_aviso = UiHelpers.novo_label_placa(TEXTO_AVISO, "placa_sec")
	_raiz.add_child(_aviso)
	if _layout_aplicado:
		_posicionar()
	_atualizar_visual()


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Processa um evento de entrada; devolve true se foi consumido (tela aberta consome todo toque).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberta or entrada_suspensa:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		_tratar_ponteiro(toque.index, toque.pressed, toque.position)
		return true
	if event is InputEventScreenDrag:
		return true
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		return mov.device != InputEvent.DEVICE_ID_EMULATION and _toques.has(UiHelpers.DEDO_MOUSE)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Posiciona a placa (classe centro: y0 = s_top + floor((U - 492) / 2)) a partir do tamanho visivel e da safe area.
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_safe = safe
	_layout_aplicado = true
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	var com_conta := _com_conta()
	var placa_altura := PLACA_ALTURA_COM_CONTA if com_conta else PLACA_ALTURA
	var offsets: Array[float] = OFFSETS_Y_COM_CONTA if com_conta else OFFSETS_Y
	var y0 := s_top + floorf((util - placa_altura) / 2.0)
	_rect_painel = Rect2(PLACA_X, y0, PLACA_LARGURA, placa_altura)
	_rect_titulo = Rect2(PLACA_X, y0 + TITULO_Y, PLACA_LARGURA, TITULO_ALTURA)
	_rect_apelido_texto = Rect2(X, y0 + APELIDO_TEXTO_Y, CONTEUDO_LARGURA, APELIDO_TEXTO_ALTURA)
	for i in NOMES.size():
		var altura := VOLTAR_ALTURA if i == Item.VOLTAR else BOTAO_ALTURA
		# A linha Conta nao existe com o ranking desligado: sem retangulo, nao ocupa lugar nem recebe toque
		_rects[i] = Rect2() if not _visivel(i) else Rect2(X, y0 + offsets[i], CONTEUDO_LARGURA, altura)
	_rect_aviso = Rect2(X, y0 + (AVISO_Y_COM_CONTA if com_conta else AVISO_Y), CONTEUDO_LARGURA, AVISO_ALTURA)
	if _fundo != null:
		_posicionar()
		_atualizar_visual()


# O layout depende do ranking ligado (com a linha Conta a placa cresce): refaz com o tamanho e a safe area da ultima aplicacao
func _reaplicar_layout() -> void:
	if _layout_aplicado:
		aplicar_layout(_tamanho, _safe)


func _com_conta() -> bool:
	return ContaAcoes.linha_conta_visivel(ranking_ligado)


# Linha existente na tela: so Conta some (ranking desligado); os demais itens ficam, desabilitados quando for o caso
func _visivel(item: int) -> bool:
	return item != Item.CONTA or _com_conta()


func rect_titulo() -> Rect2:
	return _rect_titulo


## Texto "Apelido: <nome>" (`placa_esq`).
func rect_apelido_texto() -> Rect2:
	return _rect_apelido_texto


## Linha Conta (vazia com o ranking desligado).
func rect_conta() -> Rect2:
	return _rects[Item.CONTA]


## Botao Definir apelido.
func rect_apelido() -> Rect2:
	return _rects[Item.APELIDO]


func rect_politica() -> Rect2:
	return _rects[Item.VER_POLITICA]


func rect_aviso() -> Rect2:
	return _rect_aviso


func rect_apagar() -> Rect2:
	return _rects[Item.APAGAR]


func rect_voltar() -> Rect2:
	return _rects[Item.VOLTAR]


func rect_painel() -> Rect2:
	return _rect_painel


# Item com foco (enum Item).
func foco_atual() -> int:
	return _foco


func esta_aberta() -> bool:
	return _aberta


# Item aceita acao (pele normal e dentro da ordem de foco); Voltar sempre.
func item_habilitado(item: int) -> bool:
	if item == Item.CONTA:
		return ContaAcoes.linha_conta_visivel(ranking_ligado)
	if item == Item.APELIDO:
		return ranking_ligado
	if item == Item.VER_POLITICA:
		return not RankingPrivacidade.url_politica(ambiente).is_empty()
	if item == Item.APAGAR:
		return ranking_ligado
	return true


# Texto do item sem o marcador de foco: no Apelido e o texto `placa_esq` ("Apelido: <nome>" ou o vazio); o botao
# Definir apelido tem sempre o rotulo de `NOMES`.
func texto_item(item: int) -> String:
	return _texto_apelido if item == Item.APELIDO else NOMES[item]


# Texto do aviso (2 linhas).
func texto_aviso() -> String:
	return _aviso.text if _aviso != null else TEXTO_AVISO


# Fixa o estado do ranking (Stage e testes): ligado e ambiente (`dev`/`emulador`/`prod`/"").
func configurar_ranking(ligado: bool, novo_ambiente: String) -> void:
	ranking_ligado = ligado
	ambiente = novo_ambiente
	_ranking_injetado = true
	_reaplicar_layout()
	_normalizar_foco()
	_atualizar_visual()


# Rotulo da linha de apelido: `Apelido: <nome>` (corte em 7 + "..." acima de 10) ou `Definir apelido` com nome vazio.
func definir_apelido(nome: String) -> void:
	var limpo := nome.strip_edges()
	if limpo.is_empty():
		_texto_apelido = TEXTO_APELIDO_VAZIO
	else:
		if limpo.length() > APELIDO_MAX:
			limpo = limpo.substr(0, APELIDO_CORTE) + "..."
		_texto_apelido = PREFIXO_APELIDO + limpo
	_atualizar_visual()


# Abre com o foco no 1o item habilitado (ou no item pedido, se habilitado).
func abrir(foco: int = Item.APELIDO) -> void:
	if not _ranking_injetado:
		ranking_ligado = RankingService.ligado
		ambiente = RankingService.ambiente
		_reaplicar_layout()
	_aberta = true
	_toques.clear()
	_pressionado = -1
	_foco = foco if item_habilitado(foco) else _proximo_foco(foco, 1)
	_parar_tweens()
	visible = true
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f752 T6); o consumo de toque vale desde o 1o frame (`_aberta`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)


# Devolve o foco a um item habilitado (a Stage o usa ao fechar o dialogo de apelido).
func focar(item: int) -> void:
	if item_habilitado(item):
		_foco = item
		_atualizar_visual()


# Fecha na hora (entrada, foco e toque param) e deixa o conteudo apagar em `sai_tela.ms`; so depois some.
# `imediato` = some na hora, sem a saida.
func fechar(imediato: bool = false) -> void:
	entrada_suspensa = false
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


func _posicionar() -> void:
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_apelido_texto.position = _rect_apelido_texto.position
	_apelido_texto.size = _rect_apelido_texto.size
	_aviso.position = _rect_aviso.position
	_aviso.size = _rect_aviso.size
	for i in NOMES.size():
		var r: Rect2 = _rects[i]
		_molduras[i].position = r.position
		_molduras[i].size = r.size
		_botao_paineis[i].position = r.position
		_botao_paineis[i].size = r.size
		_botao_rotulos[i].size = r.size


# Proximo item habilitado a partir do atual, no passo +1 (ui_down) ou -1 (ui_up). Voltar garante ao menos um.
func _proximo_foco(atual: int, passo: int) -> int:
	var i := ORDEM.find(atual)
	for _n in ORDEM.size():
		i = (i + passo + ORDEM.size()) % ORDEM.size()
		if item_habilitado(ORDEM[i]):
			return ORDEM[i]
	return Item.VOLTAR


func _normalizar_foco() -> void:
	if not item_habilitado(_foco):
		_foco = _proximo_foco(_foco, 1)


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null and key.echo:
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
		_acionar(_foco)
		return true
	return false


# Move o foco (+1 ui_down, -1 ui_up); so toca o cue quando o item muda.
func _mover_foco(passo: int) -> void:
	var antes := _foco
	_foco = _proximo_foco(_foco, passo)
	if _foco != antes:
		UiSfx.focus()
	_atualizar_visual()


# Clique de mouse esquerdo real tem a mesma arbitragem do toque; botao direito e mouse emulado nao sao da tela.
func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	_tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)
	return true


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> void:
	if pressionado:
		var item := _item_em(pos)
		_toques[dedo] = item
		_pressionado = item if item != -1 and item_habilitado(item) else -1
		_atualizar_visual()
		return
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	_atualizar_visual()
	if inicio != -1 and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)


func _acionar(item: int) -> void:
	if not item_habilitado(item):
		return
	if item == Item.CONTA:
		UiSfx.click()
		conta_pedida.emit()
	elif item == Item.APELIDO:
		UiSfx.click()
		apelido_pedido.emit()
	elif item == Item.VER_POLITICA:
		UiSfx.click()
		RankingPrivacidade.abrir_politica(ambiente, abridor)
	elif item == Item.APAGAR:
		UiSfx.click()
		apagar_pedido.emit()
	else:
		voltar.emit()


func _item_em(pos: Vector2) -> int:
	for i in NOMES.size():
		if _visivel(i) and (_rects[i] as Rect2).has_point(pos):
			return i
	return -1


func _atualizar_visual() -> void:
	if _molduras.is_empty():
		return
	for i in NOMES.size():
		var existe := _visivel(i)
		_botao_paineis[i].visible = existe
		_botao_rotulos[i].visible = existe
		if not existe:
			_molduras[i].visible = false
			continue
		var habilitado := item_habilitado(i)
		var estado := "normal"
		if not habilitado:
			estado = "desligado"
		elif _pressionado == i:
			estado = "apertado"
		var cta := i == Item.VOLTAR
		_molduras[i].visible = habilitado and _foco == i
		var estilo := UiHelpers.estilo_cta(estado) if cta else UiHelpers.estilo_botao(estado)
		_botao_paineis[i].add_theme_stylebox_override("panel", estilo)
		_botao_rotulos[i].text = ("> " if habilitado and _foco == i else "") + NOMES[i]
		# Item indisponivel: cor `cor_desligado` do kit (f752 T1), nao cor inventada
		var cor := UiHelpers.cor_rotulo("rotulo_cta" if cta else "rotulo", not habilitado)
		if _botao_rotulos[i].label_settings != null:
			_botao_rotulos[i].label_settings.font_color = cor
		_botao_rotulos[i].add_theme_color_override("font_color", cor)
		UiHelpers.animar_pressao(_botao_rotulos[i], estado, "cta" if cta else "botao")
	if _apelido_texto != null:
		_apelido_texto.text = _texto_apelido


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
