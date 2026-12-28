extends Node

# f670 T5: autoload do ranking online. Fino: decide se liga (decisor de desligamento + arquivo local), configura o
# autoload `ChumGames` do addon e expoe `enviar_partida`. Sem `class_name` (o nome e do autoload).
# Regras: `_ready` nunca espera rede (sem `await`) e nunca da `push_error`; DESLIGADO = `enviar_partida` devolve
# `NOT_CONFIGURED` sem tocar o addon, o disco ou a rede. Ordem dos autoloads: depois de `Global` e de `ChumGames`.

# `estado` = `ChumGamesClient.SubmitState` (SENT, QUEUED, DROPPED, ERROR); `modo_id` do envio.
signal envio_concluido(estado: int, modo_id: String)

# f693 T2: desfecho do envio de UMA partida, identificada pelo id que `enviar_partida_sem_esperar` devolveu (SENT,
# QUEUED, DROPPED e ERROR; desligado = ERROR/NOT_CONFIGURED). `codigo` = `error_code` so em ERROR.
signal envio_da_partida_concluido(id_partida: int, estado: int, codigo: String)

# f673 T3b: posicao do jogador no escopo pedido (`get_my_rank`), so emitida com posicao > 0 (erro, timeout, `data` nula
# e resposta sem rank nao emitem nada: quem ouve segue sem numero).
signal posicao_obtida(modo_id: String, posicao: int)

# O apagar dos dados do ranking terminou com sucesso no servidor e o local do jogo ja foi limpo (a Stage descarta o
# cache de periodo).
signal dados_apagados

# O apelido local mudou (aceito pelo servidor, carregado do perfil ou limpo pelo apagar: "" = sem apelido).
signal apelido_alterado(nome: String)

# f847 T3: o envio de uma partida ficou retido na fila por falta de conta (`Result.blocked_by`, ex.: "ACCOUNT_REQUIRED").
# So QUEUED com `blocked_by` preenchido emite (offline/retry nao). Emitido DEPOIS dos sinais de envio que ja existiam.
signal envio_bloqueado(codigo: String)

# f847 T3: a conta do addon mudou (entrada, saida, conversao, verificacao); as telas de conta releem `conta()`.
signal conta_alterada

# f847 T9.corr3 (09 linha 44): o reenvio do recorde local (entrada em conta existente) terminou, qualquer que seja o desfecho
# (SENT, QUEUED, falha). Emitido UMA vez, quando o ultimo envio em voo volta; quem segurava o pedido da lista o libera aqui.
signal reenvio_recorde_concluido

# f847 T3: o addon gerou o codigo do login Google; repassado identico (o `secret` nunca chega ao jogo).
signal google_code_ready(display_code: String, url: String)

# f848 T9: o addon comecou/terminou a conferencia do login por codigo (repasse de `google_check_started`/`google_check_finished`).
signal google_conferencia_iniciada
signal google_conferencia_concluida

# Resultado de `apagar_meus_dados`.
enum ResultadoApagar { APAGADO, SEM_CONEXAO, ERRO_SERVIDOR, DESLIGADO, CONTA_CAIU }

# Resultado de `definir_apelido`/`carregar_apelido`: a enum e de `RankingApelido` (mesma que `classificar` devolve).
const ResultadoApelido = RankingApelido.ResultadoApelido

const CODIGO_NAO_CONFIGURADO := "NOT_CONFIGURED"
const CODIGOS_SEM_CONEXAO: Array[String] = ["OFFLINE", "TIMEOUT", "CANCELLED"]
const CODIGO_CANCELADO := "CANCELLED"
# f848 T9: o login nativo nao deu certo por motivo que a reserva por navegador pode resolver.
const CODIGO_GOOGLE_NATIVO_INDISPONIVEL := "GOOGLE_NATIVE_UNAVAILABLE"
# f848 T9 corr1: `network` do plugin = sem rede (o texto "Sem conexão" ja existe em `ContaErros`).
const CODIGO_PLUGIN_REDE := "network"
const CODIGO_SEM_REDE := "OFFLINE"
const SEGUNDOS_POR_DIA := 86400
const CAMINHO_EXCLUIR_CONTA := "/excluir-conta"

# f847 T3 (D4=B): modos cujo melhor recorde local e reenviado ao entrar em conta existente. O Diario fica de fora (seed por
# dia). A duracao do reenvio e sintetica: o recorde guardado nao tem duracao, entao usa `ceil(pontos * 1000 / 6)` (a menor que
# passa a plausibilidade de 6 pontos/s do servidor), com piso de 1000 ms e teto do modo.
const MODOS_REENVIO: Array[StringName] = [GameModes.ID_CLASSICO, GameModes.ID_PURO, GameModes.ID_TEMPO]
# Plausibilidade do servidor (config do jogo `gecko-jump` no chumgames, igual para todos os modos): `score*1000 <=
# maxPointsPerSec*durationMs`, `minDurationMs` 1000. `maxDurationMs` por modo: 3600000 no Classico/Puro, 65000 no Tempo.
const REENVIO_PONTOS_POR_SEGUNDO := 6
const REENVIO_DURACAO_MINIMA_MS := 1000
const REENVIO_DURACAO_MAXIMA_PADRAO_MS := 3600000
const REENVIO_DURACAO_MAXIMA_MS := {"tempo": 65000}

# f847 T9.corr4 (09 linha 53): a lista publica do servidor sai com `Cache-Control: public, max-age=15, s-maxage=30`, entao o navegador
# e o CDN podem devolver a copia guardada por ate 30 s. Depois de um score PROPRIO aceito (SENT) a lista tem de ser pedida fresca
# (`get_leaderboard(..., fresh = true)`) durante essa janela; passada ela a copia do CDN ja expirou e o pedido normal serve.
const JANELA_LISTA_FRESCA_MS := 30000

# f752 T16: seam de debug `?ranking=falso` (`ModoRankingFalso`): liga com o transporte falso (`RankingBackendFalso`) mesmo
# sob automacao, sem rede, sem o `ranking_local.cfg` e sem tocar os arquivos locais do jogador (caminhos proprios abaixo).
const URL_FALSA := "https://ranking-falso.exemplo.test/api"
const CHAVE_FALSA := "chave-falsa"
const CAMINHO_FALSO_SESSAO := "user://ranking_falso_sessao.cfg"
const CAMINHO_FALSO_FILA := "user://ranking_falso_fila.json"
const CAMINHO_FALSO_APELIDO := "user://ranking_falso_apelido.cfg"
const CAMINHO_FALSO_ENVIADO := "user://ranking_falso_enviado.cfg"

# Seams de teste (valores de producao nos defaults).
var fonte_sinais: Callable = Callable()
# Valor bruto do parametro `ranking` (Callable() -> Variant); invalido = `ModoRankingFalso.read_raw()`.
var fonte_modo_falso: Callable = Callable()
# Valor bruto do parametro `conta` (Callable() -> Variant); so vale com o falso ligado; invalido = `ModoContaFalso.read_raw()`.
var fonte_modo_conta: Callable = Callable()
# Valor bruto do parametro `lista` (Callable() -> Variant); so vale com o falso ligado; invalido = `ModoListaFalso.read_raw()`.
var fonte_modo_lista: Callable = Callable()
# Transporte falso em uso (so com `?ranking=falso`); null nos demais.
var backend_falso: RankingBackendFalso = null
var caminho_config: String = RankingConfigJogo.CAMINHO_PADRAO
var is_debug: bool = OS.is_debug_build()
var http_inicial: ChumGamesHttp = null
var caminhos_iniciais: Dictionary = {}
var relogio_dia: Callable = Callable()
var aviso: Callable = Callable()
# f847 T3: duplo do addon para os metodos (null = o autoload `ChumGames`); os sinais vem sempre do autoload.
var addon: Node = null
# f848 T9: ponte do plugin Android (null = criada sob demanda); o teste injeta uma com seams.
var google_nativo: GoogleNativo = null
# `account()` do addon (Callable() -> Dictionary); invalido = `addon.account()`.
var fonte_conta: Callable = Callable()
# Stores do reenvio do recorde (Callable() -> Dictionary modo_id -> BestScoreStore); invalido = os do `Global`.
var fonte_stores: Callable = Callable()
# Arquivo do "ja enviado hoje" do Diario ("" = EnvioDiarioStore.caminho_padrao(), isolado pela suite do GUT).
var caminho_enviado: String = ""
# Arquivo do cache do apelido ("" = RankingApelidoStore.caminho_padrao(), isolado pela suite do GUT).
var caminho_apelido: String = ""
# Relogio monotonico em ms (Callable() -> int) da janela da lista fresca; invalido = `Time.get_ticks_msec()`.
var relogio_ms: Callable = Callable()

# Estado observavel.
var ligado: bool = false
var motivo_desligado: String = ""
# Ambiente do `ranking_local.cfg` (`dev`/`emulador`/`prod`) quando ligado por ele; "" desligado ou ligado por `usar`.
var ambiente: String = ""
var flush_disparos: int = 0
# f673 T3: codigo do erro do ultimo `envio_concluido` com estado ERROR ("" nos demais); gravado ANTES do sinal
var ultimo_codigo_erro: String = ""
var ready_concluido: bool = false
# Ligado pelo seam `?ranking=falso` (transporte falso): o apagar nao mexe nos arquivos padrao do jogador.
var ligado_falso: bool = false
# Contador de apagares bem-sucedidos: `definir_apelido`/`carregar_apelido` em voo descartam a resposta se ele mudou.
var _geracao_apagado: int = 0
# Ultimo id entregue por `enviar_partida_sem_esperar` (1, 2, ...; 0 = chamada direta sem id).
var _ultimo_id_partida: int = 0
# `uid` da ultima conta vista (ligar ou `account_changed`): o reenvio do recorde so dispara quando ele muda.
var _uid_conhecido: String = ""
# `uid` da ultima conta real vista (so em memoria). Sessao vazia ou anonima nao o limpa: e o que mostra que a conta real caiu.
# Limpam: `sair()` e o apagar que concluiu para essa conta.
var _uid_conta_real: String = ""
# Config com que o addon foi ligado (`url_excluir_conta` le o `web_base_url` dela).
var _config_ativa: ChumGamesConfig = null
# Envios do reenvio do recorde local ainda sem resposta (`reenvio_pendente`).
var _reenvios_em_voo: int = 0
# Instante (`_agora_ms`) do ultimo score PROPRIO aceito pelo servidor (`score_flushed`); -1 = nenhum.
var _ultimo_envio_aceito_ms: int = -1


func _ready() -> void:
	ChumGames.score_flushed.connect(_on_score_flushed)
	ChumGames.score_dropped.connect(_on_score_dropped)
	ChumGames.account_changed.connect(_on_account_changed)
	ChumGames.google_code_ready.connect(_on_google_code_ready)
	ChumGames.google_check_started.connect(_on_google_check_started)
	ChumGames.google_check_finished.connect(_on_google_check_finished)
	var raw_falso: Variant = fonte_modo_falso.call() if fonte_modo_falso.is_valid() else ModoRankingFalso.read_raw()
	if ModoRankingFalso.decide(raw_falso, is_debug):
		var raw_conta: Variant = fonte_modo_conta.call() if fonte_modo_conta.is_valid() else ModoContaFalso.read_raw()
		var raw_lista: Variant = fonte_modo_lista.call() if fonte_modo_lista.is_valid() else ModoListaFalso.read_raw()
		_ligar_falso(ModoContaFalso.decide(raw_conta, is_debug), ModoListaFalso.decide(raw_lista, is_debug))
		ready_concluido = true
		return
	var sinais: Dictionary = fonte_sinais.call() if fonte_sinais.is_valid() else RankingDesligamento.coletar()
	motivo_desligado = RankingDesligamento.motivo(sinais)
	if motivo_desligado.is_empty():
		var config := RankingConfigJogo.carregar(caminho_config, is_debug, aviso)
		if config != null and _ligar(config, http_inicial, caminhos_iniciais):
			ambiente = RankingConfigJogo.ambiente_de(caminho_config)
	ready_concluido = true


# Seam de teste: liga com config e transporte duplo, ignorando o decisor e o arquivo. `caminhos`: `sessao` e `fila`.
func usar(config: ChumGamesConfig, http_duplo: ChumGamesHttp = null, caminhos: Dictionary = {}) -> bool:
	return _ligar(config, http_duplo, caminhos)


# Envia a partida ao ranking. Desligado = Result `NOT_CONFIGURED` (estado ERROR) sem excecao. Quem nao quer esperar
# chama sem `await` (fire-and-forget): a derrota nunca depende da rede.
func enviar_partida(
	modo_id: String, pontos: int, duration_ms: int, seed: Variant = null, dia_da_partida: int = -1, id_partida: int = 0
) -> ChumGamesClient.Result:
	if not ligado:
		var desligado := _nao_configurado()
		envio_da_partida_concluido.emit(id_partida, int(desligado.state), desligado.error_code)
		return desligado
	# Dia marcado: o dia da partida (Diario: o da Stage, o mesmo da seed) quando informado; senao o do envio, capturado
	# antes da rede (a resposta pode chegar depois da virada do dia UTC).
	var dia_do_envio: int = dia_da_partida if dia_da_partida >= 0 else _dia_atual()
	var resultado: ChumGamesClient.Result = await _addon().submit_score(modo_id, pontos, duration_ms, seed)
	_emitir_se_enfileirado_ou_erro(resultado, modo_id)
	_emitir_da_partida(resultado, id_partida)
	_emitir_se_bloqueado(resultado)
	# Diario: so envio aceito (SENT ou QUEUED, que o addon reenvia) marca o dia; DROPPED e ERROR liberam outra tentativa.
	if modo_id == String(GameModes.ID_DIARIO) and pontos > 0 and resultado != null:
		if resultado.state == ChumGamesClient.SubmitState.SENT or resultado.state == ChumGamesClient.SubmitState.QUEUED:
			_marcar_dia(dia_do_envio)
	return resultado


# Fire-and-forget para a Stage: o envio e adiado para o fim do frame (`call_deferred`), entao quem chama nunca espera
# a rede. O Godot nao deixa chamar corrotina sem `await` (erro em runtime quando ela suspende): o adiamento roda
# dentro do motor, sem chamador a esperar o resultado.
func enviar_partida_sem_esperar(
	modo_id: String, pontos: int, duration_ms: int, seed: Variant = null, dia_da_partida: int = -1
) -> int:
	_ultimo_id_partida += 1
	var id_partida: int = _ultimo_id_partida
	enviar_partida.call_deferred(modo_id, pontos, duration_ms, seed, dia_da_partida, id_partida)
	return id_partida


# f673 T3b: le a posicao do jogador (`GET` de `get_my_rank` pelo addon) e a anuncia por `posicao_obtida`. Desligado = 0
# sem tocar addon, disco ou rede. Sem timer proprio (prazo = o do transporte) e sem `push_error`.
func consultar_posicao(modo_id: String, escopo: String = "daily") -> int:
	if not ligado:
		return 0
	var resultado: ChumGamesClient.Result = await ChumGames.get_my_rank(modo_id, escopo)
	var posicao: int = RankingTelaDados.rank_do_jogador(resultado)
	if posicao > 0:
		posicao_obtida.emit(modo_id, posicao)
	return posicao


# Fire-and-forget (mesmo motivo de `enviar_partida_sem_esperar`): a Stage nunca espera a rede da posicao.
func consultar_posicao_sem_esperar(modo_id: String, escopo: String = "daily") -> void:
	consultar_posicao.call_deferred(modo_id, escopo)


# Apaga os dados do ranking no servidor (`DELETE /v1/me` pelo addon) e, so com `deleted:true`, limpa o local do jogo
# (o addon limpa sessao e fila). Sem timer proprio: o prazo e o do transporte do addon (10 s por requisicao). A
# corrotina nao depende de quem chamou: resposta de sucesso atrasada (chamador desistiu) tambem limpa e emite o sinal.
# Falha de qualquer tipo nao muda nada local; repetir a chamada e sempre seguro (token ja apagado = 401, o addon
# renova e o retry so recria conta anonima). Sem `push_error` em nenhum caso.
# Conta real que caiu (o addon encerrou a sessao recusada) = CONTA_CAIU, sem pedido se ja tinha caido: senao o addon
# apagaria uma conta anonima nova e a real seguiria no servidor. Troca de conta durante o pedido com sucesso = APAGADO
# sem limpar o local nem emitir (o local agora e o da conta aberta).
func apagar_meus_dados() -> int:
	if not ligado: return ResultadoApagar.DESLIGADO
	if _conta_real_caiu():
		return ResultadoApagar.CONTA_CAIU
	var uid_antes: String = str(_conta_do_addon().get("uid", ""))
	var resultado: ChumGamesClient.Result = await ChumGames.delete_my_data()
	if resultado == null:
		return ResultadoApagar.CONTA_CAIU if _conta_real_caiu() else ResultadoApagar.ERRO_SERVIDOR
	if resultado.ok:
		var uid_no_fim: String = str(_conta_do_addon().get("uid", ""))
		if _uid_conta_real == uid_antes:
			_uid_conta_real = ""
		if not uid_no_fim.is_empty() and uid_no_fim != uid_antes:
			return ResultadoApagar.APAGADO
		_geracao_apagado += 1
		_limpar_dados_locais()
		dados_apagados.emit()
		apelido_alterado.emit("")
		return ResultadoApagar.APAGADO
	if _conta_real_caiu():
		return ResultadoApagar.CONTA_CAIU
	if resultado.error_code == CODIGO_NAO_CONFIGURADO:
		return ResultadoApagar.DESLIGADO
	if CODIGOS_SEM_CONEXAO.has(resultado.error_code):
		return ResultadoApagar.SEM_CONEXAO
	return ResultadoApagar.ERRO_SERVIDOR


# Apelido do jogador no ranking (`PUT /v1/me/nickname` pelo addon). Desligado = DESLIGADO sem tocar addon, disco ou
# rede. O texto vai normalizado; so o apelido DEVOLVIDO pelo servidor (fonte de verdade) entra no cache e no sinal.
# Qualquer falha deixa cache e sinal como estavam; repetir a chamada e sempre seguro. Sem timer proprio (prazo = o do
# transporte do addon) e sem `push_error`.
func definir_apelido(nome: String) -> int:
	if not ligado:
		return ResultadoApelido.DESLIGADO
	var geracao: int = _geracao_apagado
	var resultado: ChumGamesClient.Result = await ChumGames.set_nickname(RankingApelido.normalizar(nome))
	# Um apagar bem-sucedido durante o voo limpou o cache: a resposta tardia nao o regrava nem emite o sinal.
	# ERRO_SERVIDOR (sem estado novo na enum): a UI mostra falha e o jogador pode repetir, o que e sempre seguro.
	if _apagou_desde(geracao):
		return ResultadoApelido.ERRO_SERVIDOR
	if resultado == null:
		return ResultadoApelido.ERRO_SERVIDOR
	if not resultado.ok:
		return RankingApelido.classificar(resultado.error_code)
	var apelido: Variant = _campo_apelido(resultado.data)
	if not (apelido is String) or (apelido as String).strip_edges().is_empty():
		return ResultadoApelido.ERRO_SERVIDOR
	return _guardar_apelido(apelido as String)


# Apelido em cache (o aceito pelo servidor), "" sem apelido.
func apelido_local() -> String:
	return _store_apelido().ler()


# Le o perfil (`GET /v1/me`): `nickname` String grava o cache, null limpa; ambos emitem `apelido_alterado`. Falha
# (rede, servidor, resposta sem o campo) nao mexe no cache. SALVO = cache sincronizado com o servidor, inclusive
# limpo quando o perfil volta com `nickname: null` (nao quer dizer "apelido gravado"). Perfil que chega depois de um
# apagar bem-sucedido e descartado (ERRO_SERVIDOR, sem gravar nem emitir).
func carregar_apelido() -> int:
	if not ligado:
		return ResultadoApelido.DESLIGADO
	var geracao_perfil: int = _geracao_apagado
	var resultado: ChumGamesClient.Result = await ChumGames.get_profile()
	if _apagou_desde(geracao_perfil):
		return ResultadoApelido.ERRO_SERVIDOR
	if resultado == null:
		return ResultadoApelido.ERRO_SERVIDOR
	if not resultado.ok:
		return RankingApelido.classificar(resultado.error_code)
	if not (resultado.data is Dictionary) or not (resultado.data as Dictionary).has("nickname"):
		return ResultadoApelido.ERRO_SERVIDOR
	var apelido: Variant = (resultado.data as Dictionary)["nickname"]
	if apelido == null:
		_store_apelido().limpar()
		apelido_alterado.emit("")
		return ResultadoApelido.SALVO
	if apelido is String and not (apelido as String).strip_edges().is_empty():
		return _guardar_apelido(apelido as String)
	return ResultadoApelido.ERRO_SERVIDOR


# ---- f847 T3: conta (fachada fina do addon) ----
# Desligado = `AccountResult` NOT_CONFIGURED sem tocar addon, disco ou rede. E-mail e senha so passam ao addon: nunca viram
# sinal, log, `push_error` nem estado do servico.


func conta() -> Dictionary:
	if not ligado:
		return {}
	return _conta_do_addon()


func entrar_email(email: String, senha: String) -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	return await _addon().sign_in_email(email, senha)


func criar_conta_email(email: String, senha: String) -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	return await _addon().sign_up_email(email, senha)


func recuperar_senha(email: String) -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	return await _addon().send_password_reset(email)


func reenviar_verificacao() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	return await _addon().send_verification_email()


func conferir_verificacao() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	return await _addon().refresh_account_state()


func sair() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	_uid_conta_real = ""
	return _addon().sign_out()


# f848 T9: no Android com o plugin e o client ID, o login e nativo (o plugin devolve o ID token e o addon troca por
# `sign_in_with_google_token`); web, desktop e o transporte falso seguem pelo fluxo por codigo.
func entrar_com_google() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	if not google_nativo_disponivel():
		_usar_abridor_do_jogo()
		return await _addon().start_google_login()
	var nativo: GoogleNativo = _nativo()
	var resultado: GoogleNativo.Resultado = await nativo.entrar()
	if not resultado.ok:
		return _falha_google_nativa(resultado.codigo)
	return await _addon().sign_in_with_google_token(resultado.id_token, resultado.nonce)


# Escolha explicita da reserva por navegador (nunca disparada sozinha): sempre o fluxo por codigo.
func entrar_com_google_navegador() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	_usar_abridor_do_jogo()
	return await _addon().start_google_login()


# f872 T1: o login por codigo do addon abre a pagina pelo ponto unico do jogo. Chamado antes de cada login: o client recria
# a instancia quando o `auth` muda. Addon sem `client` (espiao de teste) ou `client` nulo: nada a fazer.
func _usar_abridor_do_jogo() -> void:
	var cliente: Variant = _addon().get("client")
	if cliente is ChumGamesClient:
		(cliente as ChumGamesClient).google_login().url_opener = RankingPrivacidade.abrir_url_com_erro


func google_nativo_disponivel() -> bool:
	return not ligado_falso and _nativo().disponivel()


# Unica fonte da condicao que a tela usa para mostrar o botao da reserva por navegador.
func oferece_reserva_google(codigo: String) -> bool:
	return codigo == CODIGO_GOOGLE_NATIVO_INDISPONIVEL


# Pede ao addon a conferencia imediata do login por codigo (o jogador voltou do navegador).
func conferir_login_google() -> void:
	if not ligado:
		return
	_addon().check_google_login_now()


func cancelar_google() -> ChumGamesAuth.AccountResult:
	if not ligado:
		return _conta_nao_configurada()
	if google_nativo != null:
		google_nativo.abandonar()
	_addon().cancel_google_login()
	if is_instance_valid(backend_falso):
		backend_falso.cancelar_login()
	return ChumGamesAuth.AccountResult.success()


# Pagina de exclusao de conta do site (f845): `web_base_url` da config ativa (sem barra final) + `/excluir-conta`. Vazia com o
# ranking desligado ou sem `web_base_url`; o jogo nao fixa dominio.
func url_excluir_conta() -> String:
	if not ligado or _config_ativa == null:
		return ""
	var base: String = _config_ativa.web_base_url.strip_edges()
	while base.ends_with("/"):
		base = base.trim_suffix("/")
	if base.is_empty():
		return ""
	return base + CAMINHO_EXCLUIR_CONTA


func _addon() -> Node:
	return addon if addon != null else ChumGames


func _conta_do_addon() -> Dictionary:
	if fonte_conta.is_valid():
		return fonte_conta.call()
	return _addon().account()


func _conta_nao_configurada() -> ChumGamesAuth.AccountResult:
	var resultado := ChumGamesAuth.AccountResult.failure(CODIGO_NAO_CONFIGURADO)
	resultado.message = "ranking desligado"
	return resultado


func _on_account_changed() -> void:
	# O reenvio sai ANTES do sinal: quem reage a `conta_alterada` (a lista do ranking) ja ve `reenvio_pendente()` e espera o POST
	# antes do GET (09 linha 44). Sem `await`: o handler nunca espera a rede.
	if ligado:
		_anotar_conta_real()
	_avaliar_reenvio_do_recorde()
	conta_alterada.emit()


func _anotar_conta_real() -> void:
	var dados: Dictionary = _conta_do_addon()
	var uid: String = str(dados.get("uid", ""))
	if bool(dados.get("is_real_account", false)) and not uid.is_empty():
		_uid_conta_real = uid


# Havia conta real e a sessao aberta ja nao e ela.
func _conta_real_caiu() -> bool:
	if _uid_conta_real.is_empty():
		return false
	var dados: Dictionary = _conta_do_addon()
	return not (bool(dados.get("is_real_account", false)) and str(dados.get("uid", "")) == _uid_conta_real)


# Ha reenvio do recorde local em voo (entrada em conta existente): a lista do ranking espera `reenvio_recorde_concluido`.
func reenvio_pendente() -> bool:
	return _reenvios_em_voo > 0


func _on_google_code_ready(display_code: String, url: String) -> void:
	google_code_ready.emit(display_code, url)


func _on_google_check_started() -> void:
	google_conferencia_iniciada.emit()


func _on_google_check_finished() -> void:
	google_conferencia_concluida.emit()


func _nativo() -> GoogleNativo:
	if google_nativo == null:
		google_nativo = GoogleNativo.new()
	return google_nativo


# `cancelled` e cancelamento; `network` e falta de rede (`OFFLINE`, sem reserva: o navegador tambem precisa de rede);
# `LOGIN_IN_PROGRESS` e a trava da ponte; o resto (sem credencial, nao suportado, desconhecido) habilita a reserva por
# navegador. Erro do addon depois do token nunca passa por aqui.
func _falha_google_nativa(codigo: String) -> ChumGamesAuth.AccountResult:
	var codigo_do_jogo: String = CODIGO_GOOGLE_NATIVO_INDISPONIVEL
	if codigo == GoogleNativo.CODIGO_CANCELADO:
		codigo_do_jogo = CODIGO_CANCELADO
	elif codigo == CODIGO_PLUGIN_REDE:
		codigo_do_jogo = CODIGO_SEM_REDE
	elif codigo == GoogleNativo.CODIGO_EM_ANDAMENTO:
		codigo_do_jogo = GoogleNativo.CODIGO_EM_ANDAMENTO
	var resultado := ChumGamesAuth.AccountResult.failure(codigo_do_jogo)
	resultado.message = "login Google nativo"
	return resultado


# D4=B: conta real com `uid` diferente do ultimo visto = entrou em conta existente (o addon descartou o envio retido da
# sessao anonima). `uid` igual (conversao por e-mail, 1o login Google) o addon envia sozinho; repeticao do mesmo `uid`
# (`refresh_account_state`, novo `account_changed`) nao reenvia. Sem sessao anonima previa (`_uid_conhecido` vazio: nada
# retido no addon), criar conta tambem reenvia o recorde local; o servidor guarda o maior. Sem `await`: o handler nunca
# espera a rede.
func _avaliar_reenvio_do_recorde() -> void:
	if not ligado:
		return
	var dados: Dictionary = _conta_do_addon()
	var uid: String = str(dados.get("uid", ""))
	var anterior: String = _uid_conhecido
	_uid_conhecido = uid
	if not bool(dados.get("is_real_account", false)) or uid.is_empty() or uid == anterior:
		return
	_reenviar_recorde_local()


# Melhor recorde local de cada modo (nunca o Diario; recorde 0 nao envia). O servidor guarda o maior; o local nao muda.
func _reenviar_recorde_local() -> void:
	var stores: Dictionary = fonte_stores.call() if fonte_stores.is_valid() else _stores_do_jogo()
	var envios: Array[Dictionary] = []
	for chave: Variant in stores.keys():
		var modo_id: String = String(chave)
		if modo_id == String(GameModes.ID_DIARIO):
			continue
		# O servidor nao tem ranking do Zen: o envio seria recusado.
		if modo_id == String(GameModes.ID_ZEN):
			continue
		var store: BestScoreStore = stores[chave]
		if store == null:
			continue
		var recorde: int = store.load_best()
		if recorde <= 0:
			continue
		envios.append({"modo": modo_id, "recorde": recorde})
	# Conta tudo antes de disparar: um envio que volta na hora nao pode zerar o contador com os outros ainda por sair.
	_reenvios_em_voo += envios.size()
	for envio: Dictionary in envios:
		_reenviar_um(String(envio["modo"]), int(envio["recorde"]))


# Um envio do reenvio (chamado sem `await`: dispara e segue). Qualquer desfecho conta como terminado; o ultimo avisa uma vez.
func _reenviar_um(modo_id: String, recorde: int) -> void:
	await _addon().submit_score(modo_id, recorde, duracao_do_reenvio_ms(modo_id, recorde), null)
	_reenvios_em_voo = maxi(_reenvios_em_voo - 1, 0)
	if _reenvios_em_voo == 0:
		reenvio_recorde_concluido.emit()


# Menor duracao que passa a plausibilidade do servidor para `pontos` (ceil(pontos*1000/6)), com piso e teto do modo.
func duracao_do_reenvio_ms(modo_id: String, pontos: int) -> int:
	var minima: int = ceili(float(pontos) * 1000.0 / float(REENVIO_PONTOS_POR_SEGUNDO))
	var teto: int = REENVIO_DURACAO_MAXIMA_MS.get(modo_id, REENVIO_DURACAO_MAXIMA_PADRAO_MS)
	return mini(maxi(minima, REENVIO_DURACAO_MINIMA_MS), teto)


func _stores_do_jogo() -> Dictionary:
	var stores: Dictionary = {}
	for modo_id: StringName in MODOS_REENVIO:
		Global.keeper_do_modo(modo_id)
		stores[String(modo_id)] = Global.store_do_modo(modo_id)
	return stores


func _apagou_desde(geracao: int) -> bool:
	return geracao != _geracao_apagado


func _campo_apelido(dados: Variant) -> Variant:
	if dados is Dictionary:
		return (dados as Dictionary).get("nickname", null)
	return null


func _guardar_apelido(apelido: String) -> int:
	if not _store_apelido().gravar(apelido):
		return ResultadoApelido.ERRO_SERVIDOR
	apelido_alterado.emit(apelido)
	return ResultadoApelido.SALVO


func _store_apelido() -> RankingApelidoStore:
	return RankingApelidoStore.new(caminho_apelido)


# Dados locais do ranking: lista de `RankingDadosLocais` + o arquivo do "ja enviado" deste servico (injetavel).
func _limpar_dados_locais() -> void:
	# Seam falso: os arquivos padrao sao os do jogador e nao pertencem a esta sessao de debug.
	if not ligado_falso:
		RankingDadosLocais.limpar()
	if caminho_apelido != "" and RankingDadosLocais.caminho_permitido(caminho_apelido):
		_store_apelido().limpar()
	if caminho_enviado != "":
		for caminho: String in [caminho_enviado, caminho_enviado + ".tmp"]:
			if RankingDadosLocais.caminho_permitido(caminho) and FileAccess.file_exists(caminho):
				DirAccess.remove_absolute(caminho)


# O Diario so envia a 1a partida do dia UTC. O dia enviado fica em disco (EnvioDiarioStore); o dia vigente vem de
# `relogio_dia` (injetavel, int) ou de `Global.relogio_do_dia()` (smoke debug `?dia=`) / relogio do sistema.
func ja_enviado_hoje() -> bool:
	return _store_enviado().ja_enviado(_dia_atual())


func marcar_enviado_hoje() -> void:
	_marcar_dia(_dia_atual())


func _marcar_dia(dia: int) -> void:
	_store_enviado().marcar(dia)


func _store_enviado() -> EnvioDiarioStore:
	return EnvioDiarioStore.new(caminho_enviado)


# Caminhos de sessao e fila do addon que `_ligar` usa quando `caminhos` nao os traz. Puro: nao toca disco.
func caminhos_padrao() -> Dictionary:
	return {
		"sessao": ChumGamesAuth.DEFAULT_SESSION_PATH,
		"fila": ChumGamesQueue.DEFAULT_PATH,
	}


func _ligar(config: ChumGamesConfig, http: ChumGamesHttp, caminhos: Dictionary) -> bool:
	var padrao: Dictionary = caminhos_padrao()
	var sessao: String = caminhos.get("sessao", padrao["sessao"])
	var fila: String = caminhos.get("fila", padrao["fila"])
	if not ChumGames.configure(config, http, sessao, fila):
		ligado = false
		_config_ativa = null
		return false
	ligado = true
	_config_ativa = config
	motivo_desligado = ""
	_uid_conhecido = str(_conta_do_addon().get("uid", ""))
	_anotar_conta_real()
	# Reenvia o que ficou na fila de uma sessao anterior; sem `await`: o jogo nao espera a rede.
	flush_disparos += 1
	ChumGames.flush_queue()
	return true


# Liga com o transporte falso e caminhos isolados (os injetados pelo teste tem precedencia). Sem `await`, sem `push_error`.
func _ligar_falso(modo_conta: String = "", lista_dinamica: bool = false) -> void:
	var backend := RankingBackendFalso.new()
	backend.aplicar_modo_conta(modo_conta)
	backend.aplicar_lista_dinamica(lista_dinamica)
	var caminhos: Dictionary = caminhos_iniciais
	if caminhos.is_empty():
		caminhos = {"sessao": CAMINHO_FALSO_SESSAO, "fila": CAMINHO_FALSO_FILA}
		# Com o seam de conta a sessao nasce no estado pedido: a de uma execucao anterior (token de outro estado) sai.
		if not modo_conta.is_empty():
			for caminho: String in [CAMINHO_FALSO_SESSAO, CAMINHO_FALSO_FILA]:
				if FileAccess.file_exists(caminho):
					DirAccess.remove_absolute(caminho)
	if caminho_apelido == "":
		caminho_apelido = CAMINHO_FALSO_APELIDO
	if caminho_enviado == "":
		caminho_enviado = CAMINHO_FALSO_ENVIADO
	var config := ChumGamesConfig.for_dev(URL_FALSA, CHAVE_FALSA, RankingConfigJogo.GAME_ID)
	if _ligar(config, backend, caminhos):
		ligado_falso = true
		backend_falso = backend
		motivo_desligado = ""
		_alinhar_apelido_local_ao_do_seam(backend)
		_adotar_sessao_do_seam(backend)
	else:
		backend.free()


# Seam `?conta=` de conta real: a sessao do estado pedido entra no auth do addon ja na abertura (sem rede), senao ela so nasceria no
# 1o `signUp` (no envio) e a 1a tela leria `conta()` sem conta real. `_uid_conhecido` e recalculado depois, para o reenvio do recorde
# nao disparar a toa no 1o `account_changed`. Sem seam, anonima ou sessao ja gravada: nada muda.
func _adotar_sessao_do_seam(backend: RankingBackendFalso) -> void:
	if ChumGames.client == null or ChumGames.client.auth == null:
		return
	var auth: ChumGamesAuth = ChumGames.client.auth
	auth.restore_session()
	if auth.is_authenticated:
		return
	var sessao: Dictionary = backend.adotar_sessao_inicial()
	if sessao.is_empty():
		return
	var expira_em: float = Time.get_unix_time_from_system() + float(sessao["expires_in"])
	if auth.store_session(str(sessao["uid"]), str(sessao["id_token"]), str(sessao["refresh_token"]), expira_em):
		_uid_conhecido = str(_conta_do_addon().get("uid", ""))
		_anotar_conta_real()


# Seam `?conta=`: a sessao nasce ja entrada, sem passar pelo login. No jogo de verdade quem entra em conta existente carrega o
# apelido do perfil para o cache ANTES de abrir o ranking (`ContaTela._processar_resultado` -> `carregar_apelido`), entao o
# ranking nao pede o apelido de quem ja tem. Aqui o cache local passa a ser o do servidor simulado (vazio = sem apelido).
func _alinhar_apelido_local_ao_do_seam(backend: RankingBackendFalso) -> void:
	if backend.modo_conta.is_empty():
		return
	if backend.apelido.is_empty():
		_store_apelido().limpar()
	else:
		_store_apelido().gravar(backend.apelido)


func _nao_configurado() -> ChumGamesClient.Result:
	var resultado := ChumGamesClient.Result.new()
	resultado.error_code = CODIGO_NAO_CONFIGURADO
	resultado.message = "ranking desligado"
	resultado.state = ChumGamesClient.SubmitState.ERROR
	return resultado


func _dia_atual() -> int:
	if relogio_dia.is_valid():
		return int(relogio_dia.call())
	return DiaUtc.new(Global.relogio_do_dia()).dia_atual()


# SENT e DROPPED ja chegam por `score_flushed`/`score_dropped` (com o modo certo): repeti-los aqui emitiria
# `envio_concluido` duas vezes. So QUEUED/ERROR saem daqui, com o `modo_id` LOCAL da chamada (o `score_submitted` do
# addon so e emitido dentro de `submit_score`, e um campo unico seria sobrescrito por envios concorrentes).
func _emitir_se_enfileirado_ou_erro(resultado: ChumGamesClient.Result, modo_id: String) -> void:
	if resultado == null:
		return
	if resultado.state == ChumGamesClient.SubmitState.QUEUED or resultado.state == ChumGamesClient.SubmitState.ERROR:
		# f673 T3: o sinal nao carrega o codigo; quem o ouve (resumo da derrota) le `ultimo_codigo_erro` no mesmo tick
		ultimo_codigo_erro = resultado.error_code if resultado.state == ChumGamesClient.SubmitState.ERROR else ""
		envio_concluido.emit(int(resultado.state), modo_id)


# f693 T2: desfecho do envio DESTA chamada (o `Result` do `await`), com o id devolvido por `enviar_partida_sem_esperar`.
# `codigo` = `error_code` so em ERROR; "" nos demais. Resultado nulo nao emite (a Stage segue em ENVIANDO).
func _emitir_da_partida(resultado: ChumGamesClient.Result, id_partida: int) -> void:
	if resultado == null:
		return
	var codigo: String = resultado.error_code if resultado.state == ChumGamesClient.SubmitState.ERROR else ""
	envio_da_partida_concluido.emit(id_partida, int(resultado.state), codigo)


# f847 T3: so QUEUED com `blocked_by` (retido por conta); QUEUED por OFFLINE vem sem `blocked_by` e nao emite.
func _emitir_se_bloqueado(resultado: ChumGamesClient.Result) -> void:
	if resultado == null:
		return
	if resultado.state == ChumGamesClient.SubmitState.QUEUED and not resultado.blocked_by.is_empty():
		envio_bloqueado.emit(resultado.blocked_by)


# Ha score proprio aceito pelo servidor (qualquer modo) ha menos de `JANELA_LISTA_FRESCA_MS`: a lista publica pode estar na copia
# antiga do cache HTTP e o pedido dela tem de furar o cache. Falso sem envio aceito, passada a janela e com o ranking desligado.
func lista_fresca() -> bool:
	if not ligado or _ultimo_envio_aceito_ms < 0:
		return false
	return _agora_ms() - _ultimo_envio_aceito_ms < JANELA_LISTA_FRESCA_MS


func _agora_ms() -> int:
	if relogio_ms.is_valid():
		return int(relogio_ms.call())
	return Time.get_ticks_msec()


# Todo SENT do addon (envio da partida, reenvio do recorde local e o QUEUED que sai depois) chega por aqui; DROPPED, ERROR e QUEUED
# ainda nao enviado nao marcam o instante.
func _on_score_flushed(_game_id: String, modo_id: String, _pontos: int) -> void:
	_ultimo_envio_aceito_ms = _agora_ms()
	envio_concluido.emit(int(ChumGamesClient.SubmitState.SENT), modo_id)


func _on_score_dropped(_game_id: String, modo_id: String, _codigo: String) -> void:
	envio_concluido.emit(int(ChumGamesClient.SubmitState.DROPPED), modo_id)
