extends GutTest

# f726 T1: contador de pulos da partida (`Player.pulos`), publicado na ponte de smoke como `player.pulos`. Prova de pulo que
# nao expira no pouso: sobe 1 por decolagem, nao sobe em queda, zera na Stage seguinte e republica sozinho.
const PLAYER := "res://scenes/Player.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const STAGE := "res://scenes/Stage.tscn"
const TICK := 1.0 / 60.0
const Y_BAIXO := 200.0
const LIMITE_TICKS := 120

var _visto_antes: bool


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = true
	# Sem touchscreen a 1a partida abre a aula de teclado; o teste mede a ponte da partida
	_visto_antes = Global.tutorial_visto_espelho
	Global.tutorial_visto_espelho = true


func after_each() -> void:
	Input.action_release("ui_right")
	Input.action_release("jump")
	Global.platforms = []
	Global.iniciado = false
	Global.tutorial_visto_espelho = _visto_antes


func _nova_stage() -> Node:
	var stage: Node = (load(STAGE) as PackedScene).instantiate()
	add_child(stage)
	return stage


func _em_partida(stage: Node) -> void:
	stage._on_Play_button_down()
	stage.player.global_position = Vector2(50.0, 360.0)
	stage._physics_process(0.016)


func _pulos_publicados(stage: Node) -> Variant:
	return (stage.ultimo_estado["player"] as Dictionary).get("pulos")


func test_C2225_decolagem_conta_1_pulo_com_a_tecla_segurada() -> void:
	var p: Node = add_child_autofree(load(PLAYER).instantiate())
	p.set_physics_process(false)
	p.set_process(false)
	p.position = Vector2(180.0, 100.0)
	assert_eq(p.pulos, 0, "C2225: gecko novo sem pulo")
	Input.action_press("jump")
	for i in 6:
		p.on_ground = true
		p._physics_process(TICK)
	assert_eq(p.pulos, 1, "C2225: tecla segurada por 6 ticks = 1 pulo")


func test_C2226_queda_andando_e_tecla_no_ar_nao_contam_pulo() -> void:
	var base: Platform = load(PLATAFORMA).instantiate()
	add_child_autofree(base)
	base.position = Vector2(180.0, Y_BAIXO)
	base.set_color(Enums.COR_INICIAL)
	var p: Node = add_child_autofree(load(PLAYER).instantiate())
	p.position = Vector2(180.0, Y_BAIXO - 60.0)
	p.rng = RandomNumberGenerator.new()
	p.rng.seed = 3
	var ticks: int = 0
	# `on_ground` so vira true no tick seguinte ao do pouso: esperar por ele, nao por is_on_floor()
	while not p.on_ground and ticks < LIMITE_TICKS:
		await wait_physics_frames(1)
		ticks += 1
	assert_true(p.on_ground, "C2226: controle, o gecko pousou")
	Input.action_press("ui_right")
	ticks = 0
	while (p.on_ground or p.is_on_floor()) and ticks < LIMITE_TICKS:
		await wait_physics_frames(1)
		ticks += 1
	assert_false(p.on_ground or p.is_on_floor(), "C2226: controle, andou para fora da plataforma")
	var y_na_borda: float = p.position.y
	Input.action_press("jump")
	await wait_physics_frames(10)
	assert_gt(p.position.y, y_na_borda, "C2226: controle, o gecko caiu")
	assert_eq(p.pulos, 0, "C2226: queda e tecla no ar nao contam pulo")


func test_C2227_stage_republica_quando_so_o_contador_muda() -> void:
	var stage: Node = _nova_stage()
	_em_partida(stage)
	var antes: Dictionary = stage.ultimo_estado
	stage._physics_process(0.016)
	assert_same(stage.ultimo_estado, antes, "C2227: controle, parado nao republica")
	stage.player.pulos = 1
	stage._physics_process(0.016)
	assert_eq(_pulos_publicados(stage), 1, "C2227: so o contador mudou e a ponte traz o valor novo")
	stage.queue_free()
	await get_tree().process_frame


func test_C2228_stage_nova_publica_zero_pulos() -> void:
	var primeira: Node = _nova_stage()
	_em_partida(primeira)
	primeira.player.pulos = 2
	primeira._physics_process(0.016)
	assert_eq(_pulos_publicados(primeira), 2, "C2228: controle, o contador subiu na 1a partida")
	primeira.queue_free()
	await get_tree().process_frame
	var segunda: Node = _nova_stage()
	_em_partida(segunda)
	assert_eq(_pulos_publicados(segunda), 0, "C2228: partida nova publica 0 pulos")
	segunda.queue_free()
	await get_tree().process_frame
