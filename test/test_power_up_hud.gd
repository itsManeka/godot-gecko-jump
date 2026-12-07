extends GutTest

# T5 (f521): faixa de HUD da duracao do power-up na Stage real. Cenarios C558-C562 do 05-test-plan.
# O estado e manipulado direto no PowerUpState da Stage (coletar/_restante) e o HUD e sincronizado por
# atualizar(), sem esperar frames: a leitura do estado e o que se prova, nao o relogio.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const DURACAO := 10.0

var _stage: Node = null
var _iniciado_original := false
var _plataformas_original: Array = []
var _tutorial_espelho_original := false


class FakeA:
	extends PowerUp

	func _init() -> void:
		nome = &"fake_hud_a"
		duracao = DURACAO


class FakeB:
	extends PowerUp

	func _init() -> void:
		nome = &"fake_hud_b"
		duracao = DURACAO


class FakeCarga:
	extends PowerUp

	func _init() -> void:
		nome = &"fake_hud_carga"
		duracao = 0.0


func before_each() -> void:
	_iniciado_original = Global.iniciado
	_plataformas_original = Global.platforms
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	get_tree().paused = false
	_stage = null
	Global.iniciado = _iniciado_original
	Global.platforms = _plataformas_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original


func _novo_stage() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	return stage


func _estado() -> PowerUpState:
	return _stage.get("power_up_estado") as PowerUpState


func _hud() -> PowerUpHud:
	return _stage.get("power_up_hud") as PowerUpHud


# C558: segundos = teto do restante; barra proporcional ao restante, x esquerdo fixo (encolhe pela direita)
func test_segundos_teto_do_restante_e_barra_proporcional_encolhe_pela_direita() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	assert_ne(hud, null, "fixture: a Stage cria a faixa de HUD")
	assert_eq(hud.estado, _estado(), "o HUD le o estado da partida da Stage")
	_estado().coletar(FakeA.new())
	_estado()._restante = 4.2
	hud.atualizar()
	assert_eq(hud.texto_segundos(), "5s", "4,2 s mostra 5s (teto do restante)")
	_estado()._restante = 4.0
	hud.atualizar()
	assert_eq(hud.texto_segundos(), "4s", "4,0 s mostra 4s (inteiro exato nao sobe)")
	_estado()._restante = DURACAO / 2.0
	hud.atualizar()
	assert_almost_eq(hud.rect_barra_cheia().size.x, 40.0, 0.001, "metade do tempo = 40 px de 80")
	assert_eq(hud.rect_barra_cheia().position.x, 260.0, "barra comeca em x 260")
	var direita_metade: float = hud.rect_barra_cheia().end.x
	_estado()._restante = DURACAO / 4.0
	hud.atualizar()
	assert_almost_eq(hud.rect_barra_cheia().size.x, 20.0, 0.001, "um quarto do tempo = 20 px de 80")
	assert_eq(hud.rect_barra_cheia().position.x, 260.0, "x esquerdo fixo: encolhe pela direita")
	assert_lt(hud.rect_barra_cheia().end.x, direita_metade, "a borda direita recua com o tempo")
	assert_eq(hud.rect_barra().size, Vector2(80.0, 8.0), "area da barra segue 80x8")


# C559: ao expirar a faixa some por inteiro; sem carga o slot da carga e ausente, com carga o "+" aparece
func test_expirar_oculta_a_faixa_e_carga_so_aparece_com_carga() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	hud.atualizar()
	assert_false(hud.icone_visivel(), "sem power-up: icone ausente")
	assert_false(hud.barra_visivel(), "sem power-up: barra ausente")
	assert_false(hud.segundos_visivel(), "sem power-up: segundos ausentes")
	assert_false(hud.carga_visivel(), "sem carga: slot ausente")
	_estado().coletar(FakeA.new())
	hud.atualizar()
	assert_true(hud.icone_visivel(), "temporizado ativo: icone visivel")
	assert_true(hud.barra_visivel(), "temporizado ativo: barra visivel")
	assert_true(hud.segundos_visivel(), "temporizado ativo: segundos visiveis")
	assert_false(hud.carga_visivel(), "temporizado nao acende o slot da carga")
	_estado().tick(DURACAO + 1.0)
	hud.atualizar()
	assert_false(hud.icone_visivel(), "expirou: icone some")
	assert_false(hud.barra_visivel(), "expirou: barra some")
	assert_false(hud.segundos_visivel(), "expirou: segundos somem")
	_estado().coletar(FakeCarga.new())
	hud.atualizar()
	assert_true(hud.carga_visivel(), "com carga o '+' aparece")
	assert_true(hud.pastilha_carga_visivel(), "com carga a pastilha da carga aparece")
	assert_false(hud.pastilha_visivel(), "a carga nao acende a pastilha do temporizado")
	assert_eq(hud.rect_carga(), Rect2(284.0, 72.0, 32.0, 32.0), "so a carga: icone centrado na pastilha no slot da ativa")
	assert_false(hud.icone_visivel(), "a carga nao acende o icone do temporizado")
	_estado().consumir_carga()
	hud.atualizar()
	assert_false(hud.carga_visivel(), "carga gasta: slot some")


# C560: retangulos iguais em 360x640 e 360x800 (y0 = s_top + 60) e reposicionados por apply_layout
func test_retangulos_iguais_em_640_e_800_e_seguem_o_topo_da_safe_area() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("apply_layout", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var em_640: Array[Rect2] = [
		hud.rect_faixa(), hud.rect_icone(), hud.rect_barra(), hud.rect_segundos(), hud.rect_carga()
	]
	_stage.call("apply_layout", Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0))
	var em_800: Array[Rect2] = [
		hud.rect_faixa(), hud.rect_icone(), hud.rect_barra(), hud.rect_segundos(), hud.rect_carga()
	]
	assert_eq(em_800, em_640, "mesma medida em 360x640 e 360x800")
	assert_eq(em_640[0], Rect2(252.0, 64.0, 96.0, 60.0), "pastilha do yaml")
	assert_eq(em_640[1], Rect2(258.0, 66.0, 32.0, 32.0), "icone do yaml")
	assert_eq(em_640[2], Rect2(260.0, 104.0, 80.0, 8.0), "barra do yaml")
	assert_eq(em_640[3], Rect2(292.0, 68.0, 48.0, 28.0), "segundos do yaml")
	assert_eq(em_640[4], Rect2(284.0, 72.0, 32.0, 32.0), "sem ativo: carga centrada na pastilha no slot da ativa")
	# safe area com topo em 48: tudo desce junto (y = yaml + s_top)
	_stage.call("apply_layout", Vector2(360.0, 800.0), Rect2(0.0, 48.0, 360.0, 752.0))
	assert_eq(hud.rect_faixa().position.y, 112.0, "pastilha y = 64 + s_top")
	assert_eq(hud.rect_icone().position.y, 114.0, "icone acompanha a safe area")
	assert_eq(hud.rect_barra().position.y, 152.0, "barra acompanha a safe area")


# C828: trilho 80x8 nas coordenadas do yaml; segundos e relogio nao passam de x=360 na fonte 32; desenhos em 32x32
func test_c828_trilho_relogio_e_desenhos_contidos_em_2x() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("apply_layout", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var trilho: Control = hud._trilho
	assert_eq(trilho.size, Vector2(80.0, 8.0), "trilho 80x8")
	assert_eq(trilho.position, Vector2(260.0, 104.0), "trilho em (260, 104)")
	assert_lte(hud.rect_segundos().end.x, 360.0, "segundos dentro de x=360")
	assert_lte(hud.rect_relogio().end.x, 360.0, "relogio dentro de x=360")
	var fonte: Font = UiHelpers.FONTE
	var largura_relogio: float = fonte.get_string_size("0:59", HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
	assert_lte(largura_relogio, hud.rect_relogio().size.x, "0:59 cabe na caixa do relogio na fonte 32")
	assert_lte(hud.rect_relogio().position.x + largura_relogio, 360.0, "0:59 nao passa de x=360")
	assert_eq(PowerUpDesenho.TAM, 32.0, "TAM do desenho = 32")
	assert_eq(PowerUpIcone.LADO_PX, 32, "LADO_PX do icone = 32")
	var caixa := Rect2(0.0, 0.0, 32.0, 32.0)
	for nome in [&"camaleao", &"desacelera", &"segunda_chance", &"fake_sem_forma"]:
		var comandos: Array = PowerUpDesenho.comandos(nome)
		assert_gt(comandos.size(), 0, "%s tem comandos" % nome)
		for c: Dictionary in comandos:
			assert_true(
				c["forma"] == &"textura" or c["forma"] == &"rect",
				"forma de %s e textura (reais) ou rect (glifo): %s" % [nome, c["forma"]]
			)
			assert_true(caixa.encloses(c["rect"]), "rect %s de %s dentro de 32x32" % [c["rect"], nome])


# C561: card do tutorial aberto oculta a faixa inteira (mesmo com fake ativo) e ao fechar ela volta
func test_card_do_tutorial_aberto_oculta_a_faixa_e_ao_fechar_volta() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("_on_Play_button_down")
	_estado().coletar(FakeA.new())
	_estado().coletar(FakeCarga.new())
	hud.atualizar()
	assert_true(hud.icone_visivel(), "fixture: faixa visivel antes do card")
	assert_true(hud.carga_visivel(), "fixture: carga visivel antes do card")
	var card: TutorialCard = _stage.get("tutorial_card") as TutorialCard
	card.abrir(TutorialCard.Variante.TECLADO)
	assert_true(card.esta_aberto(), "fixture: card aberto")
	hud.atualizar()
	assert_false(hud.icone_visivel(), "card aberto: icone oculto")
	assert_false(hud.barra_visivel(), "card aberto: barra oculta")
	assert_false(hud.segundos_visivel(), "card aberto: segundos ocultos")
	assert_false(hud.carga_visivel(), "card aberto: carga oculta")
	card.fechar(true)
	assert_false(card.esta_aberto(), "fixture: card fechado")
	hud.atualizar()
	assert_true(hud.icone_visivel(), "card fechado: icone volta")
	assert_true(hud.barra_visivel(), "card fechado: barra volta")
	assert_true(hud.segundos_visivel(), "card fechado: segundos voltam")
	assert_true(hud.carga_visivel(), "card fechado: carga volta")


# C562/C927: forma por tipo distinta na fonte unica (plataforma e carga); o icone da pastilha ativa e o idle do item do
# tipo (pocao/relogio, T1 f773) e nenhum comando de desenho do HUD usa cor de plataforma (a barra vem das pecas do kit)
func test_forma_do_icone_distinta_por_tipo_e_desenho_nunca_usa_cor_de_plataforma() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_estado().coletar(FakeA.new())
	hud.atualizar()
	assert_eq(
		hud.comandos_icone(), PowerUpDesenho.comandos(&"fake_hud_a", 0), "o icone da pastilha ativa e o desenho do tipo"
	)
	assert_ne(
		PowerUpHud.comandos_do_tipo(&"camaleao"),
		PowerUpHud.comandos_do_tipo(&"segunda_chance"),
		"tipos reais tem formas proprias"
	)
	assert_ne(
		PowerUpHud.comandos_do_tipo(&"camaleao"),
		PowerUpHud.comandos_do_tipo(&"desacelera"),
		"formas proprias distintas (camaleao x ampulheta)"
	)
	_estado().coletar(FakeCarga.new())
	hud.atualizar()
	var todos: Array = []
	todos.append_array(hud.comandos_carga())
	for nome in [&"camaleao", &"desacelera", &"segunda_chance"]:
		todos.append_array(PowerUpHud.comandos_do_tipo(nome))
	assert_eq(todos.size(), 4, "fixture: carga + 3 tipos reais, 1 comando de textura cada")
	var cores_plataforma: Array[Color] = []
	for c in Enums.COLOR.values():
		cores_plataforma.append(Enums.get_cor(c))
	for comando in todos:
		var cor: Color = comando["cor"]
		assert_false(cores_plataforma.has(cor), "nunca a cor de uma plataforma: %s" % cor)
	assert_eq(
		hud.comandos_carga(),
		PowerUpDesenho.comandos(&"segunda_chance", hud.quadro_carga()),
		"a carga usa o comando de textura de segunda_chance no quadro corrente"
	)
	assert_eq(hud.comandos_carga()[0]["forma"], &"textura", "a carga e um comando de textura")


# C617 [mutacao]: o cheio so e redimensionado quando a largura inteira (ceil, 0..80 px) muda; restantes com a mesma
# largura inteira nao refazem a barra a cada frame
func test_barra_so_atualiza_quando_a_largura_inteira_muda() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_estado().coletar(FakeA.new())
	_estado()._restante = 5.1
	hud.atualizar()
	var antes: int = hud.barra_atualizacoes
	assert_almost_eq(hud.rect_barra_cheia().size.x, 40.8, 0.001, "fixture: 5,1 s = 40,8 px (ceil 41)")
	assert_eq(hud.largura_cheio(), 41.0, "o cheio usa a largura inteira (41 px)")
	_estado()._restante = 5.12
	hud.atualizar()
	assert_eq(hud.barra_atualizacoes, antes, "mesma largura inteira (41 px): nao refaz a barra")
	_estado()._restante = 5.2
	hud.atualizar()
	assert_eq(hud.barra_atualizacoes, antes + 1, "largura inteira mudou (42 px): refaz a barra")
	assert_eq(hud.largura_cheio(), 42.0, "o cheio usa a largura inteira nova")


# A barra vem das pecas do kit (trilho e cheio), nao de cor inventada
func test_barra_usa_as_pecas_trilho_e_cheio_do_kit() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	var kit: UiKit = UiKit.padrao()
	_estado().coletar(FakeA.new())
	_estado()._restante = DURACAO / 2.0
	hud.atualizar()
	var trilho: StyleBoxTexture = hud._trilho.get_theme_stylebox("panel") as StyleBoxTexture
	var cheio: StyleBoxTexture = hud._cheio.get_theme_stylebox("panel") as StyleBoxTexture
	assert_not_null(trilho, "o trilho desenha um StyleBoxTexture")
	assert_not_null(cheio, "o cheio desenha um StyleBoxTexture")
	assert_eq(trilho.texture, kit.textura_peca("trilho"), "o trilho e a peca `trilho` do kit")
	assert_eq(cheio.texture, kit.textura_peca("cheio"), "o cheio e a peca `cheio` do kit")
	assert_true(hud.barra_visivel(), "com power-up ativo o trilho aparece")


func test_barra_com_restante_zero_mostra_so_o_trilho() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_estado().coletar(FakeA.new())
	_estado()._restante = 0.0
	hud.atualizar()
	assert_true(hud.barra_visivel(), "trilho inteiro visivel")
	assert_eq(hud.largura_cheio(), 0.0, "sem cheio visivel")


# C618: rect_barra_cheia() esvazia pela direita; extremos: restante cheio -> 80 px, restante 0 -> 0 px
func test_rect_barra_cheia_esvazia_pela_direita_nos_extremos() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_estado().coletar(FakeA.new())
	_estado()._restante = DURACAO
	hud.atualizar()
	assert_eq(hud.rect_barra_cheia().size.x, 80.0, "restante cheio: 80 px")
	assert_eq(hud.rect_barra_cheia().position.x, 260.0, "restante cheio: x esquerdo em 260")
	_estado()._restante = 0.0
	hud.atualizar()
	assert_eq(hud.rect_barra_cheia().size.x, 0.0, "restante 0: 0 px")
	assert_eq(hud.rect_barra_cheia().position.x, 260.0, "restante 0: x esquerdo fixo em 260 (esvazia pela direita)")


# C1616 [mutacao]: pastilha 96x60 em (252, 64+safe.y), icone 32x32 em (258, 66+safe.y), barra 80x8 em (260, 104+safe.y),
# tudo dentro da safe area e fora da coluna do meio (x >= 240 em 360 de largura; a coluna do meio fica livre)
func test_c1616_pastilha_icone_e_barra_nas_coordenadas_do_yaml_dentro_da_safe_area() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	var casos: Array = [
		[Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0)],
		[Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0)],
		[Vector2(360.0, 800.0), Rect2(0.0, 48.0, 360.0, 752.0)],
	]
	for caso: Array in casos:
		var safe: Rect2 = caso[1]
		_stage.call("apply_layout", caso[0], safe)
		var sy: float = safe.position.y
		assert_eq(hud.rect_pastilha(), Rect2(252.0, 64.0 + sy, 96.0, 60.0), "pastilha 96x60 em (252, 64+%s)" % sy)
		assert_eq(hud.rect_icone(), Rect2(258.0, 66.0 + sy, 32.0, 32.0), "icone 32x32 em (258, 66+%s)" % sy)
		assert_eq(hud.rect_barra(), Rect2(260.0, 104.0 + sy, 80.0, 8.0), "barra 80x8 em (260, 104+%s)" % sy)
		for r: Rect2 in [hud.rect_pastilha(), hud.rect_icone(), hud.rect_barra(), hud.rect_segundos()]:
			assert_true(safe.encloses(r), "%s dentro da safe area %s" % [r, safe])
			assert_gte(r.position.x, 240.0, "%s fora da coluna do meio" % r)
		assert_true(hud.rect_pastilha().encloses(hud.rect_icone()), "icone dentro da pastilha")
		assert_true(hud.rect_pastilha().encloses(hud.rect_barra()), "barra dentro da pastilha")
		assert_true(hud.rect_pastilha().encloses(hud.rect_segundos()), "segundos dentro da pastilha")
		assert_false(hud.rect_icone().intersects(hud.rect_segundos()), "icone e segundos nao se cobrem")
	var trilho: Control = hud._trilho
	assert_eq(trilho.position, hud.rect_barra().position, "o no do trilho esta na posicao da barra")


# C1617 [mutacao]: barra `cheio` = fracao restante; 50% = 40 px, ancorada a esquerda (esvazia pela direita), 0% = 0 px
func test_c1617_barra_cheio_e_a_fracao_restante_ancorada_a_esquerda() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("apply_layout", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_estado().coletar(FakeA.new())
	for par: Array in [[1.0, 80.0], [0.5, 40.0], [0.25, 20.0], [0.0, 0.0]]:
		_estado()._restante = DURACAO * float(par[0])
		hud.atualizar()
		assert_almost_eq(hud.rect_barra_cheia().size.x, float(par[1]), 0.001, "fracao %s = %s px" % [par[0], par[1]])
		assert_eq(hud.largura_cheio(), float(par[1]), "o no do cheio tem %s px" % par[1])
		assert_eq(hud.rect_barra_cheia().position.x, hud.rect_barra().position.x, "ancorada a esquerda")
	_estado()._restante = DURACAO / 2.0
	hud.atualizar()
	assert_eq(hud.rect_barra_cheia().end.x, 300.0, "50%: o cheio termina no meio do trilho (260 + 40)")
	assert_eq(hud.rect_barra_cheia().position.y, hud.rect_barra().position.y, "o cheio na altura do trilho")


# HUD solto com o estado de power-up real (sem Stage nem processo): o teste injeta o tempo por avancar_icone()
func _hud_solto() -> PowerUpHud:
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.estado = PowerUpState.new()
	return hud


func _coletar(hud: PowerUpHud, tipo: StringName) -> void:
	var ativo := PowerUp.new()
	ativo.nome = tipo
	ativo.duracao = DURACAO
	hud.estado.coletar(ativo)


# C1800 [mutacao]: o desenho do painel e o clipe `idle` do item do tipo ativo (pocao x relogio), no quadro corrente
func test_c1800_icone_do_painel_e_o_desenho_do_item_do_tipo_ativo() -> void:
	var hud := _hud_solto()
	for tipo in [&"camaleao", &"desacelera"]:
		_coletar(hud, tipo)
		hud.atualizar()
		assert_true(hud.comandos_icone() == PowerUpDesenho.comandos(tipo, 0), "%s: icone difere do quadro 0 do item" % tipo)
		hud.avancar_icone(0.131)
		assert_eq(hud.quadro_icone(), 1, "%s: 131 ms = quadro 1" % tipo)
		assert_true(hud.comandos_icone() == PowerUpDesenho.comandos(tipo, 1), "%s: icone difere do quadro 1 do item" % tipo)
		hud.estado.tick(DURACAO + 1.0)
	assert_ne(
		PowerUpDesenho.comandos(&"camaleao", 1), PowerUpDesenho.comandos(&"desacelera", 1), "fixture: pocao x relogio"
	)
	_coletar(hud, &"camaleao")
	hud.atualizar()
	hud.avancar_icone(0.131)
	var da_pocao: Array = hud.comandos_icone()
	hud.estado.tick(DURACAO + 1.0)
	_coletar(hud, &"desacelera")
	hud.atualizar()
	hud.avancar_icone(0.131)
	assert_false(hud.comandos_icone() == da_pocao, "desacelera no mesmo quadro desenhou a pocao")


# C1801 [mutacao]: trocar o tipo ativo troca o icone no mesmo frame (1 atualizar), sem esperar avanco de quadro
func test_c1801_trocar_o_tipo_ativo_muda_o_icone_no_mesmo_frame() -> void:
	var hud := _hud_solto()
	_coletar(hud, &"camaleao")
	hud.atualizar()
	hud.avancar_icone(0.4)
	assert_gt(hud.quadro_icone(), 0, "fixture: o ciclo da pocao ja passou do quadro 0")
	var da_pocao: Array = hud.comandos_icone()
	hud.estado.tick(DURACAO + 1.0)
	_coletar(hud, &"desacelera")
	hud.atualizar()
	assert_true(
		hud.comandos_icone() == PowerUpDesenho.comandos(&"desacelera", 0), "1 atualizar: o icone nao e o relogio, quadro 0"
	)
	assert_eq(hud.quadro_icone(), 0, "o ciclo recomeca no quadro 0 do novo tipo")
	assert_false(hud.comandos_icone() == da_pocao, "o icone continua sendo a pocao")


# C1802 [mutacao]: o quadro avanca pelas duracoes (ms) do clipe `idle` do item, nas fronteiras de cada quadro, e da a volta
func test_c1802_quadro_do_icone_avanca_pelas_duracoes_do_clipe_idle() -> void:
	for tipo in [&"camaleao", &"desacelera"]:
		var hud := _hud_solto()
		_coletar(hud, tipo)
		hud.atualizar()
		var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(tipo)
		assert_gt(duracoes.size(), 1, "%s: fixture: o idle tem varios quadros" % tipo)
		var decorrido_ms: float = 0.0
		var fronteira_ms: float = 0.0
		for i in duracoes.size():
			fronteira_ms += float(duracoes[i])
			hud.avancar_icone((fronteira_ms - 1.0 - decorrido_ms) / 1000.0)
			assert_eq(hud.quadro_icone(), i, "%s: 1 ms antes da fronteira %d ainda e o quadro %d" % [tipo, i, i])
			hud.avancar_icone(0.002)
			decorrido_ms = fronteira_ms + 1.0
			assert_eq(hud.quadro_icone(), (i + 1) % duracoes.size(), "%s: passou da fronteira %d" % [tipo, i])
		assert_eq(hud.comandos_icone(), PowerUpDesenho.comandos(tipo, 0), "%s: depois do ultimo quadro volta ao 0" % tipo)


# C1803 [mutacao]: sem power-up ativo o icone fica oculto e sem desenho; volta ao coletar e some ao expirar
func test_c1803_sem_power_up_ativo_o_icone_fica_oculto() -> void:
	var hud := _hud_solto()
	hud.avancar_icone(1.0)
	hud.atualizar()
	assert_false(hud.icone_visivel(), "sem ativo: icone oculto")
	assert_eq(hud.comandos_icone(), [], "sem ativo: nenhum comando de desenho")
	_coletar(hud, &"camaleao")
	hud.atualizar()
	assert_true(hud.icone_visivel(), "ativo: icone visivel")
	hud.estado.tick(DURACAO + 1.0)
	hud.atualizar()
	assert_false(hud.icone_visivel(), "expirou: icone oculto")


# C1804 [mutacao]: tipo sem item em ITENS cai no glifo de PowerUpDesenho.comandos, sem erro nem animacao
func test_c1804_tipo_sem_item_cai_no_glifo() -> void:
	var hud := _hud_solto()
	hud.estado.coletar(FakeA.new())
	hud.atualizar()
	hud.avancar_icone(1.0)
	hud.atualizar()
	assert_eq(hud.comandos_icone(), PowerUpDesenho.comandos(&"fake_hud_a", 0), "o icone e o glifo do nome")
	assert_eq(hud.comandos_icone()[0]["forma"], &"rect", "o glifo e feito de rect")
	assert_eq(hud.total_quadros_icone(), 0, "sem item: sem clipe")
	assert_eq(hud.quadro_icone(), 0, "sem item: o quadro nao anda")
	assert_true(hud.icone_visivel(), "o glifo aparece")


# C1805 [mutacao]: rect_icone() segue 32x32 em (258, 66), sem escala, em todos os quadros do clipe
func test_c1805_rect_do_icone_segue_32x32_sem_escala_em_todos_os_quadros() -> void:
	var hud := _hud_solto()
	_coletar(hud, &"camaleao")
	hud.atualizar()
	var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(&"camaleao")
	assert_gt(duracoes.size(), 1, "fixture: o idle tem varios quadros")
	var vistos: Array[int] = []
	for d in duracoes:
		hud.avancar_icone(float(d) / 1000.0)
		hud.atualizar()
		if not vistos.has(hud.quadro_icone()):
			vistos.append(hud.quadro_icone())
		assert_eq(hud.rect_icone(), Rect2(258.0, 66.0, 32.0, 32.0), "rect do icone no quadro %d" % hud.quadro_icone())
		assert_eq(hud.tamanho_icone(), Vector2(32.0, 32.0), "no do icone 32x32 no quadro %d" % hud.quadro_icone())
		assert_eq(hud.escala_icone(), Vector2.ONE, "sem escala no quadro %d" % hud.quadro_icone())
	assert_eq(vistos.size(), duracoes.size(), "todos os quadros do clipe aparecem em 1 ciclo: %s" % [vistos])


# C1619: carga guardada (2a pastilha empilhada) e relogio m:ss nao colidem com a pastilha ativa; card aberto esconde tudo
func test_c1619_carga_e_relogio_nao_colidem_com_a_pastilha_e_card_aberto_esconde_a_faixa() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("apply_layout", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_estado().coletar(FakeA.new())
	var ativa: Rect2 = hud.rect_pastilha()
	var carga: Rect2 = hud.rect_pastilha_carga()
	var relogio: Rect2 = hud.rect_relogio()
	assert_false(ativa.intersects(carga), "pastilha da carga nao cobre a ativa")
	assert_false(ativa.intersects(relogio), "relogio m:ss nao cobre a pastilha ativa")
	assert_false(carga.intersects(relogio), "relogio m:ss nao cobre a pastilha da carga")
	assert_gte(carga.position.y, ativa.end.y, "a carga fica abaixo da pastilha ativa")
	assert_eq(carga.position.x, ativa.position.x, "mesma coluna da direita")
	assert_true(hud.rect_pastilha_carga().encloses(hud.rect_carga()), "icone da carga dentro da sua pastilha")
	_stage.call("_on_Play_button_down")
	_estado().coletar(FakeCarga.new())
	hud.atualizar()
	assert_true(hud.pastilha_carga_visivel(), "fixture: pastilha da carga visivel")
	assert_true(hud.pastilha_visivel(), "fixture: pastilha ativa visivel")
	assert_true(hud.pastilha_carga_visivel(), "fixture: pastilha da carga visivel")
	var card: TutorialCard = _stage.get("tutorial_card") as TutorialCard
	card.abrir(TutorialCard.Variante.TECLADO)
	hud.atualizar()
	assert_false(hud.pastilha_visivel(), "card aberto: pastilha ativa oculta")
	assert_false(hud.pastilha_carga_visivel(), "card aberto: pastilha da carga oculta")
	assert_false(hud.barra_visivel(), "card aberto: barra oculta")


# C1655 [mutacao]: a carga anima o idle do `coracao` pelo tempo injetado (130 ms por quadro); tempo parado = mesmo quadro
func test_c1655_carga_entrega_o_quadro_corrente_do_coracao_e_muda_com_o_tempo_injetado() -> void:
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	hud.set_process(false)
	var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(&"segunda_chance")
	assert_gt(duracoes.size(), 1, "fixture: o idle do coracao tem varios quadros")
	assert_eq(duracoes[0], 130, "fixture: o quadro 0 do idle dura 130 ms")
	assert_eq(hud.quadro_carga(), 0, "comeca no quadro 0")
	assert_eq(hud.comandos_carga(), PowerUpDesenho.comandos(&"segunda_chance", 0), "quadro 0 do coracao")
	hud.avancar_carga(0.0)
	assert_eq(hud.quadro_carga(), 0, "tempo parado: o quadro nao muda")
	assert_eq(hud.comandos_carga(), PowerUpDesenho.comandos(&"segunda_chance", 0), "tempo parado: mesmo desenho")
	hud.avancar_carga(0.129)
	assert_eq(hud.quadro_carga(), 0, "129 ms: ainda no quadro 0")
	hud.avancar_carga(0.0015)
	assert_eq(hud.quadro_carga(), 1, "130,5 ms acumulados: passou ao quadro 1")
	assert_eq(hud.comandos_carga(), PowerUpDesenho.comandos(&"segunda_chance", 1), "o desenho e o quadro 1 do coracao")
	assert_ne(hud.comandos_carga(), PowerUpDesenho.comandos(&"segunda_chance", 0), "o quadro 1 difere do 0")
	var total_s: float = 0.0
	for d in duracoes:
		total_s += float(d) / 1000.0
	hud.avancar_carga(total_s)
	assert_eq(hud.quadro_carga(), 1, "um ciclo inteiro volta ao mesmo quadro")


# C1656 [mutacao]: todos os rect_* do layout hud_powerup.yaml (f751) inalterados, com a carga animada
func test_c1656_todos_os_rect_do_layout_do_yaml_inalterados() -> void:
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	hud.avancar_carga(0.2)
	assert_eq(hud.rect_pastilha(), Rect2(252.0, 64.0, 96.0, 60.0), "pastilha ativa")
	assert_eq(hud.rect_faixa(), Rect2(252.0, 64.0, 96.0, 60.0), "alias da pastilha ativa")
	assert_eq(hud.rect_pastilha_carga(), Rect2(252.0, 64.0, 96.0, 48.0), "pastilha da carga sem ativo: slot da ativa")
	assert_eq(hud.rect_icone(), Rect2(258.0, 66.0, 32.0, 32.0), "icone")
	assert_eq(hud.rect_barra(), Rect2(260.0, 104.0, 80.0, 8.0), "barra")
	assert_eq(hud.rect_segundos(), Rect2(292.0, 68.0, 48.0, 28.0), "segundos")
	assert_eq(hud.rect_carga(), Rect2(284.0, 72.0, 32.0, 32.0), "carga sem ativo")
	assert_eq(hud.rect_relogio(), Rect2(8.0, 64.0, 80.0, 32.0), "relogio m:ss")


func _pontos_rect() -> Rect2:
	var p: Control = _stage.get_node("CanvasLayer/Pontos") as Control
	return Rect2(p.offset_left, p.offset_top, p.offset_right - p.offset_left, p.offset_bottom - p.offset_top)


# Rects dos elementos visiveis do HUD de power-up mais pausa e pontos (so os que existem na combinacao)
func _rects_visiveis(hud: PowerUpHud, ativo: bool, carga: bool) -> Array[Rect2]:
	var rects: Array[Rect2] = [_stage.pause_botao.rect_botao(), _pontos_rect(), hud.rect_relogio()]
	if ativo:
		rects.append(hud.rect_pastilha())
	if carga:
		rects.append(hud.rect_pastilha_carga())
		rects.append(hud.rect_carga())
	return rects


# C1807 [mutacao]: nas 4 combinacoes os rects nao se sobrepoem em 360x640 e 360x800
func test_c1807_quatro_combinacoes_sem_sobreposicao_em_640_e_800() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	for altura in [640.0, 800.0]:
		_stage.call("apply_layout", Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
		for combo: Array in [[false, false], [true, false], [false, true], [true, true]]:
			var ativo: bool = combo[0]
			var carga: bool = combo[1]
			_estado().tick(DURACAO + 1.0)
			_estado().consumir_carga()
			if ativo:
				_estado().coletar(FakeA.new())
			if carga:
				_estado().coletar(FakeCarga.new())
			hud.atualizar()
			var rects: Array[Rect2] = _rects_visiveis(hud, ativo, carga)
			for i in rects.size():
				for j in range(i + 1, rects.size()):
					# o icone da carga fica dentro da propria pastilha (ultimo rect contra o penultimo)
					if carga and i == rects.size() - 2 and j == rects.size() - 1:
						continue
					assert_false(
						rects[i].intersects(rects[j]),
						"ativo=%s carga=%s h=%d: %s x %s se sobrepoem" % [ativo, carga, int(altura), rects[i], rects[j]]
					)


# C1808 [mutacao]: com ambos ativos a pastilha da carga fica abaixo da ativa, sem sobrepor, e o icone da carga segue
# centrado na pastilha da carga
func test_c1808_com_ambos_a_carga_fica_abaixo_da_ativa_e_o_icone_centrado() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	for altura in [640.0, 800.0]:
		_stage.call("apply_layout", Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
		_estado().coletar(FakeA.new())
		_estado().coletar(FakeCarga.new())
		hud.atualizar()
		var pastilha: Rect2 = hud.rect_pastilha_carga()
		assert_false(hud.rect_pastilha().intersects(pastilha), "h=%d: a carga nao cobre a ativa" % int(altura))
		assert_eq(
			pastilha.position.y, hud.rect_pastilha().end.y + PowerUpHud.PASTILHA_VAO, "h=%d: a carga abaixo da ativa, com o vao" % int(altura)
		)
		assert_eq(hud.rect_carga().get_center(), pastilha.get_center(), "h=%d: o icone da carga centrado na pastilha" % int(altura))
		_estado().tick(DURACAO + 1.0)
		_estado().consumir_carga()


# C1809 [mutacao]: so coracao = a pastilha da carga no y da ativa (x252,y64), sem vao; com temporizado volta abaixo; ao
# expirar sobe no mesmo frame
func test_c1809_so_coracao_ocupa_o_slot_da_ativa_e_sobe_ao_expirar() -> void:
	_stage = await _novo_stage()
	var hud := _hud()
	_stage.call("apply_layout", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_estado().coletar(FakeCarga.new())
	hud.atualizar()
	assert_eq(hud.rect_pastilha_carga().position, Vector2(252.0, 64.0), "so coracao: slot da ativa, sem vao")
	assert_eq(hud._pastilha_carga.position, Vector2(252.0, 64.0), "o no da pastilha esta no slot da ativa")
	_estado().coletar(FakeA.new())
	hud.atualizar()
	var abaixo: float = 64.0 + PowerUpHud.PASTILHA_H + PowerUpHud.PASTILHA_VAO
	assert_eq(hud.rect_pastilha_carga().position.y, abaixo, "com temporizado: abaixo da ativa")
	assert_eq(hud._pastilha_carga.position.y, abaixo, "o no desce no mesmo frame")
	_estado().tick(DURACAO + 1.0)
	hud.atualizar()
	assert_eq(hud.rect_pastilha_carga().position.y, 64.0, "temporizado expirou: sobe no mesmo frame")
	assert_eq(hud._pastilha_carga.position.y, 64.0, "o no sobe no mesmo frame")
	assert_eq(hud._carga.position, hud.rect_carga().position, "o icone da carga acompanha")


# C1810 [mutacao]: sem ativo e sem carga nenhuma pastilha visivel; a posicao muda so com o estado do ativo, nao com o tempo
func test_c1810_sem_ativo_e_sem_carga_nada_visivel_e_posicao_nao_depende_do_tempo() -> void:
	var hud := _hud_solto()
	hud.atualizar()
	assert_false(hud.pastilha_visivel(), "sem ativo: pastilha ativa oculta")
	assert_false(hud.pastilha_carga_visivel(), "sem carga: pastilha da carga oculta")
	var carga := PowerUp.new()
	carga.nome = &"segunda_chance"
	carga.duracao = 0.0
	hud.estado.coletar(carga)
	hud.atualizar()
	var antes: Rect2 = hud.rect_pastilha_carga()
	hud.avancar_carga(0.5)
	hud.avancar_icone(0.5)
	hud.atualizar()
	assert_eq(hud.rect_pastilha_carga(), antes, "o tempo nao move a pastilha da carga")
	_coletar(hud, &"camaleao")
	hud.atualizar()
	assert_ne(hud.rect_pastilha_carga(), antes, "o estado do ativo move a pastilha da carga")


# C1814 [mutacao]: a pastilha ativa e a barra/icone dentro dela ficam inalterados com a carga presente ou nao
func test_c1814_pastilha_ativa_inalterada_com_ou_sem_carga() -> void:
	var hud := _hud_solto()
	_coletar(hud, &"camaleao")
	hud.atualizar()
	var carga := PowerUp.new()
	carga.nome = &"segunda_chance"
	carga.duracao = 0.0
	for com_carga in [false, true]:
		if com_carga:
			hud.estado.coletar(carga)
			hud.atualizar()
		assert_eq(hud.rect_pastilha(), Rect2(252.0, 64.0, 96.0, 60.0), "pastilha ativa carga=%s" % com_carga)
		assert_eq(hud.rect_icone(), Rect2(258.0, 66.0, 32.0, 32.0), "icone carga=%s" % com_carga)
		assert_eq(hud.rect_barra(), Rect2(260.0, 104.0, 80.0, 8.0), "barra carga=%s" % com_carga)
		assert_true(hud.rect_pastilha().encloses(hud.rect_icone()), "icone dentro da pastilha carga=%s" % com_carga)
		assert_true(hud.rect_pastilha().encloses(hud.rect_barra()), "barra dentro da pastilha carga=%s" % com_carga)


# C1806 (preserva C1657): a carga nunca mostra o desenho do ativo e a pastilha ativa nunca o do coracao
func test_c1806_carga_nunca_mostra_o_ativo_e_o_ativo_nunca_mostra_o_coracao() -> void:
	var estado := PowerUpState.new()
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	hud.set_process(false)
	hud.estado = estado
	for tipo in [&"camaleao", &"desacelera"]:
		var ativo := PowerUp.new()
		ativo.nome = tipo
		ativo.duracao = DURACAO
		estado.coletar(ativo)
		hud.avancar_icone(0.131)
		hud.atualizar()
		assert_true(hud.icone_visivel(), "%s ativo: icone visivel" % tipo)
		assert_ne(
			hud.comandos_icone(),
			PowerUpDesenho.comandos(&"segunda_chance", hud.quadro_icone()),
			"%s ativo: o icone nao e o coracao" % tipo
		)
		assert_false(hud.carga_visivel(), "%s ativo: a carga nao mostra o ativo" % tipo)
		assert_eq(
			hud.comandos_carga(), PowerUpDesenho.comandos(&"segunda_chance", hud.quadro_carga()), "a carga e so o coracao"
		)
		estado.tick(DURACAO + 1.0)
	var carga := PowerUp.new()
	carga.nome = &"segunda_chance"
	carga.duracao = 0.0
	estado.coletar(carga)
	hud.atualizar()
	assert_true(hud.carga_visivel(), "com carga o coracao aparece")
	assert_false(hud.icone_visivel(), "a carga nao acende o icone do ativo")
