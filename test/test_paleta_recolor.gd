extends GutTest

# Troca de cor por codigo (recolor na carga): `PaletaRecolor` (mapa de paleta) + `GeckoVariantes` (4 cores do enum).
# Os tons esperados estao escritos a mao aqui (copia de `jogo.variantes` do `tela.yaml` da esteira, linhas 34-38), nunca
# lidos de `GeckoVariantes`: assim o teste pega erro de digitacao no dado do jogo.
const VERDE := ["#4aae5f", "#7fdb5a", "#b2ee62"]
const ESPERADO := {
	Enums.COLOR.VERDE: ["#4aae5f", "#7fdb5a", "#b2ee62"],
	Enums.COLOR.AMARELO: ["#f5be3c", "#fce65e", "#fffa92"],
	Enums.COLOR.AZUL: ["#2d3c9f", "#166bd4", "#2a88ce"],
	Enums.COLOR.VERMELHO: ["#cd294c", "#ff443e", "#ff7a62"],
}
# Ancoras de plataforma de `Enums.get_cor` (mesmos valores da direcao de arte).
const ANCORAS := {
	Enums.COLOR.AMARELO: "#f6db61",
	Enums.COLOR.VERDE: "#79cf5a",
	Enums.COLOR.AZUL: "#166bd4",
	Enums.COLOR.VERMELHO: "#ec4848",
}
const DE_MINIMO := 12.0


func before_each() -> void:
	GeckoFrames.limpar_cache()


func _folha_verde() -> SpriteFrames:
	return SheetLoader.carregar(GeckoFrames.JSON_GECKO, GeckoFrames.PNG_GECKO)["frames"] as SpriteFrames


func _quadro(sf: SpriteFrames, clipe: StringName, indice: int) -> Image:
	var imagem := sf.get_frame_texture(clipe, indice).get_image()
	imagem.convert(Image.FORMAT_RGBA8)
	return imagem


func _contar(imagem: Image, hex: String) -> int:
	var alvo := Color.html(hex)
	var total := 0
	for y in imagem.get_height():
		for x in imagem.get_width():
			var p := imagem.get_pixel(x, y)
			if p.a > 0.0 and p.r8 == alvo.r8 and p.g8 == alvo.g8 and p.b8 == alvo.b8:
				total += 1
	return total


func _alfa(imagem: Image) -> PackedByteArray:
	var dados := imagem.get_data()
	var saida := PackedByteArray()
	var i := 3
	while i < dados.size():
		saida.append(dados[i])
		i += 4
	return saida


func _e_tom_de_corpo(p: Color) -> bool:
	for hex: String in VERDE:
		var c := Color.html(hex)
		if p.r8 == c.r8 and p.g8 == c.g8 and p.b8 == c.b8:
			return true
	return false


func _lab(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	var x := (0.4124564 * l.r + 0.3575761 * l.g + 0.1804375 * l.b) / 0.95047
	var y := 0.2126729 * l.r + 0.7151522 * l.g + 0.0721750 * l.b
	var z := (0.0193339 * l.r + 0.1191920 * l.g + 0.9503041 * l.b) / 1.08883
	var fx := _f_lab(x)
	var fy := _f_lab(y)
	var fz := _f_lab(z)
	return Vector3(116.0 * fy - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


func _f_lab(t: float) -> float:
	if t > 0.008856:
		return pow(t, 1.0 / 3.0)
	return 7.787 * t + 16.0 / 116.0


func _de_cie76(a: Color, b: Color) -> float:
	return _lab(a).distance_to(_lab(b))


# C1437: o quadro 0 de idle tem os 3 tons de corpo de jogo.variantes, em todas as 4 cores
func test_quadro_0_do_idle_tem_os_3_tons_de_corpo_exatos_de_cada_cor() -> void:
	var original := _quadro(_folha_verde(), &"idle", 0)
	for cor: int in ESPERADO.keys():
		var imagem := _quadro(GeckoFrames.da_cor(cor), &"idle", 0)
		var nome: String = Enums.COLOR.keys()[cor]
		for t in 3:
			var esperados := _contar(original, VERDE[t])
			assert_gt(esperados, 0, "%s: a folha verde tem o tom de corpo %d no quadro 0" % [nome, t])
			assert_eq(_contar(imagem, ESPERADO[cor][t]), esperados, "%s: tom de corpo %d = %s em todos os pixels do tom" % [nome, t, ESPERADO[cor][t]])
			if cor != GeckoVariantes.COR_BASE:
				assert_eq(_contar(imagem, VERDE[t]), 0, "%s: nenhum pixel ficou com o tom verde %d" % [nome, t])


# C1438: transparente continua transparente e o alfa e identico entre as 4 cores (todos os 48 quadros)
func test_pixel_transparente_continua_transparente_e_o_alfa_e_igual_nas_4_cores() -> void:
	var original := _folha_verde()
	for clipe: StringName in original.get_animation_names():
		for q in original.get_frame_count(clipe):
			var referencia := _alfa(_quadro(original, clipe, q))
			var transparentes := referencia.count(0)
			assert_gt(transparentes, 0, "%s/%d: o quadro tem pixel transparente" % [clipe, q])
			for cor: int in ESPERADO.keys():
				var alfa := _alfa(_quadro(GeckoFrames.da_cor(cor), clipe, q))
				assert_true(alfa == referencia, "%s/%d cor %d: alfa identico ao da folha (mesma silhueta)" % [clipe, q, cor])
	var sintetica := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	sintetica.set_pixel(0, 0, Color(Color.html(VERDE[1]), 0.0))
	sintetica.set_pixel(1, 0, Color.html(VERDE[1]))
	var de: Array[Color] = [Color.html(VERDE[1])]
	var para: Array[Color] = [Color.html("#fce65e")]
	var saida := PaletaRecolor.recolorir_imagem(sintetica, de, para)
	assert_eq(saida.get_pixel(0, 0), sintetica.get_pixel(0, 0), "pixel transparente com tom conhecido nao e tocado")
	assert_eq(saida.get_pixel(1, 0), Color.html("#fce65e"), "o mesmo tom opaco e trocado")


# C1439: tons fora dos 3 de corpo (linha, brilho, barriga) ficam inalterados; tom desconhecido nao e alterado
func test_tons_fora_dos_3_de_corpo_ficam_inalterados() -> void:
	var original := _quadro(_folha_verde(), &"idle", 0)
	var fora := 0
	for cor: int in ESPERADO.keys():
		var imagem := _quadro(GeckoFrames.da_cor(cor), &"idle", 0)
		var divergentes := 0
		fora = 0
		for y in original.get_height():
			for x in original.get_width():
				var p := original.get_pixel(x, y)
				if p.a > 0.0 and not _e_tom_de_corpo(p):
					fora += 1
					if imagem.get_pixel(x, y) != p:
						divergentes += 1
		assert_eq(divergentes, 0, "cor %d: pixels fora dos 3 tons de corpo que mudaram" % cor)
	assert_gt(fora, 0, "o quadro 0 tem pixels fora dos 3 tons de corpo (linha, brilho, barriga)")
	var sintetica := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	sintetica.set_pixel(0, 0, Color.html("#123456"))
	var de: Array[Color] = [Color.html(VERDE[1])]
	var para: Array[Color] = [Color.html("#fce65e")]
	var saida := PaletaRecolor.recolorir_imagem(sintetica, de, para)
	assert_eq(saida.get_pixel(0, 0), Color.html("#123456"), "tom desconhecido fica igual")


# C1440: verde (cor base) devolve pixels identicos aos da folha original, em todos os quadros
func test_verde_devolve_pixels_identicos_a_folha_original() -> void:
	var original := _folha_verde()
	var verde := GeckoFrames.da_cor(Enums.COLOR.VERDE)
	assert_eq(verde.get_animation_names().size(), original.get_animation_names().size(), "mesmos clipes")
	var diferentes := 0
	for clipe: StringName in original.get_animation_names():
		assert_eq(verde.get_frame_count(clipe), original.get_frame_count(clipe), "%s: mesmos quadros" % clipe)
		for q in original.get_frame_count(clipe):
			if _quadro(verde, clipe, q).get_data() != _quadro(original, clipe, q).get_data():
				diferentes += 1
	assert_eq(diferentes, 0, "quadros do verde com pixel diferente da folha original")
	# mapa identidade do recolor (verde -> verde) tambem devolve os mesmos pixels
	var identidade := PaletaRecolor.recolorir_frames(original, GeckoVariantes.tons(Enums.COLOR.VERDE), GeckoVariantes.tons(Enums.COLOR.VERDE))
	var mudaram := 0
	for clipe: StringName in original.get_animation_names():
		for q in original.get_frame_count(clipe):
			if _quadro(identidade, clipe, q).get_data() != _quadro(original, clipe, q).get_data():
				mudaram += 1
	assert_eq(mudaram, 0, "quadros que mudaram com o mapa identidade verde -> verde")


# C1441: o recolor nao altera a Image de entrada (a folha original segue verde)
func test_recolor_nao_altera_a_image_de_entrada() -> void:
	var original := _folha_verde()
	var imagem := original.get_frame_texture(&"idle", 0).get_image()
	imagem.convert(Image.FORMAT_RGBA8)
	var antes := imagem.get_data()
	var saida := PaletaRecolor.recolorir_imagem(imagem, GeckoVariantes.tons(Enums.COLOR.VERDE), GeckoVariantes.tons(Enums.COLOR.AZUL))
	assert_false(saida == imagem, "devolve uma Image nova")
	assert_true(imagem.get_data() == antes, "a Image de entrada segue com os mesmos bytes")
	assert_false(saida.get_data() == antes, "a saida de fato mudou (azul)")
	GeckoFrames.da_cor(Enums.COLOR.VERMELHO)
	assert_gt(_contar(_quadro(_folha_verde(), &"idle", 0), VERDE[1]), 0, "a folha original segue verde depois dos recolores")
	assert_gt(_contar(_quadro(original, &"idle", 0), VERDE[1]), 0, "o SpriteFrames de origem segue verde")


# C1444 [Q5=a]: dE CIE76 do tom base do gecko de cor X contra a ancora de plataforma das OUTRAS 3 cores >= 12
func test_gecko_de_cada_cor_nao_confunde_com_as_plataformas_das_outras_cores() -> void:
	for cor: int in ESPERADO.keys():
		assert_eq(Enums.get_cor(cor).to_html(false), (ANCORAS[cor] as String).trim_prefix("#"), "ancora de plataforma de Enums.get_cor(%d)" % cor)
	var menor := 999.0
	for cor: int in ESPERADO.keys():
		var base_gecko := Color.html(ESPERADO[cor][1])
		for outra: int in ESPERADO.keys():
			if outra == cor:
				continue
			var de := _de_cie76(base_gecko, Enums.get_cor(outra))
			menor = minf(menor, de)
			assert_gte(de, DE_MINIMO, "dE do gecko %d contra a plataforma %d = %.1f (minimo %.0f)" % [cor, outra, de, DE_MINIMO])
	gut.p("menor dE gecko x plataforma de outra cor: %.1f" % menor)


# Cor fora do enum: os tons caem nos da cor base (cache e fallback de frames: test_gecko_frames.gd)
func test_tons_de_cor_desconhecida_sao_os_3_da_base() -> void:
	var tons := GeckoVariantes.tons(99)
	assert_eq(tons.size(), 3, "tons de cor desconhecida = 3 tons")
	assert_eq(tons[1].to_html(false), "7fdb5a", "tom base = o do verde")


# Medida (sem assercao de tempo): custo do recolor frio de uma cor, para comparar com o web na verificacao final
func test_mede_o_tempo_do_recolor_de_uma_cor() -> void:
	GeckoFrames.limpar_cache()
	var t0 := Time.get_ticks_msec()
	var sf := GeckoFrames.da_cor(Enums.COLOR.AMARELO)
	var carga := Time.get_ticks_msec() - t0
	var t1 := Time.get_ticks_msec()
	var sf2 := PaletaRecolor.recolorir_frames(_folha_verde(), GeckoVariantes.tons(Enums.COLOR.VERDE), GeckoVariantes.tons(Enums.COLOR.VERMELHO))
	var recolor := Time.get_ticks_msec() - t1
	gut.p("MEDIDA headless: carga fria + recolor do amarelo = %d ms; recolor de uma cor com a folha ja carregada = %d ms" % [carga, recolor])
	assert_eq(sf.get_animation_names().size(), 9, "o amarelo tem os 9 clipes")
	assert_eq(sf2.get_animation_names().size(), 9, "o vermelho recolorido tem os 9 clipes")
