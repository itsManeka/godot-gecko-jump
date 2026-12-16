class_name ChumGamesQueue
extends RefCounted
## Fila persistente de pontuacoes pendentes de envio, em `user://`.
##
## Chave `(uid, game_id, mode_id)`: so o maior score fica (empate mantem o existente).
## `uid` vazio = item sem dono (formato antigo ou enfileirado antes do 1o signUp): o envio o adota.
## Teto de itens configuravel (padrao 50): ao estourar, o item mais antigo sai.
## Gravacao atomica (`.tmp` + rename). Nunca lanca: arquivo ausente, corrompido
## ou `.tmp` orfao = fila vazia, sem `push_error`; falha de escrita = `push_warning`.

## RETAIN = envio barrado por falta de conta/e-mail verificado/apelido: o item fica na fila
## (nao e perdido nem consome tentativa) ate o jogador resolver a pendencia.
enum Outcome { SENT, DROP, RETRY, UNAUTHORIZED, RETAIN }

## Pares `status` + `error.code` que retem o item. Cada par e exato: `409 ACCOUNT_REQUIRED` ou
## `403 NICKNAME_REQUIRED` seguem `DROP`.
const RETAIN_403_CODES: PackedStringArray = ["ACCOUNT_REQUIRED", "EMAIL_NOT_VERIFIED"]
const RETAIN_409_CODES: PackedStringArray = ["NICKNAME_REQUIRED"]

const DEFAULT_PATH: String = "user://chumgames_queue.json"
const DEFAULT_MAX_ITEMS: int = 50
## v3 grava `real` (item enfileirado por sessao de conta real); v2/v1 sem `real` leem como anonimos.
const FORMAT_VERSION: int = 3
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


## Mesma chave e mesmo envio: `uid`, `game_id`, `mode_id`, `score`, `duration_ms` e `seed` iguais.
static func same_item(a: Dictionary, b: Dictionary) -> bool:
	return (
		a.get("uid", "") == b.get("uid", "")
		and a["game_id"] == b["game_id"]
		and a["mode_id"] == b["mode_id"]
		and a["score"] == b["score"]
		and a["duration_ms"] == b["duration_ms"]
		and a["seed"] == b["seed"]
	)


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
## Devolve true quando o item ficou na fila (novo, melhor ou empate com o existente); false quando
## `game_id`/`mode_id` passam de 64 caracteres ou `seed` String passa de 256 (o servidor recusaria).
## `uid` e o dono do item (vazio = sem dono); a chave de dedup inclui o uid.
func enqueue(
	game_id: String,
	mode_id: String,
	score: int,
	duration_ms: int,
	seed: Variant = null,
	uid: String = "",
	real: bool = false
) -> bool:
	if not _within_limits(game_id, mode_id, seed):
		return false
	var index: int = _index_of(game_id, mode_id, uid)
	if index >= 0:
		var current: Dictionary = _items[index]
		if score <= int(current["score"]):
			return true
		_items[index] = _make_item(game_id, mode_id, score, duration_ms, seed, uid, real)
	else:
		_items.append(_make_item(game_id, mode_id, score, duration_ms, seed, uid, real))
		while _items.size() > max_items:
			_items.remove_at(0)
	_save()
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
## da chave, fica o de maior score (empate mantem o do dono) e o item sem dono sai.
func adopt(game_id: String, mode_id: String, uid: String, real: bool = false) -> Dictionary:
	var legacy: int = _index_of(game_id, mode_id, "")
	if legacy < 0 or uid.is_empty():
		return {}
	var owned: int = _index_of(game_id, mode_id, uid)
	var adopted: Dictionary = _items[legacy].duplicate()
	if owned >= 0:
		var current: Dictionary = _items[owned]
		if int(adopted["score"]) <= int(current["score"]):
			_items.remove_at(legacy)
			_save()
			return current.duplicate()
		_items.remove_at(owned)
		legacy = _index_of(game_id, mode_id, "")
	adopted["uid"] = uid
	adopted["real"] = real
	_items[legacy] = adopted
	_save()
	return adopted.duplicate()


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
	real: bool = false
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
	}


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
		data.get("real", false) == true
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
