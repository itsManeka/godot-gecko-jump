class_name MenuLayout
extends RefCounted
## Geometria do menu em 360x640 (direcao de arte 5.3), sem cena: um bloco unico centrado de H_BLOCO = 556 px na safe area.
## `visible_size` e a area visivel e `safe` a safe area (coordenadas logicas). Os slots Ranking (E5) e Remover anuncios (E8)
## sao so retangulos reservados: nenhum node os desenha ate o E5/E8 ativarem os botoes no mesmo lugar.

const H_BLOCO: float = 556.0

const LOGO_TAMANHO: Vector2 = Vector2(312.0, 96.0)
const PLAY_TAMANHO: Vector2 = Vector2(248.0, 72.0)
const PLAY_TAMANHO_ESTENDIDO: Vector2 = Vector2(296.0, 72.0)
const MODO_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const FAIXA_TAMANHO: Vector2 = Vector2(328.0, 84.0)
const LINHA_TAMANHO: Vector2 = Vector2(312.0, 34.0)
const OPCOES_TAMANHO: Vector2 = Vector2(264.0, 52.0)
const RANKING_TAMANHO: Vector2 = Vector2(264.0, 52.0)
const REMOVER_TAMANHO: Vector2 = Vector2(296.0, 52.0)

# y de cada bloco relativo ao topo do bloco unificado (y_rel da tabela)
const Y_LOGO: float = 0.0
const Y_PLAY: float = 116.0
const Y_MODO: float = 204.0
const Y_FAIXA: float = 272.0
const Y_LAST: float = 278.0
const Y_BEST: float = 316.0
const Y_OPCOES: float = 376.0
const Y_RANKING: float = 440.0
const Y_REMOVER: float = 504.0


## Origem vertical do bloco: y0 = max(s_top, floor(s_top + (U - 556) / 2)), U = altura util da safe area.
static func origem_y(visible_size: Vector2, safe: Rect2) -> float:
	var s_top: float = safe.position.y
	var s_bottom: float = visible_size.y - safe.end.y
	var u: float = visible_size.y - s_top - s_bottom
	return maxf(s_top, floorf(s_top + (u - H_BLOCO) / 2.0))


## x de um elemento de largura `w`: s_left + floor((W_util - w) / 2), W_util = largura util da safe area.
static func origem_x(visible_size: Vector2, safe: Rect2, w: float) -> float:
	var s_left: float = safe.position.x
	var s_right: float = visible_size.x - safe.end.x
	var w_util: float = visible_size.x - s_left - s_right
	return s_left + floorf((w_util - w) / 2.0)


static func _rect(visible_size: Vector2, safe: Rect2, tamanho: Vector2, y_rel: float) -> Rect2:
	return Rect2(
		Vector2(origem_x(visible_size, safe, tamanho.x), origem_y(visible_size, safe) + y_rel), tamanho
	)


static func logo(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, LOGO_TAMANHO, Y_LOGO)


## Play: 248x72, ou 296x72 no estado estendido do Desafio diario ("Ja jogado hoje", desabilitado).
static func play(visible_size: Vector2, safe: Rect2, estendido: bool = false) -> Rect2:
	return _rect(visible_size, safe, PLAY_TAMANHO_ESTENDIDO if estendido else PLAY_TAMANHO, Y_PLAY)


static func modo(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, MODO_TAMANHO, Y_MODO)


static func faixa_placar(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, FAIXA_TAMANHO, Y_FAIXA)


## Linha Last (filha do card): 312x34, centrada na largura util como o card.
static func last(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, LINHA_TAMANHO, Y_LAST)


## Linha Best (filha do card): 312x34; no Zen fica oculta e o card nao se move.
static func best(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, LINHA_TAMANHO, Y_BEST)


static func opcoes(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, OPCOES_TAMANHO, Y_OPCOES)


## Slot reservado do Ranking (E5): sem node ate o E5.
static func slot_ranking(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, RANKING_TAMANHO, Y_RANKING)


## Slot reservado de Remover anuncios (E8): sem node ate o E8.
static func slot_remover(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, REMOVER_TAMANHO, Y_REMOVER)
