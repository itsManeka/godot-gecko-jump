extends SceneTree
## Lab f765 (pos-T4): diagnostico por cima de medir_t4.gd (mesmas capturas em out/t4/<plat>/<cena>/, + baseline-semui, luz-branco,
## B-branco). Nao e criterio: criterios.json segue o unico limite. Grava out/t4/resultados_diag.json e imprime `ROW {json}`.
##   <godot> --headless --path <repo> -s res://lab/f765-luz/medir_t4_diag.gd
## Mascara de UI = pixels que diferem entre `baseline` e `baseline-semui` (mesmo quadro, CanvasLayers de UI escondidas).
## O1u / O2u = O1 / O2 com a UI excluida (e, em tinta/crossfade, tambem a mascara de efeito no O1).

const RAIZ := "res://lab/f765-luz/out/t4"
const CENAS := ["estatica", "tinta", "crossfade", "pocao"]
const PLATS := ["nativo", "web"]
const VARIANTES := ["luz", "A", "B", "B-off", "luz-branco", "B-branco"]
const CENAS_COM_MASCARA := ["tinta", "crossfade"]
const PALETA := "res://lab/f765-luz/paleta.json"
const CRITERIOS := "res://lab/f765-luz/criterios.json"
const LARGURA := 360
const ALTURA := 640

var _paleta: Dictionary = {}
var _linhas: Array[Dictionary] = []


func _init() -> void:
	quit(_executar())


func _caminho(plat: String, cena: String, nome: String, ext: String) -> String:
	return ProjectSettings.globalize_path("%s/%s/%s/%s.%s" % [RAIZ, plat, cena, nome, ext])


func _imagem(plat: String, cena: String, nome: String) -> Image:
	var caminho := _caminho(plat, cena, nome, "png")
	return Image.load_from_file(caminho) if FileAccess.file_exists(caminho) else null


func _rgba(imagem: Image) -> PackedByteArray:
	var img := imagem.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	return img.get_data()


func _chave(d: PackedByteArray, i: int) -> int:
	return (d[i] << 16) | (d[i + 1] << 8) | d[i + 2]


## Mascara como Image (R = 255 marca), a partir de 1 byte 0/1 por pixel.
func _img_de(bits: PackedByteArray) -> Image:
	var dados := PackedByteArray()
	dados.resize(bits.size())
	for p in bits.size():
		dados[p] = 255 if bits[p] == 1 else 0
	var img := Image.create_from_data(LARGURA, ALTURA, false, Image.FORMAT_L8, dados)
	img.convert(Image.FORMAT_RGBA8)
	return img


func _vazio() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(LARGURA * ALTURA)
	return b


func _diff_bits(a: Image, b: Image) -> PackedByteArray:
	var da := _rgba(a)
	var db := _rgba(b)
	var bits := _vazio()
	for p in LARGURA * ALTURA:
		var i := p * 4
		bits[p] = 1 if (da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2]) else 0
	return bits


## Pixels opacos fora da paleta.
func _fora_bits(img: Image) -> PackedByteArray:
	var d := _rgba(img)
	var bits := _vazio()
	for p in LARGURA * ALTURA:
		var i := p * 4
		bits[p] = 1 if (d[i + 3] > 0 and not _paleta.has(_chave(d, i))) else 0
	return bits


func _zona_bits(plat: String, cena: String) -> PackedByteArray:
	var arq := FileAccess.open(_caminho(plat, cena, "luz", "txt"), FileAccess.READ)
	if arq == null:
		return PackedByteArray()
	var partes := arq.get_line().trim_prefix("luzes=").split(" raio=")
	var raio := float(partes[1]) if partes.size() > 1 else 110.0
	var pontos: Array[Vector2] = []
	for par in partes[0].split(";", false):
		var xy := par.split(",")
		var ponto := Vector2(float(xy[0]), float(xy[1]))
		if not pontos.has(ponto):
			pontos.append(ponto)
	var bits := _vazio()
	for y in ALTURA:
		for x in LARGURA:
			var minimo := INF
			for ponto in pontos:
				minimo = minf(minimo, ponto.distance_to(Vector2(x + 0.5, y + 0.5)))
			bits[y * LARGURA + x] = 1 if minimo > raio else 0
	return bits


func _soma(bits: PackedByteArray) -> int:
	var n := 0
	for v in bits:
		n += v
	return n


func _ou(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	if b.is_empty():
		return a.duplicate()
	var r := a.duplicate()
	for p in r.size():
		if b[p] == 1:
			r[p] = 1
	return r


func _e_nao(a: PackedByteArray, excluir: PackedByteArray) -> PackedByteArray:
	var r := a.duplicate()
	for p in r.size():
		if excluir[p] == 1:
			r[p] = 0
	return r


func _e(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var r := a.duplicate()
	for p in r.size():
		if b[p] == 0:
			r[p] = 0
	return r


func _caixa(bits: PackedByteArray) -> String:
	var x0 := LARGURA
	var y0 := ALTURA
	var x1 := -1
	var y1 := -1
	for p in bits.size():
		if bits[p] == 1:
			x0 = mini(x0, p % LARGURA)
			x1 = maxi(x1, p % LARGURA)
			y0 = mini(y0, p / LARGURA)
			y1 = maxi(y1, p / LARGURA)
	return "x %d-%d y %d-%d" % [x0, x1, y0, y1] if x1 >= 0 else "-"


func _linha(dados: Dictionary) -> void:
	_linhas.append(dados)
	print("ROW " + JSON.stringify(dados))


func _executar() -> int:
	var criterios: Dictionary = JSON.parse_string(FileAccess.open(CRITERIOS, FileAccess.READ).get_as_text())
	_paleta = OraculoF765.conjunto_da_paleta(LutF765.carregar_paleta(PALETA))
	var lim_o1 := float(criterios["O1"]["max_pct_fora_paleta"])
	var lim_o2 := float(criterios["O2"]["min_pct_identico_zona_morta"])
	var lim_o3 := float(criterios["O3"]["max_delta_e_oklab_medio"])
	for plat: String in PLATS:
		for cena: String in CENAS:
			var base := _imagem(plat, cena, "baseline")
			var sem_ui := _imagem(plat, cena, "baseline-semui")
			var luz := _imagem(plat, cena, "luz")
			if base == null or sem_ui == null or luz == null:
				continue
			var ui := _diff_bits(base, sem_ui)
			var efeito := PackedByteArray()
			var sem := _imagem(plat, cena, "baseline-sem")
			if CENAS_COM_MASCARA.has(cena) and sem != null:
				efeito = _diff_bits(sem, base)
			var zona := _zona_bits(plat, cena)
			var zona_sem_ui := _e_nao(zona, ui)
			var fora_base := _fora_bits(base)
			_linha({"plat": plat, "cena": cena, "ui_px": _soma(ui), "ui_caixa": _caixa(ui), "efeito_px": _soma(efeito) if not efeito.is_empty() else 0,
				"zona_px": _soma(zona), "zona_sem_ui_px": _soma(zona_sem_ui),
				"baseline_fora_px": _soma(fora_base), "baseline_fora_em_ui_px": _soma(_e(fora_base, ui)), "baseline_fora_fora_da_ui_px": _soma(_e_nao(fora_base, ui))})
			var excluir_o1 := _ou(ui, efeito)
			var m_o1 := _img_de(excluir_o1)
			var m_zona := _img_de(zona_sem_ui)
			for nome: String in VARIANTES:
				var img := _imagem(plat, cena, nome)
				if img == null:
					continue
				var ref_o3: Image = _imagem(plat, cena, "luz-branco") if nome.ends_with("branco") else luz
				var o1u := OraculoF765.avaliar_o1(img, _paleta, m_o1, lim_o1)
				var o2u := OraculoF765.avaliar_o2(base, img, m_zona, lim_o2)
				var linha := {"plat": plat, "cena": cena, "var": nome, "o1u_pct": o1u.get("o1_pct"), "o1u_ok": o1u["passou"], "o1u_fora_px": o1u.get("fora"),
					"o2u_pct": o2u.get("o2_pct"), "o2u_ok": o2u["passou"]}
				if nome != "luz" and nome != "luz-branco" and ref_o3 != null:
					var o3 := OraculoF765.avaliar_o3(ref_o3, img, null, lim_o3)
					var o3u := OraculoF765.avaliar_o3(ref_o3, img, m_o1, lim_o3)
					linha["o3_de"] = o3.get("o3_delta_e")
					linha["o3u_de"] = o3u.get("o3_delta_e")
				# onde ficam os pixels fora da paleta que sobram depois de excluir a UI (e o efeito)
				var fora := _fora_bits(img)
				var fora_total := _soma(fora)
				var fora_em_ui := _soma(_e(fora, ui))
				var resto := _e_nao(fora, ui)
				linha["fora_total_px"] = fora_total
				linha["fora_em_ui_px"] = fora_em_ui
				linha["fora_fora_da_ui_px"] = _soma(resto)
				linha["fora_fora_da_ui_em_efeito_px"] = _soma(_e(resto, efeito)) if not efeito.is_empty() else 0
				linha["fora_fora_da_ui_caixa"] = _caixa(resto)
				# item 3: na zona morta (sem UI), quanto B muda em relacao a `luz` e se vira cor da paleta
				if nome == "B" or nome == "B-branco":
					var luz_ref: Image = luz if nome == "B" else _imagem(plat, cena, "luz-branco")
					var dl := _rgba(luz_ref)
					var db := _rgba(img)
					var mudou := 0
					var luz_ja_na_paleta := 0
					var b_na_paleta := 0
					var zn := 0
					for p in LARGURA * ALTURA:
						if zona_sem_ui[p] == 0:
							continue
						zn += 1
						var i := p * 4
						if _chave(dl, i) != _chave(db, i):
							mudou += 1
							if _paleta.has(_chave(dl, i)):
								luz_ja_na_paleta += 1
							if _paleta.has(_chave(db, i)):
								b_na_paleta += 1
					linha["zona_vs_luz"] = {"zona_px": zn, "mudou_px": mudou, "luz_ja_na_paleta_px": luz_ja_na_paleta, "b_na_paleta_px": b_na_paleta}
				_linha(linha)
	var saida := FileAccess.open(ProjectSettings.globalize_path(RAIZ + "/resultados_diag.json"), FileAccess.WRITE)
	saida.store_string(JSON.stringify(_linhas, "\t"))
	return 0
