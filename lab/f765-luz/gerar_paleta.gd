extends SceneTree
## Gera lab/f765-luz/paleta.json (T1). Rodar: <godot> --headless --path <repo> -s res://lab/f765-luz/gerar_paleta.gd

const SAIDA := "res://lab/f765-luz/paleta.json"


func _init() -> void:
	var texto := PaletaF765.serializar(PaletaF765.extrair_origens())
	var arquivo := FileAccess.open(SAIDA, FileAccess.WRITE)
	if arquivo == null:
		push_error("gerar_paleta: nao abriu %s para escrita" % SAIDA)
		quit(1)
		return
	arquivo.store_string(texto)
	arquivo.close()
	print("gerar_paleta: %s gravado" % SAIDA)
	quit(0)
