class_name RankingTelaDados
extends RefCounted

# Modelo puro da tela de ranking (handoff 4 e 5): classifica o `ChumGamesClient.Result` de `get_leaderboard` e de
# `get_my_rank` em estado de lista, linhas e posicao do jogador, e formata os textos (pontos com milhar, apelido,
# rotulo do botao de apelido). Sem cena, sem rede, sem `await`: a tela (cena) so aplica o que sai daqui.
# Itens de `data["items"]`: `rank|nickname|score|updatedAt`. `my_rank.data` = `null` (sem posicao) ou
# `{rank, score, nickname, scope, periodKey}`; o `uid` nunca vem na resposta, entao "jogador dentro do top" = o
# `rank` do `my_rank` bate com o `rank` de um item. JSON devolve numero como float: todo numero passa por `int()`.

# Estado da lista (5.2 a 5.6 e a lista em si). `SEM_MUDANCA` = resposta ignorada (cancelamento proprio).
enum Estado { CARREGANDO, OFFLINE, ERRO, VAZIO, ZEN, LISTA }
const SEM_MUDANCA: int = -1

# Onde o jogador esta em relacao a lista.
enum Posicao { SEM_POSICAO, NO_TOP, FORA_DO_TOP }

# Aviso do Diario sobre a lista (5.7 sem posicao, 5.8 ja enviado hoje).
enum AvisoDiario { NENHUM, SEM_POSICAO, JA_ENVIADO }

const MODO_ZEN: String = "zen"
const MODO_DIARIO: String = "diario"
const ESCOPO_DIARIO: String = "daily"
const ROTULO_ESCOPO_DIARIO: String = "Hoje"

const TEXTO_JOGADOR: String = "Jogador"
const TEXTO_VOCE: String = "Você"
const MARCA_VOCE: String = "+"
const PREFIXO_POSICAO: String = "#"
const PREFIXO_PROXIMO_ENVIO: String = "Próximo envio: "
const SEGUNDOS_DIA: int = 86400
const SEGUNDOS_HORA: int = 3600
# Acima disto o proximo envio do rodape sai em horas (`1h40`) em vez de minutos.
const LIMITE_MINUTOS_PROXIMO_ENVIO: int = 99

# Regra 4.1 (corte pelo meio): acima de 11 caracteres vira os 4 primeiros + "..." + os 4 ultimos (total 11). O fim do
# apelido e o que costuma distinguir apelidos parecidos (`Campeao1`/`Campeao2`). Limite conhecido: dois apelidos que
# diferem so no meio (fora dos 4 primeiros e dos 4 ultimos caracteres) saem iguais na linha (limite aceito pelo dono;
# sem nome completo em tela).
const APELIDO_LINHA_MAX: int = 11
const APELIDO_CORTE_INICIO: int = 4
const APELIDO_CORTE_FIM: int = 4
const RETICENCIAS: String = "..."

const CODIGOS_OFFLINE: Array[String] = ["OFFLINE", "TIMEOUT", "NOT_CONFIGURED"]
const CODIGO_CANCELADO: String = "CANCELLED"


# Classifica um `error_code`: OFFLINE/TIMEOUT/NOT_CONFIGURED -> OFFLINE; CANCELLED -> SEM_MUDANCA; demais -> ERRO.
static func classificar_erro(error_code: String) -> int:
	if error_code == CODIGO_CANCELADO:
		return SEM_MUDANCA
	if CODIGOS_OFFLINE.has(error_code):
		return Estado.OFFLINE
	return Estado.ERRO


# Estado da resposta de `get_leaderboard` (sem Zen nem carregando): falha -> `classificar_erro`; sucesso sem
# `data["items"]` Array -> ERRO (nunca VAZIO); `[]` -> VAZIO; senao LISTA.
static func estado_da_resposta(resultado: ChumGamesClient.Result) -> int:
	if resultado == null:
		return Estado.ERRO
	if not resultado.ok:
		return classificar_erro(resultado.error_code)
	var itens: Variant = _itens(resultado)
	if not (itens is Array):
		return Estado.ERRO
	for bruto in itens as Array:
		if _rank_do_item(bruto) >= 1:
			return Estado.LISTA
	return Estado.VAZIO


# Precedencia 5.10: Zen > carregando > offline > erro > vazio > lista (as flags podem vir todas juntas).
static func precedencia(zen: bool, carregando: bool, offline: bool, erro: bool, vazio: bool) -> int:
	if zen:
		return Estado.ZEN
	if carregando:
		return Estado.CARREGANDO
	if offline:
		return Estado.OFFLINE
	if erro:
		return Estado.ERRO
	if vazio:
		return Estado.VAZIO
	return Estado.LISTA


# Estado final da tela: Zen e carregando vencem a resposta; resposta cancelada devolve SEM_MUDANCA.
static func estado_da_tela(zen: bool, carregando: bool, resultado: ChumGamesClient.Result) -> int:
	if zen:
		return Estado.ZEN
	if carregando:
		return Estado.CARREGANDO
	var estado := estado_da_resposta(resultado)
	if estado == SEM_MUDANCA:
		return SEM_MUDANCA
	return precedencia(false, false, estado == Estado.OFFLINE, estado == Estado.ERRO, estado == Estado.VAZIO)


# Rank do jogador (`my_rank.data.rank`), ou 0 quando sem posicao (resultado nulo, falho, `data == null` ou sem rank).
static func rank_do_jogador(meu_rank: ChumGamesClient.Result) -> int:
	if meu_rank == null or not meu_rank.ok or not (meu_rank.data is Dictionary):
		return 0
	var rank := _inteiro((meu_rank.data as Dictionary).get("rank", 0))
	return rank if rank > 0 else 0


# Pontos do jogador em `my_rank.data.score` (0 sem posicao).
static func pontos_do_jogador(meu_rank: ChumGamesClient.Result) -> int:
	if rank_do_jogador(meu_rank) == 0:
		return 0
	return _inteiro((meu_rank.data as Dictionary).get("score", 0))


# Posicao do jogador: sem posicao (5.7), dentro do top (um item tem o mesmo rank) ou fora do top (rodape `#N`).
static func posicao_do_jogador(lista: ChumGamesClient.Result, meu_rank: ChumGamesClient.Result) -> int:
	var rank := rank_do_jogador(meu_rank)
	if rank == 0:
		return Posicao.SEM_POSICAO
	for linha in linhas(lista, meu_rank):
		if (linha as Dictionary)["rank"] == rank:
			return Posicao.NO_TOP
	return Posicao.FORA_DO_TOP


# Linhas da lista (`rank`, `rank_texto`, `apelido`, `pontos`, `voce`); vazio se a resposta nao e uma lista valida.
# Apenas o item cujo `rank` e igual ao do jogador e marcado `voce` (apelido `Voce`).
static func linhas(lista: ChumGamesClient.Result, meu_rank: ChumGamesClient.Result) -> Array[Dictionary]:
	var saida: Array[Dictionary] = []
	if lista == null or not lista.ok:
		return saida
	var itens: Variant = _itens(lista)
	if not (itens is Array):
		return saida
	var meu := rank_do_jogador(meu_rank)
	for bruto in itens as Array:
		var item: Dictionary = bruto if bruto is Dictionary else {}
		var rank := _rank_do_item(bruto)
		if rank < 1:
			continue
		var voce := meu > 0 and rank == meu
		saida.append(
			{
				"rank": rank,
				"rank_texto": texto_posicao(rank),
				"apelido": TEXTO_VOCE if voce else formatar_apelido(str(item.get("nickname", ""))),
					"apelido_completo": apelido_completo(str(item.get("nickname", ""))),
				"pontos": formatar_pontos(_inteiro(item.get("score", 0))),
				"voce": voce,
			}
		)
	return saida


# Linha extra do jogador fora do top (f847 T5.corr1): `{rank, apelido: "#N Você", pontos, voce: true}`; vazio dentro do top e
# sem posicao. O `#N` vai junto do nome porque a coluna da posicao (32 px) nao comporta tres digitos.
static func linha_fora_do_top(lista: ChumGamesClient.Result, meu_rank: ChumGamesClient.Result) -> Dictionary:
	if posicao_do_jogador(lista, meu_rank) != Posicao.FORA_DO_TOP:
		return {}
	var rank := rank_do_jogador(meu_rank)
	return {
		"rank": rank,
		"apelido": texto_posicao(rank) + " " + TEXTO_VOCE,
		"pontos": formatar_pontos(pontos_do_jogador(meu_rank)),
		"voce": true,
	}


# Aviso do Diario: ja enviado hoje = 5.8; senao sem posicao = 5.7; senao nenhum.
static func aviso_diario(ja_enviado_hoje: bool, lista: ChumGamesClient.Result, meu_rank: ChumGamesClient.Result) -> int:
	if ja_enviado_hoje:
		return AvisoDiario.JA_ENVIADO
	if posicao_do_jogador(lista, meu_rank) == Posicao.SEM_POSICAO:
		return AvisoDiario.SEM_POSICAO
	return AvisoDiario.NENHUM


# Escopo efetivo do pedido: o Diario e sempre `daily` (`Hoje`); os demais usam o escopo pedido.
static func escopo_efetivo(modo_id: String, escopo: String) -> String:
	return ESCOPO_DIARIO if modo_id == MODO_DIARIO else escopo


# Instante Unix do proximo 00:00 UTC estritamente depois de `utc_unix` (a meia-noite exata projeta o dia seguinte).
static func proximo_envio_utc(utc_unix: int) -> int:
	return (floori(float(utc_unix) / float(SEGUNDOS_DIA)) + 1) * SEGUNDOS_DIA


# Texto do proximo envio do Diario (5.8): o `proximo_envio_utc` em hora local (`bias_min` = minutos a somar, ex.:
# -180 para Brasilia), formatado `Proximo envio: HH:MM`. Puro: sem relogio.
static func texto_proximo_envio(utc_unix: int, bias_min: int) -> String:
	var local: int = proximo_envio_utc(utc_unix) + bias_min * 60
	var segundos_do_dia: int = posmod(local, SEGUNDOS_DIA)
	var horas: int = floori(segundos_do_dia / float(SEGUNDOS_HORA))
	var minutos: int = floori((segundos_do_dia % SEGUNDOS_HORA) / 60.0)
	return PREFIXO_PROXIMO_ENVIO + "%02d:%02d" % [horas, minutos]


# Tempo ate o proximo envio do Diario (minutos arredondados para cima), no rodape da tela: ate 99 min `Próximo envio: 99 min`;
# acima, em horas `Próximo envio: 1h40` (hora sem zero a esquerda, minutos com 2 digitos) para caber em 344 px com a posicao.
static func texto_proximo_envio_em_min(utc_unix: int) -> String:
	var falta := proximo_envio_utc(utc_unix) - utc_unix
	var minutos: int = ceili(float(falta) / 60.0)
	if minutos <= LIMITE_MINUTOS_PROXIMO_ENVIO:
		return PREFIXO_PROXIMO_ENVIO + "%d min" % minutos
	return PREFIXO_PROXIMO_ENVIO + "%dh%02d" % [minutos / 60, minutos % 60]


# Pontos com `.` de milhar (`1240` -> `1.240`).
static func formatar_pontos(pontos: int) -> String:
	var digitos := str(absi(pontos))
	var saida := ""
	for i in digitos.length():
		if i > 0 and (digitos.length() - i) % 3 == 0:
			saida += "."
		saida += digitos[i]
	return ("-" if pontos < 0 else "") + saida


# Posicao sem milhar (`#137`, `#1000`).
static func texto_posicao(rank: int) -> String:
	return PREFIXO_POSICAO + str(rank)


# Apelido inteiro, so limpo: sem caracteres de controle nem bidi (apelido de terceiro) e sem bordas em branco; vazio ->
# `Jogador`. E o que a linha em foco mostra por completo.
static func apelido_completo(apelido: String) -> String:
	var limpo := _sem_controle(apelido).strip_edges()
	return TEXTO_JOGADOR if limpo.is_empty() else limpo


# Apelido na linha: `apelido_completo`; mais de 11 caracteres (contados depois do filtro) -> 4 primeiros + `...` + 4
# ultimos (corte pelo meio, total 11).
static func formatar_apelido(apelido: String) -> String:
	var limpo := apelido_completo(apelido)
	if limpo.length() > APELIDO_LINHA_MAX:
		return limpo.substr(0, APELIDO_CORTE_INICIO) + RETICENCIAS + limpo.substr(limpo.length() - APELIDO_CORTE_FIM)
	return limpo


# Apelido na linha com corte por pixel (rede de seguranca): aplica `formatar_apelido` e, se o texto medido passar de
# `largura`, corta o apelido limpo pelo meio, encurtando o inicio e o fim (o inicio primeiro, a cada passo o lado maior)
# ate `inicio + "..." + fim` caber (11 `W` = 187 px na Jersey em 27 px, coluna de 140 px). Preserva sempre o fim.
static func formatar_apelido_px(apelido: String, fonte: Font, tamanho: int, largura: float) -> String:
	var base := formatar_apelido(apelido)
	if _largura_texto(base, fonte, tamanho) <= largura:
		return base
	var limpo := apelido_completo(apelido)
	var total := limpo.length()
	if total < 2:
		return base
	var inicio := mini(APELIDO_CORTE_INICIO, floori(float(total) / 2.0))
	var fim := mini(APELIDO_CORTE_FIM, total - inicio)
	var corte := limpo.substr(0, inicio) + RETICENCIAS + limpo.substr(total - fim)
	while _largura_texto(corte, fonte, tamanho) > largura and (inicio > 1 or fim > 1):
		if inicio >= fim and inicio > 1:
			inicio -= 1
		elif fim > 1:
			fim -= 1
		else:
			inicio -= 1
		corte = limpo.substr(0, inicio) + RETICENCIAS + limpo.substr(total - fim)
	return corte


# Remove controles C0 (< 0x20), DEL (0x7F) e marcas bidi (U+202A..202E, U+2066..2069).
static func _sem_controle(texto: String) -> String:
	var saida := ""
	for i in texto.length():
		var codigo := texto.unicode_at(i)
		if codigo < 0x20 or codigo == 0x7F:
			continue
		if (codigo >= 0x202A and codigo <= 0x202E) or (codigo >= 0x2066 and codigo <= 0x2069):
			continue
		saida += texto[i]
	return saida


static func _largura_texto(texto: String, fonte: Font, tamanho: int) -> float:
	return fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tamanho).x


# Rotulo do botao de apelido: mesma regra de `PrivacidadeScreen.definir_apelido` (vazio -> `Definir apelido`;
# acima de 10 caracteres -> 7 + `...`), com as constantes dela.
static func rotulo_botao_apelido(nome: String) -> String:
	var limpo := nome.strip_edges()
	if limpo.is_empty():
		return PrivacidadeScreen.TEXTO_APELIDO_VAZIO
	if limpo.length() > PrivacidadeScreen.APELIDO_MAX:
		limpo = limpo.substr(0, PrivacidadeScreen.APELIDO_CORTE) + RETICENCIAS
	return PrivacidadeScreen.PREFIXO_APELIDO + limpo


static func _itens(resultado: ChumGamesClient.Result) -> Variant:
	if not (resultado.data is Dictionary):
		return null
	return (resultado.data as Dictionary).get("items", null)


# Rank de um item bruto da lista; 0 para item fora do formato. Item valido = rank >= 1 (fonte unica de `linhas` e
# `estado_da_resposta`).
static func _rank_do_item(bruto: Variant) -> int:
	if not (bruto is Dictionary):
		return 0
	return _inteiro((bruto as Dictionary).get("rank", 0))


static func _inteiro(valor: Variant) -> int:
	if valor is int or valor is float:
		return int(valor)
	return 0
