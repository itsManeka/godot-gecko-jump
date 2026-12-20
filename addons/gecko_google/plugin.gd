@tool
extends EditorPlugin

# Registra o EditorExportPlugin do login Google nativo. So existe no editor (e no export por linha de comando):
# o jogo, o GUT e o desktop nunca carregam este script.

const ExportPluginGoogle := preload("res://addons/gecko_google/export_plugin.gd")

var _export_plugin: EditorExportPlugin = null


func _enter_tree() -> void:
	_export_plugin = ExportPluginGoogle.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	if _export_plugin != null:
		remove_export_plugin(_export_plugin)
		_export_plugin = null
