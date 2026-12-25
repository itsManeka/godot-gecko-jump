extends GutTest

# f674 T1: URL da politica por ambiente e abridor injetavel (nenhum teste abre navegador de verdade).

const URL_DEV := "https://chumgames-dev.web.app/privacidade"
const URL_PROD := "https://chumgames-prod.web.app/privacidade"

var _abertas: Array[String] = []


func before_each() -> void:
	_abertas.clear()
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.abridor_real = Callable()
	RankingPrivacidade.ultima_url_suprimida = ""


func _abridor(url: String) -> void:
	_abertas.append(url)


func after_each() -> void:
	RankingPrivacidade.headless_forcado = -1
	RankingPrivacidade.abridor_real = Callable()
	RankingPrivacidade.ultima_url_suprimida = ""


func test_f872_url_de_host_test_e_suprimida_mesmo_fora_do_headless() -> void:
	RankingPrivacidade.headless_forcado = 0
	RankingPrivacidade.abridor_real = _abridor
	for url: String in [
		"https://ranking-falso.exemplo.test/entrar?c=ABC",
		"https://exemplo.test",
		"https://Exemplo.TEST:8443/a",
		"https://exemplo.test?x=1",
		"https://exemplo.test#topo",
		"https://usuario@exemplo.test/a",
		"https://exemplo.test./a",
	]:
		RankingPrivacidade.ultima_url_suprimida = ""
		assert_false(RankingPrivacidade.abrir_url(url), "%s: nao abre" % url)
		assert_eq(RankingPrivacidade.ultima_url_suprimida, url, "%s: fica registrada" % url)
	assert_eq(_abertas.size(), 0, "o abridor real nunca e chamado para .test")


func test_f872_url_com_test_fora_do_ultimo_rotulo_do_host_abre() -> void:
	RankingPrivacidade.headless_forcado = 0
	RankingPrivacidade.abridor_real = _abridor
	var urls: Array[String] = [
		"https://chumgames-prod.web.app/privacidade",
		"https://real.com/a.test",
		"https://x.test.evil.com/",
		"https://real.com/?u=https://a.test",
		"https://exemplo.invalid/",
		"https://a.test@real.com/",
		"https://real.com:443#a.test",
		"https://contest/",
	]
	for url: String in urls:
		assert_true(RankingPrivacidade.abrir_url(url), "%s: abre" % url)
	assert_eq(_abertas, urls, "o abridor real recebe cada URL")
	assert_eq(RankingPrivacidade.ultima_url_suprimida, "", "nada suprimido")


func test_url_politica_dev_emulador_e_prod_tem_url_e_vazio_ou_desconhecido_nao() -> void:
	assert_eq(RankingPrivacidade.url_politica("dev"), URL_DEV, "dev: URL da politica")
	assert_eq(RankingPrivacidade.url_politica("emulador"), URL_DEV, "emulador: mesma URL de dev")
	assert_eq(RankingPrivacidade.url_politica("prod"), URL_PROD, "prod: URL da politica de prod")
	assert_eq(RankingPrivacidade.url_politica(""), "", "vazio: sem URL")
	assert_eq(RankingPrivacidade.url_politica("xyz"), "", "desconhecido: sem URL")


func test_abrir_politica_com_url_vazia_devolve_false_e_nao_chama_o_abridor() -> void:
	var chamadas := [0]
	var contador := func(_url: String) -> void: chamadas[0] += 1
	assert_false(RankingPrivacidade.abrir_politica("", contador), "vazio: false")
	assert_false(RankingPrivacidade.abrir_politica("xyz", contador), "desconhecido: false")
	assert_eq(chamadas[0], 0, "abridor nunca chamado sem URL")


func test_abrir_politica_prod_chama_o_abridor_uma_vez_com_a_url_de_prod() -> void:
	assert_true(RankingPrivacidade.abrir_politica("prod", _abridor), "prod: true")
	assert_eq(_abertas.size(), 1, "abridor chamado 1x")
	assert_eq(_abertas[0], "https://chumgames-prod.web.app/privacidade", "URL de prod exata")


func test_abrir_politica_dev_chama_o_abridor_uma_vez_com_a_url_exata() -> void:
	assert_true(RankingPrivacidade.abrir_politica("dev", _abridor), "dev: true")
	assert_eq(_abertas.size(), 1, "abridor chamado 1x")
	assert_eq(_abertas[0], "https://chumgames-dev.web.app/privacidade", "URL exata")
