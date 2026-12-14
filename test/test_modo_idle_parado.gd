extends GutTest

# Modo idle parado: decisor puro com trava is_debug, leitura fina da URL e wiring no Global.
# Estado global: after_each devolve Global.idle_parado a false para nao vazar para outros testes.


func before_each() -> void:
	Global.idle_parado = false


func after_each() -> void:
	Global.idle_parado = false


func test_1_em_debug_liga() -> void:
	assert_true(ModoIdleParado.decide("1", true), "debug com 1 liga")


func test_1_em_release_nao_liga() -> void:
	assert_false(ModoIdleParado.decide("1", false), "release ignora ?idleparado=1")


func test_null_nao_liga() -> void:
	assert_false(ModoIdleParado.decide(null, true), "ausente nao liga")


func test_vazio_nao_liga() -> void:
	assert_false(ModoIdleParado.decide("", true), "vazio nao liga")


func test_0_nao_liga() -> void:
	assert_false(ModoIdleParado.decide("0", true), "0 nao liga")


func test_true_nao_liga() -> void:
	assert_false(ModoIdleParado.decide("true", true), "true nao liga")


func test_1_com_espaco_nao_liga() -> void:
	assert_false(ModoIdleParado.decide(" 1", true), "com espaco nao liga")


func test_11_nao_liga() -> void:
	assert_false(ModoIdleParado.decide("11", true), "11 nao liga")


func test_nao_string_nao_liga() -> void:
	assert_false(ModoIdleParado.decide(1, true), "inteiro nao liga")


func test_read_raw_fora_do_web_devolve_null() -> void:
	assert_eq(ModoIdleParado.read_raw() == null, true, "fora do web sem o argumento read_raw nao devolve valor")


func test_global_valor_inicial_e_false() -> void:
	assert_false(Global.idle_parado, "idle_parado nasce false")


func test_global_com_raw_1_em_debug_liga_o_campo_que_a_platform_le() -> void:
	Global.aplicar_modo_idle_parado("1", false)
	assert_false(Global.idle_parado, "release nao liga o Global")
	Global.aplicar_modo_idle_parado("1", true)
	assert_true(Global.idle_parado, "debug com 1 liga o Global")
	Global.aplicar_modo_idle_parado("0", true)
	assert_false(Global.idle_parado, "valor que nao liga desliga o campo")
