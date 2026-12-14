class_name PlatformCrumble
extends PlatformModifier

# Mecanica "plataformas que caem": o pouso inicia a contagem do desmoronamento (a Platform ignora pouso repetido).
# Com Global.sem_derrota (modo de teste/smoke) a mecanica nao age.


# Linha inicial nunca desmorona: e o chao garantido do comeco da partida.
func vale_em_linha_inicial() -> bool:
	return false


# Atraso fixo (s) do desmoronamento; negativo = vale o da dificuldade (`snapshot`). O palco da aula nao tem snapshot (f754 T24).
var atraso_fixo: float = -1.0


func ao_pousar(plataforma: Platform, snapshot: DifficultySnapshot) -> void:
	if Global.sem_derrota:
		return
	plataforma.iniciar_desmoronamento(atraso_fixo if atraso_fixo >= 0.0 else snapshot.get_atraso_desmoronar())
