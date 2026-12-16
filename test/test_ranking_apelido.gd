extends GutTest

# RankingApelido: regras puras do apelido. Cenarios C1282-C1287.

const Apelido := preload("res://scripts/RankingApelido.gd")


func _txt(n: int) -> String:
	return "a".repeat(n)


func test_limite_inferior_min_3() -> void:
	assert_eq(Apelido.estado_local("", ""), Apelido.Estado.VAZIO, "vazio")
	assert_eq(Apelido.estado_local("ab", ""), Apelido.Estado.CURTO, "2 caracteres e curto")
	assert_eq(Apelido.estado_local("abc", ""), Apelido.Estado.VALIDO, "3 caracteres e valido")


func test_limite_superior_max_24() -> void:
	assert_eq(Apelido.estado_local(_txt(23), ""), Apelido.Estado.VALIDO, "23 caracteres e valido")
	assert_eq(Apelido.estado_local(_txt(24), ""), Apelido.Estado.NO_LIMITE, "24 caracteres e no limite")
	var e25: int = Apelido.estado_local(_txt(25), "")
	assert_ne(e25, Apelido.Estado.VALIDO, "25 caracteres nao e valido")
	assert_ne(e25, Apelido.Estado.NO_LIMITE, "25 caracteres nao e no limite")


func test_tamanho_conta_texto_normalizado() -> void:
	assert_eq(Apelido.estado_local("  ab  ", ""), Apelido.Estado.CURTO, "espacos das pontas nao contam")
	assert_eq(Apelido.tamanho("  ab  "), 2, "tamanho 2 apos normalizar")
	assert_eq(Apelido.tamanho("a   b   c"), 5, "colapso de espacos internos")
	assert_eq(Apelido.contador("a   b   c"), "5/24", "contador usa o normalizado")
	var largo := "a" + " ".repeat(10) + "b".repeat(14) + " ".repeat(10) + "c"
	assert_eq(largo.length(), 36, "pre-condicao: texto bruto passa de 24")
	assert_eq(Apelido.tamanho(largo), 18, "normalizado tem 18")
	assert_ne(Apelido.texto_estado(Apelido.estado_local(largo, "")), Apelido.MSG_LIMITE, "nao e Maximo")
	assert_eq(Apelido.estado_local(largo, ""), Apelido.Estado.VALIDO, "texto de 18 normalizados e valido")


func test_igual_ao_atual() -> void:
	assert_eq(Apelido.estado_local("  Ana ", "Ana"), Apelido.Estado.IGUAL_AO_ATUAL, "pontas ignoradas")
	assert_ne(Apelido.estado_local("ana", "Ana"), Apelido.Estado.IGUAL_AO_ATUAL, "case diferente nao e igual")
	assert_eq(Apelido.estado_local("Ana", ""), Apelido.Estado.VALIDO, "atual vazio nunca e igual")
	assert_ne(Apelido.estado_local("", ""), Apelido.Estado.IGUAL_AO_ATUAL, "vazio com atual vazio nao e igual")


func test_mensagens_literais_do_handoff() -> void:
	assert_eq(Apelido.texto_estado(Apelido.Estado.VAZIO), "Digite seu apelido.", "vazio")
	assert_eq(Apelido.texto_estado(Apelido.Estado.CURTO), "Minimo de 3 caracteres.", "curto")
	assert_eq(Apelido.texto_estado(Apelido.Estado.NO_LIMITE), "Maximo de 24 caracteres.", "no limite")
	assert_eq(Apelido.texto_estado(Apelido.Estado.IGUAL_AO_ATUAL), "Esse ja e seu apelido.", "igual")
	assert_eq(Apelido.texto_estado(Apelido.Estado.VALIDO), "", "valido sem mensagem")
	for estado in [Apelido.Estado.VAZIO, Apelido.Estado.CURTO, Apelido.Estado.NO_LIMITE, Apelido.Estado.IGUAL_AO_ATUAL]:
		assert_true(Apelido.texto_estado(estado).length() <= 24, "linha cabe em 24 caracteres: %d" % estado)


func test_classificar_recusado_e_invalido() -> void:
	assert_eq(Apelido.classificar("PROFANE_NICKNAME"), Apelido.ResultadoApelido.RECUSADO, "palavrao")
	assert_eq(Apelido.classificar("INVALID_NICKNAME"), Apelido.ResultadoApelido.INVALIDO, "invalido")


func test_classificar_sem_conexao() -> void:
	for codigo in ["OFFLINE", "TIMEOUT", "CANCELLED"]:
		assert_eq(Apelido.classificar(codigo), Apelido.ResultadoApelido.SEM_CONEXAO, "sem conexao: " + codigo)


func test_classificar_desligado() -> void:
	assert_eq(Apelido.classificar("NOT_CONFIGURED"), Apelido.ResultadoApelido.DESLIGADO, "nao configurado")


func test_c2110_nickname_taken_classifica_em_uso_e_a_enum_so_cresce_no_fim() -> void:
	assert_eq(Apelido.classificar("NICKNAME_TAKEN"), Apelido.ResultadoApelido.EM_USO, "NICKNAME_TAKEN -> EM_USO")
	var R := Apelido.ResultadoApelido
	assert_eq(R.SALVO, 0, "SALVO fixo")
	assert_eq(R.RECUSADO, 1, "RECUSADO fixo")
	assert_eq(R.INVALIDO, 2, "INVALIDO fixo")
	assert_eq(R.SEM_CONEXAO, 3, "SEM_CONEXAO fixo")
	assert_eq(R.ERRO_SERVIDOR, 4, "ERRO_SERVIDOR fixo")
	assert_eq(R.DESLIGADO, 5, "DESLIGADO fixo")
	assert_eq(R.EM_USO, 6, "EM_USO e o ultimo valor")
	assert_eq(R.size(), 7, "enum tem 7 valores")
	assert_false(Apelido.MSG_EM_USO.is_empty(), "texto proprio de apelido em uso")


func test_classificar_erro_de_servidor() -> void:
	for codigo in ["HTTP_500", "INVALID_RESPONSE", "CODIGO_INEDITO", ""]:
		assert_eq(Apelido.classificar(codigo), Apelido.ResultadoApelido.ERRO_SERVIDOR, "erro de servidor: '%s'" % codigo)
