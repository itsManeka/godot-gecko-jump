class_name RankingTela
extends CanvasLayer

# Tela de ranking no layout de `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (f752 T5): veu 0.85, botao de fechar
# (`icone-fechar` 48x48 em (304, 8)), titulo, seletor de modo (setas `icone-seta_esq/dir` 48x48 + nome `texto` 200x48), 3 abas
# `aba` 108x48 (a do escopo escolhido em estado `foco`), 8 linhas `linha` 344x44 com passo 48 e rodape em `base-44`. Montada por
# codigo no molde de `PrivacidadeScreen` (a Stage a instancia e injeta o layout: `aplicar_layout`; coordenadas relativas ao topo
# da safe area, bloco ancorado ao topo). `process_mode = ALWAYS`. Todo toque/clique e consumido. Botao aciona ao soltar com o
# dedo dentro do retangulo; Esc/P (acao `pause`) e o fechar emitem `voltar`. Movimento (f752 T6): o conteudo mora em `_raiz`
# (`entra_tela`/`sai_tela`, veu parado) e os botoes fazem `aperta`/`solta` por `UiHelpers.animar_pressao`.
# O seletor de modo e local da tela (nunca chama `Global.set_modo_jogo`). O pedido (`get_leaderboard` + `get_my_rank`)
# e numerado por geracao: trocar seletor, `Tentar de novo`, `abrir` e `fechar` abrem uma geracao nova e a resposta de
# geracao antiga e ignorada; nada espera a rede para sair (`voltar` e emitido na hora). Tela desligada
# (`RankingService.ligado == false`) cai direto em 5.3 sem chamar o addon; Zen abre em 5.6 sem pedido.
# Com pedido em voo, `fechar` so esconde: nao libere o no (`queue_free`) antes da resposta chegar.
# Lista: o estado de rolagem e as linhas vivem em `RankingLista` (filha desta tela); `_montar_lista()` e `_limpar_lista()` rodam
# ao entrar/sair do estado LISTA e delegam. A area rolavel tem 8 linhas (n x 48, ate `U - 240`); so a linha do jogador no
# top fica em estado `foco`; fora do top, com conta real e posicao conhecida (`get_my_rank`), a lista ganha no fim uma linha
# extra `#137 Você 1.240` tambem em `foco` (f847 T5.corr1; sem posicao, anonimo e Zen: nenhuma). Rolagem por arrasto vertical
# (acima do limiar, sem inercia) e por `ui_up|ui_down` com a lista focada (48 px; no limite o foco passa adiante). O rodape
# (`base-44`) e so o botao de apelido (alvo de 48 px ao redor do rodape), fixo desde a abertura (f847 T9.corr2); no Diario ja
# enviado leva `Próximo envio: N min` junto do apelido (se couber em 344 px) ou sozinho. A conta que muda com a tela aberta
# (entrou, saiu) refaz o pedido da lista e da posicao.
# `resultado_lista()` e `resultado_meu_rank()` expoem a resposta ja classificada.

# Emitido pelo fechar e pela acao `pause` com a tela aberta (quem a abriu chama `fechar`).
signal voltar
# Emitido pelo botao de apelido (a Stage abre o dialogo).
signal apelido_pedido
# Emitido pelo convite do rodape: "Entrar para aparecer" (sem conta real) ou "Verificar e-mail" (conta real nao verificada); a
# Stage abre a `ContaTela` no passo certo.
signal convite_pedido

enum Item { VOLTAR, PILULA, ESC_GERAL, ESC_SEMANA, ESC_HOJE, LISTA, TENTAR, APELIDO, SETA_ESQ, SETA_DIR, CONVITE }

# Acima da Privacidade (12 = ela mesma, nunca coexistem) e abaixo do dialogo de apelido (ApelidoDialogo.CAMADA = 14).
const CAMADA: int = 12
## Veu da tela (`ranking.yaml`: `veu #052018` a 0.85).
const COR_FUNDO: Color = Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.85)

# Ordem de foco 4.4 (as setas nao entram).
const ORDEM_FOCO: Array[int] = [
	Item.VOLTAR, Item.PILULA, Item.ESC_GERAL, Item.ESC_SEMANA, Item.ESC_HOJE, Item.LISTA, Item.TENTAR, Item.APELIDO,
	Item.CONVITE
]
const ITENS_ESCOPO: Array[int] = [Item.ESC_GERAL, Item.ESC_SEMANA, Item.ESC_HOJE]
const ESCOPOS_ID: Array[String] = ["all", "weekly", "daily"]
const ESCOPOS_ROTULO: Array[String] = ["Geral", "Semana", "Hoje"]
const ESCOPO_PADRAO: String = "all"
const LIMITE_LISTA: int = 20
# Modos cujo rotulo da tela leva acento (o rotulo do `GameModes` pode vir sem).
const ROTULOS_MODO: Dictionary = {"classico": "Clássico", "diario": "Diário"}

const TEXTO_TITULO: String = "Ranking"
const TEXTO_CONVITE: String = "Entrar para aparecer"
# Conta real com e-mail NAO verificado: o convite toma o lugar do apelido e leva ao passo Verificar e-mail (09 linha 45).
const TEXTO_CONVITE_VERIFICAR: String = "Verificar e-mail"
# Teto da espera pelo reenvio do recorde local (09 linha 44): passado ele a lista e pedida mesmo sem a resposta do envio.
const ESPERA_REENVIO_MS: int = 4000
const TEXTO_TENTAR: String = "Tentar de novo"
const TEXTO_CARREGANDO: String = "Carregando"
const TEXTO_OFFLINE_1: String = "Sem conexão"
const TEXTO_OFFLINE_2: String = "Confira sua internet."
const TEXTO_ERRO_1: String = "Servidor com problema"
const TEXTO_ERRO_2: String = "Tente em instantes."
const TEXTO_VAZIO_1: String = "Ninguém pontuou ainda"
const TEXTO_VAZIO_2: String = "Seja o primeiro!"
const TEXTO_ZEN_1: String = "Zen não tem ranking"
const TEXTO_ZEN_2: String = "Sem recorde, sem pressa."
const PREFIXO_FOCO: String = "> "
const SEPARADOR_RODAPE: String = " · "
const PONTOS_MAX: int = 3
const TIPO_BOTAO: String = "botao"
const TIPO_ABA: String = "aba"
const ICONE_FECHAR: String = "fechar"
const ICONE_SETA_ESQ: String = "seta_esq"
const ICONE_SETA_DIR: String = "seta_dir"

# Medidas em px logicos de 360x640 (`ranking.yaml`), relativas ao topo da safe area. Largura/folga do escopo antigo:
# `RankingTelaConstantes` (medicao de glifo); aqui valem as abas do yaml.
const CONTEUDO_X: float = RankingTelaConstantes.AREA_X
const CONTEUDO_LARGURA: float = RankingTelaConstantes.AREA_LARGURA
const LARGURA: float = 360.0
const BOTAO_ALTURA: float = 52.0
const BOTAO_PADRAO_X: float = 32.0
const BOTAO_PADRAO_LARGURA: float = 296.0
const FECHAR_X: float = 304.0
const FECHAR_Y: float = 8.0
const FECHAR_TAMANHO: float = 48.0
const TITULO_X: float = 80.0
const TITULO_Y: float = 8.0
const TITULO_LARGURA: float = 200.0
const TITULO_ALTURA: float = 48.0
const SETA_TAMANHO: float = 48.0
const SETA_Y: float = 72.0
const SETA_ESQ_X: float = 40.0
const SETA_DIR_X: float = 272.0
const PILULA_X: float = 80.0
const PILULA_Y: float = 72.0
const PILULA_LARGURA: float = 200.0
const PILULA_ALTURA: float = 48.0
const ABA_X: float = 8.0
const ABA_PASSO: float = 118.0
const ABA_Y: float = 132.0
const ABA_LARGURA: float = 108.0
const ABA_ALTURA: float = 48.0
const MARCA_LARGURA: float = 16.0
const MARCA_ALTURA: float = 8.0
const MARCA_Y: float = 182.0
const LISTA_Y: float = 192.0
const LINHA_ALTURA: float = RankingLista.LINHA_ALTURA
const LINHA_PASSO: float = RankingLista.LINHA_PASSO
const LINHAS_MAX: int = 8
const RODAPE_DESDE_BASE: float = 44.0
const RODAPE_ALTURA: float = 28.0
const APELIDO_DESDE_BASE: float = 52.0
const APELIDO_ALTURA: float = 48.0
# Convite `Entrar para aparecer` (`ranking_convite.yaml`: `base-64`, 344x48): ocupa o lugar do rodape sem conta real
const CONVITE_DESDE_BASE: float = 64.0
const CONVITE_ALTURA: float = 48.0
# Folga entre a ultima linha da lista e o rodape: a lista so tem as linhas inteiras que cabem ate ela.
const LISTA_FOLGA_RODAPE: float = 8.0
const MENSAGEM_1_Y: float = 12.0
const MENSAGEM_2_Y: float = 60.0
const TENTAR_Y: float = 116.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO

# Dialogo de apelido aberto por cima: a tela nao trata nem consome entrada (a Stage liga e desliga).
var entrada_suspensa: bool = false
# Ranking ligado lido por `abrir()` do autoload, salvo quando `configurar_ranking` foi chamado.
var ranking_ligado: bool = false
# Conta real (`is_real_account`) lida por `abrir()` do servico ligado, salvo quando `configurar_conta` foi chamado. Padrao
# verdadeiro: conta desconhecida (servico desligado) nao convida ninguem a entrar.
var conta_real: bool = true
# E-mail da conta verificado, lido como `conta_real`. Padrao verdadeiro: conta desconhecida nao convida a verificar nada.
var conta_verificada: bool = true
# Seam de teste: objeto com `reenvio_pendente() -> bool`, o sinal `reenvio_recorde_concluido` e (opcional, ausente = falso)
# `lista_fresca() -> bool`; null = autoload `RankingService`.
var reenvio: Object = null
# Seam de teste: objeto com `get_leaderboard(modo, escopo, limite, fresco)` (4o argumento = `lista_fresca()` da fonte do reenvio) e `get_my_rank(modo, escopo)` (corrotinas que
# devolvem `ChumGamesClient.Result`); null = autoload `ChumGames`.
var cliente: Object = null
# Seam de teste: `Callable` sem argumentos que devolve os segundos Unix "de agora" (rodape do Diario); invalido = relogio do sistema.
var relogio: Callable = Callable()

var _ranking_injetado: bool = false
var _conta_injetada: bool = false
var _safe: Rect2 = Rect2()
var _modos: Array[GameMode] = []
var _indice_modo: int = 0
var _escopo_escolhido: String = ESCOPO_PADRAO
var _estado: int = RankingTelaDados.Estado.CARREGANDO
var _geracao: int = 0
# Pedido da lista seguro ate o reenvio do recorde local terminar (ou o teto `ESPERA_REENVIO_MS`): sem pedido em voo.
var _aguardando_reenvio: bool = false
var _espera_reenvio_ms: float = 0.0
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
var _rect_lista: Rect2 = Rect2()
var _rect_rodape: Rect2 = Rect2()
var _rect_msg_1: Rect2 = Rect2()
var _rect_msg_2: Rect2 = Rect2()
var _ja_enviado: bool = false
var _ja_enviado_injetado: bool = false
var _util: float = 0.0
var _lista: RankingLista = RankingLista.new()
var _fundo: ColorRect
var _raiz: Control
var _tweens: Array[Tween] = []
var _titulo: Label
var _msg_1: Label
var _msg_2: Label
var _pilula: Label
var _rodape: Label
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
	# Conteudo numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_titulo = UiHelpers.novo_label_placa(TEXTO_TITULO, "titulo")
	_raiz.add_child(_titulo)
	_msg_1 = UiHelpers.novo_label_placa("", "texto")
	_raiz.add_child(_msg_1)
	_msg_2 = UiHelpers.novo_label_placa("", "texto")
	_raiz.add_child(_msg_2)
	_pilula = UiHelpers.novo_label_placa("", "texto")
	_raiz.add_child(_pilula)
	_rodape = UiHelpers.novo_label_placa("", "texto")
	_raiz.add_child(_rodape)
	_marca = ColorRect.new()
	_marca.color = UiHelpers.COR_TEXTO
	_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_marca)
	_criar_botao(Item.VOLTAR, TIPO_BOTAO, ICONE_FECHAR)
	_criar_botao(Item.SETA_ESQ, TIPO_BOTAO, ICONE_SETA_ESQ)
	_criar_botao(Item.SETA_DIR, TIPO_BOTAO, ICONE_SETA_DIR)
	for item: int in ITENS_ESCOPO:
		_criar_botao(item, TIPO_ABA)
	_criar_botao(Item.TENTAR, TIPO_BOTAO)
	_criar_botao(Item.CONVITE, TIPO_BOTAO)
	_raiz.add_child(_lista)
	if _layout_aplicado:
		_posicionar()
	_atualizar_visual()


func _notification(what: int) -> void:
	# Tela liberada sem nunca ter entrado na arvore: a lista ainda nao tem pai e ninguem a liberaria.
	if what == NOTIFICATION_PREDELETE and _lista != null and is_instance_valid(_lista) and _lista.get_parent() == null:
		_lista.free()


func _process(delta: float) -> void:
	avancar_tempo(delta)


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Anima os pontos de `Carregando...` (um passo a cada `INTERVALO_PONTOS_MS`); so com a tela aberta e carregando.
func avancar_tempo(delta: float) -> void:
	if _aberta and _aguardando_reenvio:
		_espera_reenvio_ms += delta * 1000.0
		if _espera_reenvio_ms >= float(ESPERA_REENVIO_MS):
			_pedir()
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


# Posiciona os blocos a partir do tamanho visivel e da safe area (conteudo ancorado em `s_top`, rodape em `base - 44`).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_safe = safe
	_layout_aplicado = true
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	_util = util
	_rect_titulo = Rect2(TITULO_X, s_top + TITULO_Y, TITULO_LARGURA, TITULO_ALTURA)
	_rects[Item.VOLTAR] = Rect2(FECHAR_X, s_top + FECHAR_Y, FECHAR_TAMANHO, FECHAR_TAMANHO)
	_rects[Item.SETA_ESQ] = Rect2(SETA_ESQ_X, s_top + SETA_Y, SETA_TAMANHO, SETA_TAMANHO)
	_rects[Item.PILULA] = Rect2(PILULA_X, s_top + PILULA_Y, PILULA_LARGURA, PILULA_ALTURA)
	_rects[Item.SETA_DIR] = Rect2(SETA_DIR_X, s_top + SETA_Y, SETA_TAMANHO, SETA_TAMANHO)
	for i in ITENS_ESCOPO.size():
		_rects[ITENS_ESCOPO[i]] = Rect2(ABA_X + float(i) * ABA_PASSO, s_top + ABA_Y, ABA_LARGURA, ABA_ALTURA)
	# 8 linhas (passo 48) em y=192; com a safe area curta so as linhas inteiras que cabem ate o rodape.
	# Com o convite (sem conta real) o rodape sobe para `base - 64`: a lista cede o lugar dele
	var rodape_desde_base := CONVITE_DESDE_BASE if _convite_reservado() else RODAPE_DESDE_BASE
	var linhas := clampi(floori((util - LISTA_Y - rodape_desde_base - LISTA_FOLGA_RODAPE + (LINHA_PASSO - LINHA_ALTURA)) / LINHA_PASSO), 1, LINHAS_MAX)
	_rect_lista = Rect2(CONTEUDO_X, s_top + LISTA_Y, CONTEUDO_LARGURA, float(linhas) * LINHA_PASSO)
	_rects[Item.LISTA] = _rect_lista
	_rect_rodape = Rect2(CONTEUDO_X, s_top + util - RODAPE_DESDE_BASE, CONTEUDO_LARGURA, RODAPE_ALTURA)
	_rects[Item.APELIDO] = Rect2(CONTEUDO_X, s_top + util - APELIDO_DESDE_BASE, CONTEUDO_LARGURA, APELIDO_ALTURA)
	_rects[Item.CONVITE] = Rect2(CONTEUDO_X, s_top + util - CONVITE_DESDE_BASE, CONTEUDO_LARGURA, CONVITE_ALTURA)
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
	_ler_conta_do_servico()
	var id := modo_id if not modo_id.is_empty() else String(Global.get_modo_jogo())
	_indice_modo = _indice_do_modo(id)
	_escopo_escolhido = escopo if ESCOPOS_ID.has(escopo) else ESCOPO_PADRAO
	if not _ja_enviado_injetado:
		_ja_enviado = RankingService.ja_enviado_hoje()
	_aberta = true
	_toques.clear()
	_lista.cancelar_arrasto()
	_pressionado = -1
	_foco = Item.VOLTAR
	_parar_tweens()
	visible = true
	_ouvir_reenvio()
	_pedir()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f752 T6); o consumo de toque vale desde o 1o frame (`_aberta`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)


# Fecha a tela e cancela o pedido em voo: a resposta tardia nao altera nada. O conteudo apaga em `sai_tela.ms` e so depois
# a tela some; `imediato` = some na hora, sem a saida.
func fechar(imediato: bool = false) -> void:
	_geracao = _geracao + 1
	_aguardando_reenvio = false
	entrada_suspensa = false
	var estava_visivel := visible
	_aberta = false
	_toques.clear()
	_lista.cancelar_arrasto()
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


# Fixa se o ranking esta ligado (Stage e testes); sem isso `abrir` le o autoload `RankingService`.
func configurar_ranking(ligado: bool) -> void:
	ranking_ligado = ligado
	_ranking_injetado = true
	_reaplicar_layout()


# Fixa se o Diario do dia ja foi enviado (5.8); sem isso `abrir` le `RankingService.ja_enviado_hoje()`.
func configurar_ja_enviado(enviado: bool) -> void:
	_ja_enviado = enviado
	_ja_enviado_injetado = true


# Fixa se a conta e real (Stage e testes); sem isso `abrir` e `atualizar_conta` leem `RankingService.conta()`.
func configurar_conta(real: bool, verificada: bool = true) -> void:
	conta_real = real
	conta_verificada = verificada
	_conta_injetada = true
	_reaplicar_layout()


# A conta do servico mudou (entrou, saiu, apagou): refaz o convite sem reabrir a tela. Com a tela aberta e a conta real
# trocando de valor (entrou ou saiu), refaz tambem o pedido da lista e da posicao do modo/escopo abertos; a mesma conta nao
# recarrega nada. Entrou com reenvio do recorde local em voo (09 linha 44): o pedido espera o reenvio terminar (ou o teto de
# tempo) e sai UMA vez depois dele, para a 1a lista ja trazer o recorde local; sem reenvio pendente pede na hora.
func atualizar_conta() -> void:
	var era_real := conta_real
	_ler_conta_do_servico()
	_atualizar_visual()
	if _aberta and conta_real != era_real:
		_pedir(conta_real and _reenvio_pendente())


func _ler_conta_do_servico() -> void:
	if _conta_injetada or not RankingService.ligado:
		return
	var dados: Dictionary = RankingService.conta()
	var real := ContaAcoes.conta_real(dados)
	var verificada := ContaAcoes.email_verificado(dados)
	if real == conta_real and verificada == conta_verificada:
		return
	conta_real = real
	conta_verificada = verificada
	_reaplicar_layout()


# Fonte do reenvio do recorde local: o `reenvio` injetado ou o autoload `RankingService`.
func _fonte_reenvio() -> Object:
	return reenvio if reenvio != null else RankingService


func _reenvio_pendente() -> bool:
	return bool(_fonte_reenvio().reenvio_pendente())


# f847 T9.corr4 (09 linha 53): ha score proprio aceito na janela do cache HTTP da lista publica (`s-maxage=30`)? Entao todo pedido da
# lista (abertura, troca de modo/escopo, liberacao pelo reenvio, teto de tempo, Tentar de novo) fura o cache (`fresh`). Fonte sem
# `lista_fresca` (dubles antigos) = falso.
func _lista_fresca() -> bool:
	var fonte := _fonte_reenvio()
	if not fonte.has_method("lista_fresca"):
		return false
	return bool(fonte.lista_fresca())


func _ouvir_reenvio() -> void:
	var fonte := _fonte_reenvio()
	if not fonte.reenvio_recorde_concluido.is_connected(_on_reenvio_concluido):
		fonte.reenvio_recorde_concluido.connect(_on_reenvio_concluido)


# O reenvio terminou (SENT, QUEUED ou falha): libera o pedido que ficou seguro. Sem pedido seguro (tela fechada, conta que saiu,
# pedido ja liberado pelo teto) nao faz nada: nunca um 2o pedido.
func _on_reenvio_concluido() -> void:
	if not _aberta or not _aguardando_reenvio:
		return
	_pedir()


# O layout depende do convite (o rodape sobe 20 px): refaz com o tamanho e a safe area da ultima aplicacao
func _reaplicar_layout() -> void:
	if _layout_aplicado:
		aplicar_layout(_tamanho, _safe)


# Sem conta real e com o ranking ligado o convite ocupa o rodape (o layout reserva o lugar dele)
func _convite_reservado() -> bool:
	return ContaAcoes.entrar_visivel(ranking_ligado, conta_real) or convite_verificar()


# Conta real com e-mail nao verificado: o convite e "Verificar e-mail" (no lugar do apelido; leva ao passo Verificar e-mail).
func convite_verificar() -> bool:
	return ContaAcoes.reenviar_verificacao_visivel(ranking_ligado, conta_real, conta_verificada)


# Convite na tela: so com a lista (ou a lista vazia) a mostra; erro, carregando e Zen ficam sem ele
func convite_visivel() -> bool:
	return (
		_convite_reservado()
		and (_estado == RankingTelaDados.Estado.LISTA or _estado == RankingTelaDados.Estado.VAZIO)
	)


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


# Botao de fechar (`icone-fechar` 48x48).
func rect_voltar() -> Rect2:
	return rect_item(Item.VOLTAR)


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_lista() -> Rect2:
	return _rect_lista


# Rodape (`texto` 344x28 em `base - 44`): `Próximo envio: N min` no Diario ja enviado, o apelido nos demais casos.
func rect_rodape() -> Rect2:
	return _rect_rodape


# Retangulo da marca de 16x8 abaixo do escopo escolhido (zero sem marca: Zen). Nao e alvo de toque.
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


# Item aceita acao: escopos fora do Diario e do Zen, lista so com a lista, `Tentar de novo` so em 5.3/5.4, apelido so quando o
# rodape mostra o rotulo dele (nem o proximo envio do Diario ja enviado, nem a posicao do jogador); o resto sempre. A pilula do
# modo e so rotulo e foco de teclado (`ui_left`/`ui_right`): nao e alvo de toque.
func item_habilitado(item: int) -> bool:
	if ITENS_ESCOPO.has(item):
		return not _escopo_travado()
	if item == Item.LISTA:
		return _estado == RankingTelaDados.Estado.LISTA
	if item == Item.TENTAR:
		return _estado == RankingTelaDados.Estado.OFFLINE or _estado == RankingTelaDados.Estado.ERRO
	if item == Item.APELIDO:
		return not convite_visivel() and not aviso_5_8_visivel()
	if item == Item.CONVITE:
		return convite_visivel()
	return true


# Texto do botao sem o marcador de foco.
func texto_item(item: int) -> String:
	if item == Item.PILULA:
		return String(ROTULOS_MODO.get(modo_id(), _modos[_indice_modo].rotulo))
	if ITENS_ESCOPO.has(item):
		return ESCOPOS_ROTULO[ITENS_ESCOPO.find(item)]
	if item == Item.TENTAR:
		return TEXTO_TENTAR
	if item == Item.APELIDO:
		return RankingTelaDados.rotulo_botao_apelido(_apelido)
	if item == Item.CONVITE:
		return TEXTO_CONVITE_VERIFICAR if convite_verificar() else TEXTO_CONVITE
	return ""


# Estado do kit do item (peca `botao`/`aba`): a aba do escopo escolhido e `foco`, escopo travado e `desligado`, o toque em
# andamento e `apertado`; o resto `normal`.
func estado_item(item: int) -> String:
	var apertado := _pressionado == item
	if ITENS_ESCOPO.has(item):
		if ITENS_ESCOPO.find(item) == _indice_escopo_visual():
			return "foco"
		if not item_habilitado(item):
			return "desligado"
	return "apertado" if apertado else "normal"


# No do painel (estilo do kit) e do icone de um item de botao/aba; null nos itens sem no proprio (pilula, apelido, lista).
func painel_do_item(item: int) -> Panel:
	return (_botoes[item]["painel"] as Panel) if _botoes.has(item) else null


func icone_do_item(item: int) -> TextureRect:
	return (_botoes[item]["icone"] as TextureRect) if _botoes.has(item) else null


func rotulo_do_item(item: int) -> Label:
	return (_botoes[item]["rotulo"] as Label) if _botoes.has(item) else null


func rotulo_pilula() -> Label:
	return _pilula


func rotulo_rodape() -> Label:
	return _rodape


func rotulo_titulo() -> Label:
	return _titulo


# Aviso 5.8 (Diario ja enviado) ativo: so com a lista na tela. Troca o rodape para `Próximo envio: N min`.
func aviso_5_8_visivel() -> bool:
	return (
		_estado == RankingTelaDados.Estado.LISTA
		and modo_id() == RankingTelaDados.MODO_DIARIO
		and _ja_enviado
	)


# Texto do rodape sem o marcador de foco: o rotulo do botao de apelido, fixo desde a abertura (a posicao do jogador nao vem
# mais para ca: fora do top e a linha extra da lista). No aviso 5.8 o `Próximo envio` fica junto do apelido quando cabe, senao
# sozinho.
func texto_rodape() -> String:
	var apelido := texto_item(Item.APELIDO)
	if not aviso_5_8_visivel():
		return apelido
	var proximo := RankingTelaDados.texto_proximo_envio_em_min(_agora_unix())
	var junto := apelido + SEPARADOR_RODAPE + proximo
	return junto if _cabe_no_rodape(junto) else proximo


# Segundos Unix do relogio injetado (`relogio`), ou o do sistema.
func _agora_unix() -> int:
	if relogio.is_valid():
		return int(relogio.call())
	return int(Time.get_unix_time_from_system())


func _cabe_no_rodape(texto: String) -> bool:
	return UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAMANHO_TEXTO).x <= CONTEUDO_LARGURA


# Retangulo da area rolavel (zero sem lista montada).
func rect_area_lista() -> Rect2:
	return _lista.rect_area()


func total_linhas() -> int:
	return _lista.total_linhas()


# Linhas inteiras visiveis na area rolavel (no maximo as linhas existentes).
func linhas_inteiras_visiveis() -> int:
	return _lista.linhas_inteiras_visiveis()


func deslocamento() -> float:
	return _lista.deslocamento()


# Deslocamento maximo da lista: `max(0, linhas * 48 - L)`.
func deslocamento_maximo() -> float:
	return _lista.deslocamento_maximo()


func definir_deslocamento(valor: float) -> void:
	_sincronizar_foco_da_lista()
	_lista.definir_deslocamento(valor)


# Barra de rolagem (4 px; 8 px com a lista focada); zero se nao ha o que rolar.
func rect_barra() -> Rect2:
	_sincronizar_foco_da_lista()
	return _lista.rect_barra()


# Textos da linha `indice` da lista: [posicao, apelido, pontos].
func textos_linha(indice: int) -> Array[String]:
	return _lista.textos_linha(indice)


# Estado do kit (`foco` = jogador, `normal`) da linha `indice`.
func estado_linha(indice: int) -> String:
	return _lista.estado_linha(indice)


# Quantas linhas da lista estao em estado `foco` (0 ou 1).
func linhas_em_foco() -> int:
	return _lista.linhas_em_foco()


func painel_da_linha(indice: int) -> Panel:
	return _lista.painel_da_linha(indice)


func rotulos_da_linha(indice: int) -> Array[Label]:
	return _lista.rotulos_da_linha(indice)


# Decide a area e os textos a partir de `_resultado_lista` e monta a `RankingLista`. So a linha do jogador no top vai em `foco`.
func _montar_lista() -> void:
	_limpar_lista()
	if _resultado_lista == null or _fundo == null or not _layout_aplicado:
		return
	var linhas := RankingTelaDados.linhas(_resultado_lista, _resultado_meu_rank)
	var area := Rect2(CONTEUDO_X, _rect_lista.position.y, CONTEUDO_LARGURA, _rect_lista.size.y)
	var linhas_ui: Array[Dictionary] = []
	for linha: Dictionary in linhas:
		var textos: Array[String] = [str(linha["rank"]), str(linha["apelido"]), str(linha["pontos"])]
		linhas_ui.append({"textos": textos, "voce": bool(linha["voce"]), "completo": str(linha["apelido_completo"])})
	# Fora do top, com conta real: a posicao do jogador vira a ultima linha da lista (`#N Você <pontos>`, em `foco`)
	var fora := RankingTelaDados.linha_fora_do_top(_resultado_lista, _resultado_meu_rank)
	if conta_real and not fora.is_empty():
		var textos_fora: Array[String] = ["", str(fora["apelido"]), str(fora["pontos"])]
		linhas_ui.append({"textos": textos_fora, "voce": true, "completo": str(fora["apelido"])})
	_sincronizar_foco_da_lista()
	_lista.montar(area, linhas_ui)


# Remove o que `_montar_lista` criou (ao sair do estado LISTA ou antes de refazer).
func _limpar_lista() -> void:
	_lista.limpar()


# A barra de rolagem alarga com a lista focada: a `RankingLista` nao conhece o foco da tela.
func _sincronizar_foco_da_lista() -> void:
	_lista.com_foco = _foco == Item.LISTA


# Arrasto vertical dentro da area rolavel: abaixo do limiar nao rola; acima o conteudo segue o dedo, sem inercia.
func _tratar_arrasto(dedo: int, pos: Vector2) -> void:
	_sincronizar_foco_da_lista()
	_lista.tratar_arrasto(dedo, pos)


func _iniciar_arrasto(dedo: int, pos: Vector2) -> void:
	_lista.iniciar_arrasto(dedo, pos)


# `ui_up|ui_down` com a lista focada rolam 1 linha (48 px); true se rolou, false no limite (o foco passa adiante).
func _rolar_lista(passo: int) -> bool:
	if _estado != RankingTelaDados.Estado.LISTA:
		return false
	_sincronizar_foco_da_lista()
	return _lista.rolar(passo)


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
	return par[linha - 1]


func _cliente() -> Object:
	return cliente if cliente != null else ChumGames


# Abre uma geracao nova de pedido e decide o estado: Zen (sem pedido), desligado (5.3 direto) ou carregando.
func _pedir(segurar_ate_o_reenvio: bool = false) -> void:
	_geracao += 1
	# Todo pedido novo substitui o que estava seguro: o pedido sai (ou e seguro de novo) so por aqui, nunca dois.
	_aguardando_reenvio = false
	_espera_reenvio_ms = 0.0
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
	if segurar_ate_o_reenvio:
		_aguardando_reenvio = true
		return
	# Fire-and-forget: o envio vai para o fim do frame (o Godot nao deixa chamar corrotina sem `await`).
	_executar.call_deferred(_geracao, id, escopo_atual())


func _executar(geracao: int, id: String, escopo: String) -> void:
	if not _vigente(geracao):
		return
	var origem := _cliente()
	var bruto_lista: Variant = await origem.get_leaderboard(id, escopo, LIMITE_LISTA, _lista_fresca())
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


# Proximo item habilitado da ordem de foco a partir do atual (+1 ui_down, -1 ui_up). Fechar garante ao menos um.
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


# `ui_left`/`ui_right`: ciclam o modo com o seletor focado e andam entre os escopos habilitados com um escopo focado.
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
	_lista.soltar_arrasto(dedo)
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
	elif item == Item.CONVITE:
		UiSfx.click()
		convite_pedido.emit()
	elif item == Item.SETA_DIR:
		_trocar_modo(1)
	elif item == Item.SETA_ESQ:
		_trocar_modo(-1)
	elif ITENS_ESCOPO.has(item):
		_escolher_escopo(item)


func _item_em(pos: Vector2) -> int:
	# CONVITE antes de APELIDO: os dois retangulos se sobrepoem e o convite, quando existe, e o que esta na tela
	for item: int in [
		Item.CONVITE,
		Item.SETA_ESQ,
		Item.SETA_DIR,
		Item.VOLTAR,
		Item.ESC_GERAL,
		Item.ESC_SEMANA,
		Item.ESC_HOJE,
		Item.TENTAR,
		Item.APELIDO
	]:
		if not _rects.has(item):
			continue
		if (item == Item.TENTAR or item == Item.CONVITE) and not item_habilitado(item):
			continue
		if (_rects[item] as Rect2).has_point(pos):
			return item
	return -1


# Botao do kit (`tipo` `botao`) ou aba (`aba`); com `icone` o botao mostra so o icone (fechar, setas), senao o rotulo. Fechar e
# `Tentar de novo` ganham a moldura `foco` do kit por baixo para o foco de teclado.
func _criar_botao(item: int, tipo: String, icone: String = "") -> void:
	var moldura: Panel = null
	if item == Item.VOLTAR or item == Item.TENTAR or item == Item.CONVITE:
		moldura = _novo_panel(UiHelpers.estilo_botao("foco"))
		_raiz.add_child(moldura)
	var painel := _novo_panel(_estilo_painel(tipo, "normal"))
	_raiz.add_child(painel)
	var rotulo: Label = null
	var icone_no: TextureRect = null
	if icone != "":
		icone_no = UiHelpers.novo_icone_botao(painel, icone)
	elif tipo == TIPO_ABA:
		rotulo = UiHelpers.novo_label_placa(texto_item(item), UiHelpers.kit().estilo_da_peca(TIPO_ABA))
		painel.add_child(rotulo)
	else:
		rotulo = UiHelpers.novo_rotulo_botao(texto_item(item), TAMANHO_TEXTO)
		painel.add_child(rotulo)
	_botoes[item] = {"moldura": moldura, "painel": painel, "rotulo": rotulo, "icone": icone_no, "tipo": tipo}


func _estilo_painel(tipo: String, estado: String) -> StyleBox:
	return UiHelpers.estilo_aba(estado) if tipo == TIPO_ABA else UiHelpers.estilo_botao(estado)


func _posicionar() -> void:
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.position = _rect_titulo.position
	_titulo.size = _rect_titulo.size
	_pilula.position = (_rects[Item.PILULA] as Rect2).position
	_pilula.size = (_rects[Item.PILULA] as Rect2).size
	_rodape.position = _rect_rodape.position
	_rodape.size = _rect_rodape.size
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
		if info["rotulo"] != null:
			(info["rotulo"] as Label).size = r.size
		if info["icone"] != null:
			(info["icone"] as TextureRect).position = _repouso_icone(info["icone"] as TextureRect, r.size)


# Icone centrado no botao, com o mesmo `rotulo_sobe` do rotulo do kit (posicao de repouso da animacao do `apertado`).
func _repouso_icone(icone: TextureRect, botao: Vector2) -> Vector2:
	var sobe := float(UiHelpers.kit().rotulo_sobe(TIPO_BOTAO))
	return Vector2((botao.x - icone.size.x) / 2.0, (botao.y - icone.size.y) / 2.0 - sobe)


# Estilo do rotulo da aba: `placa` (escuro) na aba ativa em `foco`, o estilo da peca `aba` nas demais, com a cor desligada
# do kit quando travada.
func _estilo_rotulo_aba(rotulo: Label, estado: String) -> void:
	var estilo := "placa" if estado == "foco" else UiHelpers.kit().estilo_da_peca(TIPO_ABA)
	rotulo.label_settings = UiHelpers.kit().label_settings(estilo)
	rotulo.add_theme_color_override("font_color", UiHelpers.cor_rotulo(estilo, estado == "desligado"))


func _atualizar_visual() -> void:
	if _botoes.is_empty() or not _layout_aplicado:
		return
	for item: int in _botoes:
		var info: Dictionary = _botoes[item]
		var tipo: String = info["tipo"]
		var painel := info["painel"] as Panel
		var rotulo := info["rotulo"] as Label
		var icone := info["icone"] as TextureRect
		var habilitado := item_habilitado(item)
		var foco_teclado := habilitado and _foco == item
		var estado := estado_item(item)
		painel.visible = (item != Item.TENTAR and item != Item.CONVITE) or habilitado
		if info["moldura"] != null:
			(info["moldura"] as Panel).visible = foco_teclado and painel.visible
		painel.add_theme_stylebox_override("panel", _estilo_painel(tipo, estado))
		if rotulo != null:
			rotulo.text = (PREFIXO_FOCO if foco_teclado else "") + texto_item(item)
			if tipo == TIPO_ABA:
				_estilo_rotulo_aba(rotulo, estado)
			UiHelpers.animar_pressao(rotulo, estado, tipo)
		if icone != null:
			UiHelpers.animar_pressao(icone, estado, TIPO_BOTAO, _repouso_icone(icone, (_rects[item] as Rect2).size))
	_titulo.text = TEXTO_TITULO
	_msg_1.text = texto_mensagem_1()
	_msg_2.text = texto_mensagem_2()
	_pilula.text = (PREFIXO_FOCO if _foco == Item.PILULA else "") + texto_item(Item.PILULA)
	_rodape.text = (PREFIXO_FOCO if _foco == Item.APELIDO and item_habilitado(Item.APELIDO) else "") + texto_rodape()
	# O convite toma o lugar do rodape (a posicao do jogador so existe com conta)
	_rodape.visible = not convite_visivel()
	_sincronizar_foco_da_lista()
	_lista.atualizar_barra()
	var selecionado := _indice_escopo_visual()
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
