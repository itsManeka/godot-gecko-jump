@tool
extends EditorExportPlugin

# Plugin Android v2 do login Google (fonte Kotlin em android/plugin-google/). No export Android injeta o AAR do plugin e
# as bibliotecas do Google; em qualquer outra plataforma nao faz nada (o export web nao muda). As regras ficam em
# export_logica.gd (testavel fora do editor); aqui so a ponte com o Godot.

const Logica := preload("res://addons/gecko_google/export_logica.gd")

var _logica: RefCounted = Logica.new()


func _get_name() -> String:
	return "GeckoGoogle"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return _logica.suporta_plataforma(platform.get_os_name())


func _get_android_libraries(platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return _logica.bibliotecas_android(platform.get_os_name())


func _get_android_dependencies(platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
	return _logica.dependencias_android(platform.get_os_name())
