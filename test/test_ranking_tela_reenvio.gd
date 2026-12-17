extends GutTest

# f847 T9.corr3 (09 linhas 44 e 45): a RankingTela aberta que ve a conta virar real com o reenvio do recorde local em voo segura o
# pedido da lista ate o reenvio terminar (ou o teto de tempo) e pede UMA vez depois dele; e o rodape de conta real com e-mail nao
# verificado e o convite "Verificar e-mail". O servico do reenvio e um duplo (`reenvio`); a conta vem do `fonte_conta` do autoload.
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)

var _convites: int = 0


class Duplo:
	extends RefCounted
	var listas: int = 0
	var posicoes: int = 0

	func get_leaderboard(_modo: String, _escopo: String, _limite: int) -> ChumGamesClient.Result:
		listas += 1
		var itens: Array = []
		for i in 3:
			itens.append({"rank": i + 1, "nickname": "Jog%d" % (i + 1), "score": 5000 - i * 10, "updatedAt": "2026-12-01"})
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = {"items": itens}
		return r

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		posicoes += 1
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = null
		return r


# Duplo do servico: `pendente` e o que `reenvio_pendente()` devolve; `concluir` o baixa e emite o aviso (como o servico faz).
class ReenvioFalso:
	extends RefCounted
	signal reenvio_recorde_concluido
	var pendente: bool = false

	func reenvio_pendente() -> bool:
		return pendente

	func concluir() -> void:
		pendente = false
		reenvio_recorde_concluido.emit()


func before_each() -> void:
	_convites = 0
	RankingService.ligado = true


func after_each() -> void:
	RankingService.ligado = false
	RankingService.fonte_conta = Callable()


func _anonima() -> Dictionary:
	return {"uid": "anonimo-1", "is_real_account": false}


func _real(verificada: bool = true) -> Dictionary:
	return {"uid": "conta-real-2", "is_real_account": true, "email_verified": verificada}


# Tela aberta (modo classico, escopo geral) com a conta `conta[0]`; devolve [tela, duplo, reenvio].
func _aberta(conta: Array) -> Array:
	RankingService.fonte_conta = func() -> Dictionary: return conta[0]
	var duplo := Duplo.new()
	var reenvio := ReenvioFalso.new()
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(true)
	t.configurar_ja_enviado(false)
	t.cliente = duplo
	t.reenvio = reenvio
	t.aplicar_layout(VISIVEL, SAFE)
	t.convite_pedido.connect(func() -> void: _convites += 1)
	t.abrir("classico", "all")
	await wait_process_frames(2)
	assert_eq(duplo.listas, 1, "fixture: a abertura pediu a lista 1x")
	return [t, duplo, reenvio]


# A conta passa a real com o reenvio do recorde local `pendente`; espera os frames do pedido deferido.
func _entrar(t: RankingTela, conta: Array, reenvio: ReenvioFalso, pendente: bool) -> void:
	reenvio.pendente = pendente
	conta[0] = _real()
	t.atualizar_conta()
	await wait_process_frames(3)


func test_t9_corr3_c2188_sem_reenvio_pendente_o_pedido_sai_na_hora() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, false)
	assert_true(t.conta_real, "fixture: a tela leu a conta real")
	assert_eq(duplo.listas, 2, "C2188: sem reenvio pendente a lista e pedida na hora (sem esperar nada)")
	assert_eq(duplo.posicoes, 2, "C2188: e a posicao tambem")


func test_t9_corr3_c2188_reenvio_pendente_e_sent_pede_uma_vez_depois_do_envio() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "C2188: com o reenvio em voo o pedido novo espera (nenhum GET antes do POST)")
	assert_eq(t.estado_atual(), RankingTelaDados.Estado.CARREGANDO, "C2188: enquanto espera a tela mostra Carregando")
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: reenvio SENT = exatamente 1 pedido, depois do envio")
	assert_eq(duplo.posicoes, 2, "C2188: a posicao sai junto, uma vez")
	assert_eq(t.estado_atual(), RankingTelaDados.Estado.LISTA, "C2188: a lista chega")
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: um aviso repetido nao pede de novo")


func test_t9_corr3_c2188_reenvio_pendente_e_queued_pede_uma_vez() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "C2188: QUEUED: espera enquanto em voo")
	# QUEUED volta como o SENT para a tela (o servico avisa o fim do envio de qualquer desfecho): a lista nunca fica presa
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: reenvio QUEUED = ainda 1 pedido")
	assert_ne(t.estado_atual(), RankingTelaDados.Estado.CARREGANDO, "C2188: a tela sai de Carregando")


func test_t9_corr3_c2188_reenvio_pendente_e_falha_pede_uma_vez() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "C2188: falha: espera enquanto em voo")
	# Falha (ERROR/DROPPED) tambem so baixa o pendente e avisa: a lista sai mesmo assim
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: reenvio com falha = ainda 1 pedido")
	assert_eq(t.estado_atual(), RankingTelaDados.Estado.LISTA, "C2188: a lista chega apesar da falha")


func test_t9_corr3_c2188_teto_de_tempo_sem_resposta_do_reenvio_pede_uma_vez() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "C2188: segurando o pedido")
	t.avancar_tempo(float(RankingTela.ESPERA_REENVIO_MS) / 1000.0 - 0.1)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 1, "C2188: antes do teto ainda espera")
	t.avancar_tempo(0.2)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: no teto de tempo sai 1 pedido (a lista nunca fica presa)")
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: a resposta tardia do reenvio nao pede de novo")
	t.avancar_tempo(10.0)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: passado o teto o relogio nao pede mais nada")


func test_t9_corr3_c2188_sair_da_conta_com_o_reenvio_em_voo_nao_deixa_pedido_do_reenvio() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "fixture: pedido seguro pelo reenvio")
	# Sair da conta: a lista do jogador sem conta e pedida na hora, como sempre (mudar de conta refaz o pedido); o reenvio que
	# ainda estava em voo nao gera nenhum pedido a mais quando termina
	conta[0] = _anonima()
	t.atualizar_conta()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: sair pede a lista 1x, na hora (nao fica presa esperando o reenvio)")
	reenvio.concluir()
	t.avancar_tempo(10.0)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "C2188: o fim do reenvio depois de sair nao pede nada")


func test_t9_corr3_c2188_fechar_a_tela_com_o_reenvio_em_voo_nao_pede_nada() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "fixture: pedido seguro pelo reenvio")
	t.fechar(true)
	reenvio.concluir()
	t.avancar_tempo(10.0)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 1, "C2188: fechar a tela com o reenvio em voo = nenhum pedido")


func test_t9_corr3_c2188_zen_nao_segura_nem_pede() -> void:
	var conta: Array = [_anonima()]
	RankingService.fonte_conta = func() -> Dictionary: return conta[0]
	var duplo := Duplo.new()
	var reenvio := ReenvioFalso.new()
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(true)
	t.configurar_ja_enviado(false)
	t.cliente = duplo
	t.reenvio = reenvio
	t.aplicar_layout(VISIVEL, SAFE)
	t.abrir("zen", "all")
	await wait_process_frames(2)
	await _entrar(t, conta, reenvio, true)
	assert_eq(t.estado_atual(), RankingTelaDados.Estado.ZEN, "o Zen segue sem ranking")
	reenvio.concluir()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 0, "o Zen nunca pede a lista")


# ---- 09 linha 45: o rodape de conta real com e-mail nao verificado e o convite "Verificar e-mail" ----

func test_t9_corr3_c2153_conta_real_nao_verificada_mostra_o_convite_verificar_email_no_lugar_do_apelido() -> void:
	var conta: Array = [_real(false)]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	assert_true(t.convite_visivel(), "C2153: conta real nao verificada: o convite aparece")
	assert_eq(t.texto_item(RankingTela.Item.CONVITE), "Verificar e-mail", "C2153: o convite e Verificar e-mail")
	assert_eq(t.rect_item(RankingTela.Item.CONVITE), Rect2(8.0, 576.0, 344.0, 48.0), "C2153: ocupa o lugar do rodape, em base-64")
	assert_false(t.rotulo_rodape().visible, "C2153: no lugar de Apelido: o rodape do apelido some")
	assert_false(t.item_habilitado(RankingTela.Item.APELIDO), "C2153: o botao de apelido sai com o convite")
	var centro := t.rect_item(RankingTela.Item.CONVITE).get_center()
	for pressionado in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = pressionado
		ev.position = centro
		t.tratar_evento(ev)
	assert_eq(_convites, 1, "C2153: tocar no convite pede a conta (a Stage leva ao passo Verificar e-mail)")


func test_t9_corr3_c2153_conta_real_verificada_e_sem_conta_seguem_com_o_rodape_e_o_convite_de_sempre() -> void:
	var verificada: Array = [_real(true)]
	var par := await _aberta(verificada)
	var com_conta: RankingTela = par[0]
	assert_false(com_conta.convite_visivel(), "C2153: conta real verificada: sem convite")
	assert_true(com_conta.rotulo_rodape().visible, "C2153: o rodape do apelido segue")
	assert_eq(com_conta.texto_rodape(), "Definir apelido", "C2153: rodape = so o apelido")
	var anonima: Array = [_anonima()]
	var par2 := await _aberta(anonima)
	var sem_conta: RankingTela = par2[0]
	assert_eq(sem_conta.texto_item(RankingTela.Item.CONVITE), "Entrar para aparecer", "C2153: sem conta o convite e Entrar para aparecer")


func test_t9_corr3_c2153_conta_que_deixa_de_ser_verificada_com_a_tela_aberta_troca_o_rodape_sem_recarregar() -> void:
	var conta: Array = [_real(true)]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	assert_false(t.convite_visivel(), "fixture: verificada = sem convite")
	conta[0] = _real(false)
	t.atualizar_conta()
	await wait_process_frames(3)
	assert_true(t.convite_visivel(), "C2153: a conta passou a nao verificada: o convite Verificar e-mail aparece")
	assert_eq(duplo.listas, 1, "a mesma conta real (so a verificacao mudou) nao recarrega a lista")
	conta[0] = _real(true)
	t.atualizar_conta()
	assert_false(t.convite_visivel(), "C2153: verificou o e-mail: o convite some e volta o apelido")
	assert_eq(t.texto_rodape(), "Definir apelido", "C2153: de volta ao rodape do apelido")
