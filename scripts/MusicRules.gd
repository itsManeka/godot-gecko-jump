# Logica pura da musica (sem cena, sem AudioServer). Selecao da variacao por estagio e atenuacao por pausa/foco.
# Constantes e funcoes estaticas: o MusicManager (T3/T5) chama, o teste GUT cobre sem arvore de cena.
class_name MusicRules
extends RefCounted

# Quantidade de variacoes de musica (e0..e3); o indice do clipe vai de 0 a ULTIMO_CLIPE.
const ULTIMO_CLIPE := 3
# Atenuacao do bus de musica enquanto pausado (ADR 0008 Opcao A), em dB, so no volume_db do player.
const ATENUACAO_PAUSA_DB: float = -12.0
# Nivel cheio (sem pausa e com foco).
const VOLUME_CHEIO_DB: float = 0.0
# Silencio efetivo sem foco do app (abaixo de -80 dB o AudioStreamPlayer nao e audivel).
const SILENCIO_DB: float = -80.0
# Tween do fade ao pausar/retomar (roda com a arvore pausada, ver MusicManager).
const DURACAO_FADE_PAUSA: float = 0.15
# Troca de faixa entre estagios: crossfade de 0,25 a 0,50 s no backend Interactive (direcao 6.3).
const DURACAO_CROSSFADE: float = 0.35


# Estagio da dificuldade -> indice do clipe. Abaixo de 0 vale 0; acima de ULTIMO_CLIPE (pos-e3) mantem e3.
static func clip_para_estagio(estagio: int) -> int:
	return clampi(estagio, 0, ULTIMO_CLIPE)


# Volume alvo do player de musica. Sem foco do app = silencio, pausado ou nao; pausado = -12 dB; senao 0 dB.
static func db_alvo(pausado: bool, sem_foco: bool) -> float:
	if sem_foco:
		return SILENCIO_DB
	if pausado:
		return ATENUACAO_PAUSA_DB
	return VOLUME_CHEIO_DB
