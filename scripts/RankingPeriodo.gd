class_name RankingPeriodo
extends RefCounted

# Chaves de periodo do ranking (T2 da f670), no formato e fronteira do backend
# (chumgames shared/src/domain/period.ts): dia UTC `YYYY-MM-DD` e semana ISO `YYYY-Www`
# (segunda a domingo em UTC, ano ISO). Funcao pura, sem cena. O dia vem de DiaUtc (D5: floori(unix / 86400)).
# Relogio invalido (negativo, zero, nao numerico, NaN, inf) devolve CHAVE_INVALIDA, nunca chave de aparencia valida.

const CHAVE_INVALIDA := ""
const _DIAS_ATE_1970_EM_ERA := 719468
const _DIAS_POR_ERA := 146097


# Chave do dia UTC: "YYYY-MM-DD" ou CHAVE_INVALIDA.
static func chave_dia(unix: Variant) -> String:
	var dia := _dia_utc(unix)
	if dia < 0:
		return CHAVE_INVALIDA
	var data := _civil_de_dias(dia)
	return "%04d-%02d-%02d" % [data.x, data.y, data.z]


# Chave da semana ISO em UTC: "YYYY-Www" (ano ISO, nao o civil) ou CHAVE_INVALIDA.
static func chave_semana(unix: Variant) -> String:
	var dia := _dia_utc(unix)
	if dia < 0:
		return CHAVE_INVALIDA
	# 1970-01-01 foi quinta-feira (ISO 4). A quinta da semana ISO decide o ano ISO.
	var dia_da_semana := (dia + 3) % 7 + 1
	var quinta := dia - dia_da_semana + 4
	var ano := _civil_de_dias(quinta).x
	var semana := _dividir(quinta - _dias_de_civil(ano, 1, 1), 7) + 1
	return "%04d-W%02d" % [ano, semana]


static func _dia_utc(unix: Variant) -> int:
	if typeof(unix) != TYPE_INT and typeof(unix) != TYPE_FLOAT:
		return DiaUtc.DIA_INVALIDO
	var segundos := float(unix)
	if is_nan(segundos) or is_inf(segundos) or segundos <= 0.0:
		return DiaUtc.DIA_INVALIDO
	var relogio := func() -> float: return segundos
	return DiaUtc.new(relogio).dia_atual()


# Divisao inteira para operandos nao negativos (o dia do unix valido e >= 0).
static func _dividir(a: int, b: int) -> int:
	return floori(float(a) / float(b))


# Dias desde 1970-01-01 -> (ano, mes, dia) civil. Algoritmo de civil_from_days (Howard Hinnant).
static func _civil_de_dias(dias: int) -> Vector3i:
	var z := dias + _DIAS_ATE_1970_EM_ERA
	var era := _dividir(z, _DIAS_POR_ERA)
	var doe := z - era * _DIAS_POR_ERA
	var yoe := _dividir(doe - _dividir(doe, 1460) + _dividir(doe, 36524) - _dividir(doe, 146096), 365)
	var doy := doe - (365 * yoe + _dividir(yoe, 4) - _dividir(yoe, 100))
	var mp := _dividir(5 * doy + 2, 153)
	var dia_do_mes := doy - _dividir(153 * mp + 2, 5) + 1
	var mes: int = mp + 3 if mp < 10 else mp - 9
	var ano := yoe + era * 400
	if mes <= 2:
		ano += 1
	return Vector3i(ano, mes, dia_do_mes)


# (ano, mes, dia) civil -> dias desde 1970-01-01. Inversa de _civil_de_dias (days_from_civil).
static func _dias_de_civil(ano: int, mes: int, dia_do_mes: int) -> int:
	var y: int = ano - 1 if mes <= 2 else ano
	var era := _dividir(y, 400)
	var yoe := y - era * 400
	var mp: int = mes - 3 if mes > 2 else mes + 9
	var doy := _dividir(153 * mp + 2, 5) + dia_do_mes - 1
	var doe := yoe * 365 + _dividir(yoe, 4) - _dividir(yoe, 100) + doy
	return era * _DIAS_POR_ERA + doe - _DIAS_ATE_1970_EM_ERA
