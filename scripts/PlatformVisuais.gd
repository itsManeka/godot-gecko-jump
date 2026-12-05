extends RefCounted

class_name PlatformVisuais

# Fonte unica das texturas das plataformas (peca 96x40 9-sliceavel por cor; a cor e a textura, nao o modulate).
# Sem cena: so o mapa Enums.COLOR -> Texture2D, as rachaduras (overlay 96x40 por estagio) e o atlas de pedacos.
const TEXTURAS := {
	Enums.COLOR.AMARELO: preload("res://assets/plataforma-amarelo.png"),
	Enums.COLOR.VERDE: preload("res://assets/plataforma-verde.png"),
	Enums.COLOR.AZUL: preload("res://assets/plataforma-azul.png"),
	Enums.COLOR.VERMELHO: preload("res://assets/plataforma-vermelho.png"),
}

# Estagio de rachadura (1..3) -> overlay transparente; estagio 0 = sem textura
const RACHADURAS := {
	1: preload("res://assets/plataforma-rachadura-1.png"),
	2: preload("res://assets/plataforma-rachadura-2.png"),
	3: preload("res://assets/plataforma-rachadura-3.png"),
}

# Atlas 64x12 dos pedacos do desmoronamento (celulas 8x6)
const PEDACOS: Texture2D = preload("res://assets/plataforma-pedacos.png")


# Familias da esteira de sprites: cor -> pasta/nome em `assets/plataformas/<familia>/<familia>.{png,json}`.
# A cor e a familia (textura propria), nunca `modulate`. Cor fora do enum cai em `mel` (o amarelo, a cor inicial).
const FAMILIA_PADRAO := "mel"
const FAMILIAS := {
	Enums.COLOR.VERDE: "grama",
	Enums.COLOR.AMARELO: "mel",
	Enums.COLOR.AZUL: "gelo",
	Enums.COLOR.VERMELHO: "cogumelo",
}
const RAIZ_FAMILIAS := "res://assets/plataformas"

# Cache por familia (um carregamento por familia, nao por plataforma) e contador de cargas (observavel em teste)
static var _cache: Dictionary = {}
static var cargas_por_familia: Dictionary = {}


# Familia da cor pedida (cor fora do enum = `mel`)
static func familia(cor: int) -> String:
	return FAMILIAS.get(cor, FAMILIA_PADRAO)


# SpriteFrames da cor (6 clipes da esteira), compartilhado entre as plataformas da mesma cor. Falha de carga =
# `push_error` e null (nunca um SpriteFrames vazio); a falha nao entra no cache.
static func frames(cor: int) -> SpriteFrames:
	var resultado := carregar_familia(familia(cor))
	if not bool(resultado["ok"]):
		push_error("PlatformVisuais: %s" % resultado["erro"])
		return null
	return resultado["frames"] as SpriteFrames


# Carrega (ou le do cache) a familia pelo SheetLoader. Devolve o dicionario do SheetLoader ({ok, erro, frames, ...}).
static func carregar_familia(nome_familia: String, raiz: String = RAIZ_FAMILIAS) -> Dictionary:
	if _cache.has(nome_familia):
		return {"ok": true, "erro": "", "frames": _cache[nome_familia], "direcoes": {}}
	cargas_por_familia[nome_familia] = int(cargas_por_familia.get(nome_familia, 0)) + 1
	var base := "%s/%s/%s" % [raiz, nome_familia, nome_familia]
	var resultado := SheetLoader.carregar(base + ".json", base + ".png")
	if bool(resultado["ok"]):
		_cache[nome_familia] = resultado["frames"]
	return resultado


# Zera o cache e o contador (isolamento de teste)
static func limpar_cache() -> void:
	_cache = {}
	cargas_por_familia = {}


# Textura da cor pedida (cor fora do enum cai no amarelo, a cor inicial)
static func textura(cor: int) -> Texture2D:
	return TEXTURAS.get(cor, TEXTURAS[Enums.COLOR.AMARELO])


# Overlay do estagio de rachadura (fora de 1..3 = null: sem rachadura)
static func rachadura(estagio: int) -> Texture2D:
	return RACHADURAS.get(estagio, null)
