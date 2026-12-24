extends GutTest

# Curva de dificuldade injetavel por Stage, identificador da curva e bioma por estagio. Stage real em SubViewport
# 360x640 com a fisica desligada; os testes dirigem pontos e ticks a mao.
const STAGE := "res://scenes/Stage.tscn"
const CURVA_PRODUCAO := "res://ressources/curva_dificuldade.tres"
const PONTOS_PLATO := 100.0
const SEGUNDOS_PLATO := 200.0
# Pontos que levam a cada estagio da curva de mesa (progresso 0, 0.1, 0.2, 0.4, 0.6, 0.8)
const INICIOS: Array[float] = [0.0, 0.1, 0.2, 0.4, 0.6, 0.8]
const BIOMAS: Array[int] = [0, 0, 0, 1, 2, 3]


class SpyFrame:
	extends LevelUpFrame
	var pulsos: Array[int] = []

	func pulsar(n: int) -> void:
		pulsos.append(n)
		super.pulsar(n)


class SpyAudio:
	extends Node
	var plays: int = 0
	var playing: bool = false

	func play() -> void:
		plays += 1

	func stop() -> void:
		pass


var _stage: Node
var _moldura: SpyFrame
var _som: SpyAudio


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.progresso_inicial = 0.0
	MusicManager.definir_estagio(0)
	MusicManager.definir_pausado(false)


func after_each() -> void:
	if is_instance_valid(_stage):
		(_stage.get_node("Node2D/Player")).end = true
	Global.platforms = []
	Global.iniciado = false
	Global.progresso_inicial = 0.0
	MusicManager.definir_estagio(0)


func _curva(biomas: Array[int], identificador: String = "mesa", scroll_base: float = 10.0) -> DifficultyCurve:
	var curva := DifficultyCurve.new()
	curva.identificador = identificador
	curva.pontos_plato = PONTOS_PLATO
	curva.segundos_plato = SEGUNDOS_PLATO
	for i in range(biomas.size()):
		var estagio := DifficultyStage.new()
		estagio.progresso_inicio = INICIOS[i]
		estagio.scroll = scroll_base + i
		estagio.bioma = biomas[i]
		curva.estagios.append(estagio)
	return curva


# curva null = a Stage nao recebe atribuicao
func _spawn(curva: DifficultyCurve) -> Node:
	var sv := SubViewport.new()
	sv.size = Vector2i(360, 640)
	add_child_autofree(sv)
	var stage: Node = load(STAGE).instantiate()
	stage.regra = ClassicoRule.new()
	if curva != null:
		stage.curva_dificuldade = curva
	sv.add_child(stage)
	(stage.get_node("ScrollLevel") as ScrollLevel).set_physics_process(false)
	stage.get_node("Node2D/Player").set_physics_process(false)
	stage.set_physics_process(false)
	_moldura = SpyFrame.new()
	stage.add_child(_moldura)
	stage.level_up_frame = _moldura
	_som = SpyAudio.new()
	stage.add_child(_som)
	stage.stageupaudio = _som
	_stage = stage
	return stage


# Play e 1a observacao (a linha de base do sinal de subida nasce no estagio vigente)
func _iniciar() -> void:
	_stage._on_Play_button_down()
	_pontuar(0)


func _pontuar(pontos: int) -> void:
	_stage.dificuldade.set_pontos(pontos)
	_stage._physics_process(0.01)


# Argumento do 1o pulsar da moldura; -1 = nenhum
func _primeiro_pulso() -> int:
	return _moldura.pulsos[0] if _moldura.pulsos.size() > 0 else -1


func _estagio_publicado() -> int:
	return int((_stage.ultimo_estado["dificuldade"] as Dictionary)["estagio"])


func test_c5334_curva_atribuida_antes_do_add_child_vale_na_stage_sem_contaminar_a_seguinte() -> void:
	var primeira := _curva(BIOMAS, "mesa-a", 10.0)
	var segunda := _curva([0, 1] as Array[int], "mesa-b", 70.0)
	var a: Node = _spawn(primeira)
	a.dificuldade.set_pontos(40)
	assert_eq(a.dificuldade.estagio(), 3, "a: estagio sai da curva mesa-a")
	assert_almost_eq(a.dificuldade.snapshot().get_scroll(), 13.0, 0.001, "a: snapshot sai da curva mesa-a")
	var b: Node = _spawn(segunda)
	b.dificuldade.set_pontos(40)
	assert_eq(b.dificuldade.estagio(), 1, "b: estagio sai da curva mesa-b")
	assert_almost_eq(b.dificuldade.snapshot().get_scroll(), 71.0, 0.001, "b: snapshot sai da curva mesa-b")
	assert_eq(b.curva_dificuldade.identificador, "mesa-b", "b: identificador da propria curva")
	assert_almost_eq(a.dificuldade.snapshot().get_scroll(), 13.0, 0.001, "a: segue na curva mesa-a")


func test_c5335_sem_atribuicao_vale_a_curva_de_producao_atual_1() -> void:
	var stage: Node = _spawn(null)
	assert_same(stage.curva_dificuldade, load(CURVA_PRODUCAO), "a curva e o recurso de producao")
	# O titulo cita a curva de quando o teste nasceu; a producao hoje e a c-escada-suave-1
	assert_eq((stage.curva_dificuldade as DifficultyCurve).identificador, "c-escada-suave-1", "identificador da producao")
	stage.dificuldade.set_pontos(120)
	assert_eq(stage.dificuldade.estagio(), 8, "estagio pela curva de producao")


func test_c5336_bioma_nao_declarado_e_o_indice_e_declarado_vale_inclusive_zero() -> void:
	var estado := DifficultyState.new(_curva([-1, -1, 0, 3] as Array[int]))
	assert_eq(estado.bioma(), 0, "estagio 0 sem bioma = 0")
	estado.set_pontos(10)
	assert_eq(estado.bioma(), 1, "estagio 1 sem bioma = indice 1")
	estado.set_pontos(20)
	assert_eq(estado.bioma(), 0, "estagio 2 declara bioma 0")
	estado.set_pontos(40)
	assert_eq(estado.bioma(), 3, "estagio 3 declara bioma 3")
	assert_eq(DifficultyStage.new().bioma, -1, "padrao do estagio e nao declarado")


func test_c5337_subida_no_mesmo_bioma_nao_avisa_mas_publica_o_estagio() -> void:
	_spawn(_curva(BIOMAS))
	_iniciar()
	var trocas: int = MusicManager.trocas()
	for passo: Array in [[10, 1], [20, 2]]:
		_pontuar(passo[0])
		assert_eq(_estagio_publicado(), passo[1], "estagio publicado %d" % passo[1])
		assert_eq(_stage.fundo.bioma, 0, "fundo segue no bioma 0 no estagio %d" % passo[1])
		assert_false(_stage.fundo.crossfade_ativo(), "sem crossfade no estagio %d" % passo[1])
	assert_eq(MusicManager.trocas(), trocas, "nenhuma troca de musica")
	assert_eq(_moldura.pulsos.size(), 0, "moldura nao pulsa")
	assert_eq(_som.plays, 0, "som de subida nao toca")


func test_c5338_entrada_em_bioma_novo_troca_fundo_e_musica_e_avisa() -> void:
	_spawn(_curva(BIOMAS))
	_iniciar()
	_pontuar(10)
	_pontuar(20)
	_pontuar(40)
	assert_eq(_estagio_publicado(), 3, "estagio 3 publicado")
	assert_eq(_stage.fundo.bioma, 1, "fundo no bioma 1")
	assert_eq(MusicManager.estagio_atual(), 1, "musica no clipe 1")
	assert_eq(_moldura.pulsos.size(), 1, "moldura recebe 1 pulsar")
	assert_eq(_primeiro_pulso(), 1, "moldura pulsa 1 vez, nao 3")
	assert_eq(_som.plays, 1, "som de subida toca")


func test_c5339_salto_que_cruza_dois_biomas_avisa_uma_vez_com_o_bioma_final() -> void:
	_spawn(_curva([0, 0, 0, 1, 1, 2] as Array[int]))
	_iniciar()
	_pontuar(80)
	assert_eq(_estagio_publicado(), 5, "salto do estagio 0 ao 5")
	assert_eq(_moldura.pulsos.size(), 1, "1 aviso so")
	assert_eq(_primeiro_pulso(), 2, "aviso com o bioma final")
	assert_eq(_som.plays, 1, "1 som")
	assert_eq(_stage.fundo.bioma, 2, "fundo no bioma final")
	assert_eq(MusicManager.estagio_atual(), 2, "musica no bioma final")


func test_c5340_partida_que_nasce_no_estagio_4_nasce_no_bioma_2_sem_aviso() -> void:
	Global.progresso_inicial = 0.6
	_spawn(_curva(BIOMAS))
	assert_eq(_stage.dificuldade.estagio(), 4, "pre-condicao: estagio 4")
	assert_eq(_stage.fundo.bioma, 2, "fundo nasce no bioma 2, nao no indice 4")
	assert_false(_stage.fundo.crossfade_ativo(), "sem crossfade")
	_iniciar()
	assert_eq(_moldura.pulsos.size(), 0, "sem aviso na moldura")
	assert_eq(_som.plays, 0, "sem som")


func test_partida_que_nasce_num_bioma_nao_avisa_ao_subir_dentro_dele() -> void:
	Global.progresso_inicial = 0.6
	_spawn(_curva([0, 0, 0, 1, 2, 2] as Array[int]))
	_iniciar()
	_pontuar(80)
	assert_eq(_estagio_publicado(), 5, "subiu ao estagio 5")
	assert_eq(_moldura.pulsos.size(), 0, "mesmo bioma: sem aviso")
	assert_eq(_som.plays, 0, "mesmo bioma: sem som")
