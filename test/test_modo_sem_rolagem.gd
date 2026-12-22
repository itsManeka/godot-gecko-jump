extends GutTest

# f726 T3: `?semrolagem=1` (so debug) zera so a rolagem da curva; o avanco da camera e a derrota por queda seguem.

const STAGE := "res://scenes/Stage.tscn"
const ALTURA := 640
const EPS := 0.0001
var _sv: SubViewport
var _stage: Node
var _scroll: Node
var _p: Node
var _sem_derrota_antes: bool
var _sem_rolagem_antes: bool
var _visto_antes: bool


func before_each() -> void:
	_sem_derrota_antes = Global.sem_derrota
	_sem_rolagem_antes = Global.sem_rolagem
	_visto_antes = Global.tutorial_visto_espelho
	Global.sem_derrota = false
	Global.sem_rolagem = false
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_p):
		_p.end = true
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	Global.sem_derrota = _sem_derrota_antes
	Global.sem_rolagem = _sem_rolagem_antes
	Global.tutorial_visto_espelho = _visto_antes
	Global.platforms = []
	Global.iniciado = false


# Stage real em SubViewport 360x640; o Player fica sem fisica. O Global do seam e ligado pelo teste ANTES daqui.
func _spawn() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, ALTURA)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_stage.regra = ClassicoRule.new()
	_sv.add_child(_stage)
	_scroll = _stage.get_node("ScrollLevel")
	_p = _stage.get_node("Node2D/Player")
	await wait_process_frames(1)
	_p.set_physics_process(false)


func _frame() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame


# Partida iniciada, N ticks de fisica; devolve [delta y das plataformas, delta position_scrolled, scroll_efetivo]
func _rodar_ticks(n: int) -> Array:
	_stage._on_Play_button_down()
	var y0: float = _scroll.running_platforms.position.y
	var s0: float = _scroll.position_scrolled
	for i in range(n):
		await _frame()
	return [_scroll.running_platforms.position.y - y0, _scroll.position_scrolled - s0, _p.scroll_efetivo()]


func test_c2243_decide_so_liga_em_debug_com_o_texto_1() -> void:
	assert_false(ModoSemRolagem.decide("1", false), "C2243: release ignora o parametro")
	assert_true(ModoSemRolagem.decide("1", true), "C2243: debug com o texto 1 liga")
	for raw: Variant in [null, "", "0", "true", " 1", 1]:
		assert_false(ModoSemRolagem.decide(raw, true), "C2243: nao liga com %s" % var_to_str(raw))


func test_c2244_global_so_liga_a_rolagem_parada_em_debug() -> void:
	Global.aplicar_modo_sem_rolagem("1", false)
	assert_false(Global.sem_rolagem, "C2244: release nao liga")
	Global.aplicar_modo_sem_rolagem("1", true)
	assert_true(Global.sem_rolagem, "C2244: debug liga")


func test_c2246_seam_para_a_rolagem_da_curva_e_desligado_ela_anda() -> void:
	Global.sem_rolagem = true
	await _spawn()
	var parado: Array = await _rodar_ticks(10)
	assert_almost_eq(float(parado[0]), 0.0, EPS, "C2246: running_platforms.position.y parado")
	assert_almost_eq(float(parado[1]), 0.0, EPS, "C2246: position_scrolled parado")
	assert_almost_eq(float(parado[2]), 0.0, EPS, "C2246: scroll_efetivo() parado")

	_p.end = true
	_sv.queue_free()
	await wait_process_frames(1)
	Global.iniciado = false
	Global.platforms = []
	Global.sem_rolagem = false
	Global.sem_derrota = true
	await _spawn()
	var andando: Array = await _rodar_ticks(10)
	assert_gt(float(andando[0]), 0.0, "C2246: sem o seam (com sem_derrota) as plataformas descem")
	assert_gt(float(andando[1]), 0.0, "C2246: sem o seam position_scrolled avanca")
	assert_gt(float(andando[2]), 0.0, "C2246: sem o seam scroll_efetivo() > 0")


func test_c2247_troca_de_modo_no_menu_mantem_o_fator_zerado() -> void:
	Global.sem_rolagem = true
	await _spawn()
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_ZEN))
	assert_eq(String(Global.get_modo_jogo()), String(GameModes.ID_ZEN), "C2247: pre-condicao, o modo virou Zen")
	assert_almost_eq(float(_scroll.fator_forcado), 0.0, EPS, "C2247: Zen, ScrollLevel com fator 0")
	assert_almost_eq(float(_p.fator_scroll_forcado), 0.0, EPS, "C2247: Zen, Player com fator 0")
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_CLASSICO))
	assert_eq(String(Global.get_modo_jogo()), String(GameModes.ID_CLASSICO), "C2247: pre-condicao, voltou ao Classico")
	assert_almost_eq(float(_scroll.fator_forcado), 0.0, EPS, "C2247: de volta ao Classico, ScrollLevel segue em 0")
	assert_almost_eq(float(_p.fator_scroll_forcado), 0.0, EPS, "C2247: de volta ao Classico, Player segue em 0")


func test_c2248_queda_pela_base_com_o_seam_ainda_encerra_a_partida() -> void:
	Global.sem_rolagem = true
	await _spawn()
	_stage._on_Play_button_down()
	_p.jumping = false
	_p.end = false
	_stage._on_CheckPlayer_body_exited(_p)
	await wait_process_frames(2)
	assert_true(_p.is_end(), "C2248: a partida do gecko terminou")
	assert_eq(String(_stage.ultimo_estado.get("state", "")), GameState.STATE_LOST, "C2248: a ponte publica lost")


func test_c2249_camera_ainda_sobe_o_mundo_e_cria_linha_com_o_seam() -> void:
	Global.sem_rolagem = true
	await _spawn()
	_stage._on_Play_button_down()
	var limite: float = CameraFollow.limite_y(float(ALTURA))
	_p.global_position.y = limite - 320.0
	_p.velocity.y = 0.0
	var plataformas_antes: float = _scroll.running_platforms.position.y
	var linhas_antes: int = _scroll._rows_spawned

	for i in range(CameraFollow.DURACAO_FRAMES * 20):
		if CameraFollow.excesso(_p.global_position.y, limite) <= EPS:
			break
		await _frame()

	assert_almost_eq(float(_scroll._fator_scroll()), 0.0, EPS, "C2249: pre-condicao, a curva esta zerada")
	assert_gt(_scroll.running_platforms.position.y - plataformas_antes, 200.0, "C2249: a camera ainda sobe o mundo")
	assert_gt(_scroll._rows_spawned, linhas_antes, "C2249: o avanco da camera cria linha nova")
