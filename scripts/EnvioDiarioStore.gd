class_name EnvioDiarioStore
extends RefCounted

# Dia UTC do ultimo envio aceito do Desafio diario ao ranking (T6 da f670). Um unico inteiro em user:// (caminho
# injetavel). Sem cache: cada consulta le o disco, entao o servico (autoload) e a Stage nunca divergem. Gravacao
# atomica tmp+rename. Arquivo ausente, corrompido ou com tipo errado vale "nunca enviado", sem push_error.

const CAMINHO_PADRAO := "user://ranking_envio_diario.cfg"
const SECTION := "envio"
const KEY_DIA := "dia_enviado"
const DIA_SEM_REGISTRO := -1

# Suite do GUT (gut_pre_run.gd): redireciona o caminho padrao para um arquivo de teste.
static var _caminho_isolado: String = ""

var caminho: String


static func caminho_padrao() -> String:
	return _caminho_isolado if _caminho_isolado != "" else CAMINHO_PADRAO


static func isolar_caminho_padrao(caminho_teste: String) -> void:
	_caminho_isolado = caminho_teste


func _init(caminho_injetado: String = "") -> void:
	caminho = caminho_injetado if caminho_injetado != "" else caminho_padrao()


# Dia gravado, ou DIA_SEM_REGISTRO (ausente, corrompido, nao int, negativo).
func dia_enviado() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return DIA_SEM_REGISTRO
	var dia: Variant = cfg.get_value(SECTION, KEY_DIA, DIA_SEM_REGISTRO)
	if typeof(dia) != TYPE_INT or (dia as int) < 0:
		return DIA_SEM_REGISTRO
	return dia


func ja_enviado(dia: int) -> bool:
	return dia >= 0 and dia_enviado() == dia


# Grava o dia do envio aceito. Dia invalido (negativo) nao grava.
func marcar(dia: int) -> void:
	if dia < 0:
		return
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_DIA, dia)
	var tmp := caminho + ".tmp"
	if cfg.save(tmp) != OK:
		return
	if DirAccess.rename_absolute(tmp, caminho) != OK:
		DirAccess.remove_absolute(tmp)
