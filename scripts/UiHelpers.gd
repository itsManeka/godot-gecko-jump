class_name UiHelpers
extends RefCounted
## Helpers de UI compartilhados pelas telas de toque/menu (sem cena): estilo de caixa, label e a chave do mouse.
## Refactor puro: o desenho e identico ao das copias que existiam em OptionsScreen, OpcoesBotao, PauseOverlay e TouchHint.

# Chave do mouse no dicionario de toques (dedos do toque sao indices pequenos)
const DEDO_MOUSE: int = 1000

const FONTE: Font = preload("res://fonts/Jersey15-Regular.ttf")
const COR_TEXTO: Color = Color(1.0, 1.0, 1.0, 1.0)
const COR_CONTORNO: Color = Color(0.0, 0.0, 0.0, 1.0)
## Rotulo de todo botao com pele do kit (`estilo_botao`/`estilo_cta`): ink_contorno #052018 sobre o corpo claro (~9:1).
const COR_ROTULO_BOTAO: Color = Color8(0x05, 0x20, 0x18)
## Contorno do rotulo de botao: nenhum. O contorno preto borra o rotulo escuro sobre o corpo texturizado;
## texto claro sobre fundo escuro (placar, titulos de overlay) segue com contorno.
const CONTORNO_ROTULO_BOTAO: int = 0
const RAIO_BOTAO: int = 8
## Fundo translucido compartilhado: overlay de pausa, faixa do placar e faixa da dica de toque.
const COR_FUNDO_OVERLAY: Color = Color(0.0, 0.0, 0.0, 0.6)

## Fundo das telas de pausa e opcoes: ink_contorno #052018 a 70% (direcao de arte 5.2). COR_FUNDO_OVERLAY nao muda.
const COR_FUNDO_TELA: Color = Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.7)

## Kit de UI em pixel art (assets/ui): tamanho dos slots de cada peca, em px logicos.
const LOGO_TAMANHO: Vector2i = Vector2i(312, 96)
const BOTAO_TAMANHO: Vector2i = Vector2i(296, 52)
const CTA_TAMANHO: Vector2i = Vector2i(296, 72)
const TRILHO_TAMANHO: Vector2i = Vector2i(296, 12)
const CURSOR_TAMANHO: Vector2i = Vector2i(24, 32)
const CURSOR_ARRASTANDO_TAMANHO: Vector2i = Vector2i(28, 40)
const PAUSA_TAMANHO: Vector2i = Vector2i(48, 48)
const PAUSA_GLIFO_TAMANHO: Vector2i = Vector2i(20, 24)
const ICONE_TAMANHO: Vector2i = Vector2i(24, 24)
## Folga da moldura de foco (300x56 / 300x76) alem do botao/CTA.
const FOCO_FOLGA: int = 2

## Painel das telas de pausa e opcoes: distancia do conteudo a borda desenhada (a borda tem 1 px), igual nos dois lados
## (esquerda, direita), e acima/abaixo do bloco.
const PAINEL_MARGENS_H: Vector2 = Vector2(24.0, 24.0)
const PAINEL_TOPO: float = 16.0
const PAINEL_BASE: float = 18.0
const PAINEL_BORDA: float = 1.0

## Estados das pecas com 4 texturas (botao e CTA).
const ESTADOS_BOTAO: Array[String] = ["normal", "pressed", "disabled", "focus"]

const TEX_BOTAO: Dictionary = {
	"normal": preload("res://assets/ui/botao-normal.png"),
	"pressed": preload("res://assets/ui/botao-pressed.png"),
	"disabled": preload("res://assets/ui/botao-disabled.png"),
	"focus": preload("res://assets/ui/botao-focus.png"),
}
const TEX_CTA: Dictionary = {
	"normal": preload("res://assets/ui/cta-normal.png"),
	"pressed": preload("res://assets/ui/cta-pressed.png"),
	"disabled": preload("res://assets/ui/cta-disabled.png"),
	"focus": preload("res://assets/ui/cta-focus.png"),
}
const TEX_PAINEL: Texture2D = preload("res://assets/ui/painel.png")
const TEX_TRILHO: Texture2D = preload("res://assets/ui/slider-trilho.png")
const TEX_PREENCHIMENTO: Texture2D = preload("res://assets/ui/slider-preenchimento.png")
const TEX_CURSOR: Texture2D = preload("res://assets/ui/slider-cursor.png")
const TEX_CURSOR_ARRASTANDO: Texture2D = preload("res://assets/ui/slider-cursor-arrastando.png")
const TEX_PAUSA: Dictionary = {
	"normal": preload("res://assets/ui/pausa-normal.png"),
	"pressed": preload("res://assets/ui/pausa-pressed.png"),
}

## Tamanho nativo da Jersey 15 em px (`fontes.pixel.nativo` do `assets/ui/kit/ui.json`); a UI usa so multiplos inteiros
## dele. Os valores abaixo sao constantes porque as cenas os usam em `const`; `test_ui_tamanhos` os confere contra o
## `UiKit` (escala x nativo de cada estilo), e e o JSON que manda.
const FONTE_NATIVO: int = 27
## Escalas inteiras do nativo no `ui.json`: 1x (texto), 2x (titulo, CTA), 3x (`numero_placa`).
const TAMANHOS_UI: Array[int] = [27, 54, 81]
## Papeis da escala: titulo e botao grande = 2x o nativo (estilos `titulo`/`rotulo_cta`), texto e botoes de menu = 1x.
const TAMANHO_TITULO: int = 54
const TAMANHO_BOTAO: int = 54
const TAMANHO_TEXTO: int = 27


## Caixa com fundo, borda e raio explicitos.
static func estilo(fundo: Color, borda: int, cor_borda: Color, raio: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.set_border_width_all(borda)
	s.border_color = cor_borda
	s.set_corner_radius_all(raio)
	return s


## Caixa de Opcoes: raio 4 so no fundo do botao (com borda); trilha, cursor e moldura ficam retos.
static func estilo_opcoes(fundo: Color, borda: int, cor_borda: Color, cor_botao: Color) -> StyleBoxFlat:
	return estilo(fundo, borda, cor_borda, RAIO_BOTAO if borda > 0 and fundo == cor_botao else 0)


## StyleBoxTexture 9-slice (margens left/right/top/bottom); o filtro Nearest vem do default do projeto.
static func _caixa_textura(tex: Texture2D, e: int, d: int, c: int, b: int, expande: int = 0) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = e
	s.texture_margin_right = d
	s.texture_margin_top = c
	s.texture_margin_bottom = b
	if expande > 0:
		s.set_expand_margin_all(expande)
	return s


static func _estado_valido(estado: String) -> String:
	return estado if ESTADOS_BOTAO.has(estado) else "normal"


## Botao pilula (296x52, margens 32/32/26/26); `focus` e 300x56 e desenha 2 px alem do botao.
static func estilo_botao(estado: String = "normal") -> StyleBoxTexture:
	var e: String = _estado_valido(estado)
	return _caixa_textura(TEX_BOTAO[e], 32, 32, 26, 26, FOCO_FOLGA if e == "focus" else 0)


## CTA Play (296x72, margens 36/36/30/30); `focus` e 300x76.
static func estilo_cta(estado: String = "normal") -> StyleBoxTexture:
	var e: String = _estado_valido(estado)
	return _caixa_textura(TEX_CTA[e], 36, 36, 30, 30, FOCO_FOLGA if e == "focus" else 0)


## Painel 9-slice (margens de textura 27/16/16/18, miolo chapado). As margens de TEXTURA sao so a geometria dos cantos;
## a distancia do conteudo a borda desenhada (1 px) e `PAINEL_MARGENS_H` e `PAINEL_TOPO`/`PAINEL_BASE`.
static func estilo_painel() -> StyleBoxTexture:
	return _caixa_textura(TEX_PAINEL, 27, 16, 16, 18)


## Retangulo do painel que envolve um bloco de conteudo: margens iguais dos dois lados (fonte unica das telas).
static func rect_painel(conteudo: Rect2) -> Rect2:
	var topo_esq := conteudo.position - Vector2(PAINEL_MARGENS_H.x, PAINEL_TOPO)
	return Rect2(topo_esq, conteudo.size + Vector2(PAINEL_MARGENS_H.x + PAINEL_MARGENS_H.y, PAINEL_TOPO + PAINEL_BASE))


## Rotulo de botao do kit: Jersey 15, ink_contorno #052018 e sem contorno (`CONTORNO_ROTULO_BOTAO`).
static func novo_rotulo_botao(
	texto: String, tamanho: int, alinhamento: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> Label:
	var l := novo_label(texto, tamanho, CONTORNO_ROTULO_BOTAO, alinhamento)
	l.add_theme_color_override("font_color", COR_ROTULO_BOTAO)
	return l


## Trilho do slider (296x12, margens 6/6/0/0).
static func estilo_trilho() -> StyleBoxTexture:
	return _caixa_textura(TEX_TRILHO, 6, 6, 0, 0)


## Preenchimento do slider (mesmas margens do trilho).
static func estilo_preenchimento() -> StyleBoxTexture:
	return _caixa_textura(TEX_PREENCHIMENTO, 6, 6, 0, 0)


## Cursor do slider: 24x32, ou 28x40 enquanto arrasta; sem 9-slice.
static func estilo_cursor(arrastando: bool = false) -> StyleBoxTexture:
	return _caixa_textura(TEX_CURSOR_ARRASTANDO if arrastando else TEX_CURSOR, 0, 0, 0, 0)


## Base da pausa (48x48, circulo, sem 9-slice); o glifo e `assets/ui/pausa-glifo.png`.
static func estilo_pausa(pressed: bool = false) -> StyleBoxTexture:
	return _caixa_textura(TEX_PAUSA["pressed" if pressed else "normal"], 0, 0, 0, 0)


## Label de pixel art (fonte, cor e contorno do jogo), sem interceptar mouse nem foco.
static func novo_label(
	texto: String, tamanho: int, contorno: int, alinhamento: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER
) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.focus_mode = Control.FOCUS_NONE
	l.horizontal_alignment = alinhamento
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONTE)
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", COR_TEXTO)
	l.add_theme_color_override("font_outline_color", COR_CONTORNO)
	l.add_theme_constant_override("outline_size", contorno)
	return l
