class_name GeckoFrames
extends RefCounted
## Fachada do `SpriteFrames` do gecko por cor (f746 T3b): 1 recurso por cor, sob demanda, guardado em cache estatico.
## Cada cor e montada por `SheetLoader` sobre a folha recolorida por `PaletaRecolor` (tons de `GeckoVariantes.tons`).
## Verde (cor base) = a folha original, sem recolor. Cor fora de `Enums.COLOR` cai em `Enums.COR_INICIAL` com aviso.

const JSON_GECKO := "res://assets/gecko/gecko.json"
const PNG_GECKO := "res://assets/gecko/gecko.png"

static var _por_cor: Dictionary = {}
## JSON da folha, lido e parseado 1 vez (f757 T1); vazio = ainda nao lido ou invalido (nao cacheado).
static var _dados_json: Dictionary = {}
## Quantas vezes o JSON foi lido e parseado de fato (seam de teste: o delta prova o cache).
static var leituras_json := 0
## Caminho do JSON (seam de teste para apontar a um arquivo invalido; restaurar em after_each).
static var caminho_json: String = JSON_GECKO
## Relato de erro de carga (seam de teste: o padrao e `push_error`; o teste troca por um coletor e restaura no after_each).
static var relatar_erro: Callable = _push_error_padrao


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


## Descarta o cache de `SpriteFrames` e do JSON (so teste/medicao de carga fria).
static func limpar_cache() -> void:
	_por_cor.clear()
	_dados_json.clear()


## Dicionario do JSON; lido e parseado so na 1a vez. JSON invalido devolve null, com `push_error`, sem cachear.
static func _dados_do_json() -> Variant:
	if not _dados_json.is_empty():
		return _dados_json
	leituras_json += 1
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho_json))
	if not (dados is Dictionary):
		relatar_erro.call("GeckoFrames: JSON do gecko invalido em %s" % caminho_json)
		return null
	_dados_json = dados as Dictionary
	return _dados_json


static func _push_error_padrao(mensagem: String) -> void:
	push_error(mensagem)


static func _montar(cor: int) -> SpriteFrames:
	var dados: Variant = _dados_do_json()
	if dados == null:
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
