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
		OS.shell_open(url)
	return true
