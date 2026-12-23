extends GutTest

# Modo idle parado (?idleparado=1): so o clipe `idle` das plataformas (e dos itens, em test_power_up_icone.gd) fica no quadro 0; os demais clipes seguem.

const PLATAFORMA_CENA := "res://scenes/Platform.tscn"


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = false
	Global.idle_parado = false


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false
	Global.idle_parado = false


func _nova() -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	add_child_autofree(p)
	return p


# Duracao (s) do quadro 0 do idle da cor, lida da folha carregada
func _duracao_quadro0(cor: Enums.COLOR) -> float:
	var sf := PlatformVisuais.frames(cor)
	return sf.get_frame_duration(&"idle", 0) / sf.get_animation_speed(&"idle")


func test_idle_parado_ligado_o_idle_fica_no_quadro_0_apos_varios_quadros_de_tempo() -> void:
	Global.idle_parado = true
	var p := _nova()
	var passo := _duracao_quadro0(p.color) * 1.01
	for i in 12:
		p._avancar_clipe(passo)
	assert_eq(p.clipe_corrente(), &"idle", "segue no idle")
	assert_eq(p.quadro_corrente(), 0, "idle parado no quadro 0")


func test_idle_parado_desligado_o_idle_avanca() -> void:
	var p := _nova()
	assert_gt(PlatformVisuais.frames(p.color).get_frame_count(&"idle"), 1, "fixture: idle tem mais de 1 quadro")
	p._avancar_clipe(_duracao_quadro0(p.color) * 1.01)
	assert_eq(p.quadro_corrente(), 1, "sem o modo o idle avanca para o quadro 1")


func test_idle_parado_ligado_o_land_ainda_avanca_ate_o_fim_e_volta_ao_idle_no_quadro_0() -> void:
	Global.idle_parado = true
	var p := _nova()
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "pouso inicia o land")
	var maior_quadro := 0
	for i in 200:
		p._avancar_clipe(0.02)
		if p.clipe_corrente() != &"land":
			break
		maior_quadro = maxi(maior_quadro, p.quadro_corrente())
	assert_gt(maior_quadro, 0, "o land avancou alem do quadro 0 com o modo ligado")
	assert_eq(p.clipe_corrente(), &"idle", "land terminou e voltou ao idle")
	assert_eq(p.quadro_corrente(), 0, "idle no quadro 0")
	p._avancar_clipe(_duracao_quadro0(p.color) * 3.0)
	assert_eq(p.quadro_corrente(), 0, "idle depois do land segue parado")
