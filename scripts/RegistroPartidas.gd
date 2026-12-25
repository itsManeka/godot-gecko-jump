class_name RegistroPartidas
extends RefCounted

# Registro local das partidas encerradas: array JSON em user:// (caminho injetavel), com teto e descarte do mais antigo,
# e 1 linha de log com prefixo fixo por registro (logcat). Nada vai para a rede. Gravacao atomica tmp+rename.
# Arquivo ausente, corrompido ou com tipo errado vale vazio, sem erro.

const CAMINHO_PADRAO := "user://registro_partidas.json"
const LIMITE := 100
const PREFIXO_LOG := "GECKO_PARTIDA "

const MOTIVO_QUEDA := "queda"
const MOTIVO_REGRA := "regra"
const MOTIVO_SAIR := "sair"
const MOTIVO_REINICIAR := "reiniciar"

# Suite do GUT (gut_pre_run.gd): redireciona o caminho padrao para um arquivo de teste.
static var _caminho_isolado: String = ""

var caminho: String
# Callable(linha: String) que recebe a linha de log; padrao = saida do Godot (logcat no Android)
var emissor: Callable = func(linha: String) -> void: print(linha)


static func caminho_padrao() -> String:
	return _caminho_isolado if _caminho_isolado != "" else CAMINHO_PADRAO


static func isolar_caminho_padrao(caminho_teste: String) -> void:
	_caminho_isolado = caminho_teste


func _init(caminho_injetado: String = "") -> void:
	caminho = caminho_injetado if caminho_injetado != "" else caminho_padrao()


# Registros gravados, do mais antigo ao mais novo.
func ler() -> Array:
	if not FileAccess.file_exists(caminho):
		return []
	var bytes := FileAccess.get_file_as_bytes(caminho)
	# So o que este store grava (ASCII) e decodificado: byte fora disso e lixo, e a decodificacao UTF-8 logaria erro.
	# Sem laco em GDScript (arquivo cheio no quadro da derrota): byte acima de 127 nao sobrevive a ida e volta
	if bytes.has(0):
		return []
	var texto := bytes.get_string_from_ascii()
	if texto.to_utf8_buffer() != bytes:
		return []
	# JSON.new().parse devolve o erro em silencio (JSON.parse_string loga ERROR)
	var json := JSON.new()
	if json.parse(texto) != OK:
		return []
	if not json.data is Array:
		return []
	return (json.data as Array).filter(func(item: Variant) -> bool: return item is Dictionary)


# Acrescenta a partida (descartando as mais antigas alem do teto) e emite a linha de log.
func registrar(registro: Dictionary) -> void:
	var registros := ler()
	registros.append(registro)
	if registros.size() > LIMITE:
		registros = registros.slice(registros.size() - LIMITE)
	_gravar(registros)
	emissor.call(PREFIXO_LOG + JSON.stringify(registro))


# Escapa como \uXXXX o que nao for ASCII (so ocorre dentro de string JSON): `ler` recusa byte fora do ASCII
func _so_ascii(texto: String) -> String:
	if texto.to_utf8_buffer().size() == texto.length():
		return texto
	var partes := PackedStringArray()
	for i in range(texto.length()):
		var codigo := texto.unicode_at(i)
		if codigo < 128:
			partes.append(texto[i])
		elif codigo <= 0xFFFF:
			partes.append("\\u%04x" % codigo)
		else:
			var resto := codigo - 0x10000
			partes.append("\\u%04x\\u%04x" % [0xD800 + (resto >> 10), 0xDC00 + (resto & 0x3FF)])
	return "".join(partes)


# Falha de escrita ou de rename e ignorada: a linha de log ainda sai.
func _gravar(registros: Array) -> void:
	var tmp := caminho + ".tmp"
	var arquivo := FileAccess.open(tmp, FileAccess.WRITE)
	if arquivo == null:
		return
	arquivo.store_string(_so_ascii(JSON.stringify(registros)))
	arquivo.close()
	if DirAccess.rename_absolute(tmp, caminho) != OK:
		DirAccess.remove_absolute(tmp)
