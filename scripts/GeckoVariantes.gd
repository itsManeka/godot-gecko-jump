class_name GeckoVariantes
extends RefCounted
## As 4 cores do gecko (`Enums.COLOR`) a partir da folha verde da esteira (ADR 0018): recolor na carga, 1x por cor,
## com cache (a troca de cor no pouso so troca a referencia do `SpriteFrames`, sem alocar nada).
## Tons de corpo (sombra, base, luz) copiados de `jogo.variantes` do `tela.yaml` da esteira (linhas 34-38); linha, brilho
## e barriga ficam como na folha (so os 3 tons de corpo mudam). A folha vem na `jogo.variante_base` (verde).

const JSON_GECKO := "res://assets/gecko/gecko.json"
const PNG_GECKO := "res://assets/gecko/gecko.png"
## Cor em que a folha foi exportada (`jogo.variante_base`) e fallback de cor desconhecida.
const COR_BASE := Enums.COLOR.VERDE
const VARIANTES := {
	Enums.COLOR.VERDE: ["#4aae5f", "#7fdb5a", "#b2ee62"],
	Enums.COLOR.AMARELO: ["#f5be3c", "#fce65e", "#fffa92"],
	Enums.COLOR.AZUL: ["#5c5fc8", "#5991ff", "#61aff9"],
	Enums.COLOR.VERMELHO: ["#cd294c", "#ff443e", "#ff7a62"],
}

static var _base: SpriteFrames = null
static var _por_cor: Dictionary = {}


## Os 3 tons de corpo (sombra, base, luz) da cor; cor fora do enum devolve os da cor base, com aviso.
static func tons(cor: int) -> Array[Color]:
	var cor_valida := cor
	if not VARIANTES.has(cor):
		push_warning("GeckoVariantes: cor %d fora de Enums.COLOR; usando a cor base" % cor)
		cor_valida = COR_BASE
	var saida: Array[Color] = []
	for hex: String in VARIANTES[cor_valida]:
		saida.append(Color.html(hex))
	return saida


## `SpriteFrames` do gecko na cor pedida. Mesmo objeto a cada chamada (cache); cor desconhecida cai na base com aviso.
static func frames_da_cor(cor: int) -> SpriteFrames:
	var cor_valida := cor
	if not VARIANTES.has(cor):
		push_warning("GeckoVariantes: cor %d fora de Enums.COLOR; usando a cor base" % cor)
		cor_valida = COR_BASE
	if _por_cor.has(cor_valida):
		return _por_cor[cor_valida]
	if _base == null:
		var carregado := SheetLoader.carregar(JSON_GECKO, PNG_GECKO)
		if not carregado["ok"]:
			push_error("GeckoVariantes: %s" % carregado["erro"])
			return null
		_base = carregado["frames"]
	var para := tons(cor_valida)
	var frames := PaletaRecolor.recolorir_frames(_base, tons(COR_BASE), para)
	_por_cor[cor_valida] = frames
	return frames


## Descarta o cache (so teste/medicao de carga fria).
static func limpar_cache() -> void:
	_base = null
	_por_cor.clear()
