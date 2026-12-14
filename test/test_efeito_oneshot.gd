extends GutTest

# f748 T1: componente EfeitoOneShot + os 5 efeitos importados da esteira (assets/efeitos/<n>/). Os valores esperados
# (tamanho, quadros, duracoes, pivo, hash do PNG) sao literais do export, nunca lidos do codigo testado.
const STAGE := "res://scenes/Stage.tscn"
# nome -> [lado do quadro, pivo]; todos: 6 quadros x 60 ms
const EFEITOS := {
	"poeira": [48, Vector2(24, 24)],
	"salto": [48, Vector2(24, 24)],
	"brilho": [48, Vector2(24, 24)],
	"respingo": [64, Vector2(32, 32)],
	"recorde": [48, Vector2(24, 24)],
}
const SHA256_PNG := {
	"poeira": "4232c89ed2283022392a8f6c2bae7bf3c5984d9daf1e6f6b25661e604d63b43f",
	"salto": "d2f7e7eeb087c8334589f23aaaa8ce4581e959f228f266096a23e0a5d82961d7",
	"brilho": "7ecf4628e9089b54af5c367088f5609a555143d91bf0b67aa04095b801cc3155",
	"respingo": "90a3a87a70e196d8d9e65f63b9691fe38a22ea29f72db4e3eb557488dd94427c",
	"recorde": "638c62bd26d5f31fdd661b5969ce8eaf8e133ea5c3fdc36b81923e873ad5dd58",
}
var _container: Node2D


func before_each() -> void:
	get_tree().paused = false
	_container = Node2D.new()
	add_child_autofree(_container)


func after_each() -> void:
	get_tree().paused = false
	EfeitoOneShot.sink_erro = Callable()
	Global.platforms = []
	Global.iniciado = false
	Global.set_modo_jogo(GameModes.ID_CLASSICO)


# Avanca o efeito `n` passos de 60 ms chamando o _process a mao (determinista, sem esperar o loop do headless)
func _avancar(efeito: EfeitoOneShot, n: int) -> void:
	for i in n:
		if is_instance_valid(efeito):
			efeito._process(0.06)


func _checar_efeito(nome: String) -> void:
	var lado: int = EFEITOS[nome][0]
	var efeito := EfeitoOneShot.disparar(_container, nome, Vector2.ZERO)
	assert_not_null(efeito, "%s: dispara" % nome)
	var frames := (efeito.get("_frames") as SpriteFrames)
	assert_eq(frames.get_frame_count(&"play"), 6, "%s: 6 quadros" % nome)
	for i in 6:
		assert_almost_eq(efeito.duracao_ms(i), 60.0, 0.001, "%s: quadro %d dura 60 ms" % [nome, i])
		var tex := frames.get_frame_texture(&"play", i) as AtlasTexture
		assert_eq(tex.region.size, Vector2(lado, lado), "%s: quadro %d tem %d px" % [nome, i, lado])
		assert_eq(tex.region.position, Vector2(lado * i, 0), "%s: quadro %d na posicao do JSON" % [nome, i])
	assert_false(frames.get_animation_loop(&"play"), "%s: sem loop" % nome)


func test_poeira_48px_6_quadros_de_60ms() -> void:
	_checar_efeito("poeira")


func test_salto_48px_6_quadros_de_60ms() -> void:
	_checar_efeito("salto")


func test_brilho_48px_6_quadros_de_60ms() -> void:
	_checar_efeito("brilho")


func test_respingo_64px_pivo_32_32() -> void:
	_checar_efeito("respingo")
	var efeito := EfeitoOneShot.disparar(_container, "respingo", Vector2(10, 10))
	assert_eq(efeito.offset, Vector2(-32, -32), "respingo: pivo 32,32")


func test_recorde_6_quadros_de_60ms_e_png_identico_ao_export() -> void:
	_checar_efeito("recorde")
	for nome: String in SHA256_PNG:
		var caminho := "res://assets/efeitos/%s/%s.png" % [nome, nome]
		assert_eq(FileAccess.get_sha256(caminho), SHA256_PNG[nome], "%s: PNG identico ao do export" % nome)


func test_pivo_do_quadro_cai_exatamente_na_posicao_pedida() -> void:
	for nome: String in EFEITOS:
		var pivo: Vector2 = EFEITOS[nome][1]
		var efeito := EfeitoOneShot.disparar(_container, nome, Vector2(100, 200))
		assert_eq(efeito.global_position + efeito.offset + pivo, Vector2(100, 200), "%s: origem do quadro em (100,200)" % nome)
		assert_eq(efeito.offset, -pivo, "%s: offset = -pivo do JSON" % nome)
		efeito.free()


func test_50_efeitos_em_sequencia_nao_deixam_filhos() -> void:
	for i in 50:
		var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2(i, 0))
		assert_not_null(efeito, "disparo %d" % i)
		_avancar(efeito, 6)
	await get_tree().process_frame
	assert_eq(_container.get_child_count(), 0, "sem vazamento: nenhum efeito sobra no Efeitos")


func test_treze_efeitos_simultaneos_deixam_no_maximo_12_vivos() -> void:
	var criados := 0
	for i in 13:
		if EfeitoOneShot.disparar(_container, "poeira", Vector2(i, 0)) != null:
			criados += 1
	assert_eq(criados, 12, "o 13o disparo e descartado")
	assert_eq(_container.get_child_count(), 12, "no maximo 12 vivos")
	assert_eq(EfeitoOneShot.vivos(_container), 12, "vivos = 12")


func test_efeito_liberado_abre_vaga_no_pool() -> void:
	var primeiro := EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO)
	for i in 11:
		EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO)
	assert_null(EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO), "cheio")
	_avancar(primeiro, 6)
	assert_not_null(EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO), "vaga aberta pelo efeito terminado")


func test_falha_de_leitura_da_push_error_e_nao_cria_no() -> void:
	var erros: Array[String] = []
	EfeitoOneShot.sink_erro = func(texto: String) -> void: erros.append(texto)
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO, "res://assets/efeitos_inexistente")
	EfeitoOneShot.sink_erro = Callable()
	assert_null(efeito, "folha ausente: nenhum efeito")
	assert_eq(_container.get_child_count(), 0, "nenhum no criado")
	assert_eq(erros.size(), 1, "1 erro reportado (push_error em producao)")
	assert_string_contains(erros[0] if erros.size() > 0 else "", "JSON nao encontrado", "erro cita a causa")


func test_container_invalido_nao_quebra() -> void:
	assert_null(EfeitoOneShot.disparar(null, "poeira", Vector2.ZERO), "container null: sem crash")


func test_arvore_pausada_nao_avanca_o_quadro() -> void:
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO)
	var inicial := efeito.quadro_atual()
	get_tree().paused = true
	_avancar(efeito, 3)
	assert_eq(efeito.quadro_atual(), inicial, "pausado: o quadro nao muda")
	get_tree().paused = false
	_avancar(efeito, 3)
	assert_eq(efeito.quadro_atual(), inicial + 3, "despausado: volta a avancar")


func test_quadro_avanca_pelas_duracoes_do_json() -> void:
	var efeito := EfeitoOneShot.disparar(_container, "salto", Vector2.ZERO)
	efeito._process(0.059)
	assert_eq(efeito.quadro_atual(), 0, "59 ms: ainda no quadro 0")
	efeito._process(0.001)
	assert_eq(efeito.quadro_atual(), 1, "60 ms: quadro 1")


func _alvo_movel(posicao: Vector2) -> Node2D:
	var alvo := Node2D.new()
	alvo.position = posicao
	add_child_autofree(alvo)
	return alvo


# f797 T3: `n` quadros curtos (1 ms, o clipe de 360 ms nao acaba); o alvo anda `dx`/`dy` por quadro (posicao, nunca velocidade)
func _deslizar(efeito: EfeitoOneShot, alvo: Node2D, n: int, dx: float, dy: float = 0.0) -> void:
	for i in n:
		alvo.position += Vector2(dx, dy)
		efeito._process(0.001)


# f797 T3 C1947: o x relativo do efeito a plataforma que desliza fica o mesmo (delta medido no proprio teste).
func test_c1947_efeito_com_alvo_movel_mantem_o_x_relativo_a_plataforma() -> void:
	var alvo := _alvo_movel(Vector2(100, 50))
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2(110, 50))
	efeito.seguir_x(alvo)
	var rel_inicio: float = efeito.global_position.x - alvo.global_position.x
	var x_alvo_inicio: float = alvo.global_position.x
	_deslizar(efeito, alvo, 25, 3.0)
	assert_almost_eq(alvo.global_position.x - x_alvo_inicio, 75.0, 0.01, "setup: a plataforma deslizou 75 px")
	var rel_fim: float = efeito.global_position.x - alvo.global_position.x
	assert_almost_eq(rel_fim, rel_inicio, 0.01, "C1947: x relativo a plataforma igual no fim e no inicio")


# f797 T3 C1949: so o x segue; o y do efeito muda so pelo scroll do container, nunca pelo y da plataforma.
func test_c1949_so_o_x_segue_o_y_do_efeito_nao_ganha_delta_da_plataforma() -> void:
	var alvo := _alvo_movel(Vector2(100, 50))
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2(110, 50))
	efeito.seguir_x(alvo)
	var y_rel_inicio: float = efeito.global_position.y - _container.global_position.y
	for i in 20:
		_container.position.y += 2.0
		alvo.position += Vector2(1.0, 7.0)
		efeito._process(0.001)
	var y_rel_fim: float = efeito.global_position.y - _container.global_position.y
	assert_almost_eq(y_rel_fim, y_rel_inicio, 0.01, "C1949: y do efeito acompanha so o container, sem o y da plataforma")


# f797 T3 C1950: alvo liberado (free) ou marcado (queue_free) no meio do clipe: sem erro, o efeito para de seguir e termina.
func test_c1950_alvo_liberado_no_meio_do_clipe_para_de_seguir_e_termina() -> void:
	var alvo := Node2D.new()
	_container.add_child(alvo)
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2(10, 0))
	efeito.seguir_x(alvo)
	_deslizar(efeito, alvo, 10, 3.0)
	alvo.free()
	var x_parado: float = efeito.global_position.x
	for i in 10:
		efeito._process(0.001)
	assert_almost_eq(efeito.global_position.x, x_parado, 0.01, "alvo liberado: x constante dai em diante")
	_avancar(efeito, 6)
	await get_tree().process_frame
	assert_false(is_instance_valid(efeito), "alvo liberado: o clipe termina normalmente")
	var alvo2 := _alvo_movel(Vector2(0, 0))
	var efeito2 := EfeitoOneShot.disparar(_container, "poeira", Vector2(10, 0))
	efeito2.seguir_x(alvo2)
	alvo2.queue_free()
	alvo2.position.x += 40.0
	var x_marcado: float = efeito2.global_position.x
	efeito2._process(0.001)
	assert_almost_eq(efeito2.global_position.x, x_marcado, 0.01, "alvo marcado queue_free: nao segue")
	_avancar(efeito2, 6)
	await get_tree().process_frame
	assert_false(is_instance_valid(efeito2), "alvo marcado: o clipe termina normalmente")


# f797 T3 C1951: sem alvo (default, ou seguir_x(null)) o x fica fixo, sem erro.
func test_c1951_sem_alvo_o_x_fica_fixo() -> void:
	var efeito := EfeitoOneShot.disparar(_container, "poeira", Vector2(10, 20))
	var outro := EfeitoOneShot.disparar(_container, "poeira", Vector2(30, 20))
	outro.seguir_x(null)
	for i in 25:
		efeito._process(0.001)
		outro._process(0.001)
	assert_almost_eq(efeito.global_position.x, 10.0, 0.01, "default sem seguir_x: x fixo")
	assert_almost_eq(outro.global_position.x, 30.0, 0.01, "seguir_x(null): x fixo")


# f774 T3 C1983 [mutacao]: `seguir` acompanha x E y do alvo (gecko sobe 40 px, o efeito sobe 40 px).
func test_c1983_seguir_acompanha_x_e_y_do_alvo() -> void:
	var gecko := _alvo_movel(Vector2(100, 200))
	var efeito := EfeitoOneShot.disparar(_container, "brilho", Vector2(110, 180))
	efeito.seguir(gecko, Vector2(10, -20))
	assert_eq(efeito.global_position, Vector2(110, 180), "C1983: seguir mantem o ponto de nascimento (alvo + deslocamento)")
	for i in 10:
		gecko.position += Vector2(1.5, -4.0)
		efeito._process(0.001)
	assert_almost_eq(gecko.global_position.y, 160.0, 0.01, "setup: o gecko subiu 40 px")
	assert_almost_eq(efeito.global_position.y, 140.0, 0.01, "C1983: o efeito subiu os mesmos 40 px (y acompanha)")
	assert_almost_eq(efeito.global_position.x, 125.0, 0.01, "C1983: e andou os mesmos 15 px em x")
	assert_eq(efeito.global_position - gecko.global_position, Vector2(10, -20), "C1983: deslocamento relativo intacto")


# f774 T3 C1983 [mutacao]: a rolagem da Stage (efeitos.position.y += scroll) nao soma o deslocamento em dobro.
func test_c1983_com_a_rolagem_do_container_nao_soma_deslocamento_em_dobro() -> void:
	var gecko := _alvo_movel(Vector2(100, 200))
	var efeito := EfeitoOneShot.disparar(_container, "brilho", Vector2(100, 180))
	efeito.seguir(gecko, Vector2(0, -20))
	for i in 12:
		_container.position.y += 2.0
		efeito._process(0.001)
	assert_almost_eq(_container.position.y, 24.0, 0.01, "setup: o container rolou 24 px")
	assert_eq(efeito.global_position - gecko.global_position, Vector2(0, -20), "C1983: gecko parado e container rolando: o efeito fica no mesmo lugar do gecko")
	for i in 12:
		_container.position.y += 2.0
		gecko.position.y += 2.0
		efeito._process(0.001)
	assert_eq(efeito.global_position - gecko.global_position, Vector2(0, -20), "C1983: gecko e container rolando juntos: sem deslocamento em dobro")


# f774 T3 C1985: alvo liberado (free ou queue_free): sem erro, o efeito para de seguir e termina.
func test_c1985_seguir_com_alvo_liberado_nao_da_erro_e_o_efeito_termina() -> void:
	var gecko := Node2D.new()
	_container.add_child(gecko)
	var efeito := EfeitoOneShot.disparar(_container, "brilho", Vector2(10, 0))
	efeito.seguir(gecko, Vector2.ZERO)
	gecko.position.y -= 30.0
	efeito._process(0.001)
	gecko.free()
	var parado: Vector2 = efeito.global_position
	for i in 10:
		efeito._process(0.001)
	assert_eq(efeito.global_position, parado, "C1985: alvo liberado: o efeito fica onde estava")
	_avancar(efeito, 6)
	await get_tree().process_frame
	assert_false(is_instance_valid(efeito), "C1985: o clipe termina e o efeito se libera")
	var gecko2 := _alvo_movel(Vector2(0, 0))
	var efeito2 := EfeitoOneShot.disparar(_container, "brilho", Vector2(0, 0))
	efeito2.seguir(gecko2, Vector2.ZERO)
	gecko2.queue_free()
	gecko2.position.y -= 40.0
	efeito2._process(0.001)
	assert_eq(efeito2.global_position, Vector2(0, 0), "C1985: alvo marcado queue_free: nao segue")
	var nulo := EfeitoOneShot.disparar(_container, "brilho", Vector2(5, 5))
	nulo.seguir(null, Vector2(9, 9))
	nulo._process(0.001)
	assert_eq(nulo.global_position, Vector2(5, 5), "C1985: seguir(null) = fixo, sem erro")
	_avancar(efeito2, 6)
	await get_tree().process_frame
	assert_false(is_instance_valid(efeito2), "C1985: o clipe do marcado termina")


# f774 T3: o efeito reservado (pocao) nao conta no teto de 12 nem aparece em `vivos`.
func test_disparar_reservado_nao_conta_no_teto_de_vivos() -> void:
	for i in 12:
		EfeitoOneShot.disparar(_container, "poeira", Vector2(i, 0))
	var extra := EfeitoOneShot.disparar_reservado(_container, "brilho", Vector2(0, 0))
	assert_not_null(extra, "o reservado nasce com o teto cheio")
	assert_eq(EfeitoOneShot.vivos(_container), 12, "vivos nao conta o reservado")
	assert_null(EfeitoOneShot.disparar(_container, "poeira", Vector2.ZERO), "o teto dos demais segue em 12")
	assert_null(EfeitoOneShot.disparar_reservado(null, "brilho", Vector2.ZERO), "container null: sem crash")


func test_efeito_nao_e_filho_direto_da_stage() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(360, 640)
	add_child_autofree(sv)
	var stage: Node = load(STAGE).instantiate()
	Global.tutorial_visto_espelho = true
	sv.add_child(stage)
	stage.get_node("ScrollLevel").set_physics_process(false)
	stage.get_node("Node2D/Player").set_physics_process(false)
	stage.set_physics_process(false)
	await wait_process_frames(1)
	var efeitos: Node2D = stage.efeitos
	assert_not_null(efeitos, "a Stage cria o no Efeitos")
	assert_eq(efeitos.name, &"Efeitos", "no se chama Efeitos")
	var efeito := EfeitoOneShot.disparar(efeitos, "brilho", Vector2(50, 50))
	assert_not_null(efeito, "efeito vivo")
	assert_ne(efeito.get_parent(), stage, "efeito nao e filho direto da Stage")
	assert_eq(stage.get_child(stage.get_child_count() - 1), stage.apelido_dialogo, "o dialogo de apelido segue o ultimo filho")
	Global.iniciado = false
