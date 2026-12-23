class_name PowerUpIcone
extends Node2D

# Icone de power-up sobre a plataforma: Node2D sem colisao, 32x32, centrado na origem. Desenha os mesmos comandos
# do HUD (PowerUpDesenho, fonte unica): o quadro corrente do clipe do item animado do tipo. O relogio e `tempo`
# (s, injetavel no teste) e so avanca em `_process`, que a arvore pausada nao chama; o quadro vem das `durations` do
# JSON (ms). O retangulo, a posicao do no e a coleta nao mudam.
# Ciclo (f748 T3): nasce em `idle` (loop); `iniciar_spawn` toca o `spawn` uma vez e cai no `idle`; `iniciar_coleta`
# toca o `collect` uma vez e libera o no. O clipe `warn` dos itens fica carregado e sem uso.

# Emitido no fim do `collect`, antes do queue_free (a plataforma solta a referencia)
signal coleta_concluida

const LADO_PX: int = 32
const CLIPE_IDLE: StringName = &"idle"
const CLIPE_SPAWN: StringName = &"spawn"
const CLIPE_COLLECT: StringName = &"collect"
# Tolerancia da soma de duracoes em float
const EPS_S: float = 0.000001
# Folga (px) em volta da tela para o spawn comecar um pouco antes de o icone aparecer
const FOLGA_TELA_PX: float = 16.0

var tipo: StringName = &""
var tamanho: Vector2 = Vector2(LADO_PX, LADO_PX)
# Clipe corrente e tempo acumulado nele (s): em `idle` dentro de [0, duracao total); nos demais, ate o fim do clipe
var clipe: StringName = CLIPE_IDLE
var tempo: float = 0.0

var _quadro_desenhado: int = -1
# Spawn marcado para comecar so quando o icone entra na tela (o relogio do `_process` espera)
var _aguarda_tela: bool = false


func _process(delta: float) -> void:
	if _aguarda_tela:
		if not _na_tela():
			return
		_aguarda_tela = false
	avancar(delta)


func _draw() -> void:
	_quadro_desenhado = quadro_atual()
	draw_set_transform(retangulo_local().position)
	PowerUpDesenho.desenhar(self, comandos())


# Toca o `spawn` uma vez e entra em `idle`. Item sem o clipe: fica em `idle`. O relogio so corre com o icone na tela.
func iniciar_spawn() -> void:
	if _total_ms(CLIPE_SPAWN) <= 0:
		return
	clipe = CLIPE_SPAWN
	tempo = 0.0
	_aguarda_tela = true
	queue_redraw()


# Toca o `collect` uma vez e libera o no ao fim. Item sem o clipe: libera na hora. Nao reinicia um collect em curso.
func iniciar_coleta() -> void:
	if clipe == CLIPE_COLLECT:
		return
	if _total_ms(CLIPE_COLLECT) <= 0:
		_concluir_coleta()
		return
	clipe = CLIPE_COLLECT
	tempo = 0.0
	_aguarda_tela = false
	queue_redraw()


# Avanca o relogio do clipe corrente (idle em loop; spawn e collect uma vez) e so redesenha quando o quadro muda
func avancar(delta: float) -> void:
	# Modo idle parado (so smoke debug): o idle fica no quadro 0; spawn e collect avancam normalmente
	if Global.idle_parado and clipe == CLIPE_IDLE:
		return
	var total_s: float = _total_ms(clipe) / 1000.0
	if total_s <= 0.0:
		return
	if clipe == CLIPE_IDLE:
		tempo = fposmod(tempo + delta, total_s)
	else:
		tempo += delta
		if tempo + EPS_S >= total_s:
			_fim_do_clipe(maxf(tempo - total_s, 0.0))
			return
	if quadro_atual() != _quadro_desenhado:
		queue_redraw()


# Indice do quadro do clipe corrente no `tempo` atual (0 sem item animado)
func quadro_atual() -> int:
	var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(tipo, clipe)
	var ms: int = roundi(tempo * 1000.0)
	var acumulado: int = 0
	for i in duracoes.size():
		acumulado += duracoes[i]
		if ms < acumulado:
			return i
	return maxi(duracoes.size() - 1, 0) if clipe != CLIPE_IDLE else 0


# Comandos de desenho do tipo no quadro corrente, em coordenadas 32x32 do canto superior esquerdo (iguais aos do HUD)
func comandos() -> Array:
	return PowerUpDesenho.comandos(tipo, quadro_atual(), clipe)


# Area ocupada pelo icone em coordenadas do no (centrada na origem)
func retangulo_local() -> Rect2:
	return Rect2(-tamanho / 2.0, tamanho)


func _fim_do_clipe(resto: float) -> void:
	if clipe == CLIPE_COLLECT:
		_concluir_coleta()
		return
	clipe = CLIPE_IDLE
	var total_idle_s: float = _total_ms(CLIPE_IDLE) / 1000.0
	tempo = fposmod(resto, total_idle_s) if total_idle_s > 0.0 and not Global.idle_parado else 0.0
	queue_redraw()


func _concluir_coleta() -> void:
	coleta_concluida.emit()
	queue_free()


# Icone dentro da area visivel (com folga); fora de uma arvore ou sem viewport conta como visivel
func _na_tela() -> bool:
	if not is_inside_tree():
		return true
	var alvo: Rect2 = get_viewport_rect().grow(FOLGA_TELA_PX)
	return alvo.has_point(get_global_transform_with_canvas().origin)


func _total_ms(clipe_alvo: StringName) -> int:
	var total: int = 0
	for d in PowerUpDesenho.duracoes_ms(tipo, clipe_alvo):
		total += d
	return total
