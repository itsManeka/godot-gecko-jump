class_name FundoCamuflagem
extends RefCounted

# Medida de camuflagem do fundo contra as 4 cores do jogo (usada pelo teste `test_fundo_camuflagem.gd`).
# Limites e cores: esteira-sprites/jogos/gecko-jump/ui.yaml:10-12 (dE 12, camuflagem 0.05, cores_de_jogo).
# Formula de dE: CIE76 em Lab, a mesma de esteira-sprites/tools/cena.py:188-193 (lab) e :448-449 (d < dE).
# Diferenca para a esteira: ela mede a tela composta e a pior cor de jogo isolada; aqui e por PNG de camada (alfa > 0)
# e a uniao das 4 cores (mais estrito). Reprovacao = ajuste de spec na esteira + novo export, nunca edicao do PNG.

const DE_LIMIAR: float = 12.0
const LIMITE_FRACAO: float = 0.05
const CORES_DE_JOGO: Array[String] = ["#79cf5a", "#f6db61", "#5987e9", "#ec4848"]


# sRGB (canais 0..1) -> Lab (D65), como `lab()` da esteira
static func lab(cor: Color) -> Vector3:
	var canais: Array[float] = [cor.r, cor.g, cor.b]
	for i in range(3):
		var c: float = canais[i]
		canais[i] = c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)
	var x: float = (0.4124 * canais[0] + 0.3576 * canais[1] + 0.1805 * canais[2]) / 0.95047
	var y: float = 0.2126 * canais[0] + 0.7152 * canais[1] + 0.0722 * canais[2]
	var z: float = (0.0193 * canais[0] + 0.1192 * canais[1] + 0.9505 * canais[2]) / 1.08883
	var fx: float = _f(x)
	var fy: float = _f(y)
	var fz: float = _f(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


static func _f(t: float) -> float:
	return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0


static func de(a: Color, b: Color) -> float:
	return lab(a).distance_to(lab(b))


static func _labs_do_jogo() -> Array[Vector3]:
	var lista: Array[Vector3] = []
	for hex in CORES_DE_JOGO:
		lista.append(lab(Color.html(hex)))
	return lista


# [pixels visiveis (alfa > 0), pixels visiveis a dE < 12 de alguma cor de jogo]
static func contar(img: Image) -> Array[int]:
	var copia: Image = img.duplicate()
	copia.convert(Image.FORMAT_RGBA8)
	var dados: PackedByteArray = copia.get_data()
	var jogo: Array[Vector3] = _labs_do_jogo()
	var cache: Dictionary = {}
	var visiveis: int = 0
	var camuflados: int = 0
	for i in range(0, dados.size(), 4):
		if dados[i + 3] == 0:
			continue
		visiveis += 1
		var chave: int = (dados[i] << 16) | (dados[i + 1] << 8) | dados[i + 2]
		if not cache.has(chave):
			var cor_lab: Vector3 = lab(Color8(dados[i], dados[i + 1], dados[i + 2]))
			var perto: bool = false
			for alvo in jogo:
				if cor_lab.distance_to(alvo) < DE_LIMIAR:
					perto = true
					break
			cache[chave] = perto
		if cache[chave]:
			camuflados += 1
	return [visiveis, camuflados]


# Fracao camuflada dos pixels visiveis; imagem sem pixel visivel vale 0
static func fracao(img: Image) -> float:
	var contagem: Array[int] = contar(img)
	if contagem[0] == 0:
		return 0.0
	return float(contagem[1]) / float(contagem[0])


# "" se a camada passa; senao a mensagem com bioma, camada e fracao
static func avaliar(bioma: String, camada: String, img: Image) -> String:
	var f: float = fracao(img)
	if f > LIMITE_FRACAO:
		return "bioma %s, camada %s: %.4f dos pixels visiveis camuflados (limite %.2f, ui.yaml:11)" % [bioma, camada, f, LIMITE_FRACAO]
	return ""
