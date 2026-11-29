extends GutTest

# f563 T5: pausa -12 dB (so no volume_db do player), foco do app e slider em tempo real (bus Music intocado).
const SCRIPT_MANAGER := "res://scripts/MusicManager.gd"
const TEMP_PATH := "user://options_test_music_pausa.cfg"
const ESPERA_FADE_S: float = MusicRules.DURACAO_FADE_PAUSA + 0.25

var _store_original: OptionsStore
var _volume_music_original: float = 1.0


func before_each() -> void:
	_store_original = Global.opcoes
	_volume_music_original = Global.get_volume_music()
	DirAccess.remove_absolute(TEMP_PATH)
	Global.usar_options_store(OptionsStore.new(TEMP_PATH))


func after_each() -> void:
	get_tree().paused = false
	Global.usar_options_store(_store_original)
	Global.set_volume_music(_volume_music_original, false)
	DirAccess.remove_absolute(TEMP_PATH)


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


# Instancia nova do script tocando streams curtos (nao o autoload global)
func _novo() -> Node:
	var manager: Node = (load(SCRIPT_MANAGER) as GDScript).new()
	var streams: Array[AudioStream] = []
	for i in 4:
		streams.append(_wav_curto())
	manager.streams_injetados = streams
	add_child_autofree(manager)
	return manager


# Espera o fade com a arvore pausada ou nao (o timer roda em pausa)
func _esperar_fade() -> void:
	await get_tree().create_timer(ESPERA_FADE_S).timeout


func _db_music() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))


func _mudo_music() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index("Music"))


func test_c1033_pausar_atenua_o_player_a_menos_12_db_e_retomar_volta_a_0() -> void:
	var manager := _novo()
	var player: AudioStreamPlayer = manager.player_musica()
	assert_almost_eq(player.volume_db, 0.0, 0.01, "fixture: player comeca em 0 dB")
	manager.definir_pausado(true)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, -12.0, 0.01, "C1033: pausado atenua o player para -12 dB")
	manager.definir_pausado(false)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, 0.0, 0.01, "C1033: retomar volta o player a 0 dB")


func test_c1034_o_fade_avanca_com_a_arvore_pausada_e_o_player_segue_tocando() -> void:
	var manager := _novo()
	var player: AudioStreamPlayer = manager.player_musica()
	assert_true(player.playing, "fixture: o player toca")
	get_tree().paused = true
	manager.definir_pausado(true)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, -12.0, 0.01, "C1034: o fade termina com a arvore pausada")
	assert_true(player.playing, "C1034: pausar o jogo nao pausa o player")


func test_c1035_pausar_nao_toca_o_bus_music_nem_o_options_store() -> void:
	var manager := _novo()
	Global.set_volume_music(0.4)
	var db_antes := _db_music()
	var mudo_antes := _mudo_music()
	var guardado_antes: float = Global.opcoes.load_music()
	var store_antes: OptionsStore = Global.opcoes
	manager.definir_pausado(true)
	await _esperar_fade()
	manager.definir_pausado(false)
	await _esperar_fade()
	assert_almost_eq(_db_music(), db_antes, 0.001, "C1035: o volume do bus Music nao muda")
	assert_eq(_mudo_music(), mudo_antes, "C1035: o mudo do bus Music nao muda")
	assert_same(Global.opcoes, store_antes, "C1035: o OptionsStore do Global nao e trocado")
	assert_almost_eq(Global.opcoes.load_music(), guardado_antes, 0.0001, "C1035: o volume gravado nao muda")
	assert_almost_eq(Global.get_volume_music(), 0.4, 0.0001, "C1035: o slider segue em 0.4")


func test_c1036_volume_zero_mantem_o_bus_mudo_com_pausa_e_retomada() -> void:
	var manager := _novo()
	Global.set_volume_music(0.0)
	assert_true(_mudo_music(), "fixture: volume 0 muda o bus Music")
	manager.definir_pausado(true)
	await _esperar_fade()
	assert_true(_mudo_music(), "C1036: pausar nao desmuta o bus Music")
	manager.definir_pausado(false)
	await _esperar_fade()
	assert_true(_mudo_music(), "C1036: retomar nao desmuta o bus Music")


func test_c1037_slider_com_a_arvore_pausada_altera_o_bus_e_grava_no_store_injetado() -> void:
	var manager := _novo()
	get_tree().paused = true
	manager.definir_pausado(true)
	Global.set_volume_music(0.6)
	assert_almost_eq(_db_music(), OptionsStore.volume_linear_to_db(0.6), 0.01, "C1037: o bus Music segue o slider pausado")
	assert_false(_mudo_music(), "C1037: 0.6 nao muda o bus")
	assert_almost_eq(OptionsStore.new(TEMP_PATH).load_music(), 0.6, 0.0001, "C1037: gravou no store injetado")
	assert_ne(Global.opcoes.path, OptionsStore.DEFAULT_PATH, "C1037: o store e o temporario, nao o user:// real")
	manager.definir_pausado(false)


func test_c1038_foco_perdido_silencia_e_foco_de_volta_restaura_o_nivel_anterior() -> void:
	var manager := _novo()
	var player: AudioStreamPlayer = manager.player_musica()
	manager.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, MusicRules.SILENCIO_DB, 0.01, "C1038: sem foco o player fica em silencio")
	manager.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, 0.0, 0.01, "C1038: foco de volta sem pausa restaura 0 dB")
	manager.definir_pausado(true)
	manager.notification(NOTIFICATION_APPLICATION_PAUSED)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, MusicRules.SILENCIO_DB, 0.01, "C1038: app pausado em segundo plano silencia")
	manager.notification(NOTIFICATION_APPLICATION_RESUMED)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, -12.0, 0.01, "C1038: retomar o app com o jogo pausado restaura -12 dB")
	manager.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, MusicRules.SILENCIO_DB, 0.01, "C1038: janela sem foco silencia")
	manager.notification(NOTIFICATION_WM_WINDOW_FOCUS_IN)
	await _esperar_fade()
	assert_almost_eq(player.volume_db, -12.0, 0.01, "C1038: foco da janela de volta restaura -12 dB")


func test_c1039_higiene_termina_despausado_e_com_o_player_em_0_db() -> void:
	var manager := _novo()
	get_tree().paused = true
	manager.definir_pausado(true)
	await _esperar_fade()
	get_tree().paused = false
	manager.definir_pausado(false)
	await _esperar_fade()
	assert_false(get_tree().paused, "C1039: a arvore termina despausada")
	assert_false(manager.esta_atenuado(), "C1039: o manager termina sem atenuacao")
	assert_almost_eq(manager.player_musica().volume_db, 0.0, 0.01, "C1039: o player termina em 0 dB")
