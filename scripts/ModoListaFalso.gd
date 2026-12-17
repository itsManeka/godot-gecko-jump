class_name ModoListaFalso
extends RefCounted

## Lista dinamica do backend falso (`RankingBackendFalso`) pelo parametro `?lista=dinamica` dos smokes (so debug, e so vale
## junto de `?ranking=falso`). O nome do parametro e o valor sao contrato para os roteiros de smoke: nao renomear.
## `decide` e puro: nao le o ambiente nem grava nada; o chamador passa o valor bruto e a flag de build.
## `read_raw` e a unica leitura do ambiente (fina, isolada do decisor): so no debug le a query string (web) ou o
## argumento de usuario (nativo).
##
## Saida: `bool` (true = o falso guarda o maior score aceito e monta a lista/`my_rank` a partir dele).
## - build release (`is_debug` falso): sempre `false`, mesmo com "dinamica".
## - so o texto exato "dinamica" liga; ausente (`null`), nao-String, vazio, "Dinamica", "dinamica ": `false` (lista estatica de hoje).

const VALOR_LIGADO: String = "dinamica"


static func decide(raw: Variant, is_debug: bool) -> bool:
	if not is_debug or not (raw is String):
		return false
	var texto: String = raw
	return texto == VALOR_LIGADO


## Le o parametro `lista`. Release: null. Web debug: query string (String, ou null se ausente).
## Nativo debug: argumento de usuario `-- --lista=dinamica` via `DebugArgs.fonte`; sem tocar `JavaScriptBridge`.
static func read_raw() -> Variant:
	if not OS.is_debug_build():
		return null
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('lista')", true)
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "lista")
