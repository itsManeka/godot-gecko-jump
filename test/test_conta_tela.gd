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
const CODIGO_GOOGLE := "ABCDEFG-HJKMNPQ"
const URL_GOOGLE := "https://ranking-falso.exemplo.test/entrar?c=ABCDEFG-HJKMNPQ"
const URL_EXCLUIR_FALSO := "https://ranking-falso.exemplo.test/excluir-conta"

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
	var url_excluir: String = ""
	# Conta real (o passo Conta mostra o desenho de conta logada) e o e-mail dela; o padrao e o convidado.
	var real: bool = false
	var email_da_conta: String = "geckojumper.teste@exemplo.com.br"
	var falha_reenvio: String = ""
	var saidas: int = 0
	var reenvios: int = 0

	func url_excluir_conta() -> String:
		return url_excluir

	func sair() -> ChumGamesAuth.AccountResult:
		saidas += 1
		real = false
		return ChumGamesAuth.AccountResult.success()

	func reenviar_verificacao() -> ChumGamesAuth.AccountResult:
		reenvios += 1
		if adiar:
			await liberado
		if not falha_reenvio.is_empty():
			return ChumGamesAuth.AccountResult.failure(falha_reenvio)
		return ChumGamesAuth.AccountResult.success()

	func entrar_email(email: String, _senha: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func criar_conta_email(email: String, _senha: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func recuperar_senha(email: String) -> ChumGamesAuth.AccountResult:
		return await _responder(email)

	func conta() -> Dictionary:
		return {"email_verified": verificado, "is_real_account": real, "email": email_da_conta}

	func _responder(email: String) -> ChumGamesAuth.AccountResult:
		chamadas += 1
		emails.append(email)
		if adiar:
			await liberado
		var codigo: String = String(falhas.get(email, ""))
		if codigo.is_empty():
			return ChumGamesAuth.AccountResult.success()
		return ChumGamesAuth.AccountResult.failure(codigo)


# f848 T10: servico com o ramo nativo (a API que a T9 deu ao `RankingService`), roteirizado. O login fica suspenso ate `liberado`.
class DuploNativo:
	extends RefCounted
	signal liberado
	signal google_code_ready(display_code: String, url: String)
	signal google_conferencia_iniciada
	signal google_conferencia_concluida
	var ligado: bool = true
	var nativo: bool = true
	var resposta: ChumGamesAuth.AccountResult = ChumGamesAuth.AccountResult.success()
	# Codigos para os quais o servico oferece a reserva por navegador.
	var reserva_para: Array[String] = ["GOOGLE_NATIVE_UNAVAILABLE"]
	var real: bool = false
	var chamadas_nativo: int = 0
	var chamadas_navegador: int = 0
	var conferencias: int = 0
	var cancelamentos: int = 0

	func google_nativo_disponivel() -> bool:
		return nativo

	func oferece_reserva_google(codigo: String) -> bool:
		return codigo in reserva_para

	func entrar_com_google() -> ChumGamesAuth.AccountResult:
		chamadas_nativo += 1
		await liberado
		real = resposta.ok
		return resposta

	func entrar_com_google_navegador() -> ChumGamesAuth.AccountResult:
		chamadas_navegador += 1
		await liberado
		real = resposta.ok
		return resposta

	# false = o addon sem consulta para abrir (nem esperando nem consultando): a chamada nao anuncia nada.
	var anuncia: bool = true
	var anuncios: int = 0

	func conferir_login_google() -> void:
		conferencias += 1
		if anuncia:
			anuncios += 1
			google_conferencia_iniciada.emit()

	func cancelar_google() -> ChumGamesAuth.AccountResult:
		cancelamentos += 1
		return ChumGamesAuth.AccountResult.success()

	func conta() -> Dictionary:
		return {"email_verified": true, "is_real_account": real, "email": "gecko@exemplo.com"}


# Plugin Android falso (singleton `GeckoGoogle`): responde na hora pelo sinal, como o plugin real pode fazer.
class PluginFalso:
	extends RefCounted
	signal sign_in_success(id_token: String)
	signal sign_in_failed(code: String)
	var sucesso: bool = false
	var codigo: String = "no_credential"

	func signIn(_client_id: String, _nonce: String) -> void:
		if sucesso:
			sign_in_success.emit("id-token-sentinela")
		else:
			sign_in_failed.emit(codigo)


class Teclado:
	extends RefCounted
	var aberto: bool = false

	func consulta() -> bool:
		return aberto


# Duplo do addon por baixo do `RankingService` real: conta as chamadas que chegam a ele. O login Google fica suspenso ate
# `liberado` (o resgate do codigo); `cancel_google_login` o libera, como o addon faz.
class EspiaoAddon:
	extends Node
	signal liberado
	var chamadas: Array[String] = []
	var resposta_google: ChumGamesAuth.AccountResult = ChumGamesAuth.AccountResult.failure("CANCELLED")

	func start_google_login() -> ChumGamesAuth.AccountResult:
		chamadas.append("start_google_login")
		await liberado
		return resposta_google

	func cancel_google_login() -> void:
		chamadas.append("cancel_google_login")
		liberado.emit()

	func sign_in_with_google_token(_id_token: String, _nonce: String) -> ChumGamesAuth.AccountResult:
		chamadas.append("sign_in_with_google_token")
		return ChumGamesAuth.AccountResult.success()

	func send_verification_email() -> ChumGamesAuth.AccountResult:
		chamadas.append("send_verification_email")
		return ChumGamesAuth.AccountResult.success()

	func refresh_account_state() -> ChumGamesAuth.AccountResult:
		chamadas.append("refresh_account_state")
		return ChumGamesAuth.AccountResult.success()

	func total(chamada: String) -> int:
		return chamadas.count(chamada)


func before_each() -> void:
	_fechamentos.clear()
	_dir = OS.get_temp_dir().path_join("gecko_t8_conta_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_recorde_arquivo = _dir.path_join("best_score.cfg")
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.abridor_real = Callable()
	RankingPrivacidade.ultima_url_suprimida = ""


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
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.abridor_real = Callable()
	RankingPrivacidade.ultima_url_suprimida = ""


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
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "C2138: Entrar com Google abre o passo Google desenhado pela tela")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2138: Cancelar no passo Google volta ao menu")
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
	_terminar_saida(tela)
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


# ---- T8b: passos Google e Verificar e-mail, link Excluir conta ----


# RankingService real (transporte falso) com o addon trocado pelo espiao e a conta que o teste manda (mutavel).
func _servico_com_espiao(espiao: EspiaoAddon, conta: Dictionary) -> Node:
	var servico := _servico_falso("real")
	# Estes testes exercem o login de conta SEM apelido no cache (o seam `real` ja nasce com o do servidor).
	RankingApelidoStore.new(APELIDO_USER).limpar()
	servico.addon = espiao
	servico.fonte_conta = func() -> Dictionary: return conta
	return servico


func _novo_espiao() -> EspiaoAddon:
	var espiao := EspiaoAddon.new()
	add_child_autofree(espiao)
	return espiao


func _conta_real(verificada: bool) -> Dictionary:
	return {"uid": "uid-t8b", "is_real_account": true, "email_verified": verificada}


# Abre o passo Google e espera o login chegar ao addon. Pelo `abrir(GOOGLE)` e nao pelo botao do menu: o servico destes testes
# ja tem conta real (o login Google a conclui), e o passo Conta de conta real nao tem o botao Google (o do convidado e o
# C2138, com a tela do convidado).
func _abrir_google(tela: ContaTela, espiao: EspiaoAddon) -> void:
	tela.abrir(ContaFluxo.Passo.GOOGLE)
	await wait_process_frames(2)
	assert_eq(espiao.total("start_google_login"), 1, "o login Google chegou ao addon uma vez")


func _esperar_fechar(tela: ContaTela) -> void:
	var tentativas := 0
	while tela.esta_aberta() and tentativas < 60:
		await wait_process_frames(1)
		tentativas += 1


func test_c2143_passo_google_mostra_o_display_code_recebido_intacto_e_nunca_o_secret() -> void:
	# Addon real sobre o transporte falso: o `secret` do login existe de verdade (`RankingBackendFalso.SEGREDO_GOOGLE`).
	# Falso puro (convidado): com o seam `real` a conta ja nasce real e a tela nao oferece o botao Google.
	var servico := _servico_falso()
	var tela := _nova(servico)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "C2143: a tela esta no passo Google")
	assert_eq(tela.texto_titulo(), "Google", "C2143: titulo do passo")
	var tentativas := 0
	while tela.texto_codigo().is_empty() and tentativas < 120:
		await wait_process_frames(1)
		tentativas += 1
	var codigo := tela.texto_codigo()
	assert_eq(codigo, RankingBackendFalso.CODIGO_GOOGLE_EXIBIDO, "C2143: codigo exibido == display_code recebido")
	assert_eq(codigo.length(), 15, "C2143: 15 caracteres")
	assert_eq(codigo[7], "-", "C2143: hifen na posicao 8")
	assert_true(tela.codigo_visivel(), "C2143: o bloco do codigo aparece")
	assert_eq(
		tela.tamanho_fonte_codigo(),
		UiHelpers.kit().label_settings("placa_sec").font_size,
		"C2143: codigo no estilo secundario (placa_sec), nao em destaque"
	)
	assert_false(tela.texto_aviso().contains(codigo), "C2143: o codigo nao aparece na instrucao")
	var desenhado := false
	var segredo := RankingBackendFalso.SEGREDO_GOOGLE
	for texto: String in _textos_dos_labels(tela):
		assert_false(texto.contains(segredo), "C2143: o secret nao aparece em nenhum texto da tela")
		if texto.replace("\n", "") == RankingBackendFalso.CODIGO_GOOGLE_EXIBIDO:
			desenhado = true
	assert_true(desenhado, "C2143: o codigo desenhado (em 1 linha) e o display_code inteiro")
	assert_false(str(tela.fluxo).contains(segredo), "C2143: o secret nao esta no estado do fluxo")
	assert_false(tela.link_manual().contains(segredo), "C2143: o secret nao esta no link manual")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2143: cancelar encerra o login em andamento")


func test_passo_google_com_addon_duplo_exibe_o_display_code_recebido_e_o_prazo_vence_em_5_min() -> void:
	var espiao := _novo_espiao()
	var tela := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela.abrir()
	await _abrir_google(tela, espiao)
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "o codigo do sinal aparece intacto")
	agora[0] += ContaFluxo.GOOGLE_PRAZO_MS - 1
	await wait_process_frames(2)
	assert_eq(tela.estado(), ContaFluxo.Estado.AGUARDANDO, "antes dos 5 min segue esperando")
	agora[0] += 1
	await wait_process_frames(2)
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "aos 5 min o codigo vence")
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("LOGIN_CODE_EXPIRED"), "texto do jogo para o codigo vencido")
	assert_eq(espiao.total("cancel_google_login"), 1, "o login vencido e cancelado no addon")
	assert_eq(tela.link_manual(), "", "o link some com o codigo vencido")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "Voltar do erro leva ao menu Conta")
	assert_eq(espiao.total("cancel_google_login"), 1, "Voltar depois do vencimento nao cancela de novo")


func test_c2144_link_manual_existe_enquanto_espera_o_login_e_some_ao_cancelar_ou_concluir() -> void:
	var espiao := _novo_espiao()
	var conta := _conta_real(true)
	var tela := _nova(_servico_com_espiao(espiao, conta))
	var abertos: Array[String] = []
	var copiados: Array[String] = []
	tela.abrir_url = func(url: String) -> void: abertos.append(url)
	tela.copiar_texto = func(texto: String) -> void: copiados.append(texto)
	await _abrir_google(tela, espiao)
	assert_eq(tela.link_manual(), "", "C2144: sem o codigo ainda nao ha link")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2144: sem o codigo nao ha Copiar link")
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.link_manual(), URL_GOOGLE, "C2144: o link manual e a url recebida")
	assert_true(tela.rotulo_link_visivel(), "C2144: o rotulo do link aparece")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2144: Copiar link presente")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.COPIAR_LINK))
	assert_eq(copiados, [URL_GOOGLE], "C2144: Copiar link copia a url")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.ABRIR_PAGINA))
	assert_eq(abertos, [URL_GOOGLE], "C2144: Abrir pagina abre a url")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.link_manual(), "", "C2144: o link some ao cancelar")
	assert_false(tela.rotulo_link_visivel(), "C2144: o rotulo some ao cancelar")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2144: Copiar link some ao cancelar")
	var espiao2 := _novo_espiao()
	espiao2.resposta_google = ChumGamesAuth.AccountResult.success()
	var tela2 := _nova(_servico_com_espiao(espiao2, conta))
	await _abrir_google(tela2, espiao2)
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela2.link_manual(), URL_GOOGLE, "C2144: o link existe enquanto espera o login")
	espiao2.liberado.emit()
	await _esperar_fechar(tela2)
	assert_eq(tela2.link_manual(), "", "C2144: o link some ao concluir")
	assert_false(tela2.rotulo_link_visivel(), "C2144: o rotulo some ao concluir")


func test_c2145_cancelar_chama_cancel_google_login_uma_vez_e_volta_a_conta_sem_erro() -> void:
	var espiao := _novo_espiao()
	var tela := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	await _abrir_google(tela, espiao)
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.texto_base_botao(ContaTela.Acao.VOLTAR), "Cancelar", "C2145: o botao do passo Google e Cancelar")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(espiao.total("cancel_google_login"), 1, "C2145: cancel_google_login chamado 1 vez")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2145: volta ao passo Conta")
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2145: a resposta do cancelamento nao muda o passo")
	assert_eq(tela.texto_erro(), "", "C2145: sem texto de erro")
	assert_false(tela.erro_visivel(), "C2145: a linha de erro nao aparece")
	assert_true(tela.esta_aberta(), "C2145: cancelar nao fecha a tela")
	assert_eq(espiao.total("cancel_google_login"), 1, "C2145: nenhum cancelamento a mais")


func test_c2146_instrucao_do_google_antes_e_depois_de_abrir_a_pagina_sem_pedir_para_conferir_o_codigo() -> void:
	var espiao := _novo_espiao()
	var tela := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	var abertos: Array[String] = []
	tela.abrir_url = func(url: String) -> void: abertos.append(url)
	await _abrir_google(tela, espiao)
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	var antes := tela.texto_aviso().replace("\n", " ")
	assert_eq(antes, "Entre com sua conta Google no navegador.", "C2146: antes de Abrir pagina, entrar com a conta Google no navegador")
	assert_false(antes.to_lower().contains("confira"), "C2146: nenhum texto pede conferir o codigo")
	assert_false(antes.to_lower().contains("mesmo código"), "C2146: nenhum texto pede o mesmo codigo")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2146: antes, o botao Abrir pagina existe")
	assert_eq(tela.rect_painel().size, Vector2(328, 432), "C2146: placa do estado inicial 328x432")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.ABRIR_PAGINA))
	assert_eq(abertos, [URL_GOOGLE], "C2146: Abrir pagina abre a url")
	assert_eq(tela.texto_aviso().replace("\n", " "), "Termine o login no navegador.", "C2146: depois de Abrir pagina, termine o login no navegador")
	assert_eq(tela.texto_estado(), "Aguardando...", "C2146: depois de Abrir pagina, Aguardando...")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2146: depois de Abrir pagina, sem o botao Abrir pagina")
	assert_eq(tela.rect_painel().size, Vector2(328, 384), "C2146: placa do estado aguardando 328x384")
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.COPIAR_LINK), "C2146: o foco vai a Copiar link")
	assert_eq(tela.estado(), ContaFluxo.Estado.AGUARDANDO, "C2146: o login segue esperando o resultado")
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "C2146: o codigo segue no bloco secundario")


func test_c2147_verificar_email_reenvia_confere_e_so_sai_com_o_email_verificado() -> void:
	# Addon real sobre o transporte falso: o e-mail passa a verificado quando o jogador "abre o link" (`marcar_verificado`).
	var servico := _servico_falso()
	var criada: ChumGamesAuth.AccountResult = await servico.criar_conta_email(EMAIL_NOVO, SENHA_FIXTURE)
	assert_true(criada.ok, "C2147: a conta nova nasce com sessao, como no fluxo real")
	var tela := _nova(servico, ContaFluxo.Passo.VERIFICAR_EMAIL)
	watch_signals(tela)
	var backend: RankingBackendFalso = servico.backend_falso
	_tocar(tela, tela.rect_acao(ContaTela.Acao.REENVIAR))
	await _esperar_envio(tela)
	assert_eq(backend.oob_enviados.size(), 1, "C2147: reenviar chama send_verification_email 1x")
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: reenviar nao sai do passo")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.JA_VERIFIQUEI))
	await _esperar_envio(tela)
	assert_eq(backend.oob_enviados.size(), 1, "C2147: 'ja verifiquei' nao reenvia o e-mail")
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: com email_verified falso o passo permanece")
	assert_true(tela.texto_aviso().contains("Ainda não confirmado"), "C2147: com email_verified falso mostra o aviso")
	assert_true(tela.esta_aberta(), "C2147: a tela segue aberta")
	backend.marcar_verificado()
	_tocar(tela, tela.rect_acao(ContaTela.Acao.JA_VERIFIQUEI))
	await _esperar_envio(tela)
	assert_ne(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: com email_verified verdadeiro sai do passo")
	assert_signal_emitted_with_parameters(tela, "passo_alterado", [ContaFluxo.Passo.APELIDO])


func test_verificar_email_conta_as_chamadas_que_chegam_ao_addon() -> void:
	var espiao := _novo_espiao()
	var conta := _conta_real(false)
	var tela := _nova(_servico_com_espiao(espiao, conta), ContaFluxo.Passo.VERIFICAR_EMAIL)
	watch_signals(tela)
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: abre no passo Verificar e-mail")
	assert_eq(tela.texto_titulo(), "Seu e-mail", "C2147: titulo do passo")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.REENVIAR))
	await _esperar_envio(tela)
	assert_eq(espiao.total("send_verification_email"), 1, "C2147: reenviar chama send_verification_email 1x")
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: reenviar nao sai do passo")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.JA_VERIFIQUEI))
	await _esperar_envio(tela)
	assert_eq(espiao.total("refresh_account_state"), 1, "C2147: 'ja verifiquei' chama refresh_account_state")
	assert_eq(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: com email_verified falso o passo permanece")
	assert_true(tela.texto_aviso().contains("Ainda não confirmado"), "C2147: com email_verified falso mostra o aviso")
	assert_true(tela.esta_aberta(), "C2147: a tela segue aberta")
	conta["email_verified"] = true
	_tocar(tela, tela.rect_acao(ContaTela.Acao.JA_VERIFIQUEI))
	await _esperar_envio(tela)
	assert_eq(espiao.total("refresh_account_state"), 2, "C2147: segunda conferencia")
	assert_ne(tela.passo(), ContaFluxo.Passo.VERIFICAR_EMAIL, "C2147: com email_verified verdadeiro sai do passo")
	assert_signal_emitted_with_parameters(tela, "passo_alterado", [ContaFluxo.Passo.APELIDO])
	assert_eq(espiao.total("send_verification_email"), 1, "C2147: nenhum reenvio a mais")


func test_c2148_excluir_conta_so_com_conta_real_e_abre_web_base_url_mais_excluir_conta() -> void:
	var real := _servico_falso("real")
	real.fonte_conta = func() -> Dictionary: return _conta_real(true)
	var tela := _nova(real)
	var abertos: Array[String] = []
	tela.abrir_url = func(url: String) -> void: abertos.append(url)
	assert_ne(tela.slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "C2148: conta real mostra o link")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.EXCLUIR), "Excluir conta (site)", "C2148: texto do link")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.EXCLUIR))
	assert_eq(abertos, [URL_EXCLUIR_FALSO], "C2148: shell_open recebe web_base_url + /excluir-conta")
	assert_eq(abertos[0], real.url_excluir_conta(), "C2148: a URL e a do getter do servico")
	var anonima := _servico_falso("anonima")
	anonima.fonte_conta = func() -> Dictionary: return {"uid": "u", "is_real_account": false}
	assert_eq(_nova(anonima).slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "C2148: conta anonima nao mostra o link")
	assert_eq(_nova(_servico_desligado()).slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "C2148: ranking desligado oculta o link")
	var sem_dominio := Duplo.new()
	assert_eq(_nova(sem_dominio).slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "C2148: web_base_url vazio oculta o link")
	var com_dominio := Duplo.new()
	com_dominio.real = true
	com_dominio.url_excluir = URL_EXCLUIR_FALSO
	assert_ne(_nova(com_dominio).slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "C2148: URL nao vazia mostra o link a conta real")


func test_google_e_verificar_email_tem_as_pecas_nas_medidas_do_yaml() -> void:
	var espiao := _novo_espiao()
	var google := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	await _abrir_google(google, espiao)
	assert_eq(google.rect_painel(), Rect2(16, 104, 328, 432), "Google: placa 328x432")
	assert_eq(google.rect_acao(ContaTela.Acao.ABRIR_PAGINA), Rect2(36, 248, 288, 64), "Google: Abrir pagina (cta)")
	assert_eq(google.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 460, 288, 52), "Google: Cancelar")
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(google.rect_acao(ContaTela.Acao.COPIAR_LINK), Rect2(36, 392, 288, 52), "Google: Copiar link")
	assert_eq(google.rect_rotulo_link(), Rect2(36, 336, 288, 24), "Google: Se a janela nao abrir:")
	assert_eq(google.rect_codigo(), Rect2(36, 360, 288, 24), "Google: codigo (1 linha)")
	google.acionar_acao(ContaTela.Acao.ABRIR_PAGINA)
	assert_eq(google.rect_painel(), Rect2(16, 128, 328, 384), "Google aguardando: placa 328x384")
	assert_eq(google.rect_acao(ContaTela.Acao.COPIAR_LINK), Rect2(36, 364, 288, 52), "Google aguardando: Copiar link")
	assert_eq(google.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 432, 288, 52), "Google aguardando: Cancelar")
	var verificar := _nova(Duplo.new(), ContaFluxo.Passo.VERIFICAR_EMAIL)
	assert_eq(verificar.rect_painel(), Rect2(16, 120, 328, 400), "Verificar e-mail: placa 328x400")
	assert_eq(verificar.rect_aviso(), Rect2(36, 192, 288, 84), "Verificar e-mail: instrucao")
	assert_eq(verificar.rect_acao(ContaTela.Acao.JA_VERIFIQUEI), Rect2(36, 296, 288, 64), "Verificar e-mail: Ja verifiquei (cta)")
	assert_eq(verificar.rect_acao(ContaTela.Acao.REENVIAR), Rect2(36, 376, 288, 52), "Verificar e-mail: Reenviar")
	assert_eq(verificar.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 444, 288, 52), "Verificar e-mail: Voltar")


# ---- correcao 1: passo Conta com conta real (Sair, Reenviar, Excluir), foco inicial, https, saida, erro de Recuperar ----

const EMAIL_CONTA := "geckojumper.teste@exemplo.com.br"


# Servico `Duplo` de conta real; `verificada` = e-mail verificado, `url` = a URL de exclusao do servico.
func _logado(verificada: bool, url: String = URL_EXCLUIR_FALSO) -> Duplo:
	var duplo := Duplo.new()
	duplo.real = true
	duplo.verificado = verificada
	duplo.url_excluir = url
	return duplo


# Termina a saida animada (`fechar`): avanca o tween do kit; sem movimento a tela ja sumiu.
func _terminar_saida(tela: ContaTela) -> void:
	for t: Tween in tela._tweens:
		if t != null and t.is_valid():
			t.custom_step(10.0)


func _item(tela: ContaTela, acao: int) -> int:
	return ContaTela.Item.BOTAO_0 + tela.slot_da_acao(acao)


func test_conta_logada_verificada_mostra_email_sair_e_voltar_sem_reenviar_nas_medidas_do_yaml() -> void:
	var tela := _nova(_logado(true))
	assert_true(tela.conta_logada(), "o passo Conta com conta real e o desenho de conta logada")
	assert_eq(tela.texto_titulo(), "Conta", "titulo")
	assert_eq(tela.rect_painel(), Rect2(16, 132, 328, 376), "placa 328x376 (conta_logada.yaml)")
	assert_eq(tela.rect_aviso(), Rect2(36, 208, 288, 44), "o e-mail em 44 px de altura")
	assert_eq(tela.texto_aviso().replace("\n", ""), EMAIL_CONTA, "o e-mail da conta aparece inteiro")
	assert_eq(tela.texto_aviso(), "geckojumper.teste@\nexemplo.com.br", "e-mail quebrado em 2 linhas depois do @")
	assert_eq(tela.rect_acao(ContaTela.Acao.SAIR), Rect2(36, 268, 288, 52), "Sair")
	assert_eq(tela.rect_acao(ContaTela.Acao.EXCLUIR), Rect2(36, 352, 288, 52), "Excluir conta (site), vao de 32 depois de Sair")
	assert_eq(tela.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 436, 288, 52), "Voltar, vao de 32 depois de Excluir")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.SAIR), -1, "Sair presente")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.VOLTAR), -1, "Voltar presente")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.REENVIAR), -1, "e-mail verificado: sem Reenviar verificacao")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.IR_ENTRAR), -1, "conta real: sem Entrar com e-mail")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE), -1, "conta real: sem Entrar com Google")
	assert_eq(tela.texto_estado(), "", "sem linha de e-mail nao verificado")


func test_conta_logada_nao_verificada_tem_a_linha_de_estado_e_reenviar_acionavel_que_chama_o_servico_uma_vez() -> void:
	var duplo := _logado(false)
	var tela := _nova(duplo)
	assert_eq(tela.rect_painel(), Rect2(16, 84, 328, 472), "placa 328x472 (conta_logada_nao_verificada.yaml)")
	assert_eq(tela.rect_aviso(), Rect2(36, 160, 288, 44), "e-mail")
	assert_eq(tela.texto_estado(), "E-mail não verificado", "linha de estado")
	assert_eq(tela.rect_acao(ContaTela.Acao.REENVIAR), Rect2(36, 244, 288, 52), "Reenviar verificacao")
	assert_eq(tela.rect_acao(ContaTela.Acao.SAIR), Rect2(36, 304, 288, 52), "Sair, 8 px depois de Reenviar")
	assert_eq(tela.rect_acao(ContaTela.Acao.EXCLUIR), Rect2(36, 388, 288, 52), "Excluir")
	assert_eq(tela.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 472, 288, 52), "Voltar")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.REENVIAR), "Reenviar verificação", "texto")
	assert_true(tela.item_habilitado(_item(tela, ContaTela.Acao.REENVIAR)), "Reenviar acionavel")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.REENVIAR))
	await _esperar_envio(tela)
	assert_eq(duplo.reenvios, 1, "Reenviar chama reenviar_verificacao do servico 1 vez")
	assert_eq(tela.estado(), ContaFluxo.Estado.OCIOSO, "o envio termina e a tela volta a repouso")
	assert_eq(tela.texto_estado(), "E-mail reenviado", "o resultado do reenvio aparece na linha de estado")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "Reenviar nao sai do passo Conta")
	assert_true(tela.esta_aberta(), "a tela segue aberta")


func test_conta_logada_pelo_servico_e_o_falso_com_o_seam_real_mostra_o_email_da_sessao() -> void:
	var servico := _servico_falso("real")
	await servico.carregar_apelido()
	var dados: Dictionary = servico.conta()
	assert_eq(dados.get("email", ""), RankingBackendFalso.EMAIL_REAL, "C1: o addon le o e-mail da sessao do seam")
	var tela := _nova(servico)
	assert_true(tela.conta_logada(), "C1: sessao real do seam = desenho de conta logada")
	assert_eq(tela.texto_email_da_conta(), RankingBackendFalso.EMAIL_REAL, "C1: a tela le o e-mail do servico")
	assert_eq(tela.texto_aviso(), RankingBackendFalso.EMAIL_REAL, "C1: o e-mail aparece na tela Conta logada")
	await wait_process_frames(3)
	assert_lte(tela._aviso.size.y, tela.rect_aviso().size.y + 8.0, "C1: o rotulo do e-mail tem a altura da faixa (nao ~1500 px que empurra o texto para fora)")


func test_recuperar_mostra_o_aviso_do_link_ao_abrir_antes_de_enviar_e_dentro_da_faixa_da_spec() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	assert_eq(tela.texto_estado(), "", "o aviso nao depende de envio: nada enviado ainda")
	assert_eq(tela.estado(), ContaFluxo.Estado.OCIOSO, "antes de enviar")
	assert_eq(tela.texto_aviso(), "O link chega por e-mail.\nEle abre uma página\nfora do jogo.", "aviso do link visivel ao abrir")
	assert_eq(tela.rect_aviso(), Rect2(36, 356, 288, 84), "aviso na posicao da spec (x 36, y 260 da placa, 288x84)")
	await wait_process_frames(3)
	assert_lte(tela._aviso.size.y, 84.0 + 8.0, "o rotulo tem a altura da faixa: o texto cai dentro dela, nao ~1500 px abaixo")


func test_reenviar_do_passo_logado_mostra_o_erro_do_jogo_sem_o_message_do_addon() -> void:
	var duplo := _logado(false)
	duplo.falha_reenvio = "INVALID_LOGIN_CREDENTIALS"
	var tela := _nova(duplo)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.REENVIAR))
	await _esperar_envio(tela)
	assert_eq(tela.texto_estado(), "! " + ContaErros.texto("INVALID_LOGIN_CREDENTIALS"), "mesmo tratamento de erro do passo Verificar")
	assert_eq(tela.estado(), ContaFluxo.Estado.OCIOSO, "o erro de reenvio nao prende a tela")


func test_sair_chama_a_saida_uma_vez_e_volta_ao_passo_conta_de_convidado() -> void:
	var duplo := _logado(true)
	var tela := _nova(duplo)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SAIR))
	await _esperar_envio(tela)
	await wait_process_frames(2)
	assert_eq(duplo.saidas, 1, "Sair chama a saida do servico 1 vez")
	assert_false(tela.conta_logada(), "sem conta real o passo e o de convidado")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "segue no passo Conta")
	assert_true(tela.esta_aberta(), "Sair nao fecha a tela")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.IR_ENTRAR), -1, "volta o Entrar com e-mail")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.GOOGLE), -1, "volta o Entrar com Google")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.SAIR), -1, "o Sair some")
	assert_eq(tela.rect_painel(), PAINEL_CONTA, "a placa e a do convidado")
	assert_eq(tela.foco_atual(), ContaTela.Item.BOTAO_0, "o foco volta ao 1o botao do convidado")


func test_resposta_tardia_do_reenvio_depois_de_a_conta_sair_e_descartada_sem_erro_na_tela_de_convidado() -> void:
	var duplo := _logado(false)
	duplo.adiar = true
	var tela := _nova(duplo)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.REENVIAR))
	await wait_process_frames(2)
	assert_eq(duplo.reenvios, 1, "o reenvio esta em voo")
	assert_eq(tela.estado(), ContaFluxo.Estado.ENVIANDO, "enquanto isso a tela espera a resposta")
	# O botao Sair fica desligado durante o envio: a conta so some pelo servico (sair em outro lugar), como `Duplo.sair`.
	duplo.real = false
	var estado_antes := tela.texto_estado()
	duplo.liberado.emit()
	await wait_process_frames(3)
	assert_ne(tela.texto_estado(), "E-mail reenviado", "a resposta tardia nao escreve o aviso de reenviado")
	assert_false(tela.texto_estado().begins_with("!"), "a resposta tardia nao escreve erro")
	assert_eq(estado_antes, "E-mail não verificado", "antes da resposta a linha era a do passo logado (conta sem verificar)")
	assert_eq(tela.texto_estado(), "", "a tela de convidado redesenha sem a linha de estado do passo logado e sem texto da resposta tardia")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "segue no passo Conta")
	assert_false(tela.conta_logada(), "o passo e o de convidado")
	assert_eq(tela.estado(), ContaFluxo.Estado.OCIOSO, "a resposta tardia devolve o fluxo ao repouso")
	var slot_entrar := tela.slot_da_acao(ContaTela.Acao.IR_ENTRAR)
	assert_ne(slot_entrar, -1, "o Entrar com e-mail do convidado esta na tela")
	assert_true(tela.item_habilitado(ContaTela.Item.BOTAO_0 + slot_entrar), "o Entrar com e-mail do convidado nao fica desligado")


func test_recuperar_com_erro_em_2_linhas_nao_move_titulo_nem_campo_e_a_placa_cresce_para_baixo() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	var painel_antes := tela.rect_painel()
	var titulo_antes := tela.rect_titulo()
	var campo_antes := tela.rect_item(ContaTela.Item.CAMPO_EMAIL)
	var enviar_antes := tela.rect_acao(ContaTela.Acao.SUBMETER)
	_preencher(tela, "sem-arroba")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_true(tela.erro_em_duas_linhas(), "o erro ocupa 2 linhas (senao a prova nao mede nada)")
	var extra := ContaTela.ERRO_ALTURA_2_LINHAS - ContaTela.LINHA_ALTURA
	assert_gt(extra, 0.0, "a placa cresce com o erro")
	assert_eq(tela.rect_painel().position.y, painel_antes.position.y, "o topo da placa nao se mexe")
	assert_eq(tela.rect_painel().size.y, painel_antes.size.y + extra, "a placa cresce para baixo")
	assert_eq(tela.rect_titulo().position.y, titulo_antes.position.y, "o titulo nao pula quando o erro aparece")
	assert_eq(tela.rect_item(ContaTela.Item.CAMPO_EMAIL).position.y, campo_antes.position.y + extra, "o campo desce so o que o erro ocupa a mais")
	assert_eq(tela.rect_acao(ContaTela.Acao.SUBMETER).position.y, enviar_antes.position.y + extra, "o botao Enviar desce o que o erro ocupa a mais")


func test_excluir_do_passo_logado_so_existe_com_url_do_servico() -> void:
	var sem_url := _nova(_logado(true, ""))
	assert_eq(sem_url.slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "url vazia: sem Excluir conta (site)")
	assert_eq(sem_url.rect_painel(), Rect2(16, 174, 328, 292), "sem o link a placa perde 84 px (vao + botao)")
	assert_eq(sem_url.rect_acao(ContaTela.Acao.SAIR), Rect2(36, 310, 288, 52), "Sair")
	assert_eq(sem_url.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 394, 288, 52), "Voltar, vao de 32 depois de Sair")
	var com_url := _nova(_logado(true))
	assert_ne(com_url.slot_da_acao(ContaTela.Acao.EXCLUIR), -1, "url do servico: Excluir conta (site) aparece")
	var abertos: Array[String] = []
	com_url.abrir_url = func(url: String) -> void: abertos.append(url)
	_tocar(com_url, com_url.rect_acao(ContaTela.Acao.EXCLUIR))
	assert_eq(abertos, [URL_EXCLUIR_FALSO], "o link abre a url do servico")


func test_conta_logada_todo_botao_tem_alvo_de_pelo_menos_48_e_voltar_nunca_desliga() -> void:
	for verificada: bool in [true, false]:
		var tela := _nova(_logado(verificada))
		for acao: int in [ContaTela.Acao.SAIR, ContaTela.Acao.EXCLUIR, ContaTela.Acao.VOLTAR]:
			var r := tela.rect_acao(acao)
			assert_gte(r.size.y, 48.0, "alvo >= 48 px de altura (acao %d, verificada %s)" % [acao, verificada])
			assert_gte(r.size.x, 48.0, "alvo >= 48 px de largura (acao %d, verificada %s)" % [acao, verificada])
			assert_true(tela.item_habilitado(_item(tela, acao)), "acionavel (acao %d, verificada %s)" % [acao, verificada])
		assert_eq(tela.slot_da_acao(ContaTela.Acao.REENVIAR) != -1, not verificada, "Reenviar so com e-mail nao verificado")
	var nao_verificada := _nova(_logado(false))
	assert_gte(nao_verificada.rect_acao(ContaTela.Acao.REENVIAR).size.y, 48.0, "Reenviar com alvo >= 48 px")


func test_email_longo_quebra_depois_do_arroba_e_o_que_ainda_nao_cabe_e_cortado_no_meio_com_reticencias() -> void:
	var medir := func(texto: String) -> float: return ContaTela.largura_texto(texto)
	assert_eq(ContaPassoLogado.texto_email("a@b.co", medir), "a@b.co", "e-mail curto fica numa linha so")
	assert_eq(ContaPassoLogado.texto_email(EMAIL_CONTA, medir), "geckojumper.teste@\nexemplo.com.br", "quebra depois do @")
	var longo := "um.nome.muito.mas.muito.comprido.mesmo.de.verdade@subdominio-extenso.exemplo.com.br"
	var texto := ContaPassoLogado.texto_email(longo, medir)
	var linhas := texto.split("\n")
	assert_eq(linhas.size(), 2, "e-mail longo continua em 2 linhas")
	for linha: String in linhas:
		assert_lte(ContaTela.largura_texto(linha), 288.0, "cada linha cabe nos 288 px: %s" % linha)
	assert_true(linhas[0].contains("..."), "a 1a linha foi cortada pelo meio")
	assert_true(linhas[0].begins_with("um.nome"), "o inicio do e-mail fica")
	assert_eq(ContaPassoLogado.texto_email("", medir), "", "sem e-mail nao ha texto")
	var sem_arroba := "x".repeat(80)
	var cortado := ContaPassoLogado.texto_email(sem_arroba, medir)
	assert_lte(ContaTela.largura_texto(cortado), 288.0, "texto sem @ tambem cabe")
	assert_true(cortado.contains("..."), "texto sem @ cortado no meio")


# ---- foco inicial: o foco do passo novo sai do layout do passo novo ----


func test_foco_inicial_do_passo_conta_de_convidado_e_o_primeiro_botao() -> void:
	var tela := _nova(Duplo.new())
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.IR_ENTRAR), "Conta de convidado: foco em Entrar com e-mail")


func test_foco_inicial_do_passo_conta_logada_e_o_primeiro_botao_do_desenho_logado() -> void:
	var verificada := _nova(_logado(true))
	assert_eq(verificada.foco_atual(), _item(verificada, ContaTela.Acao.SAIR), "Conta logada verificada: foco em Sair")
	var nao_verificada := _nova(_logado(false))
	assert_eq(nao_verificada.foco_atual(), _item(nao_verificada, ContaTela.Acao.REENVIAR), "nao verificada: foco em Reenviar")


func test_foco_inicial_de_entrar_e_o_campo_de_email_ao_abrir_e_ao_vir_do_menu() -> void:
	var direto := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	assert_eq(direto.foco_atual(), ContaTela.Item.CAMPO_EMAIL, "abrir em Entrar: foco no campo de e-mail")
	var do_menu := _nova(Duplo.new())
	_tocar(do_menu, do_menu.rect_acao(ContaTela.Acao.IR_ENTRAR))
	assert_eq(do_menu.passo(), ContaFluxo.Passo.ENTRAR, "foi a Entrar")
	assert_eq(do_menu.foco_atual(), ContaTela.Item.CAMPO_EMAIL, "do menu a Entrar: foco no campo de e-mail, nao no botao Entrar")
	assert_true(do_menu.campo_email().has_focus(), "o LineEdit de e-mail tem o foco do teclado")


func test_foco_inicial_de_criar_conta_e_o_campo_de_email_ao_vir_do_menu() -> void:
	var do_menu := _nova(Duplo.new())
	_tocar(do_menu, do_menu.rect_acao(ContaTela.Acao.IR_CRIAR))
	assert_eq(do_menu.passo(), ContaFluxo.Passo.CRIAR, "foi a Criar conta")
	assert_eq(do_menu.foco_atual(), ContaTela.Item.CAMPO_EMAIL, "do menu a Criar: foco no campo de e-mail")
	assert_eq(_nova(Duplo.new(), ContaFluxo.Passo.CRIAR).foco_atual(), ContaTela.Item.CAMPO_EMAIL, "abrir em Criar: campo de e-mail")


func test_foco_inicial_de_recuperar_e_o_campo_de_email_ao_vir_de_entrar() -> void:
	var de_entrar := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	_tocar(de_entrar, de_entrar.rect_acao(ContaTela.Acao.ESQUECI))
	assert_eq(de_entrar.passo(), ContaFluxo.Passo.RECUPERAR, "foi a Recuperar")
	assert_eq(de_entrar.foco_atual(), ContaTela.Item.CAMPO_EMAIL, "de Entrar a Recuperar: foco no campo de e-mail")
	assert_eq(_nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR).foco_atual(), ContaTela.Item.CAMPO_EMAIL, "abrir em Recuperar: campo")


func test_foco_inicial_do_passo_google_e_o_botao_que_esta_habilitado() -> void:
	var espiao := _novo_espiao()
	var tela := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	await _abrir_google(tela, espiao)
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.VOLTAR), "Google sem o codigo: so o Cancelar esta habilitado, e leva o foco")
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.ABRIR_PAGINA), "com o codigo, o foco vai a Abrir pagina")


func test_foco_inicial_do_passo_verificar_e_ja_verifiquei() -> void:
	var tela := _nova(_logado(false), ContaFluxo.Passo.VERIFICAR_EMAIL)
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.JA_VERIFIQUEI), "Verificar e-mail: foco em Ja verifiquei")


# ---- so https:// sai da tela ----


# Abre o passo Google e o servico de exclusao com `url`; devolve o que chegou ao seam de abrir e ao de copiar. A acao vai pelo
# `_executar_acao` (o ponto onde a URL sai), sem passar pelo botao: o botao recusado ja fica inativo ou oculto pela tela.
func _saidas_da_url(url: String) -> Dictionary:
	var espiao := _novo_espiao()
	var google := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	var abertos: Array[String] = []
	var copiados: Array[String] = []
	google.abrir_url = func(u: String) -> void: abertos.append(u)
	google.copiar_texto = func(t: String) -> void: copiados.append(t)
	await _abrir_google(google, espiao)
	ChumGames.google_code_ready.emit(CODIGO_GOOGLE, url)
	google._executar_acao(ContaTela.Acao.ABRIR_PAGINA)
	google._executar_acao(ContaTela.Acao.COPIAR_LINK)
	var google_botoes := not google.link_manual().is_empty()
	var excluir := _nova(_logado(true, url))
	excluir.abrir_url = func(u: String) -> void: abertos.append(u)
	excluir._executar_acao(ContaTela.Acao.EXCLUIR)
	return {
		"abertos": abertos,
		"copiados": copiados,
		"botoes_do_google": google_botoes,
		"link_excluir": excluir.slot_da_acao(ContaTela.Acao.EXCLUIR) != -1,
	}


func _conferir_url_recusada(url: String) -> void:
	var saidas := await _saidas_da_url(url)
	assert_eq(saidas["abertos"], [], "url recusada nao chega ao seam de abrir (Google e Excluir): '%s'" % url)
	assert_eq(saidas["copiados"], [], "url recusada nao e copiada: '%s'" % url)
	assert_false(saidas["botoes_do_google"], "url recusada: sem link manual nem Copiar link ('%s')" % url)
	assert_false(saidas["link_excluir"], "url recusada: sem Excluir conta (site) ('%s')" % url)


func _conferir_url_aceita(url: String) -> void:
	var saidas := await _saidas_da_url(url)
	assert_eq(saidas["abertos"], [url, url], "url https abre (Google e Excluir), intacta: '%s'" % url)
	assert_eq(saidas["copiados"], [url], "url https e copiada intacta: '%s'" % url)
	assert_true(saidas["botoes_do_google"], "url https: o link manual existe ('%s')" % url)
	assert_true(saidas["link_excluir"], "url https: Excluir conta (site) existe ('%s')" % url)


func test_url_http_nao_abre() -> void:
	await _conferir_url_recusada("http://x.test/a")


func test_url_javascript_nao_abre() -> void:
	await _conferir_url_recusada("javascript:alert(1)")


func test_url_file_nao_abre() -> void:
	await _conferir_url_recusada("file:///c:/x")


func test_url_vazia_nao_abre() -> void:
	await _conferir_url_recusada("")


func test_url_com_espaco_antes_do_esquema_nao_abre() -> void:
	await _conferir_url_recusada("  https://x.test")


func test_url_data_nao_abre() -> void:
	await _conferir_url_recusada("data:text/html,x")


func test_url_https_em_maiusculas_abre() -> void:
	await _conferir_url_aceita("HTTPS://X.TEST/a")


func test_url_https_com_arroba_no_host_abre_porque_e_https() -> void:
	# `https://ok.test@mal.test/` e uma URL https valida (o host real e `mal.test`): a regra e so o esquema, e a pagina
	# ja foi escolhida pelo servidor/addon (nunca digitada). Registrado como aceito de proposito.
	await _conferir_url_aceita("https://ok.test@mal.test/")


# ---- fechar com a animacao de saida ----


func test_fechar_usa_a_animacao_de_saida_e_so_depois_esconde_a_tela() -> void:
	var tela := _nova(Duplo.new())
	assert_true(tela.visible, "aberta")
	tela.fechar()
	assert_false(tela.esta_aberta(), "fechada para quem a usa na hora")
	assert_eq(_fechamentos, [false], "o aviso de fechamento sai na hora")
	assert_true(tela.visible, "a tela ainda esta visivel logo depois de fechar: a saida e animada")
	assert_gt(tela._tweens.size(), 0, "ha o tween de saida do kit")
	_terminar_saida(tela)
	assert_false(tela.visible, "depois do tween a tela some")
	var reaberta := _nova(Duplo.new())
	reaberta.fechar()
	reaberta.abrir()
	_terminar_saida(reaberta)
	assert_true(reaberta.visible, "abrir no meio da saida cancela o desaparecimento")


# ---- cores do kit ----


func test_a_linha_de_erro_usa_a_cor_placa_erro_do_kit_e_o_exemplo_dos_campos_a_placa_sec() -> void:
	var tela := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	assert_eq(tela.cor_fonte_erro(), UiHelpers.kit().label_settings("placa_erro").font_color, "erro na cor `placa_erro` do kit")
	assert_eq(tela.cor_fonte_erro(), Color("a01818"), "o `placa_erro` do kit e o vermelho aprovado da esteira")
	var sec := UiHelpers.kit().label_settings("placa_sec").font_color
	assert_eq(sec, Color("7a5636"), "`placa_sec` do kit ja e a tinta da proposta da esteira")
	assert_eq(tela.campo_email().get_theme_color("font_placeholder_color"), sec, "exemplo do campo de e-mail na tinta da proposta")
	assert_eq(tela.campo_senha().get_theme_color("font_placeholder_color"), sec, "exemplo do campo de senha na tinta da proposta")


# ---- Recuperar: a linha de erro tem o estilo e o espaco da de Entrar ----


func test_recuperar_erro_de_email_invalido_tem_a_mesma_fonte_que_entrar_e_nao_encolhe() -> void:
	var entrar := _nova(Duplo.new(), ContaFluxo.Passo.ENTRAR)
	_preencher(entrar, "sem-arroba", "123456")
	_tocar(entrar, entrar.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	var recuperar := _nova(Duplo.new(), ContaFluxo.Passo.RECUPERAR)
	_preencher(recuperar, "sem-arroba")
	_tocar(recuperar, recuperar.rect_acao(ContaTela.Acao.SUBMETER))
	await wait_process_frames(2)
	assert_eq(recuperar.texto_erro(), entrar.texto_erro(), "o mesmo texto de erro nos dois passos")
	assert_eq(entrar.tamanho_fonte_erro(), ContaTela.TAMANHO_TEXTO, "Entrar: erro no tamanho do kit")
	assert_eq(recuperar.tamanho_fonte_erro(), entrar.tamanho_fonte_erro(), "Recuperar: o erro tem a fonte de Entrar (nao encolhe)")
	assert_eq(recuperar.erro_em_duas_linhas(), entrar.erro_em_duas_linhas(), "quebra em 2 linhas como Entrar")
	assert_lte(recuperar.altura_texto_erro(), recuperar.rect_erro().size.y, "o texto cabe no retangulo")
	var campo := recuperar.rect_item(ContaTela.Item.CAMPO_EMAIL)
	assert_gte(campo.position.y - recuperar.rect_erro().end.y, 8.0, "o erro nao cola no campo: vao de 8 px, como o da dica")
	assert_gte(recuperar.rect_acao(ContaTela.Acao.SUBMETER).position.y, campo.end.y, "o campo nao passa por cima do botao Enviar")
	assert_lte(recuperar.rect_painel().end.y, 640.0, "a placa cabe na tela")
	assert_gte(recuperar.rect_acao(ContaTela.Acao.VOLTAR).end.y, 0.0, "Voltar dentro da placa")
	assert_lte(recuperar.rect_acao(ContaTela.Acao.VOLTAR).end.y, recuperar.rect_painel().end.y, "Voltar dentro da placa")


# ---- f847 T8.corr5: a placa de erro do Google nunca fica sem texto ----


# Login Google de verdade (addon sobre o falso) cuja troca do token devolve a resposta sem sessao que o dono viu no F12; espera o erro.
func _google_com_troca_sem_sessao(raw_conta: Variant) -> ContaTela:
	var servico := _servico_falso(raw_conta)
	(servico.backend_falso as RankingBackendFalso).troca_google_sem_sessao = true
	ChumGames.client.google_login().poll_interval = 0.01
	var tela := _nova(servico)
	tela.abrir(ContaFluxo.Passo.GOOGLE)
	var tentativas := 0
	while tela.estado() != ContaFluxo.Estado.ERRO and tentativas < 300:
		await wait_process_frames(1)
		tentativas += 1
	return tela


# Placa de erro do Google (agnostica do codigo): rotulo visivel, com texto, e o retangulo do no dentro da faixa de erro e da placa.
func _conferir_placa_de_erro_google(tela: ContaTela, rotulo: String) -> void:
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "%s: segue no passo Google" % rotulo)
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "%s: o fluxo esta em erro" % rotulo)
	var no: Label = tela._erro
	assert_true(tela.erro_visivel(), "%s: o rotulo de erro esta visivel" % rotulo)
	assert_true(no.is_visible_in_tree(), "%s: o rotulo de erro aparece na arvore" % rotulo)
	assert_false(no.text.strip_edges().is_empty(), "%s: o rotulo de erro tem texto" % rotulo)
	assert_false(tela.texto_erro().is_empty(), "%s: a tela tem texto de erro" % rotulo)
	var faixa := tela.rect_erro()
	assert_gt(faixa.size.y, 0.0, "%s: a faixa de erro existe" % rotulo)
	var r := Rect2(no.position, no.size)
	assert_true(faixa.grow(0.5).encloses(r), "%s: o rotulo cabe na faixa de erro (rotulo %s, faixa %s)" % [rotulo, r, faixa])
	assert_true(tela.rect_painel().encloses(r), "%s: o rotulo cabe na placa (rotulo %s, placa %s)" % [rotulo, r, tela.rect_painel()])
	assert_lte(tela.altura_texto_erro(), faixa.size.y + 0.5, "%s: o texto cabe na faixa de erro" % rotulo)


func _conferir_placa_de_erro_google_em_2_quadros(tela: ContaTela, rotulo: String) -> void:
	_conferir_placa_de_erro_google(tela, rotulo)
	await wait_process_frames(2)
	_conferir_placa_de_erro_google(tela, rotulo + " (2 quadros depois)")


func test_f847_corr5_google_que_falha_na_troca_mostra_o_erro_dentro_da_placa_com_conta_senha_logada() -> void:
	var tela := await _google_com_troca_sem_sessao("real")
	await _conferir_placa_de_erro_google_em_2_quadros(tela, "conta senha logada")


func test_f847_corr5_google_que_falha_na_troca_mostra_o_erro_dentro_da_placa_com_sessao_anonima() -> void:
	var tela := await _google_com_troca_sem_sessao("anonima")
	await _conferir_placa_de_erro_google_em_2_quadros(tela, "sessao anonima")


# Placa de erro do Google com o codigo pedido, partindo de uma conta senha logada (servico duplo; o fluxo vai a ERRO com `codigo`).
func _google_com_erro(codigo: String) -> ContaTela:
	var espiao := _novo_espiao()
	var tela := _nova(_servico_com_espiao(espiao, _conta_real(true)))
	await _abrir_google(tela, espiao)
	tela.fluxo.estado = ContaFluxo.Estado.ERRO
	tela.fluxo.error_code = codigo
	tela._aplicar_com_foco_inicial()
	return tela


func test_f847_corr5_placa_de_erro_do_google_cabe_para_todo_codigo_conhecido() -> void:
	for codigo: String in ContaErros.TEXTOS.keys():
		var tela := await _google_com_erro(codigo)
		await _conferir_placa_de_erro_google_em_2_quadros(tela, "codigo " + codigo)
		tela.queue_free()


func test_f847_corr5_placa_de_erro_do_google_com_codigo_longo_ocupa_2_linhas_dentro_da_placa() -> void:
	var tela := await _google_com_erro("GOOGLE_EXCHANGE_FAILED")
	assert_true(tela.erro_em_duas_linhas(), "o texto desse codigo e mais largo que a placa: 2 linhas")
	assert_eq(tela.rect_erro().size.y, ContaTela.ERRO_ALTURA_2_LINHAS, "faixa de 2 linhas")
	await _conferir_placa_de_erro_google_em_2_quadros(tela, "codigo longo")


func test_f847_corr5_placa_de_erro_do_google_com_codigo_desconhecido_mostra_a_mensagem_generica() -> void:
	var tela := await _google_com_erro("CODIGO_QUE_O_JOGO_NAO_CONHECE")
	assert_eq(tela.texto_erro(), ContaTela.PREFIXO_ERRO + ContaErros.MSG_GENERICA, "codigo desconhecido: mensagem generica")
	await _conferir_placa_de_erro_google_em_2_quadros(tela, "codigo desconhecido")


func test_f847_corr5_placa_de_erro_do_google_com_codigo_vazio_mostra_a_mensagem_generica() -> void:
	var tela := await _google_com_erro("")
	assert_eq(tela.texto_erro(), ContaTela.PREFIXO_ERRO + ContaErros.MSG_GENERICA, "codigo vazio: mensagem generica")
	await _conferir_placa_de_erro_google_em_2_quadros(tela, "codigo vazio")


# ---- f847 T8.corr6: o numero de linhas visiveis do erro segue a faixa (1 ou 2), sem cortar a 2a linha ----


func test_f847_corr6_erro_de_2_linhas_mostra_as_2_linhas() -> void:
	var tela := await _google_com_erro("GOOGLE_EXCHANGE_FAILED")
	await wait_process_frames(2)
	assert_eq(tela.rect_erro().size.y, ContaTela.ERRO_ALTURA_2_LINHAS, "faixa de 2 linhas")
	var no: Label = tela._erro
	assert_eq(no.max_lines_visible, 2, "faixa de 2 linhas: o rotulo libera 2 linhas (nao corta a 2a)")
	assert_eq(no.get_visible_line_count(), 2, "faixa de 2 linhas: as 2 linhas aparecem")
	assert_eq(no.get_visible_line_count(), no.get_line_count(), "o texto inteiro esta visivel")


func test_f847_corr7_headless_sem_seam_nao_abre_url_no_navegador() -> void:
	var abertas: Array[String] = []
	RankingPrivacidade.abridor_real = func(url: String) -> void: abertas.append(url)
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.ultima_url_suprimida = ""
	assert_eq(DisplayServer.get_name(), "headless", "o GUT roda headless")
	var aberta: bool = RankingPrivacidade.abrir_url("https://exemplo.invalid/")
	assert_false(aberta, "headless: abrir_url nao abre")
	assert_eq(abertas.size(), 0, "headless: o abridor real (OS.shell_open) nao foi chamado")
	assert_eq(RankingPrivacidade.ultima_url_suprimida, "https://exemplo.invalid/", "a URL suprimida fica registrada")
	RankingPrivacidade.ultima_url_suprimida = ""
	assert_true(RankingPrivacidade.abrir_politica(RankingConfigJogo.AMBIENTE_DEV), "politica com URL segue devolvendo true")
	assert_eq(abertas.size(), 0, "abrir_politica sem seam em headless nao chama o abridor real")
	assert_eq(RankingPrivacidade.ultima_url_suprimida, RankingPrivacidade.URL_POLITICA_DEV, "abrir_politica passa pelo ponto unico")
	RankingPrivacidade.abridor_real = Callable()


func test_f847_corr7_fora_do_headless_chama_o_abridor_real() -> void:
	var abertas: Array[String] = []
	RankingPrivacidade.abridor_real = func(url: String) -> void: abertas.append(url)
	RankingPrivacidade.headless_forcado = 0
	var aberta: bool = RankingPrivacidade.abrir_url("https://exemplo.invalid/")
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.abridor_real = Callable()
	assert_true(aberta, "fora do headless: abrir_url abre")
	assert_eq(abertas, ["https://exemplo.invalid/"] as Array[String], "fora do headless: o abridor real recebe a URL")


func test_f847_corr6_erro_de_1_linha_no_passo_google_segue_com_1_linha() -> void:
	var tela := await _google_com_erro("CANCELLED")
	await wait_process_frames(2)
	assert_eq(tela.rect_erro().size.y, ContaTela.LINHA_ALTURA, "mensagem curta: faixa de 1 linha")
	var no: Label = tela._erro
	assert_eq(no.max_lines_visible, 1, "faixa de 1 linha: 1 linha visivel")
	assert_eq(no.get_visible_line_count(), 1, "faixa de 1 linha: so 1 linha aparece")
	assert_eq(no.get_line_count(), 1, "o texto curto cabe inteiro na linha")


func test_f847_corr5_voltar_da_placa_de_erro_do_google_volta_a_conta_sem_piscar_erro() -> void:
	var tela := await _google_com_erro("GOOGLE_EXCHANGE_FAILED")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	for quadro in 3:
		assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "Voltar leva ao passo Conta (quadro %d)" % quadro)
		assert_false(tela.erro_visivel(), "o passo Conta nao mostra o rotulo de erro (quadro %d)" % quadro)
		assert_eq(tela.texto_erro(), "", "o passo Conta nao tem texto de erro (quadro %d)" % quadro)
		for texto: String in _textos_dos_labels(tela):
			assert_false(texto.begins_with(ContaTela.PREFIXO_ERRO), "nenhum rotulo mostra erro depois de Voltar: '%s'" % texto)
		await wait_process_frames(1)


# ---- f848 T10: login Google nativo (Entrando, cancelar, reserva por navegador) ----

const PAINEL_ENTRANDO := Rect2(16, 200, 328, 240)
const PAINEL_RESERVA := Rect2(16, 128, 328, 384)


func _entrar_no_google(tela: ContaTela) -> void:
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	await wait_process_frames(2)


# f848 T10.corr3: o erro (1 ou 2 linhas) nunca encosta no titulo nem invade o 1o botao, em toda placa com a chave `erro`.
func _topo_do_primeiro_botao(tela: ContaTela) -> float:
	var topo := INF
	for i in ContaTela.N_BOTOES:
		var r := tela.rect_item(ContaTela.Item.BOTAO_0 + i)
		if r.size != Vector2.ZERO:
			topo = minf(topo, r.position.y)
	return topo


func _conferir_folgas_do_erro(tela: ContaTela, rotulo: String, duas_linhas: bool) -> void:
	assert_eq(tela.erro_em_duas_linhas(), duas_linhas, "%s: numero de linhas do erro" % rotulo)
	var erro := tela.rect_erro()
	var titulo := tela.rect_titulo()
	assert_gte(
		erro.position.y,
		titulo.end.y + ContaTela.ERRO_FOLGA_TITULO,
		"%s: o erro fica a ERRO_FOLGA_TITULO do titulo (erro %s, titulo %s)" % [rotulo, erro, titulo]
	)
	assert_lte(
		erro.end.y, _topo_do_primeiro_botao(tela), "%s: o erro nao invade o 1o botao (erro %s)" % [rotulo, erro]
	)
	assert_true(tela.rect_painel().encloses(erro), "%s: o erro cabe na placa (erro %s)" % [rotulo, erro])


func test_f848_corr3_erro_de_1_e_2_linhas_nao_encosta_no_titulo_nem_invade_o_1o_botao_em_toda_placa_com_erro() -> void:
	var casos := [["USER_DISABLED", false], ["OFFLINE", true], ["GOOGLE_EXCHANGE_FAILED", true]]
	for caso: Array in casos:
		var codigo: String = caso[0]
		var duas: bool = caso[1]
		var google := await _google_com_erro(codigo)
		await _conferir_folgas_do_erro_google(google, "Google %s" % codigo, duas)
		google.queue_free()
		var servico := DuploNativo.new()
		servico.resposta = ChumGamesAuth.AccountResult.failure(codigo)
		servico.reserva_para = [codigo]
		var reserva := _nova(servico)
		await _entrar_no_google(reserva)
		servico.liberado.emit()
		await wait_process_frames(3)
		assert_eq(reserva.passo(), ContaFluxo.Passo.CONTA, "reserva %s: placa Conta com a reserva" % codigo)
		_conferir_folgas_do_erro(reserva, "reserva %s" % codigo, duas)


func _conferir_folgas_do_erro_google(tela: ContaTela, rotulo: String, duas_linhas: bool) -> void:
	await wait_process_frames(2)
	_conferir_folgas_do_erro(tela, rotulo, duas_linhas)


func test_c2214_nativo_passa_por_entrando_com_o_texto_do_mockup_e_termina_logado() -> void:
	var servico := DuploNativo.new()
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_eq(servico.chamadas_nativo, 1, "C2214: o toque abre a folha nativa uma vez")
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "C2214: passo Google")
	assert_true(tela.entrando(), "C2214: a tela esta em Entrando")
	assert_eq(tela.texto_aviso(), "Entrando...", "C2214: texto exato do mockup")
	assert_eq(tela.texto_estado(), "Um momento.", "C2214: linha secundaria do mockup")
	assert_lte(ContaTela.largura_texto(tela.texto_aviso()), ContaTela.LARGURA_ROTULO_MAX, "C2214: o texto cabe no rotulo")
	assert_eq(tela.rect_painel(), PAINEL_ENTRANDO, "C2214: placa 328x240 centrada")
	assert_eq(tela.rect_aviso(), Rect2(36, 272, 288, 56), "C2214: texto Entrando nas medidas do yaml")
	assert_eq(tela.rect_acao(ContaTela.Acao.VOLTAR), Rect2(36, 376, 288, 52), "C2214: unico botao Cancelar")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.VOLTAR), "Cancelar", "C2214: Cancelar")
	assert_eq(tela.texto_codigo(), "", "C2214: sem codigo no nativo")
	assert_false(tela.codigo_visivel(), "C2214: o bloco do codigo nao aparece")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2214: sem Copiar link")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2214: sem Abrir pagina")
	servico.liberado.emit()
	await _esperar_fechar(tela)
	assert_eq(_fechamentos, [true], "C2214: o login nativo conclui e fecha a tela com a conta pronta")
	assert_true(servico.real, "C2214: termina logado")


func test_c2214_nativo_nao_vence_o_prazo_de_5_min_do_codigo() -> void:
	var servico := DuploNativo.new()
	var tela := _nova(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela.abrir()
	await _entrar_no_google(tela)
	agora[0] += ContaFluxo.GOOGLE_PRAZO_MS * 2
	await wait_process_frames(2)
	assert_eq(tela.estado(), ContaFluxo.Estado.AGUARDANDO, "o nativo segue esperando alem dos 5 min do codigo")
	assert_true(tela.entrando(), "segue em Entrando")


func test_c2215_cancelar_a_folha_volta_ao_menu_conta_sem_erro_e_com_os_botoes_de_entrada() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("CANCELLED")
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_true(tela.entrando(), "C2215: antes do resultado esta em Entrando")
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2215: volta ao menu Conta")
	assert_eq(tela.texto_erro(), "", "C2215: sem mensagem de erro")
	assert_false(tela.erro_visivel(), "C2215: a linha de erro nao aparece")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.IR_ENTRAR), -1, "C2215: Entrar com e-mail visivel")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.IR_CRIAR), -1, "C2215: Criar conta visivel")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.GOOGLE), -1, "C2215: Entrar com Google visivel")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), -1, "C2215: cancelar nao oferece a reserva")
	assert_eq(tela.rect_painel(), PAINEL_CONTA, "C2215: o menu Conta de sempre")
	assert_true(tela.esta_aberta(), "C2215: a tela segue aberta")


func test_c2215_cancelar_pelo_botao_da_tela_entrando_avisa_o_servico_e_volta_a_conta() -> void:
	var servico := DuploNativo.new()
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(servico.cancelamentos, 1, "o servico cancela o login nativo uma vez")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "volta ao menu Conta")
	assert_eq(tela.texto_erro(), "", "sem erro")
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "a resposta tardia nao muda a tela")
	assert_eq(tela.texto_erro(), "", "a resposta tardia nao mostra erro")


func test_c2216_sem_credencial_mostra_aviso_curto_e_o_botao_entrar_pelo_navegador() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("GOOGLE_NATIVE_UNAVAILABLE")
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2216: fica no passo Conta")
	assert_eq(tela.texto_erro(), "! O Google não abriu aqui.", "C2216: aviso curto do mockup")
	assert_true(tela.erro_visivel(), "C2216: o aviso aparece")
	assert_false(tela.erro_em_duas_linhas(), "C2216: o aviso cabe em 1 linha")
	assert_eq(tela.rect_painel(), PAINEL_RESERVA, "C2216: placa 328x384 do mockup")
	assert_eq(tela.rect_erro(), Rect2(36, 208, 288, 28), "C2216: aviso sob o titulo")
	assert_eq(tela.texto_base_botao(ContaTela.Acao.GOOGLE_NAVEGADOR), "Entrar pelo navegador", "C2216: botao da reserva visivel")
	assert_eq(tela.rect_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), Rect2(36, 368, 288, 52), "C2216: lugar do botao Google")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE), -1, "C2216: o botao Entrar com Google sai")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.IR_ENTRAR), -1, "C2216: e-mail segue visivel")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.IR_CRIAR), -1, "C2216: criar conta segue visivel")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.VOLTAR), -1, "C2216: Voltar segue visivel")
	assert_true(
		tela.rect_painel().encloses(tela.rect_acao(ContaTela.Acao.VOLTAR)), "C2216: Voltar dentro da placa"
	)
	assert_lte(
		ContaTela.largura_texto(tela.texto_base_botao(ContaTela.Acao.GOOGLE_NAVEGADOR)),
		ContaTela.LARGURA_ROTULO_MAX,
		"C2216: o texto do botao cabe em LARGURA_ROTULO_MAX"
	)


func test_c2216_a_reserva_so_aparece_quando_o_servico_a_oferece_para_o_codigo() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("OFFLINE")
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "C2216: erro que o servico nao trata como reserva fica no passo Google")
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "C2216: com a mensagem de erro")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), -1, "C2216: sem a condicao do servico o botao nao existe")
	var servico2 := DuploNativo.new()
	servico2.resposta = ChumGamesAuth.AccountResult.failure("OFFLINE")
	servico2.reserva_para = ["OFFLINE"]
	var tela2 := _nova(servico2)
	await _entrar_no_google(tela2)
	servico2.liberado.emit()
	await wait_process_frames(3)
	assert_ne(tela2.slot_da_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), -1, "C2216: a visibilidade segue o servico, nao um codigo fixo da tela")


func test_c2216_entrar_pelo_navegador_segue_o_passo_google_com_codigo_e_copiar_link() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("GOOGLE_NATIVE_UNAVAILABLE")
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	servico.liberado.emit()
	await wait_process_frames(3)
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE_NAVEGADOR))
	await wait_process_frames(2)
	assert_eq(servico.chamadas_navegador, 1, "a reserva chama entrar_com_google_navegador uma vez")
	assert_eq(servico.chamadas_nativo, 1, "a reserva nao reabre a folha nativa")
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "segue o passo Google de hoje")
	assert_false(tela.entrando(), "a reserva nao comeca em Entrando")
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "o codigo aparece")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "Copiar link presente")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "Abrir pagina presente")


func _reserva_com_pagina_aberta(servico: DuploNativo) -> ContaTela:
	servico.nativo = false
	var tela := _nova(servico)
	tela.abrir_url = func(_url: String) -> void: pass
	await _entrar_no_google(tela)
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	return tela


func test_c2217_foco_na_reserva_mostra_entrando_e_confere_uma_vez_por_retorno() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C2217: com o codigo entregue e sem tocar Abrir pagina o retorno confere uma vez")
	assert_true(tela.entrando(), "C2217: mostra Entrando")
	assert_eq(tela.texto_aviso(), "Entrando...", "C2217: com o texto do mockup")
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C2217: conferencia em curso nao chama de novo")
	agora[0] += 10000
	servico.google_conferencia_concluida.emit()
	assert_false(tela.entrando(), "C2217: login pendente volta para a espera")
	assert_false(tela.esperando_login_no_navegador(), "C2217: sem tocar Abrir pagina a placa e a de antes")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2217: o botao Abrir pagina segue na placa")
	assert_eq(tela.rect_painel().size, Vector2(328, 432), "C2217: pendente volta para a placa de 432")
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "C2217: a espera mostra o codigo de novo")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2217: e o Copiar link")
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 2, "C2217: novo retorno, nova conferencia")


func test_c2217_conferencia_pendente_segura_o_entrando_ate_10_s_e_depois_volta_para_a_espera() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	agora[0] += 2000
	servico.google_conferencia_concluida.emit()
	await wait_process_frames(2)
	assert_true(tela.entrando(), "C2217: pendente aos 2 s segue em Entrando")
	assert_eq(tela.texto_aviso(), "Entrando...", "C2217: com o texto do mockup aos 2 s")
	agora[0] += ContaTela.ENTRANDO_MIN_MS - 2000 - 1
	await wait_process_frames(2)
	assert_true(tela.entrando(), "C2217: aos 9,999 s ainda segura")
	agora[0] += 1
	await wait_process_frames(2)
	assert_false(tela.entrando(), "C2217: aos 10 s volta para a espera")
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "C2217: a espera mostra o codigo")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2217: e o Copiar link")


func test_c2217_login_concluido_aos_5_s_durante_o_entrando_segurado_sai_logado_sem_passar_pela_espera() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	servico.google_conferencia_concluida.emit()
	agora[0] += 5000
	await wait_process_frames(2)
	assert_true(tela.entrando(), "C2217: segue em Entrando ate o login chegar")
	servico.liberado.emit()
	await _esperar_fechar(tela)
	assert_eq(_fechamentos, [true], "C2217: o login concluido aos 5 s fecha a tela com a conta pronta")
	assert_false(tela.entrando(), "C2217: sem Entrando depois de logado")


func test_c2217_erro_durante_o_entrando_segurado_mostra_o_erro_sem_entrando_preso() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("LOGIN_CODE_EXPIRED")
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	servico.google_conferencia_concluida.emit()
	agora[0] += 3000
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_false(tela.entrando(), "C2217: o erro tira a tela de Entrando")
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "C2217: o fluxo mostra o erro")
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("LOGIN_CODE_EXPIRED"), "C2217: a mensagem do erro")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.VOLTAR), -1, "C2217: Voltar para sair do erro")


func test_c2217_foco_de_novo_durante_o_entrando_segurado_nao_chama_check_now_outra_vez() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	servico.google_conferencia_concluida.emit()
	agora[0] += 1000
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C2217: o Entrando segurado nao confere de novo")
	assert_true(tela.entrando(), "C2217: segue em Entrando")


func test_c2217_cancelar_durante_o_entrando_segurado_volta_ao_menu_conta() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	servico.google_conferencia_concluida.emit()
	assert_true(tela.entrando(), "C2217: segurado")
	agora[0] += 101
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(servico.cancelamentos, 1, "C2217: Cancelar avisa o servico")
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2217: volta ao menu Conta")
	assert_false(tela.entrando(), "C2217: nada preso em Entrando")


func test_c2217_foco_antes_do_codigo_entregue_nao_confere() -> void:
	var servico := DuploNativo.new()
	servico.nativo = false
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_true(tela.link_manual().is_empty(), "C2217: o codigo ainda nao foi entregue")
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 0, "C2217: antes do code_ready o foco nao confere")
	assert_false(tela.entrando(), "C2217: antes do code_ready a tela nao muda")
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C2217: depois do code_ready o foco confere")


func test_c2217_foco_fora_da_reserva_nao_confere() -> void:
	var servico := DuploNativo.new()
	var tela := _nova(servico)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 0, "C2217: no menu Conta o foco nao confere")
	agora[0] += 101
	await _entrar_no_google(tela)
	assert_true(tela.entrando(), "C2217: nativo em Entrando")
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 0, "C2217: a folha nativa fechando nao chama conferir_login_google")
	assert_true(tela.entrando(), "C2217: o nativo segue em Entrando")
	tela.fechar(false)
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 0, "C2217: tela fechada nao confere")


# Na web o foco so chega como notificacao de janela.
func test_c5432_foco_da_janela_com_o_codigo_entregue_confere_uma_vez_e_mostra_entrando() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	tela._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C5432: a volta pela janela confere uma vez")
	assert_true(tela.entrando(), "C5432: mostra Entrando")
	assert_eq(tela.texto_aviso(), "Entrando...", "C5432: com o texto do mockup")


func test_c5433_foco_do_app_e_da_janela_na_mesma_volta_fazem_uma_conferencia_so() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	tela._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C5433: o segundo aviso nao chama de novo")
	assert_eq(servico.anuncios, 1, "C5433: uma conferencia so")


func test_c5433_primeiro_foco_sem_anuncio_do_addon_nao_abre_duas_conferencias() -> void:
	var servico := DuploNativo.new()
	var tela := await _reserva_com_pagina_aberta(servico)
	servico.anuncia = false
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(tela.entrando(), "C5433: sem anuncio a tela nao muda")
	servico.anuncia = true
	tela._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	assert_eq(servico.conferencias, 2, "C5433: sem anuncio a tela chama de novo; a chamada que nao abre consulta e no-op no addon")
	assert_eq(servico.anuncios, 1, "C5433: o segundo aviso abre a unica conferencia")
	assert_true(tela.entrando(), "C5433: e a tela mostra Entrando")


func test_c5434_foco_da_janela_antes_do_codigo_ou_no_login_nativo_nao_confere() -> void:
	var servico := DuploNativo.new()
	servico.nativo = false
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_true(tela.link_manual().is_empty(), "C5434: o codigo ainda nao foi entregue")
	tela._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	assert_eq(servico.conferencias, 0, "C5434: antes do code_ready a janela nao confere")
	assert_false(tela.entrando(), "C5434: a tela nao muda")
	var nativo := DuploNativo.new()
	var tela_nativa := _nova(nativo)
	await _entrar_no_google(tela_nativa)
	assert_true(tela_nativa.entrando(), "C5434: nativo em Entrando")
	tela_nativa._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	assert_eq(nativo.conferencias, 0, "C5434: a folha nativa fechando nao confere")


func test_c2218_conta_ja_vinculada_mostra_a_mensagem_e_nao_fica_preso_em_entrando() -> void:
	var servico := DuploNativo.new()
	servico.resposta = ChumGamesAuth.AccountResult.failure("GOOGLE_ALREADY_LINKED")
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_true(tela.entrando(), "C2218: antes do resultado esta em Entrando")
	servico.liberado.emit()
	await wait_process_frames(3)
	assert_false(tela.entrando(), "C2218: nao fica preso em Entrando")
	assert_eq(tela.passo(), ContaFluxo.Passo.GOOGLE, "C2218: a mensagem aparece na placa de erro do Google, nao no menu da reserva")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), -1, "C2218: conta ja vinculada nao oferece a reserva por navegador")
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "C2218: o fluxo mostra o erro")
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("GOOGLE_ALREADY_LINKED"), "C2218: a mensagem existente")
	assert_true(tela.erro_visivel(), "C2218: a mensagem aparece")
	assert_ne(tela.texto_aviso(), "Entrando...", "C2218: o texto Entrando some")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.VOLTAR), -1, "C2218: Voltar para sair do erro")


# RankingService real (addon espiao) com o plugin Android falso: o ramo nativo de ponta a ponta, sem o duplo da tela.
func _servico_nativo(plugin: PluginFalso, espiao: EspiaoAddon) -> Node:
	var servico := _servico_falso()
	RankingApelidoStore.new(APELIDO_USER).limpar()
	servico.addon = espiao
	# Convidado ate o token chegar ao addon; depois, conta real e verificada.
	servico.fonte_conta = func() -> Dictionary:
		if espiao.total("sign_in_with_google_token") > 0:
			return _conta_real(true)
		return {"uid": "anonimo", "is_real_account": false, "email_verified": false}
	servico.ligado_falso = false
	var nativo := GoogleNativo.new()
	nativo.fonte_android = func() -> bool: return true
	nativo.fonte_singleton = func() -> Object: return plugin
	nativo.fonte_client_id = func() -> String: return "client-id-web-falso.apps.googleusercontent.com"
	servico.google_nativo = nativo
	return servico


func test_c2214_servico_real_com_plugin_falso_passa_por_entrando_e_termina_logado() -> void:
	var plugin := PluginFalso.new()
	plugin.sucesso = true
	var espiao := _novo_espiao()
	var tela := _nova(_servico_nativo(plugin, espiao), ContaFluxo.Passo.CONTA)
	assert_true(tela.servico.google_nativo_disponivel(), "o servico oferece o login nativo")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	assert_true(tela.entrando(), "C2214: Entrando desde o toque, antes do resultado")
	await wait_process_frames(4)
	assert_eq(espiao.total("sign_in_with_google_token"), 1, "C2214: o token do plugin chega ao addon uma vez")
	assert_eq(espiao.total("start_google_login"), 0, "C2214: sem fluxo por codigo no nativo")
	assert_false(tela.entrando(), "C2214: o resultado tira a tela de Entrando")
	# Conta real e verificada, ainda sem apelido neste servico: o fluxo segue para o passo Apelido (logado, sem outra acao).
	assert_eq(tela.passo(), ContaFluxo.Passo.APELIDO, "C2214: termina logado (so falta o apelido)")


func test_c2215_servico_real_com_plugin_cancelado_volta_ao_menu_conta_sem_erro() -> void:
	var plugin := PluginFalso.new()
	plugin.codigo = "cancelled"
	var espiao := _novo_espiao()
	var tela := _nova(_servico_nativo(plugin, espiao))
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	await wait_process_frames(3)
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2215: cancelar a folha volta ao menu Conta")
	assert_eq(tela.texto_erro(), "", "C2215: sem mensagem de erro")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.GOOGLE), -1, "C2215: Entrar com Google visivel")


func test_c2216_servico_real_sem_credencial_ou_sem_suporte_oferece_a_reserva() -> void:
	for codigo_do_plugin: String in ["no_credential", "unsupported"]:
		var plugin := PluginFalso.new()
		plugin.codigo = codigo_do_plugin
		var tela := _nova(_servico_nativo(plugin, _novo_espiao()))
		_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
		await wait_process_frames(3)
		assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2216: %s fica no menu Conta" % codigo_do_plugin)
		assert_eq(tela.texto_erro(), "! O Google não abriu aqui.", "C2216: %s mostra o aviso curto" % codigo_do_plugin)
		assert_eq(
			tela.texto_base_botao(ContaTela.Acao.GOOGLE_NAVEGADOR), "Entrar pelo navegador", "C2216: %s oferece a reserva" % codigo_do_plugin
		)
		assert_lte(
			ContaTela.largura_texto(tela.texto_base_botao(ContaTela.Acao.GOOGLE_NAVEGADOR)),
			ContaTela.LARGURA_ROTULO_MAX,
			"C2216: o texto do botao cabe no rotulo"
		)


func test_c2222_servico_real_com_plugin_sem_rede_mostra_sem_conexao_com_saida_e_sem_reserva() -> void:
	var plugin := PluginFalso.new()
	plugin.codigo = "network"
	var tela := _nova(_servico_nativo(plugin, _novo_espiao()))
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	await wait_process_frames(3)
	assert_false(tela.entrando(), "C2222: nao fica preso em Entrando")
	assert_eq(tela.estado(), ContaFluxo.Estado.ERRO, "C2222: o fluxo mostra o erro")
	assert_eq(tela.texto_erro(), "! Sem conexão. Confira a internet.", "C2222: texto de ContaErros para OFFLINE")
	assert_true(tela.erro_visivel(), "C2222: a mensagem aparece")
	assert_ne(tela.texto_aviso(), "Entrando...", "C2222: o texto Entrando some")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.GOOGLE_NAVEGADOR), -1, "C2222: sem botao Entrar pelo navegador")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.VOLTAR), -1, "C2222: Voltar para sair do erro")


func test_c2217_foco_com_o_addon_real_nunca_deixa_a_tela_presa_em_entrando() -> void:
	var servico := _servico_falso()
	var tela := _nova(servico)
	tela.abrir_url = func(_url: String) -> void: pass
	ChumGames.client.google_login().poll_interval = 0.01
	_tocar(tela, tela.rect_acao(ContaTela.Acao.GOOGLE))
	var tentativas := 0
	while tela.link_manual().is_empty() and tentativas < 120:
		await wait_process_frames(1)
		tentativas += 1
	_tocar(tela, tela.rect_acao(ContaTela.Acao.ABRIR_PAGINA))
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait_process_frames(30)
	# O transporte falso conclui o login na conferencia: sem apelido, a tela segue para Apelido (sem "Entrando..." preso).
	assert_false(tela.entrando(), "C2217: depois da conferencia a tela nao fica em Entrando")
	assert_eq(tela.passo(), ContaFluxo.Passo.APELIDO, "C2217: o login concluido pela conferencia segue o fluxo sem outra acao")


func test_c2219_web_e_desktop_mantem_o_passo_google_com_codigo_e_copiar_link() -> void:
	var servico := DuploNativo.new()
	servico.nativo = false
	var tela := _nova(servico)
	await _entrar_no_google(tela)
	assert_eq(servico.chamadas_nativo, 1, "C2219: o servico decide o caminho (entrar_com_google)")
	assert_eq(servico.chamadas_navegador, 0, "C2219: a reserva nao e disparada sozinha")
	assert_false(tela.entrando(), "C2219: sem Entrando no fluxo por codigo")
	assert_eq(tela.rect_painel().size, Vector2(328, 432), "C2219: a placa de 432 de hoje antes do codigo")
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "C2219: o codigo aparece")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2219: Copiar link")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2219: Abrir pagina presente")
	var passo_antes := tela.passo()
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(servico.conferencias, 1, "C2219: com o codigo entregue o retorno confere uma vez (o navegador abre sozinho)")
	assert_eq(tela.passo(), passo_antes, "C2219: o passo Google segue o mesmo")


# f848 T10.corr4: no Android o addon abre o navegador sozinho antes do `code_ready`; a tela vai direto a espera.
func _reserva_android(servico: DuploNativo, android: bool, abertos: Array[String]) -> ContaTela:
	servico.nativo = false
	var tela := _nova(servico)
	tela.abrir_url = func(url: String) -> void: abertos.append(url)
	tela.fonte_android = func() -> bool: return android
	await _entrar_no_google(tela)
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	return tela


func test_c2217_android_code_ready_leva_direto_a_placa_de_espera_sem_abrir_o_navegador_de_novo() -> void:
	var abertos: Array[String] = []
	var tela := await _reserva_android(DuploNativo.new(), true, abertos)
	assert_eq(tela.texto_aviso().replace("\n", " "), "Termine o login no navegador.", "C2217: Android vai direto a espera")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2217: Android sem Abrir pagina")
	assert_ne(tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), -1, "C2217: Android com Copiar link")
	assert_eq(tela.foco_atual(), _item(tela, ContaTela.Acao.COPIAR_LINK), "C2217: Android com o foco em Copiar link")
	assert_eq(tela.texto_codigo(), CODIGO_GOOGLE, "C2217: Android com o codigo visivel")
	assert_eq(tela.rect_painel().size, Vector2(328, 384), "C2217: Android com a placa 328x384")
	assert_eq(abertos, [], "C2217: a tela nao abre o navegador (o addon ja abriu)")


func test_c2217_fora_do_android_code_ready_segue_a_placa_432_com_abrir_pagina() -> void:
	var abertos: Array[String] = []
	var tela := await _reserva_android(DuploNativo.new(), false, abertos)
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2217: fora do Android o botao Abrir pagina existe")
	assert_eq(tela.rect_painel().size, Vector2(328, 432), "C2217: fora do Android a placa e a de 432")
	assert_eq(tela.texto_aviso().replace("\n", " "), "Entre com sua conta Google no navegador.", "C2217: fora do Android a instrucao e a de antes")
	assert_eq(abertos, [], "C2217: nada abre sozinho fora do Android")


func test_c2217_android_foco_de_volta_mostra_entrando_e_pendente_volta_a_placa_de_espera() -> void:
	var servico := DuploNativo.new()
	var abertos: Array[String] = []
	var tela := await _reserva_android(servico, true, abertos)
	var agora: Array[int] = [1000]
	tela.relogio = func() -> int: return agora[0]
	tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_true(tela.entrando(), "C2217: Android, o foco de volta mostra Entrando")
	assert_eq(tela.texto_aviso(), "Entrando...", "C2217: Android, com o texto do mockup")
	servico.google_conferencia_concluida.emit()
	agora[0] += ContaTela.ENTRANDO_MIN_MS
	await wait_process_frames(2)
	assert_false(tela.entrando(), "C2217: Android, pendente depois do tempo minimo sai de Entrando")
	assert_eq(tela.rect_painel().size, Vector2(328, 384), "C2217: Android, volta a placa de espera 384")
	assert_eq(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2217: Android, sem Abrir pagina na volta")
	assert_eq(tela.texto_aviso().replace("\n", " "), "Termine o login no navegador.", "C2217: Android, a volta mostra o texto da espera")


func test_c2217_android_prazo_vencido_na_espera_mostra_o_erro_com_voltar() -> void:
	var abertos: Array[String] = []
	var agora: Array[int] = [1000]
	var servico := DuploNativo.new()
	servico.nativo = false
	var tela := _nova(servico)
	tela.fonte_android = func() -> bool: return true
	tela.relogio = func() -> int: return agora[0]
	tela.abrir()
	tela.abrir_url = func(url: String) -> void: abertos.append(url)
	await _entrar_no_google(tela)
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_true(tela.esperando_login_no_navegador(), "C2217: na espera antes do prazo")
	agora[0] += ContaFluxo.GOOGLE_PRAZO_MS
	await wait_process_frames(2)
	assert_eq(tela.texto_erro(), "! " + ContaErros.texto("LOGIN_CODE_EXPIRED"), "C2217: aos 5 min mostra o codigo vencido")
	assert_false(tela.esperando_login_no_navegador(), "C2217: a espera acaba com o prazo")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2217: Voltar leva ao menu Conta")
	assert_eq(abertos, [], "C2217: a tela nao abriu o navegador")


func test_c2217_android_com_url_insegura_nao_entra_na_espera() -> void:
	var servico := DuploNativo.new()
	servico.nativo = false
	var tela := _nova(servico)
	tela.fonte_android = func() -> bool: return true
	await _entrar_no_google(tela)
	servico.google_code_ready.emit(CODIGO_GOOGLE, "http://exemplo.invalid")
	assert_false(tela.esperando_login_no_navegador(), "C2217: URL sem https nao liga a espera")
	assert_ne(tela.texto_aviso().replace("\n", " "), "Termine o login no navegador.", "C2217: o texto de espera nao aparece")


func test_c2217_android_cancelar_na_espera_volta_ao_menu_e_login_novo_nao_herda_a_pagina_aberta() -> void:
	var servico := DuploNativo.new()
	var abertos: Array[String] = []
	var tela := await _reserva_android(servico, true, abertos)
	assert_true(tela.esperando_login_no_navegador(), "C2217: na espera")
	_tocar(tela, tela.rect_acao(ContaTela.Acao.VOLTAR))
	assert_eq(tela.passo(), ContaFluxo.Passo.CONTA, "C2217: Cancelar volta ao menu Conta")
	assert_false(tela._pagina_aberta, "C2217: a pagina aberta nao sobra depois de cancelar")
	tela.fonte_android = func() -> bool: return false
	await _entrar_no_google(tela)
	servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	assert_ne(tela.slot_da_acao(ContaTela.Acao.ABRIR_PAGINA), -1, "C2217: o login novo comeca com Abrir pagina")
	assert_eq(tela.rect_painel().size, Vector2(328, 432), "C2217: o login novo comeca na placa de 432")


# ---- f872 T1: o login Google do addon abre a pagina por `RankingPrivacidade.abrir_url` ----

const URL_FINAL_GOOGLE_F872 := "/entrar?c=ABCDEFGHJKMNPQ"


# Troca o abridor do addon por um espiao ANTES do login: se o servico nao o substituir, nenhuma guia real abre.
func _espiar_abridor_do_addon(chamadas: Array[String]) -> void:
	var login: ChumGamesGoogleLogin = ChumGames.client.google_login()
	login.poll_interval = 0.01
	login.url_opener = func(url: String) -> void: chamadas.append(url)


# `headless_forcado = 0` + abridor real espiao: nada chega ao `OS.shell_open`.
func _espiar_abridor_real(chamadas: Array[String], retorno: Error = OK) -> void:
	RankingPrivacidade.headless_forcado = 0
	RankingPrivacidade.abridor_real = func(url: String) -> Error:
		chamadas.append(url)
		return retorno


func _conferir_login_google_suprimido(metodo: StringName) -> void:
	var no_addon: Array[String] = []
	var reais: Array[String] = []
	var servico := _servico_falso()
	_espiar_abridor_do_addon(no_addon)
	_espiar_abridor_real(reais)
	var resultado: ChumGamesAuth.AccountResult = await servico.call(metodo)
	assert_true(resultado.ok, "%s: o login segue ate o fim" % metodo)
	assert_eq(no_addon.size(), 0, "%s: o abridor do addon foi substituido" % metodo)
	assert_eq(reais.size(), 0, "%s: host .test nao chega ao abridor real" % metodo)
	assert_true(
		RankingPrivacidade.ultima_url_suprimida.ends_with(URL_FINAL_GOOGLE_F872),
		"%s: URL suprimida = '%s'" % [metodo, RankingPrivacidade.ultima_url_suprimida]
	)
	assert_push_warning_count(0, "%s: supressao nao e falha de abrir o navegador" % metodo)


func test_f872_entrar_com_google_no_ranking_falso_suprime_a_url_test() -> void:
	await _conferir_login_google_suprimido(&"entrar_com_google")


func test_f872_entrar_com_google_navegador_no_ranking_falso_suprime_a_url_test() -> void:
	await _conferir_login_google_suprimido(&"entrar_com_google_navegador")


# Login Google com `web_base_url` real e fora do headless; devolve o que chegou ao abridor real.
func _login_google_com_url_real(retorno: Error) -> Array[String]:
	var no_addon: Array[String] = []
	var reais: Array[String] = []
	var servico := _servico_falso()
	ChumGames.client.auth.config.web_base_url = "https://exemplo.invalid"
	_espiar_abridor_do_addon(no_addon)
	_espiar_abridor_real(reais, retorno)
	var resultado: ChumGamesAuth.AccountResult = await servico.entrar_com_google_navegador()
	assert_true(resultado.ok, "o login segue ate o fim")
	assert_eq(no_addon.size(), 0, "o abridor do addon foi substituido")
	return reais


func test_f872_login_google_com_url_real_chega_ao_abridor_real_com_a_url() -> void:
	var reais := await _login_google_com_url_real(OK)
	assert_eq(reais, ["https://exemplo.invalid" + URL_FINAL_GOOGLE_F872] as Array[String], "o abridor real recebe a URL")
	assert_eq(RankingPrivacidade.ultima_url_suprimida, "", "nada suprimido")
	assert_push_warning_count(0, "abriu: sem aviso")


func test_f872_falha_real_ao_abrir_o_navegador_no_login_google_mantem_o_aviso_do_addon() -> void:
	var reais := await _login_google_com_url_real(ERR_CANT_OPEN)
	assert_eq(reais.size(), 1, "o abridor real foi chamado uma vez")
	assert_push_warning("nao foi possivel abrir o navegador")


func test_f872_login_google_depois_de_o_auth_ser_trocado_continua_passando_por_abrir_url() -> void:
	var no_addon: Array[String] = []
	var reais: Array[String] = []
	var servico := _servico_falso()
	var antiga: ChumGamesGoogleLogin = ChumGames.client.google_login()
	# Instancia presa a outro `auth`: a proxima `google_login()` recria o login, com o abridor padrao do addon.
	antiga.auth = null
	_espiar_abridor_do_addon(no_addon)
	assert_ne(ChumGames.client.google_login(), antiga, "fixture: o client recriou a instancia")
	_espiar_abridor_real(reais)
	var resultado: ChumGamesAuth.AccountResult = await servico.entrar_com_google()
	assert_true(resultado.ok, "o login segue ate o fim")
	assert_eq(no_addon.size(), 0, "a instancia nova tambem recebe o abridor do jogo")
	assert_eq(reais.size(), 0, "host .test nao chega ao abridor real")
	assert_true(
		RankingPrivacidade.ultima_url_suprimida.ends_with(URL_FINAL_GOOGLE_F872),
		"URL suprimida = '%s'" % RankingPrivacidade.ultima_url_suprimida
	)


# ---- f729 T1 (A1): o gesto que trouxe o foco nao cancela o login ----


class CenaA1:
	extends RefCounted
	var tela: ContaTela
	var servico: DuploNativo
	var agora: int = 1000
	var abertos: Array[String] = []
	var copiados: Array[String] = []


# Reserva por codigo com relogio injetado (antes de `abrir`, que o entrega ao fluxo). `espera` = depois de "Abrir pagina".
func _cena_a1(espera: bool = false, com_codigo: bool = true, inicio_ms: int = 1000) -> CenaA1:
	var c := CenaA1.new()
	c.agora = inicio_ms
	c.servico = DuploNativo.new()
	c.servico.nativo = false
	c.tela = _nova(c.servico)
	c.tela.relogio = func() -> int: return c.agora
	c.tela.abrir()
	c.tela.abrir_url = func(url: String) -> void: c.abertos.append(url)
	c.tela.copiar_texto = func(texto: String) -> void: c.copiados.append(texto)
	await _entrar_no_google(c.tela)
	if com_codigo:
		c.servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
		if espera:
			c.tela.acionar_acao(ContaTela.Acao.ABRIR_PAGINA)
			c.abertos.clear()
		assert_eq(c.tela.esperando_login_no_navegador(), espera, "fixture: placa inicial ou de espera")
	return c


func _ponteiro(tela: ContaTela, mouse: bool, pos: Vector2, pressed: bool) -> void:
	if not mouse:
		tela.tratar_evento(_toque(pos, pressed))
		return
	var e := InputEventMouseButton.new()
	e.device = 0
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.pressed = pressed
	tela.tratar_evento(e)


func _clicar(tela: ContaTela, mouse: bool, pos: Vector2) -> void:
	_ponteiro(tela, mouse, pos, true)
	_ponteiro(tela, mouse, pos, false)


func _centro(c: CenaA1, acao: int) -> Vector2:
	return c.tela.rect_acao(acao).get_center()


func _cai_em(c: CenaA1, acao: int, ponto: Vector2) -> void:
	assert_true(c.tela.rect_acao(acao).has_point(ponto), "pre-condicao: o ponto cai no botao da placa nova")


func _conferir_login_de_pe(c: CenaA1, rotulo: String) -> void:
	assert_eq(c.servico.cancelamentos, 0, "%s: nao cancela o login" % rotulo)
	assert_eq(c.tela.passo(), ContaFluxo.Passo.GOOGLE, "%s: segue no passo Google" % rotulo)
	assert_eq(c.tela.estado(), ContaFluxo.Estado.AGUARDANDO, "%s: segue aguardando" % rotulo)
	assert_true(c.tela.entrando(), "%s: segue em Entrando" % rotulo)


func _foco_e_clique_no_mesmo_quadro(mouse: bool, espera: bool) -> void:
	var c := await _cena_a1(espera)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_cai_em(c, ContaTela.Acao.VOLTAR, ponto)
	_clicar(c.tela, mouse, ponto)
	_conferir_login_de_pe(c, "foco e clique no mesmo quadro")


func _foco_no_meio_do_gesto(mouse: bool, espera: bool) -> void:
	var c := await _cena_a1(espera)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	_ponteiro(c.tela, mouse, ponto, true)
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_cai_em(c, ContaTela.Acao.VOLTAR, ponto)
	_ponteiro(c.tela, mouse, ponto, false)
	_conferir_login_de_pe(c, "foco entre pressionar e soltar")
	assert_eq(c.copiados, [] as Array[String], "nada copiado")
	if espera:
		return
	# Na tela inicial o "Copiar link" nao tem botao de mesmo indice na placa nova; "Abrir pagina" tem (o "Cancelar").
	var d := await _cena_a1(false)
	var alvo := _centro(d, ContaTela.Acao.COPIAR_LINK)
	_ponteiro(d.tela, mouse, _centro(d, ContaTela.Acao.ABRIR_PAGINA), true)
	d.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	_cai_em(d, ContaTela.Acao.VOLTAR, alvo)
	_ponteiro(d.tela, mouse, alvo, false)
	_conferir_login_de_pe(d, "gesto comecado no 1o botao da placa antiga")


func test_c5531_inicial_toque_foco_e_clique_no_mesmo_quadro_nao_cancela() -> void:
	await _foco_e_clique_no_mesmo_quadro(false, false)


func test_c5532_inicial_mouse_foco_e_clique_no_mesmo_quadro_nao_cancela() -> void:
	await _foco_e_clique_no_mesmo_quadro(true, false)


func test_c5533_espera_toque_foco_e_clique_no_mesmo_quadro_nao_cancela() -> void:
	await _foco_e_clique_no_mesmo_quadro(false, true)


func test_c5534_espera_mouse_foco_e_clique_no_mesmo_quadro_nao_cancela() -> void:
	await _foco_e_clique_no_mesmo_quadro(true, true)


func test_c5535_inicial_toque_foco_no_meio_do_gesto_nenhum_botao_novo_age() -> void:
	await _foco_no_meio_do_gesto(false, false)


func test_c5536_inicial_mouse_foco_no_meio_do_gesto_nenhum_botao_novo_age() -> void:
	await _foco_no_meio_do_gesto(true, false)


func test_c5537_espera_toque_foco_no_meio_do_gesto_nenhum_botao_novo_age() -> void:
	await _foco_no_meio_do_gesto(false, true)


func test_c5538_espera_mouse_foco_no_meio_do_gesto_nenhum_botao_novo_age() -> void:
	await _foco_no_meio_do_gesto(true, true)


func test_c5539_conferencia_iniciada_no_meio_do_gesto_nao_cancela_nem_copia() -> void:
	var c := await _cena_a1(true)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	assert_eq(c.tela.slot_da_acao(ContaTela.Acao.COPIAR_LINK), 0, "pre-condicao: 1o botao antes")
	_ponteiro(c.tela, false, ponto, true)
	c.servico.google_conferencia_iniciada.emit()
	assert_eq(c.tela.slot_da_acao(ContaTela.Acao.VOLTAR), 0, "pre-condicao: 1o botao depois")
	_cai_em(c, ContaTela.Acao.VOLTAR, ponto)
	_ponteiro(c.tela, false, ponto, false)
	_conferir_login_de_pe(c, "conferencia no meio do gesto")
	assert_eq(c.copiados, [] as Array[String], "nada copiado")


func test_c5540_fim_do_entrando_no_meio_do_gesto_nenhum_botao_da_espera_age() -> void:
	var c := await _cena_a1(true)
	c.servico.google_conferencia_iniciada.emit()
	c.servico.google_conferencia_concluida.emit()
	assert_true(c.tela.entrando(), "pre-condicao: Entrando segurado")
	var ponto := _centro(c, ContaTela.Acao.VOLTAR)
	_ponteiro(c.tela, false, ponto, true)
	c.agora += 10000
	c.tela._voltar_da_conferencia_se_vencida()
	assert_false(c.tela.entrando(), "pre-condicao: voltou a espera")
	_cai_em(c, ContaTela.Acao.COPIAR_LINK, ponto)
	_ponteiro(c.tela, false, ponto, false)
	assert_eq(c.copiados.size(), 0, "o Copiar link da placa de espera nao age")
	assert_eq(c.servico.cancelamentos, 0, "nao cancela")


func test_c5541_codigo_no_meio_do_gesto_nenhum_botao_da_placa_nova_age() -> void:
	var c := await _cena_a1(false, false)
	var ponto := _centro(c, ContaTela.Acao.ABRIR_PAGINA)
	_ponteiro(c.tela, false, ponto, true)
	c.servico.google_code_ready.emit(CODIGO_GOOGLE, URL_GOOGLE)
	_cai_em(c, ContaTela.Acao.ABRIR_PAGINA, ponto)
	_ponteiro(c.tela, false, ponto, false)
	assert_eq(c.abertos, [] as Array[String], "o Abrir pagina da placa nova nao age")
	assert_false(c.tela.esperando_login_no_navegador(), "segue na placa inicial")


func test_c5542_codigo_vencido_no_meio_do_gesto_o_voltar_do_erro_nao_age() -> void:
	var c := await _cena_a1(true)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	_ponteiro(c.tela, false, ponto, true)
	c.agora += ContaFluxo.GOOGLE_PRAZO_MS
	c.tela._verificar_prazo_google()
	assert_eq(c.tela.estado(), ContaFluxo.Estado.ERRO, "pre-condicao: codigo vencido")
	_cai_em(c, ContaTela.Acao.VOLTAR, ponto)
	_ponteiro(c.tela, false, ponto, false)
	assert_eq(c.tela.passo(), ContaFluxo.Passo.GOOGLE, "o Voltar da placa de erro nao age")
	assert_eq(c.copiados, [] as Array[String], "nada copiado")


func test_c5543_falha_do_login_no_meio_do_gesto_o_voltar_do_erro_nao_age() -> void:
	var c := await _cena_a1(true)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	_ponteiro(c.tela, false, ponto, true)
	c.servico.resposta = ChumGamesAuth.AccountResult.failure("OFFLINE")
	c.servico.liberado.emit()
	await wait_process_frames(3)
	assert_eq(c.tela.estado(), ContaFluxo.Estado.ERRO, "pre-condicao: falha do login")
	_cai_em(c, ContaTela.Acao.VOLTAR, ponto)
	_ponteiro(c.tela, false, ponto, false)
	assert_eq(c.tela.passo(), ContaFluxo.Passo.GOOGLE, "o Voltar da placa de erro nao age")
	assert_eq(c.copiados, [] as Array[String], "nada copiado")


# Volta o foco no instante 1000 e clica em "Cancelar" `depois_ms` depois.
func _cancelar_depois_do_foco(mouse: bool, depois_ms: int) -> CenaA1:
	var c := await _cena_a1(true)
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	c.agora += depois_ms
	_clicar(c.tela, mouse, _centro(c, ContaTela.Acao.VOLTAR))
	return c


func test_c5544_toque_aos_100_ms_do_foco_e_ignorado() -> void:
	var c := await _cancelar_depois_do_foco(false, 100)
	_conferir_login_de_pe(c, "aos 100 ms")


func test_c5545_toque_aos_101_ms_do_foco_cancela() -> void:
	var c := await _cancelar_depois_do_foco(false, 101)
	assert_eq(c.servico.cancelamentos, 1, "toque aos 101 ms cancela")
	assert_eq(c.tela.passo(), ContaFluxo.Passo.CONTA, "volta ao menu Conta")


func test_c5546_mouse_aos_101_ms_do_foco_cancela() -> void:
	var c := await _cancelar_depois_do_foco(true, 101)
	assert_eq(c.servico.cancelamentos, 1, "clique aos 101 ms cancela")
	assert_eq(c.tela.passo(), ContaFluxo.Passo.CONTA, "volta ao menu Conta")


func test_c5547_pressionado_na_janela_e_solto_500_ms_depois_e_ignorado() -> void:
	var c := await _cena_a1(true)
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	c.agora += 50
	var ponto := _centro(c, ContaTela.Acao.VOLTAR)
	_ponteiro(c.tela, false, ponto, true)
	c.agora += 500
	_ponteiro(c.tela, false, ponto, false)
	_conferir_login_de_pe(c, "vale o instante do pressionar")


func test_c5548_foco_so_da_janela_tambem_abre_a_janela_de_tempo() -> void:
	var c := await _cena_a1(true)
	c.tela._notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	_clicar(c.tela, false, _centro(c, ContaTela.Acao.VOLTAR))
	_conferir_login_de_pe(c, "foco da janela")


func test_c5549_copiar_link_dentro_da_janela_nao_copia_e_depois_copia() -> void:
	var c := await _cena_a1(true)
	c.servico.anuncia = false
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	var ponto := _centro(c, ContaTela.Acao.COPIAR_LINK)
	_clicar(c.tela, false, ponto)
	assert_eq(c.copiados.size(), 0, "dentro da janela nada e copiado")
	c.agora += 101
	_clicar(c.tela, false, ponto)
	assert_eq(c.copiados, [URL_GOOGLE] as Array[String], "depois da janela copia")


func test_c5550_sem_notificacao_de_foco_o_toque_com_relogio_em_zero_age() -> void:
	var c := await _cena_a1(true, true, 0)
	_clicar(c.tela, false, _centro(c, ContaTela.Acao.COPIAR_LINK))
	assert_eq(c.copiados, [URL_GOOGLE] as Array[String], "o marco inicial nao bloqueia o toque")


func test_c5551_ui_accept_por_teclado_dentro_da_janela_age() -> void:
	var c := await _cena_a1(true)
	c.tela._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(c.tela.foco_atual(), _item(c.tela, ContaTela.Acao.VOLTAR), "pre-condicao: foco em Cancelar")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_ENTER
	tecla.physical_keycode = KEY_ENTER
	tecla.pressed = true
	c.tela.tratar_evento(tecla)
	assert_eq(c.servico.cancelamentos, 1, "o teclado nao muda")
