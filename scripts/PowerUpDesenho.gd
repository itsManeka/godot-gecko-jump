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
const TEXTURAS: Dictionary = {
	&"camaleao": preload("res://assets/powerup-camaleao.png"),
	&"desacelera": preload("res://assets/powerup-desacelera.png"),
	&"segunda_chance": preload("res://assets/powerup-segunda-chance.png"),
}


static func comandos(nome: StringName) -> Array:
	if TEXTURAS.has(nome):
		return [_textura(TEXTURAS[nome] as Texture2D)]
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
