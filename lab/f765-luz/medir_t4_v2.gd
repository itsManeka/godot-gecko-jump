extends SceneTree
## Lab f765 (T4, criterios v2): O1-O3 sobre as capturas em partida e ambiente neutro (out/t4v2/<plat>/<cena>/<nome>.png, gerar
## com `capturar.mjs --raiz=t4v2`). Limites de criterios.json (versao 2). Grava out/t4v2/resultados_v2.json e a mascara de UI
## da estatica nativa (out/mascara-ui.png, base do piso de quantizacao do O3 v2). 1 linha `ROW {json}` por medida.
##   <godot> --headless --path <repo> -s res://lab/f765-luz/medir_t4_v2.gd
## Mascaras: UI/HUD = diff `baseline` x `baseline-semui` (mesmo tick, CanvasLayers de UI escondidas); efeito (tinta/fade, so b/c)
## = diff `baseline-sem` x `baseline`. O1 e O3 excluem UI + efeito; O2 usa a zona morta (> raio de todas as luzes) menos UI.

const RAIZ := "res://lab/f765-luz/out/t4v2"
const CENAS := ["estatica", "tinta", "crossfade", "pocao"]
const PLATS := ["nativo", "web"]
const VARIANTES := ["luz", "A", "B", "B-off"]
const CENAS_COM_MASCARA := ["tinta", "crossfade"]
const PALETA := "res://lab/f765-luz/paleta.json"
const CRITERIOS := "res://lab/f765-luz/criterios.json"
const MASCARA_UI_PNG := "res://lab/f765-luz/out/mascara-ui.png"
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


func _inverter(a: PackedByteArray) -> PackedByteArray:
	var r := a.duplicate()
	for p in r.size():
		r[p] = 1 - r[p]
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
	_linha({"criterios_versao": criterios.get("versao"), "o1": lim_o1, "o2": lim_o2, "o3": lim_o3})
	for plat: String in PLATS:
		for cena: String in CENAS:
			var base := _imagem(plat, cena, "baseline")
			var sem_ui := _imagem(plat, cena, "baseline-semui")
			var luz := _imagem(plat, cena, "luz")
			if base == null or sem_ui == null or luz == null:
				_linha({"plat": plat, "cena": cena, "erro": "sem baseline/baseline-semui/luz"})
				continue
			var ui := _diff_bits(base, sem_ui)
			var efeito := PackedByteArray()
			var sem_fundo := _imagem(plat, cena, "baseline-semfundo")
			if CENAS_COM_MASCARA.has(cena) and sem_fundo != null:
				efeito = _diff_bits(base, sem_fundo)  # onde o fundo (tingido / em fade) aparece: nao muda de estado de jogo, ao contrario de `efeito=0`
			var excluir := _ou(ui, efeito)
			var nao_lit := _ou(excluir, _inverter(_diff_bits(base, luz)))  # exclui o que a luz nao toca: O3 so onde ha luz
			var zona := _zona_bits(plat, cena)
			var zona_sem_ui := _e_nao(zona, ui)
			_linha({"plat": plat, "cena": cena, "ui_px": _soma(ui), "ui_caixa": _caixa(ui), "efeito_px": _soma(efeito) if not efeito.is_empty() else 0,
				"excluido_o1_o3_px": _soma(excluir), "zona_px": _soma(zona), "zona_sem_ui_px": _soma(zona_sem_ui)})
			var m_excluir := _img_de(excluir)
			var m_ui := _img_de(ui)
			var m_zona := _img_de(zona_sem_ui)
			if plat == "nativo" and cena == "estatica":
				_img_de(ui).save_png(ProjectSettings.globalize_path(MASCARA_UI_PNG))
				var piso_ui := OraculoF765.piso_quantizacao(luz, LutF765.carregar_paleta(PALETA), m_ui)
				var piso_tudo := OraculoF765.piso_quantizacao(luz, LutF765.carregar_paleta(PALETA), null)
				_linha({"piso_quantizacao_luz_v2_sem_ui": piso_ui, "dobro": piso_ui * 2.0, "piso_sem_mascara": piso_tudo, "dobro_sem_mascara": piso_tudo * 2.0})
			var o1_base := OraculoF765.avaliar_o1(base, _paleta, m_excluir, lim_o1)
			_linha({"plat": plat, "cena": cena, "var": "baseline", "o1_pct": o1_base.get("o1_pct"), "o1_ok": o1_base["passou"], "opacos": o1_base.get("opacos")})
			for nome: String in VARIANTES:
				var img := _imagem(plat, cena, nome)
				if img == null:
					continue
				var o1 := OraculoF765.avaliar_o1(img, _paleta, m_excluir, lim_o1)
				var o2 := OraculoF765.avaliar_o2(base, img, m_zona, lim_o2)
				var linha := {"plat": plat, "cena": cena, "var": nome, "o1_pct": o1.get("o1_pct"), "o1_ok": o1["passou"], "o1_fora_px": o1.get("fora"), "o1_opacos": o1.get("opacos"),
					"o2_pct": o2.get("o2_pct"), "o2_ok": o2["passou"], "zona_px": o2.get("zona"), "zona_identicos_px": o2.get("identicos")}
				if nome != "luz":
					var o3 := OraculoF765.avaliar_o3(luz, img, m_excluir, lim_o3)
					linha["o3_de"] = o3.get("o3_delta_e")
					linha["o3_ok"] = o3["passou"]
					linha["o3_pixels"] = o3.get("pixels")
					var o3_ui := OraculoF765.avaliar_o3(luz, img, _img_de(efeito) if not efeito.is_empty() else null, lim_o3)
					linha["o3_com_ui_de"] = o3_ui.get("o3_delta_e")
					var o3_lit := OraculoF765.avaliar_o3(luz, img, _img_de(nao_lit), lim_o3)
					linha["o3_so_luz_de"] = o3_lit.get("o3_delta_e")
					linha["o3_so_luz_px"] = o3_lit.get("pixels")
					linha["o3_so_luz_erro"] = o3_lit.get("erro")
					var igual := OraculoF765.avaliar_o2(luz, img, null, lim_o2)
					linha["identico_a_luz_pct"] = igual.get("o2_pct")
				if CENAS_COM_MASCARA.has(cena):
					var o2_sem_efeito := OraculoF765.avaliar_o2(base, img, _img_de(_e_nao(zona_sem_ui, efeito)), lim_o2)
					linha["o2_sem_efeito_pct"] = o2_sem_efeito.get("o2_pct")
				var fora := _fora_bits(img)
				var resto := _e_nao(fora, excluir)
				linha["fora_total_px"] = _soma(fora)
				linha["fora_fora_da_mascara_px"] = _soma(resto)
				linha["fora_fora_da_mascara_caixa"] = _caixa(resto)
				_linha(linha)
		# piso de ruido da captura: mesma variante 2x, sem mascara
		for par: Array in [["luz", "luz-2"], ["B", "B-2"]]:
			var a := _imagem(plat, "estatica", par[0])
			var b := _imagem(plat, "estatica", par[1])
			if a != null and b != null:
				var r := OraculoF765.avaliar_o2(a, b, null, lim_o2)
				_linha({"plat": plat, "cena": "estatica", "ruido": "%s x %s" % par, "identico_pct": r.get("o2_pct")})
	var saida := FileAccess.open(ProjectSettings.globalize_path(RAIZ + "/resultados_v2.json"), FileAccess.WRITE)
	saida.store_string(JSON.stringify(_linhas, "\t"))
	return 0
