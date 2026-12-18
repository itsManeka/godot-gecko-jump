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
	# Resposta de `get_my_rank`; null = sem posicao (`data` nulo).
	var meu: ChumGamesClient.Result = null

	func get_leaderboard(modo: String, escopo: String, limite: int, _fresco: bool = false) -> ChumGamesClient.Result:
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
		if meu != null:
			return meu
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


func test_ui_accept_na_pilula_do_modo_e_no_op_e_ui_right_troca_o_modo() -> void:
	var duplo := _duplo([_lista(3)])
	var t := _nova(duplo)
	await _abrir(t)
	var modo_inicial := t.modo_id()
	var pedidos := duplo.chamadas.size()
	t.focar(RankingTela.Item.PILULA)
	assert_eq(t.foco_atual(), RankingTela.Item.PILULA, "a pilula do modo esta com o foco")
	t.tratar_evento(_acao("ui_accept"))
	await wait_process_frames(2)
	assert_eq(t.modo_id(), modo_inicial, "ui_accept na pilula nao troca o modo")
	assert_eq(duplo.chamadas.size(), pedidos, "ui_accept na pilula nao faz pedido novo")
	t.tratar_evento(_acao("ui_right"))
	await wait_process_frames(2)
	assert_ne(t.modo_id(), modo_inicial, "ui_right com a pilula focada troca o modo")
	assert_eq(duplo.chamadas.size(), pedidos + 1, "a troca de modo por ui_right refaz o pedido")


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


func test_c1352_retangulos_do_yaml_em_360x640_e_com_safe_recortada() -> void:
	# Origem: esteira-sprites/jogos/gecko-jump/telas/ranking.yaml (f752 T5); y relativo ao topo da safe area.
	var t := _nova(_duplo([_lista(3)]))
	var I := RankingTela.Item
	assert_eq(t.rect_item(I.VOLTAR), Rect2(304, 8, 48, 48), "fechar 48x48 em (304, 8)")
	assert_eq(t.rect_titulo(), Rect2(80, 8, 200, 48), "titulo 200x48 centrado")
	assert_eq(t.rect_item(I.SETA_ESQ), Rect2(40, 72, 48, 48), "seta esquerda 48x48")
	assert_eq(t.rect_item(I.PILULA), Rect2(80, 72, 200, 48), "nome do modo 200x48")
	assert_eq(t.rect_item(I.SETA_DIR), Rect2(272, 72, 48, 48), "seta direita 48x48")
	assert_eq(t.rect_item(I.ESC_GERAL), Rect2(8, 132, 108, 48), "aba Geral")
	assert_eq(t.rect_item(I.ESC_SEMANA), Rect2(126, 132, 108, 48), "aba Semana")
	assert_eq(t.rect_item(I.ESC_HOJE), Rect2(244, 132, 108, 48), "aba Hoje")
	assert_eq(t.rect_lista(), Rect2(8, 192, 344, 384), "lista: 8 linhas x 48")
	assert_eq(t.rect_rodape(), Rect2(8, 596, 344, 28), "rodape 344x28 em base-44")
	assert_eq(t.rect_item(I.APELIDO), Rect2(8, 588, 344, 48), "alvo do apelido (48 de altura ao redor do rodape)")
	assert_eq(t.rect_item(I.TENTAR), Rect2(32, 308, 296, 52), "Tentar de novo em +116 da lista")
	assert_eq(RankingTela.CAMADA, 12, "camada 12 (Privacidade = 12, nunca coexistem)")
	t.visible = true
	assert_eq(t.layer, RankingTela.CAMADA, "a camada do CanvasLayer e a constante")
	assert_lt(t.layer, ApelidoDialogo.CAMADA, "camada 12 abaixo do dialogo de apelido (14)")
	var r := _nova(_duplo([_lista(3)]), true, SAFE_RECORTE)
	assert_eq(r.rect_item(I.VOLTAR), Rect2(304, 48, 48, 48), "recorte desloca o fechar")
	assert_eq(r.rect_item(I.PILULA), Rect2(80, 112, 200, 48), "recorte desloca o nome do modo")
	assert_eq(r.rect_item(I.ESC_HOJE), Rect2(244, 172, 108, 48), "recorte desloca as abas")
	assert_eq(r.rect_lista(), Rect2(8, 232, 344, 336), "recorte encurta a lista para 7 linhas inteiras")
	assert_eq(r.rect_rodape(), Rect2(8, 584, 344, 28), "recorte ancora o rodape na base da safe area")
	assert_eq(r.rect_marca(), Rect2(54, 222, 16, 8), "marca do escopo Geral abaixo da aba")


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
	# Offline: o rodape mostra o rotulo do apelido.
	var t := _nova(_duplo([_falha("OFFLINE")]))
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
		# O rodape e so o apelido (fora do Diario ja enviado): habilitado em todo estado, inclusive com a lista na tela.
		assert_true(u.item_habilitado(I.APELIDO), "apelido habilitado: o rodape e so o apelido (estado %d)" % u.estado_atual())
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
	assert_eq(zen.texto_mensagem_1(), "Zen não tem ranking", "5.6 linha 1")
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


# ---- f752 T5: layout do yaml (`esteira-sprites/jogos/gecko-jump/telas/ranking.yaml`), C1709 a C1712 e C1718 ----

func _textos_visiveis(no: Node) -> Array[String]:
	var saida: Array[String] = []
	if no is Label and (no as Label).visible and (no as Label).text != "":
		saida.append((no as Label).text)
	for filho: Node in no.get_children():
		saida.append_array(_textos_visiveis(filho))
	return saida


# Distancia entre dois retangulos (maior folga horizontal ou vertical); negativa se invadem um ao outro.
func _vao(a: Rect2, b: Rect2) -> float:
	var h := maxf(a.position.x - b.end.x, b.position.x - a.end.x)
	var v := maxf(a.position.y - b.end.y, b.position.y - a.end.y)
	return maxf(h, v)


func test_c1709_fechar_e_o_icone_48x48_em_304_8_e_nao_ha_mais_voltar_96x52() -> void:
	var I := RankingTela.Item
	var t := _nova(_duplo([_lista(3)]))
	await _abrir(t)
	assert_eq(t.rect_voltar(), Rect2(304, 8, 48, 48), "C1709: rect_voltar = (304, 8, 48, 48)")
	assert_ne(t.rect_voltar().size, Vector2(96, 52), "C1709: o botao 96x52 nao existe mais")
	assert_eq(t.icone_do_item(I.VOLTAR).texture, UiHelpers.kit().icone_texturas("fechar")[0], "C1709: o fechar usa o icone-fechar do kit")
	assert_null(t.rotulo_do_item(I.VOLTAR), "C1709: o fechar so tem o icone, sem rotulo")
	assert_false(_textos_visiveis(t).has("Voltar"), "C1709: nenhum texto Voltar na tela")
	assert_false(_textos_visiveis(t).has("> Voltar"), "C1709: nenhum texto > Voltar na tela")


func test_c1710_pause_e_toque_no_fechar_emitem_voltar_e_toque_fora_nao() -> void:
	var voltas: Array[int] = [0]
	var t := _nova(_duplo([_lista(3)]))
	t.voltar.connect(func() -> void: voltas[0] += 1)
	await _abrir(t)
	t.tratar_evento(_acao("pause"))
	assert_eq(voltas[0], 1, "C1710: a acao pause emite voltar 1 vez")
	# centro do icone-fechar no yaml: (304 + 24, 8 + 24)
	t.tratar_evento(_toque(true, Vector2(328, 32)))
	t.tratar_evento(_toque(false, Vector2(328, 32)))
	assert_eq(voltas[0], 2, "C1710: o toque no fechar (328, 32) emite voltar 1 vez")
	t.tratar_evento(_toque(true, Vector2(300, 60)))
	t.tratar_evento(_toque(false, Vector2(300, 60)))
	assert_eq(voltas[0], 2, "C1710: o toque fora do fechar (300, 60) nao emite voltar")


func test_c1711_setas_de_modo_48x48_com_icones_do_kit_e_nome_do_modo_200x48() -> void:
	var I := RankingTela.Item
	var t := _nova(_duplo([_lista(3)]))
	await _abrir(t)
	assert_eq(t.rect_item(I.SETA_ESQ), Rect2(40, 72, 48, 48), "C1711: seta esquerda 48x48 em (40, 72)")
	assert_eq(t.rect_item(I.SETA_DIR), Rect2(272, 72, 48, 48), "C1711: seta direita 48x48 em (272, 72)")
	assert_eq(t.icone_do_item(I.SETA_ESQ).texture, UiHelpers.kit().icone_texturas("seta_esq")[0], "C1711: textura icone-seta_esq")
	assert_eq(t.icone_do_item(I.SETA_DIR).texture, UiHelpers.kit().icone_texturas("seta_dir")[0], "C1711: textura icone-seta_dir")
	assert_eq(t.rect_item(I.PILULA), Rect2(80, 72, 200, 48), "C1711: nome do modo 200x48 centrado em x=80")
	assert_eq(t.rotulo_pilula().position, Vector2(80, 72), "C1711: o rotulo do nome esta no retangulo")
	assert_eq(t.rotulo_pilula().text, "Clássico", "C1711: nome do modo com acento")
	assert_eq(t.rotulo_pilula().horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "C1711: nome centrado")
	_tocar(t, I.SETA_DIR)
	await wait_process_frames(2)
	assert_eq(t.modo_id(), "puro", "C1711: a seta direita vai ao proximo modo")
	assert_eq(t.rotulo_pilula().text, "Puro", "C1711: o nome acompanha o modo")
	_tocar(t, I.SETA_ESQ)
	await wait_process_frames(2)
	assert_eq(t.modo_id(), "classico", "C1711: a seta esquerda volta ao modo anterior")


func test_c1712_tres_abas_108x48_com_a_ativa_em_foco_e_a_troca_move_o_foco() -> void:
	var I := RankingTela.Item
	var t := _nova(_duplo([_lista(3)]))
	await _abrir(t)
	var abas: Array[int] = [I.ESC_GERAL, I.ESC_SEMANA, I.ESC_HOJE]
	var xs: Array[float] = [8.0, 126.0, 244.0]
	for i in 3:
		assert_eq(t.rect_item(abas[i]), Rect2(xs[i], 132.0, 108.0, 48.0), "C1712: aba %d 108x48 em x=%d y=132" % [i, int(xs[i])])
	assert_gte(t.rect_item(I.ESC_SEMANA).position.x - t.rect_item(I.ESC_GERAL).end.x, 8.0, "C1712: vao entre as abas >= 8")
	var foco_textura: Texture2D = UiHelpers.estilo_aba("foco").texture
	var normal_textura: Texture2D = UiHelpers.estilo_aba("normal").texture
	assert_eq(t.estado_item(I.ESC_GERAL), "foco", "C1712: Geral (escopo inicial) em foco")
	assert_eq(t.painel_do_item(I.ESC_GERAL).get_theme_stylebox("panel").get("texture"), foco_textura, "C1712: Geral usa a textura foco da aba")
	_tocar(t, I.ESC_SEMANA)
	await wait_process_frames(2)
	for i in 3:
		var esperado := "foco" if abas[i] == I.ESC_SEMANA else "normal"
		assert_eq(t.estado_item(abas[i]), esperado, "C1712: aba %d em %s apos escolher Semana" % [i, esperado])
		var textura: Texture2D = foco_textura if abas[i] == I.ESC_SEMANA else normal_textura
		assert_eq(t.painel_do_item(abas[i]).get_theme_stylebox("panel").get("texture"), textura, "C1712: textura da aba %d" % i)
	_tocar(t, I.ESC_HOJE)
	await wait_process_frames(2)
	assert_eq(t.estado_item(I.ESC_SEMANA), "normal", "C1712: o foco saiu da Semana")
	assert_eq(t.estado_item(I.ESC_HOJE), "foco", "C1712: o foco foi para Hoje")


func test_c1718_textos_com_acento_alvos_de_48_com_vao_8_e_8_linhas_na_safe_area() -> void:
	var I := RankingTela.Item
	for altura: float in [640.0, 800.0]:
		var t := _nova(_duplo([_lista(12)]), true, Rect2(0.0, 0.0, 360.0, altura))
		t.aplicar_layout(Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
		t.definir_apelido("")
		t.configurar_ja_enviado(true)
		await _abrir(t, "diario")
		var textos := _textos_visiveis(t)
		assert_true(textos.has("Diário"), "C1718: nome do modo Diario com acento (%d)" % int(altura))
		assert_false(textos.has("Voltar"), "C1718: sem Voltar (%d)" % int(altura))
		assert_eq(textos.filter(func(s: String) -> bool: return s.contains("Próximo envio: ")).size(), 1, "C1718: rodape Próximo envio com acento (%d)" % int(altura))
		var alvos: Array[int] = [I.VOLTAR, I.SETA_ESQ, I.SETA_DIR, I.ESC_GERAL, I.ESC_SEMANA, I.ESC_HOJE]
		for a: int in alvos:
			var ra := t.rect_item(a)
			assert_gte(minf(ra.size.x, ra.size.y), 48.0, "C1718: alvo %d >= 48 (%d)" % [a, int(altura)])
			assert_gte(ra.position.x, 8.0, "C1718: alvo %d com margem lateral >= 8 (%d)" % [a, int(altura)])
			assert_lte(ra.end.x, 352.0, "C1718: alvo %d com margem lateral >= 8 a direita (%d)" % [a, int(altura)])
			for b: int in alvos:
				if b > a:
					assert_gte(_vao(ra, t.rect_item(b)), 8.0, "C1718: vao >= 8 entre %d e %d (%d)" % [a, b, int(altura)])
		var u := _nova(_duplo([_lista(12)]), true, Rect2(0.0, 0.0, 360.0, altura))
		u.aplicar_layout(Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
		await _abrir(u)
		var textos_u := _textos_visiveis(u)
		assert_true(textos_u.has("Clássico"), "C1718: Clássico com acento (%d)" % int(altura))
		assert_eq(u.linhas_inteiras_visiveis(), 8, "C1718: 8 linhas visiveis (%d)" % int(altura))
		assert_lte(u.rect_area_lista().end.y, altura, "C1718: as 8 linhas dentro da safe area (%d)" % int(altura))
		assert_lte(u.rect_area_lista().end.y, u.rect_rodape().position.y, "C1718: as linhas terminam acima do rodape (%d)" % int(altura))


# ---- f752 T5.corr1: apelido desligado com a posicao no rodape, pilula so rotulo, rodape cabe em 344 ----

func _meu_rank(rank: int) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"rank": rank, "score": 1240, "nickname": "Eu", "scope": "all", "periodKey": ""}
	return r


func _duplo_com_meu(meu: ChumGamesClient.Result) -> Duplo:
	var d := _duplo([_lista(20)])
	d.meu = meu
	return d


# Toque no rodape (8..352, 596..624) e `ui_accept`: nada de apelido; o foco de teclado nunca chega ao item.
func _apelido_nao_responde(t: RankingTela, apelidos: Array[int]) -> void:
	var rodape := t.rect_rodape()
	for x: float in [rodape.position.x + 4.0, rodape.get_center().x, rodape.end.x - 4.0]:
		var pos := Vector2(x, rodape.get_center().y)
		t.tratar_evento(_toque(true, pos))
		t.tratar_evento(_toque(false, pos))
	t.focar(RankingTela.Item.APELIDO)
	t.tratar_evento(_acao("ui_accept"))
	for _i in RankingTela.ORDEM_FOCO.size() + 1:
		t.tratar_evento(_acao("ui_down"))
		assert_ne(t.foco_atual(), RankingTela.Item.APELIDO, "T5.corr1: o foco de teclado nao alcanca o apelido desligado")
	assert_eq(apelidos[0], 0, "T5.corr1: toque/accept no rodape com a posicao nao emite apelido_pedido")


func test_t5_corr1_fora_do_top_o_rodape_e_so_o_apelido_habilitado_e_o_toque_emite() -> void:
	var apelidos: Array[int] = [0]
	var t := _nova(_duplo_com_meu(_meu_rank(137)))
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.LISTA, "T5.corr1: lista na tela")
	assert_eq(t.texto_rodape(), "Definir apelido", "T5.corr1: fora do top o rodape e so o apelido (a posicao vai para a lista)")
	assert_true(t.item_habilitado(RankingTela.Item.APELIDO), "T5.corr1: FORA_DO_TOP mantem o apelido habilitado")
	var pos := t.rect_rodape().get_center()
	t.tratar_evento(_toque(true, pos))
	t.tratar_evento(_toque(false, pos))
	assert_eq(apelidos[0], 1, "T5.corr1: o toque no rodape emite apelido_pedido")


func test_t5_corr1_sem_posicao_o_rodape_e_so_o_apelido_habilitado_e_o_toque_emite() -> void:
	var apelidos: Array[int] = [0]
	var t := _nova(_duplo_com_meu(null))
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.LISTA, "T5.corr1: lista na tela")
	assert_eq(t.texto_rodape(), "Definir apelido", "T5.corr1: sem posicao o rodape segue so o apelido")
	assert_true(t.item_habilitado(RankingTela.Item.APELIDO), "T5.corr1: SEM_POSICAO mantem o apelido habilitado")
	var pos := t.rect_rodape().get_center()
	t.tratar_evento(_toque(true, pos))
	t.tratar_evento(_toque(false, pos))
	assert_eq(apelidos[0], 1, "T5.corr1: o toque no rodape emite apelido_pedido")


func test_t5_corr1_dentro_do_top_o_apelido_segue_habilitado_e_o_toque_emite() -> void:
	var apelidos: Array[int] = [0]
	var t := _nova(_duplo_com_meu(_meu_rank(5)))
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	await _abrir(t)
	assert_eq(t.estado_atual(), E.LISTA, "T5.corr1: lista na tela")
	assert_eq(t.texto_rodape(), "Definir apelido", "T5.corr1: dentro do top o rodape e o rotulo do apelido")
	assert_true(t.item_habilitado(RankingTela.Item.APELIDO), "T5.corr1: dentro do top o apelido segue habilitado")
	var pos := t.rect_rodape().get_center()
	t.tratar_evento(_toque(true, pos))
	t.tratar_evento(_toque(false, pos))
	assert_eq(apelidos[0], 1, "T5.corr1: o toque no rodape emite apelido_pedido")


func test_t5_corr1_aviso_5_8_continua_desligando_o_apelido() -> void:
	var apelidos: Array[int] = [0]
	var t := _nova(_duplo_com_meu(_meu_rank(5)))
	t.configurar_ja_enviado(true)
	t.apelido_pedido.connect(func() -> void: apelidos[0] += 1)
	await _abrir(t, "diario")
	assert_true(t.aviso_5_8_visivel(), "T5.corr1: aviso 5.8 visivel")
	assert_false(t.item_habilitado(RankingTela.Item.APELIDO), "T5.corr1: o aviso 5.8 desliga o apelido")
	_apelido_nao_responde(t, apelidos)


func test_t5_corr1_pilula_nao_e_alvo_de_toque_e_as_setas_continuam_trocando_o_modo() -> void:
	var I := RankingTela.Item
	var duplo := _duplo([_lista(3)])
	var t := _nova(duplo)
	await _abrir(t)
	var alvos: Array[int] = [I.VOLTAR, I.SETA_ESQ, I.SETA_DIR]
	for a: int in alvos:
		for b: int in alvos:
			if b > a:
				assert_gte(_vao(t.rect_item(a), t.rect_item(b)), 8.0, "T5.corr1: vao >= 8 entre os alvos do topo %d e %d" % [a, b])
	var meio := Vector2(180, 96)
	assert_true(t.rect_item(I.PILULA).has_point(meio), "T5.corr1: (180, 96) e o meio da pilula")
	t.tratar_evento(_toque(true, meio))
	assert_eq(t.estado_item(I.PILULA), "normal", "T5.corr1: o toque na pilula nao a aperta")
	t.tratar_evento(_toque(false, meio))
	await wait_process_frames(2)
	assert_eq(t.modo_id(), "classico", "T5.corr1: o toque no meio da pilula nao troca o modo")
	assert_eq(duplo.chamadas.size(), 1, "T5.corr1: o toque na pilula nao refaz o pedido")
	_tocar(t, I.SETA_DIR)
	await wait_process_frames(2)
	assert_eq(t.modo_id(), "puro", "T5.corr1: a seta direita segue trocando o modo")
	_tocar(t, I.SETA_ESQ)
	await wait_process_frames(2)
	assert_eq(t.modo_id(), "classico", "T5.corr1: a seta esquerda segue trocando o modo")


func test_t5_corr1_todo_candidato_do_rodape_cabe_em_344() -> void:
	var t := _nova(_duplo([_lista(3)]))
	t.definir_apelido("WWWWWWWWWWW")
	var textos: Array[String] = [
		"Próximo envio: 99 min",
		t.texto_item(RankingTela.Item.APELIDO),
		RankingTelaDados.rotulo_botao_apelido(""),
	]
	for texto: String in textos:
		assert_true(t._cabe_no_rodape(texto), "T5.corr1: '%s' cabe em 344 px na fonte atual" % texto)
