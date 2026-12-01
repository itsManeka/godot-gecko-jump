extends GutTest

# RankingPeriodo (T2 da f670): chaves de dia UTC e semana ISO. Cenarios C1180-C1184.
# Valores esperados = saida de resolvePeriodKey('daily'|'weekly', new Date(unix * 1000)) do
# chumgames shared/src/domain/period.ts, executada com `node --experimental-strip-types` (fonte da verdade).
# preload em vez do nome global: roda igual com ou sem o cache de classes do editor.

const RankingPeriodoScript := preload("res://scripts/RankingPeriodo.gd")

# Unix (s) das entradas, todas em UTC.
const UNIX_2026_12_01_23_59_59 := 1796169599  # daily 2026-12-01, weekly 2026-W49
const UNIX_2026_12_02_00_00_00 := 1796169600  # daily 2026-12-02, weekly 2026-W49
const UNIX_2026_12_06_23_59_59 := 1796601599  # domingo: daily 2026-12-06, weekly 2026-W49
const UNIX_2026_12_07_00_00_00 := 1796601600  # segunda: daily 2026-12-07, weekly 2026-W50
const UNIX_2027_01_01 := 1798761600  # daily 2027-01-01, weekly 2026-W53
const UNIX_2021_01_01 := 1609459200  # daily 2021-01-01, weekly 2020-W53
const UNIX_2022_01_01 := 1640995200  # daily 2022-01-01, weekly 2021-W52
const UNIX_2024_12_30 := 1735516800  # daily 2024-12-30, weekly 2025-W01
const UNIX_2026_12_31_12_00 := 1798718400  # daily 2026-12-31, weekly 2026-W53
const UNIX_2028_02_29_12_00 := 1835438400  # daily 2028-02-29, weekly 2028-W09
const UNIX_2028_03_01_00_00 := 1835481600  # daily 2028-03-01, weekly 2028-W09


# C1180 [mutacao]: virada de dia UTC. 23:59:59 de 01/12 e 00:00:00 de 02/12.
func test_c1180_virada_de_dia_utc() -> void:
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2026_12_01_23_59_59), "2026-12-01", "C1180: 23:59:59 UTC cai no dia 01/12")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2026_12_01_23_59_59), "2026-W49", "C1180: 23:59:59 UTC cai na semana W49")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2026_12_02_00_00_00), "2026-12-02", "C1180: +1 s vira o dia 02/12")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2026_12_02_00_00_00), "2026-W49", "C1180: 02/12 continua na W49")


# C1181 [mutacao]: fronteira segunda-domingo em UTC. Domingo 23:59:59 fica em W49; segunda 00:00:00 em W50.
func test_c1181_fronteira_segunda_domingo_utc() -> void:
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2026_12_06_23_59_59), "2026-W49", "C1181: domingo 23:59:59 UTC fica na W49")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2026_12_07_00_00_00), "2026-W50", "C1181: segunda 00:00:00 UTC abre a W50")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2026_12_06_23_59_59), "2026-12-06", "C1181: dia do domingo e 06/12")


# C1182 [mutacao]: 1/jan em semana 52/53 do ano ISO anterior. A chave usa o ano ISO, nao o civil.
func test_c1182_primeiro_de_janeiro_usa_ano_iso() -> void:
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2027_01_01), "2026-W53", "C1182: 01/01/2027 e a W53 de 2026")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2021_01_01), "2020-W53", "C1182: 01/01/2021 e a W53 de 2020")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2022_01_01), "2021-W52", "C1182: 01/01/2022 e a W52 de 2021")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2024_12_30), "2025-W01", "C1182: 30/12/2024 ja e a W01 de 2025")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2024_12_30), "2024-12-30", "C1182: chave diaria segue o civil")


# C1183 [mutacao]: ano de 53 semanas (2026) e 29/fev de ano bissexto (2028).
func test_c1183_ano_de_53_semanas_e_29_de_fevereiro() -> void:
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2026_12_31_12_00), "2026-W53", "C1183: 31/12/2026 e a W53")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2026_12_31_12_00), "2026-12-31", "C1183: dia 31/12/2026")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2028_02_29_12_00), "2028-02-29", "C1183: 29/02/2028 existe (bissexto)")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2028_02_29_12_00), "2028-W09", "C1183: 29/02/2028 e a W09")
	assert_eq(RankingPeriodoScript.chave_dia(UNIX_2028_03_01_00_00), "2028-03-01", "C1183: no dia seguinte e 01/03/2028")
	assert_eq(RankingPeriodoScript.chave_semana(UNIX_2028_03_01_00_00), "2028-W09", "C1183: 01/03/2028 segue na W09")


# C1184 [mutacao]: relogio invalido (negativo, zero, nao numerico, NaN, inf) devolve a sentinela, nunca chave.
func test_c1184_relogio_invalido_devolve_sentinela() -> void:
	var invalidos: Array = [-1, 0, -86400, "abc", null, NAN, INF]
	for valor in invalidos:
		assert_eq(RankingPeriodoScript.chave_dia(valor), "", "C1184: chave_dia de %s e sentinela (string vazia)" % str(valor))
		assert_eq(RankingPeriodoScript.chave_semana(valor), "", "C1184: chave_semana de %s e sentinela (string vazia)" % str(valor))
