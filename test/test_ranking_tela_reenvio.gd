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
	# 4o argumento (`fresco`) de cada `get_leaderboard`, na ordem dos pedidos.
	var frescos: Array[bool] = []

	func get_leaderboard(_modo: String, _escopo: String, _limite: int, fresco: bool = false) -> ChumGamesClient.Result:
		listas += 1
		frescos.append(fresco)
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
	# O que `lista_fresca()` devolve (score proprio aceito na janela do cache da lista).
	var fresca: bool = false

	func reenvio_pendente() -> bool:
		return pendente

	func lista_fresca() -> bool:
		return fresca

	func concluir() -> void:
		pendente = false
		reenvio_recorde_concluido.emit()

	# O reenvio terminou com o score aceito pelo servidor (SENT): o servico marca o instante e so depois avisa.
	func concluir_aceito() -> void:
		fresca = true
		concluir()


# Duplo antigo da fonte do reenvio: so `reenvio_pendente` e o sinal, sem `lista_fresca` (a tela trata como falso).
class ReenvioAntigo:
	extends RefCounted
	signal reenvio_recorde_concluido

	func reenvio_pendente() -> bool:
		return false


func before_each() -> void:
	_convites = 0
	RankingService.ligado = true


func after_each() -> void:
	RankingService.ligado = false
	RankingService.fonte_conta = Callable()
	RankingService.relogio_ms = Callable()
	RankingService._ultimo_envio_aceito_ms = -1


func _anonima() -> Dictionary:
	return {"uid": "anonimo-1", "is_real_account": false}


func _real(verificada: bool = true) -> Dictionary:
	return {"uid": "conta-real-2", "is_real_account": true, "email_verified": verificada}


# Tela aberta (modo classico, escopo geral) com a conta `conta[0]`; devolve [tela, duplo, reenvio].
func _aberta(conta: Array, fonte: Object = null) -> Array:
	RankingService.fonte_conta = func() -> Dictionary: return conta[0]
	var duplo := Duplo.new()
	var reenvio: Object = fonte if fonte != null else ReenvioFalso.new()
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


# ---- 09 linha 53: depois do proprio envio aceito, todo pedido da lista fura o cache HTTP (`fresco`) ----

func test_t9_corr4_fonte_com_lista_fresca_verdadeira_o_cliente_recebe_fresco_true_e_falsa_recebe_false() -> void:
	var conta: Array = [_anonima()]
	var fonte_fresca := ReenvioFalso.new()
	fonte_fresca.fresca = true
	var par := await _aberta(conta, fonte_fresca)
	var duplo_fresco: Duplo = par[1]
	assert_eq(duplo_fresco.frescos, [true] as Array[bool], "T9.corr4: lista_fresca() verdadeiro: o pedido da lista leva fresco == true")
	var par2 := await _aberta(conta, ReenvioFalso.new())
	var duplo_normal: Duplo = par2[1]
	assert_eq(duplo_normal.frescos, [false] as Array[bool], "T9.corr4: lista_fresca() falso: o pedido da lista leva fresco == false")


func test_t9_corr4_c2188_conta_vira_real_com_reenvio_pendente_e_aceito_o_unico_pedido_liberado_chega_fresco() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	assert_eq(duplo.listas, 1, "fixture: o pedido da conta real espera o reenvio")
	reenvio.concluir_aceito()
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "T9.corr4: o reenvio aceito libera exatamente 1 pedido")
	assert_eq(duplo.frescos, [false, true] as Array[bool], "T9.corr4: o pedido liberado pelo reenvio aceito chega com fresco == true")


func test_t9_corr4_teto_de_4000_ms_com_envio_aceito_na_janela_pede_a_lista_fresca() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	var reenvio: ReenvioFalso = par[2]
	await _entrar(t, conta, reenvio, true)
	reenvio.fresca = true
	t.avancar_tempo(float(RankingTela.ESPERA_REENVIO_MS) / 1000.0 + 0.1)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 2, "fixture: o teto de tempo liberou o pedido")
	assert_eq(duplo.frescos, [false, true] as Array[bool], "T9.corr4: o pedido do teto de tempo chega com fresco == true")


func test_t9_corr4_troca_de_modo_e_de_escopo_na_janela_pedem_a_lista_fresca() -> void:
	# 06-rereview-7 Aviso (09 linha 55): trocar de aba (modo/escopo) logo depois do proprio envio tambem fura o cache.
	var conta: Array = [_anonima()]
	var fonte := ReenvioFalso.new()
	fonte.fresca = true
	var par := await _aberta(conta, fonte)
	var t: RankingTela = par[0]
	var duplo: Duplo = par[1]
	t._trocar_modo(1)
	await wait_process_frames(3)
	t._escolher_escopo(RankingTela.Item.ESC_SEMANA)
	await wait_process_frames(3)
	assert_eq(duplo.listas, 3, "fixture: abertura + troca de modo + troca de escopo = 3 pedidos")
	assert_eq(duplo.frescos, [true, true, true] as Array[bool], "T9.corr4: troca de modo e de escopo na janela pedem fresco")


func test_t9_corr4_fonte_do_reenvio_sem_lista_fresca_vale_falso_sem_erro() -> void:
	var conta: Array = [_anonima()]
	var par := await _aberta(conta, ReenvioAntigo.new())
	var duplo: Duplo = par[1]
	assert_eq(duplo.frescos, [false] as Array[bool], "T9.corr4: duble sem lista_fresca = fresco == false")


func test_t9_corr4_sem_reenvio_injetado_o_autoload_ranking_service_e_consultado() -> void:
	# Fio de producao: o `RankingService` real (relogio injetado) decide o `fresco` que a tela entrega ao cliente.
	var agora: Array[int] = [1000]
	RankingService.relogio_ms = func() -> int: return agora[0]
	ChumGames.score_flushed.emit("gecko-jump", "classico", 10)
	RankingService.fonte_conta = func() -> Dictionary: return _anonima()
	var duplo := Duplo.new()
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(true)
	t.configurar_ja_enviado(false)
	t.cliente = duplo
	t.aplicar_layout(VISIVEL, SAFE)
	t.abrir("classico", "all")
	await wait_process_frames(2)
	assert_eq(duplo.frescos, [true] as Array[bool], "T9.corr4: autoload com envio aceito agora: a tela pede fresco")
	agora[0] = 1000 + RankingService.JANELA_LISTA_FRESCA_MS
	t.fechar(true)
	t.abrir("classico", "all")
	await wait_process_frames(2)
	assert_eq(duplo.frescos, [true, false] as Array[bool], "T9.corr4: passada a janela de 30 s a tela volta ao pedido normal")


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
