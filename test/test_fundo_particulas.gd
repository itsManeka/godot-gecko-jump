extends GutTest

# f559 T7 + f749 T3: particulas ambientais do Fundo. Fundo avulso com a tabela real (4 biomas, lida do cena.json); a
# deriva e o quadro sao dirigidos a mao por avancar_particulas(delta) (tempo determinista); a seed do layout e constante
# (nenhum sorteio global). A folha animada vem do SheetLoader (assets/particulas/<el>/<el>.json + .png).
const LARGURA := 360
const ALTURA := 640
const JSON_FOLHA := "res://assets/particulas/folha/folha.json"
var _sv: SubViewport
var _fundo: Fundo


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false


func _spawn_fundo() -> Fundo:
	var sv := SubViewport.new()
	sv.size = Vector2i(LARGURA, ALTURA)
	add_child_autofree(sv)
	var fundo := Fundo.new()
	sv.add_child(fundo)
	await wait_process_frames(1)
	_sv = sv
	_fundo = fundo
	return fundo


func _posicoes(fundo: Fundo) -> Array[Vector2]:
	var lista: Array[Vector2] = []
	for g in range(FundoBiomas.QUANTIDADE):
		for sprite: Sprite2D in fundo.particulas(g):
			lista.append(sprite.position)
	return lista


# Quantas posicoes diferem entre duas leituras (mesma ordem)
func _movidas(antes: Array[Vector2], depois: Array[Vector2]) -> int:
	var n: int = 0
	for i in range(antes.size()):
		if depois[i] != antes[i]:
			n += 1
	return n


func _total_de_particulas(fundo: Fundo) -> int:
	var total: int = 0
	for g in range(FundoBiomas.QUANTIDADE):
		total += fundo.particulas(g).size()
	return total


# Elemento da particula (folha, fiapo, ...) pela pasta da folha que o sprite usa
func _elemento_do_sprite(sprite: Sprite2D) -> String:
	return (sprite.texture as AtlasTexture).atlas.resource_path.get_file().get_basename()


# Duracao (ms) do 1o quadro da folha, lida do JSON
func _duracao_json_ms() -> float:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_FOLHA))
	return float((dados["frames"] as Dictionary)["loop_s_0"]["duration"])


func _quadros(fundo: Fundo, grupo: int) -> Array[int]:
	var lista: Array[int] = []
	for i in range(fundo.particulas(grupo).size()):
		lista.append(fundo.quadro_particula(i, grupo))
	return lista


# Quantos quadros diferem entre duas leituras (mesma ordem)
func _divergencias(a: Array[int], b: Array[int]) -> int:
	var n: int = 0
	for i in range(a.size()):
		if a[i] != b[i]:
			n += 1
	return n


# --- C1471 / C1472 / C1473 / C1474 ---


func _confere_elemento_do_bioma(bioma: int, esperado: String, id: String) -> void:
	var fundo := await _spawn_fundo()
	assert_eq(FundoBiomas.particulas_el(bioma), esperado, "%s: pre-condicao, o cena.json do bioma %d pede '%s'" % [id, bioma, esperado])
	var sprites: Array = fundo.particulas(bioma)
	assert_gt(sprites.size(), 0, "%s: o bioma %d tem particulas" % [id, bioma])
	for sprite: Sprite2D in sprites:
		assert_eq(_elemento_do_sprite(sprite), esperado, "%s: particula do bioma %d usa a folha '%s'" % [id, bioma, esperado])


func test_c1471_manha_mostra_a_particula_folha() -> void:
	await _confere_elemento_do_bioma(0, "folha", "C1471")


func test_c1472_ceu_mostra_a_particula_fiapo() -> void:
	await _confere_elemento_do_bioma(1, "fiapo", "C1472")


func test_c1473_por_do_sol_mostra_a_particula_cisco() -> void:
	await _confere_elemento_do_bioma(2, "cisco", "C1473")


func test_c1474_noite_mostra_a_particula_cintila_e_nao_a_do_bioma_0() -> void:
	await _confere_elemento_do_bioma(3, "cintila", "C1474")
	for sprite: Sprite2D in _fundo.particulas(3):
		assert_ne(_elemento_do_sprite(sprite), "folha", "C1474: a noite nao usa a particula do bioma 0")


# --- C912 / C1475 ---


func test_contagem_de_particulas_9_fixo_em_manha_ceu_por_do_sol_e_12_na_noite() -> void:
	var fundo := await _spawn_fundo()
	for g in range(3):
		assert_eq(fundo.particulas(g).size(), 9, "C912/C1475: bioma %d tem 9 particulas (o n do JSON)" % g)
		assert_eq(fundo.particulas(g).size(), FundoBiomas.particulas_n_json(g), "C1475: o bioma %d usa o n do cena.json" % g)
	assert_eq(fundo.particulas(3).size(), FundoBiomas.PARTICULAS_NOITE, "C1475: a noite usa a constante do jogo")
	assert_eq(fundo.particulas(3).size(), 12, "C912/C1475: a noite mantem 12 particulas, o n = 9 do JSON e sobreposto")
	assert_ne(fundo.particulas(3).size(), FundoBiomas.particulas_n_json(3), "C1475: o 12 da noite nao vem do JSON")


# --- C1476 ---


func test_clipe_loop_anima_por_duration_do_json_e_a_folha_tem_8_quadros_de_16_px() -> void:
	var fundo := await _spawn_fundo()
	var duracao_s: float = _duracao_json_ms() / 1000.0
	var sprite: Sprite2D = fundo.particulas(0)[0]
	var atlas := sprite.texture as AtlasTexture
	assert_eq(atlas.atlas.get_size(), Vector2(128, 16), "C1476: a folha tem 128x16")
	assert_eq(atlas.region.size.x, 16.0, "C1476: o quadro tem 16 px de largura")
	assert_eq(atlas.atlas.get_size().x / atlas.region.size.x, 8.0, "C1476: 8 quadros por folha")
	Global.iniciado = true
	var antes: int = fundo.quadro_particula(0, 0)
	fundo.avancar_particulas(2.0 * duracao_s)
	assert_eq(fundo.quadro_particula(0, 0), (antes + 2) % 8, "C1476: apos 2 duracoes de quadro do JSON o quadro avancou 2")
	assert_eq(((fundo.particulas(0)[0] as Sprite2D).texture as AtlasTexture).region.position.x, float(fundo.quadro_particula(0, 0) * 16), "C1476: o sprite mostra o recorte do quadro")


# --- C1477 ---


func test_lado_da_particula_16_nunca_deixa_a_particula_sair_do_canvas() -> void:
	assert_eq(Fundo.LADO_PARTICULA, 16.0, "C1477: LADO_PARTICULA = 16")
	for k in range(6):
		var sv := SubViewport.new()
		sv.size = Vector2i(LARGURA, ALTURA)
		add_child_autofree(sv)
		var fundo := Fundo.new()
		fundo.semente_particulas = Fundo.SEMENTE_PARTICULAS + k
		sv.add_child(fundo)
		await wait_process_frames(1)
		for g in range(FundoBiomas.QUANTIDADE):
			for sprite: Sprite2D in fundo.particulas(g):
				assert_lte(sprite.position.x + sprite.texture.get_size().x, float(LARGURA), "C1477: seed +%d, a particula do grupo %d fica dentro de 360" % [k, g])


# --- C1478 / C913 ---


func test_deriva_continua_de_8_px_por_s_do_jogo_e_particulas_nao_andam_no_menu_nem_pausadas() -> void:
	var fundo := await _spawn_fundo()
	assert_eq(Fundo.VELOCIDADE_PARTICULA, 8.0, "C1478: a deriva e do jogo (8 px/s)")
	var inicio := _posicoes(fundo)
	Global.iniciado = false
	fundo.avancar_particulas(1.0)
	assert_eq(_movidas(inicio, _posicoes(fundo)), 0, "C913: no menu (partida nao iniciada) as particulas ficam paradas")
	Global.iniciado = true
	get_tree().paused = true
	fundo.avancar_particulas(1.0)
	assert_eq(_movidas(inicio, _posicoes(fundo)), 0, "C913: com a arvore pausada as particulas ficam paradas")
	get_tree().paused = false
	fundo.avancar_particulas(1.0)
	var depois := _posicoes(fundo)
	var andou: int = _movidas(inicio, depois)
	assert_eq(andou, inicio.size(), "C913: com a partida ativa todas as particulas derivam (andaram %d de %d)" % [andou, inicio.size()])
	for i in range(inicio.size()):
		var dy: float = fposmod(depois[i].y - inicio[i].y, float(ALTURA))
		assert_between(dy, 8.0 * 0.6 - 0.01, 8.0 * 1.4 + 0.01, "C1478: em 1 s a particula %d derivou %.2f px (8 px/s x fator 0,6..1,4)" % [i, dy])
		var dx: float = fposmod(depois[i].x - inicio[i].x, float(LARGURA))
		assert_almost_eq(dx, fposmod(-0.5 * dy, float(LARGURA)), 0.01, "C1478: a deriva e diagonal como a esteira (dx = -0,5 dy), particula %d andou dx %.2f para dy %.2f" % [i, dx, dy])
	# Zen: scroll forcado a 0 nao para a deriva
	var scroll := ScrollLevel.new()
	autofree(scroll)
	scroll.fator_forcado = 0.0
	fundo.scroll_level = scroll
	var antes_zen := _posicoes(fundo)
	fundo.avancar_particulas(1.0)
	assert_gt(_movidas(antes_zen, _posicoes(fundo)), 0, "C913: no Zen (scroll forcado a 0) as particulas derivam")


func test_deriva_x_reenvolve_em_360_na_borda_esquerda() -> void:
	var fundo := await _spawn_fundo()
	Global.iniciado = true
	var bases: Array = fundo._particulas_base[0]
	bases[0] = Vector3(1.0, 100.0, 1.0)
	fundo.avancar_particulas(2.0)
	var x: float = (fundo.particulas(0)[0] as Sprite2D).position.x
	assert_almost_eq(x, 353.0, 0.01, "C1478: x = 1 - 0,5 x 8 x 2 s = -7 reenvolve para perto de 360 (lido %.2f)" % x)


func test_parallax_a_particula_desce_com_o_scroll_acumulado_vezes_0_4() -> void:
	var fundo := await _spawn_fundo()
	assert_eq(Fundo.FATOR_PARALLAX_PARTICULA, 0.4, "C1478: o fator de parallax da particula e 0,4 (acima da c2 = 0,3)")
	Global.iniciado = true
	var scroll := ScrollLevel.new()
	autofree(scroll)
	fundo.scroll_level = scroll
	var inicio := _posicoes(fundo)
	scroll.position_scrolled = 100.0
	# Mesma ordem do _process: le o scroll e reposiciona as particulas uma vez (delta 0 = sem deriva)
	fundo.atualizar()
	fundo.avancar_particulas(0.0)
	var depois := _posicoes(fundo)
	assert_eq(depois.size(), inicio.size(), "pre-condicao: mesma quantidade de particulas")
	for i in range(inicio.size()):
		assert_almost_eq(depois[i].y, fposmod(inicio[i].y + 100.0 * 0.4, float(ALTURA)), 0.01, "C1478: a particula %d desceu 100 x 0,4 px com o scroll (y %.2f -> %.2f)" % [i, inicio[i].y, depois[i].y])
		assert_almost_eq(depois[i].x, inicio[i].x, 0.01, "C1478: o scroll sozinho nao move o x da particula %d" % i)


func test_parallax_no_menu_e_na_pausa_nao_move_a_particula() -> void:
	var fundo := await _spawn_fundo()
	var scroll := ScrollLevel.new()
	autofree(scroll)
	fundo.scroll_level = scroll
	var inicio := _posicoes(fundo)
	Global.iniciado = false
	scroll.position_scrolled = 100.0
	fundo.atualizar()
	fundo.avancar_particulas(0.0)
	assert_eq(_movidas(inicio, _posicoes(fundo)), 0, "C913: no menu o scroll nao move as particulas")
	Global.iniciado = true
	get_tree().paused = true
	scroll.position_scrolled = 200.0
	fundo.atualizar()
	fundo.avancar_particulas(0.0)
	assert_eq(_movidas(inicio, _posicoes(fundo)), 0, "C913: com a arvore pausada o scroll nao move as particulas")
	assert_eq(fundo.acumulado, 0.0, "C913: o scroll andado no menu/pausa nao acumula")


# --- C1479 ---


func test_grupo_inativo_fica_invisivel_e_sem_avancar_o_quadro_e_o_ativo_avanca() -> void:
	var fundo := await _spawn_fundo()
	Global.iniciado = true
	assert_eq(fundo.opacidade(1), 0.0, "pre-condicao: o grupo 1 esta inativo")
	var inativo_antes := _quadros(fundo, 1)
	var ativo_antes := _quadros(fundo, 0)
	fundo.avancar_particulas(0.5)
	for sprite: Sprite2D in fundo.particulas(1):
		assert_false(sprite.visible, "C1479: particula do grupo inativo (alfa 0) fica invisivel")
	assert_eq(_divergencias(_quadros(fundo, 1), inativo_antes), 0, "C1479: o quadro do grupo inativo nao avanca")
	for sprite: Sprite2D in fundo.particulas(0):
		assert_true(sprite.visible, "C1479: particula do grupo ativo (alfa 1) fica visivel")
	assert_gt(_divergencias(_quadros(fundo, 0), ativo_antes), 0, "C1479: o quadro do grupo ativo avanca")
	# crossfade: o grupo que entra passa a animar e ficar visivel
	fundo.trocar_bioma(1)
	fundo.avancar_crossfade(0.6)
	var entrando_antes := _quadros(fundo, 1)
	fundo.avancar_particulas(0.5)
	assert_gt(_divergencias(_quadros(fundo, 1), entrando_antes), 0, "C1479: no crossfade o grupo que entra avanca o quadro")
	for sprite: Sprite2D in fundo.particulas(1):
		assert_true(sprite.visible, "C1479: o grupo que entra fica visivel (alfa > 0)")
		assert_almost_eq(sprite.modulate.a, 0.5, 0.001, "C1479: a opacidade do grupo chega ao no da particula")


# --- C1480 / C915 ---


func test_particulas_sem_colisao_abaixo_do_jogo_e_troca_de_bioma_nao_acumula() -> void:
	var fundo := await _spawn_fundo()
	assert_lt(fundo.layer, 0, "C915/C1480: o fundo (e suas particulas) fica numa camada abaixo do jogo")
	for no: Node in fundo.find_children("*", "", true, false):
		assert_false(no is CollisionObject2D, "C1480: nenhum CollisionObject2D/Area2D no fundo (%s)" % no.name)
	for g in range(FundoBiomas.QUANTIDADE):
		for sprite: Sprite2D in fundo.particulas(g):
			assert_eq(sprite.get_parent(), fundo, "C1480: a particula do grupo %d e filha do fundo (camada abaixo do jogo)" % g)
			assert_lte(sprite.z_index, 0, "C1480: z_index da particula nao passa do jogo")
	var total: int = _total_de_particulas(fundo)
	var filhos: int = fundo.get_child_count()
	for k in range(5):
		fundo.trocar_bioma((k + 1) % FundoBiomas.QUANTIDADE)
		fundo.avancar_crossfade(2.0)
		fundo.reconstruir()
		await wait_process_frames(1)
		assert_eq(fundo.get_child_count(), filhos, "C1480: apos %d trocas a contagem de filhas segue estavel" % (k + 1))
	assert_eq(_total_de_particulas(fundo), total, "C1480: a troca de bioma recria o conjunto (mesmo total, sem acumular)")
	assert_eq(fundo.particulas(3).size(), 12, "C915: o bioma 3 ativo (5a troca) tem as proprias 12 particulas")


# --- C1481 / C914 ---


func test_mesma_seed_gera_as_mesmas_posicoes_e_fundo_nao_consome_o_rng_global() -> void:
	seed(4242)
	var esperado: int = randi()
	seed(4242)
	var a := await _spawn_fundo()
	var posicoes_a := _posicoes(a)
	a.avancar_particulas(0.5)
	assert_eq(randi(), esperado, "C1481: o Fundo (layout, quadros e deriva) nao consome o RNG global")
	var b := await _spawn_fundo()
	assert_eq(_posicoes(b), posicoes_a, "C914/C1481: 2 Fundo com a mesma seed geram as mesmas posicoes iniciais")
	assert_eq(a.particulas(3).size(), 12, "C1481: a noite segue com 12 particulas")
	var sv := SubViewport.new()
	sv.size = Vector2i(LARGURA, ALTURA)
	add_child_autofree(sv)
	var c := Fundo.new()
	c.semente_particulas = Fundo.SEMENTE_PARTICULAS + 1
	sv.add_child(c)
	await wait_process_frames(1)
	assert_ne(_posicoes(c), posicoes_a, "C914: outra seed gera outro layout (a seed e a fonte das posicoes)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var estado: int = rng.state
	var d := Fundo.new()
	d.rng = rng
	var sv_d := SubViewport.new()
	add_child_autofree(sv_d)
	sv_d.add_child(d)
	assert_eq(rng.state, estado, "C1481: o rng injetado do bioma nao e consumido pelas particulas (so o sorteio do Zen o usa)")
