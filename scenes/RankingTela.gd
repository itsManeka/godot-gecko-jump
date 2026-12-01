class_name RankingTela
extends CanvasLayer

# Tela de ranking (handoff 4 e 5): titulo, Voltar, seletor de modo (setas + pilula), seletor de escopo, area de estado
# (carregando, offline, erro, vazio, Zen) e botao de apelido, em 360x640 com a safe area. Montada por codigo no molde de
# `PrivacidadeScreen` (a Stage a instancia e injeta o layout: `aplicar_layout`). `process_mode = ALWAYS`. Todo toque/clique
# e consumido. Botao aciona ao soltar com o dedo dentro do retangulo; Esc/P (acao `pause`) = Voltar. Texto sem acento.
# O seletor de modo e local da tela (nunca chama `Global.set_modo_jogo`). O pedido (`get_leaderboard` + `get_my_rank`)
# e numerado por geracao: trocar seletor, `Tentar de novo`, `abrir` e `fechar` abrem uma geracao nova e a resposta de
# geracao antiga e ignorada; nada espera a rede para sair (`voltar` e emitido na hora). Tela desligada
# (`RankingService.ligado == false`) cai direto em 5.3 sem chamar o addon; Zen abre em 5.6 sem pedido.
# Com pedido em voo, `fechar` so esconde: nao libere o no (`queue_free`) antes da resposta chegar.
# Lista (handoff 4.3, 4.4, 5.7 e 5.8): `_montar_lista()` e `_limpar_lista()` rodam ao entrar/sair do estado LISTA. A area
# rolavel (clip) tem `L = U - 356` com rodape de posicao (jogador fora do top ou sem posicao) e `U - 310` sem ele; com
# `U < 492` o rodape e dispensado (quatro linhas). Rolagem por arrasto vertical (acima do limiar, sem inercia) e por
# `ui_up|ui_down` com a lista focada (34 px; no limite o foco passa adiante). Diario ja enviado (5.8): faixa de aviso
# de 80 px e lista mais curta. `resultado_lista()` e `resultado_meu_rank()` expoem a resposta ja classificada.

# Emitido por Voltar e pela acao `pause` com a tela aberta (quem a abriu chama `fechar`).
signal voltar
# Emitido pelo botao de apelido (a Stage abre o dialogo).
signal apelido_pedido

enum Item { VOLTAR, PILULA, ESC_GERAL, ESC_SEMANA, ESC_HOJE, LISTA, TENTAR, APELIDO, SETA_ESQ, SETA_DIR }

# Acima da Privacidade (12 = ela mesma, nunca coexistem) e abaixo do dialogo de apelido (ApelidoDialogo.CAMADA = 14).
const CAMADA: int = 12
const COR_FUNDO: Color = UiHelpers.COR_FUNDO_TELA

# Ordem de foco 4.4 (as setas nao entram).
const ORDEM_FOCO: Array[int] = [
	Item.VOLTAR, Item.PILULA, Item.ESC_GERAL, Item.ESC_SEMANA, Item.ESC_HOJE, Item.LISTA, Item.TENTAR, Item.APELIDO
]
const ITENS_ESCOPO: Array[int] = [Item.ESC_GERAL, Item.ESC_SEMANA, Item.ESC_HOJE]
const ESCOPOS_ID: Array[String] = ["all", "weekly", "daily"]
const ESCOPOS_ROTULO: Array[String] = ["Geral", "Semana", "Hoje"]
const ESCOPO_PADRAO: String = "all"
const LIMITE_LISTA: int = 20

const TEXTO_TITULO: String = "Ranking"
const TEXTO_VOLTAR: String = "Voltar"
const TEXTO_TENTAR: String = "Tentar de novo"
const TEXTO_CARREGANDO: String = "Carregando"
const TEXTO_OFFLINE_1: String = "Sem conexao"
const TEXTO_OFFLINE_2: String = "Confira sua internet."
const TEXTO_ERRO_1: String = "Servidor com problema"
const TEXTO_ERRO_2: String = "Tente em instantes."
const TEXTO_VAZIO_1: String = "Ninguem pontuou ainda"
const TEXTO_VAZIO_2: String = "Seja o primeiro!"
const TEXTO_ZEN_1: String = "Zen nao tem ranking"
const TEXTO_ZEN_2: String = "Sem recorde, sem pressa."
const PREFIXO_FOCO: String = "> "
const PONTOS_MAX: int = 3

# Medidas em px logicos de 360x640 (handoff 4.2), relativas a safe area. Largura/folga do escopo: RankingTelaConstantes.
const CONTEUDO_X: float = 24.0
const CONTEUDO_LARGURA: float = 312.0
const PAINEL_TOPO: float = 16.0
const PAINEL_MENOS: float = 34.0
const LARGURA: float = 360.0
const BOTAO_ALTURA: float = 52.0
const BOTAO_PADRAO_X: float = 32.0
const BOTAO_PADRAO_LARGURA: float = 296.0
const VOLTAR_LARGURA: float = 96.0
const VOLTAR_Y: float = 20.0
const TITULO_X: float = 128.0
const TITULO_LARGURA: float = 208.0
const TITULO_ALTURA: float = 60.0
const SETA_TAMANHO: float = 48.0
const SETA_Y: float = 90.0
const SETA_DIR_X: float = 288.0
const PILULA_X: float = 84.0
const PILULA_Y: float = 88.0
const PILULA_LARGURA: float = 192.0
const ESCOPO_Y: float = 152.0
const MARCA_LARGURA: float = 16.0
const MARCA_ALTURA: float = 8.0
const MARCA_Y: float = 208.0
const LISTA_Y: float = 228.0
const LISTA_MENOS: float = 310.0
const LINHA_ALTURA: float = 34.0
const LISTA_MENOS_COM_RODAPE: float = 356.0
const PISO_LINHAS: int = 4
const AVISO_ALTURA: float = 80.0
const TEXTO_JA_ENVIADO: String = "Ja enviado hoje"
const TEXTO_SEM_POSICAO: String = "Sem posicao ainda"
const APELIDO_DESDE_BASE: float = 70.0
const RODAPE_DESDE_BASE: float = 116.0
const MENSAGEM_1_Y: float = 12.0
const MENSAGEM_2_Y: float = 46.0
const TENTAR_Y: float = 104.0
const TAMANHO_TITULO: int = UiHelpers.TAMANHO_TITULO
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const CONTORNO_TITULO: int = 4
const CONTORNO_TEXTO: int = 2

# Dialogo de apelido aberto por cima: a tela nao trata nem consome entrada (a Stage liga e desliga).
var entrada_suspensa: bool = false
# Ranking ligado lido por `abrir()` do autoload, salvo quando `configurar_ranking` foi chamado.
var ranking_ligado: bool = false
# Seam de teste: objeto com `get_leaderboard(modo, escopo, limite)` e `get_my_rank(modo, escopo)` (corrotinas que
# devolvem `ChumGamesClient.Result`); null = autoload `ChumGames`.
var cliente: Object = null

var _ranking_injetado: bool = false
var _modos: Array[GameMode] = []
var _indice_modo: int = 0
var _escopo_escolhido: String = ESCOPO_PADRAO
var _estado: int = RankingTelaDados.Estado.CARREGANDO
var _geracao: int = 0
var _pontos: int = PONTOS_MAX
var _acumulado_ms: float = 0.0
var _resultado_lista: ChumGamesClient.Result = null
var _resultado_meu_rank: ChumGamesClient.Result = null
var _apelido: String = ""
var _aberta: bool = false
var _foco: int = Item.VOLTAR
var _toques: Dictionary = {}
var _pressionado: int = -1
var _layout_aplicado: bool = false
var _tamanho: Vector2 = Vector2.ZERO
var _rects: Dictionary = {}
var _rect_titulo: Rect2 = Rect2()
var _rect_painel: Rect2 = Rect2()
var _rect_lista: Rect2 = Rect2()
var _rect_rodape: Rect2 = Rect2()
var _rect_msg_1: Rect2 = Rect2()
var _rect_msg_2: Rect2 = Rect2()
var _ja_enviado: bool = false
var _ja_enviado_injetado: bool = false
var _util: float = 0.0
var _area: Rect2 = Rect2()
var _total: float = 0.0
var _deslocamento: float = 0.0
var _tem_rodape: bool = false
var _posicao: int = RankingTelaDados.Posicao.SEM_POSICAO
var _arrasto: Dictionary = {}
var _raiz_lista: Control = null
var _conteudo: Control = null
var _barra: ColorRect = null
var _raiz_rodape: Control = null
var _linhas_ui: Array[Dictionary] = []
var _rodape_ui: Dictionary = {}
var _fundo: ColorRect
var _painel: Panel
var _titulo: Label
var _msg_1: Label
var _msg_2: Label
var _marca: ColorRect
var _botoes: Dictionary = {}


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_modos = GameModes.lista(false)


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
	_titulo = UiHelpers.novo_label(TEXTO_TITULO, TAMANHO_TITULO, CONTORNO_TITULO, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_titulo)
	_msg_1 = UiHelpers.novo_label("", TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_msg_1)
	_msg_2 = UiHelpers.novo_label("", TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_msg_2)
	_marca = ColorRect.new()
	_marca.color = UiHelpers.COR_TEXTO
	_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_marca)
	for item: int in [
		Item.VOLTAR, Item.PILULA, Item.ESC_GERAL, Item.ESC_SEMANA, Item.ESC_HOJE, Item.TENTAR, Item.APELIDO
	]:
		_criar_botao(item, false)
	for item: int in [Item.SETA_ESQ, Item.SETA_DIR]:
		_criar_botao(item, true)
	if _layout_aplicado:
		_posicionar()
	_atualizar_visual()


func _process(delta: float) -> void:
	avancar_tempo(delta)


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Anima os pontos de `Carregando...` (um passo a cada `INTERVALO_PONTOS_MS`); so com a tela aberta e carregando.
func avancar_tempo(delta: float) -> void:
	if not _aberta or _estado != RankingTelaDados.Estado.CARREGANDO:
		return
	_acumulado_ms += delta * 1000.0
	var passos := int(_acumulado_ms / float(RankingTelaConstantes.INTERVALO_PONTOS_MS))
	if passos <= 0:
		return
	_acumulado_ms -= float(passos * RankingTelaConstantes.INTERVALO_PONTOS_MS)
	_pontos = (_pontos + passos) % (PONTOS_MAX + 1)
	_atualizar_visual()


# Processa um evento de entrada; devolve true se foi consumido (tela aberta consome todo toque).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberta or entrada_suspensa:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		_tratar_ponteiro(toque.index, toque.pressed, toque.position)
		return true
	if event is InputEventScreenDrag:
		var arrasto := event as InputEventScreenDrag
		_tratar_arrasto(arrasto.index, arrasto.position)
		return true
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		if mov.device == InputEvent.DEVICE_ID_EMULATION or not _toques.has(UiHelpers.DEDO_MOUSE):
			return false
		_tratar_arrasto(UiHelpers.DEDO_MOUSE, mov.position)
		return true
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Posiciona os blocos a partir do tamanho visivel e da safe area (conteudo ancorado em s_top + 16, altura U - 34).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_layout_aplicado = true
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	_util = util
	var y_c := s_top + PAINEL_TOPO
	_rect_painel = UiHelpers.rect_painel(Rect2(CONTEUDO_X, y_c, CONTEUDO_LARGURA, util - PAINEL_MENOS))
	_rect_titulo = Rect2(TITULO_X, y_c, TITULO_LARGURA, TITULO_ALTURA)
	_rects[Item.VOLTAR] = Rect2(CONTEUDO_X, s_top + VOLTAR_Y, VOLTAR_LARGURA, BOTAO_ALTURA)
	_rects[Item.SETA_ESQ] = Rect2(CONTEUDO_X, s_top + SETA_Y, SETA_TAMANHO, SETA_TAMANHO)
	_rects[Item.PILULA] = Rect2(PILULA_X, s_top + PILULA_Y, PILULA_LARGURA, BOTAO_ALTURA)
	_rects[Item.SETA_DIR] = Rect2(SETA_DIR_X, s_top + SETA_Y, SETA_TAMANHO, SETA_TAMANHO)
	for i in ITENS_ESCOPO.size():
		var x := CONTEUDO_X + float(i) * (RankingTelaConstantes.LARGURA_ESCOPO + RankingTelaConstantes.FOLGA_ESCOPO)
		_rects[ITENS_ESCOPO[i]] = Rect2(x, s_top + ESCOPO_Y, RankingTelaConstantes.LARGURA_ESCOPO, BOTAO_ALTURA)
	_rect_lista = Rect2(CONTEUDO_X, s_top + LISTA_Y, CONTEUDO_LARGURA, util - LISTA_MENOS)
	_rects[Item.LISTA] = _rect_lista
	_rect_rodape = Rect2(CONTEUDO_X, s_top + util - RODAPE_DESDE_BASE, CONTEUDO_LARGURA, LINHA_ALTURA)
	_rects[Item.APELIDO] = Rect2(
		BOTAO_PADRAO_X, s_top + util - APELIDO_DESDE_BASE, BOTAO_PADRAO_LARGURA, BOTAO_ALTURA
	)
	_rect_msg_1 = Rect2(CONTEUDO_X, _rect_lista.position.y + MENSAGEM_1_Y, CONTEUDO_LARGURA, LINHA_ALTURA)
	_rect_msg_2 = Rect2(CONTEUDO_X, _rect_lista.position.y + MENSAGEM_2_Y, CONTEUDO_LARGURA, LINHA_ALTURA)
	_rects[Item.TENTAR] = Rect2(
		BOTAO_PADRAO_X, _rect_lista.position.y + TENTAR_Y, BOTAO_PADRAO_LARGURA, BOTAO_ALTURA
	)
	if _fundo != null:
		_posicionar()
		_atualizar_visual()
		if _estado == RankingTelaDados.Estado.LISTA and _resultado_lista != null:
			_montar_lista()
			_atualizar_visual()


# Abre a tela. `modo_id` vazio = modo escolhido no menu; `escopo` = `all|weekly|daily` (invalido vira `all`). O Diario
# forca `daily` e o Zen abre em 5.6 sem pedido; fora disso faz o pedido ao servidor (ou cai em 5.3 se desligado).
func abrir(modo_id: String = "", escopo: String = ESCOPO_PADRAO) -> void:
	if not _ranking_injetado:
		ranking_ligado = RankingService.ligado
	var id := modo_id if not modo_id.is_empty() else String(Global.get_modo_jogo())
	_indice_modo = _indice_do_modo(id)
	_escopo_escolhido = escopo if ESCOPOS_ID.has(escopo) else ESCOPO_PADRAO
	if not _ja_enviado_injetado:
		_ja_enviado = RankingService.ja_enviado_hoje()
	_aberta = true
	_toques.clear()
	_arrasto.clear()
	_pressionado = -1
	_foco = Item.VOLTAR
	visible = true
	_pedir()


# Fecha a tela e cancela o pedido em voo: a resposta tardia nao altera nada.
func fechar() -> void:
	_geracao = _geracao + 1
	entrada_suspensa = false
	_aberta = false
	_toques.clear()
	_arrasto.clear()
	_pressionado = -1
	visible = false


# Fixa se o ranking esta ligado (Stage e testes); sem isso `abrir` le o autoload `RankingService`.
func configurar_ranking(ligado: bool) -> void:
	ranking_ligado = ligado
	_ranking_injetado = true


# Fixa se o Diario do dia ja foi enviado (5.8); sem isso `abrir` le `RankingService.ja_enviado_hoje()`.
func configurar_ja_enviado(enviado: bool) -> void:
	_ja_enviado = enviado
	_ja_enviado_injetado = true


# Rotulo do botao de apelido (regra de `RankingTelaDados.rotulo_botao_apelido`).
func definir_apelido(nome: String) -> void:
	_apelido = nome
	_atualizar_visual()


# Devolve o foco a um item habilitado (a Stage o usa ao fechar o dialogo de apelido).
func focar(item: int) -> void:
	if item_habilitado(item):
		_foco = item
		_atualizar_visual()


func esta_aberta() -> bool:
	return _aberta


func foco_atual() -> int:
	return _foco


func estado_atual() -> int:
	return _estado


func resultado_lista() -> ChumGamesClient.Result:
	return _resultado_lista


func resultado_meu_rank() -> ChumGamesClient.Result:
	return _resultado_meu_rank


func modo_id() -> String:
	return String(_modos[_indice_modo].id)


# Escopo efetivo do pedido (Diario = `daily`).
func escopo_atual() -> String:
	return RankingTelaDados.escopo_efetivo(modo_id(), _escopo_escolhido)


func rect_item(item: int) -> Rect2:
	return _rects.get(item, Rect2()) as Rect2


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_painel() -> Rect2:
	return _rect_painel


func rect_lista() -> Rect2:
	return _rect_lista


func rect_rodape() -> Rect2:
	return _rect_rodape


# Retangulo da marca de 16x8 abaixo do escopo escolhido (zero sem marca: Zen).
func rect_marca() -> Rect2:
	var i := _indice_escopo_visual()
	if i < 0:
		return Rect2()
	var r: Rect2 = _rects[ITENS_ESCOPO[i]]
	return Rect2(
		r.position.x + (r.size.x - MARCA_LARGURA) / 2.0, _rect_lista.position.y - LISTA_Y + MARCA_Y, MARCA_LARGURA, MARCA_ALTURA
	)


func texto_mensagem_1() -> String:
	return _mensagem(1)


func texto_mensagem_2() -> String:
	return _mensagem(2)


# Item aceita acao: escopos fora do Diario e do Zen, lista so com a lista, `Tentar de novo` so em 5.3/5.4; o resto sempre.
func item_habilitado(item: int) -> bool:
	if ITENS_ESCOPO.has(item):
		return not _escopo_travado()
	if item == Item.LISTA:
		return _estado == RankingTelaDados.Estado.LISTA
	if item == Item.TENTAR:
		return _estado == RankingTelaDados.Estado.OFFLINE or _estado == RankingTelaDados.Estado.ERRO
	return true


# Texto do botao sem o marcador de foco.
func texto_item(item: int) -> String:
	if item == Item.VOLTAR:
		return TEXTO_VOLTAR
	if item == Item.PILULA:
		return _modos[_indice_modo].rotulo
	if ITENS_ESCOPO.has(item):
		return ESCOPOS_ROTULO[ITENS_ESCOPO.find(item)]
	if item == Item.TENTAR:
		return TEXTO_TENTAR
	if item == Item.APELIDO:
		return RankingTelaDados.rotulo_botao_apelido(_apelido)
	if item == Item.SETA_ESQ:
		return "<"
	if item == Item.SETA_DIR:
		return ">"
	return ""


# Aviso 5.8 (Diario ja enviado) ativo: so com a lista na tela.
func aviso_5_8_visivel() -> bool:
	return (
		_estado == RankingTelaDados.Estado.LISTA
		and modo_id() == RankingTelaDados.MODO_DIARIO
		and _ja_enviado
	)


# Retangulo da area rolavel (zero sem lista montada).
func rect_area_lista() -> Rect2:
	return _area


# Rodape de posicao reservado (jogador fora do top ou sem posicao, e altura suficiente: piso de 4 linhas).
func rodape_visivel() -> bool:
	return _tem_rodape


func total_linhas() -> int:
	return _linhas_ui.size()


# Linhas inteiras visiveis na area rolavel (`floor(L / 34)`, no maximo as linhas existentes).
func linhas_inteiras_visiveis() -> int:
	return mini(_linhas_ui.size(), floori(_area.size.y / LINHA_ALTURA))


func deslocamento() -> float:
	return _deslocamento


# Deslocamento maximo da lista: `max(0, linhas * 34 - L)`.
func deslocamento_maximo() -> float:
	return maxf(0.0, _total - _area.size.y)


func definir_deslocamento(valor: float) -> void:
	_deslocamento = clampf(valor, 0.0, deslocamento_maximo())
	if _conteudo != null:
		_conteudo.position = Vector2(0.0, -_deslocamento)
	_atualizar_barra()


# Barra de rolagem (4 px; 8 px com a lista focada); zero se nao ha o que rolar.
func rect_barra() -> Rect2:
	var maximo := deslocamento_maximo()
	if _raiz_lista == null or maximo <= 0.0:
		return Rect2()
	var largura := RankingTelaConstantes.BARRA_COM_FOCO if _foco == Item.LISTA else RankingTelaConstantes.BARRA_SEM_FOCO
	var altura := minf(_area.size.y, maxf(LINHA_ALTURA, _area.size.y * _area.size.y / _total))
	var y := _area.position.y + (_area.size.y - altura) * _deslocamento / maximo
	return Rect2(_area.position.x + CONTEUDO_LARGURA - largura, y, largura, altura)


# Textos da linha `indice` da lista: [marcador, posicao, apelido, pontos].
func textos_linha(indice: int) -> Array[String]:
	return _textos_de(_linhas_ui[indice])


# Linhas da lista com a faixa de destaque do jogador.
func faixas_na_lista() -> int:
	var n := 0
	for linha: Dictionary in _linhas_ui:
		if linha["faixa"] != null:
			n += 1
	return n


# Textos do rodape: [marcador, posicao, apelido, pontos], ou `Sem posicao ainda`; vazio sem rodape.
func textos_rodape() -> Array[String]:
	if _rodape_ui.is_empty():
		return []
	return _textos_de(_rodape_ui)


# Retangulo global do no do rodape (zero sem rodape): prova que rolar a lista nao o move.
func rect_rodape_no() -> Rect2:
	if _raiz_rodape == null:
		return Rect2()
	return _raiz_rodape.get_global_rect()


func rodape_tem_faixa() -> bool:
	return not _rodape_ui.is_empty() and _rodape_ui["faixa"] != null


# Monta a area rolavel, o destaque do jogador e o rodape a partir de `_resultado_lista` (handoff 4.1, 4.3, 5.7, 5.8).
func _montar_lista() -> void:
	_limpar_lista()
	if _resultado_lista == null or _fundo == null or not _layout_aplicado:
		return
	var linhas := RankingTelaDados.linhas(_resultado_lista, _resultado_meu_rank)
	_posicao = RankingTelaDados.posicao_do_jogador(_resultado_lista, _resultado_meu_rank)
	_tem_rodape = (
		_posicao != RankingTelaDados.Posicao.NO_TOP
		and _util - LISTA_MENOS_COM_RODAPE >= float(PISO_LINHAS) * LINHA_ALTURA
	)
	var altura := _util - (LISTA_MENOS_COM_RODAPE if _tem_rodape else LISTA_MENOS)
	var topo := _rect_lista.position.y
	if aviso_5_8_visivel():
		topo += AVISO_ALTURA
		altura -= AVISO_ALTURA
	_area = Rect2(CONTEUDO_X, topo, CONTEUDO_LARGURA, altura)
	_total = float(linhas.size()) * LINHA_ALTURA
	_deslocamento = 0.0
	_raiz_lista = Control.new()
	_raiz_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.position = _area.position
	_raiz_lista.size = _area.size
	var recorte := Control.new()
	recorte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recorte.clip_contents = true
	recorte.size = _area.size
	_raiz_lista.add_child(recorte)
	_conteudo = Control.new()
	_conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_conteudo.size = Vector2(CONTEUDO_LARGURA, _total)
	recorte.add_child(_conteudo)
	for i in linhas.size():
		var linha: Dictionary = linhas[i]
		var marcador: String = RankingTelaDados.MARCA_VOCE if linha["voce"] else ""
		var textos: Array[String] = [marcador, str(linha["rank_texto"]), str(linha["apelido"]), str(linha["pontos"])]
		_linhas_ui.append(_criar_linha(_conteudo, float(i) * LINHA_ALTURA, textos, bool(linha["voce"])))
	_barra = ColorRect.new()
	_barra.color = UiHelpers.COR_TEXTO
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.add_child(_barra)
	add_child(_raiz_lista)
	if _tem_rodape:
		_montar_rodape()
	_atualizar_barra()


# Rodape fixo (fora da area rolavel): `+ #137 Voce 1.240` ou o aviso `Sem posicao ainda` (5.7).
func _montar_rodape() -> void:
	_raiz_rodape = Control.new()
	_raiz_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_rodape.position = _rect_rodape.position
	_raiz_rodape.size = _rect_rodape.size
	add_child(_raiz_rodape)
	if _posicao == RankingTelaDados.Posicao.FORA_DO_TOP:
		var rank := RankingTelaDados.rank_do_jogador(_resultado_meu_rank)
		var pontos := RankingTelaDados.pontos_do_jogador(_resultado_meu_rank)
		var textos: Array[String] = [
			RankingTelaDados.MARCA_VOCE,
			RankingTelaDados.texto_posicao(rank),
			RankingTelaDados.TEXTO_VOCE,
			RankingTelaDados.formatar_pontos(pontos)
		]
		_rodape_ui = _criar_linha(_raiz_rodape, 0.0, textos, true)
		return
	var aviso := _novo_texto(
		_raiz_rodape,
		TEXTO_SEM_POSICAO,
		RankingTelaConstantes.COLUNA_POSICAO_X,
		0.0,
		CONTEUDO_LARGURA - RankingTelaConstantes.COLUNA_POSICAO_X,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	var rotulos: Array[Label] = [aviso]
	_rodape_ui = {"faixa": null, "textos": rotulos}


# Uma linha de 312x34 nas colunas do handoff 4.1; `textos` = [marcador, posicao, apelido, pontos]. Devolve os nos.
func _criar_linha(pai: Control, y: float, textos: Array[String], destaque: bool) -> Dictionary:
	var faixa: ColorRect = null
	if destaque:
		faixa = ColorRect.new()
		faixa.color = UiHelpers.COR_FUNDO_OVERLAY
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faixa.position = Vector2(0.0, y)
		faixa.size = Vector2(RankingTelaConstantes.LARGURA_LINHA, LINHA_ALTURA)
		pai.add_child(faixa)
	var apelido := RankingTelaDados.formatar_apelido_px(
		textos[2], UiHelpers.FONTE, TAMANHO_TEXTO, RankingTelaConstantes.COLUNA_APELIDO_W
	)
	var rotulos: Array[Label] = [
		_novo_texto(
			pai,
			textos[0],
			RankingTelaConstantes.COLUNA_MARCADOR_X,
			y,
			RankingTelaConstantes.COLUNA_MARCADOR_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			textos[1],
			RankingTelaConstantes.COLUNA_POSICAO_X,
			y,
			RankingTelaConstantes.COLUNA_POSICAO_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			apelido,
			RankingTelaConstantes.COLUNA_APELIDO_X,
			y,
			RankingTelaConstantes.COLUNA_APELIDO_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			textos[3],
			RankingTelaConstantes.COLUNA_PONTOS_X,
			y,
			RankingTelaConstantes.COLUNA_PONTOS_W,
			HORIZONTAL_ALIGNMENT_RIGHT
		),
	]
	return {"faixa": faixa, "textos": rotulos}


func _novo_texto(pai: Control, texto: String, x: float, y: float, largura: float, alinhamento: HorizontalAlignment) -> Label:
	var rotulo := UiHelpers.novo_label(texto, TAMANHO_TEXTO, CONTORNO_TEXTO, alinhamento)
	rotulo.position = Vector2(x, y)
	rotulo.size = Vector2(largura, LINHA_ALTURA)
	rotulo.clip_text = true
	pai.add_child(rotulo)
	return rotulo


func _textos_de(linha: Dictionary) -> Array[String]:
	var saida: Array[String] = []
	for rotulo: Label in linha["textos"]:
		saida.append(rotulo.text)
	return saida


# Remove o que `_montar_lista` criou (ao sair do estado LISTA ou antes de refazer).
func _limpar_lista() -> void:
	for no: Control in [_raiz_lista, _raiz_rodape]:
		if no != null and is_instance_valid(no):
			if no.get_parent() == self:
				remove_child(no)
			no.queue_free()
	_raiz_lista = null
	_raiz_rodape = null
	_conteudo = null
	_barra = null
	_linhas_ui.clear()
	_rodape_ui = {}
	_arrasto.clear()
	_area = Rect2()
	_total = 0.0
	_deslocamento = 0.0
	_tem_rodape = false
	_posicao = RankingTelaDados.Posicao.SEM_POSICAO


func _atualizar_barra() -> void:
	if _barra == null:
		return
	var r := rect_barra()
	_barra.visible = r.size.x > 0.0
	_barra.position = r.position - _area.position
	_barra.size = r.size


# Mensagens: no 5.8 as duas linhas ocupam a faixa de aviso (228..296); nos outros estados, o miolo da lista.
func _posicionar_mensagens() -> void:
	if _msg_1 == null:
		return
	var aviso := aviso_5_8_visivel()
	var y1 := _rect_lista.position.y if aviso else _rect_msg_1.position.y
	var y2 := _rect_lista.position.y + LINHA_ALTURA if aviso else _rect_msg_2.position.y
	_msg_1.position = Vector2(_rect_msg_1.position.x, y1)
	_msg_2.position = Vector2(_rect_msg_2.position.x, y2)


# Arrasto vertical dentro da area rolavel: abaixo do limiar nao rola; acima o conteudo segue o dedo, sem inercia.
func _tratar_arrasto(dedo: int, pos: Vector2) -> void:
	if _arrasto.is_empty() or int(_arrasto["dedo"]) != dedo:
		return
	var dy := pos.y - float(_arrasto["y"])
	if not bool(_arrasto["ativo"]):
		if absf(dy) < RankingTelaConstantes.LIMIAR_ARRASTO_VERTICAL:
			return
		_arrasto["ativo"] = true
	definir_deslocamento(float(_arrasto["desloc"]) - dy)


func _iniciar_arrasto(dedo: int, pos: Vector2) -> void:
	if _raiz_lista != null and _area.has_point(pos):
		_arrasto = {"dedo": dedo, "y": pos.y, "desloc": _deslocamento, "ativo": false}


# `ui_up|ui_down` com a lista focada rolam 1 linha (34 px); true se rolou, false no limite (o foco passa adiante).
func _rolar_lista(passo: int) -> bool:
	if _estado != RankingTelaDados.Estado.LISTA or _raiz_lista == null:
		return false
	var antes := _deslocamento
	definir_deslocamento(_deslocamento + float(passo) * LINHA_ALTURA)
	return not is_equal_approx(antes, _deslocamento)


func _escopo_travado() -> bool:
	var id := modo_id()
	return id == RankingTelaDados.MODO_ZEN or id == RankingTelaDados.MODO_DIARIO


func _indice_escopo_visual() -> int:
	if modo_id() == RankingTelaDados.MODO_ZEN:
		return -1
	return ESCOPOS_ID.find(escopo_atual())


func _indice_do_modo(id: String) -> int:
	for i in _modos.size():
		if String(_modos[i].id) == id:
			return i
	return 0


func _mensagem(linha: int) -> String:
	var par: Array[String] = ["", ""]
	if _estado == RankingTelaDados.Estado.CARREGANDO:
		par = [TEXTO_CARREGANDO + ".".repeat(_pontos), ""]
	elif _estado == RankingTelaDados.Estado.OFFLINE:
		par = [TEXTO_OFFLINE_1, TEXTO_OFFLINE_2]
	elif _estado == RankingTelaDados.Estado.ERRO:
		par = [TEXTO_ERRO_1, TEXTO_ERRO_2]
	elif _estado == RankingTelaDados.Estado.VAZIO:
		par = [TEXTO_VAZIO_1, TEXTO_VAZIO_2]
	elif _estado == RankingTelaDados.Estado.ZEN:
		par = [TEXTO_ZEN_1, TEXTO_ZEN_2]
	elif aviso_5_8_visivel():
		var agora := int(Time.get_unix_time_from_system())
		var bias := int(Time.get_time_zone_from_system()["bias"])
		par = [TEXTO_JA_ENVIADO, RankingTelaDados.texto_proximo_envio(agora, bias)]
	return par[linha - 1]


func _cliente() -> Object:
	return cliente if cliente != null else ChumGames


# Abre uma geracao nova de pedido e decide o estado: Zen (sem pedido), desligado (5.3 direto) ou carregando.
func _pedir() -> void:
	_geracao += 1
	_resultado_lista = null
	_resultado_meu_rank = null
	_limpar_lista()
	var id := modo_id()
	if id == RankingTelaDados.MODO_ZEN:
		_definir_estado(RankingTelaDados.Estado.ZEN)
		return
	if not ranking_ligado:
		_definir_estado(RankingTelaDados.Estado.OFFLINE)
		return
	_pontos = PONTOS_MAX
	_acumulado_ms = 0.0
	_definir_estado(RankingTelaDados.Estado.CARREGANDO)
	# Fire-and-forget: o envio vai para o fim do frame (o Godot nao deixa chamar corrotina sem `await`).
	_executar.call_deferred(_geracao, id, escopo_atual())


func _executar(geracao: int, id: String, escopo: String) -> void:
	if not _vigente(geracao):
		return
	var origem := _cliente()
	var bruto_lista: Variant = await origem.get_leaderboard(id, escopo, LIMITE_LISTA)
	if not _vigente(geracao):
		return
	var lista := bruto_lista as ChumGamesClient.Result
	var estado := RankingTelaDados.estado_da_tela(false, false, lista)
	var meu: ChumGamesClient.Result = null
	if estado == RankingTelaDados.Estado.LISTA:
		var bruto_meu: Variant = await origem.get_my_rank(id, escopo)
		if not _vigente(geracao):
			return
		meu = bruto_meu as ChumGamesClient.Result
	# Cancelamento que nao foi nosso (SEM_MUDANCA com geracao vigente): tratado como sem conexao, com `Tentar de novo`.
	if estado == RankingTelaDados.SEM_MUDANCA:
		estado = RankingTelaDados.Estado.OFFLINE
	_resultado_lista = lista
	_resultado_meu_rank = meu
	_definir_estado(estado)


func _vigente(geracao: int) -> bool:
	return geracao == _geracao


func _definir_estado(novo: int) -> void:
	var era_lista := _estado == RankingTelaDados.Estado.LISTA
	_estado = novo
	if era_lista and novo != RankingTelaDados.Estado.LISTA:
		_limpar_lista()
	_normalizar_foco()
	_atualizar_visual()
	if novo == RankingTelaDados.Estado.LISTA:
		_montar_lista()


func _trocar_modo(passo: int) -> void:
	_indice_modo = (_indice_modo + passo + _modos.size()) % _modos.size()
	UiSfx.focus()
	_pedir()


func _escolher_escopo(item: int) -> void:
	if not item_habilitado(item):
		return
	var id: String = ESCOPOS_ID[ITENS_ESCOPO.find(item)]
	if id == _escopo_escolhido:
		return
	_escopo_escolhido = id
	UiSfx.click()
	_pedir()


func _normalizar_foco() -> void:
	if item_habilitado(_foco):
		return
	if _foco == Item.TENTAR:
		_foco = Item.PILULA
	else:
		_foco = _proximo_foco(_foco, 1)


# Proximo item habilitado da ordem de foco a partir do atual (+1 ui_down, -1 ui_up). Voltar garante ao menos um.
func _proximo_foco(atual: int, passo: int) -> int:
	var i := ORDEM_FOCO.find(atual)
	for _n in ORDEM_FOCO.size():
		i = (i + passo + ORDEM_FOCO.size()) % ORDEM_FOCO.size()
		if item_habilitado(ORDEM_FOCO[i]):
			return ORDEM_FOCO[i]
	return Item.VOLTAR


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
	if event.is_action_pressed("ui_left"):
		_lateral(-1)
		return true
	if event.is_action_pressed("ui_right"):
		_lateral(1)
		return true
	if event.is_action_pressed("ui_accept"):
		_acionar(_foco)
		return true
	return false


func _mover_foco(passo: int) -> void:
	if _foco == Item.LISTA and _rolar_lista(passo):
		return
	var antes := _foco
	_foco = _proximo_foco(_foco, passo)
	if _foco != antes:
		UiSfx.focus()
	_atualizar_visual()


# `ui_left`/`ui_right`: ciclam o modo com a pilula focada e andam entre os escopos habilitados com um escopo focado.
func _lateral(passo: int) -> void:
	if _foco == Item.PILULA:
		_trocar_modo(passo)
		return
	var i := ITENS_ESCOPO.find(_foco)
	if i < 0:
		return
	var destino := i + passo
	if destino < 0 or destino >= ITENS_ESCOPO.size():
		return
	_foco = ITENS_ESCOPO[destino]
	UiSfx.focus()
	_atualizar_visual()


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
		_iniciar_arrasto(dedo, pos)
		_atualizar_visual()
		return
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	if not _arrasto.is_empty() and int(_arrasto["dedo"]) == dedo:
		_arrasto.clear()
	_pressionado = -1
	_atualizar_visual()
	if inicio != -1 and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)


func _acionar(item: int) -> void:
	if not item_habilitado(item):
		return
	if item == Item.VOLTAR:
		voltar.emit()
	elif item == Item.APELIDO:
		UiSfx.click()
		apelido_pedido.emit()
	elif item == Item.TENTAR:
		UiSfx.click()
		_pedir()
	elif item == Item.PILULA or item == Item.SETA_DIR:
		_trocar_modo(1)
	elif item == Item.SETA_ESQ:
		_trocar_modo(-1)
	elif ITENS_ESCOPO.has(item):
		_escolher_escopo(item)


func _item_em(pos: Vector2) -> int:
	for item: int in [
		Item.SETA_ESQ,
		Item.SETA_DIR,
		Item.VOLTAR,
		Item.PILULA,
		Item.ESC_GERAL,
		Item.ESC_SEMANA,
		Item.ESC_HOJE,
		Item.TENTAR,
		Item.APELIDO
	]:
		if not _rects.has(item):
			continue
		if item == Item.TENTAR and not item_habilitado(item):
			continue
		if (_rects[item] as Rect2).has_point(pos):
			return item
	return -1


func _criar_botao(item: int, circular: bool) -> void:
	var moldura: Panel = null
	if not circular:
		moldura = _novo_panel(UiHelpers.estilo_botao("focus"))
		add_child(moldura)
	var painel := _novo_panel(UiHelpers.estilo_pausa() if circular else UiHelpers.estilo_botao("normal"))
	add_child(painel)
	var rotulo: Label
	if circular:
		rotulo = UiHelpers.novo_label(texto_item(item), TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		rotulo = UiHelpers.novo_rotulo_botao(texto_item(item), TAMANHO_TEXTO)
	painel.add_child(rotulo)
	_botoes[item] = {"moldura": moldura, "painel": painel, "rotulo": rotulo, "circular": circular}


func _posicionar() -> void:
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_msg_1.position = _rect_msg_1.position
	_msg_1.size = _rect_msg_1.size
	_msg_2.position = _rect_msg_2.position
	_msg_2.size = _rect_msg_2.size
	for item: int in _botoes:
		var info: Dictionary = _botoes[item]
		var r: Rect2 = _rects[item]
		if info["moldura"] != null:
			(info["moldura"] as Panel).position = r.position
			(info["moldura"] as Panel).size = r.size
		(info["painel"] as Panel).position = r.position
		(info["painel"] as Panel).size = r.size
		(info["rotulo"] as Label).size = r.size


func _atualizar_visual() -> void:
	if _botoes.is_empty() or not _layout_aplicado:
		return
	var selecionado := _indice_escopo_visual()
	for item: int in _botoes:
		var info: Dictionary = _botoes[item]
		var circular: bool = info["circular"]
		var habilitado := item_habilitado(item)
		var painel := info["painel"] as Panel
		var rotulo := info["rotulo"] as Label
		var apertado := _pressionado == item
		var foco := habilitado and _foco == item and not circular
		painel.visible = item != Item.TENTAR or habilitado
		if info["moldura"] != null:
			(info["moldura"] as Panel).visible = foco and painel.visible
		var estado := "normal"
		if ITENS_ESCOPO.has(item) and ITENS_ESCOPO.find(item) == selecionado:
			estado = "pressed"
		elif not habilitado:
			estado = "disabled"
		elif apertado:
			estado = "pressed"
		if circular:
			painel.add_theme_stylebox_override("panel", UiHelpers.estilo_pausa(apertado))
		else:
			painel.add_theme_stylebox_override("panel", UiHelpers.estilo_botao(estado))
		rotulo.text = (PREFIXO_FOCO if foco else "") + texto_item(item)
		rotulo.position = Vector2(0.0, 2.0 if estado == "pressed" else 0.0)
	_titulo.text = TEXTO_TITULO
	_msg_1.text = texto_mensagem_1()
	_msg_2.text = texto_mensagem_2()
	_posicionar_mensagens()
	_atualizar_barra()
	var marca := rect_marca()
	_marca.visible = selecionado >= 0
	_marca.position = marca.position
	_marca.size = marca.size


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
