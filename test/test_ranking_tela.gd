extends GutTest

# Casca da RankingTela (handoff 4.2 e 5): retangulos, seletores, estados e pedido por geracao. O cliente do ranking e um
# duplo roteirizado (conta chamadas e escopos; resposta adiavel por sinal). Retangulos escritos a mao (4.2 com a
# contingencia 4.4: escopos de 100 px), nunca recalculados da implementacao.
const E := RankingTelaDados.Estado
const VISIVEL := Vector2(360.0, 640.0)
const SAFE_TOTAL := Rect2(0.0, 0.0, 360.0, 640.0)
const SAFE_RECORTE := Rect2(0.0, 40.0, 360.0, 588.0)


class Duplo:
	extends RefCounted
	signal liberado(indice: int)
	# [modo, escopo, limite] de cada `get_leaderboard`.
	var chamadas: Array = []
	var meu_rank_chamadas: int = 0
	# Resposta da chamada N (a ultima se faltar).
	var roteiro: Array = []
	# Indices de chamada que esperam `liberar(indice)`.
	var adiar: Array[int] = []

	func get_leaderboard(modo: String, escopo: String, limite: int) -> ChumGamesClient.Result:
		var indice := chamadas.size()
		chamadas.append([modo, escopo, limite])
		if adiar.has(indice):
			while true:
				var liberada: int = await liberado
				if liberada == indice:
					break
		return roteiro[mini(indice, roteiro.size() - 1)] as ChumGamesClient.Result

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		meu_rank_chamadas += 1
		var r := ChumGamesClient.Result.new()
		r.ok = true
		r.data = null
		return r

	func liberar(indice: int) -> void:
		liberado.emit(indice)


func _lista(n: int) -> ChumGamesClient.Result:
	var itens: Array = []
	for i in n:
		itens.append({"rank": i + 1, "nickname": "Jog%d" % (i + 1), "score": 5000 - i * 10, "updatedAt": "2026-12-01"})
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"items": itens}
	return r


func _falha(codigo: String) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = false
	r.error_code = codigo
	return r


func _duplo(roteiro: Array, adiar: Array[int] = []) -> Duplo:
	var d := Duplo.new()
	d.roteiro = roteiro
	d.adiar = adiar
	return d


func _nova(duplo: Duplo, ligado: bool = true, safe: Rect2 = SAFE_TOTAL) -> RankingTela:
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(ligado)
	t.cliente = duplo
	t.aplicar_layout(VISIVEL, safe)
	return t


func _abrir(t: RankingTela, modo: String = "classico", escopo: String = "all") -> void:
	t.abrir(modo, escopo)
	await wait_process_frames(2)


func _acao(nome: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	return ev


func _toque(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func _tocar(t: RankingTela, item: int) -> void:
	var centro: Vector2 = t.rect_item(item).get_center()
	t.tratar_evento(_toque(true, centro))
	t.tratar_evento(_toque(false, centro))


func _ciclar(t: RankingTela, acao: String) -> void:
	t.focar(RankingTela.Item.PILULA)
	t.tratar_evento(_acao(acao))
	await wait_process_frames(2)


func test_c1344_resposta_de_pedido_antigo_e_ignorada_apos_trocar_o_modo() -> void:
	var duplo := _duplo([_lista(3), _lista(0)], [0])
	var t := _nova(duplo)
	await _abrir(t)
	assert_eq(duplo.chamadas.size(), 1, "o pedido A foi feito e esta em voo")
	await _ciclar(t, "ui_right")
	assert_eq(duplo.chamadas.size(), 2, "trocar o modo refaz o pedido (B)")
	assert_eq(t.estado_atual(), E.VAZIO, "a resposta de B (lista vazia) vale")
	duplo.liberar(0)
	await wait_process_frames(2)
	assert_eq(t.estado_atual(), E.VAZIO, "resposta tardia de A (lista de 3) nao altera o estado de B")
	assert_eq(((t.resultado_lista().data as Dictionary)["items"] as Array).size(), 0, "a lista continua a de B (0 itens)")


func test_c1345_fechar_com_pedido_em_voo_sai_na_hora_e_a_resposta_tardia_nao_altera_nada() -> void:
	var duplo := _duplo([_lista(3)], [0])
	var t := _nova(duplo)
	var voltas: Array[int] = [0]
	var apelidos: Array[int] = [0]
	t.voltar.connect(func() -> void: voltas[0] += 1)
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.CARREGANDO, "pedido em voo")
	t.tratar_evento(_acao("ui_accept"))
	assert_eq(voltas[0], 1, "Voltar sai na hora, sem esperar o pedido")
	t.fechar()
	duplo.liberar(0)
	await wait_process_frames(2)
	assert_eq(t.estado_atual(), E.CARREGANDO, "resposta tardia nao muda o estado")
	assert_null(t.resultado_lista(), "resposta tardia nao grava a lista")
	assert_eq(voltas[0], 1, "resposta tardia nao emite voltar")
	assert_eq(apelidos[0], 0, "resposta tardia nao emite apelido_pedido")
	assert_false(t.esta_aberta(), "a tela segue fechada")


func test_c1346_ranking_desligado_cai_em_5_3_sem_chamar_o_addon() -> void:
	var duplo := _duplo([_lista(3)])
	var avisos_antes := ChumGames.unconfigured_warning_count()
	var t := _nova(duplo, false)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.OFFLINE, "desligado vai direto ao estado 5.3")
	assert_eq(duplo.chamadas.size(), 0, "cliente duplo recebe 0 chamadas")
	assert_eq(duplo.meu_rank_chamadas, 0, "get_my_rank tambem nao e chamado")
	assert_eq(ChumGames.unconfigured_warning_count(), avisos_antes, "nenhum push_warning do addon")


func test_c1347_abrir_zen_cai_em_5_6_sem_pedido() -> void:
	var duplo := _duplo([_lista(3)])
	var t := _nova(duplo)
	await _abrir(t, "zen")
	assert_eq(t.estado_atual(), E.ZEN, "Zen abre em 5.6")
	assert_eq(duplo.chamadas.size(), 0, "Zen nao faz pedido")
	for item: int in RankingTela.ITENS_ESCOPO:
		assert_false(t.item_habilitado(item), "escopo desabilitado no Zen")
	assert_eq(t.rect_marca(), Rect2(), "Zen sem marca de escopo")


func test_c1348_diario_forca_daily_e_desabilita_os_escopos() -> void:
	var duplo := _duplo([_lista(3)])
	var t := _nova(duplo)
	await _abrir(t, "diario")
	assert_eq(t.modo_id(), "diario", "modo diario")
	assert_eq(t.escopo_atual(), "daily", "Diario forca o escopo daily")
	assert_eq(duplo.chamadas[0][0], "diario", "pedido do Diario usa o modo diario")
	assert_eq(duplo.chamadas[0][1], "daily", "pedido do Diario usa daily")
	for item: int in RankingTela.ITENS_ESCOPO:
		assert_false(t.item_habilitado(item), "os 3 escopos desabilitados no Diario")
	var u := _nova(duplo)
	await _abrir(u, "tempo", "daily")
	assert_eq(u.modo_id(), "tempo", "abrir tempo/daily abre em Tempo")
	assert_eq(u.escopo_atual(), "daily", "escopo Hoje em Tempo")
	assert_true(u.item_habilitado(RankingTela.Item.ESC_GERAL), "em Tempo os escopos ficam habilitados")


func test_c1349_ciclo_de_modo_e_circular_na_ordem_do_registro() -> void:
	var t := _nova(_duplo([_lista(3)]))
	await _abrir(t)
	await _ciclar(t, "ui_left")
	assert_eq(t.modo_id(), "diario", "ui_left no Classico vai ao Diario")
	await _ciclar(t, "ui_right")
	assert_eq(t.modo_id(), "classico", "ui_right no Diario volta ao Classico")
	var vistos: Array[String] = []
	for _i in 4:
		await _ciclar(t, "ui_right")
		vistos.append(t.modo_id())
	assert_eq(vistos, ["puro", "tempo", "zen", "diario"] as Array[String], "ordem Classico, Puro, Tempo, Zen, Diario")


func test_c1350_escopo_semana_e_restaurado_depois_do_diario() -> void:
	var t := _nova(_duplo([_lista(3)]))
	await _abrir(t, "tempo")
	_tocar(t, RankingTela.Item.ESC_SEMANA)
	await wait_process_frames(2)
	assert_eq(t.escopo_atual(), "weekly", "Semana escolhida em Tempo")
	await _ciclar(t, "ui_right")
	await _ciclar(t, "ui_right")
	assert_eq(t.modo_id(), "diario", "chegou ao Diario")
	assert_eq(t.escopo_atual(), "daily", "Diario usa Hoje")
	await _ciclar(t, "ui_left")
	await _ciclar(t, "ui_left")
	assert_eq(t.modo_id(), "tempo", "voltou a Tempo")
	assert_eq(t.escopo_atual(), "weekly", "ultimo escopo (Semana) restaurado")


func test_c1351_tentar_de_novo_refaz_o_pedido_e_o_foco_volta_a_pilula() -> void:
	var duplo := _duplo([_falha("OFFLINE"), _lista(2)])
	var t := _nova(duplo)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.OFFLINE, "1a resposta falha de rede")
	assert_true(t.item_habilitado(RankingTela.Item.TENTAR), "Tentar de novo existe no 5.3")
	t.focar(RankingTela.Item.TENTAR)
	t.tratar_evento(_acao("ui_accept"))
	await wait_process_frames(2)
	assert_eq(duplo.chamadas.size(), 2, "cliente duplo recebe a 2a chamada")
	assert_eq(t.estado_atual(), E.LISTA, "2a resposta e a lista")
	assert_false(t.item_habilitado(RankingTela.Item.TENTAR), "botao some com o pedido resolvido")
	assert_eq(t.foco_atual(), RankingTela.Item.PILULA, "foco volta a pilula do modo")


func test_c1352_retangulos_de_4_2_em_360x640_e_com_safe_recortada() -> void:
	var t := _nova(_duplo([_lista(3)]))
	var I := RankingTela.Item
	var ls: float = RankingTelaConstantes.LARGURA_ESCOPO
	assert_eq(ls, 100.0, "escopo de 100 px pela contingencia 4.4")
	assert_eq(t.rect_item(I.VOLTAR), Rect2(24, 20, 96, 52), "Voltar 96x52")
	assert_eq(t.rect_titulo(), Rect2(128, 16, 208, 60), "titulo")
	assert_eq(t.rect_item(I.SETA_ESQ), Rect2(24, 90, 48, 48), "seta esquerda 48x48")
	assert_eq(t.rect_item(I.PILULA), Rect2(84, 88, 192, 52), "pilula 192x52")
	assert_eq(t.rect_item(I.SETA_DIR), Rect2(288, 90, 48, 48), "seta direita 48x48")
	assert_eq(t.rect_item(I.ESC_GERAL), Rect2(24, 152, ls, 52), "escopo Geral")
	assert_eq(t.rect_item(I.ESC_SEMANA), Rect2(130, 152, ls, 52), "escopo Semana")
	assert_eq(t.rect_item(I.ESC_HOJE), Rect2(236, 152, ls, 52), "escopo Hoje")
	assert_eq(t.rect_lista(), Rect2(24, 228, 312, 330), "lista sem rodape")
	assert_eq(t.rect_rodape(), Rect2(24, 524, 312, 34), "rodape do jogador")
	assert_eq(t.rect_item(I.APELIDO), Rect2(32, 570, 296, 52), "botao de apelido")
	assert_eq(t.rect_item(I.TENTAR), Rect2(32, 332, 296, 52), "Tentar de novo em +104 da lista")
	assert_eq(t.rect_painel(), Rect2(0, 0, 360, 640), "painel ocupa a safe area")
	assert_eq(RankingTela.CAMADA, 12, "camada 12 (Privacidade = 12, nunca coexistem)")
	t.visible = true
	assert_eq(t.layer, RankingTela.CAMADA, "a camada do CanvasLayer e a constante")
	assert_lt(t.layer, ApelidoDialogo.CAMADA, "camada 12 abaixo do dialogo de apelido (14)")
	var r := _nova(_duplo([_lista(3)]), true, SAFE_RECORTE)
	assert_eq(r.rect_item(I.VOLTAR), Rect2(24, 60, 96, 52), "recorte desloca o Voltar")
	assert_eq(r.rect_item(I.PILULA), Rect2(84, 128, 192, 52), "recorte desloca a pilula")
	assert_eq(r.rect_item(I.ESC_HOJE), Rect2(236, 192, ls, 52), "recorte desloca os escopos")
	assert_eq(r.rect_lista(), Rect2(24, 268, 312, 278), "recorte encurta a lista")
	assert_eq(r.rect_item(I.APELIDO), Rect2(32, 558, 296, 52), "recorte desloca o apelido")
	assert_eq(r.rect_painel(), Rect2(0, 40, 360, 588), "painel acompanha a safe area")
	assert_eq(r.rect_marca(), Rect2(66, 248, 16, 8), "marca do escopo Geral abaixo do botao")


func test_c1353_trocar_seletor_reinicia_o_pedido_com_modo_e_escopo_mapeados() -> void:
	var duplo := _duplo([_lista(3)])
	var t := _nova(duplo)
	await _abrir(t)
	assert_eq(duplo.chamadas[0][1], "all", "Geral -> all")
	assert_eq(duplo.chamadas[0][2], 20, "limite 20")
	_tocar(t, RankingTela.Item.ESC_SEMANA)
	await wait_process_frames(2)
	assert_eq(duplo.chamadas[1][0], "classico", "trocar escopo mantem o modo")
	assert_eq(duplo.chamadas[1][1], "weekly", "Semana -> weekly")
	_tocar(t, RankingTela.Item.ESC_HOJE)
	await wait_process_frames(2)
	assert_eq(duplo.chamadas[2][1], "daily", "Hoje -> daily")
	_tocar(t, RankingTela.Item.SETA_DIR)
	await wait_process_frames(2)
	assert_eq(duplo.chamadas[3][0], "puro", "seta direita pede o proximo modo")
	assert_eq(duplo.chamadas[3][1], "daily", "o escopo escolhido e mantido na troca de modo")


func test_c1354_apelido_emite_pedido_pause_volta_e_voltar_sempre_habilitado() -> void:
	var I := RankingTela.Item
	var apelidos: Array[int] = [0]
	var voltas: Array[int] = [0]
	var t := _nova(_duplo([_lista(3)]))
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	t.voltar.connect(func() -> void: voltas[0] += 1)
	await _abrir(t)
	_tocar(t, I.APELIDO)
	assert_eq(apelidos[0], 1, "toque no botao de apelido emite apelido_pedido")
	t.focar(I.APELIDO)
	t.tratar_evento(_acao("ui_accept"))
	assert_eq(apelidos[0], 2, "ui_accept no apelido tambem emite")
	t.tratar_evento(_acao("pause"))
	assert_eq(voltas[0], 1, "acao pause = Voltar emite voltar")
	_tocar(t, I.VOLTAR)
	assert_eq(voltas[0], 2, "toque em Voltar emite voltar")
	var cenarios: Array = [
		[_duplo([_lista(3)], [0]), true, "classico"],
		[_duplo([_falha("OFFLINE")]), true, "classico"],
		[_duplo([_falha("SERVER_ERROR")]), true, "classico"],
		[_duplo([_lista(0)]), true, "classico"],
		[_duplo([_lista(3)]), true, "classico"],
		[_duplo([_lista(3)]), true, "zen"],
		[_duplo([_lista(3)]), false, "classico"],
	]
	for c: Array in cenarios:
		var u := _nova(c[0] as Duplo, c[1] as bool)
		await _abrir(u, c[2] as String)
		var saidas: Array[int] = [0]
		u.voltar.connect(func() -> void: saidas[0] += 1)
		assert_true(u.item_habilitado(I.VOLTAR), "Voltar habilitado no estado %d" % u.estado_atual())
		assert_true(u.item_habilitado(I.APELIDO), "apelido habilitado no estado %d" % u.estado_atual())
		_tocar(u, I.VOLTAR)
		assert_eq(saidas[0], 1, "toque em Voltar sai no estado %d" % u.estado_atual())


func test_c1354_teclas_reais_direita_cicla_o_modo_na_pilula_e_esc_volta() -> void:
	var voltas: Array[int] = [0]
	var t := _nova(_duplo([_lista(3)]))
	t.voltar.connect(func() -> void: voltas[0] += 1)
	await _abrir(t)
	t.focar(RankingTela.Item.PILULA)
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_RIGHT
	tecla.physical_keycode = KEY_RIGHT
	tecla.pressed = true
	assert_true(t.tratar_evento(tecla), "seta direita real e consumida")
	assert_eq(t.modo_id(), "puro", "seta direita real cicla o modo")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	t.tratar_evento(esc)
	assert_eq(voltas[0], 1, "Esc real aciona Voltar (acao pause)")


func test_c1355_textos_literais_por_estado_e_botoes() -> void:
	var I := RankingTela.Item
	var carregando := _nova(_duplo([_lista(3)], [0]))
	await _abrir(carregando)
	assert_eq(carregando.estado_atual(), E.CARREGANDO, "em voo")
	assert_eq(carregando.texto_mensagem_1(), "Carregando...", "texto de 5.2")
	carregando.avancar_tempo(0.4)
	assert_eq(carregando.texto_mensagem_1(), "Carregando", "os pontos ciclam a cada 400 ms")
	carregando.avancar_tempo(0.4)
	assert_eq(carregando.texto_mensagem_1(), "Carregando.", "proximo ponto")
	assert_false(carregando.item_habilitado(I.TENTAR), "carregando nao tem botao de estado")
	var offline := _nova(_duplo([_falha("OFFLINE")]))
	await _abrir(offline)
	assert_eq(offline.texto_mensagem_1(), "Sem conexão", "5.3 linha 1")
	assert_eq(offline.texto_mensagem_2(), "Confira sua internet.", "5.3 linha 2")
	assert_eq(offline.texto_item(I.TENTAR), "Tentar de novo", "botao do 5.3")
	assert_true(offline.item_habilitado(I.TENTAR), "5.3 tem Tentar de novo")
	var erro := _nova(_duplo([_falha("SERVER_ERROR")]))
	await _abrir(erro)
	assert_eq(erro.estado_atual(), E.ERRO, "falha de servidor")
	assert_eq(erro.texto_mensagem_1(), "Servidor com problema", "5.4 linha 1")
	assert_eq(erro.texto_mensagem_2(), "Tente em instantes.", "5.4 linha 2")
	assert_true(erro.item_habilitado(I.TENTAR), "5.4 tem Tentar de novo")
	var vazio := _nova(_duplo([_lista(0)]))
	await _abrir(vazio)
	assert_eq(vazio.texto_mensagem_1(), "Ninguém pontuou ainda", "5.5 linha 1")
	assert_eq(vazio.texto_mensagem_2(), "Seja o primeiro!", "5.5 linha 2")
	assert_false(vazio.item_habilitado(I.TENTAR), "5.5 sem botao de estado")
	var zen := _nova(_duplo([_lista(3)]))
	await _abrir(zen, "zen")
	assert_eq(zen.texto_mensagem_1(), "Zen nao tem ranking", "5.6 linha 1")
	assert_eq(zen.texto_mensagem_2(), "Sem recorde, sem pressa.", "5.6 linha 2")
	assert_false(zen.item_habilitado(I.TENTAR), "5.6 sem botao de estado")
	assert_eq(zen.texto_item(I.APELIDO), "Definir apelido", "apelido vazio em todos os estados")


func test_abrir_sem_argumento_usa_o_modo_do_menu_e_escopo_geral() -> void:
	var anterior := Global.get_modo_jogo()
	Global.set_modo_jogo("puro", false)
	var t := _nova(_duplo([_lista(3)]))
	t.abrir()
	await wait_process_frames(2)
	Global.set_modo_jogo(anterior, false)
	assert_eq(t.modo_id(), "puro", "modo do menu")
	assert_eq(t.escopo_atual(), "all", "escopo Geral")
	assert_eq(t.foco_atual(), RankingTela.Item.VOLTAR, "foco inicial no Voltar")
