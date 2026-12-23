class_name ModoIdleParado
extends RefCounted

## Decide se o modo idle parado (smoke debug) esta ligado a partir do valor bruto do parametro `?idleparado=`.
## Com o modo ligado, o clipe `idle` das plataformas e dos itens fica no quadro 0 (so o idle; land, crack, break,
## troca de cor, spawn e collect do item seguem animando), para o roteiro com `"still": true` nao ver as pontas dos
## pingentes nem os itens animando.
## `decide` e puro: nao le o ambiente nem a arvore de cena; o chamador passa o valor bruto e a flag de build.
## `read_raw` e a unica leitura do ambiente (fina, isolada do decisor): so no web le a query string.
##
## Saida: `bool`.
## - build release (`is_debug` falso): sempre `false`, mesmo com "1" (producao ignora `?idleparado=`).
## - so o texto exato "1" liga; ausente (`null`), nao-String, vazio, "0", "true", " 1", "11", "-1": `false`.

const VALOR_LIGADO: String = "1"


static func decide(raw: Variant, is_debug: bool) -> bool:
	if not is_debug or not (raw is String):
		return false
	var texto: String = raw
	return texto == VALOR_LIGADO


## Le o parametro `idleparado`. Release: null. Web debug: query string (String, ou null se ausente).
## Nativo debug: argumento de usuario `-- --idleparado=1` via `DebugArgs.fonte`; sem tocar `JavaScriptBridge`.
static func read_raw() -> Variant:
	if not OS.is_debug_build():
		return null
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('idleparado')", true)
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "idleparado")
