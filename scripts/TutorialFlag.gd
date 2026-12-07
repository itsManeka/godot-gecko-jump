class_name TutorialFlag
extends RefCounted

# Flags do tutorial (secao `tutorial` do OptionsStore). Store injetado (producao: Global.opcoes).
# - `visto` (chave `visto`): flag da aula (primeira partida). Ausente = nao visto.
# - `dica_<mecanica>`: uma flag por mecanica (D1 do f753). `tutorial/visto` nao e reescrito (D2): quem tem so `visto`
#   pula a aula e ainda recebe cada dica no 1o encontro.
# So `bool` true conta como visto; ausente, arquivo corrompido ou outro tipo/valor = nao visto (o card aparece).
# marcar() tambem liga o espelho em memoria (Global.tutorial_visto_espelho): se a escrita falhar em silencio
# (OptionsStore.save_value), o card nao reaparece na mesma sessao. marcar_mecanica() faz o mesmo por mecanica.

const SECTION := "tutorial"
const KEY := "visto"
const PREFIXO_MECANICA := "dica_"

# Espelho por mecanica, por sessao (chave = id da mecanica). Estatico: vale para qualquer TutorialFlag do processo.
static var _espelho_mecanicas: Dictionary = {}

var _store: OptionsStore

func _init(store: OptionsStore) -> void:
	_store = store

func visto() -> bool:
	if Global.tutorial_visto_espelho:
		return true
	return _bool_gravado(KEY)

func marcar() -> void:
	Global.tutorial_visto_espelho = true
	_store.save_value(SECTION, KEY, true)

func visto_mecanica(mecanica: String) -> bool:
	if _espelho_mecanicas.has(mecanica):
		return true
	return _bool_gravado(PREFIXO_MECANICA + mecanica)

func marcar_mecanica(mecanica: String) -> void:
	_espelho_mecanicas[mecanica] = true
	_store.save_value(SECTION, PREFIXO_MECANICA + mecanica, true)

# Zera o espelho por mecanica (inicio de sessao; uso de teste).
static func limpar_espelho_mecanicas() -> void:
	_espelho_mecanicas.clear()

func _bool_gravado(chave: String) -> bool:
	var value: Variant = _store.load_value(SECTION, chave, false)
	return typeof(value) == TYPE_BOOL and value
