extends GutTest

# f756 T2: o gecko pousado nao flutua. Mede o PNG do gecko (base cheia do pe, dedos soltos) e a fresta entre a base do pe
# e a linha da superficie da plataforma, no espaco inteiro do render (snap_2d_transforms_to_pixel: cada no arredonda o
# proprio y). O PNG e lido por GeckoFrames.PNG_GECKO com Image.load_from_file (sem passar pelo import), montado como o
# jogo monta (recolor por familia + SheetLoader): a mutacao que troca a constante por outro PNG e medida de fato.
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
const PLAYER_CENA := "res://scenes/Player.tscn"
# Regra de "base cheia do pe" (PX_BASE_CHEIA e linha_base_cheia) compartilhada com test_platform_largura_desmoronar.gd
const BaseCheiaDoPe := preload("res://test/support/BaseCheiaDoPe.gd")
# Linha com ate este tanto de pixels opacos abaixo da base cheia e "dedos soltos" (defeito); acima, a propria base
const PX_DEDOS_MAX := 6
const CLIPES_PARADOS: Array[StringName] = [&"idle", &"land", &"powerup", &"hurt"]
const LINHAS_POSE_NO_AR := 3
# Unicos quadros com a pose toda no ar de proposito (o salto do powerup: gecko fora do chao nos quadros 2 a 4, ultima linha
# opaca em y=58/53/53, medido no PNG); idle, land e hurt nunca saem do chao, e powerup 0, 1 e 5 a 7 tambem nao
const QUADROS_NO_AR := {&"powerup": [2, 3, 4]}
const LADO_QUADRO := 64
const FAMILIAS_ESPERADAS := 4
const PASSOS_FRACAO := 10

var _frames_por_cor: Dictionary = {}


func _frames_da_cor(cor: int) -> SpriteFrames:
	if _frames_por_cor.has(cor):
		return _frames_por_cor[cor] as SpriteFrames
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(GeckoFrames.JSON_GECKO))
	assert_true(dados is Dictionary, "gecko.json e um objeto JSON")
	# Caminho do disco (nao res://): load_from_file em res:// da `ERROR` de "nao funciona no export" e reprova o oraculo
	var imagem := Image.load_from_file(ProjectSettings.globalize_path(GeckoFrames.PNG_GECKO))
	assert_not_null(imagem, "PNG do gecko (%s) le do disco" % GeckoFrames.PNG_GECKO)
	imagem.convert(Image.FORMAT_RGBA8)
	if cor != GeckoVariantes.COR_BASE:
		imagem = PaletaRecolor.recolorir_imagem(imagem, GeckoVariantes.tons(GeckoVariantes.COR_BASE), GeckoVariantes.tons(cor))
	var carregado := SheetLoader.parse(dados as Dictionary, ImageTexture.create_from_image(imagem))
	assert_true(carregado["ok"], "SheetLoader monta o gecko da cor %d" % cor)
	var frames := carregado["frames"] as SpriteFrames
	_frames_por_cor[cor] = frames
	return frames


func _imagem_do_quadro(frames: SpriteFrames, clipe: StringName, indice: int) -> Image:
	var quadro := frames.get_frame_texture(clipe, indice) as AtlasTexture
	return quadro.atlas.get_image().get_region(Rect2i(quadro.region))


func _opacos_na_linha(imagem: Image, y: int) -> int:
	var opacos := 0
	for x in imagem.get_width():
		if imagem.get_pixel(x, y).a > 0.0:
			opacos += 1
	return opacos


# Ultima linha com qualquer pixel opaco; -1 = quadro vazio
func _ultima_linha_opaca(imagem: Image) -> int:
	for y in range(imagem.get_height() - 1, -1, -1):
		if _opacos_na_linha(imagem, y) > 0:
			return y
	return -1


# Base da colisao do corpo (lida do Player.tscn, nunca literal): centro y + meia altura do shape
func _base_colisao() -> float:
	var player: Node = autofree(load(PLAYER_CENA).instantiate())
	var colisao := player.get_node("CollisionShape2D") as CollisionShape2D
	return colisao.position.y + (colisao.shape as RectangleShape2D).size.y / 2.0


# Linha do quadro onde a base cheia do pe tem de cair: o pe (base da colisao + FOLGA_PES_GECKO) em coordenada do quadro
func _linha_base_esperada() -> int:
	return int(roundf(PlatformVisuais.FOLGA_PES_GECKO + _base_colisao() + float(LADO_QUADRO) / 2.0)) - 1


# Defeitos de um quadro parado: fresta (linhas entre a base cheia e a linha esperada; negativa = afunda) e linhas opacas
# soltas abaixo da base cheia
func _defeitos_do_quadro(imagem: Image, linha_esperada: int, pose_no_ar_permitida: bool = false) -> Array[String]:
	var defeitos: Array[String] = []
	# Pose no ar (salto do powerup): o gecko inteiro fora do chao, 3 linhas ou mais acima da linha esperada; nao e pe
	# flutuando (o defeito do repro e de 1 a 2 linhas). So os quadros de QUADROS_NO_AR a isentam (o chamador decide:
	# `hurt` ou `idle` com a pose no ar seguem acusados); nunca isenta quadro que desce abaixo da linha esperada.
	if pose_no_ar_permitida and _ultima_linha_opaca(imagem) <= linha_esperada - LINHAS_POSE_NO_AR:
		return defeitos
	var base := BaseCheiaDoPe.linha_base_cheia(imagem)
	if base < 0:
		defeitos.append("sem base cheia (>= %d px)" % BaseCheiaDoPe.PX_BASE_CHEIA)
		return defeitos
	if base != linha_esperada:
		defeitos.append("fresta %d px (base cheia y=%d, esperada y=%d)" % [linha_esperada - base, base, linha_esperada])
	for y in range(base + 1, imagem.get_height()):
		var opacos := _opacos_na_linha(imagem, y)
		if opacos > 0:
			defeitos.append("linha opaca de %d px abaixo da base cheia (y=%d)" % [opacos, y])
	return defeitos


# Defeitos do clipe walk: nenhum quadro desce abaixo da linha-base e ao menos um (o de apoio) toca nela
func _defeitos_do_walk(quadros: Array[Image], linha_base: int) -> Array[String]:
	var defeitos: Array[String] = []
	var apoio := false
	for i in quadros.size():
		var ultima := _ultima_linha_opaca(quadros[i])
		if ultima > linha_base:
			defeitos.append("walk quadro %d desce %d linha(s) abaixo da linha-base (y=%d, base y=%d)" % [i, ultima - linha_base, ultima, linha_base])
		# No walk "tocar" = a ultima linha opaca (calcanhar-ponta; a base cheia pode ficar uma linha acima), D3 do portao T4b
		if ultima == linha_base:
			apoio = true
	if not apoio:
		var bases: Array[int] = []
		var ultimas: Array[int] = []
		for quadro in quadros:
			bases.append(BaseCheiaDoPe.linha_base_cheia(quadro))
			ultimas.append(_ultima_linha_opaca(quadro))
		defeitos.append("nenhum quadro de walk toca a linha-base y=%d (bases cheias: %s; ultimas linhas opacas: %s)" % [linha_base, bases, ultimas])
	return defeitos


# Quadro sintetico: base cheia (px_base) na linha `linha_base` e, se pedido, dedos soltos (px_dedos) em `linha_dedos`
func _imagem_sintetica(linha_base: int, px_base: int, linha_dedos: int = -1, px_dedos: int = 0) -> Image:
	var imagem := Image.create(LADO_QUADRO, LADO_QUADRO, false, Image.FORMAT_RGBA8)
	for y in range(linha_base - 6, linha_base):
		for x in range(20, 20 + px_base):
			imagem.set_pixel(x, y, Color.WHITE)
	for x in range(20, 20 + px_base):
		imagem.set_pixel(x, linha_base, Color.WHITE)
	if linha_dedos >= 0:
		for x in range(20, 20 + px_dedos):
			imagem.set_pixel(x, linha_dedos, Color.WHITE)
	return imagem


# C2042 [mutacao]: em todo quadro de idle/land/powerup/hurt das 4 familias a base cheia cai na linha esperada (fresta 0) e
# nao ha linha opaca solta abaixo dela
func test_base_cheia_na_linha_esperada_e_sem_dedos_soltos_nas_4_familias_e_clipes_parados() -> void:
	var esperada := _linha_base_esperada()
	for cor in Enums.COLOR.values():
		var frames := _frames_da_cor(cor)
		var medidos := 0
		for clipe in CLIPES_PARADOS:
			assert_true(frames.has_animation(clipe), "clipe %s existe, cor %d" % [clipe, cor])
			for i in frames.get_frame_count(clipe):
				var no_ar: bool = (QUADROS_NO_AR.get(clipe, []) as Array).has(i)
				var defeitos := _defeitos_do_quadro(_imagem_do_quadro(frames, clipe, i), esperada, no_ar)
				medidos += 1
				assert_eq(defeitos, [] as Array[String], "cor %d clipe %s quadro %d: %s" % [cor, clipe, i, ", ".join(defeitos)])
		assert_gt(medidos, 0, "cor %d mediu quadros" % cor)


# C2043 [mutacao]: com o gecko pousado em y fracionario (0.0 a 0.9) a fresta entre a base cheia do pe e a linha da
# superficie da fatia, no espaco do render (cada no arredonda o proprio y), e 0 nos 10 passos das 4 familias
func test_fresta_do_pouso_e_zero_nos_10_passos_de_y_fracionario_nas_4_familias() -> void:
	var base_colisao := _base_colisao()
	for cor in Enums.COLOR.values():
		var linha_base := BaseCheiaDoPe.linha_base_cheia(_imagem_do_quadro(_frames_da_cor(cor), &"idle", 0))
		var p: Platform = load(PLATAFORMA_CENA).instantiate()
		p.set_color(cor)
		add_child_autofree(p)
		var gecko: Node2D = add_child_autofree(load(PLAYER_CENA).instantiate())
		var sprite := gecko.get_node("AnimatedSprite2D") as AnimatedSprite2D
		var miolo := p.get_node("Visual/Miolo") as Control
		assert_true(sprite.centered, "sprite do gecko centrado (a conta do topo do quadro supoe isso)")
		for decimo in PASSOS_FRACAO:
			p.position = Vector2(100.0, 200.0 + float(decimo) / 10.0)
			var topo_colisao: float = p.shape.position.y - (p.shape.shape as RectangleShape2D).size.y / 2.0
			gecko.global_position = Vector2(100.0, p.global_position.y + topo_colisao - base_colisao)
			# O que _ancorar_sprite_ao_chao faz com o gecko no chao: so o sprite se desloca
			sprite.position.y = gecko.call("offset_visual_no_chao", p)
			var topo_quadro := roundf(sprite.global_position.y + sprite.offset.y) - float(LADO_QUADRO) / 2.0
			var base_pe := topo_quadro + float(linha_base) + 1.0
			var superficie := roundf(miolo.global_position.y) + float(PlatformVisuais.superficie_miolo(cor))
			var fresta := int(superficie - base_pe)
			assert_eq(fresta, 0, "cor %d pouso em y+0,%d: fresta %d px (pe termina em y=%s, superficie em y=%s; sprite y=%s, miolo y=%s)" % [cor, decimo, fresta, base_pe, superficie, sprite.global_position.y, miolo.global_position.y])


# C2044 [mutacao]: o detector acusa um quadro sintetico com os dedos 1 linha abaixo da base cheia e deixa passar o mesmo
# quadro sem dedos (um detector que sempre devolve vazio reprova aqui)
func test_detector_acusa_png_sintetico_com_dedos_uma_linha_abaixo_da_base_cheia() -> void:
	var esperada := 60
	var com_dedos := _imagem_sintetica(esperada, 11, esperada + 1, 4)
	var defeitos := _defeitos_do_quadro(com_dedos, esperada)
	assert_eq(defeitos.size(), 1, "dedos de 4 px na linha 61 acusados: %s" % ", ".join(defeitos))
	assert_true(defeitos.size() == 1 and defeitos[0].contains("linha opaca de 4 px abaixo da base cheia (y=61)"), "o defeito e a linha de dedos y=61 (4 px)")
	var inteiro := _imagem_sintetica(esperada, 11)
	assert_eq(_defeitos_do_quadro(inteiro, esperada), [] as Array[String], "quadro sem dedos soltos passa")
	var fresta := _defeitos_do_quadro(_imagem_sintetica(esperada - 1, 11), esperada)
	assert_eq(fresta.size(), 1, "base cheia 1 linha acima da esperada = fresta de 1 px: %s" % ", ".join(fresta))
	assert_true(fresta.size() == 1 and fresta[0].begins_with("fresta 1 px"), "a fresta medida e 1 px")


# C2045 [mutacao]: walk (D3): o quadro de apoio toca a linha-base dos clipes parados e nenhum quadro desce abaixo dela
# (pe levantado acima pode); um quadro sintetico 1 linha abaixo e acusado
func test_walk_apoia_na_linha_base_e_nunca_abaixo_dela() -> void:
	for cor in Enums.COLOR.values():
		var frames := _frames_da_cor(cor)
		var linha_base := BaseCheiaDoPe.linha_base_cheia(_imagem_do_quadro(frames, &"idle", 0))
		var quadros: Array[Image] = []
		for i in frames.get_frame_count(&"walk"):
			quadros.append(_imagem_do_quadro(frames, &"walk", i))
		assert_gt(quadros.size(), 0, "cor %d mediu quadros de walk" % cor)
		var defeitos := _defeitos_do_walk(quadros, linha_base)
		assert_eq(defeitos, [] as Array[String], "cor %d: %s" % [cor, ", ".join(defeitos)])
	var sintetico: Array[Image] = [_imagem_sintetica(60, 11), _imagem_sintetica(58, 11), _imagem_sintetica(61, 11)]
	var acusados := _defeitos_do_walk(sintetico, 60)
	assert_eq(acusados.size(), 1, "walk com 1 quadro 1 linha abaixo da base e acusado: %s" % ", ".join(acusados))
	assert_true(acusados.size() == 1 and acusados[0].contains("walk quadro 2 desce 1 linha"), "o quadro 2 (y=61) e o acusado")
	var so_levantado: Array[Image] = [_imagem_sintetica(58, 11), _imagem_sintetica(57, 11)]
	var sem_apoio := _defeitos_do_walk(so_levantado, 60)
	assert_eq(sem_apoio.size(), 1, "walk sem nenhum quadro na linha-base e acusado: %s" % ", ".join(sem_apoio))


# C2046: a varredura cobre as 4 familias de fato; laco vazio nao passa
func test_varredura_cobre_as_4_familias_e_cada_uma_mediu_quadros() -> void:
	assert_eq(Enums.COLOR.values().size(), FAMILIAS_ESPERADAS, "Enums.COLOR tem 4 familias")
	for cor in Enums.COLOR.values():
		var frames := _frames_da_cor(cor)
		var quadros := 0
		for clipe in CLIPES_PARADOS:
			quadros += frames.get_frame_count(clipe)
		assert_gt(quadros, 0, "cor %d mediu pelo menos 1 quadro parado" % cor)
