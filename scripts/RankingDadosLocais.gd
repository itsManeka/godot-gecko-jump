class_name RankingDadosLocais
extends RefCounted

# Dados locais do jogo ligados ao ranking online, apagados quando o servidor confirma o apagar (sem cena).
# Lista base: recorde de periodo, "Diario ja enviado" e apelido local (e o .tmp de cada), pelos `caminho_padrao()` dos
# stores (respeita o isolamento do GUT). Nao toca recorde geral, opcoes nem desafio diario (regra de jogo); sessao e
# fila do addon o proprio addon apaga. Ponto de extensao: `acrescentar_caminho` (arquivo extra de outra feature).
# Arquivo ausente nao e erro e nao gera log.

const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")
const EnvioDiarioScript := preload("res://scripts/EnvioDiarioStore.gd")
const ApelidoScript := preload("res://scripts/RankingApelidoStore.gd")

static var _extras: Array[String] = []


# Guarda de caminho: so apaga dentro de `user://`, sem segmento `..` (nem com barra invertida). Vale na entrada da lista
# e no ponto onde o arquivo e removido (`_apagar`), inclusive para quem apaga fora da lista (`RankingService`).
static func caminho_permitido(caminho: String) -> bool:
	if not caminho.begins_with("user://"):
		return false
	var resto := caminho.substr("user://".length()).replace("\\", "/")
	if resto.strip_edges().is_empty():
		return false
	return not resto.split("/").has("..")


# Caminhos extras (alem dos stores base) a apagar no limpar; repetido nao duplica; caminho fora da guarda e ignorado.
static func acrescentar_caminho(caminho: String) -> void:
	if caminho_permitido(caminho) and not _extras.has(caminho):
		_extras.append(caminho)


# Volta a lista ao conjunto base (usado por testes).
static func restaurar_lista() -> void:
	_extras.clear()


static func caminhos() -> Array[String]:
	var lista: Array[String] = [
		RecordePeriodoScript.caminho_padrao(),
		EnvioDiarioScript.caminho_padrao(),
		ApelidoScript.caminho_padrao(),
	]
	lista.append_array(_extras)
	return lista


# Apaga cada arquivo da lista e o .tmp dele. Ausente = nada a fazer.
static func limpar() -> void:
	for caminho in caminhos():
		_apagar(caminho)
		_apagar(caminho + ".tmp")


static func _apagar(caminho: String) -> void:
	if not caminho_permitido(caminho):
		return
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)
