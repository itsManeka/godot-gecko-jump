extends GutTest

# Lista rolavel, destaque do jogador e rodape da RankingTela (handoff 4.1, 4.3, 4.4, 5.7 e 5.8). Valores esperados
# escritos a mao a partir da tabela do handoff 4.3 (nunca recalculados da implementacao). O cliente do ranking e um duplo
# que devolve a lista e o `my_rank` dados.
const E := RankingTelaDados.Estado
const I := RankingTela.Item


class Duplo:
	extends RefCounted
	var lista: ChumGamesClient.Result
	var meu: ChumGamesClient.Result

	func get_leaderboard(_modo: String, _escopo: String, _limite: int) -> ChumGamesClient.Result:
		return lista

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		return meu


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


func _meu(rank: int, score: int = 1240) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"rank": rank, "score": score, "nickname": "Eu", "scope": "all", "periodKey": ""}
	return r


func _sem_posicao() -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = null
	return r


func _duplo(lista: ChumGamesClient.Result, meu: ChumGamesClient.Result) -> Duplo:
	var d := Duplo.new()
	d.lista = lista
	d.meu = meu
	return d


# `altura` = altura visivel; `util` = altura da safe area (0 = a visivel inteira).
func _nova(duplo: Duplo, altura: float = 640.0, util: float = 0.0, enviado: bool = false) -> RankingTela:
	var t := RankingTela.new()
	add_child_autofree(t)
	t.configurar_ranking(true)
	t.configurar_ja_enviado(enviado)
	t.cliente = duplo
	var visivel := Vector2(360.0, altura)
	t.aplicar_layout(visivel, Rect2(0.0, 0.0, 360.0, altura if util <= 0.0 else util))
	return t


func _abrir(t: RankingTela, modo: String = "classico") -> void:
	t.abrir(modo, "all")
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


func _arrasto(pos: Vector2) -> InputEventScreenDrag:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = pos
	return ev


func test_c1356_linhas_inteiras_visiveis_por_altura_com_e_sem_rodape() -> void:
	var casos: Array = [
		[640.0, 137, 8, "360x640 com rodape"],
		[640.0, 5, 9, "360x640 sem rodape"],
		[800.0, 137, 13, "360x800 com rodape"],
		[800.0, 5, 14, "360x800 sem rodape"],
		[1034.0, 5, 20, "360x1034 sem rodape"],
	]
	for c: Array in casos:
		var t := _nova(_duplo(_lista(20), _meu(c[1] as int)), c[0] as float)
		await _abrir(t)
		assert_eq(t.estado_atual(), E.LISTA, "lista montada em %s" % c[3])
		assert_eq(t.linhas_inteiras_visiveis(), c[2] as int, "linhas inteiras em %s" % c[3])
	var alta := _nova(_duplo(_lista(20), _meu(5)), 1034.0)
	await _abrir(alta)
	assert_eq(alta.deslocamento_maximo(), 0.0, "360x1034 sem rodape cabe inteira: sem rolagem")
	assert_eq(alta.rect_barra(), Rect2(), "sem rolagem nao ha barra")


func test_c1357_deslocamento_maximo_396_e_ultima_linha_acima_do_rodape() -> void:
	var t := _nova(_duplo(_lista(20), _meu(137)))
	await _abrir(t)
	assert_eq(t.rect_area_lista(), Rect2(24, 228, 312, 284), "area rolavel com rodape em 360x640")
	assert_eq(t.deslocamento_maximo(), 396.0, "deslocamento maximo = 20*34 - 284")
	t.definir_deslocamento(9999.0)
	assert_eq(t.deslocamento(), 396.0, "o deslocamento nunca passa de 396")
	assert_eq(t.textos_linha(19)[1], "#20", "a ultima linha e a #20")
	var fim_da_ultima := 20.0 * 34.0 - t.deslocamento()
	assert_eq(fim_da_ultima, t.rect_area_lista().size.y, "a ultima linha termina no fim da area rolavel")
	assert_true(
		t.rect_area_lista().end.y <= t.rect_rodape().position.y, "a area (e o #20) termina acima do rodape"
	)


func test_c1358_rolar_nao_move_o_rodape_e_lista_curta_nao_rola() -> void:
	var t := _nova(_duplo(_lista(20), _meu(137)))
	await _abrir(t)
	var antes := t.rect_rodape_no()
	assert_eq(antes, Rect2(24, 524, 312, 34), "rodape fixo em 524")
	t.definir_deslocamento(200.0)
	assert_eq(t.deslocamento(), 200.0, "a lista rolou")
	assert_eq(t.rect_rodape_no(), antes, "rolar nao move o rodape")
	var curta := _nova(_duplo(_lista(3), _meu(137)))
	await _abrir(curta)
	assert_eq(curta.deslocamento_maximo(), 0.0, "3 linhas cabem: deslocamento maximo 0")
	curta.definir_deslocamento(100.0)
	assert_eq(curta.deslocamento(), 0.0, "sem o que rolar, o deslocamento fica em 0")
	assert_eq(curta.rect_barra(), Rect2(), "lista curta sem barra")


func test_c1359_barra_de_rolagem_4px_8px_com_foco_e_tamanho_minimo() -> void:
	var t := _nova(_duplo(_lista(20), _meu(137)))
	await _abrir(t)
	var barra := t.rect_barra()
	assert_eq(barra.size.x, 4.0, "barra de 4 px sem foco")
	assert_eq(barra.position.x, 332.0, "barra encostada na direita (332 a 336)")
	assert_almost_eq(barra.size.y, 118.61, 0.05, "altura = L*L/total = 284*284/680")
	assert_eq(barra.position.y, 228.0, "no topo com deslocamento 0")
	t.focar(I.LISTA)
	assert_eq(t.foco_atual(), I.LISTA, "foco na lista")
	assert_eq(t.rect_barra().size.x, 8.0, "barra de 8 px com foco")
	assert_eq(t.rect_barra().position.x, 328.0, "barra larga de 328 a 336")
	t.definir_deslocamento(9999.0)
	assert_almost_eq(t.rect_barra().end.y, 512.0, 0.05, "no fim da rolagem a barra chega ao fim da area")
	var piso := _nova(_duplo(_lista(20), _meu(137)), 640.0, 492.0)
	await _abrir(piso)
	assert_eq(piso.rect_area_lista().size.y, 136.0, "U=492 com rodape: 4 linhas")
	assert_eq(piso.rect_barra().size.y, 34.0, "barra nunca menor que 34 (136*136/680 = 27,2)")


func test_c1360_jogador_no_top_tem_faixa_e_fora_tem_rodape() -> void:
	var no_top := _nova(_duplo(_lista(20), _meu(5, 4960)))
	await _abrir(no_top)
	var linha: Array[String] = no_top.textos_linha(4)
	assert_eq(linha[0], "+", "marcador + na linha do jogador no top")
	assert_eq(linha.slice(1), ["#5", "Voce", "4.960"] as Array[String], "posicao, Voce e pontos do jogador no top")
	assert_eq(no_top.textos_linha(3)[0], "", "linha vizinha sem marcador")
	assert_eq(no_top.textos_linha(3)[2], "Jog4", "linha vizinha com o apelido")
	assert_eq(no_top.faixas_na_lista(), 1, "uma faixa de destaque na lista")
	assert_false(no_top.rodape_visivel(), "no top nao ha rodape de posicao")
	assert_eq(no_top.textos_rodape().size(), 0, "sem textos de rodape")
	assert_eq(no_top.rect_area_lista().size.y, 330.0, "a lista ocupa o espaco do rodape")
	var fora := _nova(_duplo(_lista(20), _meu(137, 1240)))
	await _abrir(fora)
	assert_true(fora.rodape_visivel(), "fora do top ha rodape")
	assert_eq(fora.textos_rodape(), ["+", "#137", "Voce", "1.240"] as Array[String], "rodape + #137 Voce 1.240")
	assert_true(fora.rodape_tem_faixa(), "rodape com faixa")
	assert_eq(fora.faixas_na_lista(), 0, "sem faixa na lista")
	for i in fora.total_linhas():
		assert_ne(fora.textos_linha(i)[2], "Voce", "nenhuma linha da lista e o jogador (linha %d)" % i)


func test_c1361_sem_posicao_mostra_o_aviso_sem_marcador_nem_faixa() -> void:
	var t := _nova(_duplo(_lista(20), _sem_posicao()))
	await _abrir(t)
	assert_true(t.rodape_visivel(), "o retangulo do rodape fica reservado ao aviso")
	assert_eq(t.textos_rodape(), ["Sem posicao ainda"] as Array[String], "texto literal do 5.7")
	assert_false(t.rodape_tem_faixa(), "aviso sem faixa")
	assert_eq(t.faixas_na_lista(), 0, "nenhuma faixa na lista")
	assert_eq(t.rect_area_lista().size.y, 284.0, "a lista mantem a altura com rodape")
	for i in t.total_linhas():
		assert_eq(t.textos_linha(i)[0], "", "nenhum marcador + (linha %d)" % i)


func test_c1362_diario_ja_enviado_encurta_a_lista_e_so_aparece_na_lista() -> void:
	var com := _nova(_duplo(_lista(20), _meu(137, 1240)), 640.0, 0.0, true)
	await _abrir(com, "diario")
	assert_true(com.aviso_5_8_visivel(), "aviso 5.8 visivel com a lista")
	assert_eq(com.texto_mensagem_1(), "Ja enviado hoje", "linha 1 do 5.8")
	var re := RegEx.create_from_string("^Proximo envio: [0-9][0-9]:[0-9][0-9]$")
	assert_not_null(re.search(com.texto_mensagem_2()), "linha 2 do 5.8 em HH:MM: %s" % com.texto_mensagem_2())
	assert_eq(com.rect_area_lista(), Rect2(24, 308, 312, 204), "lista em (24, 308) com L-80 (com rodape)")
	assert_eq(com.linhas_inteiras_visiveis(), 6, "6 linhas com rodape em 360x640")
	var sem := _nova(_duplo(_lista(20), _meu(12, 1240)), 640.0, 0.0, true)
	await _abrir(sem, "diario")
	assert_eq(sem.linhas_inteiras_visiveis(), 7, "7 linhas sem rodape em 360x640")
	var alta := _nova(_duplo(_lista(20), _meu(137)), 800.0, 0.0, true)
	await _abrir(alta, "diario")
	assert_eq(alta.linhas_inteiras_visiveis(), 10, "10 linhas com rodape em 360x800 (floor((444-80)/34))")
	var alta_sem := _nova(_duplo(_lista(20), _meu(5)), 800.0, 0.0, true)
	await _abrir(alta_sem, "diario")
	assert_eq(alta_sem.linhas_inteiras_visiveis(), 12, "12 linhas sem rodape em 360x800")
	var outro := _nova(_duplo(_lista(20), _meu(137)), 640.0, 0.0, true)
	await _abrir(outro, "classico")
	assert_false(outro.aviso_5_8_visivel(), "fora do Diario nao ha aviso 5.8")
	assert_eq(outro.rect_area_lista().position.y, 228.0, "fora do Diario a lista comeca em 228")
	var offline := _nova(_duplo(_falha("OFFLINE"), null), 640.0, 0.0, true)
	await _abrir(offline, "diario")
	assert_false(offline.aviso_5_8_visivel(), "5.3 oculta a faixa 5.8")
	assert_eq(offline.texto_mensagem_1(), "Sem conexao", "5.3 prevalece")
	var erro := _nova(_duplo(_falha("SERVER_ERROR"), null), 640.0, 0.0, true)
	await _abrir(erro, "diario")
	assert_false(erro.aviso_5_8_visivel(), "5.4 oculta a faixa 5.8")
	assert_eq(erro.texto_mensagem_1(), "Servidor com problema", "5.4 prevalece")
	var carregando := _nova(_duplo(_lista(20), _meu(5)), 640.0, 0.0, true)
	carregando.abrir("diario", "daily")
	assert_eq(carregando.estado_atual(), E.CARREGANDO, "pedido ainda nao respondido")
	assert_false(carregando.aviso_5_8_visivel(), "5.2 oculta a faixa 5.8")
	assert_eq(carregando.texto_mensagem_1(), "Carregando...", "5.2 prevalece")


func test_c1363_arrasto_vertical_com_limiar_sem_inercia_e_foco_passa_no_limite() -> void:
	var t := _nova(_duplo(_lista(20), _meu(137)))
	await _abrir(t)
	t.tratar_evento(_toque(true, Vector2(100.0, 400.0)))
	t.tratar_evento(_arrasto(Vector2(100.0, 392.0)))
	assert_eq(t.deslocamento(), 0.0, "arrasto de 8 px (abaixo do limiar de 16) nao rola")
	t.tratar_evento(_arrasto(Vector2(100.0, 350.0)))
	assert_eq(t.deslocamento(), 50.0, "acima do limiar o conteudo segue o dedo")
	t.tratar_evento(_toque(false, Vector2(100.0, 350.0)))
	await wait_process_frames(5)
	assert_eq(t.deslocamento(), 50.0, "soltar o dedo nao deixa inercia")
	t.tratar_evento(_toque(true, Vector2(100.0, 100.0)))
	t.tratar_evento(_arrasto(Vector2(100.0, 40.0)))
	assert_eq(t.deslocamento(), 50.0, "arrasto fora da area rolavel nao rola")
	t.tratar_evento(_toque(false, Vector2(100.0, 40.0)))
	t.focar(I.LISTA)
	t.tratar_evento(_acao("ui_down"))
	assert_eq(t.deslocamento(), 84.0, "ui_down rola 34 px")
	assert_eq(t.foco_atual(), I.LISTA, "o foco fica na lista enquanto rola")
	t.definir_deslocamento(9999.0)
	t.tratar_evento(_acao("ui_down"))
	assert_eq(t.foco_atual(), I.APELIDO, "no fim da lista ui_down passa o foco ao botao de apelido")
	t.focar(I.LISTA)
	t.definir_deslocamento(0.0)
	t.tratar_evento(_acao("ui_up"))
	assert_eq(t.foco_atual(), I.ESC_HOJE, "no topo da lista ui_up passa o foco ao escopo")


func test_c1364_piso_dispensa_o_rodape_abaixo_de_492() -> void:
	var limite := _nova(_duplo(_lista(20), _meu(137)), 640.0, 492.0)
	await _abrir(limite)
	assert_true(limite.rodape_visivel(), "U=492 mantem o rodape")
	assert_eq(limite.linhas_inteiras_visiveis(), 4, "U=492 com rodape: 4 linhas")
	var abaixo := _nova(_duplo(_lista(20), _meu(137)), 640.0, 491.0)
	await _abrir(abaixo)
	assert_false(abaixo.rodape_visivel(), "U=491 dispensa o rodape")
	assert_eq(abaixo.rect_area_lista().size.y, 181.0, "sem rodape a lista usa U - 310")
	assert_eq(abaixo.linhas_inteiras_visiveis(), 5, "U=491: 5 linhas inteiras")
	var sem := _nova(_duplo(_lista(20), _sem_posicao()), 640.0, 491.0)
	await _abrir(sem)
	assert_false(sem.rodape_visivel(), "sem posicao tambem dispensa o rodape no piso")
