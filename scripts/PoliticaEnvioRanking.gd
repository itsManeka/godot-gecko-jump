class_name PoliticaEnvioRanking
extends RefCounted

## Politica de envio ao ranking (f670 T4, D4 da f669): funcao pura, sem cena nem I/O.
## `decide` devolve `{enviar: bool, motivo: String}`.
## - so `classico|puro|tempo|diario` enviam; `zen`, `teste` e modo desconhecido nunca.
## - `pontos <= 0` nunca; `partida_de_debug` nunca.
## - classico/puro/tempo: envia quando `pontos` > melhor geral OU > melhor da semana OU > melhor do dia
##   (valores anteriores, lidos antes de `Global.set_score`; comparacao estrita, empate nao envia).
## - diario: envia a 1a partida do dia (`diario_ja_enviado_hoje` falso) e depois nunca.

const MOTIVO_MODO_NAO_ENVIA := "modo_nao_envia"
const MOTIVO_DEBUG := "partida_de_debug"
const MOTIVO_SEM_PONTOS := "sem_pontos"
const MOTIVO_RECORDE_GERAL := "recorde_geral"
const MOTIVO_RECORDE_SEMANA := "recorde_semana"
const MOTIVO_RECORDE_DIA := "recorde_dia"
const MOTIVO_SEM_RECORDE := "sem_recorde"
const MOTIVO_DIARIO_PRIMEIRA := "diario_primeira_do_dia"
const MOTIVO_DIARIO_JA_ENVIADO := "diario_ja_enviado_hoje"


static func decide(
	modo_id: StringName,
	pontos: int,
	melhor_geral_anterior: int,
	melhor_dia_anterior: int,
	melhor_semana_anterior: int,
	partida_de_debug: bool,
	diario_ja_enviado_hoje: bool
) -> Dictionary:
	var eh_periodo := (
		modo_id == GameModes.ID_CLASSICO or modo_id == GameModes.ID_PURO or modo_id == GameModes.ID_TEMPO
	)
	if not eh_periodo and modo_id != GameModes.ID_DIARIO:
		return _resultado(false, MOTIVO_MODO_NAO_ENVIA)
	if partida_de_debug:
		return _resultado(false, MOTIVO_DEBUG)
	if pontos <= 0:
		return _resultado(false, MOTIVO_SEM_PONTOS)
	if modo_id == GameModes.ID_DIARIO:
		if diario_ja_enviado_hoje:
			return _resultado(false, MOTIVO_DIARIO_JA_ENVIADO)
		return _resultado(true, MOTIVO_DIARIO_PRIMEIRA)
	if pontos > melhor_geral_anterior:
		return _resultado(true, MOTIVO_RECORDE_GERAL)
	if pontos > melhor_semana_anterior:
		return _resultado(true, MOTIVO_RECORDE_SEMANA)
	if pontos > melhor_dia_anterior:
		return _resultado(true, MOTIVO_RECORDE_DIA)
	return _resultado(false, MOTIVO_SEM_RECORDE)


static func _resultado(enviar: bool, motivo: String) -> Dictionary:
	return {"enviar": enviar, "motivo": motivo}
