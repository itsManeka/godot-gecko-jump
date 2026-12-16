class_name RankingResumoDerrota
extends RefCounted

# Modelo puro do resumo do envio ao ranking no overlay de derrota (handoff 7.2 e 7.4): estado + 2 linhas de texto
# (<= 24 caracteres cada). Sem cena, sem rede, sem `await`. `OCULTO` = 2 linhas vazias: servico desligado ou modo/partida
# que a tabela 7.4 nao descreve (modo_nao_envia, sem_pontos, partida_de_debug); nunca `Enviando...` com o servico desligado.

enum Estado { OCULTO, ENVIANDO, ENVIADO, NA_FILA, DESCARTADO, SEM_RECORDE, DIARIO_JA_ENVIADO, PRECISA_CONTA }

const LINHA_MAX: int = 24
const MODO_DIARIO: String = "diario"
const CODIGOS_SEM_CONEXAO: Array[String] = ["OFFLINE", "TIMEOUT", "CANCELLED"]

# Espelham `PoliticaEnvioRanking` (motivos que viram estado proprio ou oculto).
const MOTIVO_SEM_RECORDE: String = "sem_recorde"
const MOTIVO_DIARIO_JA_ENVIADO: String = "diario_ja_enviado_hoje"

const PREFIXO_POSICAO: String = "#"
const SUFIXO_POSICAO: String = " hoje"
const TEXTO_ENVIADO: String = "Enviado!"
const TEXTO_ENVIADO_DIARIO: String = "Diário enviado!"
const TEXTO_RECORDE_ENVIADO: String = "Recorde enviado!"

const TEXTOS: Dictionary = {
	Estado.OCULTO: ["", ""],
	Estado.ENVIANDO: ["Enviando...", "Pode jogar de novo."],
	Estado.ENVIADO: [TEXTO_ENVIADO, TEXTO_RECORDE_ENVIADO],
	Estado.NA_FILA: ["Sem conexão", "Envio ao reconectar."],
	Estado.DESCARTADO: ["Nao enviado", "Pontos salvos so aqui."],
	Estado.SEM_RECORDE: ["Nao foi recorde hoje", "Nada a enviar."],
	Estado.DIARIO_JA_ENVIADO: ["Já enviado hoje", "Próximo envio: amanhã"],
	# Recorde retido por falta de conta: 1 linha; a 2a fica vazia (o botao da acao ocupa o lugar dela)
	Estado.PRECISA_CONTA: ["Entre para ir ao ranking", ""],
}
# Retido por conta: texto da linha 1 e do botao de acao por destino do bloqueio (`ContaErros.destino`)
const TEXTO_PRECISA_CONTA: Dictionary = {
	ContaErros.Destino.CONTA: ["Entre para ir ao ranking", "Entrar ou criar conta"],
	ContaErros.Destino.VERIFICAR_EMAIL: ["Confirme seu e-mail", "Verificar e-mail"],
	ContaErros.Destino.APELIDO: ["Escolha um apelido", "Definir apelido"],
}


# Estado do resumo. `enviar`/`motivo` = decisao de `PoliticaEnvioRanking`; `estado_envio` = `ChumGamesClient.SubmitState`
# ou `NAO_CHEGOU` (nenhum sinal ainda); `codigo_erro` so vale para ERROR.
const NAO_CHEGOU: int = -1


static func estado(ligado: bool, enviar: bool, motivo: String, estado_envio: int, codigo_erro: String) -> int:
	if not ligado:
		return Estado.OCULTO
	if not enviar:
		if motivo == MOTIVO_SEM_RECORDE:
			return Estado.SEM_RECORDE
		if motivo == MOTIVO_DIARIO_JA_ENVIADO:
			return Estado.DIARIO_JA_ENVIADO
		return Estado.OCULTO
	return estado_do_envio(estado_envio, codigo_erro)


# Mapeamento do estado do envio: SENT -> Enviado, QUEUED -> NaFila, DROPPED -> Descartado, ERROR -> NaFila se o codigo
# e sem conexao, senao Descartado; sem sinal ainda -> Enviando.
static func estado_do_envio(estado_envio: int, codigo_erro: String) -> int:
	match estado_envio:
		ChumGamesClient.SubmitState.SENT:
			return Estado.ENVIADO
		ChumGamesClient.SubmitState.QUEUED:
			return Estado.NA_FILA
		ChumGamesClient.SubmitState.DROPPED:
			return Estado.DESCARTADO
		ChumGamesClient.SubmitState.ERROR:
			return Estado.NA_FILA if CODIGOS_SEM_CONEXAO.has(codigo_erro) else Estado.DESCARTADO
	return Estado.ENVIANDO


# [linha 1, rotulo do botao de acao] do estado PRECISA_CONTA para o codigo de bloqueio (codigo sem destino = Conta)
static func texto_precisa_conta(codigo_bloqueio: String) -> Array:
	var destino: int = ContaErros.destino(codigo_bloqueio)
	return TEXTO_PRECISA_CONTA.get(destino, TEXTO_PRECISA_CONTA[ContaErros.Destino.CONTA])


# As 2 linhas do estado. `posicao` > 0 so afeta ENVIADO (linha 1 `#12 hoje`); Diario usa `Diário enviado!` na linha 2.
static func linhas(estado_resumo: int, modo_id: String = "", posicao: int = 0, codigo_bloqueio: String = "") -> Array[String]:
	var base: Array = TEXTOS.get(estado_resumo, TEXTOS[Estado.OCULTO])
	var linha1: String = base[0]
	var linha2: String = base[1]
	if estado_resumo == Estado.PRECISA_CONTA:
		linha1 = texto_precisa_conta(codigo_bloqueio)[0]
	if estado_resumo == Estado.ENVIADO:
		if modo_id == MODO_DIARIO:
			linha2 = TEXTO_ENVIADO_DIARIO
		if posicao > 0:
			var com_posicao := PREFIXO_POSICAO + str(posicao) + SUFIXO_POSICAO
			if com_posicao.length() <= LINHA_MAX:
				linha1 = com_posicao
	var saida: Array[String] = [linha1, linha2]
	return saida
