extends GutTest

# Subtela Privacidade (PrivacidadeScreen): retangulos da 8.3, ordem de foco, estados disabled, apelido, fundo e pause.
# Ranking ligado e ambiente sao injetados por `configurar_ranking` (o autoload fica desligado sob GUT).
const PEQUENA := Vector2(360.0, 640.0)
const URL_DEV := "https://chumgames-dev.web.app/privacidade"
const URL_PROD := "https://chumgames-prod.web.app/privacidade"

var _voltou: int = 0
var _apelido_pedidos: int = 0
var _apagar_pedidos: int = 0
var _abertas: Array[String] = []


func before_each() -> void:
	_voltou = 0
	_apelido_pedidos = 0
	_apagar_pedidos = 0
	_abertas.clear()


func _abridor(url: String) -> void:
	_abertas.append(url)


func _nova(ligado: bool = false, ambiente: String = "", tamanho: Vector2 = PEQUENA, safe: Rect2 = Rect2()) -> PrivacidadeScreen:
	var p := PrivacidadeScreen.new()
	add_child_autofree(p)
	var area := safe if safe.size != Vector2.ZERO else Rect2(Vector2.ZERO, tamanho)
	p.aplicar_layout(tamanho, area)
	p.voltar.connect(func() -> void: _voltou += 1)
	p.apelido_pedido.connect(func() -> void: _apelido_pedidos += 1)
	p.apagar_pedido.connect(func() -> void: _apagar_pedidos += 1)
	p.abridor = _abridor
	p.configurar_ranking(ligado, ambiente)
	p.abrir()
	return p


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _toque(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = index
	return e


func _tocar(p: PrivacidadeScreen, pos: Vector2) -> void:
	p.tratar_evento(_toque(pos, true))
	p.tratar_evento(_toque(pos, false))


# Foco depois de cada ui_down, a partir do foco inicial.
func _ordem(p: PrivacidadeScreen, passos: int) -> Array[int]:
	var ordem: Array[int] = [p.foco_atual()]
	for _i in passos:
		p.tratar_evento(_acao("ui_down"))
		ordem.append(p.foco_atual())
	return ordem


# Origem das coordenadas (C1690): `esteira-sprites/jogos/gecko-jump/telas/privacidade.yaml`, `ancora: meio` em 360x640 (centro
# y = 320): placa y=-246 -> 74; titulo -230 -> 90; apelido (texto) -166 -> 154; Definir apelido -130 -> 190; Ver politica -70
# -> 250; aviso 10 -> 330; Apagar 70 -> 390; Voltar `cta` 150 -> 470. `x: centro` de 288 = 36; placa de 328 = x 16.
func test_c1690_placa_328x492_botoes_288x52_x36_voltar_cta_288x72_e_aviso_de_2_linhas_sem_corte() -> void:
	var p := _nova()
	assert_eq(p.rect_painel(), Rect2(16, 74, 328, 492), "C1690: placa 328x492 (yaml y=-246)")
	assert_eq(p.rect_titulo(), Rect2(16, 90, 328, 56), "C1690: titulo (yaml y=-230)")
	assert_eq(p.rect_apelido_texto(), Rect2(36, 154, 288, 28), "C1690: 'Apelido: <nome>' (yaml y=-166)")
	assert_eq(p.rect_apelido(), Rect2(36, 190, 288, 52), "C1690: Definir apelido 288x52 (yaml y=-130)")
	assert_eq(p.rect_politica(), Rect2(36, 250, 288, 52), "C1690: Ver politica 288x52 (yaml y=-70)")
	assert_eq(p.rect_aviso(), Rect2(36, 330, 288, 56), "C1690: aviso (yaml y=10)")
	assert_eq(p.rect_apagar(), Rect2(36, 390, 288, 52), "C1690: Apagar meus dados 288x52 (yaml y=70)")
	assert_eq(p.rect_voltar(), Rect2(36, 470, 288, 72), "C1690: Voltar cta 288x72 (yaml y=150)")
	var botoes: Array[Rect2] = [p.rect_apelido(), p.rect_politica(), p.rect_apagar(), p.rect_voltar()]
	for i in botoes.size() - 1:
		assert_false(botoes[i].intersects(botoes[i + 1]), "C1690: botoes %d e %d nao se sobrepoem" % [i, i + 1])
		assert_gte(botoes[i + 1].position.y - botoes[i].end.y, 8.0, "C1690: vao >= 8 entre os botoes %d e %d" % [i, i + 1])
	assert_eq(p.texto_aviso().split("\n").size(), 2, "C1690: aviso em 2 linhas")
	var aviso: Label = p._aviso
	assert_eq(aviso.get_line_count(), 2, "C1690: o rotulo do aviso quebra em exatamente 2 linhas")
	assert_eq(aviso.get_visible_line_count(), 2, "C1690: as 2 linhas do aviso ficam visiveis (sem corte)")
	assert_false(aviso.clip_text, "C1690: o aviso nao corta o texto")
	# Medido: o minimo do rotulo `placa_sec` com 2 linhas e 57 (o yaml diz 56): o no cresce 1 px para baixo, sem cortar
	# nada (discrepancia yaml x kit de 1 px, registrada no relatorio). Mais que isso e regressao.
	assert_eq(aviso.get_rect().position, p.rect_aviso().position, "C1690: o aviso comeca onde o yaml manda")
	assert_eq(aviso.get_rect().size.x, p.rect_aviso().size.x, "C1690: o aviso tem os 288 de largura do yaml")
	assert_lte(aviso.get_rect().size.y, p.rect_aviso().size.y + 1.0, "C1690: o aviso cresce no maximo 1 px alem dos 56 do yaml")
	assert_true(p.rect_painel().encloses(aviso.get_rect()), "C1690: o aviso cabe dentro da placa")
	assert_lte(aviso.get_minimum_size().x, p.rect_aviso().size.x, "C1690: a linha mais larga do aviso cabe nos 288 de largura")


# C1700 (Privacidade): placa e botoes dentro da safe area em 360x640 e 360x800 (com entalhe de 40 px), alvos >= 48.
func test_c1700_privacidade_dentro_da_safe_area_em_640_e_800_com_alvos_de_48() -> void:
	var casos: Array[Array] = [[Vector2(360, 640), Rect2(0, 0, 360, 640)], [Vector2(360, 800), Rect2(0, 40, 360, 740)]]
	for caso in casos:
		var safe: Rect2 = caso[1]
		var p := _nova(true, "dev", caso[0], safe)
		assert_true(safe.encloses(p.rect_painel()), "C1700: placa dentro da safe area %s" % str(safe))
		for r: Rect2 in [p.rect_titulo(), p.rect_apelido_texto(), p.rect_aviso()]:
			assert_true(p.rect_painel().encloses(r), "C1700: texto %s dentro da placa" % str(r))
		for r: Rect2 in [p.rect_apelido(), p.rect_politica(), p.rect_apagar(), p.rect_voltar()]:
			assert_true(p.rect_painel().encloses(r), "C1700: botao %s dentro da placa" % str(r))
			assert_gte(r.size.y, 48.0, "C1700: alvo de toque >= 48 de altura")
			assert_gte(r.size.x, 48.0, "C1700: alvo de toque >= 48 de largura")


# C1691: 'Apelido: <nome>' vive no texto `placa_esq` da placa (nao no botao); sem apelido mostra o vazio do baseline.
func test_c1691_apelido_nome_em_placa_esq_e_sem_apelido_mostra_o_texto_de_vazio_do_baseline() -> void:
	var p := _nova()
	var texto: Label = p._apelido_texto
	assert_eq(texto.text, "Definir apelido", "C1691: sem apelido definido mostra o vazio do baseline")
	assert_ne(texto.text, "", "C1691: o vazio nao e string vazia")
	assert_false(texto.text.contains("null"), "C1691: o vazio nao traz 'null'")
	assert_eq(texto.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "C1691: placa_esq alinha a esquerda")
	p.definir_apelido("Ana")
	assert_eq(texto.text, "Apelido: Ana", "C1691: 'Apelido: <nome>' no texto da placa")
	assert_eq(p._botao_rotulos[PrivacidadeScreen.Item.APELIDO].text.trim_prefix("> "), "Definir apelido", "C1691: o botao segue 'Definir apelido'")
	p.definir_apelido("")
	assert_eq(texto.text, "Definir apelido", "C1691: apelido apagado volta ao vazio do baseline")


func test_c1315_ranking_ligado_habilita_apelido_com_foco_inicial_e_desligado_deixa_disabled_fora_do_foco() -> void:
	var desligado := _nova(false, "dev")
	assert_false(desligado.item_habilitado(PrivacidadeScreen.Item.APELIDO), "C1315: ranking desligado: apelido disabled")
	var ordem_desligado: Array[int] = [
		PrivacidadeScreen.Item.VER_POLITICA, PrivacidadeScreen.Item.VOLTAR, PrivacidadeScreen.Item.VER_POLITICA,
	]
	assert_eq(_ordem(desligado, 2), ordem_desligado, "C1315: desligado: foco inicial em Ver politica e a ordem pula Apelido")
	var ligado := _nova(true, "dev")
	assert_true(ligado.item_habilitado(PrivacidadeScreen.Item.APELIDO), "C1315: ranking ligado: apelido habilitado (pele normal)")
	var ordem_ligado: Array[int] = [
		PrivacidadeScreen.Item.APELIDO, PrivacidadeScreen.Item.VER_POLITICA, PrivacidadeScreen.Item.APAGAR,
		PrivacidadeScreen.Item.VOLTAR, PrivacidadeScreen.Item.CONTA,
	]
	assert_eq(_ordem(ligado, 4), ordem_ligado, "C1315: ligado: Apelido, Ver politica, Apagar, Voltar, Conta (a ordem volta ao topo)")


func test_c1316_apelido_aciona_o_sinal_por_toque_e_ui_accept_e_desligado_nao() -> void:
	var desligada := _nova(false, "dev")
	_tocar(desligada, desligada.rect_apelido().get_center())
	assert_eq(_apelido_pedidos, 0, "C1316: ranking desligado nao emite por toque")
	var ligada := _nova(true, "dev")
	_tocar(ligada, ligada.rect_apelido().get_center())
	assert_eq(_apelido_pedidos, 1, "C1316: ranking ligado emite por toque")
	ligada.tratar_evento(_acao("ui_accept"))
	assert_eq(_apelido_pedidos, 2, "C1316: ui_accept com foco inicial no Apelido emite")


func test_c1316_entrada_suspensa_nao_consome_toque_nem_tecla() -> void:
	var p := _nova(true, "dev")
	p.entrada_suspensa = true
	assert_false(p.tratar_evento(_toque(Vector2(100, 300), true)), "C1316: suspensa nao consome toque (chega ao campo do dialogo)")
	assert_false(p.tratar_evento(_acao("pause")), "C1316: suspensa nao emite voltar por pause")
	assert_eq(_voltou, 0, "C1316: nenhum voltar com a entrada suspensa")
	p.entrada_suspensa = false
	assert_true(p.tratar_evento(_toque(Vector2(100, 300), true)), "C1316: voltando a tratar, consome o toque")


func test_c1264_ver_politica_dev_abre_a_url_da_p3_e_sem_url_fica_disabled_e_fora_do_foco() -> void:
	var dev := _nova(true, "dev")
	assert_true(dev.item_habilitado(PrivacidadeScreen.Item.VER_POLITICA), "C1264: dev habilita Ver politica")
	_tocar(dev, dev.rect_politica().get_center())
	assert_eq(_abertas, [URL_DEV] as Array[String], "C1264: toque em dev abre a URL da P3 uma vez")
	_abertas.clear()
	for amb in [""]:
		var p := _nova(true, amb)
		assert_false(p.item_habilitado(PrivacidadeScreen.Item.VER_POLITICA), "C1264: ambiente vazio deixa Ver politica disabled")
		var ordem: Array[int] = [PrivacidadeScreen.Item.APELIDO, PrivacidadeScreen.Item.APAGAR, PrivacidadeScreen.Item.VOLTAR]
		assert_eq(_ordem(p, 2), ordem, "C1264: sem URL fora da ordem de foco")
		_tocar(p, p.rect_politica().get_center())
		assert_eq(_abertas.size(), 0, "C1264: toque sem URL nao chama o abridor")


func test_ver_politica_com_ranking_ligado_em_prod_fica_habilitado_e_o_toque_abre_a_url_de_prod() -> void:
	var prod := _nova(true, "prod")
	assert_true(prod.item_habilitado(PrivacidadeScreen.Item.VER_POLITICA), "prod: Ver politica habilitado")
	_tocar(prod, prod.rect_politica().get_center())
	assert_eq(_abertas, [URL_PROD] as Array[String], "toque em prod abre a URL de prod uma vez")


func test_c1265_apagar_disabled_e_fora_do_foco_com_ranking_desligado_e_toque_nao_emite() -> void:
	var desligada := _nova(false, "dev")
	assert_false(desligada.item_habilitado(PrivacidadeScreen.Item.APAGAR), "C1265: Apagar disabled com ranking desligado")
	var ordem: Array[int] = [PrivacidadeScreen.Item.VER_POLITICA, PrivacidadeScreen.Item.VOLTAR, PrivacidadeScreen.Item.VER_POLITICA]
	assert_eq(_ordem(desligada, 2), ordem, "C1265: Apagar fora da ordem de foco")
	_tocar(desligada, desligada.rect_apagar().get_center())
	assert_eq(_apagar_pedidos, 0, "C1265: toque em Apagar disabled nao emite apagar_pedido")
	var ligada := _nova(true, "dev")
	_tocar(ligada, ligada.rect_apagar().get_center())
	assert_eq(_apagar_pedidos, 1, "C1265: ranking ligado: toque emite apagar_pedido")


func test_c1266_definir_apelido_ana_mostra_apelido_ana() -> void:
	var p := _nova()
	p.definir_apelido("Ana")
	assert_eq(p.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Ana", "C1266: Apelido: Ana")


func test_c1267_definir_apelido_com_11_ou_mais_caracteres_vira_7_primeiros_e_reticencias() -> void:
	var p := _nova()
	p.definir_apelido("Abcdefghijk")
	assert_eq(p.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Abcdefg...", "C1267: 11 caracteres -> 7 + ...")
	p.definir_apelido("Abcdefghij")
	assert_eq(p.texto_item(PrivacidadeScreen.Item.APELIDO), "Apelido: Abcdefghij", "C1267: 10 caracteres ficam inteiros")


func test_c1268_definir_apelido_vazio_volta_a_definir_apelido() -> void:
	var p := _nova()
	p.definir_apelido("Ana")
	p.definir_apelido("")
	assert_eq(p.texto_item(PrivacidadeScreen.Item.APELIDO), "Definir apelido", "C1268: vazio volta ao rotulo inicial")


func test_c1269_toque_no_fundo_nao_fecha_pause_emite_voltar_e_voltar_nunca_fica_disabled() -> void:
	var p := _nova(false, "")
	assert_true(p.tratar_evento(_toque(Vector2(5, 5), true)), "C1269: toque no fundo e consumido")
	assert_true(p.tratar_evento(_toque(Vector2(5, 5), false)), "C1269: soltar no fundo e consumido")
	assert_eq(_voltou, 0, "C1269: fundo nao emite voltar")
	assert_true(p.esta_aberta(), "C1269: fundo nao fecha a tela")
	assert_true(p.item_habilitado(PrivacidadeScreen.Item.VOLTAR), "C1269: Voltar habilitado com tudo desligado")
	assert_true(p.tratar_evento(_acao("pause")), "C1269: pause e consumida")
	assert_eq(_voltou, 1, "C1269: pause emite voltar")
	var dentro := p.rect_voltar().get_center()
	p.tratar_evento(_toque(dentro, true))
	assert_eq(_voltou, 1, "C1269: pressionar em Voltar ainda nao emite")
	p.tratar_evento(_toque(dentro, false))
	assert_eq(_voltou, 2, "C1269: soltar dentro de Voltar emite voltar")
	p.fechar()
	assert_false(p.tratar_evento(_acao("pause")), "C1269: fechada nao consome pause")


func test_aviso_tem_as_duas_linhas_e_camada_12() -> void:
	var p := _nova()
	assert_eq(p.texto_aviso(), "Só dados do ranking.\nSeu recorde fica aqui.", "aviso de 2 linhas")
	assert_eq(p.layer, 12, "camada 12")
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS, "roda com a arvore pausada")


# f847 T9.corr3 (09 linha 42): o titulo da subtela so acompanha o botao ("Conta e privacidade") se couber na placa com a fonte do
# titulo (`titulo_placa`); largura util = placa 328 menos as margens horizontais do painel. Se nao couber, o titulo fica "Privacidade".
func test_t9_corr3_titulo_acompanha_o_botao_so_se_o_rotulo_couber_na_placa() -> void:
	var p := _nova()
	var candidato := "Conta e privacidade"
	var titulo: Label = p._titulo
	var fonte: Font = titulo.label_settings.font if titulo.label_settings.font != null else titulo.get_theme_default_font()
	var tamanho: int = titulo.label_settings.font_size
	var util: float = PrivacidadeScreen.PLACA_LARGURA - UiHelpers.PAINEL_MARGENS_H.x - UiHelpers.PAINEL_MARGENS_H.y
	var largura_candidato: float = fonte.get_string_size(candidato, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	var largura_atual: float = fonte.get_string_size(titulo.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x
	gut.p("titulo: '%s' = %s px de %s px uteis; candidato '%s' = %s px (fonte %s)" % [titulo.text, largura_atual, util, candidato, largura_candidato, tamanho])
	assert_lte(largura_atual, util, "o titulo em uso cabe na placa")
	assert_eq(titulo.text == candidato, largura_candidato <= util, "o titulo vira '%s' so se couber (%s px de %s)" % [candidato, largura_candidato, util])
