class_name ChumGamesSessionStore
extends RefCounted
## Persistencia da sessao do `ChumGamesAuth` em `user://`, cifrada
## (AES-256-CBC + HMAC-SHA256, `AESContext`/`Crypto`) com uma chave aleatoria por
## instalacao, guardada em arquivo separado (`<caminho>.key`, gerada no 1o uso).
## Formato: `CGS1` | iv (16) | tag HMAC (32) | texto cifrado. A tag e conferida antes
## de decifrar: arquivo truncado ou chave trocada falham em silencio (o
## `open_encrypted_with_pass` da engine imprime `ERROR:` nesses casos).
##
## Nivel de protecao: leitura casual, copia do arquivo de sessao, backup e log.
## Nao protege de quem le a pasta `user://` inteira (a chave mora ao lado).
## Nada aqui exige rede; arquivo ilegivel, truncado, vazio ou chave ausente/trocada
## = sem sessao (so `push_warning`, nunca `push_error`).
##
## Migracao: o formato antigo (`ConfigFile` em texto plano) e lido uma vez,
## regravado cifrado no mesmo caminho e o temporario apagado.

const KEY_SUFFIX: String = ".key"
const TMP_SUFFIX: String = ".tmp"
const LEGACY_SECTION: String = "session"
const KEY_BYTES: int = 32
const KEY_HEX_LENGTH: int = 64
## Cabecalho do arquivo cifrado: magico "CGS1" + iv (16) + tag HMAC-SHA256 (32).
const ENCRYPTED_MAGIC: PackedByteArray = [0x43, 0x47, 0x53, 0x31]
const IV_SIZE: int = 16
const TAG_SIZE: int = 32
const BLOCK_SIZE: int = 16
const ENCRYPTED_HEADER_SIZE: int = 52
const SECTION_LINE_PATTERN: String = "^\\[[a-z_]+\\]$"
const VALUE_LINE_PATTERN: String = "^[a-z_]+=(\"[^\"\\\\]*\"|-?[0-9][0-9.e+-]*)$"

## Compilados uma vez por carga do script.
static var _section_re: RegEx = RegEx.create_from_string(SECTION_LINE_PATTERN)
static var _value_re: RegEx = RegEx.create_from_string(VALUE_LINE_PATTERN)
static var _base64url_re: RegEx = RegEx.create_from_string("^[A-Za-z0-9_-]+$")

var path: String = ""


func _init(p_path: String) -> void:
	path = p_path


## Caminho do arquivo da chave para uma sessao gravada em `session_path`.
static func key_path_for(session_path: String) -> String:
	return session_path + KEY_SUFFIX


## Payload (segunda parte) de um JWT como Dictionary; `{}` se nao for um JWT legivel.
static func claims_of(token: String) -> Dictionary:
	var parts: PackedStringArray = token.split(".")
	if parts.size() < 2 or parts[1].length() % 4 == 1 or _base64url_re.search(parts[1]) == null:
		return {}
	var encoded: String = parts[1].replace("-", "+").replace("_", "/")
	while encoded.length() % 4 != 0:
		encoded += "="
	var raw: PackedByteArray = Marshalls.base64_to_raw(encoded)
	if raw.is_empty():
		return {}
	var parser: JSON = JSON.new()
	if parser.parse(raw.get_string_from_utf8()) != OK:
		return {}
	var data: Variant = parser.data
	if data is Dictionary:
		return data
	return {}


## Le a sessao. Chaves do resultado: `uid`, `id_token`, `refresh_token`, `expires_at`.
## `{}` = sem sessao (ausente, ilegivel ou sem `refresh_token`).
func load_session() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if raw.is_empty():
		push_warning("ChumGamesSessionStore: arquivo de sessao vazio, ignorado")
		return {}
	if _is_encrypted(raw):
		return _load_encrypted(raw)
	return _migrate_legacy(raw)


## Grava a sessao cifrada, de forma atomica (`<path>.tmp` + rename): o arquivo
## anterior so e substituido por um arquivo completo. `false` em qualquer falha.
func save_session(
	p_uid: String, p_id_token: String, p_refresh_token: String, p_expires_at: float
) -> bool:
	var key: String = _ensure_key()
	if key.is_empty():
		return false
	var payload: String = JSON.stringify(
		{
			"v": 1,
			"uid": p_uid,
			"id_token": p_id_token,
			"refresh_token": p_refresh_token,
			"expires_at": p_expires_at,
		}
	)
	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning(
			"ChumGamesSessionStore: falha ao gravar a sessao (erro %d)" % FileAccess.get_open_error()
		)
		_remove_quietly(tmp_path)
		return false
	file.store_buffer(_seal(payload, key))
	file.close()
	var err: Error = DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_warning("ChumGamesSessionStore: falha ao promover a sessao (erro %d)" % err)
		_remove_quietly(tmp_path)
		return false
	return true


## Apaga a sessao, o temporario e a chave.
func clear() -> void:
	var key_path: String = key_path_for(path)
	for target: String in [path, path + TMP_SUFFIX, key_path, key_path + TMP_SUFFIX]:
		_remove_quietly(target)


func _is_encrypted(raw: PackedByteArray) -> bool:
	return raw.size() >= ENCRYPTED_MAGIC.size() and raw.slice(0, ENCRYPTED_MAGIC.size()) == ENCRYPTED_MAGIC


func _load_encrypted(raw: PackedByteArray) -> Dictionary:
	if raw.size() < ENCRYPTED_HEADER_SIZE + BLOCK_SIZE:
		push_warning("ChumGamesSessionStore: arquivo de sessao truncado, ignorado")
		return {}
	var key: String = _read_key()
	if key.is_empty():
		push_warning("ChumGamesSessionStore: chave da sessao ausente, sessao ignorada")
		return {}
	var text: String = _open(raw, key)
	if text.is_empty():
		push_warning("ChumGamesSessionStore: sessao ilegivel (chave trocada ou arquivo corrompido)")
		return {}
	return _from_json(text)


## Cifra `text` (AES-256-CBC, PKCS#7) e autentica (HMAC-SHA256 sobre iv + cifrado).
func _seal(text: String, key: String) -> PackedByteArray:
	var plain: PackedByteArray = text.to_utf8_buffer()
	var pad: int = BLOCK_SIZE - plain.size() % BLOCK_SIZE
	for _i: int in range(pad):
		plain.append(pad)
	var iv: PackedByteArray = Crypto.new().generate_random_bytes(IV_SIZE)
	var aes: AESContext = AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _derive("enc", key), iv)
	var cipher: PackedByteArray = aes.update(plain)
	aes.finish()
	var out: PackedByteArray = ENCRYPTED_MAGIC.duplicate()
	out.append_array(iv)
	out.append_array(_tag(iv, cipher, key))
	out.append_array(cipher)
	return out


## Confere a tag e decifra; `""` se a tag nao bate (chave trocada, corte ou adulteracao).
func _open(raw: PackedByteArray, key: String) -> String:
	var iv_end: int = ENCRYPTED_MAGIC.size() + IV_SIZE
	var iv: PackedByteArray = raw.slice(ENCRYPTED_MAGIC.size(), iv_end)
	var tag: PackedByteArray = raw.slice(iv_end, ENCRYPTED_HEADER_SIZE)
	var cipher: PackedByteArray = raw.slice(ENCRYPTED_HEADER_SIZE)
	if cipher.size() % BLOCK_SIZE != 0:
		return ""
	if not Crypto.new().constant_time_compare(tag, _tag(iv, cipher, key)):
		return ""
	var aes: AESContext = AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _derive("enc", key), iv)
	var plain: PackedByteArray = aes.update(cipher)
	aes.finish()
	var pad: int = plain[plain.size() - 1] if plain.size() > 0 else 0
	if pad < 1 or pad > BLOCK_SIZE or pad > plain.size():
		return ""
	# PKCS#7: todos os `pad` ultimos bytes valem `pad`, nao so o ultimo.
	for i: int in range(plain.size() - pad, plain.size()):
		if plain[i] != pad:
			return ""
	return plain.slice(0, plain.size() - pad).get_string_from_utf8()


func _tag(iv: PackedByteArray, cipher: PackedByteArray, key: String) -> PackedByteArray:
	var signed: PackedByteArray = iv.duplicate()
	signed.append_array(cipher)
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _derive("mac", key), signed)


## Chaves distintas de cifra e de autenticacao, derivadas da chave da instalacao.
func _derive(purpose: String, key: String) -> PackedByteArray:
	return ("%s:%s" % [purpose, key]).sha256_buffer()


func _from_json(text: String) -> Dictionary:
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		push_warning("ChumGamesSessionStore: conteudo da sessao invalido, ignorado")
		return {}
	var data: Dictionary = parser.data
	var refresh: String = str(data.get("refresh_token", ""))
	if refresh.is_empty():
		return {}
	return _session_dict(
		str(data.get("uid", "")),
		str(data.get("id_token", "")),
		refresh,
		str(data.get("expires_at", "0")).to_float()
	)


func _session_dict(
	p_uid: String, p_id_token: String, p_refresh_token: String, p_expires_at: float
) -> Dictionary:
	return {
		"uid": p_uid,
		"id_token": p_id_token,
		"refresh_token": p_refresh_token,
		"expires_at": p_expires_at,
	}


## Formato antigo (texto plano): le, regrava cifrado e apaga o plano e o `.tmp`.
func _migrate_legacy(raw: PackedByteArray) -> Dictionary:
	var text: String = raw.get_string_from_utf8()
	if not _is_well_formed(text):
		push_warning("ChumGamesSessionStore: arquivo de sessao corrompido, ignorado")
		return {}
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.parse(text) != OK:
		return {}
	var stored_refresh: String = str(cfg.get_value(LEGACY_SECTION, "refresh_token", ""))
	if stored_refresh.is_empty():
		return {}
	var session: Dictionary = _session_dict(
		str(cfg.get_value(LEGACY_SECTION, "uid", "")),
		str(cfg.get_value(LEGACY_SECTION, "id_token", "")),
		stored_refresh,
		str(cfg.get_value(LEGACY_SECTION, "expires_at", "0")).to_float()
	)
	if save_session(
		str(session["uid"]),
		str(session["id_token"]),
		str(session["refresh_token"]),
		float(session["expires_at"])
	):
		_remove_quietly(path + TMP_SUFFIX)
	else:
		push_warning("ChumGamesSessionStore: migracao nao gravou o formato cifrado, plano mantido")
	return session


## So o formato antigo que o `ConfigFile` gravava passa: evita o `ERROR:` do parser
## diante de bytes arbitrarios.
func _is_well_formed(text: String) -> bool:
	for raw_line: String in text.split("\n"):
		var line: String = raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";"):
			continue
		if _section_re.search(line) == null and _value_re.search(line) == null:
			return false
	return true


## Chave da instalacao (64 hex); `""` se ausente ou invalida.
func _read_key() -> String:
	var key_path: String = key_path_for(path)
	if not FileAccess.file_exists(key_path):
		return ""
	var key: String = FileAccess.get_file_as_string(key_path).strip_edges()
	if key.length() != KEY_HEX_LENGTH or not key.is_valid_hex_number():
		return ""
	return key


## Devolve a chave existente ou gera uma nova (gravacao atomica). `""` em falha.
func _ensure_key() -> String:
	var existing: String = _read_key()
	if not existing.is_empty():
		return existing
	var key: String = Crypto.new().generate_random_bytes(KEY_BYTES).hex_encode()
	var key_path: String = key_path_for(path)
	var tmp_path: String = key_path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning(
			"ChumGamesSessionStore: falha ao gravar a chave (erro %d)" % FileAccess.get_open_error()
		)
		return ""
	file.store_string(key)
	file.close()
	if DirAccess.rename_absolute(tmp_path, key_path) != OK:
		push_warning("ChumGamesSessionStore: falha ao promover a chave")
		_remove_quietly(tmp_path)
		return ""
	return key


func _remove_quietly(target: String) -> void:
	if FileAccess.file_exists(target) or DirAccess.dir_exists_absolute(target):
		DirAccess.remove_absolute(target)
