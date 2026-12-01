extends GutTest

# RankingApelidoStore: cache local do apelido. Cenarios C1278-C1281. Caminho injetado em user:// de teste;
# o arquivo real (user://ranking_apelido.cfg) nunca e tocado.

const StoreScript := preload("res://scripts/RankingApelidoStore.gd")
const DadosLocaisScript := preload("res://scripts/RankingDadosLocais.gd")

const CAMINHO := "user://test_ranking_apelido_store.cfg"
const REAL := "user://ranking_apelido.cfg"

var _real_antes: Variant = null


func before_all() -> void:
	_real_antes = FileAccess.get_file_as_bytes(REAL) if FileAccess.file_exists(REAL) else null


func before_each() -> void:
	_apagar_teste()


func after_each() -> void:
	_apagar_teste()


func _apagar_teste() -> void:
	for c in [CAMINHO, CAMINHO + ".tmp"]:
		if FileAccess.file_exists(c):
			DirAccess.remove_absolute(c)


func _escrever_bytes(bytes: PackedByteArray) -> void:
	var f := FileAccess.open(CAMINHO, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func test_ausente_le_vazio_e_grava_le_de_volta() -> void:
	var store := StoreScript.new(CAMINHO)
	assert_eq(store.ler(), "", "sem arquivo = sem apelido")
	assert_true(store.gravar("Ana"), "gravar devolve true")
	assert_eq(StoreScript.new(CAMINHO).ler(), "Ana", "outra instancia le do disco")


# C1278 [mutacao]
func test_c1278_arquivo_corrompido_ou_com_tipo_errado_le_vazio_sem_erro() -> void:
	var store := StoreScript.new(CAMINHO)
	_escrever_bytes(PackedByteArray([0, 255, 254, 1, 2, 3, 200, 7]))
	assert_eq(store.ler(), "", "C1278: bytes lixo = sem apelido")
	_escrever_bytes("[apelido]\nnickname=5\n".to_utf8_buffer())
	assert_eq(store.ler(), "", "C1278: nickname=5 (nao String) = sem apelido")


# C1279 [mutacao]
func test_c1279_gravar_vazio_ou_so_espacos_nao_grava_nem_apaga() -> void:
	var store := StoreScript.new(CAMINHO)
	store.gravar("Ana")
	assert_false(store.gravar(""), "C1279: vazio devolve false")
	assert_eq(store.ler(), "Ana", "C1279: vazio nao apaga")
	assert_false(store.gravar("   "), "C1279: espacos devolve false")
	assert_eq(store.ler(), "Ana", "C1279: espacos nao apagam")


# C1280
func test_c1280_sem_tmp_limpar_e_lista_de_dados_locais() -> void:
	var store := StoreScript.new(CAMINHO)
	store.gravar("Ana")
	assert_false(FileAccess.file_exists(CAMINHO + ".tmp"), "C1280: nenhum .tmp apos gravar")
	assert_true(FileAccess.file_exists(CAMINHO), "C1280: arquivo gravado")
	var f := FileAccess.open(CAMINHO + ".tmp", FileAccess.WRITE)
	f.store_string("x")
	f.close()
	store.limpar()
	assert_false(FileAccess.file_exists(CAMINHO), "C1280: limpar apaga o arquivo")
	assert_false(FileAccess.file_exists(CAMINHO + ".tmp"), "C1280: limpar apaga o .tmp")
	store.limpar()
	var padrao := StoreScript.caminho_padrao()
	assert_true(DadosLocaisScript.caminhos().has(padrao), "C1280: caminhos() contem o caminho padrao")
	assert_true(DadosLocaisScript.caminho_permitido(padrao), "C1280: guarda aceita o caminho padrao")


# C1281 [mutacao]
func test_c1281_caminho_padrao_isolado_nao_toca_o_arquivo_real() -> void:
	assert_ne(StoreScript.caminho_padrao(), REAL, "C1281: caminho padrao redirecionado pelo pre_run")
	StoreScript.new().gravar("Isolado")
	var agora: Variant = FileAccess.get_file_as_bytes(REAL) if FileAccess.file_exists(REAL) else null
	assert_eq(agora, _real_antes, "C1281: arquivo real igual ao de antes da suite")
	StoreScript.new().limpar()
