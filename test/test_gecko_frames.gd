extends GutTest

# f746 T3b: fachada `GeckoFrames` (1 SpriteFrames por cor, cache estatico). O cache vaza entre arquivos do GUT,
# por isso cada teste limpa o cache antes e depois.
const CLIPES: Array[String] = ["idle", "walk", "rise", "fall", "jump", "land", "powerup", "hurt", "lose"]
const CAMINHO_JSON_INVALIDO := "user://gecko_json_invalido_f757.json"


func before_each() -> void:
	GeckoFrames.limpar_cache()


func after_each() -> void:
	GeckoFrames.limpar_cache()
	GeckoFrames.caminho_json = GeckoFrames.JSON_GECKO
	GeckoFrames.relatar_erro = GeckoFrames._push_error_padrao
	DirAccess.remove_absolute(CAMINHO_JSON_INVALIDO)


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


# C1458: 4 cores montadas em sequencia leem/parseiam o JSON 1 vez so
func test_quatro_cores_em_sequencia_parseiam_o_json_uma_vez() -> void:
	var antes := GeckoFrames.leituras_json
	for cor: int in Enums.COLOR.values():
		assert_not_null(GeckoFrames.da_cor(cor), "cor %d: SpriteFrames montado" % cor)
	assert_eq(GeckoFrames.leituras_json - antes, 1, "JSON lido e parseado 1 vez para as 4 cores")


# C1459: limpar_cache descarta o JSON; a chamada seguinte a da_cor parseia de novo
func test_limpar_cache_faz_a_proxima_chamada_parsear_o_json_de_novo() -> void:
	GeckoFrames.da_cor(Enums.COLOR.VERDE)
	GeckoFrames.limpar_cache()
	var antes := GeckoFrames.leituras_json
	assert_not_null(GeckoFrames.da_cor(Enums.COLOR.VERDE), "verde remontado apos limpar_cache")
	assert_eq(GeckoFrames.leituras_json - antes, 1, "apos limpar_cache, o JSON e parseado de novo")


# C1460: da_cor repetido na mesma cor devolve o mesmo SpriteFrames; a 2a cor nao reparseia o JSON
func test_da_cor_repetido_devolve_o_mesmo_recurso_sem_reparsear() -> void:
	var primeiro := GeckoFrames.da_cor(Enums.COLOR.AZUL)
	var antes := GeckoFrames.leituras_json
	var segundo := GeckoFrames.da_cor(Enums.COLOR.AZUL)
	assert_true(primeiro == segundo, "mesma cor repetida devolve o mesmo SpriteFrames")
	assert_not_null(GeckoFrames.da_cor(Enums.COLOR.VERMELHO), "2a cor montada")
	assert_eq(GeckoFrames.leituras_json - antes, 0, "cor repetida e 2a cor nao reparseiam o JSON")


# C1461: JSON invalido devolve null com push_error e nao e cacheado (a chamada seguinte le de novo)
func test_json_invalido_devolve_null_e_nao_e_cacheado() -> void:
	# JSON valido que nao e objeto: cai no relato de erro sem o `ERROR: Parse JSON failed` do parser (ruido do verify).
	# O relato vai para um coletor (seam `relatar_erro`), assim o log nao ganha linha `ERROR:` esperada.
	var arquivo := FileAccess.open(CAMINHO_JSON_INVALIDO, FileAccess.WRITE)
	arquivo.store_string("[1, 2]")
	arquivo.close()
	GeckoFrames.caminho_json = CAMINHO_JSON_INVALIDO
	var erros: Array[String] = []
	GeckoFrames.relatar_erro = func(mensagem: String) -> void: erros.append(mensagem)
	var antes := GeckoFrames.leituras_json
	assert_null(GeckoFrames.da_cor(Enums.COLOR.VERDE), "JSON invalido: sem SpriteFrames")
	assert_null(GeckoFrames.da_cor(Enums.COLOR.VERDE), "JSON invalido de novo: ainda null")
	assert_eq(erros.size(), 2, "um erro relatado por chamada")
	assert_true(erros[0].begins_with("GeckoFrames: JSON do gecko invalido"), "mensagem do JSON invalido")
	assert_eq(GeckoFrames.leituras_json - antes, 2, "nada cacheado: cada chamada tenta ler o JSON")


# C1463: o Dictionary cacheado nao e alterado por SheetLoader.parse: 2 cores seguidas dao o mesmo que cache limpo
func test_duas_cores_seguidas_com_cache_dao_o_mesmo_que_com_cache_limpo() -> void:
	var verde := GeckoFrames.da_cor(Enums.COLOR.VERDE)
	var azul_depois_de_verde := GeckoFrames.da_cor(Enums.COLOR.AZUL)
	GeckoFrames.limpar_cache()
	var azul_limpo := GeckoFrames.da_cor(Enums.COLOR.AZUL)
	assert_not_null(verde, "verde montado")
	assert_not_null(azul_depois_de_verde, "azul montado apos verde")
	assert_eq(azul_depois_de_verde.get_animation_names().size(), CLIPES.size(), "azul apos verde: 9 clipes")
	assert_eq(azul_limpo.get_animation_names().size(), CLIPES.size(), "azul com cache limpo: 9 clipes")
	for clipe: String in CLIPES:
		assert_eq(azul_depois_de_verde.get_frame_count(StringName(clipe)), azul_limpo.get_frame_count(StringName(clipe)), "%s: mesmo numero de quadros" % clipe)
		var tex_depois := azul_depois_de_verde.get_frame_texture(StringName(clipe), 0)
		var tex_limpo := azul_limpo.get_frame_texture(StringName(clipe), 0)
		assert_eq(tex_depois.get_size(), tex_limpo.get_size(), "%s: quadro 0 com o mesmo tamanho" % clipe)
	assert_eq(azul_depois_de_verde.get_frame_texture(&"idle", 0).get_size(), Vector2(64, 64), "idle quadro 0 64x64 apos verde")


# C1462: o cache estatico nao vaza do teste anterior; este teste roda depois dos que preenchem o cache (ordem de definicao)
func test_cache_comeca_limpo_em_cada_teste() -> void:
	assert_true(GeckoFrames._por_cor.is_empty(), "sem SpriteFrames cacheados vindos de outro teste")
	assert_true(GeckoFrames._dados_json.is_empty(), "sem JSON cacheado vindo de outro teste")
	var antes := GeckoFrames.leituras_json
	assert_not_null(GeckoFrames.da_cor(Enums.COLOR.VERDE), "verde montado a partir do cache limpo")
	assert_eq(GeckoFrames.leituras_json - antes, 1, "primeira montagem do teste parseia o JSON 1 vez")
