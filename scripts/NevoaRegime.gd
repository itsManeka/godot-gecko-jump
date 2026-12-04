class_name NevoaRegime
extends RefCounted

# Constantes do regime da nevoa reativa na base (f619, recalibrado na f749): fonte unica dos numeros do jogo. A nuvem
# tem 2 faixas sobrepostas (n = 2); altura fixa em todos os estados (o perigo so muda a opacidade). Velocidade, periodo e
# altura de cada faixa vem do `cena.json` da base (FundoBiomas.base()), nao daqui. Opacidade abaixo = POR FAIXA; a efetiva
# das 2 somadas e 1 - (1 - a)^2 (menu ~0.59, segura ~0.64, perigo ~0.70).

# Altura (px) da nuvem: a mesma no menu, na zona segura e no perigo (= altura das faixas do JSON da base)
const ALTURA_MENU: float = 80.0
const ALTURA_SEGURA: float = 80.0
const ALTURA_PERIGO: float = 80.0
# Altura maxima aceita pela tela (px; tela.yaml, base.altura_max): nenhum regime passa dela
const ALTURA_MAXIMA: float = 96.0
# Opacidade (0..1) de cada faixa em cada regime
const OPACIDADE_MENU: float = 0.36
const OPACIDADE_SEGURA: float = 0.40
const OPACIDADE_PERIGO: float = 0.45
# Distancia da borda inferior (px) onde a aproximacao comeca (limiar seguro) e onde chega ao perigo maximo
const DISTANCIA_SEGURA: float = 176.0
const DISTANCIA_PERIGO: float = 32.0
# Faixas sobrepostas e teto da opacidade efetiva combinada (1 - (1 - a)^n)
const CAMADAS: int = 2
const TETO_OPACIDADE_EFETIVA: float = 0.70
