extends GutTest

# f847 T8: `ContaPassoLogado`, o desenho do passo Conta com conta real (funcoes puras, sem cena). Medidas de
# `esteira-sprites/jogos/gecko-jump/telas/{conta_logada,conta_logada_nao_verificada}.yaml` (y relativo ao topo da placa).
# A tela que o desenha e testada em `test_conta_tela.gd`.

const EMAIL_CONTA := "geckojumper.teste@exemplo.com.br"
const LARGURA_POR_LETRA := 10.0


# Medidor deterministico: 10 px por caractere (a coluna util de 288 px comporta 28).
func _medir() -> Callable:
	return func(texto: String) -> float: return float(texto.length()) * LARGURA_POR_LETRA


func _ys(d: Dictionary) -> Dictionary:
	var ys: Dictionary = {}
	for b: Dictionary in d["botoes"]:
		ys[String(b["id"])] = float(b["y"])
	return ys


func _ids(d: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	for b: Dictionary in d["botoes"]:
		ids.append(String(b["id"]))
	return ids


# ---- texto_email ----


func test_texto_email_curto_fica_numa_linha_so() -> void:
	assert_eq(ContaPassoLogado.texto_email("a@b.co", _medir()), "a@b.co", "e-mail curto intacto")


func test_texto_email_vazio_nao_gera_texto() -> void:
	assert_eq(ContaPassoLogado.texto_email("", _medir()), "", "sem e-mail nao ha texto")


func test_texto_email_longo_quebra_depois_do_arroba() -> void:
	assert_eq(ContaPassoLogado.texto_email(EMAIL_CONTA, _medir()), "geckojumper.teste@\nexemplo.com.br", "quebra depois do @")


func test_texto_email_cuja_parte_nao_cabe_e_cortada_pelo_meio_com_reticencias() -> void:
	var longo := "um.nome.muito.mas.muito.comprido.mesmo@subdominio-extenso.exemplo.com.br"
	var linhas := ContaPassoLogado.texto_email(longo, _medir()).split("\n")
	assert_eq(linhas.size(), 2, "continua em 2 linhas")
	for linha: String in linhas:
		assert_lte(float(linha.length()) * LARGURA_POR_LETRA, ContaPassoLogado.CONTEUDO_LARGURA, "cada linha cabe na coluna: %s" % linha)
		assert_true(linha.contains("..."), "as duas partes passavam da coluna e foram cortadas: %s" % linha)
	assert_true(linhas[0].begins_with("um.nome"), "o inicio da 1a linha fica")
	assert_true(linhas[0].ends_with("@"), "o @ fica no fim da 1a linha")
	assert_true(linhas[1].ends_with(".com.br"), "o fim da 2a linha fica")


func test_texto_email_sem_arroba_cabe_cortado_no_meio_em_1_linha() -> void:
	var texto := ContaPassoLogado.texto_email("x".repeat(80), _medir())
	assert_false(texto.contains("\n"), "sem @ nao ha onde quebrar: 1 linha")
	assert_true(texto.contains("..."), "cortado no meio")
	assert_lte(float(texto.length()) * LARGURA_POR_LETRA, ContaPassoLogado.CONTEUDO_LARGURA, "cabe na coluna")


func test_texto_email_terminado_em_arroba_nao_quebra() -> void:
	var texto := ContaPassoLogado.texto_email("y".repeat(60) + "@", _medir())
	assert_false(texto.contains("\n"), "@ no fim: nada depois dele para a 2a linha")
	assert_true(texto.contains("..."), "cortado no meio")


# ---- cortar_no_meio ----


func test_cortar_no_meio_texto_curto_volta_intacto() -> void:
	assert_eq(ContaPassoLogado.cortar_no_meio("curto", _medir()), "curto", "curto intacto")
	assert_eq(ContaPassoLogado.cortar_no_meio("a".repeat(28), _medir()), "a".repeat(28), "exatamente na coluna: intacto")


func test_cortar_no_meio_texto_longo_guarda_inicio_e_fim_com_reticencias_no_meio() -> void:
	var texto := "abcdefghij".repeat(4)
	var cortado := ContaPassoLogado.cortar_no_meio(texto, _medir())
	# 28 letras de coluna: o maior k com 2k + 3 <= 28 e 12.
	assert_eq(cortado, texto.substr(0, 12) + "..." + texto.substr(28), "12 do inicio + ... + 12 do fim")
	assert_lte(float(cortado.length()) * LARGURA_POR_LETRA, ContaPassoLogado.CONTEUDO_LARGURA, "cabe na coluna")


func test_cortar_no_meio_que_nunca_cabe_fica_com_1_letra_de_cada_ponta() -> void:
	var nunca_cabe := func(_texto: String) -> float: return 10000.0
	assert_eq(ContaPassoLogado.cortar_no_meio("abcdef", nunca_cabe), "a...f", "caso degenerado: 1 + ... + 1")


# ---- definicao: medidas dos yaml ----


func test_definicao_verificada_com_excluir_mede_376_e_sem_estado() -> void:
	var d := ContaPassoLogado.definicao(false, true)
	assert_eq(d["altura"], 376.0, "placa 376")
	assert_eq(d["titulo_h"], 56.0, "titulo 56")
	assert_eq(d["aviso"], 76.0, "e-mail em y 76")
	assert_eq(d["aviso_h"], 44.0, "e-mail com 44 de altura")
	assert_false(d.has("estado"), "e-mail verificado: sem linha de estado")
	assert_eq(_ids(d), ["sair", "excluir", "voltar"] as Array[String], "sem Reenviar")
	assert_eq(_ys(d), {"sair": 136.0, "excluir": 220.0, "voltar": 304.0}, "Sair 136, Excluir 220, Voltar 304")


func test_definicao_verificada_sem_excluir_perde_o_botao_e_o_vao() -> void:
	var d := ContaPassoLogado.definicao(false, false)
	assert_eq(d["altura"], 292.0, "placa perde 84 (52 do botao + 32 de vao)")
	assert_eq(_ids(d), ["sair", "voltar"] as Array[String], "sem Excluir")
	assert_eq(_ys(d), {"sair": 136.0, "voltar": 220.0}, "Voltar 84 depois de Sair")


func test_definicao_nao_verificada_com_excluir_mede_472_com_estado_e_reenviar() -> void:
	var d := ContaPassoLogado.definicao(true, true)
	assert_eq(d["altura"], 472.0, "placa 472")
	assert_eq(d["estado"], 124.0, "linha de estado em y 124")
	assert_eq(_ids(d), ["reenviar", "sair", "excluir", "voltar"] as Array[String], "Reenviar abre a lista")
	assert_eq(_ys(d), {"reenviar": 160.0, "sair": 220.0, "excluir": 304.0, "voltar": 388.0}, "Reenviar 160, Sair 220, Excluir 304, Voltar 388")


func test_definicao_nao_verificada_sem_excluir_mede_388() -> void:
	var d := ContaPassoLogado.definicao(true, false)
	assert_eq(d["altura"], 388.0, "472 menos os 84 do Excluir")
	assert_eq(_ids(d), ["reenviar", "sair", "voltar"] as Array[String], "sem Excluir")
	assert_eq(_ys(d), {"reenviar": 160.0, "sair": 220.0, "voltar": 304.0}, "Voltar logo depois de Sair")


func test_definicao_vaos_entre_botoes_8_depois_de_reenviar_e_32_nos_outros() -> void:
	var d := ContaPassoLogado.definicao(true, true)
	var ys := _ys(d)
	assert_eq(ys["sair"] - (ys["reenviar"] + ContaPassoLogado.BOTAO_ALTURA), 8.0, "8 px entre Reenviar e Sair")
	assert_eq(ys["excluir"] - (ys["sair"] + ContaPassoLogado.BOTAO_ALTURA), 32.0, "32 px entre Sair e Excluir")
	assert_eq(ys["voltar"] - (ys["excluir"] + ContaPassoLogado.BOTAO_ALTURA), 32.0, "32 px entre Excluir e Voltar")
	assert_eq(ContaPassoLogado.BOTAO_ALTURA, 52.0, "botao de 52 de altura")
	assert_eq(ContaPassoLogado.CONTEUDO_LARGURA, 288.0, "botao de 288 de largura")
