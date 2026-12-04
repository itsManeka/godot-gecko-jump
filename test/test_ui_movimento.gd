extends GutTest

# f750 T6: movimento do ui.json (aperta, solta, entra_tela, sai_tela, pop, recorde) como tweens de pixel inteiro.
# O esperado vem do proprio arquivo (lido aqui, nao do UiKit); o tween e avancado por `custom_step`, sem tempo real.

const JSON_KIT := "res://assets/ui/kit/ui.json"

var _mov: UiMovimento
var _json: Dictionary


func before_each() -> void:
	_mov = UiMovimento.new()
	_json = (JSON.parse_string(FileAccess.get_file_as_string(JSON_KIT)) as Dictionary)["movimento"] as Dictionary


func _no(y: float = 100.0) -> Control:
	var no := Control.new()
	add_child_autofree(no)
	no.position = Vector2(10.0, y)
	return no


## O tween (pausado, so avanca por `custom_step`) ainda roda 5 ms antes de `ms_json` e acaba 5 ms depois.
func _dura(t: Tween, ms_json: int, rotulo: String) -> void:
	assert_not_null(t, "%s: tween criado" % rotulo)
	t.pause()
	assert_true(t.custom_step((ms_json - 5) / 1000.0), "%s: ainda roda 5 ms antes de %d ms" % [rotulo, ms_json])
	t.custom_step(0.010)
	assert_false(t.custom_step(0.001), "%s: acaba em %d ms (valor do ui.json)" % [rotulo, ms_json])


func test_c1528_toda_duracao_dos_tweens_vem_do_ui_json() -> void:
	assert_true(_mov.pronto(), "movimento carregado")
	var no := _no()
	assert_eq(_mov.ms("aperta", "segura_ms"), int(_json["aperta"]["segura_ms"]), "aperta.segura_ms")
	assert_eq(_mov.ms("solta", "ms"), int(_json["solta"]["ms"]), "solta.ms")
	assert_eq(_mov.ms("entra_tela", "ms"), int(_json["entra_tela"]["ms"]), "entra_tela.ms")
	assert_eq(_mov.ms("sai_tela", "ms"), int(_json["sai_tela"]["ms"]), "sai_tela.ms")
	assert_eq(_mov.ms("pop", "ms"), int(_json["pop"]["ms"]), "pop.ms")
	assert_eq(_mov.ms("recorde", "pisca_ms"), int(_json["recorde"]["pisca_ms"]), "recorde.pisca_ms")
	_dura(_mov.aperta(no, 3), int(_json["aperta"]["segura_ms"]), "aperta")
	_dura(_mov.solta(no, 100.0), int(_json["solta"]["ms"]), "solta")
	_dura(_mov.entra_tela(no), int(_json["entra_tela"]["ms"]), "entra_tela")
	_dura(_mov.sai_tela(no), int(_json["sai_tela"]["ms"]), "sai_tela")
	_dura(_mov.pop(no), int(_json["pop"]["ms"]), "pop")
	var recorde_ms := int(_json["recorde"]["pisca_ms"]) * 2 * int(_json["recorde"]["vezes"])
	_dura(_mov.recorde(no), recorde_ms, "recorde (vezes x 2 x pisca_ms)")


func test_c1529_pop_aplica_exatamente_a_sequencia_de_pixel_inteiro() -> void:
	var no := _no(100.0)
	var esperado: Array[int] = [-3, -4, -2, 0]
	assert_eq(_mov.passos_pop(), esperado, "pop.px lido do JSON = [-3,-4,-2,0]")
	var n := (_json["pop"]["px"] as Array).size()
	var fatia := float(_json["pop"]["ms"]) / 1000.0 / n
	var t := _mov.pop(no)
	t.pause()
	var lidos: Array[int] = []
	t.custom_step(fatia / 2.0)
	lidos.append(int(no.position.y - 100.0))
	var inteiros := true
	for i in range(1, n):
		t.custom_step(fatia)
		inteiros = inteiros and is_equal_approx(no.position.y, roundf(no.position.y))
		lidos.append(int(no.position.y - 100.0))
	assert_eq(lidos, esperado, "deslocamento aplicado em cada passo = [-3,-4,-2,0]")
	assert_true(inteiros, "posicao sempre inteira durante o pop")
	t.custom_step(fatia)
	assert_eq(no.position.y, 100.0, "pop termina exatamente no repouso (sem posicao fracionaria)")
	assert_eq(no.scale, Vector2.ONE, "pop nao usa scale")


func test_c1530_solta_passa_1px_acima_por_90ms_e_assenta_no_repouso() -> void:
	var no := _no(100.0)
	var t := _mov.solta(no, 100.0)
	t.pause()
	assert_eq(int(_json["solta"]["passa"]), 1, "ui.json: passa = 1")
	assert_eq(no.position.y, 100.0 - float(_json["solta"]["passa"]), "solta passa 1 px acima do repouso")
	t.custom_step(float(_json["solta"]["ms"]) / 1000.0 - 0.005)
	assert_eq(no.position.y, 99.0, "segue 1 px acima durante solta.ms")
	t.custom_step(0.010)
	assert_eq(no.position.y, 100.0, "assenta no repouso: posicao final = inicial")
	assert_eq(no.scale, Vector2.ONE, "solta nao usa scale")


func test_aperta_desce_o_rotulo_rotulo_desce_px_inteiros() -> void:
	var kit := UiKit.padrao()
	var no := _no(100.0)
	_mov.aperta(no, kit.rotulo_desce("botao"))
	assert_eq(no.position.y, 100.0 + float(kit.rotulo_desce("botao")), "botao: rotulo desce rotulo_desce px (3)")
	var cta := _no(100.0)
	_mov.aperta(cta, kit.rotulo_desce("cta"))
	assert_eq(cta.position.y, 104.0, "cta: rotulo desce 4 px")
	assert_null(_mov.aperta(null, 3), "no nulo = null")


func test_entra_sai_e_recorde_terminam_no_repouso_sem_fracao() -> void:
	var no := _no(100.0)
	var t := _mov.entra_tela(no)
	t.pause()
	assert_eq(no.position.y, 100.0 + float(_json["entra_tela"]["px"]), "entra_tela parte px abaixo do repouso")
	var inteiro := true
	for i in 36:
		t.custom_step(0.005)
		inteiro = inteiro and is_equal_approx(no.position.y, roundf(no.position.y))
	assert_true(inteiro, "entra_tela: posicao sempre inteira")
	assert_eq(no.position.y, 100.0, "entra_tela termina no repouso")
	var sai := _mov.sai_tela(no)
	sai.pause()
	sai.custom_step(1.0)
	assert_eq(no.modulate.a, 0.0, "sai_tela termina com alfa 0")
	assert_eq(no.scale, Vector2.ONE, "nenhum tween usa scale")
	var pisca := _mov.recorde(no)
	pisca.pause()
	pisca.custom_step(float(_json["recorde"]["pisca_ms"]) / 1000.0 / 2.0)
	assert_false(no.visible, "recorde: apaga no 1o meio-ciclo")
	pisca.custom_step(5.0)
	assert_true(no.visible, "recorde termina visivel")


func test_c1531_tween_avanca_por_frames_sem_espera_de_tempo_real() -> void:
	var no := _no(100.0)
	_mov.solta(no, 100.0)
	assert_eq(no.position.y, 99.0, "logo apos solta: 1 px acima")
	# 90 ms a 600 fps (--fixed-fps 600) = 54 quadros; 80 quadros cobrem com folga, sem esperar o relogio.
	await wait_process_frames(80)
	assert_eq(no.position.y, 100.0, "tween de solta concluido so por quadros: repouso")
