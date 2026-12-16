extends GutTest

# f674 T1: URL da politica por ambiente e abridor injetavel (nenhum teste abre navegador de verdade).

const URL_DEV := "https://chumgames-dev.web.app/privacidade"
const URL_PROD := "https://chumgames-prod.web.app/privacidade"

var _abertas: Array[String] = []


func before_each() -> void:
	_abertas.clear()


func _abridor(url: String) -> void:
	_abertas.append(url)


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
