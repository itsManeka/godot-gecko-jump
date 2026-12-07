extends GutTest

# Flag "tutorial visto" (TutorialFlag). Todo cenario usa TEST_PATH; nenhum toca user://options.cfg real.

const TEST_PATH := "user://test_tutorial_flag.cfg"
const BAD_PATH := "user://naoexiste_tutorial/x.cfg"


func before_each() -> void:
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	TutorialFlag.limpar_espelho_mecanicas()
	_limpar()


func after_each() -> void:
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	TutorialFlag.limpar_espelho_mecanicas()
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _escrever_cfg_visto(valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("tutorial", "visto", valor)
	cfg.save(TEST_PATH)


func test_sem_arquivo_nao_visto() -> void:
	assert_false(TutorialFlag.new(OptionsStore.new(TEST_PATH)).visto())


func test_marcar_grava_e_visto_vira_true() -> void:
	var flag := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	flag.marcar()
	assert_true(flag.visto())
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK)
	assert_eq(cfg.get_value("tutorial", "visto", null), true)


func test_valor_true_gravado_conta_como_visto() -> void:
	_escrever_cfg_visto(true)
	assert_true(TutorialFlag.new(OptionsStore.new(TEST_PATH)).visto())


func test_c189_tipo_errado_nao_conta_como_visto() -> void:
	for valor in ["sim", 1, null]:
		_escrever_cfg_visto(valor)
		assert_false(
			TutorialFlag.new(OptionsStore.new(TEST_PATH)).visto(), "valor %s nao deve contar" % str(valor)
		)


func test_c190_cfg_com_lixo_nao_visto_sem_erro() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("@@ nao e cfg")
	f.close()
	assert_false(TutorialFlag.new(OptionsStore.new(TEST_PATH)).visto(), "cfg com lixo nao conta como visto")


func test_c191_marcar_preserva_volumes_gravados() -> void:
	var store := OptionsStore.new(TEST_PATH)
	store.save_music(0.25)
	store.save_sfx(0.5)
	TutorialFlag.new(store).marcar()
	var lido := OptionsStore.new(TEST_PATH)
	assert_eq(lido.load_music(), 0.25, "music preservado apos marcar")
	assert_eq(lido.load_sfx(), 0.5, "sfx preservado apos marcar")


func test_c192_escrita_falha_nao_lanca_e_espelho_vale() -> void:
	var flag := TutorialFlag.new(OptionsStore.new(BAD_PATH))
	assert_false(flag.visto())
	flag.marcar()
	assert_true(flag.visto(), "espelho vale com a escrita falhando")
	assert_false(FileAccess.file_exists(BAD_PATH))


func test_c1734_marcar_mecanica_nao_marca_outra_nem_a_aula() -> void:
	var flag := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	flag.marcar_mecanica("racha")
	assert_true(flag.visto_mecanica("racha"), "a mecanica marcada conta")
	assert_false(flag.visto_mecanica("power_up"), "power_up nao foi marcada")
	assert_false(flag.visto_mecanica("borda"), "borda nao foi marcada")
	assert_false(flag.visto(), "marcar mecanica nao marca a aula")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK, "arquivo gravado")
	assert_false(cfg.has_section_key("tutorial", "visto"), "a aula continua sem chave visto")


func test_c1735_mecanica_persiste_na_reabertura_e_ausente_e_falsa() -> void:
	var escritor := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	escritor.marcar_mecanica("racha")
	escritor.marcar()
	# Reabertura = processo novo: zera o espelho e o da aula antes de ler do arquivo
	TutorialFlag.limpar_espelho_mecanicas()
	Global.tutorial_visto_espelho = false
	var reaberto := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	assert_true(reaberto.visto_mecanica("racha"), "reabertura le dica_racha como visto")
	assert_false(reaberto.visto_mecanica("power_up"), "mecanica ausente = nao visto")
	assert_true(reaberto.visto(), "aula persistida na reabertura")


func test_c1736_valor_nao_bool_na_chave_da_mecanica_ou_aula_nao_conta() -> void:
	for valor in ["true", 1, null]:
		var cfg := ConfigFile.new()
		cfg.set_value("tutorial", "dica_racha", valor)
		cfg.set_value("tutorial", "visto", valor)
		cfg.save(TEST_PATH)
		var flag := TutorialFlag.new(OptionsStore.new(TEST_PATH))
		assert_false(flag.visto_mecanica("racha"), "dica_racha com %s nao conta" % str(valor))
		assert_false(flag.visto(), "visto com %s nao conta" % str(valor))


func test_c1737_escrita_falha_espelho_por_mecanica_vale_e_nao_vaza() -> void:
	var flag := TutorialFlag.new(OptionsStore.new(BAD_PATH))
	assert_false(flag.visto_mecanica("racha"), "antes de marcar, nao visto")
	flag.marcar_mecanica("racha")
	assert_true(flag.visto_mecanica("racha"), "espelho por mecanica vale com a escrita falhando")
	assert_false(flag.visto_mecanica("power_up"), "flag nao vaza para outra mecanica")
	assert_false(flag.visto(), "flag de mecanica nao vaza para a aula")
	assert_false(FileAccess.file_exists(BAD_PATH))


func test_c1738_migracao_visto_legado_sem_reescrita() -> void:
	_escrever_cfg_visto(true)
	var antes := FileAccess.get_file_as_bytes(TEST_PATH)
	var flag := TutorialFlag.new(OptionsStore.new(TEST_PATH))
	assert_true(flag.visto(), "visto legado = aula vista")
	for mecanica in ["racha", "power_up", "borda"]:
		assert_false(flag.visto_mecanica(mecanica), "dica %s nao vista no legado (D2)" % mecanica)
	assert_eq(FileAccess.get_file_as_bytes(TEST_PATH), antes, "leitura nao reescreve o arquivo")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK, "arquivo legivel")
	assert_false(cfg.has_section_key("tutorial", "dica_racha"), "nenhuma chave de dica gravada na leitura")


func test_c1739_chave_gravada_e_tutorial_dica_mecanica_e_nada_em_res() -> void:
	TutorialFlag.new(OptionsStore.new(TEST_PATH)).marcar_mecanica("racha")
	assert_false(FileAccess.get_file_as_string("res://scripts/TutorialFlag.gd").contains("res://"), "a producao nao cita res:// para gravar")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK, "arquivo gravado")
	assert_eq(cfg.get_value("tutorial", "dica_racha", null), true, "tutorial/dica_racha = true")
	assert_eq(cfg.get_section_keys("tutorial").size(), 1, "so a chave da mecanica na secao tutorial")
	assert_false(cfg.has_section_key("tutorial", "dica_power_up"), "nenhuma chave de outra mecanica")
