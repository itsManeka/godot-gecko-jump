extends SceneTree
## Lab f765 (T4): roda O1-O3 sobre as capturas de out/t4/<plat>/<cena>/<nome>.png (gerar com capturar.mjs) e imprime 1 linha
## `ROW {json}` por medida + grava out/t4/resultados.json. Limites so de criterios.json (imutavel).
##   <godot> --headless --path <repo> -s res://lab/f765-luz/medir_t4.gd
## Mascara de efeito (tinta/fade): pixels que mudam entre `baseline-sem` (mesma cena, sem o efeito) e `baseline`; sai do O1 e do O3.
## Zona morta (O2): pixels a mais de `raio` de TODAS as luzes (posicao de tela logada pelo lab no quadro da captura).

const RAIZ := "res://lab/f765-luz/out/t4"
const CENAS := ["estatica", "tinta", "crossfade", "pocao"]
const PLATS := ["nativo", "web"]
const VARIANTES := ["luz", "A", "B", "B-off"]
const CENAS_COM_MASCARA := ["tinta", "crossfade"]
const PALETA := "res://lab/f765-luz/paleta.json"
const CRITERIOS := "res://lab/f765-luz/criterios.json"
const LARGURA := 360
const ALTURA := 640

var _criterios: Dictionary = {}
var _paleta: Dictionary = {}
var _linhas: Array[Dictionary] = []


func _init() -> void:
	quit(_executar())


func _caminho(plat: String, cena: String, nome: String, ext: String) -> String:
	return ProjectSettings.globalize_path("%s/%s/%s/%s.%s" % [RAIZ, plat, cena, nome, ext])


func _imagem(plat: String, cena: String, nome: String) -> Image:
	var caminho := _caminho(plat, cena, nome, "png")
	return Image.load_from_file(caminho) if FileAccess.file_exists(caminho) else null


func _dados(imagem: Image) -> PackedByteArray:
	var img := imagem.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	return img.get_data()


## Pixels em que `a` e `b` diferem em RGB (R = 255 na mascara).
func _mascara_diff(a: Image, b: Image) -> Image:
	var da := _dados(a)
	var db := _dados(b)
	var m := Image.create(a.get_width(), a.get_height(), false, Image.FORMAT_RGBA8)
	for p in a.get_width() * a.get_height():
		var i := p * 4
		var difere := da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2]
		m.set_pixel(p % a.get_width(), p / a.get_width(), Color.WHITE if difere else Color.BLACK)
	return m


## DIAGNOSTICO (nao e o O1 do criterios.json): pixels opacos do `baseline` que JA estao fora da paleta (UI, texto, assets nao
## inventariados), unidos a `extra` (mascara de efeito, ou null). Mostra o que a luz/B introduz alem do que o jogo ja tinha fora.
func _mascara_fora_do_baseline(base: Image, extra: Image) -> Image:
	var d := _dados(base)
	var de := _dados(extra) if extra != null else PackedByteArray()
	var m := Image.create(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
	for p in base.get_width() * base.get_height():
		var i := p * 4
		var fora := not _paleta.has((d[i] << 16) | (d[i + 1] << 8) | d[i + 2])
		var marcado := de.size() > 0 and de[i] > OraculoF765.LIMIAR_MASCARA
		m.set_pixel(p % base.get_width(), p / base.get_width(), Color.WHITE if (fora or marcado) else Color.BLACK)
	return m


func _contar(mascara: Image) -> int:
	var n := 0
	var d := _dados(mascara)
	for p in mascara.get_width() * mascara.get_height():
		if d[p * 4] > OraculoF765.LIMIAR_MASCARA:
			n += 1
	return n


func _zona_morta(plat: String, cena: String) -> Image:
	var arq := FileAccess.open(_caminho(plat, cena, "luz", "txt"), FileAccess.READ)
	if arq == null:
		return null
	var corpo := arq.get_line().trim_prefix("luzes=")
	var partes := corpo.split(" raio=")
	var raio := float(partes[1]) if partes.size() > 1 else 110.0
	var pontos: Array[Vector2] = []
	for par in partes[0].split(";", false):
		var xy := par.split(",")
		var ponto := Vector2(float(xy[0]), float(xy[1]))
		if not pontos.has(ponto):
			pontos.append(ponto)
	var m := Image.create(LARGURA, ALTURA, false, Image.FORMAT_RGBA8)
	for y in ALTURA:
		for x in LARGURA:
			var minimo := INF
			for ponto in pontos:
				minimo = minf(minimo, ponto.distance_to(Vector2(x + 0.5, y + 0.5)))
			m.set_pixel(x, y, Color.WHITE if minimo > raio else Color.BLACK)
	return m


func _linha(dados: Dictionary) -> void:
	_linhas.append(dados)
	print("ROW " + JSON.stringify(dados))


func _executar() -> int:
	_criterios = JSON.parse_string(FileAccess.open(CRITERIOS, FileAccess.READ).get_as_text())
	_paleta = OraculoF765.conjunto_da_paleta(LutF765.carregar_paleta(PALETA))
	var lim_o1 := float(_criterios["O1"]["max_pct_fora_paleta"])
	var lim_o2 := float(_criterios["O2"]["min_pct_identico_zona_morta"])
	var lim_o3 := float(_criterios["O3"]["max_delta_e_oklab_medio"])
	for plat: String in PLATS:
		for cena: String in CENAS:
			var base := _imagem(plat, cena, "baseline")
			var luz := _imagem(plat, cena, "luz")
			if base == null or luz == null:
				_linha({"plat": plat, "cena": cena, "erro": "sem baseline/luz"})
				continue
			var mascara: Image = null
			var sem := _imagem(plat, cena, "baseline-sem")
			if CENAS_COM_MASCARA.has(cena) and sem != null:
				mascara = _mascara_diff(sem, base)
				_linha({"plat": plat, "cena": cena, "mascara_efeito_px": _contar(mascara), "tamanho": str(base.get_size())})
			var zona := _zona_morta(plat, cena)
			_linha({"plat": plat, "cena": cena, "zona_morta_px": _contar(zona) if zona != null else -1, "tamanho_luz": str(luz.get_size())})
			var diag := _mascara_fora_do_baseline(base, mascara)
			_linha({"plat": plat, "cena": cena, "diag_excluido_px": _contar(diag)})
			var r_base := OraculoF765.avaliar_o1(base, _paleta, null, lim_o1)
			_linha({"plat": plat, "cena": cena, "var": "baseline", "o1_pct": r_base.get("o1_pct"), "o1_erro": r_base.get("erro")})
			for nome: String in VARIANTES:
				var img := _imagem(plat, cena, nome)
				if img == null:
					continue
				var linha := {"plat": plat, "cena": cena, "var": nome}
				var o1 := OraculoF765.avaliar_o1(img, _paleta, null, lim_o1)
				linha["o1_pct"] = o1.get("o1_pct")
				linha["o1_ok"] = o1["passou"]
				if mascara != null:
					var o1m := OraculoF765.avaliar_o1(img, _paleta, mascara, lim_o1)
					linha["o1_mascara_pct"] = o1m.get("o1_pct")
					linha["o1_mascara_ok"] = o1m["passou"]
				var o1d := OraculoF765.avaliar_o1(img, _paleta, diag, lim_o1)
				linha["o1_diag_pct"] = o1d.get("o1_pct")
				linha["o1_diag_ok"] = o1d["passou"]
				var o2 := OraculoF765.avaliar_o2(base, img, zona, lim_o2)
				linha["o2_pct"] = o2.get("o2_pct")
				linha["o2_ok"] = o2["passou"]
				if nome != "luz":
					var o2_luz := OraculoF765.avaliar_o2(luz, img, zona, lim_o2)
					linha["o2_vs_luz_pct"] = o2_luz.get("o2_pct")
					var o2_luz_tudo := OraculoF765.avaliar_o2(luz, img, null, lim_o2)
					linha["identico_a_luz_pct"] = o2_luz_tudo.get("o2_pct")
					var o3 := OraculoF765.avaliar_o3(luz, img, mascara, lim_o3)
					linha["o3_de"] = o3.get("o3_delta_e")
					linha["o3_ok"] = o3["passou"]
					var o3d := OraculoF765.avaliar_o3(luz, img, diag, lim_o3)
					linha["o3_diag_de"] = o3d.get("o3_delta_e")
					linha["o3_diag_px"] = o3d.get("pixels")
				linha["erro"] = str(o1.get("erro", "")) + str(o2.get("erro", ""))
				_linha(linha)
		# piso de ruido da captura: mesma variante 2x em cada cena, sem mascara
		for cena_ruido: String in CENAS:
			for par: Array in [["luz", "luz-2"], ["B", "B-2"]]:
				var a := _imagem(plat, cena_ruido, par[0])
				var b := _imagem(plat, cena_ruido, par[1])
				if a != null and b != null:
					var r := OraculoF765.avaliar_o2(a, b, null, lim_o2)
					_linha({"plat": plat, "cena": cena_ruido, "ruido": "%s x %s" % par, "identico_pct": r.get("o2_pct")})
	var saida := FileAccess.open(ProjectSettings.globalize_path(RAIZ + "/resultados.json"), FileAccess.WRITE)
	saida.store_string(JSON.stringify(_linhas, "\t"))
	return 0
