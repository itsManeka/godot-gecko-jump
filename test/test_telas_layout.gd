extends GutTest

# f751 T8: varredura de layout das telas refeitas (menu, hud, hud_powerup, pausa, modos) em 360x640 e 360x800 e a
# resolucao imagem -> id de modo. A posicao medida e a de repouso: os `rect_*` das telas sao o layout final (o tween de
# entrada move so a raiz do conteudo e termina no mesmo lugar), entao nao ha espera de frames.
#
# Limites copiados de `ui.yaml:limites` da esteira (esteira-sprites/jogos/gecko-jump/ui.yaml, 2026-12-05; o repo nao le a
# esteira): alvo 48 (menor lado de tudo que se toca), margem 8 (da borda lateral ao que se toca), espaco 8 (entre dois
# alvos de toque). Tudo (alvo ou nao) fica dentro da safe area.
const ALVO_MIN: float = 48.0
const MARGEM_MIN: float = 8.0
const ESPACO_MIN: float = 8.0
# Vao do card do placar ate o Ranking no `telas/menu.yaml` (460 -> 472)
const VAO_CARD_RANKING: float = 12.0

const STAGE: String = "res://scenes/Stage.tscn"

# Marcadores das violacoes (o verificador devolve texto; o teste negativo procura o marcador)
const K_FORA: String = "fora da safe area"
const K_ALVO: String = "alvo menor que"
const K_MARGEM: String = "margem lateral menor que"
const K_ESPACO: String = "espaco menor que"

const IDS_MODOS: Array[String] = ["classico", "puro", "tempo", "zen", "diario"]

# [nome, tamanho visivel, safe area]
const VIEWPORTS: Array = [
	["360x640", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0)],
	["360x800", Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0)],
]

var _stage: Node


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_stage = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func _item(nome: String, rect: Rect2, alvo: bool) -> Dictionary:
	return {"nome": nome, "rect": rect, "alvo": alvo}


# Menor distancia entre dois retangulos (0 se tocam ou se cobrem); mesma medida do test_menu_slots_reservados.
func _separacao(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return maxf(dx, dy)


# Verificador de uma tela: cada item e {nome, rect, alvo}. Devolve uma linha por violacao (vazio = tela conforme).
func _verificar(tela: String, viewport: String, safe: Rect2, itens: Array) -> Array[String]:
	var achados: Array[String] = []
	var alvos: Array = []
	for item: Dictionary in itens:
		var r: Rect2 = item["rect"]
		var id := "%s %s %s" % [tela, viewport, item["nome"]]
		if not safe.encloses(r):
			achados.append("%s %s %s (rect %s)" % [id, K_FORA, safe, r])
		if not bool(item["alvo"]):
			continue
		alvos.append(item)
		var menor: float = minf(r.size.x, r.size.y)
		if menor < ALVO_MIN:
			achados.append("%s %s %s (rect %s)" % [id, K_ALVO, ALVO_MIN, r])
		var esquerda: float = r.position.x - safe.position.x
		var direita: float = safe.end.x - r.end.x
		if esquerda < MARGEM_MIN or direita < MARGEM_MIN:
			achados.append("%s %s %s (rect %s)" % [id, K_MARGEM, MARGEM_MIN, r])
	for i in alvos.size():
		for j in range(i + 1, alvos.size()):
			var a: Rect2 = alvos[i]["rect"]
			var b: Rect2 = alvos[j]["rect"]
			var sep: float = _separacao(a, b)
			if sep < ESPACO_MIN:
				achados.append("%s %s: %s x %s %s %s (separacao %s)" % [tela, viewport, alvos[i]["nome"], alvos[j]["nome"], K_ESPACO, ESPACO_MIN, sep])
	return achados


func _contem(achados: Array[String], marcador: String) -> int:
	var n := 0
	for linha in achados:
		if linha.contains(marcador):
			n += 1
	return n


func _rect_de_offsets(c: Control) -> Rect2:
	return Rect2(c.offset_left, c.offset_top, c.offset_right - c.offset_left, c.offset_bottom - c.offset_top)


func _no(nome: String) -> Control:
	return _stage.get_node("CanvasLayer/" + nome) as Control


# Menu: Logo, Modo, Play, Opcoes e Ranking (alvos de toque), card do placar com Last/Best e o slot reservado do Remover (E8).
func _itens_menu(vis: Vector2, safe: Rect2) -> Array:
	return [
		_item("Logo", _no("Logo").get_global_rect(), false),
		_item("Modo", _stage.modo_botao.rect_botao(), true),
		_item("Play", _no("Play").get_global_rect(), true),
		_item("Opcoes", _stage.opcoes_botao.rect_botao(), true),
		_item("Ranking", _stage.ranking_botao.rect_botao(), true),
		_item("FaixaPlacar", _no("FaixaPlacar").get_global_rect(), false),
		_item("Last", MenuLayout.last(vis, safe), false),
		_item("Best", MenuLayout.best(vis, safe), false),
		_item("slot Remover", MenuLayout.slot_remover(vis, safe), false),
	]


# HUD de partida: botao de pausa (alvo) e Pontos.
func _itens_hud() -> Array:
	return [
		_item("Pausa", _stage.pause_botao.rect_botao(), true),
		_item("Pontos", _rect_de_offsets(_no("Pontos")), false),
	]


# HUD de power-up: pastilhas, icone, segundos, barra, carga e relogio (nenhum se toca).
func _itens_hud_powerup() -> Array:
	var h: PowerUpHud = _stage.power_up_hud
	return [
		_item("pastilha", h.rect_pastilha(), false),
		_item("pastilha da carga", h.rect_pastilha_carga(), false),
		_item("icone", h.rect_icone(), false),
		_item("segundos", h.rect_segundos(), false),
		_item("barra", h.rect_barra(), false),
		_item("carga", h.rect_carga(), false),
		_item("relogio", h.rect_relogio(), false),
	]


# Pausa com os 4 botoes (o pior caso: placa de 396).
func _itens_pausa() -> Array:
	var o: PauseOverlay = _stage.pause_overlay
	o.definir_permite_sair(true)
	o.definir_permite_reiniciar(true)
	return [
		_item("placa", o.rect_painel(), false),
		_item("Continuar", o.rect_continuar(), true),
		_item("Opcoes", o.rect_opcoes(), true),
		_item("Reiniciar", o.rect_reiniciar(), true),
		_item("Sair", o.rect_sair(), true),
	]


# Modos aberta com o carrossel de 5 modos: setas e OK sao alvos; a faixa de arrasto nao e botao.
func _itens_modos() -> Array:
	var t: ModosScreen = _stage.modos_screen
	var lista: Array[GameMode] = GameModes.lista(false)
	assert_true(t.abrir(lista[0], lista), "Modos abre com o jogo nao iniciado")
	var itens: Array = [
		_item("titulo", t.rect_titulo(), false),
		_item("placa", t.rect_placa(), false),
		_item("imagem", t.rect_imagem(), false),
		_item("seta esq", t.rect_seta_esq(), true),
		_item("seta dir", t.rect_seta_dir(), true),
		_item("nome", t.rect_nome(), false),
		_item("descricao", t.rect_descricao(), false),
		_item("OK", t.rect_ok(), true),
		_item("faixa de arrasto", t.rect_faixa_arrasto(), false),
	]
	var marcas: Array[Rect2] = t.rect_marcas()
	assert_eq(marcas.size(), 5, "Modos: 5 marcas de paginacao para 5 modos")
	for i in marcas.size():
		itens.append(_item("marca %d" % i, marcas[i], false))
	return itens


# C1626 [mutacao]: varredura por tela x viewport; retangulos na safe area, alvo >= 48, margem lateral >= 8, espaco >= 8.
func test_c1626_telas_cabem_na_safe_area_com_alvo_48_margem_8_e_espaco_8_em_360x640_e_360x800() -> void:
	var violacoes: Array[String] = []
	var varridos := 0
	for v: Array in VIEWPORTS:
		var vis: Vector2 = v[1]
		var safe: Rect2 = v[2]
		_stage.apply_layout(vis, safe)
		var telas: Dictionary = {
			"menu": _itens_menu(vis, safe),
			"hud": _itens_hud(),
			"hud_powerup": _itens_hud_powerup(),
			"pausa": _itens_pausa(),
			"modos": _itens_modos(),
		}
		for tela: String in telas:
			var itens: Array = telas[tela]
			assert_gt(itens.size(), 1, "C1626: %s %s tem retangulos para medir" % [tela, v[0]])
			varridos += 1
			violacoes.append_array(_verificar(tela, v[0], safe, itens))
	assert_eq(varridos, 10, "C1626: 5 telas x 2 viewports varridas")
	assert_eq(violacoes.size(), 0, "C1626: violacoes de layout: %s" % "; ".join(violacoes))


# T8.corr1 (lacuna do C1626): o card entra no verificador com `alvo=false`, entao o vao dele ate o Ranking nunca era medido
# (passou com vao 0). `telas/menu.yaml`: Ranking termina em 460 e o card comeca em 472 (vao 12) em 360x640; em 360x800 sobra mais.
func test_vao_entre_o_card_do_placar_e_o_ranking_e_de_pelo_menos_12_em_360x640_e_360x800() -> void:
	for v: Array in VIEWPORTS:
		_stage.apply_layout(v[1], v[2])
		var card: Rect2 = _no("FaixaPlacar").get_global_rect()
		var ranking: Rect2 = _stage.ranking_botao.rect_botao()
		var vao: float = _separacao(card, ranking)
		assert_gte(vao, VAO_CARD_RANKING, "%s: vao card x Ranking = %s (minimo %s do menu.yaml)" % [v[0], vao, VAO_CARD_RANKING])


# C1627 [mutacao]: o verificador reprova o caso invertido (rect fora da safe area, alvo de 40 px, espaco de 4 px e margem de 4).
func test_c1627_verificador_reprova_rect_fora_alvo_de_40_e_espaco_de_4() -> void:
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	# Caso conforme com o botao de pausa real da Stage (48x48) e um vizinho a 8 px: a base do teste negativo vem da producao
	_stage.apply_layout(Vector2(360.0, 640.0), safe)
	var pausa: Rect2 = _stage.pause_botao.rect_botao()
	var conforme: Array = [
		_item("pausa", pausa, true),
		_item("b", Rect2(pausa.position.x, pausa.end.y + ESPACO_MIN, 48.0, 48.0), true),
	]
	assert_eq(_verificar("neg", "base", safe, conforme).size(), 0, "C1627: o caso conforme (pausa real e vizinho a 8 px) passa limpo")

	var fora: Array[String] = _verificar("neg", "fora", safe, [_item("x", Rect2(300.0, 600.0, 100.0, 100.0), false)])
	assert_eq(_contem(fora, K_FORA), 1, "C1627: rect fora da safe area e reprovado")

	var pequeno: Array[String] = _verificar("neg", "alvo", safe, [_item("x", Rect2(100.0, 100.0, 40.0, 40.0), true)])
	assert_eq(_contem(pequeno, K_ALVO), 1, "C1627: alvo de 40 px e reprovado")

	var colado: Array[String] = _verificar(
		"neg", "espaco", safe, [_item("a", Rect2(100.0, 100.0, 48.0, 48.0), true), _item("b", Rect2(100.0, 152.0, 48.0, 48.0), true)]
	)
	assert_eq(_contem(colado, K_ESPACO), 1, "C1627: espaco de 4 px entre alvos e reprovado")

	var encostado: Array[String] = _verificar("neg", "margem", safe, [_item("x", Rect2(4.0, 100.0, 48.0, 48.0), true)])
	assert_eq(_contem(encostado, K_MARGEM), 1, "C1627: margem lateral de 4 px e reprovada")


# C1628: os 5 ids de `GameModes.lista(false)` resolvem `assets/modos/<id>.png` 128x128; `teste` devolve null sem erro.
func test_c1628_cinco_ids_resolvem_png_128x128_e_modo_teste_devolve_null() -> void:
	var lista: Array[GameMode] = GameModes.lista(false)
	assert_eq(lista.size(), IDS_MODOS.size(), "C1628: a lista de release tem 5 modos")
	for i in lista.size():
		var id: String = IDS_MODOS[i]
		assert_eq(String(lista[i].id), id, "C1628: o modo %d da lista e %s" % [i, id])
		assert_eq(GameModes.caminho_imagem(lista[i]), "res://assets/modos/%s.png" % id, "C1628: %s resolve assets/modos/%s.png" % [id, id])
		var tex: Texture2D = GameModes.imagem(lista[i])
		assert_not_null(tex, "C1628: %s carrega a textura" % id)
		if tex == null:
			continue
		assert_eq(tex.get_size(), Vector2(128.0, 128.0), "C1628: %s mede 128x128" % id)
	var teste: GameMode = GameModes.lista(true)[5]
	assert_eq(teste.id, GameModeTeste.ID, "C1628: o ultimo da lista de debug e o modo teste")
	assert_null(GameModes.imagem(teste), "C1628: o modo teste devolve null sem erro")
