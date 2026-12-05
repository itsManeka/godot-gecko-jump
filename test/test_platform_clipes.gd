extends GutTest

# Clipes idle e land da Platform (folha da cor): idle em loop ao nascer, land no pouso e volta ao idle, sem empilhar e
# com o estagio de rachadura prevalecendo sobre o idle ao fim do land.
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
const JSON_GRAMA := "res://assets/plataformas/grama/grama.json"

var _cor_original: Enums.COLOR


func before_each() -> void:
	_cor_original = Global.cor_gecko
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	Global.cor_livre = false
	Global.cor_gecko = _cor_original
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	# set_largura menor libera repeticoes do miolo com queue_free (fim do frame): sem este frame o GUT as conta como orfaos
	await get_tree().process_frame


func _nova(cor: Enums.COLOR = Enums.COLOR.VERDE, modificadores: Array = []) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	if not modificadores.is_empty():
		p.definir_modificadores(modificadores, DifficultySnapshot.new())
	add_child_autofree(p)
	return p


# Duracoes (s) dos quadros de um clipe lidas do JSON da esteira (nao do SpriteFrames sob teste)
func _duracoes_s(clipe: String) -> Array:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_GRAMA))
	var ms: Array = json["spritekiln"]["animations"][clipe]["directions"]["s"]["durations"]
	var saida: Array = []
	for d in ms:
		saida.append(float(d) / 1000.0)
	return saida


func _soma(valores: Array) -> float:
	var total := 0.0
	for v in valores:
		total += float(v)
	return total


# C1558
func test_plataforma_recem_criada_toca_o_idle_em_loop_nas_4_cores() -> void:
	var duracoes := _duracoes_s("idle")
	for cor in Enums.COLOR.values():
		var p := _nova(cor)
		assert_eq(p.clipe_corrente(), &"idle", "cor %d nasce no idle" % cor)
		assert_eq(p.quadro_corrente(), 0, "cor %d nasce no quadro 0" % cor)
		assert_true(PlatformVisuais.frames(cor).get_animation_loop(&"idle"), "cor %d: idle em loop" % cor)
		p._avancar_clipe(float(duracoes[0]) + 0.001)
		assert_eq(p.quadro_corrente(), 1, "cor %d: o idle avanca para o quadro 1" % cor)
		p._avancar_clipe(_soma(duracoes))
		assert_eq(p.clipe_corrente(), &"idle", "cor %d: o idle segue em loop depois de uma volta" % cor)


# C1559
func test_pouso_poe_o_land_e_ao_somar_as_duracoes_do_json_volta_ao_idle() -> void:
	var duracoes := _duracoes_s("land")
	assert_eq(duracoes.size(), 5, "land do JSON tem 5 quadros")
	var p := _nova()
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "pouso poe o land")
	assert_eq(p.quadro_corrente(), 0, "land comeca no quadro 0")
	var soma := _soma(duracoes)
	p._avancar_clipe(soma - float(duracoes[4]))
	assert_eq(p.clipe_corrente(), &"land", "soma menos o ultimo quadro: ainda no land")
	assert_eq(p.quadro_corrente(), 4, "no ultimo quadro do land")
	p._avancar_clipe(float(duracoes[4]) - 0.01)
	assert_eq(p.clipe_corrente(), &"land", "faltando 10 ms: segue no land")
	p._avancar_clipe(0.02)
	assert_eq(p.clipe_corrente(), &"idle", "soma completa: volta ao idle")
	assert_eq(p.quadro_corrente(), 0, "idle recomeca no quadro 0")


# C1560
func test_pouso_em_plataforma_desmoronada_ou_oculta_por_piscar_nao_poe_o_land() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.05)
	p._physics_process(0.06)
	assert_true(p.desmoronada, "desmoronada")
	var antes := p.clipe_corrente()
	assert_eq(antes, &"break", "desmoronada esta no break")
	p.notificar_pouso()
	assert_ne(p.clipe_corrente(), &"land", "desmoronada nao recebe o land")
	assert_eq(p.clipe_corrente(), antes, "o clipe corrente permanece o mesmo")
	Global.iniciado = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var blink := PlatformBlink.new()
	blink.iniciar(rng, 3.0, 1.0, 0.5)
	blink.definir_fase(3.5)
	var q := _nova(Enums.COLOR.AMARELO, [blink])
	assert_true(q.esta_pisca_oculta(), "fase 3.5: invisivel por piscar")
	q.notificar_pouso()
	assert_eq(q.clipe_corrente(), &"idle", "oculta por piscar nao recebe o land")
	assert_true(q.esta_pisca_oculta(), "segue oculta")


# C1561
func test_dois_pousos_em_sequencia_terminam_em_idle_uma_vez_sem_empilhar() -> void:
	var duracoes := _duracoes_s("land")
	var soma := _soma(duracoes)
	var p := _nova()
	p.notificar_pouso()
	p._avancar_clipe(float(duracoes[0]) + float(duracoes[1]) + 0.001)
	assert_eq(p.clipe_corrente(), &"land", "no meio do land")
	var quadro := p.quadro_corrente()
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "o 2o pouso nao troca o clipe")
	assert_eq(p.quadro_corrente(), quadro, "o 2o pouso nao reinicia nem empilha o land")
	p._avancar_clipe(soma)
	assert_eq(p.clipe_corrente(), &"idle", "um land so: termina em idle")
	p._avancar_clipe(soma)
	assert_eq(p.clipe_corrente(), &"idle", "nenhum land fantasma depois do idle")


func _afirmar_crack_no_fim_do_land(p: Platform, rotulo: String) -> void:
	var soma := _soma(_duracoes_s("land"))
	assert_eq(p.clipe_corrente(), &"land", "%s: land em curso" % rotulo)
	p._avancar_clipe(soma + 0.001)
	assert_eq(p.clipe_corrente(), &"crack", "%s: ao fim do land o estagio de crack prevalece (nao idle)" % rotulo)
	assert_eq(p.quadro_corrente(), 0, "%s: estagio 1 = quadro 0 do crack (quadro 13 da folha)" % rotulo)


# C1562
func test_pouso_e_desmoronamento_no_mesmo_frame_nas_duas_ordens_terminam_no_estagio_de_crack_1() -> void:
	var a := _nova()
	a.notificar_pouso()
	a.iniciar_desmoronamento(1.0)
	_afirmar_crack_no_fim_do_land(a, "pouso e depois desmoronamento")
	var b := _nova()
	b.iniciar_desmoronamento(1.0)
	assert_eq(b.clipe_corrente(), &"crack", "a rachadura nasce no clipe crack")
	b.notificar_pouso()
	_afirmar_crack_no_fim_do_land(b, "desmoronamento e depois pouso")


# Colapsa a plataforma ja no primeiro frame do break (o relogio do clipe nao andou: so o desmoronamento avancou)
func _colapsar(p: Platform) -> void:
	p.iniciar_desmoronamento(0.05)
	p._avancar_desmoronamento(0.06)


func _contar_colapsos(p: Platform) -> Array:
	var contagem := [0]
	p.colapsou.connect(func() -> void: contagem[0] += 1)
	return contagem


func _invalidas() -> int:
	var n := 0
	for p in Global.platforms:
		if not is_instance_valid(p):
			n += 1
	return n


# C1574
func test_colapso_poe_o_break_desde_o_primeiro_frame_com_colisao_off_e_colapsou_uma_vez() -> void:
	var p := _nova()
	var colapsos := _contar_colapsos(p)
	_colapsar(p)
	assert_true(p.desmoronada, "desmoronada desde o primeiro frame do clipe")
	assert_true(p.shape.disabled, "colisao desligada desde o primeiro frame do clipe")
	assert_eq(colapsos[0], 1, "colapsou emitido exatamente 1 vez")
	assert_eq(p.clipe_corrente(), &"break", "o clipe e o break")
	assert_eq(p.quadro_corrente(), 0, "no primeiro quadro do break")
	assert_false(p.is_queued_for_deletion(), "a plataforma nao some antes do clipe")


# C1575
func test_durante_o_break_a_cor_da_plataforma_nao_reativa_a_colisao_com_e_sem_cor_livre() -> void:
	var p := _nova(Enums.COLOR.VERDE)
	Global.cor_gecko = Enums.COLOR.VERDE
	_colapsar(p)
	for cor_livre in [false, true]:
		Global.cor_livre = cor_livre
		p.player_color_changed(Enums.COLOR.VERDE)
		assert_true(p.shape.disabled, "player_color_changed(cor da plataforma) nao colide (cor_livre=%s)" % cor_livre)
		assert_true(Global.platforms.has(p), "segue em Global.platforms durante o break")
		Global.player_color_changed(Enums.COLOR.VERDE, null)
		assert_true(p.shape.disabled, "Global.player_color_changed(cor, null) nao colide (cor_livre=%s)" % cor_livre)
	assert_eq(p.clipe_corrente(), &"break", "o break segue tocando")


# C1576
func test_break_vive_a_soma_das_duracoes_do_json_e_so_entao_libera_o_no() -> void:
	var duracoes := _duracoes_s("break")
	assert_eq(duracoes.size(), 6, "break do JSON tem 6 quadros")
	var p := _nova()
	_colapsar(p)
	p._avancar_clipe(_soma(duracoes) - float(duracoes[5]))
	assert_eq(p.clipe_corrente(), &"break", "um quadro antes do fim: ainda no break")
	assert_eq(p.quadro_corrente(), 5, "no ultimo quadro do break")
	assert_true(p.is_inside_tree(), "na arvore no ultimo quadro")
	assert_false(p.is_queued_for_deletion(), "nao liberada no ultimo quadro")
	p._avancar_clipe(float(duracoes[5]) - 0.01)
	assert_false(p.is_queued_for_deletion(), "faltando 10 ms: segue viva")
	p._avancar_clipe(0.02)
	assert_true(p.is_queued_for_deletion(), "soma completa: liberada")


# C1577
func test_segundo_iniciar_desmoronamento_durante_o_break_nao_reinicia_nem_emite_de_novo() -> void:
	var duracoes := _duracoes_s("break")
	var p := _nova()
	var colapsos := _contar_colapsos(p)
	_colapsar(p)
	p._avancar_clipe(float(duracoes[0]) + float(duracoes[1]) + 0.001)
	assert_eq(p.quadro_corrente(), 2, "no meio do break")
	p.iniciar_desmoronamento(1.0)
	p._avancar_desmoronamento(2.0)
	assert_eq(p.clipe_corrente(), &"break", "o 2o iniciar nao tira do break")
	assert_eq(p.quadro_corrente(), 2, "o 2o iniciar nao reinicia o break")
	assert_eq(colapsos[0], 1, "colapsou nao e emitido de novo")


# C1578
func test_com_sem_derrota_colapsou_nao_e_emitido_mas_o_break_toca_e_o_no_e_liberado() -> void:
	Global.sem_derrota = true
	var p := _nova()
	var colapsos := _contar_colapsos(p)
	_colapsar(p)
	assert_eq(colapsos[0], 0, "sem colapsou com sem_derrota")
	assert_eq(p.clipe_corrente(), &"break", "o break toca")
	assert_false(p.is_queued_for_deletion(), "nao some antes do clipe")
	p._avancar_clipe(_soma(_duracoes_s("break")) + 0.001)
	assert_true(p.is_queued_for_deletion(), "liberada ao fim do clipe")


# C1579
func test_global_platforms_tem_a_plataforma_no_break_e_nao_a_contem_apos_a_liberacao() -> void:
	var p := _nova()
	var id := p.get_instance_id()
	_colapsar(p)
	assert_true(Global.platforms.has(p), "durante o clipe segue em Global.platforms (com desmoronada)")
	assert_true(p.desmoronada, "desmoronada")
	p._avancar_clipe(_soma(_duracoes_s("break")) + 0.001)
	await wait_process_frames(2)
	assert_false(is_instance_valid(instance_from_id(id)) and Global.platforms.has(instance_from_id(id)), "apos a liberacao nao esta em Global.platforms")
	assert_eq(_invalidas(), 0, "nenhuma referencia invalida sobra em Global.platforms")
	var q := _nova()
	var id_q := q.get_instance_id()
	var outra := _nova()
	var antes := Global.platforms.size()
	_colapsar(q)
	q._on_VisibilityNotifier2D_screen_exited()
	await wait_process_frames(2)
	assert_false(is_instance_valid(instance_from_id(id_q)), "screen_exited no meio do clipe libera")
	assert_eq(Global.platforms.size(), antes - 1, "removida uma vez so")
	assert_true(Global.platforms.has(outra), "a outra plataforma segue")
	assert_eq(_invalidas(), 0, "sem referencia invalida apos screen_exited")


# C1581
func test_sem_pedacos_o_pai_perde_so_a_plataforma_e_fora_da_arvore_o_colapso_nao_da_erro() -> void:
	var p := _nova()
	var filhos := get_child_count()
	_colapsar(p)
	assert_eq(get_child_count(), filhos, "durante o break o pai tem os mesmos filhos (nenhum no de burst)")
	p._avancar_clipe(_soma(_duracoes_s("break")) + 0.001)
	await wait_process_frames(2)
	assert_eq(get_child_count(), filhos - 1, "apos o clipe o pai perde so a plataforma")
	var q := _nova()
	remove_child(q)
	_colapsar(q)
	assert_true(q.desmoronada, "colapsou sem pai")
	q.queue_free()


# C1582
func test_break_nas_larguras_88_e_120_nao_corta_o_desenho_ao_recorte_de_96() -> void:
	for largura in [88.0, 120.0]:
		var p := _nova()
		p.set_largura(largura)
		_colapsar(p)
		var esq := p.get_node("Visual/PontaEsq") as TextureRect
		var dir := p.get_node("Visual/PontaDir") as TextureRect
		for i in PlatformVisuais.frames(Enums.COLOR.VERDE).get_frame_count(&"break"):
			p._definir_clipe(&"break", i)
			var quadro := PlatformVisuais.frames(Enums.COLOR.VERDE).get_frame_texture(&"break", i) as AtlasTexture
			var base := quadro.region.position.x
			var r_esq := (esq.texture as AtlasTexture).region
			var r_dir := (dir.texture as AtlasTexture).region
			assert_eq(r_esq.position.x - base, 0.0, "largura %s quadro %d: ponta esquerda comeca na coluna 0 (folga 0..16 incluida)" % [largura, i])
			assert_eq(r_dir.end.x - base, Platform.QUADRO_PX, "largura %s quadro %d: ponta direita vai ate a coluna 128 (folga 112..128 incluida)" % [largura, i])
		assert_eq(esq.position.x, -largura / 2.0 - Platform.FOLGA_PX, "largura %s: a folga da ponta esquerda passa da borda do corpo" % largura)
