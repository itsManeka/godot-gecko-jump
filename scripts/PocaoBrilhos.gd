class_name PocaoBrilhos
extends RefCounted

# f774 T3: emissor dos brilhos em volta do gecko enquanto a pocao (Camaleao) esta ativa. Sem cena e sem RNG:
# cadencia constante (PERIODO_S) e posicoes por tabela fixa em indice ciclico. Os brilhos nascem no container
# `Efeitos` da Stage (nunca filhos do Player), seguem x e y do gecko (`EfeitoOneShot.seguir`) e ficam fora do
# teto LIMITE_VIVOS (`disparar_reservado`): o teto proprio e MAX_VIVOS, para o brilho nao comer a poeira do pouso.

const EFEITO := "brilho"
# Intervalo entre dois brilhos (s). O clipe dura 0,36 s: ~2 a 3 brilhos vivos por vez.
const PERIODO_S: float = 0.15
# Teto de brilhos de pocao vivos ao mesmo tempo.
const MAX_VIVOS: int = 4
# Folga para o acumulado de floats cair na fronteira exata do periodo (a mesma do ciclo de cor).
const FOLGA_PERIODO: float = PowerUpEfeitoVisual.FOLGA_PERIODO
# Posicoes (relativas ao centro do gecko) em que os brilhos nascem, em ordem ciclica.
const POSICOES: Array[Vector2] = [
	Vector2(-26.0, -24.0),
	Vector2(24.0, -30.0),
	Vector2(28.0, 8.0),
	Vector2(-24.0, 14.0),
	Vector2(2.0, -36.0),
	Vector2(-30.0, -4.0),
	Vector2(18.0, -14.0),
	Vector2(-10.0, 24.0),
]

var _acumulado: float = 0.0
var _indice: int = 0
var _vivos: Array[EfeitoOneShot] = []


## Avanca a cadencia por `delta` (pausa = delta 0: nao dispara). Com `ativo` falso zera a cadencia e nao dispara;
## os brilhos ja vivos terminam o clipe sozinhos. Alvo ou container invalido = nada.
func avancar(delta: float, ativo: bool, alvo: Node2D, container: Node) -> void:
	if not ativo:
		_acumulado = 0.0
		_indice = 0
		return
	if delta <= 0.0:
		return
	if alvo == null or not is_instance_valid(alvo) or alvo.is_queued_for_deletion() or container == null or not is_instance_valid(container):
		return
	_acumulado += delta
	while _acumulado >= PERIODO_S - FOLGA_PERIODO:
		_acumulado -= PERIODO_S
		if _contar_vivos() < MAX_VIVOS:
			_disparar(alvo, container)
	if _acumulado < 0.0:
		_acumulado = 0.0


## Brilhos de pocao ainda em curso (os ja marcados para liberar nao contam).
func vivos() -> int:
	return _contar_vivos()


func _contar_vivos() -> int:
	var restantes: Array[EfeitoOneShot] = []
	for efeito in _vivos:
		if is_instance_valid(efeito) and not efeito.is_queued_for_deletion():
			restantes.append(efeito)
	_vivos = restantes
	return _vivos.size()


func _disparar(alvo: Node2D, container: Node) -> void:
	var deslocamento: Vector2 = POSICOES[_indice % POSICOES.size()]
	var efeito := EfeitoOneShot.disparar_reservado(container, EFEITO, alvo.global_position + deslocamento)
	if efeito == null:
		return
	efeito.seguir(alvo, deslocamento)
	_vivos.append(efeito)
	_indice += 1
