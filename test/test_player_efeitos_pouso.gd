extends GutTest
## f748 T5 - C1658-C1663: poeira + brilho no pouso com troca de cor. Player e Platform reais, container `Efeitos` de teste.
## O pouso e o da fisica (can_change_color + is_on_floor), nao uma chamada direta ao metodo de efeito.

# f769 T2: base da colisao do corpo em relacao a origem do Player (literais do Player.tscn, nao lidos do codigo testado):
# CollisionShape2D y=-1.122468 + size.y 57.0372 / 2 = 27.396. Antes era 32 (meia altura do quadro 64x64).
const PES_Y := 27.396
const TOL_PES := 1.0  # px: o gecko repousa sobre o topo da plataforma com folga de ate ~1 px da fisica

var _nos: Array = []
var _alvo: Platform = null
var _efeitos: Node2D
var _posicoes_do_ponto: Array[Vector2] = []
var _player = null
var _saltos_disparados := 0
var _entrados: Array[String] = []


func before_each() -> void:
	Global.cor_gecko = Enums.COR_INICIAL
	Global.cor_livre = false
	Global.sem_derrota = false
	Global.set_iniciado(false)
	_posicoes_do_ponto = []
	_saltos_disparados = 0
	_entrados = []
	_efeitos = Node2D.new()
	add_child_autofree(_efeitos)


func after_each() -> void:
	Input.action_release("jump")
	Input.action_release("ui_right")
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
	_alvo = alvo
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
		assert_almost_eq(efeito.global_position.x, esperado.x, 0.01, "%s no x do gecko" % _nome_do(efeito))
		assert_almost_eq(efeito.global_position.y, esperado.y, 0.01, "%s na base da colisao do gecko" % _nome_do(efeito))
	assert_not_null(player, "gecko vivo")


# f769 T2 C1923: pousado, os pes (base da colisao) = topo da plataforma sob ele, tolerancia de 1 px.
func test_c1923_gecko_pousado_pes_global_e_o_topo_da_plataforma() -> void:
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta pousado")
	await _frames_fisicos(3)
	assert_almost_eq(player._pes_global().y, _topo_do_shape(_alvo), TOL_PES, "pes do gecko no topo da plataforma")


# f769 T2 C1924: poeira e brilho do pouso e salto nascem todos no mesmo ponto de _pes_global(). (f797 T1: sem a poeira de corrida.)
func test_c1924_poeira_brilho_e_salto_nascem_no_mesmo_ponto() -> void:
	var player = await _pousar()
	assert_eq(_efeitos.get_child_count(), 2, "setup: poeira + brilho do pouso")
	player.set_physics_process(false)
	var pes: Vector2 = player._pes_global()
	var vistos := {}
	for filho in _efeitos.get_children():
		vistos[_nome_do(filho)] = (filho as EfeitoOneShot).global_position
	player._disparar_efeito_do_salto()
	assert_eq(_efeitos.get_child_count(), 3, "setup: pouso (2) + salto")
	vistos["salto"] = null
	for filho in _efeitos.get_children():
		if _nome_do(filho) == "salto":
			vistos["salto"] = (filho as EfeitoOneShot).global_position
	assert_almost_eq(vistos["poeira"].y, pes.y, 0.01, "poeira do pouso em _pes_global().y")
	assert_almost_eq(vistos["brilho"].y, pes.y, 0.01, "brilho do pouso em _pes_global().y")
	assert_not_null(vistos["salto"], "setup: salto disparado")
	assert_almost_eq(vistos["salto"].y, pes.y, 0.01, "salto em _pes_global().y")


# f797 T1 C1943: andar no chao em walk por varios quadros nao dispara nenhum EfeitoOneShot (a poeira de corrida saiu).
func test_c1943_andar_no_chao_em_walk_nao_dispara_efeito() -> void:
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao")
	await _frames_fisicos(4)
	for filho in _efeitos.get_children():
		filho.free()
	var quadros: int = player.sprite.sprite_frames.get_frame_count(&"walk")
	Input.action_press("ui_right")
	for i in range(12):
		player.sprite.frame = i % quadros
		await get_tree().physics_frame
	Input.action_release("ui_right")
	assert_eq(player.sprite.animation, &"walk", "setup: o gecko anda no clipe walk")
	assert_eq(_efeitos.get_child_count(), 0, "andar no chao em walk = 0 EfeitoOneShot")


func _on_efeito_registrar(no: Node) -> void:
	if no is EfeitoOneShot:
		_entrados.append(_nome_do(no))


func _contar(nome: String) -> int:
	var total := 0
	for entrado in _entrados:
		if entrado == nome:
			total += 1
	return total


func _cor_diferente_de(cor: int) -> int:
	for candidata in Enums.COLOR.values():
		if int(candidata) != cor:
			return int(candidata)
	return cor


# Linha de cima da plataforma `base` com uma so cor, diferente da do gecko: a troca de cor do proximo pouso e determinista
func _armar_linha_de_cima(player, base: Platform) -> int:
	var nova: int = _cor_diferente_de(int(player.color))
	var cima := _plataforma(Vector2(base.position.x, base.position.y - InitialRows.ESPACAMENTO))
	cima.set_color(nova)
	Global.platforms.append(cima)
	return nova


# f769 T3 C1925: pouso vindo de um pulo real (sem chao no tick anterior): exatamente 1 poeira + 1 brilho.
func test_c1925_pouso_vindo_de_pulo_dispara_1_poeira_e_1_brilho() -> void:
	Global.sem_derrota = true
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao antes do pulo")
	await _frames_fisicos(4)
	for filho in _efeitos.get_children():
		filho.free()
	_efeitos.child_entered_tree.connect(_on_efeito_registrar)
	var pontos_antes: int = _posicoes_do_ponto.size()
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	for i in range(240):
		if _posicoes_do_ponto.size() > pontos_antes:
			break
		await get_tree().physics_frame
	assert_eq(_posicoes_do_ponto.size(), pontos_antes + 1, "setup: o pulo terminou em pouso (add_point)")
	assert_eq(_contar("poeira"), 1, "pouso vindo de pulo = exatamente 1 poeira")
	assert_eq(_contar("brilho"), 1, "pouso vindo de pulo = exatamente 1 brilho")


# f769 T3 C1926: andar para a plataforma vizinha (o gecko ja estava no chao): 0 poeira de pouso; brilho, troca de cor e ponto seguem.
func test_c1926_andar_para_plataforma_vizinha_sem_poeira_com_cor_e_ponto() -> void:
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao")
	await _frames_fisicos(4)
	for filho in _efeitos.get_children():
		filho.free()
	var nova: int = _armar_linha_de_cima(player, _alvo)
	# longe do detector: a chegada e a do handler (uma so, sem o body_entered fisico armar de novo)
	var vizinha := _plataforma(Vector2(_alvo.position.x + 300.0, _alvo.position.y))
	# f756 T8 corr5: o pouso so vale na plataforma da cor do gecko (a vizinha por onde ele anda e dessa cor)
	vizinha.set_color(player.color)
	_efeitos.child_entered_tree.connect(_on_efeito_registrar)
	var pontos_antes: int = _posicoes_do_ponto.size()
	player._on_DetectorPlataforma_body_entered(vizinha)
	await _frames_fisicos(3)
	assert_eq(_posicoes_do_ponto.size(), pontos_antes + 1, "andar para a vizinha da o ponto do pouso")
	assert_eq(int(player.color), nova, "andar para a vizinha troca a cor")
	assert_eq(_contar("poeira"), 0, "andar para a vizinha = 0 poeira de pouso")
	assert_eq(_contar("brilho"), 1, "o brilho acompanha a troca de cor")


# f769 T3 C1927: plataforma movel deslizando por baixo do gecko parado: 0 poeira de pouso; cor e ponto mantidos.
func test_c1927_plataforma_movel_por_baixo_do_gecko_parado_sem_poeira_com_cor_e_ponto() -> void:
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao")
	await _frames_fisicos(4)
	for filho in _efeitos.get_children():
		filho.free()
	var nova: int = _armar_linha_de_cima(player, _alvo)
	var movel := _plataforma(Vector2(_alvo.position.x + 300.0, _alvo.position.y))
	# f756 T8 corr5: o pouso so vale na plataforma da cor do gecko (a que desliza por baixo e dessa cor)
	movel.set_color(player.color)
	_efeitos.child_entered_tree.connect(_on_efeito_registrar)
	var pontos_antes: int = _posicoes_do_ponto.size()
	# a plataforma desliza ate ficar sob o gecko parado; o body_entered e o fisico do DetectorPlataforma
	for passo in range(40):
		movel.position.x -= 8.0
		await get_tree().physics_frame
	for i in range(10):
		if _posicoes_do_ponto.size() > pontos_antes:
			break
		await get_tree().physics_frame
	await _frames_fisicos(3)
	assert_eq(_posicoes_do_ponto.size(), pontos_antes + 1, "plataforma movel por baixo da o ponto do pouso")
	assert_eq(int(player.color), nova, "plataforma movel por baixo troca a cor")
	assert_eq(_contar("poeira"), 0, "plataforma movel por baixo = 0 poeira de pouso")
	assert_eq(_contar("brilho"), 1, "o brilho acompanha a troca de cor")


# f797 T3 C1948: poeira e brilho do pouso e o salto (antes de actual_platform = null) seguem a plataforma movel.
func test_c1948_brilho_do_pouso_e_salto_tambem_seguem_a_plataforma() -> void:
	var player = await _pousar()
	player.set_physics_process(false)
	assert_eq(player.actual_platform, _alvo, "setup: a plataforma do pouso e a actual_platform")
	player._disparar_efeito_do_salto()
	var rel_inicio := {}
	for filho in _efeitos.get_children():
		rel_inicio[_nome_do(filho)] = (filho as EfeitoOneShot).global_position.x - _alvo.global_position.x
	assert_eq(rel_inicio.size(), 3,"setup: poeira, brilho e salto vivos")
	var x_inicio: float = _alvo.global_position.x
	for i in range(25):
		_alvo.position.x += 3.0
		for filho in _efeitos.get_children():
			(filho as EfeitoOneShot)._process(0.001)
	assert_almost_eq(_alvo.global_position.x - x_inicio, 75.0, 0.01, "setup: a plataforma deslizou 75 px")
	for filho in _efeitos.get_children():
		var nome := _nome_do(filho)
		var rel_fim: float = (filho as EfeitoOneShot).global_position.x - _alvo.global_position.x
		assert_almost_eq(rel_fim, rel_inicio[nome], 0.01, "C1948: %s segue a plataforma (dx relativo 0)" % nome)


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


func _on_efeito_entrou(no: Node) -> void:
	if no is EfeitoOneShot and _nome_do(no) == "salto":
		_saltos_disparados += 1


func _saltos_vivos() -> int:
	var total := 0
	for filho in _efeitos.get_children():
		if filho is EfeitoOneShot and _nome_do(filho) == "salto" and not filho.is_queued_for_deletion():
			total += 1
	return total


# f748 T6: 1 pulo = 1 salto (na decolagem); segurar a tecla no ar nao dispara; 2 pulos em sequencia = 2 saltos.
# Conta os disparos (entrada no container), nao os nos vivos: o salto libera o proprio no ao fim do clipe.
func test_c1664_um_pulo_um_salto_segurar_no_ar_nao_soma_e_dois_pulos_dois() -> void:
	Global.sem_derrota = true
	_efeitos.child_entered_tree.connect(_on_efeito_entrou)
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao antes do 1o pulo")
	assert_eq(_saltos_disparados, 0, "setup: nenhum salto antes de pular")
	Input.action_press("jump")
	await get_tree().physics_frame
	assert_eq(_saltos_disparados, 1, "1o pulo = 1 salto")
	for i in range(4):
		await get_tree().physics_frame
	assert_false(player.on_ground, "setup: o gecko segue no ar com a tecla segurada")
	assert_eq(_saltos_disparados, 1, "segurar a tecla no ar nao dispara salto novo")
	Input.action_release("jump")
	for i in range(240):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko voltou ao chao")
	Input.action_press("jump")
	for i in range(3):
		await get_tree().physics_frame
	Input.action_release("jump")
	assert_eq(_saltos_disparados, 2, "2o pulo em sequencia = 2 saltos no total")
	for i in range(120):
		if _saltos_vivos() == 0:
			break
		await get_tree().physics_frame
	assert_eq(_saltos_vivos(), 0, "salto liberado ao fim do clipe")


# f748 T6 corr1: o impulso (velocity.y e jumpaudio) sai 1x por decolagem. Espia no lugar do AudioStreamPlayer: `jumpaudio`
# e untyped no Player, entao o play() do espia e contado sem tocar audio (sem override de metodo nativo).
class EspiaAudio:
	extends Node
	var tocou := 0
	func play(_from_position: float = 0.0) -> void:
		tocou += 1


func test_t6_corr1_tecla_segurada_na_decolagem_nao_reaplica_impulso_nem_audio() -> void:
	Global.sem_derrota = true
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao antes do 1o pulo")
	var espia := EspiaAudio.new()
	add_child_autofree(espia)
	player.jumpaudio = espia
	Input.action_press("jump")
	for i in range(4):
		await get_tree().physics_frame
	Input.action_release("jump")
	assert_eq(espia.tocou, 1, "tecla segurada na decolagem: jumpaudio tocado 1x")
	assert_eq(player.velocity.y, -440.0, "impulso 1x: JUMP_POWER (-520) + 4 ticks de gravidade (20); reimpulso daria -460")


func test_t6_corr1_pousar_e_pular_de_novo_toca_audio_e_impulsiona_de_novo() -> void:
	Global.sem_derrota = true
	var player = await _pousar()
	for i in range(60):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko esta no chao antes do 1o pulo")
	var espia := EspiaAudio.new()
	add_child_autofree(espia)
	player.jumpaudio = espia
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	assert_eq(espia.tocou, 1, "1o pulo: 1 audio")
	for i in range(6):
		await get_tree().physics_frame
	assert_false(player.on_ground, "setup: o gecko segue no ar")
	for i in range(240):
		if player.on_ground:
			break
		await get_tree().physics_frame
	assert_true(player.on_ground, "setup: o gecko pousou de volta")
	Input.action_press("jump")
	await get_tree().physics_frame
	Input.action_release("jump")
	assert_eq(espia.tocou, 2, "pulo novo apos pousar: 2 audios no total")
	assert_eq(player.velocity.y, -500.0, "pulo novo apos pousar: impulso aplicado (-520 + 1 tick de gravidade)")
