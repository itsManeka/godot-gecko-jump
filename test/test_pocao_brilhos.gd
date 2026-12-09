extends GutTest

# f774 T3 (C1981, C1982, C1984): emissor `PocaoBrilhos` dos brilhos da pocao em volta do gecko. Gecko falso (Node2D com
# position mutavel) e container `Efeitos` de teste; os efeitos avancam por `_process` a mao (determinista). Os literais
# esperados (periodo 0,15 s, teto 4, tabela de posicoes) vem do plano, nunca lidos das constantes testadas.
# C1983 e C1985 (`EfeitoOneShot.seguir`) vivem em test_efeito_oneshot.gd.

const PERIODO := 0.15
const GECKO_POS := Vector2(180.0, 400.0)
# As 3 primeiras posicoes da tabela (relativas ao gecko) e a 1a de novo apos as 8 da tabela
const TABELA_INICIAL: Array[Vector2] = [Vector2(-26.0, -24.0), Vector2(24.0, -30.0), Vector2(28.0, 8.0)]
const TAMANHO_TABELA := 8

var _container: Node2D
var _gecko: Node2D
var _pocao: PocaoBrilhos


func before_each() -> void:
	get_tree().paused = false
	_container = Node2D.new()
	add_child_autofree(_container)
	_gecko = Node2D.new()
	_gecko.position = GECKO_POS
	add_child_autofree(_gecko)
	_pocao = PocaoBrilhos.new()


func after_each() -> void:
	get_tree().paused = false


# Termina o clipe de todos os efeitos do container (6 quadros de 60 ms)
func _terminar_todos() -> void:
	for filho in _container.get_children():
		if filho is EfeitoOneShot and is_instance_valid(filho):
			for i in 6:
				if is_instance_valid(filho):
					filho._process(0.06)


func _novo_brilho() -> EfeitoOneShot:
	return _container.get_child(_container.get_child_count() - 1) as EfeitoOneShot


# Dispara `n` brilhos, um por periodo, terminando os efeitos entre um e outro; devolve o deslocamento de cada um
# em relacao ao gecko.
func _sequencia(n: int) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	for i in n:
		_pocao.avancar(PERIODO, true, _gecko, _container)
		saida.append(_novo_brilho().global_position - _gecko.global_position)
		_terminar_todos()
	return saida


# C1981 [mutacao]
func test_c1981_cadencia_constante_k_periodos_somados_dao_k_disparos() -> void:
	_pocao.avancar(0.14, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 0, "C1981: 0,14 s ainda nao e um periodo (0 disparos)")
	_pocao.avancar(0.01, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 1, "C1981: 0,15 s = 1 disparo")
	_pocao.avancar(0.05, true, _gecko, _container)
	_pocao.avancar(0.05, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 1, "C1981: 0,10 s depois do disparo ainda nao dispara")
	_pocao.avancar(0.05, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 2, "C1981: 0,15 s depois, o 2o disparo")
	var outra := PocaoBrilhos.new()
	var container2 := Node2D.new()
	add_child_autofree(container2)
	for i in 10:
		outra.avancar(0.05, true, _gecko, container2)
	assert_eq(container2.get_child_count(), 3, "C1981: 10 avancos de 0,05 s (0,5 s) = 3 periodos = 3 disparos")


# C1981 [mutacao]
func test_c1981_posicoes_saem_da_tabela_fixa_em_indice_ciclico_e_repetem_em_2_execucoes() -> void:
	var primeira: Array[Vector2] = _sequencia(TAMANHO_TABELA + 2)
	for i in TABELA_INICIAL.size():
		assert_eq(primeira[i], TABELA_INICIAL[i], "C1981: disparo %d na posicao %d da tabela" % [i, i])
	assert_eq(primeira[TAMANHO_TABELA], primeira[0], "C1981: apos a tabela inteira o indice volta ao 1o")
	assert_eq(primeira[TAMANHO_TABELA + 1], primeira[1], "C1981: e segue ciclico")
	assert_ne(primeira[1], primeira[0], "C1981: posicoes consecutivas diferem")
	_pocao = PocaoBrilhos.new()
	for filho in _container.get_children():
		filho.free()
	var segunda: Array[Vector2] = _sequencia(TAMANHO_TABELA + 2)
	assert_eq(str(segunda), str(primeira), "C1981: mesma sequencia em 2 execucoes (sem rng)")


# C1982 [mutacao]
func test_c1982_no_maximo_4_vivos_de_pocao_e_o_pouso_nasce_com_o_teto_cheio() -> void:
	_pocao.avancar(3.0, true, _gecko, _container)
	assert_eq(_pocao.vivos(), 4, "C1982: 20 periodos de uma vez = no maximo 4 vivos de pocao")
	assert_eq(_container.get_child_count(), 4, "C1982: so 4 brilhos no container")
	for i in 10:
		assert_not_null(EfeitoOneShot.disparar(_container, "poeira", Vector2(i, 0)), "C1982: poeira %d nasce" % i)
	assert_not_null(EfeitoOneShot.disparar(_container, "poeira", Vector2(0, 50)), "C1982: a poeira do pouso nasce com os 4 de pocao vivos")
	assert_not_null(EfeitoOneShot.disparar(_container, "brilho", Vector2(0, 50)), "C1982: o brilho do pouso nasce (12o vivo do teto)")
	assert_null(EfeitoOneShot.disparar(_container, "poeira", Vector2(0, 60)), "C1982: o teto de 12 dos demais efeitos segue valendo")
	assert_eq(EfeitoOneShot.vivos(_container), 12, "C1982: os 4 brilhos da pocao ficam fora da conta do teto")
	assert_eq(_pocao.vivos(), 4, "C1982: e a pocao segue com 4")


# C1982 [mutacao]
func test_c1982_vaga_reaberta_por_brilho_terminado_deixa_nascer_o_proximo() -> void:
	_pocao.avancar(3.0, true, _gecko, _container)
	assert_eq(_pocao.vivos(), 4, "setup: 4 vivos de pocao")
	var primeiro := _container.get_child(0) as EfeitoOneShot
	for i in 6:
		primeiro._process(0.06)
	assert_eq(_pocao.vivos(), 3, "C1982: o brilho terminado sai da conta da pocao")
	_pocao.avancar(PERIODO, true, _gecko, _container)
	assert_eq(_pocao.vivos(), 4, "C1982: a vaga aberta recebe o proximo disparo")


# C1984 [mutacao]
func test_c1984_desligar_para_de_disparar_e_os_vivos_terminam_o_clipe() -> void:
	_pocao.avancar(0.3, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 2, "setup: 2 brilhos vivos")
	_pocao.avancar(1.0, false, _gecko, _container)
	assert_eq(_container.get_child_count(), 2, "C1984: desligada nao dispara")
	assert_eq(_pocao.vivos(), 2, "C1984: os vivos nao somem de imediato")
	var vivo := _container.get_child(0) as EfeitoOneShot
	assert_false(vivo.is_queued_for_deletion(), "C1984: o brilho segue vivo no clipe")
	for i in 3:
		vivo._process(0.06)
	assert_eq(vivo.quadro_atual(), 3, "C1984: o clipe segue avancando depois de desligar")
	_terminar_todos()
	await get_tree().process_frame
	assert_eq(_container.get_child_count(), 0, "C1984: terminado o clipe os brilhos se liberam")
	assert_eq(_pocao.vivos(), 0, "C1984: nenhum vivo de pocao")


# C1984 [mutacao]
func test_c1984_delta_zero_na_pausa_nao_dispara_nem_anima() -> void:
	_pocao.avancar(0.14, true, _gecko, _container)
	_pocao.avancar(0.0, true, _gecko, _container)
	_pocao.avancar(0.0, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 0, "C1984: delta 0 nao dispara")
	_pocao.avancar(0.01, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 1, "C1984: o delta 0 nao perdeu nem somou tempo (0,14 + 0,01 = 1 disparo)")
	var brilho := _novo_brilho()
	brilho._process(0.0)
	assert_eq(brilho.quadro_atual(), 0, "C1984: delta 0 nao anima o clipe")
	_pocao.avancar(0.0, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 1, "C1984: delta 0 nao dispara de novo")


func test_religar_a_pocao_recomeca_a_tabela_do_inicio() -> void:
	var antes := _sequencia(2)
	_pocao.avancar(0.5, false, _gecko, _container)
	var depois := _sequencia(1)
	assert_eq(antes.size(), 2, "setup: 2 disparos antes")
	assert_eq(depois[0], TABELA_INICIAL[0], "religar recomeca na 1a posicao da tabela")


func test_alvo_ou_container_nulo_nao_quebra() -> void:
	_pocao.avancar(0.5, true, null, _container)
	assert_eq(_container.get_child_count(), 0, "alvo null: nada dispara, sem erro")
	_pocao.avancar(0.5, true, _gecko, null)
	assert_eq(_container.get_child_count(), 0, "container null: nada dispara, sem erro")
	_gecko.queue_free()
	_pocao.avancar(0.5, true, _gecko, _container)
	assert_eq(_container.get_child_count(), 0, "alvo marcado para liberar: nao dispara, sem erro")
