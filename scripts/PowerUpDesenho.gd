class_name PowerUpDesenho
extends RefCounted

# Fonte unica do desenho do icone de power-up (plataforma e HUD usam a mesma lista de comandos). Coordenadas
# locais 32x32 (origem no canto superior esquerdo).
# Os 3 tipos reais (camaleao = pocao arco-iris, desacelera = cronometro, segunda_chance = coracao) sao 1 comando de
# textura 32x32 colorido (`cor` branca = sem tingimento). Tipo sem forma propria (ex.: fakes de teste) ganha um
# glifo 4x4 derivado do nome, estavel entre chamadas, em branco sobre preto (comandos rect).
# Comando: {"forma": &"textura", "textura", "rect", "cor"}, {"forma": &"rect", "rect", "cor"} ou
# {"forma": &"poly", "pontos", "cor"}.

const TAM: float = 32.0
const COR_BRANCO: Color = UiHelpers.COR_TEXTO
const COR_PRETO: Color = UiHelpers.COR_CONTORNO
# Tipo de power-up -> item animado da esteira (`assets/itens/<item>/<item>.png` + `.json`, 32x32). O clipe `warn` dos
# 3 itens fica carregado e sem gatilho no jogo (fora do contrato dos itens).
const ITENS: Dictionary = {
	&"camaleao": "pocao",
	&"desacelera": "relogio",
	&"segunda_chance": "coracao",
}
const CLIPE_IDLE: StringName = &"idle"

# item -> SpriteFrames (ou null se a leitura falhou: erro logado 1x, tipo cai no glifo)
static var _frames_por_item: Dictionary = {}


# SpriteFrames do item do tipo (cache); null para tipo sem item ou leitura falha
static func frames_do_tipo(nome: StringName) -> SpriteFrames:
	if not ITENS.has(nome):
		return null
	var item: String = ITENS[nome]
	if not _frames_por_item.has(item):
		var base := "res://assets/itens/%s/%s" % [item, item]
		var r: Dictionary = SheetLoader.carregar(base + ".json", base + ".png")
		if r["ok"]:
			_frames_por_item[item] = r["frames"]
		else:
			push_error("PowerUpDesenho: item '%s' nao carregou: %s" % [item, r["erro"]])
			_frames_por_item[item] = null
	return _frames_por_item[item] as SpriteFrames


# Duracao (ms) de cada quadro do clipe do item do tipo; vazio para tipo sem item/clipe
static func duracoes_ms(nome: StringName, clipe: StringName = CLIPE_IDLE) -> Array[int]:
	var resultado: Array[int] = []
	var frames: SpriteFrames = frames_do_tipo(nome)
	if frames == null or not frames.has_animation(clipe):
		return resultado
	for i in frames.get_frame_count(clipe):
		resultado.append(roundi(frames.get_frame_duration(clipe, i)))
	return resultado


# `quadro` fora do clipe e reduzido por modulo (clipe em loop)
static func comandos(nome: StringName, quadro: int = 0, clipe: StringName = CLIPE_IDLE) -> Array:
	var frames: SpriteFrames = frames_do_tipo(nome)
	if frames != null and frames.has_animation(clipe) and frames.get_frame_count(clipe) > 0:
		var n: int = frames.get_frame_count(clipe)
		return [_textura(frames.get_frame_texture(clipe, posmod(quadro, n)))]
	var fundo: Dictionary = _rect(Rect2(0.0, 0.0, TAM, TAM), COR_PRETO)
	var bits: int = nome.hash() & 0xFFFF
	if bits == 0:
		bits = 1
	var lista: Array = [fundo]
	for i in 16:
		if (bits >> i) & 1 == 1:
			lista.append(_rect(Rect2(4.0 + (i & 3) * 6.0, 4.0 + (i >> 2) * 6.0, 6.0, 6.0), COR_BRANCO))
	return lista


# Executa a lista de comandos num CanvasItem (dentro do seu _draw)
static func desenhar(alvo: CanvasItem, lista: Array) -> void:
	for c: Dictionary in lista:
		if c["forma"] == &"textura":
			alvo.draw_texture_rect(c["textura"], c["rect"], false, c["cor"])
		elif c["forma"] == &"poly":
			alvo.draw_colored_polygon(c["pontos"], c["cor"])
		else:
			alvo.draw_rect(c["rect"], c["cor"])


static func _textura(textura: Texture2D) -> Dictionary:
	return {"forma": &"textura", "textura": textura, "rect": Rect2(0.0, 0.0, TAM, TAM), "cor": Color.WHITE}


static func _rect(r: Rect2, cor: Color) -> Dictionary:
	return {"forma": &"rect", "rect": r, "cor": cor}


static func _poly(pontos: PackedVector2Array, cor: Color) -> Dictionary:
	return {"forma": &"poly", "pontos": pontos, "cor": cor}
