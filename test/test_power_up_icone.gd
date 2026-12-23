extends GutTest

# f522 T5 / f559 T9: icone unico (PowerUpDesenho) para a plataforma (PowerUpIcone) e o HUD (PowerUpHud). Os 3 tipos
# reais sao sprites 32x32 coloridos (comando de textura); tipos de teste mantem o glifo branco sobre preto.
# Cenarios C614/C615 e C921-C926, C937.

const BRANCO := Color(1, 1, 1, 1)
const PRETO := Color(0, 0, 0, 1)
const TIPOS_REAIS: Array[StringName] = [&"camaleao", &"desacelera", &"segunda_chance"]
const ITENS := {&"camaleao": "pocao", &"desacelera": "relogio", &"segunda_chance": "coracao"}
const DURACAO_IDLE_S := 0.130
const QUADROS_IDLE := 8


class FakeSemForma:
	extends PowerUp

	func _init() -> void:
		nome = &"fake_icone_sem_forma"
		duracao = 5.0


func before_each() -> void:
	Global.idle_parado = false


func after_each() -> void:
	Global.idle_parado = false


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


# Primeiro quadro do clipe `idle` do item, lido direto do JSON e da folha da esteira
func _imagem_quadro0(item: String) -> Image:
	var base := "res://assets/itens/%s/%s" % [item, item]
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var quadros: Dictionary = dados["frames"]
	var r: Dictionary = quadros[quadros.keys()[0]]["frame"]
	var folha: Image = (load(base + ".png") as Texture2D).get_image()
	return folha.get_region(Rect2i(int(r["x"]), int(r["y"]), int(r["w"]), int(r["h"])))


func _imagem_do_comando(tipo: StringName) -> Image:
	var textura: Texture2D = PowerUpDesenho.comandos(tipo)[0]["textura"]
	return textura.get_image()


# C1641 [mutacao]: cada tipo desenha o quadro 0 do SEU item (pocao, relogio, coracao), nao o de outro
func test_c1641_cada_tipo_desenha_o_quadro_0_do_seu_item() -> void:
	var imagens_vistas: Array[PackedByteArray] = []
	for tipo: StringName in TIPOS_REAIS:
		var esperada: Image = _imagem_quadro0(ITENS[tipo])
		var obtida: Image = _imagem_do_comando(tipo)
		assert_eq(obtida.get_size(), Vector2i(32, 32), "%s: quadro 32x32" % tipo)
		assert_true(obtida.get_data() == esperada.get_data(), "%s: imagem difere do quadro 0 de %s" % [tipo, ITENS[tipo]])
		imagens_vistas.append(obtida.get_data())
	assert_ne(imagens_vistas[0], imagens_vistas[1], "pocao e relogio sao imagens distintas")
	assert_ne(imagens_vistas[1], imagens_vistas[2], "relogio e coracao sao imagens distintas")


# C1642 [mutacao]: o quadro do idle avanca pelas durations do JSON (130 ms), com `tempo` injetado, e da a volta
func test_c1642_quadro_do_idle_avanca_pelas_duracoes_do_json_e_da_a_volta() -> void:
	var icone := _icone(&"camaleao")
	assert_eq(PowerUpDesenho.duracoes_ms(&"camaleao").size(), QUADROS_IDLE, "idle tem 8 quadros")
	icone.tempo = 0.129
	assert_eq(icone.quadro_atual(), 0, "t=129 ms: quadro 0")
	icone.tempo = 0.130
	assert_eq(icone.quadro_atual(), 1, "t=130 ms: quadro 1")
	icone.tempo = 0.130 * 7
	assert_eq(icone.quadro_atual(), 7, "t=910 ms: ultimo quadro")
	icone.tempo = 0.0
	icone.avancar(1.04)
	assert_eq(icone.quadro_atual(), 0, "apos 8 quadros volta ao 0 (loop)")
	icone.avancar(DURACAO_IDLE_S)
	assert_eq(icone.quadro_atual(), 1, "e segue pelo quadro 1")
	var q0: Image = _imagem_quadro0("pocao")
	icone.tempo = 0.0
	var desenhado: Image = (icone.comandos()[0]["textura"] as Texture2D).get_image()
	assert_true(desenhado.get_data() == q0.get_data(), "quadro 0 do idle nao e o desenhado em t=0")


# C1643: arvore pausada: o icone nao avanca de quadro (o relogio so anda em _process)
func test_c1643_arvore_pausada_o_icone_nao_avanca_de_quadro() -> void:
	var icone := _icone(&"camaleao")
	assert_true(icone.can_process(), "fixture: despausado processa")
	get_tree().paused = true
	var pausado: bool = icone.can_process()
	var tempo_antes: float = icone.tempo
	await get_tree().process_frame
	await get_tree().process_frame
	var tempo_depois: float = icone.tempo
	get_tree().paused = false
	assert_false(pausado, "arvore pausada: _process do icone nao roda")
	assert_eq(tempo_depois, tempo_antes, "tempo do icone nao andou pausado")
	assert_eq(icone.quadro_atual(), 0, "quadro nao avancou pausado")


# C1644: tipo desconhecido segue com o glifo 4x4 (rects), sem quebrar nem animar
func test_c1644_tipo_desconhecido_segue_com_o_glifo() -> void:
	var icone := _icone(&"tipo_que_nao_existe")
	var lista: Array = icone.comandos()
	assert_gt(lista.size(), 1, "glifo com fundo e blocos")
	assert_eq(lista[0]["forma"], &"rect", "fundo do glifo e rect")
	icone.avancar(1.0)
	assert_eq(icone.tempo, 0.0, "sem item animado o relogio nao anda")
	assert_eq(icone.quadro_atual(), 0, "quadro 0 sempre")
	assert_eq(icone.comandos(), lista, "glifo estavel")


# C1645 [mutacao]: retangulo de coleta, LADO_PX, tamanho e posicao do no nao mudam com o tempo; sem filhos
func test_c1645_retangulo_tamanho_e_posicao_nao_mudam_com_o_tempo() -> void:
	var icone := _icone(&"camaleao")
	icone.position = Vector2(10.0, 20.0)
	var rect_base: Rect2 = icone.retangulo_local()
	assert_eq(PowerUpIcone.LADO_PX, 32, "LADO_PX 32")
	assert_eq(rect_base, Rect2(-16.0, -16.0, 32.0, 32.0), "retangulo centrado 32x32")
	for i in QUADROS_IDLE + 2:
		icone.avancar(DURACAO_IDLE_S)
		assert_eq(icone.retangulo_local(), rect_base, "retangulo_local fixo (passo %d)" % i)
		assert_eq(icone.tamanho, Vector2(32, 32), "tamanho fixo (passo %d)" % i)
		assert_eq(icone.position, Vector2(10.0, 20.0), "posicao do no fixa (passo %d)" % i)
	assert_eq(icone.get_children().size(), 0, "icone sem filhos")
	var hud := PowerUpHud.new()
	add_child_autofree(hud)
	assert_eq(hud._icone.position, hud.rect_icone().position, "HUD: sem offset no controle do icone")


# Todo arquivo .gd/.tscn sob `dir` (recursivo)
func _arquivos(dir: String) -> Array[String]:
	var achados: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			achados.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		achados.append_array(_arquivos(dir.path_join(d)))
	return achados


# Arquivos de `scripts/`+`scenes/` cujo texto contem `trecho`
func _citam(trecho: String) -> Array[String]:
	var citam: Array[String] = []
	for dir in ["res://scripts", "res://scenes"]:
		for arq in _arquivos(dir):
			if FileAccess.get_file_as_string(arq).contains(trecho):
				citam.append(arq)
	return citam


# C1646: nenhuma referencia aos PNG antigos em scripts/ e scenes/, e os 3 foram para assets/src/_orig/
func test_c1646_png_antigos_sem_referencia_e_guardados_em_orig() -> void:
	for nome in ["powerup-camaleao", "powerup-desacelera", "powerup-segunda-chance"]:
		assert_eq(_citam(nome), [], "%s ainda citado" % nome)
		assert_true(FileAccess.file_exists("res://assets/src/_orig/%s.png" % nome), "%s em _orig" % nome)
		assert_false(FileAccess.file_exists("res://assets/%s.png" % nome), "%s saiu de assets/" % nome)


# C1647: o clipe `warn` fica carregado e nunca tocado: nenhum codigo do jogo o referencia
func test_c1647_clipe_warn_carregado_e_sem_referencia_no_jogo() -> void:
	for tipo: StringName in TIPOS_REAIS:
		var frames: SpriteFrames = PowerUpDesenho.frames_do_tipo(tipo)
		assert_true(frames.has_animation(&"warn"), "%s: clipe warn carregado" % tipo)
	assert_eq(_citam('&"warn"'), [], "nada toca o clipe warn (&\"warn\")")
	assert_eq(_citam('"warn"'), [], "nada toca o clipe warn (\"warn\")")


# Duracao total (s) do clipe do item
func _total_s(tipo: StringName, clipe: StringName) -> float:
	var total: int = 0
	for d in PowerUpDesenho.duracoes_ms(tipo, clipe):
		total += d
	return total / 1000.0


# C5303 [mutacao]: `Global.idle_parado` congela so o idle do item; spawn e collect seguem avancando e terminando
func test_c5303_idle_parado_congela_o_idle_do_item_e_nao_o_spawn_nem_o_collect() -> void:
	var passo: float = _total_s(&"camaleao", PowerUpIcone.CLIPE_IDLE) + DURACAO_IDLE_S
	var controle := _icone(&"camaleao")
	controle.avancar(passo)
	assert_eq(controle.quadro_atual(), 1, "controle: sem o modo o idle muda de quadro")

	Global.idle_parado = true
	var parado := _icone(&"camaleao")
	parado.avancar(passo)
	assert_eq(parado.quadro_atual(), 0, "modo ligado: idle no quadro 0")
	assert_eq(parado.tempo, 0.0, "modo ligado: o relogio do idle nao anda")

	var nasce := _icone(&"camaleao")
	nasce.iniciar_spawn()
	assert_eq(nasce.clipe, PowerUpIcone.CLIPE_SPAWN, "fixture: o item tem spawn")
	nasce.avancar(PowerUpDesenho.duracoes_ms(&"camaleao", PowerUpIcone.CLIPE_SPAWN)[0] / 1000.0)
	assert_eq(nasce.quadro_atual(), 1, "spawn avanca com o modo ligado")
	# Passo longo: a sobra do spawn passa de um quadro do idle
	nasce.avancar(_total_s(&"camaleao", PowerUpIcone.CLIPE_SPAWN) + DURACAO_IDLE_S)
	assert_eq(nasce.clipe, PowerUpIcone.CLIPE_IDLE, "spawn termina e cai no idle")
	assert_eq(nasce.quadro_atual(), 0, "idle depois do spawn fica no quadro 0")

	var coletado := _icone(&"camaleao")
	watch_signals(coletado)
	coletado.iniciar_coleta()
	assert_eq(coletado.clipe, PowerUpIcone.CLIPE_COLLECT, "fixture: o item tem collect")
	coletado.avancar(PowerUpDesenho.duracoes_ms(&"camaleao", PowerUpIcone.CLIPE_COLLECT)[0] / 1000.0)
	assert_eq(coletado.quadro_atual(), 1, "collect avanca com o modo ligado")
	coletado.avancar(_total_s(&"camaleao", PowerUpIcone.CLIPE_COLLECT))
	assert_signal_emitted(coletado, "coleta_concluida", "collect termina com o modo ligado")


# Borda: a sobra do spawn maior que um quadro do idle nao leva o idle parado para alem do quadro 0
func test_idle_parado_sobra_do_spawn_nao_tira_o_idle_do_quadro_0() -> void:
	Global.idle_parado = true
	var icone := _icone(&"camaleao")
	icone.iniciar_spawn()
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_SPAWN, "fixture: o item tem spawn")
	icone.avancar(_total_s(&"camaleao", PowerUpIcone.CLIPE_SPAWN) + DURACAO_IDLE_S)
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_IDLE, "spawn termina e cai no idle")
	assert_eq(icone.quadro_atual(), 0, "sobra do spawn: idle no quadro 0")
	assert_eq(icone.tempo, 0.0, "sobra do spawn: relogio do idle zerado")
