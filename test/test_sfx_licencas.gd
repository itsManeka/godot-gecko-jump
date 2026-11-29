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


func test_c965_fonte_alterebro_citada_com_cc_by_nc_e_bloqueada() -> void:
	var linha := _linha_de_tabela_com(_ler(FONTS_LICENSES), "alterebro-pixel-font.ttf")
	assert_ne(linha, "", "fonte alterebro-pixel-font.ttf nao citada em fonts/LICENSES.md")
	assert_true(linha.contains("CC BY-NC"), "linha da fonte sem CC BY-NC")
	assert_true(linha.contains("BLOQUEADO"), "linha da fonte sem BLOQUEADO")


func test_c967_originais_de_assets_src_orig_iguais_ao_head_de_sounds() -> void:
	assert_eq(FileAccess.get_sha256(ORIG_JUMP), SHA_ORIG_JUMP, "jump.wav de _orig difere do original em HEAD:sounds/")
	assert_eq(FileAccess.get_sha256(ORIG_LOSE), SHA_ORIG_LOSE, "lose.wav de _orig difere do original em HEAD:sounds/")
