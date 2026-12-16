class_name ContaAcoes
extends RefCounted

# Predicados puros de visibilidade das acoes de conta (sem cena, sem rede). Entrada: o ranking ligado, a conta real
# (`is_real_account` do addon) e o e-mail verificado. Ranking desligado = nenhuma acao de conta em lugar nenhum.


# Dicionario de `RankingService.conta()` ({} com o ranking desligado ou sem addon) -> conta real
static func conta_real(dados: Variant) -> bool:
	return dados is Dictionary and bool((dados as Dictionary).get("is_real_account", false))


# Dicionario de `RankingService.conta()` -> e-mail verificado (ausente = nao verificado)
static func email_verificado(dados: Variant) -> bool:
	return dados is Dictionary and bool((dados as Dictionary).get("email_verified", false))


# Entrada de conta no menu (linha Conta da Privacidade): so com o ranking ligado
static func linha_conta_visivel(ligado: bool) -> bool:
	return ligado


# Entrar/Criar conta (derrota, convite do ranking): ranking ligado E conta ainda nao real
static func entrar_visivel(ligado: bool, real: bool) -> bool:
	return ligado and not real


# Sair: so com conta real
static func sair_visivel(ligado: bool, real: bool) -> bool:
	return ligado and real


# Reenviar verificacao: conta real com o e-mail ainda nao verificado (o mesmo predicado do `403 EMAIL_NOT_VERIFIED`)
static func reenviar_verificacao_visivel(ligado: bool, real: bool, verificado: bool) -> bool:
	return ligado and real and not verificado
