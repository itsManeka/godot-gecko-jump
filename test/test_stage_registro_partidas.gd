extends GutTest

# Ganchos do registro local de partidas na Stage real: motivos de encerramento, partidas excluidas, 1 gravacao por
# partida e valores do registro. Store em diretorio temporario, linha de log espiada e recarga da cena injetada.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const CAMINHO_DIARIO := "user://desafio_diario_test_suite.cfg"
const FLAGS: Array[String] = [
	"progresso_inicial", "power_up_inicial", "cor_inicial_nome", "tempo_inicial_s", "moldura_fixa", "moldura_lenta",
	"seed_forcada", "sem_derrota", "sem_rolagem", "modos_teste_habilitado", "dia_inicial",
]

var _dir: String = ""
var _linhas: Array[String] = []
var _stages: Array[Node] = []
var _originais: Dictionary = {}
var _modo_original: StringName


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_registro_stage_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_modo_original = Global.get_modo_jogo()
	_originais = {"tutorial_visto_espelho": Global.tutorial_visto_espelho}
	for flag: String in FLAGS:
		_originais[flag] = Global.get(flag)
	Global.progresso_inicial = 0.0
	Global.power_up_inicial = ""
	Global.cor_inicial_nome = ""
	Global.tempo_inicial_s = 0.0
	Global.moldura_fixa = false
	Global.moldura_lenta = false
	Global.seed_forcada = false
	Global.sem_derrota = false
	Global.sem_rolagem = false
	Global.modos_teste_habilitado = false
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	assert_false(Global.partida_de_debug(), "fixture: nenhuma flag de debug ligada")
	Global.tutorial_visto_espelho = true
	Global.aula_ao_nascer = false
	Global.platforms = []
	Global.iniciado = false
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	_linhas = []
	_stages = []


func after_each() -> void:
	get_tree().paused = false
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	for chave: String in _originais:
		Global.set(chave, _originais[chave])
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
	Global.aula_ao_nascer = false
	Global.set_modo_jogo(_modo_original, false)
	Global.platforms = []
	MusicManager.definir_pausado(false)
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


func _caminho() -> String:
	return _dir.path_join("registro.json")


func _stage(id: StringName = GameModes.ID_CLASSICO, curva: DifficultyCurve = null, semente: Variant = null) -> Node:
	Global.iniciado = false
	Global.platforms = []
	Global.set_modo_jogo(id, false)
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: pass
	var store := RegistroPartidas.new(_caminho())
	store.emissor = func(linha: String) -> void: _linhas.append(linha)
	stage.registro_partidas = store
	stage.curva_dificuldade = curva
	stage.semente_partida = semente
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	return stage


func _jogando(id: StringName = GameModes.ID_CLASSICO) -> Node:
	var stage := _stage(id)
	stage._on_Play_button_down()
	return stage


func _registros() -> Array:
	return RegistroPartidas.new(_caminho()).ler()


func _campo(chave: String, indice: int = 0) -> Variant:
	var registros := _registros()
	return (registros[indice] as Dictionary).get(chave) if registros.size() > indice else "sem registro"


func _cair(stage: Node) -> void:
	stage._encerrar_partida(stage.player)


func _sair(stage: Node) -> void:
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._sair_da_pausa()


# Curva de mesa: plato 100 pontos / 200 s, estagios em 0.0, 0.25, 0.5 e 1.0
func _curva_mesa() -> DifficultyCurve:
	var curva := DifficultyCurve.new()
	curva.identificador = "mesa-x"
	curva.pontos_plato = 100.0
	curva.segundos_plato = 200.0
	for inicio: float in [0.0, 0.25, 0.5, 1.0]:
		var estagio := DifficultyStage.new()
		estagio.progresso_inicio = inicio
		curva.estagios.append(estagio)
	return curva


func test_c5318_queda_grava_um_registro_com_motivo_queda() -> void:
	var stage := _jogando()
	_cair(stage)
	assert_true(stage.player.is_end(), "fixture: a queda encerrou a partida")
	assert_eq(_registros().size(), 1, "queda grava 1 registro")
	assert_eq(_campo("motivo"), "queda", "motivo da queda")


func test_c5319_fim_por_regra_do_tempo_grava_motivo_regra() -> void:
	var stage := _jogando(GameModes.ID_TEMPO)
	stage.tempo_partida = 100000.0
	await wait_physics_frames(3)
	assert_true(stage.player.is_end(), "fixture: o tempo encerrou a partida")
	assert_eq(_registros().size(), 1, "fim por regra grava 1 registro")
	assert_eq(_campo("motivo"), "regra", "motivo do fim por regra")


func test_c5320_sair_pela_pausa_grava_motivo_sair_em_todo_modo() -> void:
	var modos: Array[StringName] = [GameModes.ID_CLASSICO, GameModes.ID_ZEN, GameModes.ID_DIARIO]
	for i in range(modos.size()):
		var stage := _jogando(modos[i])
		_sair(stage)
		assert_eq(_registros().size(), i + 1, "Sair grava 1 registro no modo %s" % modos[i])
		assert_eq(_campo("motivo", i), "sair", "motivo sair no modo %s" % modos[i])
		assert_eq(_campo("modo", i), String(modos[i]), "modo gravado %s" % modos[i])


func test_c5321_reiniciar_pela_pausa_grava_motivo_reiniciar() -> void:
	var stage := _jogando()
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._reiniciar_da_pausa()
	assert_eq(_registros().size(), 1, "Reiniciar grava 1 registro")
	assert_eq(_campo("motivo"), "reiniciar", "motivo reiniciar")


func test_c5322_partida_de_debug_nao_grava() -> void:
	Global.sem_derrota = true
	var debug := _jogando()
	_sair(debug)
	assert_eq(_registros().size(), 0, "partida de debug nao grava")
	Global.sem_derrota = false
	_sair(_jogando())
	assert_eq(_registros().size(), 1, "controle: a mesma sequencia sem a flag grava")


func test_c5323_encerramento_com_a_aula_nao_grava() -> void:
	Global.tutorial_visto_espelho = false
	var saida := _stage()
	saida.aula_ativa = true
	saida._on_Play_button_down()
	assert_true(saida.aula_ativa, "fixture: a aula abriu")
	_sair(saida)
	assert_eq(_registros().size(), 0, "Sair durante a aula nao grava")
	var queda := _stage()
	queda.aula_ativa = true
	queda._on_Play_button_down()
	queda._on_CheckPlayer_body_exited(queda.player)
	_cair(queda)
	assert_eq(_registros().size(), 0, "queda na aula nao grava")
	var concluida := _stage()
	concluida.aula_ativa = true
	concluida._on_Play_button_down()
	concluida._encerrar_aula(false)
	assert_false(concluida.aula_ativa, "fixture: a aula terminou e a partida segue")
	_cair(concluida)
	assert_eq(_registros().size(), 0, "partida em que a aula rodou nao grava mesmo depois dela")


func test_c5324_ver_tutorial_pela_pausa_nao_grava() -> void:
	var stage := _jogando()
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._ver_tutorial()
	assert_true(Global.aula_ao_nascer, "fixture: a partida foi descartada pelo Ver tutorial")
	assert_eq(_registros().size(), 0, "partida descartada nao grava")


func test_c5325_partida_emprestada_nao_grava() -> void:
	var modos: Array[StringName] = [GameModes.ID_ZEN, GameModes.ID_TEMPO, GameModes.ID_DIARIO]
	for modo: StringName in modos:
		Global.aula_ao_nascer = true
		var stage := _stage(modo)
		assert_true(stage._partida_emprestada, "fixture: partida emprestada em %s" % modo)
		# Sem a aula, para a exclusao depender so da partida emprestada
		stage._aula_reaberta = false
		stage._on_Play_button_down()
		assert_false(stage.aula_ativa, "fixture: sem aula em %s" % modo)
		_sair(stage)
		assert_eq(_registros().size(), 0, "partida emprestada em %s nao grava" % modo)


func test_c5326_uma_gravacao_por_partida() -> void:
	var stage := _jogando()
	_cair(stage)
	await wait_physics_frames(3)
	stage._on_CheckPlayer_body_exited(stage.player)
	_cair(stage)
	stage._encerrar_pela_pausa()
	stage._jogar_de_novo_da_derrota()
	assert_eq(_registros().size(), 1, "a partida grava uma unica vez")
	assert_eq(_linhas.size(), 1, "e emite uma unica linha")


func test_c5327_valores_do_registro_iguais_aos_da_partida_e_do_observador() -> void:
	var stage := _stage(GameModes.ID_CLASSICO, _curva_mesa(), 42)
	stage._on_Play_button_down()
	stage.points = 25
	stage.tempo_partida = 10.0
	await wait_physics_frames(3)
	assert_true(stage.observador.estagios.has(1), "o tick da Stage alimenta o observador")
	stage.observador.mecanicas[&"plataformas_que_piscam"] = {"segundos": 4.5, "pontos": 9}
	var antes := Time.get_unix_time_from_system()
	var duracao: float = stage.tempo_partida
	_cair(stage)
	assert_eq(int(_campo("pontos")), 25, "pontos")
	assert_almost_eq(float(_campo("duracao")), duracao, 0.001, "duracao = tempo_partida")
	assert_eq(_campo("modo"), "classico", "modo")
	assert_eq(int(_campo("semente")), 42, "semente injetada")
	var data := str(_campo("data_hora"))
	assert_true(data.ends_with("Z"), "data/hora em UTC")
	assert_almost_eq(float(Time.get_unix_time_from_datetime_string(data.trim_suffix("Z"))), antes, 5.0, "data/hora de agora")
	assert_eq(int(_campo("estagio")), 1, "estagio alcancado")
	assert_eq(
		_campo("limiares"), JSON.parse_string(JSON.stringify(stage.observador.estagios)), "limiares do observador"
	)
	assert_eq(
		_campo("mecanicas"), JSON.parse_string(JSON.stringify(stage.observador.mecanicas)), "mecanicas do observador"
	)
	var limiar: Dictionary = (_campo("limiares") as Dictionary).get("1", {})
	assert_eq(limiar.get("limiar"), "pontos", "limiar que disparou o estagio 1")


func test_c5327_sem_semente_grava_nulo_e_sem_pousos_grava_zero() -> void:
	var stage := _jogando()
	assert_eq(stage.points, -1, "fixture: sem pousos")
	_cair(stage)
	assert_eq(_registros().size(), 1, "fixture: gravou")
	assert_eq(int(_campo("pontos")), 0, "sem pousos grava 0, nunca -1")
	assert_null(_campo("semente"), "sem semente grava nulo")


func test_c5328_versao_da_curva_sai_da_curva_da_stage() -> void:
	var injetada := _stage(GameModes.ID_CLASSICO, _curva_mesa())
	injetada._on_Play_button_down()
	_cair(injetada)
	_cair(_jogando())
	assert_eq(_campo("curva", 0), "mesa-x", "curva injetada")
	assert_eq(_campo("curva", 1), "c-escada-suave-1", "curva de producao")


func test_c5330_arquivo_corrompido_a_stage_abre_e_grava_a_seguinte() -> void:
	var arquivo := FileAccess.open(_caminho(), FileAccess.WRITE)
	arquivo.store_string("{\"nao\": \"e um array\"}")
	arquivo.close()
	_cair(_jogando())
	assert_eq(_registros().size(), 1, "a partida seguinte e gravada")
	assert_push_error_count(0, "sem push_error")
	assert_engine_error_count(0, "sem erro de engine")


# Stage como no build publicado (release): o registro local desligado antes de entrar na arvore
func _stage_publicada(id: StringName = GameModes.ID_CLASSICO, injetar_store: bool = true) -> Node:
	Global.iniciado = false
	Global.platforms = []
	Global.set_modo_jogo(id, false)
	DirAccess.remove_absolute(CAMINHO_DIARIO)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: pass
	stage.registra_partidas = false
	if injetar_store:
		var store := RegistroPartidas.new(_caminho())
		store.emissor = func(linha: String) -> void: _linhas.append(linha)
		stage.registro_partidas = store
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	stage._on_Play_button_down()
	return stage


func _assert_nada_registrado() -> void:
	assert_false(FileAccess.file_exists(_caminho()), "o arquivo nao e criado")
	assert_eq(_linhas.size(), 0, "sem linha de log")


func test_build_publicado_queda_nao_grava_nem_emite_linha() -> void:
	var stage := _stage_publicada()
	_cair(stage)
	assert_true(stage.player.is_end(), "fixture: a queda encerrou a partida")
	_assert_nada_registrado()


func test_build_publicado_fim_por_regra_nao_grava_nem_emite_linha() -> void:
	var stage := _stage_publicada(GameModes.ID_TEMPO)
	stage.tempo_partida = 100000.0
	await wait_physics_frames(3)
	assert_true(stage.player.is_end(), "fixture: o tempo encerrou a partida")
	_assert_nada_registrado()


func test_build_publicado_sair_pela_pausa_nao_grava_nem_emite_linha() -> void:
	_sair(_stage_publicada())
	_assert_nada_registrado()


func test_build_publicado_reiniciar_pela_pausa_nao_grava_nem_emite_linha() -> void:
	var stage := _stage_publicada()
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	stage._reiniciar_da_pausa()
	_assert_nada_registrado()


func test_build_publicado_nao_cria_o_store_nem_le_o_arquivo() -> void:
	var stage := _stage_publicada(GameModes.ID_CLASSICO, false)
	_cair(stage)
	assert_true(stage.player.is_end(), "fixture: a queda encerrou a partida")
	assert_null(stage.registro_partidas, "o store nem e criado, entao nada e lido")


# Conta as chamadas de observar() e entrega ao observador real (espiao do acompanhamento da partida)
class ObservadorEspiao:
	extends ObservadorPartida
	var chamadas: int = 0

	func observar(pontos: int, segundos: float, plataformas: Array) -> void:
		chamadas += 1
		super(pontos, segundos, plataformas)


func test_c5371_build_publicado_nao_chama_o_observador() -> void:
	var stage := _stage_publicada()
	stage.observador = ObservadorEspiao.new(_curva_mesa())
	assert_true(Global.is_iniciado(), "fixture: a partida esta iniciada")
	assert_true(stage.is_physics_processing(), "fixture: a Stage processa a fisica")
	await wait_physics_frames(3)
	assert_false(stage.player.is_end(), "fixture: a partida segue ativa")
	assert_eq(stage.observador.chamadas, 0, "no publicado o observador nao e chamado")


func test_c5372_build_publicado_mantem_o_observador() -> void:
	var stage := _stage_publicada()
	assert_not_null(stage.observador, "o observador existe no publicado (so deixa de ser alimentado)")


# O lado release do padrao nao e observavel pela suite (sempre debug): quem prova o release sao os `test_build_publicado_*`, que desligam a propriedade
func test_registro_ligado_por_padrao_na_suite_que_roda_em_build_debug() -> void:
	var stage := _jogando()
	assert_eq(stage.registra_partidas, OS.is_debug_build(), "o padrao segue o tipo do build")


func test_c5331_partida_excluida_nao_emite_linha() -> void:
	Global.sem_derrota = true
	_sair(_jogando())
	assert_eq(_linhas.size(), 0, "excluida nao emite")
	Global.sem_derrota = false
	_sair(_jogando())
	assert_eq(_linhas.size(), 1, "normal emite 1 linha")
