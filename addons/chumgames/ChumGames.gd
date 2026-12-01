extends Node
## Fachada autoload OPCIONAL do addon (nome de autoload `ChumGames`, ligado pelo
## `plugin.gd`). Fina: cria `ChumGamesHttp` (filho), `ChumGamesAuth`,
## `ChumGamesQueue` e `ChumGamesClient`, e so delega ao Client. Sem este autoload o
## addon funciona igual, instanciando o `ChumGamesClient` direto.
##
## Sem `class_name` de proposito: o nome `ChumGames` e do autoload e uma classe com o
## mesmo nome seria rejeitada pelo Godot ("hides an autoload singleton").
##
## Uso: `ChumGames.configure(ChumGamesConfig.for_prod(url, key, game_id))` uma vez,
## depois os 6 metodos do Client. Sem config valida os metodos devolvem um `Result`
## de erro (`NOT_CONFIGURED`) e o addon avisa uma unica vez (`push_warning`).

signal score_submitted(result: ChumGamesClient.Result)
signal score_flushed(game_id: String, mode_id: String, score: int)
signal score_dropped(game_id: String, mode_id: String, error_code: String)

const CODE_NOT_CONFIGURED: String = "NOT_CONFIGURED"

## Client interno; null enquanto `configure` nao recebeu uma config valida.
var client: ChumGamesClient = null

var _http: ChumGamesHttp = null
var _config_error: String = "ChumGames.configure() nao foi chamado"
var _unconfigured_warnings: int = 0


## Monta Http + Auth + Queue + Client. `p_http` (opcional) injeta o transporte;
## os caminhos e o relogio existem para os testes. Devolve false (e nao monta nada)
## se a config e nula ou invalida. Chamar de novo refaz tudo.
func configure(
	p_config: ChumGamesConfig,
	p_http: ChumGamesHttp = null,
	p_session_path: String = ChumGamesAuth.DEFAULT_SESSION_PATH,
	p_queue_path: String = ChumGamesQueue.DEFAULT_PATH,
	p_clock: Callable = Callable()
) -> bool:
	_teardown()
	if p_config == null:
		_config_error = "ChumGames.configure(): config nula"
		return false
	var invalid: String = p_config.validate()
	if not invalid.is_empty():
		_config_error = invalid
		return false
	_http = p_http if p_http != null else ChumGamesHttp.new()
	_http.config = p_config
	if _http.get_parent() == null:
		add_child(_http)
	var auth: ChumGamesAuth = ChumGamesAuth.new(p_config, _http, p_session_path, p_clock)
	var queue: ChumGamesQueue = ChumGamesQueue.new(p_queue_path)
	client = ChumGamesClient.new(p_config, auth, queue, _http)
	client.score_submitted.connect(_on_score_submitted)
	client.score_flushed.connect(_on_score_flushed)
	client.score_dropped.connect(_on_score_dropped)
	_config_error = ""
	return true


func is_configured() -> bool:
	return client != null


## Quantas vezes o aviso de "sem config" foi emitido (nunca passa de 1).
func unconfigured_warning_count() -> int:
	return _unconfigured_warnings


func submit_score(
	mode_id: String, score: int, duration_ms: int, seed: Variant = null
) -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(true)
	return await client.submit_score(mode_id, score, duration_ms, seed)


func flush_queue() -> void:
	if not _require_client():
		return
	await client.flush_queue()


func get_leaderboard(
	mode_id: String, scope: String = "all", limit: int = 20
) -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(false)
	return await client.get_leaderboard(mode_id, scope, limit)


func get_my_rank(mode_id: String, scope: String = "all") -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(false)
	return await client.get_my_rank(mode_id, scope)


func set_nickname(nickname: String) -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(false)
	return await client.set_nickname(nickname)


func get_profile() -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(false)
	return await client.get_profile()


func delete_my_data() -> ChumGamesClient.Result:
	if not _require_client():
		return _unconfigured_result(false)
	return await client.delete_my_data()


func _require_client() -> bool:
	if client != null:
		return true
	if _unconfigured_warnings > 0:
		return false
	_unconfigured_warnings += 1
	push_warning("ChumGames sem config valida: %s" % _config_error)
	return false


func _unconfigured_result(is_submit: bool) -> ChumGamesClient.Result:
	var result: ChumGamesClient.Result = ChumGamesClient.Result.new()
	result.error_code = CODE_NOT_CONFIGURED
	result.message = _config_error
	if is_submit:
		result.state = ChumGamesClient.SubmitState.ERROR
	return result


func _teardown() -> void:
	client = null
	if _http != null and is_instance_valid(_http):
		if _http.get_parent() == self:
			remove_child(_http)
		_http.queue_free()
	_http = null


func _on_score_submitted(result: ChumGamesClient.Result) -> void:
	score_submitted.emit(result)


func _on_score_flushed(game_id: String, mode_id: String, score: int) -> void:
	score_flushed.emit(game_id, mode_id, score)


func _on_score_dropped(game_id: String, mode_id: String, error_code: String) -> void:
	score_dropped.emit(game_id, mode_id, error_code)
