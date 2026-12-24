extends GutTest
## Curva de dificuldade de producao (ressources/curva_dificuldade.tres): estagio 0, monotonia, teto, saturacao, max.
## O esperado vem dos estagios do .tres (teto = ultimo estagio), nunca da formula de interpolacao.

const CURVA_PATH := "res://ressources/curva_dificuldade.tres"
const PASSOS: int = 100
const EPS: float = 0.0001

var _curva: DifficultyCurve


func before_each() -> void:
	PlatformModifiers.restaurar_padrao()
	_curva = load(CURVA_PATH) as DifficultyCurve


func _no_progresso(p: float) -> DifficultySnapshot:
	# Pontos puros: progresso p exige pontos = p * pontos_plato (tempo 0).
	return _curva.avaliar(p * _curva.pontos_plato, 0.0)


func test_curva_de_producao_carrega_com_ao_menos_2_estagios() -> void:
	assert_not_null(_curva, "load() do .tres devolve DifficultyCurve")
	assert_gte(_curva.estagios.size(), 2)


func test_progresso_zero_e_o_comportamento_atual() -> void:
	var s := _curva.avaliar(0, 0)
	assert_almost_eq(s.get_scroll(), 40.0, EPS)
	assert_almost_eq(s.get_speed_moveis(), 120.0, EPS)
	assert_eq(s.get_k(), 3)
	assert_almost_eq(s.get_proporcao_estaticas(), 1.0 / 3.0, EPS)


# O caminho legado do sorteio (golden de rng do smoke) e o snapshot sem estado usam DifficultyStage.*_PADRAO:
# o estagio 0 do .tres tem de bater com eles, senao producao e "estagio 0" divergem em silencio.
func test_estagio_0_do_tres_bate_com_os_defaults_de_difficulty_stage() -> void:
	var e0: DifficultyStage = _curva.estagios[0]
	assert_almost_eq(e0.scroll, DifficultyStage.SCROLL_PADRAO, EPS, "scroll do E0 = SCROLL_PADRAO")
	assert_almost_eq(e0.speed_moveis, DifficultyStage.SPEED_PADRAO, EPS, "speed do E0 = SPEED_PADRAO")
	assert_almost_eq(float(e0.k), float(DifficultyStage.K_PADRAO), EPS, "K do E0 = K_PADRAO")
	assert_almost_eq(
		e0.proporcao_estaticas, DifficultyStage.PROPORCAO_PADRAO, EPS, "proporcao do E0 = PROPORCAO_PADRAO"
	)


func test_varredura_fina_monotonia() -> void:
	var anterior := _no_progresso(0.0)
	for i in range(1, PASSOS + 1):
		var p := float(i) / float(PASSOS)
		var atual := _no_progresso(p)
		assert_gte(atual.get_scroll(), anterior.get_scroll() - EPS, "scroll em p=%s" % p)
		assert_gte(atual.get_speed_moveis(), anterior.get_speed_moveis() - EPS, "speed em p=%s" % p)
		assert_gte(atual.get_k(), anterior.get_k(), "k em p=%s" % p)
		assert_lte(
			atual.get_proporcao_estaticas(),
			anterior.get_proporcao_estaticas() + EPS,
			"proporcao em p=%s" % p
		)
		anterior = atual


func test_varredura_fica_entre_estagio_0_e_teto() -> void:
	var piso := _curva.estagios[0]
	var teto := _curva.estagios.back() as DifficultyStage
	for i in range(0, PASSOS + 1):
		var s := _no_progresso(float(i) / float(PASSOS))
		assert_between(s.get_scroll(), piso.scroll - EPS, teto.scroll + EPS)
		assert_between(s.get_speed_moveis(), piso.speed_moveis - EPS, teto.speed_moveis + EPS)
		assert_between(s.get_k(), piso.k, teto.k)
		assert_between(
			s.get_proporcao_estaticas(),
			teto.proporcao_estaticas - EPS,
			piso.proporcao_estaticas + EPS
		)


func test_saturacao_pontos_e_tempo_extremos() -> void:
	var piso := _curva.estagios[0]
	var teto := _curva.estagios.back() as DifficultyStage
	for par in [[-1.0, 0.0], [-1.0, -5.0], [0.0, -5.0]]:
		var s := _curva.avaliar(par[0], par[1])
		assert_almost_eq(s.get_scroll(), piso.scroll, EPS, "piso %s" % [par])
		assert_almost_eq(s.get_speed_moveis(), piso.speed_moveis, EPS)
		assert_eq(s.get_k(), piso.k)
		assert_almost_eq(s.get_proporcao_estaticas(), piso.proporcao_estaticas, EPS)
		assert_eq(_curva.progresso(par[0], par[1]), 0.0)
	for par in [[1e9, 0.0], [0.0, 1e9], [1e9, 1e9]]:
		var s := _curva.avaliar(par[0], par[1])
		assert_almost_eq(s.get_scroll(), teto.scroll, EPS, "teto %s" % [par])
		assert_almost_eq(s.get_speed_moveis(), teto.speed_moveis, EPS)
		assert_eq(s.get_k(), teto.k)
		assert_almost_eq(s.get_proporcao_estaticas(), teto.proporcao_estaticas, EPS)
		assert_eq(_curva.progresso(par[0], par[1]), 1.0, "progresso saturado %s" % [par])
	var mix := _curva.avaliar(1e9, -5.0)
	assert_almost_eq(mix.get_scroll(), teto.scroll, EPS)
	var mix2 := _curva.avaliar(-1.0, 1e9)
	assert_almost_eq(mix2.get_scroll(), teto.scroll, EPS)


func test_progresso_e_o_maior_dos_dois_gatilhos() -> void:
	var meio_pontos := _curva.pontos_plato / 2.0
	var meio_tempo := _curva.segundos_plato / 2.0
	var so_pontos := _curva.progresso(meio_pontos, 0.0)
	var so_tempo := _curva.progresso(0.0, meio_tempo)
	assert_almost_eq(so_pontos, 0.5, EPS, "so pontos")
	assert_almost_eq(so_tempo, 0.5, EPS, "so tempo")
	# Ambos: o maior vence (pontos 1/4 do plato, tempo 3/4 do plato e o inverso).
	var tempo_maior := _curva.progresso(_curva.pontos_plato * 0.25, _curva.segundos_plato * 0.75)
	var pontos_maior := _curva.progresso(_curva.pontos_plato * 0.75, _curva.segundos_plato * 0.25)
	assert_almost_eq(tempo_maior, 0.75, EPS, "tempo maior")
	assert_almost_eq(pontos_maior, 0.75, EPS, "pontos maior")
	# O snapshot acompanha o maior: so tempo = mesmo que so pontos no mesmo progresso.
	var a := _curva.avaliar(meio_pontos, 0.0)
	var b := _curva.avaliar(0.0, meio_tempo)
	assert_almost_eq(a.get_scroll(), b.get_scroll(), EPS)
	assert_eq(a.get_k(), b.get_k())


func test_plato_devolve_valores_do_teto_e_permanece_constante() -> void:
	var teto := _curva.estagios.back() as DifficultyStage
	for p in [1.0, 1.5, 100.0]:
		var s := _curva.avaliar(p * _curva.pontos_plato, 0.0)
		assert_almost_eq(s.get_scroll(), teto.scroll, EPS, "scroll p=%s" % p)
		assert_almost_eq(s.get_speed_moveis(), teto.speed_moveis, EPS, "speed p=%s" % p)
		assert_eq(s.get_k(), teto.k, "k p=%s" % p)
		assert_almost_eq(
			s.get_proporcao_estaticas(), teto.proporcao_estaticas, EPS, "proporcao p=%s" % p
		)


func test_k_e_inteiro_floor_e_no_minimo_3() -> void:
	for i in range(0, PASSOS + 1):
		var s := _no_progresso(float(i) / float(PASSOS))
		assert_typeof(s.get_k(), TYPE_INT)
		assert_gte(s.get_k(), 3)
	# Interpolado 3.99 -> 3 (floor, nao arredondamento), em curva propria de 2 estagios.
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.k = 3
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.k = 4
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	assert_eq(curva.avaliar(99.0, 0.0).get_k(), 3, "3.99 -> 3")
	assert_eq(curva.avaliar(100.0, 0.0).get_k(), 4, "teto 4")
	# Na curva de producao, perto do fim do 1o trecho em que o K sobe o interpolado fica abaixo do proximo inteiro.
	var sobe := 1
	while _curva.estagios[sobe].k == _curva.estagios[sobe - 1].k:
		sobe += 1
	var antes: float = _curva.estagios[sobe - 1].progresso_inicio
	var perto := _no_progresso(lerpf(antes, _curva.estagios[sobe].progresso_inicio, 0.97))
	assert_eq(perto.get_k(), _curva.estagios[sobe - 1].k)


func test_estagio_0_sem_mecanicas_e_nomes_conhecidos_pelo_registro() -> void:
	var e0: DifficultyStage = _curva.estagios[0]
	assert_eq(e0.mecanicas.size(), 0, "estagio 0 sem mecanicas")
	assert_almost_eq(e0.largura_plataforma, 120.0, EPS, "estagio 0 com largura 120 (2x da resolucao 360x640)")
	for i in range(_curva.estagios.size()):
		var e: DifficultyStage = _curva.estagios[i]
		var snap := DifficultySnapshot.new(e.scroll, e.speed_moveis, e.k, e.proporcao_estaticas, e.mecanicas)
		# resolver so devolve modificador para nome conhecido: menos que mecanicas = typo no .tres
		assert_eq(
			PlatformModifiers.resolver(snap).size(), e.mecanicas.size(), "mecanica desconhecida no estagio %d" % i
		)


func test_larguras_nao_crescentes_e_progresso_estritamente_crescente() -> void:
	assert_eq(_curva.estagios[0].progresso_inicio, 0.0, "primeiro estagio em 0.0")
	for i in range(1, _curva.estagios.size()):
		var anterior: DifficultyStage = _curva.estagios[i - 1]
		var atual: DifficultyStage = _curva.estagios[i]
		assert_gt(
			atual.progresso_inicio,
			anterior.progresso_inicio,
			"progresso_inicio estritamente crescente no estagio %d" % i
		)
		assert_lte(atual.largura_plataforma, anterior.largura_plataforma, "largura nao cresce no estagio %d" % i)


func test_indice_estagio_da_curva_de_producao_com_fronteira_e_saturacao() -> void:
	# C215: fronteira 0.35 (curva_dificuldade.tres) separa < de <=; fora de [0,1] satura.
	assert_eq(_curva.indice_estagio(0.0), 0, "0.0")
	assert_eq(_curva.indice_estagio(0.34), 6, "0.34")
	assert_eq(_curva.indice_estagio(0.35), 7, "0.35 (fronteira)")
	assert_eq(_curva.indice_estagio(0.7), 8, "0.7")
	assert_eq(_curva.indice_estagio(1.0), 9, "1.0")
	assert_eq(_curva.indice_estagio(-0.5), 0, "-0.5 satura em 0")
	assert_eq(_curva.indice_estagio(1.5), 9, "1.5 satura em 9")


func test_indice_estagio_sem_estagios_e_zero() -> void:
	assert_eq(DifficultyCurve.new().indice_estagio(0.9), 0, "curva vazia")


func _curva_duas_larguras() -> DifficultyCurve:
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.largura_plataforma = 56.0
	a.atraso_desmoronar = 1.0
	a.mecanicas = [&"plataformas_menores"]
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.largura_plataforma = 50.0
	b.atraso_desmoronar = 0.8
	b.mecanicas = [&"plataformas_que_caem"]
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	return curva


func test_estagio_sem_campos_novos_devolve_largura_120_e_atraso_1() -> void:
	assert_almost_eq(DifficultyStage.new().largura_plataforma, 120.0, EPS, "default do estagio")
	assert_almost_eq(DifficultyStage.new().atraso_desmoronar, 1.0, EPS, "default do estagio")
	var curva := DifficultyCurve.new()
	curva.estagios = [DifficultyStage.new()]
	var s := curva.avaliar(0.0, 0.0)
	assert_almost_eq(s.get_largura_plataforma(), 120.0, EPS)
	assert_almost_eq(s.get_atraso_desmoronar(), 1.0, EPS)


func test_interpolacao_no_meio_de_estagios_com_largura_e_atraso_e_media() -> void:
	var curva := _curva_duas_larguras()
	var s := curva.avaliar(50.0, 0.0)
	assert_almost_eq(s.get_largura_plataforma(), 53.0, EPS, "largura no meio = media de 56 e 50")
	assert_almost_eq(s.get_atraso_desmoronar(), 0.9, EPS, "atraso no meio = media de 1,0 e 0,8")
	assert_eq(s.get_mecanicas().size(), 1, "mecanicas vem so do estagio atual")
	assert_eq(s.get_mecanicas()[0], &"plataformas_menores")


func test_teto_devolve_largura_e_atraso_do_ultimo_estagio() -> void:
	var curva := _curva_duas_larguras()
	var s := curva.avaliar(1e9, 0.0)
	assert_almost_eq(s.get_largura_plataforma(), 50.0, EPS)
	assert_almost_eq(s.get_atraso_desmoronar(), 0.8, EPS)


func test_curva_sem_estagios_devolve_largura_120_e_atraso_1() -> void:
	var s := DifficultyCurve.new().avaliar(5.0, 5.0)
	assert_almost_eq(s.get_largura_plataforma(), 120.0, EPS)
	assert_almost_eq(s.get_atraso_desmoronar(), 1.0, EPS)


func test_snapshot_sem_argumentos_devolve_largura_120_e_atraso_1() -> void:
	var s := DifficultySnapshot.new()
	assert_almost_eq(s.get_largura_plataforma(), 120.0, EPS)
	assert_almost_eq(s.get_atraso_desmoronar(), 1.0, EPS)
	# Posicional ate o 4o parametro continua valido; os campos novos caem no default.
	var posicional := DifficultySnapshot.new(30.0, 90.0, 4, 0.5)
	assert_almost_eq(posicional.get_scroll(), 30.0, EPS)
	assert_almost_eq(posicional.get_proporcao_estaticas(), 0.5, EPS)
	assert_almost_eq(posicional.get_largura_plataforma(), 120.0, EPS)
	assert_almost_eq(posicional.get_atraso_desmoronar(), 1.0, EPS)


func test_snapshot_aceita_largura_e_atraso_como_ultimos_parametros() -> void:
	var s := DifficultySnapshot.new(20.0, 60.0, 3, 0.3, [&"plataformas_menores"], 44.0, 0.8)
	assert_almost_eq(s.get_largura_plataforma(), 44.0, EPS)
	assert_almost_eq(s.get_atraso_desmoronar(), 0.8, EPS)
	assert_eq(s.get_mecanicas()[0], &"plataformas_menores")


func _curva_duas_cicladoras() -> DifficultyCurve:
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.proporcao_cicladoras = 0.0
	a.periodo_ciclo = 3.0
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.proporcao_cicladoras = 0.4
	b.periodo_ciclo = 5.0
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	return curva


func test_estagio_sem_campos_do_ciclo_devolve_proporcao_0_e_periodo_3() -> void:
	assert_almost_eq(DifficultyStage.new().proporcao_cicladoras, 0.0, EPS, "default do estagio")
	assert_almost_eq(DifficultyStage.new().periodo_ciclo, 3.0, EPS, "default do estagio")
	var curva := DifficultyCurve.new()
	curva.estagios = [DifficultyStage.new()]
	var s := curva.avaliar(0.0, 0.0)
	assert_almost_eq(s.get_proporcao_cicladoras(), 0.0, EPS, "proporcao sem campo = 0.0")
	assert_almost_eq(s.get_periodo_ciclo(), 3.0, EPS, "periodo sem campo = 3.0")


func test_snapshot_novo_devolve_proporcao_0_e_periodo_3() -> void:
	var s := DifficultySnapshot.new()
	assert_almost_eq(s.get_proporcao_cicladoras(), 0.0, EPS, "ausencia = 0.0")
	assert_almost_eq(s.get_periodo_ciclo(), 3.0, EPS, "ausencia = 3.0")
	# Posicional ate o 7o parametro continua valido; os campos do ciclo caem no default.
	var posicional := DifficultySnapshot.new(30.0, 90.0, 4, 0.5, [], 50.0, 0.9)
	assert_almost_eq(posicional.get_proporcao_cicladoras(), 0.0, EPS)
	assert_almost_eq(posicional.get_periodo_ciclo(), 3.0, EPS)


func test_interpolacao_do_ciclo_a_meio_de_dois_estagios_e_valor_exato() -> void:
	var curva := _curva_duas_cicladoras()
	var s := curva.avaliar(50.0, 0.0)
	assert_almost_eq(s.get_proporcao_cicladoras(), 0.2, EPS, "proporcao no meio = media de 0.0 e 0.4")
	assert_almost_eq(s.get_periodo_ciclo(), 4.0, EPS, "periodo no meio = media de 3.0 e 5.0")


func test_teto_devolve_proporcao_e_periodo_do_ultimo_estagio() -> void:
	var curva := _curva_duas_cicladoras()
	var s := curva.avaliar(1e9, 0.0)
	assert_almost_eq(s.get_proporcao_cicladoras(), 0.4, EPS, "teto = proporcao do ultimo estagio")
	assert_almost_eq(s.get_periodo_ciclo(), 5.0, EPS, "teto = periodo do ultimo estagio")


func test_mecanica_de_cor_estreia_no_e4_e_chega_a_proporcao_aprovada_no_teto() -> void:
	# C259: E0..E3 sem o ciclo (proporcao 0 e sem o nome); estreia no E4 (0.1); teto com proporcao 0.3 (Q1) e periodo 3.0.
	var nome := PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR
	for i in range(4):
		var e: DifficultyStage = _curva.estagios[i]
		assert_almost_eq(e.proporcao_cicladoras, 0.0, EPS, "estagio %d sem ciclo" % i)
		assert_false(e.mecanicas.has(nome), "estagio %d sem o nome da mecanica" % i)
	for i in range(4, _curva.estagios.size()):
		assert_true(_curva.estagios[i].mecanicas.has(nome), "E%d com o nome da mecanica" % i)
	assert_almost_eq(_curva.estagios[4].proporcao_cicladoras, 0.1, EPS, "E4 proporcao de estreia")
	var teto: DifficultyStage = _curva.estagios.back()
	assert_almost_eq(teto.proporcao_cicladoras, 0.3, EPS, "teto proporcao aprovada (Q1)")
	assert_almost_eq(teto.periodo_ciclo, 3.0, EPS, "teto periodo do ciclo")


func test_nomes_de_mecanica_do_tres_sao_todos_conhecidos_pelo_registro() -> void:
	# C260: cada nome do .tres resolve no registro; o nome de cor entra no E3 e nenhum outro aparece fora do registro.
	for i in range(_curva.estagios.size()):
		var e: DifficultyStage = _curva.estagios[i]
		var snap := DifficultySnapshot.new(e.scroll, e.speed_moveis, e.k, e.proporcao_estaticas, e.mecanicas)
		assert_eq(
			PlatformModifiers.resolver(snap).size(), e.mecanicas.size(), "nome desconhecido no estagio %d" % i
		)
	var nomes_no_teto: Array[StringName] = (_curva.estagios.back() as DifficultyStage).mecanicas
	assert_true(nomes_no_teto.has(PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR), "teto resolve o nome de cor")


func test_estagio_sem_campos_de_movimento_devolve_padroes() -> void:
	# C265: estagio sem os campos novos -> padroes (amplitude/proporcoes/variacao 0,0; periodo 2,5), nao 0 nem null.
	var curva := DifficultyCurve.new()
	curva.estagios = [DifficultyStage.new()]
	var s := curva.avaliar(0.0, 0.0)
	assert_almost_eq(s.get_amplitude_movimento(), 0.0, EPS, "amplitude sem campo = 0.0")
	assert_almost_eq(s.get_periodo_movimento(), 2.5, EPS, "periodo sem campo = 2.5")
	assert_almost_eq(s.get_proporcao_oscilantes(), 0.0, EPS, "proporcao oscilantes sem campo = 0.0")
	assert_almost_eq(s.get_proporcao_vai_e_vem(), 0.0, EPS, "proporcao vai-e-vem sem campo = 0.0")
	assert_almost_eq(s.get_variacao_speed_linha(), 0.0, EPS, "variacao de speed sem campo = 0.0")


func _curva_dois_movimentos() -> DifficultyCurve:
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.amplitude_movimento = 0.0
	a.periodo_movimento = 2.0
	a.proporcao_oscilantes = 0.2
	a.proporcao_vai_e_vem = 0.0
	a.variacao_speed_linha = 0.0
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.amplitude_movimento = 8.0
	b.periodo_movimento = 3.0
	b.proporcao_oscilantes = 0.6
	b.proporcao_vai_e_vem = 0.5
	b.variacao_speed_linha = 0.2
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	return curva


func test_interpolacao_do_movimento_a_meio_e_media_exata() -> void:
	# C266: amplitude 0 e 8 a meio = 4.0 exato; demais campos tambem na media.
	var curva := _curva_dois_movimentos()
	var s := curva.avaliar(50.0, 0.0)
	assert_almost_eq(s.get_amplitude_movimento(), 4.0, EPS, "amplitude no meio = media de 0 e 8")
	assert_almost_eq(s.get_periodo_movimento(), 2.5, EPS, "periodo no meio = media de 2.0 e 3.0")
	assert_almost_eq(s.get_proporcao_oscilantes(), 0.4, EPS, "oscilantes no meio = media de 0.2 e 0.6")
	assert_almost_eq(s.get_proporcao_vai_e_vem(), 0.25, EPS, "vai-e-vem no meio = media de 0.0 e 0.5")
	assert_almost_eq(s.get_variacao_speed_linha(), 0.1, EPS, "variacao no meio = media de 0.0 e 0.2")


func test_teto_devolve_parametros_de_movimento_do_ultimo_estagio() -> void:
	var s := _curva_dois_movimentos().avaliar(1e9, 0.0)
	assert_almost_eq(s.get_amplitude_movimento(), 8.0, EPS, "teto = amplitude do ultimo estagio")
	assert_almost_eq(s.get_periodo_movimento(), 3.0, EPS, "teto = periodo do ultimo estagio")
	assert_almost_eq(s.get_proporcao_oscilantes(), 0.6, EPS, "teto = oscilantes do ultimo estagio")
	assert_almost_eq(s.get_proporcao_vai_e_vem(), 0.5, EPS, "teto = vai-e-vem do ultimo estagio")
	assert_almost_eq(s.get_variacao_speed_linha(), 0.2, EPS, "teto = variacao do ultimo estagio")


func test_snapshot_sem_argumentos_devolve_padroes_de_movimento() -> void:
	# C266: os campos novos no fim do _init nao deslocam os argumentos posicionais antigos.
	var s := DifficultySnapshot.new()
	assert_almost_eq(s.get_amplitude_movimento(), 0.0, EPS, "amplitude sem argumentos = 0.0")
	assert_almost_eq(s.get_periodo_movimento(), 2.5, EPS, "periodo sem argumentos = 2.5")
	assert_almost_eq(s.get_proporcao_oscilantes(), 0.0, EPS, "oscilantes sem argumentos = 0.0")
	assert_almost_eq(s.get_proporcao_vai_e_vem(), 0.0, EPS, "vai-e-vem sem argumentos = 0.0")
	assert_almost_eq(s.get_variacao_speed_linha(), 0.0, EPS, "variacao sem argumentos = 0.0")
	var posicional := DifficultySnapshot.new(30.0, 90.0, 4, 0.5, [], 50.0, 0.9, 0.2, 3.0)
	assert_almost_eq(posicional.get_periodo_ciclo(), 3.0, EPS, "9 posicionais: periodo do ciclo preservado")
	assert_almost_eq(posicional.get_amplitude_movimento(), 0.0, EPS, "9 posicionais: amplitude no padrao")


func test_nomes_de_movimento_entram_nos_estagios_aprovados_e_nenhum_desconhecido() -> void:
	# C288: speed por linha entra no E1, seno no E3, vai-e-vem no E5; os nomes novos resolvem no registro.
	var todos: Array[DifficultyStage] = _curva.estagios
	assert_true(todos[1].mecanicas.has(PlatformModifiers.SPEED_POR_LINHA), "E1 com speed_por_linha")
	assert_true(todos[3].mecanicas.has(PlatformModifiers.MOVIMENTO_SENO), "E3 com movimento_seno")
	assert_true(todos[5].mecanicas.has(PlatformModifiers.MOVIMENTO_VAI_E_VEM), "E5 com movimento_vai_e_vem")
	assert_false(todos[0].mecanicas.has(PlatformModifiers.SPEED_POR_LINHA), "speed ainda nao no E0")
	assert_false(todos[2].mecanicas.has(PlatformModifiers.MOVIMENTO_SENO), "seno ainda nao no E2")
	assert_false(todos[4].mecanicas.has(PlatformModifiers.MOVIMENTO_VAI_E_VEM), "vai-e-vem ainda nao no E4")
	for i in range(_curva.estagios.size()):
		var e: DifficultyStage = _curva.estagios[i]
		var snap := DifficultySnapshot.new(e.scroll, e.speed_moveis, e.k, e.proporcao_estaticas, e.mecanicas)
		assert_eq(
			PlatformModifiers.resolver(snap).size(), e.mecanicas.size(), "nome desconhecido no estagio %d" % i
		)


func test_pico_do_seno_fica_abaixo_do_limite_da_speed_em_todo_estagio_com_seno() -> void:
	# O seno nao tem clamp no codigo: a ausencia de inversao e travada pelos dados do .tres.
	var com_seno := 0
	for i in range(_curva.estagios.size()):
		var e: DifficultyStage = _curva.estagios[i]
		if not e.mecanicas.has(PlatformModifiers.MOVIMENTO_SENO):
			continue
		com_seno += 1
		var pico: float = e.amplitude_movimento * TAU / e.periodo_movimento
		var limite: float = PlatformPingPongMotion.LIMITE_FRACAO_SPEED * e.speed_moveis * (1.0 - e.variacao_speed_linha)
		assert_lt(pico, limite, "estagio %d: pico do seno %.2f px/s deve ficar abaixo do limite %.2f px/s" % [i, pico, limite])
	assert_gt(com_seno, 0, "ao menos 1 estagio liga o seno")


func test_estagios_de_movimento_com_valores_aprovados_e_antigos_intactos() -> void:
	# C289: campos de movimento = padrao onde a mecanica nao entra; entrada com os valores aprovados (G1, Q3-Q5);
	# intensidade e ordem de mecanicas dos 4 estagios antigos preservadas nos ancoras de bioma (E0, E7, E8, E9).
	var e0: DifficultyStage = _curva.estagios[0]
	var e1: DifficultyStage = _curva.estagios[7]
	var e2: DifficultyStage = _curva.estagios[8]
	var e3: DifficultyStage = _curva.estagios[9]
	var estreia_speed: DifficultyStage = _curva.estagios[1]
	var estreia_seno: DifficultyStage = _curva.estagios[3]
	# E0 sem nenhum campo de movimento (padrao).
	assert_almost_eq(e0.amplitude_movimento, 0.0, EPS, "E0 amplitude padrao")
	assert_almost_eq(e0.periodo_movimento, 2.5, EPS, "E0 periodo padrao")
	assert_almost_eq(e0.proporcao_oscilantes, 0.0, EPS, "E0 oscilantes padrao")
	assert_almost_eq(e0.proporcao_vai_e_vem, 0.0, EPS, "E0 vai-e-vem padrao")
	assert_almost_eq(e0.variacao_speed_linha, 0.0, EPS, "E0 variacao padrao")
	# A estreia do speed por linha (0,15) traz seno e vai-e-vem no padrao.
	assert_almost_eq(estreia_speed.variacao_speed_linha, 0.15, EPS, "estreia do speed: variacao 0.15 (G1)")
	assert_almost_eq(estreia_speed.amplitude_movimento, 0.0, EPS, "estreia do speed: amplitude padrao")
	assert_almost_eq(estreia_speed.periodo_movimento, 2.5, EPS, "estreia do speed: periodo padrao")
	assert_almost_eq(estreia_speed.proporcao_oscilantes, 0.0, EPS, "estreia do speed: oscilantes padrao")
	assert_almost_eq(estreia_speed.proporcao_vai_e_vem, 0.0, EPS, "estreia do speed: vai-e-vem padrao")
	# A estreia do seno vem com a amplitude antiga e dose menor, ainda sem vai-e-vem.
	assert_almost_eq(estreia_seno.amplitude_movimento, 12.0, EPS, "estreia do seno: amplitude 12")
	assert_almost_eq(estreia_seno.periodo_movimento, 2.5, EPS, "estreia do seno: periodo 2,5")
	assert_almost_eq(estreia_seno.proporcao_oscilantes, 0.2, EPS, "estreia do seno: oscilantes 0,2")
	assert_almost_eq(estreia_seno.proporcao_vai_e_vem, 0.0, EPS, "estreia do seno: sem vai-e-vem")
	# Bioma 2 (E8): dose antiga do seno (0,4).
	assert_almost_eq(e2.amplitude_movimento, 12.0, EPS, "E8 amplitude 12 (G1, 2x)")
	assert_almost_eq(e2.periodo_movimento, 2.5, EPS, "E8 periodo 2,5 (G1)")
	assert_almost_eq(e2.proporcao_oscilantes, 0.4, EPS, "E8 oscilantes 0,4 (G1)")
	assert_almost_eq(e2.variacao_speed_linha, 0.15, EPS, "E8 repete a variacao")
	assert_almost_eq(e2.proporcao_vai_e_vem, 0.3977272727272727, EPS, "E8 vai-e-vem a caminho do teto (0,5)")
	# Teto (E9): vai-e-vem (8 px, 2,5 s, 0,5; vai-e-vem 0,5); seno e speed por linha repetidos.
	assert_almost_eq(e3.amplitude_movimento, 16.0, EPS, "E9 amplitude 16 (G1, 2x)")
	assert_almost_eq(e3.periodo_movimento, 2.5, EPS, "E9 periodo 2,5 (G1)")
	assert_almost_eq(e3.proporcao_oscilantes, 0.5, EPS, "E9 oscilantes 0,5 (G1)")
	assert_almost_eq(e3.proporcao_vai_e_vem, 0.5, EPS, "E9 vai-e-vem 0,5 (G1)")
	assert_almost_eq(e3.variacao_speed_linha, 0.15, EPS, "E9 repete a variacao")
	# Valores antigos dos 4 estagios intactos.
	assert_almost_eq(e0.scroll, 40.0, EPS, "E0 scroll 2x")
	assert_almost_eq(e1.scroll, 52.0, EPS, "E1 scroll 2x")
	assert_almost_eq(e2.scroll, 66.0, EPS, "E2 scroll 2x")
	assert_almost_eq(e3.scroll, 80.0, EPS, "E3 scroll 2x")
	assert_almost_eq(e0.speed_moveis, 120.0, EPS, "E0 speed 2x")
	assert_almost_eq(e1.speed_moveis, 144.0, EPS, "E1 speed 2x")
	assert_almost_eq(e2.speed_moveis, 172.0, EPS, "E2 speed 2x")
	assert_almost_eq(e3.speed_moveis, 200.0, EPS, "E3 speed 2x")
	assert_eq(e0.k, 3, "E0 k antigo")
	assert_eq(e1.k, 4, "E1 k antigo")
	assert_eq(e2.k, 5, "E2 k antigo")
	assert_eq(e3.k, 6, "E3 k antigo")
	assert_almost_eq(e0.largura_plataforma, 120.0, EPS, "E0 largura 2x")
	assert_almost_eq(e1.largura_plataforma, 112.0, EPS, "E1 largura 2x")
	assert_almost_eq(e2.largura_plataforma, 100.0, EPS, "E2 largura 2x")
	assert_almost_eq(e3.largura_plataforma, 88.0, EPS, "E3 largura 2x")
	assert_almost_eq(e3.proporcao_cicladoras, 0.3, EPS, "E3 proporcao do ciclo antiga")
	assert_almost_eq(e3.periodo_ciclo, 3.0, EPS, "E3 periodo do ciclo antigo")
	# Ordem original de mecanicas preservada; os nomes novos so acrescidos no fim.
	assert_eq(e1.mecanicas[0], &"plataformas_menores", "E1 ordem antiga")
	assert_eq(e2.mecanicas[0], &"plataformas_menores", "E2 ordem antiga 1")
	assert_eq(e2.mecanicas[1], &"plataformas_que_caem", "E2 ordem antiga 2")
	assert_eq(e3.mecanicas[0], &"plataformas_menores", "E3 ordem antiga 1")
	assert_eq(e3.mecanicas[1], &"plataformas_que_caem", "E3 ordem antiga 2")
	assert_eq(e3.mecanicas[2], &"plataformas_que_mudam_de_cor", "E3 ordem antiga 3")


func _curva_dois_piscantes() -> DifficultyCurve:
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.proporcao_piscantes = 0.0
	a.duracao_visivel = 2.0
	a.duracao_invisivel = 1.0
	a.aviso_pisca = 0.4
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.proporcao_piscantes = 0.5
	b.duracao_visivel = 4.0
	b.duracao_invisivel = 2.0
	b.aviso_pisca = 0.8
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	return curva


func test_estagio_sem_campos_do_pisca_devolve_proporcao_0_e_defaults() -> void:
	# C295: mecanica inerte por default; curva sem estagios e snapshot sem argumentos idem.
	var stage := DifficultyStage.new()
	assert_almost_eq(stage.proporcao_piscantes, 0.0, EPS, "default do estagio = inerte")
	var curva := DifficultyCurve.new()
	curva.estagios = [stage]
	var s := curva.avaliar(0.0, 0.0)
	assert_almost_eq(s.get_proporcao_piscantes(), 0.0, EPS, "proporcao sem campo = 0.0")
	assert_almost_eq(s.get_duracao_visivel(), DifficultyStage.DURACAO_VISIVEL_PADRAO, EPS, "visivel = padrao")
	assert_almost_eq(s.get_duracao_invisivel(), DifficultyStage.DURACAO_INVISIVEL_PADRAO, EPS, "invisivel = padrao")
	assert_almost_eq(s.get_aviso_pisca(), DifficultyStage.AVISO_PISCA_PADRAO, EPS, "aviso = padrao")
	var vazia := DifficultyCurve.new().avaliar(10.0, 10.0)
	assert_almost_eq(vazia.get_proporcao_piscantes(), 0.0, EPS, "curva sem estagios = inerte")
	assert_almost_eq(vazia.get_duracao_visivel(), DifficultyStage.DURACAO_VISIVEL_PADRAO, EPS, "vazia: visivel")
	var posicional := DifficultySnapshot.new(30.0, 90.0, 4, 0.5, [], 50.0, 0.9, 0.2, 3.0, 8.0, 2.5, 0.5, 0.5, 0.1)
	assert_almost_eq(posicional.get_proporcao_piscantes(), 0.0, EPS, "14 posicionais: pisca inerte")
	assert_almost_eq(posicional.get_variacao_speed_linha(), 0.1, EPS, "14 posicionais: variacao preservada")


func test_interpolacao_da_proporcao_piscantes_a_meio_e_media_exata() -> void:
	var s := _curva_dois_piscantes().avaliar(50.0, 0.0)
	assert_almost_eq(s.get_proporcao_piscantes(), 0.25, EPS, "proporcao no meio = media de 0.0 e 0.5")


func test_interpolacao_da_duracao_visivel_a_meio_e_media_exata() -> void:
	var s := _curva_dois_piscantes().avaliar(50.0, 0.0)
	assert_almost_eq(s.get_duracao_visivel(), 3.0, EPS, "visivel no meio = media de 2.0 e 4.0")


func test_interpolacao_da_duracao_invisivel_a_meio_e_media_exata() -> void:
	var s := _curva_dois_piscantes().avaliar(50.0, 0.0)
	assert_almost_eq(s.get_duracao_invisivel(), 1.5, EPS, "invisivel no meio = media de 1.0 e 2.0")


func test_interpolacao_do_aviso_pisca_a_meio_e_media_exata() -> void:
	var s := _curva_dois_piscantes().avaliar(50.0, 0.0)
	assert_almost_eq(s.get_aviso_pisca(), 0.6, EPS, "aviso no meio = media de 0.4 e 0.8")


func test_teto_devolve_parametros_do_pisca_do_ultimo_estagio() -> void:
	var s := _curva_dois_piscantes().avaliar(1e9, 0.0)
	assert_almost_eq(s.get_proporcao_piscantes(), 0.5, EPS, "teto = proporcao do ultimo estagio")
	assert_almost_eq(s.get_duracao_visivel(), 4.0, EPS, "teto = visivel do ultimo estagio")
	assert_almost_eq(s.get_duracao_invisivel(), 2.0, EPS, "teto = invisivel do ultimo estagio")
	assert_almost_eq(s.get_aviso_pisca(), 0.8, EPS, "teto = aviso do ultimo estagio")


func test_pisca_estreia_no_e6_com_valores_aprovados_no_teto_e_ordem_antiga_intacta() -> void:
	# C297: E0..E5 sem o nome e com proporcao 0; estreia no E6; teto com os valores do G1 (D1/D2), nome novo so no fim.
	var nome := PlatformModifiers.PLATAFORMAS_QUE_PISCAM
	for i in range(6):
		var e: DifficultyStage = _curva.estagios[i]
		assert_almost_eq(e.proporcao_piscantes, 0.0, EPS, "estagio %d sem piscantes" % i)
		assert_false(e.mecanicas.has(nome), "estagio %d sem o nome da mecanica" % i)
	assert_true(_curva.estagios[6].mecanicas.has(nome), "E6 estreia o pisca")
	var e3: DifficultyStage = _curva.estagios[9]
	assert_true(e3.mecanicas.has(nome), "teto com o nome da mecanica")
	assert_eq(e3.mecanicas[e3.mecanicas.size() - 1], nome, "nome novo no fim")
	assert_eq(e3.mecanicas[0], &"plataformas_menores", "E3 ordem antiga 1")
	assert_eq(e3.mecanicas[1], &"plataformas_que_caem", "E3 ordem antiga 2")
	assert_eq(e3.mecanicas[2], &"plataformas_que_mudam_de_cor", "E3 ordem antiga 3")
	assert_almost_eq(e3.proporcao_piscantes, 0.25, EPS, "E3 proporcao aprovada (D2)")
	assert_almost_eq(e3.duracao_visivel, 3.0, EPS, "E3 visivel aprovada (D2)")
	assert_almost_eq(e3.duracao_invisivel, 1.2, EPS, "E3 invisivel aprovada (D2)")
	assert_almost_eq(e3.aviso_pisca, 0.6, EPS, "E3 aviso aprovado (D2)")
	var snap := DifficultySnapshot.new(e3.scroll, e3.speed_moveis, e3.k, e3.proporcao_estaticas, e3.mecanicas)
	assert_eq(PlatformModifiers.resolver(snap).size(), e3.mecanicas.size(), "todo nome do E3 resolve no registro")


func _curva_duas_quedas() -> DifficultyCurve:
	var a := DifficultyStage.new()
	a.progresso_inicio = 0.0
	a.proporcao_que_caem = 0.2
	var b := DifficultyStage.new()
	b.progresso_inicio = 1.0
	b.proporcao_que_caem = 0.8
	var curva := DifficultyCurve.new()
	curva.estagios = [a, b]
	curva.pontos_plato = 100.0
	return curva


# Snapshot com todos os parametros no padrao; so a proporcao_que_caem (ultimo argumento) varia.
func _snapshot_com_queda(valor: float) -> DifficultySnapshot:
	return DifficultySnapshot.new(
		DifficultyStage.SCROLL_PADRAO,
		DifficultyStage.SPEED_PADRAO,
		DifficultyStage.K_PADRAO,
		DifficultyStage.PROPORCAO_PADRAO,
		[],
		DifficultyStage.LARGURA_PLATAFORMA_PADRAO,
		DifficultyStage.ATRASO_DESMORONAR_PADRAO,
		DifficultyStage.PROPORCAO_CICLADORAS_PADRAO,
		DifficultyStage.PERIODO_CICLO_PADRAO,
		DifficultyStage.AMPLITUDE_MOVIMENTO_PADRAO,
		DifficultyStage.PERIODO_MOVIMENTO_PADRAO,
		DifficultyStage.PROPORCAO_OSCILANTES_PADRAO,
		DifficultyStage.PROPORCAO_VAI_E_VEM_PADRAO,
		DifficultyStage.VARIACAO_SPEED_LINHA_PADRAO,
		DifficultyStage.PROPORCAO_PISCANTES_PADRAO,
		DifficultyStage.DURACAO_VISIVEL_PADRAO,
		DifficultyStage.DURACAO_INVISIVEL_PADRAO,
		DifficultyStage.AVISO_PISCA_PADRAO,
		valor
	)


func test_estagio_sem_campo_de_queda_e_curva_vazia_devolvem_proporcao_1() -> void:
	# C522: default do estagio = 1.0 (todas caem, como antes do campo); curva sem estagios tambem.
	assert_almost_eq(DifficultyStage.new().proporcao_que_caem, 1.0, EPS, "default do estagio = 1.0")
	var curva := DifficultyCurve.new()
	curva.estagios = [DifficultyStage.new()]
	assert_almost_eq(curva.avaliar(0.0, 0.0).get_proporcao_que_caem(), 1.0, EPS, "estagio sem campo = 1.0")
	assert_almost_eq(DifficultyCurve.new().avaliar(5.0, 5.0).get_proporcao_que_caem(), 1.0, EPS, "curva vazia = 1.0")


func test_chamada_posicional_antiga_do_snapshot_le_proporcao_que_caem_1() -> void:
	# C522: 18 posicionais antigos (sem o campo novo) continuam validos; o campo cai no padrao 1.0.
	var posicional := DifficultySnapshot.new(
		30.0, 90.0, 4, 0.5, [], 50.0, 0.9, 0.2, 3.0, 8.0, 2.5, 0.5, 0.5, 0.1, 0.25, 4.0, 2.0, 0.6
	)
	assert_almost_eq(posicional.get_proporcao_que_caem(), 1.0, EPS, "posicional antigo: queda no padrao")
	assert_almost_eq(posicional.get_aviso_pisca(), 0.6, EPS, "posicional antigo: aviso preservado")


func test_snapshot_clampa_proporcao_que_caem_em_0_e_1() -> void:
	# C520: fora de [0,1] clampa no construtor: -0.5 le 0.0 e 1.5 le 1.0; dentro do intervalo passa.
	assert_almost_eq(_snapshot_com_queda(-0.5).get_proporcao_que_caem(), 0.0, EPS, "-0.5 le 0.0")
	assert_almost_eq(_snapshot_com_queda(1.5).get_proporcao_que_caem(), 1.0, EPS, "1.5 le 1.0")
	assert_almost_eq(_snapshot_com_queda(0.3).get_proporcao_que_caem(), 0.3, EPS, "0.3 passa inteiro")


func test_interpolacao_da_proporcao_que_caem_a_meio_e_media_exata() -> void:
	# C521: 0.2 e 0.8 a meio de dois estagios = 0.5 exato (valor esperado vem dos estagios).
	var s := _curva_duas_quedas().avaliar(50.0, 0.0)
	assert_almost_eq(s.get_proporcao_que_caem(), 0.5, EPS, "meio = media de 0.2 e 0.8")


func test_teto_devolve_proporcao_que_caem_do_ultimo_estagio() -> void:
	# C521: no teto o snapshot copia o campo do ultimo estagio (0.8), nao o padrao 1.0.
	var s := _curva_duas_quedas().avaliar(1e9, 0.0)
	assert_almost_eq(s.get_proporcao_que_caem(), 0.8, EPS, "teto = proporcao do ultimo estagio")


func test_proporcao_que_caem_de_producao_estreia_em_0_2_no_e2_e_chega_a_0_5_no_e8_e_no_e9() -> void:
	# C537: valor decidido no G1 (dono, 2026-11-19) = 0.5 nos biomas 2 e 3 (E8, E9); a queda estreia em 0.2 no E2 e
	# sobe ate la; E0/E1 sem o campo = padrao 1.0. Os literais sao os valores decididos, nao os lidos do .tres.
	assert_not_null(_curva, "load() do .tres devolve DifficultyCurve")
	assert_eq(_curva.estagios.size(), 10, "10 estagios")
	var e: Array[DifficultyStage] = _curva.estagios
	assert_almost_eq(e[0].proporcao_que_caem, 1.0, EPS, "E0 sem o campo = padrao 1.0")
	assert_almost_eq(e[1].proporcao_que_caem, 1.0, EPS, "E1 sem o campo = padrao 1.0")
	assert_almost_eq(e[2].proporcao_que_caem, 0.2, EPS, "E2 estreia em 0.2")
	assert_almost_eq(e[8].proporcao_que_caem, 0.5, EPS, "E8 = 0.5 (G1)")
	assert_almost_eq(e[9].proporcao_que_caem, 0.5, EPS, "E9 = 0.5 (G1)")
	for i in range(2, e.size()):
		assert_true(e[i].mecanicas.has(&"plataformas_que_caem"), "E%d com plataformas_que_caem" % i)
		if i > 2:
			assert_gte(e[i].proporcao_que_caem, e[i - 1].proporcao_que_caem, "E%d nao diminui a queda" % i)
