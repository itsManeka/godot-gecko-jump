extends GutTest

# f670 T5: RankingConfigJogo (arquivo local fora do git) e o que o repo promete sobre ele (.gitignore, .example,
# export). O arquivo e sempre de um diretorio temporario: nenhum teste le ou grava o res://ranking_local.cfg real.

const CHAVE_TESTE := "chave-de-teste-distinta"
# Host permitido no ambiente dev (allowlist de RankingConfigJogo.HOSTS_DEV) com caminho proprio, distinto do example.
const URL_TESTE := "https://chumgames-dev.web.app/api-c1211"

const URL_PROD := "https://chumgames-prod.web.app/api"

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


func test_dev_monta_config_com_valores_do_arquivo_e_ambiente_desconhecido_desliga() -> void:
	var config := _carregar(_escrever(_cfg("dev", URL_TESTE, CHAVE_TESTE)), false)
	assert_not_null(config, "dev valido devia montar a config")
	assert_eq(config.game_id, "gecko-jump", "game_id fixo do jogo")
	assert_eq(config.api_base_url, URL_TESTE, "api_base_url vem do arquivo")
	assert_eq(config.firebase_api_key, CHAVE_TESTE, "firebase_api_key vem do arquivo")
	assert_eq(config.identity_toolkit_url, ChumGamesConfig.PROD_IDENTITY_TOOLKIT_URL, "dev usa o Auth do Google")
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


# Allowlist do host em dev (07-security Baixo #1). Cada entrada e linha bem formada para o pre-filtro, entao a recusa
# vem do ramo `dev` (e a mesma chave valida com o host permitido monta a config, provado nos testes de aceite).
func _assert_host_alheio_nulo(url: String) -> void:
	var caminho := _escrever(_cfg("dev", url, CHAVE_TESTE))
	assert_null(_carregar(caminho), "dev com url '%s': config nula (host fora da allowlist)" % url)
	assert_eq(_avisos.size(), 1, "recusa pela allowlist: 1 aviso, nao o 'malformado' do parser")
	assert_false(_avisos[0].contains("malformado"), "a recusa veio do ramo dev, nao do pre-filtro de linhas")


func test_dev_recusa_host_com_sufixo_alheio() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app.evil.invalid/api")


func test_dev_recusa_userinfo_simples() -> void:
	_assert_host_alheio_nulo("https://user@evil.invalid/api")


func test_dev_recusa_host_permitido_como_userinfo() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app@evil.invalid/api")


func test_dev_recusa_host_permitido_com_porta_x_como_userinfo() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app:x@evil.invalid/api")


func test_dev_recusa_host_alheio_com_esquema_em_maiusculas() -> void:
	_assert_host_alheio_nulo("HTTPS://EVIL.INVALID/api")


func test_dev_recusa_host_alheio_https() -> void:
	_assert_host_alheio_nulo("https://evil.invalid/api")


func test_dev_recusa_url_sem_esquema() -> void:
	_assert_host_alheio_nulo("chumgames-dev.web.app/api")


func test_dev_recusa_url_relativa() -> void:
	_assert_host_alheio_nulo("/api")


func test_dev_recusa_espaco_no_host() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev .web.app/api")


func test_dev_recusa_homografo_unicode_no_host() -> void:
	# `е` abaixo e o cirilico U+0435, nao o `e` latino.
	_assert_host_alheio_nulo("https://chumgames-dеv.web.app/api")


func test_dev_recusa_porta_diferente_de_443() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app:8443/api")


func test_dev_recusa_porta_repetida() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app:443:443/api")


func test_dev_recusa_porta_vazia() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app:/api")


func test_dev_recusa_host_alheio_com_userinfo_depois_de_interrogacao() -> void:
	_assert_host_alheio_nulo("https://evil.invalid?@chumgames-dev.web.app/api")


func test_dev_recusa_host_alheio_com_userinfo_depois_de_cerquilha() -> void:
	_assert_host_alheio_nulo("https://evil.invalid#@chumgames-dev.web.app/api")


func test_dev_recusa_host_com_ponto_final() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev.web.app./api")


func test_dev_recusa_host_com_percent_encoding() -> void:
	_assert_host_alheio_nulo("https://chumgames-dev%2eweb.app/api")


func test_dev_recusa_barra_invertida_no_host() -> void:
	# A barra invertida ja e recusada pelo pre-filtro de linhas (`malformado`): o que importa e a config nula.
	var caminho := _escrever(_cfg("dev", "https://chumgames-dev.web.app\\@evil.invalid/api", CHAVE_TESTE))
	assert_null(_carregar(caminho), "barra invertida no host: config nula")


func test_dev_aceita_host_permitido_seguido_de_query_ou_fragmento() -> void:
	var query := _carregar(_escrever(_cfg("dev", "https://chumgames-dev.web.app?x=1", CHAVE_TESTE)))
	assert_not_null(query, "`?` encerra a authority: host permitido aceito")
	var frag := _carregar(_escrever(_cfg("dev", "https://chumgames-dev.web.app#x", CHAVE_TESTE), "frag.cfg"))
	assert_not_null(frag, "`#` encerra a authority: host permitido aceito")
	assert_eq(_avisos.size(), 0, "entradas aceitas nao avisam")


func test_dev_aceita_so_o_host_permitido_com_caixa_e_porta_443() -> void:
	var simples := _carregar(_escrever(_cfg("dev", "https://chumgames-dev.web.app/api", CHAVE_TESTE)))
	assert_not_null(simples, "host permitido: config valida")
	var caixa := _carregar(_escrever(_cfg("dev", "HTTPS://CHUMGAMES-DEV.WEB.APP/api", CHAVE_TESTE), "caixa.cfg"))
	assert_not_null(caixa, "esquema e host sao comparados sem caixa")
	# Regra declarada: a porta padrao do https (443) explicita e aceita; qualquer outra porta nao.
	var porta := _carregar(_escrever(_cfg("dev", "https://chumgames-dev.web.app:443/api", CHAVE_TESTE), "porta.cfg"))
	assert_not_null(porta, "porta 443 explicita no host permitido: aceita")
	assert_eq(_avisos.size(), 0, "entradas aceitas nao avisam")


# Ambiente `prod` (f724 T1): allowlist propria, mesma regra da dev.
func _assert_prod_nulo(url: String, chave: String = CHAVE_TESTE) -> void:
	_avisos.clear()
	var caminho := _escrever(_cfg("prod", url, chave))
	assert_null(_carregar(caminho), "prod com url '%s': config nula" % url)
	assert_eq(_avisos.size(), 1, "prod invalido: exatamente 1 aviso, nunca erro de engine")


func test_prod_valido_monta_config_com_valores_exatos() -> void:
	for url: String in [URL_PROD, "https://chumgames-prod.web.app:443/api", "HTTPS://CHUMGAMES-PROD.WEB.APP/api"]:
		var config := _carregar(_escrever(_cfg("prod", url, CHAVE_TESTE)), false)
		assert_not_null(config, "prod valido '%s' (release) devia montar a config" % url)
		assert_eq(config.api_base_url, url, "api_base_url vem do arquivo")
		assert_eq(config.firebase_api_key, CHAVE_TESTE, "firebase_api_key vem do arquivo")
		assert_eq(config.game_id, "gecko-jump", "game_id fixo do jogo")
		assert_eq(config.identity_toolkit_url, ChumGamesConfig.PROD_IDENTITY_TOOLKIT_URL, "prod usa o Auth do Google")
	assert_not_null(_carregar(_escrever(_cfg("prod", URL_PROD, CHAVE_TESTE), "debug.cfg"), true), "prod tambem em debug")
	assert_eq(_avisos.size(), 0, "prod valido nao avisa")


func test_prod_recusa_host_de_dev() -> void:
	_assert_prod_nulo("https://chumgames-dev.web.app/api")


func test_dev_recusa_host_de_prod() -> void:
	_assert_host_alheio_nulo("https://chumgames-prod.web.app/api")


func test_prod_recusa_http() -> void:
	_assert_prod_nulo("http://chumgames-prod.web.app/api")


func test_prod_recusa_userinfo() -> void:
	_assert_prod_nulo("https://chumgames-prod.web.app@evil.invalid/api")


func test_prod_recusa_porta_diferente_de_443() -> void:
	_assert_prod_nulo("https://chumgames-prod.web.app:8443/api")


func test_prod_recusa_sufixo_ou_prefixo_de_host() -> void:
	_assert_prod_nulo("https://chumgames-prod.web.app.evil.invalid/api")
	_assert_prod_nulo("https://evilchumgames-prod.web.app/api")


func test_prod_recusa_chave_vazia() -> void:
	_assert_prod_nulo(URL_PROD, "")


func test_prod_recusa_url_vazia() -> void:
	_assert_prod_nulo("")


func test_prod_invalido_emite_no_maximo_um_aviso_por_chamada() -> void:
	_carregar(_escrever(_cfg("prod", "https://chumgames-dev.web.app/api", "")))
	assert_eq(_avisos.size(), 1, "prod invalido (host e chave errados): exatamente 1 aviso por chamada")
	_avisos.clear()
	_carregar(_escrever(_cfg("prod", URL_PROD, CHAVE_TESTE), "valido.cfg"))
	assert_eq(_avisos.size(), 0, "prod valido: nenhum aviso")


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


func test_example_documenta_google_web_client_id_sem_valor_real() -> void:
	var texto := FileAccess.get_file_as_string("res://ranking_local.cfg.example")
	assert_true(texto.contains("google_web_client_id"), "o .example documenta a chave google_web_client_id")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://ranking_local.cfg.example"), OK, "o .example parseia")
	assert_true(cfg.has_section_key("ranking", "google_web_client_id"), "o .example tem a chave google_web_client_id")
	assert_eq(
		str(cfg.get_value("ranking", "google_web_client_id", "x")),
		"",
		"google_web_client_id do .example sem valor real (vazio)"
	)
	assert_eq(RankingConfigJogo.google_web_client_id_de("res://ranking_local.cfg.example"), "", "example: id vazio")


func test_google_web_client_id_le_valor_valido_do_arquivo() -> void:
	var id := "123456789012-abcdef0123456789.apps.googleusercontent.com"
	var texto := _cfg("prod", URL_PROD, CHAVE_TESTE) + 'google_web_client_id="%s"\n' % id
	var caminho := _escrever(texto)
	assert_eq(RankingConfigJogo.google_web_client_id_de(caminho), id, "google_web_client_id lido do arquivo")
	assert_not_null(_carregar(caminho), "a chave extra nao atrapalha o carregar()")
	assert_eq(_avisos.size(), 0, "sem aviso")


func test_google_web_client_id_ausente_ou_invalido_vira_string_vazia_sem_crash() -> void:
	var sem_chave := _escrever(_cfg("prod", URL_PROD, CHAVE_TESTE), "sem_google.cfg")
	assert_eq(RankingConfigJogo.google_web_client_id_de(sem_chave), "", "chave ausente: string vazia")
	assert_not_null(_carregar(sem_chave), "sem a chave o ranking segue ligado (carregar() valido)")
	var ruins: Array[String] = ["abc", "123-ABC.apps.googleusercontent.com", "123-abc.apps.googleusercontent.com.evil", ""]
	for ruim: String in ruins:
		var caminho := _escrever(_cfg("prod", URL_PROD, CHAVE_TESTE) + 'google_web_client_id="%s"\n' % ruim, "ruim.cfg")
		assert_eq(RankingConfigJogo.google_web_client_id_de(caminho), "", "valor '%s' fora do formato: vazio" % ruim)
	assert_eq(RankingConfigJogo.google_web_client_id_de(_dir.path_join("nao_existe.cfg")), "", "arquivo ausente: vazio")
	assert_eq(
		RankingConfigJogo.google_web_client_id_de(_escrever("isso nao e cfg\n[ranking", "mal.cfg")), "", "malformado: vazio"
	)
	assert_eq(_avisos.size(), 0, "nenhum aviso em nenhum desses casos")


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
