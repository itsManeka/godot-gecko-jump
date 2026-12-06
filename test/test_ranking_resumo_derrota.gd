extends GutTest

# Modelo puro do resumo da derrota (handoff 7.4): estados, textos exatos e limite de 24 caracteres.

const R = preload("res://scripts/RankingResumoDerrota.gd")
const S = ChumGamesClient.SubmitState


func _linhas(ligado: bool, enviar: bool, motivo: String, envio: int, codigo: String, modo: String = "classico", pos: int = 0) -> Array[String]:
	return R.linhas(R.estado(ligado, enviar, motivo, envio, codigo), modo, pos)


func test_c1383_desligado_nunca_devolve_enviando_e_oculta() -> void:
	for envio: int in [R.NAO_CHEGOU, S.NONE, S.SENT, S.QUEUED, S.DROPPED, S.ERROR]:
		var est := R.estado(false, true, "recorde_geral", envio, "")
		assert_eq(est, R.Estado.OCULTO, "desligado com envio %d deve ser OCULTO" % envio)
		assert_eq(R.linhas(est), ["", ""] as Array[String], "linhas vazias com envio %d" % envio)
	assert_eq(R.estado(true, true, "recorde_geral", R.NAO_CHEGOU, ""), R.Estado.ENVIANDO, "ligado sem sinal = Enviando")
	assert_eq(_linhas(true, true, "recorde_geral", R.NAO_CHEGOU, ""), ["Enviando...", "Pode jogar de novo."] as Array[String], "texto Enviando")


func test_c1384_motivos_sem_envio() -> void:
	for motivo: String in ["modo_nao_envia", "sem_pontos", "partida_de_debug"]:
		assert_eq(R.estado(true, false, motivo, R.NAO_CHEGOU, ""), R.Estado.OCULTO, "motivo %s deve ocultar" % motivo)
	assert_eq(_linhas(true, false, "sem_recorde", R.NAO_CHEGOU, ""), ["Nao foi recorde hoje", "Nada a enviar."] as Array[String], "sem_recorde")
	assert_eq(
		_linhas(true, false, "diario_ja_enviado_hoje", R.NAO_CHEGOU, "", "diario"),
		["Já enviado hoje", "Próximo envio: amanhã"] as Array[String],
		"diario_ja_enviado_hoje"
	)


func test_c1385_erro_por_codigo() -> void:
	for codigo: String in ["OFFLINE", "TIMEOUT", "CANCELLED"]:
		assert_eq(R.estado(true, true, "recorde_dia", S.ERROR, codigo), R.Estado.NA_FILA, "ERROR %s deve ser NaFila" % codigo)
	assert_eq(R.estado(true, true, "recorde_dia", S.ERROR, "HTTP_500"), R.Estado.DESCARTADO, "ERROR outro codigo deve ser Descartado")
	assert_eq(R.estado(true, true, "recorde_dia", S.QUEUED, ""), R.Estado.NA_FILA, "QUEUED = NaFila")
	assert_eq(R.estado(true, true, "recorde_dia", S.DROPPED, ""), R.Estado.DESCARTADO, "DROPPED = Descartado")
	assert_eq(_linhas(true, true, "recorde_dia", S.QUEUED, ""), ["Sem conexão", "Envio ao reconectar."] as Array[String], "texto NaFila")
	assert_eq(_linhas(true, true, "recorde_dia", S.DROPPED, ""), ["Nao enviado", "Pontos salvos so aqui."] as Array[String], "texto Descartado")


func test_c1386_enviado_com_e_sem_posicao() -> void:
	assert_eq(_linhas(true, true, "recorde_dia", S.SENT, ""), ["Enviado!", "Recorde enviado!"] as Array[String], "SENT sem posicao")
	assert_eq(_linhas(true, true, "recorde_dia", S.SENT, "", "classico", 12)[0], "#12 hoje", "posicao 12")
	for pos: int in [1000, 99999]:
		for linha in _linhas(true, true, "recorde_dia", S.SENT, "", "classico", pos):
			assert_true(linha.length() <= 24, "posicao %d: '%s' passa de 24" % [pos, linha])


func test_c1387_todo_texto_ate_24_caracteres() -> void:
	for est: int in R.Estado.values():
		for modo: String in ["classico", "diario"]:
			for linha in R.linhas(est, modo, 99999):
				assert_true(linha.length() <= 24, "estado %d modo %s: '%s' passa de 24" % [est, modo, linha])
	assert_eq(_linhas(true, true, "diario_primeira_do_dia", S.SENT, "", "diario")[1], "Diário enviado!", "Diario em SENT")
