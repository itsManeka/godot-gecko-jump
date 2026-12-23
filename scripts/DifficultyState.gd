# Estado de dificuldade de UMA partida (ver DifficultyCurve). RefCounted, sem autoload e sem estatico:
# nova instancia = zerada. O dono chama tick(delta) a cada _physics_process e set_pontos() a cada ponto.
# Tempo so acumula com Global.is_iniciado() (menu e antes do primeiro toque nao contam).
class_name DifficultyState
extends RefCounted

## Emitido 1x por subida de estagio (salto de varios estagios = 1x com o final). Nunca para o estagio 0, em queda
## nem fora de partida. A linha de base nasce no estagio vigente do 1o tick/set_pontos (inclui progresso_inicial).
signal estagio_mudou(novo: int)

## Progresso inicial de debug (0..1, saturado): entra como offset no canal do tempo
## (segundos efetivos = _segundos + progresso_inicial * segundos_plato); o tempo segue subindo com a partida.
var progresso_inicial: float = 0.0:
	set(valor):
		progresso_inicial = clampf(valor, 0.0, 1.0)

var _curva: DifficultyCurve
var _pontos: float = 0.0
var _segundos: float = 0.0
var _ultimo_estagio: int = -1


func _init(curva: DifficultyCurve = null) -> void:
	_curva = curva if curva != null else DifficultyCurve.new()


## Acumula tempo de partida. Delta negativo nao reduz o tempo; fora da partida (Global.is_iniciado() == false) nao conta.
func tick(delta: float) -> void:
	if Global.is_iniciado():
		_segundos += maxf(delta, 0.0)
	_observar_estagio()


## Pontos atuais da partida. Negativos (Stage inicia em -1) contam como 0.
func set_pontos(pontos: int) -> void:
	_pontos = maxf(float(pontos), 0.0)
	_observar_estagio()


## Foto imutavel dos parametros vigentes para os pontos e o tempo acumulados.
func snapshot() -> DifficultySnapshot:
	return _curva.avaliar(_pontos, _segundos_efetivos())


## Indice do estagio da curva para os pontos e o tempo vigentes (inclui o progresso inicial).
func estagio() -> int:
	return _curva.indice_estagio(_curva.progresso(_pontos, _segundos_efetivos()))


## Bioma do estagio vigente.
func bioma() -> int:
	return bioma_do_estagio(estagio())


## Bioma de um estagio da curva desta partida.
func bioma_do_estagio(indice: int) -> int:
	return _curva.bioma_do_estagio(indice)


## Compara o estagio vigente com o ultimo observado; a base sempre acompanha (subida fora de partida nao fica pendente).
func _observar_estagio() -> void:
	var atual := estagio()
	var anterior := _ultimo_estagio
	_ultimo_estagio = atual
	if anterior < 0:
		return
	if atual > anterior and atual > 0 and Global.is_iniciado():
		estagio_mudou.emit(atual)


func _segundos_efetivos() -> float:
	return _segundos + progresso_inicial * _curva.segundos_plato
