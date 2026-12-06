extends GutTest

# f751 T7: movimento do ui.yaml ligado as telas. Pausa e Modos entram (`entra_tela`: conteudo sobe 16 px em 180 ms, veu
# aparece) e saem (`sai_tela`: 120 ms, sem deslocar); os Pontos fazem `pop` quando o numero muda; setas, OK e botao de pausa
# fazem `aperta`/`solta`. Valores vem do `ui.json` (via UiMovimento); o tempo e avancado por `custom_step` ou por quadros.

const STAGE := "res://scenes/Stage.tscn"
const FRAMES_ENTRADA: int = 140
const FRAMES_SAIDA: int = 100

var _stage: Node = null
var _retomou: int = 0


func before_each() -> void:
	_retomou = 0
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false


func _pausa() -> PauseOverlay:
	var o := PauseOverlay.new()
	add_child_autofree(o)
	o.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	o.retomar.connect(func() -> void: _retomou += 1)
	return o


func _modos() -> ModosScreen:
	var t := ModosScreen.new()
	add_child_autofree(t)
	t.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	return t


func _abrir_modos(t: ModosScreen) -> void:
	var lista := GameModes.lista(false)
	assert_true(t.abrir(lista[0], lista), "Modos abre com o jogo nao iniciado")


func _toque(dedo: int, pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = dedo
	e.pressed = pressionado
	e.position = pos
	return e


func _inteiro(y: float) -> bool:
	return is_equal_approx(y, roundf(y))


func test_c1620_entra_tela_na_pausa_e_em_modos_sobe_16_px_em_180_ms_e_termina_no_repouso() -> void:
	var mov := UiHelpers.movimento()
	assert_eq(mov.px("entra_tela", "px"), 16, "ui.json: entra_tela sobe 16 px")
	assert_eq(mov.ms("entra_tela", "ms"), 180, "ui.json: entra_tela dura 180 ms")
	var pausa := _pausa()
	assert_false(pausa.visible, "Pausa nasce fechada")
	pausa.abrir()
	assert_true(pausa.visible, "Pausa: veu e conteudo aparecem ao abrir")
	assert_true(pausa._fundo.visible, "Pausa: veu visivel")
	assert_eq(pausa._raiz.position.y, 16.0, "Pausa: o conteudo parte 16 px abaixo do repouso")
	assert_eq(pausa._raiz.position.x, 0.0, "Pausa: so o eixo y se move")
	assert_eq(pausa._fundo.position, Vector2.ZERO, "Pausa: o veu nao se desloca")
	assert_eq(pausa.rect_continuar(), Rect2(56.0, 286.0, 248.0, 72.0), "Pausa: o retangulo de toque fica no layout")
	await wait_process_frames(FRAMES_ENTRADA)
	assert_eq(pausa._raiz.position, Vector2.ZERO, "Pausa: termina na posicao de repouso")
	assert_eq(pausa._raiz.scale, Vector2.ONE, "Pausa: nenhum tween usa scale")
	var tela := _modos()
	assert_false(tela.visible, "Modos nasce fechada")
	_abrir_modos(tela)
	assert_true(tela.visible and tela._fundo.visible, "Modos: veu e conteudo aparecem ao abrir")
	assert_eq(tela._raiz.position.y, 16.0, "Modos: o conteudo parte 16 px abaixo do repouso")
	assert_eq(tela._fundo.position, Vector2.ZERO, "Modos: o veu nao se desloca")
	await wait_process_frames(FRAMES_ENTRADA)
	assert_eq(tela._raiz.position, Vector2.ZERO, "Modos: termina na posicao de repouso")
	assert_eq(tela._raiz.scale, Vector2.ONE, "Modos: nenhum tween usa scale")


func test_c1621_sai_tela_120_ms_sem_deslocar_e_reabrir_no_meio_do_tween_termina_no_repouso() -> void:
	assert_eq(UiHelpers.movimento().ms("sai_tela", "ms"), 120, "ui.json: sai_tela dura 120 ms")
	var telas: Array = [_pausa(), _modos()]
	for tela in telas:
		var nome: String = str(tela.get_script().get_global_name())
		_abrir_qualquer(tela)
		await wait_process_frames(FRAMES_ENTRADA)
		var raiz: Control = tela._raiz
		tela.fechar()
		assert_true(tela.visible, "%s: fica visivel durante os 120 ms da saida" % nome)
		assert_eq(raiz.position, Vector2.ZERO, "%s: a saida nao desloca o conteudo" % nome)
		var t: Tween = tela._tweens[0]
		t.pause()
		t.custom_step(0.06)
		assert_lt(raiz.modulate.a, 1.0, "%s: no meio da saida o conteudo ja apaga" % nome)
		assert_gt(raiz.modulate.a, 0.0, "%s: no meio da saida ainda nao apagou" % nome)
		assert_eq(raiz.position, Vector2.ZERO, "%s: meio da saida sem deslocamento" % nome)
		# Reabre no meio da saida: sem no deslocado nem apagado, e termina no repouso
		_abrir_qualquer(tela)
		assert_eq(raiz.modulate.a, 1.0, "%s: reabrir devolve a opacidade" % nome)
		assert_true(tela.visible, "%s: reabriu visivel" % nome)
		await wait_process_frames(FRAMES_ENTRADA)
		assert_eq(raiz.position, Vector2.ZERO, "%s: reaberta no meio da saida termina no repouso" % nome)
		assert_eq(raiz.modulate.a, 1.0, "%s: reaberta termina opaca" % nome)
		# Fecha no meio da entrada: a posicao volta ao repouso na hora e a saida termina sumindo a tela
		_abrir_qualquer(tela)
		var entrada: Tween = tela._tweens[0]
		entrada.pause()
		entrada.custom_step(0.05)
		assert_gt(raiz.position.y, 0.0, "%s: no meio da entrada o conteudo ainda esta deslocado" % nome)
		assert_lt(raiz.position.y, 16.0, "%s: no meio da entrada o conteudo ja subiu" % nome)
		tela.fechar()
		assert_eq(raiz.position, Vector2.ZERO, "%s: fechar no meio da entrada nao deixa o no deslocado" % nome)
		await wait_process_frames(FRAMES_SAIDA)
		assert_false(tela.visible, "%s: termina fechada" % nome)
		assert_eq(raiz.position, Vector2.ZERO, "%s: fechada na posicao de repouso" % nome)
		assert_eq(raiz.modulate.a, 1.0, "%s: fechada com a opacidade de repouso (proxima abertura nao nasce apagada)" % nome)
		# Fecha e reabre varias vezes seguidas: sempre termina no repouso
		for i in 3:
			_abrir_qualquer(tela)
			await wait_process_frames(10)
			tela.fechar()
			await wait_process_frames(5)
		_abrir_qualquer(tela)
		await wait_process_frames(FRAMES_ENTRADA)
		assert_eq(raiz.position, Vector2.ZERO, "%s: apos abrir e fechar em rajada termina no repouso" % nome)
		assert_eq(raiz.modulate.a, 1.0, "%s: apos a rajada termina opaca" % nome)


func _abrir_qualquer(tela: Variant) -> void:
	if tela is ModosScreen:
		_abrir_modos(tela as ModosScreen)
	else:
		(tela as PauseOverlay).abrir()


func _spawn_stage() -> void:
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	_stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))


func test_c1622_pop_ao_mudar_os_pontos_retorna_pontos_a_posicao_original_em_pixel_inteiro() -> void:
	_spawn_stage()
	var passos := UiHelpers.movimento().passos_pop()
	var repouso: Vector2 = _stage.pointslabel.position
	_stage.points = 5
	_stage.add_point()
	assert_eq(_stage.pointslabel.text, "6", "fixture: o ponto muda o numero")
	assert_eq(_stage.pointslabel.position.y, repouso.y + float(passos[0]), "o pop comeca no 1o passo do ui.json")
	var t: Tween = _stage._pop_pontos_tween
	assert_not_null(t, "mudar os pontos dispara o pop")
	t.pause()
	var inteiro := true
	for i in 40:
		t.custom_step(0.005)
		inteiro = inteiro and _inteiro(_stage.pointslabel.position.y)
	assert_true(inteiro, "pixel inteiro durante todo o pop")
	assert_eq(_stage.pointslabel.position, repouso, "o pop devolve Pontos a posicao original")
	assert_eq(_stage.pointslabel.scale, Vector2.ONE, "pop sem scale")
	# Rajada: o 2o pop em curso nao parte da posicao deslocada do 1o
	_stage.add_point()
	_stage.add_point()
	assert_eq(_stage.pointslabel.position.y, repouso.y + float(passos[0]), "pop seguinte parte do repouso, sem acumular deslocamento")
	_stage._pop_pontos_tween.pause()
	_stage._pop_pontos_tween.custom_step(1.0)
	assert_eq(_stage.pointslabel.position, repouso, "depois da rajada Pontos volta a posicao original")
	# Layout no meio do pop: o repouso e o do layout novo
	_stage.add_point()
	_stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_eq(_stage.pointslabel.position, repouso, "apply_layout no meio do pop encerra o pop no repouso")
	# Mesmo numero (texto igual): nao ha pop
	_stage.pointslabel.text = str(_stage.points + 1)
	_stage.add_point()
	assert_eq(_stage.pointslabel.position, repouso, "numero igual ao exibido nao faz pop")


func test_c1623_pausa_com_arvore_pausada_roda_o_tween_em_modo_always_e_conclui() -> void:
	var o := _pausa()
	assert_eq(o.process_mode, Node.PROCESS_MODE_ALWAYS, "Pausa e ALWAYS")
	get_tree().paused = true
	o.abrir()
	assert_eq(o._raiz.position.y, 16.0, "abriu deslocada com a arvore pausada")
	assert_true(o._tweens[0].is_running(), "o tween de entrada roda com a arvore pausada")
	var quadros := 0
	while o._raiz.position.y != 0.0 and quadros < 600:
		await get_tree().process_frame
		quadros += 1
	assert_eq(o._raiz.position, Vector2.ZERO, "com a arvore pausada a animacao conclui no repouso")
	assert_lt(quadros, 600, "a animacao nao congelou")
	var vistas := 0
	o.fechar()
	while o.visible and vistas < 600:
		await get_tree().process_frame
		vistas += 1
	assert_false(o.visible, "a saida tambem conclui com a arvore pausada")
	assert_lt(vistas, 600, "a saida nao congelou")


func test_c1624_consumo_de_toque_da_pausa_e_de_modos_continua_ativo_durante_o_tween() -> void:
	var o := _pausa()
	o.abrir()
	assert_true(o._tweens[0].is_running(), "pre-condicao: a entrada da Pausa esta em curso")
	assert_true(o.tratar_evento(_toque(0, true, Vector2(5.0, 5.0))), "toque no fundo no meio da animacao e consumido")
	assert_true(o.tratar_evento(_toque(0, false, Vector2(5.0, 5.0))), "soltar no fundo no meio da animacao e consumido")
	assert_eq(_retomou, 0, "toque no fundo nao retoma")
	var centro := o.rect_continuar().get_center()
	o.tratar_evento(_toque(0, true, centro))
	o.tratar_evento(_toque(0, false, centro))
	assert_eq(_retomou, 1, "o botao responde no meio da animacao (retangulo do layout, nao o do no deslocado)")
	var tela := _modos()
	_abrir_modos(tela)
	assert_true(tela._tweens[0].is_running(), "pre-condicao: a entrada de Modos esta em curso")
	assert_true(tela.tratar_evento(_toque(0, true, Vector2(5.0, 5.0))), "toque no fundo de Modos no meio da animacao e consumido")
	assert_true(tela.tratar_evento(_toque(0, false, Vector2(5.0, 5.0))), "soltar no fundo de Modos no meio da animacao e consumido")
	var fechados: Array[String] = []
	tela.fechado.connect(func(m: GameMode) -> void: fechados.append(m.id))
	var ok := tela.rect_ok().get_center()
	tela.tratar_evento(_toque(1, true, ok))
	tela.tratar_evento(_toque(1, false, ok))
	assert_eq(fechados.size(), 1, "o OK responde no meio da animacao")
	tela.fechar()
	assert_false(tela.tratar_evento(_toque(0, true, Vector2(5.0, 5.0))), "com a tela fechada o toque nao e dela")


func test_c1625_aperta_e_solta_ligados_em_setas_ok_e_botao_de_pausa() -> void:
	var kit := UiHelpers.kit()
	var tela := _modos()
	_abrir_modos(tela)
	await wait_process_frames(FRAMES_ENTRADA)
	var casos: Array = [
		["seta_esq", tela._seta_esq, tela.rect_seta_esq(), kit.rotulo_desce("botao")],
		["seta_dir", tela._seta_dir, tela.rect_seta_dir(), kit.rotulo_desce("botao")],
		["ok", tela._ok, tela.rect_ok(), kit.rotulo_desce("cta")],
	]
	for caso in casos:
		var nome: String = caso[0]
		var conteudo := (caso[1] as Panel).get_child(0) as Control
		var centro := (caso[2] as Rect2).get_center()
		var desce: int = caso[3]
		assert_eq(conteudo.position.y, 0.0, "%s: em repouso" % nome)
		tela.tratar_evento(_toque(0, true, centro))
		assert_eq(conteudo.position.y, float(desce), "%s: apertar desce `rotulo_desce` e muda o estado visual" % nome)
		var apertado := (caso[1] as Panel).get_theme_stylebox("panel") as StyleBoxTexture
		assert_eq(apertado.texture, kit.textura_peca("cta" if nome == "ok" else "botao", "apertado"), "%s: pele apertada" % nome)
		# Solta fora do botao: cancela sem acionar e volta ao repouso
		tela.tratar_evento(_toque(0, false, Vector2(5.0, 5.0)))
		await wait_process_frames(80)
		assert_eq(conteudo.position.y, 0.0, "%s: soltar volta ao repouso" % nome)
		var normal := (caso[1] as Panel).get_theme_stylebox("panel") as StyleBoxTexture
		assert_eq(normal.texture, kit.textura_peca("cta" if nome == "ok" else "botao", "normal"), "%s: pele normal ao soltar" % nome)
	var botao := PauseBotao.new()
	add_child_autofree(botao)
	botao.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	# O `_process` do botao o esconde fora de partida: as duas entregas abaixo acontecem antes do 1o quadro
	botao.visible = true
	var alvo := botao.rect_botao().get_center()
	var glifo: Control = botao._glifo
	assert_eq(glifo.position, Vector2(PauseBotao.GLIFO_X, PauseBotao.GLIFO_Y), "botao de pausa: glifo em repouso")
	assert_true(botao.tratar_evento(_toque(0, true, alvo)), "botao de pausa: toque dentro e dele")
	assert_true(botao.esta_pressionado(), "botao de pausa: apertado")
	assert_eq(glifo.position.y, PauseBotao.GLIFO_Y + float(kit.rotulo_desce("botao_hud")), "botao de pausa: apertar desce o glifo")
	botao.tratar_evento(_toque(0, false, alvo))
	assert_false(botao.esta_pressionado(), "botao de pausa: soltar desfaz o apertado")
	await wait_process_frames(80)
	assert_eq(glifo.position, Vector2(PauseBotao.GLIFO_X, PauseBotao.GLIFO_Y), "botao de pausa: soltar volta ao repouso")
	# Play: um `Button` desenha o proprio texto, entao o estado apertado e a pele `cta` apertada com a margem que desce o
	# texto `rotulo_desce` e o repouso e a pele normal com o texto `rotulo_sobe` acima (tween de posicao nao se aplica)
	_spawn_stage()
	var play: Button = _stage.playbutton
	var pele_normal := play.get_theme_stylebox("normal") as StyleBoxTexture
	var pele_apertada := play.get_theme_stylebox("pressed") as StyleBoxTexture
	assert_eq(pele_apertada.texture, kit.textura_peca("cta", "apertado"), "Play: pele apertada do cta")
	assert_eq(pele_apertada.content_margin_top, float(2 * kit.rotulo_desce("cta")), "Play: apertado desce o texto rotulo_desce")
	assert_eq(pele_normal.texture, kit.textura_peca("cta", "normal"), "Play: pele normal do cta em repouso")
	assert_eq(pele_normal.content_margin_bottom, float(2 * kit.rotulo_sobe("cta")), "Play: repouso com o texto rotulo_sobe acima")
	assert_eq(pele_normal.content_margin_top, 0.0, "Play: em repouso o texto nao desce")
