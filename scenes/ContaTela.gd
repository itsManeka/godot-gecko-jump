class_name ContaTela
extends CanvasLayer

# Telas de conta do ranking online: menu de entrada (Conta), Entrar, Criar conta, Recuperar senha, Google e Verificar e-mail.
# Passo sem desenho proprio em `definicao` (Apelido) cai no minimo (titulo e Voltar). Montada por codigo, no molde
# de `ApelidoDialogo`: placa, titulo, campos e botoes do kit, medidas de `esteira-sprites/jogos/gecko-jump/telas/{conta,
# entrar,criar_conta,recuperar_senha,google,verificar_email}.yaml` (360x640, `ancora: meio`: placa centrada na altura visivel). Camada 12, abaixo do
# dialogo de apelido (14). `process_mode = ALWAYS` (roda com a arvore pausada, como a derrota).
# A maquina de passos e a validacao local sao do `ContaFluxo` (puro); o texto de cada erro e do `ContaErros`: o `message` do
# addon nunca e exibido. A senha so existe no campo `secret` e na chamada ao servico: nunca em texto de tela, sinal, log ou
# estado do fluxo, e o campo e esvaziado a cada resposta de erro, ao trocar de passo e ao fechar.
# Voltar ("continuar sem conta" no menu) nunca fica `desligado`, nem com envio pendente nem com o ranking desligado: a
# resposta tardia de um pedido abandonado e ignorada pelo contador `_pedido`. O jogo nunca espera a rede para voltar.
# Entrar nao avisa de recorde nao enviado: o servico reenvia o recorde local ao entrar em conta existente.
# Google: o codigo exibido e o `display_code` do addon, intacto (o `secret` nunca chega aqui), so no bloco secundario "Se a janela
# nao abrir:" (estilo `placa_sec`, uma linha) com Copiar link; o link manual (`url`) existe so enquanto se espera o login. Antes de
# "Abrir pagina" a instrucao pede entrar no navegador (placa 432); depois, a tela troca (local) para "Termine o login no
# navegador." + "Aguardando..." sem o botao Abrir pagina (placa 384; `telas/google_aguardando.yaml`) e o foco vai a Copiar link.
# No Android a tela ja nasce nessa espera (o addon abre o navegador sozinho antes do `code_ready`); so web/desktop mostram o botao.
# Cancelar chama `cancelar_google` e volta ao menu Conta. Verificar e-mail: Reenviar e "Ja
# verifiquei" (relê a conta); com o e-mail ainda nao verificado o passo fica e mostra o aviso. O link "Excluir conta (site)"
# abre `url_excluir_conta()` do servico no navegador (so com conta real e URL nao vazia).
# Conta real: o passo Conta ganha o desenho de `ContaPassoLogado` (e-mail da conta, Reenviar verificacao so com e-mail nao
# verificado, Sair, Excluir conta, Voltar); sem conta real fica o menu de convidado (Entrar, Criar, Google, Voltar). Sair volta a ele.
# Link externo: so abre/copia URL `https://` (`url_segura`), checado no ponto onde o dado sai (`_abrir_no_navegador`, `_copiar`);
# URL recusada deixa o botao inativo ou oculto, sem mensagem.
# Entrada: um `LineEdit` real por campo (so ele abre o teclado do sistema), entao o `_input` da tela NAO consome toque/clique
# dentro de um campo habilitado; todo o resto e consumido. Botao aciona ao soltar com o dedo dentro do retangulo.
# Ponteiro (toque e mouse) pressionado ate `JANELA_FOCO_MS` depois de o jogo voltar ao foco e ignorado, e toda troca de placa
# invalida o gesto em andamento; o teclado nao muda.

# `concluida` = true quando o fluxo terminou com a conta pronta; false = o jogador voltou (continuar sem conta).
signal fechado(concluida: bool)
# O fluxo foi a um passo que quem integra trata (Verificar e-mail, Apelido); Verificar e-mail a tela desenha sozinha.
signal passo_alterado(passo: int)

enum Item { CAMPO_EMAIL, CAMPO_SENHA, BOTAO_0, BOTAO_1, BOTAO_2, BOTAO_3, BOTAO_4 }
enum Acao { IR_ENTRAR, IR_CRIAR, GOOGLE, SUBMETER, ESQUECI, VOLTAR, ABRIR_PAGINA, COPIAR_LINK, JA_VERIFIQUEI, REENVIAR, EXCLUIR, SAIR, GOOGLE_NAVEGADOR }

const N_BOTOES: int = 5
const N_ITENS: int = 7
const CAMADA: int = 12
const COR_FUNDO: Color = UiHelpers.COR_VEU
# Botao do passo logado (`ContaPassoLogado.ID_*`) -> acao da tela.
const ACAO_DO_ID: Dictionary = {
	ContaPassoLogado.ID_REENVIAR: Acao.REENVIAR,
	ContaPassoLogado.ID_SAIR: Acao.SAIR,
	ContaPassoLogado.ID_EXCLUIR: Acao.EXCLUIR,
	ContaPassoLogado.ID_VOLTAR: Acao.VOLTAR,
}
const ESQUEMA_SEGURO: String = "https://"
const CODIGO_CANCELADO: String = "CANCELLED"

# Medidas de `esteira-sprites/jogos/gecko-jump/telas/*.yaml`, em px logicos de 360x640 (y relativo ao topo da placa).
const LARGURA: float = 360.0
const PLACA_X: float = 16.0
const PLACA_LARGURA: float = 328.0
const X: float = 36.0
const CONTEUDO_LARGURA: float = 288.0
const TITULO_Y: float = 16.0
const BOTAO_ALTURA: float = 52.0
const CTA_ALTURA: float = 64.0
const CAMPO_ALTURA: float = 52.0
const ROTULO_ALTURA: float = 24.0
const LINHA_ALTURA: float = 28.0
# Erro de 2 linhas (mensagem mais larga que a placa): sobe 12 px e usa 54 de altura (2 x 27), entre o campo e a acao principal.
const ERRO_SOBE: float = 12.0
const ERRO_ALTURA_2_LINHAS: float = 54.0
# Folga minima entre o fim do titulo e o inicio do erro (a do Google com 1 linha: titulo ate 64, erro em 70).
const ERRO_FOLGA_TITULO: float = 6.0
const MARGEM_CAMPO_H: int = 16
const MARGEM_CAMPO_V: int = 6
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const TAMANHO_CTA: int = UiHelpers.TAMANHO_BOTAO
const LARGURA_ROTULO_MAX: float = 256.0
const COMPACTO_TOPO: float = 8.0
const DICA_FONTE_MIN: int = 12
const EMAIL_MAX: int = 254
const SENHA_MAX: int = 128

const PREFIXO_FOCO: String = "> "
const PREFIXO_ERRO: String = "! "
const TEXTO_VOLTAR: String = ContaPassoLogado.TEXTO_VOLTAR
const TEXTO_EXCLUIR: String = ContaPassoLogado.TEXTO_EXCLUIR
const TEXTO_ENVIANDO: String = "Enviando..."
const TEXTO_DICA_RECUPERAR: String = "E-mail da sua conta"
# Resposta de Recuperar senha: a mesma para e-mail com conta e sem conta (o servidor nao pode ser usado para descobrir quem tem conta).
const TEXTO_RESPOSTA_RECUPERAR: String = "Pronto! Confira seu e-mail."
const TEXTO_AVISO_RECUPERAR: String = "O link chega por e-mail.\nEle abre uma página\nfora do jogo."
const TEXTO_INSTRUCAO_GOOGLE: String = "Entre com sua conta\nGoogle no navegador."
const TEXTO_INSTRUCAO_GOOGLE_ESPERA: String = "Termine o login\nno navegador."
const TEXTO_AGUARDANDO: String = "Aguardando..."
# f848: "Entrando" (`telas/google_entrando`): folha nativa aberta, ou o jogador voltou do navegador e o login esta sendo conferido.
const TEXTO_ENTRANDO: String = "Entrando..."
# Depois da volta do navegador, o "Entrando..." fica ate o login concluir ou por ao menos este tempo (ms) desde o inicio da conferencia.
const ENTRANDO_MIN_MS: int = 10000
# O gesto que traz o foco de volta chega no mesmo quadro do aviso de foco: o pressionar ate este tempo (ms, inclusive) e ignorado.
const JANELA_FOCO_MS: int = 100
const SEM_FOCO: int = -1
const TEXTO_UM_MOMENTO: String = "Um momento."
const TEXTO_ENTRAR_PELO_NAVEGADOR: String = "Entrar pelo navegador"
const TEXTO_GERANDO_CODIGO: String = "Gerando código..."
# O codigo do login e referencia do plano B (janela barrada), nao um passo do jogador: estilo secundario do kit.
const ESTILO_CODIGO: String = "placa_sec"
const TEXTO_LINK_MANUAL: String = "Se a janela não abrir:"
const TEXTO_INSTRUCAO_VERIFICAR: String = "Abra o link que enviamos\npor e-mail para ativar\nsua conta."
const TEXTO_NAO_VERIFICADO: String = "Ainda não confirmado.\nAbra o link do e-mail\ne tente de novo."
const TEXTO_REENVIADO: String = "Enviamos outro e-mail.\nConfira a caixa de entrada."
# Falha do servidor que equivale a "esse e-mail nao tem conta": recebe a mesma resposta do sucesso.
const CODIGOS_RECUPERAR_NEUTROS: Array[String] = ["EMAIL_NOT_FOUND"]

# Seam de teste: objeto com a fachada de conta do `RankingService` (`entrar_email`, `criar_conta_email`, `recuperar_senha`,
# opcionais `conta()` e `carregar_apelido()`) e a propriedade `ligado`; null = autoload `RankingService`.
var servico: Object = null
# Seam de teste do teclado virtual: `func() -> bool`; invalido = `DisplayServer.virtual_keyboard_get_height() > 0`.
var teclado_aberto: Callable = Callable()
# Seams de teste: abrir uma URL no navegador (`func(url: String)`; invalido = `RankingPrivacidade.abrir_url`) e copiar
# texto (`func(texto: String)`; invalido = `DisplayServer.clipboard_set`).
var abrir_url: Callable = Callable()
var copiar_texto: Callable = Callable()
# Seam da plataforma (`func() -> bool`: e Android); invalido = `OS.get_name() == "Android"` (Web num celular Android responde "Web").
var fonte_android: Callable = Callable()
# Seam do relogio do prazo do codigo Google (`func() -> int` em ms); invalido = `Time.get_ticks_msec()`.
var relogio: Callable = Callable()
var fluxo: ContaFluxo = ContaFluxo.new()

var _aberto: bool = false
var _foco: int = Item.BOTAO_0
var _pedido: int = 0
var _teclado_ativo: bool = false
var _tamanho: Vector2 = Vector2(LARGURA, 640.0)
var _safe: Rect2 = Rect2(Vector2.ZERO, Vector2(LARGURA, 640.0))
var _toques: Dictionary = {}
var _pressionado: int = -1
var _tweens: Array[Tween] = []
# Link manual do login Google (so enquanto espera) e aviso do passo Verificar e-mail ("" = a instrucao de sempre).
var _url_google: String = ""
var _aviso_verificacao: String = ""
var _google_ligado: bool = false
# O jogador voltou do navegador e o addon esta conferindo o login por codigo: a tela mostra "Entrando...".
var _conferindo: bool = false
# Instante (relogio) em que a conferencia comecou e se o addon ja a deu por concluida (login pendente): o "Entrando..." segura ate `ENTRANDO_MIN_MS`.
var _conferencia_inicio_ms: int = 0
var _conferencia_terminou: bool = false
# Instante (relogio) do ultimo aviso de foco; `SEM_FOCO` = nenhum ainda.
var _foco_ms: int = SEM_FOCO
# O jogador tocou "Abrir pagina" (ou, no Android, o navegador ja abriu sozinho): a tela espera o login no navegador (estado local, o fluxo segue AGUARDANDO).
var _pagina_aberta: bool = false

var _fundo: ColorRect
var _raiz: Control
var _painel: Panel
var _titulo: Label
var _rot_email: Label
var _rot_senha: Label
var _dica: Label
var _dica_tamanho_base: int = 0
var _erro: Label
var _aviso: Label
var _estado: Label
var _codigo: Label
var _codigo_tamanho_base: int = 0
var _rot_link: Label
var _campo_email: LineEdit
var _campo_senha: LineEdit
var _molduras: Array[Panel] = []
var _botao_paineis: Array[Panel] = []
var _botao_rotulos: Array[Label] = []

# Resultado do ultimo `_calcular` (layout do passo atual).
var _rects: Array[Rect2] = []
var _visivel: Array[bool] = []
var _acoes: Array[int] = []
var _ctas: Array[bool] = []
var _textos_botao: Array[String] = []
var _rect_painel: Rect2 = Rect2()
var _rect_titulo: Rect2 = Rect2()
var _rect_rot_email: Rect2 = Rect2()
var _rect_rot_senha: Rect2 = Rect2()
var _rect_dica: Rect2 = Rect2()
var _rect_erro: Rect2 = Rect2()
var _rect_aviso: Rect2 = Rect2()
var _rect_estado: Rect2 = Rect2()
var _rect_codigo: Rect2 = Rect2()
var _rect_rot_link: Rect2 = Rect2()
var _texto_titulo: String = ""
var _com_aviso: bool = false
var _com_erro_na_dica: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in N_ITENS:
		_rects.append(Rect2())
		_visivel.append(false)
		_acoes.append(-1)
		_ctas.append(false)
		_textos_botao.append("")
	aplicar_layout(Vector2(LARGURA, 640.0), Rect2(Vector2.ZERO, Vector2(LARGURA, 640.0)))


func _ready() -> void:
	layer = CAMADA
	visible = false
	_fundo = ColorRect.new()
	_fundo.color = COR_FUNDO
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.focus_mode = Control.FOCUS_NONE
	add_child(_fundo)
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_painel = _novo_panel(UiHelpers.estilo_painel())
	_raiz.add_child(_painel)
	_titulo = UiHelpers.novo_label_placa("", "titulo_placa")
	_raiz.add_child(_titulo)
	_rot_email = UiHelpers.novo_label_placa("E-mail", "placa_esq")
	_raiz.add_child(_rot_email)
	_rot_senha = UiHelpers.novo_label_placa("Senha", "placa_esq")
	_raiz.add_child(_rot_senha)
	_dica = UiHelpers.novo_label_placa(TEXTO_DICA_RECUPERAR, "placa_sec")
	_raiz.add_child(_dica)
	_erro = _novo_label_erro()
	_raiz.add_child(_erro)
	_aviso = UiHelpers.novo_label_placa(TEXTO_AVISO_RECUPERAR, "placa")
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.minimum_size_changed.connect(_recolocar_aviso)
	_raiz.add_child(_aviso)
	_estado = UiHelpers.novo_label_placa("", "placa_sec")
	_raiz.add_child(_estado)
	_codigo = UiHelpers.novo_label_placa("", ESTILO_CODIGO)
	if _codigo.label_settings != null:
		# Copia propria: o encolher da fonte (codigo largo) nao muda os outros rotulos do mesmo estilo.
		_codigo.label_settings = _codigo.label_settings.duplicate() as LabelSettings
		_codigo_tamanho_base = _codigo.label_settings.font_size
	_raiz.add_child(_codigo)
	_rot_link = UiHelpers.novo_label_placa(TEXTO_LINK_MANUAL, "placa_sec")
	_raiz.add_child(_rot_link)
	_campo_email = _novo_campo(false)
	_raiz.add_child(_campo_email)
	_campo_senha = _novo_campo(true)
	_raiz.add_child(_campo_senha)
	for i in N_BOTOES:
		var moldura := _novo_panel(UiHelpers.estilo_botao("foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		var painel := _novo_panel(UiHelpers.estilo_botao("normal"))
		_raiz.add_child(painel)
		var rotulo := UiHelpers.novo_rotulo_botao("", TAMANHO_TEXTO)
		painel.add_child(rotulo)
		_botao_paineis.append(painel)
		_botao_rotulos.append(rotulo)
	_aplicar()


func _process(_delta: float) -> void:
	if not _aberto:
		return
	atualizar_teclado()
	_verificar_prazo_google()
	_voltar_da_conferencia_se_vencida()


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# O runtime web so notifica foco pela janela. Onde os dois avisos chegam, o `_conferindo` segura a repeticao.
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_foco_ms = _agora_ms()
		ao_voltar_foco()


# ---- API ----


# Abre no passo pedido (menu de Conta por padrao); reinicia fluxo e campos.
func abrir(passo: int = ContaFluxo.Passo.CONTA) -> void:
	_pedido += 1
	fluxo = ContaFluxo.new(relogio)
	_url_google = ""
	_pagina_aberta = false
	_conferindo = false
	_aviso_verificacao = ""
	if passo == ContaFluxo.Passo.VERIFICAR_EMAIL:
		fluxo.passo = ContaFluxo.Passo.VERIFICAR_EMAIL
	elif passo != ContaFluxo.Passo.CONTA and passo != ContaFluxo.Passo.GOOGLE:
		fluxo.escolher(passo)
	_limpar_campos()
	_aberto = true
	_toques.clear()
	_pressionado = -1
	_parar_tweens()
	visible = true
	atualizar_teclado()
	_aplicar_com_foco_inicial()
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)
	if passo == ContaFluxo.Passo.GOOGLE:
		_iniciar_google()


# Fecha sem esperar a rede: o pedido em voo e abandonado (a resposta tardia nao muda nada).
func fechar(concluida: bool = false) -> void:
	if not _aberto:
		return
	_aberto = false
	_pedido += 1
	if fluxo.passo == ContaFluxo.Passo.GOOGLE and fluxo.estado == ContaFluxo.Estado.AGUARDANDO:
		_cancelar_no_servico()
	_url_google = ""
	_pagina_aberta = false
	_conferindo = false
	_aviso_verificacao = ""
	_desligar_google()
	_toques.clear()
	_pressionado = -1
	_limpar_campos()
	_soltar_foco_dos_campos()
	_sair_da_tela()
	fechado.emit(concluida)


# Saida como a do `ApelidoDialogo`: o conteudo e o veu apagam em `sai_tela.ms` e so depois a tela some (`visible`). Sem movimento
# no kit a tela some na hora. `abrir()` no meio da saida a cancela (`_parar_tweens`).
func _sair_da_tela() -> void:
	_parar_tweens()
	if not visible:
		return
	_tweens = UiHelpers.tela_sai(_raiz, _fundo)
	if _tweens.is_empty():
		_terminar_saida()
	else:
		_tweens[0].finished.connect(_terminar_saida)


func _terminar_saida() -> void:
	if _aberto:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


func esta_aberta() -> bool:
	return _aberto


func passo() -> int:
	return fluxo.passo


func estado() -> int:
	return fluxo.estado


func foco_atual() -> int:
	return _foco


# Centra a placa na altura visivel da safe area: y0 = s_top + floor((util - altura) / 2).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_safe = safe
	if _painel != null:
		_aplicar()


# Reavalia o teclado virtual (seam ou o do sistema); so refaz o layout quando ele abriu ou fechou.
func atualizar_teclado() -> void:
	var aberto := _consultar_teclado()
	if aberto != _teclado_ativo:
		_teclado_ativo = aberto
		_aplicar()


func teclado_ativo() -> bool:
	return _teclado_ativo


func rect_painel() -> Rect2:
	return _rect_painel


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_dica() -> Rect2:
	return _rect_dica


func rect_erro() -> Rect2:
	return _rect_erro


func rect_aviso() -> Rect2:
	return _rect_aviso


func rect_item(item: int) -> Rect2:
	return _rects[item]


# Linha do codigo do login Google (bloco secundario, abaixo de "Se a janela nao abrir:").
func rect_codigo() -> Rect2:
	return _rect_codigo


func rect_rotulo_link() -> Rect2:
	return _rect_rot_link


func tamanho_fonte_codigo() -> int:
	return _codigo.label_settings.font_size if _codigo != null and _codigo.label_settings != null else 0


# O jogador tocou "Abrir pagina" e a tela espera o login no navegador.
func esperando_login_no_navegador() -> bool:
	return _pagina_aberta and not link_manual().is_empty()


# "Entrando...": login nativo em andamento, ou o login por codigo sendo conferido depois da volta do navegador.
func entrando() -> bool:
	if fluxo.passo != ContaFluxo.Passo.GOOGLE or fluxo.estado != ContaFluxo.Estado.AGUARDANDO:
		return false
	return fluxo.via_nativo or _conferindo


# O nativo nao abriu e a tela oferece "Entrar pelo navegador" (condicao do servico, `oferece_reserva_google`).
func reserva_oferecida() -> bool:
	return fluxo.passo == ContaFluxo.Passo.CONTA and fluxo.reserva_google and not conta_logada()


# O jogo voltou ao primeiro plano. So a reserva por codigo, com o codigo ja entregue (`_url_google`, depois de `code_ready`),
# confere o login (uma vez por retorno): o nativo fecha a folha e devolve o foco sem precisar conferir nada, e antes do codigo
# o foco nao faz nada. Nao exige "Abrir pagina": o addon abre o navegador sozinho em `start()`, entao o retorno vale com ou sem o toque.
func ao_voltar_foco() -> void:
	if not _aberto or fluxo.passo != ContaFluxo.Passo.GOOGLE or fluxo.estado != ContaFluxo.Estado.AGUARDANDO:
		return
	if fluxo.via_nativo or _url_google.is_empty() or _conferindo:
		return
	var alvo := _alvo()
	if not alvo.has_method("conferir_login_google"):
		return
	# "Entrando..." liga so quando o addon anuncia a conferencia (`google_conferencia_iniciada`): conferencia que nao comeca
	# nao deixa a tela presa sem codigo nem Copiar link.
	alvo.conferir_login_google()


# Retangulo do botao que dispara a acao no passo atual (Rect2() se o passo nao a tem).
func rect_acao(acao: int) -> Rect2:
	var slot := slot_da_acao(acao)
	return _rects[Item.BOTAO_0 + slot] if slot != -1 else Rect2()


func slot_da_acao(acao: int) -> int:
	for i in N_BOTOES:
		if _visivel[Item.BOTAO_0 + i] and _acoes[Item.BOTAO_0 + i] == acao:
			return i
	return -1


func campo_email() -> LineEdit:
	return _campo_email


func campo_senha() -> LineEdit:
	return _campo_senha


func titulo_visivel() -> bool:
	return _titulo != null and _titulo.visible


func texto_titulo() -> String:
	return _texto_titulo


func texto_botao(acao: int) -> String:
	var slot := slot_da_acao(acao)
	return _botao_rotulos[slot].text if slot != -1 else ""


# Texto base do botao da acao (sem o prefixo de foco); "" se o passo nao a tem.
func texto_base_botao(acao: int) -> String:
	var slot := slot_da_acao(acao)
	return _textos_botao[Item.BOTAO_0 + slot] if slot != -1 else ""


# Linha de erro desenhada ("! " + texto do jogo para o `error_code`); "" sem erro.
func texto_erro() -> String:
	if fluxo.estado != ContaFluxo.Estado.ERRO:
		return ""
	# Falha sem codigo (resposta do servico sem `error_code`) cai na mensagem generica: a placa de erro nunca fica sem texto.
	return PREFIXO_ERRO + ContaErros.texto(fluxo.error_code)


func erro_visivel() -> bool:
	return _erro != null and _erro.visible


func erro_em_duas_linhas() -> bool:
	return erro_visivel() and _largura_erro(texto_erro()) > CONTEUDO_LARGURA


# Dica de Recuperar senha: a pergunta, ou a resposta (igual para e-mail com conta e sem) depois do envio.
func texto_dica() -> String:
	if fluxo.passo == ContaFluxo.Passo.RECUPERAR and fluxo.estado == ContaFluxo.Estado.SUCESSO:
		return TEXTO_RESPOSTA_RECUPERAR
	return TEXTO_DICA_RECUPERAR


func dica_visivel() -> bool:
	return _dica != null and _dica.visible


func texto_aviso() -> String:
	return _aviso.text if _aviso != null and _aviso.visible else ""


# Codigo do login Google como o addon o entregou (15 caracteres, hifen na 8a posicao); "" antes de chegar.
func texto_codigo() -> String:
	return fluxo.google_codigo if fluxo.passo == ContaFluxo.Passo.GOOGLE else ""


func codigo_visivel() -> bool:
	return _codigo != null and _codigo.visible


# Link manual (`url` do addon): so enquanto a tela espera o login Google; "" ao concluir, cancelar ou falhar.
func link_manual() -> String:
	if fluxo.passo == ContaFluxo.Passo.GOOGLE and fluxo.estado == ContaFluxo.Estado.AGUARDANDO and url_segura(_url_google):
		return _url_google
	return ""


func rotulo_link_visivel() -> bool:
	return _rot_link != null and _rot_link.visible


# Link "Excluir conta (site)": conta real e URL de exclusao `https://` do servico (vazia com o ranking desligado, sem
# `web_base_url` ou com outro esquema: o link some).
func url_excluir() -> String:
	var url := _url_excluir_do_servico()
	return url if url_segura(url) else ""


# URL de exclusao como o servico a entrega (sem checar o esquema); quem a usa passa por `_abrir_no_navegador`.
func _url_excluir_do_servico() -> String:
	var alvo := _alvo()
	if not alvo.has_method("url_excluir_conta") or not alvo.has_method("conta"):
		return ""
	var dados: Variant = alvo.conta()
	if not (dados is Dictionary) or not bool((dados as Dictionary).get("is_real_account", false)):
		return ""
	return String(alvo.url_excluir_conta())


func item_visivel(item: int) -> bool:
	return _visivel[item]


# Campo aceita texto fora do envio; botao aceita acao fora do envio, menos Voltar, que nunca fica desabilitado. Abrir a pagina
# e copiar o link esperam o codigo chegar (so ele traz a `url`).
func item_habilitado(item: int) -> bool:
	if not _visivel[item]:
		return false
	if item == Item.CAMPO_EMAIL or item == Item.CAMPO_SENHA:
		return fluxo.estado != ContaFluxo.Estado.ENVIANDO
	if _acoes[item] == Acao.VOLTAR:
		return true
	if _acoes[item] == Acao.ABRIR_PAGINA or _acoes[item] == Acao.COPIAR_LINK:
		return not link_manual().is_empty()
	return fluxo.estado != ContaFluxo.Estado.ENVIANDO


# Dispara a acao do passo atual como o toque no botao dela (so se visivel e habilitada).
func acionar_acao(acao: int) -> void:
	var slot := slot_da_acao(acao)
	if slot != -1:
		_acionar(Item.BOTAO_0 + slot)


# Processa um evento de entrada; true se consumiu (tela aberta consome tudo, menos o toque dentro de um campo habilitado).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberto:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		return _tratar_ponteiro(toque.index, toque.pressed, toque.position)
	if event is InputEventScreenDrag:
		return _item_campo_em((event as InputEventScreenDrag).position) == -1
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		return mov.device != InputEvent.DEVICE_ID_EMULATION and _toques.has(UiHelpers.DEDO_MOUSE)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# ---- layout ----


# Passo -> o que desenha. `y` relativo ao topo da placa (yaml - y da placa). Passo sem desenho proprio
# (Apelido) cai no minimo: titulo e Voltar. `opcoes`: `logado` (Conta com conta real: `reenviar` e `excluir`, o link "Excluir
# conta (site)", escolhem o desenho de `ContaPassoLogado`), `link` (Google com o link manual) e `erro` (Google depois de uma
# falha: so a mensagem e Voltar).
static func definicao(passo_alvo: int, opcoes: Dictionary = {}) -> Dictionary:
	match passo_alvo:
		ContaFluxo.Passo.CONTA:
			if opcoes.has("logado"):
				return _definicao_logado(bool(opcoes.get("reenviar", false)), bool(opcoes.get("excluir", false)))
			# `telas/google_falha`: o Google nativo nao abriu; o aviso fica sob o titulo e "Entrar pelo navegador" toma o lugar do Google.
			if bool(opcoes.get("reserva", false)):
				return {
					"altura": 384.0,
					"titulo": "Conta",
					"titulo_h": 56.0,
					"erro": 80.0,
					"botoes": [
						_botao(Acao.IR_ENTRAR, "Entrar com e-mail", 120.0, false),
						_botao(Acao.IR_CRIAR, "Criar conta", 180.0, false),
						_botao(Acao.GOOGLE_NAVEGADOR, TEXTO_ENTRAR_PELO_NAVEGADOR, 240.0, false),
						_botao(Acao.VOLTAR, TEXTO_VOLTAR, 308.0, false),
					],
				}
			return {
				"altura": 344.0,
				"titulo": "Conta",
				"titulo_h": 56.0,
				"botoes": [
					_botao(Acao.IR_ENTRAR, "Entrar com e-mail", 88.0, false),
					_botao(Acao.IR_CRIAR, "Criar conta", 148.0, false),
					_botao(Acao.GOOGLE, "Entrar com Google", 208.0, false),
					_botao(Acao.VOLTAR, TEXTO_VOLTAR, 276.0, false),
				],
			}
		ContaFluxo.Passo.GOOGLE:
			if bool(opcoes.get("erro", false)):
				return {
					"altura": 208.0,
					"titulo": "Google",
					"titulo_h": 48.0,
					"erro": 70.0,
					"botoes": [_botao(Acao.VOLTAR, TEXTO_VOLTAR, 140.0, false)],
				}
			# `telas/google_entrando`: folha nativa aberta ou login sendo conferido; so o texto e Cancelar.
			if bool(opcoes.get("entrando", false)):
				return {
					"altura": 240.0,
					"titulo": "Google",
					"titulo_h": 48.0,
					"aviso": 72.0,
					"aviso_h": 56.0,
					"estado": 136.0,
					"botoes": [_botao(Acao.VOLTAR, "Cancelar", 176.0, false)],
				}
			# `telas/google_aguardando.yaml`: depois de "Abrir pagina" (so com o link), sem a acao principal.
			if bool(opcoes.get("aguardando", false)):
				return {
					"altura": 384.0,
					"titulo": "Google",
					"titulo_h": 48.0,
					"aviso": 72.0,
					"aviso_h": 56.0,
					"estado": 136.0,
					"rot_link": 180.0,
					"codigo": 204.0,
					"botoes": [_botao(Acao.COPIAR_LINK, "Copiar link", 236.0, false), _botao(Acao.VOLTAR, "Cancelar", 304.0, false)],
				}
			# `telas/google.yaml`: instrucao, Abrir pagina, e o bloco secundario (rotulo + codigo + Copiar link) com o link.
			var botoes_google: Array = [_botao(Acao.ABRIR_PAGINA, "Abrir página", 144.0, true)]
			if bool(opcoes.get("link", false)):
				botoes_google.append(_botao(Acao.COPIAR_LINK, "Copiar link", 288.0, false))
			botoes_google.append(_botao(Acao.VOLTAR, "Cancelar", 356.0, false))
			var google: Dictionary = {
				"altura": 432.0,
				"titulo": "Google",
				"titulo_h": 48.0,
				"aviso": 72.0,
				"aviso_h": 56.0,
				"codigo": 256.0,
				"botoes": botoes_google,
			}
			if bool(opcoes.get("link", false)):
				google["rot_link"] = 232.0
			return google
		ContaFluxo.Passo.VERIFICAR_EMAIL:
			return {
				"altura": 400.0,
				"titulo": "Seu e-mail",
				"titulo_h": 48.0,
				"aviso": 72.0,
				"aviso_h": 84.0,
				"botoes": [
					_botao(Acao.JA_VERIFIQUEI, "Já verifiquei", 176.0, true),
					_botao(Acao.REENVIAR, "Reenviar e-mail", 256.0, false),
					_botao(Acao.VOLTAR, TEXTO_VOLTAR, 324.0, false),
				],
			}
		ContaFluxo.Passo.ENTRAR:
			return {
				"altura": 498.0,
				"titulo": "Entrar",
				"titulo_h": 48.0,
				"rot_email": 72.0,
				"campo_email": 98.0,
				"rot_senha": 160.0,
				"campo_senha": 186.0,
				"erro": 250.0,
				"botoes": [
					_botao(Acao.SUBMETER, "Entrar", 294.0, true),
					_botao(Acao.ESQUECI, "Esqueci a senha", 370.0, false),
					_botao(Acao.VOLTAR, TEXTO_VOLTAR, 430.0, false),
				],
			}
		ContaFluxo.Passo.CRIAR:
			return {
				"altura": 438.0,
				"titulo": "Criar conta",
				"titulo_h": 48.0,
				"rot_email": 72.0,
				"campo_email": 98.0,
				"rot_senha": 160.0,
				"campo_senha": 186.0,
				"erro": 250.0,
				"botoes": [
					_botao(Acao.SUBMETER, "Criar", 294.0, true),
					_botao(Acao.VOLTAR, TEXTO_VOLTAR, 370.0, false),
				],
			}
		ContaFluxo.Passo.RECUPERAR:
			return {
				"altura": 448.0,
				"titulo": "Recuperar",
				"titulo_h": 48.0,
				"dica": 70.0,
				"campo_email": 106.0,
				"aviso": 260.0,
				"botoes": [
					_botao(Acao.SUBMETER, "Enviar", 174.0, true),
					_botao(Acao.VOLTAR, TEXTO_VOLTAR, 372.0, false),
				],
			}
	return {
		"altura": 156.0,
		"titulo": "Conta",
		"titulo_h": 56.0,
		"botoes": [_botao(Acao.VOLTAR, TEXTO_VOLTAR, 88.0, false)],
	}


static func _botao(acao: int, texto: String, y: float, cta: bool) -> Dictionary:
	return {"acao": acao, "texto": texto, "y": y, "cta": cta}


# Desenho do passo Conta com conta real (`ContaPassoLogado`): cada `id` de botao vira a acao dele.
static func _definicao_logado(com_reenviar: bool, com_excluir: bool) -> Dictionary:
	var d := ContaPassoLogado.definicao(com_reenviar, com_excluir)
	var botoes: Array = []
	for b: Dictionary in d["botoes"]:
		botoes.append(_botao(int(ACAO_DO_ID[b["id"]]), String(b["texto"]), float(b["y"]), false))
	d["botoes"] = botoes
	return d


# Dados da conta do servico (`{}` sem o metodo, ou com o ranking desligado).
func _dados_conta() -> Variant:
	var alvo := _alvo()
	return alvo.conta() if alvo.has_method("conta") else {}


func _ranking_ligado() -> bool:
	var ligado: Variant = _alvo().get("ligado")
	return ligado == null or bool(ligado)


# O passo Conta mostra o desenho de conta real: ranking ligado e `is_real_account` (o predicado do `Sair`, `ContaAcoes`).
func conta_logada() -> bool:
	return (
		fluxo.passo == ContaFluxo.Passo.CONTA
		and ContaAcoes.sair_visivel(_ranking_ligado(), ContaAcoes.conta_real(_dados_conta()))
	)


# So URL `https://` (esquema sem diferenciar maiuscula, sem espaco antes) sai da tela para o navegador ou a area de transferencia.
static func url_segura(url: String) -> bool:
	return url.substr(0, ESQUEMA_SEGURO.length()).to_lower() == ESQUEMA_SEGURO


# Topo (y relativo a placa) da faixa de erro das placas com a chave `erro`: o da spec (2 linhas sobem `ERRO_SOBE`), nunca a menos de
# `ERRO_FOLGA_TITULO` do fim do titulo (a folga do caso de 1 linha do Google); o que sobra de espaco sai para baixo.
static func _erro_topo(d: Dictionary, dy: float, compacto: bool, duas_linhas: bool) -> float:
	var topo: float = float(d["erro"]) - dy - (ERRO_SOBE if duas_linhas else 0.0)
	if not compacto:
		topo = maxf(topo, TITULO_Y + float(d["titulo_h"]) + ERRO_FOLGA_TITULO)
	return topo


func _calcular() -> void:
	var opcoes: Dictionary = {}
	if reserva_oferecida():
		opcoes["reserva"] = true
	elif conta_logada():
		opcoes["logado"] = true
		opcoes["reenviar"] = ContaAcoes.reenviar_verificacao_visivel(
			_ranking_ligado(), true, ContaAcoes.email_verificado(_dados_conta())
		)
		opcoes["excluir"] = not url_excluir().is_empty()
	elif fluxo.passo == ContaFluxo.Passo.GOOGLE:
		opcoes["erro"] = fluxo.estado == ContaFluxo.Estado.ERRO
		opcoes["entrando"] = entrando()
		opcoes["link"] = not link_manual().is_empty()
		opcoes["aguardando"] = esperando_login_no_navegador()
	var d := definicao(fluxo.passo, opcoes)
	var tem_campo := d.has("campo_email")
	var compacto := _teclado_ativo and tem_campo
	var altura: float = d["altura"]
	# Recuperar com erro mais largo que a placa: a mensagem ocupa 2 linhas no lugar da dica (como em Entrar, sem encolher a fonte)
	# e o que vem abaixo dela desce `extra`, mantendo o vao de 8 px ate o campo.
	var extra := 0.0
	if d.has("dica") and not texto_erro().is_empty() and _largura_erro(texto_erro()) > CONTEUDO_LARGURA:
		extra = ERRO_ALTURA_2_LINHAS - LINHA_ALTURA
		altura += extra
	var dy := 0.0
	if compacto:
		# Sem titulo, placa no topo e o conteudo sobe ate o lugar dele: o teclado cobre a parte de baixo.
		dy = float(d.get("rot_email", d.get("dica", TITULO_Y + 48.0))) - TITULO_Y
	# Erro de 2 linhas que, mantida a folga do titulo, invade o 1o botao: a placa e os botoes descem `extra_erro`.
	var erro_2_linhas := d.has("erro") and not texto_erro().is_empty() and _largura_erro(texto_erro()) > CONTEUDO_LARGURA
	var extra_erro := 0.0
	if erro_2_linhas:
		var primeiro_botao_y: float = float((d["botoes"] as Array)[0]["y"]) - dy
		extra_erro = maxf(0.0, _erro_topo(d, dy, compacto, true) + ERRO_ALTURA_2_LINHAS - primeiro_botao_y)
		altura += extra_erro
	var s_top := _safe.position.y
	var s_bottom := _tamanho.y - _safe.end.y
	var util := _tamanho.y - s_top - s_bottom
	var y0: float
	if compacto:
		altura -= dy
		y0 = s_top + COMPACTO_TOPO
	else:
		# O topo da placa sai da altura SEM o erro de 2 linhas: titulo e campo ficam parados e a placa cresce para baixo.
		y0 = s_top + floorf((util - (altura - extra - extra_erro)) / 2.0)
	_rect_painel = Rect2(PLACA_X, y0, PLACA_LARGURA, altura)
	_texto_titulo = String(d["titulo"])
	_rect_titulo = Rect2() if compacto else Rect2(PLACA_X, y0 + TITULO_Y, PLACA_LARGURA, float(d["titulo_h"]))
	var baixo := dy - extra
	_rect_rot_email = _faixa(d, "rot_email", y0, dy, ROTULO_ALTURA)
	_rect_rot_senha = _faixa(d, "rot_senha", y0, dy, ROTULO_ALTURA)
	_rect_aviso = _faixa(d, "aviso", y0, baixo, float(d.get("aviso_h", 84.0)))
	_rect_estado = _faixa(d, "estado", y0, dy, LINHA_ALTURA)
	_com_aviso = d.has("aviso")
	_rect_codigo = _faixa(d, "codigo", y0, dy, ROTULO_ALTURA)
	_rect_rot_link = _faixa(d, "rot_link", y0, dy, ROTULO_ALTURA)
	_rects[Item.CAMPO_EMAIL] = _faixa(d, "campo_email", y0, baixo, CAMPO_ALTURA)
	_rects[Item.CAMPO_SENHA] = _faixa(d, "campo_senha", y0, dy, CAMPO_ALTURA)
	_visivel[Item.CAMPO_EMAIL] = d.has("campo_email")
	_visivel[Item.CAMPO_SENHA] = d.has("campo_senha")
	# Erro: linha propria nos passos com senha; em Recuperar ocupa o lugar da dica (que some enquanto ha erro).
	_com_erro_na_dica = d.has("dica")
	var tem_erro := not texto_erro().is_empty()
	_rect_dica = _faixa(d, "dica", y0, dy, LINHA_ALTURA)
	if _com_erro_na_dica:
		_rect_erro = Rect2(_rect_dica.position, Vector2(CONTEUDO_LARGURA, ERRO_ALTURA_2_LINHAS)) if extra > 0.0 else _rect_dica
	elif d.has("erro"):
		if tem_erro and erro_2_linhas:
			_rect_erro = Rect2(X, y0 + _erro_topo(d, dy, compacto, true), CONTEUDO_LARGURA, ERRO_ALTURA_2_LINHAS)
		else:
			_rect_erro = Rect2(X, y0 + _erro_topo(d, dy, compacto, false), CONTEUDO_LARGURA, LINHA_ALTURA)
	else:
		_rect_erro = Rect2()
	var botoes: Array = d["botoes"]
	for i in N_BOTOES:
		var item := Item.BOTAO_0 + i
		if i < botoes.size():
			var b: Dictionary = botoes[i]
			var cta: bool = b["cta"]
			_visivel[item] = true
			_acoes[item] = int(b["acao"])
			_ctas[item] = cta
			_textos_botao[item] = String(b["texto"])
			_rects[item] = Rect2(X, y0 + float(b["y"]) - baixo + extra_erro, CONTEUDO_LARGURA, CTA_ALTURA if cta else BOTAO_ALTURA)
		else:
			_visivel[item] = false
			_acoes[item] = -1
			_ctas[item] = false
			_textos_botao[item] = ""
			_rects[item] = Rect2()


func _faixa(d: Dictionary, chave: String, y0: float, dy: float, altura: float) -> Rect2:
	if not d.has(chave):
		return Rect2()
	return Rect2(X, y0 + float(d[chave]) - dy, CONTEUDO_LARGURA, altura)


func _aplicar() -> void:
	if _painel == null:
		return
	_calcular()
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.text = _texto_titulo
	_titulo.visible = _rect_titulo.size != Vector2.ZERO
	_colocar(_titulo, _rect_titulo)
	var com_email := _visivel[Item.CAMPO_EMAIL]
	var com_senha := _visivel[Item.CAMPO_SENHA]
	_rot_email.visible = com_email and _rect_rot_email.size != Vector2.ZERO
	_colocar(_rot_email, _rect_rot_email)
	_rot_senha.visible = com_senha
	_colocar(_rot_senha, _rect_rot_senha)
	var texto_de_erro := texto_erro()
	_erro.text = texto_de_erro
	_erro.visible = not texto_de_erro.is_empty() and _rect_erro.size != Vector2.ZERO
	_limitar_linhas_do_erro()
	_colocar(_erro, _rect_erro)
	_ajustar_erro()
	var placeholder_email := "voce@exemplo.com" if fluxo.passo == ContaFluxo.Passo.RECUPERAR else "nome@exemplo.com"
	_campo_email.placeholder_text = placeholder_email
	_dica.visible = _rect_dica.size != Vector2.ZERO and not (_com_erro_na_dica and _erro.visible)
	_dica.text = texto_dica()
	_ajustar_fonte(_dica, _dica_tamanho_base_valor(), CONTEUDO_LARGURA - 8.0)
	_colocar(_dica, _rect_dica)
	_aviso.visible = _com_aviso
	_aviso.text = _texto_do_aviso()
	_colocar(_aviso, _rect_aviso)
	_estado.visible = _rect_estado.size != Vector2.ZERO
	_estado.text = _texto_do_estado()
	_ajustar_fonte(_estado, TAMANHO_TEXTO, CONTEUDO_LARGURA - 8.0)
	_colocar(_estado, _rect_estado)
	_codigo.visible = _rect_codigo.size != Vector2.ZERO
	_codigo.text = _texto_do_codigo()
	_ajustar_fonte(_codigo, _codigo_tamanho_base, CONTEUDO_LARGURA - 8.0)
	_colocar(_codigo, _rect_codigo)
	_rot_link.visible = _rect_rot_link.size != Vector2.ZERO
	_colocar(_rot_link, _rect_rot_link)
	var campos_ativos := fluxo.estado != ContaFluxo.Estado.ENVIANDO
	for item: int in [Item.CAMPO_EMAIL, Item.CAMPO_SENHA]:
		var campo := _campo_do_item(item)
		campo.visible = _visivel[item]
		_colocar(campo, _rects[item])
		campo.editable = campos_ativos
		campo.focus_mode = Control.FOCUS_ALL if item_habilitado(item) else Control.FOCUS_NONE
	if not item_visivel(_foco) or not item_habilitado(_foco):
		_foco = _foco_inicial()
	var com_prefixo := largura_texto(PREFIXO_FOCO + "Entrar com Google") <= LARGURA_ROTULO_MAX
	for i in N_BOTOES:
		var item := Item.BOTAO_0 + i
		var visivel_botao := _visivel[item]
		var habilitado := item_habilitado(item)
		var cta := _ctas[item]
		var estado_visual := "normal"
		if not habilitado:
			estado_visual = "desligado"
		elif _pressionado == item:
			estado_visual = "apertado"
		var focado := habilitado and _foco == item
		_molduras[i].visible = visivel_botao and focado
		_botao_paineis[i].visible = visivel_botao
		_molduras[i].position = _rects[item].position
		_molduras[i].size = _rects[item].size
		_colocar(_botao_paineis[i], _rects[item])
		_botao_rotulos[i].size = _rects[item].size
		var estilo := UiHelpers.estilo_cta(estado_visual) if cta else UiHelpers.estilo_botao(estado_visual)
		_molduras[i].add_theme_stylebox_override("panel", UiHelpers.estilo_cta("foco") if cta else UiHelpers.estilo_botao("foco"))
		_botao_paineis[i].add_theme_stylebox_override("panel", estilo)
		var base := _textos_botao[item]
		if cta and fluxo.estado == ContaFluxo.Estado.ENVIANDO:
			base = TEXTO_ENVIANDO
		# O texto mais largo ("Entrar pelo navegador") nao leva o prefixo se passar do rotulo.
		var cabe_prefixo := largura_texto(PREFIXO_FOCO + base) <= LARGURA_ROTULO_MAX
		var prefixo := PREFIXO_FOCO if focado and ((com_prefixo and cabe_prefixo) or cta) else ""
		_botao_rotulos[i].text = prefixo + base if visivel_botao else ""
		var tamanho := TAMANHO_CTA if cta else TAMANHO_TEXTO
		if _botao_rotulos[i].label_settings != null:
			_botao_rotulos[i].label_settings.font_size = tamanho
		_botao_rotulos[i].add_theme_font_size_override("font_size", tamanho)
		var cor := UiHelpers.cor_rotulo("rotulo_cta" if cta else "rotulo", not habilitado)
		if _botao_rotulos[i].label_settings != null:
			_botao_rotulos[i].label_settings.font_color = cor
		_botao_rotulos[i].add_theme_color_override("font_color", cor)
		UiHelpers.animar_pressao(_botao_rotulos[i], estado_visual, "cta" if cta else "botao")
	for item: int in [Item.CAMPO_EMAIL, Item.CAMPO_SENHA]:
		_atualizar_estilo_campo(item)
	_sincronizar_foco_dos_campos()


# Texto da faixa de aviso do passo atual (Recuperar: o link vem por e-mail; Google: conferir o codigo; Verificar e-mail: a
# instrucao, ou o resultado do ultimo Reenviar / "Ja verifiquei").
func _texto_do_aviso() -> String:
	match fluxo.passo:
		ContaFluxo.Passo.CONTA:
			if conta_logada():
				return ContaPassoLogado.texto_email(texto_email_da_conta(), func(texto: String) -> float: return largura_texto(texto))
		ContaFluxo.Passo.GOOGLE:
			if entrando():
				return TEXTO_ENTRANDO
			return TEXTO_INSTRUCAO_GOOGLE_ESPERA if esperando_login_no_navegador() else TEXTO_INSTRUCAO_GOOGLE
		ContaFluxo.Passo.VERIFICAR_EMAIL:
			return _aviso_verificacao if not _aviso_verificacao.is_empty() else TEXTO_INSTRUCAO_VERIFICAR
	return TEXTO_AVISO_RECUPERAR


# Linha de estado do passo Conta logado: o aviso de e-mail nao verificado, ou o resultado do ultimo Reenviar.
func _texto_do_estado() -> String:
	if fluxo.passo == ContaFluxo.Passo.GOOGLE:
		return TEXTO_UM_MOMENTO if entrando() else TEXTO_AGUARDANDO
	if _aviso_verificacao.is_empty():
		return ContaPassoLogado.TEXTO_NAO_VERIFICADO
	return _aviso_verificacao


func texto_estado() -> String:
	return _estado.text if _estado != null and _estado.visible else ""


# E-mail da conta como o servico o entrega ("" sem e-mail).
func texto_email_da_conta() -> String:
	var dados: Variant = _dados_conta()
	return String((dados as Dictionary).get("email", "")) if dados is Dictionary else ""


# O codigo desenhado em 1 linha, intacto (`texto_codigo()`); a fonte encolhe se ele passar da coluna.
func _texto_do_codigo() -> String:
	var codigo := texto_codigo()
	return TEXTO_GERANDO_CODIGO if codigo.is_empty() else codigo


# O Label de erro quebra a linha, e o minimo dele fica em cache com a largura antiga (1 px: uma letra por linha, ~1000 px de
# altura) ate o proximo ciclo; o `size` colocado e limitado por ele e o texto, centrado, sai da placa (o corpo da placa Google
# ficava vazio). Limitar as linhas visiveis as da faixa (1 ou 2, pela constante da faixa, sem divisao arredondada: 54 / 28
# dava 1 e cortava a 2a linha) mantem o minimo dentro dela desde o 1o quadro.
func _limitar_linhas_do_erro() -> void:
	_erro.max_lines_visible = 2 if _rect_erro.size.y >= ERRO_ALTURA_2_LINHAS else 1
	# Sem entrelinha: a medida do texto (`_altura_texto`) nao a conta, e 2 linhas + 3 px passariam da faixa de 54 px.
	if _erro.label_settings != null:
		_erro.label_settings.line_spacing = 0.0


# A mensagem tem de caber no retangulo do erro (1 linha na dica de Recuperar, 2 nas telas com senha): a fonte encolhe ate
# o texto quebrado caber (mensagem curta fica no tamanho do kit).
func _ajustar_erro() -> void:
	var ls := _erro.label_settings
	if ls == null or not _erro.visible:
		return
	var tamanho := TAMANHO_TEXTO
	while tamanho > DICA_FONTE_MIN and _altura_texto(_erro.text, tamanho) > _rect_erro.size.y:
		tamanho -= 1
	ls.font_size = tamanho
	_erro.add_theme_font_size_override("font_size", tamanho)


# Cor da linha de erro (a do estilo `placa_erro` do kit).
func cor_fonte_erro() -> Color:
	return _erro.label_settings.font_color if _erro != null and _erro.label_settings != null else Color.TRANSPARENT


func tamanho_fonte_erro() -> int:
	return _erro.label_settings.font_size if _erro != null and _erro.label_settings != null else TAMANHO_TEXTO


# Altura (px) do texto quebrado na largura do conteudo, na fonte do jogo.
static func _altura_texto(texto: String, tamanho: int) -> float:
	var quebra := TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return UiHelpers.FONTE.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, CONTEUDO_LARGURA, tamanho, -1, quebra).y


# Altura que o texto de erro ocupa na fonte do jogo (para os testes conferirem contra `rect_erro`).
func altura_texto_erro() -> float:
	return _altura_texto(texto_erro(), tamanho_fonte_erro())


func _dica_tamanho_base_valor() -> int:
	if _dica_tamanho_base == 0 and _dica.label_settings != null:
		_dica.label_settings = _dica.label_settings.duplicate() as LabelSettings
		_dica_tamanho_base = _dica.label_settings.font_size
	return _dica_tamanho_base


# Encolhe a fonte do rotulo ate o texto caber na largura (texto curto fica no tamanho do kit).
func _ajustar_fonte(rotulo: Label, base: int, util: float) -> void:
	var ls := rotulo.label_settings
	if ls == null or base == 0:
		return
	var fonte: Font = ls.font if ls.font != null else UiHelpers.FONTE
	var largura := fonte.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, base).x
	ls.font_size = base if largura <= util else maxi(DICA_FONTE_MIN, floori(base * util / largura))


# Largura (px) de um texto na fonte do jogo, tamanho de texto (27).
static func largura_texto(texto: String) -> float:
	return UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAMANHO_TEXTO).x


func _largura_erro(texto: String) -> float:
	return largura_texto(texto)


# ---- fluxo ----


func _alvo() -> Object:
	return servico if servico != null else RankingService


# Foco do passo recem-desenhado: o layout do passo novo vem ANTES (o foco le `_visivel[]` e `_acoes[]`), senao o foco inicial
# sai do desenho do passo anterior (Entrar caia no botao e nao no campo de e-mail).
func _aplicar_com_foco_inicial() -> void:
	_invalidar_toques()
	_calcular()
	_foco = _foco_inicial()
	_aplicar()


# Troca de placa: o gesto comecado na placa antiga nao aciona nada na nova (o soltar segue consumido).
func _invalidar_toques() -> void:
	for dedo: int in _toques:
		_toques[dedo] = -1
	_pressionado = -1


func _foco_recente() -> bool:
	return _foco_ms != SEM_FOCO and _agora_ms() - _foco_ms <= JANELA_FOCO_MS


func _foco_inicial() -> int:
	if _visivel[Item.CAMPO_EMAIL]:
		return Item.CAMPO_EMAIL
	for i in N_BOTOES:
		if item_habilitado(Item.BOTAO_0 + i):
			return Item.BOTAO_0 + i
	return Item.BOTAO_0


func _limpar_campos() -> void:
	if _campo_email != null:
		_campo_email.text = ""
	_limpar_senha()


func _limpar_senha() -> void:
	if _campo_senha != null:
		_campo_senha.text = ""


func _ir_ao_passo(destino: int) -> void:
	_pedido += 1
	_url_google = ""
	_pagina_aberta = false
	_conferindo = false
	_aviso_verificacao = ""
	_limpar_senha()
	_toques.clear()
	_pressionado = -1
	var email_digitado := _campo_email.text
	fluxo.voltar_a_conta()
	if destino != ContaFluxo.Passo.CONTA:
		fluxo.escolher(destino)
	_campo_email.text = email_digitado
	_aplicar_com_foco_inicial()


func _executar_acao(acao: int) -> void:
	match acao:
		Acao.IR_ENTRAR:
			_ir_ao_passo(ContaFluxo.Passo.ENTRAR)
		Acao.IR_CRIAR:
			_ir_ao_passo(ContaFluxo.Passo.CRIAR)
		Acao.GOOGLE:
			_iniciar_google()
		Acao.GOOGLE_NAVEGADOR:
			_iniciar_google(true)
		Acao.ESQUECI:
			_ir_ao_passo(ContaFluxo.Passo.RECUPERAR)
		Acao.SUBMETER:
			_submeter()
		Acao.ABRIR_PAGINA:
			_abrir_no_navegador(_url_google)
			_esperar_login_no_navegador()
		Acao.COPIAR_LINK:
			_copiar(_url_google)
		Acao.JA_VERIFIQUEI:
			_verificar(false)
		Acao.REENVIAR:
			_verificar(true)
		Acao.EXCLUIR:
			_abrir_no_navegador(_url_excluir_do_servico())
		Acao.SAIR:
			_sair_da_conta()
		Acao.VOLTAR:
			if fluxo.passo == ContaFluxo.Passo.CONTA or fluxo.passo == ContaFluxo.Passo.VERIFICAR_EMAIL:
				fechar(false)
			elif fluxo.passo == ContaFluxo.Passo.GOOGLE and fluxo.estado == ContaFluxo.Estado.AGUARDANDO:
				_cancelar_google()
			else:
				_ir_ao_passo(ContaFluxo.Passo.CONTA)


# Ponto onde a URL sai da tela: so `https://` (`url_segura`); outro esquema, vazio ou com espaco antes nao abre.
func _abrir_no_navegador(url: String) -> void:
	if not url_segura(url):
		return
	if abrir_url.is_valid():
		abrir_url.call(url)
	else:
		RankingPrivacidade.abrir_url(url)


# Depois de "Abrir pagina": a placa passa a "Termine o login no navegador" (sem o botao); o login segue esperando o resultado.
# O foco vai ao 1o botao habilitado (Copiar link). URL recusada nao abriu nada: a tela fica como estava.
func _esperar_login_no_navegador() -> void:
	if not url_segura(_url_google):
		return
	_pagina_aberta = true
	_toques.clear()
	_pressionado = -1
	_aplicar_com_foco_inicial()


func _copiar(texto: String) -> void:
	if not url_segura(texto):
		return
	if copiar_texto.is_valid():
		copiar_texto.call(texto)
	else:
		DisplayServer.clipboard_set(texto)


# Sair: o servico encerra a sessao do ranking (o recorde local e o apelido do aparelho ficam) e a tela volta ao menu de convidado.
func _sair_da_conta() -> void:
	if fluxo.estado == ContaFluxo.Estado.ENVIANDO:
		return
	fluxo.estado = ContaFluxo.Estado.ENVIANDO
	fluxo.error_code = ""
	_pedido += 1
	_toques.clear()
	_pressionado = -1
	_aplicar()
	_executar_sair.call_deferred(_pedido)


func _executar_sair(id: int) -> void:
	var alvo := _alvo()
	if alvo.has_method("sair"):
		await alvo.sair()
	if id != _pedido or not _aberto:
		return
	fluxo.estado = ContaFluxo.Estado.OCIOSO
	_aviso_verificacao = ""
	_aplicar_com_foco_inicial()


# ---- login Google ----


# Vai ao passo Google e dispara o login no servico (sem esperar a rede). O codigo chega por `google_code_ready`.
func _iniciar_google(pelo_navegador: bool = false) -> void:
	_pedido += 1
	_limpar_senha()
	_toques.clear()
	_pressionado = -1
	_url_google = ""
	_pagina_aberta = false
	_conferindo = false
	fluxo.voltar_a_conta()
	# f848: no Android com o plugin o login e nativo ("Entrando" desde o toque, sem codigo); a reserva por navegador e escolha explicita.
	var alvo := _alvo()
	var nativo := not pelo_navegador and alvo.has_method("google_nativo_disponivel") and bool(alvo.google_nativo_disponivel())
	if nativo:
		fluxo.iniciar_google_nativo()
	else:
		fluxo.iniciar_google("")
	_ligar_google()
	_aplicar_com_foco_inicial()
	_executar_google.call_deferred(_pedido, pelo_navegador)


func _executar_google(id: int, pelo_navegador: bool = false) -> void:
	var alvo := _alvo()
	var resultado: ChumGamesAuth.AccountResult = null
	if pelo_navegador and alvo.has_method("entrar_com_google_navegador"):
		resultado = await alvo.entrar_com_google_navegador()
	elif alvo.has_method("entrar_com_google"):
		resultado = await alvo.entrar_com_google()
	await _processar_resultado(id, ContaFluxo.Passo.GOOGLE, resultado, alvo, ContaFluxo.Estado.AGUARDANDO)


# Cancelar: avisa o servico (que cancela o login no addon), abandona a espera e volta ao menu Conta sem erro.
func _cancelar_google() -> void:
	# O pedido sai de circulacao antes: a resposta de cancelamento do addon nao vira erro na tela.
	_pedido += 1
	_cancelar_no_servico()
	_ir_ao_passo(ContaFluxo.Passo.CONTA)


# O codigo vale 5 min (`ContaFluxo.GOOGLE_PRAZO_MS`): vencido, o fluxo vai a `LOGIN_CODE_EXPIRED`, o login e cancelado no
# servico e a tela mostra o erro com Voltar.
func _verificar_prazo_google() -> void:
	if fluxo.passo != ContaFluxo.Passo.GOOGLE or fluxo.estado != ContaFluxo.Estado.AGUARDANDO:
		return
	fluxo.verificar_prazo()
	if fluxo.estado != ContaFluxo.Estado.ERRO:
		return
	_pedido += 1
	_url_google = ""
	_cancelar_no_servico()
	_aplicar_com_foco_inicial()


func _cancelar_no_servico() -> void:
	var alvo := _alvo()
	if alvo.has_method("cancelar_google"):
		alvo.cancelar_google()


func _ligar_google() -> void:
	if _google_ligado:
		return
	var alvo := _alvo()
	if alvo.has_signal("google_code_ready"):
		alvo.connect("google_code_ready", _on_google_code_ready)
		_google_ligado = true
	if alvo.has_signal("google_conferencia_iniciada"):
		alvo.connect("google_conferencia_iniciada", _on_conferencia_iniciada)
		_google_ligado = true
	if alvo.has_signal("google_conferencia_concluida"):
		alvo.connect("google_conferencia_concluida", _on_conferencia_concluida)
		_google_ligado = true


func _desligar_google() -> void:
	if not _google_ligado:
		return
	_google_ligado = false
	var alvo := _alvo()
	if not is_instance_valid(alvo):
		return
	if alvo.has_signal("google_code_ready") and alvo.is_connected("google_code_ready", _on_google_code_ready):
		alvo.disconnect("google_code_ready", _on_google_code_ready)
	if alvo.has_signal("google_conferencia_iniciada") and alvo.is_connected("google_conferencia_iniciada", _on_conferencia_iniciada):
		alvo.disconnect("google_conferencia_iniciada", _on_conferencia_iniciada)
	if alvo.has_signal("google_conferencia_concluida") and alvo.is_connected("google_conferencia_concluida", _on_conferencia_concluida):
		alvo.disconnect("google_conferencia_concluida", _on_conferencia_concluida)


# O addon comecou a conferir o login por codigo (o jogador voltou do navegador): "Entrando...".
func _on_conferencia_iniciada() -> void:
	if not _aberto or fluxo.passo != ContaFluxo.Passo.GOOGLE or fluxo.estado != ContaFluxo.Estado.AGUARDANDO or fluxo.via_nativo:
		return
	if _conferindo:
		return
	_conferindo = true
	_conferencia_terminou = false
	_conferencia_inicio_ms = _agora_ms()
	_aplicar_com_foco_inicial()


func _agora_ms() -> int:
	return int(relogio.call()) if relogio.is_valid() else Time.get_ticks_msec()


# A conferencia acabou com o login ainda pendente: o "Entrando..." fica ate `ENTRANDO_MIN_MS` desde o inicio da conferencia (uma
# consulta que volta pendente por falha de rede no retorno nao pode devolver a tela a espera na hora); vencido o prazo, volta a
# espera (codigo + Copiar link), nunca fica preso. Login concluido ou falho chega por `_processar_resultado`
# (o fluxo deixa de aguardar e esta funcao nao faz nada).
func _on_conferencia_concluida() -> void:
	if not _conferindo:
		return
	_conferencia_terminou = true
	_voltar_da_conferencia_se_vencida()


# Chamada tambem pelo `_process`: o prazo vence sem Timer nem Thread.
func _voltar_da_conferencia_se_vencida() -> void:
	if not _conferindo or not _conferencia_terminou:
		return
	if _aberto and fluxo.passo == ContaFluxo.Passo.GOOGLE and fluxo.estado == ContaFluxo.Estado.AGUARDANDO:
		if _agora_ms() - _conferencia_inicio_ms < ENTRANDO_MIN_MS:
			return
		_conferindo = false
		_aplicar_com_foco_inicial()
	else:
		_conferindo = false


func _on_google_code_ready(display_code: String, url: String) -> void:
	if not _aberto or fluxo.passo != ContaFluxo.Passo.GOOGLE or fluxo.estado != ContaFluxo.Estado.AGUARDANDO or fluxo.via_nativo:
		return
	# O prazo de 5 min do codigo conta daqui (o addon so o entrega depois de criar o login no servidor).
	fluxo.iniciar_google(display_code)
	_url_google = url
	# Android: o addon ja abriu o navegador antes de emitir `code_ready`; "Abrir pagina" o abriria pela 2a vez, entao a tela
	# vai direto a espera (nao chama `_abrir_no_navegador`). Web e desktop mantem o botao (o navegador pode barrar a abertura).
	if _android():
		_esperar_login_no_navegador()
		if _pagina_aberta:
			return
	_aplicar_com_foco_inicial()


func _android() -> bool:
	if fonte_android.is_valid():
		return bool(fonte_android.call())
	return OS.get_name() == "Android"


# ---- verificar e-mail ----


# Reenviar (`reenviar` = true) ou "Ja verifiquei": a conta e relida e, verificada, o passo termina.
func _verificar(reenviar: bool) -> void:
	if fluxo.estado == ContaFluxo.Estado.ENVIANDO:
		return
	fluxo.estado = ContaFluxo.Estado.ENVIANDO
	fluxo.error_code = ""
	_pedido += 1
	_toques.clear()
	_pressionado = -1
	_aplicar()
	_executar_verificacao.call_deferred(_pedido, reenviar)


func _executar_verificacao(id: int, reenviar: bool) -> void:
	var alvo := _alvo()
	var resultado: ChumGamesAuth.AccountResult = null
	if reenviar:
		if alvo.has_method("reenviar_verificacao"):
			resultado = await alvo.reenviar_verificacao()
	elif alvo.has_method("conferir_verificacao"):
		resultado = await alvo.conferir_verificacao()
	# Reenviar tambem sai do passo Conta logado (`fluxo.passo` e CONTA ali): o resultado vai para a linha de estado dele.
	var no_passo := fluxo.passo == ContaFluxo.Passo.VERIFICAR_EMAIL or (reenviar and conta_logada())
	if id != _pedido or fluxo.estado != ContaFluxo.Estado.ENVIANDO:
		return
	if not no_passo:
		# A conta deixou de ser real com o reenvio em voo: a resposta e descartada, mas o fluxo nao fica preso em ENVIANDO.
		fluxo.estado = ContaFluxo.Estado.OCIOSO
		_aplicar()
		return
	fluxo.estado = ContaFluxo.Estado.OCIOSO
	if resultado == null or not resultado.ok:
		var codigo := resultado.error_code if resultado != null else "UNKNOWN"
		_aviso_verificacao = PREFIXO_ERRO + ContaErros.texto(codigo)
	elif reenviar:
		_aviso_verificacao = ContaPassoLogado.TEXTO_REENVIADO if fluxo.passo == ContaFluxo.Passo.CONTA else TEXTO_REENVIADO
	elif not _email_verificado(alvo):
		_aviso_verificacao = TEXTO_NAO_VERIFICADO
	else:
		_aviso_verificacao = ""
		var tem_apelido := true
		if alvo.has_method("apelido_local"):
			tem_apelido = not String(alvo.apelido_local()).is_empty()
		fluxo.resultado(true, "", true, tem_apelido)
		_aplicar_com_foco_inicial()
		_terminar_passo()
		return
	_aplicar()


# Fecha com a conta pronta ou avisa quem integra do passo que a tela nao desenha (Apelido).
func _terminar_passo() -> void:
	match fluxo.passo:
		ContaFluxo.Passo.CONCLUIDO:
			fechar(true)
		ContaFluxo.Passo.VERIFICAR_EMAIL, ContaFluxo.Passo.APELIDO:
			passo_alterado.emit(fluxo.passo)


func _submeter() -> void:
	if fluxo.estado == ContaFluxo.Estado.ENVIANDO:
		return
	var email := _campo_email.text.strip_edges()
	var senha := _campo_senha.text if fluxo.passo != ContaFluxo.Passo.RECUPERAR else ""
	if not fluxo.iniciar_envio(email, senha):
		_aplicar()
		return
	_pedido += 1
	_toques.clear()
	_pressionado = -1
	_aplicar()
	# Fire-and-forget (como `ApelidoDialogo._pedir`): o Godot nao deixa chamar corrotina sem `await` fora do motor.
	_executar.call_deferred(_pedido, fluxo.passo, email, senha)


func _executar(id: int, passo_enviado: int, email: String, senha: String) -> void:
	var alvo := _alvo()
	var resultado: ChumGamesAuth.AccountResult = null
	match passo_enviado:
		ContaFluxo.Passo.ENTRAR:
			if alvo.has_method("entrar_email"):
				resultado = await alvo.entrar_email(email, senha)
		ContaFluxo.Passo.CRIAR:
			if alvo.has_method("criar_conta_email"):
				resultado = await alvo.criar_conta_email(email, senha)
		ContaFluxo.Passo.RECUPERAR:
			if alvo.has_method("recuperar_senha"):
				resultado = await alvo.recuperar_senha(email)
	await _processar_resultado(id, passo_enviado, resultado, alvo, ContaFluxo.Estado.ENVIANDO)


# Resposta do servico a um pedido (e-mail ou Google): ignorada se o pedido foi abandonado (`id` velho) ou o estado mudou.
func _processar_resultado(
	id: int, passo_enviado: int, resultado: ChumGamesAuth.AccountResult, alvo: Object, estado_esperado: int
) -> void:
	if id != _pedido or fluxo.estado != estado_esperado:
		return
	var ok := resultado != null and resultado.ok
	var codigo := "" if ok else (resultado.error_code if resultado != null else "UNKNOWN")
	if not ok and passo_enviado == ContaFluxo.Passo.GOOGLE and fluxo.via_nativo:
		# Folha nativa: cancelar volta ao menu Conta sem aviso; sem credencial/suporte oferece a reserva (a decisao e do servico).
		if codigo == CODIGO_CANCELADO:
			_ir_ao_passo(ContaFluxo.Passo.CONTA)
			return
		if alvo.has_method("oferece_reserva_google") and bool(alvo.oferece_reserva_google(codigo)):
			_conferindo = false
			_url_google = ""
			fluxo.falha_google_com_reserva(codigo)
			_aplicar_com_foco_inicial()
			return
	if passo_enviado == ContaFluxo.Passo.RECUPERAR and codigo in CODIGOS_RECUPERAR_NEUTROS:
		ok = true
		codigo = ""
	var tem_apelido := true
	var existente := passo_enviado == ContaFluxo.Passo.ENTRAR or passo_enviado == ContaFluxo.Passo.GOOGLE
	if ok and existente and alvo.has_method("carregar_apelido"):
		# Conta existente: o apelido vem do perfil no servidor; o cache local decide se falta escolher um.
		await alvo.carregar_apelido()
		if id != _pedido or fluxo.estado != estado_esperado:
			return
	if ok and passo_enviado != ContaFluxo.Passo.RECUPERAR:
		tem_apelido = _tem_apelido(alvo, passo_enviado)
	var verificado := _email_verificado(alvo) if ok else true
	fluxo.resultado(ok, codigo, verificado, tem_apelido)
	_url_google = ""
	_conferindo = false
	# A senha nunca fica na tela: erro (ou conta que ja existe) esvazia o campo; o e-mail digitado fica.
	if not ok or fluxo.passo != passo_enviado:
		_limpar_senha()
	_aplicar_com_foco_inicial()
	_terminar_passo()


func _tem_apelido(alvo: Object, passo_enviado: int) -> bool:
	# Conta nova nasce sem apelido; conta existente le o cache do servico.
	if passo_enviado == ContaFluxo.Passo.CRIAR:
		return false
	if alvo.has_method("apelido_local"):
		return not String(alvo.apelido_local()).is_empty()
	return true


func _email_verificado(alvo: Object) -> bool:
	if not alvo.has_method("conta"):
		return true
	var dados: Variant = alvo.conta()
	if dados is Dictionary:
		return bool((dados as Dictionary).get("email_verified", false))
	return true


# ---- entrada ----


func _consultar_teclado() -> bool:
	if teclado_aberto.is_valid():
		return bool(teclado_aberto.call())
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return false
	return DisplayServer.virtual_keyboard_get_height() > 0


func _campo_do_item(item: int) -> LineEdit:
	return _campo_email if item == Item.CAMPO_EMAIL else _campo_senha


func _item_campo_em(pos: Vector2) -> int:
	for item: int in [Item.CAMPO_EMAIL, Item.CAMPO_SENHA]:
		if item_habilitado(item) and _rects[item].has_point(pos):
			return item
	return -1


func _item_botao_em(pos: Vector2) -> int:
	for i in N_BOTOES:
		var item := Item.BOTAO_0 + i
		if _visivel[item] and _rects[item].has_point(pos):
			return item
	return -1


func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	return _tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)


# true se consumiu o evento: o toque dentro de um campo habilitado segue para o `LineEdit` (foco e teclado do sistema).
func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	if pressionado:
		if _item_campo_em(pos) != -1:
			return false
		if _foco_recente():
			_toques[dedo] = -1
			return true
		var item := _item_botao_em(pos)
		_toques[dedo] = item
		_pressionado = item if item != -1 and item_habilitado(item) else -1
		_aplicar()
		return true
	if not _toques.has(dedo) and _item_campo_em(pos) != -1:
		return false
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	_aplicar()
	if inicio != -1 and _rects[inicio].has_point(pos):
		_acionar(inicio)
	return true


func _acionar(item: int) -> void:
	if item < Item.BOTAO_0 or not item_habilitado(item):
		return
	UiSfx.click()
	_executar_acao(_acoes[item])


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null:
		if not key.pressed:
			return false
		if (_foco == Item.CAMPO_EMAIL or _foco == Item.CAMPO_SENHA) and item_habilitado(_foco):
			return _tratar_tecla_no_campo(key)
		if key.echo:
			return false
	if event.is_action_pressed("pause"):
		_voltar_pelo_teclado()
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


# Com o campo focado so Esc volta; Enter avanca (e-mail -> senha) ou envia; cima/baixo trocam o foco; P e Espaco entram no
# texto (a tela de baixo consumiria a acao antes do `LineEdit`).
func _tratar_tecla_no_campo(key: InputEventKey) -> bool:
	if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
		if not key.echo:
			_voltar_pelo_teclado()
		return true
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		if not key.echo:
			if _foco == Item.CAMPO_EMAIL and item_habilitado(Item.CAMPO_SENHA):
				_definir_foco(Item.CAMPO_SENHA)
			else:
				_executar_acao(Acao.SUBMETER)
		return true
	if key.is_action_pressed("ui_down"):
		if not key.echo:
			_mover_foco(1)
		return true
	if key.is_action_pressed("ui_up"):
		if not key.echo:
			_mover_foco(-1)
		return true
	if key.is_action_pressed("pause") or key.keycode == KEY_SPACE:
		_inserir_no_campo(_campo_do_item(_foco), key)
		return true
	return false


func _voltar_pelo_teclado() -> void:
	_executar_acao(Acao.VOLTAR)


func _inserir_no_campo(campo: LineEdit, key: InputEventKey) -> void:
	var letra: String = ""
	if key.unicode > 0:
		letra = String.chr(key.unicode)
	elif key.keycode == KEY_SPACE:
		letra = " "
	elif key.keycode >= KEY_A and key.keycode <= KEY_Z:
		letra = String.chr(key.keycode)
		if not key.shift_pressed:
			letra = letra.to_lower()
	if letra.is_empty():
		return
	if campo.has_selection():
		var de: int = campo.get_selection_from_column()
		var ate: int = campo.get_selection_to_column()
		campo.delete_text(de, ate)
		campo.caret_column = de
	campo.insert_text_at_caret(letra)
	# `insert_text_at_caret` nao emite `text_changed`: o estado se refaz aqui.
	_on_texto_mudou(campo.text)


func _itens_foco() -> Array[int]:
	var itens: Array[int] = []
	for item in N_ITENS:
		if item_habilitado(item):
			itens.append(item)
	return itens


func _mover_foco(passo_foco: int) -> void:
	var itens := _itens_foco()
	if itens.is_empty():
		return
	var indice := itens.find(_foco)
	_definir_foco(itens[posmod(indice + passo_foco, itens.size())] if indice != -1 else itens[0])


func _definir_foco(novo: int) -> void:
	if novo != _foco:
		_foco = novo
		UiSfx.focus()
	_aplicar()


# Editar o texto limpa o erro (e a resposta de Recuperar): o formulario volta a repouso.
func _on_texto_mudou(_texto: String) -> void:
	if fluxo.estado == ContaFluxo.Estado.ENVIANDO:
		return
	if fluxo.estado == ContaFluxo.Estado.ERRO or fluxo.estado == ContaFluxo.Estado.SUCESSO:
		fluxo.estado = ContaFluxo.Estado.OCIOSO
		fluxo.error_code = ""
		_aplicar()


func _on_campo_foco(item: int) -> void:
	if _aberto and _foco != item and item_habilitado(item):
		_foco = item
		_aplicar()


func _atualizar_estilo_campo(item: int) -> void:
	var campo := _campo_do_item(item)
	if campo == null:
		return
	campo.add_theme_stylebox_override("normal", _estilo_campo("foco" if campo.has_focus() else "normal"))


func _sincronizar_foco_dos_campos() -> void:
	if not _aberto:
		return
	for item: int in [Item.CAMPO_EMAIL, Item.CAMPO_SENHA]:
		var campo := _campo_do_item(item)
		if not campo.is_inside_tree():
			continue
		if _foco == item and item_habilitado(item):
			if not campo.has_focus() and campo.is_visible_in_tree():
				campo.grab_focus()
		elif campo.has_focus():
			campo.release_focus()


func _soltar_foco_dos_campos() -> void:
	for item: int in [Item.CAMPO_EMAIL, Item.CAMPO_SENHA]:
		var campo := _campo_do_item(item)
		if campo != null and campo.has_focus():
			campo.release_focus()


func _parar_tweens() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	UiHelpers.tela_repouso(_raiz, _fundo)


# ---- nos ----


func _colocar(no: Control, r: Rect2) -> void:
	no.position = r.position
	no.size = r.size


# Label com quebra de linha: o `size` colocado e limitado pelo minimo EM CACHE, calculado com a largura antiga (0 no `_ready`),
# que da uma altura de ~1500 px; o texto, centrado nela, sai da tela (o aviso e o e-mail sumiam no jogo). O cache so se
# atualiza depois (sinal `minimum_size_changed`): ai o `size` e colocado de novo, ja com a largura certa.
func _recolocar_aviso() -> void:
	if _rect_aviso.size != Vector2.ZERO:
		_colocar(_aviso, _rect_aviso)


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p


# Linha de erro: estilo `placa_erro` do kit (fonte, cor e alinhamento a esquerda do `ui.json`); quebra em 2 linhas quando a
# mensagem passa da placa.
func _novo_label_erro() -> Label:
	var l := UiHelpers.novo_label_placa("", "placa_erro")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.visible = false
	return l


# Campo de texto: pilula do kit, fonte do jogo. A senha e `secret`: o texto nunca e desenhado.
func _novo_campo(secreto: bool) -> LineEdit:
	var c := LineEdit.new()
	c.max_length = SENHA_MAX if secreto else EMAIL_MAX
	c.virtual_keyboard_enabled = true
	c.context_menu_enabled = false
	c.secret = secreto
	c.secret_character = "*"
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.add_theme_font_override("font", UiHelpers.FONTE)
	c.add_theme_font_size_override("font_size", TAMANHO_TEXTO)
	c.add_theme_color_override("font_color", UiHelpers.cor_texto_campo())
	c.add_theme_color_override("font_uneditable_color", UiHelpers.cor_texto_campo())
	c.add_theme_color_override("caret_color", UiHelpers.cor_texto_campo())
	# Exemplo dentro do campo na cor `placa_sec` do kit (como nos yaml); some ao digitar.
	c.add_theme_color_override("font_placeholder_color", UiHelpers.kit().label_settings("placa_sec").font_color)
	c.add_theme_stylebox_override("normal", _estilo_campo("normal"))
	c.add_theme_stylebox_override("read_only", _estilo_campo("desligado"))
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var item := Item.CAMPO_SENHA if secreto else Item.CAMPO_EMAIL
	c.text_changed.connect(_on_texto_mudou)
	c.focus_entered.connect(_on_campo_foco.bind(item))
	c.focus_entered.connect(_atualizar_estilo_campo.bind(item))
	c.focus_exited.connect(_atualizar_estilo_campo.bind(item))
	return c


func _estilo_campo(estado_campo: String) -> StyleBoxTexture:
	var s := UiHelpers.estilo_campo(estado_campo)
	s.content_margin_left = MARGEM_CAMPO_H
	s.content_margin_right = MARGEM_CAMPO_H
	s.content_margin_top = MARGEM_CAMPO_V
	s.content_margin_bottom = MARGEM_CAMPO_V
	return s
