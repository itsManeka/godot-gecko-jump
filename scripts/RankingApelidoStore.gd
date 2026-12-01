class_name RankingApelidoStore
extends RefCounted

# Cache local do apelido aceito pelo servidor do ranking (f671). Uma unica String em user:// (caminho injetavel).
# Sem cache em memoria: cada leitura vai ao disco. Gravacao atomica tmp+rename. Arquivo ausente, corrompido ou com
# tipo errado vale "sem apelido", sem push_error. Apelido vazio ou so de espacos nao grava e nao apaga.

const CAMINHO_PADRAO := "user://ranking_apelido.cfg"
const SECTION := "apelido"
const KEY_NICKNAME := "nickname"

# Suite do GUT (gut_pre_run.gd): redireciona o caminho padrao para um arquivo de teste.
static var _caminho_isolado: String = ""

var caminho: String


static func caminho_padrao() -> String:
	return _caminho_isolado if _caminho_isolado != "" else CAMINHO_PADRAO


static func isolar_caminho_padrao(caminho_teste: String) -> void:
	_caminho_isolado = caminho_teste


func _init(caminho_injetado: String = "") -> void:
	caminho = caminho_injetado if caminho_injetado != "" else caminho_padrao()


# Apelido gravado, ou "" (ausente, corrompido, nao String).
func ler() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return ""
	var valor: Variant = cfg.get_value(SECTION, KEY_NICKNAME, "")
	if typeof(valor) != TYPE_STRING:
		return ""
	return valor


# Grava o apelido. Vazio ou so de espacos nao grava (o anterior fica). Devolve true se gravou.
func gravar(apelido: String) -> bool:
	if apelido.strip_edges().is_empty():
		return false
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, KEY_NICKNAME, apelido)
	var tmp := caminho + ".tmp"
	if cfg.save(tmp) != OK:
		return false
	if DirAccess.rename_absolute(tmp, caminho) != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


# Apaga o arquivo e o .tmp. Ausente = nada a fazer.
func limpar() -> void:
	for alvo in [caminho, caminho + ".tmp"]:
		if FileAccess.file_exists(alvo):
			DirAccess.remove_absolute(alvo)
