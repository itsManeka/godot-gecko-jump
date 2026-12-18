extends GutTest

# Lista rolavel, linha do jogador em `foco` e rodape da RankingTela no layout de `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml`
# (f752 T5): linha `linha` 344x44 em x=8 com passo 48 a partir de y=192 (8 linhas, a ultima termina em 572); posicao x=24 w=32,
# nome x=64 w=160, pontos x=224 w=112 (alinhados a direita). Valores esperados escritos a mao a partir do yaml (nunca
# recalculados da implementacao). O cliente do ranking e um duplo que devolve a lista e o `my_rank` dados.
const E := RankingTelaDados.Estado
const I := RankingTela.Item


# Meia-noite UTC do dia seguinte = 1796169600. Padrao: faltam 1420 min (23h40).
const MEIA_NOITE_UTC: int = 1796169600
var _agora: int = MEIA_NOITE_UTC - 1420 * 60


func before_each() -> void:
	_agora = MEIA_NOITE_UTC - 1420 * 60


class Duplo:
	extends RefCounted
	var lista: ChumGamesClient.Result
	var meu: ChumGamesClient.Result

	func get_leaderboard(_modo: String, _escopo: String, _limite: int, _fresco: bool = false) -> ChumGamesClient.Result:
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
	# Relogio fixo: o texto do rodape nao depende da hora do sistema (`AGORA_UTC`, ver abaixo)
	var agora := _agora
	t.relogio = func() -> int: return agora
	var visivel := Vector2(360.0, altura)
	t.aplicar_layout(visivel, Rect2(0.0, 0.0, 360.0, altura if util <= 0.0 else util))
	return t


func _abrir(t: RankingTela, modo: String = "classico") -> void:
	t.abrir(modo, "all")
	# Espera a entrada (`entra_tela`, 180 ms = 108 quadros a 600 fps, f752 T6): as medidas sao as do layout em repouso
	await wait_process_frames(140)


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


func test_c1356_linhas_inteiras_visiveis_8_e_menos_com_a_safe_area_curta() -> void:
	# [altura, util, linhas esperadas]: ate o rodape (base-44) so cabem linhas inteiras, no maximo 8 (yaml).
	var casos: Array = [
		[640.0, 0.0, 8, "360x640"],
		[800.0, 0.0, 8, "360x800"],
		[1034.0, 0.0, 8, "360x1034 (ancorada ao topo)"],
		[640.0, 480.0, 5, "util 480"],
		[640.0, 479.0, 4, "util 479"],
	]
	for c: Array in casos:
		var t := _nova(_duplo(_lista(20), _meu(137)), c[0] as float, c[1] as float)
		await _abrir(t)
		assert_eq(t.estado_atual(), E.LISTA, "lista montada em %s" % c[3])
		assert_eq(t.linhas_inteiras_visiveis(), c[2] as int, "linhas inteiras em %s" % c[3])
		assert_eq(t.rect_area_lista().size.y, float(c[2] as int) * 48.0, "altura da area = linhas x 48 em %s" % c[3])


func test_c1357_deslocamento_maximo_576_e_ultima_linha_termina_no_fim_da_area() -> void:
	# Jogador dentro do top: 20 linhas (fora do top a lista ganha a linha extra, coberta em `test_t5_corr1_*`)
	var t := _nova(_duplo(_lista(20), _meu(5)))
	await _abrir(t)
	assert_eq(t.rect_area_lista(), Rect2(8, 192, 344, 384), "area rolavel: 8 linhas x 48 em (8, 192)")
	assert_eq(t.deslocamento_maximo(), 576.0, "deslocamento maximo = 20*48 - 384")
	t.definir_deslocamento(9999.0)
	assert_eq(t.deslocamento(), 576.0, "o deslocamento nunca passa de 576")
	assert_eq(t.textos_linha(19)[0], "20", "a ultima linha e a 20")
	assert_eq(20.0 * 48.0 - t.deslocamento(), t.rect_area_lista().size.y, "o fim das 20 linhas coincide com o fim da area")
	assert_lte(t.rect_area_lista().end.y, t.rect_rodape().position.y, "a area termina acima do rodape")


func test_c1358_rolar_nao_move_o_rodape_e_lista_curta_nao_rola() -> void:
	var t := _nova(_duplo(_lista(20), _meu(137)))
	await _abrir(t)
	var antes := t.rotulo_rodape().position
	assert_eq(antes, Vector2(8, 596), "rodape fixo em (8, 596)")
	t.definir_deslocamento(200.0)
	assert_eq(t.deslocamento(), 200.0, "a lista rolou")
	assert_eq(t.rotulo_rodape().position, antes, "rolar nao move o rodape")
	var curta := _nova(_duplo(_lista(3), _meu(137)))
	await _abrir(curta)
	assert_eq(curta.deslocamento_maximo(), 0.0, "3 linhas cabem: deslocamento maximo 0")
	curta.definir_deslocamento(100.0)
	assert_eq(curta.deslocamento(), 0.0, "sem o que rolar, o deslocamento fica em 0")
	assert_eq(curta.rect_barra(), Rect2(), "lista curta sem barra")


func test_c1359_barra_de_rolagem_4px_8px_com_foco_e_tamanho_minimo() -> void:
	var t := _nova(_duplo(_lista(20), _meu(5)))
	await _abrir(t)
	var barra := t.rect_barra()
	assert_eq(barra.size.x, 4.0, "barra de 4 px sem foco")
	assert_eq(barra.position.x, 348.0, "barra encostada na direita da area (348 a 352)")
	assert_almost_eq(barra.size.y, 153.6, 0.05, "altura = L*L/total = 384*384/960")
	assert_eq(barra.position.y, 192.0, "no topo com deslocamento 0")
	t.focar(I.LISTA)
	assert_eq(t.foco_atual(), I.LISTA, "foco na lista")
	assert_eq(t.rect_barra().size.x, 8.0, "barra de 8 px com foco")
	assert_eq(t.rect_barra().position.x, 344.0, "barra larga de 344 a 352")
	t.definir_deslocamento(9999.0)
	assert_almost_eq(t.rect_barra().end.y, 576.0, 0.05, "no fim da rolagem a barra chega ao fim da area")
	var curta := _nova(_duplo(_lista(20), _meu(5)), 640.0, 480.0)
	await _abrir(curta)
	assert_eq(curta.rect_area_lista().size.y, 240.0, "util 480: 5 linhas")
	assert_eq(curta.rect_barra().size.y, 60.0, "barra = 240*240/960")
	var piso := _nova(_duplo(_lista(40), _meu(137)), 640.0, 480.0)
	await _abrir(piso)
	assert_eq(piso.rect_barra().size.y, 48.0, "barra nunca menor que 48 (240*240/1920 = 30)")


func test_c1360_jogador_no_top_tem_a_linha_em_foco_e_fora_do_top_so_a_linha_extra_no_fim() -> void:
	var no_top := _nova(_duplo(_lista(20), _meu(5, 4960)))
	await _abrir(no_top)
	assert_eq(no_top.textos_linha(4), ["5", "Você", "4.960"] as Array[String], "posicao, Voce e pontos do jogador no top")
	assert_eq(no_top.textos_linha(3), ["4", "Jog4", "4.970"] as Array[String], "linha vizinha com o apelido")
	assert_eq(no_top.linhas_em_foco(), 1, "uma linha em foco na lista")
	assert_eq(no_top.estado_linha(4), "foco", "a linha em foco e a do jogador")
	var fora := _nova(_duplo(_lista(20), _meu(137, 1240)))
	await _abrir(fora)
	assert_eq(fora.linhas_em_foco(), 1, "fora do top so a linha extra do jogador fica em foco")
	assert_eq(fora.rect_area_lista().size.y, 384.0, "fora do top a lista mantem as 8 linhas")
	assert_eq(fora.total_linhas(), 21, "fora do top: as 20 linhas do top + a linha extra do jogador")
	for i in 20:
		assert_ne(fora.textos_linha(i)[1], "Você", "nenhuma linha do top e o jogador (linha %d)" % i)
	assert_eq(fora.textos_linha(20), ["", "#137 Você", "1.240"] as Array[String], "a linha extra e `#N Você <pontos>`")
	assert_eq(fora.estado_linha(20), "foco", "a linha extra usa o estado foco, como a do jogador no top")


func test_c1361_sem_posicao_nao_tem_linha_em_foco_nem_aviso() -> void:
	var t := _nova(_duplo(_lista(20), _sem_posicao()))
	await _abrir(t)
	assert_eq(t.linhas_em_foco(), 0, "sem posicao: nenhuma linha em foco")
	assert_eq(t.rect_area_lista().size.y, 384.0, "sem posicao a lista mantem as 8 linhas")
	assert_eq(t.total_linhas(), 20, "sem posicao nao ha linha extra na lista")
	assert_eq(t.texto_rodape(), "Definir apelido", "sem posicao o rodape segue so o apelido")
	assert_true(t.item_habilitado(I.APELIDO), "sem posicao o botao de apelido segue habilitado")
	for i in t.total_linhas():
		assert_eq(t.estado_linha(i), "normal", "linha %d em estado normal" % i)


func test_c1362_diario_ja_enviado_troca_o_rodape_para_proximo_envio_em_min() -> void:
	var com := _nova(_duplo(_lista(20), _meu(137, 1240)), 640.0, 0.0, true)
	await _abrir(com, "diario")
	assert_true(com.aviso_5_8_visivel(), "aviso 5.8 visivel com a lista")
	var proximo := "Próximo envio: 23h40"
	var junto := "Definir apelido · " + proximo
	assert_eq(com.texto_rodape(), junto if com._cabe_no_rodape(junto) else proximo, "rodape do 5.8: apelido + proximo envio se couber, senao so o proximo envio")
	assert_eq(com.rotulo_rodape().text, com.texto_rodape(), "o rotulo do rodape mostra o texto")
	assert_eq(com.texto_mensagem_1(), "", "a lista nao tem faixa de aviso: sem mensagem")
	assert_eq(com.rect_area_lista(), Rect2(8, 192, 344, 384), "a lista mantem as 8 linhas com o aviso")
	assert_false(com.item_habilitado(I.APELIDO), "no 5.8 o rodape e o aviso, nao o botao de apelido")
	var alta := _nova(_duplo(_lista(20), _meu(137)), 800.0, 0.0, true)
	await _abrir(alta, "diario")
	assert_eq(alta.linhas_inteiras_visiveis(), 8, "8 linhas em 360x800")
	assert_eq(alta.rect_rodape(), Rect2(8, 756, 344, 28), "rodape em base-44 em 360x800")
	var outro := _nova(_duplo(_lista(20), _meu(137)), 640.0, 0.0, true)
	await _abrir(outro, "classico")
	assert_false(outro.aviso_5_8_visivel(), "fora do Diario nao ha aviso 5.8")
	assert_eq(outro.rect_area_lista().position.y, 192.0, "a lista comeca em 192")
	var offline := _nova(_duplo(_falha("OFFLINE"), null), 640.0, 0.0, true)
	await _abrir(offline, "diario")
	assert_false(offline.aviso_5_8_visivel(), "5.3 oculta o aviso 5.8")
	assert_eq(offline.texto_mensagem_1(), "Sem conexão", "5.3 prevalece")
	var erro := _nova(_duplo(_falha("SERVER_ERROR"), null), 640.0, 0.0, true)
	await _abrir(erro, "diario")
	assert_false(erro.aviso_5_8_visivel(), "5.4 oculta o aviso 5.8")
	assert_eq(erro.texto_mensagem_1(), "Servidor com problema", "5.4 prevalece")
	var carregando := _nova(_duplo(_lista(20), _meu(5)), 640.0, 0.0, true)
	carregando.abrir("diario", "daily")
	assert_eq(carregando.estado_atual(), E.CARREGANDO, "pedido ainda nao respondido")
	assert_false(carregando.aviso_5_8_visivel(), "5.2 oculta o aviso 5.8")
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
	assert_eq(t.deslocamento(), 98.0, "ui_down rola 48 px")
	assert_eq(t.foco_atual(), I.LISTA, "o foco fica na lista enquanto rola")
	t.definir_deslocamento(9999.0)
	t.tratar_evento(_acao("ui_down"))
	assert_eq(t.foco_atual(), I.APELIDO, "no fim da lista ui_down passa ao apelido (o rodape e so o apelido, habilitado fora do top)")
	t.focar(I.LISTA)
	t.definir_deslocamento(0.0)
	t.tratar_evento(_acao("ui_up"))
	assert_eq(t.foco_atual(), I.ESC_HOJE, "no topo da lista ui_up passa o foco ao escopo")


func test_c1364_safe_area_curta_so_leva_linhas_inteiras_ate_o_rodape() -> void:
	var limite := _nova(_duplo(_lista(20), _meu(137)), 640.0, 480.0)
	await _abrir(limite)
	assert_eq(limite.linhas_inteiras_visiveis(), 5, "util 480: 5 linhas")
	assert_lte(limite.rect_area_lista().end.y - 4.0 + 8.0, limite.rect_rodape().position.y, "ultima linha + 8 px de folga ate o rodape")
	var abaixo := _nova(_duplo(_lista(20), _meu(137)), 640.0, 479.0)
	await _abrir(abaixo)
	assert_eq(abaixo.linhas_inteiras_visiveis(), 4, "util 479: 4 linhas")
	var minimo := _nova(_duplo(_lista(20), _meu(137)), 640.0, 100.0)
	await _abrir(minimo)
	assert_eq(minimo.linhas_inteiras_visiveis(), 1, "a lista tem ao menos 1 linha")


func test_rodape_com_conta_e_so_o_apelido_fora_do_top_sem_posicao_e_dentro_do_top() -> void:
	var fora := _nova(_duplo(_lista(20), _meu(137, 1240)))
	await _abrir(fora)
	assert_eq(fora.texto_rodape(), "Definir apelido", "fora do top: o rodape e so o apelido (a posicao vai para a lista)")
	assert_eq(fora.rotulo_rodape().text, "Definir apelido", "o rotulo do rodape nao traz a posicao")
	var sem := _nova(_duplo(_lista(20), _sem_posicao()))
	await _abrir(sem)
	assert_eq(sem.rotulo_rodape().text, "Definir apelido", "sem posicao: o rodape segue so o apelido")
	var dentro := _nova(_duplo(_lista(20), _meu(5, 4960)))
	await _abrir(dentro)
	assert_eq(dentro.rotulo_rodape().text, "Definir apelido", "dentro do top: o rodape nao traz a posicao (a linha em foco mostra)")
	var vazio := _nova(_duplo(_lista(0), null))
	await _abrir(vazio)
	assert_eq(vazio.rotulo_rodape().text, "Definir apelido", "sem lista: rodape e o apelido")


func test_rodape_no_diario_enviado_junta_apelido_e_proximo_envio_dentro_de_344_px() -> void:
	assert_true(UiHelpers.FONTE.has_char(0xB7), "a Jersey tem o separador · no rodape")
	# C1875: pior caso do texto do proximo envio (faltando 23h59), relogio injetado
	_agora = MEIA_NOITE_UTC - 1439 * 60
	for meu: ChumGamesClient.Result in [_meu(137, 1240), _meu(99999, 1240), _sem_posicao(), _meu(5, 4960)]:
		var t := _nova(_duplo(_lista(20), meu), 640.0, 0.0, true)
		await _abrir(t, "diario")
		var texto := t.rotulo_rodape().text
		var largura := UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
		assert_true(texto.contains("Próximo envio: "), "o rodape tem o proximo envio: %s" % texto)
		assert_lte(largura, 344.0, "o rodape '%s' cabe em 344 px sem corte (%s)" % [texto, str(largura)])
	var fora := _nova(_duplo(_lista(20), _meu(137, 1240)), 640.0, 0.0, true)
	await _abrir(fora, "diario")
	var proximo := "Próximo envio: 23h59"
	var junto := "Definir apelido · " + proximo
	assert_eq(fora.texto_rodape(), junto if fora._cabe_no_rodape(junto) else proximo, "C1875: no pior caso o rodape e apelido + proximo envio se couber, senao so o proximo envio: %s" % fora.texto_rodape())
	fora.definir_apelido("WWWWWWWWWWWW")
	assert_eq(fora.texto_rodape(), proximo, "C1875: com o apelido mais largo o rodape cai para so o proximo envio")


# f847 T5.corr1: fora do top a posicao e a ultima linha da lista (`#N Você <pontos>`, em foco), nunca o rodape
func _confere_linha_extra_dentro_da_area(altura: float) -> void:
	var t := _nova(_duplo(_lista(20), _meu(137, 1240)), altura)
	await _abrir(t)
	assert_eq(t.total_linhas(), 21, "top cheio (20) + a linha extra (%d)" % int(altura))
	assert_eq(t.textos_linha(20), ["", "#137 Você", "1.240"] as Array[String], "a linha extra e `#N Você <pontos>` (%d)" % int(altura))
	assert_eq(t.estado_linha(20), "foco", "a linha extra tem o mesmo estilo da linha em foco (%d)" % int(altura))
	assert_eq(t.linhas_em_foco(), 1, "so a linha extra em foco fora do top (%d)" % int(altura))
	t.definir_deslocamento(9999.0)
	assert_eq(t.deslocamento(), t.deslocamento_maximo(), "rolou ate o fim (%d)" % int(altura))
	var linha := t.painel_da_linha(20).get_global_rect()
	assert_true(t.rect_area_lista().encloses(linha), "a linha extra fica dentro da area visivel %s: %s (%d)" % [str(t.rect_area_lista()), str(linha), int(altura)])
	assert_lte(linha.end.y, t.rect_rodape().position.y, "a linha extra nao sobrepoe o rodape (%d)" % int(altura))
	assert_false(linha.intersects(t.rect_rodape()), "a linha extra nao cruza o rodape (%d)" % int(altura))


func test_t5_corr1_linha_extra_do_jogador_fora_do_top_cabe_na_area_em_640() -> void:
	await _confere_linha_extra_dentro_da_area(640.0)


func test_t5_corr1_linha_extra_do_jogador_fora_do_top_cabe_na_area_em_800() -> void:
	await _confere_linha_extra_dentro_da_area(800.0)


func test_t5_corr1_sem_conta_real_ou_sem_posicao_nao_ha_linha_extra() -> void:
	var anonimo := _nova(_duplo(_lista(20), _meu(137, 1240)))
	anonimo.configurar_conta(false)
	await _abrir(anonimo)
	assert_eq(anonimo.estado_atual(), E.LISTA, "a lista abre sem conta real")
	assert_eq(anonimo.total_linhas(), 20, "sem conta real: so as 20 linhas do top")
	assert_eq(anonimo.linhas_em_foco(), 0, "sem conta real nenhuma linha em foco")
	var sem := _nova(_duplo(_lista(20), _sem_posicao()))
	await _abrir(sem)
	assert_eq(sem.total_linhas(), 20, "sem posicao (sem score no periodo): sem linha extra")
	var dentro := _nova(_duplo(_lista(20), _meu(5, 4960)))
	await _abrir(dentro)
	assert_eq(dentro.total_linhas(), 20, "dentro do top: nada muda, sem linha extra")


# ---- f752 T5: layout do yaml (C1713 a C1717) ----

func test_c1713_linha_44_passo_48_8_linhas_em_192_ate_572() -> void:
	assert_eq(RankingLista.LINHA_ALTURA, 44.0, "C1713: LINHA_ALTURA = 44 (yaml linha 344x44)")
	assert_eq(RankingLista.LINHA_PASSO, 48.0, "C1713: passo = 48 (yaml: y=192, 240, 288...)")
	var t := _nova(_duplo(_lista(12), _meu(137)))
	await _abrir(t)
	assert_eq(t.linhas_inteiras_visiveis(), 8, "C1713: 8 linhas visiveis")
	for i in 8:
		var r := t.painel_da_linha(i).get_global_rect()
		assert_eq(r, Rect2(8, 192 + 48 * i, 344, 44), "C1713: linha %d em x=8 y=192+48*i 344x44" % i)
	assert_eq(t.painel_da_linha(7).get_global_rect().end.y, 572.0, "C1713: a 8a linha termina em y=572")


func test_c1714_colunas_posicao_nome_e_pontos_dentro_da_linha() -> void:
	var t := _nova(_duplo(_lista(5), _meu(137)))
	await _abrir(t)
	var rotulos := t.rotulos_da_linha(0)
	var posicao := rotulos[0].get_global_rect()
	var nome := rotulos[1].get_global_rect()
	var pontos := rotulos[2].get_global_rect()
	assert_eq(posicao.position.x, 24.0, "C1714: posicao em x=24")
	assert_eq(posicao.size.x, 32.0, "C1714: posicao com w=32")
	assert_eq(posicao.size.y, 44.0, "C1714: posicao com h=44")
	assert_eq(nome.position.x, 64.0, "C1714: nome em x=64")
	assert_eq(nome.size.x, 160.0, "C1714: nome com w=160")
	assert_eq(nome.size.y, 44.0, "C1714: nome com h=44")
	assert_eq(pontos.position.x, 224.0, "C1714: pontos em x=224")
	assert_eq(pontos.size.x, 112.0, "C1714: pontos com w=112")
	assert_eq(pontos.size.y, 44.0, "C1714: pontos com h=44")
	assert_eq(rotulos[0].horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "C1714: posicao alinhada a esquerda (placa_esq)")
	assert_eq(rotulos[1].horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "C1714: nome alinhado a esquerda (placa_esq)")
	assert_eq(rotulos[2].horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT, "C1714: pontos alinhados a direita (placa)")
	assert_eq(rotulos[0].label_settings.font_color, UiHelpers.cor_rotulo("placa_esq", false), "C1714: posicao com a cor do estilo placa_esq do kit")
	assert_eq(rotulos[2].label_settings.font_color, UiHelpers.cor_rotulo("placa", false), "C1714: pontos com a cor do estilo placa do kit")
	assert_eq(t.textos_linha(0), ["1", "Jog1", "5.000"] as Array[String], "C1714: posicao sem '#', nome e pontos com milhar")


func test_c1715_so_a_linha_do_jogador_fica_em_foco_e_sem_linha_nenhuma() -> void:
	var foco_textura: Texture2D = UiHelpers.estilo_linha("foco").texture
	var normal_textura: Texture2D = UiHelpers.estilo_linha("normal").texture
	var meio := _nova(_duplo(_lista(12), _meu(6, 4950)))
	await _abrir(meio)
	assert_eq(meio.linhas_em_foco(), 1, "C1715: exatamente 1 linha em foco")
	assert_eq(meio.estado_linha(5), "foco", "C1715: a linha em foco e a do jogador (6a)")
	assert_eq(meio.textos_linha(5)[1], "Você", "C1715: a linha em foco mostra o jogador")
	assert_eq(meio.painel_da_linha(5).get_theme_stylebox("panel").get("texture"), foco_textura, "C1715: a 6a usa a textura foco do kit")
	assert_eq(meio.painel_da_linha(4).get_theme_stylebox("panel").get("texture"), normal_textura, "C1715: a 5a usa a textura normal do kit")
	var fora := _nova(_duplo(_lista(12), _meu(137)))
	await _abrir(fora)
	assert_eq(fora.linhas_em_foco(), 1, "C1715: jogador fora do top: so a linha extra do fim fica em foco")
	assert_eq(fora.estado_linha(12), "foco", "C1715: a linha em foco fora do top e a extra (13a)")
	fora.configurar_conta(false)
	fora.abrir("classico", "all")
	await wait_process_frames(140)
	assert_eq(fora.linhas_em_foco(), 0, "C1715: sem conta real fora do top: nenhuma linha em foco")
	var anonimo := _nova(_duplo(_lista(12), _sem_posicao()))
	await _abrir(anonimo)
	assert_eq(anonimo.linhas_em_foco(), 0, "C1715: anonimo: nenhuma linha em foco")
	var zen := _nova(_duplo(_lista(12), _meu(3)))
	await _abrir(zen, "zen")
	assert_eq(zen.total_linhas(), 0, "C1715: Zen nao monta lista")
	assert_eq(zen.linhas_em_foco(), 0, "C1715: Zen: nenhuma linha em foco")
	var curta := _nova(_duplo(_lista(3), _meu(2, 4990)))
	await _abrir(curta)
	assert_eq(curta.total_linhas(), 3, "C1715: 3 entradas = 3 linhas, sem linhas vazias")
	assert_eq(curta.linhas_em_foco(), 1, "C1715: 3 linhas: o foco nao se repete")
	assert_eq(curta.estado_linha(1), "foco", "C1715: a 2a linha e a do jogador")


# Corte pelo meio na lista: as linhas dos outros jogadores guardam o fim do apelido; a do jogador segue `Você`.
func test_linhas_da_lista_cortam_o_apelido_pelo_meio_e_guardam_o_fim() -> void:
	var nomes := ["GeckoCampeao1", "GeckoCampeao2", "JogaAAAAAAAAAAAAAAAAinal"]
	var itens: Array = []
	for i in nomes.size():
		itens.append({"rank": i + 1, "nickname": nomes[i], "score": 100 - i, "updatedAt": "2026-12-01"})
	var lista := ChumGamesClient.Result.new()
	lista.ok = true
	lista.data = {"items": itens}
	var t := _nova(_duplo(lista, _meu(3, 98)))
	await _abrir(t)
	assert_eq(t.linhas_em_foco(), 1, "uma linha em foco")
	assert_eq(t.textos_linha(2)[1], "Você", "a linha em foco segue mostrando Você")
	assert_eq(t.textos_linha(0)[1], "Geck...eao1", "a linha 1 corta pelo meio e guarda o fim")
	assert_eq(t.textos_linha(1)[1], "Geck...eao2", "a linha 2 corta pelo meio e guarda o fim")
	assert_ne(t.textos_linha(0)[1], t.textos_linha(1)[1], "o par do defeito aparece diferente na lista")
	var rotulo: Label = t.rotulos_da_linha(0)[1]
	assert_lte(UiHelpers.FONTE.get_string_size(rotulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x, 140.0, "a linha cabe nos 140 px")


func test_c1716_rodape_em_base_44_sem_colidir_com_a_ultima_linha_nem_as_marcas() -> void:
	var t := _nova(_duplo(_lista(12), _meu(137)), 640.0, 0.0, true)
	await _abrir(t, "diario")
	assert_eq(t.rect_rodape(), Rect2(8, 596, 344, 28), "C1716: rodape 344x28 em y=596 (640)")
	assert_eq(t.rotulo_rodape().position, Vector2(8, 596), "C1716: o rotulo do rodape esta no retangulo")
	assert_false(t.rect_rodape().intersects(t.painel_da_linha(7).get_global_rect()), "C1716: o rodape nao encosta na 8a linha (572)")
	assert_false(t.rect_rodape().intersects(t.rect_marca()), "C1716: o rodape nao encosta na marca de pagina")
	assert_eq(t.rect_marca().size, Vector2(16, 8), "C1716: marca de pagina 16x8 mantida")
	assert_false(t.rect_marca().intersects(t.painel_da_linha(0).get_global_rect()), "C1716: a marca nao encosta na 1a linha")
	var alta := _nova(_duplo(_lista(12), _meu(137)), 800.0, 0.0, true)
	await _abrir(alta, "diario")
	assert_eq(alta.rect_rodape(), Rect2(8, 756, 344, 28), "C1716: rodape em y=756 (800), ancorado a base")
	assert_eq(alta.rect_area_lista(), Rect2(8, 192, 344, 384), "C1716: em 800 o bloco segue ancorado ao topo")
	var marca_centro := t.rect_marca().get_center()
	var escopo_antes := t.escopo_atual()
	t.tratar_evento(_toque(true, marca_centro))
	t.tratar_evento(_toque(false, marca_centro))
	assert_eq(t.escopo_atual(), escopo_antes, "C1716: a marca nao e alvo de toque")


func test_c1717_mais_de_8_entradas_rolam_na_area_e_mensagens_ficam_dentro_dela() -> void:
	var t := _nova(_duplo(_lista(12), _meu(5)))
	await _abrir(t)
	assert_eq(t.rect_area_lista(), Rect2(8, 192, 344, 384), "C1717: area = 8 x 48 (384)")
	assert_eq(t.total_linhas(), 12, "C1717: as 12 entradas existem")
	assert_eq(t.deslocamento_maximo(), 192.0, "C1717: 12*48 - 384 = 192 de rolagem")
	var recorte := t._lista._conteudo.get_parent() as Control
	assert_true(recorte.clip_contents, "C1717: o recorte esconde a linha fora da area")
	assert_eq(recorte.size.y, 384.0, "C1717: o recorte tem a altura da area (sem linha parcial)")
	var casos: Array = [
		[_duplo(_falha("OFFLINE"), null), "classico", "offline"],
		[_duplo(_falha("SERVER_ERROR"), null), "classico", "erro"],
		[_duplo(_lista(0), null), "classico", "vazio"],
		[_duplo(_lista(3), null), "zen", "Zen"],
	]
	for c: Array in casos:
		var u := _nova(c[0] as Duplo)
		await _abrir(u, c[1] as String)
		assert_ne(u.texto_mensagem_1(), "", "C1717: %s tem mensagem" % c[2])
		assert_true(u.rect_lista().encloses(u._msg_1.get_rect()), "C1717: a mensagem 1 (%s) fica dentro da area" % c[2])
		assert_true(u.rect_lista().encloses(u._msg_2.get_rect()), "C1717: a mensagem 2 (%s) fica dentro da area" % c[2])
		if u.item_habilitado(I.TENTAR):
			assert_true(u.rect_lista().encloses(u.rect_item(I.TENTAR)), "C1717: Tentar de novo (%s) fica dentro da area" % c[2])
	var carregando := _nova(_duplo(_lista(12), _meu(1)))
	carregando.abrir("classico", "all")
	assert_true(carregando.rect_lista().encloses(carregando._msg_1.get_rect()), "C1717: Carregando fica dentro da area")
