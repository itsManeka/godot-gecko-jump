extends GutTest

# Overlay de pausa (PauseOverlay): layout do handoff 9.2 (valores literais da tabela, nao da formula do codigo),
# alvos de toque, foco por teclado/joypad, toque (soltar dentro aciona, fundo consumido) e a acao `pause`.
const ALTA := Vector2(360.0, 800.0)
const PEQUENA := Vector2(360.0, 640.0)

var _retomou: int = 0
var _abriu_opcoes: int = 0
var _saiu: int = 0
var _reiniciou: int = 0
var _click_original = null
var _tempo: Array = [0]


# Substituto de um AudioStreamPlayer: conta os play() do cue de clique (UiSfx.click)
class Espiao:
	extends Node
	var plays: int = 0

	func play(_from_position: float = 0.0) -> void:
		plays += 1


func before_each() -> void:
	_retomou = 0
	_abriu_opcoes = 0
	_saiu = 0
	_reiniciou = 0
	_click_original = UiSfx._click
	# Relogio que avanca 1 s por consulta: nenhum click do teste cai no cooldown do anterior
	_tempo = [0]
	UiSfx.relogio_ms = func() -> int:
		_tempo[0] += 1000
		return _tempo[0]
	UiSfx.resetar()


func after_each() -> void:
	UiSfx._click = _click_original
	UiSfx.relogio_ms = Callable()
	UiSfx.resetar()


func _espiao_click() -> Espiao:
	var espiao := Espiao.new()
	add_child_autofree(espiao)
	UiSfx._click = espiao
	return espiao


# f665 T2: overlay com Sair e Reiniciar injetados como a Stage faz (Reiniciar nasce oculto)
func _novo_com(sair: bool, reiniciar: bool, tamanho: Vector2, safe: Rect2 = Rect2()) -> PauseOverlay:
	var o := _novo(tamanho, safe)
	o.reiniciar.connect(func() -> void: _reiniciou += 1)
	o.definir_permite_sair(sair)
	o.definir_permite_reiniciar(reiniciar)
	return o


func _novo(tamanho: Vector2, safe: Rect2 = Rect2()) -> PauseOverlay:
	var o := PauseOverlay.new()
	add_child_autofree(o)
	var area := safe if safe.size != Vector2.ZERO else Rect2(Vector2.ZERO, tamanho)
	o.aplicar_layout(tamanho, area)
	o.retomar.connect(func() -> void: _retomou += 1)
	o.opcoes.connect(func() -> void: _abriu_opcoes += 1)
	o.sair.connect(func() -> void: _saiu += 1)
	o.abrir()
	return o


# f527 T6: overlay no modo que permite saida pela pausa (a Stage injeta `regra.permite_sair_pela_pausa()` true)
func _novo_zen(tamanho: Vector2, safe: Rect2 = Rect2()) -> PauseOverlay:
	var o := _novo(tamanho, safe)
	o.definir_permite_sair(true)
	return o


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _toque(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = index
	return e


func test_c181_retangulos_batem_com_o_layout_do_pausa_yaml() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_continuar() == Rect2(56, 286, 248, 72), "360x640 (placa 236, y0 202): Continuar x[56,304] y[286,358]")
	assert_true(o.rect_opcoes() == Rect2(56, 374, 248, 52), "360x640: Opcoes x[56,304] y[374,426]")
	var alta := _novo(ALTA)
	assert_true(alta.rect_continuar() == Rect2(56, 366, 248, 72), "360x800 (y0 282): Continuar y[366,438]")
	assert_true(alta.rect_opcoes() == Rect2(56, 454, 248, 52), "360x800: Opcoes y[454,506]")
	var entalhe := _novo(PEQUENA, Rect2(0, 40, 360, 588))
	assert_true(entalhe.rect_continuar() == Rect2(56, 300, 248, 72), "s_top 40 / s_bottom 12 (y0 = 216): Continuar y[300,372]")
	assert_true(entalhe.rect_opcoes() == Rect2(56, 388, 248, 52), "s_top 40 / s_bottom 12 (y0 = 216): Opcoes y[388,440]")


# C832: PauseOverlay (placa de 236 px com 2 botoes) cabe em 640 e na safe area
func test_c832_bloco_de_236_cabe_em_640_e_na_safe_area() -> void:
	var tela := Rect2(0.0, 0.0, 360.0, 640.0)
	var o := _novo(PEQUENA)
	assert_true(tela.encloses(o.rect_continuar()), "Continuar dentro de 360x640")
	assert_true(tela.encloses(o.rect_opcoes()), "Opcoes dentro de 360x640")
	var safe := Rect2(0, 40, 360, 588)
	var entalhe := _novo(PEQUENA, safe)
	assert_true(safe.encloses(entalhe.rect_continuar()), "Continuar dentro da safe area")
	assert_true(safe.encloses(entalhe.rect_opcoes()), "Opcoes dentro da safe area")
	assert_eq(entalhe.rect_conteudo().size.y, 236.0, "altura da placa com 2 botoes = 236")
	assert_eq(entalhe.rect_conteudo().end.y - entalhe.rect_opcoes().end.y, 12.0, "12 de margem abaixo do ultimo botao (placa encolhida)")


func test_c182_alvos_de_48_px_e_16_px_entre_botoes() -> void:
	for tamanho in [PEQUENA, ALTA]:
		var o := _novo(tamanho)
		assert_gte(o.rect_continuar().size.y, 48.0, "Continuar com altura >= 48")
		assert_gte(o.rect_opcoes().size.y, 48.0, "Opcoes com altura >= 48")
		assert_true(o.rect_opcoes().position.y - o.rect_continuar().end.y == 16.0, "16 px entre Continuar e Opcoes")


func test_c183_foco_inicial_circula_e_accept_aciona_o_focado() -> void:
	var o := _novo(PEQUENA)
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "foco inicial em Continuar")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.OPCOES, "ui_down: Continuar -> Opcoes")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "ui_down em Opcoes volta a Continuar")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.OPCOES, "ui_up em Continuar vai a Opcoes")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "ui_up em Opcoes volta a Continuar")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_retomou, 1, "ui_accept em Continuar emite retomar")
	assert_eq(_abriu_opcoes, 0, "ui_accept em Continuar nao emite opcoes")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_abriu_opcoes, 1, "ui_accept em Opcoes emite opcoes")
	assert_eq(_retomou, 1, "ui_accept em Opcoes nao emite retomar")


func test_c184_toque_no_fundo_consumido_sem_retomar_e_soltar_dentro_aciona() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), true)), "toque no fundo e consumido")
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), false)), "soltar no fundo e consumido")
	assert_eq(_retomou, 0, "toque no fundo nao retoma")
	assert_eq(_abriu_opcoes, 0, "toque no fundo nao abre opcoes")
	var dentro := o.rect_continuar().get_center()
	o.tratar_evento(_toque(dentro, true))
	assert_eq(_retomou, 0, "pressionar dentro ainda nao aciona")
	o.tratar_evento(_toque(Vector2(5, 5), false))
	assert_eq(_retomou, 0, "soltar fora do botao nao aciona")
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(_retomou, 1, "soltar dentro de Continuar aciona")
	var op := o.rect_opcoes().get_center()
	o.tratar_evento(_toque(op, true))
	o.tratar_evento(_toque(op, false))
	assert_eq(_abriu_opcoes, 1, "soltar dentro de Opcoes emite opcoes")


func test_c185_acao_pause_com_overlay_aberto_emite_retomar() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.tratar_evento(_acao("pause")), "pause e consumida com o overlay aberto")
	assert_eq(_retomou, 1, "pause com overlay aberto emite retomar")
	o.fechar()
	assert_false(o.tratar_evento(_acao("pause")), "pause com overlay fechado nao e do overlay")
	assert_eq(_retomou, 1, "pause com overlay fechado nao emite retomar")


# f527 T6 (D5): com Sair a placa cresce de 236 para 316 px; Sair e destrutivo: vao de 28 px depois de Opcoes, no mesmo
# estilo 248x52 dos outros botoes, centrado igual (valores literais do pausa.yaml, nao da formula do codigo).
func test_f527_t6_layout_do_zen_tem_sair_248x52_na_placa_de_316() -> void:
	var o := _novo_zen(PEQUENA)
	assert_eq(o.rect_sair(), Rect2(56, 414, 248, 52), "360x640 (y0 162): Sair x[56,304] y[414,466]")
	assert_eq(o.rect_sair().position.y - o.rect_opcoes().end.y, 28.0, "28 px entre Opcoes e Sair (primeiro destrutivo)")
	assert_eq(o.rect_sair().size, o.rect_opcoes().size, "Sair no mesmo tamanho 248x52 de Opcoes")
	var alta := _novo_zen(ALTA)
	assert_eq(alta.rect_sair(), Rect2(56, 494, 248, 52), "360x800 (y0 242): Sair y[494,546]")
	var entalhe := _novo_zen(PEQUENA, Rect2(0, 40, 360, 588))
	assert_eq(entalhe.rect_sair(), Rect2(56, 428, 248, 52), "s_top 40 / s_bottom 12 (y0 = 176): Sair y[428,480]")
	assert_lt(entalhe.rect_sair().end.y, 628.0, "Sair dentro da safe area")
	assert_eq(entalhe.rect_conteudo().size.y, 316.0, "placa com Sair = 316")


# C736 [f527 T6]: teclado/gamepad percorre os 3 botoes na ordem Continuar, Opcoes, Sair (depois wrap de volta ao
# Continuar); ui_accept em Sair emite so `sair`; toque e clique arbitram como nos botoes atuais (pressionar nao
# aciona, soltar dentro aciona, soltar fora nao; mouse emulado e botao direito seguem fora do overlay).
func test_c736_teclado_percorre_continuar_opcoes_sair_e_toque_e_clique_arbitram_como_os_atuais() -> void:
	var o := _novo_zen(PEQUENA)
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "C736: foco inicial em Continuar")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.OPCOES, "C736: 1o ui_down: Continuar -> Opcoes")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.SAIR, "C736: 2o ui_down: Opcoes -> Sair (apos Opcoes)")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_saiu, 1, "C736: ui_accept em Sair emite sair")
	assert_eq(_retomou, 0, "C736: ui_accept em Sair nao emite retomar")
	assert_eq(_abriu_opcoes, 0, "C736: ui_accept em Sair nao emite opcoes")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "C736: 3o ui_down: Sair -> Continuar (wrap)")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.SAIR, "C736: ui_up volta no ciclo (Continuar -> Sair)")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.OPCOES, "C736: ui_up em Sair vai a Opcoes")
	o.tratar_evento(_acao("ui_down"))
	var dentro := o.rect_sair().get_center()
	o.tratar_evento(_toque(dentro, true))
	assert_eq(_saiu, 1, "C736: pressionar dentro de Sair ainda nao aciona")
	o.tratar_evento(_toque(Vector2(5, 5), false))
	assert_eq(_saiu, 1, "C736: soltar fora de Sair nao aciona")
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(_saiu, 2, "C736: soltar dentro de Sair aciona ao toque")
	o.tratar_evento(_clique(dentro, true))
	o.tratar_evento(_clique(dentro, false))
	assert_eq(_saiu, 3, "C736: clique de mouse dentro de Sair aciona")
	assert_false(o.tratar_evento(_clique(dentro, true, InputEvent.DEVICE_ID_EMULATION)), "C736: mouse emulado nao e do overlay")
	assert_false(o.tratar_evento(_clique(dentro, true, 0, MOUSE_BUTTON_RIGHT)), "C736: botao direito nao e do overlay")
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), true)), "C736: toque no fundo e consumido")


func test_permite_sair_voltando_a_false_com_foco_em_sair_devolve_o_foco_a_continuar() -> void:
	var o := _novo_zen(PEQUENA)
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.SAIR, "pre-condicao: foco em Sair")
	o.definir_permite_sair(false)
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "Sair oculto: o foco volta a Continuar")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_retomou, 1, "Enter aciona Continuar, o botao visivel")
	assert_eq(_saiu, 0, "Sair oculto nunca aciona")


# C737 [f527 T6]: com o Sair visivel, Continuar e Opcoes se comportam como hoje (`_acionar` do overlay:
# Continuar emite retomar, Opcoes emite opcoes, acao `pause` = Continuar); os testes do Classico (sem Sair)
# seguem verdes sem edicao.
func test_c737_com_o_sair_visivel_continuar_e_opcoes_comportam_se_como_hoje() -> void:
	var o := _novo_zen(PEQUENA)
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_retomou, 1, "C737: ui_accept em Continuar emite retomar como hoje")
	assert_eq(_saiu, 0, "C737: Continuar nao emite sair")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_abriu_opcoes, 1, "C737: ui_accept em Opcoes emite opcoes como hoje")
	assert_eq(_retomou, 1, "C737: Opcoes nao emite retomar")
	assert_true(o.tratar_evento(_acao("pause")), "C737: acao pause segue consumida com o overlay aberto")
	assert_eq(_retomou, 2, "C737: acao pause segue emitindo retomar (Esc/P = Continuar)")
	var c := o.rect_continuar().get_center()
	o.tratar_evento(_toque(c, true))
	o.tratar_evento(_toque(c, false))
	assert_eq(_retomou, 3, "C737: soltar dentro de Continuar retoma como hoje")
	var p := o.rect_opcoes().get_center()
	o.tratar_evento(_toque(p, true))
	o.tratar_evento(_toque(p, false))
	assert_eq(_abriu_opcoes, 2, "C737: soltar dentro de Opcoes abre opcoes como hoje")
	assert_eq(_saiu, 0, "C737: nenhum Sair acionado pelos botoes originais")


# f527 T6 (correcao 1): o Sair do Zen recarrega a cena e o overlay sai da arvore durante o `_input`; o viewport
# capturado antes de `tratar_evento` evita `set_input_as_handled` em null (SCRIPT ERROR do smoke `modo-zen`).
func test_f527_t6_input_em_sair_com_overlay_removido_da_arvore_nao_usa_viewport_nulo() -> void:
	var o := _novo_zen(PEQUENA)
	o.sair.connect(func() -> void: o.get_parent().remove_child(o))
	var dentro := o.rect_sair().get_center()
	o._input(_clique(dentro, true))
	o._input(_clique(dentro, false))
	assert_eq(_saiu, 1, "clique em Sair emitiu sair uma vez pelo _input")
	assert_false(o.is_inside_tree(), "overlay saiu da arvore durante o _input (simula o reload)")


func _clique(pos: Vector2, pressed: bool, device: int = 0, botao: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.pressed = pressed
	e.button_index = botao
	e.device = device
	return e


# Todo Control com estilo flat em override de tema (Panel sem override cai no tema padrao, que e flat)
func _achados_flat(raiz: Node) -> Array[String]:
	var achados: Array[String] = []
	var fila: Array[Node] = [raiz]
	while not fila.is_empty():
		var n: Node = fila.pop_back()
		fila.append_array(n.get_children())
		if not n is Control:
			continue
		var c := n as Control
		if c is Panel and not c.has_theme_stylebox_override("panel"):
			achados.append("%s sem override de panel" % c.name)
		for nome in ["panel", "normal", "pressed", "hover", "focus", "disabled"]:
			if c.has_theme_stylebox_override(nome) and c.get_theme_stylebox(nome) is StyleBoxFlat:
				achados.append("%s: %s" % [c.name, nome])
	return achados


# C1123: conteudo <= 248 (botao) e 296 (titulo) com a Jersey medida por get_string_size; fundo = veu do yaml
func test_c1123_conteudo_da_pausa_cabe_em_248_e_fundo_usa_o_veu() -> void:
	var o := _novo_zen(PEQUENA)
	assert_eq(o._fundo.color, UiHelpers.COR_VEU, "C1123: fundo usa COR_VEU (veu 0.7 do yaml)")
	var titulo := UiHelpers.FONTE.get_string_size(PauseOverlay.TEXTO_TITULO, HORIZONTAL_ALIGNMENT_LEFT, -1, PauseOverlay.TAMANHO_TITULO).x
	assert_lte(titulo, 296.0, "C1123: titulo cabe em 296")
	for b in [PauseOverlay.Botao.CONTINUAR, PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.SAIR]:
		var tamanho := PauseOverlay.TAMANHO_CONTINUAR if b == PauseOverlay.Botao.CONTINUAR else UiHelpers.TAMANHO_TEXTO
		var largura := UiHelpers.FONTE.get_string_size("> " + PauseOverlay.TEXTOS[b], HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
		assert_lte(largura, 248.0, "C1123: '> %s' cabe em 248" % PauseOverlay.TEXTOS[b])
		assert_lte((o._rects[b] as Rect2).size.x, 248.0, "C1123: botao %d com no maximo 248 de largura" % b)


func test_c1121b_painel_da_pausa_texturizado_envolve_o_bloco_com_as_margens_9_slice() -> void:
	for permite in [false, true]:
		var o := _novo(PEQUENA)
		o.definir_permite_sair(permite)
		var painel: Panel = o._painel
		var estilo := painel.get_theme_stylebox("panel") as StyleBoxTexture
		assert_not_null(estilo, "painel com StyleBoxTexture")
		assert_eq(estilo.texture, UiHelpers.kit().textura_peca("placa"), "textura do painel do kit (placa)")
		assert_eq(painel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "painel nao intercepta input")
		var ultimo := o.rect_sair() if permite else o.rect_opcoes()
		var altura := 316.0 if permite else 236.0
		assert_eq(o.rect_painel(), Rect2(32.0, (640.0 - altura) / 2.0, 296.0, altura), "painel = placa de 296 x %s centrada (sair=%s)" % [altura, permite])
		assert_eq(o.rect_painel().position.y + 16.0, o._titulo.position.y, "titulo a 16 do topo da placa (sair=%s)" % permite)
		assert_eq(o.rect_painel().end.y - ultimo.end.y, 12.0, "12 de margem abaixo do ultimo botao (sair=%s)" % permite)
		assert_eq(o.rect_continuar().position.x - o.rect_painel().position.x, 24.0, "24 de margem lateral dos botoes (sair=%s)" % permite)
		assert_true(Rect2(0.0, 0.0, 360.0, 640.0).encloses(o.rect_painel()), "painel dentro da tela")
		assert_eq(painel.get_parent(), o._raiz, "painel dentro da raiz do conteudo")
		assert_lt(o._fundo.get_index(), o._raiz.get_index(), "painel acima do fundo (a raiz do painel vem depois do veu)")
		assert_lt(painel.get_index(), o._titulo.get_index(), "painel atras do conteudo")


# C1124: PauseOverlay sem StyleBoxFlat (nos nem fonte), em repouso, com foco e pressionado
func test_c1124_pause_overlay_sem_style_box_flat() -> void:
	var o := _novo_zen(PEQUENA)
	assert_eq(_achados_flat(o), [] as Array[String], "C1124: nenhum flat em repouso")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_toque(o.rect_opcoes().get_center(), true))
	assert_eq(_achados_flat(o), [] as Array[String], "C1124: nenhum flat com foco e pressed")
	var fonte := FileAccess.get_file_as_string("res://scenes/PauseOverlay.gd")
	assert_false(fonte.contains("StyleBoxFlat"), "C1124: fonte sem StyleBoxFlat")
	assert_false(fonte.contains("UiHelpers.estilo("), "C1124: fonte sem UiHelpers.estilo flat")
	assert_false(fonte.contains("estilo_opcoes"), "C1124: fonte sem estilo_opcoes")


func test_clique_de_mouse_dentro_de_continuar_emite_retomar() -> void:
	var o := _novo(PEQUENA)
	var dentro := o.rect_continuar().get_center()
	assert_true(o.tratar_evento(_clique(dentro, true)), "pressionar dentro de Continuar e consumido")
	assert_eq(_retomou, 0, "pressionar dentro ainda nao aciona")
	assert_true(o.tratar_evento(_clique(dentro, false)), "soltar dentro e consumido")
	assert_eq(_retomou, 1, "clique de mouse dentro de Continuar emite retomar")


func test_clique_de_mouse_no_fundo_e_consumido_e_nao_retoma() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.tratar_evento(_clique(Vector2(5, 5), true)), "pressionar no fundo e consumido")
	assert_true(o.tratar_evento(_clique(Vector2(5, 5), false)), "soltar no fundo e consumido")
	assert_eq(_retomou, 0, "clique no fundo nao retoma")
	assert_eq(_abriu_opcoes, 0, "clique no fundo nao abre opcoes")


func test_clique_de_mouse_soltar_fora_nao_aciona() -> void:
	var o := _novo(PEQUENA)
	var dentro := o.rect_continuar().get_center()
	o.tratar_evento(_clique(dentro, true))
	assert_true(o.tratar_evento(_clique(Vector2(5, 5), false)), "soltar fora ainda e consumido pelo overlay")
	assert_eq(_retomou, 0, "pressionar dentro e soltar fora nao emite retomar")


func test_clique_de_mouse_emulado_nao_aciona_e_nao_e_consumido() -> void:
	var o := _novo(PEQUENA)
	var dentro := o.rect_continuar().get_center()
	assert_false(o.tratar_evento(_clique(dentro, true, InputEvent.DEVICE_ID_EMULATION)), "mouse emulado nao e do overlay")
	assert_false(o.tratar_evento(_clique(dentro, false, InputEvent.DEVICE_ID_EMULATION)), "soltar mouse emulado nao e do overlay")
	assert_eq(_retomou, 0, "mouse emulado a partir do toque nao emite retomar")


func _sem_sobreposicao(rects: Array[Rect2]) -> bool:
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				return false
	return true


# C1143 [f665 T2, f751 T4]: 4 botoes em 360x640 com insets: placa de 396 (16 + 56 + 12 + 72 + 16 + 52 + 28 + 52 + 16 + 52 + 24)
# centrada na safe area; ordem na tela do yaml: Continuar, Opcoes, Reiniciar, Sair
func test_c1143_quatro_botoes_bloco_de_396_dentro_da_safe_area_alvos_48_sem_sobreposicao() -> void:
	var safe := Rect2(0, 40, 360, 588)
	var o := _novo_com(true, true, PEQUENA, safe)
	assert_eq(o.rect_conteudo().size.y, 396.0, "C1143: bloco com 4 botoes = 396")
	assert_eq(o.rect_conteudo().position.y, 136.0, "C1143: bloco centrado na safe area (y0 = 40 + (588 - 396) / 2)")
	assert_eq(o.rect_continuar(), Rect2(56, 220, 248, 72), "C1143: Continuar (cta 248x72)")
	assert_eq(o.rect_opcoes(), Rect2(56, 308, 248, 52), "C1143: Opcoes logo abaixo de Continuar")
	assert_eq(o.rect_reiniciar(), Rect2(56, 388, 248, 52), "C1143: Reiniciar depois do vao de 28")
	assert_eq(o.rect_sair(), Rect2(56, 456, 248, 52), "C1143: Sair a 16 de Reiniciar")
	var rects: Array[Rect2] = [o.rect_continuar(), o.rect_reiniciar(), o.rect_opcoes(), o.rect_sair()]
	for r in rects:
		assert_true(safe.encloses(r), "C1143: botao dentro da safe area: %s" % r)
		assert_gte(r.size.x, 48.0, "C1143: alvo >= 48 de largura")
		assert_gte(r.size.y, 48.0, "C1143: alvo >= 48 de altura")
		assert_eq(r.size.x, 248.0, "C1143: alvo com 248 de largura")
	assert_true(_sem_sobreposicao(rects), "C1143: nenhum par de botoes se sobrepoe")
	assert_true(safe.encloses(o.rect_conteudo()), "C1143: bloco dentro da safe area")
	var sem_insets := _novo_com(true, true, PEQUENA)
	assert_eq(sem_insets.rect_conteudo(), Rect2(32, 122, 296, 396), "C1143: 360x640 sem insets: placa de 296x396 centrada")


# C1144 [f665 T2]: Diario (Reiniciar oculto, Sair visivel): placa de 316 e o foco nunca para em Reiniciar
func test_c1144_diario_bloco_de_316_e_foco_nunca_para_em_reiniciar() -> void:
	var o := _novo_com(true, false, PEQUENA)
	assert_eq(o.rect_conteudo().size.y, 316.0, "C1144: bloco com 3 botoes = 316")
	assert_eq(o.rect_reiniciar(), Rect2(), "C1144: Reiniciar sem retangulo")
	assert_eq(o.rect_opcoes(), Rect2(56, 334, 248, 52), "C1144: Opcoes sobe para o 2o slot")
	assert_eq(o.rect_sair(), Rect2(56, 414, 248, 52), "C1144: Sair no 3o slot (primeiro destrutivo: vao de 28)")
	var sequencia: Array[int] = [o.foco_atual()]
	for i in 3:
		o.tratar_evento(_acao("ui_down"))
		sequencia.append(o.foco_atual())
	var esperado: Array[int] = [PauseOverlay.Botao.CONTINUAR, PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.SAIR, PauseOverlay.Botao.CONTINUAR]
	assert_eq(str(sequencia), str(esperado), "C1144: ui_down Continuar -> Opcoes -> Sair -> Continuar")
	var volta: Array[int] = []
	for i in 3:
		o.tratar_evento(_acao("ui_up"))
		volta.append(o.foco_atual())
	var esperado_volta: Array[int] = [PauseOverlay.Botao.SAIR, PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.CONTINUAR]
	assert_eq(str(volta), str(esperado_volta), "C1144: ui_up percorre o mesmo ciclo ao contrario sem passar por Reiniciar")


# C1145 [f665 T2]: botao oculto nao emite nem toca o cue de clique, por toque/clique em qualquer ponto e por _acionar
func test_c1145_botao_oculto_nao_emite_e_nao_toca_click() -> void:
	var click := _espiao_click()
	var o := _novo_com(false, false, PEQUENA)
	watch_signals(o)
	assert_eq(o.rect_reiniciar(), Rect2(), "C1145: Reiniciar oculto sem retangulo")
	assert_eq(o.rect_sair(), Rect2(), "C1145: Sair oculto sem retangulo")
	# Reiniciar oculto na posicao que ocuparia com 4 botoes e em varredura da tela inteira
	var cheio := _novo_com(true, true, PEQUENA)
	var onde_ficaria := cheio.rect_reiniciar().get_center()
	o.tratar_evento(_toque(onde_ficaria, true))
	o.tratar_evento(_toque(onde_ficaria, false))
	o.tratar_evento(_clique(onde_ficaria, true))
	o.tratar_evento(_clique(onde_ficaria, false))
	o._acionar(PauseOverlay.Botao.REINICIAR)
	o._acionar(PauseOverlay.Botao.SAIR)
	for x in range(0, 360, 12):
		for y in range(0, 640, 12):
			var p := Vector2(x, y)
			o.tratar_evento(_toque(p, true, 3))
			o.tratar_evento(_toque(p, false, 3))
	assert_signal_not_emitted(o, "reiniciar", "C1145: Reiniciar oculto nunca emite")
	assert_signal_not_emitted(o, "sair", "C1145: Sair oculto nunca emite")
	assert_eq(_reiniciou, 0, "C1145: nenhum reiniciar chegou ao ouvinte")
	assert_eq(_saiu, 0, "C1145: nenhum sair chegou ao ouvinte")
	var plays_ocultos := click.plays
	o._acionar(PauseOverlay.Botao.REINICIAR)
	o._acionar(PauseOverlay.Botao.SAIR)
	assert_eq(click.plays, plays_ocultos, "C1145: _acionar de botao oculto nao toca UiSfx.click()")
	var solto := _novo_com(false, false, PEQUENA)
	var plays_antes := click.plays
	solto.tratar_evento(_toque(solto.rect_reiniciar().get_center(), true, 5))
	solto.tratar_evento(_toque(solto.rect_reiniciar().get_center(), false, 5))
	solto._acionar(PauseOverlay.Botao.REINICIAR)
	assert_eq(click.plays, plays_antes, "C1145: Reiniciar oculto nao toca o click")


# C1146 [f665 T2]: Reiniciar visivel emite 1x por toque, clique e ui_accept
func test_c1146_reiniciar_visivel_emite_por_toque_clique_e_accept() -> void:
	var click := _espiao_click()
	var o := _novo_com(true, true, PEQUENA)
	var centro := o.rect_reiniciar().get_center()
	o.tratar_evento(_toque(centro, true))
	assert_eq(_reiniciou, 0, "C1146: pressionar dentro ainda nao aciona")
	o.tratar_evento(_toque(centro, false))
	assert_eq(_reiniciou, 1, "C1146: toque solto dentro de Reiniciar emite 1x")
	assert_eq(click.plays, 1, "C1146: Reiniciar acionavel toca o click")
	o.tratar_evento(_clique(centro, true))
	o.tratar_evento(_clique(centro, false))
	assert_eq(_reiniciou, 2, "C1146: clique solto dentro de Reiniciar emite 1x")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.REINICIAR, "C1146: 2o ui_down de Continuar (Continuar, Opcoes, Reiniciar) vai a Reiniciar")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_reiniciou, 3, "C1146: ui_accept com foco em Reiniciar emite 1x")
	assert_eq(_retomou, 0, "C1146: Reiniciar nao emite retomar")
	assert_eq(_abriu_opcoes, 0, "C1146: Reiniciar nao emite opcoes")
	assert_eq(_saiu, 0, "C1146: Reiniciar nao emite sair")


# C1147 [f665 T2]: foco que cairia em botao oculto volta a Continuar
func test_c1147_foco_em_botao_que_fica_oculto_volta_a_continuar() -> void:
	var o := _novo_com(true, true, PEQUENA)
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), PauseOverlay.Botao.REINICIAR, "pre-condicao: foco em Reiniciar")
	o.definir_permite_reiniciar(false)
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "C1147: Reiniciar oculto: o foco volta a Continuar")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_retomou, 1, "C1147: ui_accept aciona Continuar")
	assert_eq(_reiniciou, 0, "C1147: Reiniciar oculto nunca aciona")


# C1148 [f665 T2]: sem a Stage injetar, o overlay tem os botoes de antes (Reiniciar nasce oculto)
func test_c1148_reiniciar_default_oculto_mantem_2_e_3_botoes() -> void:
	var o := _novo(PEQUENA)
	assert_false(o.permite_reiniciar, "C1148: Reiniciar nasce oculto")
	assert_eq(o.rect_conteudo().size.y, 236.0, "C1148: sem injecao o bloco segue com 2 botoes (236)")
	assert_eq(o.rect_reiniciar(), Rect2(), "C1148: sem retangulo de Reiniciar")
	o.definir_permite_sair(true)
	assert_eq(o.rect_conteudo().size.y, 316.0, "C1148: so com Sair o bloco e de 316")
	assert_false(o._rotulos[PauseOverlay.Botao.REINICIAR].visible, "C1148: rotulo de Reiniciar oculto")


# C1149 [f665 T2]: arrays indexados pelo enum Botao alinhados (REINICIAR entre CONTINUAR e OPCOES)
func test_c1149_arrays_indexados_pelo_enum_alinhados() -> void:
	var o := _novo_com(true, true, PEQUENA)
	var n := PauseOverlay.Botao.size()
	assert_eq(n, 4, "C1149: o enum tem 4 botoes")
	assert_eq(o._rects.size(), n, "C1149: _rects com o tamanho do enum")
	assert_eq(PauseOverlay.TEXTOS.size(), n, "C1149: TEXTOS com o tamanho do enum")
	assert_eq(o._paineis.size(), n, "C1149: _paineis com o tamanho do enum")
	assert_eq(o._rotulos.size(), n, "C1149: _rotulos com o tamanho do enum")
	assert_eq(o._molduras.size(), n, "C1149: _molduras com o tamanho do enum")
	assert_eq(PauseOverlay.Botao.CONTINUAR, 0, "C1149: CONTINUAR primeiro")
	assert_eq(PauseOverlay.Botao.REINICIAR, 1, "C1149: REINICIAR entre CONTINUAR e OPCOES")
	assert_eq(PauseOverlay.Botao.OPCOES, 2, "C1149: OPCOES depois de REINICIAR")
	var esperados: Array[String] = ["Continuar", "Reiniciar", "Opções", "Sair"]
	for b in n:
		assert_eq(PauseOverlay.TEXTOS[b], esperados[b], "C1149: texto do botao %d bate com o enum" % b)
		var com_foco: bool = o.foco_atual() == b
		assert_eq((o._rotulos[b] as Label).text, ("> " if com_foco else "") + esperados[b], "C1149: rotulo %d mostra o texto do botao" % b)


func test_clique_de_botao_direito_nao_aciona() -> void:
	var o := _novo(PEQUENA)
	var dentro := o.rect_continuar().get_center()
	assert_false(o.tratar_evento(_clique(dentro, true, 0, MOUSE_BUTTON_RIGHT)), "botao direito nao e do overlay")
	assert_false(o.tratar_evento(_clique(dentro, false, 0, MOUSE_BUTTON_RIGHT)), "soltar botao direito nao e do overlay")
	assert_eq(_retomou, 0, "botao direito nao emite retomar")


# C1610 [f751 T4]: veu #052018 a 0.7; placa 296 de largura que encolhe com os botoes ocultos (396 / 316 / 236)
func test_c1610_veu_070_052018_e_placa_296_com_396_316_236_conforme_os_botoes() -> void:
	var o := _novo_com(true, true, PEQUENA)
	var veu := Color.html("#052018")
	assert_true(is_equal_approx(o._fundo.color.r, veu.r) and is_equal_approx(o._fundo.color.g, veu.g) and is_equal_approx(o._fundo.color.b, veu.b), "C1610: veu na cor #052018")
	assert_almost_eq(o._fundo.color.a, 0.7, 0.001, "C1610: veu com opacidade 0.7")
	assert_eq(o.rect_painel().size, Vector2(296.0, 396.0), "C1610: placa 296x396 com 4 botoes")
	o.definir_permite_reiniciar(false)
	assert_eq(o.rect_painel().size, Vector2(296.0, 316.0), "C1610: placa 296x316 com 3 botoes (Reiniciar oculto)")
	o.definir_permite_reiniciar(true)
	o.definir_permite_sair(false)
	assert_eq(o.rect_painel().size, Vector2(296.0, 316.0), "C1610: placa 296x316 com 3 botoes (Sair oculto)")
	o.definir_permite_reiniciar(false)
	assert_eq(o.rect_painel().size, Vector2(296.0, 236.0), "C1610: placa 296x236 com 2 botoes")
	assert_eq(o._titulo.text, "Pausado", "C1610: titulo Pausado")


# C1611 [f751 T4]: Continuar 248x72 (cta) no topo; Opcoes/Reiniciar/Sair 248x52; vao 28 antes do primeiro destrutivo, 16 entre os demais
func test_c1611_continuar_cta_248x72_demais_248x52_vao_28_antes_do_destrutivo_e_16_entre_os_demais() -> void:
	var o := _novo_com(true, true, PEQUENA)
	assert_eq(o.rect_continuar().size, Vector2(248.0, 72.0), "C1611: Continuar 248x72")
	for r in [o.rect_opcoes(), o.rect_reiniciar(), o.rect_sair()]:
		assert_eq((r as Rect2).size, Vector2(248.0, 52.0), "C1611: botao 248x52")
	assert_lt(o.rect_continuar().position.y, o.rect_opcoes().position.y, "C1611: Continuar no topo")
	assert_eq(o.rect_opcoes().position.y - o.rect_continuar().end.y, 16.0, "C1611: 16 entre Continuar e Opcoes")
	assert_eq(o.rect_reiniciar().position.y - o.rect_opcoes().end.y, 28.0, "C1611: vao de 28 antes do primeiro destrutivo")
	assert_eq(o.rect_sair().position.y - o.rect_reiniciar().end.y, 16.0, "C1611: 16 entre os destrutivos")
	var cta := o._paineis[PauseOverlay.Botao.CONTINUAR].get_theme_stylebox("panel") as StyleBoxTexture
	assert_eq(cta.texture, UiHelpers.kit().textura_peca("cta", "normal"), "C1611: Continuar usa a peca cta")
	var botao := o._paineis[PauseOverlay.Botao.OPCOES].get_theme_stylebox("panel") as StyleBoxTexture
	assert_eq(botao.texture, UiHelpers.kit().textura_peca("botao", "normal"), "C1611: Opcoes usa a peca botao")
	for b in [PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.REINICIAR, PauseOverlay.Botao.SAIR]:
		var icone: TextureRect = o._icones[b]
		assert_not_null(icone.texture, "C1611: botao %d com icone do kit" % b)
	assert_eq(o._icones[PauseOverlay.Botao.OPCOES].texture, UiHelpers.kit().icone_texturas("engrenagem")[0], "C1611: Opcoes com a engrenagem")
	assert_eq(o._icones[PauseOverlay.Botao.REINICIAR].texture, UiHelpers.kit().icone_texturas("reiniciar")[0], "C1611: Reiniciar com o icone reiniciar")
	assert_eq(o._icones[PauseOverlay.Botao.SAIR].texture, UiHelpers.kit().icone_texturas("casa")[0], "C1611: Sair com a casa")
	o.definir_permite_reiniciar(false)
	assert_eq(o.rect_sair().position.y - o.rect_opcoes().end.y, 28.0, "C1611: com Reiniciar oculto, Sair e o primeiro destrutivo (28)")


# C1612 [f751 T4]: 4/3/2 botoes cabem na safe area em 360x640 e 360x800; alvos >= 48, margem lateral >= 8, espaco >= 8
func test_c1612_4_3_2_botoes_cabem_na_safe_area_em_360x640_e_360x800() -> void:
	var telas: Array[Vector2] = [PEQUENA, ALTA]
	var combos: Array = [[true, true], [true, false], [false, false]]
	for tela in telas:
		var safe := Rect2(0.0, 40.0, tela.x, tela.y - 52.0)
		for combo in combos:
			var o := _novo_com(combo[0], combo[1], tela, safe)
			var rects: Array[Rect2] = [o.rect_continuar(), o.rect_opcoes()]
			if combo[1]:
				rects.append(o.rect_reiniciar())
			if combo[0]:
				rects.append(o.rect_sair())
			assert_true(safe.encloses(o.rect_painel()), "C1612: placa dentro da safe area %s %s" % [tela, combo])
			for i in rects.size():
				var r := rects[i]
				assert_true(safe.encloses(r), "C1612: botao dentro da safe area %s %s" % [tela, r])
				assert_gte(r.size.y, 48.0, "C1612: altura >= 48")
				assert_gte(r.position.x, 8.0, "C1612: margem esquerda >= 8")
				assert_gte(tela.x - r.end.x, 8.0, "C1612: margem direita >= 8")
				if i > 0:
					assert_gte(r.position.y - rects[i - 1].end.y, 8.0, "C1612: espaco >= 8 entre botoes")


# C1613 [f751 T4]: rotulo em repouso com `rotulo_sobe`, apertado com `rotulo_desce` (UiHelpers.animar_pressao); a visibilidade
# e a acao seguem as do baseline (Reiniciar/Sair ocultos nao ganham rotulo visivel)
func test_c1613_rotulo_sobe_em_repouso_e_desce_apertado() -> void:
	var o := _novo_com(true, true, PEQUENA)
	var kit := UiHelpers.kit()
	assert_gt(kit.rotulo_sobe("botao"), 0, "C1613: o kit tem rotulo_sobe no botao")
	assert_gt(kit.rotulo_desce("botao"), 0, "C1613: o kit tem rotulo_desce no botao")
	assert_eq(o._rotulos[PauseOverlay.Botao.OPCOES].position.y, -float(kit.rotulo_sobe("botao")), "C1613: Opcoes em repouso sobe `rotulo_sobe`")
	assert_eq(o._rotulos[PauseOverlay.Botao.CONTINUAR].position.y, -float(kit.rotulo_sobe("cta")), "C1613: Continuar (cta) em repouso sobe `rotulo_sobe`")
	var centro := o.rect_opcoes().get_center()
	o.tratar_evento(_toque(centro, true))
	assert_eq(o._rotulos[PauseOverlay.Botao.OPCOES].position.y, float(kit.rotulo_desce("botao")), "C1613: apertado desce `rotulo_desce`")
	o.tratar_evento(_toque(centro, false))
	assert_eq(_abriu_opcoes, 1, "C1613: soltar dentro aciona Opcoes")
	await wait_process_frames(80)
	assert_eq(o._rotulos[PauseOverlay.Botao.OPCOES].position.y, -float(kit.rotulo_sobe("botao")), "C1613: soltar devolve o rotulo ao repouso")
	var cta := o.rect_continuar().get_center()
	o.tratar_evento(_toque(cta, true))
	assert_eq(o._rotulos[PauseOverlay.Botao.CONTINUAR].position.y, float(kit.rotulo_desce("cta")), "C1613: Continuar apertado desce `rotulo_desce` do cta")
	o.tratar_evento(_toque(Vector2(5.0, 5.0), false))
	var oculto := _novo_com(false, false, PEQUENA)
	assert_false(oculto._rotulos[PauseOverlay.Botao.SAIR].visible, "C1613: Sair oculto sem rotulo")
	assert_false(oculto._rotulos[PauseOverlay.Botao.REINICIAR].visible, "C1613: Reiniciar oculto sem rotulo")


func _foco_apos(o: PauseOverlay, acao: String) -> int:
	o.tratar_evento(_acao(acao))
	return o.foco_atual()


# f751 T4 corr1 (06 Sugestao 2): o foco por teclado segue a ordem da tela (ORDEM: Continuar, Opcoes, Reiniciar, Sair)
func test_foco_por_teclado_segue_a_ordem_da_tela_e_pula_os_ocultos() -> void:
	var o := _novo_com(true, true, PEQUENA)
	assert_eq(o.foco_atual(), PauseOverlay.Botao.CONTINUAR, "abre com o foco visivel no Continuar")
	assert_true(o._molduras[PauseOverlay.Botao.CONTINUAR].visible, "moldura de foco visivel no Continuar ao abrir")
	var descendo: Array[int] = []
	for i in 4:
		descendo.append(_foco_apos(o, "ui_down"))
	var esperado_descendo: Array[int] = [PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.REINICIAR, PauseOverlay.Botao.SAIR, PauseOverlay.Botao.CONTINUAR]
	assert_eq(str(descendo), str(esperado_descendo), "ui_down com 4 botoes: Opcoes, Reiniciar, Sair, Continuar (wrap)")
	var subindo: Array[int] = []
	for i in 4:
		subindo.append(_foco_apos(o, "ui_up"))
	var esperado_subindo: Array[int] = [PauseOverlay.Botao.SAIR, PauseOverlay.Botao.REINICIAR, PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.CONTINUAR]
	assert_eq(str(subindo), str(esperado_subindo), "ui_up com 4 botoes: Sair, Reiniciar, Opcoes, Continuar (wrap)")
	o.definir_permite_reiniciar(false)
	assert_eq(_foco_apos(o, "ui_down"), PauseOverlay.Botao.OPCOES, "Reiniciar oculto: Continuar -> Opcoes")
	assert_eq(_foco_apos(o, "ui_down"), PauseOverlay.Botao.SAIR, "Reiniciar oculto: ui_down pula Reiniciar (Opcoes -> Sair)")
	assert_eq(_foco_apos(o, "ui_up"), PauseOverlay.Botao.OPCOES, "Reiniciar oculto: ui_up pula Reiniciar (Sair -> Opcoes)")


# Posicao x do grupo icone + espaco + texto dentro do botao: [esquerda, direita]
func _extremos_do_grupo(o: PauseOverlay, b: int) -> Vector2:
	var icone: TextureRect = o._icones[b]
	var rotulo: Label = o._rotulos[b]
	var tamanho := PauseOverlay.TAMANHO_OPCOES
	var largura_texto := UiHelpers.FONTE.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var esquerda_texto := rotulo.position.x + (rotulo.size.x - largura_texto) / 2.0
	assert_gt(esquerda_texto, icone.position.x + icone.size.x, "o texto fica a direita do icone (b=%d)" % b)
	return Vector2(icone.position.x, esquerda_texto + largura_texto)


# f751 T4 corr1 (06 Aviso 5, D6): icone e texto agrupados e centrados no botao (centro do grupo = centro do botao, +-1 px),
# com e sem o marcador de foco
func test_icone_e_texto_da_pausa_agrupados_e_centrados_no_botao() -> void:
	var o := _novo_com(true, true, PEQUENA)
	for b in [PauseOverlay.Botao.OPCOES, PauseOverlay.Botao.REINICIAR, PauseOverlay.Botao.SAIR]:
		var extremos := _extremos_do_grupo(o, b)
		var centro_botao: float = (o._rects[b] as Rect2).size.x / 2.0
		assert_almost_eq((extremos.x + extremos.y) / 2.0, centro_botao, 1.0, "centro do grupo = centro do botao (b=%d, sem foco)" % b)
		assert_gt(extremos.x, 16.0, "icone fora da margem da borda: agrupado no centro, nao a esquerda (b=%d)" % b)
	o.tratar_evento(_acao("ui_down"))
	var com_foco := _extremos_do_grupo(o, PauseOverlay.Botao.OPCOES)
	assert_eq(o._rotulos[PauseOverlay.Botao.OPCOES].text, "> Opções", "pre-condicao: marcador de foco no rotulo")
	assert_almost_eq((com_foco.x + com_foco.y) / 2.0, (o._rects[PauseOverlay.Botao.OPCOES] as Rect2).size.x / 2.0, 1.0, "centro do grupo = centro do botao com o marcador de foco")
