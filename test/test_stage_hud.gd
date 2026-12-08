extends GutTest

# T4 (f410): HUD (Pontos) e menu (Play, Last, Best) ancorados no topo da safe area injetada por apply_layout.
# f565 T4: escala 2x (viewport logico 360x640).
const STAGE := "res://scenes/Stage.tscn"
const STAGE_SCRIPT := preload("res://scenes/Stage.gd")
var _stage: Node

func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false

func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false

func _spawn_stage(size: Vector2, safe: Rect2) -> void:
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	_stage.apply_layout(size, safe)

func _rect(nome: String) -> Rect2:
	return (_stage.get_node("CanvasLayer/" + nome) as Control).get_global_rect()

func _free_stage() -> void:
	_stage.queue_free()
	await wait_frames(1)

# C72: com safe.position.y = 0 o menu ocupa os y da tabela da spec 5.3 em 360x640 (Play y 260), valores literais da tabela.
func test_menu_mantem_y_de_360x640_sem_safe_area() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_eq(MenuLayout.PLAY_TAMANHO, Vector2(296.0, 72.0), "Play 296x72 da tabela")
	assert_almost_eq(_rect("Play").position.y, 260.0, 0.001, "Play top")
	assert_almost_eq(_rect("Play").end.y, 332.0, 0.001, "Play bottom (72 px, a margem de conteudo zerada nao deixa o texto crescer o botao)")
	# f751 T2: card 296x84 em base-168 (y 472); Last e Best 280x27 (passo do estilo `placa`) a 15 e 42 px do topo do card
	assert_almost_eq(_rect("Last").position.y, 487.0, 0.001, "Last top")
	assert_almost_eq(_rect("Last").end.y, 514.0, 0.001, "Last bottom")
	assert_almost_eq(_rect("Best").position.y, 514.0, 0.001, "Best top")
	assert_almost_eq(_rect("Best").end.y, 541.0, 0.001, "Best bottom")

# C73: safe area com position.y = 60 (U = 580): Pontos desloca 60; o Play e o card, ancorados no fim da safe area em
# 360x640, ficam onde estavam; o Logo (y=44 abaixo do topo, limitado pela folga ate o Modo) desloca 16 (de 44 para 60: vao de 8 ate o Modo).
func test_safe_area_desloca_o_hud_e_o_logo_e_o_menu_fica_ancorado_no_play() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var base := {}
	for nome in ["Pontos", "Logo", "Play", "Last", "Best"]:
		base[nome] = _rect(nome)
	_stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 60.0, 360.0, 580.0))
	for nome in ["Pontos", "Logo", "Play", "Last", "Best"]:
		var antes: Rect2 = base[nome]
		var depois := _rect(nome)
		var deslocamento: float = 60.0 if nome == "Pontos" else (16.0 if nome == "Logo" else 0.0)
		assert_almost_eq(depois.position.y - antes.position.y, deslocamento, 0.001, "%s desloca %s" % [nome, deslocamento])
		assert_almost_eq(depois.size.y, antes.size.y, 0.001, "%s mantem a altura" % nome)
		assert_almost_eq(depois.position.x, antes.position.x, 0.001, "%s mantem x" % nome)
	assert_gte(_rect("Pontos").position.y, 60.0, "Pontos dentro da safe area")

# C74 / C826: tudo contido na area visivel e na safe area; Play/FaixaPlacar/Last/Best sem sobreposicao indevida.
func test_retangulos_contidos_e_menu_sem_sobreposicao() -> void:
	for tamanho in [Vector2(360.0, 800.0), Vector2(360.0, 640.0)]:
		var safe := Rect2(0.0, 60.0, tamanho.x, tamanho.y - 60.0)
		_spawn_stage(tamanho, safe)
		var visivel := Rect2(Vector2.ZERO, tamanho)
		for nome in ["Pontos", "Play", "FaixaPlacar", "Last", "Best"]:
			assert_true(visivel.encloses(_rect(nome)), "%s na area visivel %s" % [nome, tamanho])
			assert_true(safe.encloses(_rect(nome)), "%s na safe area %s" % [nome, tamanho])
		assert_false(_rect("Play").intersects(_rect("FaixaPlacar")), "Play x FaixaPlacar")
		assert_false(_rect("Play").intersects(_rect("Last")), "Play x Last")
		assert_false(_rect("Play").intersects(_rect("Best")), "Play x Best")
		assert_false(_rect("Last").intersects(_rect("Best")), "Last x Best")
		assert_true(_rect("FaixaPlacar").encloses(_rect("Last")), "FaixaPlacar cobre Last")
		assert_true(_rect("FaixaPlacar").encloses(_rect("Best")), "FaixaPlacar cobre Best")
		await _free_stage()

# C75: borda direita do Pontos acompanha a largura visivel (360 -> 480).
func test_pontos_acompanha_a_borda_direita() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var margem_360 := 360.0 - _rect("Pontos").end.x
	_stage.apply_layout(Vector2(480.0, 640.0), Rect2(0.0, 0.0, 480.0, 640.0))
	assert_almost_eq(480.0 - _rect("Pontos").end.x, margem_360, 0.001, "mesma margem a direita")
	assert_gt(_rect("Pontos").end.x, 360.0, "borda direita passou de 360")
	assert_lte(_rect("Pontos").end.x, 480.0, "dentro da largura visivel")

# C76: Play centrado horizontalmente na largura visivel.
func test_play_centrado_na_largura_visivel() -> void:
	for largura in [360.0, 480.0]:
		_spawn_stage(Vector2(largura, 640.0), Rect2(0.0, 0.0, largura, 640.0))
		assert_almost_eq(_rect("Play").get_center().x, largura / 2.0, 0.001, "Play centrado em %s" % largura)
		await _free_stage()

# C827 [mutacao]: Diario bloqueado: "Ja jogado hoje" na fonte 32 (medida, nao constante) cabe no Play estendido (296).
func test_c827_texto_do_dia_na_fonte_32_cabe_em_play_width_dia() -> void:
	assert_eq(STAGE_SCRIPT.TAMANHO_TEXTO_DIA, UiHelpers.TAMANHO_TEXTO, "texto do dia usa TAMANHO_TEXTO (27)")
	assert_eq(MenuLayout.PLAY_TAMANHO_ESTENDIDO.x, 296.0, "Play estendido do dia tem 296 px")
	var largura: float = UiHelpers.FONTE.get_string_size(
		STAGE_SCRIPT.TEXTO_DIA_JA_JOGADO, HORIZONTAL_ALIGNMENT_LEFT, -1, STAGE_SCRIPT.TAMANHO_TEXTO_DIA
	).x
	assert_lte(largura, MenuLayout.PLAY_TAMANHO_ESTENDIDO.x, "texto do dia (%s px) cabe no Play estendido" % largura)

# C1113 [mutacao]: Pontos oculto no menu (started == false) e visivel com started == true.
func test_c1113_pontos_oculto_no_menu_e_visivel_com_a_partida_iniciada() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_false(_stage.started, "fixture: Stage nasce no menu")
	assert_false(_stage.pointslabel.visible, "Pontos oculto no menu")
	_stage._on_Play_button_down()
	assert_true(_stage.started, "o Play inicia a partida")
	assert_true(_stage.pointslabel.visible, "Pontos visivel com started == true")

func _logo() -> Control:
	return _stage.get_node("CanvasLayer/Logo") as Control

# C1132 [mutacao]: Logo visivel exatamente quando o Play do menu esta visivel: so no menu.
func test_c1132_logo_visivel_no_menu_e_oculto_com_a_partida_em_curso() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_true(_logo().visible, "Logo visivel no menu")
	assert_eq(_logo().visible, _stage.playbutton.visible, "Logo segue a visibilidade do Play no menu")
	_stage._on_Play_button_down()
	assert_true(_stage.started, "fixture: partida iniciada")
	assert_false(_logo().visible, "Logo oculto com a partida em curso")
	assert_eq(_logo().visible, _stage.playbutton.visible, "Logo segue a visibilidade do Play com a partida em curso")

# C1132: com a pausa aberta o Logo segue oculto.
func test_c1132_logo_oculto_com_a_pausa_aberta() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_stage._on_Play_button_down()
	assert_true(_stage._pausar(), "fixture: a pausa abriu")
	assert_false(_logo().visible, "Logo oculto com a pausa aberta")
	get_tree().paused = false

# C1132: com o seletor de modos aberto o Logo some e volta ao fechar.
func test_c1132_logo_oculto_com_o_seletor_de_modos_aberto() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_stage._abrir_modos_do_menu()
	assert_true(_stage.modos_screen.esta_aberta(), "fixture: seletor aberto")
	assert_false(_logo().visible, "Logo oculto com o seletor aberto")
	assert_eq(_logo().visible, _stage.playbutton.visible, "Logo segue a visibilidade do Play com o seletor aberto")
	_stage._fechar_modos(GameModes.de_id(Global.get_modo_jogo()))
	assert_true(_logo().visible, "Logo volta ao fechar o seletor")

# C1132: com as Opcoes do menu abertas o Logo some e volta ao voltar.
func test_c1132_logo_oculto_com_as_opcoes_do_menu_abertas() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_stage._abrir_opcoes_do_menu()
	assert_true(_stage.options_screen.esta_aberta(), "fixture: Opcoes abertas")
	assert_false(_logo().visible, "Logo oculto com as Opcoes do menu abertas")
	_stage.options_screen.voltar.emit()
	assert_true(_logo().visible, "Logo volta ao voltar das Opcoes")

# C1132: no tutorial (aberto ao iniciar a 1a partida) o Logo segue oculto.
func test_c1132_logo_oculto_no_tutorial() -> void:
	Global.tutorial_visto_espelho = false
	Global.toque_detectado = true
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_stage._on_Play_button_down()
	Global.toque_detectado = false
	assert_true(_stage.aula_aberta(), "fixture: o tutorial abriu")
	assert_false(_logo().visible, "Logo oculto com o tutorial aberto")

# C1132: depois do game over a Stage recarregada nasce no menu com o Logo visivel.
func test_c1132_logo_volta_ao_menu_apos_o_game_over() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	_stage._on_Play_button_down()
	assert_false(_logo().visible, "fixture: Logo oculto na partida")
	await _free_stage()
	Global.iniciado = false
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_false(_stage.started, "a Stage nova nasce no menu")
	assert_true(_logo().visible, "Logo visivel na Stage nova")

# C1112: Play 296x72 normal e com "Ja jogado hoje" (desabilitado) na Stage real, centrado na largura util.
func test_c1112_play_da_stage_tem_296x72_normal_e_no_estado_do_dia() -> void:
	_spawn_stage(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_eq(_rect("Play"), Rect2(32.0, 260.0, 296.0, 72.0), "Play normal x[32,328] y[260,332]")
	_stage._ui_dia_bloqueada = true
	_stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_eq(_rect("Play"), Rect2(32.0, 260.0, 296.0, 72.0), "Play estendido x[32,328] y[260,332]")

# C829: faixa de derrota 360x40 em (180, 660) e a ponte publica a largura jogavel 360.
func test_c829_check_player_2x_e_ponte_publica_largura_360() -> void:
	_stage = add_child_autofree(load(STAGE).instantiate())
	var colisao: CollisionShape2D = _stage.get_node("CheckPlayer/CollisionShape2D")
	assert_eq(colisao.position, Vector2(180.0, 660.0), "CheckPlayer em (180, 660)")
	assert_eq((colisao.shape as RectangleShape2D).size, Vector2(360.0, 40.0), "CheckPlayer 360x40")
	assert_eq(STAGE_SCRIPT.CHECK_THICKNESS, 40.0, "CHECK_THICKNESS = 40")
	assert_eq(float(PlayArea.LARGURA), 360.0, "PlayArea.LARGURA = 360 (valor passado a ponte)")
	var fonte: String = FileAccess.get_file_as_string("res://scenes/Stage.gd")
	assert_ne(fonte.find("float(PlayArea.LARGURA)"), -1, "a ponte segue passando float(PlayArea.LARGURA)")
