@tool
extends EditorPlugin
## Liga o autoload OPCIONAL `ChumGames` (fachada). O addon funciona sem ele: o
## `ChumGamesClient` pode ser instanciado direto.
##
## Gancho `_enable_plugin`/`_disable_plugin` e nao `_enter_tree`/`_exit_tree`:
## `add_autoload_singleton` grava `autoload/ChumGames` no `project.godot`, e o
## `_enter_tree` roda a cada abertura do editor e no `--headless --import`, o que
## reescreveria o arquivo versionado. `_enable_plugin` roda so quando o usuario liga
## o plugin em Project Settings > Plugins.

const AUTOLOAD_NAME: String = "ChumGames"
const AUTOLOAD_PATH: String = "res://addons/chumgames/ChumGames.gd"


func _enable_plugin() -> void:
	if not ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		add_autoload_singleton(AUTOLOAD_NAME, AUTOLOAD_PATH)


func _disable_plugin() -> void:
	if ProjectSettings.has_setting("autoload/" + AUTOLOAD_NAME):
		remove_autoload_singleton(AUTOLOAD_NAME)
