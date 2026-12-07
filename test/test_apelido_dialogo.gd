extends GutTest

# Dialogo de apelido (ApelidoDialogo): retangulos do `apelido.yaml`, estados, foco e entrada. O servico e um duplo
# roteirizado (conta chamadas e textos; resultado adiavel por sinal).
# Origem das coordenadas: `esteira-sprites/jogos/gecko-jump/telas/apelido.yaml`, `ancora: meio` em 360x640 (centro y = 320):
# placa y=-166 -> 154 (336x332, x=12); titulo -150 -> 170 (336x48); dica -98 -> 222 (336x28); campo -58 -> 262 (288x52, x=36);
# Salvar `cta` 10 -> 330 (288x64); Cancelar 90 -> 410 (288x52). OK (sucesso) ocupa o lugar do Salvar.
const Resultado := RankingApelido.ResultadoApelido
const PAINEL := Rect2(12, 154, 336, 332)
const TITULO := Rect2(12, 170, 336, 48)
const DICA := Rect2(12, 222, 336, 28)
const CAMPO := Rect2(36, 262, 288, 52)
const SALVAR := Rect2(36, 330, 288, 64)
const CANCELAR := Rect2(36, 410, 288, 52)
const OK := Rect2(36, 330, 288, 64)


class Duplo:
	extends RefCounted
	signal liberado
	var chamadas: int = 0
	var textos: Array[String] = []
	# Resultado da chamada N (o ultimo se faltar); adiar = espera `liberado` antes de devolver.
	var roteiro: Array[int] = [RankingApelido.ResultadoApelido.SALVO]
	var adiar: bool = false
	# O que `apelido_local()` devolve (o apelido que o servidor aceitou, normalizado).
	var devolve: String = ""

	func definir_apelido(nome: String) -> int:
		chamadas += 1
		textos.append(nome)
		var indice := mini(chamadas, roteiro.size()) - 1
		if adiar:
			await liberado
		return roteiro[indice]

	func apelido_local() -> String:
		return devolve


var _fechamentos: Array = []


func before_each() -> void:
	_fechamentos.clear()


func _novo(duplo: Duplo, atual: String = "") -> ApelidoDialogo:
	var d := ApelidoDialogo.new()
	add_child_autofree(d)
	d.servico = duplo
	d.fechado.connect(func(salvo: bool, apelido: String) -> void: _fechamentos.append([salvo, apelido]))
	d.abrir(atual)
	return d


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _tecla(codigo: Key, unicode: int = 0, pressed: bool = true) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = codigo
	e.physical_keycode = codigo
	e.unicode = unicode
	e.pressed = pressed
	return e


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar(d: ApelidoDialogo, r: Rect2) -> void:
	d.tratar_evento(_toque(r.get_center(), true))
	d.tratar_evento(_toque(r.get_center(), false))


# Digita pelo proprio `LineEdit` (insert_text_at_caret respeita `max_length` e emite `text_changed`).
func _digitar(d: ApelidoDialogo, texto: String) -> void:
	d.campo().text = ""
	d.campo().insert_text_at_caret(texto)
	# `insert_text_at_caret` nao emite `text_changed` (so a digitacao real emite): simula o sinal do motor.
	d.campo().text_changed.emit(d.campo().text)


# Espera o `call_deferred` do pedido e a resposta do duplo.
func _esperar() -> void:
	await wait_process_frames(2)


func _salvar(d: ApelidoDialogo, texto: String) -> void:
	_digitar(d, texto)
	_tocar(d, d.rect_salvar())
	await _esperar()


func _retangulos(d: ApelidoDialogo) -> Array[Rect2]:
	return [d.rect_painel(), d.rect_titulo(), d.rect_dica(), d.rect_campo(), d.rect_salvar(), d.rect_cancelar(), d.rect_ok()]


func test_c1297_abrir_vazio_pede_apelido_e_abrir_com_atual_mostra_igual_ao_atual() -> void:
	var d := _novo(Duplo.new(), "")
	assert_eq(d.mensagem_linha1(), "Digite seu apelido.", "C1297: abrir vazio pede o apelido")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1297: Salvar disabled com o campo vazio")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1297: foco inicial no campo")
	assert_true(d.campo().has_focus(), "C1297: o LineEdit tem o foco de verdade")
	d.fechar()
	d.abrir("Ana")
	assert_eq(d.campo().text, "Ana", "C1297: o campo traz o apelido atual")
	assert_eq(d.mensagem_linha1(), "Esse ja e seu apelido.", "C1297: sem editar, igual ao atual")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1297: Salvar disabled quando igual ao atual")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1297: foco no campo ao editar o atual")


func test_c1298_faixa_de_estados_2_3_23_24_caracteres() -> void:
	var d := _novo(Duplo.new())
	_digitar(d, "ab")
	assert_eq(d.mensagem_linha1(), "Minimo de 3 caracteres.", "C1298: 2 chars pedem o minimo")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1298: 2 chars -> Salvar disabled")
	_digitar(d, "abc")
	assert_eq(d.mensagem_linha1(), "", "C1298: 3 chars sem mensagem")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1298: 3 chars -> Salvar habilitado")
	_digitar(d, "a".repeat(23))
	assert_eq(d.mensagem_linha1(), "", "C1298: 23 chars sem mensagem")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1298: 23 chars -> Salvar habilitado")
	_digitar(d, "a".repeat(24))
	assert_eq(d.mensagem_linha1(), "Maximo de 24 caracteres.", "C1298: 24 chars avisam o maximo")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1298: 24 chars -> Salvar habilitado")


func test_c1299_max_length_24_corta_texto_colado_e_contador_24_de_24() -> void:
	var d := _novo(Duplo.new())
	assert_eq(d.campo().max_length, 24, "C1299: max_length do campo = 24")
	_digitar(d, "x".repeat(30))
	assert_eq(d.campo().text.length(), 24, "C1299: texto colado de 30 fica cortado em 24")
	assert_eq(d.texto_contador(), "24/24", "C1299: contador 24/24")
	d.campo().text = "y".repeat(30)
	d.campo().text_changed.emit(d.campo().text)
	assert_eq(d.campo().text.length(), 24, "C1299: atribuir 30 chars tambem corta em 24")
	assert_eq(d.texto_contador(), "24/24", "C1299: contador 24/24 apos atribuir")


func test_c1300_salvar_verifica_e_sucesso_fecha_com_o_apelido_devolvido() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	duplo.devolve = "Ana Maria"
	var d := _novo(duplo)
	await _salvar(d, "  Ana   Maria ")
	assert_eq(duplo.textos, ["Ana Maria"] as Array[String], "C1300: o servico recebe o texto normalizado")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.VALIDANDO, "C1300: pedido em voo")
	assert_eq(d.mensagem_linha1(), "Verificando...", "C1300: mensagem Verificando...")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1300: Salvar disabled em Verificando")
	assert_false(d.campo().editable, "C1300: campo disabled em Verificando")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CANCELAR, "C1300: foco em Cancelar em Verificando")
	duplo.liberado.emit()
	await _esperar()
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C1300: SALVO -> sucesso")
	assert_eq(d.mensagem_linha1(), "Apelido salvo!", "C1300: mensagem de sucesso")
	assert_true(d.item_visivel(ApelidoDialogo.Item.OK), "C1300: botao OK visivel")
	assert_false(d.item_visivel(ApelidoDialogo.Item.SALVAR), "C1300: Salvar some no sucesso")
	assert_false(d.item_visivel(ApelidoDialogo.Item.CANCELAR), "C1300: Cancelar some no sucesso")
	assert_eq(d.rect_ok().size, Vector2(288, 64), "C1300: OK tem 288x64 (cta, no lugar do Salvar)")
	assert_false(d.campo().editable, "C1300: campo disabled no sucesso")
	assert_eq(d.campo().text, "Ana Maria", "C1300: campo mostra o apelido devolvido")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.OK, "C1300: foco no OK")
	_tocar(d, d.rect_ok())
	assert_false(d.esta_aberto(), "C1300: OK fecha")
	assert_eq(_fechamentos, [[true, "Ana Maria"]], "C1300: OK emite fechado(true, nome devolvido) 1x")
	for nome: String in ["ui_accept", "pause"]:
		_fechamentos.clear()
		var outro := Duplo.new()
		outro.devolve = "Zeca"
		var e := _novo(outro)
		await _salvar(e, "Zeca")
		assert_eq(e.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C1300: %s - sucesso" % nome)
		assert_true(e.tratar_evento(_acao(nome)), "C1300: %s consumido no sucesso" % nome)
		assert_false(e.esta_aberto(), "C1300: %s fecha o sucesso" % nome)
		assert_eq(_fechamentos, [[true, "Zeca"]], "C1300: %s emite fechado(true, Zeca)" % nome)


func test_c1301_recusado_e_invalido_mantem_texto_e_desabilita_salvar_ate_mudar() -> void:
	var duplo := Duplo.new()
	duplo.roteiro = [Resultado.RECUSADO, Resultado.INVALIDO]
	var d := _novo(duplo)
	await _salvar(d, "Palavrao")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.RECUSADO, "C1301: RECUSADO -> estado Recusado")
	assert_eq(d.mensagem_linha1(), "Apelido não permitido.", "C1301: recusado linha 1")
	assert_eq(d.mensagem_linha2(), "Escolha outro.", "C1301: recusado linha 2")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1301: Salvar disabled em Recusado")
	assert_eq(d.campo().text, "Palavrao", "C1301: texto mantido em Recusado")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1301: foco volta ao campo em Recusado")
	assert_true(d.campo().has_focus(), "C1301: o LineEdit recupera o foco em Recusado")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.CAMPO), "C1301: campo editavel em Recusado")
	_tocar(d, d.rect_salvar())
	await _esperar()
	assert_eq(duplo.chamadas, 1, "C1301: Salvar disabled nao repete o pedido recusado")
	_digitar(d, d.campo().text + "x")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1301: mudar o texto limpa o Recusado")
	assert_eq(d.mensagem_linha1(), "", "C1301: sem mensagem apos mudar o texto")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1301: Salvar volta a habilitar")
	_tocar(d, d.rect_salvar())
	await _esperar()
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.INVALIDO, "C1301: INVALIDO -> estado Invalido")
	assert_eq(d.mensagem_linha1(), "Apelido inválido.", "C1301: invalido linha 1")
	assert_eq(d.mensagem_linha2(), "Use letras e números.", "C1301: invalido linha 2")
	assert_false(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1301: Salvar disabled em Invalido")
	assert_eq(d.campo().text, "Palavraox", "C1301: texto mantido em Invalido")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1301: foco volta ao campo em Invalido")


func test_c1302_sem_conexao_e_erro_de_servidor_permitem_salvar_de_novo() -> void:
	var rede := Duplo.new()
	rede.roteiro = [Resultado.SEM_CONEXAO, Resultado.SALVO]
	rede.devolve = "Ana"
	var d := _novo(rede)
	await _salvar(d, "Ana")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SEM_CONEXAO, "C1302: SEM_CONEXAO -> estado")
	assert_eq(d.mensagem_linha1(), "Sem conexão.", "C1302: sem conexao linha 1")
	assert_eq(d.mensagem_linha2(), "Conecte e salve de novo.", "C1302: sem conexao linha 2")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1302: Salvar habilitado sem conexao")
	assert_eq(d.campo().text, "Ana", "C1302: texto mantido sem conexao")
	_tocar(d, d.rect_salvar())
	await _esperar()
	assert_eq(rede.chamadas, 2, "C1302: salvar de novo chama o servico de novo")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C1302: o retry aceito leva ao sucesso sem reabrir")
	var servidor := Duplo.new()
	servidor.roteiro = [Resultado.ERRO_SERVIDOR]
	var e := _novo(servidor)
	await _salvar(e, "Ana")
	assert_eq(e.estado_atual(), ApelidoDialogo.Estado.ERRO_SERVIDOR, "C1302: ERRO_SERVIDOR -> estado")
	assert_eq(e.mensagem_linha1(), "Servidor com problema", "C1302: erro de servidor linha 1")
	assert_eq(e.mensagem_linha2(), "Tente em instantes.", "C1302: erro de servidor linha 2")
	assert_true(e.item_habilitado(ApelidoDialogo.Item.SALVAR), "C1302: Salvar habilitado no erro de servidor")
	assert_eq(e.campo().text, "Ana", "C1302: texto mantido no erro de servidor")


func test_c1303_cancelar_com_pedido_em_voo_ignora_resposta_tardia() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	await _salvar(d, "Ana")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.VALIDANDO, "C1303: pedido em voo")
	_tocar(d, d.rect_cancelar())
	assert_false(d.esta_aberto(), "C1303: Cancelar em Verificando fecha")
	assert_eq(_fechamentos, [[false, ""]], "C1303: Cancelar emite fechado(false, vazio)")
	duplo.liberado.emit()
	await _esperar()
	assert_false(d.esta_aberto(), "C1303: a resposta tardia nao reabre o dialogo")
	# A saida apaga o dialogo em `sai_tela.ms` (f752 T6): depois dela ele esta escondido
	await wait_process_frames(100)
	assert_false(d.visible, "C1303: o dialogo segue escondido")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.VALIDANDO, "C1303: a resposta tardia nao muda o estado")
	assert_eq(_fechamentos.size(), 1, "C1303: nenhum 2o fechado emitido pela resposta tardia")
	var outro := Duplo.new()
	outro.adiar = true
	var e := _novo(outro)
	await _salvar(e, "Ana")
	assert_true(e.tratar_evento(_tecla(KEY_ESCAPE)), "C1303: Esc consumido em Verificando")
	assert_false(e.esta_aberto(), "C1303: Esc durante Verificando fecha")
	assert_eq(_fechamentos.back(), [false, ""], "C1303: Esc emite fechado(false, vazio)")
	outro.liberado.emit()
	await _esperar()
	assert_false(e.esta_aberto(), "C1303: resposta tardia apos Esc nao reabre")
	assert_eq(_fechamentos.size(), 2, "C1303: so os dois fechamentos dos cancelamentos")


func test_c1304_tecla_p_entra_no_texto_esc_cancela_espaco_e_enter() -> void:
	var duplo := Duplo.new()
	var d := _novo(duplo)
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1304: foco no campo")
	assert_true(d.tratar_evento(_tecla(KEY_P, 112)), "C1304: a tecla P e tratada (nao vai para a tela de baixo)")
	assert_true(d.esta_aberto(), "C1304: P com o campo focado nao fecha o dialogo")
	assert_eq(d.campo().text, "p", "C1304: a letra p chega ao texto")
	Input.parse_input_event(_tecla(KEY_P, 112))
	Input.flush_buffered_events()
	Input.parse_input_event(_tecla(KEY_P, 112, false))
	Input.flush_buffered_events()
	assert_true(d.esta_aberto(), "C1304: P pelo roteamento real tambem nao fecha")
	assert_eq(d.campo().text, "pp", "C1304: P pelo roteamento real chega ao texto")
	assert_eq(_fechamentos.size(), 0, "C1304: nenhum fechado emitido pelo P")
	assert_true(d.tratar_evento(_tecla(KEY_SPACE, 32)), "C1304: Espaco com o campo focado e tratado")
	assert_true(d.esta_aberto(), "C1304: Espaco nao cancela")
	assert_eq(duplo.chamadas, 0, "C1304: Espaco nao salva")
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1304: Espaco nao chama o servico depois do frame")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1304: Espaco nao muda o estado")
	assert_eq(d.campo().text, "pp ", "C1304: o Espaco entra no texto")
	assert_true(d.tratar_evento(_tecla(KEY_ESCAPE)), "C1304: Esc consumido")
	assert_false(d.esta_aberto(), "C1304: Esc fecha")
	assert_eq(_fechamentos, [[false, ""]], "C1304: Esc emite fechado(false, vazio)")
	var enter := _novo(duplo, "")
	_digitar(enter, "Ana")
	assert_true(enter.tratar_evento(_tecla(KEY_ENTER)), "C1304: Enter tratado")
	await _esperar()
	assert_eq(duplo.chamadas, 1, "C1304: Enter salva com Salvar habilitado")
	var kp := _novo(duplo, "")
	_digitar(kp, "Bia")
	assert_true(kp.tratar_evento(_tecla(KEY_KP_ENTER)), "C1304: KP_Enter tratado")
	await _esperar()
	assert_eq(duplo.chamadas, 2, "C1304: KP_Enter salva com Salvar habilitado")
	var vazio := _novo(duplo, "")
	vazio.tratar_evento(_tecla(KEY_ENTER))
	await _esperar()
	assert_eq(duplo.chamadas, 2, "C1304: Enter com Salvar disabled nao envia")
	assert_eq(vazio.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1304: Enter disabled nao muda o estado")


func test_p_com_tudo_selecionado_substitui_o_texto() -> void:
	var d := _novo(Duplo.new())
	d.campo().text = "Zeca"
	d.campo().select_all()
	assert_true(d.tratar_evento(_tecla(KEY_P, 112)), "T4.corr1: P tratado com selecao")
	assert_eq(d.campo().text, "p", "T4.corr1: P substitui a selecao inteira (nao acrescenta)")


func test_espaco_com_selecao_parcial_substitui_so_o_trecho() -> void:
	var d := _novo(Duplo.new())
	d.campo().text = "Zeca Bia"
	d.campo().select(0, 4)
	assert_true(d.tratar_evento(_tecla(KEY_SPACE, 32)), "T4.corr1: Espaco tratado com selecao")
	assert_eq(d.campo().text, "  Bia", "T4.corr1: Espaco substitui so o trecho selecionado")


func test_p_com_texto_cheio_e_tudo_selecionado_substitui_sem_ser_bloqueado_pelo_max_length() -> void:
	var d := _novo(Duplo.new())
	d.campo().text = "A".repeat(RankingApelido.MAX)
	d.campo().select_all()
	assert_true(d.tratar_evento(_tecla(KEY_P, 112)), "T4.corr1: P tratado com texto cheio selecionado")
	assert_eq(d.campo().text, "p", "T4.corr1: P substitui a selecao mesmo com 24 caracteres")
	assert_eq(RankingApelido.contador(d.campo().text), "1/24", "T4.corr1: contador refeito apos a substituicao")


func test_c1305_toque_no_campo_passa_e_o_resto_e_consumido() -> void:
	var d := _novo(Duplo.new())
	var no_campo := CAMPO.get_center()
	assert_false(d.tratar_evento(_toque(no_campo, true)), "C1305: toque no campo NAO e consumido (press)")
	assert_false(d.tratar_evento(_toque(no_campo, false)), "C1305: toque no campo NAO e consumido (release)")
	assert_true(d.tratar_evento(_toque(Vector2(180, 40), true)), "C1305: toque no fundo e consumido")
	assert_true(d.tratar_evento(_toque(Vector2(180, 40), false)), "C1305: soltar no fundo e consumido")
	assert_true(d.tratar_evento(_toque(Vector2(4, 300), true)), "C1305: toque fora do painel e consumido")
	assert_true(d.tratar_evento(_toque(Vector2(4, 300), false)), "C1305: soltar fora do painel e consumido")
	assert_true(d.esta_aberto(), "C1305: toque no fundo e fora do painel nao fecha")
	d.tratar_evento(_toque(CANCELAR.get_center(), true))
	d.tratar_evento(_toque(Vector2(180, 40), false))
	assert_true(d.esta_aberto(), "C1305: soltar fora do botao nao aciona")
	d.tratar_evento(_toque(CANCELAR.get_center(), true))
	d.tratar_evento(_toque(CANCELAR.get_center(), false))
	assert_false(d.esta_aberto(), "C1305: soltar dentro do botao aciona")
	# Roteamento real: o clique no campo da o foco ao LineEdit (nao e engolido pelo dialogo).
	var e := _novo(Duplo.new())
	e.tratar_evento(_acao("ui_down"))
	assert_eq(e.foco_atual(), ApelidoDialogo.Item.CANCELAR, "C1305: foco movido para Cancelar")
	assert_false(e.campo().has_focus(), "C1305: o LineEdit perdeu o foco")
	var clique := InputEventMouseButton.new()
	clique.button_index = MOUSE_BUTTON_LEFT
	clique.position = no_campo
	clique.pressed = true
	assert_false(e.tratar_evento(clique), "C1305: clique do mouse no campo NAO e consumido")
	assert_eq(e.campo().mouse_filter, Control.MOUSE_FILTER_STOP, "C1305: o LineEdit recebe o clique")
	assert_eq(e.campo().focus_mode, Control.FOCUS_ALL, "C1305: o LineEdit aceita foco")
	# O motor entrega o clique ao LineEdit e ele pega o foco (a janela do GUT tem 64x64: roteamento real nao e testavel).
	e.campo().grab_focus()
	assert_true(e.campo().has_focus(), "C1305: o LineEdit pegou o foco")
	assert_eq(e.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1305: o foco do dialogo acompanha o campo")
	assert_true(e.esta_aberto(), "C1305: o clique no campo nao fecha")


func test_c1306_retangulos_exatos_sem_sobreposicao_e_na_safe_area() -> void:
	var d := _novo(Duplo.new())
	var esperados: Array[Rect2] = [PAINEL, TITULO, DICA, CAMPO, SALVAR, CANCELAR, OK]
	assert_eq(_retangulos(d), esperados, "C1306: retangulos do yaml exatos com U default")
	assert_eq(d.campo().size, CAMPO.size, "C1306: o LineEdit tem o tamanho do retangulo do campo")
	assert_eq(d.campo().position, CAMPO.position, "C1306: o LineEdit esta no retangulo do campo")
	var tela := Rect2(0, 0, 360, 640)
	var internos: Array[Rect2] = [TITULO, DICA, CAMPO, SALVAR, CANCELAR]
	for i in internos.size():
		assert_true(tela.encloses(internos[i]), "C1306: retangulo %d dentro de 360x640" % i)
		assert_true(PAINEL.encloses(internos[i]), "C1306: retangulo %d dentro do painel" % i)
		for j in range(i + 1, internos.size()):
			assert_false(internos[i].intersects(internos[j]), "C1306: %d e %d nao se sobrepoem" % [i, j])
	for r: Rect2 in [d.rect_campo(), d.rect_salvar(), d.rect_cancelar()]:
		assert_true(r.size.x >= 48.0 and r.size.y >= 48.0, "C1306: alvo de toque >= 48x48")
	d.aplicar_layout(Vector2(360, 800), Rect2(0, 40, 360, 740))
	var safe := Rect2(0, 40, 360, 740)
	var y0 := 40.0 + floorf((740.0 - 332.0) / 2.0)
	assert_eq(d.rect_painel().position.y, y0, "C1306: y0 = s_top + floor((U-332)/2) com U=740 de safe")
	assert_true(safe.encloses(d.rect_painel()), "C1306: painel dentro da safe area (U=800)")
	for r: Rect2 in _retangulos(d):
		assert_true(safe.encloses(r), "C1306: retangulo %s dentro da safe area (U=800)" % str(r))
	assert_eq(d.campo().position, d.rect_campo().position, "C1306: o LineEdit acompanha o layout novo")


func test_c1692_rect_campo_36_y_do_yaml_288x52_e_o_lineedit_ocupa_o_mesmo_retangulo() -> void:
	var d := _novo(Duplo.new())
	# apelido.yaml: campo x=36, y=-58 (ancora meio, 320 - 58 = 262), 288x52
	assert_eq(d.rect_campo(), Rect2(36, 262, 288, 52), "C1692: rect_campo = (36, y do yaml, 288, 52)")
	assert_eq(d.campo().position, d.rect_campo().position, "C1692: o LineEdit comeca onde o campo comeca")
	assert_eq(d.campo().size, d.rect_campo().size, "C1692: o LineEdit tem o tamanho do campo")
	d.aplicar_layout(Vector2(360, 800), Rect2(0, 40, 360, 740))
	assert_eq(d.campo().get_rect(), d.rect_campo(), "C1692: o LineEdit acompanha o campo no layout de 800")


# Nome do arquivo PNG da textura (legivel na mensagem de falha, ao contrario do dump do recurso)
func _arq(estilo: Variant) -> String:
	return ((estilo as StyleBoxTexture).texture as Texture2D).resource_path.get_file()


func _arq_kit(peca: String, estado: String) -> String:
	return UiHelpers.kit().textura_peca(peca, estado).resource_path.get_file()


func test_c1693_lineedit_com_foco_mostra_o_estado_foco_do_campo_e_sem_foco_o_normal() -> void:
	var d := _novo(Duplo.new())
	assert_true(d.campo().has_focus(), "C1693: o campo abre focado")
	assert_eq(_arq(d.campo().get_theme_stylebox("normal")), _arq_kit("campo", "foco"), "C1693: com foco o campo usa o estado foco do kit")
	d.tratar_evento(_acao("ui_down"))
	assert_false(d.campo().has_focus(), "C1693: o foco saiu do campo")
	assert_eq(_arq(d.campo().get_theme_stylebox("normal")), _arq_kit("campo", "normal"), "C1693: perder o foco volta ao normal")
	d.campo().grab_focus()
	assert_eq(_arq(d.campo().get_theme_stylebox("normal")), _arq_kit("campo", "foco"), "C1693: voltar o foco mostra foco de novo")
	d.campo().release_focus()
	assert_eq(_arq(d.campo().get_theme_stylebox("normal")), _arq_kit("campo", "normal"), "C1693: release_focus volta ao normal")


func test_c1694_salvar_desabilitado_usa_o_estado_desligado_do_kit_e_nao_dispara() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	var painel: Panel = d._botao_paineis[ApelidoDialogo.Item.SALVAR]
	var rotulo: Label = d._botao_rotulos[ApelidoDialogo.Item.SALVAR]
	var desligado := _arq_kit("cta", "desligado")
	var normal := _arq_kit("cta", "normal")
	assert_ne(desligado, normal, "C1694: o kit tem texturas diferentes para desligado e normal")
	# Menos de 3 caracteres
	_digitar(d, "ab")
	assert_eq(_arq(painel.get_theme_stylebox("panel")), desligado, "C1694: 2 caracteres -> textura desligado do kit")
	assert_eq(rotulo.get_theme_color("font_color"), UiHelpers.cor_rotulo("rotulo_cta", true), "C1694: rotulo na cor desligado do kit")
	_tocar(d, d.rect_salvar())
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1694: Salvar desabilitado nao dispara o pedido")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1694: o toque em Salvar desabilitado nao muda o estado")
	# Habilitado
	_digitar(d, "abc")
	assert_eq(_arq(painel.get_theme_stylebox("panel")), normal, "C1694: 3 caracteres -> textura normal do kit")
	_tocar(d, d.rect_salvar())
	await _esperar()
	assert_eq(duplo.chamadas, 1, "C1694: Salvar habilitado dispara o pedido")
	# Verificando: desligado de novo
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.VALIDANDO, "C1694: pedido em voo")
	assert_eq(_arq(painel.get_theme_stylebox("panel")), desligado, "C1694: Verificando -> textura desligado do kit")
	duplo.liberado.emit()
	await _esperar()


func test_c1695_placa_336x332_salvar_cta_288x64_cancelar_288x52_vao_8_e_dica_visivel() -> void:
	var d := _novo(Duplo.new())
	assert_eq(d.rect_painel().size, Vector2(336, 332), "C1695: placa 336x332")
	assert_eq(d.rect_salvar(), Rect2(36, 330, 288, 64), "C1695: Salvar cta 288x64 em x=36 (yaml y=10)")
	assert_eq(d.rect_cancelar(), Rect2(36, 410, 288, 52), "C1695: Cancelar 288x52 em x=36 (yaml y=90)")
	assert_gte(d.rect_cancelar().position.y - d.rect_salvar().end.y, 8.0, "C1695: vao >= 8 entre Salvar e Cancelar")
	assert_eq(d.texto_dica(), "3 a 24 caracteres", "C1695: a dica do yaml")
	assert_eq((d._dica as Label).text, "3 a 24 caracteres", "C1695: a dica esta no rotulo")
	assert_true(d._dica.is_visible_in_tree(), "C1695: a dica esta visivel")


func test_c1696_verificando_ok_e_erro_de_rede_aparecem_na_linha_de_dica_sem_no_novo_e_dentro_da_safe_area() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	duplo.devolve = "Ana"
	var d := _novo(duplo)
	# O conteudo mora na raiz (f752 T6): os nos novos apareceriam nela
	var nos := d._raiz.get_child_count()
	var dica := d.rect_dica()
	var safe := Rect2(0, 0, 360, 640)
	await _salvar(d, "Ana")
	assert_eq(d.texto_dica(), "Verificando...", "C1696: Verificando na linha de dica")
	assert_eq((d._dica as Label).text, "Verificando...", "C1696: o rotulo da dica mostra Verificando")
	duplo.liberado.emit()
	await _esperar()
	assert_eq((d._dica as Label).text, "Apelido salvo!", "C1696: o sucesso troca o texto da dica")
	assert_eq(d.texto_item(ApelidoDialogo.Item.OK), "OK", "C1696: botao OK no sucesso")
	assert_eq(d._raiz.get_child_count(), nos, "C1696: nenhum no novo em sucesso")
	assert_eq(d.rect_dica(), dica, "C1696: a dica nao muda de lugar")
	var rede := Duplo.new()
	rede.roteiro = [Resultado.SEM_CONEXAO]
	var e := _novo(rede)
	var nos_e := e._raiz.get_child_count()
	await _salvar(e, "Ana")
	assert_eq((e._dica as Label).text, "Sem conexão.", "C1696: erro de rede troca o texto da dica")
	assert_eq(e._raiz.get_child_count(), nos_e, "C1696: nenhum no novo no erro de rede")
	assert_eq(e.rect_dica(), dica, "C1696: a dica de erro nao muda de lugar")
	assert_true(safe.encloses(e.rect_dica()), "C1696: a dica fica na safe area")
	assert_true(e.rect_painel().encloses(e.rect_dica()), "C1696: a dica fica dentro da placa")
	assert_lte((e._dica as Label).get_minimum_size().x, e.rect_dica().size.x, "C1696: o texto de erro cabe na linha")


func test_c1696_texto_invalido_mostra_a_validacao_local_na_dica_e_texto_valido_volta_a_dica_do_yaml() -> void:
	var d := _novo(Duplo.new())
	assert_eq((d._dica as Label).text, "3 a 24 caracteres", "C1696: campo vazio mostra a dica do yaml")
	_digitar(d, "ab")
	assert_eq((d._dica as Label).text, "Minimo de 3 caracteres.", "C1696: texto curto mostra a validacao local na linha de dica")
	_digitar(d, "abc")
	assert_eq((d._dica as Label).text, "3 a 24 caracteres", "C1696: texto valido volta a dica do yaml")
	_digitar(d, "a".repeat(24))
	assert_eq((d._dica as Label).text, "3 a 24 caracteres", "C1696: 24 caracteres (valido) mostra a dica do yaml")
	d.fechar()
	d.abrir("Ana")
	assert_eq((d._dica as Label).text, "Esse ja e seu apelido.", "C1696: igual ao atual mostra a validacao local")


func test_c1697_toque_no_campo_nao_e_consumido_e_o_lineedit_pede_o_teclado_do_sistema() -> void:
	var d := _novo(Duplo.new())
	var no_campo := d.rect_campo().get_center()
	assert_false(d.tratar_evento(_toque(no_campo, true)), "C1697: toque no campo NAO e consumido (press)")
	assert_false(d.tratar_evento(_toque(no_campo, false)), "C1697: toque no campo NAO e consumido (release)")
	assert_true(d.campo().virtual_keyboard_enabled, "C1697: o LineEdit habilita o teclado virtual")
	assert_eq(d.campo().mouse_filter, Control.MOUSE_FILTER_STOP, "C1697: o LineEdit recebe o toque")
	assert_true(d.tratar_evento(_toque(d.rect_salvar().get_center(), true)), "C1697: o resto continua consumido")


func test_c1307_prefixo_de_foco_e_contador_pelo_medido() -> void:
	var medida := ApelidoDialogo.largura_texto("> Cancelar")
	assert_gt(medida, 0.0, "C1307: a medida existe")
	var cabe := medida <= ApelidoDialogo.LARGURA_ROTULO_MAX
	assert_eq(cabe, true, "C1307: '> Cancelar' mede %s e cabe nos 288 px do botao com margem" % str(medida))
	assert_eq(RankingApelido.contador("a".repeat(24)), "24/24", "C1307: o contador do servico segue 24/24")
	var d := _novo(Duplo.new())
	assert_eq(d.prefixo_cabe(), cabe, "C1307: o ramo do dialogo segue a medida")
	d.tratar_evento(_acao("ui_down"))
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CANCELAR, "C1307: foco em Cancelar")
	var esperado := "> Cancelar" if cabe else "Cancelar"
	assert_eq(d.rotulo_botao(ApelidoDialogo.Item.CANCELAR), esperado, "C1307: rotulo focado escolhido pela medida")
	assert_eq(d.rotulo_botao(ApelidoDialogo.Item.SALVAR), "Salvar", "C1307: Salvar sem foco nao leva prefixo")


func test_c1308_pontos_de_verificando_ciclam_a_cada_0_4_s() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	await _salvar(d, "Ana")
	assert_eq(d.mensagem_linha1(), "Verificando...", "C1308: comeca com 3 pontos")
	d._process(0.3)
	assert_eq(d.mensagem_linha1(), "Verificando...", "C1308: antes de 0,4 s o texto nao muda")
	d._process(0.4)
	assert_eq(d.mensagem_linha1(), "Verificando", "C1308: passo 1 sem pontos")
	d._process(0.4)
	assert_eq(d.mensagem_linha1(), "Verificando.", "C1308: passo 2 com 1 ponto")
	d._process(0.4)
	assert_eq(d.mensagem_linha1(), "Verificando..", "C1308: passo 3 com 2 pontos")
	d._process(0.4)
	assert_eq(d.mensagem_linha1(), "Verificando...", "C1308: passo 4 com 3 pontos")
	d._process(0.4)
	assert_eq(d.mensagem_linha1(), "Verificando", "C1308: o ciclo recomeca")
	duplo.liberado.emit()
	await _esperar()


func test_c1309_ranking_desligado_vira_sem_conexao() -> void:
	assert_false(RankingService.ligado, "C1309: a suite roda com o ranking desligado")
	var d := ApelidoDialogo.new()
	add_child_autofree(d)
	d.fechado.connect(func(salvo: bool, apelido: String) -> void: _fechamentos.append([salvo, apelido]))
	d.abrir("")
	await _salvar(d, "Ana")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SEM_CONEXAO, "C1309: DESLIGADO -> Sem conexao")
	assert_eq(d.mensagem_linha1(), "Sem conexão.", "C1309: linha 1 do DESLIGADO")
	assert_eq(d.mensagem_linha2(), "Conecte e salve de novo.", "C1309: linha 2 do DESLIGADO")
	assert_true(d.esta_aberto(), "C1309: o dialogo segue aberto")
	assert_eq(RankingService.apelido_local(), "", "C1309: nada foi gravado")


func test_c1310_abrir_repetido_reinicia_o_estado() -> void:
	var duplo := Duplo.new()
	duplo.roteiro = [Resultado.RECUSADO]
	duplo.adiar = true
	var d := _novo(duplo)
	assert_true(d.esta_aberto(), "C1310: aberto apos abrir")
	await _salvar(d, "Palavrao")
	_tocar(d, d.rect_cancelar())
	assert_false(d.esta_aberto(), "C1310: fechado apos Cancelar")
	d.abrir("Zeca")
	assert_true(d.esta_aberto(), "C1310: aberto de novo")
	assert_eq(d.campo().text, "Zeca", "C1310: o texto volta ao apelido atual")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1310: estado reiniciado")
	assert_eq(d.mensagem_linha1(), "Esse ja e seu apelido.", "C1310: sem mensagem residual do pedido antigo")
	assert_eq(d.foco_atual(), ApelidoDialogo.Item.CAMPO, "C1310: foco no campo")
	duplo.liberado.emit()
	await _esperar()
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C1310: resposta do pedido antigo nao muda o novo")
	assert_eq(d.campo().text, "Zeca", "C1310: a resposta antiga nao mexe no campo")
	d.fechar()
	assert_false(d.esta_aberto(), "C1310: fechar() coerente com esta_aberto()")
