extends GutTest

# Tela Modos (carrossel): geometria do handoff, troca por seta/arrasto, indicador, OK e consumo de toque.

var _tela: ModosScreen
var _modo_a: GameMode
var _modo_b: GameMode
var _fechados: Array = []
var _mudancas: Array = []


func before_each() -> void:
	_modo_a = GameModes.classico()
	_modo_b = GameMode.new(&"b", "B", "Modo B", "Descricao do modo B.", ClassicoRule.new())
	_fechados = []
	_mudancas = []
	_tela = ModosScreen.new()
	add_child_autofree(_tela)
	_tela.fechado.connect(func(m: GameMode) -> void: _fechados.append(m.id))
	_tela.modo_mudou.connect(func(m: GameMode) -> void: _mudancas.append(m.id))


func after_each() -> void:
	Global.set_iniciado(false)


func _abrir(lista: Array[GameMode], altura: float = 640.0) -> void:
	_tela.aplicar_layout(Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
	assert_true(_tela.abrir(lista[0], lista), "abrir devolve true com o jogo nao iniciado")


func _toque(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	var ev := InputEventScreenTouch.new()
	ev.index = dedo
	ev.pressed = pressionado
	ev.position = pos
	return _tela.tratar_evento(ev)


func _arrasto(dedo: int, pos: Vector2) -> bool:
	var ev := InputEventScreenDrag.new()
	ev.index = dedo
	ev.position = pos
	return _tela.tratar_evento(ev)


func _tocar(pos: Vector2) -> void:
	_toque(0, true, pos)
	_toque(0, false, pos)


func _arrastar_de(inicio: Vector2, dx: float) -> void:
	_toque(0, true, inicio)
	_arrasto(0, inicio + Vector2(dx, 0.0))
	_toque(0, false, inicio + Vector2(dx, 0.0))


func _centro(r: Rect2) -> Vector2:
	return r.get_center()


# Altura de uma linha da descricao medida no proprio Label (fonte real da tela, Jersey 15 a 27 px, sem espacamento extra).
func _altura_linha() -> float:
	return _tela.rotulo_descricao().get_line_height()


func test_geometria_em_360x640_e_360x800() -> void:
	# O painel do kit (conteudo + margens 16/18) fica centrado na altura util; y0 (topo do titulo) em grade inteira.
	for altura: float in [640.0, 800.0]:
		_tela.aplicar_layout(Vector2(360.0, altura), Rect2(0.0, 0.0, 360.0, altura))
		var y0 := _tela.rect_titulo().position.y
		var desc_h := float(ModosScreen.LINHAS_DESC_MAX) * _altura_linha()
		assert_eq(y0, roundf(y0), "y0 na grade inteira em %s" % altura)
		assert_almost_eq(_tela.rect_painel().get_center().y, altura / 2.0, 1.0, "painel centrado em %s" % altura)
		assert_eq(_tela.rect_titulo(), Rect2(0.0, y0, 360.0, 60.0), "titulo em %s" % altura)
		assert_eq(_tela.rect_imagem(), Rect2(116.0, y0 + 64.0, 128.0, 128.0), "imagem 128x128 em %s" % altura)
		assert_eq(_tela.rect_seta_esq(), Rect2(24.0, y0 + 104.0, 48.0, 48.0), "seta esq 48x48 em %s" % altura)
		assert_eq(_tela.rect_seta_dir(), Rect2(288.0, y0 + 104.0, 48.0, 48.0), "seta dir 48x48 em %s" % altura)
		assert_eq(_tela.rect_nome(), Rect2(0.0, y0 + 200.0, 360.0, 34.0), "nome em %s" % altura)
		assert_eq(_tela.rect_descricao(), Rect2(24.0, y0 + 238.0, 312.0, desc_h), "descricao com o teto de 4 linhas em %s" % altura)
		assert_eq(_tela.rect_ok().size, Vector2(224.0, 56.0), "OK 224x56 em %s" % altura)
		assert_eq(_tela.rect_ok().position.x, 68.0, "OK centrado na largura em %s" % altura)
		assert_eq(_tela.rect_painel(), UiHelpers.rect_painel(Rect2(24.0, y0, 312.0, ModosScreen.altura_conteudo())), "painel do kit em %s" % altura)


# C832: o painel da ModosScreen (conteudo + margens do kit) cabe em 640 e na safe area
func test_c832_painel_cabe_em_640_e_na_safe_area() -> void:
	var tela := Rect2(0.0, 0.0, 360.0, 640.0)
	_tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	for r in [_tela.rect_painel(), _tela.rect_titulo(), _tela.rect_imagem(), _tela.rect_seta_esq(), _tela.rect_seta_dir(), _tela.rect_nome(), _tela.rect_descricao(), _tela.rect_ok()]:
		assert_true(tela.encloses(r), "C832: retangulo %s dentro de 360x640" % str(r))
	var safe := Rect2(0.0, 40.0, 360.0, 588.0)
	_tela.aplicar_layout(Vector2(360.0, 640.0), safe)
	for r in [_tela.rect_painel(), _tela.rect_titulo(), _tela.rect_imagem(), _tela.rect_seta_esq(), _tela.rect_seta_dir(), _tela.rect_nome(), _tela.rect_descricao(), _tela.rect_ok()]:
		assert_true(safe.encloses(r), "C832: retangulo %s dentro da safe area" % str(r))
	assert_eq(_tela.rect_ok().end.y - _tela.rect_titulo().position.y, ModosScreen.altura_conteudo(), "C832: conteudo do titulo ao fim do OK")


func test_arrasto_limiar_32px_e_faixa() -> void:
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	var faixa := _tela.rect_faixa_arrasto()
	var y0 := _tela.rect_titulo().position.y
	var fim_desc := _tela.rect_descricao().end.y
	assert_eq(faixa, Rect2(72.0, y0 + 64.0, 216.0, fim_desc - (y0 + 64.0)), "faixa entre as setas, da imagem ao fim da descricao")
	var inicio := _centro(faixa)
	_arrastar_de(inicio, -31.0)
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "31 px nao troca")
	_arrastar_de(inicio, -32.0)
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "32 px troca")
	_arrastar_de(inicio, 32.0)
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "32 px para o outro lado volta")
	# iniciado fora da faixa (acima, y 83 relativo) nao troca
	var fora := Vector2(inicio.x, faixa.position.y - 1.0)
	_arrastar_de(fora, -80.0)
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "iniciado fora da faixa nao troca")
	# borda interna da faixa troca
	_arrastar_de(Vector2(faixa.position.x, faixa.position.y), -32.0)
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "iniciado no canto da faixa troca")


func test_setas_ciclo_e_lista_de_um() -> void:
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	_tocar(_centro(_tela.rect_seta_dir()))
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "seta direita avanca")
	_tocar(_centro(_tela.rect_seta_dir()))
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "ciclo do ultimo volta ao primeiro")
	_tocar(_centro(_tela.rect_seta_esq()))
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "seta esquerda do primeiro vai ao ultimo")
	assert_eq(_mudancas.size(), 3, "cada troca emite modo_mudou")
	# 3 modos distinguem avancar de voltar (com 2 os dois caminhos dao no mesmo)
	var modo_c := GameMode.new(&"c", "C", "Modo C", "Descricao do modo C.", ClassicoRule.new())
	_abrir([_modo_a, _modo_b, modo_c] as Array[GameMode])
	_tocar(_centro(_tela.rect_seta_dir()))
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "3 modos: direita do 1o vai ao 2o")
	_tocar(_centro(_tela.rect_seta_esq()))
	_tocar(_centro(_tela.rect_seta_esq()))
	assert_eq(_tela.modo_exibido().id, modo_c.id, "3 modos: esquerda do 1o vai ao ultimo")
	# lista de 1: seta cicla para o mesmo e arrasto nao muda nada
	var sozinho: Array[GameMode] = [_modo_a]
	_mudancas.clear()
	_abrir(sozinho)
	_tocar(_centro(_tela.rect_seta_dir()))
	_tocar(_centro(_tela.rect_seta_esq()))
	_arrastar_de(_centro(_tela.rect_faixa_arrasto()), -80.0)
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "lista de 1 segue no mesmo modo")
	assert_eq(_mudancas.size(), 0, "lista de 1 nao emite modo_mudou")


func test_indicador_n_marcas_so_a_atual_16x8() -> void:
	var sozinho: Array[GameMode] = [_modo_a]
	_abrir(sozinho)
	var marcas := _tela.rect_marcas()
	assert_eq(marcas.size(), 1, "N = 1 gera 1 marca")
	assert_eq(marcas[0].size, Vector2(16.0, 8.0), "a unica marca e a atual 16x8")
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	marcas = _tela.rect_marcas()
	assert_eq(marcas.size(), 2, "N = 2 gera 2 marcas")
	assert_eq(marcas[0].size, Vector2(16.0, 8.0), "a atual (1a) e 16x8")
	assert_eq(marcas[1].size, Vector2(8.0, 8.0), "a outra e 8x8")
	_tocar(_centro(_tela.rect_seta_dir()))
	marcas = _tela.rect_marcas()
	assert_eq(marcas[0].size, Vector2(8.0, 8.0), "depois da troca a 1a e 8x8")
	assert_eq(marcas[1].size, Vector2(16.0, 8.0), "depois da troca a 2a e 16x8")


func test_c714_indicador_com_modos_reais_5_marcas_em_release_e_6_com_teste_atual_16x8_no_zen() -> void:
	for incluir_teste: bool in [false, true]:
		var modos := GameModes.lista(incluir_teste)
		var indice_zen: int = modos.find(GameModes.zen())
		assert_eq(indice_zen, 3, "C714: o Zen e o 4o modo (teste=%s)" % incluir_teste)
		_tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
		assert_true(_tela.abrir(GameModes.zen(), modos), "abrir no Zen devolve true")
		var marcas := _tela.rect_marcas()
		assert_eq(marcas.size(), 6 if incluir_teste else 5, "C714: marcas = modos da lista (teste=%s)" % incluir_teste)
		for i in marcas.size():
			var esperado := Vector2(16.0, 8.0) if i == indice_zen else Vector2(8.0, 8.0)
			assert_eq(marcas[i].size, esperado, "C714: marca %d (teste=%s)" % [i, incluir_teste])
		_tela.fechar()


func test_ok_fecha_consome_toque_sem_texto_toque_e_recusa_com_jogo_iniciado() -> void:
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	_tocar(_centro(_tela.rect_seta_dir()))
	_tocar(_centro(_tela.rect_ok()))
	assert_eq(_fechados, [_modo_b.id], "OK emite fechado com o modo exibido")
	# toque fora dos controles e consumido e nao fecha nem troca
	_fechados.clear()
	assert_true(_toque(1, true, Vector2(2.0, 2.0)), "toque no fundo e consumido (pressionar)")
	assert_true(_toque(1, false, Vector2(2.0, 2.0)), "toque no fundo e consumido (soltar)")
	assert_eq(_fechados.size(), 0, "toque no fundo nao fecha")
	# texto da tela sem "toque"
	var textos: Array[String] = [ModosScreen.TEXTO_TITULO, ModosScreen.TEXTO_OK]
	for modo in [_modo_a, _modo_b]:
		textos.append(modo.nome)
		textos.append(modo.descricao)
	for texto in textos:
		assert_false(texto.to_lower().contains("toque"), "texto sem 'toque': %s" % texto)
	# fechada nao consome; jogo iniciado recusa abrir
	_tela.fechar()
	assert_false(_toque(2, true, Vector2(2.0, 2.0)), "fechada nao consome")
	Global.set_iniciado(true)
	assert_false(_tela.abrir(_modo_a, [_modo_a, _modo_b] as Array[GameMode]), "abrir com jogo iniciado e recusado")
	assert_false(_tela.esta_aberta(), "recusada continua fechada")


func test_input_nao_quebra_quando_ok_tira_a_tela_da_arvore() -> void:
	# f528: o OK recarrega a Stage e o no sai da arvore durante o _input; get_viewport() nao pode ser chamado depois.
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	var pai := _tela.get_parent()
	_tela.fechado.connect(func(_m: GameMode) -> void: pai.remove_child(_tela))
	var centro := _centro(_tela.rect_ok())
	var ev := InputEventScreenTouch.new()
	ev.index = 3
	ev.position = centro
	ev.pressed = true
	_tela._input(ev)
	ev.pressed = false
	_tela._input(ev)
	var fora_da_arvore := not _tela.is_inside_tree()
	pai.add_child(_tela)
	assert_true(fora_da_arvore, "OK tirou a tela da arvore durante o _input")
	assert_eq(_fechados, [_modo_a.id], "OK emitiu fechado")


func _tecla(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	return ev


func _abrir_no(modo: GameMode, altura: float, safe: Rect2) -> void:
	_tela.aplicar_layout(Vector2(360.0, altura), safe)
	assert_true(_tela.abrir(modo, GameModes.lista(true)), "abrir %s devolve true" % modo.id)


# C1165: a descricao inteira de todo modo (inclui o `teste`) cabe no rect_descricao sem clip_text e sem linha oculta, com a
# fonte Jersey 15 real; a altura nao e mais o DESC_ALTURA fixo de 68 px.
func test_c1165_descricao_inteira_de_todo_modo_cabe_sem_corte_e_sem_linha_oculta() -> void:
	var maior_linhas: int = 0
	for modo in GameModes.lista(true):
		_abrir_no(modo, 640.0, Rect2(0.0, 0.0, 360.0, 640.0))
		var rotulo := _tela.rotulo_descricao()
		var linhas := rotulo.get_line_count()
		maior_linhas = maxi(maior_linhas, linhas)
		assert_false(rotulo.clip_text, "C1165: %s sem clip_text" % modo.id)
		assert_gte(linhas, 1, "C1165: %s tem ao menos 1 linha" % modo.id)
		assert_lte(float(linhas) * rotulo.get_line_height(), _tela.rect_descricao().size.y, "C1165: descricao de %s (%d linhas) cabe no rect_descricao" % [modo.id, linhas])
		assert_eq(rotulo.get_visible_line_count(), linhas, "C1165: nenhuma linha oculta em %s" % modo.id)
		assert_true(_tela.rect_painel().encloses(_tela.rect_descricao()), "C1165: descricao de %s dentro do painel" % modo.id)
		_tela.fechar()
	assert_gt(float(maior_linhas) * _altura_linha(), 68.0, "C1165: fixture: o modo mais longo passa do 68 px fixo antigo")


# C1166: em 360x800 o painel e a descricao seguem dentro da safe area, centralizados e sem sobreposicao descricao/marcas/OK.
func test_c1166_painel_centralizado_dentro_da_safe_area_em_360x800_sem_sobreposicao() -> void:
	for safe in [Rect2(0.0, 0.0, 360.0, 800.0), Rect2(0.0, 40.0, 360.0, 748.0)]:
		_abrir_no(GameModes.lista(true)[0], 800.0, safe)
		for r in [_tela.rect_painel(), _tela.rect_descricao(), _tela.rect_ok()]:
			assert_true(safe.encloses(r), "C1166: %s dentro da safe area %s" % [str(r), str(safe)])
		assert_almost_eq(_tela.rect_painel().get_center().y, (safe.position.y + safe.end.y) / 2.0, 1.0, "C1166: bloco centralizado na safe area %s" % str(safe))
		for modo in GameModes.lista(true):
			_abrir_no(modo, 800.0, safe)
			var rotulo := _tela.rotulo_descricao()
			assert_lte(float(rotulo.get_line_count()) * rotulo.get_line_height(), _tela.rect_descricao().size.y, "C1166: descricao de %s cabe no rect_descricao em 360x800" % modo.id)
			assert_eq(rotulo.get_visible_line_count(), rotulo.get_line_count(), "C1166: nenhuma linha oculta em %s em 360x800" % modo.id)
		_abrir_no(GameModes.lista(true)[0], 800.0, safe)
		var marca := _tela.rect_marcas()[0]
		assert_lte(_tela.rect_descricao().end.y, marca.position.y, "C1166: descricao acima das marcas")
		assert_lte(marca.end.y, _tela.rect_ok().position.y, "C1166: marcas acima do OK")
		assert_lte(_tela.rect_nome().end.y, _tela.rect_descricao().position.y, "C1166: nome acima da descricao")
		_tela.fechar()


# C1167: teto de 4 linhas: nenhum modo passa dele e o OK/painel nao saem da safe area em 360x640 (o estouro seria
# G-EXCECAO, nunca copy encurtada).
func test_c1167_teto_de_4_linhas_nao_empurra_o_ok_para_fora_da_safe_area_em_360x640() -> void:
	assert_eq(ModosScreen.LINHAS_DESC_MAX, 4, "C1167: teto de 4 linhas")
	for safe in [Rect2(0.0, 0.0, 360.0, 640.0), Rect2(0.0, 40.0, 360.0, 588.0)]:
		for modo in GameModes.lista(true):
			_abrir_no(modo, 640.0, safe)
			assert_lte(_tela.rotulo_descricao().get_line_count(), ModosScreen.LINHAS_DESC_MAX, "C1167: %s dentro do teto de linhas" % modo.id)
			assert_true(safe.encloses(_tela.rect_ok()), "C1167: OK de %s dentro da safe area %s" % [modo.id, str(safe)])
			assert_true(safe.encloses(_tela.rect_painel()), "C1167: painel de %s dentro da safe area %s" % [modo.id, str(safe)])
			_tela.fechar()
		# modo com descricao que passaria de 4 linhas: o OK nao anda, o rotulo nao passa do teto e nada invade as marcas
		var longo := GameMode.new(&"longo", "Longo", "Longo", "Uma descricao muito comprida que ocupa bem mais do que quatro linhas de texto na fonte real da tela de modos, com palavras para quebrar varias vezes em seguida.", ClassicoRule.new())
		var curto := GameModes.lista(true)[0]
		_abrir_no(curto, 640.0, safe)
		var ok_curto := _tela.rect_ok()
		_tela.fechar()
		_tela.aplicar_layout(Vector2(360.0, 640.0), safe)
		assert_true(_tela.abrir(longo, [longo] as Array[GameMode]), "C1167: abre o modo de descricao longa")
		var rotulo := _tela.rotulo_descricao()
		assert_gt(rotulo.get_line_count(), ModosScreen.LINHAS_DESC_MAX, "C1167: fixture passa do teto de linhas")
		assert_lte(rotulo.get_visible_line_count(), ModosScreen.LINHAS_DESC_MAX, "C1167: linhas visiveis limitadas ao teto")
		assert_eq(_tela.rect_ok(), ok_curto, "C1167: descricao longa nao empurra o OK")
		assert_true(safe.encloses(_tela.rect_ok()), "C1167: OK da descricao longa dentro da safe area %s" % str(safe))
		assert_lte(float(rotulo.get_visible_line_count()) * rotulo.get_line_height(), _tela.rect_descricao().size.y, "C1167: texto visivel cabe no rect_descricao (nao invade marcas nem OK)")
		_tela.fechar()


# C1169: nenhum StyleBoxFlat nem _estilo_imagem: painel, slot, OK e setas usam StyleBoxTexture do kit.
func test_c1169_painel_botoes_e_setas_usam_stylebox_texture_do_kit_sem_flat_verde() -> void:
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	var uikit: UiKit = UiHelpers.kit()
	var kit: Dictionary = {
		"painel": [_tela._painel, uikit.textura_peca("placa")],
		"imagem": [_tela._imagem, uikit.textura_peca("botao", "desligado")],
		"seta_esq": [_tela._seta_esq, uikit.textura_peca("botao", "normal")],
		"seta_dir": [_tela._seta_dir, uikit.textura_peca("botao", "normal")],
		"ok": [_tela._ok, uikit.textura_peca("botao", "normal")],
	}
	for nome in kit:
		var estilo := (kit[nome][0] as Panel).get_theme_stylebox("panel")
		assert_false(estilo is StyleBoxFlat, "C1169: %s sem StyleBoxFlat" % nome)
		assert_true(estilo is StyleBoxTexture, "C1169: %s usa StyleBoxTexture do kit" % nome)
		if estilo is StyleBoxTexture:
			assert_eq((estilo as StyleBoxTexture).texture, kit[nome][1], "C1169: %s com a textura do kit" % nome)
	_toque(0, true, _centro(_tela.rect_ok()))
	assert_eq((_tela._ok.get_theme_stylebox("panel") as StyleBoxTexture).texture, uikit.textura_peca("botao", "apertado"), "C1169: OK pressionado usa a pele apertado do kit")
	_toque(0, false, Vector2(2.0, 2.0))
	_toque(0, true, _centro(_tela.rect_seta_dir()))
	assert_eq((_tela._seta_dir.get_theme_stylebox("panel") as StyleBoxTexture).texture, uikit.textura_peca("botao", "apertado"), "C1169: seta pressionada usa a pele apertado do kit")
	_toque(0, false, Vector2(2.0, 2.0))
	var fonte := FileAccess.get_file_as_string("res://scenes/ModosScreen.gd")
	for proibido in ["StyleBoxFlat", "_estilo_imagem", "estilo_opcoes", "COR_BOTAO"]:
		assert_false(fonte.contains(proibido), "C1169: ModosScreen.gd sem %s" % proibido)


# C1170: arrasto >= 32 px na faixa troca no sentido certo (3 modos distinguem avancar de voltar), < 32 nao troca, toque
# fora de seta/OK e consumido, e as teclas ui_left/ui_right trocam enquanto ui_accept e pause confirmam.
func test_c1170_arrasto_sentido_teclas_e_consumo_de_toque_mantidos() -> void:
	var modo_c := GameMode.new(&"c", "C", "Modo C", "Descricao do modo C.", ClassicoRule.new())
	_abrir([_modo_a, _modo_b, modo_c] as Array[GameMode])
	var inicio := _centro(_tela.rect_faixa_arrasto())
	_arrastar_de(inicio, -32.0)
	assert_eq(_tela.modo_exibido().id, _modo_b.id, "C1170: arrasto de 32 px para a esquerda avanca")
	_arrastar_de(inicio, 32.0)
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "C1170: arrasto de 32 px para a direita volta")
	_arrastar_de(inicio, 32.0)
	assert_eq(_tela.modo_exibido().id, modo_c.id, "C1170: arrasto para a direita no 1o vai ao ultimo")
	_arrastar_de(inicio, -31.0)
	assert_eq(_tela.modo_exibido().id, modo_c.id, "C1170: arrasto de 31 px nao troca")
	assert_true(_toque(1, true, Vector2(2.0, 2.0)), "C1170: toque fora de seta/OK e consumido (pressionar)")
	assert_true(_toque(1, false, Vector2(2.0, 2.0)), "C1170: toque fora de seta/OK e consumido (soltar)")
	assert_eq(_tela.modo_exibido().id, modo_c.id, "C1170: toque no fundo nao troca")
	assert_true(_tela.tratar_evento(_tecla(KEY_RIGHT)), "C1170: ui_right e tratada")
	assert_eq(_tela.modo_exibido().id, _modo_a.id, "C1170: ui_right do ultimo cicla ao primeiro")
	assert_true(_tela.tratar_evento(_tecla(KEY_LEFT)), "C1170: ui_left e tratada")
	assert_eq(_tela.modo_exibido().id, modo_c.id, "C1170: ui_left do primeiro vai ao ultimo")
	assert_true(_tela.tratar_evento(_tecla(KEY_ENTER)), "C1170: ui_accept e tratada")
	assert_eq(_fechados, [modo_c.id], "C1170: ui_accept confirma o modo exibido")
	var pausa: InputEventKey = null
	for ev in InputMap.action_get_events("pause"):
		if ev is InputEventKey:
			pausa = (ev as InputEventKey).duplicate() as InputEventKey
			break
	assert_not_null(pausa, "C1170: a acao pause tem uma tecla")
	if pausa != null:
		pausa.pressed = true
		assert_true(_tela.tratar_evento(pausa), "C1170: pause e tratada")
		assert_eq(_fechados, [modo_c.id, modo_c.id], "C1170: pause confirma o modo exibido")


# C1172: o OK confirma e a tela sai da arvore; um ui_accept tardio entregue depois da saida nao erra (get_viewport() nulo).
func test_c1172_evento_tardio_depois_da_saida_da_arvore_nao_erra() -> void:
	_abrir([_modo_a, _modo_b] as Array[GameMode])
	var pai := _tela.get_parent()
	_tela.fechado.connect(func(_m: GameMode) -> void:
		if _tela.is_inside_tree():
			pai.remove_child(_tela)
	)
	var ev := InputEventScreenTouch.new()
	ev.index = 4
	ev.position = _centro(_tela.rect_ok())
	ev.pressed = true
	_tela._input(ev)
	ev.pressed = false
	_tela._input(ev)
	assert_false(_tela.is_inside_tree(), "C1172: o OK tirou a tela da arvore")
	assert_eq(_fechados, [_modo_a.id], "C1172: o OK confirmou o modo")
	_tela._input(_tecla(KEY_ENTER))
	assert_eq(_fechados, [_modo_a.id], "C1172: o ui_accept tardio nao confirma de novo nem erra")
	pai.add_child(_tela)
