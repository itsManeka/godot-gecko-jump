extends GutTest

# Dialogo de apelido com teclado virtual (handoff 6.3): layout compacto decidido pelo seam `teclado_aberto`.
const Resultado := RankingApelido.ResultadoApelido
const PAINEL := Rect2(8, 8, 344, 276)
const DICA := Rect2(32, 24, 220, 34)
const CONTADOR := Rect2(264, 24, 64, 34)
const CAMPO := Rect2(32, 70, 296, 52)
const MENSAGEM := Rect2(32, 134, 296, 68)
const SALVAR := Rect2(32, 214, 144, 52)
const CANCELAR := Rect2(184, 214, 144, 52)
const TECLADO_ESTIMADO: float = 300.0


class Duplo:
	extends RefCounted
	var roteiro: Array[int] = [RankingApelido.ResultadoApelido.RECUSADO]

	func definir_apelido(_nome: String) -> int:
		return roteiro[0]

	func apelido_local() -> String:
		return ""


class Teclado:
	extends RefCounted
	var aberto: bool = false

	func consulta() -> bool:
		return aberto


func _novo(teclado: Teclado, duplo: Duplo = null) -> ApelidoDialogo:
	var d := ApelidoDialogo.new()
	add_child_autofree(d)
	d.teclado_aberto = teclado.consulta
	if duplo != null:
		d.servico = duplo
	d.abrir("")
	return d


func _digitar(d: ApelidoDialogo, texto: String) -> void:
	d.campo().text = ""
	d.campo().insert_text_at_caret(texto)
	d.campo().text_changed.emit(d.campo().text)


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _retangulos_compactos(d: ApelidoDialogo) -> Array[Rect2]:
	return [d.rect_dica(), d.rect_contador(), d.rect_campo(), d.rect_mensagem(), d.rect_salvar(), d.rect_cancelar()]


func test_c1311_teclado_aberto_usa_os_retangulos_da_tabela_6_3_sem_titulo() -> void:
	var teclado := Teclado.new()
	var d := _novo(teclado)
	assert_true(d.titulo_visivel(), "C1311: sem teclado o titulo aparece")
	teclado.aberto = true
	d.atualizar_teclado()
	assert_true(d.teclado_ativo(), "C1311: o seam ligou o layout compacto")
	assert_false(d.titulo_visivel(), "C1311: titulo oculto com o teclado aberto")
	assert_eq(d.rect_painel(), PAINEL, "C1311: painel (8, 8, 344, 276)")
	assert_eq(d.rect_dica(), DICA, "C1311: dica (32, 24, 220, 34)")
	assert_eq(d.rect_contador(), CONTADOR, "C1311: contador (264, 24, 64, 34)")
	assert_eq(d.rect_campo(), CAMPO, "C1311: campo (32, 70, 296, 52)")
	assert_eq(d.rect_mensagem(), MENSAGEM, "C1311: mensagem (32, 134, 296, 68)")
	assert_eq(d.rect_salvar(), SALVAR, "C1311: Salvar (32, 214, 144, 52)")
	assert_eq(d.rect_cancelar(), CANCELAR, "C1311: Cancelar (184, 214, 144, 52)")
	assert_eq(d.campo().position, CAMPO.position, "C1311: o LineEdit acompanha o campo compacto")
	assert_lte(d.rect_painel().end.y, 640.0 - TECLADO_ESTIMADO - 0.0, "C1311: painel acima do teclado de 300 px")


func test_c1312_alternar_teclado_preserva_texto_foco_mensagem_e_salvar() -> void:
	var teclado := Teclado.new()
	var duplo := Duplo.new()
	var d := _novo(teclado, duplo)
	_digitar(d, "Palavrao")
	d.tratar_evento(_toque(d.rect_salvar().get_center(), true))
	d.tratar_evento(_toque(d.rect_salvar().get_center(), false))
	await wait_process_frames(2)
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.RECUSADO, "C1312: estado Recusado antes de alternar")
	var normal_painel := d.rect_painel()
	for volta in 2:
		teclado.aberto = true
		await wait_process_frames(2)
		assert_false(d.titulo_visivel(), "C1312: titulo oculto com o teclado aberto (volta %d)" % volta)
		assert_eq(d.rect_painel(), PAINEL, "C1312: layout compacto (volta %d)" % volta)
		assert_eq(d.campo().text, "Palavrao", "C1312: texto preservado aberto (volta %d)" % volta)
		assert_eq(d.estado_atual(), ApelidoDialogo.Estado.RECUSADO, "C1312: Recusado preservado (volta %d)" % volta)
		assert_eq(d.mensagem_linha1(), "Apelido nao permitido.", "C1312: mensagem preservada (volta %d)" % volta)
		assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1312: foco preservado aberto (volta %d)" % volta)
		assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1312: Salvar disabled aberto (volta %d)" % volta)
		teclado.aberto = false
		await wait_process_frames(2)
		assert_true(d.titulo_visivel(), "C1312: titulo volta ao fechar (volta %d)" % volta)
		assert_eq(d.rect_painel(), normal_painel, "C1312: layout normal ao fechar (volta %d)" % volta)
		assert_eq(d.campo().text, "Palavrao", "C1312: texto preservado fechado (volta %d)" % volta)
		assert_eq(d.estado_atual(), ApelidoDialogo.Estado.RECUSADO, "C1312: Recusado preservado fechado (volta %d)" % volta)
		assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1312: foco preservado fechado (volta %d)" % volta)
		assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1312: Salvar disabled fechado (volta %d)" % volta)


func test_c1313_layout_compacto_sem_sobreposicao_dentro_da_safe_area() -> void:
	var teclado := Teclado.new()
	teclado.aberto = true
	var d := _novo(teclado)
	for s_top: float in [0.0, 24.0, 56.0]:
		var safe := Rect2(0, s_top, 360, 640.0 - s_top)
		d.aplicar_layout(Vector2(360, 640), safe)
		var itens := _retangulos_compactos(d)
		assert_true(safe.encloses(d.rect_painel()), "C1313: painel dentro da safe area (s_top=%s)" % str(s_top))
		assert_lte(d.rect_painel().end.y, 640.0 - TECLADO_ESTIMADO - s_top + s_top, "C1313: painel acima do teclado (s_top=%s)" % str(s_top))
		for i in itens.size():
			assert_true(safe.encloses(itens[i]), "C1313: retangulo %d na safe area (s_top=%s)" % [i, str(s_top)])
			assert_true(d.rect_painel().encloses(itens[i]), "C1313: retangulo %d no painel (s_top=%s)" % [i, str(s_top)])
			for j in range(i + 1, itens.size()):
				assert_false(itens[i].intersects(itens[j]), "C1313: %d e %d nao se sobrepoem (s_top=%s)" % [i, j, str(s_top)])
		assert_eq(d.rect_dica().position.y, s_top + 24.0, "C1313: bloco ancorado em s_top + 24 (s_top=%s)" % str(s_top))


func test_c1314_api_do_teclado_virtual_existe_e_o_campo_o_habilita() -> void:
	var d := ApelidoDialogo.new()
	add_child_autofree(d)
	assert_true(d.campo().virtual_keyboard_enabled, "C1314: LineEdit.virtual_keyboard_enabled ativo no campo")
	assert_true(ClassDB.class_has_method("DisplayServer", "virtual_keyboard_get_height"), "C1314: virtual_keyboard_get_height existe")
	assert_true(ClassDB.class_has_method("DisplayServer", "virtual_keyboard_show"), "C1314: virtual_keyboard_show existe")
	assert_true(ClassDB.class_has_method("DisplayServer", "virtual_keyboard_hide"), "C1314: virtual_keyboard_hide existe")
	assert_false(d.teclado_ativo(), "C1314: sem seam e sem teclado do sistema o layout e o normal")
