class_name RecordePeriodoStore
extends RefCounted

# Melhores de periodo do ranking (T3 da f670): por modo, o melhor do dia UTC e o melhor da semana ISO.
# Guarda {chave_dia, melhor_dia, chave_semana, melhor_semana} por modo em user:// (caminho injetavel).
# Periodo novo (chave diferente da guardada) zera so o melhor daquele periodo; o outro segue.
# Gravacao atomica tmp+rename. Arquivo ausente, corrompido ou com tipo errado vale vazio, sem push_error.
# O recorde geral continua no BestScoreStore (nao duplicar aqui).

const CAMINHO_PADRAO := "user://recorde_periodo.cfg"
const CHAVE_DIA := "chave_dia"
const MELHOR_DIA := "melhor_dia"
const CHAVE_SEMANA := "chave_semana"
const MELHOR_SEMANA := "melhor_semana"

# Suite do GUT (gut_pre_run.gd): redireciona o caminho padrao para um arquivo de teste.
static var _caminho_isolado: String = ""

var caminho: String
var _modos: Dictionary


static func caminho_padrao() -> String:
	return _caminho_isolado if _caminho_isolado != "" else CAMINHO_PADRAO


static func isolar_caminho_padrao(caminho_teste: String) -> void:
	_caminho_isolado = caminho_teste


func _init(caminho_injetado: String = "") -> void:
	caminho = caminho_injetado if caminho_injetado != "" else caminho_padrao()
	_modos = _ler_modos()


# Melhor do dia do modo; 0 quando a chave do dia guardada difere (periodo novo) ou nao ha chave.
func melhor_do_dia(modo_id: String, chave_dia: String) -> int:
	var registro := _registro(modo_id)
	if chave_dia == "" or String(registro[CHAVE_DIA]) != chave_dia:
		return 0
	return int(registro[MELHOR_DIA])


# Melhor da semana do modo; 0 quando a chave da semana guardada difere (periodo novo) ou nao ha chave.
func melhor_da_semana(modo_id: String, chave_semana: String) -> int:
	var registro := _registro(modo_id)
	if chave_semana == "" or String(registro[CHAVE_SEMANA]) != chave_semana:
		return 0
	return int(registro[MELHOR_SEMANA])


# Sobe o melhor do dia e o da semana so se pontos for maior no mesmo periodo (empate e menor mantem).
# Periodo novo zera o melhor daquele periodo antes de comparar. Chave vazia (relogio invalido) nao grava.
func registrar(modo_id: String, chave_dia: String, chave_semana: String, pontos: int) -> void:
	if modo_id == "" or chave_dia == "" or chave_semana == "":
		return
	var registro := _registro(modo_id)
	if String(registro[CHAVE_DIA]) != chave_dia:
		registro[CHAVE_DIA] = chave_dia
		registro[MELHOR_DIA] = 0
	if String(registro[CHAVE_SEMANA]) != chave_semana:
		registro[CHAVE_SEMANA] = chave_semana
		registro[MELHOR_SEMANA] = 0
	registro[MELHOR_DIA] = maxi(int(registro[MELHOR_DIA]), pontos)
	registro[MELHOR_SEMANA] = maxi(int(registro[MELHOR_SEMANA]), pontos)
	_modos[modo_id] = registro
	_gravar()


# Descarta o cache de memoria e apaga o arquivo (e o .tmp): o proximo registrar grava so a partida nova.
func limpar() -> void:
	_modos = {}
	for alvo in [caminho, caminho + ".tmp"]:
		if FileAccess.file_exists(alvo):
			DirAccess.remove_absolute(alvo)


func _registro(modo_id: String) -> Dictionary:
	if _modos.has(modo_id):
		return (_modos[modo_id] as Dictionary).duplicate()
	return _vazio()


func _vazio() -> Dictionary:
	return {CHAVE_DIA: "", MELHOR_DIA: 0, CHAVE_SEMANA: "", MELHOR_SEMANA: 0}


# Le todas as secoes (uma por modo). Secao com campo ausente ou de tipo errado e descartada.
func _ler_modos() -> Dictionary:
	var lidos := {}
	var cfg := ConfigFile.new()
	if cfg.load(caminho) != OK:
		return lidos
	for secao in cfg.get_sections():
		var registro := _ler_registro(cfg, secao)
		if not registro.is_empty():
			lidos[secao] = registro
	return lidos


# Defaults tipados (nunca NIL: default NIL faz o motor logar erro quando a chave falta): chave ausente cai no
# sentinela -1, que nao e String, e a secao inteira e descartada.
func _ler_registro(cfg: ConfigFile, secao: String) -> Dictionary:
	var chave_dia: Variant = cfg.get_value(secao, CHAVE_DIA, -1)
	var melhor_dia: Variant = cfg.get_value(secao, MELHOR_DIA, -1)
	var chave_semana: Variant = cfg.get_value(secao, CHAVE_SEMANA, -1)
	var melhor_semana: Variant = cfg.get_value(secao, MELHOR_SEMANA, -1)
	if typeof(chave_dia) != TYPE_STRING or typeof(chave_semana) != TYPE_STRING:
		return {}
	if typeof(melhor_dia) != TYPE_INT or typeof(melhor_semana) != TYPE_INT:
		return {}
	if (melhor_dia as int) < 0 or (melhor_semana as int) < 0:
		return {}
	return {
		CHAVE_DIA: chave_dia,
		MELHOR_DIA: melhor_dia,
		CHAVE_SEMANA: chave_semana,
		MELHOR_SEMANA: melhor_semana,
	}


# Grava de forma atomica (tmp + rename, sem await). Falha de escrita ou de rename e ignorada.
func _gravar() -> void:
	var cfg := ConfigFile.new()
	for modo_id in _modos:
		var registro: Dictionary = _modos[modo_id]
		var secao := String(modo_id)
		cfg.set_value(secao, CHAVE_DIA, String(registro[CHAVE_DIA]))
		cfg.set_value(secao, MELHOR_DIA, int(registro[MELHOR_DIA]))
		cfg.set_value(secao, CHAVE_SEMANA, String(registro[CHAVE_SEMANA]))
		cfg.set_value(secao, MELHOR_SEMANA, int(registro[MELHOR_SEMANA]))
	var tmp := caminho + ".tmp"
	if cfg.save(tmp) != OK:
		return
	if DirAccess.rename_absolute(tmp, caminho) != OK:
		DirAccess.remove_absolute(tmp)
