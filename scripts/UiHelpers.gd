class_name UiHelpers
extends RefCounted
## Helpers de UI compartilhados pelas telas de toque/menu (sem cena): estilo de caixa, label e a chave do mouse.
## As pecas do kit (botao, cta, placa, trilho, cheio, puxador) e os estilos de texto vem do `UiKit` (le o `ui.json`).

# Chave do mouse no dicionario de toques (dedos do toque sao indices pequenos)
const DEDO_MOUSE: int = 1000

const FONTE: Font = preload("res://fonts/Jersey15-Regular.ttf")
const COR_TEXTO: Color = Color(1.0, 1.0, 1.0, 1.0)
const COR_CONTORNO: Color = Color(0.0, 0.0, 0.0, 1.0)
const RAIO_BOTAO: int = 8
## Veu dos seis overlays com `veu 0.7` no yaml da esteira (Apagar dados, Apelido, Derrota, Pausa, Opcoes, Privacidade): ink_contorno #052018 a 70%.
const COR_VEU: Color = Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.7)
## Faixa translucida preta, nao e veu: dica de toque, linha de destaque do ranking e fundo do tutorial.
const COR_FAIXA: Color = Color(0.0, 0.0, 0.0, 0.6)

## Fundo de tela cheia de Modos e Ranking: ink_contorno #052018 a 70%.
const COR_FUNDO_TELA: Color = Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.7)

## Kit de UI em pixel art (assets/ui): tamanho dos slots de cada peca, em px logicos.
const BOTAO_TAMANHO: Vector2i = Vector2i(296, 52)
const CTA_TAMANHO: Vector2i = Vector2i(296, 72)
const TRILHO_TAMANHO: Vector2i = Vector2i(296, 12)
const CURSOR_TAMANHO: Vector2i = Vector2i(24, 32)
const ICONE_TAMANHO: Vector2i = Vector2i(24, 24)
## Vao entre o icone e o texto no grupo icone + rotulo do botao.
const ICONE_VAO: float = 8.0

## Painel (`placa`, margens 14 no `ui.json`): distancia do conteudo a borda do painel. O conteudo fica a pelo menos as
## margens 14 da placa (2 px no eixo vertical e 10 px no horizontal alem delas), igual em cima e embaixo (sem assimetria).
const PAINEL_MARGENS_H: Vector2 = Vector2(24.0, 24.0)
const PAINEL_TOPO: float = 16.0
const PAINEL_BASE: float = 16.0
const PAINEL_BORDA: float = 1.0

## Estados das pecas do kit (`ui.json`: normal, apertado, desligado, foco). Estado fora dela cai em `normal`.
const ESTADOS_BOTAO: Array[String] = ["normal", "apertado", "desligado", "foco"]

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


## Kit do jogo (`UiKit.padrao()`, o `ui.json` embarcado).
static func kit() -> UiKit:
	return UiKit.padrao()


## Estado fora de `ESTADOS_BOTAO` vira `normal`.
static func _estado_valido(estado: String) -> String:
	return estado if ESTADOS_BOTAO.has(estado) else "normal"


## Botao do kit (peca `botao`, margens do `ui.json`); o PNG do `foco` tem o mesmo corpo dos demais (anel na folga).
static func estilo_botao(estado: String = "normal") -> StyleBoxTexture:
	return kit().estilo_peca("botao", _estado_valido(estado))


## CTA Play (peca `cta`, margens do `ui.json`).
static func estilo_cta(estado: String = "normal") -> StyleBoxTexture:
	return kit().estilo_peca("cta", _estado_valido(estado))


## Painel 9-slice (peca `placa`, margens 14). A distancia do conteudo a borda e `PAINEL_MARGENS_H`/`PAINEL_TOPO`/`PAINEL_BASE`.
static func estilo_painel() -> StyleBoxTexture:
	return kit().estilo_peca("placa")


## Campo de texto (peca `campo`); o texto dentro dele usa `cor_texto_campo`.
static func estilo_campo(estado: String = "normal") -> StyleBoxTexture:
	return kit().estilo_peca("campo", _estado_valido(estado))


## Linha de lista do kit (peca `linha`, 4 estados: `foco` = a linha do jogador no Ranking).
static func estilo_linha(estado: String = "normal") -> StyleBoxTexture:
	return kit().estilo_peca("linha", _estado_valido(estado))


## Aba do kit (peca `aba`; a ativa usa `foco`).
static func estilo_aba(estado: String = "normal") -> StyleBoxTexture:
	return kit().estilo_peca("aba", _estado_valido(estado))


## Cor do texto sobre a `placa` e o `campo` (estilo `placa` do `ui.json`).
static func cor_texto_campo() -> Color:
	return kit().label_settings("placa").font_color


## Quanto o rotulo desce com a peca no estado `apertado` (`rotulo_desce` do `ui.json`: 3 no botao, 4 no CTA); 0 nos demais.
static func deslocamento_rotulo(estado: String, peca: String = "botao") -> Vector2:
	if estado != "apertado":
		return Vector2.ZERO
	return Vector2(0.0, float(kit().rotulo_desce(peca)))


## Movimento do kit (f750 T6b): uma instancia so, lida do bloco `movimento` do `ui.json`.
static var _movimento: UiMovimento = null
const META_ESTADO: StringName = &"ui_estado_mov"
const META_SOLTA: StringName = &"ui_solta_mov"
const META_REPOUSO: StringName = &"ui_repouso_mov"


static func movimento() -> UiMovimento:
	if _movimento == null:
		_movimento = UiMovimento.new()
	return _movimento


## Ponto unico do `aperta`/`solta` (f750 T6b): leva `no` (rotulo do botao, icone da pausa, cursor `puxador`) ao estado.
## `apertado` desce `rotulo_desce` px na hora (`UiMovimento.aperta`); sair de `apertado` para `normal` passa `solta.passa`
## px acima e assenta em `repouso` (`UiMovimento.solta`); `desligado` e os demais nao animam (posicao = repouso).
## Chamavel a cada refresh: so o estado anterior (guardado no no) decide se ha transicao. Fora da arvore, ou com o
## kit sem movimento, a posicao final e aplicada direto. `repouso` = posicao do no em repouso (0,0 num rotulo).
static func animar_pressao(no: Control, estado: String, peca: String = "botao", repouso: Vector2 = Vector2.ZERO) -> void:
	if no == null:
		return
	var anterior: String = no.get_meta(META_ESTADO) if no.has_meta(META_ESTADO) else "normal"
	no.set_meta(META_ESTADO, estado)
	var mov := movimento()
	var desloc := deslocamento_rotulo(estado, peca)
	# `repouso` = origem do apertado (neutra); `parado` = onde o rotulo assenta fora do apertado (com `rotulo_sobe`, se o no
	# foi marcado por `repouso_com_sobe` e o chamador nao passou repouso proprio)
	var parado: Vector2 = repouso
	if repouso == Vector2.ZERO and no.has_meta(META_REPOUSO):
		parado = no.get_meta(META_REPOUSO)
	if estado == "apertado":
		_encerrar_solta(no)
		if anterior == "apertado":
			no.position = repouso + desloc
			return
		no.position = repouso
		if not mov.pronto() or mov.aperta(no, int(desloc.y)) == null:
			no.position = repouso + desloc
		return
	if anterior == "apertado" and estado == "normal":
		_encerrar_solta(no)
		no.position = Vector2(parado.x, no.position.y)
		var t: Tween = mov.solta(no, parado.y) if mov.pronto() else null
		if t == null:
			no.position = parado
		else:
			no.set_meta(META_SOLTA, t)
		return
	var em_curso := _tween_solta(no)
	if em_curso != null and em_curso.is_running():
		no.position = Vector2(parado.x, no.position.y)
		return
	no.position = parado


## Repouso com `rotulo_sobe` (f751 T2): marca o rotulo de um botao do kit para assentar `rotulo_sobe(peca)` px acima da
## posicao neutra fora do `apertado` (o `apertado` desce `rotulo_desce` a partir da neutra). So vale para quem chama
## `animar_pressao` sem `repouso` proprio; aplica ja a posicao de repouso.
static func repouso_com_sobe(no: Control, peca: String = "botao") -> void:
	if no == null:
		return
	var parado := Vector2(0.0, -float(kit().rotulo_sobe(peca)))
	no.set_meta(META_REPOUSO, parado)
	var estado: String = no.get_meta(META_ESTADO) if no.has_meta(META_ESTADO) else "normal"
	if estado != "apertado":
		no.position = parado


## Entrada/saida de tela (f751 T7): `raiz` = Control com todo o conteudo da tela (posicao de repouso (0,0)), `veu` = fundo que
## nao se desloca. Os tweens rodam em modo `ALWAYS` (a Pausa abre com a arvore pausada) e movem so posicao inteira/alfa.
## Devolve os tweens criados (vazio = sem movimento: a tela aparece/some direto). `raiz` ou `veu` nulos = vazio.
static func tela_entra(raiz: Control, veu: Control) -> Array[Tween]:
	var saida: Array[Tween] = []
	if raiz == null or veu == null:
		return saida
	tela_repouso(raiz, veu)
	var mov := movimento()
	if not mov.pronto():
		return saida
	var t := mov.entra_tela(raiz)
	if t != null:
		t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		saida.append(t)
	return saida


## Saida: o conteudo e o veu apagam em `sai_tela.ms` sem deslocar nada; o 1o tween devolvido e o que termina a saida.
static func tela_sai(raiz: Control, veu: Control) -> Array[Tween]:
	var saida: Array[Tween] = []
	if raiz == null or veu == null:
		return saida
	var mov := movimento()
	if not mov.pronto():
		return saida
	for no: Control in [raiz, veu]:
		var t := mov.sai_tela(no)
		if t != null:
			t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			saida.append(t)
	return saida


## Posicao de repouso da tela: conteudo em (0,0) e tudo opaco. Chamado antes de entrar e ao terminar/abortar a saida.
static func tela_repouso(raiz: Control, veu: Control) -> void:
	if raiz != null:
		raiz.position = Vector2.ZERO
		raiz.modulate.a = 1.0
	if veu != null:
		veu.modulate.a = 1.0


## Tween de `solta` ainda valido neste no, ou null.
static func _tween_solta(no: Control) -> Tween:
	if not no.has_meta(META_SOLTA):
		return null
	var t: Variant = no.get_meta(META_SOLTA)
	if t is Tween and (t as Tween).is_valid():
		return t as Tween
	return null


static func _encerrar_solta(no: Control) -> void:
	var antigo := _tween_solta(no)
	if antigo != null:
		antigo.kill()
	if no.has_meta(META_SOLTA):
		no.remove_meta(META_SOLTA)


## Retangulo do painel que envolve um bloco de conteudo: margens iguais dos dois lados (fonte unica das telas).
static func rect_painel(conteudo: Rect2) -> Rect2:
	var topo_esq := conteudo.position - Vector2(PAINEL_MARGENS_H.x, PAINEL_TOPO)
	return Rect2(topo_esq, conteudo.size + Vector2(PAINEL_MARGENS_H.x + PAINEL_MARGENS_H.y, PAINEL_TOPO + PAINEL_BASE))


## Rotulo de botao do kit: estilo `rotulo` (`#fffdf5` + sombra de 2 px `#3a1f10`) ou `rotulo_cta` (`estilo` explicito, ou
## deduzido quando `tamanho` e o do CTA); cor, sombra e contorno saem do `LabelSettings` do `ui.json`.
static func novo_rotulo_botao(
	texto: String,
	tamanho: int,
	alinhamento: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER,
	estilo_forcado: String = ""
) -> Label:
	var k := kit()
	var estilo := estilo_forcado
	if estilo == "":
		estilo = "rotulo_cta" if tamanho == k.tamanho_fonte("rotulo_cta") else "rotulo"
	var l := novo_label(texto, tamanho, 0, alinhamento)
	var ls := k.label_settings(estilo)
	ls.font_size = tamanho
	l.label_settings = ls
	l.add_theme_color_override("font_color", ls.font_color)
	return l


## Rotulo de texto sobre a placa (f752 T1): `estilo` = `placa`, `placa_esq`, `placa_sec`, `titulo_placa` ou `numero_placa`;
## tamanho, fonte e cor saem do `ui.json` (nenhuma cor no codigo). `placa_esq` (`alinha: esq`) alinha a esquerda quando o
## chamador nao pede outro alinhamento.
static func novo_label_placa(texto: String, estilo: String = "placa", alinhamento: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var k := kit()
	var al := alinhamento
	if al == HORIZONTAL_ALIGNMENT_CENTER and k.alinha(estilo) == "esq":
		al = HORIZONTAL_ALIGNMENT_LEFT
	var l := novo_label(texto, k.tamanho_fonte(estilo), 0, al)
	var ls := k.label_settings(estilo)
	l.label_settings = ls
	if ls != null:
		l.add_theme_color_override("font_color", ls.font_color)
	return l


## Cor do rotulo do estilo `estilo` do kit: a do estilo, ou `cor_desligado` do `ui.json` quando `desligado` (estilo sem
## `cor_desligado` mantem a cor normal).
static func cor_rotulo(estilo: String, desligado: bool) -> Color:
	var k := kit()
	if desligado:
		var cor: Variant = k.cor_desligado(estilo)
		if cor is Color:
			return cor
	return k.label_settings(estilo).font_color


## Icone do kit (nulo se `nome` vazio) como filho de `painel`: o icone de botao com rotulo (Opcoes, Ranking, Pausa).
## Tamanho = o do `ui.json`; sem PNG fica sem textura, sem crash.
static func novo_icone_botao(painel: Control, nome: String) -> TextureRect:
	if nome == "":
		return null
	var icone := TextureRect.new()
	var texturas := kit().icone_texturas(nome)
	icone.texture = texturas[0] if not texturas.is_empty() else null
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.focus_mode = Control.FOCUS_NONE
	icone.stretch_mode = TextureRect.STRETCH_KEEP
	var dados := kit().icone(nome)
	icone.size = Vector2(float(dados.get("largura", 0)), float(dados.get("altura", 0)))
	painel.add_child(icone)
	return icone


## Grupo icone + vao + texto centrado no botao (`botao` = tamanho dele). O rotulo fica alinhado ao centro numa caixa
## `icone + vao` mais larga que o botao (o centro do texto cai onde o grupo o pede, qualquer que seja o texto, com ou
## sem o marcador `> `); o icone vai a esquerda do texto. Devolve a posicao de repouso do icone (centrado na vertical e
## com o mesmo `rotulo_sobe` do rotulo). Sem icone so o rotulo ocupa o botao inteiro.
static func repouso_grupo_icone(rotulo: Label, icone: TextureRect, botao: Vector2, peca: String = "botao") -> Vector2:
	if icone == null:
		rotulo.size = botao
		return Vector2.ZERO
	var largura_grupo := icone.size.x + ICONE_VAO
	rotulo.size = Vector2(botao.x + largura_grupo, botao.y)
	var texto := rotulo.get_minimum_size().x
	var sobe := float(kit().rotulo_sobe(peca))
	return Vector2((botao.x - largura_grupo - texto) / 2.0, (botao.y - icone.size.y) / 2.0 - sobe)


## Leva o grupo icone + rotulo ao estado do botao: reposiciona (o texto pode ter mudado) e anima o icone junto do rotulo
## (`animar_pressao` do mesmo estado/peca). O rotulo e animado pelo chamador.
static func atualizar_grupo_icone(rotulo: Label, icone: TextureRect, botao: Vector2, estado: String, peca: String = "botao") -> void:
	var repouso := repouso_grupo_icone(rotulo, icone, botao, peca)
	if icone != null:
		icone.visible = true
		animar_pressao(icone, estado, peca, repouso)


## Trilho do slider (peca `trilho` 16x8, margens 6/6/3/3, esticada a 296x12).
static func estilo_trilho() -> StyleBoxTexture:
	return kit().estilo_peca("trilho")


## Preenchimento do slider (peca `cheio`, mesmas margens do trilho).
static func estilo_preenchimento() -> StyleBoxTexture:
	return kit().estilo_peca("cheio")


## Cursor do slider: icone `puxador` 24x32, sem 9-slice. Arrastando usa o mesmo icone; o `aperta` do movimento vem de `animar_pressao` (feito pela tela).
## `kit_usado` (default = `kit()`) deixa o teste injetar um kit sem o icone: sem PNG o estilo sai sem textura, sem crash.
static func estilo_cursor(_arrastando: bool = false, kit_usado: UiKit = null) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	var k := kit_usado if kit_usado != null else kit()
	var texturas := k.icone_texturas("puxador")
	s.texture = texturas[0] if not texturas.is_empty() else null
	return s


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
