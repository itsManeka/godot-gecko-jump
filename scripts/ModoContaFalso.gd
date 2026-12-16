class_name ModoContaFalso
extends RefCounted

## Estado de conta do backend falso (`RankingBackendFalso`) pelo parametro `?conta=` dos smokes (so debug, e so vale junto de
## `?ranking=falso`). O nome do parametro e os valores sao contrato para os roteiros de smoke: nao renomear.
## `decide` e puro: nao le o ambiente nem grava nada; o chamador passa o valor bruto e a flag de build.
## `read_raw` e a unica leitura do ambiente (fina, isolada do decisor): so no debug le a query string (web) ou o
## argumento de usuario (nativo).
##
## Saida: o valor aceito (`String` de `VALORES`) ou `""` (sem seam: o falso aceita todo envio, como `?ranking=falso` puro).
## - build release (`is_debug` falso): sempre `""`, mesmo com um valor valido.
## - so o texto exato de `VALORES` liga; ausente (`null`), nao-String, vazio, "Real", "real ", "real%20": `""`.

const VALORES: Array[String] = ["anonima", "real", "sem-apelido", "nao-verificada"]


static func decide(raw: Variant, is_debug: bool) -> String:
	if not is_debug or not (raw is String):
		return ""
	var texto: String = raw
	return texto if VALORES.has(texto) else ""


## Le o parametro `conta`. Release: null. Web debug: query string (String, ou null se ausente).
## Nativo debug: argumento de usuario `-- --conta=real` via `DebugArgs.fonte`; sem tocar `JavaScriptBridge`.
static func read_raw() -> Variant:
	if not OS.is_debug_build():
		return null
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('conta')", true)
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "conta")
