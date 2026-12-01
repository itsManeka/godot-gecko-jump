class_name RankingDadosLocais
extends RefCounted

# Dados locais do jogo ligados ao ranking online, apagados quando o servidor confirma o apagar (sem cena).
# Lista: recorde de periodo e "Diario ja enviado" (e o .tmp de cada), pelos caminho_padrao() dos stores (respeita
# o isolamento do GUT). Nao toca recorde geral, opcoes nem desafio diario (regra de jogo); sessao e fila do addon
# o proprio addon apaga. Ponto de extensao: `acrescentar_caminho` (ex.: arquivo do apelido local).
# Arquivo ausente nao e erro e nao gera log.

const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")
const EnvioDiarioScript := preload("res://scripts/EnvioDiarioStore.gd")

static var _extras: Array[String] = []


# Caminhos extras (alem dos stores base) a apagar no limpar; repetido nao duplica.
static func acrescentar_caminho(caminho: String) -> void:
	if caminho != "" and not _extras.has(caminho):
		_extras.append(caminho)


# Volta a lista ao conjunto base (usado por testes).
static func restaurar_lista() -> void:
	_extras.clear()


static func caminhos() -> Array[String]:
	var lista: Array[String] = [
		RecordePeriodoScript.caminho_padrao(),
		EnvioDiarioScript.caminho_padrao(),
	]
	lista.append_array(_extras)
	return lista


# Apaga cada arquivo da lista e o .tmp dele. Ausente = nada a fazer.
static func limpar() -> void:
	for caminho in caminhos():
		_apagar(caminho)
		_apagar(caminho + ".tmp")


static func _apagar(caminho: String) -> void:
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)
