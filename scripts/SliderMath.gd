class_name SliderMath
extends RefCounted

# Matematica pura do slider de volume da tela de Opcoes (handoff 10.2 e 10.3), sem cena.
# Valor inteiro de 0 a 100; a trilha vai de x = 48 a x = 312 (264 de largura; 48 + 264 + 48 = 360, `opcoes.yaml`). O puxador
# (24 de largura) recua meia largura (12 px) em cada ponta: com ele a coluna fica em x 36..324, a do texto e dos botoes.

const X_MIN: float = 48.0
const LARGURA_TRILHA: float = 264.0
const VALOR_MAX: int = 100
const PASSO: int = 5


# Posicao horizontal do dedo -> valor 0-100 (x limitado a [48, 312]).
static func valor_de_x(x: float) -> int:
	return roundi(clampf((x - X_MIN) / LARGURA_TRILHA, 0.0, 1.0) * VALOR_MAX)


# Centro do cursor para um valor 0-100.
static func x_do_valor(valor: int) -> float:
	return X_MIN + LARGURA_TRILHA * float(clampi(valor, 0, VALOR_MAX)) / VALOR_MAX


# Passo de teclado: direcao -1 ou +1, de 5 em 5, limitado a 0 e 100.
static func passo(valor: int, direcao: int) -> int:
	return clampi(valor + direcao * PASSO, 0, VALOR_MAX)


# Texto do valor: "mudo" em 0 e "N%" nos demais.
static func rotulo(valor: int) -> String:
	if valor <= 0:
		return "mudo"
	return "%d%%" % valor
