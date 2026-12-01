extends GutTest
## Medicao da fonte da tela de ranking (m5x7, FontFile.get_string_size) e conferencia das constantes de
## RankingTelaConstantes. Um teste de medicao por cenario do plano de testes (C1340 a C1343).

const FONTE_CAMINHO: String = "res://fonts/m5x7.ttf"
const TAMANHO_TEXTO: int = 32
const TAMANHO_TITULO: int = 64
const LIMITE_MENSAGEM_CARACTERES: int = 26
const LIMITE_PREFIXO_ESCOPO_PX: float = 80.0
## Apelidos de 11 caracteres de largura extrema: o corte por pixel de RankingTelaDados precisa caber na coluna do apelido.
const APELIDOS_PIOR_CASO: Array[String] = ["WWWWWWWWWWW", "abcdefghijk"]
## Literais das secoes 4 e 5 do handoff que a tela mostra em mensagem, linha ou botao (fonte 32).
const MENSAGENS_LITERAIS: Array[String] = [
	"#1000", "Carregando...", "Servidor com problema", "Proximo envio: 23:59", "Proximo envio: amanha",
	"Sem conexao", "Confira sua internet.", "Tente em instantes.", "Ninguem pontuou ainda", "Seja o primeiro!",
	"Zen nao tem ranking", "Sem recorde, sem pressa.", "Sem posicao ainda", "Ja enviado hoje", "Tentar de novo",
]
const GLIFOS_MEDIDOS: Array[String] = ["#", "+", "."]


func _fonte() -> FontFile:
	return load(FONTE_CAMINHO) as FontFile


func _largura(texto: String, tamanho: int) -> float:
	return _fonte().get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x


# C1340 [mutacao]: `#`, `+` e `.` medidos em 32 px e 64 px; o prefixo de posicao segue a presenca do `#` na fonte.
func test_c1340_prefixo_de_posicao_segue_a_presenca_do_glifo_numero_na_fonte() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/m5x7.ttf carrega como FontFile")
	for glifo in GLIFOS_MEDIDOS:
		assert_gt(_largura(glifo, TAMANHO_TEXTO), 0.0, "'%s' tem largura > 0 em %d px" % [glifo, TAMANHO_TEXTO])
		assert_gt(_largura(glifo, TAMANHO_TITULO), 0.0, "'%s' tem largura > 0 em %d px" % [glifo, TAMANHO_TITULO])
	var esperado := "#" if fonte.has_char("#".unicode_at(0)) else "No"
	assert_eq(RankingTelaConstantes.PREFIXO_POSICAO, esperado, "PREFIXO_POSICAO segue a presenca do '#' na m5x7 (has_char)")


# C1341 [mutacao]: cada literal cabe em 312 px e 26 caracteres; apelido de 11 caracteres cabe em 140 px.
func test_c1341_literais_das_mensagens_cabem_em_312_px_26_caracteres_e_apelido_em_140_px() -> void:
	for texto in MENSAGENS_LITERAIS:
		var largura := _largura(texto, TAMANHO_TEXTO)
		assert_lte(texto.length(), LIMITE_MENSAGEM_CARACTERES, "'%s' tem no maximo 26 caracteres" % texto)
		assert_lte(largura, RankingTelaConstantes.LARGURA_LINHA, "'%s' mede %s px em 32 px e cabe em 312 px" % [texto, str(largura)])
	for apelido in APELIDOS_PIOR_CASO:
		assert_eq(apelido.length(), 11, "o caso de apelido tem 11 caracteres")
		var saida := RankingTelaDados.formatar_apelido_px(apelido, _fonte(), TAMANHO_TEXTO, RankingTelaConstantes.COLUNA_APELIDO_W)
		var largura_apelido := _largura(saida, TAMANHO_TEXTO)
		assert_lte(largura_apelido, RankingTelaConstantes.COLUNA_APELIDO_W, "apelido '%s' cortado para '%s' mede %s px em 32 px e cabe em 140 px" % [apelido, saida, str(largura_apelido)])


# C1342 [mutacao]: `> Semana` em 32 px; acima de 80 px ativa a contingencia 4.4 (100 e folga 6), senao 96 e 12.
func test_c1342_escopo_semana_acima_de_80_px_ativa_contingencia_de_largura_100_e_folga_6() -> void:
	var largura := _largura("> Semana", TAMANHO_TEXTO)
	var contingencia := largura > LIMITE_PREFIXO_ESCOPO_PX
	assert_eq(RankingTelaConstantes.LARGURA_ESCOPO, 100.0 if contingencia else 96.0, "LARGURA_ESCOPO segue a medicao de '> Semana' (%s px)" % str(largura))
	assert_eq(RankingTelaConstantes.FOLGA_ESCOPO, 6.0 if contingencia else 12.0, "FOLGA_ESCOPO segue a medicao de '> Semana' (%s px)" % str(largura))
	assert_eq(3.0 * RankingTelaConstantes.LARGURA_ESCOPO + 2.0 * RankingTelaConstantes.FOLGA_ESCOPO, 312.0, "tres escopos e duas folgas somam 312 px")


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
