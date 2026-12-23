extends GutTest

const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
const LARGURA_PREFAB := 118.948
const LARGURA_AREA := 120.594
const GERADOR_CENA := "res://scenes/RunningPlatforms.tscn"
# Desenho em 3 fatias do quadro 128 (ponta_L 20, miolo, ponta_R 20), sem scale; a superficie do miolo fica nos pes do gecko e o topo do desenho varia por familia (a colisao nao mudou)
const QUADRO := 128.0
const PONTA := 20.0
# Tolerancia (px) da ancora da superficie: a fatia e posicionada em linha inteira (arredondada)
const TOLERANCIA_ANCORA := 0.5
# Tolerancia (px) entre a folga medida no PNG do gecko (base do sprite menos base do shape) e a constante guardada
const TOLERANCIA_FOLGA_PES := 0.05
# Folga do quadro 128 que as pontas desenham para fora da borda do corpo
const FOLGA := 16.0
# Regra de "base cheia do pe" do gecko (PX_BASE_CHEIA e linha_base_cheia) compartilhada com test_gecko_pouso_base.gd
const BaseCheiaDoPe := preload("res://test/support/BaseCheiaDoPe.gd")
# Folga maxima do notifier alem do quadro 128: nao atrasa o screen_exited (e o queue_free) da plataforma
const NOTIFIER_FOLGA_MAX := 16.0
# Colunas do quadro 128: miolo 36..92 (valores da ilhota + folga de 16 px); pontas fora dele
const COL_MIOLO_INI := 36.0
const COL_MIOLO_FIM := 92.0
# Colisao do HEAD (Platform.tscn): altura e centro do shape
const ALTURA_COLISAO := 21.72524
const CENTRO_COLISAO := Vector2(0.21022, 0.8409)
const NOMES_FATIAS: Array[String] = ["PontaEsq", "Miolo", "PontaDir"]


class _FakeEstreita extends PlatformModifier:
	func ao_criar(plataforma: Platform, _snapshot: DifficultySnapshot) -> void:
		plataforma.set_largura(44.0)


# set_largura menor remove repeticoes do miolo com queue_free (liberadas no fim do frame): sem este frame o GUT conta
# as repeticoes ainda pendentes como orfaos ao fim do teste
func after_each() -> void:
	await get_tree().process_frame


func _nova() -> Platform:
	return add_child_autofree(load(PLATAFORMA_CENA).instantiate())


func _nova_cor(cor: Enums.COLOR) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	add_child_autofree(p)
	return p


# [ponta_L, miolo, ponta_R] da esquerda para a direita
func _fatias(p: Platform) -> Array[Control]:
	var fatias: Array[Control] = []
	for nome in NOMES_FATIAS:
		fatias.append(p.get_node("Visual/%s" % nome))
	return fatias


# Regiao de origem da fatia no quadro 0 do idle da cor (colunas relativas ao quadro)
func _colunas(fatia: TextureRect, cor: Enums.COLOR) -> Vector2:
	var quadro := PlatformVisuais.frames(cor).get_frame_texture(&"idle", 0) as AtlasTexture
	var regiao := (fatia.texture as AtlasTexture).region
	return Vector2(regiao.position.x - quadro.region.position.x, regiao.end.x - quadro.region.position.x)


# Imagem do quadro 0 do idle da familia da cor, como carregada pelo jogo
func _imagem_quadro_idle(cor: Enums.COLOR) -> Image:
	var quadro := PlatformVisuais.frames(cor).get_frame_texture(&"idle", 0) as AtlasTexture
	return quadro.atlas.get_image().get_region(Rect2i(quadro.region))


# 1a linha com pixel opaco nas colunas do miolo (36..92), sem olhar o bbox inteiro (enfeites nao contam); -1 = nenhuma
func _linha_superficie_miolo(imagem: Image) -> int:
	for y in imagem.get_height():
		for x in range(int(COL_MIOLO_INI), int(COL_MIOLO_FIM)):
			if imagem.get_pixel(x, y).a > 0.0:
				return y
	return -1


# y (espaco da Platform) da 1a linha do quadro 128: Visual + fatia
func _y_fatia(p: Platform) -> float:
	return p.get_node("Visual").position.y + _fatias(p)[0].position.y


# Topo da colisao lido da shape da cena (nunca literal): centro y menos meia altura
func _topo_colisao(p: Platform) -> float:
	return p.shape.position.y - (p.shape.shape as RectangleShape2D).size.y / 2.0


# Base cheia do sprite do gecko abaixo da base da colisao do corpo, medida no PNG do gecko (quadro 0 do idle; os quadros
# idle e land tem a mesma base cheia) e na shape do Player.tscn: (linha da base cheia + 1) - metade do quadro - (centro y
# + meia altura do shape)
func _folga_pes_gecko_medida() -> float:
	var frames := GeckoFrames.da_cor(Enums.COLOR.VERDE)
	var quadro := frames.get_frame_texture(&"idle", 0) as AtlasTexture
	var imagem := quadro.atlas.get_image().get_region(Rect2i(quadro.region))
	var linha_base := BaseCheiaDoPe.linha_base_cheia(imagem)
	for clipe in [&"idle", &"land"]:
		if not frames.has_animation(clipe):
			continue
		for i in frames.get_frame_count(clipe):
			var q := frames.get_frame_texture(clipe, i) as AtlasTexture
			var img := q.atlas.get_image().get_region(Rect2i(q.region))
			assert_eq(BaseCheiaDoPe.linha_base_cheia(img), linha_base, "base cheia do pe igual no clipe %s quadro %d" % [clipe, i])
	var base_png := float(linha_base + 1) - float(imagem.get_height()) / 2.0
	var player: Node = autofree(load("res://scenes/Player.tscn").instantiate())
	var colisao := player.get_node("CollisionShape2D") as CollisionShape2D
	var base_colisao := colisao.position.y + (colisao.shape as RectangleShape2D).size.y / 2.0
	return base_png - base_colisao


func test_instancias_tem_largura_propria_e_o_prefab_nao_muda() -> void:
	var a := _nova()
	var b := _nova()
	a.set_largura(44.0)
	b.set_largura(60.0)
	assert_eq(a.shape.shape.size.x, 44.0, "instancia A com 44")
	assert_eq(b.shape.shape.size.x, 60.0, "instancia B com 60")
	var c := _nova()
	assert_almost_eq(c.shape.shape.size.x, LARGURA_PREFAB, 0.001, "prefab recem-instanciado segue 118,948")


func test_set_largura_mantem_centro_area_e_sem_scale() -> void:
	var p := _nova()
	p.position = Vector2(30.0, 40.0)
	var centro_antes: Vector2 = p.shape.position
	var pos_antes := p.position
	var area_antes: Vector2 = p.get_node("AreaCheck/CollisionPolygon2D").shape.size
	p.set_largura(44.0)
	assert_eq(p.shape.position, centro_antes, "centro da colisao nao muda")
	assert_eq(p.position, pos_antes, "position da plataforma nao muda")
	assert_eq(p.scale, Vector2.ONE, "sem scale no corpo")
	var area: RectangleShape2D = p.get_node("AreaCheck/CollisionPolygon2D").shape
	assert_almost_eq(area.size.x, LARGURA_AREA, 0.001, "AreaCheck segue 120,594")
	assert_eq(area.size, area_antes, "AreaCheck inalterada")
	assert_eq(p.shape.shape.size.x, 44.0, "colisao com 44")


# Retangulo realmente desenhado (da ponta_L, com a folga, ate a ponta_R, com a folga), no espaco da Platform
func _desenhado(p: Platform) -> Rect2:
	var f := _fatias(p)
	return Rect2(f[0].position.x, f[0].position.y, f[2].position.x + f[2].size.x - f[0].position.x, QUADRO)


# Soma do corpo = parte da ponta_L dentro da borda (20) + miolo + parte da ponta_R dentro da borda (20); a folga passa para fora
func _soma_corpo(f: Array[Control]) -> float:
	return (f[0].size.x - FOLGA) + f[1].size.x + (f[2].size.x - FOLGA)


# Composicao do corpo: 20 + miolo + 20 sem lacuna, pontas com a folga (colunas 0..36 e 92..128, 16 px para fora), miolo
# repetido 1:1 a partir das colunas 36..92 e recortado na ultima repeticao
func _afirmar_corpo(p: Platform, largura: float) -> void:
	var f := _fatias(p)
	var ponta_e := f[0] as TextureRect
	var ponta_d := f[2] as TextureRect
	var miolo := f[1]
	assert_eq(ponta_e.size.x - FOLGA, PONTA, "ponta esquerda mostra 20 px no corpo com %s" % largura)
	assert_eq(ponta_d.size.x - FOLGA, PONTA, "ponta direita mostra 20 px no corpo com %s" % largura)
	assert_eq(miolo.size.x, largura - 2.0 * PONTA, "miolo cobre os px restantes com %s" % largura)
	assert_eq(_soma_corpo(f), largura, "soma do corpo = %s" % largura)
	assert_eq(ponta_e.position.x + FOLGA, -largura / 2.0, "corpo comeca em -largura/2 com %s" % largura)
	assert_eq(miolo.position.x, ponta_e.position.x + ponta_e.size.x, "miolo cola na ponta_L (sem lacuna nem sobreposicao) com %s" % largura)
	assert_eq(ponta_d.position.x, miolo.position.x + miolo.size.x, "ponta_R cola no miolo (sem lacuna nem sobreposicao) com %s" % largura)
	assert_eq(ponta_d.position.x + PONTA, largura / 2.0, "corpo termina em +largura/2 com %s" % largura)
	assert_eq(_colunas(ponta_e, Enums.COLOR.AMARELO), Vector2(0.0, COL_MIOLO_INI), "ponta_L = colunas 0..36 (folga incluida) com %s" % largura)
	assert_eq(_colunas(ponta_d, Enums.COLOR.AMARELO), Vector2(COL_MIOLO_FIM, QUADRO), "ponta_R = colunas 92..128 (folga incluida) com %s" % largura)
	assert_true(miolo.clip_contents, "miolo recorta a ultima repeticao com %s" % largura)
	var repeticoes := miolo.get_child_count()
	var largura_rep := COL_MIOLO_FIM - COL_MIOLO_INI
	assert_eq(repeticoes, int(ceilf(miolo.size.x / largura_rep)), "repeticoes do miolo cobrem %s sem sobra" % miolo.size.x)
	for i in repeticoes:
		var rep := miolo.get_child(i) as TextureRect
		var colunas := _colunas(rep, Enums.COLOR.AMARELO)
		assert_eq(colunas, Vector2(COL_MIOLO_INI, COL_MIOLO_FIM), "repeticao %d com a origem nas colunas 36..92 (%s)" % [i, largura])
		assert_eq(rep.size.x, colunas.y - colunas.x, "repeticao %d em escala 1:1 (px exibidos = px da origem) com %s" % [i, largura])
		assert_eq(rep.position.x, i * largura_rep, "repeticao %d sem lacuna nem sobreposicao com %s" % [i, largura])
		assert_eq(rep.scale, Vector2.ONE, "repeticao %d sem scale com %s" % [i, largura])


# Colisao, AreaCheck e as 3 fatias (larguras, contiguidade, origem do recorte, sem scale) para uma largura pedida
func _afirmar_largura(largura: float) -> void:
	var p := _nova()
	p.set_largura(largura)
	assert_eq(p.shape.shape.size.x, largura, "colisao com %s" % largura)
	var area: RectangleShape2D = p.get_node("AreaCheck/CollisionPolygon2D").shape
	assert_almost_eq(area.size.x, LARGURA_AREA, 0.001, "AreaCheck segue 120,594 com %s" % largura)
	_afirmar_corpo(p, largura)
	assert_eq(p.scale, Vector2.ONE, "plataforma sem scale apos set_largura(%s) (ADR 0009)" % largura)
	assert_eq(p.get_node("Visual").scale, Vector2.ONE, "Visual sem scale com %s" % largura)


# C869 [mutacao]
func test_set_largura_120_ajusta_colisao_e_ninepatch_sem_scale() -> void:
	_afirmar_largura(120.0)


# C870 [mutacao]
func test_set_largura_112_ajusta_colisao_e_ninepatch_sem_scale() -> void:
	_afirmar_largura(112.0)


# C871 [mutacao]
func test_set_largura_100_ajusta_colisao_e_ninepatch_sem_scale() -> void:
	_afirmar_largura(100.0)


# C872 [mutacao]: unica largura em que o miolo (48) e menor que o tile (56)
func test_set_largura_88_ajusta_colisao_e_ninepatch_sem_scale() -> void:
	_afirmar_largura(88.0)


# C873 [mutacao]: piso usado por testes existentes; o shape e duplicado por instancia
func test_set_largura_44_piso_e_instancias_nao_compartilham_o_shape() -> void:
	var a := _nova()
	var b := _nova()
	a.set_largura(44.0)
	b.set_largura(60.0)
	var fa := _fatias(a)
	var fb := _fatias(b)
	assert_eq(_soma_corpo(fa), 44.0, "corpo da A soma 44")
	assert_eq(a.shape.shape.size.x, 44.0, "colisao da A com 44")
	assert_eq(_soma_corpo(fb), 60.0, "corpo da B soma 60")
	assert_eq(b.shape.shape.size.x, 60.0, "colisao da B com 60")
	assert_ne(a.shape.shape, b.shape.shape, "RectangleShape2D duplicado por instancia")


# C874 [mutacao]: prefab sem set_largura tem visual de 120 de largura (3 fatias), centrado, com a superficie do miolo no topo da colisao
func test_prefab_sem_set_largura_tem_visual_120_centrado() -> void:
	var p := _nova()
	var f := _fatias(p)
	assert_eq(_soma_corpo(f), 120.0, "visual do prefab com 120 de largura")
	assert_eq(f[0].position.x + FOLGA, -60.0, "centrado em x")
	var alvo := _topo_colisao(p) + PlatformVisuais.FOLGA_PES_GECKO
	assert_almost_eq(_y_fatia(p) + float(_linha_superficie_miolo(_imagem_quadro_idle(p.color))), alvo, TOLERANCIA_ANCORA, "superficie do miolo na base desenhada dos pes (topo da colisao + folga)")
	assert_eq(p.get_node("Visual").position, Vector2.ZERO, "Visual na origem")


# C1548 / C1970 [mutacao]: topo_visual() segue medindo o bbox com enfeites (1o pixel opaco do quadro 0 do idle no PNG
# novo, remedido) nas 4 familias; a ancora e outra (superficie do miolo), entao o topo varia por familia
func test_topo_visual_e_a_linha_do_primeiro_pixel_do_desenho_no_png_nas_4_familias() -> void:
	for cor in Enums.COLOR.values():
		var p := _nova_cor(cor)
		var topo_png: int = _imagem_quadro_idle(cor).get_used_rect().position.y
		assert_eq(p.topo_visual(), _y_fatia(p) + float(topo_png), "topo_visual = linha do 1o pixel do PNG (%d) no espaco da Platform, cor %d" % [topo_png, cor])
		assert_eq(PlatformVisuais.topo_desenho(cor), topo_png, "TOPO_DESENHO = bbox medido no PNG novo (%d), cor %d" % [topo_png, cor])


# C1966 [mutacao]: a superficie do miolo (1a linha opaca nas colunas do miolo, medida no PNG carregado) cai na base
# desenhada dos pes do gecko: topo da colisao (lido da shape) + FOLGA_PES_GECKO, nas 4 familias
func test_superficie_do_miolo_fica_no_topo_da_colisao_mais_folga_dos_pes_nas_4_familias() -> void:
	for cor in Enums.COLOR.values():
		var p := _nova_cor(cor)
		var linha := _linha_superficie_miolo(_imagem_quadro_idle(cor))
		var alvo := _topo_colisao(p) + PlatformVisuais.FOLGA_PES_GECKO
		var desvio: float = absf((_y_fatia(p) + float(linha)) - alvo)
		assert_lte(desvio, TOLERANCIA_ANCORA, "superficie do miolo (linha %d) a %s px do alvo %s, cor %d" % [linha, desvio, alvo, cor])


# C1967 [mutacao]: SUPERFICIE_MIOLO guardada == linha medida no PNG de cada familia; um export com 1 linha a mais de
# enfeite no topo do miolo (fixture sintetica) e acusado, pois a medida difere da constante
func test_superficie_miolo_guardada_acusa_png_com_offset_diferente_da_medida() -> void:
	for cor in Enums.COLOR.values():
		var medida := _linha_superficie_miolo(_imagem_quadro_idle(cor))
		assert_eq(PlatformVisuais.superficie_miolo(cor), medida, "SUPERFICIE_MIOLO == linha medida no PNG, cor %d" % cor)
		# Fixture: o mesmo desenho com 1 linha de enfeite acima da superficie, nas colunas do miolo
		var sintetico := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		for y in range(medida - 1, 128):
			for x in range(int(COL_MIOLO_INI), int(COL_MIOLO_FIM)):
				sintetico.set_pixel(x, y, Color.WHITE)
		var medida_sintetica := _linha_superficie_miolo(sintetico)
		assert_eq(medida_sintetica, medida - 1, "o medidor enxerga a linha de enfeite a mais, cor %d" % cor)
		assert_ne(PlatformVisuais.superficie_miolo(cor), medida_sintetica, "export com offset diferente da constante e acusado, cor %d" % cor)


# C1968 / C2047 [mutacao]: FOLGA_PES_GECKO e a constante unica e e igual a base cheia do pe do sprite do gecko medida no
# PNG (maior linha com >= 10 px, remedida, sem literal no teste); com ela as 4 familias ancoram juntas
func test_folga_pes_gecko_e_a_base_desenhada_do_png_do_gecko_e_move_as_4_familias() -> void:
	var medida := _folga_pes_gecko_medida()
	assert_almost_eq(PlatformVisuais.FOLGA_PES_GECKO, medida, TOLERANCIA_FOLGA_PES, "FOLGA_PES_GECKO igual a base do sprite do gecko medida (%s)" % medida)
	for cor in Enums.COLOR.values():
		var p := _nova_cor(cor)
		var linha := _linha_superficie_miolo(_imagem_quadro_idle(cor))
		var residuo: float = (_y_fatia(p) + float(linha)) - _topo_colisao(p) - PlatformVisuais.FOLGA_PES_GECKO
		assert_lte(absf(residuo), TOLERANCIA_ANCORA, "familia %d ancorada pela mesma FOLGA_PES_GECKO (residuo %s)" % [cor, residuo])


# C2048 [mutacao]: com o gecko pousado em y fracionario (plataforma em y + 0,0 a 0,9), a base cheia do pe do sprite cai
# exatamente na linha inteira da superficie da fatia (mesma fracao de y, o arredondamento da tela nao os separa); a
# linha da fatia e inteira no espaco da plataforma e o deslocamento do sprite e menor que 1 px
func test_sprite_do_gecko_pousado_ancora_na_linha_inteira_da_fatia_para_y_fracionario() -> void:
	for decimo in 10:
		var p := _nova()
		p.position = Vector2(100.0, 200.0 + float(decimo) / 10.0)
		var gecko: Node2D = add_child_autofree(load("res://scenes/Player.tscn").instantiate())
		var colisao := gecko.get_node("CollisionShape2D") as CollisionShape2D
		var base_colisao := colisao.position.y + (colisao.shape as RectangleShape2D).size.y / 2.0
		# y de pouso: base da colisao do corpo no topo da colisao da plataforma (a fisica nao muda)
		gecko.global_position = Vector2(100.0, p.global_position.y + _topo_colisao(p) - base_colisao)
		var deslocamento: float = gecko.call("offset_visual_no_chao", p)
		var base_sprite := gecko.global_position.y + base_colisao + PlatformVisuais.FOLGA_PES_GECKO + deslocamento
		var superficie := p.to_global(Vector2(0.0, p.linha_superficie_pes())).y
		assert_eq(p.linha_superficie_pes(), roundf(p.linha_superficie_pes()), "linha da fatia inteira no espaco da plataforma (y %s)" % p.position.y)
		assert_almost_eq(base_sprite, roundf(superficie), 0.0001, "base do pe na linha inteira da superficie (y %s)" % p.position.y)
		assert_lt(absf(deslocamento), 1.5, "deslocamento do sprite menor que 1,5 px (y %s)" % p.position.y)


# C1971: a colisao nao muda com o visual novo: so o y do visual varia; o topo da colisao segue o do HEAD (-10,02)
func test_colisao_e_topo_da_colisao_iguais_ao_head_nas_4_familias() -> void:
	for cor in Enums.COLOR.values():
		var p := _nova_cor(cor)
		assert_almost_eq(_topo_colisao(p), CENTRO_COLISAO.y - ALTURA_COLISAO / 2.0, 0.0001, "topo da colisao do HEAD, cor %d" % cor)
		assert_almost_eq(p.shape.shape.size.y, ALTURA_COLISAO, 0.0001, "altura da colisao do HEAD, cor %d" % cor)
		assert_almost_eq(p.shape.position.y, CENTRO_COLISAO.y, 0.0001, "centro y da colisao do HEAD, cor %d" % cor)


func _afirmar_composicao(largura: float) -> void:
	var p := _nova()
	p.set_largura(largura)
	var f := _fatias(p)
	assert_lt(f[0].position.x, f[1].position.x, "ordem: ponta_L antes do miolo")
	assert_lt(f[1].position.x, f[2].position.x, "ordem: miolo antes da ponta_R")
	_afirmar_corpo(p, largura)


# C1549 [mutacao] [it]
func test_largura_88_ponta_20_miolo_48_sem_lacuna_e_origem_do_miolo_nas_colunas_36_a_92() -> void:
	_afirmar_composicao(88.0)


# C1550 [mutacao] [it]
func test_largura_104_ponta_20_miolo_64_sem_lacuna_e_origem_do_miolo_nas_colunas_36_a_92() -> void:
	_afirmar_composicao(104.0)


# C1551 [mutacao] [it]
func test_largura_120_ponta_20_miolo_80_sem_lacuna_e_ordem_ponta_miolo_ponta() -> void:
	_afirmar_composicao(120.0)


# C1552 [mutacao]: set_largura redimensiona as fatias na mesma chamada, sem sobra da composicao anterior
func test_set_largura_em_sequencia_104_88_120_redimensiona_as_fatias_sem_sobras() -> void:
	var p := _nova()
	var filhos := p.get_node("Visual").get_child_count()
	for largura in [104.0, 88.0, 120.0]:
		p.set_largura(largura)
		var f := _fatias(p)
		assert_eq(_soma_corpo(f), largura, "soma exibida acompanha a largura %s" % largura)
		assert_eq(f[2].position.x + PONTA, largura / 2.0, "borda direita acompanha a largura %s" % largura)
		assert_eq(f[1].get_child_count(), int(ceilf((largura - 2.0 * PONTA) / (COL_MIOLO_FIM - COL_MIOLO_INI))), "nenhuma repeticao sobra da largura anterior (%s)" % largura)
		assert_eq(p.get_node("Visual").get_child_count(), filhos, "contagem de filhos do Visual estavel com %s" % largura)


# C1553 [mutacao]: o notifier cobre o quadro 128 (largura e altura) com a largura 120, nas 4 familias
func test_notifier_cobre_o_quadro_128_na_largura_120() -> void:
	for cor in Enums.COLOR.values():
		var p := _nova_cor(cor)
		p.set_largura(120.0)
		var notifier: VisibleOnScreenNotifier2D = p.get_node("VisibleOnScreenNotifier2D")
		var ret := Rect2(notifier.position + notifier.rect.position * notifier.scale, notifier.rect.size * notifier.scale)
		var quadro := Rect2(-QUADRO / 2.0, _fatias(p)[0].position.y, QUADRO, QUADRO)
		assert_true(ret.encloses(quadro), "notifier %s contem o quadro %s, cor %d" % [ret, quadro, cor])
		var desenhado := _desenhado(p)
		assert_true(ret.encloses(desenhado), "notifier %s contem o desenho com as pontas %s, cor %d" % [ret, desenhado, cor])


# Margem transparente (px) abaixo do desenho em cada quadro do `idle` do item, medida no PNG carregado; quadro vazio = -1
func _margens_do_idle(tipo: StringName) -> Array[int]:
	var margens: Array[int] = []
	var frames := PowerUpDesenho.frames_do_tipo(tipo)
	for i in frames.get_frame_count(&"idle"):
		var quadro := frames.get_frame_texture(&"idle", i) as AtlasTexture
		var usado := quadro.atlas.get_image().get_region(Rect2i(quadro.region)).get_used_rect()
		margens.append(-1 if usado.size.y == 0 else int(quadro.region.size.y) - usado.end.y)
	return margens


# Borda inferior (espaco da Platform) do desenho do item no quadro de margem `margem`
func _base_do_desenho(p: Platform, margem: int) -> float:
	return p.icone_power_up.position.y + PowerUpIcone.LADO_PX / 2.0 - float(margem)


# Item apoiado nas 4 familias x larguras 88 e 120: y exato = linha - `acima_da_linha`, e o desenho de cada quadro do idle
# (PNG real) entre a linha da superficie e 1 px abaixo dela, encostando nesse 1 px no quadro de menor margem
func _afirmar_item_apoiado(tipo: StringName, acima_da_linha: float) -> void:
	var margens := _margens_do_idle(tipo)
	assert_eq(margens.size(), 8, "controle: 8 quadros no idle de %s" % tipo)
	assert_false(margens.has(-1), "controle: nenhum quadro vazio em %s" % tipo)
	for cor in Enums.COLOR.values():
		for largura in [88.0, 120.0]:
			var p: Platform = load(PLATAFORMA_CENA).instantiate()
			p.set_color(cor)
			p.definir_power_up(tipo)
			add_child_autofree(p)
			p.set_largura(largura)
			var linha: float = p.linha_superficie_pes()
			assert_eq(p.icone_power_up.position, Vector2(0.0, linha - acima_da_linha), "ancora de %s com %s, cor %d" % [tipo, largura, cor])
			for i in margens.size():
				var base := _base_do_desenho(p, margens[i])
				assert_between(base, linha, linha + 1.0, "base do desenho de %s no quadro %d com %s, cor %d" % [tipo, i, largura, cor])
			assert_eq(_base_do_desenho(p, margens.min()), linha + 1.0, "quadro de menor margem de %s afunda 1 px com %s, cor %d" % [tipo, largura, cor])


# C5157 [mutacao]
func test_c5157_pocao_apoiada_na_superficie_nas_4_familias_e_larguras_88_e_120() -> void:
	_afirmar_item_apoiado(&"camaleao", 11.0)


# C5158 [mutacao]
func test_c5158_coracao_apoiado_na_superficie_nas_4_familias_e_larguras_88_e_120() -> void:
	_afirmar_item_apoiado(&"segunda_chance", 10.0)


# C5159 [mutacao]
func test_c5159_relogio_apoiado_na_superficie_nas_4_familias_e_larguras_88_e_120() -> void:
	_afirmar_item_apoiado(&"desacelera", 8.0)


# C1554 / C1969 [mutacao]: item apoiado na superficie (desenho 1 px abaixo da linha) nas larguras 88 e 120, nas 4
# familias, em x = 0; topo_visual() segue sendo o bbox (y da fatia + TOPO_DESENHO da familia, nao um -16 fixo)
func test_icone_de_power_up_apoiado_na_superficie_nas_larguras_88_e_120() -> void:
	var margem: int = _margens_do_idle(&"camaleao").min()
	for cor in Enums.COLOR.values():
		for largura in [88.0, 120.0]:
			var p: Platform = load(PLATAFORMA_CENA).instantiate()
			p.set_color(cor)
			p.definir_power_up(&"camaleao")
			add_child_autofree(p)
			p.set_largura(largura)
			var topo_bbox: float = _y_fatia(p) + float(PlatformVisuais.topo_desenho(cor))
			assert_eq(p.icone_power_up.position.x, 0.0, "icone centrado em x com %s, cor %d" % [largura, cor])
			assert_almost_eq(_base_do_desenho(p, margem), p.linha_superficie_pes() + 1.0, 0.001, "desenho do icone apoiado na superficie com %s, cor %d" % [largura, cor])
			assert_eq(p.topo_visual(), topo_bbox, "topo_visual = bbox com %s, cor %d" % [largura, cor])


# C1557: colisao inalterada apos a troca do visual (altura e centro do HEAD; largura = a pedida)
func test_colisao_inalterada_nas_larguras_88_104_120() -> void:
	var prefab := _nova()
	assert_almost_eq(prefab.shape.shape.size.x, LARGURA_PREFAB, 0.001, "prefab segue 118,948")
	for largura in [88.0, 104.0, 120.0]:
		var p := _nova()
		p.set_largura(largura)
		assert_eq(p.shape.shape.size.x, largura, "colisao com a largura %s" % largura)
		assert_almost_eq(p.shape.shape.size.y, ALTURA_COLISAO, 0.0001, "altura da colisao do HEAD com %s" % largura)
		assert_almost_eq(p.shape.position.x, CENTRO_COLISAO.x, 0.0001, "centro x da colisao do HEAD com %s" % largura)
		assert_almost_eq(p.shape.position.y, CENTRO_COLISAO.y, 0.0001, "centro y da colisao do HEAD com %s" % largura)


# C881 [mutacao]: topo_visual() deriva do PNG; o icone fica apoiado na superficie (afunda 1 px), em x == 0
func test_icone_de_power_up_apoiado_na_superficie_e_topo_visual_do_png() -> void:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.definir_power_up(&"camaleao")
	add_child_autofree(p)
	var topo_png: int = _imagem_quadro_idle(p.color).get_used_rect().position.y
	assert_eq(p.topo_visual(), _y_fatia(p) + float(topo_png), "topo do visual = 1o pixel do desenho no PNG")
	var base_desenho := _base_do_desenho(p, _margens_do_idle(&"camaleao").min())
	assert_eq(p.icone_power_up.position.x, 0.0, "icone centrado em x")
	assert_almost_eq(base_desenho, p.linha_superficie_pes() + 1.0, 0.001, "desenho do icone apoiado na superficie")
	assert_eq(base_desenho - p.linha_superficie_pes(), 1.0, "o desenho afunda exatamente 1 px na plataforma")
	var fatia := _fatias(p)[0]
	fatia.position.y = -30.0
	assert_eq(p.topo_visual(), -30.0 + float(PlatformVisuais.topo_desenho(p.color)), "topo acompanha a posicao da fatia (y -30 + topo do desenho)")


# C822 / C882: AreaCheck + CheckGenerate somam DISTANCIA_SAIDA; o notifier cobre o quadro do prefab (sem despawn prematuro)
func test_area_check_e_check_generate_somam_a_distancia_de_saida_e_notifier_cobre_o_visual() -> void:
	var gerador: Node = autofree(load(GERADOR_CENA).instantiate())
	var check_generate: RectangleShape2D = gerador.get_node("CheckGenerate").get_child(0).shape
	var p := _nova()
	var area: RectangleShape2D = p.get_node("AreaCheck/CollisionPolygon2D").shape
	assert_almost_eq(
		(check_generate.size.x + area.size.x) / 2.0, MovingRowFill.DISTANCIA_SAIDA, 0.01, "meias larguras somam DISTANCIA_SAIDA"
	)
	var notifier: VisibleOnScreenNotifier2D = p.get_node("VisibleOnScreenNotifier2D")
	var ret := Rect2(notifier.position + notifier.rect.position * notifier.scale, notifier.rect.size * notifier.scale)
	var quadro := Rect2(-QUADRO / 2.0, _fatias(p)[0].position.y, QUADRO, QUADRO)
	assert_true(ret.encloses(quadro), "notifier %s cobre o quadro do prefab %s" % [ret, quadro])
	assert_lte(ret.size.y, QUADRO + NOTIFIER_FOLGA_MAX, "notifier nao passa muito da altura do quadro (saida de tela sem atraso)")
	var desenhado := _desenhado(p)
	assert_true(ret.encloses(desenhado), "notifier %s cobre o desenho com as pontas %s" % [ret, desenhado])
	assert_lte(ret.size.x, desenhado.size.x + NOTIFIER_FOLGA_MAX, "notifier nao passa muito da largura do desenho")
	assert_almost_eq(area.size.x, LARGURA_AREA, 0.001, "AreaCheck intacta")
	assert_almost_eq(p.shape.shape.size.x, LARGURA_PREFAB, 0.001, "shape intacto")


func test_desmoronada_nao_reativa_colisao_com_a_cor_dela() -> void:
	var p := _nova()
	p.set_color(Enums.COLOR.VERDE)
	p.iniciar_desmoronamento(0.5)
	p._physics_process(0.2)
	assert_false(p.desmoronada, "ainda nao desmoronou antes do atraso")
	p._physics_process(0.4)
	assert_true(p.desmoronada, "desmoronou apos o atraso")
	Global.player_color_changed(Enums.COLOR.VERDE, null)
	assert_true(p.shape.disabled, "continua sem colisao com a cor dela")


func test_ao_criar_e_despachado_no_ready_com_lista_entregue_antes_do_add_child() -> void:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	var lista: Array = [_FakeEstreita.new()]
	p.definir_modificadores(lista, DifficultySnapshot.new())
	add_child_autofree(p)
	assert_eq(p.shape.shape.size.x, 44.0, "modificador aplicou a largura no _ready")


func test_plataforma_desmoronada_sai_de_global_platforms() -> void:
	var p := _nova()
	assert_true(Global.platforms.has(p), "registrada no _ready")
	p.iniciar_desmoronamento(0.1)
	p._physics_process(0.2)
	assert_true(Global.platforms.has(p), "durante o break segue em Global.platforms")
	p._avancar_clipe(1.0)  # bem alem da soma das duracoes do break
	await wait_process_frames(2)
	assert_false(Global.platforms.has(p), "removida de Global.platforms apos o fim do break")
