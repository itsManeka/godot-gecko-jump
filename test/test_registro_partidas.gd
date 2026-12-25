extends GutTest

# Store do registro local de partidas: teto com descarte do mais antigo, arquivo corrompido, linha de log e isolamento
# do caminho na suite. Cada teste usa um diretorio temporario proprio.

const PRE_RUN := preload("res://test/gut_pre_run.gd")

var _dir: String = ""
var _linhas: Array[String] = []


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_registro_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_linhas = []


func after_each() -> void:
	for arquivo: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(arquivo))
	DirAccess.remove_absolute(_dir)


func _caminho() -> String:
	return _dir.path_join("registro.json")


func _store() -> RegistroPartidas:
	var store := RegistroPartidas.new(_caminho())
	store.emissor = func(linha: String) -> void: _linhas.append(linha)
	return store


func _semear(quantidade: int) -> void:
	var registros: Array = []
	for i in range(quantidade):
		registros.append({"pontos": i})
	_escrever(JSON.stringify(registros).to_utf8_buffer())


func _escrever(bytes: PackedByteArray) -> void:
	var arquivo := FileAccess.open(_caminho(), FileAccess.WRITE)
	arquivo.store_buffer(bytes)
	arquivo.close()


func _pontos(registros: Array, indice: int) -> int:
	return int((registros[indice] as Dictionary)["pontos"]) if registros.size() > 0 else -1


func test_c5329_teto_descarta_so_o_mais_antigo_e_persiste() -> void:
	var limite: int = RegistroPartidas.LIMITE
	assert_eq(limite, 100, "teto de 100 partidas")
	_semear(limite - 1)
	_store().registrar({"pontos": 1000})
	var cheio := RegistroPartidas.new(_caminho()).ler()
	assert_eq(cheio.size(), limite, "com 99 o novo entra: total 100")
	assert_eq(_pontos(cheio, 0), 0, "com 99 o mais antigo fica")
	_store().registrar({"pontos": 1001})
	var no_teto := RegistroPartidas.new(_caminho()).ler()
	assert_eq(no_teto.size(), limite, "com 100 o total segue 100")
	assert_eq(_pontos(no_teto, 0), 1, "sai so o mais antigo")
	assert_eq(_pontos(no_teto, limite - 2), 1000, "o penultimo e o anterior")
	assert_eq(_pontos(no_teto, limite - 1), 1001, "o novo entra no fim")


func test_c5330_arquivo_ausente_ou_corrompido_vale_vazio_sem_erro_e_grava_o_seguinte() -> void:
	assert_eq(_store().ler().size(), 0, "arquivo ausente vale vazio")
	var casos: Dictionary = {
		"truncado": "[{\"pontos\": 3}, {\"pon".to_utf8_buffer(),
		"lixo binario": PackedByteArray([0xff, 0xfe, 0x00, 0x81, 0x7b]),
		"objeto no lugar do array": "{\"pontos\": 3}".to_utf8_buffer(),
		"numero": "42".to_utf8_buffer(),
		"array de tipo errado": "[1, \"x\", null]".to_utf8_buffer(),
		"vazio": PackedByteArray(),
	}
	for nome: String in casos:
		_escrever(casos[nome])
		assert_eq(_store().ler().size(), 0, "%s vale vazio" % nome)
		_store().registrar({"pontos": 7})
		assert_eq(_store().ler().size(), 1, "%s: a partida seguinte e gravada" % nome)
	assert_push_error_count(0, "leitura de arquivo corrompido nao gera push_error")
	assert_engine_error_count(0, "nem erro de engine")


func test_json_valido_com_byte_zero_ou_acima_de_127_vale_vazio() -> void:
	_escrever("[{\"pontos\": 3}]".to_utf8_buffer())
	assert_eq(_store().ler().size(), 1, "controle: ASCII puro e lido")
	_escrever("[{\"curva\": \"á\"}]".to_utf8_buffer())
	assert_eq(_store().ler().size(), 0, "byte acima de 127 vale vazio")
	var com_zero := "[{\"pontos\": 3}]".to_utf8_buffer()
	com_zero.append(0)
	_escrever(com_zero)
	assert_eq(_store().ler().size(), 0, "byte 0 vale vazio")
	assert_engine_error_count(0, "sem erro de engine")


func test_registro_com_acento_nao_apaga_o_historico() -> void:
	_store().registrar({"curva": "curva-á-🦎"})
	_store().registrar({"curva": "atual-1"})
	var registros := _store().ler()
	assert_eq(registros.size(), 2, "o registro anterior continua")
	assert_eq(str((registros[0] as Dictionary)["curva"]) if registros.size() > 0 else "", "curva-á-🦎", "texto intacto")


func test_c5331_cada_registro_emite_uma_linha_com_o_prefixo_e_o_json() -> void:
	var store := _store()
	store.registrar({"pontos": 3, "motivo": "queda"})
	assert_eq(_linhas.size(), 1, "1 linha por registro")
	var linha: String = _linhas[0] if _linhas.size() > 0 else ""
	assert_true(linha.begins_with("GECKO_PARTIDA "), "prefixo fixo na linha de log")
	var json: Variant = JSON.parse_string(linha.trim_prefix("GECKO_PARTIDA "))
	assert_eq(json, JSON.parse_string(JSON.stringify(store.ler()[0])), "o resto da linha e o JSON do registro")
	store.registrar({"pontos": 4, "motivo": "sair"})
	assert_eq(_linhas.size(), 2, "o 2o registro emite mais 1 linha")


func test_c5332_sem_caminho_injetado_vale_o_caminho_de_teste_do_pre_run() -> void:
	var store := RegistroPartidas.new()
	assert_eq(store.caminho, PRE_RUN.REGISTRO_PARTIDAS_TEST_PATH, "a suite usa o caminho do gut_pre_run")
	assert_ne(store.caminho, "user://registro_partidas.json", "nunca o arquivo real")
	assert_eq(RegistroPartidas.CAMINHO_PADRAO, "user://registro_partidas.json", "padrao de producao")
