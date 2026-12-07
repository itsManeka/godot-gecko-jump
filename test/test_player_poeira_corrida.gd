extends GutTest

# f748 T11 (D4): poeira de corrida, 1 por passo do clipe walk (quadro de apoio), nunca 1 por frame, so no chao e vivo.
const PLAYER := "res://scenes/Player.tscn"
const GECKO_JSON := "res://assets/gecko/gecko.json"
const CICLOS := 3

var _sv: SubViewport
var _p: Node
var _efeitos: Node
var _disparos: int = 0


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = false
	_disparos = 0
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, 640)
	add_child_autofree(_sv)
	_efeitos = Node.new()
	_sv.add_child(_efeitos)
	_efeitos.child_entered_tree.connect(func(_no: Node) -> void: _disparos += 1)
	_p = load(PLAYER).instantiate()
	_sv.add_child(_p)
	_p.set_physics_process(false)
	_p.set_process(false)
	_p.efeitos = _efeitos
	_p.on_ground = true
	_p.sprite.play(&"walk")


func after_each() -> void:
	Global.platforms = []
	Global.iniciado = false


# Quadros do walk com evento de passo, lidos do JSON do clipe (a fonte da cadencia).
func _quadros_de_passo_do_json() -> Array[int]:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GECKO_JSON))
	var clipe: Dictionary = dados["spritekiln"]["animations"]["walk"]
	var eventos: Dictionary = clipe["directions"]["e"]["events"]
	var quadros: Array[int] = []
	for chave in eventos.keys():
		quadros.append(int(String(chave)))
	return quadros


func _n_quadros_walk() -> int:
	return _p.sprite.sprite_frames.get_frame_count(&"walk")


# Mostra o quadro `q` e roda 1 tick da poeira; limpa as vivas (so conta disparos) quando `liberar`.
func _tick(q: int, liberar: bool = true) -> void:
	_p.sprite.frame = q
	_p._poeira_de_corrida()
	if liberar:
		for filho in _efeitos.get_children():
			filho.queue_free()


func test_andar_gera_1_poeira_por_passo_do_json_e_nao_1_por_frame() -> void:
	var passos := _quadros_de_passo_do_json()
	assert_eq(_n_quadros_walk(), 8, "fixture: o walk tem 8 quadros")
	assert_gt(passos.size(), 0, "o JSON do clipe traz eventos de passo")
	var n := _n_quadros_walk()
	for i in range(CICLOS * n):
		_tick(i % n)
	assert_eq(_disparos, CICLOS * passos.size(), "poeiras = passos por ciclo do JSON x ciclos (nao 1 por frame)")
	assert_eq(Array(_p.quadros_de_apoio_walk), passos, "o codigo usa os mesmos quadros de apoio do JSON")


func test_varios_ticks_no_mesmo_quadro_de_apoio_geram_1_so() -> void:
	var apoio: int = _quadros_de_passo_do_json()[0]
	for i in range(10):
		_tick(apoio, false)
	assert_eq(_disparos, 1, "10 ticks fisicos no mesmo quadro de apoio = 1 poeira")


func test_parado_no_ar_ou_lose_gera_zero_poeira() -> void:
	var apoio: int = _quadros_de_passo_do_json()[0]
	# Parado: o clipe e idle
	_p.sprite.play(&"idle")
	_tick(0)
	assert_eq(_disparos, 0, "parado (idle) = 0 poeira")
	# No ar: walk tocando mas sem chao
	_p.sprite.play(&"walk")
	_p.on_ground = false
	_tick(apoio)
	assert_eq(_disparos, 0, "no ar = 0 poeira")
	# Fim da partida (lose)
	_p.on_ground = true
	_p.end = true
	_p.sprite.play(&"lose")
	_tick(apoio)
	assert_eq(_disparos, 0, "lose = 0 poeira")
	_p.sprite.play(&"walk")
	_tick(apoio)
	assert_eq(_disparos, 0, "partida acabada (end) = 0 poeira mesmo com walk")


func test_json_inexistente_devolve_lista_vazia_e_andar_gera_zero_poeira() -> void:
	var quadros: Array[int] = _p._ler_quadros_de_apoio_walk("user://nao_existe_gecko.json")
	assert_eq(quadros.size(), 0, "arquivo inexistente = lista vazia de quadros de apoio")
	_p.quadros_de_apoio_walk = quadros
	var n := _n_quadros_walk()
	for i in range(CICLOS * n):
		_tick(i % n)
	assert_eq(_disparos, 0, "sem quadros de apoio, andar no walk gera 0 poeira")


func test_json_valido_sem_eventos_no_walk_devolve_lista_vazia() -> void:
	var caminho := "user://gecko_sem_eventos_teste.json"
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string('{"spritekiln": {"animations": {"walk": {"directions": {"e": {}}}}}}')
	arquivo.close()
	var quadros: Array[int] = _p._ler_quadros_de_apoio_walk(caminho)
	DirAccess.remove_absolute(caminho)
	assert_eq(quadros.size(), 0, "JSON valido sem events no walk = lista vazia")


func test_sem_container_de_efeitos_nao_quebra_nem_dispara() -> void:
	_p.efeitos = null
	_tick(_quadros_de_passo_do_json()[0])
	assert_eq(_disparos, 0, "cena isolada = nenhum efeito")


func test_no_maximo_4_poeiras_de_corrida_vivas() -> void:
	var passos := _quadros_de_passo_do_json()
	var n := _n_quadros_walk()
	for i in range(CICLOS * n):
		_tick(i % n, false)
	assert_eq(EfeitoOneShot.vivos(_efeitos), 4, "corrida limitada a 4 vivas (6 passos pedidos)")
	assert_gt(CICLOS * passos.size(), 4, "fixture: houve mais passos que o limite")


func test_poeira_de_corrida_respeita_o_teto_total_de_12_do_pool() -> void:
	for i in range(10):
		EfeitoOneShot.disparar(_efeitos, "salto", Vector2.ZERO)
	assert_eq(EfeitoOneShot.vivos(_efeitos), 10, "fixture: 10 efeitos de outro tipo vivos")
	var n := _n_quadros_walk()
	for i in range(CICLOS * n):
		_tick(i % n, false)
	assert_eq(EfeitoOneShot.vivos(_efeitos), EfeitoOneShot.LIMITE_VIVOS, "10 + corrida para no teto total de 12")
