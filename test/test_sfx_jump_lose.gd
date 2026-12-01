extends GutTest

# f562 T2: cues jump e lose finais (rascunho de sound-designer). Le duracao via get_length(), par .sfx.json,
# bus SFX dos players ja existentes (JumpAudio em Player.tscn, LoseAudio em Stage.tscn) e hash distinto do original.
const PLAYER_CENA := "res://scenes/Player.tscn"
const STAGE_CENA := "res://scenes/Stage.tscn"
const JUMP_WAV := "res://sounds/jump.wav"
const LOSE_WAV := "res://sounds/lose.wav"
const JUMP_ORIG := "res://assets/src/_orig/jump.wav"
const LOSE_ORIG := "res://assets/src/_orig/lose.wav"
const JUMP_JSON := "res://sounds/jump.sfx.json"
const LOSE_JSON := "res://sounds/lose.sfx.json"


func _carregar_wav(caminho: String) -> AudioStreamWAV:
	return load(caminho) as AudioStreamWAV


# C974
func test_c974_jump_e_lose_duracao_na_faixa_e_sfx_json_par() -> void:
	var jump: AudioStreamWAV = _carregar_wav(JUMP_WAV)
	var lose: AudioStreamWAV = _carregar_wav(LOSE_WAV)
	assert_not_null(jump, "C974: jump.wav importado como AudioStreamWAV")
	assert_not_null(lose, "C974: lose.wav importado como AudioStreamWAV")
	if jump == null or lose == null:
		return
	assert_between(jump.get_length(), 0.10, 0.14, "C974: duracao do jump fora de 0,10-0,14 s")
	assert_between(lose.get_length(), 0.50, 0.65, "C974: duracao do lose fora de 0,50-0,65 s")
	assert_true(FileAccess.file_exists(JUMP_JSON), "C974: jump.sfx.json par ausente")
	assert_true(FileAccess.file_exists(LOSE_JSON), "C974: lose.sfx.json par ausente")


# C975
func test_c975_jump_e_lose_diferem_do_original_e_seguem_no_bus_sfx() -> void:
	var hash_jump_novo: String = FileAccess.get_sha256(JUMP_WAV)
	var hash_jump_orig: String = FileAccess.get_sha256(JUMP_ORIG)
	var hash_lose_novo: String = FileAccess.get_sha256(LOSE_WAV)
	var hash_lose_orig: String = FileAccess.get_sha256(LOSE_ORIG)
	assert_ne(hash_jump_novo, "", "C975: jump.wav nao lido")
	assert_ne(hash_jump_novo, hash_jump_orig, "C975: jump.wav igual ao original de assets/src/_orig/")
	assert_ne(hash_lose_novo, "", "C975: lose.wav nao lido")
	assert_ne(hash_lose_novo, hash_lose_orig, "C975: lose.wav igual ao original de assets/src/_orig/")

	var player: Node = add_child_autofree(load(PLAYER_CENA).instantiate())
	var stage: Node = add_child_autofree(load(STAGE_CENA).instantiate())
	var jump_audio: AudioStreamPlayer = player.get_node("JumpAudio")
	var lose_audio: AudioStreamPlayer = stage.get_node("LoseAudio")
	assert_eq(jump_audio.bus, &"SFX", "C975: JumpAudio deve tocar no bus SFX")
	assert_not_null(jump_audio.stream, "C975: JumpAudio sem stream")
	assert_eq(lose_audio.bus, &"SFX", "C975: LoseAudio deve tocar no bus SFX")
	assert_not_null(lose_audio.stream, "C975: LoseAudio sem stream")
