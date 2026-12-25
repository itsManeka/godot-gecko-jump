extends GutTest

# Observador de partida: limiar que alcancou cada estagio e instante em que cada mecanica apareceu na tela.
# Curva de mesa propria (plato 100 pontos / 200 s, estagios em 0.0, 0.25, 0.5 e 1.0): nao le o .tres de producao.
# As plataformas vem do gerador real (RunningPlatforms) e sao posicionadas a mao dentro/fora da janela 360x640.

const GERADOR_SCENE := "res://scenes/RunningPlatforms.tscn"
const PLATAFORMA_SCENE := "res://scenes/Platform.tscn"
const STAGE_SCENE := "res://scenes/Stage.tscn"
const Y_VISIVEL := 100.0
const Y_ACIMA := -200.0
const Y_ABAIXO := 900.0
const TICKS_DA_STAGE := 240

var _cor_original: Enums.COLOR
var _progresso_original: float
var _tutorial_original: bool


func before_each() -> void:
	PlatformModifiers.restaurar_padrao()
	_cor_original = Global.cor_gecko
	_progresso_original = Global.progresso_inicial
	_tutorial_original = Global.tutorial_visto_espelho
	# Sem a aula, o Play abre a partida de verdade (e nao o palco)
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.sem_derrota = false
	Global.set_iniciado(true)


func after_each() -> void:
	PlatformModifiers.restaurar_padrao()
	Global.cor_gecko = _cor_original
	Global.progresso_inicial = _progresso_original
	Global.tutorial_visto_espelho = _tutorial_original
	Input.action_release("jump")
	Global.platforms = []
	Global.sem_derrota = false
	Global.set_iniciado(false)
	randomize()


func _curva() -> DifficultyCurve:
	var curva := DifficultyCurve.new()
	curva.pontos_plato = 100.0
	curva.segundos_plato = 200.0
	for inicio in [0.0, 0.25, 0.5, 1.0]:
		var estagio := DifficultyStage.new()
		estagio.progresso_inicio = inicio
		curva.estagios.append(estagio)
	return curva


# Curva de 1 estagio que lista `mecanicas`; `dose` 0.0 = o estagio lista mas nenhuma plataforma recebe o efeito
func _estado_com(mecanicas: Array[StringName], dose: float = 1.0) -> DifficultyState:
	var estagio := DifficultyStage.new()
	estagio.mecanicas = mecanicas
	estagio.largura_plataforma = 88.0 if dose > 0.0 else DifficultyStage.LARGURA_PLATAFORMA_PADRAO
	estagio.proporcao_que_caem = dose
	estagio.proporcao_cicladoras = dose
	estagio.proporcao_oscilantes = dose
	estagio.proporcao_vai_e_vem = 0.5
	estagio.amplitude_movimento = 30.0
	estagio.proporcao_piscantes = dose
	estagio.variacao_speed_linha = 0.3 * dose
	var curva := DifficultyCurve.new()
	curva.estagios = [estagio]
	return DifficultyState.new(curva)


func _gerador(tipo: Enums.PLATFORM_TYPE, estado: DifficultyState, y: float = Y_VISIVEL) -> Node2D:
	var gerador: Node2D = load(GERADOR_SCENE).instantiate()
	gerador.platform_type = tipo
	gerador.dificuldade = estado
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	gerador.rng = rng
	gerador.position = Vector2(0, y)
	add_child_autofree(gerador)
	return gerador


func _todas() -> Array[StringName]:
	return [
		PlatformModifiers.PLATAFORMAS_MENORES,
		PlatformModifiers.PLATAFORMAS_QUE_CAEM,
		PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR,
		PlatformModifiers.SPEED_POR_LINHA,
		PlatformModifiers.MOVIMENTO_SENO,
		PlatformModifiers.MOVIMENTO_VAI_E_VEM,
		PlatformModifiers.PLATAFORMAS_QUE_PISCAM,
	]


# Gera uma linha movel so com `mecanica` e devolve o observador depois de um quadro observado (7 pontos aos 12 s)
func _observar_linha_com(mecanica: StringName) -> ObservadorPartida:
	var lista: Array[StringName] = [mecanica]
	_gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(lista))
	var observador := ObservadorPartida.new(_curva())
	observador.observar(7, 12.0, Global.platforms)
	return observador


func _estreia(observador: ObservadorPartida, mecanica: StringName) -> Dictionary:
	return observador.mecanicas.get(mecanica, {})


func test_limiar_por_pontos_anota_o_estagio_alcancado() -> void:
	var observador := ObservadorPartida.new(_curva())
	observador.observar(25, 10.0, [])
	var estagio: Dictionary = observador.estagios.get(1, {})
	assert_eq(estagio.get("limiar", &""), &"pontos", "estagio 1 por pontos")
	assert_eq(estagio.get("pontos", -1), 25, "estagio 1 com os pontos do instante")
	assert_eq(estagio.get("segundos", -1.0), 10.0, "estagio 1 com os segundos do instante")
	assert_false(observador.estagios.has(2), "estagio 2 nao alcancado fica sem entrada")


func test_limiar_por_tempo_anota_o_estagio_alcancado() -> void:
	var observador := ObservadorPartida.new(_curva())
	observador.observar(3, 50.0, [])
	var estagio: Dictionary = observador.estagios.get(1, {})
	assert_eq(estagio.get("limiar", &""), &"tempo", "estagio 1 por tempo")
	assert_eq(estagio.get("pontos", -1), 3, "estagio 1 com os pontos do instante")
	assert_eq(estagio.get("segundos", -1.0), 50.0, "estagio 1 com os segundos do instante")


func test_empate_de_pontos_e_tempo_conta_como_pontos() -> void:
	var observador := ObservadorPartida.new(_curva())
	observador.observar(25, 50.0, [])
	assert_eq(observador.estagios.get(1, {}).get("limiar"), &"pontos", "empate = pontos")


func test_salto_de_estagios_anota_todos_e_nao_regrava() -> void:
	var observador := ObservadorPartida.new(_curva())
	observador.observar(0, 0.0, [])
	observador.observar(60, 20.0, [])
	observador.observar(80, 130.0, [])
	assert_eq(observador.estagios.get(1, {}).get("segundos", -1.0), 20.0, "estagio 1 no instante do salto")
	assert_eq(observador.estagios.get(2, {}).get("segundos", -1.0), 20.0, "estagio 2 no mesmo instante")
	assert_eq(observador.estagios.get(1, {}).get("pontos", -1), 60, "estagio 1 com os pontos do salto")
	assert_eq(observador.estagios.get(2, {}).get("pontos", -1), 60, "estagio 2 com os pontos do salto")
	assert_eq(observador.estagios.size(), 2, "estagios 1 e 2 apenas")


func test_plataformas_menores_visivel_anota_estreia() -> void:
	var observador := _observar_linha_com(PlatformModifiers.PLATAFORMAS_MENORES)
	var estreia := _estreia(observador, PlatformModifiers.PLATAFORMAS_MENORES)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "plataformas menores estreia aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "plataformas menores estreia com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so plataformas menores")


func test_plataforma_que_racha_conta_antes_do_pouso() -> void:
	var observador := _observar_linha_com(PlatformModifiers.PLATAFORMAS_QUE_CAEM)
	var estreia := _estreia(observador, PlatformModifiers.PLATAFORMAS_QUE_CAEM)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "racha conta sem pouso, aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "racha conta com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so plataformas que caem")


func test_cicladora_visivel_anota_estreia() -> void:
	var observador := _observar_linha_com(PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR)
	var estreia := _estreia(observador, PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "cicladora estreia aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "cicladora estreia com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so cicladora")


func test_speed_por_linha_so_conta_em_linha_movel() -> void:
	var lista: Array[StringName] = [PlatformModifiers.SPEED_POR_LINHA]
	var observador := ObservadorPartida.new(_curva())
	_gerador(Enums.PLATFORM_TYPE.STATIC, _estado_com(lista))
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.size(), 0, "linha estatica nao anota speed_por_linha")
	_gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(lista))
	observador.observar(7, 12.0, Global.platforms)
	var estreia := _estreia(observador, PlatformModifiers.SPEED_POR_LINHA)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "linha movel anota speed_por_linha aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "linha movel anota speed_por_linha com 7 pontos")


func test_movimento_seno_visivel_anota_so_seno() -> void:
	var observador := _observar_linha_com(PlatformModifiers.MOVIMENTO_SENO)
	var estreia := _estreia(observador, PlatformModifiers.MOVIMENTO_SENO)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "seno estreia aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "seno estreia com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so movimento_seno")


func test_movimento_vai_e_vem_visivel_anota_so_vai_e_vem() -> void:
	var observador := _observar_linha_com(PlatformModifiers.MOVIMENTO_VAI_E_VEM)
	var estreia := _estreia(observador, PlatformModifiers.MOVIMENTO_VAI_E_VEM)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "vai-e-vem estreia aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "vai-e-vem estreia com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so movimento_vai_e_vem")


func test_piscante_visivel_anota_estreia() -> void:
	var observador := _observar_linha_com(PlatformModifiers.PLATAFORMAS_QUE_PISCAM)
	var estreia := _estreia(observador, PlatformModifiers.PLATAFORMAS_QUE_PISCAM)
	assert_eq(estreia.get("segundos", -1.0), 12.0, "piscante estreia aos 12 s")
	assert_eq(estreia.get("pontos", -1), 7, "piscante estreia com 7 pontos")
	assert_eq(observador.mecanicas.size(), 1, "so plataformas que piscam")


func test_fora_da_tela_sem_partida_e_dose_zero_nao_contam() -> void:
	var observador := ObservadorPartida.new(_curva())
	var acima := _gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(_todas()), Y_ACIMA)
	_gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(_todas()), Y_ABAIXO)
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.size(), 0, "fora da area visivel nao conta")

	_gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(_todas(), 0.0))
	_gerador(Enums.PLATFORM_TYPE.STATIC, _estado_com(_todas(), 0.0))
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.size(), 0, "estagio que lista a mecanica com dose 0 nao conta")

	acima.position.y = Y_VISIVEL
	Global.set_iniciado(false)
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.size(), 0, "partida nao iniciada nao conta")

	Global.set_iniciado(true)
	observador.observar(1, 2.0, Global.platforms)
	assert_gt(observador.mecanicas.size(), 0, "controle: a mesma plataforma, dentro da area, anota")


func test_plataforma_do_palco_da_aula_nao_conta() -> void:
	var plataforma: Platform = load(PLATAFORMA_SCENE).instantiate()
	plataforma.acrescentar_modificador(PlatformCrumble.new())
	plataforma.set_meta(PalcoDaAula.META_ID, "base")
	plataforma.position = Vector2(180, Y_VISIVEL)
	add_child_autofree(plataforma)
	var observador := ObservadorPartida.new(_curva())
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.size(), 0, "plataforma do palco nao conta")

	plataforma.remove_meta(PalcoDaAula.META_ID)
	observador.observar(1, 2.0, Global.platforms)
	assert_eq(observador.mecanicas.keys(), [PlatformModifiers.PLATAFORMAS_QUE_CAEM], "controle: fora do palco anota")


# Roda a Stage real por um numero fixo de ticks e devolve a foto do mundo e o proximo sorteio global
func _rodar_stage(com_observador: bool) -> Dictionary:
	Global.platforms = []
	Global.set_iniciado(false)
	# Todas as mecanicas ligadas desde o inicio
	Global.progresso_inicial = 1.0
	seed(4242)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.semente_partida = 4242
	add_child(stage)
	await wait_process_frames(2)
	stage._on_Play_button_down()
	# Pulo segurado: o gecko sobe e as linhas novas entram na tela
	Input.action_press("jump")
	var observador := ObservadorPartida.new(_curva())
	for tick in range(TICKS_DA_STAGE):
		await get_tree().physics_frame
		if com_observador:
			observador.observar(stage.points, stage.tempo_partida, Global.platforms)
	var foto: Array = []
	for plataforma in Global.platforms:
		var modificadores: Array = []
		for modificador in plataforma._modificadores:
			modificadores.append(modificador.get_script().resource_path.get_file())
		foto.append([int(plataforma.color), plataforma.global_position.snapped(Vector2(0.01, 0.01)), modificadores])
	Input.action_release("jump")
	var resultado := {"foto": foto, "sorteio": randi(), "vistas": observador.mecanicas.size()}
	remove_child(stage)
	stage.queue_free()
	await get_tree().process_frame
	return resultado


func test_observador_nao_altera_a_partida() -> void:
	var sem: Dictionary = await _rodar_stage(false)
	var com: Dictionary = await _rodar_stage(true)
	assert_gt(com["vistas"], 0, "controle: o observador viu mecanicas na Stage real")
	assert_gt(sem["foto"].size(), 0, "a Stage tem plataformas")
	assert_eq(str(com["foto"]), str(sem["foto"]), "mesmas cores, posicoes e modificadores")
	assert_eq(com["sorteio"], sem["sorteio"], "mesmo proximo randi()")


# Conta quantas plataformas o observador consultou
class ObservadorContador:
	extends ObservadorPartida
	var consultas: int = 0

	func _conta(plataforma: Platform) -> bool:
		consultas += 1
		return super(plataforma)


# Guarda o que a Stage entregou a cada chamada de observar()
class ObservadorDaStage:
	extends ObservadorPartida
	var entregues: Array = []

	func observar(pontos: int, segundos: float, plataformas: Array) -> void:
		entregues.append(plataformas.size())
		super(pontos, segundos, plataformas)


func _marcar_todas_vistas(observador: ObservadorPartida) -> void:
	for mecanica in _todas():
		observador.mecanicas[mecanica] = {"segundos": 1.0, "pontos": 1}


# Stage real parada (sem tick proprio) com o observador espiao e ao menos uma plataforma viva
func _stage_com_espiao() -> Node:
	Global.set_iniciado(false)
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_process_frames(2)
	stage.set_physics_process(false)
	stage.observador = ObservadorDaStage.new(_curva())
	return stage


func test_mecanicas_conhecidas_sao_as_do_registro_de_modificadores() -> void:
	assert_eq(ObservadorPartida.MECANICAS_CONHECIDAS.size(), PlatformModifiers._padrao().size(), "mesmo tamanho")
	for nome in PlatformModifiers._padrao():
		assert_has(ObservadorPartida.MECANICAS_CONHECIDAS, nome, "conhecida: %s" % nome)


func test_com_todas_vistas_nao_consulta_plataforma_e_ainda_anota_estagio() -> void:
	_gerador(Enums.PLATFORM_TYPE.MOVE_TO_LEFT, _estado_com(_todas()))
	var observador := ObservadorContador.new(_curva())
	observador.observar(1, 2.0, Global.platforms)
	assert_gt(observador.consultas, 0, "controle: antes de ver todas, consulta")
	_marcar_todas_vistas(observador)
	observador.consultas = 0
	observador.observar(25, 10.0, Global.platforms)
	assert_eq(observador.consultas, 0, "com todas vistas nenhuma plataforma e consultada")
	assert_eq(observador.estagios.get(1, {}).get("pontos", -1), 25, "o estagio seguinte ainda e anotado")


func test_stage_sem_partida_iniciada_nao_chama_o_observador() -> void:
	var stage: Node = await _stage_com_espiao()
	Global.set_iniciado(false)
	stage._observar_partida()
	assert_eq(stage.observador.entregues, [], "sem partida iniciada nada e montado nem observado")
	Global.set_iniciado(true)
	stage._observar_partida()
	assert_eq(stage.observador.entregues.size(), 1, "controle: com a partida iniciada observa")


func test_stage_com_todas_vistas_nao_monta_a_lista_e_segue_observando_estagios() -> void:
	var stage: Node = await _stage_com_espiao()
	Global.set_iniciado(true)
	stage._observar_partida()
	var antes: int = stage.observador.entregues.back()
	assert_gt(antes, 0, "controle: a Stage entrega as plataformas vivas")
	_marcar_todas_vistas(stage.observador)
	stage.points = 60
	stage._observar_partida()
	assert_eq(stage.observador.entregues.back(), 0, "com todas vistas a lista nao e montada")
	assert_eq(stage.observador.estagios.get(2, {}).get("pontos", -1), 60, "estagio anotado sem a lista")
