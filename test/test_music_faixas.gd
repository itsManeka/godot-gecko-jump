extends GutTest

const PASTA_SOUNDS := "res://sounds"
const PASTA_ORIG := "res://assets/src/_orig"
const SOUNDS_LICENSES := "res://sounds/LICENSES.md"
const URL_PACK := "https://opengameart.org/content/4-chiptunes-adventure"
const FAIXAS: Array[String] = [
	"music_e0_floresta",
	"music_e1_ceu_nuvens",
	"music_e2_por_do_sol",
	"music_e3_noite_aurora",
]


func _ler(caminho: String) -> String:
	var arq := FileAccess.open(caminho, FileAccess.READ)
	if arq == null:
		fail_test("nao abriu " + caminho)
		return ""
	return arq.get_as_text()


func _ogg_de(pasta: String) -> PackedStringArray:
	var saida := PackedStringArray()
	for nome in DirAccess.get_files_at(pasta):
		if nome.get_extension() == "ogg":
			saida.append(nome)
	return saida


func _linhas_de_dados(texto: String) -> Array[PackedStringArray]:
	var saida: Array[PackedStringArray] = []
	var ordem := 0
	for linha in texto.split("\n"):
		var limpa := linha.strip_edges()
		if not limpa.begins_with("|"):
			continue
		ordem += 1
		if ordem <= 2:
			continue
		var colunas := PackedStringArray()
		for parte in limpa.trim_prefix("|").trim_suffix("|").split("|"):
			colunas.append(parte.strip_edges())
		saida.append(colunas)
	return saida


func _prosa_fora_da_tabela(texto: String) -> String:
	var saida := ""
	for linha in texto.split("\n"):
		if not linha.strip_edges().begins_with("|"):
			saida += linha + "\n"
	return saida


func test_c1019_quatro_faixas_carregam_como_ogg_vorbis_com_duracao() -> void:
	for faixa in FAIXAS:
		var stream := load("%s/%s.ogg" % [PASTA_SOUNDS, faixa]) as AudioStreamOggVorbis
		assert_not_null(stream, faixa + ": nao carregou como AudioStreamOggVorbis")
		if stream != null:
			assert_gt(stream.get_length(), 0.0, faixa + ": duracao deve ser > 0")


func test_c1020_cada_ogg_tem_import_com_loop_ligado() -> void:
	for faixa in FAIXAS:
		var caminho := "%s/%s.ogg.import" % [PASTA_SOUNDS, faixa]
		assert_true(_ler(caminho).contains("\nloop=true"), ".import sem loop=true: " + faixa)


func test_c1021_cada_ogg_de_sounds_tem_linha_cc0_com_url_do_pack() -> void:
	var texto := _ler(SOUNDS_LICENSES)
	var linhas := _linhas_de_dados(texto)
	var audios := _ogg_de(PASTA_SOUNDS)
	assert_eq(audios.size(), FAIXAS.size(), "esperava as 4 faixas .ogg em sounds/")
	for nome in audios:
		var achada := PackedStringArray()
		for colunas in linhas:
			if colunas.size() > 0 and colunas[0] == nome:
				achada = colunas
		assert_eq(achada.size(), 7, nome + ": linha de 7 colunas em LICENSES.md")
		if achada.size() == 7:
			assert_true(achada[3].contains(URL_PACK), nome + ": origem sem a URL do pack")
			assert_true(achada[4].begins_with("CC0 1.0"), nome + ": licenca deve iniciar por CC0 1.0")
	assert_true(_prosa_fora_da_tabela(texto).contains("has dedicated the work to the public domain"), "trecho literal da licenca CC0 ausente da prosa")


func test_c1022_originais_do_pack_em_assets_src_orig() -> void:
	assert_eq(_ogg_de(PASTA_ORIG).size(), _ogg_de(PASTA_SOUNDS).size(), "numero de originais .ogg difere do de producao")
	assert_eq(_ogg_de(PASTA_ORIG).size(), FAIXAS.size(), "esperava 4 originais do pack")
