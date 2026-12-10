class_name PaletaF765
extends RefCounted
## Lab f765 (T1): inventario da paleta alvo. Uniao dos RGB de pixels opacos (alfa > 0) das fontes de cor do jogo.
## Fontes: as 4 variantes do gecko (GeckoFrames.da_cor, recolor de GeckoVariantes/PaletaRecolor), plataformas,
## cenarios e particulas. Saida ordenada por valor, independente da ordem de diretorio: rodar 2x = mesmo texto.

const PASTA_PLATAFORMAS := "res://assets/plataformas"
const PASTA_ASSETS := "res://assets"
const PREFIXO_PLATAFORMA_SOLTA := "plataforma-"
const PASTAS_CENARIO := {
	"cenarios": "res://assets/cenarios",
	"particulas": "res://assets/particulas",
}


static func chave(r: int, g: int, b: int) -> int:
	return (r << 16) | (g << 8) | b


## Caminhos de PNG de uma pasta, recursivo, em ordem alfabetica (nao depende da ordem do sistema de arquivos).
static func coletar_pngs(raiz: String) -> PackedStringArray:
	var saida := PackedStringArray()
	var dir := DirAccess.open(raiz)
	if dir == null:
		push_error("PaletaF765: pasta ausente: %s" % raiz)
		return saida
	var arquivos: Array = Array(dir.get_files())
	arquivos.sort()
	for nome: String in arquivos:
		if nome.ends_with(".png"):
			saida.append(raiz.path_join(nome))
	var pastas: Array = Array(dir.get_directories())
	pastas.sort()
	for pasta: String in pastas:
		saida.append_array(coletar_pngs(raiz.path_join(pasta)))
	return saida


## PNG de plataforma solta em assets/ (`plataforma-<cor>.png`, ADR 0016), em ordem alfabetica.
static func coletar_plataformas_soltas() -> PackedStringArray:
	var saida := PackedStringArray()
	var dir := DirAccess.open(PASTA_ASSETS)
	if dir == null:
		push_error("PaletaF765: pasta ausente: %s" % PASTA_ASSETS)
		return saida
	var arquivos: Array = Array(dir.get_files())
	arquivos.sort()
	for nome: String in arquivos:
		if nome.begins_with(PREFIXO_PLATAFORMA_SOLTA) and nome.ends_with(".png"):
			saida.append(PASTA_ASSETS.path_join(nome))
	return saida


## Conjunto (dicionario chave -> true) dos RGB dos pixels opacos de uma imagem.
static func adicionar_opacas(imagem: Image, conjunto: Dictionary) -> void:
	var img := imagem.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var dados := img.get_data()
	var i := 0
	while i < dados.size():
		if dados[i + 3] != 0:
			conjunto[chave(dados[i], dados[i + 1], dados[i + 2])] = true
		i += 4


static func conjunto_de_pngs(caminhos: PackedStringArray) -> Dictionary:
	var conjunto := {}
	for caminho: String in caminhos:
		# caminho absoluto: Image.load_from_file em res:// avisa "nao funciona no export" (o lab roda so no projeto)
		var imagem := Image.load_from_file(ProjectSettings.globalize_path(caminho))
		if imagem == null:
			push_error("PaletaF765: PNG ilegivel: %s" % caminho)
			continue
		adicionar_opacas(imagem, conjunto)
	return conjunto


static func conjunto_de_frames(sf: SpriteFrames) -> Dictionary:
	var conjunto := {}
	for clipe: StringName in sf.get_animation_names():
		for indice in sf.get_frame_count(clipe):
			var textura := sf.get_frame_texture(clipe, indice)
			if textura != null:
				adicionar_opacas(textura.get_image(), conjunto)
	return conjunto


## Conjuntos por origem, na ordem das chaves do dicionario de entrada.
static func extrair_origens() -> Dictionary:
	var origens := {}
	var gecko := {}
	for cor: int in Enums.COLOR.values():
		gecko.merge(conjunto_de_frames(GeckoFrames.da_cor(cor)))
	origens["gecko_4_variantes"] = gecko
	var plataformas := coletar_plataformas_soltas()
	plataformas.append_array(coletar_pngs(PASTA_PLATAFORMAS))
	origens["plataformas"] = conjunto_de_pngs(plataformas)
	for nome: String in PASTAS_CENARIO.keys():
		origens[nome] = conjunto_de_pngs(coletar_pngs(PASTAS_CENARIO[nome]))
	return origens


## Texto do paleta.json: uniao ordenada das cores (`#rrggbb`) e contagem por origem (ordem alfabetica).
static func serializar(origens: Dictionary) -> String:
	var uniao := {}
	var contagem := {}
	var nomes: Array = origens.keys()
	nomes.sort()
	for nome in nomes:
		var conjunto: Dictionary = origens[nome]
		contagem[nome] = conjunto.size()
		uniao.merge(conjunto)
	var chaves: Array = uniao.keys()
	chaves.sort()
	var hexes: Array[String] = []
	for valor in chaves:
		var k := int(valor)
		hexes.append("#%02x%02x%02x" % [(k >> 16) & 255, (k >> 8) & 255, k & 255])
	var saida := {"total": hexes.size(), "contagem_por_origem": contagem, "cores": hexes}
	return JSON.stringify(saida, "  ", true) + "\n"
