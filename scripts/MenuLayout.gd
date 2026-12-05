class_name MenuLayout
extends RefCounted
## Geometria do menu em 360x640 (direcao de arte 5.3), sem cena. Ordem de cima para baixo: Logo, Modo, Play, Opcoes,
## slot Ranking, slot Remover, card do placar (Last, Best). O Play e a ancora: fica centrado na altura util da safe area,
## sobe so ate o card caber com margem e nunca desce o Logo e o Modo para fora da safe area.
## `visible_size` e a area visivel e `safe` a safe area (coordenadas logicas). O slot Ranking (E5) e ocupado pelo RankingBotao;
## o slot Remover anuncios (E8) e so retangulo reservado: nenhum node o desenha ate o E8 ativar o botao no mesmo lugar.

const LOGO_TAMANHO: Vector2 = Vector2(312.0, 128.0)
const PLAY_TAMANHO: Vector2 = Vector2(296.0, 72.0)
const PLAY_TAMANHO_ESTENDIDO: Vector2 = Vector2(296.0, 72.0)
const MODO_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const FAIXA_TAMANHO: Vector2 = Vector2(328.0, 84.0)
const LINHA_TAMANHO: Vector2 = Vector2(312.0, 34.0)
const OPCOES_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const RANKING_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const REMOVER_TAMANHO: Vector2 = Vector2(296.0, 52.0)

# y de cada bloco relativo ao topo do Play (a ancora do menu)
const Y_MODO: float = -64.0
const Y_OPCOES: float = 84.0
const Y_RANKING: float = 148.0
const Y_REMOVER: float = 212.0
const Y_FAIXA: float = 276.0
const Y_LAST: float = 282.0
const Y_BEST: float = 320.0

# Folga entre blocos e espaco reservado acima/abaixo do Play
const FOLGA: float = 12.0
# Do topo da safe area ao topo do Play: Logo (96) + folga + Modo (52) + folga
const PLAY_TOPO_MINIMO: float = 172.0
# Do topo do Play ao fim da safe area: 288 ate o fim do card + 72 do Play + 8 de margem inferior
const PLAY_ESPACO_ABAIXO: float = 368.0


## Topo do Play: max(s_top + 172, min(s_top + floor((U - 72) / 2), safe_bottom - 368)), U = altura util da safe area.
static func play_top(_visible_size: Vector2, safe: Rect2) -> float:
	var s_top: float = safe.position.y
	var u: float = safe.end.y - s_top
	var centrado: float = s_top + floorf((u - PLAY_TAMANHO.y) / 2.0)
	return maxf(s_top + PLAY_TOPO_MINIMO, minf(centrado, safe.end.y - PLAY_ESPACO_ABAIXO))


## x de um elemento de largura `w`: s_left + floor((W_util - w) / 2), W_util = largura util da safe area.
static func origem_x(visible_size: Vector2, safe: Rect2, w: float) -> float:
	var s_left: float = safe.position.x
	var s_right: float = visible_size.x - safe.end.x
	var w_util: float = visible_size.x - s_left - s_right
	return s_left + floorf((w_util - w) / 2.0)


static func _rect(visible_size: Vector2, safe: Rect2, tamanho: Vector2, y_rel: float) -> Rect2:
	return Rect2(Vector2(origem_x(visible_size, safe, tamanho.x), play_top(visible_size, safe) + y_rel), tamanho)


## Logo: centrado no espaco entre o topo da safe area e o Modo (com a folga).
static func logo(visible_size: Vector2, safe: Rect2) -> Rect2:
	var s_top: float = safe.position.y
	var modo_top: float = play_top(visible_size, safe) + Y_MODO
	var y: float = s_top + floorf((modo_top - FOLGA - s_top - LOGO_TAMANHO.y) / 2.0)
	return Rect2(Vector2(origem_x(visible_size, safe, LOGO_TAMANHO.x), y), LOGO_TAMANHO)


## Play: 296x72 no normal e no estado do Desafio diario ("Ja jogado hoje", desabilitado); `estendido` so mantem a assinatura.
static func play(visible_size: Vector2, safe: Rect2, estendido: bool = false) -> Rect2:
	return _rect(visible_size, safe, PLAY_TAMANHO_ESTENDIDO if estendido else PLAY_TAMANHO, 0.0)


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


## Slot do Ranking (E5): retangulo do RankingBotao.
static func slot_ranking(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, RANKING_TAMANHO, Y_RANKING)


## Slot reservado de Remover anuncios (E8): sem node ate o E8.
static func slot_remover(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, REMOVER_TAMANHO, Y_REMOVER)
