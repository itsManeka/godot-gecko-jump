class_name PowerUpIcone
extends Node2D

# Icone de power-up sobre a plataforma: Node2D sem colisao, 32x32, centrado na origem. Desenha os mesmos comandos
# do HUD (PowerUpDesenho, fonte unica): o sprite colorido do tipo. So o desenho flutua (sobe e desce suave); o
# retangulo, a posicao do no e a coleta nao mudam. O relogio da flutuacao e `tempo` (injetavel no teste) e so avanca
# em `_process`, que a arvore pausada nao chama.

const TAMANHO_PX: int = 32
# Amplitude (px) e periodo (s) da flutuacao
const FLUTUACAO_AMPLITUDE: float = 2.0
const FLUTUACAO_PERIODO: float = 1.2

var tipo: StringName = &""
var tamanho: Vector2 = Vector2(TAMANHO_PX, TAMANHO_PX)
# Tempo acumulado da flutuacao (s), sempre dentro de [0, FLUTUACAO_PERIODO)
var tempo: float = 0.0

var _offset_desenhado: int = 0


func _process(delta: float) -> void:
	avancar(delta)


func _draw() -> void:
	_offset_desenhado = offset_vertical()
	draw_set_transform(retangulo_local().position + Vector2(0.0, float(_offset_desenhado)))
	PowerUpDesenho.desenhar(self, comandos())


# Avanca o relogio da flutuacao e so redesenha quando o offset inteiro muda
func avancar(delta: float) -> void:
	tempo = fposmod(tempo + delta, FLUTUACAO_PERIODO)
	if offset_vertical() != _offset_desenhado:
		queue_redraw()


# Offset vertical inteiro (px) do desenho no `tempo` atual
func offset_vertical() -> int:
	return offset_flutuacao(tempo)


# Funcao pura do tempo (s): seno de periodo FLUTUACAO_PERIODO, amplitude FLUTUACAO_AMPLITUDE, arredondado a inteiro
static func offset_flutuacao(t: float) -> int:
	return roundi(sin(TAU * t / FLUTUACAO_PERIODO) * FLUTUACAO_AMPLITUDE)


# Comandos de desenho do tipo, em coordenadas 32x32 do canto superior esquerdo (iguais aos do HUD)
func comandos() -> Array:
	return PowerUpDesenho.comandos(tipo)


# Area ocupada pelo icone em coordenadas do no (centrada na origem)
func retangulo_local() -> Rect2:
	return Rect2(-tamanho / 2.0, tamanho)
