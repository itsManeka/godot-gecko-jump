extends GutTest

const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
const JSON_GRAMA := "res://assets/plataformas/grama/grama.json"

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


func _nova(cor: Enums.COLOR = Enums.COLOR.AMARELO, ciclo: PlatformColorCycle = null) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	if ciclo != null:
		# f795: o ciclo e o aviso so correm com a partida iniciada (before_each zera; after_each tambem)
		Global.set_iniciado(true)
		p.definir_modificadores([ciclo], DifficultySnapshot.new())
	add_child_autofree(p)
	return p


# Familia da esteira exibida (nome da folha do atlas das fatias): a cor e a familia, nunca o modulate
func _familia_da(p: Platform) -> String:
	var atlas := (p.get_node("Visual/PontaEsq") as TextureRect).texture as AtlasTexture
	return atlas.atlas.resource_path.get_file().get_basename()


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


# Avanca o relogio do clipe ate a troca de cor terminar (change_out, neutro, change_in)
func _concluir_troca(p: Platform) -> void:
	for i in 40:
		if not p._em_troca():
			return
		p._avancar_clipe(0.05)


func _ciclo(cor_inicial: Enums.COLOR, periodo: float) -> PlatformColorCycle:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ciclo := PlatformColorCycle.new()
	ciclo.iniciar(cor_inicial, periodo, rng)
	return ciclo


# C879 [mutacao]: a troca muda color e textura no mesmo frame
func test_trocar_cor_muda_color_textura_e_colisao_pela_cor_do_gecko() -> void:
	var p := _nova(Enums.COLOR.AMARELO)
	Global.cor_gecko = Enums.COLOR.VERDE
	p.trocar_cor(Enums.COLOR.VERDE)
	assert_eq(p.color, Enums.COLOR.VERDE, "color novo")
	_concluir_troca(p)
	assert_eq(_familia_da(p), "grama", "textura nova (verde = grama) ao fim da troca")
	assert_eq(p.visual.modulate, Color.WHITE, "Visual.modulate branco apos a troca")
	assert_false(p.shape.disabled, "cor igual a do gecko: colisao ligada")
	p.trocar_cor(Enums.COLOR.AZUL)
	assert_eq(p.color, Enums.COLOR.AZUL, "color azul")
	_concluir_troca(p)
	assert_eq(_familia_da(p), "gelo", "textura azul = gelo ao fim da troca")
	assert_true(p.shape.disabled, "cor diferente da do gecko: colisao desligada")


func test_desmoronada_continua_desabilitada_apos_trocar_cor_para_a_do_gecko() -> void:
	var p := _nova(Enums.COLOR.AMARELO)
	p.desmoronada = true
	Global.cor_gecko = Enums.COLOR.VERDE
	p.trocar_cor(Enums.COLOR.VERDE)
	assert_true(p.shape.disabled, "desmoronada nunca reativa")


func test_gecko_na_plataforma_trava_o_ciclo_e_sem_plataforma_retoma() -> void:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 1.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	Global.player_color_changed(Enums.COLOR.VERDE, p)
	assert_true(p.esta_travada(), "gecko em cima: travada")
	p._physics_process(1.5)
	assert_eq(p.color, Enums.COLOR.AMARELO, "travada nao troca")
	Global.player_color_changed(Enums.COLOR.VERDE, null)
	assert_false(p.esta_travada(), "gecko saiu: destravada")
	p._physics_process(1.1)
	assert_eq(p.color, ciclo.cor_atual(), "retomou e trocou")
	assert_ne(p.color, Enums.COLOR.AMARELO, "cor mudou")


func test_trava_limpa_quando_o_gecko_troca_para_outra_plataforma() -> void:
	var a := _nova(Enums.COLOR.AMARELO)
	var b := _nova(Enums.COLOR.AMARELO)
	Global.player_color_changed(Enums.COLOR.VERDE, a)
	assert_true(a.esta_travada(), "a travada")
	assert_false(b.esta_travada(), "b livre")
	Global.player_color_changed(Enums.COLOR.VERDE, b)
	assert_false(a.esta_travada(), "a destravada ao gecko ir para b")
	assert_true(b.esta_travada(), "b travada")


# C883 [mutacao] + C884 [mutacao]: no aviso a textura alterna color/proxima_cor e Visual.modulate.a alterna 1.0/0.55;
# fora do aviso e apos a troca: textura da cor nova e Visual.modulate == Color.WHITE
func test_aviso_alterna_textura_pulsa_alfa_e_volta_ao_normal_apos_a_troca() -> void:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 1.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	var tex_atual := PlatformVisuais.familia(Enums.COLOR.AMARELO)
	var tex_proxima := PlatformVisuais.familia(ciclo.proxima_cor())
	assert_ne(tex_atual, tex_proxima, "cor atual e proxima tem texturas distintas")
	p._physics_process(0.3)
	assert_eq(_familia_da(p), tex_atual, "fora do aviso: textura atual")
	assert_eq(p.visual.modulate, Color.WHITE, "fora do aviso: Visual.modulate branco (alfa 1.0)")
	var viu_atual := false
	var viu_proxima := false
	var alfa_baixo := false
	var alfa_cheio := false
	for i in 20:
		p._physics_process(0.02)
		var alfa: float = p.visual.modulate.a
		if _familia_da(p) == tex_atual:
			viu_atual = true
			assert_almost_eq(alfa, 1.0, 0.0001, "textura atual com alfa 1.0")
		if _familia_da(p) == tex_proxima:
			viu_proxima = true
			assert_almost_eq(alfa, Platform.AVISO_ALFA_BAIXO, 0.0001, "textura proxima com alfa baixo")
		if is_equal_approx(alfa, Platform.AVISO_ALFA_BAIXO):
			alfa_baixo = true
		if is_equal_approx(alfa, 1.0):
			alfa_cheio = true
		assert_eq(p.modulate.a, 1.0, "Platform.modulate.a fica 1.0 no aviso da cicladora")
	assert_true(ciclo.em_aviso(), "dentro do aviso")
	assert_true(viu_atual, "mostrou a textura atual")
	assert_true(viu_proxima, "mostrou a textura da proxima cor")
	assert_true(alfa_baixo, "alfa baixo (0.55) apareceu")
	assert_true(alfa_cheio, "alfa 1.0 apareceu")
	p._physics_process(0.4)
	assert_eq(p.color, ciclo.cor_atual(), "trocou")
	_concluir_troca(p)
	assert_eq(_familia_da(p), PlatformVisuais.familia(p.color), "apos a troca: textura da cor nova")
	assert_eq(p.visual.modulate, Color.WHITE, "apos a troca: Visual.modulate branco (alfa 1.0)")


# C884 [mutacao]: fora do aviso e logo apos a troca, a textura e a da cor nova e Visual.modulate e Color.WHITE (alfa 1.0)
func test_fora_do_aviso_e_apos_a_troca_a_textura_e_a_nova_e_visual_modulate_e_branco() -> void:
	var p := _nova(Enums.COLOR.AMARELO, _ciclo(Enums.COLOR.AMARELO, 2.0))
	p._physics_process(0.3)
	assert_eq(p.visual.modulate, Color.WHITE, "fora do aviso: Visual.modulate branco com alfa 1.0")
	p = _plataforma_mostrando_a_proxima_cor()
	assert_almost_eq(p.visual.modulate.a, Platform.AVISO_ALFA_BAIXO, 0.0001, "precondicao: aviso com alfa baixo na tela")
	p._physics_process(0.5)
	var nova: int = p.obter_ciclo().cor_atual()
	assert_eq(p.color, nova, "trocou")
	_concluir_troca(p)
	assert_eq(_familia_da(p), PlatformVisuais.familia(nova), "textura da cor nova ao fim da troca")
	assert_eq(p.visual.modulate, Color.WHITE, "logo apos a troca: Visual.modulate branco com alfa 1.0")


# C885 [mutacao]: travada ou desmoronada em aviso nao alterna textura nem pulsa alfa
func test_travada_ou_desmoronada_em_aviso_nao_alterna_textura_nem_alfa() -> void:
	var tex_atual := PlatformVisuais.familia(Enums.COLOR.AMARELO)
	var p := _plataforma_mostrando_a_proxima_cor()
	assert_ne(_familia_da(p), tex_atual, "precondicao: o aviso mostra a textura da proxima cor")
	p.definir_travada(true)
	for i in 20:
		p._physics_process(0.02)
		assert_eq(_familia_da(p), tex_atual, "travada: textura nao alterna")
		assert_eq(p.visual.modulate, Color.WHITE, "travada: Visual.modulate branco")
	var q := _plataforma_mostrando_a_proxima_cor()
	assert_ne(_familia_da(q), tex_atual, "precondicao: o aviso mostra a textura da proxima cor")
	q.desmoronada = true
	for i in 10:
		q._physics_process(0.02)
		assert_eq(_familia_da(q), tex_atual, "desmoronada: textura nao alterna")
		assert_eq(q.visual.modulate, Color.WHITE, "desmoronada: Visual.modulate branco")


# Cicladora de periodo 2 s em aviso (a partir de 1,4 s), avancada ate a fase que mostra a textura da proxima cor
func _plataforma_mostrando_a_proxima_cor() -> Platform:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 2.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	var tex_atual := PlatformVisuais.familia(Enums.COLOR.AMARELO)
	p._physics_process(1.5)
	for i in 12:
		if _familia_da(p) != tex_atual:
			break
		p._physics_process(0.02)
	return p


# C1955 [mutacao] (f795, issue #63): partida parada (overlay de derrota zera iniciado) congela o ciclo de cor
func test_ciclo_de_cor_congela_com_a_partida_parada_e_nao_troca_color_nem_textura() -> void:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 1.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	Global.set_iniciado(true)
	p._physics_process(0.1)
	Global.set_iniciado(false)
	for i in 150:
		p._physics_process(0.02)
	assert_eq(p.color, Enums.COLOR.AMARELO, "C1955: partida parada, color nao muda apos 3 periodos do ciclo")
	assert_eq(_familia_da(p), "mel", "C1955: partida parada, textura nao muda apos 3 periodos do ciclo")


# C1956 [mutacao] (f795, issue #63): partida parada congela o aviso (relogio, alfa e textura)
func test_aviso_congela_com_a_partida_parada_e_nao_avanca_tempo_alfa_nem_textura() -> void:
	Global.set_iniciado(true)
	var p := _plataforma_mostrando_a_proxima_cor()
	assert_true(p.obter_ciclo().em_aviso(), "precondicao: em aviso")
	var tempo := p._tempo_aviso
	var alfa := p.visual.modulate
	var familia := _familia_da(p)
	Global.set_iniciado(false)
	for i in 10:
		p._physics_process(0.02)
		assert_eq(p._tempo_aviso, tempo, "C1956: partida parada, _tempo_aviso nao avanca (passo %d)" % i)
		assert_eq(p.visual.modulate, alfa, "C1956: partida parada, Visual.modulate igual (passo %d)" % i)
		assert_eq(_familia_da(p), familia, "C1956: partida parada, textura igual (passo %d)" % i)


# C1957: controle positivo, com a partida iniciada o ciclo troca de cor e o aviso alterna a textura e pulsa o alfa
func test_com_a_partida_iniciada_o_ciclo_troca_de_cor_e_o_aviso_alterna_e_pulsa() -> void:
	Global.set_iniciado(true)
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 1.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	for i in 55:
		p._physics_process(0.02)
	assert_ne(p.color, Enums.COLOR.AMARELO, "C1957: iniciada, o ciclo trocou a cor")
	var q := _plataforma_mostrando_a_proxima_cor()
	var familias := {}
	var alfas := {}
	for i in 20:
		q._physics_process(0.02)
		familias[_familia_da(q)] = true
		alfas[snappedf(q.visual.modulate.a, 0.01)] = true
	assert_gt(familias.size(), 1, "C1957: iniciada, o aviso alterna a textura")
	assert_gt(alfas.size(), 1, "C1957: iniciada, o aviso pulsa o alfa")


# C1958 [mutacao]: modo sem derrota nunca congela (iniciado segue verdadeiro): ciclo e aviso rodam
func test_modo_sem_derrota_com_partida_iniciada_o_ciclo_e_o_aviso_seguem_rodando() -> void:
	Global.sem_derrota = true
	var p := _nova(Enums.COLOR.AMARELO, _ciclo(Enums.COLOR.AMARELO, 1.0))
	Global.set_iniciado(true)
	p._physics_process(0.5)
	p._physics_process(0.2)
	assert_gt(p._tempo_aviso, 0.0, "C1958: sem derrota, o aviso corre")
	for i in 20:
		p._physics_process(0.02)
	assert_ne(p.color, Enums.COLOR.AMARELO, "C1958: sem derrota, o ciclo troca a cor")


# C1959 [mutacao]: antes do inicio (menu, iniciado=false do before_each) ciclo e aviso nao correm; congelar nao limpa o aviso
func test_antes_do_inicio_ciclo_e_aviso_nao_correm_e_congelar_nao_limpa_o_aviso() -> void:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 1.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	Global.set_iniciado(false)
	for i in 100:
		p._physics_process(0.02)
	assert_eq(p.color, Enums.COLOR.AMARELO, "C1959: menu, o ciclo nao troca a cor")
	assert_eq(p._tempo_aviso, 0.0, "C1959: menu, o aviso nao corre")
	assert_false(ciclo.em_aviso(), "C1959: menu, o relogio do ciclo nao avancou")
	var q := _plataforma_mostrando_a_proxima_cor()
	var alfa := q.visual.modulate
	assert_almost_eq(alfa.a, Platform.AVISO_ALFA_BAIXO, 0.0001, "precondicao: aviso com alfa baixo")
	Global.set_iniciado(false)
	q._physics_process(0.02)
	assert_eq(q.visual.modulate, alfa, "C1959: congelar mantem o visual do aviso (nao chama _limpar_aviso_visual)")
	assert_true(q._em_aviso_visual, "C1959: aviso parado segue marcado como aviso visual")


func test_plataforma_sem_ciclo_nao_tem_ciclo_nem_filho_novo() -> void:
	var p := _nova(Enums.COLOR.AMARELO)
	var referencia: Node = load(PLATAFORMA_CENA).instantiate()
	autofree(referencia)
	assert_null(p.obter_ciclo(), "sem ciclo")
	assert_eq(p.get_child_count(), referencia.get_child_count(), "nenhum filho visual novo")


func test_troca_adiada_enquanto_o_corpo_do_gecko_sobrepoe() -> void:
	var p := _nova(Enums.COLOR.AMARELO)
	p.global_position = Vector2(100.0, 100.0)
	Global.cor_gecko = Enums.COLOR.VERDE
	p.player_color_changed(Enums.COLOR.VERDE)
	var corpo := CharacterBody2D.new()
	var forma := CollisionShape2D.new()
	var ret := RectangleShape2D.new()
	ret.size = Vector2(10.0, 10.0)
	forma.shape = ret
	corpo.add_child(forma)
	add_child_autofree(corpo)
	corpo.global_position = Vector2(100.0, 100.0)
	await wait_physics_frames(3)
	p.trocar_cor(Enums.COLOR.VERDE)
	assert_eq(p.color, Enums.COLOR.AMARELO, "troca adiada com o gecko sobreposto")
	assert_eq(_familia_da(p), "mel", "textura segue a antiga com a troca adiada")
	assert_true(p.shape.disabled, "nao solidifica sobre o gecko")
	corpo.global_position = Vector2(100.0, 400.0)
	await wait_physics_frames(3)
	p._physics_process(0.016)
	assert_eq(p.color, Enums.COLOR.VERDE, "gecko saiu: troca aplicada")
	_concluir_troca(p)
	assert_eq(_familia_da(p), "grama", "textura nova so depois da troca aplicar")
	assert_false(p.shape.disabled, "solida depois que o gecko saiu")


# C1583 [mutacao]: change_out (familia antiga) -> neutro -> change_in (familia nova) -> idle da nova; cada fase dura o
# que o JSON manda (out + in) mais o neutro
func test_troca_real_toca_change_out_neutro_change_in_e_idle_cada_um_na_sua_familia() -> void:
	var duracao_out := _soma(_duracoes_s("change_out"))
	var duracao_in := _soma(_duracoes_s("change_in"))
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.VERDE)
	p.trocar_cor(Enums.COLOR.VERMELHO)
	assert_eq(p.clipe_corrente(), &"change_out", "a troca abre no change_out")
	assert_eq(_familia_da(p), "grama", "change_out na familia da cor antiga (verde = grama)")
	p._avancar_clipe(duracao_out - 0.005)
	assert_eq(p.clipe_corrente(), &"change_out", "faltando 5 ms: segue no change_out")
	assert_eq(p.quadro_corrente(), 1, "no ultimo quadro do change_out")
	assert_eq(_familia_da(p), "grama", "ainda na familia antiga")
	p._avancar_clipe(0.01)
	assert_eq(p.clipe_corrente(), &"neutro", "soma do change_out: quadro neutro")
	var silhueta := PlatformVisuais.frames(Enums.COLOR.VERDE).get_frame_texture(&"change_out", 1) as AtlasTexture
	var recorte := (p.get_node("Visual/PontaEsq") as TextureRect).texture as AtlasTexture
	assert_eq(recorte.region.position, silhueta.region.position, "o neutro mostra a silhueta (ultimo quadro do change_out)")
	p._avancar_clipe(Platform.NEUTRO_S - 0.01)
	assert_eq(p.clipe_corrente(), &"neutro", "faltando 10 ms do neutro: segue nele")
	p._avancar_clipe(0.02)
	assert_eq(p.clipe_corrente(), &"change_in", "fim do neutro: change_in")
	assert_eq(_familia_da(p), "cogumelo", "change_in na familia da cor nova (vermelho = cogumelo)")
	p._avancar_clipe(duracao_in - 0.005)
	assert_eq(p.clipe_corrente(), &"change_in", "faltando 5 ms: segue no change_in")
	assert_eq(p.quadro_corrente(), 3, "no ultimo quadro do change_in")
	p._avancar_clipe(0.01)
	assert_eq(p.clipe_corrente(), &"idle", "soma do change_in: idle")
	assert_eq(p.quadro_corrente(), 0, "idle recomeca no quadro 0")
	assert_eq(_familia_da(p), "cogumelo", "idle da cor nova")


# C1584 [mutacao]: color e colisao mudam no frame da troca, com o change_out ainda tocando
func test_color_e_colisao_mudam_no_frame_da_troca_com_o_change_out_ainda_tocando() -> void:
	Global.cor_gecko = Enums.COLOR.VERMELHO
	var p := _nova(Enums.COLOR.VERDE)
	p.player_color_changed(Enums.COLOR.VERMELHO)
	assert_true(p.shape.disabled, "cor diferente da do gecko: sem colisao")
	p.trocar_cor(Enums.COLOR.VERMELHO)
	assert_eq(p.clipe_corrente(), &"change_out", "o clipe ainda e o change_out")
	assert_eq(p.color, Enums.COLOR.VERMELHO, "color ja e a nova")
	assert_false(p.shape.disabled, "colisao ligada no frame da troca (cor do gecko = cor nova)")
	p.player_color_changed(Enums.COLOR.AZUL)
	assert_true(p.shape.disabled, "player_color_changed usa a cor nova: gecko azul nao colide")
	p.player_color_changed(Enums.COLOR.VERMELHO)
	assert_false(p.shape.disabled, "player_color_changed usa a cor nova: gecko vermelho colide")
	assert_eq(p.clipe_corrente(), &"change_out", "o change_out segue tocando")


# C1585 [mutacao]: troca adiada (gecko sobreposto) guarda a cor pendente e deixa o idle antigo; ao liberar, o change_out comeca
func test_troca_adiada_guarda_a_cor_pendente_no_idle_antigo_e_o_change_out_comeca_ao_liberar() -> void:
	var p := _nova(Enums.COLOR.AMARELO)
	p.global_position = Vector2(100.0, 100.0)
	Global.cor_gecko = Enums.COLOR.VERDE
	p.player_color_changed(Enums.COLOR.VERDE)
	var corpo := CharacterBody2D.new()
	var forma := CollisionShape2D.new()
	var ret := RectangleShape2D.new()
	ret.size = Vector2(10.0, 10.0)
	forma.shape = ret
	corpo.add_child(forma)
	add_child_autofree(corpo)
	corpo.global_position = Vector2(100.0, 100.0)
	await wait_physics_frames(3)
	p.trocar_cor(Enums.COLOR.VERDE)
	assert_eq(p._cor_pendente, Enums.COLOR.VERDE, "cor pendente guardada")
	assert_eq(p.clipe_corrente(), &"idle", "clipe antigo permanece (idle)")
	assert_eq(_familia_da(p), "mel", "familia antiga permanece")
	assert_eq(p.color, Enums.COLOR.AMARELO, "color antigo")
	corpo.global_position = Vector2(100.0, 400.0)
	await wait_physics_frames(3)
	p._physics_process(0.016)
	assert_eq(p.color, Enums.COLOR.VERDE, "gecko saiu: troca aplicada")
	assert_eq(p.clipe_corrente(), &"change_out", "ao liberar o change_out comeca")
	assert_eq(_familia_da(p), "mel", "change_out na familia da cor antiga")
	assert_eq(p._cor_pendente, -1, "cor pendente consumida")


# C1586 [mutacao]: desmoronada com cor pendente nao troca; o break nao e interrompido pelo change_out
func test_desmoronada_com_cor_pendente_nao_troca_e_o_break_nao_e_interrompido() -> void:
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.AMARELO)
	p._cor_pendente = Enums.COLOR.VERDE
	p.iniciar_desmoronamento(0.05)
	p._avancar_desmoronamento(0.06)
	assert_eq(p.clipe_corrente(), &"break", "colapso poe o break")
	for i in 5:
		p._physics_process(0.016)
	assert_eq(p.color, Enums.COLOR.AMARELO, "desmoronada nao troca de cor")
	assert_eq(p.clipe_corrente(), &"break", "o break nao e interrompido por change_out")
	assert_eq(_familia_da(p), "mel", "o break segue na familia da cor")


func test_plataforma_rachando_troca_a_familia_direto_no_crack_sem_esconder_o_estagio() -> void:
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.VERDE)
	p.iniciar_desmoronamento(1.0)
	assert_eq(p.clipe_corrente(), &"crack", "rachando: clipe crack")
	p.trocar_cor(Enums.COLOR.VERMELHO)
	assert_eq(p.clipe_corrente(), &"crack", "a troca nao tira do crack")
	assert_eq(p.quadro_corrente(), 0, "estagio 1 mantido")
	assert_eq(_familia_da(p), "cogumelo", "familia nova direto")


# C1587 [mutacao]: Visual.modulate volta a branco apos a troca e ao fim do aviso
func test_visual_modulate_volta_a_branco_apos_a_troca_e_ao_fim_do_aviso() -> void:
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.AMARELO)
	p.visual.modulate = Color(1.0, 1.0, 1.0, Platform.AVISO_ALFA_BAIXO)
	p.trocar_cor(Enums.COLOR.VERDE)
	assert_eq(p.visual.modulate, Color.WHITE, "logo apos a troca: branco")
	var q := _plataforma_mostrando_a_proxima_cor()
	assert_almost_eq(q.visual.modulate.a, Platform.AVISO_ALFA_BAIXO, 0.0001, "precondicao: aviso com alfa baixo")
	q.definir_travada(true)
	q._physics_process(0.02)
	assert_eq(q.visual.modulate, Color.WHITE, "fim do aviso: branco")


# C1588 [mutacao]: no aviso o idle alterna entre as duas familias a AVISO_FASES_POR_S e nenhum change_* toca
func test_aviso_alterna_o_idle_das_duas_familias_no_ritmo_e_sem_change_out_nem_change_in() -> void:
	var ciclo := _ciclo(Enums.COLOR.AMARELO, 2.0)
	var p := _nova(Enums.COLOR.AMARELO, ciclo)
	var tex_atual := PlatformVisuais.familia(Enums.COLOR.AMARELO)
	var tex_proxima := PlatformVisuais.familia(ciclo.proxima_cor())
	p._physics_process(1.39)
	var anterior := ""
	var mudancas := 0
	var corrida := 0
	var corrida_maxima := 0
	var viu_atual := false
	var viu_proxima := false
	for i in 25:
		p._physics_process(0.02)
		assert_true(ciclo.em_aviso(), "passo %d: dentro do aviso" % i)
		assert_eq(p.clipe_corrente(), &"idle", "passo %d: so o idle durante o aviso" % i)
		var familia := _familia_da(p)
		viu_atual = viu_atual or familia == tex_atual
		viu_proxima = viu_proxima or familia == tex_proxima
		if familia != anterior and anterior != "":
			mudancas += 1
			corrida = 0
		corrida += 1
		corrida_maxima = maxi(corrida_maxima, corrida)
		anterior = familia
	assert_true(viu_atual and viu_proxima, "as duas familias aparecem")
	assert_between(mudancas, 5, 7, "0,5 s de aviso a 12 fases/s: ~6 mudancas de familia (obtido %d)" % mudancas)
	assert_lte(corrida_maxima, 5, "cada familia fica ~83 ms (<= 5 passos de 20 ms)")


# C1590 [mutacao]: troca no mesmo frame do pouso (nas duas ordens) termina no idle da cor nova
func test_troca_no_frame_do_pouso_termina_no_idle_da_cor_nova_nas_duas_ordens() -> void:
	var soma_land := _soma(_duracoes_s("land"))
	Global.cor_gecko = Enums.COLOR.AZUL
	var a := _nova(Enums.COLOR.VERDE)
	a.notificar_pouso()
	a.trocar_cor(Enums.COLOR.VERMELHO)
	assert_eq(a.clipe_corrente(), &"change_out", "pouso e depois troca: o change_out toma o lugar do land")
	_concluir_troca(a)
	assert_eq(a.clipe_corrente(), &"idle", "pouso e depois troca: termina no idle")
	assert_eq(_familia_da(a), "cogumelo", "pouso e depois troca: familia da cor nova")
	a._avancar_clipe(soma_land)
	assert_eq(a.clipe_corrente(), &"idle", "nenhum land fantasma depois")
	var b := _nova(Enums.COLOR.VERDE)
	b.trocar_cor(Enums.COLOR.VERMELHO)
	b.notificar_pouso()
	assert_eq(b.clipe_corrente(), &"change_out", "troca e depois pouso: o land nao interrompe a troca")
	_concluir_troca(b)
	assert_eq(b.clipe_corrente(), &"idle", "troca e depois pouso: termina no idle")
	assert_eq(_familia_da(b), "cogumelo", "troca e depois pouso: familia da cor nova")
