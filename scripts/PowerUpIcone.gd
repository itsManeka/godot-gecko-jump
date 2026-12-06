class_name PowerUpIcone
extends Node2D

# Icone de power-up sobre a plataforma: Node2D sem colisao, 32x32, centrado na origem. Desenha os mesmos comandos
# do HUD (PowerUpDesenho, fonte unica): o quadro corrente do clipe `idle` do item animado do tipo. O relogio e `tempo`
# (s, injetavel no teste) e so avanca em `_process`, que a arvore pausada nao chama; o quadro vem das `durations` do
# JSON (ms). O retangulo, a posicao do no e a coleta nao mudam. O clipe `warn` dos itens fica carregado e sem uso.

const LADO_PX: int = 32

var tipo: StringName = &""
var tamanho: Vector2 = Vector2(LADO_PX, LADO_PX)
# Tempo acumulado do `idle` (s), sempre dentro de [0, duracao total do clipe); 0 sem item animado
var tempo: float = 0.0

var _quadro_desenhado: int = -1


func _process(delta: float) -> void:
	avancar(delta)


func _draw() -> void:
	_quadro_desenhado = quadro_atual()
	draw_set_transform(retangulo_local().position)
	PowerUpDesenho.desenhar(self, comandos())


# Avanca o relogio do `idle` (em loop) e so redesenha quando o quadro muda
func avancar(delta: float) -> void:
	var total_s: float = _total_ms() / 1000.0
	if total_s <= 0.0:
		return
	tempo = fposmod(tempo + delta, total_s)
	if quadro_atual() != _quadro_desenhado:
		queue_redraw()


# Indice do quadro do `idle` no `tempo` atual (0 sem item animado)
func quadro_atual() -> int:
	var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(tipo)
	var ms: int = roundi(tempo * 1000.0)
	var acumulado: int = 0
	for i in duracoes.size():
		acumulado += duracoes[i]
		if ms < acumulado:
			return i
	return 0


# Comandos de desenho do tipo no quadro corrente, em coordenadas 32x32 do canto superior esquerdo (iguais aos do HUD)
func comandos() -> Array:
	return PowerUpDesenho.comandos(tipo, quadro_atual())


# Area ocupada pelo icone em coordenadas do no (centrada na origem)
func retangulo_local() -> Rect2:
	return Rect2(-tamanho / 2.0, tamanho)


func _total_ms() -> int:
	var total: int = 0
	for d in PowerUpDesenho.duracoes_ms(tipo):
		total += d
	return total
