extends GutTest

# Dialogo de apagar em 2 passos (ApagarDadosDialogo): retangulos e rotulos das tabelas 8.4/8.5, foco, chamadas ao servico
# e estados do resultado. O servico e um duplo roteirizado (conta chamadas; resultado adiavel por sinal).
const Resultado := RankingService.ResultadoApagar
const PAINEL := Rect2(8, 206, 344, 230)
const TEXTO := Rect2(32, 222, 296, 68)
const PRIMARIO := Rect2(32, 302, 296, 52)
const CANCELAR := Rect2(32, 366, 296, 52)


class Duplo:
	extends RefCounted
	signal liberado
	var chamadas: int = 0
	# Resultado da chamada N (a ultima se faltar); adiar = espera `liberado` antes de devolver.
	var roteiro: Array[int] = [RankingService.ResultadoApagar.APAGADO]
	var adiar: bool = false

	func apagar_meus_dados() -> int:
		chamadas += 1
		var indice := mini(chamadas, roteiro.size()) - 1
		if adiar:
			await liberado
		return roteiro[indice]


var _fechamentos: Array[bool] = []


func before_each() -> void:
	_fechamentos.clear()


func _novo(duplo: Duplo) -> ApagarDadosDialogo:
	var d := ApagarDadosDialogo.new()
	add_child_autofree(d)
	d.servico = duplo
	d.fechado.connect(func(apagou: bool) -> void: _fechamentos.append(apagou))
	d.abrir()
	return d


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar(d: ApagarDadosDialogo, r: Rect2) -> void:
	d.tratar_evento(_toque(r.get_center(), true))
	d.tratar_evento(_toque(r.get_center(), false))


# Espera o `call_deferred` do pedido e a resposta do duplo.
func _esperar() -> void:
	await wait_process_frames(2)


func _para_o_passo_2(d: ApagarDadosDialogo) -> void:
	_tocar(d, d.rect_primario())


func _apagar_mesmo(d: ApagarDadosDialogo) -> void:
	_tocar(d, d.rect_primario())
	_tocar(d, d.rect_primario())
	await _esperar()


func _retangulos(d: ApagarDadosDialogo) -> Array[Rect2]:
	return [d.rect_painel(), d.rect_texto(), d.rect_primario(), d.rect_cancelar()]


func test_c1270_rotulos_e_retangulos_exatos_das_tabelas_8_4_e_8_5_sem_mudar_entre_passos() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	var esperados: Array[Rect2] = [PAINEL, TEXTO, PRIMARIO, CANCELAR]
	assert_eq(_retangulos(d), esperados, "C1270: retangulos da 8.4 no passo 1")
	assert_eq(d.texto_linha1(), "Apagar dados do ranking?", "C1270: passo 1 linha 1")
	assert_eq(d.texto_linha2(), "Seu recorde local fica.", "C1270: passo 1 linha 2")
	assert_eq(d.texto_primario(), "Continuar", "C1270: passo 1 primario")
	assert_eq(d.texto_cancelar(), "Cancelar", "C1270: passo 1 cancelar")
	_para_o_passo_2(d)
	assert_eq(d.texto_linha1(), "Isso nao tem volta.", "C1270: passo 2 linha 1")
	assert_eq(d.texto_linha2(), "Seu recorde local fica.", "C1270: passo 2 linha 2")
	assert_eq(d.texto_primario(), "Apagar mesmo", "C1270: passo 2 primario")
	assert_eq(_retangulos(d), esperados, "C1270: nenhum retangulo muda no passo 2")
	_tocar(d, d.rect_primario())
	await _esperar()
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.APAGANDO, "C1270: pedido em voo")
	assert_eq(d.texto_linha1(), "Apagando...", "C1270: apagando linha 1")
	assert_eq(d.texto_linha2(), "Aguarde.", "C1270: apagando linha 2")
	assert_eq(d.texto_primario(), "Apagar mesmo", "C1270: apagando primario")
	assert_false(d.item_habilitado(ApagarDadosDialogo.Item.PRIMARIO), "C1270: primario disabled em Apagando")
	assert_true(d.item_habilitado(ApagarDadosDialogo.Item.CANCELAR), "C1270: Cancelar habilitado em Apagando")
	assert_eq(_retangulos(d), esperados, "C1270: nenhum retangulo muda em Apagando")
	duplo.liberado.emit()
	await _esperar()
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "C1270: sucesso")
	assert_eq(_retangulos(d), esperados, "C1270: nenhum retangulo muda no sucesso")
	assert_eq(d.texto_primario(), "OK", "C1270: sucesso primario OK")
	assert_eq(d.texto_linha2(), "Seu recorde local fica.", "C1270: sucesso linha 2")


func test_c1271_foco_inicial_e_cancelar_e_ui_accept_cancela_sem_chamar_o_servico() -> void:
	var duplo := Duplo.new()
	var d := _novo(duplo)
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1271: foco inicial no Cancelar no passo 1")
	_para_o_passo_2(d)
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1271: foco no Cancelar no passo 2")
	d.abrir()
	assert_true(d.tratar_evento(_acao("ui_accept")), "C1271: ui_accept consumido")
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1271: ui_accept no foco inicial NAO chama o servico")
	assert_false(d.esta_aberta(), "C1271: ui_accept no foco inicial fecha o dialogo")
	assert_eq(_fechamentos.count(false), 1, "C1271: ui_accept emite fechado(apagou=false) 1x")


func test_c1272_continuar_e_apagar_mesmo_chama_o_servico_1x_e_cancelar_nunca_chama() -> void:
	var duplo := Duplo.new()
	var d := _novo(duplo)
	_para_o_passo_2(d)
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1272: Continuar nao chama o servico")
	_tocar(d, d.rect_primario())
	await _esperar()
	assert_eq(duplo.chamadas, 1, "C1272: Continuar -> Apagar mesmo chama o servico exatamente 1x")
	var no_passo_1 := Duplo.new()
	var d1 := _novo(no_passo_1)
	_tocar(d1, d1.rect_cancelar())
	await _esperar()
	assert_eq(no_passo_1.chamadas, 0, "C1272: Cancelar no passo 1 nunca chama o servico")
	assert_false(d1.esta_aberta(), "C1272: Cancelar no passo 1 fecha")
	var no_passo_2 := Duplo.new()
	var d2 := _novo(no_passo_2)
	_para_o_passo_2(d2)
	_tocar(d2, d2.rect_cancelar())
	await _esperar()
	assert_eq(no_passo_2.chamadas, 0, "C1272: Cancelar no passo 2 nunca chama o servico")
	assert_false(d2.esta_aberta(), "C1272: Cancelar no passo 2 fecha")


func test_c1273_apagado_vai_ao_sucesso_sem_cancelar_e_ok_fecha_com_apagou_true() -> void:
	var duplo := Duplo.new()
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "C1273: APAGADO -> Sucesso")
	assert_eq(d.texto_linha1(), "Dados apagados.", "C1273: texto do sucesso")
	assert_false(d.item_visivel(ApagarDadosDialogo.Item.CANCELAR), "C1273: Cancelar oculto no sucesso")
	assert_true(d.esta_aberta(), "C1273: o sucesso mantem o dialogo aberto ate o OK")
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.PRIMARIO, "C1273: foco no OK sem Cancelar")
	_tocar(d, d.rect_cancelar())
	assert_true(d.esta_aberta(), "C1273: toque onde estava o Cancelar nao fecha")
	_tocar(d, d.rect_primario())
	assert_false(d.esta_aberta(), "C1273: OK fecha")
	assert_eq(_fechamentos.count(true), 1, "C1273: OK emite fechado(apagou=true) 1x")
	assert_eq(_fechamentos.size(), 1, "C1273: nenhum outro fechado emitido")


func test_c1274_sem_conexao_e_erro_de_servidor_mostram_nada_foi_apagado_com_cancelar_habilitado() -> void:
	var rede := Duplo.new()
	rede.roteiro = [Resultado.SEM_CONEXAO]
	var d := _novo(rede)
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.SEM_CONEXAO, "C1274: SEM_CONEXAO -> estado Sem conexao")
	assert_eq(d.texto_linha1(), "Sem conexao", "C1274: linha 1 sem conexao")
	assert_eq(d.texto_linha2(), "Nada foi apagado.", "C1274: linha 2 sem conexao")
	assert_eq(d.texto_primario(), "Tentar de novo", "C1274: primario sem conexao")
	assert_true(d.item_habilitado(ApagarDadosDialogo.Item.CANCELAR), "C1274: Cancelar habilitado sem conexao")
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1274: foco no Cancelar sem conexao")
	var servidor := Duplo.new()
	servidor.roteiro = [Resultado.ERRO_SERVIDOR]
	var e := _novo(servidor)
	await _apagar_mesmo(e)
	assert_eq(e.estado_atual(), ApagarDadosDialogo.Estado.ERRO_SERVIDOR, "C1274: ERRO_SERVIDOR -> estado Erro")
	assert_eq(e.texto_linha1(), "Servidor com problema", "C1274: linha 1 erro de servidor")
	assert_eq(e.texto_linha2(), "Nada foi apagado.", "C1274: linha 2 erro de servidor")
	assert_eq(e.texto_primario(), "Tentar de novo", "C1274: primario erro de servidor")
	assert_true(e.item_habilitado(ApagarDadosDialogo.Item.CANCELAR), "C1274: Cancelar habilitado no erro")
	assert_eq(e.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1274: foco no Cancelar no erro")


func test_c1275_tentar_de_novo_chama_o_servico_de_novo_sem_voltar_ao_passo_1() -> void:
	var duplo := Duplo.new()
	duplo.roteiro = [Resultado.SEM_CONEXAO, Resultado.APAGADO]
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	assert_eq(duplo.chamadas, 1, "C1275: 1 chamada antes do retry")
	_tocar(d, d.rect_primario())
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.APAGANDO, "C1275: Tentar de novo volta a Apagando, nao ao passo 1")
	await _esperar()
	assert_eq(duplo.chamadas, 2, "C1275: Tentar de novo chama o servico de novo (2 chamadas no total)")
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.SUCESSO, "C1275: o retry com sucesso leva ao Sucesso")


func test_c1276_resposta_de_sucesso_depois_do_cancelar_nao_reabre_o_dialogo() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.APAGANDO, "C1276: pedido em voo")
	_tocar(d, d.rect_cancelar())
	assert_false(d.esta_aberta(), "C1276: Cancelar em Apagando fecha")
	duplo.liberado.emit()
	await _esperar()
	assert_false(d.esta_aberta(), "C1276: a resposta atrasada nao reabre o dialogo")
	assert_false(d.visible, "C1276: o dialogo segue escondido")
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.APAGANDO, "C1276: a resposta atrasada nao muda o estado")
	assert_eq(_fechamentos.size(), 1, "C1276: so o fechamento do Cancelar, nenhum outro fechado")
	assert_eq(_fechamentos.count(true), 0, "C1276: nenhum fechado(apagou=true) apos o Cancelar")


func test_c1277_desligado_recebido_mesmo_assim_mostra_sem_conexao() -> void:
	var duplo := Duplo.new()
	duplo.roteiro = [Resultado.DESLIGADO]
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.SEM_CONEXAO, "C1277: DESLIGADO -> Sem conexao")
	assert_eq(d.texto_linha1(), "Sem conexao", "C1277: linha 1 do DESLIGADO")


func test_servico_sem_apagar_meus_dados_vira_servidor_com_problema_sem_erro_de_engine() -> void:
	var d := ApagarDadosDialogo.new()
	add_child_autofree(d)
	d.servico = RefCounted.new()
	d.abrir()
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.ERRO_SERVIDOR, "servico sem o metodo: ERRO_SERVIDOR")
	assert_eq(d.texto_linha1(), "Servidor com problema", "servico sem o metodo: texto de erro de servidor")
