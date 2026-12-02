extends GutTest

# f673 T1: a recarga real da Stage saiu da method track de `lose_animation`. A track chama
# `_on_animacao_derrota_terminou` (nao recarrega); `_recarregar_stage` cai em `_recarregar_cena_real` sem seam.
const STAGE_SCENE := "res://scenes/Stage.tscn"


# Stage cuja recarga real so conta (o GUT nao pode trocar a cena do runner)
class StageEspia:
	extends "res://scenes/Stage.gd"
	var reais: int = 0

	func _recarregar_cena_real() -> void:
		reais += 1


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	Global.platforms = []
	Global.iniciado = false


func _metodos_da_track() -> Array:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	var anim: Animation = stage.animation.get_animation("lose_animation")
	var metodos: Array = []
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_METHOD:
			for k in anim.track_get_key_count(i):
				metodos.append(String(anim.method_track_get_name(i, k)))
	return metodos


func test_c1381_track_de_lose_animation_chama_o_metodo_novo() -> void:
	var metodos: Array = await _metodos_da_track()
	assert_eq(metodos, ["_on_animacao_derrota_terminou"], "C1381: track aponta para _on_animacao_derrota_terminou")
	assert_false(metodos.has("_on_animation_end"), "C1381: track nao chama _on_animation_end")


func test_c1382_fim_da_animacao_nao_recarrega_a_cena() -> void:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	var recargas: Array = []
	stage.recarregar_cena = func() -> void: recargas.append(1)
	stage._on_animacao_derrota_terminou()
	assert_eq(recargas.size(), 0, "C1382: _on_animacao_derrota_terminou nao dispara recarregar_cena")
	assert_eq(get_tree().current_scene == stage, false, "C1382: a cena nao foi trocada")


func test_c1382_recarregar_stage_sem_seam_cai_na_recarga_real() -> void:
	var espia := StageEspia.new()
	espia._recarregar_stage()
	assert_eq(espia.reais, 1, "C1382: _recarregar_stage sem seam chama _recarregar_cena_real 1x")
	espia.free()


func test_recarregar_stage_com_seam_nao_usa_a_recarga_real() -> void:
	var espia := StageEspia.new()
	var recargas: Array = []
	espia.recarregar_cena = func() -> void: recargas.append(1)
	espia._recarregar_stage()
	assert_eq(recargas.size(), 1, "seam chamada 1x")
	assert_eq(espia.reais, 0, "recarga real nao chamada com seam")
	espia.free()
