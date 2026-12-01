class_name NevoaRegime
extends RefCounted

# Constantes do regime da nevoa reativa na base (f619): fonte unica dos numeros. Valores finais (T6) = os da ref aprovada
# pelo dono por imagem (arte/aprovacao.md). Regime do G1: 1 camada (n = 1), altura fixa em todos os estados (o perigo so
# muda a opacidade).

# Altura (px) da nevoa: a mesma no menu, na zona segura e no perigo (= altura do assets/nevoa.png)
const ALTURA_MENU: float = 24.0
const ALTURA_SEGURA: float = 24.0
const ALTURA_PERIGO: float = 24.0
# Altura maxima aprovada (px): nenhum regime passa dela
const ALTURA_MAXIMA: float = 24.0
# Opacidade (0..1) de cada regime
const OPACIDADE_MENU: float = 0.35
const OPACIDADE_SEGURA: float = 0.45
const OPACIDADE_PERIGO: float = 0.70
# Distancia da borda inferior (px) onde a aproximacao comeca (limiar seguro) e onde chega ao perigo maximo
const DISTANCIA_SEGURA: float = 176.0
const DISTANCIA_PERIGO: float = 32.0
# Camadas sobrepostas e teto da opacidade efetiva combinada (1 - (1 - a)^n)
const CAMADAS: int = 1
const TETO_OPACIDADE_EFETIVA: float = 0.70
# Deslize horizontal lento e constante (px/s), so em partida iniciada (parado no menu); sem fator por perigo
const VELOCIDADE_DESLIZE: float = 12.0
