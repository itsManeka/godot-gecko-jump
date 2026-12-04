extends GutTest
## Medicao da fonte da tela de ranking (Jersey 15, FontFile.get_string_size em 27 px / 54 px) e conferencia das
## constantes de RankingTelaConstantes. Cenarios C1514 e C1515 (a medicao antiga na m5x7 foi refeita na Jersey).

const FONTE_CAMINHO: String = "res://fonts/Jersey15-Regular.ttf"
const LIMITE_MENSAGEM_CARACTERES: int = 26
const LIMITE_PREFIXO_ESCOPO_PX: float = 80.0
## Apelidos de 11 caracteres de largura extrema: o corte por pixel de RankingTelaDados precisa caber na coluna do apelido.
const APELIDOS_PIOR_CASO: Array[String] = ["WWWWWWWWWWW", "abcdefghijk"]
## Literais das secoes 4 e 5 do handoff que a tela mostra em mensagem, linha ou botao (fonte de texto, 27 px).
const MENSAGENS_LITERAIS: Array[String] = [
	"#1000", "Carregando...", "Servidor com problema", "Próximo envio: 23:59", "Próximo envio: amanhã",
	"Sem conexão", "Confira sua internet.", "Tente em instantes.", "Ninguém pontuou ainda", "Seja o primeiro!",
	"Zen nao tem ranking", "Sem recorde, sem pressa.", "Sem posicao ainda", "Já enviado hoje", "Tentar de novo",
]
const GLIFOS_MEDIDOS: Array[String] = ["#", "+", "."]


func _fonte() -> FontFile:
	return load(FONTE_CAMINHO) as FontFile


func _largura(texto: String, tamanho: int) -> float:
	return _fonte().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x


# C1514 [mutacao]: `#`, `+` e `.` medidos na Jersey; o prefixo de posicao segue a presenca do `#` (has_char) e as
# larguras do escopo seguem `> Semana` medido (96 px > 80: contingencia 4.4 = 100 px por botao e folga 6).
func test_c1514_escopo_e_prefixo_seguem_a_medicao_da_jersey() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/Jersey15-Regular.ttf carrega como FontFile")
	for glifo in GLIFOS_MEDIDOS:
		assert_gt(_largura(glifo, UiHelpers.TAMANHO_TEXTO), 0.0, "'%s' tem largura > 0 em %d px" % [glifo, UiHelpers.TAMANHO_TEXTO])
		assert_gt(_largura(glifo, UiHelpers.TAMANHO_TITULO), 0.0, "'%s' tem largura > 0 em %d px" % [glifo, UiHelpers.TAMANHO_TITULO])
	var esperado_prefixo := "#" if fonte.has_char("#".unicode_at(0)) else "No"
	assert_eq(RankingTelaConstantes.PREFIXO_POSICAO, esperado_prefixo, "PREFIXO_POSICAO segue a presenca do '#' na Jersey (has_char)")
	var largura := _largura("> Semana", UiHelpers.TAMANHO_TEXTO)
	var contingencia := largura > LIMITE_PREFIXO_ESCOPO_PX
	assert_eq(RankingTelaConstantes.LARGURA_ESCOPO, 100.0 if contingencia else 96.0, "LARGURA_ESCOPO segue a medicao de '> Semana' (%s px)" % str(largura))
	assert_eq(RankingTelaConstantes.FOLGA_ESCOPO, 6.0 if contingencia else 12.0, "FOLGA_ESCOPO segue a medicao de '> Semana' (%s px)" % str(largura))
	assert_lte(largura, RankingTelaConstantes.LARGURA_ESCOPO, "'> Semana' (%s px) cabe no botao de escopo" % str(largura))
	assert_eq(3.0 * RankingTelaConstantes.LARGURA_ESCOPO + 2.0 * RankingTelaConstantes.FOLGA_ESCOPO, 312.0, "tres escopos e duas folgas somam 312 px")


# C1515 [mutacao]: cada literal cabe em 312 px e 26 caracteres; apelido de 11 caracteres cabe em 140 px.
func test_c1515_literais_das_mensagens_cabem_em_312_px_26_caracteres_e_apelido_em_140_px() -> void:
	for texto in MENSAGENS_LITERAIS:
		var largura := _largura(texto, UiHelpers.TAMANHO_TEXTO)
		assert_lte(texto.length(), LIMITE_MENSAGEM_CARACTERES, "'%s' tem no maximo 26 caracteres" % texto)
		assert_lte(largura, RankingTelaConstantes.LARGURA_LINHA, "'%s' mede %s px em 27 px e cabe em 312 px" % [texto, str(largura)])
	for apelido in APELIDOS_PIOR_CASO:
		assert_eq(apelido.length(), 11, "o caso de apelido tem 11 caracteres")
		var saida := RankingTelaDados.formatar_apelido_px(apelido, _fonte(), UiHelpers.TAMANHO_TEXTO, RankingTelaConstantes.COLUNA_APELIDO_W)
		var largura_apelido := _largura(saida, UiHelpers.TAMANHO_TEXTO)
		assert_lte(largura_apelido, RankingTelaConstantes.COLUNA_APELIDO_W, "apelido '%s' cortado para '%s' mede %s px em 27 px e cabe em 140 px" % [apelido, saida, str(largura_apelido)])


# C1343: barra de rolagem 4 px sem foco e 8 px com foco; colunas 4.1 (12/60/140/84/8) com a linha fechando em 312 px.
func test_c1343_barra_de_4_e_8_px_e_colunas_da_linha_fecham_em_312_px() -> void:
	assert_eq(RankingTelaConstantes.BARRA_SEM_FOCO, 4.0, "barra sem foco 4 px")
	assert_eq(RankingTelaConstantes.BARRA_COM_FOCO, 8.0, "barra com foco 8 px")
	var largura_colunas := RankingTelaConstantes.COLUNA_MARCADOR_W + RankingTelaConstantes.COLUNA_POSICAO_W + RankingTelaConstantes.COLUNA_APELIDO_W + RankingTelaConstantes.COLUNA_PONTOS_W + RankingTelaConstantes.CALHA_W
	assert_eq(largura_colunas, 304.0, "larguras das colunas 12+60+140+84+8 somam 304 px")
	assert_eq(RankingTelaConstantes.LARGURA_LINHA, 312.0, "a linha tem 312 px")
	assert_eq(RankingTelaConstantes.CALHA_X + RankingTelaConstantes.CALHA_W, RankingTelaConstantes.LARGURA_LINHA, "a calha termina na borda direita da linha")
	assert_eq(RankingTelaConstantes.COLUNA_POSICAO_X - (RankingTelaConstantes.COLUNA_MARCADOR_X + RankingTelaConstantes.COLUNA_MARCADOR_W), 4.0, "vao de 4 px entre marcador e posicao")
	assert_eq(RankingTelaConstantes.COLUNA_PONTOS_X - (RankingTelaConstantes.COLUNA_APELIDO_X + RankingTelaConstantes.COLUNA_APELIDO_W), 4.0, "vao de 4 px entre apelido e pontos")
