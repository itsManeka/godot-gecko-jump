extends GutTest

# f753 T2: roteiros do tutorial copiados da esteira para `res://assets/tutorial/` e carregados por `TutorialDados`.
# Os valores esperados (passos, quando/conclui) estao escritos aqui a partir dos JSON da esteira, nao lidos do carregador.
const NOMES: Array[String] = ["primeira_partida", "primeira_partida_teclado"]
const CAMPOS_PARIDADE: Array[String] = ["id", "ensina", "quando", "conclui", "alvo", "alvos"]


func _pasta_esteira() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../../../esteira-sprites/jogos/gecko-jump/export/tutorial").simplify_path()


func _carregado(nome: String) -> Dictionary:
	var r := TutorialDados.carregar(nome)
	assert_true(r["ok"], "%s carrega: %s" % [nome, str(r.get("erro", ""))])
	return r.get("dados", {})


# C1740/C1891/C1909: primeira_partida e guiado com 10 passos (andar, pular, borda, cor, troca, power_up, racha, muda_cor, pisca,
# subir), cada um com quando/conclui do JSON; muda_cor e pisca encadeiam por passo_anterior e concluem por pousou_na_cor
func test_primeira_partida_e_guiado_com_10_passos() -> void:
	var d := _carregado("primeira_partida")
	assert_eq(d.get("tipo"), "guiado", "tipo guiado")
	var passos: Array = d.get("passos", [])
	assert_eq(passos.size(), 10, "10 passos")
	var ids_esperados := ["andar", "pular", "borda", "cor", "troca", "power_up", "racha", "muda_cor", "pisca", "subir"]
	var quando_esperados := [
		"aula_comeca", "passo_anterior", "passo_anterior", "passo_anterior", "passo_anterior",
		"passo_anterior", "passo_anterior", "passo_anterior", "passo_anterior", "passo_anterior",
	]
	var conclui_esperados := [
		"andou", "pulou", "cruzou_a_borda", "pousou_na_cor", "pousou_na_cor",
		"pegou_power_up", "saiu_da_que_racha", "pousou_na_cor", "pousou_na_cor", "pontuou_3",
	]
	for i in passos.size():
		var passo := passos[i] as Dictionary
		assert_eq(passo.get("id"), ids_esperados[i], "passo %d: id" % i)
		assert_eq(passo.get("quando"), quando_esperados[i], "passo %d: quando" % i)
		assert_eq(passo.get("conclui"), conclui_esperados[i], "passo %d: conclui" % i)


# C1879: `tipo: dica` deixou de existir (so a aula guiada): erro nomeado; `primeira_partida` segue valida
func test_tipo_dica_vira_erro_nomeado_e_primeira_partida_segue_valida() -> void:
	var dica := TutorialDados.validar(
		{"nome": "x", "tipo": "dica", "passos": [{"id": "a", "quando": "b", "conclui": "c"}]}
	)
	assert_false(dica["ok"], "tipo dica: ok false")
	assert_true(str(dica["erro"]).contains("esperado guiado"), "mensagem nomeia o tipo esperado: %s" % str(dica["erro"]))
	assert_true(str(dica["erro"]).contains("dica"), "mensagem cita o tipo recusado")
	var aula := TutorialDados.carregar("primeira_partida")
	assert_true(aula["ok"], "primeira_partida segue valida: %s" % str(aula.get("erro", "")))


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
		"nome": "x", "tipo": "guiado", "passos": [{"id": "a", "quando": "b"}],
	})
	assert_false(sem_conclui["ok"], "passo sem conclui: ok false")
	assert_true(str(sem_conclui["erro"]).contains("conclui"), "mensagem nomeia conclui")
	var sem_passos := TutorialDados.validar({"nome": "x", "tipo": "guiado"})
	assert_false(sem_passos["ok"], "sem passos: ok false")
	assert_true(str(sem_passos["erro"]).contains("passos"), "mensagem nomeia passos")
	var sem_nome := TutorialDados.validar({"tipo": "guiado", "passos": [{"id": "a", "quando": "b", "conclui": "c"}]})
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


func test_os_nomes_reais_passam_a_allowlist_e_carregam() -> void:
	for nome: String in NOMES:
		assert_true(TutorialDados.nome_valido(nome), "%s passa a allowlist" % nome)
		var r := TutorialDados.carregar(nome)
		assert_true(r["ok"], "%s segue carregando: %s" % [nome, str(r.get("erro", ""))])


# T2.corr1 #5: id/quando/conclui de cada passo tem de ser texto
func _passo_com(campo: String, valor: Variant) -> Dictionary:
	var passo := {"id": "a", "quando": "b", "conclui": "c"}
	passo[campo] = valor
	return TutorialDados.validar({"nome": "x", "tipo": "guiado", "passos": [passo]})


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


# C2006 [mutacao]: o roteiro de teclado tem 10 passos e a mesma sequencia id/ensina/quando/conclui/alvo(s) do de toque
# (valores lidos do JSON de toque, nao de lista copiada aqui)
func test_c2006_teclado_tem_10_passos_com_a_mesma_sequencia_do_toque() -> void:
	var toque := _carregado("primeira_partida")
	var teclado := _carregado("primeira_partida_teclado")
	assert_eq(teclado.get("tipo"), "guiado", "teclado: tipo guiado")
	assert_eq(teclado.get("controle"), "teclado", "teclado: controle teclado")
	var p_toque: Array = toque.get("passos", [])
	var p_teclado: Array = teclado.get("passos", [])
	assert_eq(p_toque.size(), 10, "toque: 10 passos")
	assert_eq(p_teclado.size(), p_toque.size(), "teclado: mesma quantidade de passos do toque")
	for i in mini(p_toque.size(), p_teclado.size()):
		for campo: String in CAMPOS_PARIDADE:
			assert_eq((p_teclado[i] as Dictionary).get(campo), (p_toque[i] as Dictionary).get(campo), "passo %d: %s igual ao do toque" % [i, campo])


# C2007: todo id de passo citado em `Stage.gd` (PASSOS_SEM_POUSO_NA_BASE) existe nos dois JSON
func test_c2007_ids_de_passo_citados_na_stage_existem_nos_dois_json() -> void:
	var texto := FileAccess.get_file_as_string("res://scenes/Stage.gd")
	var re := RegEx.create_from_string("const PASSOS_SEM_POUSO_NA_BASE[^\\n]*\\[([^\\]]*)\\]")
	var achado := re.search(texto)
	assert_not_null(achado, "Stage.gd declara PASSOS_SEM_POUSO_NA_BASE")
	if achado == null:
		return
	var ids: Array[String] = []
	for parte in achado.get_string(1).split(","):
		ids.append(parte.strip_edges().trim_prefix("\"").trim_suffix("\""))
	assert_gt(ids.size(), 0, "a Stage cita ao menos um id de passo")
	for nome: String in ["primeira_partida", "primeira_partida_teclado"]:
		var existentes: Array[String] = []
		for passo in _carregado(nome).get("passos", []):
			existentes.append(str((passo as Dictionary).get("id", "")))
		for id in ids:
			assert_true(existentes.has(id), "%s tem o passo %s citado na Stage" % [nome, id])


# C2009: todo roteiro real passa em `TutorialPassoDados.de_passo` (o de teclado sem `gestos`, so `aperta`/nos tecla)
func test_c2009_todo_passo_dos_roteiros_reais_passa_em_de_passo() -> void:
	for nome: String in NOMES:
		for passo in _carregado(nome).get("passos", []):
			var r := TutorialPassoDados.de_passo(passo as Dictionary)
			assert_true(r["ok"], "%s/%s: de_passo ok: %s" % [nome, str((passo as Dictionary).get("id", "?")), str(r.get("erro", ""))])


# C1745 [mutacao]: os arquivos de res://assets/tutorial/ tem os mesmos bytes dos da esteira (valor vem do arquivo da esteira)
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
