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


# `abridor`: Callable(String) que abre a URL; padrao = `OS.shell_open` (retorno `Error` ignorado, sem push_error).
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


# f847 T8 corr7: ponto unico do abridor PADRAO de URL do jogo (quando nenhum seam e injetado). Em `--headless` (o GUT) nao
# chama `OS.shell_open` (abria guias reais no navegador de quem roda a suite): guarda a URL em `ultima_url_suprimida`
# e devolve false. Fora do headless (web, Android, desktop) abre a URL e devolve true.
static var ultima_url_suprimida: String = ""
# Seams so de teste: `headless_forcado` -1 = detecta por `DisplayServer`, 0 = nao headless, 1 = headless;
# `abridor_real` invalido = `OS.shell_open`.
static var headless_forcado: int = -1
static var abridor_real: Callable = Callable()


static func em_headless() -> bool:
	if headless_forcado >= 0:
		return headless_forcado == 1
	return DisplayServer.get_name() == "headless"


static func abrir_url(url: String) -> bool:
	if em_headless():
		ultima_url_suprimida = url
		return false
	if abridor_real.is_valid():
		abridor_real.call(url)
	else:
		OS.shell_open(url)
	return true
