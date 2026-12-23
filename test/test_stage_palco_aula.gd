extends GutTest

# f754 T20 (D5): palco da aula na Stage, isolado do gerador. `montar_palco`/`desmontar_palco`/`restaurar_mundo` (ainda sem a
# aula ligada: T3). Cenarios C1865-C1873 do 05-test-plan. O palco vem do `primeira_partida.json` real (via TutorialPalco, T10).
# Stage real em SubViewport 360x640 (molde do test_camera_follow_stage.gd), com o Player sem fisica salvo no C1873 (que
# mede o pouso real).

const STAGE := "res://scenes/Stage.tscn"
const ALTURA := 640
const SEMENTE := 4242
# Scroll do mundo multiplicado para a retomada gerar varias linhas em poucos ticks (C1870)
const FATOR_SCROLL := 20.0
const TICKS_DE_SCROLL := 60

var _sv: SubViewport
var _stage: Node
var _scroll: Node
var _p: Node
var _eventos: Array[StringName] = []
var _cor_original: Enums.COLOR
var _keeper_original: ScoreKeeper
var _mundo_antes: Array = []


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.tutorial_forcado_visto = false
	Global.platforms = []
	Global.iniciado = false
	_cor_original = Global.cor_gecko
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	_eventos = []


func after_each() -> void:
	Input.action_release("ui_right")
	get_tree().paused = false
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = _cor_original
	Global.pontuacao = _keeper_original


# Stage real com a regra (e a semente, se vier) injetadas antes do add_child; eventos do tutorial coletados em `_eventos`
func _spawn(regra: GameModeRule, semente: Variant = null) -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, ALTURA)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_stage.regra = regra
	if semente != null:
		_stage.semente_partida = semente
	_sv.add_child(_stage)
	_scroll = _stage.get_node("ScrollLevel")
	_p = _stage.get_node("Node2D/Player")
	_eventos = []
	_stage.tutorial_eventos.evento.connect(func(nome: StringName) -> void: _eventos.append(nome))
	await wait_process_frames(1)


# Partida iniciada (o espelho do tutorial visto desliga a aula); Player sem fisica, salvo `com_fisica`
func _iniciar(com_fisica: bool = false) -> void:
	_stage._on_Play_button_down()
	_p.set_physics_process(com_fisica)


func _frame() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame


func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


# Descritores do palco do passo, do JSON real
func _atores(id_passo: String) -> Array:
	var carregado := TutorialDados.carregar("primeira_partida")
	assert_true(carregado["ok"], "primeira_partida carrega: %s" % str(carregado.get("erro", "")))
	for passo: Dictionary in carregado["dados"]["passos"]:
		if passo["id"] == id_passo:
			var montado := TutorialPalco.montar(passo)
			assert_true(montado["ok"], "passo %s monta: %s" % [id_passo, str(montado.get("erro", ""))])
			return montado["atores"]
	fail_test("passo %s ausente de primeira_partida.json" % id_passo)
	return []


func _montar(id_passo: String) -> void:
	var resultado: Dictionary = _stage.montar_palco(_atores(id_passo))
	assert_true(resultado["ok"], "montar_palco(%s): %s" % [id_passo, str(resultado.get("erro", ""))])


# Plataforma do palco (em Global.platforms) com o centro em `x` e o topo da colisao em `y`
func _no_palco(x: float, y: float) -> Platform:
	for plataforma in Global.platforms:
		if is_instance_valid(plataforma) and absf(plataforma.global_position.x - x) < 0.01 and absf(plataforma.topo_global() - y) < 0.01:
			return plataforma
	return null


# Pouso pelo caminho do sinal do Player: o ponto guarda a plataforma pisada
func _pisar(plataforma: Platform) -> void:
	_p.actual_platform = plataforma
	_p.add_point.emit()


func _no_espaco_de_fisica(plataforma: Platform) -> bool:
	return PhysicsServer2D.body_get_space(plataforma.get_rid()).is_valid()


# C1865
func test_C1865_palco_substitui_as_plataformas_do_mundo_em_global_platforms() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	var mundo: Array = Global.platforms.duplicate()
	assert_gt(mundo.size(), 0, "fixture: o mundo real tem plataformas antes do palco")
	var atores := _atores("subir")
	_montar("subir")
	var do_palco: Array = atores.filter(func(a: Dictionary) -> bool: return a["tipo"] == TutorialPalco.TIPO_PLATAFORMA)
	assert_eq(do_palco.size(), 7, "fixture: o passo subir tem 7 plataformas")
	assert_eq(Global.platforms.size(), do_palco.size(), "C1865: Global.platforms tem so as plataformas do palco")
	for plataforma in mundo:
		assert_false(Global.platforms.has(plataforma), "C1865: plataforma do mundo real saiu de Global.platforms")
	for ator: Dictionary in do_palco:
		var plataforma := _no_palco(float(ator["x"]), float(ator["y"]))
		assert_not_null(plataforma, "C1865: plataforma %s no centro e topo do JSON" % ator["id"])
		if plataforma == null:
			continue
		assert_eq(int(plataforma.color), int(ator["cor"]), "C1865: cor da plataforma %s" % ator["id"])
		var forma: RectangleShape2D = plataforma.shape.shape as RectangleShape2D
		assert_eq(forma.size.x, float(ator["w"]), "C1865: largura da plataforma %s" % ator["id"])
		assert_eq(plataforma.speed, 0, "C1865: plataforma %s parada" % ator["id"])


# C1866
func test_C1866_gecko_sobre_o_chao_com_a_cor_da_variante_e_novo_passo_libera_o_anterior() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	_p.set_color(Enums.COLOR.AMARELO)
	_montar("troca")
	var chao := _no_palco(96.0, 520.0)
	assert_not_null(chao, "fixture: chao do passo troca")
	assert_eq(_p.global_position.x, 106.0, "C1866: x do gecko = x do chao + dx do JSON")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(chao), 0.01, "C1866: gecko no topo do chao")
	assert_eq(_p.velocity, Vector2.ZERO, "C1866: velocidade zerada")
	assert_eq(_p.actual_platform, chao, "C1866: o gecko esta sobre o chao")
	assert_eq(int(_p.color), int(Enums.COLOR.VERDE), "C1866: cor da variante (verde)")
	assert_eq(int(Global.cor_gecko), int(Enums.COLOR.VERDE), "C1866: Global.cor_gecko acompanha a variante")
	assert_ne(int(chao.color), int(_p.color), "fixture: o chao (mel) tem cor diferente do gecko")
	assert_false(chao.shape.disabled, "C1866: o chao segue solido sob o gecko de outra cor")

	var anteriores: Array = Global.platforms.duplicate()
	assert_eq(anteriores.size(), 3, "fixture: o passo troca tem 3 plataformas")
	_montar("subir")
	assert_eq(Global.platforms.size(), 7, "C1866: Global.platforms tem so as 7 do passo novo")
	for antiga in anteriores:
		assert_false(Global.platforms.has(antiga), "C1866: plataforma do passo anterior saiu de Global.platforms")
	assert_eq(int(_p.color), int(Enums.COLOR.AZUL), "C1866: cor da variante do passo novo (azul)")
	assert_eq(_p.global_position.x, 234.0, "C1866: x do gecko do passo novo = 264 - 30")
	assert_eq(_p.velocity, Vector2.ZERO, "C1866: velocidade zerada no passo novo")
	await wait_process_frames(2)
	for antiga in anteriores:
		assert_false(is_instance_valid(antiga), "C1866: plataforma do passo anterior liberada")


# C1867
func test_C1867_camera_nao_avanca_com_palco_montado() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	_montar("subir")
	var topo := _no_palco(180.0, 220.0)
	assert_not_null(topo, "fixture: plataforma e do palco subir")
	_p.global_position = Vector2(180.0, _p._y_no_topo(topo))
	_p.velocity = Vector2.ZERO
	assert_lt(_p.global_position.y, CameraFollow.limite_y(float(ALTURA)), "fixture: gecko acima do limite da camera")
	var gecko_antes: Vector2 = _p.global_position
	var posicoes_antes: Array[Vector2] = []
	for plataforma in Global.platforms:
		posicoes_antes.append(plataforma.global_position)
	var mundo_antes: float = _scroll.running_platforms.position.y
	for i in 10:
		await _frame()
	assert_eq(_p.global_position, gecko_antes, "C1867: o gecko nao e empurrado pela camera")
	for i in Global.platforms.size():
		assert_eq(Global.platforms[i].global_position, posicoes_antes[i], "C1867: plataforma %d do palco no mesmo lugar" % i)
	assert_eq(_scroll.running_platforms.position.y, mundo_antes, "C1867: o mundo suspenso nao sobe")


# C1868
func test_C1868_mundo_real_suspenso_nao_scrolla_nem_gera_linhas() -> void:
	await _spawn(ClassicoRule.new())
	_iniciar()
	assert_gt(_p.scroll_efetivo(), 0.0, "fixture: o Classico scrolla")
	# Logo abaixo do gatilho da proxima linha: 1 tick de scroll a criaria
	_scroll.position_scrolled = InitialRows.ESPACAMENTO - 0.01
	var mundo_plataforma: Platform = Global.platforms[0]
	_montar("cor")
	var scrolled_antes: float = _scroll.position_scrolled
	var linhas_geradas_antes: int = _scroll._rows_spawned
	var linhas_antes: int = _scroll.running_platforms.get_child_count()
	var y_antes: float = _scroll.running_platforms.position.y
	for i in 8:
		await _frame()
	await wait_process_frames(1)
	assert_eq(_scroll.position_scrolled, scrolled_antes, "C1868: position_scrolled igual antes e depois")
	assert_eq(_scroll._rows_spawned, linhas_geradas_antes, "C1868: _rows_spawned igual antes e depois")
	assert_eq(_scroll.running_platforms.get_child_count(), linhas_antes, "C1868: nenhuma linha nasceu")
	assert_eq(_scroll.running_platforms.position.y, y_antes, "C1868: o mundo nao andou")
	assert_true(_scroll.esta_suspenso(), "C1868: ScrollLevel suspenso")
	assert_false(_scroll.visible, "C1868: o mundo some atras do palco")
	assert_false(_no_espaco_de_fisica(mundo_plataforma), "C1868: o corpo de uma plataforma do mundo saiu do espaco de fisica")


# C1869
func test_C1869_restaurar_mundo_devolve_o_mundo_como_estava() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	var mundo: Array = Global.platforms.duplicate()
	var mundo_plataforma: Platform = mundo[0]
	_p.global_position = Vector2(120.0, 300.0)
	_p.velocity = Vector2(30.0, -50.0)
	_p.set_color(Enums.COLOR.VERMELHO)
	var posicao_antes: Vector2 = _p.global_position
	var cor_antes: int = int(_p.color)
	var pontos_antes: int = _stage.points
	var texto_antes: String = _stage.pointslabel.text
	_montar("troca")
	var nova := _no_palco(264.0, 420.0)
	for i in 3:
		_pisar(nova)
	assert_gt(_stage.points, pontos_antes, "fixture: a aula pontuou no palco")
	assert_gt(_stage._pousos_seguidos, 0, "fixture: ha pousos seguidos contados no palco")
	_stage.restaurar_mundo()
	assert_false(_stage.palco_montado(), "C1869: sem palco montado")
	assert_null(_stage.get_node_or_null("PalcoAula"), "C1869: o no do palco saiu da Stage")
	assert_eq(Global.platforms.size(), mundo.size(), "C1869: Global.platforms = o conjunto de antes")
	for plataforma in mundo:
		assert_true(Global.platforms.has(plataforma), "C1869: plataforma do mundo de volta em Global.platforms")
	assert_eq(_p.global_position, posicao_antes, "C1869: gecko na posicao da suspensao")
	assert_eq(int(_p.color), cor_antes, "C1869: gecko na cor da suspensao")
	assert_eq(int(Global.cor_gecko), cor_antes, "C1869: Global.cor_gecko da suspensao")
	assert_eq(_p.velocity, Vector2.ZERO, "C1869: velocidade zerada")
	assert_eq(_stage.points, pontos_antes, "C1869: os pontos da aula sumiram")
	assert_eq(maxi(_stage.points, 0), 0, "C1869: pontos 0")
	assert_eq(_stage.pointslabel.text, texto_antes, "C1869: placar como antes da aula")
	assert_eq(_stage._pousos_seguidos, 0, "C1869: sequencia de pousos zerada")
	assert_eq(Global.get_best_score(), 0, "C1869: a aula nao gravou recorde")
	assert_false(_scroll.esta_suspenso(), "C1869: ScrollLevel religado")
	assert_true(_scroll.visible, "C1869: o mundo volta a aparecer")
	assert_true(_no_espaco_de_fisica(mundo_plataforma), "C1869: o corpo da plataforma do mundo voltou ao espaco de fisica")
	await wait_process_frames(2)
	assert_false(is_instance_valid(nova), "C1869: plataforma do palco liberada")
	# Um pouso no mundo real pontua normalmente (o 1o e o ponto de partida, o 2o e o ponto real)
	_pisar(mundo_plataforma)
	assert_eq(_stage.points, 0, "C1869: 1o pouso no mundo real e o ponto de partida")
	_pisar(mundo_plataforma)
	assert_eq(_stage.points, 1, "C1869: 2o pouso no mundo real pontua")
	assert_eq(_stage.pointslabel.text, "1", "C1869: placar do mundo real")


# C1870: a mesma semente gera as mesmas linhas com e sem a aula montada e restaurada antes do scroll
func test_C1870_semente_gera_as_mesmas_linhas_depois_de_aula_montada_e_restaurada() -> void:
	var sem_aula := await _linhas_nascidas(false)
	_sv.queue_free()
	await wait_process_frames(2)
	Global.iniciado = false
	Global.platforms = []
	var com_aula := await _linhas_nascidas(true)
	var comuns := 0
	var divergentes: Array = []
	for indice in sem_aula:
		if not com_aula.has(indice):
			continue
		comuns += 1
		if com_aula[indice] != sem_aula[indice]:
			divergentes.append(indice)
	assert_eq(divergentes.size(), 0, "C1870: linhas com cores ou x diferentes depois da aula; indices divergentes: %s" % [divergentes])
	assert_gte(comuns, 3, "C1870: ao menos 3 linhas nasceram nas duas geracoes (sem aula %d, com aula %d)" % [sem_aula.size(), com_aula.size()])


# Linhas nascidas pelo scroll (indice do y local -> {tipo, plataformas}); com aula, monta e restaura o palco antes do scroll
func _linhas_nascidas(com_aula: bool) -> Dictionary:
	await _spawn(ClassicoRule.new(), SEMENTE)
	_iniciar()
	var resumos := {}
	_scroll.running_platforms.child_entered_tree.connect(
		func(linha: Node) -> void:
			linha.ready.connect(func() -> void: resumos[RowSeed.indice_do_y(linha.position.y)] = _resumir(linha))
	)
	if com_aula:
		_montar("cor")
		for i in 5:
			await _frame()
		_stage.restaurar_mundo()
	_scroll.fator_forcado = FATOR_SCROLL
	for i in TICKS_DE_SCROLL:
		await _frame()
	await wait_process_frames(1)
	return resumos


# Resumo comparavel da linha no nascimento: tipo, quantidade de plataformas e, nas estaticas, x e cor (as moveis andam e seguem o gecko)
func _resumir(linha: Node) -> Dictionary:
	var estatica: bool = linha.platform_type == Enums.PLATFORM_TYPE.STATIC
	var itens: Array = []
	for filho in linha.get_children():
		if filho is Platform:
			# Linha movel anda desde o nascimento (o x depende do instante do tick): so a quantidade entra no resumo
			var item := {}
			if estatica:
				item = {"x": filho.position.x, "cor": int(filho.color)}
			itens.append(item)
	return {"tipo": linha.platform_type, "plataformas": itens}


# C1871
func test_C1871_queda_com_palco_reposiciona_no_palco_sem_derrota_nem_recorde() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	# O mundo real tem uma ultima plataforma pisada (valida): a queda no palco nao pode voltar para ela
	var mundo_plataforma: Platform = Global.platforms[0]
	_pisar(mundo_plataforma)
	_montar("troca")
	var chao := _no_palco(96.0, 520.0)
	var pontos_antes: int = _stage.points
	var recorde_antes: int = Global.get_best_score()
	_p.jumping = false
	_p.global_position = Vector2(270.0, 720.0)
	_p.velocity = Vector2(0.0, 400.0)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_false(_p.is_end(), "C1871: sem derrota")
	assert_eq(_stage.ultimo_estado["state"], GameState.STATE_PLAYING, "C1871: a partida segue playing")
	assert_eq(_p.actual_platform, chao, "C1871: o gecko voltou a plataforma do palco sob ele (nao a `nova` mais perto)")
	assert_eq(_p.global_position.x, chao.global_position.x, "C1871: x da plataforma-alvo")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(chao), 0.01, "C1871: no topo da plataforma-alvo")
	assert_eq(_p.velocity, Vector2.ZERO, "C1871: velocidade zerada")
	assert_eq(int(_p.color), int(Enums.COLOR.VERDE), "C1871: manteve a cor da variante (a base e mel)")
	assert_false(chao.shape.disabled, "C1871: a base segue solida sob o gecko")
	assert_eq(_stage.points, pontos_antes, "C1871: a queda nao pontua")
	assert_eq(Global.get_best_score(), recorde_antes, "C1871: sem recorde")


# C1872
func test_C1872_tres_pousos_no_palco_emitem_pontuou_3_e_sem_palco_a_guarda_de_scroll_vale() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	_montar("subir")
	var a := _no_palco(150.0, 420.0)
	assert_not_null(a, "fixture: plataforma `a` do palco subir")
	assert_almost_eq(_p.scroll_efetivo(), 0.0, 0.0001, "fixture: Zen, scroll_efetivo() == 0")
	_pisar(a)
	_pisar(a)
	assert_false(_eventos.has(&"pontuou_3"), "C1872: 2 pousos ainda nao emitem")
	_pisar(a)
	assert_eq(_eventos.count(&"pontuou_3"), 1, "C1872: o 3o pouso no palco emite pontuou_3 com scroll_efetivo() == 0")

	var mundo_plataforma: Platform = _stage._mundo_salvo["plataformas"][0]
	_stage.restaurar_mundo()
	_eventos.clear()
	for i in 4:
		_pisar(mundo_plataforma)
	assert_false(_eventos.has(&"pontuou_3"), "C1872: sem palco, o Zen (scroll 0) nao conta pousos")


# C1873
func test_C1873_pouso_em_cor_diferente_reposiciona_no_chao_e_pouso_na_certa_emite() -> void:
	await _spawn(ZenRule.new())
	_iniciar(true)
	# O mundo real tem uma ultima plataforma pisada (valida): a queda no palco nao pode voltar para ela
	_pisar(Global.platforms[0])
	_montar("cor")
	var chao := _no_palco(180.0, 520.0)
	var certa := _no_palco(96.0, 420.0)
	var errada := _no_palco(270.0, 420.0)
	assert_eq(int(_p.color), int(Enums.COLOR.AMARELO), "fixture: gecko amarelo")
	assert_false(certa.shape.disabled, "fixture: `certa` (mel) e solida para o gecko amarelo")
	assert_true(errada.shape.disabled, "fixture: `errada` (gelo) e atravessavel para o gecko amarelo")
	await _ticks(10)
	assert_true(_p.is_on_floor(), "C1873: gecko assentado sobre o chao do palco")
	assert_false(_eventos.has(&"pousou_na_cor"), "C1873: posicionar o gecko nao e pouso")

	# Sobre a `errada`: o gecko atravessa, cai pela borda e volta ao chao do palco, sem `pousou_na_cor`
	_p.global_position = Vector2(270.0, errada.topo_global() - 120.0)
	_p.velocity = Vector2.ZERO
	var voltou := await _ate_voltar_da_queda(600)
	assert_true(voltou, "C1873: o gecko caiu pela borda e foi reposicionado")
	assert_eq(_p.actual_platform, chao, "C1873: reposicionado sobre o chao do palco")
	assert_almost_eq(_p.global_position.x, chao.global_position.x, 0.5, "C1873: no x do chao")
	assert_false(_p.is_end(), "C1873: sem derrota")
	assert_false(_eventos.has(&"pousou_na_cor"), "C1873: cor diferente nao emite pousou_na_cor")

	# Sobre a `certa` (mesma cor): o pouso emite `pousou_na_cor` (a guarda do reaparecimento cai no pulo; aqui, direto)
	_p.set("_guarda_reaparecimento", false)
	_p.global_position = Vector2(96.0, certa.topo_global() - 60.0)
	_p.velocity = Vector2.ZERO
	for i in 300:
		if _eventos.has(&"pousou_na_cor"):
			break
		await _ticks(1)
	assert_true(_eventos.has(&"pousou_na_cor"), "C1873: pouso na `certa` emite pousou_na_cor")
	assert_eq(_p.actual_platform, certa, "C1873: o pouso foi na `certa`")


# C1878 (borda b): fora da aula (palco sem o Pular/guarda da aula armada) o pouso na mesma plataforma segue emitindo `pousou_na_cor`
func test_C1878_fora_da_aula_pouso_no_chao_do_palco_segue_emitindo_pousou_na_cor() -> void:
	await _spawn(ZenRule.new())
	_iniciar(true)
	_montar("cor")
	var chao := _no_palco(180.0, 520.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado sobre o chao do palco")
	assert_eq(_p.actual_platform, chao, "fixture: a plataforma do gecko e o chao")
	assert_null(_p.sem_pousou_na_cor_em, "fixture: sem aula a guarda do pouso nao esta armada")
	_p.set("_guarda_reaparecimento", false)
	_p.can_change_color = true
	await _ticks(3)
	assert_true(_eventos.has(&"pousou_na_cor"), "C1878: fora da aula o pouso na mesma plataforma emite pousou_na_cor")


# Ticks ate o gecko passar da borda de baixo e ser reposicionado de volta acima dela (false = estourou o teto)
func _ate_voltar_da_queda(teto: int) -> bool:
	var passou_da_borda := false
	for i in teto:
		await _ticks(1)
		if _p.global_position.y > float(ALTURA):
			passou_da_borda = true
		elif passou_da_borda and _p.global_position.y < float(ALTURA) - 40.0:
			return true
	return false


# desmontar_palco: libera so o palco; o mundo segue suspenso e `restaurar_mundo` ainda o devolve
func test_desmontar_palco_libera_o_palco_e_o_mundo_segue_suspenso_ate_restaurar() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	var mundo: Array = Global.platforms.duplicate()
	_montar("cor")
	var do_palco: Array = Global.platforms.duplicate()
	assert_eq(do_palco.size(), 3, "fixture: o passo cor tem 3 plataformas")
	_stage.desmontar_palco()
	assert_null(_stage.get_node_or_null("PalcoAula"), "o no do palco saiu da Stage")
	assert_eq(Global.platforms.size(), 0, "Global.platforms vazio: nem palco nem mundo")
	assert_true(_stage.palco_montado(), "o mundo segue suspenso")
	assert_true(_scroll.esta_suspenso(), "ScrollLevel segue suspenso")
	await wait_process_frames(2)
	for plataforma in do_palco:
		assert_false(is_instance_valid(plataforma), "plataforma do palco liberada")
	_stage.restaurar_mundo()
	assert_eq(Global.platforms.size(), mundo.size(), "restaurar_mundo devolve o conjunto do mundo")
	assert_false(_scroll.esta_suspenso(), "ScrollLevel religado")


# A suspensao desliga o `screen_exited` dos notificadores do mundo (esconder o mundo faria o renderer libera-los) e a retomada
# os religa todos. O renderer nao roda no GUT headless: o teste confere as ligacoes, nao o sinal do renderer.
func test_suspender_desliga_screen_exited_do_mundo_e_retomar_religa() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	var notificadores: Array = _scroll.find_children("*", "VisibleOnScreenNotifier2D", true, false)
	assert_gt(notificadores.size(), 0, "fixture: o mundo tem notificadores de tela")
	var ligacoes_antes := 0
	for notificador: VisibleOnScreenNotifier2D in notificadores:
		ligacoes_antes += notificador.get_signal_connection_list("screen_exited").size()
	assert_gt(ligacoes_antes, 0, "fixture: o mundo se libera ao sair da tela")
	_montar("cor")
	var durante := 0
	for notificador: VisibleOnScreenNotifier2D in notificadores:
		durante += notificador.get_signal_connection_list("screen_exited").size()
	assert_eq(durante, 0, "suspenso: nenhum screen_exited ligado")
	_stage.restaurar_mundo()
	var depois := 0
	for notificador: VisibleOnScreenNotifier2D in notificadores:
		depois += notificador.get_signal_connection_list("screen_exited").size()
	assert_eq(depois, ligacoes_antes, "retomado: as ligacoes de antes voltaram")


# Descritores sem gecko ou sem plataforma sob ele: erro, nada muda (mundo, palco e Global.platforms)
func test_montar_palco_com_descritores_invalidos_devolve_erro_e_nao_suspende() -> void:
	await _spawn(ZenRule.new())
	_iniciar()
	var mundo: Array = Global.platforms.duplicate()
	var sem_gecko: Dictionary = _stage.montar_palco([{"id": "chao", "tipo": "plataforma", "cor": 1, "x": 180.0, "y": 520.0, "w": 120.0}])
	assert_false(sem_gecko["ok"], "sem gecko: erro")
	var sem_base: Dictionary = _stage.montar_palco([
		{"id": "chao", "tipo": "plataforma", "cor": 1, "x": 180.0, "y": 520.0, "w": 120.0},
		{"id": "gecko", "tipo": "gecko", "cor": 1, "x": 20.0, "y": 300.0},
	])
	assert_false(sem_base["ok"], "gecko sem plataforma sob ele: erro")
	assert_eq(_stage.montar_palco([])["ok"], false, "lista vazia: erro")
	assert_false(_stage.palco_montado(), "nenhum erro suspende o mundo")
	assert_eq(Global.platforms.size(), mundo.size(), "Global.platforms intacto")
	assert_false(_scroll.esta_suspenso(), "ScrollLevel intacto")
	_stage.restaurar_mundo()
	assert_eq(Global.platforms.size(), mundo.size(), "restaurar sem palco nao faz nada")


# --- f754 T24: item de power-up, plataforma que racha e borda (palco sintetico; o JSON real so muda na T25) ---


# Espiao do audio da coleta (a Stage chama `play()`)
class EspiaoAudio:
	extends Node
	var tocou: int = 0

	func play() -> void:
		tocou += 1


func _plat(id: String, familia: String, x: float, y: float, w: float) -> Dictionary:
	return {"id": id, "plataforma": familia, "x": x, "y": y, "w": w}


func _geck(sobre: String, dx: float = 0.0) -> Dictionary:
	return {"id": "gecko", "personagem": true, "variante": "amarelo", "sobre": sobre, "dx": dx}


# Stage com a partida iniciada, Player com fisica e a regra do Zen como na aula (a Stage nasce com a do modo)
func _spawn_aula() -> void:
	await _spawn(ClassicoRule.new())
	_iniciar(true)
	_stage.regra = ZenRule.new()


# Monta o palco sintetico do passo pelo `TutorialPalco` real
func _montar_passo(ensina: String, alvo: Variant, palco: Array) -> void:
	var montado := TutorialPalco.montar({"id": "sintetico", "ensina": ensina, "alvo": alvo, "palco": palco})
	assert_true(montado["ok"], "palco sintetico monta: %s" % str(montado.get("erro", "")))
	var resultado: Dictionary = _stage.montar_palco(montado["atores"])
	assert_true(resultado["ok"], "montar_palco: %s" % str(resultado.get("erro", "")))


func _palco_do_item() -> Array:
	return [
		_plat("chao", "mel", 180.0, 520.0, 120.0),
		_plat("certa", "mel", 150.0, 420.0, 104.0),
		{"id": "pocao", "sprite": "export/pocao", "clipe": "idle", "x": 150, "y": 396},
		_geck("chao"),
	]


# Palco da racha: o gecko nasce sobre a que racha (x 120) e `outra` (x 300) e onde a queda o reposiciona
func _palco_da_racha() -> Array:
	return [
		_plat("racha", "mel", 120.0, 520.0, 120.0),
		_plat("outra", "mel", 300.0, 520.0, 100.0),
		_geck("racha"),
	]


# Gecko assentado na racha e a racha pisada de verdade (o pouso do Player a faz desmoronar); devolve [racha, outra]
func _pisar_a_racha() -> Array:
	await _spawn_aula()
	_mundo_antes = Global.platforms.duplicate()
	_montar_passo("racha", "racha", _palco_da_racha())
	var racha := _no_palco(120.0, 520.0)
	var outra := _no_palco(300.0, 520.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado sobre a racha")
	_p.set("_guarda_reaparecimento", false)
	_p.can_change_color = true
	for i in 30:
		if racha.esta_desmoronando():
			break
		await _ticks(1)
	assert_true(racha.esta_desmoronando(), "fixture: o pouso na racha iniciou o desmoronamento")
	return [racha, outra]


# C1885 [mutacao]
func test_C1885_palco_com_item_poe_camaleao_na_plataforma_e_pousar_emite_pegou_power_up_e_consome() -> void:
	await _spawn_aula()
	_montar_passo("power_up", "pocao", _palco_do_item())
	var certa := _no_palco(150.0, 420.0)
	assert_eq(certa.tipo_power_up, &"camaleao", "C1885: a plataforma do palco nasce com o camaleao")
	assert_not_null(certa.icone_power_up, "C1885: o icone e filho da plataforma")
	if certa.icone_power_up != null:
		assert_eq(certa.icone_power_up.position.y, certa.linha_superficie_pes() - 11.0, "C1885: pocao apoiada na superficie")
		assert_lt(certa.icone_power_up.position.y, certa.topo_visual(), "C1885: icone acima do topo")
	assert_eq(_no_palco(180.0, 520.0).tipo_power_up, &"", "C1885: o chao nao leva item")
	await _ticks(10)
	_p.set("_guarda_reaparecimento", false)
	_p.global_position = Vector2(150.0, certa.topo_global() - 60.0)
	_p.velocity = Vector2.ZERO
	for i in 300:
		if _eventos.has(&"pegou_power_up"):
			break
		await _ticks(1)
	assert_eq(_eventos.count(&"pegou_power_up"), 1, "C1885: pousar na plataforma do item emite pegou_power_up 1x")
	assert_eq(certa.tipo_power_up, &"", "C1885: o item foi consumido")
	assert_null(certa.icone_power_up, "C1885: o icone saiu da plataforma")
	await _ticks(20)
	assert_eq(_eventos.count(&"pegou_power_up"), 1, "C1885: o item consumido nao emite de novo")


# O corpo do gecko (shape do Player) sobre o retangulo 32 x 32 do icone
func _gecko_sobre(icone: Node2D) -> bool:
	var colisao := _p.get_node("CollisionShape2D") as CollisionShape2D
	var tamanho: Vector2 = (colisao.shape as RectangleShape2D).size
	var corpo := Rect2(colisao.global_position - tamanho / 2.0, tamanho)
	var lado := Vector2.ONE * float(PowerUpIcone.LADO_PX)
	return corpo.intersects(Rect2(icone.global_position - lado / 2.0, lado))


# Gecko da cor pedida solto 60 px acima da plataforma do item
func _soltar_sobre_o_item(certa: Platform, cor: int) -> void:
	await _ticks(10)
	_p.set("_guarda_reaparecimento", false)
	_p.can_change_color = false
	_p.set_color(cor)
	_p.global_position = Vector2(certa.global_position.x, certa.topo_global() - 60.0)
	_p.velocity = Vector2.ZERO


# C5163
func test_c5163_atravessar_o_item_no_ar_com_outra_cor_nao_coleta() -> void:
	await _spawn_aula()
	_montar_passo("power_up", "pocao", _palco_do_item())
	var certa := _no_palco(150.0, 420.0)
	var icone: Node2D = certa.icone_power_up
	await _soltar_sobre_o_item(certa, Enums.COLOR.VERDE)
	assert_ne(int(certa.color), int(_p.color), "controle: a plataforma e de outra cor")
	assert_true(certa.shape.disabled, "controle: o gecko atravessa a plataforma do item")
	var sobre := 0
	for i in 60:
		if _gecko_sobre(icone):
			sobre += 1
		await _ticks(1)
	assert_gt(sobre, 0, "controle: o corpo passou sobre o icone")
	assert_gt(_p.global_position.y, certa.topo_global(), "controle: o gecko atravessou")
	assert_eq(_eventos.count(&"pegou_power_up"), 0, "passar pelo item no ar nao coleta")
	assert_eq(certa.tipo_power_up, &"camaleao", "o tipo segue na plataforma")
	assert_same(certa.icone_power_up, icone, "o icone segue presente")


# C5164
func test_c5164_queda_sobre_o_item_so_coleta_depois_do_pouso() -> void:
	await _spawn_aula()
	_montar_passo("power_up", "pocao", _palco_do_item())
	var certa := _no_palco(150.0, 420.0)
	var icone: Node2D = certa.icone_power_up
	await _soltar_sobre_o_item(certa, int(certa.color))
	var sobre_no_ar := 0
	var coletas_no_ar := 0
	for i in 300:
		if _eventos.has(&"pegou_power_up"):
			break
		await _ticks(1)
		if not _p.is_on_floor() and is_instance_valid(icone) and _gecko_sobre(icone):
			sobre_no_ar += 1
			coletas_no_ar += _eventos.count(&"pegou_power_up")
	assert_gt(sobre_no_ar, 0, "controle: houve frame no ar com o corpo sobre o icone")
	assert_eq(coletas_no_ar, 0, "nada coletado enquanto o gecko esta no ar")
	assert_eq(_eventos.count(&"pegou_power_up"), 1, "depois do pouso coleta 1x")


# C1886 [mutacao]
func test_C1886_coletar_com_palco_montado_so_da_feedback_sem_efeito() -> void:
	await _spawn_aula()
	_montar_passo("power_up", "pocao", _palco_do_item())
	var espiao := EspiaoAudio.new()
	add_child_autofree(espiao)
	_stage.powerupcollectaudio = espiao
	var brilhos: Array[Node] = []
	_stage.efeitos.child_entered_tree.connect(func(no: Node) -> void: brilhos.append(no))
	_p.power_up_coletado.emit(&"camaleao")
	assert_null(_stage.power_up_estado.ativo(), "C1886: nenhum efeito ativo no estado de power-up")
	assert_false(Global.cor_livre, "C1886: cor livre desligada")
	assert_eq(espiao.tocou, 1, "C1886: o som da coleta toca (feedback presente)")
	assert_eq(_p.sprite.animation, &"powerup", "C1886: clipe powerup do gecko (feedback presente)")
	assert_eq(brilhos.size(), 1, "C1886: o brilho nasce no Efeitos (feedback presente)")
	await _frame()
	assert_false(Global.cor_livre, "C1886: cor livre segue desligada no frame seguinte")
	_stage.restaurar_mundo()
	await _frame()
	assert_null(_stage.power_up_estado.ativo(), "C1886: nada de efeito no jogo real depois de restaurar_mundo")
	assert_false(Global.cor_livre, "C1886: cor livre desligada no jogo real")


# C1886 (achado 09 #25): modo com power-ups desligados (Puro, Zen, Diario) + palco da aula montado -> feedback sem efeito
func test_C1886_coletar_com_palco_e_power_ups_desligados_da_feedback_sem_efeito() -> void:
	await _spawn_aula()
	_stage.power_ups_habilitados = false
	_montar_passo("power_up", "pocao", _palco_do_item())
	var espiao := EspiaoAudio.new()
	add_child_autofree(espiao)
	_stage.powerupcollectaudio = espiao
	var brilhos: Array[Node] = []
	_stage.efeitos.child_entered_tree.connect(func(no: Node) -> void: brilhos.append(no))
	_p.power_up_coletado.emit(&"camaleao")
	assert_eq(espiao.tocou, 1, "C1886 power-ups desligados: o som da coleta toca com o palco montado")
	assert_eq(_p.sprite.animation, &"powerup", "C1886 power-ups desligados: clipe powerup do gecko")
	assert_eq(brilhos.size(), 1, "C1886 power-ups desligados: o brilho nasce no Efeitos")
	assert_null(_stage.power_up_estado.ativo(), "C1886 power-ups desligados: nenhum efeito ativo")
	assert_false(Global.cor_livre, "C1886 power-ups desligados: cor livre desligada")


# Borda do achado 09 #25: sem palco e com power-ups desligados a coleta segue ignorada (nem feedback nem efeito)
func test_borda_sem_palco_e_power_ups_desligados_coleta_ignorada_sem_feedback_nem_efeito() -> void:
	await _spawn_aula()
	_stage.power_ups_habilitados = false
	var espiao := EspiaoAudio.new()
	add_child_autofree(espiao)
	_stage.powerupcollectaudio = espiao
	var brilhos: Array[Node] = []
	_stage.efeitos.child_entered_tree.connect(func(no: Node) -> void: brilhos.append(no))
	_p.power_up_coletado.emit(&"camaleao")
	assert_eq(espiao.tocou, 0, "borda: sem palco e power-ups desligados nao toca o som")
	assert_eq(brilhos.size(), 0, "borda: sem palco nao ha brilho")
	assert_null(_stage.power_up_estado.ativo(), "borda: sem palco nenhum efeito ativo")
	assert_false(Global.cor_livre, "borda: cor livre desligada")


# C1887 [mutacao]
func test_C1887_plataforma_que_racha_desmorona_apos_o_atraso_fixo_e_a_sem_marca_nunca() -> void:
	await _spawn_aula()
	_montar_passo("racha", "certa", [
		_plat("chao", "mel", 180.0, 520.0, 120.0),
		_plat("certa", "mel", 150.0, 420.0, 104.0),
		_geck("chao"),
	])
	var chao := _no_palco(180.0, 520.0)
	var certa := _no_palco(150.0, 420.0)
	assert_true(certa.e_que_racha(), "C1887: a plataforma de alvo do passo racha racha")
	assert_false(chao.e_que_racha(), "C1887: a outra nao racha")
	assert_eq(_stage.ATRASO_RACHA_PALCO_S, 1.0, "C1887: atraso fixo de 1 s (ui.yaml)")
	chao.notificar_pouso()
	for i in 12:
		chao._physics_process(0.125)
	assert_false(chao.esta_desmoronando(), "C1887: plataforma sem a marca nunca racha")
	assert_false(chao.desmoronada, "C1887: plataforma sem a marca nunca cai")
	certa.notificar_pouso()
	assert_true(certa.esta_desmoronando(), "C1887: pousar na racha inicia o desmoronamento (sem erro de snapshot nulo)")
	for i in 7:
		certa._physics_process(0.125)
	assert_true(certa.esta_desmoronando(), "C1887: ainda racha antes do atraso de 1 s")
	assert_false(certa.desmoronada, "C1887: nao caiu antes do atraso")
	certa._physics_process(0.125)
	assert_true(certa.desmoronada, "C1887: cai apos ATRASO_RACHA_PALCO_S")
	assert_true(certa.shape.disabled, "C1887: a racha caida nao colide")


# C1888 [mutacao]
func test_C1888_saiu_da_que_racha_sai_1x_ao_pular_da_racha() -> void:
	var plataformas: Array = await _pisar_a_racha()
	var racha: Platform = plataformas[0]
	var outra: Platform = plataformas[1]
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 0, "C1888: parado na racha ainda nao saiu")
	# Pula da racha para a `outra`: o pulo larga a plataforma que racha
	_p.global_position = Vector2(outra.global_position.x, _p.global_position.y - 5.0)
	_p.velocity = Vector2(0.0, -300.0)
	await _ticks(3)
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 1, "C1888: pular da racha emite saiu_da_que_racha 1x")
	await _ticks(150)
	assert_true(not is_instance_valid(racha) or racha.desmoronada, "fixture: a racha ja desmoronou")
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 1, "C1888: a racha que cai depois nao emite de novo")


# C1888 [mutacao]: ficar na racha ate ela cair e concluir por queda (o passo nao remonta)
func test_C1888_saiu_da_que_racha_sai_1x_ao_cair_com_a_racha() -> void:
	await _pisar_a_racha()
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 0, "C1888: parado na racha ainda nao saiu")
	for i in 400:
		if _eventos.has(&"saiu_da_que_racha"):
			break
		await _ticks(1)
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 1, "C1888: cair com a racha emite saiu_da_que_racha 1x")
	await _ticks(200)
	assert_eq(_eventos.count(&"saiu_da_que_racha"), 1, "C1888: a queda e a conclusao: nao emite de novo nem remonta")


# C1889 [mutacao]
func test_C1889_queda_com_a_racha_reposiciona_sobre_plataforma_valida_do_palco_sem_derrota() -> void:
	var plataformas: Array = await _pisar_a_racha()
	var mundo: Array = _mundo_antes
	assert_gt(mundo.size(), 0, "fixture: o mundo real tinha plataformas")
	var outra: Platform = plataformas[1]
	var recorde_antes: int = Global.get_best_score()
	var voltou := await _ate_voltar_da_queda(900)
	assert_true(voltou, "C1889: o gecko caiu com a racha e foi reposicionado")
	await _ticks(10)
	assert_true(_p.actual_platform == outra, "C1889: sobre a plataforma valida do palco (nunca a racha desmoronada)")
	assert_almost_eq(_p.global_position.x, outra.global_position.x, 1.0, "C1889: no x da plataforma valida")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(outra), 2.0, "C1889: sobre o topo dela, nao no vazio")
	assert_false(_p.is_end(), "C1889: sem derrota")
	assert_eq(_stage.ultimo_estado["state"], GameState.STATE_PLAYING, "C1889: a partida segue playing")
	assert_eq(Global.get_best_score(), recorde_antes, "C1889: sem recorde")
	_stage.restaurar_mundo()
	assert_eq(Global.platforms.size(), mundo.size(), "C1889: restaurar_mundo devolve Global.platforms do mundo")
	for plataforma in mundo:
		assert_true(Global.platforms.has(plataforma), "C1889: plataforma do mundo de volta")
	await wait_process_frames(2)


# C1889 [mutacao]: a queda enquanto a racha ainda esta no palco (contando ou em quebra) nunca a escolhe como alvo
func test_C1889_queda_com_a_racha_ainda_em_pe_nunca_reposiciona_sobre_ela() -> void:
	var plataformas: Array = await _pisar_a_racha()
	var racha: Platform = plataformas[0]
	var outra: Platform = plataformas[1]
	var recorde_antes: int = Global.get_best_score()
	assert_true(racha.esta_desmoronando(), "fixture: a racha esta em contagem e e a base e a ultima pisada")
	_p.jumping = false
	_p.global_position = Vector2(racha.global_position.x, 720.0)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_true(_p.actual_platform == outra, "C1889: reposicionado sobre a plataforma valida do palco, nunca a racha")
	assert_false(_p.is_end(), "C1889: sem derrota")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(outra), 0.01, "C1889: no topo da plataforma valida")
	racha.desmoronada = true
	_p.global_position = Vector2(racha.global_position.x, 720.0)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_true(_p.actual_platform == outra, "C1889: com a racha desmoronada o alvo segue sendo a valida")
	assert_eq(_stage.ultimo_estado["state"], GameState.STATE_PLAYING, "C1889: a partida segue playing")
	assert_eq(Global.get_best_score(), recorde_antes, "C1889: sem recorde")
	_stage.restaurar_mundo()
	assert_eq(Global.platforms.size(), _mundo_antes.size(), "C1889: restaurar_mundo devolve Global.platforms do mundo")
	for plataforma in _mundo_antes:
		assert_true(Global.platforms.has(plataforma), "C1889: plataforma do mundo de volta")
	await wait_process_frames(2)


# C1890 [mutacao]
func test_C1890_andar_alem_de_x_360_cruza_a_borda_e_reaparece_sobre_a_volta_sem_cair() -> void:
	await _spawn_aula()
	_montar_passo("borda", null, [
		_plat("chao", "mel", 330.0, 520.0, 120.0),
		_plat("volta", "mel", 30.0, 520.0, 120.0),
		_geck("chao"),
	])
	var volta := _no_palco(30.0, 520.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado sobre o chao que passa da tela")
	assert_eq(_eventos.count(&"cruzou_a_borda"), 0, "fixture: ainda nao cruzou")
	Input.action_press("ui_right")
	for i in 300:
		if _eventos.has(&"cruzou_a_borda"):
			break
		await _ticks(1)
	Input.action_release("ui_right")
	assert_eq(_eventos.count(&"cruzou_a_borda"), 1, "C1890: andar alem de x 360 emite cruzou_a_borda 1x")
	assert_lt(_p.global_position.x, 90.0, "C1890: o gecko reaparece do outro lado, sobre a `volta`")
	await _ticks(10)
	assert_true(_p.is_on_floor(), "C1890: sobre a `volta`, sem cair")
	assert_true(_p.actual_platform == volta, "C1890: a plataforma sob o gecko e a `volta`")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(volta), 2.0, "C1890: no topo da `volta`")
	assert_eq(_eventos.count(&"cruzou_a_borda"), 1, "C1890: cruzou 1x so")


# --- f777 T1: plataforma que muda de cor e que pisca no palco (palco sintetico; o JSON real e de 10 passos desde a f777 T5) ---

const PASSO_DELTA := 0.125


func _gecko_azul(sobre: String) -> Dictionary:
	return {"id": "gecko", "personagem": true, "variante": "azul", "sobre": sobre, "dx": 0.0}


# chao (180, 520) + certa (150, 420), ambas mel; o gecko nasce no chao
func _palco_certa(gecko: Dictionary) -> Array:
	return [_plat("chao", "mel", 180.0, 520.0, 120.0), _plat("certa", "mel", 150.0, 420.0, 104.0), gecko]


func _passos(plataforma: Platform, n: int) -> void:
	for i in n:
		plataforma._physics_process(PASSO_DELTA)


# Fase fixa 2.0 s: visivel por 1.0 s (8 passos de 0.125 s), some por 1.2 s e volta no 18o passo
func _provar_some_e_volta(certa: Platform, rotulo: String) -> void:
	assert_false(certa.esta_pisca_oculta(), "%s: nasce visivel" % rotulo)
	assert_false(certa.shape.disabled, "%s: nasce solida" % rotulo)
	_passos(certa, 7)
	assert_false(certa.esta_pisca_oculta(), "%s: ainda visivel antes de 1 s" % rotulo)
	_passos(certa, 1)
	assert_true(certa.esta_pisca_oculta(), "%s: some em ate ~1 s da fase fixa" % rotulo)
	assert_true(certa.shape.disabled, "%s: invisivel = sem colisao (o gecko atravessa)" % rotulo)
	_passos(certa, 9)
	assert_true(certa.esta_pisca_oculta(), "%s: segue invisivel nos 1.2 s" % rotulo)
	_passos(certa, 1)
	assert_false(certa.esta_pisca_oculta(), "%s: volta no ciclo" % rotulo)
	assert_false(certa.shape.disabled, "%s: volta solida" % rotulo)


# C1897 [mutacao]
func test_C1897_alvo_do_muda_cor_troca_para_a_cor_do_gecko_apos_o_periodo_e_fica() -> void:
	await _spawn_aula()
	_montar_passo("muda_cor", "certa", _palco_certa(_gecko_azul("chao")))
	var certa := _no_palco(150.0, 420.0)
	var cor_familia := TutorialPalco.cor_da_familia("mel")
	var cor_gecko := TutorialPalco.cor_da_variante("azul")
	assert_ne(cor_familia, cor_gecko, "fixture: familia e gecko de cores diferentes")
	var ciclo := certa.obter_ciclo()
	assert_not_null(ciclo, "C1897: a alvo nasce com PlatformColorCycle")
	if ciclo == null:
		return
	var sequencia := ciclo.get_sequencia()
	assert_eq(sequencia.size(), 2, "C1897: sequencia de 2 cores")
	assert_eq(int(sequencia[0]), cor_familia, "C1897: 1a cor = a da familia")
	assert_eq(int(sequencia[1]), cor_gecko, "C1897: 2a cor = a da variante do gecko")
	assert_eq(int(certa.color), cor_familia, "C1897: nasce na cor da familia")
	_passos(certa, 23)
	assert_eq(int(certa.color), cor_familia, "C1897: antes do periodo a cor nao muda")
	_passos(certa, 1)
	assert_eq(int(certa.color), cor_gecko, "C1897: apos PERIODO_CICLO_PALCO_S a cor e a do gecko")
	_passos(certa, 100)
	assert_eq(int(certa.color), cor_gecko, "C1897: fica na cor do gecko (nao volta a ciclar)")


# C1898 [mutacao]
func test_C1898_alvo_do_pisca_nasce_visivel_some_e_volta_no_ciclo() -> void:
	await _spawn_aula()
	_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
	var certa := _no_palco(150.0, 420.0)
	assert_eq(int(certa.color), TutorialPalco.cor_da_variante("amarelo"), "fixture: alvo da cor do gecko (solida quando visivel)")
	var pisca := certa.obter_pisca()
	assert_not_null(pisca, "C1898: a alvo nasce com PlatformBlink")
	if pisca == null:
		return
	assert_eq(pisca.get_fase(), _stage.FASE_PISCA_PALCO_S, "C1898: fase fixa")
	_provar_some_e_volta(certa, "C1898")


# C1899 [mutacao]
func test_C1899_so_a_alvo_cicla_ou_pisca_e_passo_sem_a_marca_nunca() -> void:
	await _spawn_aula()
	_montar_passo("muda_cor", "certa", _palco_certa(_gecko_azul("chao")))
	assert_null(_no_palco(180.0, 520.0).obter_ciclo(), "C1899: o chao do muda_cor nao cicla")
	assert_null(_no_palco(180.0, 520.0).obter_pisca(), "C1899: o chao do muda_cor nao pisca")
	assert_null(_no_palco(150.0, 420.0).obter_pisca(), "C1899: a alvo do muda_cor nao pisca")
	_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
	assert_null(_no_palco(180.0, 520.0).obter_ciclo(), "C1899: o chao do pisca nao cicla")
	assert_null(_no_palco(180.0, 520.0).obter_pisca(), "C1899: o chao do pisca nao pisca")
	assert_null(_no_palco(150.0, 420.0).obter_ciclo(), "C1899: a alvo do pisca nao cicla")
	for ensina: String in ["racha", "power_up", "cor", "troca"]:
		_montar_passo(ensina, "certa", _palco_certa(_geck("chao")))
		for plataforma in Global.platforms:
			assert_null(plataforma.obter_ciclo(), "C1899: passo %s nunca cicla" % ensina)
			assert_null(plataforma.obter_pisca(), "C1899: passo %s nunca pisca" % ensina)


# C1900 [mutacao]
func test_C1900_alvo_invalido_em_muda_cor_e_pisca_devolve_erro_nomeado_sem_ator_solto() -> void:
	for ensina: String in ["muda_cor", "pisca"]:
		var montado := TutorialPalco.montar({"id": "sintetico", "ensina": ensina, "alvo": "fantasma", "palco": _palco_certa(_geck("chao"))})
		assert_false(montado["ok"], "C1900: alvo ausente de %s = erro" % ensina)
		assert_true(str(montado.get("erro", "")).contains("sintetico"), "C1900: erro com o id do passo: %s" % str(montado.get("erro", "")))
		assert_true(str(montado.get("erro", "")).contains(ensina), "C1900: erro nomeia %s: %s" % [ensina, str(montado.get("erro", ""))])
		assert_false(montado.has("atores"), "C1900: nenhum ator devolvido")


# C1901 [mutacao]
func test_C1901_relogio_do_pisca_corre_na_aula_com_regra_zen_sem_derrota_desligada() -> void:
	await _spawn_aula()
	assert_true(_stage.regra is ZenRule, "C1901: a aula roda na regra Zen")
	assert_false(Global.sem_derrota, "C1901: Global.sem_derrota falso")
	assert_true(Global.is_iniciado(), "C1901: partida iniciada")
	_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
	_provar_some_e_volta(_no_palco(150.0, 420.0), "C1901")


# C1902 [mutacao]
func test_C1902_modificadores_saem_com_o_palco_e_o_mundo_real_volta_sem_eles() -> void:
	await _spawn_aula()
	_mundo_antes = Global.platforms.duplicate()
	_montar_passo("muda_cor", "certa", _palco_certa(_gecko_azul("chao")))
	var ciclando := _no_palco(150.0, 420.0)
	_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
	var piscando := _no_palco(150.0, 420.0)
	assert_not_null(piscando.obter_pisca(), "fixture: o palco do pisca tem a piscante")
	await get_tree().process_frame
	assert_false(is_instance_valid(ciclando), "C1902: o palco trocado libera a que ciclava")
	_stage.restaurar_mundo()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(is_instance_valid(piscando), "C1902: a plataforma do palco sai com ele (nao vaza)")
	assert_eq(Global.platforms.size(), _mundo_antes.size(), "C1902: Global.platforms volta ao conjunto de antes")
	for plataforma in _mundo_antes:
		assert_true(Global.platforms.has(plataforma), "C1902: plataforma do mundo real de volta")
	for plataforma in Global.platforms:
		assert_null(plataforma.obter_ciclo(), "C1902: nenhuma plataforma do mundo com PlatformColorCycle")
		assert_null(plataforma.obter_pisca(), "C1902: nenhuma plataforma do mundo com PlatformBlink")


# C1903 [mutacao]
func test_C1903_montagens_repetidas_sao_iguais_e_nao_consomem_a_rng_global() -> void:
	await _spawn_aula()
	var fases: Array[float] = []
	var sequencias: Array[Array] = []
	for i in 2:
		_montar_passo("muda_cor", "certa", _palco_certa(_gecko_azul("chao")))
		sequencias.append(Array(_no_palco(150.0, 420.0).obter_ciclo().get_sequencia()))
		_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
		fases.append(_no_palco(150.0, 420.0).obter_pisca().get_fase())
	assert_eq(sequencias[0], sequencias[1], "C1903: mesma sequencia nas duas montagens")
	assert_eq(sequencias[0].size(), 2, "C1903: sequencia fixa de 2 cores (sem sorteio)")
	assert_eq(fases[0], fases[1], "C1903: mesma fase nas duas montagens")
	assert_eq(fases[0], _stage.FASE_PISCA_PALCO_S, "C1903: fase = FASE_PISCA_PALCO_S")
	_stage.restaurar_mundo()
	seed(SEMENTE)
	_montar_passo("racha", "certa", _palco_certa(_geck("chao")))
	_stage.restaurar_mundo()
	var esperado := randi()
	seed(SEMENTE)
	_montar_passo("muda_cor", "certa", _palco_certa(_gecko_azul("chao")))
	_montar_passo("pisca", "certa", _palco_certa(_geck("chao")))
	_stage.restaurar_mundo()
	assert_eq(randi(), esperado, "C1903: montar e restaurar o palco nao consome a RNG global")


# C1904 [it]
func test_C1904_constantes_do_palco_batem_com_a_curva_de_dificuldade() -> void:
	var curva: Resource = load("res://ressources/curva_dificuldade.tres")
	var estagios: Array = curva.estagios
	var estagio_final: Resource = estagios[estagios.size() - 1]
	var stage_script: GDScript = load("res://scenes/Stage.gd")
	assert_eq(stage_script.PERIODO_CICLO_PALCO_S, float(estagio_final.periodo_ciclo), "C1904: periodo do ciclo")
	assert_eq(stage_script.DURACAO_VISIVEL_PALCO_S, float(estagio_final.duracao_visivel), "C1904: duracao visivel")
	assert_eq(stage_script.DURACAO_INVISIVEL_PALCO_S, float(estagio_final.duracao_invisivel), "C1904: duracao invisivel")
	assert_eq(stage_script.AVISO_PISCA_PALCO_S, float(estagio_final.aviso_pisca), "C1904: aviso do pisca")


# f777 T2: palco do passo muda_cor/pisca (chao mel + alvo, gecko amarelo sobre o chao). A guarda do passo e armada como na
# apresentacao (o palco sintetico nao passa pelo runner). Cada pouso sorteia a cor do gecko: a cor e reposta antes do pouso.
func _armar_pouso_do_passo(id_passo: String) -> void:
	_stage._armar_guarda_do_passo(id_passo)
	_p.set("_guarda_reaparecimento", false)
	_p.can_change_color = true


# C1905 [mutacao]
func test_C1905_pouso_na_alvo_da_cor_do_gecko_conclui_muda_cor_e_na_base_nao() -> void:
	await _spawn_aula()
	_montar_passo("muda_cor", "certa", [_plat("chao", "mel", 180.0, 520.0, 120.0), _plat("certa", "gelo", 150.0, 420.0, 104.0), _geck("chao")])
	_stage._armar_guarda_do_passo("muda_cor")
	var chao := _no_palco(180.0, 520.0)
	var certa := _no_palco(150.0, 420.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado no chao do palco")
	# O relogio do ciclo troca a alvo para a cor do gecko (amarelo) em PERIODO_CICLO_PALCO_S
	for i in 2500:
		if int(certa.color) == int(Enums.COLOR.AMARELO):
			break
		await _ticks(1)
	assert_eq(int(certa.color), int(Enums.COLOR.AMARELO), "fixture: a alvo trocou para a cor do gecko")
	# Pouso de volta na plataforma de partida, de cor igual a do gecko: nao conclui
	_p.set_color(Enums.COLOR.AMARELO)
	_armar_pouso_do_passo("muda_cor")
	await _ticks(3)
	assert_eq(_p.actual_platform, chao, "fixture: pousou na base")
	assert_false(_eventos.has(&"pousou_na_cor"), "C1905: pouso na plataforma de partida nao conclui muda_cor")
	# Pouso na alvo ja trocada para a cor do gecko: conclui
	_p.set_color(Enums.COLOR.AMARELO)
	_p.global_position = Vector2(150.0, certa.topo_global() - 60.0)
	_p.velocity = Vector2.ZERO
	await _ticks(2)
	assert_false(_p.is_on_floor(), "fixture: gecko no ar antes de cair na alvo")
	_armar_pouso_do_passo("muda_cor")
	for i in 300:
		if _eventos.has(&"pousou_na_cor"):
			break
		await _ticks(1)
	assert_true(_eventos.has(&"pousou_na_cor"), "C1905: pouso na alvo da cor do gecko conclui muda_cor")
	assert_eq(_p.actual_platform, certa, "C1905: o pouso foi na alvo")


# C1906 [mutacao]
func test_C1906_pouso_na_alvo_visivel_conclui_pisca_e_de_volta_no_chao_nao() -> void:
	await _spawn_aula()
	_montar_passo("pisca", "certa", [_plat("chao", "mel", 180.0, 520.0, 120.0), _plat("certa", "mel", 150.0, 420.0, 104.0), _geck("chao")])
	_stage._armar_guarda_do_passo("pisca")
	var chao := _no_palco(180.0, 520.0)
	var certa := _no_palco(150.0, 420.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado no chao do palco")
	# Pouso de volta no chao: nao conclui
	_p.set_color(Enums.COLOR.AMARELO)
	_armar_pouso_do_passo("pisca")
	await _ticks(3)
	assert_eq(_p.actual_platform, chao, "fixture: pousou no chao")
	assert_false(_eventos.has(&"pousou_na_cor"), "C1906: pouso de volta no chao nao conclui pisca")
	# Pouso na alvo visivel: conclui
	assert_false(certa.esta_pisca_oculta(), "fixture: a alvo esta visivel no pouso")
	_p.set_color(Enums.COLOR.AMARELO)
	_p.global_position = Vector2(150.0, certa.topo_global() - 60.0)
	_p.velocity = Vector2.ZERO
	# Ja no ar antes de armar o pouso: o `is_on_floor` do quadro anterior (ainda no chao) pousaria de volta na base
	await _ticks(2)
	assert_false(_p.is_on_floor(), "fixture: gecko no ar antes de cair na alvo")
	_armar_pouso_do_passo("pisca")
	for i in 300:
		if _eventos.has(&"pousou_na_cor"):
			break
		await _ticks(1)
	assert_true(_eventos.has(&"pousou_na_cor"), "C1906: pouso na alvo visivel conclui pisca")
	assert_eq(_p.actual_platform, certa, "C1906: o pouso foi na alvo")


# C1907: queda fora do palco (o gecko atravessa a alvo de outra cor) reposiciona sobre a base do palco, sem derrota nem recorde,
# e o passo segue (a alvo continua no palco e o passo nao remonta)
func test_C1907_queda_fora_do_palco_reposiciona_na_base_sem_derrota_nem_recorde_e_o_passo_continua() -> void:
	await _spawn_aula()
	_montar_passo("muda_cor", "certa", [_plat("chao", "mel", 180.0, 520.0, 120.0), _plat("certa", "gelo", 150.0, 420.0, 104.0), _geck("chao")])
	_stage._armar_guarda_do_passo("muda_cor")
	var chao := _no_palco(180.0, 520.0)
	await _ticks(10)
	assert_true(_p.is_on_floor(), "fixture: gecko assentado no chao do palco")
	var pontos_antes: int = _stage.points
	var recorde_antes: int = Global.get_best_score()
	_p.jumping = false
	_p.global_position = Vector2(270.0, 720.0)
	_p.velocity = Vector2(0.0, 400.0)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_false(_p.is_end(), "C1907: sem derrota")
	assert_eq(_stage.ultimo_estado["state"], GameState.STATE_PLAYING, "C1907: a partida segue playing")
	assert_eq(_p.actual_platform, chao, "C1907: reposicionado sobre a base do palco")
	assert_almost_eq(_p.global_position.y, _p._y_no_topo(chao), 0.01, "C1907: no topo da base")
	assert_eq(_stage.points, pontos_antes, "C1907: a queda nao pontua")
	assert_eq(Global.get_best_score(), recorde_antes, "C1907: sem recorde")
	assert_false(_eventos.has(&"pousou_na_cor"), "C1907: a queda nao conclui o passo")
	assert_true(_stage.palco_montado(), "C1907: o palco segue montado")
	assert_not_null(_no_palco(150.0, 420.0), "C1907: a alvo segue no palco (o passo nao remonta)")


# --- f769 T13: suspender/retomar o mundo nao gera plataforma extra nas linhas moveis ---

const TICKS_APOS_RETOMAR := 40


# Linhas moveis do mundo (as estaticas nao geram) e a contagem de plataformas de cada uma
func _contagem_por_linha_movel() -> Dictionary:
	var contagem := {}
	for linha in _scroll.running_platforms.get_children():
		if linha.platform_type == Enums.PLATFORM_TYPE.STATIC:
			continue
		var n := 0
		for filho in linha.get_children():
			if filho is Platform and not filho.is_queued_for_deletion():
				n += 1
		contagem[linha] = n
	return contagem


# Pares da mesma linha movel com |dx| < largura (plataformas sobrepostas); devolve os pares como texto
func _pares_sobrepostos() -> Array:
	var pares: Array = []
	for linha in _scroll.running_platforms.get_children():
		if linha.platform_type == Enums.PLATFORM_TYPE.STATIC:
			continue
		var plataformas: Array = []
		for filho in linha.get_children():
			if filho is Platform and not filho.is_queued_for_deletion():
				plataformas.append(filho)
		for i in plataformas.size():
			for j in range(i + 1, plataformas.size()):
				var largura: float = (plataformas[i].shape.shape as RectangleShape2D).size.x
				if absf(plataformas[i].position.x - plataformas[j].position.x) < largura:
					pares.append("%s: x=%.1f e x=%.1f" % [linha.name, plataformas[i].position.x, plataformas[j].position.x])
	return pares


func _provar_sem_plataforma_extra(antes: Dictionary, rotulo: String) -> void:
	var depois := _contagem_por_linha_movel()
	var comparadas := 0
	for linha in antes:
		if not depois.has(linha):
			continue
		comparadas += 1
		assert_eq(depois[linha], antes[linha], "%s: contagem de plataformas da linha %s igual a de antes" % [rotulo, linha.name])
	assert_gt(comparadas, 0, "%s: ao menos uma linha movel comparada" % rotulo)
	assert_eq(_pares_sobrepostos().size(), 0, "%s: plataformas sobrepostas na mesma linha: %s" % [rotulo, _pares_sobrepostos()])


# C1941 [mutacao]
func test_C1941_montar_palco_e_restaurar_mundo_nao_gera_plataforma_extra_nem_sobreposta_na_linha_movel() -> void:
	await _spawn(ClassicoRule.new(), SEMENTE)
	_iniciar()
	await _ticks(2)
	var antes := _contagem_por_linha_movel()
	assert_gt(antes.size(), 0, "fixture: o Classico tem linha movel")
	assert_eq(_pares_sobrepostos().size(), 0, "fixture: nenhuma sobreposicao antes da aula")
	_montar("cor")
	await _ticks(3)
	_stage.restaurar_mundo()
	await _ticks(TICKS_APOS_RETOMAR)
	_provar_sem_plataforma_extra(antes, "C1941")


# C1942
func test_C1942_aula_aberta_pelo_menu_concluida_nao_gera_plataforma_extra_nem_sobreposta_na_partida_real() -> void:
	await _spawn(ClassicoRule.new(), SEMENTE)
	# Tempo de menu: as linhas moveis ja andam e as plataformas ja cruzam o CheckGenerate antes do Play
	await _ticks(30)
	assert_eq(Global.get_modo_jogo(), GameModes.ID_CLASSICO, "fixture: o modo salvo e o Classico")
	var antes := _contagem_por_linha_movel()
	assert_gt(antes.size(), 0, "fixture: o Classico tem linha movel")
	_stage._ver_tutorial()
	assert_true(_stage._aula_reaberta or _stage.aula_aberta(), "fixture: Ver tutorial pediu a aula")
	_p.set_physics_process(false)
	await _ticks(2)
	assert_true(_stage.aula_aberta(), "fixture: a aula abriu pelo caminho do menu")
	_montar("cor")
	await _ticks(3)
	_stage._encerrar_aula(false)
	await _ticks(TICKS_APOS_RETOMAR)
	assert_false(_stage.aula_aberta(), "fixture: a aula terminou")
	_provar_sem_plataforma_extra(antes, "C1942")
