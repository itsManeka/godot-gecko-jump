extends GutTest

# f847 T9: predicado de visibilidade das acoes de conta (`ContaAcoes`) e as telas que o consomem sem o servico: a linha Conta
# da Privacidade (so com o ranking ligado: placa de 552, desligado mede os 492 de sempre), o convite do ranking (so sem conta
# real) e a ausencia de `ContaTela` no boot e na abertura do menu. A Stage inteira com o servico falso fica em
# `test_stage_conta_bloqueio.gd`.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)

var _conta_pedidos: int = 0
var _convites: int = 0


class Duplo:
	extends RefCounted
	# Posicao do jogador devolvida por `get_my_rank` (0 = sem posicao)
	var posicao: int = 0

	func get_leaderboard(_modo: String, _escopo: String, _limite: int, _fresco: bool = false) -> ChumGamesClient.Result:
		var itens: Array = []
		for i in 3:
			itens.append({"rank": i + 1, "nickname": "Jog%d" % (i + 1), "score": 5000 - i * 10, "updatedAt": "2026-12-01"})
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = {"items": itens}
		return r

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = null if posicao <= 0 else {"rank": posicao, "score": 1240, "nickname": "Eu", "scope": "all", "periodKey": ""}
		return r


func before_each() -> void:
	_conta_pedidos = 0
	_convites = 0
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _privacidade(ligado: bool) -> PrivacidadeScreen:
	var p := PrivacidadeScreen.new()
	add_child_autofree(p)
	p.aplicar_layout(VISIVEL, SAFE)
	p.conta_pedida.connect(func() -> void: _conta_pedidos += 1)
	p.configurar_ranking(ligado, "dev")
	p.abrir()
	return p


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _tocar_na_privacidade(p: PrivacidadeScreen, pos: Vector2) -> void:
	p.tratar_evento(_toque(true, pos))
	p.tratar_evento(_toque(false, pos))


func _stage_leve() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	var scroll: Node = stage.get_node("ScrollLevel")
	stage.remove_child(scroll)
	scroll.free()
	stage.apply_layout(VISIVEL, SAFE)
	return stage


func _contar_contas(no: Node) -> int:
	var total := 0
	for filho in no.get_children():
		if filho is ContaTela:
			total += 1
		total += _contar_contas(filho)
	return total


func _ranking_com_lista(ligado: bool, real: bool, modo: String = "classico", escopo: String = "all") -> RankingTela:
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(ligado)
	t.configurar_conta(real)
	t.cliente = Duplo.new()
	t.aplicar_layout(VISIVEL, SAFE)
	t.convite_pedido.connect(func() -> void: _convites += 1)
	t.abrir(modo, escopo)
	await wait_process_frames(3)
	return t


func test_c2154_predicado_de_visibilidade_ligado_x_real_x_verificado() -> void:
	# [ligado, real, verificado, entrar, sair, reenviar]
	var tabela: Array = [
		[false, false, false, false, false, false],
		[false, false, true, false, false, false],
		[false, true, false, false, false, false],
		[false, true, true, false, false, false],
		[true, false, false, true, false, false],
		[true, false, true, true, false, false],
		[true, true, false, false, true, true],
		[true, true, true, false, true, false],
	]
	for linha: Array in tabela:
		var rotulo := "ligado=%s real=%s verificado=%s" % [linha[0], linha[1], linha[2]]
		assert_eq(ContaAcoes.entrar_visivel(linha[0], linha[1]), linha[3], "C2154: Entrar/Criar %s" % rotulo)
		assert_eq(ContaAcoes.sair_visivel(linha[0], linha[1]), linha[4], "C2154: Sair %s" % rotulo)
		assert_eq(
			ContaAcoes.reenviar_verificacao_visivel(linha[0], linha[1], linha[2]), linha[5], "C2154: Reenviar verificacao %s" % rotulo
		)
	assert_true(ContaAcoes.linha_conta_visivel(true), "C2154: a linha Conta existe com o ranking ligado")
	assert_false(ContaAcoes.linha_conta_visivel(false), "C2154: a linha Conta some com o ranking desligado")
	assert_true(ContaAcoes.conta_real({"is_real_account": true}), "C2154: is_real_account verdadeiro = conta real")
	assert_false(ContaAcoes.conta_real({}), "C2154: sem dados (ranking desligado) = nao e conta real")
	assert_false(ContaAcoes.email_verificado({"is_real_account": true}), "C2154: sem email_verified = nao verificado")


func test_c2155_ranking_desligado_sem_acao_de_conta_e_privacidade_mede_492() -> void:
	var p := _privacidade(false)
	assert_eq(p.rect_painel().size.y, 492.0, "C2155: Privacidade desligada mede 492")
	assert_eq(p.rect_conta(), Rect2(), "C2155: sem retangulo da linha Conta")
	assert_false(p.item_habilitado(PrivacidadeScreen.Item.CONTA), "C2155: linha Conta nao habilitada")
	assert_eq(p.rect_apelido().position.y, 74.0 + 116.0, "C2155: Definir apelido no y de sempre")
	_tocar_na_privacidade(p, Vector2(180.0, 74.0 + 116.0 + 26.0))
	assert_eq(_conta_pedidos, 0, "C2155: o toque onde estaria a linha Conta nao pede conta")
	var ranking := await _ranking_com_lista(false, false)
	assert_false(ranking.convite_visivel(), "C2155: ranking desligado nao convida")
	assert_false(ranking.item_habilitado(RankingTela.Item.CONVITE), "C2155: o convite nao e acionavel")
	var derrota := DerrotaOverlay.new()
	add_child_autofree(derrota)
	derrota.aplicar_layout(VISIVEL, SAFE)
	derrota.definir_permite_jogar_de_novo(true)
	assert_false(derrota.precisa_conta(), "C2155: derrota sem bloqueio nao mostra acao de conta")
	assert_eq(derrota.rect_entrar(), Rect2(), "C2155: sem retangulo do botao de conta")
	assert_eq(derrota.rect_conteudo().size.y, 456.0, "C2155: a placa da derrota fica como antes")


func test_c2156_privacidade_ligada_mede_552_e_a_linha_conta_abre_a_conta_tela() -> void:
	var p := _privacidade(true)
	assert_eq(p.rect_painel().size.y, 552.0, "C2156: Privacidade ligada mede 552")
	assert_eq(p.rect_conta(), Rect2(36.0, 44.0 + 116.0, 288.0, 52.0), "C2156: linha Conta no y do antigo Definir apelido")
	assert_eq(p.rect_apelido().position.y, 44.0 + 176.0, "C2156: Definir apelido desce 60 na placa (30 na tela)")
	assert_eq(p.rect_apagar().position.y, 44.0 + 376.0, "C2156: Apagar meus dados desce junto")
	assert_eq(p.rect_voltar().position.y, 44.0 + 456.0, "C2156: Voltar desce junto")
	_tocar_na_privacidade(p, p.rect_conta().get_center())
	assert_eq(_conta_pedidos, 1, "C2156: tocar na linha Conta pede a conta")
	var stage := _stage_leve()
	stage.privacidade_screen.configurar_ranking(true, "")
	stage.privacidade_screen.abrir()
	assert_null(stage.conta_tela, "C2156: antes do toque nao ha ContaTela")
	stage.privacidade_screen.tratar_evento(_toque(true, stage.privacidade_screen.rect_conta().get_center()))
	stage.privacidade_screen.tratar_evento(_toque(false, stage.privacidade_screen.rect_conta().get_center()))
	assert_not_null(stage.conta_tela, "C2156: a linha Conta abre a ContaTela")
	assert_true(stage.conta_tela.esta_aberta(), "C2156: a ContaTela abre no passo Conta")
	assert_eq(stage.conta_tela.passo(), ContaFluxo.Passo.CONTA, "C2156: no menu de Conta")
	assert_true(stage.privacidade_screen.entrada_suspensa, "C2156: a Privacidade nao consome a entrada por baixo")
	stage.conta_tela.fechar(false)
	assert_false(stage.privacidade_screen.entrada_suspensa, "C2156: fechar a conta devolve a entrada a Privacidade")


func test_c2158_nenhuma_conta_tela_no_boot_nem_na_abertura_do_menu() -> void:
	var stage := _stage_leve()
	assert_null(stage.conta_tela, "C2158: a Stage nasce sem ContaTela")
	assert_eq(_contar_contas(stage), 0, "C2158: nenhum no ContaTela no boot")
	stage.options_screen.abrir()
	stage._abrir_privacidade()
	stage.privacidade_screen.fechar(true)
	stage.abrir_ranking("classico", "all")
	assert_eq(_contar_contas(stage), 0, "C2158: abrir Opcoes, Privacidade e Ranking nao instancia a ContaTela")
	assert_null(stage.conta_tela, "C2158: a referencia segue vazia")


func test_c2153_sem_conta_real_lista_e_convite_com_conta_o_rodape_e_so_o_apelido_fixo_desde_a_abertura() -> void:
	var sem_conta := await _ranking_com_lista(true, false, "diario", "daily")
	sem_conta.configurar_ja_enviado(true)
	sem_conta.abrir("diario", "daily")
	await wait_process_frames(3)
	assert_eq(sem_conta.estado_atual(), RankingTelaDados.Estado.LISTA, "C2153: a lista abre sem conta")
	assert_true(sem_conta.convite_visivel(), "C2153: sem conta real o convite aparece")
	assert_eq(sem_conta.texto_item(RankingTela.Item.CONVITE), "Entrar para aparecer", "C2153: texto do convite")
	assert_eq(sem_conta.rect_item(RankingTela.Item.CONVITE), Rect2(8.0, 576.0, 344.0, 48.0), "C2153: convite em base-64, 344x48")
	assert_false(sem_conta.rotulo_rodape().visible, "C2153: o convite toma o lugar do rodape")
	assert_false(sem_conta.item_habilitado(RankingTela.Item.APELIDO), "C2153: o botao de apelido sai com o convite")
	var centro: Vector2 = sem_conta.rect_item(RankingTela.Item.CONVITE).get_center()
	sem_conta.tratar_evento(_toque(true, centro))
	sem_conta.tratar_evento(_toque(false, centro))
	assert_eq(_convites, 1, "C2153: tocar no convite pede a conta")
	var com_conta := await _ranking_com_lista(true, true, "diario", "daily")
	com_conta.configurar_ja_enviado(true)
	com_conta.relogio = func() -> int: return 1796169600 - 1420 * 60
	com_conta.abrir("diario", "daily")
	await wait_process_frames(3)
	assert_false(com_conta.convite_visivel(), "C2153: com conta real o convite some")
	assert_true(com_conta.rotulo_rodape().visible, "C2153: o rodape volta")
	# Diario com envio feito: "Proximo envio" ao lado do apelido se couber, senao so ele (09 linha 37)
	var proximo := "Próximo envio: 23h40"
	var junto := "Definir apelido" + RankingTela.SEPARADOR_RODAPE + proximo
	assert_eq(com_conta.texto_rodape(), junto if com_conta._cabe_no_rodape(junto) else proximo, "C2153: apelido + Proximo envio se couber, senao so o Proximo envio")
	com_conta.definir_apelido("WWWWWWWWWWWW")
	var largo := com_conta.texto_item(RankingTela.Item.APELIDO) + RankingTela.SEPARADOR_RODAPE + proximo
	assert_false(com_conta._cabe_no_rodape(largo), "fixture: o apelido largo + Proximo envio passa de 344 px")
	assert_eq(com_conta.texto_rodape(), proximo, "C2153: sem espaco, o rodape do Diario fica so com o Proximo envio")
	var entrando := await _ranking_com_lista(true, false)
	entrando.configurar_conta(true)
	assert_false(entrando.convite_visivel(), "C2153: ao entrar na conta o convite some sem reabrir")
	# Rodape = so o apelido, fixo desde a abertura: nem fora do top ("#N Voce") nem sem posicao ("Sem posicao ainda") trocam o texto
	for posicao: int in [137, 0, 5]:
		var duplo := Duplo.new()
		duplo.posicao = posicao
		var t := RankingTela.new()
		add_child_autofree(t)
		t.configurar_ranking(true)
		t.configurar_conta(true)
		t.cliente = duplo
		t.aplicar_layout(VISIVEL, SAFE)
		t.abrir("classico", "all")
		assert_eq(t.estado_atual(), RankingTelaDados.Estado.CARREGANDO, "fixture: a lista ainda nao chegou (posicao %d)" % posicao)
		assert_eq(t.rotulo_rodape().text, "Definir apelido", "C2153: rodape = so o apelido ao abrir (posicao %d)" % posicao)
		await wait_process_frames(3)
		assert_eq(t.estado_atual(), RankingTelaDados.Estado.LISTA, "fixture: a lista chegou (posicao %d)" % posicao)
		assert_eq(t.texto_rodape(), "Definir apelido", "C2153: o rodape nao troca quando a lista chega (posicao %d)" % posicao)
		assert_eq(t.rotulo_rodape().text, "Definir apelido", "C2153: o rotulo do rodape segue so o apelido (posicao %d)" % posicao)
		t.definir_apelido("Zeca")
		assert_eq(t.rotulo_rodape().text, "Apelido: Zeca", "C2153: com apelido o rodape e o rotulo do botao (posicao %d)" % posicao)


func _cliques_do_roteiro(nome: String) -> Array[Vector2]:
	var texto := FileAccess.get_file_as_string("res://test/smoke/%s.smoke.json" % nome)
	var dados: Variant = JSON.parse_string(texto)
	var saida: Array[Vector2] = []
	if not (dados is Dictionary):
		return saida
	for passo: Variant in (dados as Dictionary).get("steps", []):
		if passo is Dictionary and (passo as Dictionary).has("click"):
			var c: Array = (passo as Dictionary)["click"]
			saida.append(Vector2(float(c[0]), float(c[1])))
	return saida


func _algum_dentro(cliques: Array[Vector2], r: Rect2) -> bool:
	for c in cliques:
		if r.has_point(c):
			return true
	return false


func test_c2159_roteiros_apelido_apagar_dados_e_ranking_foco_miram_os_alvos_deslocados() -> void:
	var p := _privacidade(true)
	var apelido := _cliques_do_roteiro("apelido")
	var apagar := _cliques_do_roteiro("apagar-dados")
	assert_gt(apelido.size(), 0, "C2159: o roteiro apelido tem cliques")
	assert_true(_algum_dentro(apelido, p.rect_apelido()), "C2159: apelido clica no Definir apelido deslocado (+30)")
	assert_false(_algum_dentro(apelido, p.rect_conta()), "C2159: apelido nao cai na linha Conta")
	assert_true(_algum_dentro(apagar, p.rect_apagar()), "C2159: apagar-dados clica no Apagar deslocado (+30)")
	assert_false(_algum_dentro(apagar, p.rect_conta()), "C2159: apagar-dados nao cai na linha Conta")
	var ranking := await _ranking_com_lista(true, false)
	assert_false(
		_algum_dentro(_cliques_do_roteiro("ranking-foco"), ranking.rect_item(RankingTela.Item.CONVITE)),
		"C2159: nenhum clique do ranking-foco cai no convite"
	)


func test_c2160_sem_ranking_o_roteiro_privacidade_segue_nos_alvos_de_492() -> void:
	var p := _privacidade(false)
	assert_eq(p.rect_painel().size.y, 492.0, "C2160: sem ranking a placa segue em 492")
	var cliques := _cliques_do_roteiro("privacidade")
	assert_eq(cliques.size(), 5, "C2160: o roteiro privacidade segue com os 5 cliques de antes")
	assert_false(_algum_dentro(cliques, p.rect_conta()), "C2160: nao ha linha Conta para clicar")
