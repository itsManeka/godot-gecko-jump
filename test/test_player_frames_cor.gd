extends GutTest

# O Player pega o SpriteFrames de `GeckoFrames.da_cor` no _ready (a cena nao traz frames): os 9 clipes da folha da
# esteira, quadro 64x64, hitbox e detector iguais aos do HEAD. Contagem e duracao dos quadros sao do carregador
# (`test_sheet_loader.gd`, `test_gecko_frames.gd`).
const PLAYER := "res://scenes/Player.tscn"
const CELULA := Vector2(64, 64)
const CLIPES: Array[String] = ["idle", "walk", "rise", "fall", "jump", "land", "powerup", "hurt", "lose"]

func _novo_player() -> Node:
	return add_child_autofree(load(PLAYER).instantiate())

# C1456: Player em cena isolada tem os 9 clipes e a cena nao referencia o Gecko.png nem os .tres de cor
func test_player_isolado_tem_os_9_clipes_e_a_cena_nao_referencia_os_assets_antigos() -> void:
	var p := _novo_player()
	for no: AnimatedSprite2D in [p.sprite, p.ghost]:
		assert_not_null(no.sprite_frames, "sprite_frames atribuido no _ready")
		assert_eq(no.sprite_frames.get_animation_names().size(), CLIPES.size(), "os 9 clipes")
		for clipe: String in CLIPES:
			assert_true(no.sprite_frames.has_animation(StringName(clipe)), "tem o clipe %s" % clipe)
	assert_eq(p.sprite.animation, &"idle", "o Player nasce no clipe idle")
	var cena := FileAccess.get_file_as_string("res://scenes/Player.tscn")
	assert_false(cena.contains("assets/Gecko.png"), "Player.tscn sem ext_resource do Gecko.png antigo")
	assert_false(cena.contains("ressources/gecko_"), "Player.tscn sem ext_resource dos gecko_<cor>.tres")

# C849/C852: contagem de quadros e duracao de cada quadro por clipe (oraculo escrito por extenso, valores do
# `gecko.json`), quadro 64x64 em todos os quadros das 4 cores, vistos pelo sprite do Player
const DURACOES := {
	"idle": [140, 140, 140, 140, 140, 140, 140, 140],
	"walk": [100, 100, 100, 100, 100, 100, 100, 100],
	"jump": [70, 120, 70, 100],
	"rise": [110, 110],
	"fall": [110, 110],
	"land": [70, 90, 100, 110],
	"powerup": [80, 130, 70, 150, 130, 80, 100, 120],
	"hurt": [70, 100, 90, 100],
	"lose": [80, 100, 110, 90, 80, 100, 110, 700],
}

func test_cada_cor_tem_contagem_duracao_e_quadros_64x64_por_clipe() -> void:
	var p := _novo_player()
	assert_eq(DURACOES.size(), CLIPES.size(), "o oraculo cobre os 9 clipes")
	for cor: int in Enums.COLOR.values():
		p.set_color(cor)
		var sf: SpriteFrames = p.sprite.sprite_frames
		for clipe: String in DURACOES.keys():
			var esperado: Array = DURACOES[clipe]
			assert_eq(sf.get_frame_count(clipe), esperado.size(), "cor %d/%s: contagem de quadros" % [cor, clipe])
			for i in range(sf.get_frame_count(clipe)):
				assert_almost_eq(sf.get_frame_duration(clipe, i), float(esperado[i]), 0.001, "cor %d/%s[%d]: duracao (ms)" % [cor, clipe, i])
				assert_eq(sf.get_frame_texture(clipe, i).get_size(), CELULA, "cor %d/%s[%d]: quadro 64x64" % [cor, clipe, i])

# C1457: Stage monta com o sprite_frames atribuido no _ready; Player fora da arvore (como em ReachableColors) nao quebra
func test_stage_monta_com_o_sprite_frames_do_gecko_e_player_fora_da_arvore_le_o_shape() -> void:
	Global.tutorial_visto_espelho = true
	var stage: Node = add_child_autofree(load("res://scenes/Stage.tscn").instantiate())
	await wait_process_frames(2)
	var no: Node = stage.get_node("Node2D/Player")
	assert_true(no.sprite.sprite_frames == GeckoFrames.da_cor(no.color), "Player da Stage com o SpriteFrames da cor")
	assert_true(no.ghost.sprite_frames == GeckoFrames.da_cor(no.color), "Ghost da Stage com o SpriteFrames da cor")
	var fora: Node = (load(PLAYER) as PackedScene).instantiate()
	var forma: RectangleShape2D = (fora.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
	assert_almost_eq(forma.size.x, 20.55088, 0.001, "Player fora da arvore: shape legivel sem _ready")
	fora.free()
	Global.iniciado = false

# C850: o quadro idle (frame 0) a escala do no ocupa 64x64 no AnimatedSprite2D e no Ghost, na cor inicial
func test_escala_do_sprite_e_do_ghost_exibe_64x64() -> void:
	var p := _novo_player()
	var quadro: Vector2 = p.sprite.sprite_frames.get_frame_texture("idle", 0).get_size()
	assert_eq(quadro * p.sprite.scale, CELULA, "AnimatedSprite2D exibe 64x64")
	assert_eq(quadro * p.ghost.scale, CELULA, "Ghost exibe 64x64")
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(Enums.COR_INICIAL), "sprite usa o SpriteFrames da cor inicial")
	assert_true(p.ghost.sprite_frames == GeckoFrames.da_cor(Enums.COR_INICIAL), "ghost usa o SpriteFrames da cor inicial")

# C851: jump, land, powerup, hurt e lose tocam uma vez; idle, walk, rise e fall repetem (em todas as cores)
func test_loop_por_animacao_em_todas_as_cores() -> void:
	for cor: int in Enums.COLOR.values():
		var sf := GeckoFrames.da_cor(cor)
		for anim: String in ["jump", "land", "powerup", "hurt", "lose"]:
			assert_false(sf.get_animation_loop(anim), "cor %d/%s: sem loop" % [cor, anim])
		for anim: String in ["idle", "walk", "rise", "fall"]:
			assert_true(sf.get_animation_loop(anim), "cor %d/%s: com loop" % [cor, anim])

# C853: Enums.COLOR tem exatamente 4 cores (uma 5a cor exige variante em GeckoVariantes e atualizar esta contagem)
func test_enums_color_tem_4_cores_e_cada_uma_tem_variante() -> void:
	assert_eq(Enums.COLOR.size(), 4, "Enums.COLOR tem 4 cores; cor nova exige variante e atualizar esta contagem")
	for cor: int in Enums.COLOR.values():
		assert_true(GeckoVariantes.VARIANTES.has(cor), "cor %d tem rampa em GeckoVariantes" % cor)

# C1455: colisao do corpo e detector iguais ao HEAD
func test_colisao_e_detector_mantem_os_valores_do_head() -> void:
	var p := _novo_player()
	assert_almost_eq(p.collision.shape.size.x, 20.55088, 0.001, "corpo: largura")
	assert_almost_eq(p.collision.shape.size.y, 57.0372, 0.001, "corpo: altura")
	assert_almost_eq(p.collision.position.x, 0.841858, 0.0001, "corpo: pos x")
	assert_almost_eq(p.collision.position.y, -1.122468, 0.0001, "corpo: pos y")
	assert_almost_eq(p.detector.shape.size.x, 19.92024, 0.001, "detector: largura")
	assert_almost_eq(p.detector.shape.size.y, 8.77116, 0.001, "detector: altura")
	assert_almost_eq(p.detector.position.x, 0.52008, 0.0001, "detector: pos x")
	assert_almost_eq(p.detector.position.y, 23.6872, 0.0001, "detector: pos y")

# f774 T2: 3 cores distintas (real, do override, nova do set_color) para provar quem manda nos frames
func _cores() -> Array:
	var todas: Array = Enums.COLOR.values()
	return [int(todas[0]), int(todas[1]), int(todas[2])]

# C1977: o override e so visual: color, Global.cor_gecko e o argumento de Global.player_color_changed ficam inalterados
func test_override_visual_nao_muda_color_nem_cor_gecko_nem_player_color_changed() -> void:
	var p := _novo_player()
	var cores := _cores()
	p.set_color(cores[0])
	p.definir_cor_visual(cores[1])
	assert_eq(int(p.color), cores[0], "Player.color inalterada com override")
	assert_eq(int(Global.cor_gecko), cores[0], "Global.cor_gecko inalterada com override")
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[1]), "sprite exibe os frames da cor do override")
	# o pulo chama Global.player_color_changed(color, ...): o argumento e a cor real, nunca a do override
	Global.player_color_changed(p.color, null)
	assert_eq(int(Global.cor_gecko), cores[0], "argumento de player_color_changed e a cor real, nao a do override")

# C1978: set_color durante o override (pouso e reaparecer_sobre) nao sobrescreve o ciclo; limpar volta a color nova
func test_set_color_durante_o_override_mantem_o_ciclo_e_limpar_restaura_a_cor_nova() -> void:
	var p := _novo_player()
	var cores := _cores()
	p.set_color(cores[0])
	p.definir_cor_visual(cores[1])
	p.set_color(cores[2])
	assert_eq(int(p.color), cores[2], "set_color grava a cor real durante o override")
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[1]), "set_color nao sobrescreve o frame do ciclo")
	assert_true(p.ghost.sprite_frames == GeckoFrames.da_cor(cores[1]), "fantasma segue o ciclo no set_color")
	p.limpar_cor_visual()
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[2]), "limpar restaura a cor nova, nao a anterior ao set_color")
	assert_false(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[0]), "nao volta a cor anterior ao set_color")

# C1978 (reaparecer_sobre): o fallback da Segunda chance chama set_color; o override continua valendo
func test_reaparecer_sobre_com_fallback_de_cor_nao_sobrescreve_o_ciclo() -> void:
	var p := _novo_player()
	var cores := _cores()
	p.set_color(cores[0])
	p.definir_cor_visual(cores[1])
	var plataforma: Platform = add_child_autofree(load("res://scenes/Platform.tscn").instantiate())
	p.reaparecer_sobre(plataforma, cores[2])
	assert_eq(int(p.color), cores[2], "o fallback assume a cor da plataforma")
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[1]), "reaparecer_sobre nao sobrescreve o frame do ciclo")
	p.limpar_cor_visual()
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(cores[2]), "limpar restaura a cor assumida")

# C1979: a troca de frames preserva clipe e quadro; o fantasma fica na mesma cor do sprite
func test_troca_de_frames_preserva_clipe_e_quadro_e_o_fantasma_acompanha() -> void:
	var p := _novo_player()
	var cores := _cores()
	p.set_color(cores[0])
	p.sprite.play(&"run" if p.sprite.sprite_frames.has_animation(&"run") else &"walk")
	var clipe: StringName = p.sprite.animation
	p.sprite.set_frame_and_progress(2, 0.0)
	p.definir_cor_visual(cores[1])
	assert_eq(p.sprite.animation, clipe, "clipe preservado ao entrar no override")
	assert_eq(p.sprite.frame, 2, "quadro preservado ao entrar no override")
	assert_true(p.ghost.sprite_frames == p.sprite.sprite_frames, "fantasma na mesma cor do sprite")
	p.limpar_cor_visual()
	assert_eq(p.sprite.animation, clipe, "clipe preservado ao limpar")
	assert_eq(p.sprite.frame, 2, "quadro preservado ao limpar")
	assert_true(p.ghost.sprite_frames == p.sprite.sprite_frames, "fantasma na mesma cor do sprite apos limpar")

# C1980: limpar sem override ativo e idempotente (sem erro, sem trocar frames)
func test_limpar_cor_visual_sem_override_e_idempotente() -> void:
	var p := _novo_player()
	var antes: SpriteFrames = p.sprite.sprite_frames
	p.limpar_cor_visual()
	p.limpar_cor_visual()
	assert_true(p.sprite.sprite_frames == antes, "frames do sprite nao trocaram")
	assert_true(p.ghost.sprite_frames == antes, "frames do fantasma nao trocaram")
	assert_true(p.sprite.sprite_frames == GeckoFrames.da_cor(int(p.color)), "segue a cor real")

# O original antigo segue preservado em _orig e assets/src fica fora do import
func test_original_antigo_preservado() -> void:
	assert_true(FileAccess.file_exists("res://assets/src/_orig/Gecko.png"), "original antigo preservado em _orig")
	assert_true(FileAccess.file_exists("res://assets/src/.gdignore"), "assets/src ignorado pelo Godot")
