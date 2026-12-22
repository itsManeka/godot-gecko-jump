extends GutTest

# PoliticaEnvioRanking (T4 da f670): decisao pura de envio + helper `Global.partida_de_debug`. Cenarios C1191-C1210.
# preload em vez do nome global: roda igual com ou sem o cache de classes do editor.

const PoliticaScript := preload("res://scripts/PoliticaEnvioRanking.gd")

var _sem_derrota_antes: bool
var _progresso_antes: float
var _power_up_antes: String
var _tempo_antes: float
var _dia_antes: int
var _modos_teste_antes: bool
var _moldura_fixa_antes: bool
var _moldura_lenta_antes: bool
var _seed_forcada_antes: bool
var _sem_rolagem_antes: bool


func before_each() -> void:
	_sem_rolagem_antes = Global.sem_rolagem
	_sem_derrota_antes = Global.sem_derrota
	_progresso_antes = Global.progresso_inicial
	_power_up_antes = Global.power_up_inicial
	_tempo_antes = Global.tempo_inicial_s
	_dia_antes = Global.dia_inicial
	_modos_teste_antes = Global.modos_teste_habilitado
	_moldura_fixa_antes = Global.moldura_fixa
	_moldura_lenta_antes = Global.moldura_lenta
	_seed_forcada_antes = Global.seed_forcada
	_zerar_flags()


func after_each() -> void:
	Global.sem_derrota = _sem_derrota_antes
	Global.progresso_inicial = _progresso_antes
	Global.power_up_inicial = _power_up_antes
	Global.tempo_inicial_s = _tempo_antes
	Global.dia_inicial = _dia_antes
	Global.modos_teste_habilitado = _modos_teste_antes
	Global.moldura_fixa = _moldura_fixa_antes
	Global.moldura_lenta = _moldura_lenta_antes
	Global.seed_forcada = _seed_forcada_antes
	Global.sem_rolagem = _sem_rolagem_antes


func _zerar_flags() -> void:
	Global.sem_rolagem = false
	Global.sem_derrota = false
	Global.progresso_inicial = 0.0
	Global.power_up_inicial = ""
	Global.tempo_inicial_s = 0.0
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	Global.modos_teste_habilitado = false
	Global.moldura_fixa = false
	Global.moldura_lenta = false
	Global.seed_forcada = false


# modo, pontos, geral, dia, semana (ordem da assinatura: geral, dia, semana).
func _enviar(modo: StringName, pontos: int, geral: int, dia: int, semana: int) -> bool:
	return PoliticaScript.decide(modo, pontos, geral, dia, semana, false, false)["enviar"]


# As 5 situacoes de recorde de periodo para um modo (geral/semana/dia/nenhum/empate), rotuladas pelo id do cenario.
func _tabela_de_periodo(modo: StringName, rotulo: String) -> void:
	assert_true(_enviar(modo, 10, 5, 5, 5), "%s: pontos > geral -> enviar" % rotulo)
	assert_true(_enviar(modo, 10, 20, 20, 5), "%s: pontos <= geral mas > semana -> enviar" % rotulo)
	assert_true(_enviar(modo, 10, 20, 5, 20), "%s: pontos <= geral e semana mas > dia -> enviar" % rotulo)
	assert_false(_enviar(modo, 10, 20, 20, 20), "%s: pontos <= os tres -> nao enviar" % rotulo)
	assert_false(_enviar(modo, 10, 10, 10, 10), "%s: pontos == os tres (empate) -> nao enviar" % rotulo)


func test_c1191_classico_pontos_maior_que_o_geral_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_CLASSICO, 10, 5, 20, 20, false, false)
	assert_true(r["enviar"], "C1191: pontos 10 > geral 5 envia")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_RECORDE_GERAL, "C1191: motivo recorde_geral")


func test_c1192_classico_so_semana_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_CLASSICO, 10, 20, 20, 5, false, false)
	assert_true(r["enviar"], "C1192: pontos 10 <= geral 20 mas > semana 5 envia")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_RECORDE_SEMANA, "C1192: motivo recorde_semana")


func test_c1193_classico_so_dia_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_CLASSICO, 10, 20, 5, 20, false, false)
	assert_true(r["enviar"], "C1193: pontos 10 <= geral e semana mas > dia 5 envia")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_RECORDE_DIA, "C1193: motivo recorde_dia")


func test_c1194_classico_abaixo_dos_tres_nao_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_CLASSICO, 10, 20, 30, 40, false, false)
	assert_false(r["enviar"], "C1194: pontos 10 abaixo dos tres anteriores nao envia")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_SEM_RECORDE, "C1194: motivo sem_recorde")


func test_c1195_classico_empate_com_os_tres_nao_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_CLASSICO, 10, 10, 10, 10, false, false)
	assert_false(r["enviar"], "C1195: empate com os tres anteriores nao envia (comparacao estrita)")
	assert_false(_enviar(GameModes.ID_CLASSICO, 10, 10, 20, 20), "C1195: empate com o geral (dia e semana acima) nao envia")
	assert_false(_enviar(GameModes.ID_CLASSICO, 10, 20, 20, 10), "C1195: empate com a semana (geral e dia acima) nao envia")
	assert_false(_enviar(GameModes.ID_CLASSICO, 10, 20, 10, 20), "C1195: empate com o dia (geral e semana acima) nao envia")


func test_c1196_puro_tabela_de_recorde_de_periodo() -> void:
	_tabela_de_periodo(GameModes.ID_PURO, "C1196 puro")


func test_c1196_tempo_tabela_de_recorde_de_periodo() -> void:
	_tabela_de_periodo(GameModes.ID_TEMPO, "C1196 tempo")


func test_c1197_zen_nunca_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_ZEN, 9999, 0, 0, 0, false, false)
	assert_false(r["enviar"], "C1197: zen nao envia mesmo com pontos maiores que todos os melhores")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_MODO_NAO_ENVIA, "C1197: motivo modo_nao_envia")


func test_c1198_teste_e_desconhecido_nunca_enviam() -> void:
	assert_false(_enviar(&"teste", 9999, 0, 0, 0), "C1198: modo teste nao envia")
	assert_false(_enviar(&"inexistente", 9999, 0, 0, 0), "C1198: modo desconhecido nao envia")
	assert_false(_enviar(&"", 9999, 0, 0, 0), "C1198: modo vazio nao envia")


func test_c1199_pontos_zero_e_negativo_nunca_enviam() -> void:
	assert_false(_enviar(GameModes.ID_CLASSICO, 0, 0, 0, 0), "C1199: pontos 0 no classico nao envia")
	assert_false(_enviar(GameModes.ID_CLASSICO, -1, 0, 0, 0), "C1199: pontos -1 no classico nao envia")
	assert_false(_enviar(GameModes.ID_CLASSICO, -1, -5, -5, -5), "C1199: pontos -1 > melhores negativos nao envia")
	assert_false(PoliticaScript.decide(GameModes.ID_DIARIO, 0, 0, 0, 0, false, false)["enviar"], "C1199: pontos 0 no diario nao envia")
	assert_false(PoliticaScript.decide(GameModes.ID_DIARIO, -1, 0, 0, 0, false, false)["enviar"], "C1199: pontos -1 no diario nao envia")


func test_c1200_diario_primeira_partida_do_dia_envia_sem_exigir_recorde() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_DIARIO, 1, 500, 500, 500, false, false)
	assert_true(r["enviar"], "C1200: 1a partida do diario envia mesmo abaixo dos melhores")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_DIARIO_PRIMEIRA, "C1200: motivo diario_primeira_do_dia")


func test_c1201_diario_segunda_partida_do_dia_nao_envia() -> void:
	var r: Dictionary = PoliticaScript.decide(GameModes.ID_DIARIO, 999999, 0, 0, 0, false, true)
	assert_false(r["enviar"], "C1201: 2a partida do diario nao envia mesmo com pontos altissimos")
	assert_eq(r["motivo"], PoliticaScript.MOTIVO_DIARIO_JA_ENVIADO, "C1201: motivo diario_ja_enviado_hoje")


func test_c1202_sem_derrota_e_partida_de_debug() -> void:
	Global.sem_derrota = true
	assert_true(Global.partida_de_debug(), "C1202: sem_derrota ligado e partida de debug")


func test_c2245_so_sem_rolagem_e_partida_de_debug() -> void:
	Global.sem_rolagem = true
	assert_true(Global.partida_de_debug(), "C2245: so sem_rolagem ligado ja e partida de debug")


func test_c1203_progresso_inicial_e_partida_de_debug() -> void:
	Global.progresso_inicial = 0.3
	assert_true(Global.partida_de_debug(), "C1203: progresso_inicial > 0 e partida de debug")


func test_c1204_power_up_inicial_e_partida_de_debug() -> void:
	Global.power_up_inicial = "camaleao"
	assert_true(Global.partida_de_debug(), "C1204: power_up_inicial nao vazio e partida de debug")


func test_c1205_tempo_inicial_e_partida_de_debug() -> void:
	Global.tempo_inicial_s = 5.0
	assert_true(Global.partida_de_debug(), "C1205: tempo_inicial_s > 0 e partida de debug")


func test_c1206_dia_inicial_e_partida_de_debug() -> void:
	Global.dia_inicial = 20000
	assert_true(Global.partida_de_debug(), "C1206: dia_inicial diferente de SEM_OVERRIDE e partida de debug")


func test_c1207_modos_teste_e_partida_de_debug() -> void:
	Global.modos_teste_habilitado = true
	assert_true(Global.partida_de_debug(), "C1207: modos_teste_habilitado e partida de debug")


func test_c1208_cada_moldura_e_partida_de_debug() -> void:
	Global.moldura_fixa = true
	assert_true(Global.partida_de_debug(), "C1208: moldura_fixa e partida de debug")
	Global.moldura_fixa = false
	Global.moldura_lenta = true
	assert_true(Global.partida_de_debug(), "C1208: moldura_lenta e partida de debug")


func test_c1209_seed_forcada_e_partida_de_debug() -> void:
	Global.aplicar_seed(42)
	assert_true(Global.seed_forcada, "C1209: aplicar_seed(42) marca seed_forcada")
	assert_true(Global.partida_de_debug(), "C1209: seed forcada e partida de debug")
	Global.aplicar_seed(null)
	assert_false(Global.seed_forcada, "C1209: aplicar_seed(null) desmarca seed_forcada")


func test_c1210_sem_flag_nao_e_debug_e_debug_nunca_envia() -> void:
	assert_false(Global.partida_de_debug(), "C1210: estado padrao de Global nao e partida de debug")
	for modo: StringName in [GameModes.ID_CLASSICO, GameModes.ID_PURO, GameModes.ID_TEMPO, GameModes.ID_DIARIO, GameModes.ID_ZEN]:
		var r: Dictionary = PoliticaScript.decide(modo, 9999, 0, 0, 0, true, false)
		assert_false(r["enviar"], "C1210: partida de debug nunca envia no modo %s" % modo)
