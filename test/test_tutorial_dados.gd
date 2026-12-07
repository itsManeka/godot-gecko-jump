extends GutTest

# f753 T2: roteiros do tutorial copiados da esteira para `res://assets/tutorial/` e carregados por `TutorialDados`.
# Os valores esperados (passos, quando/conclui) estao escritos aqui a partir dos JSON da esteira, nao lidos do carregador.
const NOMES: Array[String] = ["primeira_partida", "dica_racha", "dica_power_up", "dica_borda"]


func _pasta_esteira() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../../esteira-sprites/jogos/gecko-jump/export/tutorial").simplify_path()


func _carregado(nome: String) -> Dictionary:
	var r := TutorialDados.carregar(nome)
	assert_true(r["ok"], "%s carrega: %s" % [nome, str(r.get("erro", ""))])
	return r.get("dados", {})


# C1740: primeira_partida e guiado com 5 passos, cada um com quando/conclui do JSON
func test_primeira_partida_e_guiado_com_5_passos() -> void:
	var d := _carregado("primeira_partida")
	assert_eq(d.get("tipo"), "guiado", "tipo guiado")
	var passos: Array = d.get("passos", [])
	assert_eq(passos.size(), 5, "5 passos")
	var ids_esperados := ["andar", "pular", "cor", "troca", "subir"]
	var quando_esperados := ["aula_comeca", "passo_anterior", "passo_anterior", "passo_anterior", "passo_anterior"]
	var conclui_esperados := ["andou", "pulou", "pousou_na_cor", "pousou_na_cor", "pontuou_3"]
	for i in passos.size():
		var passo := passos[i] as Dictionary
		assert_eq(passo.get("id"), ids_esperados[i], "passo %d: id" % i)
		assert_eq(passo.get("quando"), quando_esperados[i], "passo %d: quando" % i)
		assert_eq(passo.get("conclui"), conclui_esperados[i], "passo %d: conclui" % i)


# C1741: dica_racha e dica com 1 passo racha_a_vista -> saiu_da_que_racha
func test_dica_racha_tem_1_passo_racha_a_vista_para_saiu_da_que_racha() -> void:
	var d := _carregado("dica_racha")
	assert_eq(d.get("tipo"), "dica", "tipo dica")
	var passos: Array = d.get("passos", [])
	assert_eq(passos.size(), 1, "1 passo")
	assert_eq((passos[0] as Dictionary).get("quando"), "racha_a_vista", "quando")
	assert_eq((passos[0] as Dictionary).get("conclui"), "saiu_da_que_racha", "conclui")


# C1742: dica_power_up e dica com 1 passo power_up_a_vista -> pegou_power_up
func test_dica_power_up_tem_1_passo_power_up_a_vista_para_pegou_power_up() -> void:
	var d := _carregado("dica_power_up")
	assert_eq(d.get("tipo"), "dica", "tipo dica")
	var passos: Array = d.get("passos", [])
	assert_eq(passos.size(), 1, "1 passo")
	assert_eq((passos[0] as Dictionary).get("quando"), "power_up_a_vista", "quando")
	assert_eq((passos[0] as Dictionary).get("conclui"), "pegou_power_up", "conclui")


# C1743: dica_borda e dica com 1 passo perto_da_borda -> cruzou_a_borda
func test_dica_borda_tem_1_passo_perto_da_borda_para_cruzou_a_borda() -> void:
	var d := _carregado("dica_borda")
	assert_eq(d.get("tipo"), "dica", "tipo dica")
	var passos: Array = d.get("passos", [])
	assert_eq(passos.size(), 1, "1 passo")
	assert_eq((passos[0] as Dictionary).get("quando"), "perto_da_borda", "quando")
	assert_eq((passos[0] as Dictionary).get("conclui"), "cruzou_a_borda", "conclui")


# C1744 [mutacao]: JSON sem objeto (ou nulo) devolve erro (nao dicionario vazio); campo obrigatorio ausente nomeia o campo.
# Entradas validas como JSON, para o parser nao imprimir `ERROR:` no log (o `.verify` reprova esse ruido).
func test_json_sem_objeto_e_campo_obrigatorio_ausente_devolvem_erro() -> void:
	var nulo := TutorialDados.ler_texto("null", "nulo.json")
	assert_false(nulo["ok"], "JSON nulo: ok false, nao dicionario vazio")
	assert_true(str(nulo["erro"]).contains("invalido"), "mensagem diz invalido e nomeia o arquivo")
	var lista := TutorialDados.ler_texto("[1, 2]", "lista.json")
	assert_false(lista["ok"], "JSON que nao e objeto: ok false")
	assert_true(str(lista["erro"]).contains("objeto"), "mensagem diz que nao e objeto")
	var sem_conclui := TutorialDados.validar({
		"nome": "x", "tipo": "dica", "passos": [{"id": "a", "quando": "b"}],
	})
	assert_false(sem_conclui["ok"], "passo sem conclui: ok false")
	assert_true(str(sem_conclui["erro"]).contains("conclui"), "mensagem nomeia conclui")
	var sem_passos := TutorialDados.validar({"nome": "x", "tipo": "dica"})
	assert_false(sem_passos["ok"], "sem passos: ok false")
	assert_true(str(sem_passos["erro"]).contains("passos"), "mensagem nomeia passos")
	var sem_nome := TutorialDados.validar({"tipo": "dica", "passos": [{"id": "a", "quando": "b", "conclui": "c"}]})
	assert_false(sem_nome["ok"], "sem nome: ok false")
	assert_true(str(sem_nome["erro"]).contains("nome"), "mensagem nomeia nome")


# T2.corr1 #4: allowlist do nome (a-z, 0-9, _) dentro de `carregar`, antes de montar o caminho
func _assert_nome_recusado(nome: String) -> void:
	var r := TutorialDados.carregar(nome)
	assert_false(r["ok"], "nome adversarial recusado: ok false")
	assert_true(str(r["erro"]).contains("nome de tutorial invalido"), "o erro e o da allowlist, nao de arquivo ausente")


func test_nome_com_traversal_que_existiria_sem_a_guarda_e_recusado() -> void:
	_assert_nome_recusado("../tutorial/primeira_partida")


func test_nome_com_traversal_simples_e_recusado() -> void:
	_assert_nome_recusado("../primeira_partida")


func test_nome_com_subpasta_e_recusado() -> void:
	_assert_nome_recusado("sub/dica")


func test_nome_com_barra_invertida_e_recusado() -> void:
	_assert_nome_recusado("sub\\dica")


func test_nome_com_prefixo_res_e_recusado() -> void:
	_assert_nome_recusado("res://x")


func test_nome_com_letra_de_unidade_e_recusado() -> void:
	_assert_nome_recusado("C:dica")


func test_nome_com_maiuscula_e_recusado() -> void:
	_assert_nome_recusado("Primeira_Partida")


func test_nome_vazio_e_recusado() -> void:
	_assert_nome_recusado("")


func test_nome_com_quebra_de_linha_final_e_recusado() -> void:
	_assert_nome_recusado("primeira_partida\n")


func test_nome_com_espaco_e_recusado() -> void:
	_assert_nome_recusado("dica racha")


func test_nome_com_unicode_e_recusado() -> void:
	_assert_nome_recusado("dicá")


func test_os_4_nomes_reais_passam_a_allowlist_e_carregam() -> void:
	for nome: String in NOMES:
		assert_true(TutorialDados.nome_valido(nome), "%s passa a allowlist" % nome)
		var r := TutorialDados.carregar(nome)
		assert_true(r["ok"], "%s segue carregando: %s" % [nome, str(r.get("erro", ""))])


# T2.corr1 #5: id/quando/conclui de cada passo tem de ser texto
func _passo_com(campo: String, valor: Variant) -> Dictionary:
	var passo := {"id": "a", "quando": "b", "conclui": "c"}
	passo[campo] = valor
	return TutorialDados.validar({"nome": "x", "tipo": "dica", "passos": [passo]})


func _assert_campo_nao_texto(campo: String) -> void:
	for valor: Variant in [1, null, ["x"]]:
		var r := _passo_com(campo, valor)
		assert_false(r["ok"], "%s com %s: ok false" % [campo, str(valor)])
		assert_true(str(r["erro"]).contains(campo), "%s com %s: a mensagem nomeia o campo" % [campo, str(valor)])


func test_passo_com_id_que_nao_e_texto_devolve_erro() -> void:
	_assert_campo_nao_texto("id")


func test_passo_com_quando_que_nao_e_texto_devolve_erro() -> void:
	_assert_campo_nao_texto("quando")


func test_passo_com_conclui_que_nao_e_texto_devolve_erro() -> void:
	_assert_campo_nao_texto("conclui")


# C1745 [mutacao]: os 4 arquivos de res://assets/tutorial/ tem os mesmos bytes dos da esteira (valor vem do arquivo da esteira)
func test_arquivos_copiados_sao_identicos_aos_da_esteira() -> void:
	var pasta := _pasta_esteira()
	if not DirAccess.dir_exists_absolute(pasta):
		pending("repo da esteira ausente em %s: conferencia de bytes nao roda" % pasta)
		return
	for nome: String in NOMES:
		var copia := FileAccess.get_file_as_bytes("res://assets/tutorial/%s.json" % nome)
		var origem := FileAccess.get_file_as_bytes(pasta.path_join("%s.json" % nome))
		assert_gt(origem.size(), 0, "%s: arquivo da esteira lido" % nome)
		assert_true(copia == origem, "%s: bytes da copia iguais aos da esteira" % nome)
