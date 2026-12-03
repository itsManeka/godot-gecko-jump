class_name FpsColetor
extends Node

## Coletor da medicao de FPS (debug nativo, `--fps=<s>`): a Stage o cria so com o flag e chama `iniciar()` quando a
## partida comeca. Guarda o delta de cada `_process` durante `duracao_s` (relogio de quadros, nao de parede), imprime
## a linha de `FpsMedicao.linha` no stdout e encerra a arvore.

signal concluido(resumo: Dictionary)

var duracao_s: float = FpsMedicao.DURACAO_PADRAO_S
# Descarta os primeiros quadros (carga de cena, 1o desenho) para nao poluir o pior quadro
var quadros_de_aquecimento: int = 10
var encerrar_ao_concluir: bool = true

var _tempos_ms: PackedFloat64Array = PackedFloat64Array()
var _decorrido_s: float = 0.0
var _ativo: bool = false
var _aquecidos: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func iniciar() -> void:
	_ativo = true


func esta_ativo() -> bool:
	return _ativo


func _process(delta: float) -> void:
	if not _ativo:
		return
	if _aquecidos < quadros_de_aquecimento:
		_aquecidos += 1
		return
	_tempos_ms.append(delta * 1000.0)
	_decorrido_s += delta
	if _decorrido_s >= duracao_s:
		_concluir()


func _concluir() -> void:
	_ativo = false
	var resumo: Dictionary = FpsMedicao.agregar(_tempos_ms)
	print(FpsMedicao.linha(resumo))
	concluido.emit(resumo)
	if encerrar_ao_concluir and is_inside_tree():
		get_tree().quit()
