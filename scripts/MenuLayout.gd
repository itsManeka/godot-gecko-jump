class_name MenuLayout
extends RefCounted
## Geometria do menu em 360x640 (direcao de arte 5.3), sem cena. Ordem de cima para baixo: Logo, Modo, Play, Opcoes,
## slot Ranking, slot Remover, card do placar (Last, Best). O Play e a ancora: fica centrado na altura util da safe area,
## sobe so ate o card caber com margem e nunca desce o Logo e o Modo para fora da safe area.
## `visible_size` e a area visivel e `safe` a safe area (coordenadas logicas). O slot Ranking (E5) e ocupado pelo RankingBotao;
## o slot Remover anuncios (E8) e so retangulo reservado: nenhum node o desenha ate o E8 ativar o botao no mesmo lugar.

## PNG do logo (export da esteira): a altura vem da textura real; so a largura e fixa (312).
const LOGO_PNG: String = "res://assets/ui/logo.png"
const LOGO_LARGURA: float = 312.0
## Distancia do topo da safe area ao logo (`telas/menu.yaml`: y=44 em 360x640); encolhe se o Modo nao deixar folga.
const LOGO_TOPO: float = 44.0
const PLAY_TAMANHO: Vector2 = Vector2(296.0, 72.0)
const PLAY_TAMANHO_ESTENDIDO: Vector2 = Vector2(296.0, 72.0)
const MODO_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const FAIXA_TAMANHO: Vector2 = Vector2(296.0, 84.0)
const LINHA_LARGURA: float = 280.0
const OPCOES_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const RANKING_TAMANHO: Vector2 = Vector2(296.0, 52.0)
const REMOVER_TAMANHO: Vector2 = Vector2(296.0, 52.0)

# y dos blocos relativo ao topo do Play (a ancora do menu)
const Y_MODO: float = -64.0
const Y_OPCOES: float = 84.0
const Y_RANKING: float = 148.0
# y do card e do slot Remover (E8) relativo ao FIM da safe area (`base`): card 296x84 em base-168 (P1 da f751); o slot
# reservado fica abaixo do card, com 24 de margem inferior (so retangulo, nenhum node o desenha ate o E8 ativar).
const Y_FAIXA: float = -168.0
const Y_REMOVER: float = -76.0
# As linhas Last/Best (estilo `placa` do kit, sem contorno) ocupam `passo_linhas()` cada uma (altura de linha da fonte do
# estilo, 27 px) e as duas ficam centradas na altura do card (84): ver `y_last`.

# Folga entre blocos e espaco reservado acima/abaixo do Play
const FOLGA: float = 12.0
# Do topo da safe area ao topo do Play: Logo (96) + folga + Modo (52) + folga
const PLAY_TOPO_MINIMO: float = 172.0
# Do topo do Play ao fim da safe area: 380 = 640 - 260 (o y do Play em `telas/menu.yaml`). Com o Play em 260 o Ranking
# termina em 460 e o card (base-168 = 472) fica 12 abaixo dele.
const PLAY_ESPACO_ABAIXO: float = 380.0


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


## Altura real do `logo.png` (a arte final pode mudar de altura sem tocar neste arquivo).
static func logo_tamanho() -> Vector2:
	var tex := load(LOGO_PNG) as Texture2D
	return Vector2(LOGO_LARGURA, float(tex.get_height()) if tex != null else 128.0)


## Logo: `LOGO_TOPO` abaixo do topo da safe area; se o Modo nao deixar a folga, sobe o que faltar (nunca acima do topo).
static func logo(visible_size: Vector2, safe: Rect2) -> Rect2:
	var s_top: float = safe.position.y
	var tamanho: Vector2 = logo_tamanho()
	var modo_top: float = play_top(visible_size, safe) + Y_MODO
	var sobra: float = modo_top - FOLGA - s_top - tamanho.y
	var y: float = s_top + clampf(sobra, 0.0, LOGO_TOPO)
	return Rect2(Vector2(origem_x(visible_size, safe, tamanho.x), y), tamanho)


## Play: 296x72 no normal e no estado do Desafio diario ("Ja jogado hoje", desabilitado); `estendido` so mantem a assinatura.
static func play(visible_size: Vector2, safe: Rect2, estendido: bool = false) -> Rect2:
	return _rect(visible_size, safe, PLAY_TAMANHO_ESTENDIDO if estendido else PLAY_TAMANHO, 0.0)


static func modo(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, MODO_TAMANHO, Y_MODO)


## Retangulo relativo ao fim da safe area (`base`): card do placar e slot Remover.
static func _rect_da_base(visible_size: Vector2, safe: Rect2, tamanho: Vector2, y_rel: float) -> Rect2:
	return Rect2(Vector2(origem_x(visible_size, safe, tamanho.x), safe.end.y + y_rel), tamanho)


static func faixa_placar(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect_da_base(visible_size, safe, FAIXA_TAMANHO, Y_FAIXA)


## Passo entre as linhas do card = altura de linha do estilo `placa` do kit (fonte e tamanho do `ui.json`; 27 px).
static func passo_linhas() -> float:
	var ls: LabelSettings = UiHelpers.kit().label_settings("placa")
	if ls == null or ls.font == null:
		return float(UiHelpers.FONTE_NATIVO)
	return float(ls.font.get_height(ls.font_size))


## y da 1a linha relativo ao topo do card: as 2 linhas (2 passos) centradas na altura do card.
static func y_last() -> float:
	return floorf((FAIXA_TAMANHO.y - 2.0 * passo_linhas()) / 2.0)


## Linha Last (filha do card): 280 x passo, centrada na largura util como o card.
static func last(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect_da_base(visible_size, safe, Vector2(LINHA_LARGURA, passo_linhas()), Y_FAIXA + y_last())


## Linha Best (filha do card): 280 x passo, 1 passo abaixo do Last; no Zen fica oculta e o card nao se move.
static func best(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect_da_base(visible_size, safe, Vector2(LINHA_LARGURA, passo_linhas()), Y_FAIXA + y_last() + passo_linhas())


static func opcoes(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, OPCOES_TAMANHO, Y_OPCOES)


## Slot do Ranking (E5): retangulo do RankingBotao.
static func slot_ranking(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect(visible_size, safe, RANKING_TAMANHO, Y_RANKING)


## Slot reservado de Remover anuncios (E8): sem node ate o E8.
static func slot_remover(visible_size: Vector2, safe: Rect2) -> Rect2:
	return _rect_da_base(visible_size, safe, REMOVER_TAMANHO, Y_REMOVER)
