class_name RankingConfigJogo
extends RefCounted

# f670 T5: config do ranking online do Gecko Jump. Le `res://ranking_local.cfg` (fora do git: a chave web do
# Firebase nao e commitada; o repo e publico) e monta o `ChumGamesConfig`. Sem arquivo, com arquivo invalido,
# ambiente desconhecido ou `emulador` em release o resultado e null = servico DESLIGADO. Nunca `push_error`;
# no maximo 1 `push_warning` por chamada (arquivo invalido). Arquivo ausente e o caso normal de quem clona: silencioso.

const CAMINHO_PADRAO := "res://ranking_local.cfg"
const GAME_ID := "gecko-jump"
const SECAO := "ranking"
const AMBIENTE_DEV := "dev"
const AMBIENTE_EMULADOR := "emulador"
const AMBIENTE_PROD := "prod"
const HOSTS_DEV: Array[String] = ["chumgames-dev.web.app"]
const HOSTS_PROD: Array[String] = ["chumgames-prod.web.app"]
const PORTA_HTTPS := "443"
# Mesmo formato que o addon grava/le (ChumGamesAuth): so linhas bem formadas chegam ao parser do ConfigFile, que
# imprime `ERROR:` diante de bytes arbitrarios.
const PADRAO_SECAO := "^\\[[a-z_]+\\]$"
const PADRAO_VALOR := "^[a-z_]+=(\"[^\"\\\\]*\"|-?[0-9][0-9.e+-]*)$"

# f848 T11: formato do Client ID web do Google (`<numero>-<hash>.apps.googleusercontent.com`).
const PADRAO_GOOGLE_WEB_CLIENT_ID := "^[0-9]+-[a-z0-9]+\\.apps\\.googleusercontent\\.com$"

static var _secao_re: RegEx = RegEx.create_from_string(PADRAO_SECAO)
static var _valor_re: RegEx = RegEx.create_from_string(PADRAO_VALOR)
static var _google_id_re: RegEx = RegEx.create_from_string(PADRAO_GOOGLE_WEB_CLIENT_ID)


# `aviso`: Callable(String) chamado no maximo 1 vez (padrao: push_warning). `is_debug` injetavel para o teste.
static func carregar(
	caminho: String = CAMINHO_PADRAO, is_debug: bool = OS.is_debug_build(), aviso: Callable = Callable()
) -> ChumGamesConfig:
	if not FileAccess.file_exists(caminho):
		return null
	var texto := FileAccess.get_file_as_string(caminho)
	if not _bem_formado(texto):
		_avisar(aviso, "ranking_local.cfg malformado: ranking desligado")
		return null
	var cfg := ConfigFile.new()
	if cfg.parse(texto) != OK:
		_avisar(aviso, "ranking_local.cfg nao parseia: ranking desligado")
		return null
	var ambiente := str(cfg.get_value(SECAO, "ambiente", "")).strip_edges()
	var url := str(cfg.get_value(SECAO, "api_base_url", "")).strip_edges()
	var chave := str(cfg.get_value(SECAO, "firebase_api_key", "")).strip_edges()
	var config: ChumGamesConfig = null
	match ambiente:
		AMBIENTE_DEV:
			if _host_permitido(url, HOSTS_DEV) and not chave.is_empty():
				config = ChumGamesConfig.for_dev(url, chave, GAME_ID)
		AMBIENTE_PROD:
			# Prod vale em release e debug (diferente do emulador); so o host de prod recebe a chave.
			if _host_permitido(url, HOSTS_PROD) and not chave.is_empty():
				config = ChumGamesConfig.for_prod(url, chave, GAME_ID)
		AMBIENTE_EMULADOR:
			# Emulador so em build debug; url e chave vazias caem nos padroes do emulador.
			if is_debug:
				config = ChumGamesConfig.for_emulator(
					GAME_ID,
					chave if not chave.is_empty() else ChumGamesConfig.EMULATOR_API_KEY,
					url if not url.is_empty() else ChumGamesConfig.EMULATOR_API_BASE_URL
				)
		_:
			# Vazio/desconhecido desligam o servico.
			pass
	if config == null or not config.is_valid():
		_avisar(
			aviso,
			"ranking_local.cfg invalido (ambiente, api_base_url ou firebase_api_key; em dev so o host "
			+ "https://chumgames-dev.web.app; em prod so https://chumgames-prod.web.app): ranking desligado"
		)
		return null
	return config


# So o ambiente do arquivo (`dev`/`emulador`/...), sem validar a config; "" com arquivo ausente ou malformado.
static func ambiente_de(caminho: String = CAMINHO_PADRAO) -> String:
	if not FileAccess.file_exists(caminho):
		return ""
	var texto := FileAccess.get_file_as_string(caminho)
	if not _bem_formado(texto):
		return ""
	var cfg := ConfigFile.new()
	if cfg.parse(texto) != OK:
		return ""
	return str(cfg.get_value(SECAO, "ambiente", "")).strip_edges()


# f848 T11: Client ID web do Google (`google_web_client_id`) do arquivo; "" com arquivo ausente/malformado, chave
# ausente ou valor fora do formato. Sem aviso: a falta da chave nunca desliga o ranking (so o login Google nativo).
static func google_web_client_id_de(caminho: String = CAMINHO_PADRAO) -> String:
	if not FileAccess.file_exists(caminho):
		return ""
	var texto := FileAccess.get_file_as_string(caminho)
	if not _bem_formado(texto):
		return ""
	var cfg := ConfigFile.new()
	if cfg.parse(texto) != OK:
		return ""
	var valor := str(cfg.get_value(SECAO, "google_web_client_id", "")).strip_edges()
	if _google_id_re.search(valor) == null:
		return ""
	return valor


# Allowlist por ambiente (07-security Baixo #1): a chave web e o token anonimo so saem para o host do ambiente. Regra:
# esquema `https` (qualquer caixa), authority sem userinfo (`@`), porta ausente ou exatamente 443, host IGUAL (sem
# caixa) a um item de `hosts` (HOSTS_DEV ou HOSTS_PROD). Espaco, homografo unicode e sufixo/prefixo de host nao casam.
static func _host_permitido(url: String, hosts: Array[String]) -> bool:
	var baixo := url.to_lower()
	if not baixo.begins_with("https://"):
		return false
	var resto := baixo.substr("https://".length())
	var fim := resto.length()
	for delimitador: String in ["/", "?", "#"]:
		var pos := resto.find(delimitador)
		if pos != -1 and pos < fim:
			fim = pos
	var autoridade := resto.substr(0, fim)
	if autoridade.contains("@"):
		return false
	var partes := autoridade.split(":")
	if partes.size() > 2:
		return false
	if partes.size() == 2 and partes[1] != PORTA_HTTPS:
		return false
	return hosts.has(partes[0])


static func _bem_formado(texto: String) -> bool:
	for linha_crua: String in texto.split("\n"):
		var linha := linha_crua.strip_edges()
		if linha.is_empty() or linha.begins_with(";"):
			continue
		if _secao_re.search(linha) == null and _valor_re.search(linha) == null:
			return false
	return true


static func _avisar(aviso: Callable, mensagem: String) -> void:
	if aviso.is_valid():
		aviso.call(mensagem)
	else:
		push_warning(mensagem)
