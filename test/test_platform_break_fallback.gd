extends GutTest

# Fallback de _iniciar_break (Platform): sem folha, sem o clipe break ou com break de 0 quadros a plataforma e liberada
# na hora (nao fica presa desmoronando); com a folha normal toca o break e so some ao fim do clipe.
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	# queue_free pendente (fallback) e repeticoes do miolo liberadas: sem este frame o GUT as conta como orfaos
	await get_tree().process_frame


func _nova() -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(Enums.COLOR.VERDE)
	add_child_autofree(p)
	return p


# Mesmo caminho dos testes de quebra: o atraso curto vence no primeiro passo do desmoronamento
func _colapsar(p: Platform) -> void:
	p.iniciar_desmoronamento(0.05)
	p._avancar_desmoronamento(0.06)


func test_folha_normal_toca_o_break_e_nao_e_liberada_na_hora() -> void:
	var p := _nova()
	_colapsar(p)
	assert_true(p.desmoronada, "desmoronada")
	assert_eq(p.clipe_corrente(), &"break", "folha normal toca o break")
	assert_false(p.is_queued_for_deletion(), "folha normal: nao e liberada na hora")


func test_folha_sem_o_clipe_break_libera_a_plataforma_na_hora() -> void:
	var p := _nova()
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	assert_false(frames.has_animation(&"break"), "fixture: a folha nao tem o clipe break")
	p._frames_atual = frames
	_colapsar(p)
	assert_true(p.desmoronada, "desmoronada")
	assert_true(p.is_queued_for_deletion(), "sem o clipe break: liberada na hora (nao fica presa desmoronando)")


func test_clipe_break_com_zero_quadros_libera_a_plataforma_na_hora() -> void:
	var p := _nova()
	var frames := SpriteFrames.new()
	frames.add_animation(&"break")
	assert_eq(frames.get_frame_count(&"break"), 0, "fixture: break com 0 quadros")
	p._frames_atual = frames
	_colapsar(p)
	assert_true(p.desmoronada, "desmoronada")
	assert_true(p.is_queued_for_deletion(), "break com 0 quadros: liberada na hora (nao fica presa desmoronando)")


func test_sem_folha_carregada_libera_a_plataforma_na_hora() -> void:
	var p := _nova()
	p._frames_atual = null
	_colapsar(p)
	assert_true(p.desmoronada, "desmoronada")
	assert_true(p.is_queued_for_deletion(), "sem folha: liberada na hora (nao fica presa desmoronando)")
