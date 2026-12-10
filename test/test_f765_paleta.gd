extends GutTest

# Lab f765 T1: extracao da paleta (`PaletaF765`). Os PNGs sinteticos sao gravados em user:// no proprio teste.
const PASTA := "user://f765_paleta_teste"
# Tons de corpo copiados de `jogo.variantes` do `tela.yaml` da esteira (linhas 34-38), escritos a mao aqui.
const CORPO := [
	"#4aae5f", "#7fdb5a", "#b2ee62",
	"#f5be3c", "#fce65e", "#fffa92",
	"#2d3c9f", "#166bd4", "#2a88ce",
	"#cd294c", "#ff443e", "#ff7a62",
]


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(PASTA)


func after_each() -> void:
	for nome in DirAccess.get_files_at(PASTA):
		DirAccess.remove_absolute(PASTA.path_join(nome))


func _png(nome: String, pixels: Array) -> String:
	var imagem := Image.create(pixels.size(), 1, false, Image.FORMAT_RGBA8)
	for x in pixels.size():
		imagem.set_pixel(x, 0, pixels[x])
	var caminho := PASTA.path_join(nome)
	assert_eq(imagem.save_png(caminho), OK, "grava PNG sintetico %s" % nome)
	return caminho


func _tem(conjunto: Dictionary, hex: String) -> bool:
	var c := Color.html(hex)
	return conjunto.has(PaletaF765.chave(c.r8, c.g8, c.b8))


# C2022: extrair 2x do mesmo conjunto (ordem de entrada invertida na 2a) gera o mesmo texto byte a byte
func test_extracao_2x_gera_paleta_byte_identica() -> void:
	var a := _png("a.png", [Color8(200, 10, 10), Color8(10, 200, 10)])
	var b := _png("b.png", [Color8(10, 10, 200), Color8(200, 10, 10)])
	var primeira := PaletaF765.serializar({"x": PaletaF765.conjunto_de_pngs(PackedStringArray([a, b]))})
	var segunda := PaletaF765.serializar({"x": PaletaF765.conjunto_de_pngs(PackedStringArray([b, a]))})
	var de_novo := PaletaF765.serializar({"x": PaletaF765.conjunto_de_pngs(PackedStringArray([a, b]))})
	assert_true(primeira == de_novo, "mesma entrada, mesma saida na 2a execucao")
	assert_true(primeira == segunda, "ordem de entrada invertida nao muda a saida")
	assert_true(primeira.contains("#0a0ac8"), "cor azul presente na saida")


# C2023: pixel com alfa 0 e RGB nao zero nao entra na paleta; o pixel opaco vizinho entra
func test_pixel_de_alfa_zero_com_rgb_nao_zero_nao_entra_na_paleta() -> void:
	var transparente := Color8(0x12, 0x34, 0x56, 0)
	var opaco := Color8(0xab, 0xcd, 0xef, 255)
	var conjunto := PaletaF765.conjunto_de_pngs(PackedStringArray([_png("alfa.png", [transparente, opaco])]))
	assert_false(_tem(conjunto, "#123456"), "cor de pixel de alfa 0 fora da paleta")
	assert_true(_tem(conjunto, "#abcdef"), "cor de pixel opaco dentro da paleta")
	assert_eq(conjunto.size(), 1, "so 1 cor opaca")


# C2024: as 4 rampas de GeckoVariantes (12 cores de corpo) entram na uniao das variantes do gecko
func test_uniao_do_gecko_contem_as_12_cores_de_corpo_das_4_rampas() -> void:
	var gecko: Dictionary = PaletaF765.extrair_origens()["gecko_4_variantes"]
	for hex: String in CORPO:
		assert_true(_tem(gecko, hex), "cor de corpo %s presente no gecko" % hex)


# Caso vazio: sem PNG nenhuma cor e a saida e a estrutura vazia (sem erro)
func test_lista_vazia_gera_paleta_vazia() -> void:
	var texto := PaletaF765.serializar({"vazio": PaletaF765.conjunto_de_pngs(PackedStringArray())})
	assert_true(texto.contains("\"total\": 0"), "total 0 com entrada vazia")
	assert_true(texto.contains("\"vazio\": 0"), "contagem 0 da origem vazia")
