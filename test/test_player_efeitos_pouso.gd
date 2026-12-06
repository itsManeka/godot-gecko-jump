extends GutTest
## f748 T5 - C1658-C1663: poeira + brilho no pouso com troca de cor. Player e Platform reais, container `Efeitos` de teste.
## O pouso e o da fisica (can_change_color + is_on_floor), nao uma chamada direta ao metodo de efeito.

const PES_Y := 32.0  # meia altura do quadro 64x64 da folha do gecko (literal da folha, nao lido do codigo testado)

var _nos: Array = []
var _efeitos: Node2D
var _posicoes_do_ponto: Array[Vector2] = []
var _player = null


func before_each() -> void:
	Global.cor_gecko = Enums.COR_INICIAL
	Global.cor_livre = false
	Global.sem_derrota = false
	Global.set_iniciado(false)
	_posicoes_do_ponto = []
	_efeitos = Node2D.new()
	add_child_autofree(_efeitos)


func after_each() -> void:
	Global.sem_derrota = false
	Global.set_iniciado(false)
	Global.cor_livre = false
	for no in _nos:
		if is_instance_valid(no):
			no.queue_free()
	_nos = []
	Global.platforms.clear()


func _player_novo():
	var player = load("res://scenes/Player.tscn").instantiate()
	player.color = Enums.COR_INICIAL
	player.rng = RandomNumberGenerator.new()
	player.rng.seed = 455
	player.efeitos = _efeitos
	add_child(player)
	_nos.append(player)
	return player


func _plataforma(posicao: Vector2) -> Platform:
	var plataforma: Platform = load("res://scenes/Platform.tscn").instantiate()
	plataforma.color = Enums.COR_INICIAL
	plataforma.position = posicao
	add_child(plataforma)
	_nos.append(plataforma)
	return plataforma


func _frames_fisicos(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _topo_do_shape(plataforma: Platform) -> float:
	var forma: RectangleShape2D = plataforma.shape.shape as RectangleShape2D
	return plataforma.global_position.y + plataforma.shape.position.y - forma.size.y / 2.0


func _on_add_point() -> void:
	_posicoes_do_ponto.append(_player.global_position)


# Gecko caindo na plataforma da cor dele: devolve quando o pouso (add_point) ja aconteceu
func _pousar():
	var alvo := _plataforma(Vector2(90.0, 150.0))
	var player = _player_novo()
	_player = player
	player.add_point.connect(_on_add_point)
	alvo.player_color_changed(player.color)
	var forma: RectangleShape2D = player.collision.shape as RectangleShape2D
	var base: float = player.collision.position.y + forma.size.y / 2.0
	player.global_position = Vector2(alvo.global_position.x, _topo_do_shape(alvo) - base - 6.0)
	Global.set_iniciado(true)
	for i in range(40):
		if not _posicoes_do_ponto.is_empty():
			break
		await get_tree().physics_frame
	return player


# nome da folha do efeito (poeira, brilho) pela textura do 1o quadro
func _nome_do(efeito: EfeitoOneShot) -> String:
	var atlas := efeito.texture as AtlasTexture
	return atlas.atlas.resource_path.get_file().get_basename()


func _nomes_dos_efeitos() -> Array:
	var nomes: Array = []
	for filho in _efeitos.get_children():
		if filho is EfeitoOneShot:
			nomes.append(_nome_do(filho))
	nomes.sort()
	return nomes


func test_c1658_um_pouso_dispara_uma_poeira_e_um_brilho_nos_pes() -> void:
	var player = await _pousar()
	assert_eq(_posicoes_do_ponto.size(), 1, "setup: 1 pouso confirmado (add_point)")
	await _frames_fisicos(4)
	assert_eq(_posicoes_do_ponto.size(), 1, "setup: o gecko nao pousou de novo")
	assert_eq(",".join(_nomes_dos_efeitos()), "brilho,poeira", "1 pouso = exatamente 1 poeira + 1 brilho")
	var esperado: Vector2 = _posicoes_do_ponto[0] + Vector2(0.0, PES_Y)
	for filho in _efeitos.get_children():
		var efeito := filho as EfeitoOneShot
		assert_eq(efeito.global_position, esperado, "%s na posicao dos pes do gecko" % _nome_do(efeito))
	assert_not_null(player, "gecko vivo")


func test_c1659_reaparecimento_da_segunda_chance_nao_dispara_efeito() -> void:
	var alvo := _plataforma(Vector2(90.0, 150.0))
	var player = _player_novo()
	Global.set_iniciado(true)
	player.reaparecer_sobre(alvo, int(Enums.COR_INICIAL))
	await _frames_fisicos(6)
	assert_true(player.can_change_color, "a guarda do reaparecimento e o que segura o pouso")
	assert_eq(_efeitos.get_child_count(), 0, "reaparecimento = 0 poeira e 0 brilho")
	var outra: int = int(Enums.COR_INICIAL) + 1
	player.reaparecer_sobre(alvo, outra)
	await _frames_fisicos(6)
	assert_eq(_efeitos.get_child_count(), 0, "reaparecimento com fallback de cor = 0 poeira e 0 brilho")


func test_c1660_set_color_fora_do_pouso_nao_dispara_brilho() -> void:
	var player = _player_novo()
	var outra: int = int(Enums.COR_INICIAL) + 1
	player.set_color(outra)
	player.set_color(Enums.COR_INICIAL)
	assert_eq(_efeitos.get_child_count(), 0, "set_color avulso (Camaleao) = 0 brilho")
	assert_eq(",".join(_nomes_dos_efeitos()), "", "nenhum efeito de troca sem pouso")


func test_c1661_efeitos_entram_no_container_e_saem_ao_fim_do_clipe() -> void:
	var player = await _pousar()
	assert_eq(_efeitos.get_child_count(), 2, "setup: 2 efeitos no Efeitos")
	for filho in player.get_children():
		assert_false(filho is EfeitoOneShot, "efeito nunca e filho do Player")
	for filho in _efeitos.get_children():
		assert_true(filho is EfeitoOneShot, "o container so tem efeitos do pouso")
		assert_eq(filho.get_parent(), _efeitos, "efeito dentro do no Efeitos")
		for i in range(6):
			if is_instance_valid(filho):
				filho._process(0.06)
	await get_tree().process_frame
	assert_eq(_efeitos.get_child_count(), 0, "efeitos liberados ao fim do clipe")


func test_c1662_pouso_com_efeitos_nao_consome_rng_global() -> void:
	seed(7777)
	var antes: Array = [randi(), randi(), randi()]
	seed(7777)
	await _pousar()
	assert_eq(_efeitos.get_child_count(), 2, "setup: o pouso disparou os efeitos")
	var depois: Array = [randi(), randi(), randi()]
	assert_eq(str(depois), str(antes), "a sequencia de randi() com a mesma seed e a mesma depois do pouso com efeitos")


func test_c1663_sem_derrota_pouso_segue_sorteando_cor_sem_erro() -> void:
	Global.sem_derrota = true
	var player = await _pousar()
	assert_eq(_posicoes_do_ponto.size(), 1, "pouso confirmado com sem_derrota ligado")
	assert_eq(int(player.color), int(Enums.COR_INICIAL), "sem_derrota: a cor fica COR_INICIAL")
	assert_eq(",".join(_nomes_dos_efeitos()), "brilho,poeira", "sem_derrota: efeitos do pouso normais")
