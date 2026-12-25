class_name RankingPrivacidade
extends RefCounted

# f674 T1: URL da politica de privacidade do ChumGames por ambiente do ranking. As URLs sao constantes deste script
# (nunca lidas de arquivo editavel); o ambiente so escolhe entre elas. Sem URL (desligado, desconhecido) = "" e a UI
# desabilita `Ver politica`.

const URL_POLITICA_DEV := "https://chumgames-dev.web.app/privacidade"
const URL_POLITICA_PROD := "https://chumgames-prod.web.app/privacidade"


static func url_politica(ambiente: String) -> String:
	match ambiente:
		RankingConfigJogo.AMBIENTE_DEV, RankingConfigJogo.AMBIENTE_EMULADOR:
			return URL_POLITICA_DEV
		RankingConfigJogo.AMBIENTE_PROD:
			return URL_POLITICA_PROD
		_:
			return ""


# `abridor`: Callable(String) que abre a URL; padrao = `abrir_url` (retorno ignorado, sem push_error).
# Devolve false e nao chama o abridor quando nao ha URL.
static func abrir_politica(ambiente: String, abridor: Callable = Callable()) -> bool:
	var url := url_politica(ambiente)
	if url.is_empty():
		return false
	if abridor.is_valid():
		abridor.call(url)
	else:
		abrir_url(url)
	return true


# f847 T8 corr7: ponto unico do abridor PADRAO de URL do jogo (quando nenhum seam e injetado), inclusive o do login Google
# do addon. Em `--headless` (o GUT), ou com host terminado em `.test` (dominio reservado, so existe no ranking falso; o
# `game-bot` roda com janela), nao chama `OS.shell_open` (abria guias reais no navegador de quem roda a suite): guarda a
# URL em `ultima_url_suprimida` e devolve false. Nos demais casos (web, Android, desktop) abre a URL e devolve true.
static var ultima_url_suprimida: String = ""
# Seams so de teste: `headless_forcado` -1 = detecta por `DisplayServer`, 0 = nao headless, 1 = headless;
# `abridor_real` invalido = `OS.shell_open`.
static var headless_forcado: int = -1
static var abridor_real: Callable = Callable()
# Retorno de `_abrir` quando a URL nao foi aberta de proposito (nenhum `Error` e negativo).
const _SUPRIMIDA := -1


static func em_headless() -> bool:
	if headless_forcado >= 0:
		return headless_forcado == 1
	return DisplayServer.get_name() == "headless"


static func abrir_url(url: String) -> bool:
	return _abrir(url) != _SUPRIMIDA


# Mesma abertura de `abrir_url`, no contrato do `url_opener` do addon: devolve o `Error` do `OS.shell_open` (o addon avisa
# quando nao e OK). URL suprimida nao e falha: OK.
static func abrir_url_com_erro(url: String) -> int:
	var retorno: int = _abrir(url)
	return OK if retorno == _SUPRIMIDA else retorno


static func _abrir(url: String) -> int:
	if em_headless() or _host_de_teste(url):
		ultima_url_suprimida = url
		return _SUPRIMIDA
	if abridor_real.is_valid():
		var retorno: Variant = abridor_real.call(url)
		return retorno if retorno is int else OK
	return OS.shell_open(url)


# Ultimo rotulo do HOST = `test` (sem diferenciar maiusculas; porta, caminho, query e usuario nao contam).
# So para os testes nao abrirem guias: nao interpreta a URL inteira (ex.: `%2E`), nao usar como guarda de rede.
static func _host_de_teste(url: String) -> bool:
	var inicio: int = url.find("://")
	if inicio < 0:
		return false
	var autoridade: String = url.substr(inicio + 3)
	for separador: String in ["/", "\\", "?", "#"]:
		autoridade = autoridade.get_slice(separador, 0)
	var host: String = autoridade.substr(autoridade.rfind("@") + 1).get_slice(":", 0).trim_suffix(".").to_lower()
	return host == "test" or host.ends_with(".test")
