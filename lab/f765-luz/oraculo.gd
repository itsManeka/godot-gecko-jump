extends SceneTree
## Lab f765 (T2): linha de comando do oraculo O1-O3. Limites vem de `criterios.json` (imutavel). Sai com 0/1/2.
##   <godot> --headless --path <repo> -s res://lab/f765-luz/oraculo.gd -- o1 --img=<png> [--mascara=<png>] [--paleta=<json>]
##   ... -- o2 --base=<png> --img=<png> [--zona-morta=<png>]
##   ... -- o3 --base=<png> --img=<png> [--mascara=<png>]
##   ... -- piso --img=<png> [--mascara=<png>] [--paleta=<json>]    (piso de quantizacao; base do limite de O3)

const CRITERIOS := "res://lab/f765-luz/criterios.json"
const PALETA := "res://lab/f765-luz/paleta.json"


func _init() -> void:
	quit(_executar())


func _args() -> Dictionary:
	var saida := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var partes := arg.substr(2).split("=", true, 1)
			saida[partes[0]] = partes[1]
		else:
			saida["metrica"] = arg
	return saida


func _imagem(args: Dictionary, chave: String) -> Image:
	if not args.has(chave):
		return null
	return Image.load_from_file(ProjectSettings.globalize_path(String(args[chave])))


func _executar() -> int:
	var args := _args()
	var metrica := String(args.get("metrica", ""))
	var criterios: Dictionary = {}
	var arquivo := FileAccess.open(CRITERIOS, FileAccess.READ)
	if arquivo != null:
		criterios = JSON.parse_string(arquivo.get_as_text())
	var paleta := LutF765.carregar_paleta(String(args.get("paleta", PALETA)))
	var img := _imagem(args, "img")
	if img == null or (criterios.is_empty() and metrica != "piso"):
		print("ORACULO-F765 erro: --img ilegivel ou criterios.json ausente")
		return OraculoF765.CODIGO_ERRO
	var resultado: Dictionary
	match metrica:
		"o1":
			resultado = OraculoF765.avaliar_o1(img, OraculoF765.conjunto_da_paleta(paleta), _imagem(args, "mascara"), float(criterios["O1"]["max_pct_fora_paleta"]))
		"o2":
			var base := _imagem(args, "base")
			if base == null:
				print("ORACULO-F765 erro: --base ilegivel")
				return OraculoF765.CODIGO_ERRO
			resultado = OraculoF765.avaliar_o2(base, img, _imagem(args, "zona-morta"), float(criterios["O2"]["min_pct_identico_zona_morta"]))
		"o3":
			var base3 := _imagem(args, "base")
			if base3 == null:
				print("ORACULO-F765 erro: --base ilegivel")
				return OraculoF765.CODIGO_ERRO
			resultado = OraculoF765.avaliar_o3(base3, img, _imagem(args, "mascara"), float(criterios["O3"]["max_delta_e_oklab_medio"]))
		"piso":
			print("ORACULO-F765 piso_quantizacao=%.6f" % OraculoF765.piso_quantizacao(img, paleta, _imagem(args, "mascara")))
			return OraculoF765.CODIGO_OK
		_:
			print("ORACULO-F765 erro: metrica desconhecida '%s' (o1|o2|o3|piso)" % metrica)
			return OraculoF765.CODIGO_ERRO
	print("ORACULO-F765 %s %s" % [metrica, JSON.stringify(resultado)])
	return int(resultado["codigo"])
