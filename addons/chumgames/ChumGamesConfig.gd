class_name ChumGamesConfig
extends Resource
## Configuracao do addon: URLs da API e do Firebase Auth, chave e jogo.
## Auth e Http leem as URLs exclusivamente daqui; apontar para o emulador
## e apenas trocar o Config (`for_emulator()`).

const EMULATOR_HOST: String = "http://127.0.0.1"
const EMULATOR_AUTH_PORT: int = 9139
const EMULATOR_API_BASE_URL: String = "http://127.0.0.1:5030/api"
const EMULATOR_WEB_BASE_URL: String = "http://127.0.0.1:5030"
const EMULATOR_API_KEY: String = "emulator-api-key"
const PROD_IDENTITY_TOOLKIT_URL: String = "https://identitytoolkit.googleapis.com/v1"
const PROD_SECURE_TOKEN_URL: String = "https://securetoken.googleapis.com/v1/token"
const DEFAULT_TIMEOUT_SECONDS: float = 10.0

## Base da API do ChumGames (sem barra final).
@export var api_base_url: String = ""
## Chave de API Web do projeto Firebase (publica).
@export var firebase_api_key: String = ""
## Base do Identity Toolkit; o Auth acrescenta `/accounts:signUp?key=...`.
@export var identity_toolkit_url: String = ""
## URL completa do endpoint de refresh; o Auth acrescenta `?key=...`.
@export var secure_token_url: String = ""
@export var game_id: String = ""
## Timeout por requisicao, em segundos.
@export var timeout_seconds: float = DEFAULT_TIMEOUT_SECONDS
## Base da pagina de login do site (sem barra final); so o login Google a usa. Vazia e
## valida (config de jogo que so usa ranking); preenchida, segue a regra das demais URLs.
@export var web_base_url: String = ""


## Config que aponta para o Auth Emulator (porta 9139) e para a API local.
static func for_emulator(
	p_game_id: String = "",
	p_firebase_api_key: String = EMULATOR_API_KEY,
	p_api_base_url: String = EMULATOR_API_BASE_URL,
	p_web_base_url: String = EMULATOR_WEB_BASE_URL
) -> ChumGamesConfig:
	var config: ChumGamesConfig = ChumGamesConfig.new()
	var auth_base: String = "%s:%d" % [EMULATOR_HOST, EMULATOR_AUTH_PORT]
	config.api_base_url = p_api_base_url
	config.web_base_url = p_web_base_url
	config.firebase_api_key = p_firebase_api_key
	config.identity_toolkit_url = auth_base + "/identitytoolkit.googleapis.com/v1"
	config.secure_token_url = auth_base + "/securetoken.googleapis.com/v1/token"
	config.game_id = p_game_id
	return config


## Config de desenvolvimento: Auth real do Google, API do ambiente de dev.
## `p_web_base_url` vazio = derivado de `p_api_base_url` sem o `/api` final.
static func for_dev(
	p_api_base_url: String,
	p_firebase_api_key: String,
	p_game_id: String,
	p_web_base_url: String = ""
) -> ChumGamesConfig:
	return _for_google(p_api_base_url, p_firebase_api_key, p_game_id, p_web_base_url)


## Config de producao: Auth real do Google, API de producao.
## `p_web_base_url` vazio = derivado de `p_api_base_url` sem o `/api` final.
static func for_prod(
	p_api_base_url: String,
	p_firebase_api_key: String,
	p_game_id: String,
	p_web_base_url: String = ""
) -> ChumGamesConfig:
	return _for_google(p_api_base_url, p_firebase_api_key, p_game_id, p_web_base_url)


## Base do site a partir da base da API: tira a barra final e o sufixo `/api`.
static func derive_web_base_url(p_api_base_url: String) -> String:
	return p_api_base_url.strip_edges().trim_suffix("/").trim_suffix("/api")


static func _for_google(
	p_api_base_url: String,
	p_firebase_api_key: String,
	p_game_id: String,
	p_web_base_url: String
) -> ChumGamesConfig:
	var config: ChumGamesConfig = ChumGamesConfig.new()
	config.api_base_url = p_api_base_url
	config.web_base_url = (
		p_web_base_url if not p_web_base_url.strip_edges().is_empty() else derive_web_base_url(p_api_base_url)
	)
	config.firebase_api_key = p_firebase_api_key
	config.identity_toolkit_url = PROD_IDENTITY_TOOLKIT_URL
	config.secure_token_url = PROD_SECURE_TOKEN_URL
	config.game_id = p_game_id
	return config


## Nomes dos campos obrigatorios que estao vazios ou invalidos.
func missing_fields() -> PackedStringArray:
	var missing: PackedStringArray = PackedStringArray()
	if api_base_url.strip_edges().is_empty() or _is_insecure_url(api_base_url):
		missing.append("api_base_url")
	if firebase_api_key.strip_edges().is_empty():
		missing.append("firebase_api_key")
	if identity_toolkit_url.strip_edges().is_empty() or _is_insecure_url(identity_toolkit_url):
		missing.append("identity_toolkit_url")
	if secure_token_url.strip_edges().is_empty() or _is_insecure_url(secure_token_url):
		missing.append("secure_token_url")
	if game_id.strip_edges().is_empty():
		missing.append("game_id")
	if timeout_seconds <= 0.0:
		missing.append("timeout_seconds")
	# opcional: vazio nao invalida config de jogo que so usa ranking; preenchido, e validado.
	if not web_base_url.strip_edges().is_empty() and _is_insecure_url(web_base_url):
		missing.append("web_base_url")
	return missing


## Vazio quando valido; senao a mensagem com o(s) campo(s) faltante(s).
func validate() -> String:
	var missing: PackedStringArray = missing_fields()
	if missing.is_empty():
		return ""
	return "ChumGamesConfig: campo(s) obrigatorio(s) ausente(s): %s" % ", ".join(missing)


func is_valid() -> bool:
	return missing_fields().is_empty()


## Insegura = sem `https://` nem `http://`; ou `http://` com userinfo (`@`) na authority;
## ou `http://` cujo host nao e exatamente `127.0.0.1`/`localhost` (emulador).
static func _is_insecure_url(url: String) -> bool:
	var lowered: String = url.strip_edges().to_lower()
	if lowered.begins_with("https://"):
		return false
	if not lowered.begins_with("http://"):
		return true
	var rest: String = lowered.trim_prefix("http://")
	var authority_end: int = rest.length()
	for delimiter: String in ["/", "?", "#"]:
		var at: int = rest.find(delimiter)
		if at != -1 and at < authority_end:
			authority_end = at
	var authority: String = rest.substr(0, authority_end)
	if authority.contains("@"):
		return true
	var host: String = authority.split(":")[0]
	return host != "127.0.0.1" and host != "localhost"
