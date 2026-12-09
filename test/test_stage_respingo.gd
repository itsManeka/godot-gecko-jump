extends GutTest

# f748 T9 (C1671-C1674): `respingo` na queda pela borda inferior, na Stage real (sem ScrollLevel: so as plataformas do
# teste). A queda entra pelo handler da linha (padrao test_stage_segunda_chance). Altura esperada LITERAL: a faixa
# `base-0` da base mede 80 px e fica ancorada em y = altura visivel (640), entao o respingo nasce em y = 560.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const PLATFORM_SCENE := "res://scenes/Platform.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const X_QUEDA := 40.0
const Y_QUEDA := 720.0
const ALTURA_BASE := 80.0
const Y_ESPERADO := 560.0

var _stage: Node = null
var _p: Node = null
var _plataformas_original: Array = []
var _iniciado_original := false
var _tutorial_espelho_original := false
var _sem_derrota_original := false
var _cor_original: Enums.COLOR
var _cor_livre_original := false
var _keeper_original: ScoreKeeper


func before_each() -> void:
	_plataformas_original = Global.platforms
	_iniciado_original = Global.iniciado
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	_sem_derrota_original = Global.sem_derrota
	_cor_original = Global.cor_gecko
	_cor_livre_original = Global.cor_livre
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	Global.cor_livre = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	PowerUps.restaurar_padrao()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	get_tree().paused = false
	Global.platforms = _plataformas_original
	Global.iniciado = _iniciado_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.sem_derrota = _sem_derrota_original
	Global.cor_gecko = _cor_original
	Global.cor_livre = _cor_livre_original
	Global.pontuacao = _keeper_original
	PowerUps.restaurar_padrao()
	_stage = null
	_p = null


func _novo_stage(regra: GameModeRule = null) -> void:
	_stage = load(STAGE_SCENE).instantiate()
	if regra != null:
		_stage.regra = regra
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	await wait_frames(2)
	_stage.apply_layout(VISIVEL, SAFE)
	Global.platforms = []
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false


func _efeitos() -> Node:
	return _stage.get("efeitos_fixos") as Node


func _candidata(cor: Enums.COLOR, x: float, y: float) -> Platform:
	var plat: Platform = load(PLATFORM_SCENE).instantiate()
	plat.set_color(cor)
	add_child_autofree(plat)
	plat.global_position = Vector2(x, y)
	var teto: Platform = load(PLATFORM_SCENE).instantiate()
	teto.set_color(cor)
	add_child_autofree(teto)
	teto.global_position = Vector2(x, y - InitialRows.ESPACAMENTO)
	teto.set("_pisca_oculta", true)
	return plat


func _cair() -> void:
	_stage.call("_on_Play_button_down")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)


func _respingos() -> Array:
	var lista: Array = []
	for filho in _efeitos().get_children():
		if filho is EfeitoOneShot:
			lista.append(filho)
	return lista


func test_queda_pela_borda_dispara_1_respingo_no_x_do_gecko_e_y_da_base() -> void:
	await _novo_stage()
	assert_eq(_respingos().size(), 0, "fixture: nenhum efeito antes da queda")
	_cair()
	assert_true(_p.is_end(), "fixture: sem carga a queda encerrou a partida")
	var lista := _respingos()
	assert_eq(lista.size(), 1, "a queda dispara 1 respingo")
	var respingo: Node2D = lista[0] as Node2D
	assert_eq(respingo.global_position.x, X_QUEDA, "respingo no x do gecko")
	assert_eq(respingo.global_position.y, Y_ESPERADO, "respingo na altura da base (640 - 80 px da faixa base-0)")


func test_sem_queda_nao_ha_respingo() -> void:
	await _novo_stage()
	_stage.call("_on_Play_button_down")
	await wait_frames(2)
	assert_eq(_respingos().size(), 0, "sem cair pela borda nao ha respingo")


func test_resgate_da_segunda_chance_tambem_dispara_1_respingo() -> void:
	await _novo_stage()
	var plat := _candidata(Global.cor_gecko, 180.0, 120.0)
	_stage.call("_on_Play_button_down")
	_stage.call("_coletar_power_up", &"segunda_chance")
	# a coleta ja dispara o brilho (T7): so o que a queda acrescenta conta
	var antes := _respingos().size()
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_p.actual_platform, plat, "fixture: o gecko foi resgatado (partida segue)")
	assert_false(_p.is_end(), "fixture: resgate nao encerra")
	var lista := _respingos()
	assert_eq(lista.size() - antes, 1, "resgate por Segunda chance dispara 1 respingo (D5=B)")
	assert_eq((lista[lista.size() - 1] as Node2D).global_position, Vector2(X_QUEDA, Y_ESPERADO), "respingo no x da queda e y da base")


func test_zen_reposicionamento_tambem_dispara_1_respingo() -> void:
	await _novo_stage(ZenRule.new())
	var plat := _candidata(Global.cor_gecko, 180.0, 120.0)
	_cair()
	assert_eq(_p.actual_platform, plat, "fixture: o Zen reposicionou o gecko")
	assert_false(_p.is_end(), "fixture: Zen nao encerra")
	var lista := _respingos()
	assert_eq(lista.size(), 1, "reposicionamento do Zen dispara 1 respingo (D5=B)")
	assert_eq((lista[0] as Node2D).global_position, Vector2(X_QUEDA, Y_ESPERADO), "respingo no x da queda e y da base")


func test_respingo_vive_no_efeitos_da_stage_e_sobrevive_a_lose_animation() -> void:
	await _novo_stage()
	_cair()
	# em qualquer lugar da Stage: o fixture nao depende de onde o respingo nasceu
	var lista: Array = _stage.find_children("*", "EfeitoOneShot", true, false)
	assert_eq(lista.size(), 1, "fixture: 1 respingo disparado")
	var respingo: EfeitoOneShot = lista[0] as EfeitoOneShot
	assert_eq(respingo.get_parent(), _efeitos(), "o respingo vive no EfeitosFixos da Stage, nao no Player")
	assert_eq(_stage.animation.current_animation, "lose_animation", "fixture: a lose_animation esta tocando")
	await wait_frames(3)
	assert_true(is_instance_valid(respingo), "o respingo segue vivo durante a lose_animation")
	assert_false(respingo.is_queued_for_deletion(), "o respingo nao foi liberado antes do fim do clipe")
	# ate o fim do clipe: avanca de 1 em 1 ms; o respingo segue na tela enquanto o clipe dura e se libera no fim
	var passos := 0
	while not respingo.is_queued_for_deletion() and passos < 20000:
		respingo._process(0.001)
		passos += 1
	assert_true(respingo.is_queued_for_deletion(), "ao fim do clipe o respingo se libera")
	assert_gt(passos, 1, "o respingo durou mais de 1 ms de clipe antes de se liberar")


func test_faixa_base_0_mede_80_px_e_a_stage_usa_essa_altura() -> void:
	var altura_json := -1.0
	for faixa: Dictionary in FundoBiomas.base():
		if String(faixa["arquivo"]) == "base-0.png":
			altura_json = float(faixa["altura"])
	assert_eq(altura_json, ALTURA_BASE, "base-0: altura no cena.json da base divergiu de 80 px (respingo e testes assumem 80)")
	var textura := load("res://assets/cenarios/base/base-0.png") as Texture2D
	assert_not_null(textura, "base-0: png da faixa nao carregou")
	assert_eq(float(textura.get_height()), ALTURA_BASE, "base-0: o png da faixa deixou de medir 80 px de altura")
	await _novo_stage()
	assert_eq(_stage._y_da_base(), VISIVEL.y - ALTURA_BASE, "a Stage ancora o respingo no topo da faixa base-0 (y = 640 - 80)")
