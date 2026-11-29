extends GutTest

# f563 T3: autoload MusicManager (1 player no bus Music, AudioStreamInteractive de 4 clipes, troca por estagio).
const STAGE := "res://scenes/Stage.tscn"
const SCRIPT_MANAGER := "res://scripts/MusicManager.gd"

var _tutorial_original: bool = false


func before_each() -> void:
	_tutorial_original = Global.tutorial_visto_espelho
	Global.tutorial_visto_espelho = true
	Global.platforms = []


func after_each() -> void:
	Global.tutorial_visto_espelho = _tutorial_original
	Global.platforms = []


# Stream curto em loop para os testes que nao dependem dos .ogg reais
func _wav_curto() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 44100
	var dados := PackedByteArray()
	dados.resize(8820)
	wav.data = dados
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 4410
	return wav


# Instancia nova do script (nao o autoload global); injetar = 4 streams curtos, senao os .ogg reais
func _novo(injetar: bool, iniciar: bool) -> Node:
	var manager: Node = (load(SCRIPT_MANAGER) as GDScript).new()
	manager.iniciar_ao_carregar = iniciar
	if injetar:
		var streams: Array[AudioStream] = []
		for i in 4:
			streams.append(_wav_curto())
		manager.streams_injetados = streams
	add_child_autofree(manager)
	return manager


func _spawn_stage() -> Node:
	var stage: Node = load(STAGE).instantiate()
	var scroll: Node = stage.get_node("ScrollLevel")
	stage.remove_child(scroll)
	scroll.free()
	add_child(stage)
	return stage


func _players_de_musica(raiz: Node) -> Array:
	var achados: Array = []
	var pilha: Array = [raiz]
	while not pilha.is_empty():
		var no: Node = pilha.pop_back()
		if no is AudioStreamPlayer and (no as AudioStreamPlayer).bus == &"Music":
			achados.append(no)
		pilha.append_array(no.get_children())
	return achados


# C1026
func test_c1026_apos_ready_existe_1_player_de_musica_fora_da_stage() -> void:
	var manager := _novo(false, false)
	var players: Array = []
	for filho in manager.get_children():
		if filho is AudioStreamPlayer:
			players.append(filho)
	assert_eq(players.size(), 1, "C1026: exatamente 1 AudioStreamPlayer de musica depois do _ready")
	var player: AudioStreamPlayer = players[0]
	assert_not_null(player.stream, "C1026: player de musica com stream")
	assert_eq(player.bus, &"Music", "C1026: player de musica no bus Music")
	assert_eq(player.process_mode, Node.PROCESS_MODE_ALWAYS, "C1026: player de musica com process_mode ALWAYS")
	assert_eq(manager.process_mode, Node.PROCESS_MODE_ALWAYS, "C1026: MusicManager com process_mode ALWAYS")
	var interativo := player.stream as AudioStreamInteractive
	assert_not_null(interativo, "C1026: o stream do player e um AudioStreamInteractive")
	assert_eq(interativo.clip_count, 4, "C1026: 4 clipes e0..e3")
	assert_eq(interativo.get_clip_name(0), &"e0", "C1026: clipe 0 se chama e0")
	assert_eq(interativo.get_clip_name(3), &"e3", "C1026: clipe 3 se chama e3")
	var stage: Node = load(STAGE).instantiate()
	assert_eq(_players_de_musica(stage).size(), 0, "C1026: nenhum player de musica na Stage instanciada")
	stage.free()
	assert_true(ProjectSettings.has_setting("autoload/MusicManager"), "C1026: MusicManager registrado como autoload")


# C1026: loop habilitado nas 4 variacoes reais
func test_c1026_os_4_clipes_reais_tem_loop() -> void:
	var manager := _novo(false, false)
	var interativo: AudioStreamInteractive = manager.stream_interativo()
	for i in 4:
		var clip := interativo.get_clip_stream(i) as AudioStreamOggVorbis
		assert_not_null(clip, "C1026: clipe %d e um .ogg carregado" % i)
		assert_true(clip.loop, "C1026: loop ligado no clipe %d" % i)


# C1027
func test_c1027_definir_estagio_troca_o_clipe_e_repetir_nao_reinicia() -> void:
	var manager := _novo(true, true)
	assert_true(manager.player_musica().playing, "fixture: o player toca depois do _ready")
	assert_eq(manager.estagio_atual(), 0, "C1027: comeca no estagio 0")
	manager.definir_estagio(1)
	assert_eq(manager.estagio_atual(), 1, "C1027: definir_estagio(1) troca o clipe ativo")
	assert_eq(manager.trocas(), 1, "C1027: a 1a troca conta 1")
	manager.definir_estagio(1)
	assert_eq(manager.trocas(), 1, "C1027: repetir o mesmo estagio nao reinicia nem conta troca")
	manager.definir_estagio(2)
	assert_eq(manager.trocas(), 2, "C1027: estagio novo conta troca")


# C1028
func test_c1028_estagio_antes_do_play_vira_clipe_inicial() -> void:
	var manager := _novo(true, false)
	var player: AudioStreamPlayer = manager.player_musica()
	assert_false(player.playing, "fixture: player parado")
	manager.definir_estagio(2)
	assert_eq(manager.estagio_atual(), 2, "C1028: o pedido com o player parado fica guardado")
	manager.tocar()
	assert_true(player.playing, "C1028: o 1o tocar() comeca a musica")
	var playback := player.get_stream_playback() as AudioStreamPlaybackInteractive
	assert_not_null(playback, "C1028: playback interativo existe com o player tocando")
	assert_eq(playback.get_current_clip_index(), 2, "C1028: o 1o play comeca no clipe pedido antes (e2)")


# C1029
func test_c1029_estagio_fora_de_faixa_cai_no_clamp() -> void:
	var manager := _novo(true, true)
	manager.definir_estagio(-3)
	assert_eq(manager.estagio_atual(), 0, "C1029: estagio -3 cai no clipe 0")
	manager.definir_estagio(7)
	assert_eq(manager.estagio_atual(), MusicRules.ULTIMO_CLIPE, "C1029: estagio 7 cai no ultimo clipe")
	manager.definir_estagio(7)
	assert_eq(manager.trocas(), 1, "C1029: o clamp repetido nao conta nova troca")


# C1030
func test_c1030_instanciar_e_liberar_a_stage_3_vezes_nao_duplica_o_player() -> void:
	assert_eq(_players_de_musica(get_tree().root).size(), 1, "fixture: so o autoload tem player de musica")
	for i in 3:
		var stage := _spawn_stage()
		await get_tree().process_frame
		assert_eq(_players_de_musica(get_tree().root).size(), 1, "C1030: com a Stage na arvore ha 1 player de musica")
		stage.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	assert_eq(_players_de_musica(get_tree().root).size(), 1, "C1030: depois de liberar a Stage 3 vezes continua 1 player")


# C1031
func test_c1031_toda_transicao_e_imediata_do_inicio_e_com_crossfade() -> void:
	var manager := _novo(false, false)
	var interativo: AudioStreamInteractive = manager.stream_interativo()
	var contadas := 0
	for de in 4:
		for para in 4:
			if de == para:
				continue
			assert_true(interativo.has_transition(de, para), "C1031: existe a transicao %d -> %d" % [de, para])
			assert_eq(
				interativo.get_transition_from_time(de, para),
				AudioStreamInteractive.TRANSITION_FROM_TIME_IMMEDIATE,
				"C1031: transicao nunca espera beat/compasso (from_time IMMEDIATE)"
			)
			assert_eq(
				interativo.get_transition_to_time(de, para),
				AudioStreamInteractive.TRANSITION_TO_TIME_START,
				"C1031: transicao comeca o clipe novo do inicio (to_time START)"
			)
			assert_eq(
				interativo.get_transition_fade_mode(de, para),
				AudioStreamInteractive.FADE_CROSS,
				"C1031: transicao com crossfade"
			)
			assert_gt(interativo.get_transition_fade_beats(de, para), 0.0, "C1031: fade da transicao maior que 0")
			contadas += 1
	assert_eq(contadas, 12, "C1031: a matriz cobre as 12 transicoes entre os 4 clipes")
	for i in 4:
		var clip := interativo.get_clip_stream(i) as AudioStreamOggVorbis
		assert_gt(clip.bpm, 0.0, "C1031: clipe %d com bpm para o fade em beats virar segundos" % i)


# C1032
func test_c1032_leituras_de_estado_para_a_ponte() -> void:
	var manager := _novo(true, true)
	assert_false(manager.esta_atenuado(), "C1032: comeca sem atenuacao")
	assert_eq(manager.estagio_atual(), 0, "C1032: comeca no estagio 0")
	manager.definir_pausado(true)
	assert_true(manager.esta_atenuado(), "C1032: pausado = atenuado")
	manager.definir_estagio(3)
	assert_eq(manager.estagio_atual(), 3, "C1032: estagio_atual devolve o clipe vigente")
	manager.definir_pausado(false)
	assert_false(manager.esta_atenuado(), "C1032: retomar desfaz a atenuacao")
