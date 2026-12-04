extends GutTest

const FONTS_LICENSES := "res://fonts/LICENSES.md"
const SOUNDS_LICENSES := "res://sounds/LICENSES.md"
const ORIG_JUMP := "res://assets/src/_orig/jump.wav"
const ORIG_LOSE := "res://assets/src/_orig/lose.wav"
# sha256 dos originais em HEAD:sounds/ (conferido antes de T10/T11 sobrescreverem sounds/).
const SHA_ORIG_JUMP := "cca6c1392f82c68028f33605389d5cb58fc1c04b4afb3d5775e82b0ac83a6c9b"
const SHA_ORIG_LOSE := "3d7d230d538a83194903910d713665ff9b635a2db3530958ea3fab7b1a1b2abd"


func _ler(caminho: String) -> String:
	var arq := FileAccess.open(caminho, FileAccess.READ)
	if arq == null:
		fail_test("nao abriu " + caminho)
		return ""
	return arq.get_as_text()


func _colunas_do_cabecalho(texto: String) -> PackedStringArray:
	for linha in texto.split("\n"):
		var limpa := linha.strip_edges()
		if limpa.begins_with("|"):
			var saida := PackedStringArray()
			for parte in limpa.trim_prefix("|").trim_suffix("|").split("|"):
				saida.append(parte.strip_edges())
			return saida
	return PackedStringArray()


func _linha_de_tabela_com(texto: String, trecho: String) -> String:
	for linha in texto.split("\n"):
		var limpa := linha.strip_edges()
		if limpa.begins_with("|") and limpa.contains(trecho):
			return limpa
	return ""


const PASTA_SOUNDS := "res://sounds"
# Lista aceita da secao 7.1 (direcao-de-arte.md); a coluna Licenca comeca por um destes valores.
const LICENCAS_ACEITAS: Array[String] = ["Autoral", "CC0 1.0", "MIT", "Apache-2.0", "zlib", "CC BY 4.0", "Licença comercial paga"]
const EXTENSOES_CONHECIDAS: Array[String] = ["wav", "ogg", "import", "json", "md", "uid"]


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


func _linha_do_arquivo(linhas: Array[PackedStringArray], nome: String) -> PackedStringArray:
	for colunas in linhas:
		if colunas.size() > 0 and colunas[0] == nome:
			return colunas
	return PackedStringArray()


func _licenca_aceita(licenca: String) -> bool:
	for aceita in LICENCAS_ACEITAS:
		if licenca.begins_with(aceita):
			return true
	return false


func _licenca_bloqueada(licenca: String) -> bool:
	var normal := licenca.to_upper()
	return normal.contains("-NC") or normal.contains(" NC") or normal.contains("-ND") or normal.contains(" ND")


func _audios_de_sounds() -> PackedStringArray:
	var saida := PackedStringArray()
	for nome in DirAccess.get_files_at(PASTA_SOUNDS):
		if nome.get_extension() == "wav" or nome.get_extension() == "ogg":
			saida.append(nome)
	return saida


func test_c1003_todo_audio_de_sounds_tem_linha_com_licenca_aceita() -> void:
	var audios := _audios_de_sounds()
	assert_gte(audios.size(), 12, "esperava ao menos os 12 cues da f562 em sounds/")
	var linhas := _linhas_de_dados(_ler(SOUNDS_LICENSES))
	for nome in audios:
		var colunas := _linha_do_arquivo(linhas, nome)
		gut.p("audio conferido: " + nome)
		assert_eq(colunas.size(), 7, "todo audio de sounds/ precisa de linha de 7 colunas em LICENSES.md")
		if colunas.size() == 7:
			assert_true(_licenca_aceita(colunas[4]), "licenca fora da lista aceita da secao 7.1")


# Regras de arquivo de sounds/ sobre uma lista de nomes (sem disco): extensao conhecida e .sfx.json par de todo .wav.
# `existe` recebe o nome do par (ex.: "x.sfx.json") e devolve se ele existe.
func _violacoes_de_arquivos(nomes: PackedStringArray, existe: Callable) -> PackedStringArray:
	var saida := PackedStringArray()
	for nome in nomes:
		var ext := nome.get_extension()
		if not EXTENSOES_CONHECIDAS.has(ext):
			saida.append("arquivo desconhecido em sounds/: " + nome)
		if ext == "wav":
			var par := nome.get_basename() + ".sfx.json"
			if not existe.call(par):
				saida.append("SFX sem .sfx.json par: " + nome)
	return saida


func test_c1004_todo_sfx_tem_sfx_json_par_e_nenhum_arquivo_nc_nd_ou_desconhecido() -> void:
	var linhas := _linhas_de_dados(_ler(SOUNDS_LICENSES))
	var existe := func(par: String) -> bool: return FileAccess.file_exists(PASTA_SOUNDS + "/" + par)
	var violacoes := _violacoes_de_arquivos(DirAccess.get_files_at(PASTA_SOUNDS), existe)
	assert_eq(violacoes.size(), 0, "violacoes em sounds/: " + ", ".join(violacoes))
	for nome in _audios_de_sounds():
		var colunas := _linha_do_arquivo(linhas, nome)
		if colunas.size() == 7:
			gut.p("licenca conferida: " + nome)
			assert_false(_licenca_bloqueada(colunas[4]), "licenca NC/ND bloqueada em sounds/LICENSES.md")


func test_c1004_wav_sem_sfx_json_par_e_violacao() -> void:
	var violacoes := _violacoes_de_arquivos(PackedStringArray(["x.wav"]), func(_par: String) -> bool: return false)
	assert_eq(violacoes.size(), 1, "x.wav sem par: 1 violacao")
	assert_true(violacoes.size() > 0 and violacoes[0].contains(".sfx.json par"), "violacao deve citar o .sfx.json par")


func test_c1004_extensao_desconhecida_e_violacao() -> void:
	var violacoes := _violacoes_de_arquivos(PackedStringArray(["x.mp3"]), func(_par: String) -> bool: return true)
	assert_eq(violacoes.size(), 1, "x.mp3: 1 violacao")
	assert_true(violacoes.size() > 0 and violacoes[0].contains("arquivo desconhecido"), "violacao deve citar arquivo desconhecido")


func test_c1004_wav_com_par_e_sem_extensao_estranha_nao_tem_violacao() -> void:
	var violacoes := _violacoes_de_arquivos(PackedStringArray(["x.wav", "x.sfx.json"]), func(_par: String) -> bool: return true)
	assert_eq(violacoes.size(), 0, "controle: wav com par = zero violacoes")


func test_c966_sounds_licenses_cabecalho_tem_7_colunas_da_secao_7_3() -> void:
	var cabecalho := _colunas_do_cabecalho(_ler(SOUNDS_LICENSES))
	assert_eq(cabecalho.size(), 7, "cabecalho de sounds/LICENSES.md deve ter 7 colunas")
	assert_eq(cabecalho[0], "Arquivo", "primeira coluna deve ser Arquivo")
	assert_eq(cabecalho[6], "Uso comercial (E7/E8)", "ultima coluna deve ser Uso comercial (E7/E8)")


func test_c966_fonts_licenses_cabecalho_tem_7_colunas_da_secao_7_3() -> void:
	var cabecalho := _colunas_do_cabecalho(_ler(FONTS_LICENSES))
	assert_eq(cabecalho.size(), 7, "cabecalho de fonts/LICENSES.md deve ter 7 colunas")
	assert_eq(cabecalho[0], "Arquivo", "primeira coluna deve ser Arquivo")
	assert_eq(cabecalho[6], "Uso comercial (E7/E8)", "ultima coluna deve ser Uso comercial (E7/E8)")


func test_c1504_jersey15_citada_com_7_colunas_ofl_sha256_e_bytes() -> void:
	var linha := _linha_de_tabela_com(_ler(FONTS_LICENSES), "Jersey15-Regular.ttf")
	assert_ne(linha, "", "Jersey15-Regular.ttf nao citada em fonts/LICENSES.md")
	var colunas := PackedStringArray()
	for parte in linha.trim_prefix("|").trim_suffix("|").split("|"):
		colunas.append(parte.strip_edges())
	assert_eq(colunas.size(), 7, "linha da Jersey 15 com 7 colunas")
	assert_true(linha.contains("SIL OFL"), "linha da Jersey sem SIL OFL")
	assert_true(linha.contains("Liberada"), "linha da Jersey sem Liberada")
	assert_false(_licenca_bloqueada(linha), "linha da Jersey com licenca NC/ND")
	var texto := _ler(FONTS_LICENSES)
	assert_true(texto.contains("dbe00479d62bb3b9fcf0d28f88a021ffc4bd7b01d6ad5c6f74b5fa371bb210ed"), "sha256 do ttf novo ausente")
	assert_true(texto.contains("104236 bytes"), "bytes do ttf novo ausentes")
	assert_eq(FileAccess.get_sha256("res://fonts/Jersey15-Regular.ttf"), "dbe00479d62bb3b9fcf0d28f88a021ffc4bd7b01d6ad5c6f74b5fa371bb210ed", "ttf no disco = sha256 declarado")


func test_c965_fonte_jersey_citada_com_ofl_e_liberada() -> void:
	var linha := _linha_de_tabela_com(_ler(FONTS_LICENSES), "Jersey15-Regular.ttf")
	assert_ne(linha, "", "fonte Jersey15-Regular.ttf nao citada em fonts/LICENSES.md")
	assert_true(linha.contains("SIL OFL"), "linha da fonte sem SIL OFL")
	assert_true(linha.contains("Liberada"), "linha da fonte sem Liberada")
	assert_false(_licenca_bloqueada(linha), "linha da fonte com licenca NC/ND")


# Nome da fonte antiga montado em duas partes: o proprio teste nao pode conter o termo que varre.
func _termo_antigo() -> String:
	return "alter" + "ebro"


func _arquivos_de_texto(pasta: String) -> Array[String]:
	var saida: Array[String] = []
	for nome in DirAccess.get_files_at(pasta):
		if ["gd", "tscn", "md", "import", "tres", "cfg", "json"].has(nome.get_extension()):
			saida.append(pasta.path_join(nome))
	return saida


func test_c1103_nenhum_arquivo_cita_a_fonte_antiga_e_licenca_da_jersey_tem_url_e_ofl() -> void:
	var termo := _termo_antigo()
	var citam: Array[String] = []
	for pasta in ["res://scenes", "res://scripts", "res://test", "res://fonts"]:
		for caminho in _arquivos_de_texto(pasta):
			if FileAccess.get_file_as_string(caminho).to_lower().contains(termo):
				citam.append(caminho)
	assert_eq(citam.size(), 0, "arquivos que ainda citam a fonte antiga: %s" % ", ".join(citam))
	assert_false(FileAccess.file_exists("res://fonts/%s-pixel-font.ttf" % termo), "o .ttf da fonte antiga foi removido")
	assert_false(FileAccess.file_exists("res://fonts/" + "m5x7" + ".ttf"), "o .ttf da fonte antiga foi removido de fonts/")
	var linha := _linha_de_tabela_com(_ler(FONTS_LICENSES), "Jersey15-Regular.ttf")
	assert_true(linha.contains("github.com/scfried/soft-type-jersey"), "linha da Jersey sem a URL de origem")
	assert_true(linha.contains("SIL OFL"), "linha da Jersey sem SIL OFL")


func test_c967_originais_de_assets_src_orig_iguais_ao_head_de_sounds() -> void:
	assert_eq(FileAccess.get_sha256(ORIG_JUMP), SHA_ORIG_JUMP, "jump.wav de _orig difere do original em HEAD:sounds/")
	assert_eq(FileAccess.get_sha256(ORIG_LOSE), SHA_ORIG_LOSE, "lose.wav de _orig difere do original em HEAD:sounds/")
