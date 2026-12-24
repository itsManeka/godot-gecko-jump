extends GutTest

# Bot de medicao (test/support/BotJogador.gd): a decisao so ve o que esta na tela, com o atraso do perfil, e a partida
# curta na Stage real e reprodutivel.
# Nas cenas de decisao o gecko e montado a mao e as plataformas sao reais, na janela 360x640 da suite.

const PLATAFORMA_SCENE := "res://scenes/Platform.tscn"
const STAGE_SCENE := "res://scenes/Stage.tscn"
const MINHA := Enums.COLOR.AMARELO
const OUTRA := Enums.COLOR.VERDE
const CURVA := "res://ressources/curva_dificuldade.tres"
const SEMENTE := 3
const TETO_TICKS := 360

var _cor_original: Enums.COLOR
var _tutorial_original: bool
var _progresso_original: float
var _pontuacao_original: ScoreKeeper


func before_each() -> void:
	_cor_original = Global.cor_gecko
	_tutorial_original = Global.tutorial_visto_espelho
	_progresso_original = Global.progresso_inicial
	_pontuacao_original = Global.pontuacao
	# A partida real le o modo e o progresso, e grava a pontuacao: fixados aqui e devolvidos ao sair
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	_pontuacao_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	Global.progresso_inicial = 0.0
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	Global.cor_livre = false
	Global.cor_gecko = MINHA


func after_each() -> void:
	BotJogador.soltar()
	Global.cor_gecko = _cor_original
	Global.tutorial_visto_espelho = _tutorial_original
	Global.progresso_inicial = _progresso_original
	Global.pontuacao = _pontuacao_original
	Global.platforms = []
	Global.iniciado = false
	randomize()


func _plataforma(x: float, y: float, cor: Enums.COLOR = MINHA) -> Platform:
	var plataforma: Platform = load(PLATAFORMA_SCENE).instantiate()
	plataforma.position = Vector2(x, y)
	plataforma.color = cor
	add_child_autofree(plataforma)
	return plataforma


func _foto(x: float = 180.0, base_y: float = 500.0) -> Dictionary:
	return {
		"gecko": {"x": x, "base_y": base_y, "vy": 0.0, "no_chao": true, "cor": int(MINHA), "cor_livre": false},
		"altura": 640.0,
		"plataformas": BotJogador.fotografar_plataformas(Global.platforms),
	}


# Decisao de um bot novo sobre a cena como esta agora
func _decidir(x: float = 180.0, base_y: float = 500.0, perfil: StringName = BotJogador.PERFIL_PERFEITO) -> Dictionary:
	return BotJogador.new(perfil, SEMENTE).decidir(_foto(x, base_y))


func test_plataforma_fora_da_tela_nao_muda_a_decisao() -> void:
	# Gecko no alto: a de cima (fora da tela) seria a melhor se fosse vista
	var visivel := _plataforma(120.0, 40.0)
	var acima := _plataforma(300.0, -80.0, OUTRA)
	var antes := _decidir(180.0, 60.0)
	assert_eq(antes["alvo"], visivel.get_instance_id(), "fixture: o alvo e a visivel")
	acima.color = MINHA
	acima.position = Vector2(200.0, -30.0)
	assert_eq(str(_decidir(180.0, 60.0)), str(antes), "acima da tela: cor e posicao nao mudam a decisao")
	# Controle: dentro da tela ela e a melhor, e a mesma alteracao numa visivel muda
	acima.position = Vector2(200.0, 15.0)
	assert_eq(_decidir(180.0, 60.0)["alvo"], acima.get_instance_id(), "controle: dentro da tela vira alvo")
	acima.position = Vector2(200.0, -30.0)
	visivel.color = OUTRA
	visivel.position = Vector2(200.0, 45.0)
	assert_ne(str(_decidir(180.0, 60.0)), str(antes), "controle: na visivel a alteracao muda a decisao")
	visivel.free()
	# Abaixo: gecko ja fora pela base, so a escondida serviria
	var abaixo := _plataforma(300.0, 760.0, OUTRA)
	var parado := _decidir(180.0, 700.0)
	abaixo.color = MINHA
	abaixo.position = Vector2(200.0, 680.0)
	assert_eq(str(_decidir(180.0, 700.0)), str(parado), "abaixo da tela: cor e posicao nao mudam a decisao")
	abaixo.position = Vector2(200.0, 620.0)
	assert_eq(_decidir(180.0, 700.0)["alvo"], abaixo.get_instance_id(), "controle: dentro da tela vira alvo")


func test_mudanca_mais_nova_que_o_atraso_nao_altera_a_decisao() -> void:
	var plataforma := _plataforma(250.0, 430.0)
	var bot := BotJogador.new(BotJogador.PERFIL_DONO, SEMENTE)
	var atraso: int = bot.atraso_ticks
	assert_gt(atraso, 0, "fixture: o perfil humano tem atraso")
	var antes: Dictionary = {}
	for i in range(atraso + 1):
		antes = bot.decidir(_foto())
	assert_eq(antes["alvo"], plataforma.get_instance_id(), "fixture: alvo antes da mudanca")
	plataforma.color = OUTRA
	var depois: Dictionary = {}
	# Idades 0 a N-1: o i-esimo quadro decidido depois da mudanca ve uma mudanca de idade i
	for idade in range(atraso):
		depois = bot.decidir(_foto())
		assert_eq(depois["alvo"], antes["alvo"], "mudanca com %d ticks de idade ainda nao e vista" % idade)
	depois = bot.decidir(_foto())
	assert_eq(depois["alvo"], 0, "com N ticks de idade a decisao muda")


func test_decidir_nao_consome_a_rng_global() -> void:
	var a := _plataforma(100.0, 430.0)
	var b := _plataforma(260.0, 430.0, OUTRA)
	seed(1234)
	var esperado: int = randi()
	seed(1234)
	var bot := BotJogador.new(BotJogador.PERFIL_CASUAL, SEMENTE)
	var alvos := {}
	for i in range(200):
		# O alvo alterna, entao o erro de mira e sorteado varias vezes
		var minha_e_a: bool = floori(i / 50.0) % 2 == 0
		a.color = MINHA if minha_e_a else OUTRA
		b.color = OUTRA if minha_e_a else MINHA
		alvos[bot.decidir(_foto())["alvo"]] = true
	assert_gt(bot.erro_mira_px, 0.0, "fixture: perfil com erro de mira")
	assert_true(alvos.has(a.get_instance_id()) and alvos.has(b.get_instance_id()), "fixture: o alvo trocou")
	assert_eq(randi(), esperado, "o proximo randi() e o mesmo com e sem decisoes")


func test_perfeito_nao_tem_atraso_nem_erro_e_o_humano_erra_a_mira() -> void:
	_plataforma(250.0, 430.0)
	var perfeito := BotJogador.new(BotJogador.PERFIL_PERFEITO, SEMENTE)
	var dono := BotJogador.new(BotJogador.PERFIL_DONO, SEMENTE)
	assert_eq(perfeito.atraso_ticks, 0, "perfeito sem atraso")
	assert_eq(perfeito.erro_mira_px, 0.0, "perfeito sem erro")
	assert_true(BotJogador.PERFIS.has(BotJogador.PERFIL_CASUAL), "ha um terceiro perfil")
	var mira_perfeita: float = perfeito.decidir(_foto())["mira_x"]
	assert_almost_eq(mira_perfeita, 250.0, 1.0, "perfeito mira o centro")
	assert_ne(dono.decidir(_foto())["mira_x"], mira_perfeita, "o humano mira em outro x")


func _com_modificador(modificador: PlatformModifier, cor: Enums.COLOR) -> Platform:
	var plataforma: Platform = load(PLATAFORMA_SCENE).instantiate()
	plataforma.position = Vector2(250.0, 430.0)
	plataforma.color = cor
	plataforma.definir_modificadores([modificador], DifficultySnapshot.new())
	add_child_autofree(plataforma)
	return plataforma


func test_cicladora_e_alvo_pela_cor_mostrada() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ciclo := PlatformColorCycle.new()
	ciclo.iniciar(OUTRA, 3.0, rng)
	var plataforma := _com_modificador(ciclo, OUTRA)
	assert_eq(_decidir()["alvo"], 0, "de outra cor e ignorada")
	for i in range(PlatformColorCycle.CORES_NA_SEQUENCIA):
		if plataforma.color == MINHA:
			break
		ciclo.ao_processar(plataforma, 3.0)
	assert_eq(plataforma.color, MINHA, "fixture: o ciclo chegou na cor do gecko")
	assert_eq(_decidir()["alvo"], plataforma.get_instance_id(), "trocada para a cor do gecko vira alvo")
	ciclo.ao_processar(plataforma, 2.7)
	assert_true(ciclo.em_aviso(), "fixture: avisando a troca")
	var vista: Dictionary = BotJogador.fotografar_plataformas(Global.platforms)[0]
	assert_eq(vista["proxima_cor"], int(ciclo.proxima_cor()), "o aviso mostra a proxima cor")


func _piscante(fase: float) -> Platform:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var pisca := PlatformBlink.new()
	pisca.iniciar(rng, 3.0, 1.0, 0.5)
	pisca.definir_fase(fase)
	return _com_modificador(pisca, MINHA)


func test_piscante_oculta_nao_e_alvo() -> void:
	var oculta := _piscante(3.5)
	assert_true(oculta.esta_pisca_oculta(), "fixture: oculta")
	assert_eq(_decidir()["alvo"], 0, "oculta nao e alvo")
	oculta.free()
	var visivel := _piscante(1.0)
	assert_eq(_decidir()["alvo"], visivel.get_instance_id(), "visivel volta a ser")
	visivel.free()
	_piscante(2.7)
	assert_true(BotJogador.fotografar_plataformas(Global.platforms)[0]["vai_sumir"], "o aviso de sumir e visto")


func test_desmoronada_nao_e_alvo_e_rachando_ainda_e() -> void:
	var racha := _plataforma(250.0, 430.0)
	racha.iniciar_desmoronamento(1.0)
	assert_true(racha.esta_desmoronando(), "fixture: rachando")
	assert_eq(_decidir()["alvo"], racha.get_instance_id(), "rachando e solida pode ser alvo")
	racha._avancar_desmoronamento(1.1)
	assert_true(racha.desmoronada, "fixture: desmoronou")
	assert_eq(_decidir()["alvo"], 0, "desmoronada nao e alvo")


func test_perfeito_mira_a_posicao_prevista_da_plataforma_movel() -> void:
	var movel := _plataforma(150.0, 430.0)
	var bot := BotJogador.new(BotJogador.PERFIL_PERFEITO, SEMENTE)
	bot.decidir(_foto())
	movel.position.x += 1.5
	var decisao := bot.decidir(_foto())
	assert_eq(decisao["alvo"], movel.get_instance_id(), "fixture: a movel e o alvo")
	# 1,5 px por tick durante o voo (dezenas de ticks) leva a mira bem adiante da posicao atual
	assert_gt(float(decisao["mira_x"]), movel.position.x + 30.0, "mira a frente, no sentido do movimento")


func test_alvo_mais_curto_pelo_wrap_faz_sair_pela_borda() -> void:
	var outro_lado := _plataforma(330.0, 430.0)
	var decisao := _decidir(20.0)
	assert_eq(decisao["alvo"], outro_lado.get_instance_id(), "fixture: alvo do outro lado")
	assert_true(decisao["esquerda"], "anda para fora da borda esquerda")
	assert_false(decisao["direita"], "nao atravessa a tela pelo caminho longo")


func test_parado_anda_para_a_borda_do_lado_curto_com_wrap() -> void:
	_plataforma(60.0, 500.0, OUTRA)
	# Acima do apice do pulo (a rolagem ainda a traz); pelo wrap ela esta a esquerda
	_plataforma(330.0, 385.0)
	var decisao := _decidir(60.0)
	assert_eq(decisao["alvo"], 0, "fixture: sem alvo ao alcance")
	assert_true(decisao["esquerda"], "anda para a borda do lado curto")
	assert_false(decisao["direita"], "nao anda para o lado longo")


func test_com_alvo_acima_a_caminho_nao_desce() -> void:
	_plataforma(60.0, 500.0, OUTRA)
	var abaixo := _plataforma(90.0, 580.0)
	assert_eq(_decidir(60.0)["alvo"], abaixo.get_instance_id(), "fixture: em perigo e sem nada acima, desce")
	_plataforma(330.0, 385.0)
	assert_eq(_decidir(60.0)["alvo"], 0, "com uma acima a caminho, espera e nao desce")


func test_com_cor_livre_a_da_propria_cor_vem_antes_de_outra_mais_alta() -> void:
	var outra := _plataforma(250.0, 420.0, OUTRA)
	var minha := _plataforma(100.0, 450.0)
	var foto := _foto()
	foto["gecko"]["cor_livre"] = true
	var decisao: Dictionary = BotJogador.new(BotJogador.PERFIL_PERFEITO, SEMENTE).decidir(foto)
	assert_eq(decisao["alvo"], minha.get_instance_id(), "o camaleao acaba no voo: prefere a da propria cor")
	minha.free()
	foto = _foto()
	foto["gecko"]["cor_livre"] = true
	decisao = BotJogador.new(BotJogador.PERFIL_PERFEITO, SEMENTE).decidir(foto)
	assert_eq(decisao["alvo"], outra.get_instance_id(), "sem opcao melhor, a de outra cor serve")


func test_chao_que_deixa_de_segurar_faz_pular() -> void:
	var chao := _plataforma(180.0, 500.0, OUTRA)
	chao.shape.disabled = false
	assert_false(_decidir()["pulo"], "controle: chao firme e nada a vista, espera")
	chao.shape.disabled = true
	assert_true(_decidir()["pulo"], "atravessavel sob os pes: pula no tick de chao que resta")


func test_chao_levando_o_gecko_a_volta_na_tela_faz_pular() -> void:
	var chao := _plataforma(-20.0, 500.0, OUTRA)
	chao.shape.disabled = false
	var bot := BotJogador.new(BotJogador.PERFIL_PERFEITO, SEMENTE)
	assert_false(bot.decidir(_foto(6.0))["pulo"], "controle: parada, o gecko fica")
	chao.position.x -= 2.4
	var decisao: Dictionary = bot.decidir(_foto(6.0))
	assert_true(decisao["pulo"], "a deriva o leva a dar a volta: pula antes")
	assert_false(decisao["esquerda"], "nao anda para fora pela borda")


func test_forma_da_partida_repete_pela_semente_e_perfeito_nao_varia() -> void:
	var parametros := {"atraso_ticks": 10, "erro_mira_px": 10.0, "forma_desvio": 0.4}
	var um := BotJogador.new(BotJogador.PERFIL_DONO, 1)
	var outro := BotJogador.new(BotJogador.PERFIL_DONO, 2)
	um.definir_parametros(parametros, 7)
	outro.definir_parametros(parametros, 7)
	assert_eq(um.forma, outro.forma, "mesma semente da partida, mesma forma")
	assert_eq(um.atraso_ticks, roundi(10 * um.forma))
	assert_almost_eq(um.erro_mira_px, 10.0 * um.forma, 0.001)
	outro.definir_parametros(parametros, 8)
	assert_ne(um.forma, outro.forma, "outra partida, outra forma")
	assert_eq(BotJogador.new(BotJogador.PERFIL_PERFEITO, 7).forma, 1.0)


func _jogar(semente: int) -> Dictionary:
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = Global.cor_inicial_efetiva()
	seed(semente)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.semente_partida = semente
	# Curva de producao comprimida: os estagios chegam dentro do teto curto do teste
	var curva: DifficultyCurve = load(CURVA).duplicate()
	curva.pontos_plato = 12.0
	stage.curva_dificuldade = curva
	add_child(stage)
	await wait_process_frames(2)
	var resultado: Dictionary = await BotJogador.new(BotJogador.PERFIL_PERFEITO, semente).jogar(stage, TETO_TICKS)
	stage.queue_free()
	await wait_process_frames(2)
	return resultado


func test_mesma_semente_curva_e_perfil_reproduzem_a_partida() -> void:
	var primeira: Dictionary = await _jogar(SEMENTE)
	var segunda: Dictionary = await _jogar(SEMENTE)
	gut.p("bot perfeito: pontos=%d ticks=%d estagio=%d" % [primeira["pontos"], primeira["ticks"], primeira["estagio"]])
	assert_gte(int(primeira["pontos"]), 5, "o perfeito pontua ao menos 5")
	assert_true(primeira["cortada"], "a partida viva e cortada")
	assert_eq(primeira["ticks"], TETO_TICKS, "no teto de ticks")
	assert_false((primeira["estagios"] as Dictionary).is_empty(), "fixture: ha estagios a comparar")
	assert_eq(segunda["pontos"], primeira["pontos"], "mesmos pontos")
	assert_eq(segunda["ticks"], primeira["ticks"], "mesmos ticks")
	assert_eq(str(segunda["estagios"]), str(primeira["estagios"]), "mesmos estagios")
