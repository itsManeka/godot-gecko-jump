class_name PowerUpEfeitoVisual
extends RefCounted

# f774 T1: estado visual derivado do power-up temporizado ativo. So logica: sem cena, sem I/O, sem RNG.
# Le o PowerUpState por cor_livre() (pocao = Camaleao), fator_scroll() (relogio = Desacelera) e restante();
# nunca pelo nome do power-up. O ciclo de cor da pocao e so visual: nao toca Player.color nem Global.cor_gecko.

# Periodo de cada cor do ciclo da pocao (D3, 0,15 s).
const PERIODO_CICLO_S: float = 0.15
# Aviso de fim (D4): nos ultimos segundos o ciclo para na cor real do gecko.
const AVISO_FIM_S: float = 1.0
# Folga para o acumulado de floats cair na fronteira exata do periodo (0,15 s x N).
const FOLGA_PERIODO: float = 0.000001

var _estado: PowerUpState
var _acumulado: float = 0.0


func _init(estado: PowerUpState) -> void:
	_estado = estado


# Verdadeiro com temporizado de cor livre ativo (Camaleao).
func pocao_ativa() -> bool:
	return _estado.cor_livre()


# Verdadeiro com temporizado de fator de scroll menor que 1 ativo (Desacelera).
func relogio_ativo() -> bool:
	return _estado.ativo() != null and _estado.fator_scroll() < 1.0


# Cor (Enums.COLOR) do ciclo visual da pocao no instante atual do acumulado.
func cor_do_ciclo() -> int:
	var cores: Array = Enums.COLOR.values()
	var periodos: int = int(floor(_acumulado / PERIODO_CICLO_S + FOLGA_PERIODO))
	return int(cores[periodos % cores.size()])


# Verdadeiro quando o ciclo deve parar na cor real do gecko (pocao no aviso de fim, D4).
func ciclo_parado_na_cor_real() -> bool:
	return pocao_ativa() and _estado.restante() <= AVISO_FIM_S


# Acumula o tempo do ciclo. Com o efeito desligado zera o acumulado, para religar comecar na 1a cor.
func avancar(delta: float) -> void:
	if not pocao_ativa():
		_acumulado = 0.0
		return
	_acumulado += delta
