extends GutTest

# Subtela Privacidade (PrivacidadeScreen): retangulos da 8.3, ordem de foco, estados disabled, apelido, fundo e pause.
# Ranking ligado e ambiente sao injetados por `configurar_ranking` (o autoload fica desligado sob GUT).
const PEQUENA := Vector2(360.0, 640.0)
const URL_DEV := "https://chumgames-dev.web.app/privacidade"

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


func test_c1262_retangulos_da_8_3_exatos_sem_sobreposicao_12_px_entre_eles_e_painel_106_534() -> void:
	var p := _nova()
	assert_eq(p.rect_titulo(), Rect2(32, 122, 296, 60), "C1262: titulo")
	assert_eq(p.rect_apelido(), Rect2(32, 194, 296, 52), "C1262: Apelido")
	assert_eq(p.rect_politica(), Rect2(32, 258, 296, 52), "C1262: Ver politica")
	assert_eq(p.rect_aviso(), Rect2(32, 322, 296, 68), "C1262: Aviso")
	assert_eq(p.rect_apagar(), Rect2(32, 402, 296, 52), "C1262: Apagar")
	assert_eq(p.rect_voltar(), Rect2(32, 466, 296, 52), "C1262: Voltar")
	var rects: Array[Rect2] = [p.rect_titulo(), p.rect_apelido(), p.rect_politica(), p.rect_aviso(), p.rect_apagar(), p.rect_voltar()]
	for i in rects.size() - 1:
		assert_false(rects[i].intersects(rects[i + 1]), "C1262: retangulos %d e %d nao se sobrepoem" % [i, i + 1])
		assert_eq(rects[i + 1].position.y - rects[i].end.y, 12.0, "C1262: 12 px entre %d e %d" % [i, i + 1])
	assert_eq(p.rect_painel().position.y, 106.0, "C1262: painel comeca em 106")
	assert_eq(p.rect_painel().end.y, 534.0, "C1262: painel termina em 534 (margens simetricas de 16)")
	var justa := _nova(false, "", Vector2(360.0, 430.0))
	for r in [justa.rect_titulo(), justa.rect_apelido(), justa.rect_voltar()]:
		assert_true(Rect2(0, 0, 360, 430).encloses(r), "C1262: cabe com U = 430 (%s)" % str(r))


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
		PrivacidadeScreen.Item.VOLTAR, PrivacidadeScreen.Item.APELIDO,
	]
	assert_eq(_ordem(ligado, 4), ordem_ligado, "C1315: ligado: Apelido, Ver politica, Apagar, Voltar, foco inicial Apelido")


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
	for amb in ["", "prod"]:
		var p := _nova(true, amb)
		assert_false(p.item_habilitado(PrivacidadeScreen.Item.VER_POLITICA), "C1264: ambiente vazio ou prod deixa Ver politica disabled")
		var ordem: Array[int] = [PrivacidadeScreen.Item.APELIDO, PrivacidadeScreen.Item.APAGAR, PrivacidadeScreen.Item.VOLTAR]
		assert_eq(_ordem(p, 2), ordem, "C1264: sem URL fora da ordem de foco")
		_tocar(p, p.rect_politica().get_center())
		assert_eq(_abertas.size(), 0, "C1264: toque sem URL nao chama o abridor")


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
	assert_eq(p.texto_aviso(), "So dados do ranking.\nSeu recorde fica aqui.", "aviso de 2 linhas")
	assert_eq(p.layer, 12, "camada 12")
	assert_eq(p.process_mode, Node.PROCESS_MODE_ALWAYS, "roda com a arvore pausada")
