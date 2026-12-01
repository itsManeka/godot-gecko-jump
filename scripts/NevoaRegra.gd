class_name NevoaRegra
extends RefCounted

# Regra pura da nevoa reativa na base (f619 T1): altura (px) e opacidade (0..1) pelo regime, sem cena. Tres regimes
# (numeros em NevoaRegime):
# - menu (partida nao iniciada): discreta, mesmo com o gecko perto da borda;
# - zona segura (y ate H - DISTANCIA_SEGURA): valores seguros;
# - aproximacao (da zona segura ate H - DISTANCIA_PERIGO): p sobe linear de 0 a 1 e interpola segura -> perigo.
# A zona segura e a aproximacao com p = 0, entao uma formula so cobre as duas.


# Fator de perigo 0..1 pelo y do gecko e a altura visivel da tela; y fora da faixa clampa
static func perigo(y: float, altura_tela: float) -> float:
	var limiar_seguro: float = altura_tela - NevoaRegime.DISTANCIA_SEGURA
	var limiar_perigo: float = altura_tela - NevoaRegime.DISTANCIA_PERIGO
	return clampf((y - limiar_seguro) / (limiar_perigo - limiar_seguro), 0.0, 1.0)


static func altura(em_partida: bool, y: float, altura_tela: float) -> float:
	if not em_partida:
		return NevoaRegime.ALTURA_MENU
	return lerpf(NevoaRegime.ALTURA_SEGURA, NevoaRegime.ALTURA_PERIGO, perigo(y, altura_tela))


static func opacidade(em_partida: bool, y: float, altura_tela: float) -> float:
	if not em_partida:
		return NevoaRegime.OPACIDADE_MENU
	return lerpf(NevoaRegime.OPACIDADE_SEGURA, NevoaRegime.OPACIDADE_PERIGO, perigo(y, altura_tela))


# Opacidade efetiva de `camadas` camadas de opacidade `a` sobrepostas: 1 - (1 - a)^n
static func opacidade_efetiva(a: float, camadas: int = NevoaRegime.CAMADAS) -> float:
	return 1.0 - pow(1.0 - a, float(camadas))
