extends GutTest

# Curvas candidatas medidas, fora da suite principal (rodar com -gdir=res://test/medicao/curvas; uma candidata por vez
# com -ginner_class=TestCandA, TestCandB ou TestCandC). Cada classe TestCand* herda um teste de alcance e troca so a
# curva; a linha "CANDIDATA <id> APROVADA|REPROVADA <motivo>" sai no fim de cada classe e no teste do alcance fisico.

# Linha de base das candidatas: a curva de antes delas, guardada (a producao ja e a C)
const ATUAL := "res://test/medicao/curvas/atual-1.tres"
const CURVA_A := "res://test/medicao/curvas/a-escada.tres"
const CURVA_B := "res://test/medicao/curvas/b-curta.tres"
const CURVA_C := "res://test/medicao/curvas/c-escada-suave.tres"
const ALCANCE := "res://test/test_difficulty_alcance_fisico.gd"
const TOL := 0.0001

const PONTOS_A := [0.0, 10.0, 20.0, 30.0, 40.0, 42.0, 50.0, 60.0, 84.0, 120.0]
const PONTOS_C := [0.0, 8.0, 16.0, 24.0, 32.0, 40.0, 48.0, 52.5, 105.0, 150.0]

const MENORES := [&"plataformas_menores", &"speed_por_linha"]
const CAEM := &"plataformas_que_caem"
const SENO := &"movimento_seno"
const CICLO := &"plataformas_que_mudam_de_cor"
const VAIVEM := &"movimento_vai_e_vem"
const PISCA := &"plataformas_que_piscam"


# Os helpers do alcance fisico sobre uma curva qualquer (nome sem "Test": o GUT nao coleta)
class AlcanceDe:
	extends "res://test/test_difficulty_alcance_fisico.gd"

	var curva: DifficultyCurve

	func _curva() -> DifficultyCurve:
		return curva


func _ler(caminho: String) -> DifficultyCurve:
	return load(caminho) as DifficultyCurve


func _pontos_dos_estagios(curva: DifficultyCurve) -> Array:
	return curva.estagios.map(func(e: DifficultyStage) -> float: return e.progresso_inicio * curva.pontos_plato)


func _conferir_pontos_e_plato(curva: DifficultyCurve, pontos: Array, plato_pontos: float, plato_segundos: float) -> void:
	var lidos: Array = _pontos_dos_estagios(curva)
	assert_eq(lidos.size(), pontos.size(), "%s: numero de estagios" % curva.identificador)
	for i in mini(lidos.size(), pontos.size()):
		assert_almost_eq(float(lidos[i]), float(pontos[i]), TOL, "%s: ponto do estagio %d" % [curva.identificador, i])
	assert_eq(curva.pontos_plato, plato_pontos, "%s: pontos_plato" % curva.identificador)
	assert_eq(curva.segundos_plato, plato_segundos, "%s: segundos_plato" % curva.identificador)


# `novas[i]` = mecanicas que estreiam no estagio i; cada estagio tem as dele e as anteriores
func _conferir_mecanicas_acumuladas(curva: DifficultyCurve, novas: Array) -> void:
	var acumuladas: Array = []
	for i in mini(curva.estagios.size(), novas.size()):
		acumuladas.append_array(novas[i])
		var esperadas: Array = acumuladas.duplicate()
		var lidas: Array = Array(curva.estagios[i].mecanicas).duplicate()
		esperadas.sort()
		lidas.sort()
		assert_eq(lidas, esperadas, "%s: mecanicas do estagio %d" % [curva.identificador, i])


func test_c5356_a_escada_1_tem_10_estagios_com_as_mecanicas_acumuladas_e_plato_120_180() -> void:
	var curva := _ler(CURVA_A)
	assert_eq(curva.identificador, "a-escada-1")
	_conferir_pontos_e_plato(curva, PONTOS_A, 120.0, 180.0)
	_conferir_mecanicas_acumuladas(curva, [[], MENORES, [CAEM], [SENO], [CICLO], [], [VAIVEM], [PISCA], [], []])


func _exportadas(recurso: Resource) -> Array:
	var nomes: Array = []
	for p in recurso.get_property_list():
		var uso: int = p["usage"]
		if uso & PROPERTY_USAGE_SCRIPT_VARIABLE and uso & PROPERTY_USAGE_STORAGE:
			nomes.append(p["name"])
	return nomes


func test_c5357_b_curta_1_e_igual_a_atual_exceto_platos_e_identificador() -> void:
	var atual := _ler(ATUAL)
	var curta := _ler(CURVA_B)
	assert_eq(curta.identificador, "b-curta-1")
	assert_eq(curta.pontos_plato, 70.0)
	assert_eq(curta.segundos_plato, 105.0)
	var da_curva: Array = _exportadas(atual)
	da_curva.sort()
	assert_eq(da_curva, ["estagios", "identificador", "pontos_plato", "segundos_plato"], "nenhum campo de curva fica fora")
	assert_eq(curta.estagios.size(), atual.estagios.size(), "mesmo numero de estagios")
	var campos: Array = _exportadas(atual.estagios[0])
	assert_true(campos.has("bioma") and campos.has("pesos_power_ups"), "a lista de campos exportados foi lida")
	for i in mini(curta.estagios.size(), atual.estagios.size()):
		for campo in campos:
			assert_eq(curta.estagios[i].get(campo), atual.estagios[i].get(campo), "estagio %d: %s" % [i, campo])


func test_c5358_c_escada_suave_1_tem_os_10_pontos_de_estagio_e_plato_150_225() -> void:
	var curva := _ler(CURVA_C)
	assert_eq(curva.identificador, "c-escada-suave-1")
	_conferir_pontos_e_plato(curva, PONTOS_C, 150.0, 225.0)
	_conferir_mecanicas_acumuladas(curva, [[], MENORES, [CAEM], [SENO], [CICLO], [VAIVEM], [PISCA], [], [], []])


func _conferir_intensidade(curva: DifficultyCurve, pontos: Array, fator: float) -> void:
	var atual := _ler(ATUAL)
	for p: float in pontos:
		var lida: DifficultySnapshot = curva.avaliar(p, 0.0)
		var hoje: DifficultySnapshot = atual.avaliar(p * fator, 0.0)
		var rotulo: String = "%s em %.1f pontos" % [curva.identificador, p]
		assert_almost_eq(lida.get_scroll(), hoje.get_scroll(), TOL, "%s: scroll" % rotulo)
		assert_almost_eq(lida.get_speed_moveis(), hoje.get_speed_moveis(), TOL, "%s: speed" % rotulo)
		assert_almost_eq(lida.get_largura_plataforma(), hoje.get_largura_plataforma(), TOL, "%s: largura" % rotulo)
		assert_eq(lida.get_k(), hoje.get_k(), "%s: k" % rotulo)
		assert_almost_eq(
			lida.get_proporcao_estaticas(), hoje.get_proporcao_estaticas(), TOL, "%s: proporcao estatica" % rotulo
		)


func test_c5359_intensidade_de_a_nos_pontos_de_estagio_e_a_da_curva_atual() -> void:
	_conferir_intensidade(_ler(CURVA_A), PONTOS_A, 1.0)


func test_c5360_intensidade_de_c_em_p_e_a_da_atual_em_p_vezes_120_por_150() -> void:
	_conferir_intensidade(_ler(CURVA_C), PONTOS_C, 120.0 / 150.0)


func _doses(snap: DifficultySnapshot) -> Dictionary:
	return {
		CAEM: snap.get_proporcao_que_caem(),
		SENO: snap.get_proporcao_oscilantes(),
		CICLO: snap.get_proporcao_cicladoras(),
		VAIVEM: snap.get_proporcao_vai_e_vem(),
		PISCA: snap.get_proporcao_piscantes(),
	}


# `linhas` = [mecanica, ponto, dose esperada]
func _conferir_doses(curva: DifficultyCurve, linhas: Array) -> void:
	for linha in linhas:
		var snap: DifficultySnapshot = curva.avaliar(linha[1], 0.0)
		var rotulo: String = "%s: %s em %.1f pontos" % [curva.identificador, linha[0], linha[1]]
		assert_true(snap.get_mecanicas().has(linha[0]), "%s: mecanica ligada" % rotulo)
		assert_almost_eq(float(_doses(snap)[linha[0]]), float(linha[2]), TOL, rotulo)


func test_c5361_dose_de_a_e_c_estreia_na_tabela_e_sobe_linear_ate_o_valor_de_hoje() -> void:
	_conferir_doses(
		_ler(CURVA_A),
		[
			# estreia
			[CAEM, 20.0, 0.25], [SENO, 30.0, 0.2], [CICLO, 40.0, 0.15], [VAIVEM, 50.0, 0.25], [PISCA, 60.0, 0.1],
			# ponto intermediario (72)
			[CAEM, 72.0, 0.453125], [SENO, 72.0, 0.355556], [CICLO, 72.0, 0.21], [VAIVEM, 72.0, 0.328571],
			[PISCA, 72.0, 0.13],
			# valor de hoje
			[CAEM, 84.0, 0.5], [SENO, 84.0, 0.4], [CICLO, 120.0, 0.3], [VAIVEM, 120.0, 0.5], [PISCA, 120.0, 0.25],
		]
	)
	_conferir_doses(
		_ler(CURVA_C),
		[
			[CAEM, 16.0, 0.2], [SENO, 24.0, 0.2], [CICLO, 32.0, 0.1], [VAIVEM, 40.0, 0.25], [PISCA, 48.0, 0.1],
			# ponto intermediario (90)
			[CAEM, 90.0, 0.449438], [SENO, 90.0, 0.362963], [CICLO, 90.0, 0.198305], [VAIVEM, 90.0, 0.363636],
			[PISCA, 90.0, 0.161765],
			[CAEM, 105.0, 0.5], [SENO, 105.0, 0.4], [CICLO, 150.0, 0.3], [VAIVEM, 150.0, 0.5], [PISCA, 150.0, 0.25],
		]
	)


func _bioma_em(curva: DifficultyCurve, pontos: float) -> int:
	return curva.bioma_do_estagio(curva.indice_estagio(curva.progresso(pontos, 0.0)))


# Na C os estagios 42/84/120 nao existem: a troca fica nos pontos de mesma intensidade (52,5 / 105 / 150)
func test_c5362_bioma_troca_aos_42_84_120_em_a_e_nos_equivalentes_52_105_150_em_c() -> void:
	for caso in [[CURVA_A, [42.0, 84.0, 120.0]], [CURVA_C, [52.5, 105.0, 150.0]]]:
		var curva := _ler(caso[0])
		assert_eq(_bioma_em(curva, 0.0), 0, "%s: comeca no bioma 0" % curva.identificador)
		for i in caso[1].size():
			var ponto: float = caso[1][i]
			assert_eq(_bioma_em(curva, ponto - 0.5), i, "%s: antes de %.1f" % [curva.identificador, ponto])
			assert_eq(_bioma_em(curva, ponto), i + 1, "%s: em %.1f" % [curva.identificador, ponto])


# Motivos de reprovacao no alcance fisico (vazio = aprovada): as mesmas condicoes dos testes herdados
func _motivos_do_alcance_fisico(curva: DifficultyCurve) -> Array:
	var alcance: AlcanceDe = autofree(AlcanceDe.new())
	alcance.curva = curva
	var subida: Array = alcance._subida()
	var t_subida: float = float(subida[1]) / alcance._taxa()
	var motivos: Array = []
	for caso in alcance._casos():
		var snap: DifficultySnapshot = caso[1]
		if float(subida[0]) + snap.get_scroll() * t_subida < InitialRows.ESPACAMENTO + alcance.MARGEM_VERTICAL:
			motivos.append("%s: vertical" % caso[0])
		var folgas: Dictionary = alcance._folgas(snap)
		if folgas["t_voo"] <= 0.0 or folgas["folga_a"] < 0.0 or folgas["folga_b"] < 0.0:
			motivos.append("%s: lacuna horizontal" % caso[0])
		motivos.append_array(alcance._violacoes_limite(caso[0], snap))
	return motivos


func _veredito(curva: DifficultyCurve) -> Array:
	var motivos: Array = _motivos_do_alcance_fisico(curva)
	var situacao: String = "APROVADA alcance-fisico" if motivos.is_empty() else "REPROVADA %s" % str(motivos.slice(0, 3))
	gut.p("CANDIDATA %s %s" % [curva.identificador, situacao])
	return motivos


func test_c5363_alcance_fisico_com_2n_casos_e_controle_negativo_reprovado() -> void:
	for caso in [[CURVA_A, 20], [CURVA_B, 8], [CURVA_C, 20]]:
		var curva := _ler(caso[0])
		var alcance: AlcanceDe = autofree(AlcanceDe.new())
		alcance.curva = curva
		assert_eq(alcance._casos().size(), caso[1], "%s: 2 x N casos" % curva.identificador)
		assert_eq(_veredito(curva), [], "%s: alcance fisico" % curva.identificador)
	# Controle: moveis rapidas demais abrem uma lacuna que o pulo nao cobre
	var estagio := DifficultyStage.new()
	estagio.speed_moveis = 2000.0
	var impossivel := DifficultyCurve.new()
	impossivel.identificador = "controle-lacuna-impossivel"
	impossivel.estagios = [estagio]
	var motivos: Array = _veredito(impossivel)
	assert_true(str(motivos).contains("lacuna horizontal"), "a fixture com lacuna impossivel reprova: %s" % str(motivos))


# --- alcance fisico e cor alcancavel por candidata (testes herdados, so a curva muda) ---------------------------------
# GDScript nao tem heranca multipla: cada classe da candidata A traz a curva e o veredito; B e C trocam so o arquivo.


class TestCandAAlcance:
	extends "res://test/test_difficulty_alcance_fisico.gd"

	var _falhas: Array = []

	func _arquivo() -> String:
		return CURVA_A

	func _curva() -> DifficultyCurve:
		return load(_arquivo()) as DifficultyCurve

	func after_each() -> void:
		super.after_each()
		if is_failing():
			_falhas.append(gut.get_current_test_object().name)

	func after_all() -> void:
		var situacao: String = "APROVADA alcance-fisico" if _falhas.is_empty() else "REPROVADA alcance-fisico %s" % str(_falhas)
		gut.p("CANDIDATA %s %s" % [_curva().identificador, situacao])


class TestCandASimulacao:
	extends "res://test/test_cor_alcancavel_simulacao.gd"

	var _falhas: Array = []

	func _arquivo() -> String:
		return CURVA_A

	func _curva() -> DifficultyCurve:
		return load(_arquivo()) as DifficultyCurve

	func after_each() -> void:
		super.after_each()
		if is_failing():
			_falhas.append(gut.get_current_test_object().name)

	func after_all() -> void:
		var situacao: String = "APROVADA cor-simulacao" if _falhas.is_empty() else "REPROVADA cor-simulacao %s" % str(_falhas)
		gut.p("CANDIDATA %s %s" % [_curva().identificador, situacao])


class TestCandACiclo:
	extends "res://test/test_cor_alcancavel_ciclo.gd"

	var _falhas: Array = []

	func _arquivo() -> String:
		return CURVA_A

	func _curva() -> DifficultyCurve:
		return load(_arquivo()) as DifficultyCurve

	func after_each() -> void:
		super.after_each()
		if is_failing():
			_falhas.append(gut.get_current_test_object().name)

	func after_all() -> void:
		var situacao: String = "APROVADA cor-ciclo" if _falhas.is_empty() else "REPROVADA cor-ciclo %s" % str(_falhas)
		gut.p("CANDIDATA %s %s" % [_curva().identificador, situacao])


class TestCandAPisca:
	extends "res://test/test_cor_alcancavel_pisca.gd"

	var _falhas: Array = []

	func _arquivo() -> String:
		return CURVA_A

	func _curva() -> DifficultyCurve:
		return load(_arquivo()) as DifficultyCurve

	func after_each() -> void:
		super.after_each()
		if is_failing():
			_falhas.append(gut.get_current_test_object().name)

	func after_all() -> void:
		var situacao: String = "APROVADA cor-pisca" if _falhas.is_empty() else "REPROVADA cor-pisca %s" % str(_falhas)
		gut.p("CANDIDATA %s %s" % [_curva().identificador, situacao])


class TestCandAPowerUp:
	extends "res://test/test_cor_alcancavel_power_up.gd"

	var _falhas: Array = []

	func _arquivo() -> String:
		return CURVA_A

	func _curva() -> DifficultyCurve:
		return load(_arquivo()) as DifficultyCurve

	func after_each() -> void:
		super.after_each()
		if is_failing():
			_falhas.append(gut.get_current_test_object().name)

	func after_all() -> void:
		var situacao: String = "APROVADA cor-power-up" if _falhas.is_empty() else "REPROVADA cor-power-up %s" % str(_falhas)
		gut.p("CANDIDATA %s %s" % [_curva().identificador, situacao])


class TestCandBAlcance:
	extends TestCandAAlcance

	func _arquivo() -> String:
		return CURVA_B


class TestCandBSimulacao:
	extends TestCandASimulacao

	func _arquivo() -> String:
		return CURVA_B


class TestCandBCiclo:
	extends TestCandACiclo

	func _arquivo() -> String:
		return CURVA_B


class TestCandBPisca:
	extends TestCandAPisca

	func _arquivo() -> String:
		return CURVA_B


class TestCandBPowerUp:
	extends TestCandAPowerUp

	func _arquivo() -> String:
		return CURVA_B


class TestCandCAlcance:
	extends TestCandAAlcance

	func _arquivo() -> String:
		return CURVA_C


class TestCandCSimulacao:
	extends TestCandASimulacao

	func _arquivo() -> String:
		return CURVA_C


class TestCandCCiclo:
	extends TestCandACiclo

	func _arquivo() -> String:
		return CURVA_C


class TestCandCPisca:
	extends TestCandAPisca

	func _arquivo() -> String:
		return CURVA_C


class TestCandCPowerUp:
	extends TestCandAPowerUp

	func _arquivo() -> String:
		return CURVA_C
