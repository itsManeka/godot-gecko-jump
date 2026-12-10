class_name ModoCorInicial
extends RefCounted

## Decide a cor inicial da partida (smoke debug, prints do gecko pousado por familia) a partir do valor bruto do
## parametro `?cor=`. O nome do parametro e contrato para os roteiros de smoke: nao renomear.
## `decide` e puro: nao le o ambiente nem a arvore de cena; o chamador passa o valor bruto e a flag de build.
## `read_raw` e a unica leitura do ambiente (fina, isolada do decisor): web debug le a query string e o nativo
## debug le o argumento de usuario `-- --cor=<nome>` (o `game-bot` e nativo) via `DebugArgs.fonte`.
##
## Saida de `decide`: `String` com o nome da familia, ou "" (nenhuma; vale `Enums.COR_INICIAL`).
## - build release (`is_debug` falso): sempre "", mesmo com "gelo" (producao ignora `?cor=`).
## - nomes aceitos (so minusculas, exatos): "mel" (amarelo), "grama" (verde), "gelo" (azul), "cogumelo" (vermelho).
## - ausente (`null`), nao-String, vazio, maiusculas, espaco, nome desconhecido ("azul"): "" (nunca uma cor default
##   silenciosa).

const NOMES: Dictionary = {
	"mel": Enums.COLOR.AMARELO,
	"grama": Enums.COLOR.VERDE,
	"gelo": Enums.COLOR.AZUL,
	"cogumelo": Enums.COLOR.VERMELHO,
}


static func decide(raw: Variant, is_debug: bool) -> String:
	if not is_debug or not (raw is String):
		return ""
	var texto: String = raw
	if not NOMES.has(texto):
		return ""
	return texto


## Cor (`Enums.COLOR`) do nome decidido; `fallback` quando o nome e "" ou desconhecido.
static func cor_de(nome: String, fallback: int) -> int:
	if not NOMES.has(nome):
		return fallback
	return int(NOMES[nome])


## Le o parametro `cor`. Release: null. Web debug: query string (String, ou null se ausente).
## Nativo debug: argumento de usuario `-- --cor=gelo` via `DebugArgs.fonte`; sem tocar `JavaScriptBridge`.
static func read_raw() -> Variant:
	if not OS.is_debug_build():
		return null
	if OS.has_feature("web"):
		return JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('cor')", true)
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "cor")
