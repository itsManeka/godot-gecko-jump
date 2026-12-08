class_name TutorialFlag
extends RefCounted

# Flag do tutorial (secao `tutorial` do OptionsStore). Store injetado (producao: Global.opcoes).
# - `visto` (chave `visto`): flag da aula (primeira partida). Ausente = nao visto.
# So `bool` true conta como visto; ausente, arquivo corrompido ou outro tipo/valor = nao visto (a aula aparece).
# marcar() tambem liga o espelho em memoria (Global.tutorial_visto_espelho): se a escrita falhar em silencio
# (OptionsStore.save_value), a aula nao reaparece na mesma sessao.

const SECTION := "tutorial"
const KEY := "visto"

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

func _bool_gravado(chave: String) -> bool:
	var value: Variant = _store.load_value(SECTION, chave, false)
	return typeof(value) == TYPE_BOOL and value
