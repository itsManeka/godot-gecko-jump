extends GutTest

# f522 T5 / f559 T9: icone unico (PowerUpDesenho) para a plataforma (PowerUpIcone) e o HUD (PowerUpHud). Os 3 tipos
# reais sao sprites 32x32 coloridos (comando de textura); tipos de teste mantem o glifo branco sobre preto.
# Cenarios C614/C615 e C921-C926, C937.

const BRANCO := Color(1, 1, 1, 1)
const PRETO := Color(0, 0, 0, 1)
const TIPOS_REAIS: Array[StringName] = [&"camaleao", &"desacelera", &"segunda_chance"]
const PERIODO := 1.2


class FakeSemForma:
	extends PowerUp

	func _init() -> void:
		nome = &"fake_icone_sem_forma"
		duracao = 5.0


func _icone(tipo: StringName) -> PowerUpIcone:
	var icone := PowerUpIcone.new()
	icone.tipo = tipo
	return add_child_autofree(icone)


# Mascara alfa (1 = pixel visivel) da textura do tipo, carregada pelo comando de desenho
func _mascara(tipo: StringName) -> PackedByteArray:
	var comandos: Array = PowerUpDesenho.comandos(tipo)
	var textura: Texture2D = comandos[0]["textura"]
	var imagem: Image = textura.get_image()
	var mascara := PackedByteArray()
	for y in imagem.get_height():
		for x in imagem.get_width():
			mascara.append(1 if imagem.get_pixel(x, y).a > 0.0 else 0)
	return mascara


func _confere_igualdade_icone_hud(tipo: StringName) -> void:
	var do_icone: Array = _icone(tipo).comandos()
	var do_hud: Array = PowerUpHud.comandos_do_tipo(tipo)
	assert_eq(do_icone.size(), 1, "%s: 1 comando de textura" % tipo)
	assert_eq(do_icone[0]["forma"], &"textura", "%s: comando de textura" % tipo)
	assert_eq(do_icone[0]["rect"], Rect2(0.0, 0.0, 32.0, 32.0), "%s: rect 0,0,32,32" % tipo)
	assert_eq(do_icone[0]["cor"], BRANCO, "%s: cor branca, sem tingimento" % tipo)
	assert_eq(do_icone, do_hud, "%s: icone da plataforma difere do HUD" % tipo)


func _confere_textura(tipo: StringName) -> void:
	var textura: Texture2D = PowerUpDesenho.comandos(tipo)[0]["textura"]
	assert_eq(Vector2i(textura.get_width(), textura.get_height()), Vector2i(32, 32), "%s: textura 32x32" % tipo)
	assert_gt(_mascara(tipo).count(1), 0, "%s: mascara alfa nao vazia" % tipo)


# C921 [mutacao]: camaleao: o desenho do icone da plataforma e o do HUD saem da mesma fonte
func test_c921_camaleao_icone_e_hud_tem_o_mesmo_comando_de_textura() -> void:
	_confere_igualdade_icone_hud(&"camaleao")


# C931 [mutacao]: desacelera: mesma igualdade Icone x Hud
func test_c931_desacelera_icone_e_hud_tem_o_mesmo_comando_de_textura() -> void:
	_confere_igualdade_icone_hud(&"desacelera")


# C932 [mutacao]: segunda_chance: mesma igualdade Icone x Hud, e a carga do HUD usa o mesmo comando
func test_c932_segunda_chance_icone_e_hud_e_carga_tem_o_mesmo_comando_de_textura() -> void:
	_confere_igualdade_icone_hud(&"segunda_chance")
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	assert_eq(hud.comandos_carga(), _icone(&"segunda_chance").comandos(), "carga do HUD = icone da plataforma")


# C922: camaleao: textura 32x32 com mascara alfa nao vazia
func test_c922_camaleao_textura_32x32_com_mascara_alfa_nao_vazia() -> void:
	_confere_textura(&"camaleao")


# C923: desacelera: textura 32x32 com mascara alfa nao vazia
func test_c923_desacelera_textura_32x32_com_mascara_alfa_nao_vazia() -> void:
	_confere_textura(&"desacelera")


# C924: segunda_chance: textura 32x32 com mascara alfa nao vazia
func test_c924_segunda_chance_textura_32x32_com_mascara_alfa_nao_vazia() -> void:
	_confere_textura(&"segunda_chance")


# C925 [mutacao]: a silhueta (mascara alfa) difere em cada par de tipos reais
func test_c925_silhuetas_dos_tres_tipos_diferem_em_cada_par() -> void:
	for i in TIPOS_REAIS.size():
		for j in range(i + 1, TIPOS_REAIS.size()):
			var diferentes: int = 0
			var a: PackedByteArray = _mascara(TIPOS_REAIS[i])
			var b: PackedByteArray = _mascara(TIPOS_REAIS[j])
			for k in a.size():
				if a[k] != b[k]:
					diferentes += 1
			assert_gt(diferentes, 0, "silhuetas de %s e %s sao iguais" % [TIPOS_REAIS[i], TIPOS_REAIS[j]])


# C615/C926: tipo sem forma propria usa glifo derivado do nome, estavel, em branco sobre preto (rect antigo)
func test_c926_tipo_sem_forma_propria_tem_glifo_estavel_e_so_branco_e_preto() -> void:
	var tipo: StringName = FakeSemForma.new().nome
	var primeiro: Array = PowerUpDesenho.comandos(tipo)
	assert_eq(PowerUpDesenho.comandos(tipo), primeiro, "glifo estavel entre chamadas")
	assert_gt(primeiro.size(), 1, "o glifo tem desenho alem do fundo")
	assert_ne(primeiro, PowerUpDesenho.comandos(&"fake_icone_outro"), "glifo deriva do nome")
	assert_eq(primeiro[0]["forma"], &"rect", "fundo do glifo e um rect")
	assert_eq(primeiro[0]["cor"], PRETO, "fundo do glifo preto")
	for nome in [tipo, &"fake_icone_outro", &""]:
		for c in PowerUpHud.comandos_do_tipo(nome):
			assert_eq(c["forma"], &"rect", "glifo so de rect (%s)" % nome)
			var cor: Color = c["cor"]
			assert_true(cor == BRANCO or cor == PRETO, "so branco ou preto (%s): %s" % [nome, cor])


# C616 (reescrito): icone 32x32 centrado na origem e fundo/rect do comando cobrindo os 32x32
func test_icone_32x32_centrado_e_comando_cobre_o_icone() -> void:
	var icone := _icone(&"camaleao")
	assert_eq(icone.tamanho, Vector2(32, 32), "icone 32x32")
	assert_eq(icone.retangulo_local().size, Vector2(32, 32), "retangulo_local 32x32")
	assert_eq(icone.retangulo_local().get_center(), Vector2.ZERO, "icone centrado na origem")
	assert_eq(icone.comandos()[0]["rect"], Rect2(0.0, 0.0, 32.0, 32.0), "o comando cobre os 32x32 do icone")


# C937 [mutacao]: flutuacao: offset inteiro em [-2, 2], varia, periodico; retangulo_local e HUD nao mudam
func test_c937_flutuacao_do_icone_e_inteira_limitada_periodica_e_so_do_desenho() -> void:
	var icone := _icone(&"camaleao")
	var rect_base: Rect2 = icone.retangulo_local()
	var vistos: Array[int] = []
	for i in 12:
		var t: float = i * 0.1
		icone.tempo = t
		var offset: Variant = icone.offset_vertical()
		assert_eq(typeof(offset), TYPE_INT, "offset inteiro em t=%s" % t)
		assert_between(int(offset), -2, 2, "offset dentro de [-2, 2] em t=%s" % t)
		assert_eq(PowerUpIcone.offset_flutuacao(t + PERIODO), offset, "volta ao mesmo valor apos 1 periodo (t=%s)" % t)
		if not vistos.has(int(offset)):
			vistos.append(int(offset))
		assert_eq(icone.retangulo_local(), rect_base, "retangulo_local nao muda com o tempo (t=%s)" % t)
	assert_gte(vistos.size(), 2, "o offset assume pelo menos 2 valores ao longo de 1 periodo: %s" % [vistos])
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	assert_eq(hud._icone.position, hud.rect_icone().position, "HUD: sem offset no controle do icone")
	assert_eq(PowerUpHud.comandos_do_tipo(&"camaleao")[0]["rect"].position, Vector2.ZERO, "HUD: comando sem offset")


# O relogio da flutuacao so avanca em _process: com a arvore pausada o icone nao anda
func test_flutuacao_para_com_a_arvore_pausada() -> void:
	var icone := _icone(&"camaleao")
	assert_true(icone.can_process(), "fixture: despausado processa")
	get_tree().paused = true
	var pausado: bool = icone.can_process()
	get_tree().paused = false
	assert_false(pausado, "arvore pausada: _process do icone nao roda")
	icone.avancar(PERIODO / 4.0)
	assert_almost_eq(icone.tempo, PERIODO / 4.0, 0.0001, "avancar soma o delta")
	icone.avancar(PERIODO)
	assert_almost_eq(icone.tempo, PERIODO / 4.0, 0.0001, "tempo fica dentro de 1 periodo")
