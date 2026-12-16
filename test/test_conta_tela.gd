extends GutTest

# Telas de conta (ContaTela): menu Conta, Entrar, Criar conta e Recuperar senha. Medidas de `esteira-sprites/jogos/gecko-jump/
# telas/{conta,entrar,criar_conta,recuperar_senha}.yaml`, `ancora: meio` em 360x640 (y0 = floor((640 - altura) / 2)).
# Duas formas de servico: o `Duplo` (roteirizado, conta chamadas) e o `RankingService` real ligado ao transporte falso.
# Cenarios C2137 a C2142.

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_AUTOMACAO := {"gut": true, "display": "windows", "game_bot_spec": "", "webdriver": true}
const APELIDO_USER := "user://gecko_t8_apelido_teste.cfg"
const ENVIADO_USER := "user://gecko_t8_enviado_teste.cfg"
const SENHA_FIXTURE := "S3nh4-Un1ca!"
const EMAIL_NOVO := "novo@falso.test"

const PAINEL_CONTA := Rect2(16, 148, 328, 344)
const TITULO_CONTA := Rect2(16, 164, 328, 56)
const PAINEL_ENTRAR := Rect2(16, 71, 328, 498)
const PAINEL_CRIAR := Rect2(16, 101, 328, 438)
const PAINEL_RECUPERAR := Rect2(16, 96, 328, 448)

var _dir: String = ""
var _fechamentos: Array = []
var _recorde_arquivo: String = ""


class Duplo:
	extends RefCounted
	signal liberado
	var ligado: bool = true
	var adiar: bool = false
	var chamadas: int = 0
	var emails: Array[String] = []
	# email -> error_code ("" ou ausente = sucesso)
	var falhas: Dictionary = {}
	var verificado: bool = true

	func entrar_email(email: String, _senha: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func criar_conta_email(email: String, _senha: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func recuperar_senha(email: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func conta() -> Dictionary:
		return {"email_verified": verificado, "is_real_account": true}

	func _responder(email: String) -> ChumGamesAuth.AccountResult:
		chamadas += 1
		emails.append(email)
		if adiar:
			await liberado
		var codigo: String = String(falhas.get(email, ""))
		if codigo.is_empty():
			return ChumGamesAuth.AccountResult.success()
		return ChumGamesAuth.AccountResult.failure(codigo)


class Teclado:
	extends RefCounted
	var aberto: bool = false

	func consulta() -> bool:
		return aberto


func before_each() -> void:
	_fechamentos.clear()
	_dir = OS.get_temp_dir().path_join("gecko_t8_conta_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_recorde_arquivo = _dir.path_join("best_score.cfg")


func after_each() -> void:
	ChumGames.configure(null)
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)
	for caminho: String in [APELIDO_USER, APELIDO_USER + ".tmp", ENVIADO_USER, ENVIADO_USER + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	RankingDadosLocais.restaurar_lista()


# RankingService real ligado ao transporte falso (`?ranking=falso`), com o estado de conta pedido (null = sessao legada).
func _servico_falso(raw_conta: Variant = null) -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_AUTOMACAO
	servico.fonte_modo_falso = func() -> Variant: return "falso"
	servico.fonte_modo_conta = func() -> Variant: return raw_conta
	servico.is_debug = true
	servico.caminho_config = _dir.path_join("nao_existe.cfg")
	servico.caminhos_iniciais = {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	servico.caminho_apelido = APELIDO_USER
	servico.caminho_enviado = ENVIADO_USER
	servico.aviso = func(_mensagem: String) -> void: pass
	servico.fonte_stores = func() -> Dictionary: return {"classico": BestScoreStore.new(_recorde_arquivo)}
	add_child_autofree(servico)
	return servico


# RankingService com o ranking desligado (sem o seam falso, sob automacao).
func _servico_desligado() -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_AUTOMACAO
	servico.fonte_modo_falso = func() -> Variant: return null
	servico.aviso = func(_mensagem: String) -> void: pass
	add_child_autofree(servico)
	return servico


func _nova(alvo: Object, passo: int = ContaFluxo.Passo.CONTA, teclado: Teclado = null) -> ContaTela:
	var tela := ContaTela.new()
	add_child_autofree(tela)
	tela.servico = alvo
	if teclado != null:
		tela.teclado_aberto = teclado.consulta
	tela.fechado.connect(func(concluida: bool) -> void: _fechamentos.append(concluida))
	tela.abrir(passo)
	return tela


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar(tela: ContaTela, r: Rect2) -> void:
	tela.tratar_evento(_toque(r.get_center(), true))
	tela.tratar_evento(_toque(r.get_center(), false))


func _digitar(campo: LineEdit, texto: String) -> void:
	campo.text = ""
	campo.insert_text_at_caret(texto)
	campo.text_changed.emit(campo.text)


# Espera o `call_deferred` do pedido e a resposta (o falso responde na hora, mas o addon passa por alguns quadros).
func _esperar_envio(tela: ContaTela) -> void:
	await wait_process_frames(2)
	var tentativas := 0
	while tela.estado() == ContaFluxo.Estado.ENVIANDO and tentativas < 60:
		await wait_process_frames(1)
		tentativas += 1


func _preencher(tela: ContaTela, email: String, senha: String = "") -> void:
	_digitar(tela.campo_email(), email)
	if tela.item_visivel(ContaTela.Item.CAMPO_SENHA):
		_digitar(tela.campo_senha(), senha)


func _textos_dos_labels(tela: ContaTela) -> Array[String]:
	var textos: Array[String] = []
	for no: Node in tela.find_children("*", "Label", true, false):
		textos.append((no as Label).text)
	return textos


func test_conta_abre_com_titulo_e_botoes_nas_medidas_do_yaml() -> void:
	var tela := _nova(Duplo.new())
	assert_eq(tela.layer, 12, "camada 12, abaixo do dialogo de apelido (14)")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "abre no menu de Conta")
	assert_eq(tela.rect_painel(), PAINEL_CONTA, "placa 328x344 centrada")
	assert_eq(tela.rect_titulo(), TITULO_CONTA, "titulo 328x56")
	assert_eq(tela.texto_titulo(), "Conta", "titulo")
	assert_eq(tela.rect_acao(ContaTela.Acao.IR_ENTRAR), Rect2(36, 236, 288, 52), "Entrar com e-mail")
	assert_eq(tela.rect_acao(ContaTela.Acao.IR_CRIAR), Rect2(36, 296, 288, 52), "Criar conta")
	assert_eq(tela.rect_acao(ContaTela.Acao.GOOGLE), Rect2(36, 356, 288, 52), "Entrar com Google")
	assert_eq(tela.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 424, 288, 52), "Voltar depois do vao maior")
	assert_false(tela.item_visivel(ContaTela.Item.CAMPO_EMAIL), "o menu nao tem campo")


func test_entrar_criar_e_recuperar_tem_as_pecas_nas_medidas_do_yaml() -> void:
	var entrar := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	assert_eq(entrar.rect_painel(), PAINEL_ENTRAR, "Entrar: placa 328x498")
	assert_eq(entrar.rect_item(ContaTela.Item.CAMPO_EMAIL), Rect2(36, 169, 288, 52), "Entrar: campo de e-mail")
	assert_eq(entrar.rect_item(ContaTela.Item.CAMPO_SENHA), Rect2(36, 257, 288, 52), "Entrar: campo de senha")
	assert_eq(entrar.rect_erro(), Rect2(36, 321, 288, 28), "Entrar: linha de erro")
	assert_eq(entrar.rect_acao(ContaTela.Acao.SUBMETER), Rect2(36, 365, 288, 64), "Entrar: cta 288x64")
	assert_eq(entrar.rect_acao(ContaTela.Acao.ESQUECI), Rect2(36, 441, 288, 52), "Entrar: Esqueci a senha")
	assert_eq(entrar.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 501, 288, 52), "Entrar: Voltar")
	var criar := _nova(Duplo.new(), ContaFluxo.Passo.CRIAR)
	assert_eq(criar.rect_painel(), PAINEL_CRIAR, "Criar: placa 328x438")
	assert_eq(criar.rect_acao(ContaTela.Acao.SUBMETER), Rect2(36, 395, 288, 64), "Criar: cta")
	assert_eq(criar.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 471, 288, 52), "Criar: Voltar")
	assert_eq(criar.slot_da_acao(ContaTela.Acao.ESQUECI), -1, "Criar nao tem Esqueci a senha")
	var recuperar := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	assert_eq(recuperar.rect_painel(), PAINEL_RECUPERAR, "Recuperar: placa 328x448")
	assert_eq(recuperar.rect_dica(), Rect2(36, 166, 288, 28), "Recuperar: dica")
	assert_eq(recuperar.rect_item(ContaTela.Item.CAMPO_EMAIL), Rect2(36, 202, 288, 52), "Recuperar: campo")
	assert_eq(recuperar.rect_acao(ContaTela.Acao.SUBMETER), Rect2(36, 270, 288, 64), "Recuperar: Enviar")
	assert_eq(recuperar.rect_aviso(), Rect2(36, 356, 288, 84), "Recuperar: aviso")
	assert_eq(recuperar.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 468, 288, 52), "Recuperar: Voltar")
	assert_false(recuperar.item_visivel(ContaTela.Item.CAMPO_SENHA), "Recuperar nao pede senha")


func test_c2137_campo_de_senha_e_secret_em_entrar_e_criar() -> void:
	var entrar := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	assert_true(entrar.campo_senha().secret, "C2137: senha mascarada em Entrar")
	assert_false(entrar.campo_email().secret, "C2137: o e-mail nao e mascarado")
	var criar := _nova(Duplo.new(), ContaFluxo.Passo.CRIAR)
	assert_true(criar.campo_senha().secret, "C2137: senha mascarada em Criar conta")
	assert_true(criar.item_visivel(ContaTela.Item.CAMPO_SENHA), "C2137: o campo de senha aparece em Criar")


func test_c2138_passo_conta_tem_entrar_criar_google_voltar_acionaveis_com_alvo_minimo() -> void:
	var tela := _nova(Duplo.new())
	watch_signals(tela)
	for acao: int in [ContaTela.Acao.IR_ENTRAR, ContaTela.Acao.IR_CRIAR, ContaTela.Acao.GOOGLE, ContaTela.Acao.VOLTAR]:
		var slot := tela.slot_da_acao(acao)
		assert_ne(slot, -1, "C2138: botao presente (acao %d)" % acao)
		var r := tela.rect_acao(acao)
		assert_true(tela.item_habilitado(ContaTela.Item.BOTAO_0 + slot), "C2138: botao acionavel (acao %d)" % acao)
		assert_gte(r.size.y, 48.0, "C2138: alvo >= 48 px de altura (acao %d)" % acao)
		assert_gte(r.size.x, 48.0, "C2138: alvo >= 48 px de largura (acao %d)" % acao)
	assert_eq(tela.texto_base_botao(ContaTela.Acao.IR_ENTRAR), "Entrar com e-mail", "C2138: texto de Entrar")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.IR_CRIAR), "Criar conta", "C2138: texto de Criar")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.GOOGLE), "Entrar com Google", "C2138: texto de Google")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.VOLTAR), "Voltar", "C2138: texto de Voltar")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	assert_signal_emitted_with_parameters(tela, "passo_pedido", [ContaFluxo.Passo.GOOGLE])
	_tocar(tela, tela.rect_acao(ContaTela.Acao.IR_ENTRAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.ENTRAR, "C2138: Entrar com e-mail abre o passo Entrar")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2138: Voltar do formulario volta ao menu")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.IR_CRIAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CRIAR, "C2138: Criar conta abre o passo Criar")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(_fechamentos, [false], "C2138: Voltar no menu fecha (continuar sem conta)")
	assert_false(tela.esta_aberta(), "C2138: tela fechada")


func test_c2139_voltar_fica_acionavel_com_envio_pendente_e_com_ranking_desligado() -> void:
	var duplo := Duplo.new()
	duplo.adiar = true
	var tela := _nova(duplo, ContaFluxo.Passo.ENTRAR)
	_preencher(tela, "conta@falso.test", "senha123")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_eq(tela.estado(), ContaFluxo.Estado.ENVIANDO, "C2139: envio pendente")
	var voltar := ContaTela.Item.BOTAO_0 + tela.slot_da_acao(ContaTela.Acao.VOLTAR)
	var principal := ContaTela.Item.BOTAO_0 + tela.slot_da_acao(ContaTela.Acao.SUBMETER)
	assert_true(tela.item_habilitado(voltar), "C2139: Voltar acionavel com o envio pendente")
	assert_false(tela.item_habilitado(principal), "C2139: a acao principal espera o envio")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2139: Voltar sai do formulario sem esperar a rede")
	assert_ne(tela.estado(), ContaFluxo.Estado.ENVIANDO, "C2139: o envio abandonado nao prende a tela")
	duplo.liberado.emit()
	await wait_process_frames(2)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2139: a resposta tardia nao muda o passo")
	assert_eq(tela.texto_erro(), "", "C2139: a resposta tardia nao deixa erro")
	var desligado := _nova(_servico_desligado(), ContaFluxo.Passo.ENTRAR)
	_preencher(desligado, "conta@falso.test", "senha123")
	_tocar(desligado, desligado.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(desligado)
	assert_eq(desligado.texto_erro(), "! " + ContaErros.texto("NOT_CONFIGURED"), "C2139: ranking desligado mostra o aviso")
	var voltar_desligado := ContaTela.Item.BOTAO_0 + desligado.slot_da_acao(ContaTela.Acao.VOLTAR)
	assert_true(desligado.item_habilitado(voltar_desligado), "C2139: Voltar acionavel com o ranking desligado")
	_tocar(desligado, desligado.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(desligado.passo(), ContaFluxo.Passo.CONTA, "C2139: Voltar funciona com o ranking desligado")
	var menu := _nova(_servico_desligado())
	var voltar_menu := ContaTela.Item.BOTAO_0 + menu.slot_da_acao(ContaTela.Acao.VOLTAR)
	assert_true(menu.item_habilitado(voltar_menu), "C2139: continuar sem conta acionavel no menu com ranking desligado")


func test_c2140_recuperar_senha_responde_igual_para_email_com_e_sem_conta_e_avisa_do_link() -> void:
	var duplo := Duplo.new()
	duplo.falhas = {"nao@existe.test": "EMAIL_NOT_FOUND"}
	var tela := _nova(duplo, ContaFluxo.Passo.RECUPERAR)
	assert_true(tela.texto_aviso().replace("\n", " ").contains("fora do jogo"), "C2140: aviso do link fora do jogo presente")
	_preencher(tela, "conta@falso.test")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	var com_conta := tela.texto_dica()
	var estado_com_conta := tela.estado()
	assert_eq(estado_com_conta, ContaFluxo.Estado.SUCESSO, "C2140: e-mail com conta responde com sucesso")
	_preencher(tela, "nao@existe.test")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_eq(tela.estado(), estado_com_conta, "C2140: e-mail sem conta tem o mesmo estado")
	assert_eq(tela.texto_dica(), com_conta, "C2140: texto de resposta IDENTICO para e-mail sem conta")
	assert_eq(tela.texto_erro(), "", "C2140: nenhum erro revela que o e-mail nao tem conta")
	assert_eq(duplo.emails, ["conta@falso.test", "nao@existe.test"], "C2140: os dois pedidos chegaram ao servico")
	assert_true(tela.texto_aviso().replace("\n", " ").contains("fora do jogo"), "C2140: aviso presente depois da resposta")
	var falso := _nova(_servico_falso(), ContaFluxo.Passo.RECUPERAR)
	_preencher(falso, RankingBackendFalso.CONTA_EXISTENTE_EMAIL)
	_tocar(falso, falso.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(falso)
	assert_eq(falso.texto_dica(), com_conta, "C2140: pelo transporte falso a resposta e a mesma")
	_preencher(falso, "naoexiste@falso.test")
	_tocar(falso, falso.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(falso)
	assert_eq(falso.texto_dica(), com_conta, "C2140: pelo transporte falso, e-mail sem conta tem a mesma resposta")
	assert_eq(falso.texto_erro(), "", "C2140: pelo transporte falso, sem erro para e-mail sem conta")


func test_c2141_entrar_nao_avisa_de_recorde_e_o_recorde_local_fica_intacto() -> void:
	var store := BestScoreStore.new(_recorde_arquivo)
	store.save_best(42)
	var tela := _nova(_servico_falso("real"), ContaFluxo.Passo.ENTRAR)
	for texto: String in _textos_dos_labels(tela):
		assert_false(texto.to_lower().contains("recorde"), "C2141: nenhum texto de Entrar fala de recorde: %s" % texto)
	_preencher(tela, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, RankingBackendFalso.CONTA_EXISTENTE_SENHA)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	await wait_process_frames(2)
	assert_eq(store.load_best(), 42, "C2141: o recorde local fica igual depois de entrar")
	for texto: String in _textos_dos_labels(tela):
		assert_false(texto.to_lower().contains("recorde"), "C2141: nenhum texto fala de recorde depois de entrar")
	assert_eq(_fechamentos, [true], "C2141: conta pronta (verificada, com apelido) fecha como concluida")


func test_c2142_erro_de_entrada_mostra_o_texto_do_jogo_mantem_o_email_e_nao_guarda_a_senha() -> void:
	var tela := _nova(_servico_falso(), ContaFluxo.Passo.ENTRAR)
	_preencher(tela, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, SENHA_FIXTURE)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "C2142: credencial errada = estado de erro")
	assert_eq(tela.fluxo.error_code, "INVALID_LOGIN_CREDENTIALS", "C2142: codigo do falso")
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("INVALID_LOGIN_CREDENTIALS"), "C2142: texto do mapa do jogo")
	assert_true(tela.erro_visivel(), "C2142: a linha de erro aparece")
	assert_eq(tela.campo_email().text, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, "C2142: o e-mail digitado fica")
	assert_eq(tela.campo_senha().text, "", "C2142: a senha digitada nao fica no campo")
	assert_true(tela.campo_senha().secret, "C2142: o campo de senha segue mascarado")
	for texto: String in _textos_dos_labels(tela):
		assert_false(texto.contains(SENHA_FIXTURE), "C2142: a senha nao aparece em nenhum texto da tela")
	assert_false(str(tela.fluxo).contains(SENHA_FIXTURE), "C2142: a senha nao esta no estado do fluxo")
	assert_false(tela.texto_erro().contains(SENHA_FIXTURE), "C2142: a senha nao esta na mensagem de erro")


func test_formulario_invalido_mostra_o_erro_local_sem_chamar_o_servico() -> void:
	var duplo := Duplo.new()
	var tela := _nova(duplo, ContaFluxo.Passo.ENTRAR)
	_preencher(tela, "sem-arroba", "123456")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("INVALID_EMAIL"), "e-mail sem arroba e recusado local")
	_preencher(tela, "alguem@falso.test", "123")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("WEAK_PASSWORD"), "senha curta e recusada local")
	assert_eq(duplo.chamadas, 0, "recusa local nao chega ao servico")
	_digitar(tela.campo_email(), "alguem@falso.test")
	assert_eq(tela.texto_erro(), "", "editar o campo limpa o erro")


func test_erro_mais_largo_que_a_placa_quebra_em_duas_linhas_dentro_do_espaco_livre() -> void:
	var duplo := Duplo.new()
	duplo.falhas = {"a@falso.test": "GOOGLE_EXCHANGE_FAILED", "b@falso.test": "INVALID_LOGIN_CREDENTIALS"}
	var tela := _nova(duplo, ContaFluxo.Passo.ENTRAR)
	_preencher(tela, "b@falso.test", "123456")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_false(tela.erro_em_duas_linhas(), "mensagem curta fica em 1 linha")
	assert_eq(tela.rect_erro().size.y, 28.0, "1 linha: 28 px")
	_preencher(tela, "a@falso.test", "123456")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_true(tela.erro_em_duas_linhas(), "mensagem longa quebra em 2 linhas")
	var campo_senha := tela.rect_item(ContaTela.Item.CAMPO_SENHA)
	var principal := tela.rect_acao(ContaTela.Acao.SUBMETER)
	assert_gte(tela.rect_erro().position.y, campo_senha.end.y, "o erro nao cobre o campo de senha")
	assert_lte(tela.rect_erro().end.y, principal.position.y, "o erro nao cobre a acao principal")
	assert_gte(tela.rect_erro().size.y, 2.0 * UiHelpers.FONTE.get_height(ContaTela.TAMANHO_TEXTO), "cabem as 2 linhas")


func test_todo_texto_de_erro_do_mapa_cabe_no_retangulo_de_erro_em_cada_passo() -> void:
	var email := "c@falso.test"
	for passo_alvo: int in [ContaFluxo.Passo.ENTRAR, ContaFluxo.Passo.CRIAR, ContaFluxo.Passo.RECUPERAR]:
		var duplo := Duplo.new()
		var tela := _nova(duplo, passo_alvo)
		for codigo: String in ContaErros.TEXTOS.keys():
			duplo.falhas = {email: codigo}
			_preencher(tela, email, "123456")
			_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
			await _esperar_envio(tela)
			var onde := "passo %d, %s" % [passo_alvo, codigo]
			assert_true(tela.erro_visivel(), "erro visivel (%s)" % onde)
			assert_lte(tela.altura_texto_erro(), tela.rect_erro().size.y, "o texto cabe no retangulo de erro (%s)" % onde)
			assert_lte(tela.rect_erro().end.x, tela.rect_painel().end.x, "o erro nao passa da placa (%s)" % onde)
	var recuperar := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	_preencher(recuperar, "sem-arroba")
	_tocar(recuperar, recuperar.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_eq(recuperar.texto_erro(), "! " + ContaErros.texto("INVALID_EMAIL"), "e-mail invalido em Recuperar")
	assert_lte(recuperar.altura_texto_erro(), recuperar.rect_erro().size.y, "o erro local cabe na faixa da dica")
	assert_false(recuperar.dica_visivel(), "o erro ocupa o lugar da dica")


func test_exemplo_de_e_mail_aparece_dentro_do_campo_como_nos_yaml() -> void:
	var entrar := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	assert_eq(entrar.campo_email().placeholder_text, "nome@exemplo.com", "exemplo de e-mail em Entrar")
	var recuperar := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	assert_eq(recuperar.campo_email().placeholder_text, "voce@exemplo.com", "exemplo de e-mail em Recuperar")


func test_conta_que_ja_existe_leva_a_entrar_sem_manter_a_senha() -> void:
	var tela := _nova(_servico_falso(), ContaFluxo.Passo.CRIAR)
	_preencher(tela, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, SENHA_FIXTURE)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_eq(tela.passo(), ContaFluxo.Passo.ENTRAR, "conta existente leva ao passo Entrar")
	assert_true(tela.fluxo.dica_senha, "com a dica de senha")
	assert_eq(tela.campo_email().text, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, "o e-mail digitado fica")
	assert_eq(tela.campo_senha().text, "", "a senha nao fica")
	assert_ne(tela.texto_erro(), "", "o erro do mapa aparece")


func test_criar_conta_sem_email_verificado_pede_a_verificacao_e_avisa_quem_integra() -> void:
	var tela := _nova(_servico_falso(), ContaFluxo.Passo.CRIAR)
	watch_signals(tela)
	_preencher(tela, EMAIL_NOVO, SENHA_FIXTURE)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "conta nova pede verificar o e-mail")
	assert_signal_emitted_with_parameters(tela, "passo_alterado", [ContaFluxo.Passo.VERIFICAR_EMAIL])
	assert_eq(tela.campo_senha().text, "", "a senha nao fica depois do sucesso")


func test_entrar_em_conta_sem_apelido_avisa_o_passo_apelido() -> void:
	var tela := _nova(_servico_falso(), ContaFluxo.Passo.ENTRAR)
	watch_signals(tela)
	_preencher(tela, RankingBackendFalso.CONTA_EXISTENTE_EMAIL, RankingBackendFalso.CONTA_EXISTENTE_SENHA)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await _esperar_envio(tela)
	await wait_process_frames(2)
	assert_eq(tela.passo(), ContaFluxo.Passo.APELIDO, "conta sem apelido leva ao passo Apelido")
	assert_signal_emitted_with_parameters(tela, "passo_alterado", [ContaFluxo.Passo.APELIDO])


func test_esqueci_a_senha_leva_a_recuperar_mantendo_o_email() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	_preencher(tela, "alguem@falso.test", SENHA_FIXTURE)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.ESQUECI))
	assert_eq(tela.passo(), ContaFluxo.Passo.RECUPERAR, "Esqueci a senha abre Recuperar")
	assert_eq(tela.campo_email().text, "alguem@falso.test", "o e-mail digitado vai junto")
	assert_eq(tela.campo_senha().text, "", "a senha nao vai junto")


func test_fechar_esvazia_os_campos_e_avisa() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	_preencher(tela, "alguem@falso.test", SENHA_FIXTURE)
	tela.fechar()
	assert_eq(_fechamentos, [false], "fechar avisa que nao concluiu")
	assert_eq(tela.campo_senha().text, "", "a senha some ao fechar")
	assert_eq(tela.campo_email().text, "", "o e-mail some ao fechar")
	assert_false(tela.visible, "a tela some")


func test_teclado_aberto_sobe_o_conteudo_e_esconde_o_titulo() -> void:
	var teclado := Teclado.new()
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR, teclado)
	assert_true(tela.titulo_visivel(), "sem teclado o titulo aparece")
	teclado.aberto = true
	tela.atualizar_teclado()
	assert_true(tela.teclado_ativo(), "o seam ligou o layout compacto")
	assert_false(tela.titulo_visivel(), "titulo oculto com o teclado aberto")
	assert_eq(tela.rect_painel(), Rect2(16, 8, 328, 442), "placa no topo, 56 px mais baixa")
	assert_eq(tela.rect_item(ContaTela.Item.CAMPO_EMAIL), Rect2(36, 50, 288, 52), "campo de e-mail sobe")
	assert_eq(tela.rect_item(ContaTela.Item.CAMPO_SENHA), Rect2(36, 138, 288, 52), "campo de senha sobe")
	assert_eq(tela.rect_acao(ContaTela.Acao.SUBMETER), Rect2(36, 246, 288, 64), "acao principal sobe")
	_digitar(tela.campo_email(), "alguem@falso.test")
	teclado.aberto = false
	tela.atualizar_teclado()
	assert_eq(tela.campo_email().text, "alguem@falso.test", "fechar o teclado nao perde o texto")
	assert_eq(tela.rect_painel(), PAINEL_ENTRAR, "layout normal de volta")


func test_toque_no_campo_segue_para_o_lineedit_e_o_resto_e_consumido() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	var campo := tela.rect_item(ContaTela.Item.CAMPO_EMAIL)
	assert_false(tela.tratar_evento(_toque(campo.get_center(), true)), "toque no campo nao e consumido")
	assert_false(tela.tratar_evento(_toque(campo.get_center(), false)), "soltar no campo nao e consumido")
	assert_true(tela.tratar_evento(_toque(Vector2(180, 10), true)), "toque fora e consumido")
	assert_true(tela.tratar_evento(_toque(Vector2(180, 10), false)), "soltar fora e consumido")
	assert_eq(tela.passo(), ContaFluxo.Passo.ENTRAR, "o fundo nao fecha nada")


func test_tela_fechada_nao_consome_entrada() -> void:
	var tela := ContaTela.new()
	add_child_autofree(tela)
	assert_false(tela.tratar_evento(_toque(Vector2(180, 320), true)), "tela nunca aberta nao consome")
