class_name SfxRegras
extends RefCounted

# Regras puras dos cues de SFX (sem cena, sem audio): a Stage so pergunta, quem decide e aqui.

# land_point (f562 T3): toca quando o pouso pontua de verdade. `points_antes` e o placar ANTES do incremento: -1 e o
# pouso inicial na plataforma de partida (-1 -> 0, nao conta, sem som); 0 -> 1, 1 -> 2... pontuam. Depois da derrota
# (STATE_LOST) o ponto tardio nao toca.
static func pontua_som(points_antes: int, state: String) -> bool:
	return points_antes >= 0 and state != GameState.STATE_LOST


# Cooldown do land_point (f562 T3): livre quando passaram >= cooldown_ms desde o ultimo play (40 ms exatos tocam).
static func cooldown_livre(agora_ms: int, ultimo_ms: int, cooldown_ms: int) -> bool:
	return agora_ms - ultimo_ms >= cooldown_ms
