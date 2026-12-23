extends GutTest

# f754 T1: TutorialPassoDados. Passos reais (primeira_partida) lidos via TutorialRunner.passo_ativo(),
# e passos sinteticos para os erros (frase longa, gesto fora dos 3, campos omitidos). Valores esperados escritos aqui a
# partir dos JSON em assets/tutorial/, nao lidos do modelo.


func _sintetico(texto: String) -> Dictionary:
	return {"id": "sint", "texto": texto, "alvo": null, "alvos": [], "nos": [], "gestos": [], "palco": []}


func _dado_real(nome: String, eventos: Array) -> Dictionary:
	var r := TutorialDados.carregar(nome)
	assert_true(r["ok"], "%s carrega" % nome)
	var runner := TutorialRunner.new()
	assert_true(runner.configurar(r["dados"])["ok"], "%s configura" % nome)
	for ev: StringName in eventos:
		runner.consumir(ev)
	var passo := TutorialPassoDados.de_passo(runner.passo_ativo())
	assert_true(passo["ok"], "%s: passo ativo vira dado: %s" % [nome, str(passo.get("erro", ""))])
	return passo.get("dado", {})


# C1817
func test_passo_andar_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca"])
	assert_eq(d["frase"], "Arraste aqui", "frase do andar")
	assert_eq(d["alvo"], null, "andar sem alvo")
	assert_eq(d["gesto"], "arrasta", "gesto arrasta do andar")
	assert_eq(d["alvos"], [], "andar sem alvos")
	assert_eq(d["gesto_em"], [56.0, 440.0], "posicao do gesto arrasta vem do JSON (em)")
	assert_eq(d["gesto_base"], 200.0, "base do gesto arrasta vem do JSON")
	assert_eq(d["veu"]["cor"], "#fffdf5", "veu do andar: cor do JSON")
	assert_eq(d["veu"]["opacidade"], 0.14, "veu do andar: opacidade 0.14 do JSON")
	assert_eq(d["veu"]["w"], 180.0, "veu do andar: largura do JSON")


# C1818
func test_passo_pular_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca", &"andou"])
	assert_eq(d["frase"], "Toque aqui", "frase do pular")
	assert_eq(d["alvo"], null, "pular sem alvo")
	assert_eq(d["gesto"], "toque", "gesto toque do pular")
	assert_eq(d["gesto_em"], [290.0, 440.0], "posicao do gesto toque vem do JSON (em)")
	assert_eq(d["veu"]["x"], 180.0, "veu do pular fica na zona direita do JSON")


# C1819
func test_passo_cor_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda"])
	assert_eq(d["frase"], "Pise na sua cor", "frase do cor")
	assert_eq(d["alvo"], "certa", "alvo certa do cor")
	assert_eq(d["gesto"], "nenhum", "cor sem gesto no JSON")
	assert_eq(d["gesto_em"], [], "sem gesto: gesto_em vazio")
	assert_eq(d["gesto_base"], null, "sem gesto: gesto_base null")
	assert_eq(d["veu"], null, "cor nao tem no tipo veu: veu null")


# C1820
func test_passo_troca_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor"])
	assert_eq(d["frase"], "Siga a cor nova", "frase do troca")
	assert_eq(d["alvo"], "nova", "alvo nova do troca")
	assert_eq(d["gesto"], "nenhum", "troca sem gesto no JSON")


# C1892
func test_passo_borda_de_primeira_partida_frase_alvo_e_sem_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca", &"andou", &"pulou"])
	assert_eq(d["frase"], "Saia pela borda", "frase do borda")
	assert_eq(d["alvo"], "volta", "alvo volta do borda")
	assert_eq(d["gesto"], "nenhum", "borda sem gesto no JSON")


# C1893
func test_passo_power_up_de_primeira_partida_frase_alvo_e_sem_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", [&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor"])
	assert_eq(d["frase"], "Pouse na\nplataforma", "frase do power_up")
	assert_eq(d["alvo"], "pocao", "alvo pocao do power_up")
	assert_eq(d["gesto"], "nenhum", "power_up sem gesto no JSON")


# C5168 [mutacao]
func test_c5168_frase_do_power_up_de_teclado_em_2_linhas() -> void:
	var d := _dado_real("primeira_partida_teclado", [&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor"])
	assert_eq(d["frase"], "Pouse na\nplataforma", "frase do power_up de teclado")
	assert_eq(d["alvo"], "pocao", "fixture: o passo e o power_up")


# C1894
func test_passo_racha_de_primeira_partida_frase_alvo_e_sem_gesto_vem_do_json() -> void:
	var d := _dado_real(
		"primeira_partida",
		[&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up"]
	)
	assert_eq(d["frase"], "Pule, vai cair", "frase do racha")
	assert_eq(d["alvo"], "racha", "alvo racha do racha")
	assert_eq(d["gesto"], "nenhum", "racha sem gesto no JSON")


const EVENTOS_ATE_RACHA: Array[StringName] = [
	&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up", &"pousou_na_cor"
]


# C1910 (f777)
func test_passo_muda_cor_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var d := _dado_real("primeira_partida", EVENTOS_ATE_RACHA)
	assert_eq(d["frase"], "Espere a cor", "frase do muda_cor")
	assert_lte(str(d["frase"]).split(" ", false).size(), 4, "frase do muda_cor tem ate 4 palavras")
	assert_eq(d["alvo"], "muda", "alvo muda do muda_cor")
	assert_eq(d["alvos"], ["muda"], "alvos do muda_cor")
	assert_eq(d["gesto"], "nenhum", "muda_cor sem gesto no JSON")


# C1911 (f777)
func test_passo_pisca_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var eventos: Array[StringName] = EVENTOS_ATE_RACHA.duplicate()
	eventos.append(&"pousou_na_cor")
	var d := _dado_real("primeira_partida", eventos)
	assert_eq(d["frase"], "Pule ao voltar", "frase do pisca")
	assert_lte(str(d["frase"]).split(" ", false).size(), 4, "frase do pisca tem ate 4 palavras")
	assert_eq(d["alvo"], "pisca", "alvo pisca do pisca")
	assert_eq(d["alvos"], ["pisca"], "alvos do pisca")
	assert_eq(d["gesto"], "nenhum", "pisca sem gesto no JSON")


# C1821
func test_passo_subir_de_primeira_partida_frase_alvo_e_gesto_vem_do_json() -> void:
	var eventos: Array[StringName] = EVENTOS_ATE_RACHA.duplicate()
	eventos.append_array([&"pousou_na_cor", &"pousou_na_cor"])
	var d := _dado_real("primeira_partida", eventos)
	assert_eq(d["frase"], "Suba sem cair", "frase do subir")
	assert_eq(d["alvo"], "a", "alvo a do subir (primeiro da lista alvos)")
	assert_eq(d["alvos"], ["a", "c", "e"], "alvos do subir: lista completa do JSON")
	assert_eq(d["gesto"], "nenhum", "subir sem gesto no JSON")


# C1815 [mutacao]
func test_frase_com_5_palavras_e_erro_nomeado_e_4_passa() -> void:
	var cinco := TutorialPassoDados.de_passo(_sintetico("um dois tres quatro cinco"))
	assert_false(cinco["ok"], "5 palavras: ok false, nao aceita")
	assert_false(cinco.has("dado"), "5 palavras: nenhum dado devolvido, nao trunca")
	assert_true(str(cinco["erro"]).contains("5 palavras"), "erro nomeia a contagem de 5 palavras")
	var quatro := TutorialPassoDados.de_passo(_sintetico("um dois tres quatro"))
	assert_true(quatro["ok"], "4 palavras passa (borda)")
	assert_eq(quatro["dado"]["frase"], "um dois tres quatro", "4 palavras chegam inteiras, sem truncar")


# C1816 [mutacao]
func test_gesto_fora_dos_3_nomes_e_erro_nomeado_sem_fallback() -> void:
	var p := _sintetico("Toque aqui")
	p["gestos"] = [{"gesto": "puxa", "em": [1, 2], "base": 3}]
	var r := TutorialPassoDados.de_passo(p)
	assert_false(r["ok"], "gesto puxa: ok false, sem fallback")
	assert_false(r.has("dado"), "gesto puxa: nenhum dado devolvido (nao cai para toque)")
	assert_true(str(r["erro"]).contains("puxa"), "erro nomeia o gesto")
	assert_true(str(r["erro"]).contains("sint"), "erro nomeia o passo")


# C1823 [mutacao]
func test_passo_sem_gestos_nos_palco_da_gesto_nenhum_e_listas_vazias() -> void:
	var r := TutorialPassoDados.de_passo({"id": "sint", "texto": "Toque aqui", "alvo": null})
	assert_true(r["ok"], "campos omitidos nao sao erro")
	var d: Dictionary = r["dado"]
	assert_eq(d["gesto"], "nenhum", "sem gestos: gesto nenhum")
	assert_eq(d["nos"], [], "nos omitido: lista vazia, nao null")
	assert_eq(d["palco"], [], "palco omitido: lista vazia, nao null")
	assert_eq(d["alvo"], null, "alvo null continua null")
	assert_eq(d["alvos"], [], "alvos omitido: lista vazia")
	assert_eq(d["veu"], null, "nos omitido: veu null, nao erro")


# C1823
func test_gesto_arrasta_esq_e_aceito_como_gesto_valido() -> void:
	var p := _sintetico("Arraste aqui")
	p["gestos"] = [{"gesto": "arrasta_esq", "em": [1, 2], "base": 3}]
	var r := TutorialPassoDados.de_passo(p)
	assert_true(r["ok"], "arrasta_esq e gesto valido")
	assert_eq(r["dado"]["gesto"], "arrasta_esq", "gesto arrasta_esq preservado")
