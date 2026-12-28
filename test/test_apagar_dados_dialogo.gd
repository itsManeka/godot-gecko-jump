extends GutTest

# Dialogo de apagar em 2 passos (ApagarDadosDialogo): retangulos do `apagar_dados.yaml`, rotulos, foco, chamadas ao servico
# e estados do resultado. O servico e um duplo roteirizado (conta chamadas; resultado adiavel por sinal).
# Origem das coordenadas: `esteira-sprites/jogos/gecko-jump/telas/apagar_dados.yaml`, `ancora: meio` em 360x640 (centro y =
# 320): placa y=-153 -> 167 (336x306, x=12); pergunta -129 -> 191 (288x64); placa_sec -59 -> 261 (288x28); Apagar `botao`
# -15 -> 305 (288x52); Cancelar `cta` 65 -> 385 (288x64). `x: 36`.
const Resultado := RankingService.ResultadoApagar
const PAINEL := Rect2(12, 167, 336, 306)
const TEXTO := Rect2(36, 191, 288, 64)
const TEXTO_SEC := Rect2(36, 261, 288, 28)
const PRIMARIO := Rect2(36, 305, 288, 52)
const CANCELAR := Rect2(36, 385, 288, 64)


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
	return [d.rect_painel(), d.rect_texto(), d.rect_texto_sec(), d.rect_primario(), d.rect_cancelar()]


func test_c1270_rotulos_e_retangulos_exatos_do_yaml_sem_mudar_entre_passos() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	var esperados: Array[Rect2] = [PAINEL, TEXTO, TEXTO_SEC, PRIMARIO, CANCELAR]
	assert_eq(_retangulos(d), esperados, "C1270: retangulos do yaml no passo 1")
	assert_eq(d.texto_linha1(), "Apagar seus dados\ndo ranking?", "C1270: passo 1 linha 1")
	assert_eq(d.texto_linha2(), "Seu recorde local fica.", "C1270: passo 1 linha 2")
	assert_eq(d.texto_primario(), "Continuar", "C1270: passo 1 primario")
	assert_eq(d.texto_cancelar(), "Cancelar", "C1270: passo 1 cancelar")
	_para_o_passo_2(d)
	assert_eq(d.texto_linha1(), "Isso não tem volta.", "C1270: passo 2 linha 1")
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


func test_c1698_placa_336x306_cancelar_cta_288x64_maior_que_apagar_288x52_e_pergunta_em_2_linhas() -> void:
	var d := _novo(Duplo.new())
	assert_eq(d.rect_painel(), PAINEL, "C1698: placa 336x306")
	assert_eq(d.rect_cancelar().size, Vector2(288, 64), "C1698: Cancelar cta 288x64")
	assert_eq(d.rect_primario().size, Vector2(288, 52), "C1698: Apagar botao 288x52")
	assert_gt(d.rect_cancelar().size.y, d.rect_primario().size.y, "C1698: Cancelar maior que Apagar")
	assert_eq(d.rect_cancelar().position.x, 36.0, "C1698: Cancelar em x=36")
	assert_eq(d.rect_primario().position.x, 36.0, "C1698: Apagar em x=36")
	assert_gte(d.rect_cancelar().position.y - d.rect_primario().end.y, 8.0, "C1698: vao >= 8 entre Apagar e Cancelar")
	assert_eq(d.rect_texto_sec(), TEXTO_SEC, "C1698: 'Seu recorde local fica.' em placa_sec")
	assert_eq(d.texto_linha2(), "Seu recorde local fica.", "C1698: a linha secundaria do passo 1")
	assert_eq((d._texto_sec as Label).text, "Seu recorde local fica.", "C1698: o rotulo placa_sec mostra o recorde")
	assert_eq(d.texto_linha1().split("\n").size(), 2, "C1698: a pergunta tem 2 linhas")
	var pergunta: Label = d._texto
	assert_eq(pergunta.text.split("\n").size(), 2, "C1698: o rotulo da pergunta tem 2 linhas")
	assert_lte(pergunta.get_minimum_size().y, d.rect_texto().size.y, "C1698: as 2 linhas da pergunta cabem sem corte")
	assert_lte(pergunta.get_minimum_size().x, d.rect_texto().size.x, "C1698: a linha mais larga da pergunta cabe nos 288")


func test_c1699_foco_inicial_em_cancelar_enter_no_foco_inicial_nao_apaga_e_apagar_so_por_foco_explicito() -> void:
	var duplo := Duplo.new()
	var d := _novo(duplo)
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1699: foco inicial em Cancelar")
	assert_true(d.tratar_evento(_acao("ui_accept")), "C1699: aceitar consumido")
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1699: aceitar no foco inicial nao apaga")
	assert_false(d.esta_aberta(), "C1699: aceitar no foco inicial cancela")
	d.abrir()
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1699: reabrir volta o foco inicial a Cancelar")
	# Apagar so por foco explicito: cima/baixo leva ao primario e o aceitar o avanca; o pedido so sai no 2o aceitar
	d.tratar_evento(_acao("ui_up"))
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.PRIMARIO, "C1699: o foco explicito chega ao Apagar/Continuar")
	d.tratar_evento(_acao("ui_accept"))
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1699: Continuar nao apaga")
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.CONFIRMACAO, "C1699: Continuar leva a confirmacao")
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.CANCELAR, "C1699: a confirmacao abre com o foco em Cancelar")
	d.tratar_evento(_acao("ui_accept"))
	await _esperar()
	assert_eq(duplo.chamadas, 0, "C1699: aceitar na confirmacao com o foco inicial cancela, nao apaga")


func test_c1700_desligado_usa_cor_e_textura_do_kit_e_as_3_telas_ficam_na_safe_area_com_alvos_de_48() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.APAGANDO, "C1700: pedido em voo")
	var painel: Panel = d._botao_paineis[ApagarDadosDialogo.Item.PRIMARIO]
	var rotulo: Label = d._botao_rotulos[ApagarDadosDialogo.Item.PRIMARIO]
	assert_eq((painel.get_theme_stylebox("panel") as StyleBoxTexture).texture, UiHelpers.kit().textura_peca("botao", "desligado"), "C1700: Apagar desligado usa a textura do kit")
	assert_eq(rotulo.get_theme_color("font_color"), UiHelpers.cor_rotulo("rotulo", true), "C1700: rotulo desligado usa UiKit.cor_desligado")
	assert_ne(UiHelpers.cor_rotulo("rotulo", true), UiHelpers.cor_rotulo("rotulo", false), "C1700: o kit tem cor_desligado diferente da cor normal")
	duplo.liberado.emit()
	await _esperar()
	var casos: Array[Array] = [[Vector2(360, 640), Rect2(0, 0, 360, 640)], [Vector2(360, 800), Rect2(0, 40, 360, 740)]]
	for caso in casos:
		var safe: Rect2 = caso[1]
		var apagar := ApagarDadosDialogo.new()
		add_child_autofree(apagar)
		apagar.aplicar_layout(caso[0], safe)
		var apelido := ApelidoDialogo.new()
		add_child_autofree(apelido)
		apelido.aplicar_layout(caso[0], safe)
		var privacidade := PrivacidadeScreen.new()
		add_child_autofree(privacidade)
		privacidade.aplicar_layout(caso[0], safe)
		var placas: Array[Rect2] = [apagar.rect_painel(), apelido.rect_painel(), privacidade.rect_painel()]
		for placa in placas:
			assert_true(safe.encloses(placa), "C1700: placa %s dentro da safe area %s" % [str(placa), str(safe)])
		var alvos: Array[Rect2] = [
			apagar.rect_primario(), apagar.rect_cancelar(), apelido.rect_campo(), apelido.rect_salvar(), apelido.rect_cancelar(),
			privacidade.rect_apelido(), privacidade.rect_politica(), privacidade.rect_apagar(), privacidade.rect_voltar(),
		]
		for alvo in alvos:
			assert_gte(alvo.size.x, 48.0, "C1700: alvo %s >= 48 de largura" % str(alvo))
			assert_gte(alvo.size.y, 48.0, "C1700: alvo %s >= 48 de altura" % str(alvo))
		assert_gte(apagar.rect_cancelar().position.y - apagar.rect_primario().end.y, 8.0, "C1700: vao >= 8 em Apagar dados")
		assert_gte(apelido.rect_cancelar().position.y - apelido.rect_salvar().end.y, 8.0, "C1700: vao >= 8 em Apelido")
		assert_gte(privacidade.rect_politica().position.y - privacidade.rect_apelido().end.y, 8.0, "C1700: vao >= 8 em Privacidade")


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
	assert_eq(d.texto_linha1(), "Sem conexão", "C1274: linha 1 sem conexao")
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
	# A saida apaga o dialogo em `sai_tela.ms` (f752 T6): depois dela ele esta escondido
	await wait_process_frames(100)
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
	assert_eq(d.texto_linha1(), "Sem conexão", "C1277: linha 1 do DESLIGADO")


func _dialogo_com(resultado: int) -> ApagarDadosDialogo:
	var duplo := Duplo.new()
	duplo.roteiro = [resultado]
	var d := _novo(duplo)
	await _apagar_mesmo(d)
	return d


func _retangulos_dos_nos(d: ApagarDadosDialogo) -> Array[Rect2]:
	var rects: Array[Rect2] = _retangulos(d)
	var nos: Array = [d._painel, d._texto, d._texto_sec]
	nos.append_array(d._molduras)
	nos.append_array(d._botao_paineis)
	for no: Control in nos:
		rects.append(Rect2(no.position, no.size))
	return rects


func test_c9936_conta_caiu_pede_para_entrar_de_novo_com_so_o_ok_e_fecha_sem_apagou() -> void:
	var d := await _dialogo_com(Resultado.CONTA_CAIU)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.CONTA_CAIU, "C9936: estado")
	assert_eq(d.texto_linha1(), "Entre de novo na conta", "C9936: linha 1")
	assert_eq(d.texto_linha2(), "Nada foi apagado.", "C9936: linha 2")
	assert_eq(d.texto_primario(), "OK", "C9936: primario OK")
	assert_false(d.item_visivel(ApagarDadosDialogo.Item.CANCELAR), "C9936: Cancelar fora")
	assert_false((d._botao_paineis[ApagarDadosDialogo.Item.CANCELAR] as Panel).visible, "C9936: painel do Cancelar invisivel")
	assert_eq(d.foco_atual(), ApagarDadosDialogo.Item.PRIMARIO, "C9936: foco no OK")
	_tocar(d, d.rect_primario())
	assert_false(d.esta_aberta(), "C9936: OK fecha")
	assert_eq(_fechamentos, [false] as Array[bool], "C9936: OK emite fechado(false)")
	_fechamentos.clear()
	var e := await _dialogo_com(Resultado.CONTA_CAIU)
	assert_true(e.tratar_evento(_acao("pause")), "C9936: Esc consumido")
	assert_false(e.esta_aberta(), "C9936: Esc fecha")
	assert_eq(_fechamentos, [false] as Array[bool], "C9936: Esc emite fechado(false)")


func test_c9937_texto_de_conta_caiu_cabe_na_placa_sem_mudar_retangulo() -> void:
	var d := await _dialogo_com(Resultado.CONTA_CAIU)
	for rotulo: Label in [d._texto, d._texto_sec]:
		var config: LabelSettings = rotulo.label_settings
		var fonte: Font = config.font if config != null and config.font != null else rotulo.get_theme_font("font")
		var tamanho: int = config.font_size if config != null else rotulo.get_theme_font_size("font_size")
		var largura: float = fonte.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
		assert_gt(largura, 0.0, "C9937: '%s' medido" % rotulo.text)
		assert_lte(largura, d.rect_texto().size.x, "C9937: '%s' cabe na largura do texto" % rotulo.text)
	var erro := await _dialogo_com(Resultado.ERRO_SERVIDOR)
	assert_eq(_retangulos_dos_nos(d), _retangulos_dos_nos(erro), "C9937: nenhum retangulo muda")


func test_servico_sem_apagar_meus_dados_vira_servidor_com_problema_sem_erro_de_engine() -> void:
	var d := ApagarDadosDialogo.new()
	add_child_autofree(d)
	d.servico = RefCounted.new()
	d.abrir()
	await _apagar_mesmo(d)
	assert_eq(d.estado_atual(), ApagarDadosDialogo.Estado.ERRO_SERVIDOR, "servico sem o metodo: ERRO_SERVIDOR")
	assert_eq(d.texto_linha1(), "Servidor com problema", "servico sem o metodo: texto de erro de servidor")
