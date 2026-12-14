extends GutTest

const JSON_REAL := "res://assets/gecko/gecko.json"
const PNG_REAL := "res://assets/gecko/gecko.png"
const CLIPES_REAIS: Array[String] = ["idle", "walk", "jump", "rise", "fall", "land", "powerup", "hurt", "lose"]
const QUADROS_REAIS: Array[int] = [8, 8, 4, 2, 2, 4, 8, 4, 8]
const LOOPS_REAIS: Array[bool] = [true, true, false, true, true, false, false, false, false]
const TMP_JSON := "user://sheet_loader_teste.json"


func after_each() -> void:
	if FileAccess.file_exists(TMP_JSON):
		DirAccess.remove_absolute(TMP_JSON)


func _quadro(x: int, ms: int) -> Dictionary:
	return {"frame": {"x": x, "y": 0, "w": 16, "h": 16}, "duration": ms}


## Fixture: `idle_e` (2 quadros, 140 ms), `walk_e` (3 quadros, 100/60/80 ms) e `loop_s` (1 quadro).
func _fixture() -> Dictionary:
	return {
		"frames": {
			"idle_e_0": _quadro(0, 140),
			"idle_e_1": _quadro(16, 140),
			"walk_e_0": _quadro(32, 100),
			"walk_e_1": _quadro(48, 60),
			"walk_e_2": _quadro(64, 80),
			"loop_s_0": _quadro(80, 50),
		},
		"meta": {
			"frameTags":
			[
				{"name": "idle_e", "from": 0, "to": 1, "direction": "forward"},
				{"name": "walk_e", "from": 2, "to": 4, "direction": "forward"},
				{"name": "loop_s", "from": 5, "to": 5, "direction": "forward"},
			]
		},
	}


func _ms(sf: SpriteFrames, clipe: StringName, indice: int) -> float:
	return sf.get_frame_duration(clipe, indice) / sf.get_animation_speed(clipe) * 1000.0


func test_fixture_conta_clipes_e_quadros_por_tag() -> void:
	var r := SheetLoader.parse(_fixture(), null)
	assert_true(r["ok"], "fixture valida carrega: %s" % r["erro"])
	var sf := r["frames"] as SpriteFrames
	assert_eq(sf.get_animation_names().size(), 3, "3 clipes, sem o 'default' do Godot")
	assert_eq(sf.get_frame_count(&"idle"), 2, "idle com 2 quadros")
	assert_eq(sf.get_frame_count(&"walk"), 3, "walk com 3 quadros")
	assert_eq(sf.get_frame_count(&"loop"), 1, "loop com 1 quadro")


func test_duracao_por_quadro_vem_do_json_e_nao_de_fps_global() -> void:
	var sf := SheetLoader.parse(_fixture(), null)["frames"] as SpriteFrames
	assert_almost_eq(_ms(sf, &"idle", 0), 140.0, 0.01, "idle quadro 0 = 140 ms")
	assert_almost_eq(_ms(sf, &"idle", 1), 140.0, 0.01, "idle quadro 1 = 140 ms")
	assert_almost_eq(_ms(sf, &"walk", 0), 100.0, 0.01, "walk quadro 0 = 100 ms")
	assert_almost_eq(_ms(sf, &"walk", 1), 60.0, 0.01, "walk quadro 1 = 60 ms")
	assert_almost_eq(_ms(sf, &"walk", 2), 80.0, 0.01, "walk quadro 2 = 80 ms")
	assert_almost_eq(_ms(sf, &"loop", 0), 50.0, 0.01, "loop quadro 0 = 50 ms")


func test_recorte_do_quadro_vem_de_frame_do_json() -> void:
	var sf := SheetLoader.parse(_fixture(), null)["frames"] as SpriteFrames
	var atlas := sf.get_frame_texture(&"walk", 1) as AtlasTexture
	assert_eq(atlas.region, Rect2(48, 0, 16, 16), "regiao do walk_e_1")


func test_normaliza_sufixo_de_direcao_e_guarda_a_direcao() -> void:
	var idle := SheetLoader.normalizar_nome("idle_e")
	assert_eq(idle["nome"], "idle", "idle_e vira idle")
	assert_eq(idle["direcao"], "e", "direcao e guardada")
	var plataforma := SheetLoader.normalizar_nome("change_out_s")
	assert_eq(plataforma["nome"], "change_out", "tag _s de plataforma normaliza")
	assert_eq(plataforma["direcao"], "s", "direcao s guardada")
	var sem_sufixo := SheetLoader.normalizar_nome("idle")
	assert_eq(sem_sufixo["nome"], "idle", "tag sem sufixo fica igual")
	assert_eq(sem_sufixo["direcao"], "", "sem direcao")
	var r := SheetLoader.parse(_fixture(), null)
	var sf := r["frames"] as SpriteFrames
	assert_true(sf.has_animation(&"idle") and not sf.has_animation(&"idle_e"), "clipe entregue com nome normalizado")
	assert_eq((r["direcoes"] as Dictionary)["loop"], "s", "direcao do clipe loop_s guardada")
	assert_eq((r["direcoes"] as Dictionary)["walk"], "e", "direcao do clipe walk_e guardada")


func test_loop_ausente_no_json_e_true() -> void:
	var sf := SheetLoader.parse(_fixture(), null)["frames"] as SpriteFrames
	assert_true(sf.get_animation_loop(&"idle"), "sem 'spritekiln' o clipe faz loop")
	var dados := _fixture()
	dados["spritekiln"] = {"animations": {"walk": {"loop": false}}}
	var sf2 := SheetLoader.parse(dados, null)["frames"] as SpriteFrames
	assert_false(sf2.get_animation_loop(&"walk"), "loop false do JSON vale")
	assert_true(sf2.get_animation_loop(&"idle"), "clipe sem entrada em animations faz loop")


func test_contagens_por_clipe_e_quadro_64x64_com_o_gecko_json_real() -> void:
	var r := SheetLoader.carregar(JSON_REAL, PNG_REAL)
	assert_true(r["ok"], "gecko real carrega: %s" % r["erro"])
	var sf := r["frames"] as SpriteFrames
	assert_eq(sf.get_animation_names().size(), 9, "9 clipes")
	var total := 0
	for i in CLIPES_REAIS.size():
		var clipe := StringName(CLIPES_REAIS[i])
		assert_eq(sf.get_frame_count(clipe), QUADROS_REAIS[i], "quadros do clipe %s" % clipe)
		total += sf.get_frame_count(clipe)
		for q in sf.get_frame_count(clipe):
			var atlas := sf.get_frame_texture(clipe, q) as AtlasTexture
			assert_eq(atlas.region.size, Vector2(64, 64), "quadro %s/%d mede 64x64" % [clipe, q])
	assert_eq(total, 48, "48 quadros no total")
	assert_eq((r["direcoes"] as Dictionary)["idle"], "e", "idle do gecko guarda direcao e")
	assert_almost_eq(_ms(sf, &"idle", 0), 140.0, 0.01, "idle real = 140 ms")
	assert_almost_eq(_ms(sf, &"idle", 7), 140.0, 0.01, "idle real quadro 7 = 140 ms")
	assert_almost_eq(_ms(sf, &"walk", 3), 100.0, 0.01, "walk real = 100 ms")
	assert_almost_eq(_ms(sf, &"jump", 1), 120.0, 0.01, "jump real quadro 1 = 120 ms (duracao varia por quadro)")


func test_loop_dos_clipes_reais_segue_o_spritekiln_animations() -> void:
	var sf := SheetLoader.carregar(JSON_REAL, PNG_REAL)["frames"] as SpriteFrames
	var dados := JSON.parse_string(FileAccess.get_file_as_string(JSON_REAL)) as Dictionary
	var animacoes: Dictionary = (dados["spritekiln"] as Dictionary)["animations"]
	for i in CLIPES_REAIS.size():
		var clipe := CLIPES_REAIS[i]
		assert_eq(sf.get_animation_loop(StringName(clipe)), LOOPS_REAIS[i], "loop esperado de %s" % clipe)
		assert_eq(
			sf.get_animation_loop(StringName(clipe)), bool((animacoes[clipe] as Dictionary)["loop"]), "loop de %s igual ao arquivo" % clipe
		)


func test_json_sem_frame_tags_devolve_erro_controlado() -> void:
	var dados := _fixture()
	(dados["meta"] as Dictionary).erase("frameTags")
	var r := SheetLoader.parse(dados, null)
	assert_false(r["ok"], "sem frameTags nao carrega")
	assert_string_contains(r["erro"], "frameTags", "mensagem cita frameTags")
	assert_null(r["frames"], "sem SpriteFrames parcial")
	var sem_meta := SheetLoader.parse({"frames": {}}, null)
	assert_false(sem_meta["ok"], "sem meta nao carrega")
	assert_null(sem_meta["frames"], "sem meta, frames null")


func test_quadro_citado_ausente_em_frames_devolve_erro_controlado() -> void:
	var dados := _fixture()
	(dados["frames"] as Dictionary).erase("walk_e_2")
	var r := SheetLoader.parse(dados, null)
	assert_false(r["ok"], "quadro faltando nao carrega")
	assert_string_contains(r["erro"], "faixa invalida", "mensagem cita a faixa")
	assert_null(r["frames"], "sem SpriteFrames parcial (idle ja montado nao vaza)")
	var dados2 := _fixture()
	(dados2["frames"] as Dictionary)["idle_e_1"] = {"duration": 140}
	var r2 := SheetLoader.parse(dados2, null)
	assert_false(r2["ok"], "quadro sem 'frame' nao carrega")
	assert_string_contains(r2["erro"], "idle_e_1", "mensagem cita o quadro")
	var dados3 := _fixture()
	(dados3["frames"] as Dictionary)["walk_e_0"] = {"frame": {"x": 0, "y": 0, "w": 16, "h": 16}}
	var r3 := SheetLoader.parse(dados3, null)
	assert_false(r3["ok"], "quadro sem 'duration' nao carrega")
	assert_string_contains(r3["erro"], "duration", "mensagem cita duration")


func test_tag_com_faixa_invalida_devolve_erro_controlado() -> void:
	for faixa: Array in [[3, 1], [-1, 1], [0, 99]]:
		var dados := _fixture()
		((dados["meta"] as Dictionary)["frameTags"] as Array)[0] = {"name": "idle_e", "from": faixa[0], "to": faixa[1]}
		var r := SheetLoader.parse(dados, null)
		assert_false(r["ok"], "faixa %s e invalida" % [faixa])
		assert_string_contains(r["erro"], "faixa invalida", "mensagem da faixa %s" % [faixa])
		assert_null(r["frames"], "faixa %s: sem SpriteFrames parcial" % [faixa])


func test_arquivos_ausentes_ou_corrompidos_devolvem_erro_controlado() -> void:
	var sem_json := SheetLoader.carregar("res://assets/gecko/nao_existe.json", PNG_REAL)
	assert_false(sem_json["ok"], "JSON ausente")
	assert_string_contains(sem_json["erro"], "nao encontrado", "mensagem do JSON ausente")
	var sem_png := SheetLoader.carregar(JSON_REAL, "res://assets/gecko/nao_existe.png")
	assert_false(sem_png["ok"], "folha ausente")
	assert_string_contains(sem_png["erro"], "folha nao encontrada", "mensagem da folha ausente")
	var arquivo := FileAccess.open(TMP_JSON, FileAccess.WRITE)
	arquivo.store_string("{ isso nao e json")
	arquivo.close()
	var corrompido := SheetLoader.carregar(TMP_JSON, PNG_REAL)
	assert_false(corrompido["ok"], "JSON corrompido")
	assert_string_contains(corrompido["erro"], "invalido", "mensagem do JSON corrompido")
