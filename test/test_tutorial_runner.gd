extends GutTest

# f753 T3: TutorialRunner puro, alimentado pelo JSON real via TutorialDados.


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
func test_primeira_partida_percorre_os_10_passos_e_conclui() -> void:
	var runner := _runner("primeira_partida")
	assert_eq(_id(runner), "", "antes do 1o evento nenhum passo ativo")
	var eventos: Array[StringName] = [
		&"aula_comeca", &"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor",
		&"pegou_power_up", &"pousou_na_cor", &"pousou_na_cor", &"pousou_na_cor", &"pousou_na_cor",
	]
	var esperado := ["andar", "pular", "borda", "cor", "troca", "power_up", "racha", "muda_cor", "pisca", "subir", ""]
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
	runner.consumir(&"cruzou_a_borda")
	var cor := runner.passo_ativo()
	assert_eq(cor["id"], "cor", "id do passo cor")
	assert_eq(cor["texto"], "Pise na sua cor", "texto do passo cor")
	assert_eq(cor["alvo"], "certa", "alvo do passo cor")
	assert_eq(cor["alvos"], ["certa"], "alvos do passo cor")
	assert_eq(cor["ensina"], "cor", "ensina do passo cor vem do JSON")
	runner.consumir(&"pousou_na_cor")
	runner.consumir(&"pousou_na_cor")
	runner.consumir(&"pegou_power_up")
	var racha := runner.passo_ativo()
	assert_eq(racha["id"], "racha", "id do passo racha")
	assert_eq(racha["ensina"], "racha", "ensina do passo racha chega ao palco (a plataforma que racha depende dele)")
	runner.consumir(&"saiu_da_que_racha")
	assert_eq(runner.passo_ativo()["id"], "racha", "saiu_da_que_racha nao conclui mais o passo racha (conclui ao pousar na proxima)")
	runner.consumir(&"pousou_na_cor")
	assert_eq(runner.passo_ativo()["id"], "muda_cor", "depois da racha o passo e o muda_cor")
	runner.consumir(&"pousou_na_cor")
	assert_eq(runner.passo_ativo()["id"], "pisca", "depois do muda_cor o passo e o pisca")
	runner.consumir(&"pousou_na_cor")
	var subir := runner.passo_ativo()
	assert_eq(subir["alvos"], ["a", "c", "e"], "alvos do passo subir")
	runner.consumir(&"pontuou_3")
	assert_true(runner.aberto(), "pontuou_3 nao conclui mais o passo subir (conclui ao pousar na linha de cima)")
	runner.consumir(&"pousou_na_cor")
	assert_false(runner.aberto(), "depois do ultimo passo fechada")
	assert_true(runner.concluido(), "depois do ultimo passo concluida")


# C1754
func test_fixture_sem_conclui_falha_com_mensagem_e_runner_e_refcounted_sem_arvore() -> void:
	var runner := TutorialRunner.new()
	var r := runner.configurar({"nome": "x", "tipo": "guiado", "passos": [{"id": "a", "quando": "b"}]})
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
