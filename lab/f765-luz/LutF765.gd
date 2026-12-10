class_name LutF765
extends RefCounted
## Lab f765 (T3): LUT 3D que devolve a cor final a paleta. Referencia em GDScript do shader `LutB.gdshader`
## (o teste GUT roda esta; o shader repete a mesma conta). Distancia em OKLab com peso de croma; dither ordenado
## (Bayer 4x4) so em cor FORA de celula da paleta; celula que contem cor da paleta devolve essa cor (zona morta:
## luz = 0 deixa a cor da paleta onde esta, o dither nao pontilha).
## N = 64 por eixo: com 32 a paleta real (166 cores) tinha 12 colisoes de celula e a identidade nao fechava.
## Layout da LUT (Image RGBA8, N*N x N): pixel (b * N + r, g) da celula (r, g, b); RGB = cor de saida,
## A = 255 quando a celula contem cor da paleta (snap, sem dither), 0 quando e a cor da paleta mais proxima do centro.

const N := 64
const SHIFT := 2
const BITS := 8 - SHIFT
const DITHER_AMP := 16.0 / 255.0
const PESO_CROMA_PADRAO := 1.0
const BAYER4 := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


## Cores `#rrggbb` do campo `cores` de um paleta.json.
static func carregar_paleta(caminho: String) -> Array[Color]:
	var saida: Array[Color] = []
	var arquivo := FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		push_error("LutF765: paleta ausente: %s" % caminho)
		return saida
	var dados: Variant = JSON.parse_string(arquivo.get_as_text())
	if not (dados is Dictionary) or not (dados as Dictionary).has("cores"):
		push_error("LutF765: paleta sem campo 'cores': %s" % caminho)
		return saida
	for hex: String in (dados as Dictionary)["cores"]:
		saida.append(Color.html(hex))
	return saida


static func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)


## sRGB (0..1) -> OKLab (L, a, b).
static func a_oklab(c: Color) -> Vector3:
	var r := _linear(c.r)
	var g := _linear(c.g)
	var b := _linear(c.b)
	var l := pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1.0 / 3.0)
	var m := pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1.0 / 3.0)
	var s := pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1.0 / 3.0)
	return Vector3(
		0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
	)


static func _celula(c8: int) -> int:
	return c8 >> SHIFT


## Constroi a LUT. Colisao (2 cores da paleta na mesma celula): fica a mais proxima do centro; `contar_colisoes` conta.
static func construir(paleta: Array[Color], peso_croma: float = PESO_CROMA_PADRAO) -> Image:
	var lut := Image.create(N * N, N, false, Image.FORMAT_RGBA8)
	if paleta.is_empty():
		push_error("LutF765: paleta vazia")
		return lut
	var total := paleta.size()
	var lab := PackedFloat32Array()
	lab.resize(total * 3)
	for i in total:
		var v := a_oklab(paleta[i])
		lab[i * 3] = v.x
		lab[i * 3 + 1] = v.y * sqrt(peso_croma)
		lab[i * 3 + 2] = v.z * sqrt(peso_croma)
	var dono := {}  # chave da celula -> indice da cor da paleta que a ocupa
	var passo := 1 << SHIFT
	for i in total:
		var c := paleta[i]
		var chave := _chave_celula(c)
		if not dono.has(chave):
			dono[chave] = i
		else:
			var centro := _centro(chave)
			var atual: Color = paleta[dono[chave]]
			if _dist2_rgb(c, centro) < _dist2_rgb(atual, centro):
				dono[chave] = i
	for b in N:
		for g in N:
			for r in N:
				var chave := (r << (2 * BITS)) | (g << BITS) | b
				var cor: Color
				var snap := 0.0
				if dono.has(chave):
					cor = paleta[dono[chave]]
					snap = 1.0
				else:
					var alvo := a_oklab(Color((r * passo + passo / 2) / 255.0, (g * passo + passo / 2) / 255.0, (b * passo + passo / 2) / 255.0))
					var melhor := 0
					var melhor_d := INF
					var ay := alvo.y * sqrt(peso_croma)
					var az := alvo.z * sqrt(peso_croma)
					for i in total:
						var dl := lab[i * 3] - alvo.x
						var da := lab[i * 3 + 1] - ay
						var db := lab[i * 3 + 2] - az
						var d := dl * dl + da * da + db * db
						if d < melhor_d:
							melhor_d = d
							melhor = i
					cor = paleta[melhor]
				lut.set_pixel(b * N + r, g, Color(cor.r8 / 255.0, cor.g8 / 255.0, cor.b8 / 255.0, snap))
	return lut


static func _chave_celula(c: Color) -> int:
	return (_celula(c.r8) << (2 * BITS)) | (_celula(c.g8) << BITS) | _celula(c.b8)


static func _centro(chave: int) -> Color:
	var passo := 1 << SHIFT
	return Color(
		(((chave >> (2 * BITS)) & (N - 1)) * passo + passo / 2) / 255.0,
		(((chave >> BITS) & (N - 1)) * passo + passo / 2) / 255.0,
		((chave & (N - 1)) * passo + passo / 2) / 255.0
	)


static func _dist2_rgb(a: Color, b: Color) -> float:
	return (a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)


## Quantas cores da paleta dividem celula com outra (cada celula com k cores soma k - 1).
static func contar_colisoes(paleta: Array[Color]) -> int:
	var ocupacao := {}
	for c in paleta:
		var chave := _chave_celula(c)
		ocupacao[chave] = int(ocupacao.get(chave, 0)) + 1
	var colisoes := 0
	for k in ocupacao.keys():
		colisoes += int(ocupacao[k]) - 1
	return colisoes


## Cores da paleta que dividem celula com outra (par quase identico: nao ha LUT que as separe sem subir N).
static func cores_em_colisao(paleta: Array[Color]) -> Array[Color]:
	var por_celula := {}
	for c in paleta:
		var chave := _chave_celula(c)
		if not por_celula.has(chave):
			por_celula[chave] = []
		(por_celula[chave] as Array).append(c)
	var saida: Array[Color] = []
	for grupo: Array in por_celula.values():
		if grupo.size() > 1:
			for c: Color in grupo:
				saida.append(c)
	return saida


## Limiar do Bayer 4x4 em [-0.47, +0.47] para o pixel (x, y): deterministico, so depende da posicao.
static func limiar(x: int, y: int) -> float:
	return (float(BAYER4[(y & 3) * 4 + (x & 3)]) / 16.0 - 0.5 + 1.0 / 32.0)


static func _ler(lut: Image, r: int, g: int, b: int) -> Color:
	return lut.get_pixel(b * N + r, g)


## Cor de saida do pixel (x, y) com entrada `cor` (RGB 8 bits; alfa ignorado). Espelha o shader.
static func mapear(lut: Image, cor: Color, x: int, y: int, amp: float = DITHER_AMP) -> Color:
	var base := _ler(lut, _celula(cor.r8), _celula(cor.g8), _celula(cor.b8))
	if base.a > 0.5:
		return Color(base.r, base.g, base.b, cor.a)
	var bias := limiar(x, y) * amp
	var r8 := clampi(roundi((cor.r + bias) * 255.0), 0, 255)
	var g8 := clampi(roundi((cor.g + bias) * 255.0), 0, 255)
	var b8 := clampi(roundi((cor.b + bias) * 255.0), 0, 255)
	var saida := _ler(lut, _celula(r8), _celula(g8), _celula(b8))
	return Color(saida.r, saida.g, saida.b, cor.a)


## Aplica `mapear` a uma imagem inteira (pixel de alfa 0 fica como esta).
static func mapear_imagem(lut: Image, imagem: Image, amp: float = DITHER_AMP) -> Image:
	var saida := imagem.duplicate() as Image
	if saida.is_compressed():
		saida.decompress()
	saida.convert(Image.FORMAT_RGBA8)
	for y in saida.get_height():
		for x in saida.get_width():
			var c := saida.get_pixel(x, y)
			if c.a > 0.0:
				saida.set_pixel(x, y, mapear(lut, c, x, y, amp))
	return saida


static func textura_2d(lut: Image) -> ImageTexture:
	return ImageTexture.create_from_image(lut)


## Variante A: a mesma LUT como Texture3D do `Environment.adjustment_color_correction` (N fatias de N x N, 1 por azul).
static func textura_3d(lut: Image) -> ImageTexture3D:
	var fatias: Array[Image] = []
	for b in N:
		var fatia := Image.create(N, N, false, Image.FORMAT_RGBA8)
		for g in N:
			for r in N:
				var c := _ler(lut, r, g, b)
				fatia.set_pixel(r, g, Color(c.r, c.g, c.b, 1.0))
		fatias.append(fatia)
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGBA8, N, N, N, false, fatias)
	return tex
