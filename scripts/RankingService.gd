extends Node

# f670 T5: autoload do ranking online. Fino: decide se liga (decisor de desligamento + arquivo local), configura o
# autoload `ChumGames` do addon e expoe `enviar_partida`. Sem `class_name` (o nome e do autoload).
# Regras: `_ready` nunca espera rede (sem `await`) e nunca da `push_error`; DESLIGADO = `enviar_partida` devolve
# `NOT_CONFIGURED` sem tocar o addon, o disco ou a rede. Ordem dos autoloads: depois de `Global` e de `ChumGames`.

# `estado` = `ChumGamesClient.SubmitState` (SENT, QUEUED, DROPPED, ERROR); `modo_id` do envio.
signal envio_concluido(estado: int, modo_id: String)

const CODIGO_NAO_CONFIGURADO := "NOT_CONFIGURED"
const SEGUNDOS_POR_DIA := 86400

# Seams de teste (valores de producao nos defaults).
var fonte_sinais: Callable = Callable()
var caminho_config: String = RankingConfigJogo.CAMINHO_PADRAO
var is_debug: bool = OS.is_debug_build()
var http_inicial: ChumGamesHttp = null
var caminhos_iniciais: Dictionary = {}
var relogio_dia: Callable = Callable()
var aviso: Callable = Callable()

# Estado observavel.
var ligado: bool = false
var motivo_desligado: String = ""
var flush_disparos: int = 0
var ready_concluido: bool = false

var _modo_em_envio: String = ""
var _dia_enviado: int = -1


func _ready() -> void:
	ChumGames.score_submitted.connect(_on_score_submitted)
	ChumGames.score_flushed.connect(_on_score_flushed)
	ChumGames.score_dropped.connect(_on_score_dropped)
	var sinais: Dictionary = fonte_sinais.call() if fonte_sinais.is_valid() else RankingDesligamento.coletar()
	motivo_desligado = RankingDesligamento.motivo(sinais)
	if motivo_desligado.is_empty():
		var config := RankingConfigJogo.carregar(caminho_config, is_debug, aviso)
		if config != null:
			_ligar(config, http_inicial, caminhos_iniciais)
	ready_concluido = true


# Seam de teste: liga com config e transporte duplo, ignorando o decisor e o arquivo. `caminhos`: `sessao` e `fila`.
func usar(config: ChumGamesConfig, http_duplo: ChumGamesHttp = null, caminhos: Dictionary = {}) -> bool:
	return _ligar(config, http_duplo, caminhos)


# Envia a partida ao ranking. Desligado = Result `NOT_CONFIGURED` (estado ERROR) sem excecao. Quem nao quer esperar
# chama sem `await` (fire-and-forget): a derrota nunca depende da rede.
func enviar_partida(
	modo_id: String, pontos: int, duration_ms: int, seed: Variant = null
) -> ChumGamesClient.Result:
	if not ligado:
		return _nao_configurado()
	_modo_em_envio = modo_id
	return await ChumGames.submit_score(modo_id, pontos, duration_ms, seed)


# O Diario so envia a 1a partida do dia UTC. Estado so na memoria do processo; o dia vem de `relogio_dia` (injetavel).
func ja_enviado_hoje() -> bool:
	return _dia_enviado == _dia_atual()


func marcar_enviado_hoje() -> void:
	_dia_enviado = _dia_atual()


func _ligar(config: ChumGamesConfig, http: ChumGamesHttp, caminhos: Dictionary) -> bool:
	var sessao: String = caminhos.get("sessao", ChumGamesAuth.DEFAULT_SESSION_PATH)
	var fila: String = caminhos.get("fila", ChumGamesQueue.DEFAULT_PATH)
	if not ChumGames.configure(config, http, sessao, fila):
		ligado = false
		return false
	ligado = true
	motivo_desligado = ""
	# Reenvia o que ficou na fila de uma sessao anterior; sem `await`: o jogo nao espera a rede.
	flush_disparos += 1
	ChumGames.flush_queue()
	return true


func _nao_configurado() -> ChumGamesClient.Result:
	var resultado := ChumGamesClient.Result.new()
	resultado.error_code = CODIGO_NAO_CONFIGURADO
	resultado.message = "ranking desligado"
	resultado.state = ChumGamesClient.SubmitState.ERROR
	return resultado


func _dia_atual() -> int:
	if relogio_dia.is_valid():
		return int(relogio_dia.call())
	return floori(Time.get_unix_time_from_system() / float(SEGUNDOS_POR_DIA))


# SENT e DROPPED ja chegam por `score_flushed`/`score_dropped` (com o modo certo): repeti-los pelo
# `score_submitted` do mesmo envio emitiria `envio_concluido` duas vezes. So QUEUED/ERROR passam por aqui.
func _on_score_submitted(resultado: ChumGamesClient.Result) -> void:
	if resultado.state == ChumGamesClient.SubmitState.SENT or resultado.state == ChumGamesClient.SubmitState.DROPPED:
		return
	envio_concluido.emit(int(resultado.state), _modo_em_envio)


func _on_score_flushed(_game_id: String, modo_id: String, _pontos: int) -> void:
	envio_concluido.emit(int(ChumGamesClient.SubmitState.SENT), modo_id)


func _on_score_dropped(_game_id: String, modo_id: String, _codigo: String) -> void:
	envio_concluido.emit(int(ChumGamesClient.SubmitState.DROPPED), modo_id)
