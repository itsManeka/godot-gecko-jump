class_name ChumGamesQueue
extends RefCounted
## Fila persistente de pontuacoes pendentes de envio, em `user://`.
##
## Chave `(uid, game_id, mode_id)`: fica um item (ver `_replaces`); sem validade, o de maior score.
## Validade opcional (`expires_at`, Unix UTC; 0 = sem): vencido quando `clock() >= expires_at`.
## Toda saida por validade emite `item_expired` depois de gravar (excecoes: `clear()` e o corte no `_load`).
## `uid` vazio = item sem dono (formato antigo ou enfileirado antes do 1o signUp): o envio o adota.
## Teto de itens configuravel (padrao 50): ao estourar, o item mais antigo sai.
## Gravacao atomica (`.tmp` + rename). Nunca lanca: arquivo ausente, corrompido
## ou `.tmp` orfao = fila vazia, sem `push_error`; falha de escrita = `push_warning`.

## Um item saiu (ou nem entrou) por validade vencida.
signal item_expired(item: Dictionary)

## RETAIN = envio barrado por falta de conta/e-mail verificado/apelido: o item fica na fila
## (nao e perdido nem consome tentativa) ate o jogador resolver a pendencia.
enum Outcome { SENT, DROP, RETRY, UNAUTHORIZED, RETAIN }

## Pares `status` + `error.code` que retem o item. Cada par e exato: `409 ACCOUNT_REQUIRED` ou
## `403 NICKNAME_REQUIRED` seguem `DROP`.
const RETAIN_403_CODES: PackedStringArray = ["ACCOUNT_REQUIRED", "EMAIL_NOT_VERIFIED"]
const RETAIN_409_CODES: PackedStringArray = ["NICKNAME_REQUIRED"]

const DEFAULT_PATH: String = "user://chumgames_queue.json"
const DEFAULT_MAX_ITEMS: int = 50
## v4 grava `expires_at`; v3 e anteriores leem como sem validade. v3 grava `real` (item enfileirado por
## sessao de conta real); v2/v1 sem `real` leem como anonimos.
const FORMAT_VERSION: int = 4
const SEED_NULL: String = "null"
const SEED_INT: String = "int"
const SEED_STRING: String = "string"
## Tetos do servidor (`shared/src/entities/score.ts` e `identifiers.ts`): item acima deles nao entra nem e lido.
const MAX_SEED_LENGTH: int = 256
const MAX_ID_LENGTH: int = 64
## uid do Firebase Auth tem ate 128 caracteres; o arquivo local nao pode trazer mais.
const MAX_UID_LENGTH: int = 128

## Teto de itens da fila (minimo 1).
var max_items: int = DEFAULT_MAX_ITEMS
## Agora em segundos Unix UTC; o `ChumGamesClient` aponta para o relogio do Auth.
var clock: Callable = Callable(Time, "get_unix_time_from_system")

var _path: String = DEFAULT_PATH
var _items: Array[Dictionary] = []


func _init(p_path: String = DEFAULT_PATH, p_max_items: int = DEFAULT_MAX_ITEMS) -> void:
	_path = p_path
	max_items = maxi(1, p_max_items)
	_load()


## Decide o destino de uma resposta do envio de score.
static func classify(response: ChumGamesHttpResponse) -> Outcome:
	if response.ok:
		return Outcome.SENT
	if response.error != ChumGamesHttpResponse.ErrorKind.HTTP:
		return Outcome.RETRY
	var status: int = response.status
	if status == 401:
		return Outcome.UNAUTHORIZED
	var code: String = envelope_code(response)
	if status == 403 and RETAIN_403_CODES.has(code):
		return Outcome.RETAIN
	if status == 409 and RETAIN_409_CODES.has(code):
		return Outcome.RETAIN
	if status == 408 or status == 429 or status >= 500:
		return Outcome.RETRY
	if status >= 400 and status < 500:
		return Outcome.DROP
	return Outcome.RETRY


## `error.code` do envelope `{error:{code}}`; `""` quando a resposta nao traz.
static func envelope_code(response: ChumGamesHttpResponse) -> String:
	if not (response.json is Dictionary):
		return ""
	var envelope: Variant = (response.json as Dictionary).get("error", null)
	if not (envelope is Dictionary):
		return ""
	var code: Variant = (envelope as Dictionary).get("code", null)
	return code as String if code is String else ""


## Corpo do `POST` de score para um item da fila.
static func to_body(item: Dictionary) -> Dictionary:
	return {
		"modeId": item["mode_id"],
		"score": item["score"],
		"durationMs": item["duration_ms"],
		"seed": item["seed"],
	}


## Mesma chave e mesmo envio: `uid`, `game_id`, `mode_id`, `score`, `duration_ms`, `seed` e `expires_at` iguais.
static func same_item(a: Dictionary, b: Dictionary) -> bool:
	return (
		a.get("uid", "") == b.get("uid", "")
		and a["game_id"] == b["game_id"]
		and a["mode_id"] == b["mode_id"]
		and a["score"] == b["score"]
		and a["duration_ms"] == b["duration_ms"]
		and a["seed"] == b["seed"]
		and a.get("expires_at", 0) == b.get("expires_at", 0)
	)


## `true` quando a validade ja passou; `expires_at` menor ou igual a 0 nunca vence.
func is_expired(expires_at: int) -> bool:
	return expires_at > 0 and float(clock.call()) >= float(expires_at)


## Remove todos os itens vencidos, grava e emite `item_expired` para cada um.
func drop_expired() -> void:
	var gone: Array[Dictionary] = []
	for i: int in range(_items.size() - 1, -1, -1):
		if is_expired(_items[i]["expires_at"]):
			gone.push_front(_items[i])
			_items.remove_at(i)
	if gone.is_empty():
		return
	_save()
	_announce(gone)


func size() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


## Copia dos itens, do mais antigo ao mais novo.
func items() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for item: Dictionary in _items:
		copy.append(item.duplicate())
	return copy


## Enfileira respeitando a chave e o teto. `seed` aceita null, int ou String (outro tipo vira null).
## Devolve false so quando `game_id`/`mode_id` passam de 64 caracteres ou `seed` String passa de 256
## (o servidor recusaria). Item descartado pela regra da chave ou por ja entrar vencido devolve true.
## `uid` e o dono do item (vazio = sem dono); a chave de dedup inclui o uid.
## `expires_at` e a validade em segundos Unix UTC (0 ou menos = sem validade).
func enqueue(
	game_id: String,
	mode_id: String,
	score: int,
	duration_ms: int,
	seed: Variant = null,
	uid: String = "",
	real: bool = false,
	expires_at: int = 0
) -> bool:
	if not _within_limits(game_id, mode_id, seed):
		return false
	var item: Dictionary = _make_item(game_id, mode_id, score, duration_ms, seed, uid, real, expires_at)
	if is_expired(item["expires_at"]):
		item_expired.emit(item)
		return true
	var gone: Array[Dictionary] = []
	var index: int = _index_of(game_id, mode_id, uid)
	if index >= 0:
		var current: Dictionary = _items[index]
		if is_expired(current["expires_at"]):
			gone.append(current)
		elif not _replaces(item, current):
			return true
		_items[index] = item
	else:
		_items.append(item)
		while _items.size() > max_items:
			var oldest: Dictionary = _items.pop_front()
			if is_expired(oldest["expires_at"]):
				gone.append(oldest)
	_save()
	_announce(gone)
	return true


## Remove o item da chave `(uid, game_id, mode_id)` (apos envio ou descarte).
func remove(game_id: String, mode_id: String, uid: String = "") -> void:
	var index: int = _index_of(game_id, mode_id, uid)
	if index < 0:
		return
	_items.remove_at(index)
	_save()


## Entrega ao `uid` o item sem dono da chave `(game_id, mode_id)` e devolve a copia do item adotado
## (`{}` se nao ha item sem dono). `real` marca o dono atual como conta real. Se o `uid` ja tem item
## da chave, o vencido sai; entre validos vale `_replaces` (empate mantem o do dono) e o outro sai.
## Devolve `{}` tambem quando nao sobra item valido.
func adopt(game_id: String, mode_id: String, uid: String, real: bool = false) -> Dictionary:
	var legacy: int = _index_of(game_id, mode_id, "")
	if legacy < 0 or uid.is_empty():
		return {}
	var owned: int = _index_of(game_id, mode_id, uid)
	var orphan: Dictionary = _items[legacy]
	var mine: Dictionary = _items[owned] if owned >= 0 else {}
	var orphan_valid: bool = not is_expired(orphan["expires_at"])
	var mine_valid: bool = owned >= 0 and not is_expired(mine["expires_at"])
	var gone: Array[Dictionary] = []
	if not orphan_valid:
		gone.append(orphan)
	if owned >= 0 and not mine_valid:
		gone.append(mine)
	var winner: Dictionary = {}
	if mine_valid and not (orphan_valid and _replaces(orphan, mine)):
		winner = mine
		_items.remove_at(legacy)
	else:
		if owned >= 0:
			_items.remove_at(owned)
			legacy = _index_of(game_id, mode_id, "")
		if orphan_valid:
			winner = orphan.duplicate()
			winner["uid"] = uid
			winner["real"] = real
			_items[legacy] = winner
		else:
			_items.remove_at(legacy)
	_save()
	_announce(gone)
	return winner.duplicate()


## Esvazia a fila e apaga o arquivo e o temporario.
func clear() -> void:
	_items.clear()
	_remove_quietly(_path)
	_remove_quietly(_path + ".tmp")


func _index_of(game_id: String, mode_id: String, uid: String = "") -> int:
	for i: int in _items.size():
		var item: Dictionary = _items[i]
		if item["uid"] == uid and item["game_id"] == game_id and item["mode_id"] == mode_id:
			return i
	return -1


func _make_item(
	game_id: String,
	mode_id: String,
	score: int,
	duration_ms: int,
	seed: Variant,
	uid: String,
	real: bool = false,
	expires_at: int = 0
) -> Dictionary:
	var kind: String = SEED_NULL
	var stored: Variant = null
	if typeof(seed) == TYPE_INT:
		kind = SEED_INT
		stored = seed
	elif typeof(seed) == TYPE_STRING:
		kind = SEED_STRING
		stored = seed
	return {
		"uid": uid,
		"game_id": game_id,
		"mode_id": mode_id,
		"score": maxi(0, score),
		"duration_ms": maxi(0, duration_ms),
		"seed": stored,
		"seed_type": kind,
		"real": real,
		"expires_at": maxi(0, expires_at),
	}


## Entre dois itens validos da mesma chave: validades diferentes, ganha a maior (0 e a menor);
## iguais, a maior pontuacao (empate mantem o existente).
static func _replaces(challenger: Dictionary, current: Dictionary) -> bool:
	if challenger["expires_at"] != current["expires_at"]:
		return int(challenger["expires_at"]) > int(current["expires_at"])
	return int(challenger["score"]) > int(current["score"])


func _announce(gone: Array[Dictionary]) -> void:
	for item: Dictionary in gone:
		item_expired.emit(item.duplicate())


## Tamanho em unidades UTF-16 (o `.max` do Zod conta assim; emoji vale 2).
static func _utf16_units(text: String) -> int:
	return text.to_utf16_buffer().size() >> 1


func _within_limits(game_id: String, mode_id: String, seed: Variant) -> bool:
	if _utf16_units(game_id) > MAX_ID_LENGTH or _utf16_units(mode_id) > MAX_ID_LENGTH:
		return false
	if typeof(seed) == TYPE_STRING and _utf16_units(seed as String) > MAX_SEED_LENGTH:
		return false
	return true


## Le `user://`; qualquer defeito vira fila vazia (ou item descartado), em silencio.
## Apaga o `.tmp` orfao (sobra de gravacao interrompida): o arquivo principal e a fonte.
func _load() -> void:
	_items.clear()
	_remove_quietly(_path + ".tmp")
	if not FileAccess.file_exists(_path):
		return
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(_path)
	var parser: JSON = JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK:
		return
	if not (parser.data is Dictionary):
		return
	var root: Dictionary = parser.data
	var raw_items: Variant = root.get("items", null)
	if not (raw_items is Array):
		return
	for raw: Variant in raw_items:
		var item: Dictionary = _decode_item(raw)
		if not item.is_empty() and _index_of(item["game_id"], item["mode_id"], item["uid"]) < 0:
			_items.append(item)
	while _items.size() > max_items:
		_items.remove_at(0)


func _decode_item(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var data: Dictionary = raw
	var game_id: Variant = data.get("game_id", null)
	var mode_id: Variant = data.get("mode_id", null)
	var score: Variant = data.get("score", null)
	var duration: Variant = data.get("duration_ms", null)
	var kind: Variant = data.get("seed_type", null)
	var seed_text: Variant = data.get("seed", null)
	var uid: Variant = data.get("uid", "")
	var expires: Variant = data.get("expires_at", 0)
	if not _is_number(expires):
		return {}
	if not (game_id is String) or not (mode_id is String):
		return {}
	if uid == null:
		uid = ""
	if not (uid is String):
		return {}
	if _utf16_units(uid as String) > MAX_UID_LENGTH:
		return {}
	if not _is_number(score) or not _is_number(duration):
		return {}
	var seed: Variant = null
	if kind == SEED_INT:
		if not (seed_text is String) or not (seed_text as String).is_valid_int():
			return {}
		seed = (seed_text as String).to_int()
	elif kind == SEED_STRING:
		if not (seed_text is String):
			return {}
		seed = seed_text
	elif kind != SEED_NULL:
		return {}
	if not _within_limits(game_id as String, mode_id as String, seed):
		return {}
	return _make_item(
		game_id as String,
		mode_id as String,
		int(score),
		int(duration),
		seed,
		uid as String,
		data.get("real", false) == true,
		int(expires)
	)


func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


## Grava em `<path>.tmp` e promove com rename. O `seed` int vai como texto para
## nao perder o tipo nem a precisao no JSON (que le todo numero como float).
func _save() -> bool:
	var encoded: Array[Dictionary] = []
	for item: Dictionary in _items:
		var seed_value: Variant = item["seed"]
		encoded.append(
			{
				"uid": item["uid"],
				"game_id": item["game_id"],
				"mode_id": item["mode_id"],
				"score": item["score"],
				"duration_ms": item["duration_ms"],
				"seed_type": item["seed_type"],
				"real": item["real"],
				"expires_at": item["expires_at"],
				"seed": null if seed_value == null else str(seed_value),
			}
		)
	var text: String = JSON.stringify({"version": FORMAT_VERSION, "items": encoded})
	var tmp_path: String = _path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("ChumGamesQueue: falha ao gravar a fila (erro %d)" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	var err: Error = DirAccess.rename_absolute(tmp_path, _path)
	if err != OK:
		push_warning("ChumGamesQueue: falha ao promover a fila (erro %d)" % err)
		_remove_quietly(tmp_path)
		return false
	return true


func _remove_quietly(path: String) -> void:
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)
