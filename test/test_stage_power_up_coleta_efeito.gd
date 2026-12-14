extends GutTest

# f748 T7 (C1665-C1667): pega do item na Stage real = clipe `powerup` do gecko + `brilho` na posicao do item.
# A coleta e chamada direto em `_coletar_power_up` (o pouso real ja e coberto por test_power_up_stage.gd).

const STAGE_SCENE := "res://scenes/Stage.tscn"

var _stage: Node = null
var _player: Node = null
var _sem_derrota_original := false
var _iniciado_original := false
var _plataformas_original: Array = []
var _tutorial_espelho_original := false


func before_each() -> void:
	_sem_derrota_original = Global.sem_derrota
	_iniciado_original = Global.iniciado
	_plataformas_original = Global.platforms
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	_stage = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	_player = _stage.get_node("Node2D/Player")


func after_each() -> void:
	get_tree().paused = false
	_stage = null
	_player = null
	Global.sem_derrota = _sem_derrota_original
	Global.iniciado = _iniciado_original
	Global.platforms = _plataformas_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original


func _efeitos() -> Node:
	return _stage.get("efeitos") as Node


# Plataforma real com power-up, coletada pelo caminho da plataforma (icone vai a `collect`); devolve o tipo
func _plataforma_coletada(tipo: StringName) -> Platform:
	var plat: Platform = load("res://scenes/Platform.tscn").instantiate()
	plat.color = Enums.COR_INICIAL
	plat.definir_power_up(tipo)
	_stage.add_child(plat)
	plat.global_position = Vector2(100.0, 300.0)
	_player.actual_platform = plat
	return plat


func test_coleta_valida_toca_powerup_volta_ao_idle_e_brilho_na_posicao_do_item() -> void:
	var plat := _plataforma_coletada(&"camaleao")
	var tipo: StringName = plat.notificar_pouso()
	assert_eq(tipo, &"camaleao", "fixture: a plataforma devolveu o tipo")
	assert_not_null(plat.icone_em_coleta, "fixture: o icone esta em collect")
	var antes: int = _efeitos().get_child_count()
	_stage.call("_coletar_power_up", tipo)
	assert_eq(_player.sprite.animation, &"powerup", "o gecko toca o clipe powerup na coleta valida")
	assert_true(_player._land_ativa, "o powerup segura o idle ate o fim")
	assert_eq(_efeitos().get_child_count(), antes + 1, "1 efeito brilho disparado")
	var brilho: Node2D = _efeitos().get_child(_efeitos().get_child_count() - 1) as Node2D
	assert_eq(brilho.global_position, plat.icone_em_coleta.global_position, "brilho na posicao do item")
	# fim do clipe: volta ao idle e libera a flag
	_player._on_sprite_animation_finished()
	assert_eq(_player.sprite.animation, &"idle", "ao fim do powerup o gecko volta ao idle")
	assert_false(_player._land_ativa, "flag liberada ao fim do powerup")


func test_coleta_bloqueada_ou_tipo_desconhecido_nao_toca_powerup_nem_efeito() -> void:
	var antes: int = _efeitos().get_child_count()
	var anim_antes: StringName = _player.sprite.animation
	_stage.set("power_ups_habilitados", false)
	_stage.call("_coletar_power_up", &"camaleao")
	assert_ne(_player.sprite.animation, &"powerup", "coleta bloqueada: powerup nao toca")
	assert_eq(_player.sprite.animation, anim_antes, "coleta bloqueada: animacao intacta")
	assert_false(_player._land_ativa, "coleta bloqueada: flag intacta")
	assert_eq(_efeitos().get_child_count(), antes, "coleta bloqueada: 0 efeito")
	_stage.set("power_ups_habilitados", true)
	_stage.call("_coletar_power_up", &"tipo_que_nao_existe")
	assert_ne(_player.sprite.animation, &"powerup", "tipo desconhecido: powerup nao toca")
	assert_eq(_efeitos().get_child_count(), antes, "tipo desconhecido: 0 efeito")
	_stage.call("_coletar_power_up", &"")
	assert_ne(_player.sprite.animation, &"powerup", "tipo vazio: powerup nao toca")
	assert_eq(_efeitos().get_child_count(), antes, "tipo vazio: 0 efeito")


func test_powerup_interrompido_por_lose_jump_walk_fall_nao_prende_a_flag() -> void:
	for interrupcao in [&"walk", &"jump", &"fall"]:
		_player.tocar_powerup()
		assert_true(_player._land_ativa, "%s: powerup ativo" % interrupcao)
		_player._tocar(interrupcao)
		assert_false(_player._land_ativa, "%s: a interrupcao limpa a flag" % interrupcao)
		assert_eq(_player.sprite.animation, interrupcao, "%s: o clipe da interrupcao toca" % interrupcao)
		_player._tocar(&"idle")
		assert_eq(_player.sprite.animation, &"idle", "%s: o idle seguinte toca normalmente" % interrupcao)
	_player.tocar_powerup()
	_player.lose_game()
	assert_false(_player._land_ativa, "lose limpa a flag")
	assert_eq(_player.sprite.animation, &"lose", "lose interrompe o powerup")


func test_powerup_na_mesma_hora_do_pouso_nao_e_engolido_pelo_land() -> void:
	_player.tocar_powerup()
	_player._iniciar_land()
	assert_eq(_player.sprite.animation, &"powerup", "o land do mesmo pouso nao sobrescreve o powerup em curso")
	assert_true(_player._land_ativa, "flag segue ativa")
	_player._on_sprite_animation_finished()
	assert_eq(_player.sprite.animation, &"idle", "fim do powerup volta ao idle")
