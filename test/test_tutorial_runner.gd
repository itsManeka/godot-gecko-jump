extends GutTest

# f753 T3: TutorialRunner puro, alimentado pelos 4 JSON reais via TutorialDados.


func _runner(nome: String) -> TutorialRunner:
	var r := TutorialDados.carregar(nome)
	assert_true(r["ok"], "%s carrega" % nome)
	var runner := TutorialRunner.new()
	var c := runner.configurar(r["dados"])
	assert_true(c["ok"], "%s configura" % nome)
	return runner


func _id(runner: TutorialRunner) -> String:
	return str(runner.passo_ativo().get("id", ""))


# C1746 [mutacao]
func test_primeira_partida_percorre_os_5_passos_e_conclui() -> void:
	var runner := _runner("primeira_partida")
	assert_eq(_id(runner), "", "antes do 1o evento nenhum passo ativo")
	var eventos: Array[StringName] = [&"aula_comeca", &"andou", &"pulou", &"pousou_na_cor", &"pousou_na_cor", &"pontuou_3"]
	var esperado := ["andar", "pular", "cor", "troca", "subir", ""]
	for i in eventos.size():
		runner.consumir(eventos[i])
		assert_eq(_id(runner), esperado[i], "apos %s o passo ativo e '%s'" % [eventos[i], esperado[i]])
	assert_true(runner.concluido(), "ao fim concluido")


# C1747 [mutacao]
func test_evento_fora_de_ordem_nao_avanca_o_guiado() -> void:
	var runner := _runner("primeira_partida")
	runner.consumir(&"aula_comeca")
	runner.consumir(&"pulou")
	assert_eq(_id(runner), "andar", "pulou antes de andou nao avanca")
	runner.consumir(&"andou")
	runner.consumir(&"pousou_na_cor")
	assert_eq(_id(runner), "pular", "pousou_na_cor no passo pular nao avanca")
	assert_false(runner.concluido(), "nao concluiu")


# C1748 [mutacao]
func test_evento_desconhecido_e_passo_anterior_externo_nao_mudam_estado() -> void:
	var runner := _runner("primeira_partida")
	runner.consumir(&"nome_que_nao_existe")
	runner.consumir(&"passo_anterior")
	assert_false(runner.aberto(), "fechado: evento desconhecido e passo_anterior externo nao ativam")
	runner.consumir(&"aula_comeca")
	runner.consumir(&"nome_que_nao_existe")
	runner.consumir(&"passo_anterior")
	assert_eq(_id(runner), "andar", "ativo: passo_anterior injetado nao conclui o passo")
	assert_false(runner.concluido(), "nao concluiu")


# C1749
func test_dica_racha_ativa_em_racha_a_vista_e_conclui_em_saiu_da_que_racha() -> void:
	var runner := _runner("dica_racha")
	runner.consumir(&"racha_a_vista")
	assert_eq(_id(runner), "racha", "ativa em racha_a_vista")
	runner.consumir(&"saiu_da_que_racha")
	assert_true(runner.concluido(), "conclui em saiu_da_que_racha")
	assert_false(runner.aberto(), "fechada ao concluir")


# C1750
func test_dica_power_up_ativa_em_power_up_a_vista_e_conclui_em_pegou_power_up() -> void:
	var runner := _runner("dica_power_up")
	runner.consumir(&"power_up_a_vista")
	assert_eq(_id(runner), "power_up", "ativa em power_up_a_vista")
	runner.consumir(&"pegou_power_up")
	assert_true(runner.concluido(), "conclui em pegou_power_up")


# C1751
func test_dica_borda_ativa_em_perto_da_borda_e_conclui_em_cruzou_a_borda() -> void:
	var runner := _runner("dica_borda")
	runner.consumir(&"perto_da_borda")
	assert_eq(_id(runner), "borda", "ativa em perto_da_borda")
	runner.consumir(&"cruzou_a_borda")
	assert_true(runner.concluido(), "conclui em cruzou_a_borda")


# C1752 [mutacao]
func test_dica_concluida_nao_reativa_e_conclui_antes_do_quando_nao_ativa() -> void:
	var runner := _runner("dica_racha")
	runner.consumir(&"saiu_da_que_racha")
	assert_false(runner.aberto(), "conclui antes do quando: nao ativa")
	assert_false(runner.concluido(), "conclui antes do quando: nao conclui")
	runner.consumir(&"racha_a_vista")
	runner.consumir(&"saiu_da_que_racha")
	assert_true(runner.concluido(), "ciclo normal conclui")
	runner.consumir(&"racha_a_vista")
	assert_false(runner.aberto(), "2o quando nao reativa a dica concluida")
	assert_eq(_id(runner), "", "nenhum passo ativo depois de concluida")


# C1753 [mutacao]
func test_passo_ativo_expoe_id_texto_alvo_e_alvos_do_json() -> void:
	var runner := _runner("primeira_partida")
	assert_false(runner.aberto(), "antes do 1o evento aula fechada")
	assert_eq(runner.passo_ativo(), {}, "antes do 1o evento sem passo ativo")
	runner.consumir(&"aula_comeca")
	assert_true(runner.aberto(), "aberta com o passo andar")
	var andar := runner.passo_ativo()
	assert_eq(andar["texto"], "Arraste aqui", "texto do passo andar")
	assert_eq(andar["alvo"], null, "alvo null do passo andar")
	assert_eq(andar["alvos"], [], "alvos vazio do passo andar")
	runner.consumir(&"andou")
	runner.consumir(&"pulou")
	var cor := runner.passo_ativo()
	assert_eq(cor["id"], "cor", "id do passo cor")
	assert_eq(cor["texto"], "Pise na sua cor", "texto do passo cor")
	assert_eq(cor["alvo"], "certa", "alvo do passo cor")
	assert_eq(cor["alvos"], ["certa"], "alvos do passo cor")
	runner.consumir(&"pousou_na_cor")
	runner.consumir(&"pousou_na_cor")
	var subir := runner.passo_ativo()
	assert_eq(subir["alvos"], ["a", "c", "e"], "alvos do passo subir")
	runner.consumir(&"pontuou_3")
	assert_false(runner.aberto(), "depois do ultimo passo fechada")
	assert_true(runner.concluido(), "depois do ultimo passo concluida")


# C1754
func test_fixture_sem_conclui_falha_com_mensagem_e_runner_e_refcounted_sem_arvore() -> void:
	var runner := TutorialRunner.new()
	var r := runner.configurar({"nome": "x", "tipo": "dica", "passos": [{"id": "a", "quando": "b"}]})
	assert_false(r["ok"], "sem conclui: ok false")
	assert_true(str(r["erro"]).contains("conclui"), "mensagem nomeia conclui")
	assert_true(runner.erro().contains("conclui"), "erro() guarda a mensagem")
	runner.consumir(&"b")
	assert_false(runner.aberto(), "runner invalido ignora eventos")
	var obj: Object = runner
	assert_true(obj is RefCounted, "e RefCounted")
	assert_false(obj is Node, "nao e Node")


# f754 T1 C1824: passo_ativo expoe nos, gestos e palco crus do JSON, sem depender de Control (runner RefCounted, sem cena)
func test_passo_ativo_expoe_nos_gestos_e_palco_crus_sem_cena() -> void:
	var runner := _runner("primeira_partida")
	runner.consumir(&"aula_comeca")
	var andar := runner.passo_ativo()
	assert_eq((andar["nos"] as Array).size(), 4, "nos crus do andar: 4 pecas do JSON")
	assert_eq((andar["gestos"] as Array)[0]["gesto"], "arrasta", "gestos crus: gesto arrasta do andar")
	assert_eq((andar["palco"] as Array).size(), 2, "palco cru do andar: chao e gecko")
	assert_eq((andar["palco"] as Array)[1]["variante"], "amarelo", "palco cru: variante do gecko")
	var obj: Object = runner
	assert_true(obj is RefCounted, "runner segue RefCounted, sem cena")
