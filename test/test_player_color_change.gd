extends GutTest

# Player com SpriteFrames por cor vindo de `GeckoFrames.da_cor` (modulate sempre WHITE), clipes da folha da esteira
# (walk, jump, rise, fall, land, lose), land no pouso com troca de cor (idle espera o fim; walk/jump/fall e lose
# interrompem) e fantasma espelhando sprite_frames. O pouso e real (Platform parada sob o gecko); a fisica nao pode
# depender da animacao (mesma cena com e sem land).
const PLAYER := "res://scenes/Player.tscn"
const PLATFORM := "res://scenes/Platform.tscn"
const PLAYER_SCRIPT := preload("res://scenes/Player.gd")
const TICK := 1.0 / 60.0

# Player cujo pouso nao toca land: controle da comparacao de fisica (C1451)
class PlayerSemLand:
	extends "res://scenes/Player.gd"
	func _iniciar_land() -> void:
		pass

var _p: Node
var _pl: Node
var _pontos := 0
var _snap := {}
var _frame0 := 0

func before_each() -> void:
	Global.platforms = []
	Global.iniciado = true
	_pontos = 0
	_snap = {}

func after_each() -> void:
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Input.action_release("jump")
	Global.platforms = []
	Global.iniciado = false

func _outra_cor(cor_id: int) -> int:
	var cores: Array = Enums.COLOR.values()
	return cores[0] if cores[0] != cor_id else cores[1]

func _ao_pontuar() -> void:
	_pontos += 1
	_snap = {
		"pos": _p.position,
		"vel": _p.velocity,
		"anim": _p.sprite.animation,
		"frame_fisico": Engine.get_physics_frames() - _frame0,
	}

# Plataforma parada em y=200 e gecko da mesma cor em y=140 (pousa sozinho); o add_point marca o pouso
func _montar(script: Script = null) -> void:
	_pontos = 0
	_snap = {}
	_pl = add_child_autofree(load(PLATFORM).instantiate())
	_pl.position = Vector2(180, 200)
	_pl.speed = 0.0
	_pl.color = Enums.COR_INICIAL
	var p: Node = load(PLAYER).instantiate()
	if script != null:
		p.set_script(script)
	_p = add_child_autofree(p)
	_p.position = Vector2(180, 140)
	var semente := RandomNumberGenerator.new()
	semente.seed = 7
	_p.rng = semente
	_p.add_point.connect(_ao_pontuar)
	_frame0 = Engine.get_physics_frames()
	await wait_physics_frames(1)
	_pl.player_color_changed(Enums.COR_INICIAL)

func _desmontar() -> void:
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Input.action_release("jump")
	if is_instance_valid(_p):
		_p.queue_free()
	if is_instance_valid(_pl):
		_pl.queue_free()
	await get_tree().process_frame
	Global.platforms = []
	Global.iniciado = true

func _esperar_pouso() -> void:
	for i in 180:
		if _pontos > 0:
			return
		await wait_physics_frames(1)
	fail_test("o gecko nao pousou (add_point nao veio)")

# Player sem processo proprio: os ticks de fisica e a sincronizacao do fantasma sao chamados a mao
func _spawn_quieto(px: float) -> void:
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.set_physics_process(false)
	_p.set_process(false)
	_p.position = Vector2(px, 100.0)

# Um tick de fisica com o gecko tratado como "no chao" (on_ground) pelo bloco de movimento
func _tick_no_chao() -> void:
	_p.on_ground = true
	_p._physics_process(TICK)

# C1446: andando toca walk (nao run) e parado idle; a animacao nunca vale run nem color_change
func test_andando_toca_walk_e_parado_idle() -> void:
	await _montar()
	await _esperar_pouso()
	await wait_for_signal(_p.sprite.animation_finished, 2.0)
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"idle", "parado no chao toca idle")
	Input.action_press("ui_right")
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"walk", "ui_right no chao toca walk")
	Input.action_release("ui_right")
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"idle", "parado de novo toca idle")
	Input.action_press("ui_left")
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"walk", "ui_left no chao toca walk")
	assert_ne(_p.sprite.animation, &"run", "run nao existe mais")
	assert_ne(_p.sprite.animation, &"color_change", "color_change nao existe mais")

# C1447: decolar toca jump uma vez; o fim do jump com velocity.y < 0 passa a rise; jump nao reinicia por frame fisico
func test_subida_toca_jump_uma_vez_e_passa_a_rise() -> void:
	_spawn_quieto(180.0)
	Input.action_press("jump")
	_tick_no_chao()
	Input.action_release("jump")
	assert_lt(_p.velocity.y, 0.0, "precondicao: subindo")
	assert_eq(_p.sprite.animation, &"jump", "ao decolar toca jump")
	_p.sprite.set_frame_and_progress(2, 0.0)
	for i in 3:
		_p._physics_process(TICK)
	assert_eq(_p.sprite.animation, &"jump", "jump segue enquanto toca (sem trocar a cada frame fisico)")
	assert_gte(_p.sprite.frame, 2, "jump nao reinicia a cada frame fisico: o quadro nao volta a 0")
	await wait_for_signal(_p.sprite.animation_finished, 2.0)
	assert_eq(_p.sprite.animation, &"rise", "o fim do jump com velocity.y < 0 passa a rise")
	_p._physics_process(TICK)
	assert_eq(_p.sprite.animation, &"rise", "rise segue na subida: o frame fisico nao rearma o jump")

# C1447: descida toca fall
func test_descida_toca_fall() -> void:
	_spawn_quieto(180.0)
	_p.velocity = Vector2.ZERO
	_p._physics_process(TICK)
	assert_eq(_p.sprite.animation, &"fall", "descendo no ar toca fall")

# C1448: lose_game toca lose e o clipe termina no ultimo quadro (sem loop, sem voltar a idle)
func test_lose_game_toca_lose_e_termina_no_ultimo_quadro() -> void:
	_spawn_quieto(180.0)
	_p.lose_game()
	assert_eq(_p.sprite.animation, &"lose", "lose_game toca lose na hora")
	await wait_for_signal(_p.sprite.animation_finished, 3.0)
	await wait_physics_frames(2)
	var ultimo: int = _p.sprite.sprite_frames.get_frame_count(&"lose") - 1
	assert_eq(_p.sprite.animation, &"lose", "lose nao volta a idle")
	assert_eq(_p.sprite.frame, ultimo, "lose termina no ultimo quadro")
	assert_false(_p.sprite.is_playing(), "lose sem loop: parado no ultimo quadro")

# C1449: o pouso toca land no frame seguinte e o fim volta a idle
func test_pouso_toca_land_e_o_fim_volta_a_idle() -> void:
	await _montar()
	await _esperar_pouso()
	assert_eq(_pontos, 1, "o pouso pontuou 1x")
	assert_eq(_p.sprite.animation, &"land", "no frame seguinte ao pouso toca land")
	await wait_for_signal(_p.sprite.animation_finished, 2.0)
	await wait_physics_frames(1)
	assert_eq(_p.sprite.animation, &"idle", "ao fim do land volta a idle")

# C1449: walk, jump e fall interrompem land no tick seguinte
func test_walk_jump_e_fall_interrompem_land() -> void:
	for caso in ["walk", "jump", "fall"]:
		await _montar()
		await _esperar_pouso()
		assert_eq(_p.sprite.animation, &"land", "%s: precondicao, land ativo" % caso)
		if caso == "walk":
			Input.action_press("ui_right")
		elif caso == "jump":
			Input.action_press("jump")
		else:
			_p.position.y = 20.0
			_p.velocity = Vector2.ZERO
		await wait_physics_frames(2)
		assert_eq(_p.sprite.animation, StringName(caso), "%s interrompeu o land" % caso)
		await _desmontar()

# C1449: idle nao interrompe land (espera o fim)
func test_idle_durante_land_nao_interrompe() -> void:
	await _montar()
	await _esperar_pouso()
	await wait_physics_frames(1)
	assert_eq(_p.sprite.animation, &"land", "apos 1 tick parado o land segue (idle espera)")
	assert_true(_p.sprite.is_playing(), "o land continua tocando")

# C1452: lose_game toca lose mesmo com land ativo
func test_lose_game_interrompe_land() -> void:
	await _montar()
	await _esperar_pouso()
	assert_eq(_p.sprite.animation, &"land", "precondicao: land ativo")
	_p.lose_game()
	assert_eq(_p.sprite.animation, &"lose", "lose_game toca lose na hora")
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"lose", "lose segue depois dos ticks")

func _rodar_pouso(script: Script) -> Dictionary:
	await _montar(script)
	var trilha: Array = []
	for i in 40:
		await wait_physics_frames(1)
		trilha.append([_p.position, _p.velocity])
	var r := {"pontos": _pontos, "snap": _snap, "trilha": trilha}
	await _desmontar()
	return r

# C1451: position, velocity, pontos e o frame fisico do pouso iguais com e sem land
func test_fisica_do_pouso_nao_depende_do_land() -> void:
	await _rodar_pouso(null)  # aquecimento: a 1a instanciacao da cena no processo tem a fase de fisica diferente
	var com: Dictionary = await _rodar_pouso(null)
	var sem: Dictionary = await _rodar_pouso(PlayerSemLand)
	assert_eq(com["pontos"], 1, "com land: 1 ponto")
	assert_eq(sem["pontos"], 1, "sem land: 1 ponto")
	assert_eq(com["snap"]["anim"], &"land", "controle: o lado com toca land no pouso")
	assert_ne(sem["snap"]["anim"], &"land", "controle: o lado sem nao toca land")
	assert_eq(com["snap"]["pos"], sem["snap"]["pos"], "position no tick do pouso")
	assert_eq(com["snap"]["vel"], sem["snap"]["vel"], "velocity no tick do pouso")
	assert_eq(com["snap"]["frame_fisico"], sem["snap"]["frame_fisico"], "add_point no mesmo frame fisico")
	var divergentes := 0
	for i in 40:
		if com["trilha"][i] != sem["trilha"][i]:
			divergentes += 1
	assert_eq(divergentes, 0, "trilha de position/velocity identica com e sem land")

# C1450: animation_finished tardio de land ja interrompido nao toca idle nem limpa a flag do land novo
func test_sinal_tardio_de_land_interrompido_nao_afeta_o_novo() -> void:
	await _montar()
	await _esperar_pouso()
	assert_eq(_p.sprite.animation, &"land", "precondicao: 1o pouso toca land")
	Input.action_press("ui_right")
	await wait_physics_frames(2)
	assert_eq(_p.sprite.animation, &"walk", "precondicao: walk interrompeu o 1o land")
	# O fim do 1o chega tarde, com a animacao ja em walk: nao pode trocar a animacao nem limpar nada
	_p.sprite.animation_finished.emit()
	assert_eq(_p.sprite.animation, &"walk", "sinal tardio com animation walk nao troca a animacao")
	Input.action_release("ui_right")
	# 2o pouso real: plataforma solida para o gecko (a cor dele e a dela), gecko solto sobre ela e detector rearmado
	_p.set_color(_pl.color)
	_pl.player_color_changed(_p.color)
	_p.position = Vector2(180, 140)
	_p.velocity = Vector2.ZERO
	_p.on_ground = false
	await wait_physics_frames(1)
	assert_false(_p.is_on_floor(), "precondicao: o gecko esta no ar antes do 2o pouso (is_on_floor so vale pelo ultimo move_and_slide)")
	_p._on_DetectorPlataforma_body_entered(_pl)
	for i in 180:
		if _pontos >= 2:
			break
		await wait_physics_frames(1)
	assert_eq(_pontos, 2, "o 2o pouso pontuou")
	assert_eq(_p.sprite.animation, &"land", "2o pouso com troca de cor toca land")
	await wait_physics_frames(1)
	assert_eq(_p.sprite.animation, &"land", "a flag do 2o land segue ativa: idle espera")
	# O 2o land termina sozinho: so o fim dele devolve a idle
	await wait_for_signal(_p.sprite.animation_finished, 2.0)
	await wait_physics_frames(1)
	assert_eq(_p.sprite.animation, &"idle", "so o fim do 2o land volta a idle")

# C1452: o reaparecimento (resgate) nao dispara land
func test_reaparecer_sobre_nao_dispara_land() -> void:
	await _montar()
	var outra := _outra_cor(_p.color)
	_p.reaparecer_sobre(_pl, outra)
	assert_eq(_p.color, outra, "controle: a cor foi assumida (houve troca de cor)")
	assert_ne(_p.sprite.animation, &"land", "reaparecer_sobre nao toca land")
	await wait_physics_frames(2)
	assert_ne(_p.sprite.animation, &"land", "nem nos ticks seguintes")

# C1453: set_color troca sprite_frames de Player e Ghost para o recurso de GeckoFrames.da_cor, mantem clipe e quadro e
# deixa modulate branco
func test_set_color_troca_sprite_frames_do_player_e_do_ghost_e_deixa_modulate_branco() -> void:
	_spawn_quieto(180.0)
	_p.sprite.animation = &"walk"
	_p.sprite.set_frame_and_progress(1, 0.5)
	var recursos := {}
	for cor_id: int in Enums.COLOR.values():
		_p.set_color(cor_id)
		assert_almost_eq(_p.sprite.frame_progress, 0.5, 0.001, "cor %s: progresso do quadro mantido" % cor_id)
		var esperado := GeckoFrames.da_cor(cor_id)
		assert_true(_p.sprite.sprite_frames == esperado, "cor %s: sprite_frames do Player e o de GeckoFrames.da_cor" % cor_id)
		assert_true(_p.ghost.sprite_frames == esperado, "cor %s: sprite_frames do Ghost e o de GeckoFrames.da_cor" % cor_id)
		assert_eq(_p.sprite.animation, &"walk", "cor %s: animation corrente mantida" % cor_id)
		assert_eq(_p.sprite.frame, 1, "cor %s: frame corrente mantido" % cor_id)
		assert_eq(_p.sprite.modulate, Color.WHITE, "cor %s: sprite.modulate WHITE" % cor_id)
		assert_eq(_p.ghost.modulate, Color.WHITE, "cor %s: ghost.modulate WHITE" % cor_id)
		recursos[_p.sprite.sprite_frames.get_instance_id()] = true
	assert_eq(recursos.size(), 4, "as 4 cores usam 4 SpriteFrames distintos")

# C1454: o fantasma nas bordas espelha sprite_frames, animation, frame, flip_h e modulate; nunca toca sozinho
func test_ghost_nas_bordas_espelha_o_sprite_real() -> void:
	_spawn_quieto(10.0)
	var frames_outra := GeckoFrames.da_cor(_outra_cor(_p.color))
	_p.sprite.sprite_frames = frames_outra
	_p.sprite.animation = &"walk"
	_p.sprite.frame = 1
	_p.sprite.flip_h = true
	_p.sprite.modulate = Color(0.9, 0.8, 0.7)
	assert_false(_p.ghost.sprite_frames == frames_outra, "precondicao: o ghost ainda tem outro sprite_frames")
	for x in [10.0, 350.0]:
		_p.position.x = x
		_p._process(0.0)
		assert_true(_p.ghost.visible, "x=%s: ghost visivel" % x)
		assert_true(_p.ghost.sprite_frames == frames_outra, "x=%s: sprite_frames espelhado" % x)
		assert_eq(_p.ghost.animation, &"walk", "x=%s: animation espelhada" % x)
		assert_eq(_p.ghost.frame, 1, "x=%s: frame espelhado" % x)
		assert_true(_p.ghost.flip_h, "x=%s: flip_h espelhado" % x)
		assert_eq(_p.ghost.modulate, _p.sprite.modulate, "x=%s: modulate espelhado" % x)
		assert_false(_p.ghost.is_playing(), "x=%s: o ghost nao toca sozinho" % x)

# C1455: meia largura do fantasma 32 e fantasma em +-360 (HEAD de test_player_largura_visivel)
func test_ghost_half_width_32_e_fantasma_em_mais_ou_menos_360() -> void:
	assert_eq(PLAYER_SCRIPT.GHOST_HALF_WIDTH, 32.0, "GHOST_HALF_WIDTH continua 32.0")
	_spawn_quieto(31.9)
	_p._process(0.0)
	assert_true(_p.ghost.visible, "x=31.9 cruza a borda esquerda")
	assert_eq(_p.ghost.position.x, 360.0, "fantasma em +360")
	_p.position.x = 32.0
	_p._process(0.0)
	assert_false(_p.ghost.visible, "x=32 nao cruza")
	_p.position.x = 328.0
	_p._process(0.0)
	assert_false(_p.ghost.visible, "x=328 nao cruza")
	_p.position.x = 328.1
	_p._process(0.0)
	assert_true(_p.ghost.visible, "x=328.1 cruza a borda direita")
	assert_eq(_p.ghost.position.x, -360.0, "fantasma em -360")
