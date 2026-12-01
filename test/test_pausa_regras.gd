extends GutTest

# f665 T1: predicados da regra de modo que decidem o overlay de pausa. Sair vale em todo modo (inclusive o Diario);
# Reiniciar vale em todo modo menos o Diario; grava_recorde() segue o que ja era (o predicado que a pausa reutiliza).

const MODOS_ESPERADOS: int = 6


func test_c1139_todo_modo_permite_sair_pela_pausa() -> void:
	var modos: Array[GameMode] = GameModes.lista(true)
	assert_eq(modos.size(), MODOS_ESPERADOS, "C1139: a lista tem os 6 modos (inclui teste e Diario)")
	for modo in modos:
		assert_true(modo.regra.permite_sair_pela_pausa(), "C1139: %s permite Sair pela pausa" % String(modo.id))


func test_c1140_reiniciar_so_nao_vale_no_diario() -> void:
	var modos: Array[GameMode] = GameModes.lista(true)
	assert_eq(modos.size(), MODOS_ESPERADOS, "C1140: a lista tem os 6 modos")
	for modo in modos:
		var esperado: bool = modo.id != GameModes.ID_DIARIO
		assert_eq(
			modo.regra.permite_reiniciar_pela_pausa(), esperado, "C1140: Reiniciar no %s deve ser %s" % [String(modo.id), esperado]
		)
	assert_false(GameModes.diario().regra.permite_reiniciar_pela_pausa(), "C1140: o Diario nao oferece Reiniciar")
	assert_true(GameModes.zen().regra.permite_reiniciar_pela_pausa(), "C1140: o Zen oferece Reiniciar")


func test_c1141_grava_recorde_segue_inalterado_por_modo() -> void:
	var modos: Array[GameMode] = GameModes.lista(true)
	assert_eq(modos.size(), MODOS_ESPERADOS, "C1141: a lista tem os 6 modos")
	for modo in modos:
		var esperado: bool = modo.id != GameModes.ID_ZEN and modo.id != GameModes.ID_DIARIO
		assert_eq(
			modo.regra.grava_recorde(), esperado, "C1141: grava_recorde no %s deve ser %s" % [String(modo.id), esperado]
		)


func test_c1142_diario_oferece_sair_e_nao_reiniciar_no_nivel_da_regra() -> void:
	var regra: GameModeRule = GameModes.diario().regra
	assert_true(regra.permite_sair_pela_pausa(), "C1142: o Diario oferece Sair")
	assert_false(regra.permite_reiniciar_pela_pausa(), "C1142: o Diario nao oferece Reiniciar")
	assert_true(GameModes.classico().regra.permite_reiniciar_pela_pausa(), "C1142: contra-prova: o Classico oferece Reiniciar")
