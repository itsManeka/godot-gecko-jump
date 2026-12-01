extends GutTest

# f670 T5: RankingConfigJogo (arquivo local fora do git) e o que o repo promete sobre ele (.gitignore, .example,
# export). O arquivo e sempre de um diretorio temporario: nenhum teste le ou grava o res://ranking_local.cfg real.

const CHAVE_TESTE := "chave-de-teste-distinta"
const URL_TESTE := "https://api-teste.exemplo.test/api"

var _dir: String = ""
var _avisos: Array[String] = []


func before_each() -> void:
	_dir = OS.get_temp_dir().path_join("gecko_t5_cfg_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	_avisos.clear()


func after_each() -> void:
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)


func _escrever(texto: String, nome: String = "ranking_local.cfg") -> String:
	var caminho := _dir.path_join(nome)
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	arquivo.store_string(texto)
	arquivo.close()
	return caminho


func _cfg(ambiente: String, url: String, chave: String) -> String:
	return '[ranking]\nambiente="%s"\napi_base_url="%s"\nfirebase_api_key="%s"\n' % [ambiente, url, chave]


func _aviso(mensagem: String) -> void:
	_avisos.append(mensagem)


func _carregar(caminho: String, is_debug: bool = true) -> ChumGamesConfig:
	return RankingConfigJogo.carregar(caminho, is_debug, _aviso)


func _linhas(caminho: String) -> PackedStringArray:
	var linhas := PackedStringArray()
	for linha: String in FileAccess.get_file_as_string(caminho).split("\n"):
		linhas.append(linha.strip_edges())
	return linhas


func test_dev_monta_config_com_valores_do_arquivo_e_prod_ou_desconhecido_desligam() -> void:
	var config := _carregar(_escrever(_cfg("dev", URL_TESTE, CHAVE_TESTE)), false)
	assert_not_null(config, "dev valido devia montar a config")
	assert_eq(config.game_id, "gecko-jump", "game_id fixo do jogo")
	assert_eq(config.api_base_url, URL_TESTE, "api_base_url vem do arquivo")
	assert_eq(config.firebase_api_key, CHAVE_TESTE, "firebase_api_key vem do arquivo")
	assert_eq(config.identity_toolkit_url, ChumGamesConfig.PROD_IDENTITY_TOOLKIT_URL, "dev usa o Auth do Google")
	assert_null(_carregar(_escrever(_cfg("prod", URL_TESTE, CHAVE_TESTE))), "prod ainda nao existe: config nula")
	assert_null(_carregar(_escrever(_cfg("staging", URL_TESTE, CHAVE_TESTE))), "ambiente desconhecido: config nula")


func test_emulador_so_em_build_debug() -> void:
	var caminho := _escrever(_cfg("emulador", "http://127.0.0.1:5030/api", CHAVE_TESTE))
	var debug := _carregar(caminho, true)
	assert_not_null(debug, "emulador em debug devia montar a config")
	assert_eq(debug.identity_toolkit_url.begins_with(ChumGamesConfig.EMULATOR_HOST), true, "Auth aponta para o emulador")
	assert_eq(debug.game_id, "gecko-jump", "game_id fixo do jogo")
	assert_null(_carregar(caminho, false), "emulador em release: config nula")


func test_arquivo_ausente_devolve_config_nula_sem_aviso() -> void:
	assert_null(_carregar(_dir.path_join("nao_existe.cfg")), "arquivo ausente: config nula")
	assert_eq(_avisos.size(), 0, "arquivo ausente e o caso normal: sem aviso")


func test_cfg_malformado_devolve_config_nula_sem_erro() -> void:
	assert_null(_carregar(_escrever("isso nao e cfg\n[ranking")), "cfg malformado: config nula")
	assert_eq(_avisos.size(), 1, "1 aviso, nunca push_error (o GUT reprova erro de engine)")
	assert_true(_avisos[0].contains("malformado"), "aviso de arquivo malformado, pego pelo pre-filtro de linhas")
	# Valor sem aspas: o parser do ConfigFile imprimiria `ERROR:`; so o pre-filtro de linhas o evita.
	_avisos.clear()
	assert_null(_carregar(_escrever('[ranking]\nambiente=dev\n', "sem_aspas.cfg")), "valor sem aspas: config nula")
	assert_eq(_avisos.size(), 1, "valor sem aspas: 1 aviso e nenhum erro de engine")


func test_chave_ausente_ou_vazia_devolve_config_nula() -> void:
	assert_null(_carregar(_escrever(_cfg("dev", URL_TESTE, ""))), "chave vazia: config nula")
	var sem_chave := '[ranking]\nambiente="dev"\napi_base_url="%s"\n' % URL_TESTE
	assert_null(_carregar(_escrever(sem_chave, "sem_chave.cfg")), "chave ausente: config nula")


func test_url_nao_https_ou_vazia_devolve_config_nula_e_emulador_aceita_http_local() -> void:
	assert_null(_carregar(_escrever(_cfg("dev", "http://api.exemplo.test/api", CHAVE_TESTE))), "dev com http: nula")
	assert_null(_carregar(_escrever(_cfg("dev", "http://127.0.0.1:5030/api", CHAVE_TESTE))), "dev exige https mesmo local")
	assert_null(_carregar(_escrever(_cfg("dev", "", CHAVE_TESTE))), "dev com url vazia: nula")
	var emulador := _carregar(_escrever(_cfg("emulador", "http://127.0.0.1:5030/api", CHAVE_TESTE)), true)
	assert_not_null(emulador, "emulador aceita http local")


func test_ambiente_vazio_ou_desconhecido_devolve_config_nula() -> void:
	assert_null(_carregar(_escrever(_cfg("", URL_TESTE, CHAVE_TESTE))), "ambiente vazio: nula")
	assert_null(_carregar(_escrever(_cfg("homolog", URL_TESTE, CHAVE_TESTE))), "ambiente desconhecido: nula")


func test_aviso_unico_nunca_erro_em_arquivo_ausente_ou_invalido() -> void:
	_carregar(_dir.path_join("nao_existe.cfg"))
	assert_lte(_avisos.size(), 1, "ausente: no maximo 1 aviso")
	_avisos.clear()
	_carregar(_escrever(_cfg("dev", "http://api.exemplo.test/api", "")))
	assert_eq(_avisos.size(), 1, "invalido: exatamente 1 aviso por chamada")


func test_example_existe_com_as_chaves_e_nao_liga_o_servico() -> void:
	assert_true(FileAccess.file_exists("res://ranking_local.cfg.example"), "ranking_local.cfg.example versionado")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://ranking_local.cfg.example"), OK, "o .example parseia")
	for chave: String in ["ambiente", "api_base_url", "firebase_api_key"]:
		assert_true(cfg.has_section_key("ranking", chave), "o .example tem a chave %s" % chave)
	assert_null(
		RankingConfigJogo.carregar("res://ranking_local.cfg.example", true, _aviso), "placeholder nao liga o servico"
	)


func test_gitignore_ignora_o_cfg_local_e_nao_o_example() -> void:
	var linhas := _linhas("res://.gitignore")
	assert_true(linhas.has("ranking_local.cfg"), ".gitignore tem ranking_local.cfg")
	var ignora_example := false
	for linha: String in linhas:
		if linha.is_empty() or linha.begins_with("#") or linha.begins_with("!"):
			continue
		if "ranking_local.cfg.example".match(linha):
			ignora_example = true
	assert_false(ignora_example, ".gitignore nao pode ignorar o .example")


func test_export_inclui_o_cfg_local_no_pck() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg parseia")
	var inclui := false
	for padrao: String in str(cfg.get_value("preset.0", "include_filter", "")).split(","):
		if padrao.strip_edges() == "ranking_local.cfg":
			inclui = true
	assert_true(inclui, "include_filter do preset Web inclui ranking_local.cfg (nao-recurso so entra por ele)")
	var excluido := false
	for padrao: String in str(cfg.get_value("preset.0", "exclude_filter", "")).split(","):
		var p := padrao.strip_edges()
		if not p.is_empty() and "ranking_local.cfg".match(p):
			excluido = true
	assert_false(excluido, "exclude_filter nao pode cobrir ranking_local.cfg")


func test_nenhuma_chave_no_repo() -> void:
	var proibidos := [
		RegEx.create_from_string("AIza[0-9A-Za-z_-]{35}"),
		RegEx.create_from_string("private_key"),
		RegEx.create_from_string("service_account"),
	]
	for caminho: String in [
		"res://scripts/RankingConfigJogo.gd",
		"res://ranking_local.cfg.example",
		"res://project.godot",
		"res://export_presets.cfg",
	]:
		var texto := FileAccess.get_file_as_string(caminho)
		assert_false(texto.is_empty(), "%s lido" % caminho)
		for re: RegEx in proibidos:
			assert_null(re.search(texto), "%s nao pode conter %s" % [caminho, re.get_pattern()])
