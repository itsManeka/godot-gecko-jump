class_name GeckoFrames
extends RefCounted
## Fachada do `SpriteFrames` do gecko por cor (f746 T3b): 1 recurso por cor, sob demanda, guardado em cache estatico.
## Cada cor e montada por `SheetLoader` sobre a folha recolorida por `PaletaRecolor` (tons de `GeckoVariantes.tons`).
## Verde (cor base) = a folha original, sem recolor. Cor fora de `Enums.COLOR` cai em `Enums.COR_INICIAL` com aviso.

const JSON_GECKO := "res://assets/gecko/gecko.json"
const PNG_GECKO := "res://assets/gecko/gecko.png"

static var _por_cor: Dictionary = {}


## `SpriteFrames` do gecko na cor pedida. Mesmo objeto a cada chamada (cache); cor desconhecida cai em COR_INICIAL.
static func da_cor(cor: int) -> SpriteFrames:
	var cor_valida := cor
	if not Enums.COLOR.values().has(cor):
		push_warning("GeckoFrames: cor %d fora de Enums.COLOR; usando COR_INICIAL" % cor)
		cor_valida = Enums.COR_INICIAL
	if _por_cor.has(cor_valida):
		return _por_cor[cor_valida] as SpriteFrames
	var frames := _montar(cor_valida)
	if frames != null:
		_por_cor[cor_valida] = frames
	return frames


## Descarta o cache (so teste/medicao de carga fria).
static func limpar_cache() -> void:
	_por_cor.clear()


static func _montar(cor: int) -> SpriteFrames:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_GECKO))
	if not (dados is Dictionary):
		push_error("GeckoFrames: JSON do gecko invalido em %s" % JSON_GECKO)
		return null
	var textura := load(PNG_GECKO) as Texture2D
	if textura == null:
		push_error("GeckoFrames: folha do gecko nao carrega em %s" % PNG_GECKO)
		return null
	if cor != GeckoVariantes.COR_BASE:
		var recolorida := PaletaRecolor.recolorir_imagem(
			textura.get_image(), GeckoVariantes.tons(GeckoVariantes.COR_BASE), GeckoVariantes.tons(cor)
		)
		textura = ImageTexture.create_from_image(recolorida)
	var carregado := SheetLoader.parse(dados as Dictionary, textura)
	if not carregado["ok"]:
		push_error("GeckoFrames: %s" % carregado["erro"])
		return null
	return carregado["frames"] as SpriteFrames
