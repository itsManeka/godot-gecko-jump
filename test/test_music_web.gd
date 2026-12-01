extends GutTest

# Desbloqueio do WebAudio no 1o gesto: com a flag web o MusicManager so toca depois do 1o gesto pressionado.
# Instancia nova por teste (`.new()`); o autoload global nao entra.

const MusicManagerScript: GDScript = preload("res://scripts/MusicManager.gd")


# Control de teste que escuta o mesmo evento que o MusicManager
class Escuta:
	extends Control
	var recebidos: int = 0

	func _input(_event: InputEvent) -> void:
		recebidos += 1


func _novo(web: bool) -> Node:
	var m: Node = MusicManagerScript.new()
	m.modo_web = web
	add_child_autofree(m)
	return m


func _toque(pressed: bool) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = Vector2(10, 10)
	return ev


func _mouse(pressed: bool) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = Vector2(10, 10)
	return ev


func _tecla(pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE
	ev.physical_keycode = KEY_SPACE
	ev.pressed = pressed
	return ev


func _joy(pressed: bool) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_A
	ev.pressed = pressed
	return ev


var _pressionados: Array[InputEvent] = []


# O estado global do Input (botao/tecla/acao segurada) vaza para os testes seguintes: solta tudo o que foi pressionado
func after_each() -> void:
	for ev in _pressionados:
		var solto: InputEvent = ev.duplicate()
		if solto is InputEventScreenTouch:
			(solto as InputEventScreenTouch).pressed = false
		elif solto is InputEventMouseButton:
			(solto as InputEventMouseButton).pressed = false
		elif solto is InputEventKey:
			(solto as InputEventKey).pressed = false
		elif solto is InputEventJoypadButton:
			(solto as InputEventJoypadButton).pressed = false
		Input.parse_input_event(solto)
	Input.flush_buffered_events()
	_pressionados.clear()


func _enviar(ev: InputEvent) -> void:
	_pressionados.append(ev.duplicate())
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func test_flag_web_ligada_nao_toca_no_ready_e_desligada_toca_sem_gesto() -> void:
	var web := _novo(true)
	assert_false(web.player_musica().playing, "com a flag web o player nao toca no _ready")
	assert_true(web.is_processing_input(), "com a flag web o listener de gesto esta ligado")
	var nativo := _novo(false)
	assert_true(nativo.player_musica().playing, "sem a flag web toca no _ready sem gesto")
	assert_false(nativo.is_processing_input(), "sem a flag web nao ha listener de gesto")


func test_primeiro_gesto_de_cada_tipo_liga_o_player() -> void:
	var eventos: Array[InputEvent] = [_toque(true), _mouse(true), _tecla(true), _joy(true)]
	for ev in eventos:
		var m := _novo(true)
		assert_false(m.player_musica().playing, "antes do gesto %s o player esta parado" % ev.get_class())
		_enviar(ev)
		assert_true(m.player_musica().playing, "gesto %s pressionado liga o player" % ev.get_class())
		assert_eq(m.inicios(), 1, "gesto %s comeca a musica 1x" % ev.get_class())


func test_gesto_solto_nao_liga_o_player() -> void:
	var eventos: Array[InputEvent] = [_toque(false), _mouse(false), _tecla(false), _joy(false)]
	for ev in eventos:
		var m := _novo(true)
		_enviar(ev)
		assert_false(m.player_musica().playing, "gesto %s solto nao liga o player" % ev.get_class())
		assert_true(m.is_processing_input(), "gesto solto %s mantem o listener" % ev.get_class())


func test_segundo_gesto_nao_reinicia_e_o_listener_desliga() -> void:
	var m := _novo(true)
	_enviar(_tecla(true))
	assert_true(m.player_musica().playing, "1o gesto liga o player")
	assert_false(m.is_processing_input(), "listener desligado depois do 1o gesto")
	await wait_seconds(0.2)
	m.notificar_gesto_usuario()
	_enviar(_mouse(true))
	assert_true(m.player_musica().playing, "player segue tocando depois do 2o gesto")
	assert_eq(m.inicios(), 1, "2o gesto nao reinicia a faixa (play 1x so)")


func test_evento_do_gesto_nao_e_consumido() -> void:
	var escuta := Escuta.new()
	add_child_autofree(escuta)
	var m := _novo(true)
	_enviar(_tecla(true))
	assert_true(m.player_musica().playing, "o gesto ligou a musica")
	assert_false(get_viewport().is_input_handled(), "o gesto nao foi marcado como tratado")
	assert_eq(escuta.recebidos, 1, "o Control de teste recebeu o mesmo evento")
