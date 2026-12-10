class_name OraculoF765
extends RefCounted
## Lab f765 (T2): oraculo de maquina O1-O3 sobre capturas PNG (360x640, mesmo quadro/seed, sem upscale).
##   O1 = % de pixels opacos (fora da regiao mascarada) cuja cor RGB exata nao esta na paleta; passa se <= limite.
##   O2 = % de pixels da zona morta em que a captura e identica (RGB exato) a captura base; passa se >= minimo.
##   O3 = delta E OKLab medio (distancia euclidiana em OKLab) entre 2 capturas, nos pixels opacos; passa se <= limite.
## Mascara = Image em que R > 127 marca o pixel (O1/O3: regiao EXCLUIDA, tinta/fade; O2: zona morta, onde a luz e ~0).
## Codigo de saida: 0 passou, 1 reprovou, 2 erro de entrada (tamanho diferente, sem pixel para medir).

const CODIGO_OK := 0
const CODIGO_REPROVADO := 1
const CODIGO_ERRO := 2
const LIMIAR_MASCARA := 127


static func conjunto_da_paleta(paleta: Array[Color]) -> Dictionary:
	var conjunto := {}
	for cor in paleta:
		conjunto[_chave(cor.r8, cor.g8, cor.b8)] = true
	return conjunto


static func _chave(r: int, g: int, b: int) -> int:
	return (r << 16) | (g << 8) | b


static func _dados(imagem: Image) -> PackedByteArray:
	var img := imagem.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img.get_data()


static func _erro(mensagem: String) -> Dictionary:
	return {"erro": mensagem, "passou": false, "codigo": CODIGO_ERRO}


static func _codigo(passou: bool) -> int:
	return CODIGO_OK if passou else CODIGO_REPROVADO


## "" se as imagens (e a mascara, quando houver) tem o mesmo tamanho; senao a mensagem de erro.
static func _validar_tamanhos(imagens: Array[Image], mascara: Image) -> String:
	var tamanho := imagens[0].get_size()
	for imagem in imagens:
		if imagem.get_size() != tamanho:
			return "tamanhos diferentes: %s x %s" % [tamanho, imagem.get_size()]
	if mascara != null and mascara.get_size() != tamanho:
		return "mascara com tamanho diferente: %s x %s" % [tamanho, mascara.get_size()]
	return ""


static func _marcado(mascara: PackedByteArray, indice: int) -> bool:
	return mascara.size() > 0 and mascara[indice * 4] > LIMIAR_MASCARA


## O1: pixels opacos (alfa > 0) fora da regiao mascarada cuja cor nao pertence a `paleta` (conjunto_da_paleta).
static func avaliar_o1(imagem: Image, paleta: Dictionary, mascara: Image, limite_pct: float) -> Dictionary:
	var falha := _validar_tamanhos([imagem] as Array[Image], mascara)
	if falha != "":
		return _erro(falha)
	var dados := _dados(imagem)
	var marcas := _dados(mascara) if mascara != null else PackedByteArray()
	var opacos := 0
	var fora := 0
	for p in imagem.get_width() * imagem.get_height():
		var i := p * 4
		if dados[i + 3] == 0 or _marcado(marcas, p):
			continue
		opacos += 1
		if not paleta.has(_chave(dados[i], dados[i + 1], dados[i + 2])):
			fora += 1
	if opacos == 0:
		return _erro("sem pixel opaco para medir")
	var pct := 100.0 * fora / opacos
	var passou := pct <= limite_pct
	return {"o1_pct": pct, "opacos": opacos, "fora": fora, "limite": limite_pct, "passou": passou, "codigo": _codigo(passou)}


## O2: entre os pixels da zona morta (mascara; sem mascara = imagem inteira), % de RGB identico entre `base` e `captura`.
static func avaliar_o2(base: Image, captura: Image, zona_morta: Image, minimo_pct: float) -> Dictionary:
	var falha := _validar_tamanhos([base, captura] as Array[Image], zona_morta)
	if falha != "":
		return _erro(falha)
	var dados_base := _dados(base)
	var dados_captura := _dados(captura)
	var marcas := _dados(zona_morta) if zona_morta != null else PackedByteArray()
	var total := 0
	var identicos := 0
	for p in base.get_width() * base.get_height():
		if zona_morta != null and not _marcado(marcas, p):
			continue
		total += 1
		var i := p * 4
		if dados_base[i] == dados_captura[i] and dados_base[i + 1] == dados_captura[i + 1] and dados_base[i + 2] == dados_captura[i + 2]:
			identicos += 1
	if total == 0:
		return _erro("zona morta vazia")
	var pct := 100.0 * identicos / total
	var passou := pct >= minimo_pct
	return {"o2_pct": pct, "zona": total, "identicos": identicos, "minimo": minimo_pct, "passou": passou, "codigo": _codigo(passou)}


## Distancia euclidiana em OKLab entre 2 cores (branco x preto = 1,0: diferenca de L).
static func delta_e_oklab(a: Color, b: Color) -> float:
	return LutF765.a_oklab(a).distance_to(LutF765.a_oklab(b))


## O3: delta E OKLab medio entre `a` e `b` nos pixels opacos em `a`, fora da regiao mascarada. Passa se <= limite.
static func avaliar_o3(a: Image, b: Image, mascara: Image, limite: float) -> Dictionary:
	var falha := _validar_tamanhos([a, b] as Array[Image], mascara)
	if falha != "":
		return _erro(falha)
	var dados_a := _dados(a)
	var dados_b := _dados(b)
	var marcas := _dados(mascara) if mascara != null else PackedByteArray()
	var cache := {}
	var soma := 0.0
	var pixels := 0
	for p in a.get_width() * a.get_height():
		var i := p * 4
		if dados_a[i + 3] == 0 or _marcado(marcas, p):
			continue
		var ka := _chave(dados_a[i], dados_a[i + 1], dados_a[i + 2])
		var kb := _chave(dados_b[i], dados_b[i + 1], dados_b[i + 2])
		var par := (ka << 24) | kb
		if not cache.has(par):
			cache[par] = delta_e_oklab(Color8(dados_a[i], dados_a[i + 1], dados_a[i + 2]), Color8(dados_b[i], dados_b[i + 1], dados_b[i + 2]))
		soma += float(cache[par])
		pixels += 1
	if pixels == 0:
		return _erro("sem pixel opaco para medir")
	var media := soma / pixels
	var passou := media <= limite
	return {"o3_delta_e": media, "pixels": pixels, "limite": limite, "passou": passou, "codigo": _codigo(passou)}


## Piso de fidelidade de qualquer metodo que devolve a cor a paleta: delta E OKLab medio entre cada pixel opaco e a cor
## da paleta mais proxima dele (sem dither, sem peso de croma). Base da fixacao do limite de O3 (so a captura `luz`).
static func piso_quantizacao(imagem: Image, paleta: Array[Color], mascara: Image) -> float:
	var dados := _dados(imagem)
	var marcas := _dados(mascara) if mascara != null else PackedByteArray()
	var alvos: Array[Vector3] = []
	for cor in paleta:
		alvos.append(LutF765.a_oklab(cor))
	var cache := {}
	var soma := 0.0
	var pixels := 0
	for p in imagem.get_width() * imagem.get_height():
		var i := p * 4
		if dados[i + 3] == 0 or _marcado(marcas, p):
			continue
		var k := _chave(dados[i], dados[i + 1], dados[i + 2])
		if not cache.has(k):
			var lab := LutF765.a_oklab(Color8(dados[i], dados[i + 1], dados[i + 2]))
			var melhor := INF
			for alvo in alvos:
				melhor = minf(melhor, lab.distance_to(alvo))
			cache[k] = melhor
		soma += float(cache[k])
		pixels += 1
	return soma / maxi(pixels, 1)
