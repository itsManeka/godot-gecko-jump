extends GutTest

# f746 T3b: fachada `GeckoFrames` (1 SpriteFrames por cor, cache estatico). O cache vaza entre arquivos do GUT,
# por isso cada teste limpa o cache antes e depois.
const CLIPES: Array[String] = ["idle", "walk", "rise", "fall", "jump", "land", "powerup", "hurt", "lose"]


func before_each() -> void:
	GeckoFrames.limpar_cache()


func after_each() -> void:
	GeckoFrames.limpar_cache()


# C1442: da_cor(c) 2x devolve a mesma referencia; as 4 cores devolvem recursos distintos
func test_da_cor_devolve_o_mesmo_recurso_e_cores_distintas() -> void:
	var recursos: Array = []
	for cor: int in Enums.COLOR.values():
		var primeiro := GeckoFrames.da_cor(cor)
		assert_not_null(primeiro, "cor %d: SpriteFrames montado" % cor)
		assert_true(primeiro == GeckoFrames.da_cor(cor), "cor %d: mesma referencia na 2a chamada" % cor)
		recursos.append(primeiro)
	assert_eq(recursos.size(), 4, "4 cores")
	for i in recursos.size():
		for j in range(i + 1, recursos.size()):
			assert_false(recursos[i] == recursos[j], "cores %d e %d: recursos distintos" % [i, j])


# C1443: cor fora do enum faz push_warning com o texto da cor e devolve o recurso de COR_INICIAL, sem crash
func test_cor_fora_do_enum_avisa_e_devolve_cor_inicial() -> void:
	var inicial := GeckoFrames.da_cor(Enums.COR_INICIAL)
	assert_not_null(inicial, "COR_INICIAL carrega")
	assert_true(GeckoFrames.da_cor(99) == inicial, "cor 99 devolve o recurso de COR_INICIAL")
	assert_push_warning("GeckoFrames: cor 99 fora de Enums.COLOR; usando COR_INICIAL", "aviso da cor 99")
	assert_true(GeckoFrames.da_cor(-1) == inicial, "cor -1 devolve o recurso de COR_INICIAL")
	assert_push_warning("GeckoFrames: cor -1 fora de Enums.COLOR; usando COR_INICIAL", "aviso da cor -1")


# C1445: cada SpriteFrames montado tem os 9 clipes normalizados e idle quadro 0 com 64x64
func test_cada_spriteframes_tem_9_clipes_normalizados_e_quadro_64x64() -> void:
	for cor: int in Enums.COLOR.values():
		var sf := GeckoFrames.da_cor(cor)
		assert_not_null(sf, "cor %d: SpriteFrames montado" % cor)
		assert_eq(sf.get_animation_names().size(), CLIPES.size(), "cor %d: 9 clipes" % cor)
		for clipe: String in CLIPES:
			assert_true(sf.has_animation(StringName(clipe)), "cor %d: clipe normalizado %s" % [cor, clipe])
		var tex := sf.get_frame_texture(&"idle", 0)
		assert_not_null(tex, "cor %d: idle quadro 0 nao nulo" % cor)
		assert_eq(tex.get_size(), Vector2(64, 64), "cor %d: idle quadro 0 64x64" % cor)


# Verde (cor base) usa a folha original do PNG, sem recolor; as outras cores usam a folha recolorida
func test_verde_usa_a_folha_original_e_as_outras_a_recolorida() -> void:
	var verde := GeckoFrames.da_cor(Enums.COLOR.VERDE).get_frame_texture(&"idle", 0) as AtlasTexture
	assert_not_null(verde, "verde: idle quadro 0 e AtlasTexture")
	assert_false(verde.atlas is ImageTexture, "verde: atlas e a textura original do PNG, sem recolor")
	var amarelo := GeckoFrames.da_cor(Enums.COLOR.AMARELO).get_frame_texture(&"idle", 0) as AtlasTexture
	assert_not_null(amarelo, "amarelo: idle quadro 0 e AtlasTexture")
	assert_true(amarelo.atlas is ImageTexture, "amarelo: atlas e a folha recolorida")
