extends GutTest

# Rachadura em 3 estagios (clipe crack da folha da cor) no desmoronamento da Platform (o break vive em test_platform_clipes.gd).
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"

var _cor_original: Enums.COLOR


func before_each() -> void:
	_cor_original = Global.cor_gecko
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	Global.cor_gecko = _cor_original
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	# set_largura menor libera repeticoes do miolo com queue_free (fim do frame): sem este frame o GUT as conta como orfaos
	await get_tree().process_frame


func _nova(cor: Enums.COLOR = Enums.COLOR.AMARELO, modificadores: Array = []) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	p.position = Vector2(100.0, 50.0)
	if not modificadores.is_empty():
		p.definir_modificadores(modificadores, DifficultySnapshot.new())
	add_child_autofree(p)
	return p


# Estagio N (1..3) = quadro N-1 do clipe crack da familia da cor (quadros 13..15 da folha), parado: o recorte da ponta
# esquerda aponta para esse quadro do atlas da familia
func _afirmar_estagio(p: Platform, estagio: int, cor: Enums.COLOR = Enums.COLOR.AMARELO) -> void:
	assert_eq(p.clipe_corrente(), &"crack", "estagio %d no clipe crack" % estagio)
	assert_eq(p.quadro_corrente(), estagio - 1, "estagio %d = quadro %d do crack (quadro %d da folha)" % [estagio, estagio - 1, 12 + estagio])
	var esperado := PlatformVisuais.frames(cor).get_frame_texture(&"crack", estagio - 1) as AtlasTexture
	var recorte := p.get_node("Visual/PontaEsq").texture as AtlasTexture
	assert_eq(recorte.atlas, esperado.atlas, "estagio %d usa o atlas da familia da cor %d" % [estagio, cor])
	assert_eq(recorte.region.position, esperado.region.position, "estagio %d recorta o quadro do crack da cor %d" % [estagio, cor])


# C1572 [mutacao]
func test_nao_ha_overlay_de_rachadura_no_visual_nem_propriedade_overlay() -> void:
	var p := _nova()
	assert_null(p.get_node_or_null("Visual/OverlayRachadura"), "nenhum no OverlayRachadura sob Visual")
	var tem_overlay := false
	for propriedade in p.get_property_list():
		if propriedade["name"] == "overlay":
			tem_overlay = true
	assert_false(tem_overlay, "a Platform nao tem propriedade overlay")


# C1567 [mutacao]
func test_estagio_0_volta_ao_idle_e_nao_fica_preso_no_ultimo_quadro_do_crack() -> void:
	var p := _nova()
	assert_eq(p.clipe_corrente(), &"idle", "antes de iniciar: idle")
	p._definir_estagio_rachadura(3)
	assert_eq(p.clipe_corrente(), &"crack", "estagio 3: crack")
	p._definir_estagio_rachadura(0)
	assert_eq(p.clipe_corrente(), &"idle", "estagio 0 volta ao idle")
	assert_eq(p.quadro_corrente(), 0, "idle recomeca no quadro 0")


# C1563 [mutacao] [it]
func test_estagio_1_mostra_o_quadro_13_da_folha_primeiro_do_crack_nao_animado() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(1.0)
	_afirmar_estagio(p, 1)


# C1564 [mutacao] [it]
func test_estagio_2_mostra_o_quadro_14() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.2)
	_afirmar_estagio(p, 2)


# C1565 [mutacao] [it]
func test_estagio_3_mostra_o_quadro_15() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.42)
	_afirmar_estagio(p, 3)


# C1566 [mutacao]
func test_estagio_de_crack_segurado_apos_o_estagio_3_e_meio_segundo_segue_no_quadro_15() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(5.0)
	p._definir_estagio_rachadura(3)
	for i in 30:
		p._avancar_clipe(1.0 / 60.0)
	assert_eq(p.clipe_corrente(), &"crack", "segue no crack (nao volta ao idle)")
	assert_eq(p.quadro_corrente(), 2, "segue no quadro 15 da folha (indice 2 do crack)")
	assert_eq(p._t_quadro, 0.0, "o relogio do quadro nao corre no crack (nao esta animando)")
	assert_false(p.desmoronada, "ainda nao desmoronou")


func _afirmar_estagio_2_na_cor(cor: Enums.COLOR, familia: String) -> void:
	var p := _nova(cor)
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.2)
	assert_eq(PlatformVisuais.familia(cor), familia, "familia da cor %d" % cor)
	_afirmar_estagio(p, 2, cor)
	var recorte := p.get_node("Visual/PontaEsq").texture as AtlasTexture
	assert_true(recorte.atlas.resource_path.ends_with("/%s.png" % familia), "estagio 2 usa a folha %s (veio %s)" % [familia, recorte.atlas.resource_path])


# C1568 [mutacao] [it]
func test_estagio_2_na_cor_verde_usa_o_crack_da_familia_grama_quadro_14() -> void:
	_afirmar_estagio_2_na_cor(Enums.COLOR.VERDE, "grama")


# C1569 [mutacao] [it]
func test_estagio_2_na_cor_amarelo_usa_o_crack_da_familia_mel_quadro_14() -> void:
	_afirmar_estagio_2_na_cor(Enums.COLOR.AMARELO, "mel")


# C1570 [mutacao] [it]
func test_estagio_2_na_cor_azul_usa_o_crack_da_familia_gelo_quadro_14() -> void:
	_afirmar_estagio_2_na_cor(Enums.COLOR.AZUL, "gelo")


# C1571 [mutacao] [it]
func test_estagio_2_na_cor_vermelho_usa_o_crack_da_familia_cogumelo_quadro_14() -> void:
	_afirmar_estagio_2_na_cor(Enums.COLOR.VERMELHO, "cogumelo")


# C890 [it]
func test_tempo_restante_ate_03_mostra_o_estagio_2_e_acima_de_03_segue_no_estagio_1() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.19)  # 0.31: logo acima do limite
	_afirmar_estagio(p, 1)
	var q := _nova()
	q.iniciar_desmoronamento(0.5)
	q._physics_process(0.2)  # 0.3 exato: limite
	_afirmar_estagio(q, 2)


# C891 [it]
func test_tempo_restante_ate_01_mostra_o_estagio_3_ainda_na_arvore_e_sem_desmoronar() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.42)  # 0.5 - 0.42 = 0.08 <= 0.1: estagio 3
	_afirmar_estagio(p, 3)
	assert_false(p.desmoronada, "estagio 3 ainda nao e o colapso")
	assert_true(p.is_inside_tree(), "plataforma ainda na arvore no estagio 3")


# C892
func test_atraso_ate_03_nunca_mostra_o_estagio_1_e_vai_de_2_para_3() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.2)
	assert_eq(p.clipe_corrente(), &"idle", "sem estagio 1 logo apos iniciar (segue no idle)")
	p._physics_process(0.05)  # 0.15
	_afirmar_estagio(p, 2)
	p._physics_process(0.1)  # 0.05
	_afirmar_estagio(p, 3)


# C898
func test_piscante_desmoronando_e_cicladora_no_mesmo_no_cada_canal_no_seu_dono() -> void:
	Global.iniciado = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ciclo := PlatformColorCycle.new()
	ciclo.iniciar(Enums.COLOR.AMARELO, 1.0, rng)
	var rng_pisca := RandomNumberGenerator.new()
	rng_pisca.seed = 3
	var blink := PlatformBlink.new()
	blink.iniciar(rng_pisca, 3.0, 1.0, 0.5)
	blink.definir_fase(2.0)
	var p := _nova(Enums.COLOR.AMARELO, [ciclo, blink])
	p.iniciar_desmoronamento(1.7)
	var permitidos_no: Array = [Platform.PISCA_ALFA_FANTASMA, Platform.PISCA_AVISO_ALFA_BAIXO, 1.0]
	var permitidos_visual: Array = [Platform.AVISO_ALFA_BAIXO, 1.0]
	var viu_pisca := false
	var viu_aviso := false
	var viu_tremor := false
	var estagios := {}
	p._physics_process(0.45)
	for i in 60:
		p._physics_process(0.02)
		var restante: float = p._tempo_restante
		var esperado := 1
		if restante <= 0.1:
			esperado = 3
		elif restante <= 0.3:
			esperado = 2
		estagios[esperado] = true
		assert_eq(p.clipe_corrente(), &"crack", "clipe crack no estagio %d" % esperado)
		assert_eq(p.quadro_corrente(), esperado - 1, "quadro do crack no estagio %d" % esperado)
		var alfa_no: float = p.modulate.a
		var alfa_visual: float = p.visual.modulate.a
		var x: float = p.visual.position.x
		var alfa_ok_no := false
		for permitido in permitidos_no:
			alfa_ok_no = alfa_ok_no or is_equal_approx(alfa_no, permitido)
		var alfa_ok_visual := false
		for permitido in permitidos_visual:
			alfa_ok_visual = alfa_ok_visual or is_equal_approx(alfa_visual, permitido)
		assert_true(alfa_ok_no, "Platform.modulate.a so PISCA_* (veio %s)" % alfa_no)
		assert_true(alfa_ok_visual, "Visual.modulate.a so AVISO_ALFA_BAIXO/1.0 (veio %s)" % alfa_visual)
		if restante <= Platform.AVISO_TREMOR_S:
			assert_eq(absf(x), Platform.TREMOR_AMPLITUDE, "tremor em Visual.position.x na janela de tremor")
			viu_tremor = true
		else:
			assert_eq(x, 0.0, "sem tremor fora da janela")
		viu_pisca = viu_pisca or not is_equal_approx(alfa_no, 1.0)
		viu_aviso = viu_aviso or is_equal_approx(alfa_visual, Platform.AVISO_ALFA_BAIXO)
	assert_true(viu_pisca, "o piscante apareceu em Platform.modulate.a")
	assert_true(viu_aviso, "o pulso da cicladora apareceu em Visual.modulate.a")
	assert_true(viu_tremor, "o tremor apareceu em Visual.position.x")
	assert_eq(estagios.size(), 3, "os 3 estagios de rachadura passaram pelo clipe crack")


# C1573 [mutacao]
func test_tremor_so_na_janela_do_aviso_e_nao_altera_o_quadro_de_crack() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.1)  # 0.4: fora da janela
	assert_eq(p.visual.position.x, 0.0, "fora da janela de tremor o x e 0")
	assert_eq(p.quadro_corrente(), 0, "estagio 1 fora da janela")
	p._physics_process(0.15)  # 0.25: dentro da janela
	assert_eq(absf(p.visual.position.x), Platform.TREMOR_AMPLITUDE, "dentro da janela o x e +-TREMOR_AMPLITUDE")
	assert_eq(p.quadro_corrente(), 1, "o quadro de crack e o do estagio 2, sem interferencia do tremor")
	var q := _nova()
	q.iniciar_desmoronamento(0.2)  # atraso menor que a janela: tremor desde o inicio
	q._physics_process(0.01)
	assert_eq(absf(q.visual.position.x), Platform.TREMOR_AMPLITUDE, "janela = min(AVISO_TREMOR_S, atraso)")


# C899
func test_visual_volta_a_x_zero_ao_fim_e_as_fatias_acompanham_a_largura() -> void:
	var p := _nova()
	p.set_largura(88.0)
	var fatias := [p.get_node("Visual/PontaEsq"), p.get_node("Visual/Miolo"), p.get_node("Visual/PontaDir")]
	var corpo: float = (fatias[0].size.x - Platform.FOLGA_PX) + fatias[1].size.x + (fatias[2].size.x - Platform.FOLGA_PX)
	assert_eq(corpo, 88.0, "as fatias somam a largura apos set_largura(88)")
	p.iniciar_desmoronamento(0.2)
	p._physics_process(0.1)
	assert_eq(absf(p.visual.position.x), Platform.TREMOR_AMPLITUDE, "tremendo antes do colapso")
	p._physics_process(0.2)
	assert_true(p.desmoronada, "colapsou")
	assert_eq(p.visual.position.x, 0.0, "Visual.position.x == 0 ao fim")
