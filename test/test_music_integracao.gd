extends GutTest

# f563 T8: testes transversais da musica (autoload MusicManager + Global + AudioServer + inventario de licencas).
const DIR_SONS := "res://sounds/"
const LICENSES := "res://sounds/LICENSES.md"
const COLUNA_ARQUIVO := 1
const COLUNA_LICENCA := 5
const EPS_DB := 0.5

var _volume_original: float = 1.0


func before_each() -> void:
	_volume_original = Global.get_volume_music()
	_restaurar()


func after_each() -> void:
	_restaurar()
	Global.set_volume_music(_volume_original, false)


func _restaurar() -> void:
	MusicManager.definir_estagio(0)
	MusicManager.definir_pausado(false)


func _linhas_da_tabela() -> Array[PackedStringArray]:
	var texto: String = FileAccess.get_file_as_string(LICENSES)
	var linhas: Array[PackedStringArray] = []
	for linha in texto.split("\n"):
		var limpa: String = linha.strip_edges()
		if not limpa.begins_with("|"):
			continue
		var celulas := PackedStringArray()
		for celula in limpa.split("|"):
			celulas.append(celula.strip_edges())
		linhas.append(celulas)
	return linhas


func _oggs_de_sounds() -> Array[String]:
	var achados: Array[String] = []
	var dir := DirAccess.open(DIR_SONS)
	if dir == null:
		return achados
	for nome in dir.get_files():
		if nome.ends_with(".ogg"):
			achados.append(nome)
	return achados


func test_c1052_sequencia_estagio_pausa_volume_do_bus_e_retomada_nao_se_desfazem() -> void:
	var player: AudioStreamPlayer = MusicManager.player_musica()
	var idx: int = AudioServer.get_bus_index("Music")
	assert_gte(idx, 0, "C1052: pre-condicao, bus Music existe")
	MusicManager.definir_estagio(1)
	assert_eq(MusicManager.estagio_atual(), 1, "C1052: definir_estagio(1) leva a e1")
	MusicManager.definir_pausado(true)
	assert_true(MusicManager.esta_atenuado(), "C1052: pausar atenua")
	assert_eq(MusicManager.estagio_atual(), 1, "C1052: a pausa nao desfaz o estagio")
	Global.set_volume_music(0.5, false)
	var db_esperado: float = OptionsStore.volume_linear_to_db(0.5)
	assert_lt(db_esperado, -1.0, "C1052: pre-condicao, 0.5 linear fica abaixo de -1 dB no bus")
	assert_almost_eq(AudioServer.get_bus_volume_db(idx), db_esperado, 0.01, "C1052: o volume 0.5 chega ao bus Music")
	assert_eq(MusicManager.estagio_atual(), 1, "C1052: mudar o volume nao desfaz o estagio")
	assert_true(MusicManager.esta_atenuado(), "C1052: mudar o volume nao desfaz a atenuacao")
	MusicManager.definir_pausado(false)
	await wait_until(func() -> bool: return absf(player.volume_db) < EPS_DB, 5.0)
	assert_almost_eq(player.volume_db, 0.0, EPS_DB, "C1052: ao retomar o player volta a 0 dB")
	assert_false(MusicManager.esta_atenuado(), "C1052: retomar tira a atenuacao")
	assert_eq(MusicManager.estagio_atual(), 1, "C1052: o estagio 1 segue depois da retomada")
	assert_almost_eq(AudioServer.get_bus_volume_db(idx), db_esperado, 0.01, "C1052: retomar nao mexe no volume do bus Music")


func test_c1053_todo_ogg_tem_linha_em_licenses_e_nenhuma_musica_tem_nc_ou_nd() -> void:
	var oggs := _oggs_de_sounds()
	assert_gte(oggs.size(), 4, "C1053: pre-condicao, ao menos as 4 faixas de musica em sounds/")
	var linhas := _linhas_da_tabela()
	assert_gt(linhas.size(), 0, "C1053: pre-condicao, LICENSES.md tem tabela")
	var por_arquivo: Dictionary = {}
	for celulas in linhas:
		if celulas.size() > COLUNA_LICENCA:
			por_arquivo[celulas[COLUNA_ARQUIVO]] = celulas
	var rx := RegEx.new()
	rx.compile("(^|[^A-Za-z])(NC|ND)([^A-Za-z]|$)")
	for nome in oggs:
		assert_true(por_arquivo.has(nome), "C1053: %s sem linha em LICENSES.md" % nome)
		if not por_arquivo.has(nome):
			continue
		var licenca: String = (por_arquivo[nome] as PackedStringArray)[COLUNA_LICENCA]
		assert_ne(licenca, "", "C1053: %s com licenca vazia" % nome)
		assert_null(rx.search(licenca), "C1053: %s tem licenca NC/ND (%s)" % [nome, licenca])
