extends GutTest

# No menu so o Play (toque, clique, foco + aceitar) e a acao `jump` iniciam a partida (Stage real + TouchControls): 1 unica
# vez, sem virar tap de jogo e sem agir na derrota. Toque fora dos botoes nao inicia.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const FORA_DOS_BOTOES := Vector2(20.0, 100.0)

var _inicios: int = 0


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_inicios = 0


func after_each() -> void:
	for acao in ["jump", "ui_left", "ui_right"]:
		Input.action_release(acao)
	Global.platforms = []
	Global.iniciado = false


var _viu_jump: bool = false
var _viu_esquerda: bool = false


func _amostrar_acoes() -> void:
	_viu_jump = _viu_jump or Input.is_action_pressed("jump")
	_viu_esquerda = _viu_esquerda or Input.is_action_pressed("ui_left")


func _contar_inicio() -> void:
	_inicios += 1


func _novo_stage() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	stage.partida_iniciada.connect(_contar_inicio)
	await wait_frames(2)
	return stage


func _toque(pressionado: bool, pos: Vector2) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_frames(2)


func _clique(pressionado: bool, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressionado
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_frames(2)


func _centro_play(stage: Node) -> Vector2:
	return (stage.playbutton as Control).get_global_rect().get_center()


# C1133 [mutacao]: toque e clique fora dos retangulos de Play/Modo/Opcoes nao iniciam a partida
func test_c1133_toque_e_clique_fora_dos_botoes_no_menu_nao_iniciam_a_partida() -> void:
	var stage := await _novo_stage()
	assert_false(stage.started, "nasce no menu")
	assert_false(stage.playbutton.get_global_rect().has_point(FORA_DOS_BOTOES), "fixture: o ponto esta fora do Play")
	assert_false(stage.modo_botao.rect_botao().has_point(FORA_DOS_BOTOES), "fixture: o ponto esta fora do Modo")
	assert_false(stage.opcoes_botao.rect_botao().has_point(FORA_DOS_BOTOES), "fixture: o ponto esta fora do Opcoes")
	await _toque(true, FORA_DOS_BOTOES)
	await _toque(false, FORA_DOS_BOTOES)
	assert_false(stage.started, "toque fora dos botoes nao inicia")
	await _clique(true, FORA_DOS_BOTOES)
	await _clique(false, FORA_DOS_BOTOES)
	assert_false(stage.started, "clique fora dos botoes nao inicia")
	assert_false(Global.is_iniciado(), "Global segue nao iniciado")
	assert_eq(_inicios, 0, "nenhum partida_iniciada")


# C1133 [mutacao]: o toque dentro do Play inicia
func test_c1133_toque_dentro_do_play_inicia_a_partida() -> void:
	var stage := await _novo_stage()
	# A janela raiz do GUT headless mede 64x64 e nao faz o hit-test da GUI: o que o toque/clique no Play faz na engine
	# (o botao emite button_down, ligado a Stage na cena) e entregue direto pelo sinal.
	assert_true(stage.playbutton.get_global_rect().has_point(_centro_play(stage)), "fixture: o ponto e o centro do Play")
	stage.playbutton.button_down.emit()
	assert_true(stage.started, "o Play inicia")
	assert_true(Global.is_iniciado(), "Global marcado como iniciado")


# C1133 [mutacao]: a acao `jump` (teclado) inicia
func test_c1133_acao_jump_inicia_a_partida() -> void:
	var stage := await _novo_stage()
	Input.action_press("jump")
	await wait_process_frames(3)
	assert_true(stage.started, "jump inicia")


func test_toque_sobre_o_play_inicia_uma_unica_vez() -> void:
	var stage := await _novo_stage()
	await _toque(true, _centro_play(stage))
	stage._on_Play_button_down()  # button_down emulado do mesmo toque
	assert_eq(_inicios, 1, "inicio conta uma unica vez")
	await _toque(false, Vector2(20.0, 100.0))


func test_play_button_down_duas_vezes_inicia_uma_vez() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	stage._on_Play_button_down()
	assert_eq(_inicios, 1, "guarda de started")


func test_toque_que_inicia_nao_vira_pulo() -> void:
	var stage := await _novo_stage()
	_viu_jump = false
	_viu_esquerda = false
	var centro := _centro_play(stage)
	get_tree().physics_frame.connect(_amostrar_acoes)
	# O toque chega primeiro a TouchControls (inerte, partida ainda nao iniciada) e depois o Play emite button_down
	await _toque(true, centro)
	stage.playbutton.button_down.emit()
	await _toque(false, centro)
	await wait_physics_frames(6)
	get_tree().physics_frame.disconnect(_amostrar_acoes)
	assert_true(stage.started, "partida iniciou")
	assert_false(_viu_jump, "o toque que inicia nao pressiona jump")
	assert_false(_viu_esquerda, "nem anda para o lado")


# C1134: com a partida em curso o toque segue para o controle de jogo como antes (nao reinicia nem pausa)
func test_c1134_toque_com_partida_em_curso_segue_para_o_controle_sem_reiniciar_nem_pausar() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_eq(_inicios, 1, "fixture: partida iniciada uma vez")
	assert_false(stage.touch_controls.gesto_ativo(), "fixture: nenhum gesto antes do toque")
	await _toque(true, Vector2(90.0, 300.0))
	assert_true(stage.touch_controls.gesto_ativo(), "o toque chegou ao controle de jogo (gesto em curso)")
	assert_eq(_inicios, 1, "o toque nao reinicia a partida")
	assert_true(stage.started, "partida segue em curso")
	assert_false(get_tree().paused, "o toque nao pausa")
	await _toque(false, Vector2(90.0, 300.0))


# C1134: com a pausa aberta o toque nao inicia partida nem retoma sozinho
func test_c1134_toque_com_a_pausa_aberta_nao_inicia_partida() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	# Arvore pausada: o GUT nao conta frames pelo proprio no, entao avanca pelo sinal da arvore
	for pressionado in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressionado
		ev.position = FORA_DOS_BOTOES
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
		await get_tree().process_frame
	assert_eq(_inicios, 1, "nenhum novo inicio com a pausa aberta")
	assert_true(get_tree().paused, "a pausa segue aberta")
	get_tree().paused = false


# C1134: com o tutorial aberto o toque nao inicia partida
func test_c1134_toque_com_o_tutorial_aberto_nao_inicia_partida() -> void:
	Global.tutorial_visto_espelho = false
	var stage := await _novo_stage()
	stage.touchscreen_disponivel = func() -> bool: return true
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "fixture: a aula do tutorial abriu na 1a partida")
	await _toque(true, FORA_DOS_BOTOES)
	await _toque(false, FORA_DOS_BOTOES)
	assert_eq(_inicios, 1, "nenhum novo inicio com o tutorial aberto")
	Global.tutorial_visto_espelho = true


func test_toque_durante_a_derrota_nao_muda_nada() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)
	assert_eq(stage.ultimo_estado["state"], "lost", "derrota publicada")
	await _toque(true, FORA_DOS_BOTOES)
	assert_true(stage.started, "started nao muda")
	assert_eq(_inicios, 1, "nenhum novo inicio")
	assert_eq(stage.ultimo_estado["state"], "lost", "estado segue lost")
	await _toque(false, FORA_DOS_BOTOES)


func test_nova_stage_nasce_sem_iniciar_e_sem_acao_presa() -> void:
	var stage := await _novo_stage()
	await _toque(true, _centro_play(stage))
	await _toque(false, _centro_play(stage))
	remove_child(stage)
	stage.free()
	Global.iniciado = false
	var nova := await _novo_stage()
	assert_false(nova.started, "nova Stage nasce com started false")
	assert_false(Input.is_action_pressed("jump"), "sem jump preso")
	assert_false(Input.is_action_pressed("ui_left"), "sem ui_left preso")
	assert_false(Input.is_action_pressed("ui_right"), "sem ui_right preso")
