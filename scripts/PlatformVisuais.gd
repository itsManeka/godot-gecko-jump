extends RefCounted

class_name PlatformVisuais

# Fonte unica das texturas das plataformas (familia da esteira por cor; a cor e a textura, nao o modulate).
# Sem cena: o mapa Enums.COLOR -> familia/SpriteFrames (a rachadura e o clipe crack da folha).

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


# Linha do 1o pixel do desenho no quadro 128 do idle, com os enfeites (gotas de mel, cristais, chapeu do cogumelo):
# o bbox, medido no PNG de cada familia (o teste confere). Serve ao topo_visual() e ao icone de power-up. Cor fora
# do enum = a do amarelo (mel).
const TOPO_DESENHO := {
	Enums.COLOR.VERDE: 33,
	Enums.COLOR.AMARELO: 32,
	Enums.COLOR.AZUL: 34,
	Enums.COLOR.VERMELHO: 29,
}

# Linha da superficie no quadro 128 do idle: a 1a linha opaca nas colunas do miolo (36..92), sem os enfeites que
# passam do plano onde o gecko pisa. Medida no PNG de cada familia (o teste confere e acusa export novo com offset
# diferente). A Platform ancora as fatias para essa linha cair em topo_colisao + FOLGA_PES_GECKO.
const SUPERFICIE_MIOLO := {
	Enums.COLOR.VERDE: 39,
	Enums.COLOR.AMARELO: 39,
	Enums.COLOR.AZUL: 39,
	Enums.COLOR.VERMELHO: 40,
}

# Distancia (px) da base cheia do pe do sprite do gecko (maior linha com >= 10 px opacos, sem os dedos soltos) abaixo da
# base da colisao do corpo (base do quadro 64 do gecko menos a base do shape do Player: 30 - 27,396). O teste a remede
# no PNG do gecko; e a unica constante que move as 4 familias. O Player ancora o sprite na superficie da fatia (f756 T5).
const FOLGA_PES_GECKO := 2.604


static func topo_desenho(cor: int) -> int:
	return TOPO_DESENHO.get(cor, TOPO_DESENHO[Enums.COLOR.AMARELO])


static func superficie_miolo(cor: int) -> int:
	return SUPERFICIE_MIOLO.get(cor, SUPERFICIE_MIOLO[Enums.COLOR.AMARELO])
