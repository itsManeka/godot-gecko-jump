extends GutTest

const PLAYER_CENA := "res://scenes/Player.tscn"
const STAGE_CENA := "res://scenes/Stage.tscn"


func test_c177_buses_music_e_sfx_existem_com_saida_master() -> void:
	var idx_music: int = AudioServer.get_bus_index("Music")
	var idx_sfx: int = AudioServer.get_bus_index("SFX")
	assert_gte(idx_music, 0, "bus Music ausente do AudioServer")
	assert_gte(idx_sfx, 0, "bus SFX ausente do AudioServer")
	assert_eq(AudioServer.get_bus_send(idx_music), &"Master", "Music deve sair em Master")
	assert_eq(AudioServer.get_bus_send(idx_sfx), &"Master", "SFX deve sair em Master")


func test_c178_jump_e_lose_audio_rotulados_sfx() -> void:
	var player: Node = add_child_autofree(load(PLAYER_CENA).instantiate())
	var stage: Node = add_child_autofree(load(STAGE_CENA).instantiate())
	var jump_audio: AudioStreamPlayer = player.get_node("JumpAudio")
	var lose_audio: AudioStreamPlayer = stage.get_node("LoseAudio")
	assert_eq(jump_audio.bus, &"SFX", "JumpAudio deve tocar no bus SFX")
	assert_eq(lose_audio.bus, &"SFX", "LoseAudio deve tocar no bus SFX")


func _players_de(raiz: Node, acumulado: Array[AudioStreamPlayer]) -> void:
	for filho in raiz.get_children():
		if filho is AudioStreamPlayer:
			acumulado.append(filho)
		_players_de(filho, acumulado)


func test_c1002_todo_player_de_sfx_esta_no_bus_sfx_com_stream() -> void:
	var raizes: Array[Node] = []
	raizes.append(add_child_autofree(load(PLAYER_CENA).instantiate()))
	raizes.append(add_child_autofree(load(STAGE_CENA).instantiate()))
	raizes.append(add_child_autofree(load("res://scenes/Platform.tscn").instantiate()))
	raizes.append(add_child_autofree(load("res://scripts/UiSfx.gd").new()))
	var players: Array[AudioStreamPlayer] = []
	for raiz in raizes:
		_players_de(raiz, players)
	assert_gte(players.size(), 12, "esperava ao menos 12 players de SFX (Player, Stage, Platform, UiSfx)")
	for p in players:
		gut.p("player de SFX conferido: " + str(p.get_path()))
		assert_eq(p.bus, &"SFX", "todo player de SFX deve tocar no bus SFX")
		assert_not_null(p.stream, "todo player de SFX deve ter stream")


func _e_descendente_de(no: Node, raiz: Node) -> bool:
	return raiz == no or raiz.is_ancestor_of(no)


func test_c1051_player_de_musica_do_autoload_esta_no_bus_music_fora_das_raizes_de_sfx() -> void:
	var musica: AudioStreamPlayer = MusicManager.player_musica()
	assert_not_null(musica, "C1051: o autoload tem o player de musica")
	assert_eq(musica.bus, &"Music", "C1051: o player de musica toca no bus Music")
	assert_ne(musica.bus, &"SFX", "C1051: o player de musica nunca no bus SFX")
	var raizes: Array[Node] = []
	raizes.append(add_child_autofree(load(PLAYER_CENA).instantiate()))
	raizes.append(add_child_autofree(load(STAGE_CENA).instantiate()))
	raizes.append(add_child_autofree(load("res://scenes/Platform.tscn").instantiate()))
	raizes.append(add_child_autofree(load("res://scripts/UiSfx.gd").new()))
	for raiz in raizes:
		assert_false(_e_descendente_de(musica, raiz), "C1051: o player de musica fica fora da raiz de SFX " + str(raiz.name))
		var players: Array[AudioStreamPlayer] = []
		_players_de(raiz, players)
		for p in players:
			assert_ne(p.bus, &"Music", "C1051: nenhum player de SFX pode tocar no bus Music: " + str(p.get_path()))
