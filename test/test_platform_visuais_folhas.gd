extends GutTest

# PlatformVisuais: cor -> familia da esteira (grama/mel/gelo/cogumelo), SpriteFrames pelo SheetLoader com cache por familia.
const CLIPES: Dictionary = {
	&"idle": 8,
	&"land": 5,
	&"crack": 3,
	&"break": 6,
	&"change_out": 2,
	&"change_in": 4,
}


func before_each() -> void:
	PlatformVisuais.limpar_cache()


func after_each() -> void:
	PlatformVisuais.limpar_cache()


func _afirmar_familia(cor: int, arquivo: String) -> void:
	var sf: SpriteFrames = PlatformVisuais.frames(cor)
	assert_not_null(sf, "SpriteFrames carregado para %s" % arquivo)
	if sf == null:
		return
	assert_eq(sf.get_animation_names().size(), CLIPES.size(), "%s: 6 clipes" % arquivo)
	for clipe: StringName in CLIPES:
		assert_true(sf.has_animation(clipe), "%s: tem o clipe %s" % [arquivo, clipe])
		assert_eq(sf.get_frame_count(clipe), CLIPES[clipe], "%s: quadros de %s" % [arquivo, clipe])
	var quadro0 := sf.get_frame_texture(&"idle", 0) as AtlasTexture
	assert_not_null(quadro0, "quadro 0 de idle e um AtlasTexture")
	if quadro0 != null:
		assert_true(
			quadro0.atlas.resource_path.ends_with("/" + arquivo),
			"quadro 0 usa %s (veio %s)" % [arquivo, quadro0.atlas.resource_path]
		)


# C1541 [it]
func test_cor_verde_carrega_a_familia_grama_com_6_clipes() -> void:
	_afirmar_familia(Enums.COLOR.VERDE, "grama.png")


# C1542 [it]
func test_cor_amarelo_carrega_a_familia_mel_com_6_clipes() -> void:
	_afirmar_familia(Enums.COLOR.AMARELO, "mel.png")


# C1543 [it]
func test_cor_azul_carrega_a_familia_gelo_com_6_clipes() -> void:
	_afirmar_familia(Enums.COLOR.AZUL, "gelo.png")


# C1544 [it]
func test_cor_vermelho_carrega_a_familia_cogumelo_com_6_clipes() -> void:
	_afirmar_familia(Enums.COLOR.VERMELHO, "cogumelo.png")


# C1545
func test_cor_fora_do_enum_cai_na_familia_mel_sem_erro() -> void:
	for cor in [-1, 99]:
		assert_eq(PlatformVisuais.familia(cor), "mel", "familia da cor %d" % cor)
		var sf: SpriteFrames = PlatformVisuais.frames(cor)
		assert_not_null(sf, "cor %d carrega frames" % cor)
		assert_same(sf, PlatformVisuais.frames(Enums.COLOR.AMARELO), "cor %d compartilha o SpriteFrames do mel" % cor)


# C1546
func test_cache_devolve_a_mesma_instancia_e_carrega_uma_vez_por_familia() -> void:
	var a1: SpriteFrames = PlatformVisuais.frames(Enums.COLOR.VERDE)
	var a2: SpriteFrames = PlatformVisuais.frames(Enums.COLOR.VERDE)
	assert_same(a1, a2, "mesma cor = mesma instancia")
	var b: SpriteFrames = PlatformVisuais.frames(Enums.COLOR.AZUL)
	assert_ne(a1, b, "cores distintas = instancias distintas")
	assert_eq(PlatformVisuais.cargas_por_familia.get("grama"), 1, "SheetLoader chamado 1x para grama")
	assert_eq(PlatformVisuais.cargas_por_familia.get("gelo"), 1, "SheetLoader chamado 1x para gelo")


# C1547
func test_falha_do_sheetloader_devolve_erro_explicito_e_nao_entra_no_cache() -> void:
	var r := PlatformVisuais.carregar_familia("familia_inexistente")
	assert_false(bool(r["ok"]), "familia inexistente: ok == false")
	assert_ne(str(r["erro"]), "", "a falha traz a mensagem do erro")
	assert_null(r["frames"], "nunca um SpriteFrames (vazio ou parcial) em silencio")
	var de_novo := PlatformVisuais.carregar_familia("familia_inexistente")
	assert_false(bool(de_novo["ok"]), "a falha nao foi cacheada como sucesso")
	assert_eq(PlatformVisuais.cargas_por_familia.get("familia_inexistente"), 2, "falha tenta carregar de novo (fora do cache)")
