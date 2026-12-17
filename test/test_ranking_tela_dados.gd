extends GutTest

# Modelo puro da tela de ranking (`RankingTelaDados`): estados, linhas, posicao do jogador e formatacao. Sem cena, sem rede.

const E := RankingTelaDados.Estado
const P := RankingTelaDados.Posicao
const A := RankingTelaDados.AvisoDiario


func _itens(n: int) -> Array:
	var itens: Array = []
	for i in n:
		itens.append({"rank": i + 1, "nickname": "Jog%d" % (i + 1), "score": 5000 - i * 10, "updatedAt": "2026-12-01"})
	return itens


func _lista(n: int) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"items": _itens(n)}
	return r


func _falha(codigo: String) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = false
	r.error_code = codigo
	return r


func _meu(rank: int, score: int = 1240) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"rank": rank, "score": score, "nickname": "Eu", "scope": "all", "periodKey": ""}
	return r


func _sem_posicao() -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = null
	return r


func test_my_rank_data_nulo_e_sem_posicao_sem_faixa() -> void:
	var meu := _sem_posicao()
	assert_eq(RankingTelaDados.rank_do_jogador(meu), 0, "rank do jogador sem posicao deve ser 0")
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), meu), P.SEM_POSICAO, "data nula deve ser sem posicao")
	for linha in RankingTelaDados.linhas(_lista(20), meu):
		assert_false((linha as Dictionary)["voce"], "sem posicao nao marca nenhuma linha como Voce")
	assert_eq(RankingTelaDados.pontos_do_jogador(meu), 0, "pontos sem posicao devem ser 0")


func test_my_rank_rank_zero_ou_falha_e_sem_posicao() -> void:
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), _meu(0)), P.SEM_POSICAO, "rank 0 e sem posicao")
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), _falha("OFFLINE")), P.SEM_POSICAO, "falha e sem posicao")
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), null), P.SEM_POSICAO, "nulo e sem posicao")


func test_jogador_no_top_marca_so_a_linha_do_mesmo_rank() -> void:
	var linhas := RankingTelaDados.linhas(_lista(20), _meu(5))
	assert_eq(linhas.size(), 20, "20 linhas")
	var marcadas := 0
	for linha in linhas:
		if linha["voce"]:
			marcadas += 1
			assert_eq(linha["rank"], 5, "so o rank 5 e Voce")
			assert_eq(linha["apelido"], "Você", "linha do jogador mostra Você")
	assert_eq(marcadas, 1, "exatamente uma linha marcada")
	assert_false(linhas[3]["voce"], "rank vizinho 4 nao e Voce")
	assert_false(linhas[5]["voce"], "rank vizinho 6 nao e Voce")
	assert_eq(linhas[4]["pontos"], "4.960", "pontos da linha do jogador seguem o item")
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), _meu(5)), P.NO_TOP, "dentro do top")
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), _meu(137)), P.FORA_DO_TOP, "fora do top")
	assert_eq(RankingTelaDados.texto_posicao(137), "#137", "rodape de quem esta fora do top")


func test_jogador_fora_do_top_vira_rodape_com_numero() -> void:
	var meu := _meu(137)
	assert_eq(RankingTelaDados.posicao_do_jogador(_lista(20), meu), P.FORA_DO_TOP, "rank 137 fora do top de 20")
	for linha in RankingTelaDados.linhas(_lista(20), meu):
		assert_false((linha as Dictionary)["voce"], "fora do top nenhuma linha e Voce")
	assert_eq(RankingTelaDados.texto_posicao(RankingTelaDados.rank_do_jogador(meu)), "#137", "rodape com #N")
	assert_eq(RankingTelaDados.formatar_pontos(RankingTelaDados.pontos_do_jogador(meu)), "1.240", "pontos do rodape")


func test_rank_float_do_json_marca_a_linha() -> void:
	var meu := ChumGamesClient.Result.new()
	meu.ok = true
	meu.data = {"rank": 3.0, "score": 900.0}
	var lista := ChumGamesClient.Result.new()
	lista.ok = true
	lista.data = {"items": [{"rank": 3.0, "nickname": "A", "score": 900.0}]}
	var linhas := RankingTelaDados.linhas(lista, meu)
	assert_true(linhas[0]["voce"], "rank float 3.0 bate com rank float 3.0")


func test_items_ausente_nulo_ou_nao_array_e_erro() -> void:
	var sem_items := ChumGamesClient.Result.new()
	sem_items.ok = true
	sem_items.data = {}
	assert_eq(RankingTelaDados.estado_da_resposta(sem_items), E.ERRO, "items ausente = ERRO")
	var nulo := ChumGamesClient.Result.new()
	nulo.ok = true
	nulo.data = {"items": null}
	assert_eq(RankingTelaDados.estado_da_resposta(nulo), E.ERRO, "items nulo = ERRO")
	var texto := ChumGamesClient.Result.new()
	texto.ok = true
	texto.data = {"items": "abc"}
	assert_eq(RankingTelaDados.estado_da_resposta(texto), E.ERRO, "items nao-Array = ERRO")
	var dict := ChumGamesClient.Result.new()
	dict.ok = true
	dict.data = {"items": {"rank": 1}}
	assert_eq(RankingTelaDados.estado_da_resposta(dict), E.ERRO, "items Dictionary = ERRO")
	var data_nula := ChumGamesClient.Result.new()
	data_nula.ok = true
	data_nula.data = null
	assert_eq(RankingTelaDados.estado_da_resposta(data_nula), E.ERRO, "data nula = ERRO")
	assert_eq(RankingTelaDados.estado_da_resposta(null), E.ERRO, "resultado nulo = ERRO")


func test_error_code_offline_vira_offline() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("OFFLINE")), E.OFFLINE, "OFFLINE")


func test_error_code_timeout_vira_offline() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("TIMEOUT")), E.OFFLINE, "TIMEOUT")


func test_error_code_not_configured_vira_offline() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("NOT_CONFIGURED")), E.OFFLINE, "NOT_CONFIGURED")


func test_error_code_cancelled_e_ignorado() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("CANCELLED")), RankingTelaDados.SEM_MUDANCA, "CANCELLED")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, _falha("CANCELLED")), RankingTelaDados.SEM_MUDANCA, "tela")


func test_error_code_desconhecido_vira_erro() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("HTTP_500")), E.ERRO, "codigo desconhecido")
	assert_eq(RankingTelaDados.estado_da_resposta(_falha("")), E.ERRO, "codigo vazio")


func test_precedencia_5_10_um_par_por_degrau() -> void:
	assert_eq(RankingTelaDados.precedencia(true, true, true, true, true), E.ZEN, "Zen vence carregando")
	assert_eq(RankingTelaDados.precedencia(false, true, true, true, true), E.CARREGANDO, "carregando vence offline")
	assert_eq(RankingTelaDados.precedencia(false, false, true, true, true), E.OFFLINE, "offline vence erro")
	assert_eq(RankingTelaDados.precedencia(false, false, false, true, true), E.ERRO, "erro vence vazio")
	assert_eq(RankingTelaDados.precedencia(false, false, false, false, true), E.VAZIO, "vazio vence lista")
	assert_eq(RankingTelaDados.precedencia(false, false, false, false, false), E.LISTA, "sem flags e lista")


func test_estado_da_tela_zen_e_carregando_vencem_a_resposta() -> void:
	assert_eq(RankingTelaDados.estado_da_tela(true, true, _lista(3)), E.ZEN, "Zen vence carregando e lista")
	assert_eq(RankingTelaDados.estado_da_tela(false, true, _lista(3)), E.CARREGANDO, "carregando vence lista")
	assert_eq(RankingTelaDados.estado_da_tela(false, true, null), E.CARREGANDO, "carregando sem resposta")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, _falha("OFFLINE")), E.OFFLINE, "offline")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, _falha("X")), E.ERRO, "erro")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, _lista(0)), E.VAZIO, "vazio")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, _lista(1)), E.LISTA, "lista")


func test_milhar_com_ponto() -> void:
	assert_eq(RankingTelaDados.formatar_pontos(0), "0", "0")
	assert_eq(RankingTelaDados.formatar_pontos(999), "999", "999")
	assert_eq(RankingTelaDados.formatar_pontos(1000), "1.000", "1000")
	assert_eq(RankingTelaDados.formatar_pontos(1240), "1.240", "1240")
	assert_eq(RankingTelaDados.formatar_pontos(100000), "100.000", "100000")
	assert_eq(RankingTelaDados.formatar_pontos(1000000), "1.000.000", "1000000")


func test_apelido_de_11_inteiro_12_corta_vazio_jogador() -> void:
	assert_eq(RankingTelaDados.formatar_apelido("abcdefghijk"), "abcdefghijk", "11 caracteres inteiro")
	assert_eq(RankingTelaDados.formatar_apelido("abcdefghijkl"), "abcd...ijkl", "12 caracteres -> 4 + ... + 4")
	assert_eq(RankingTelaDados.formatar_apelido("abcdefghijkl").length(), 11, "total 11 caracteres")
	assert_eq(RankingTelaDados.formatar_apelido(""), "Jogador", "vazio")
	assert_eq(RankingTelaDados.formatar_apelido("   "), "Jogador", "so espacos")


# C1516 [mutacao]: strings esperadas recalculadas por medicao na Jersey 15 em 27 px (nao as larguras da fonte antiga):
# `W` 17 px e `...` 15 px, entao 7 `W` + `...` = 134 px cabe nos 140 e 8 `W` + `...` = 151 px nao cabe.
func test_c1516_apelido_por_pixel_na_coluna_de_140_com_a_jersey() -> void:
	var fonte := load("res://fonts/Jersey15-Regular.ttf") as Font
	var tamanho := UiHelpers.TAMANHO_TEXTO
	var larg := RankingTelaConstantes.COLUNA_APELIDO_W
	assert_eq(RankingTelaDados.formatar_apelido_px("abcdefghijk", fonte, tamanho, larg), "abcdefghijk", "114 px fica inteiro")
	assert_eq(RankingTelaDados.formatar_apelido_px("WWWWWWWWWWW", fonte, tamanho, larg), "WWW...WWWW", "11 W: 3 + ... + 4 (134 px; 4 + 4 seriam 151 px)")
	assert_eq(RankingTelaDados.formatar_apelido_px("WWWWWWWWWWWW", fonte, tamanho, larg), "WWW...WWWW", "12 W: 3 + ... + 4")
	assert_eq(RankingTelaDados.formatar_apelido_px("WWWWWWWWWW", fonte, tamanho, larg), "WWW...WWWW", "10 W (170 px) cortam pelo meio")
	assert_eq(RankingTelaDados.formatar_apelido_px("WWWWWWWWWWWW", fonte, tamanho, 100.0), "WW...WWW", "largura menor encurta mais, o fim por ultimo")
	var misto := RankingTelaDados.formatar_apelido_px("WWWWWmmabcd", fonte, tamanho, larg)
	assert_true(fonte.get_string_size(misto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x <= larg, "misto nunca passa de 140 px")
	assert_eq(misto, "WWWW...abcd", "misto: 4 + ... + 4 cabe e guarda o fim distintivo")
	assert_eq(RankingTelaDados.formatar_apelido_px("", fonte, tamanho, larg), "Jogador", "vazio")
	assert_eq(RankingTelaDados.formatar_apelido_px("abcdefghijkl", fonte, tamanho, larg), "abcd...ijkl", "regra de caracteres antes")


func _lista_com_apelido(apelido: String) -> ChumGamesClient.Result:
	var r := ChumGamesClient.Result.new()
	r.ok = true
	r.data = {"items": [{"rank": 1, "nickname": apelido, "score": 10}]}
	return r


# Cada entrada passa pelo item do servidor (`linhas`) e por `formatar_apelido_px`: os dois pontos de uso do filtro.
func _confere_filtro(entrada: String, esperado: String, rotulo: String) -> void:
	var fonte := load("res://fonts/Jersey15-Regular.ttf") as Font
	var larg := RankingTelaConstantes.COLUNA_APELIDO_W
	var linhas := RankingTelaDados.linhas(_lista_com_apelido(entrada), _sem_posicao())
	assert_eq(linhas[0]["apelido"], esperado, "%s: linha montada do item do servidor" % rotulo)
	assert_eq(RankingTelaDados.formatar_apelido_px(entrada, fonte, UiHelpers.TAMANHO_TEXTO, larg), esperado, "%s: formatar_apelido_px" % rotulo)
	assert_eq(RankingTelaDados.formatar_apelido(entrada), esperado, "%s: formatar_apelido" % rotulo)


func test_apelido_de_terceiro_sem_quebra_de_linha_embutida() -> void:
	_confere_filtro("a\nb", "ab", "a\\nb")


func test_apelido_de_terceiro_sem_tabs_nas_bordas() -> void:
	_confere_filtro("\t\t\tX", "X", "tabs")


func test_apelido_de_terceiro_sem_rtl_override() -> void:
	_confere_filtro(char(0x202E) + "abc", "abc", "U+202E")


func test_apelido_de_terceiro_sem_isolamento_bidi() -> void:
	_confere_filtro(char(0x2066) + "x" + char(0x2069), "x", "U+2066/2069")


func test_apelido_de_terceiro_sem_controle_c0_e_del() -> void:
	# U+0000 nao existe em String do Godot (trunca no literal): o menor controle testavel e U+0001.
	_confere_filtro("\u0001x", "x", "U+0001")
	_confere_filtro("\u007Fx", "x", "U+007F")


func test_apelido_so_de_controle_vira_jogador() -> void:
	_confere_filtro("\n\t" + char(0x202E) + char(0x2066) + char(0x7F), "Jogador", "so controle")


func test_apelido_normal_com_acento_fica_igual() -> void:
	_confere_filtro("João", "João", "acento Joao")
	_confere_filtro("Zé", "Zé", "acento Ze")


func test_corte_de_11_conta_os_caracteres_depois_do_filtro() -> void:
	# 11 visiveis + 2 controles: fica inteiro; 12 visiveis + controles: 8 + ...
	var rtl := char(0x202E)
	assert_eq(RankingTelaDados.formatar_apelido("abcde\nfghijk" + rtl), "abcdefghijk", "11 depois do filtro fica inteiro")
	assert_eq(RankingTelaDados.formatar_apelido("abcdefg\nhijkl" + rtl), "abcd...ijkl", "12 depois do filtro corta em 4 + ... + 4")


# ---- Nomes longos distinguiveis (corte pelo meio) ----

# 24 caracteres; os pares diferem so nos 3 ultimos ou so no meio.
const BASE_21: String = "JogadorSuperLongoDeTe"
const FIM_ABC: String = "JogadorSuperLongoDeTeabc"
const FIM_XYZ: String = "JogadorSuperLongoDeTexyz"
const MEIO_A: String = "JogaAAAAAAAAAAAAAAAAinal"
const MEIO_B: String = "JogaBBBBBBBBBBBBBBBBinal"


func _fonte_real() -> Font:
	return load("res://fonts/Jersey15-Regular.ttf") as Font


func _largura_px(texto: String) -> float:
	return _fonte_real().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x


func test_c2126_pares_do_defeito_geckocampeao_saem_diferentes_na_linha() -> void:
	var um := RankingTelaDados.formatar_apelido("GeckoCampeao1")
	var dois := RankingTelaDados.formatar_apelido("GeckoCampeao2")
	assert_ne(um, dois, "GeckoCampeao1 e GeckoCampeao2 geram linhas diferentes (%s x %s)" % [um, dois])
	assert_eq(um, "Geck...eao1", "o fim distintivo fica na linha")
	assert_eq(dois, "Geck...eao2", "o fim distintivo fica na linha")


func test_c2127_par_de_24_que_difere_nos_3_ultimos_sai_diferente_com_a_fonte_real() -> void:
	assert_eq(FIM_ABC.length(), 24, "fixture de 24 caracteres")
	assert_eq(FIM_XYZ.length(), 24, "fixture de 24 caracteres")
	assert_eq(FIM_ABC.substr(0, 21), BASE_21, "o par difere so nos 3 ultimos")
	assert_eq(FIM_XYZ.substr(0, 21), BASE_21, "o par difere so nos 3 ultimos")
	assert_ne(RankingTelaDados.formatar_apelido(FIM_ABC), RankingTelaDados.formatar_apelido(FIM_XYZ), "formatar_apelido diferencia o par")
	var larg := RankingTelaConstantes.COLUNA_APELIDO_W
	var a := RankingTelaDados.formatar_apelido_px(FIM_ABC, _fonte_real(), UiHelpers.TAMANHO_TEXTO, larg)
	var b := RankingTelaDados.formatar_apelido_px(FIM_XYZ, _fonte_real(), UiHelpers.TAMANHO_TEXTO, larg)
	assert_ne(a, b, "formatar_apelido_px (Jersey 27 px, coluna 140 px) diferencia o par (%s x %s)" % [a, b])
	assert_lte(_largura_px(a), larg, "'%s' cabe em 140 px" % a)
	assert_lte(_largura_px(b), larg, "'%s' cabe em 140 px" % b)


func test_c2128_ate_11_intacto_vazio_jogador_e_controles_removidos() -> void:
	assert_eq(RankingTelaDados.formatar_apelido("abcdefghijk"), "abcdefghijk", "11 caracteres saem intactos")
	assert_eq(RankingTelaDados.formatar_apelido("Zé"), "Zé", "curto intacto")
	assert_eq(RankingTelaDados.formatar_apelido(""), "Jogador", "vazio vira Jogador")
	assert_eq(RankingTelaDados.formatar_apelido("a\nb" + char(0x202E)), "ab", "controle e bidi removidos")
	assert_eq(RankingTelaDados.apelido_completo("  " + char(0x202E) + "GeckoCampeao1\t"), "GeckoCampeao1", "o nome completo e so limpo")


# LIMITE CONHECIDO (aceito pelo dono): o corte pelo meio guarda so os 4 primeiros e os 4 ultimos caracteres; dois
# apelidos de 24 que diferem so fora deles saem IGUAIS na linha. Nao ha nome completo em tela (linhas nao sao
# selecionaveis).
func test_c2129_par_de_24_que_difere_so_no_meio_e_igual_na_linha() -> void:
	assert_eq(MEIO_A.length(), 24, "fixture de 24 caracteres")
	assert_eq(MEIO_B.length(), 24, "fixture de 24 caracteres")
	assert_ne(MEIO_A, MEIO_B, "os apelidos sao diferentes")
	assert_eq(RankingTelaDados.formatar_apelido(MEIO_A), RankingTelaDados.formatar_apelido(MEIO_B), "limite conhecido: diferenca so no meio e igual na linha")
	var larg := RankingTelaConstantes.COLUNA_APELIDO_W
	var a := RankingTelaDados.formatar_apelido_px(MEIO_A, _fonte_real(), UiHelpers.TAMANHO_TEXTO, larg)
	var b := RankingTelaDados.formatar_apelido_px(MEIO_B, _fonte_real(), UiHelpers.TAMANHO_TEXTO, larg)
	assert_eq(a, b, "limite conhecido: formatar_apelido_px tambem iguala o par (%s x %s)" % [a, b])


func test_c2130_corte_por_pixel_segue_como_rede_para_24_largos() -> void:
	var larg := RankingTelaConstantes.COLUNA_APELIDO_W
	for apelido in ["W".repeat(24), "W".repeat(10), "m".repeat(24), "Wm".repeat(12)]:
		var saida := RankingTelaDados.formatar_apelido_px(apelido, _fonte_real(), UiHelpers.TAMANHO_TEXTO, larg)
		assert_lte(_largura_px(saida), larg, "'%s' -> '%s' mede %s px e cabe em 140 px" % [apelido, saida, str(_largura_px(saida))])
		assert_true(saida.contains(RankingTelaDados.RETICENCIAS), "'%s' foi cortado" % apelido)
		assert_true(saida.ends_with(apelido.substr(apelido.length() - 1)), "o fim do apelido fica na linha")


func test_item_com_rank_menor_que_1_nao_vira_linha() -> void:
	var lista := ChumGamesClient.Result.new()
	lista.ok = true
	lista.data = {
		"items": [
			{"rank": 0, "nickname": "Zero", "score": 1},
			{"rank": -5, "nickname": "Neg", "score": 2},
			{"rank": 3, "nickname": "Ok", "score": 3},
		]
	}
	var linhas := RankingTelaDados.linhas(lista, _sem_posicao())
	assert_eq(linhas.size(), 1, "so o item de rank 3 vira linha")
	assert_eq(linhas[0]["rank_texto"], "#3", "a linha restante e a de rank 3")


func test_lista_so_com_itens_de_rank_invalido_fica_sem_linhas_e_vira_vazio() -> void:
	var lista := ChumGamesClient.Result.new()
	lista.ok = true
	lista.data = {"items": [{"rank": 0, "nickname": "Zero", "score": 1}, {"rank": -5, "nickname": "Neg", "score": 2}, "lixo"]}
	assert_eq(RankingTelaDados.linhas(lista, _sem_posicao()).size(), 0, "nenhuma linha valida")
	assert_eq(RankingTelaDados.estado_da_resposta(lista), E.VAZIO, "so itens invalidos = VAZIO")
	assert_eq(RankingTelaDados.estado_da_tela(false, false, lista), E.VAZIO, "a tela tambem cai em VAZIO")


func test_lista_mista_com_1_valido_e_1_invalido_continua_lista_com_1_linha() -> void:
	var lista := ChumGamesClient.Result.new()
	lista.ok = true
	lista.data = {"items": [{"rank": 0, "nickname": "Zero", "score": 1}, {"rank": 2, "nickname": "Ok", "score": 5}]}
	assert_eq(RankingTelaDados.estado_da_resposta(lista), E.LISTA, "1 valido mantem LISTA")
	assert_eq(RankingTelaDados.linhas(lista, _sem_posicao()).size(), 1, "1 linha")


func test_rotulo_do_botao_de_apelido() -> void:
	assert_eq(RankingTelaDados.rotulo_botao_apelido(""), "Definir apelido", "vazio")
	assert_eq(RankingTelaDados.rotulo_botao_apelido("abcdefghij"), "Apelido: abcdefghij", "10 caracteres inteiro")
	assert_eq(RankingTelaDados.rotulo_botao_apelido("abcdefghijk"), "Apelido: abcdefg...", "11 caracteres -> 7 + ...")
	assert_eq(RankingTelaDados.rotulo_botao_apelido("abcdefghijklmnop"), "Apelido: abcdefg...", "16 caracteres")


func test_rotulo_do_botao_igual_ao_da_privacidade() -> void:
	var tela := PrivacidadeScreen.new()
	for nome in ["", "ab", "abcdefghij", "abcdefghijk", "abcdefghijklmnop"]:
		tela.definir_apelido(nome)
		assert_eq(RankingTelaDados.rotulo_botao_apelido(nome), tela.texto_item(PrivacidadeScreen.Item.APELIDO), "'%s'" % nome)
	tela.free()


func test_diario_ja_enviado_vence_e_sem_posicao_vira_5_7() -> void:
	assert_eq(RankingTelaDados.aviso_diario(true, _lista(5), _meu(2)), A.JA_ENVIADO, "ja enviado com posicao")
	assert_eq(RankingTelaDados.aviso_diario(true, _lista(5), _sem_posicao()), A.JA_ENVIADO, "ja enviado vence 5.7")
	assert_eq(RankingTelaDados.aviso_diario(false, _lista(5), _sem_posicao()), A.SEM_POSICAO, "lista sem o jogador")
	assert_eq(RankingTelaDados.aviso_diario(false, _lista(5), _meu(2)), A.NENHUM, "jogador no top")
	assert_eq(RankingTelaDados.aviso_diario(false, _lista(5), _meu(90)), A.NENHUM, "jogador fora do top")
	assert_eq(RankingTelaDados.escopo_efetivo("diario", "all"), "daily", "escopo do Diario e sempre daily")
	assert_eq(RankingTelaDados.ROTULO_ESCOPO_DIARIO, "Hoje", "rotulo do escopo do Diario")


func test_escopo_do_diario_e_sempre_hoje() -> void:
	assert_eq(RankingTelaDados.escopo_efetivo("diario", "all"), "daily", "diario com all")
	assert_eq(RankingTelaDados.escopo_efetivo("diario", "weekly"), "daily", "diario com weekly")
	assert_eq(RankingTelaDados.escopo_efetivo("tempo", "weekly"), "weekly", "outro modo mantem")
	assert_eq(RankingTelaDados.ROTULO_ESCOPO_DIARIO, "Hoje", "rotulo")


func test_posicao_137_e_1000_sem_milhar_no_rank() -> void:
	assert_eq(RankingTelaDados.texto_posicao(137), "#137", "#137")
	assert_eq(RankingTelaDados.texto_posicao(1000), "#1000", "#1000 sem ponto")
	assert_eq(RankingTelaDados.formatar_pontos(1000), "1.000", "so os pontos levam ponto")


func test_lista_de_1_a_20_mantem_a_quantidade_de_linhas() -> void:
	for n in range(1, 21):
		var lista := _lista(n)
		assert_eq(RankingTelaDados.estado_da_resposta(lista), E.LISTA, "estado LISTA com %d" % n)
		assert_eq(RankingTelaDados.linhas(lista, _sem_posicao()).size(), n, "linhas com %d itens" % n)
	assert_eq(RankingTelaDados.estado_da_resposta(_lista(0)), E.VAZIO, "lista [] = VAZIO")


func test_lista_vazia_e_vazio() -> void:
	assert_eq(RankingTelaDados.estado_da_resposta(_lista(0)), E.VAZIO, "[] = VAZIO")
	assert_eq(RankingTelaDados.linhas(_lista(0), _sem_posicao()).size(), 0, "sem linhas")


func test_linhas_de_resposta_invalida_sao_vazias() -> void:
	assert_eq(RankingTelaDados.linhas(null, null).size(), 0, "nulo")
	assert_eq(RankingTelaDados.linhas(_falha("OFFLINE"), null).size(), 0, "falha")


func test_c1337_proximo_envio_em_hora_local_de_brasilia_com_fixture_de_dois_instantes() -> void:
	# 2026-12-01 00:00 UTC = 1796083200. 02:59 UTC (23:59 local de 30/11) e 03:01 UTC (00:01 local de 01/12),
	# um antes e um depois da virada local de Brasilia (-180): nos dois, o proximo 00:00 UTC cai as 21:00 local.
	assert_eq(RankingTelaDados.texto_proximo_envio(1796093940, -180), "Próximo envio: 21:00", "antes da virada local")
	assert_eq(RankingTelaDados.texto_proximo_envio(1796094060, -180), "Próximo envio: 21:00", "depois da virada local")


func test_c1338_bias_entra_no_calculo_e_meia_noite_utc_projeta_o_proximo_dia() -> void:
	# 2026-12-01 12:00 UTC = 1796126400: o mesmo instante com bias 0 e com bias +60 da horas diferentes.
	assert_eq(RankingTelaDados.texto_proximo_envio(1796126400, 0), "Próximo envio: 00:00", "bias 0: meia-noite UTC")
	assert_eq(RankingTelaDados.texto_proximo_envio(1796126400, 60), "Próximo envio: 01:00", "bias +60: uma hora a mais")
	# Dia seguinte, em Unix: 2026-12-01 00:00 UTC (1796083200) projeta 2026-12-02 00:00 UTC (1796169600); um segundo
	# antes (1796083199) projeta o proprio 2026-12-01 00:00 UTC.
	assert_eq(RankingTelaDados.proximo_envio_utc(1796083200), 1796169600, "meia-noite exata projeta o dia seguinte")
	assert_eq(RankingTelaDados.proximo_envio_utc(1796083199), 1796083200, "um segundo antes da meia-noite projeta ela")
	assert_eq(RankingTelaDados.proximo_envio_utc(1796126400), 1796169600, "meio-dia projeta a meia-noite seguinte")


func test_proximo_envio_em_minutos_arredonda_para_cima_e_nunca_zero() -> void:
	# 1796126400 = meio-dia UTC (12h ate a meia-noite = 720 min); 1796169540 = 60 s antes da meia-noite; a meia-noite exata projeta o dia seguinte.
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796126400), "Próximo envio: 12h00", "12 h = 12h00")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169540), "Próximo envio: 1 min", "60 s = 1 min")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169541), "Próximo envio: 1 min", "59 s arredonda para 1 min")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169600), "Próximo envio: 24h00", "meia-noite exata = 24 h")


# C1874: o texto do proximo envio com o relogio injetado: ate 99 min em minutos, acima em `<h>h<mm>`. Instantes de
# `1796169600` (meia-noite UTC) menos a falta desejada.
func test_c1874_proximo_envio_em_horas_acima_de_99_min() -> void:
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169600 - 99 * 60), "Próximo envio: 99 min", "C1874: faltando 99 min")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169600 - 100 * 60), "Próximo envio: 1h40", "C1874: faltando 100 min")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169600 - 1420 * 60), "Próximo envio: 23h40", "C1874: faltando 1420 min")
	assert_eq(RankingTelaDados.texto_proximo_envio_em_min(1796169600 - 125 * 60), "Próximo envio: 2h05", "C1874: minutos com 2 digitos")


func test_t5_corr1_linha_fora_do_top_so_com_posicao_fora_da_lista() -> void:
	var fora := RankingTelaDados.linha_fora_do_top(_lista(20), _meu(137, 1240))
	assert_eq(fora.get("apelido"), "#137 Você", "T5.corr1: a linha extra leva `#N Você`")
	assert_eq(fora.get("pontos"), "1.240", "T5.corr1: pontos com milhar")
	assert_eq(fora.get("rank"), 137, "T5.corr1: o rank do jogador")
	assert_eq(fora.get("voce"), true, "T5.corr1: a linha extra e a do jogador")
	assert_eq(RankingTelaDados.linha_fora_do_top(_lista(20), _meu(5)), {}, "T5.corr1: dentro do top nao ha linha extra")
	assert_eq(RankingTelaDados.linha_fora_do_top(_lista(20), _sem_posicao()), {}, "T5.corr1: sem posicao nao ha linha extra")
	assert_eq(RankingTelaDados.linha_fora_do_top(_lista(20), null), {}, "T5.corr1: sem resposta de posicao nao ha linha extra")


func test_c1339_texto_tem_no_maximo_20_caracteres() -> void:
	for utc in [1796083200, 1796093940, 1796126400, 1796094060]:
		for bias in [-720, -180, 0, 60, 840]:
			var texto := RankingTelaDados.texto_proximo_envio(utc, bias)
			assert_true(texto.length() <= 20, "'%s' (utc %d, bias %d) cabe em 20 caracteres" % [texto, utc, bias])
