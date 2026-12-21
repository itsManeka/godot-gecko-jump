extends GutTest

# Moldura fixa de debug (f469 T4): decisor puro com trava is_debug, leitura fina da URL e wiring no Global.
# Estado global: after_each devolve Global.moldura_fixa a false para nao vazar para outros testes.


func after_each() -> void:
	Global.moldura_fixa = false
	Global.moldura_lenta = false


func test_trava_release_ignora_valor_e_debug_aplica() -> void:
	assert_false(ModoMolduraFixa.decide("fixa", false), "release ignora ?moldura=fixa")
	assert_true(ModoMolduraFixa.decide("fixa", true), "debug com fixa aplica")


func test_invalidos_devolvem_false_em_debug() -> void:
	assert_false(ModoMolduraFixa.decide(null, true), "ausente nao aplica")
	assert_false(ModoMolduraFixa.decide("", true), "vazio nao aplica")
	assert_false(ModoMolduraFixa.decide("1", true), "outro texto nao aplica")
	assert_false(ModoMolduraFixa.decide("FIXA", true), "caixa diferente nao aplica")
	assert_false(ModoMolduraFixa.decide(" fixa", true), "espaco nao aplica")
	assert_false(ModoMolduraFixa.decide(1, true), "nao-String nao aplica")


func test_read_raw_fora_do_web_devolve_null() -> void:
	assert_eq(ModoMolduraFixa.read_raw() == null, true, "sem o argumento read_raw nao le nada")


func test_global_valor_inicial_e_false() -> void:
	assert_false(Global.moldura_fixa, "moldura_fixa nasce false")


func test_global_aplica_moldura_respeitando_a_trava() -> void:
	Global.aplicar_moldura_fixa("fixa", false)
	assert_false(Global.moldura_fixa, "release nao aplica no Global")
	Global.aplicar_moldura_fixa("fixa", true)
	assert_true(Global.moldura_fixa, "debug aplica no Global")


# Pulso lento (f490 T2): decisor proprio, exclusivo do modo fixa, trava de release, wiring no Global e duracoes
# do pulso multiplicadas no LevelUpFrame.

func test_c453_release_ignora_lenta_e_debug_aplica_somente_com_valor_exato() -> void:
	assert_false(ModoMolduraLenta.decide("lenta", false), "release ignora ?moldura=lenta")
	assert_true(ModoMolduraLenta.decide("lenta", true), "debug com lenta aplica")
	assert_false(ModoMolduraLenta.decide(null, true), "ausente nao aplica em debug")
	assert_false(ModoMolduraLenta.decide("", true), "vazio nao aplica em debug")
	assert_false(ModoMolduraLenta.decide("LENTA", true), "caixa diferente nao aplica em debug")
	assert_false(ModoMolduraLenta.decide(1, true), "nao-String nao aplica em debug")


func test_c454_fixa_e_lenta_sao_decisores_exclusivos() -> void:
	assert_false(ModoMolduraFixa.decide("lenta", true), "lenta nao liga o modo fixa")
	assert_false(ModoMolduraLenta.decide("fixa", true), "fixa nao liga o modo lenta")


func test_c454_global_aplica_lenta_respeitando_a_trava() -> void:
	Global.aplicar_moldura_lenta("lenta", false)
	assert_false(Global.moldura_lenta, "release nao aplica no Global")
	Global.aplicar_moldura_lenta("lenta", true)
	assert_true(Global.moldura_lenta, "debug aplica no Global")


func _nova_frame_lenta(lenta: bool) -> LevelUpFrame:
	var f := LevelUpFrame.new()
	add_child_autofree(f)
	f.aplicar_layout(Vector2(360.0, 640.0), Rect2(Vector2.ZERO, Vector2(360.0, 640.0)))
	f.lenta = lenta
	return f


func test_c455_com_lenta_subida_queda_e_intervalo_ficam_mais_lentos() -> void:
	var f := _nova_frame_lenta(true)
	f.pulsar(2)
	f._tween.pause()
	# Subida: no tempo da constante (0,06 s) o pico ainda nao veio; sem lenta o alpha ja estaria em 1
	f._tween.custom_step(LevelUpFrame.SUBIDA_S)
	assert_lt(f.alpha(), 1.0, "subida com lenta nao completa em SUBIDA_S")
	assert_gt(f.alpha(), 0.0, "o pulso real esta em curso")
	# Queda: no tempo do pulso inteiro sem lenta (subida + queda = 0,25 s) o aviso ainda esta aceso
	f._tween.custom_step(LevelUpFrame.QUEDA_S)
	assert_gt(f.alpha(), 0.0, "queda com lenta em curso depois do pulso inteiro sem lenta")
	# Pico segurado: solta e confere que a queda tambem e lenta
	_avancar(f, LevelUpFrame.SUBIDA_S * LevelUpFrame.LENTA_VEZES)
	_tecla(f, KEY_L)
	_avancar(f, LevelUpFrame.QUEDA_S)
	assert_gt(f.alpha(), 0.0, "queda com lenta nao completa em QUEDA_S")
	# Intervalo: passada a queda lenta completa, o 2o pulso ainda nao comecou
	_avancar(f, LevelUpFrame.QUEDA_S * LevelUpFrame.LENTA_VEZES - LevelUpFrame.QUEDA_S + 0.01)
	assert_eq(f.alpha(), 0.0, "queda lenta terminou (alpha 0)")
	assert_true(f.pulsando(), "intervalo com lenta: o 2o pulso ainda nao comecou")


# Aviso lento sem dependencia de tempo (f726 T2): o 1o pico fica segurado ate a tecla L.
const PASSO_S := 0.01
const TETO_S := 20.0


func _tecla(f: LevelUpFrame, codigo: Key) -> void:
	var tecla := InputEventKey.new()
	tecla.keycode = codigo
	tecla.physical_keycode = codigo
	tecla.pressed = true
	f._unhandled_input(tecla)


# Avanca o Tween corrente `segundos` simulados; Tween ja encerrado (pico segurado) nao anda.
func _avancar(f: LevelUpFrame, segundos: float) -> void:
	if f._tween != null and f._tween.is_valid():
		f._tween.pause()
		f._tween.custom_step(segundos)


# Alpha a cada PASSO_S ate o pulso terminar (ou TETO_S).
func _gravar(f: LevelUpFrame) -> Array[float]:
	var amostras: Array[float] = [f.alpha()]
	var t := 0.0
	while f.pulsando() and t < TETO_S:
		_avancar(f, PASSO_S)
		t += PASSO_S
		amostras.append(f.alpha())
	return amostras


# Frame lenta com `n` pulsos pedidos e o 1o pico ja segurado.
func _segurada(n: int = 1) -> LevelUpFrame:
	var f := _nova_frame_lenta(true)
	f.pulsar(n)
	_avancar(f, LevelUpFrame.SUBIDA_S * LevelUpFrame.LENTA_VEZES + PASSO_S)
	return f


func test_c2231_lenta_segura_o_pico_sem_liberacao() -> void:
	var f := _nova_frame_lenta(true)
	f.pulsar(1)
	for i in 20:
		_avancar(f, 1.0)
	assert_gte(f.alpha(), 0.99, "C2231: 20 s sem liberacao seguem no pico")
	assert_true(f.pulsando(), "C2231: segue pulsando")


func test_c2232_tecla_l_solta_o_pico_e_o_pulso_termina() -> void:
	var f := _segurada()
	assert_eq(f.alpha(), 1.0, "C2232: pre-condicao, pico segurado")
	_tecla(f, KEY_L)
	_avancar(f, LevelUpFrame.QUEDA_S * LevelUpFrame.LENTA_VEZES + PASSO_S)
	assert_eq(f.alpha(), 0.0, "C2232: a queda leva o alpha a 0")
	assert_false(f.pulsando(), "C2232: o pulso termina")
	assert_false(f.visible, "C2232: o no fica oculto")


func test_c2233_outra_tecla_nao_solta_o_pico() -> void:
	var f := _segurada()
	_tecla(f, KEY_K)
	_avancar(f, 5.0)
	assert_eq(f.alpha(), 1.0, "C2233: KEY_K nao solta o pico")
	assert_true(f.pulsando(), "C2233: segue pulsando")


func test_c2234_tecla_l_na_subida_nao_solta() -> void:
	var f := _nova_frame_lenta(true)
	f.pulsar(1)
	_avancar(f, 0.1)
	assert_lt(f.alpha(), 1.0, "C2234: pre-condicao, ainda subindo")
	_tecla(f, KEY_L)
	for i in 20:
		_avancar(f, 1.0)
	assert_eq(f.alpha(), 1.0, "C2234: o pico ainda e segurado depois")
	assert_true(f.pulsando(), "C2234: segue pulsando")


func test_c2235_pulsar_2_o_segundo_pico_dura_pico_lenta_s_e_termina_sozinho() -> void:
	var f := _segurada(2)
	_tecla(f, KEY_L)
	var amostras := _gravar(f)
	var apagou := amostras.find(0.0)
	assert_gte(apagou, 0, "C2235: o 1o pico apaga depois da liberacao")
	var no_2o_pico := 0
	for i in range(maxi(apagou, 0), amostras.size()):
		if amostras[i] >= 0.99:
			no_2o_pico += 1
	assert_between(no_2o_pico * PASSO_S, LevelUpFrame.PICO_LENTA_S - 0.05, LevelUpFrame.PICO_LENTA_S + 0.1, "C2235: o 2o pico dura PICO_LENTA_S")
	assert_false(f.pulsando(), "C2235: termina sem 2a tecla")
	assert_eq(f.alpha(), 0.0, "C2235: termina apagado")


func test_c2236_segundo_pulsar_na_mesma_instancia_nao_segura() -> void:
	var f := _segurada()
	_tecla(f, KEY_L)
	_gravar(f)
	assert_false(f.pulsando(), "C2236: pre-condicao, o 1o pulso terminou")
	f.pulsar(1)
	var amostras := _gravar(f)
	assert_gte(amostras.max(), 0.99, "C2236: o 2o pulsar tambem acende")
	assert_false(f.pulsando(), "C2236: termina sem tecla")
	assert_eq(f.alpha(), 0.0, "C2236: termina apagado")


func test_c2237_interromper_com_pico_segurado_e_tecla_l_depois_nao_reacende() -> void:
	var f := _segurada()
	f.interromper()
	assert_eq(f.alpha(), 0.0, "C2237: alpha 0")
	assert_false(f.pulsando(), "C2237: nao pulsa")
	var antes := f._tween
	_tecla(f, KEY_L)
	assert_same(f._tween, antes, "C2237: a tecla nao cria Tween")
	assert_eq(f.alpha(), 0.0, "C2237: a tecla nao reacende")


func test_c2238_sem_lenta_tecla_l_no_meio_nao_muda_o_pulso() -> void:
	var f := _nova_frame_lenta(false)
	f.pulsar(1)
	_avancar(f, 0.1)
	_tecla(f, KEY_L)
	_avancar(f, LevelUpFrame.SUBIDA_S + LevelUpFrame.QUEDA_S - 0.1 + PASSO_S)
	assert_false(f.pulsando(), "C2238: termina em SUBIDA_S + QUEDA_S, sem segurar")
	assert_eq(f.alpha(), 0.0, "C2238: termina apagado")


func test_c2239_com_fixa_tecla_l_nao_apaga() -> void:
	var f := _nova_frame_lenta(false)
	f.fixa = true
	f.pulsar(1)
	_tecla(f, KEY_L)
	_avancar(f, 5.0)
	assert_eq(f.alpha(), 1.0, "C2239: a moldura fixa segue acesa")
	assert_true(f.pulsando(), "C2239: segue pulsando")


func test_c455_sem_lenta_o_pulso_segue_os_valores_do_spec() -> void:
	var f := _nova_frame_lenta(false)
	f.pulsar(1)
	f._tween.pause()
	f._tween.custom_step(LevelUpFrame.SUBIDA_S)
	assert_almost_eq(f.alpha(), 1.0, 0.001, "subida do spec (0,06 s) completa o pico")
	# Folga de 10 ms: o callback de termino roda no passo seguinte ao fim da queda
	f._tween.custom_step(LevelUpFrame.QUEDA_S + 0.01)
	assert_false(f.pulsando(), "pulso do spec termina em SUBIDA_S + QUEDA_S (0,25 s)")
	assert_eq(f.alpha(), 0.0, "termina apagado")
