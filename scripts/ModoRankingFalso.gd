class_name ModoRankingFalso
extends RefCounted

## Decide se o ranking online liga com o transporte falso (`RankingBackendFalso`) pelo parametro `?ranking=falso` dos
## smokes (so debug). O nome do parametro e o valor sao contrato para os roteiros de smoke: nao renomear.
## `decide` e puro: nao le o ambiente nem grava nada; o chamador passa o valor bruto e a flag de build.
## `read_raw` e a unica leitura do ambiente (fina, isolada do decisor): so no debug le a query string (web) ou o
## argumento de usuario (nativo).
##
## Saida: `bool` (true = o `RankingService` liga com o backend falso, ignorando o decisor de automacao e o `ranking_local.cfg`).
## - build release (`is_debug` falso): sempre `false`, mesmo com "falso" (producao ignora `?ranking=`).
## - so o texto exato "falso" liga; ausente (`null`), nao-String, vazio, "Falso", "falso ", "1", "falso|x": `false`.

const VALOR_LIGADO: String = "falso"


static func decide(raw: Variant, is_debug: bool) -> bool:
	if not is_debug or not (raw is String):
		return false
	var texto: String = raw
	return texto == VALOR_LIGADO


## Le o parametro `ranking`. Release: null. Web debug: query string (String, ou null se ausente).
## Nativo debug: argumento de usuario `-- --ranking=falso` via `DebugArgs.fonte`; sem tocar `JavaScriptBridge`.
static func read_raw() -> Variant:
	if not OS.is_debug_build():
		return null
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('ranking')", true)
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "ranking")
