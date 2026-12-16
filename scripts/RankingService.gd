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

# Resultado de `apagar_meus_dados`.
enum ResultadoApagar { APAGADO, SEM_CONEXAO, ERRO_SERVIDOR, DESLIGADO }

# Resultado de `definir_apelido`/`carregar_apelido`: a enum e de `RankingApelido` (mesma que `classificar` devolve).
const ResultadoApelido = RankingApelido.ResultadoApelido

const CODIGO_NAO_CONFIGURADO := "NOT_CONFIGURED"
const CODIGOS_SEM_CONEXAO: Array[String] = ["OFFLINE", "TIMEOUT", "CANCELLED"]
const SEGUNDOS_POR_DIA := 86400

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
var caminho_config: String = RankingConfigJogo.CAMINHO_PADRAO
var is_debug: bool = OS.is_debug_build()
var http_inicial: ChumGamesHttp = null
var caminhos_iniciais: Dictionary = {}
var relogio_dia: Callable = Callable()
var aviso: Callable = Callable()
# Arquivo do "ja enviado hoje" do Diario ("" = EnvioDiarioStore.caminho_padrao(), isolado pela suite do GUT).
var caminho_enviado: String = ""
# Arquivo do cache do apelido ("" = RankingApelidoStore.caminho_padrao(), isolado pela suite do GUT).
var caminho_apelido: String = ""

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


func _ready() -> void:
	ChumGames.score_flushed.connect(_on_score_flushed)
	ChumGames.score_dropped.connect(_on_score_dropped)
	var raw_falso: Variant = fonte_modo_falso.call() if fonte_modo_falso.is_valid() else ModoRankingFalso.read_raw()
	if ModoRankingFalso.decide(raw_falso, is_debug):
		_ligar_falso()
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
	var resultado: ChumGamesClient.Result = await ChumGames.submit_score(modo_id, pontos, duration_ms, seed)
	_emitir_se_enfileirado_ou_erro(resultado, modo_id)
	_emitir_da_partida(resultado, id_partida)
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
# renova e o retry apaga a conta nova). Sem `push_error` em nenhum caso.
func apagar_meus_dados() -> int:
	if not ligado: return ResultadoApagar.DESLIGADO
	var resultado: ChumGamesClient.Result = await ChumGames.delete_my_data()
	if resultado == null:
		return ResultadoApagar.ERRO_SERVIDOR
	if resultado.ok:
		_geracao_apagado += 1
		_limpar_dados_locais()
		dados_apagados.emit()
		apelido_alterado.emit("")
		return ResultadoApagar.APAGADO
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
		return false
	ligado = true
	motivo_desligado = ""
	# Reenvia o que ficou na fila de uma sessao anterior; sem `await`: o jogo nao espera a rede.
	flush_disparos += 1
	ChumGames.flush_queue()
	return true


# Liga com o transporte falso e caminhos isolados (os injetados pelo teste tem precedencia). Sem `await`, sem `push_error`.
func _ligar_falso() -> void:
	var backend := RankingBackendFalso.new()
	var caminhos: Dictionary = caminhos_iniciais
	if caminhos.is_empty():
		caminhos = {"sessao": CAMINHO_FALSO_SESSAO, "fila": CAMINHO_FALSO_FILA}
	if caminho_apelido == "":
		caminho_apelido = CAMINHO_FALSO_APELIDO
	if caminho_enviado == "":
		caminho_enviado = CAMINHO_FALSO_ENVIADO
	var config := ChumGamesConfig.for_dev(URL_FALSA, CHAVE_FALSA, RankingConfigJogo.GAME_ID)
	if _ligar(config, backend, caminhos):
		ligado_falso = true
		motivo_desligado = ""
	else:
		backend.free()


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


func _on_score_flushed(_game_id: String, modo_id: String, _pontos: int) -> void:
	envio_concluido.emit(int(ChumGamesClient.SubmitState.SENT), modo_id)


func _on_score_dropped(_game_id: String, modo_id: String, _codigo: String) -> void:
	envio_concluido.emit(int(ChumGamesClient.SubmitState.DROPPED), modo_id)
