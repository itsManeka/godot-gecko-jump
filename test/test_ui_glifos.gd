extends GutTest
## Cobertura de glifos da fonte de UI (m5x7): os literais de texto do projeto e os acentos do portugues existem na
## fonte, e o texto mais largo do placar cabe na largura util do painel.

const FONTE_CAMINHO: String = "res://fonts/m5x7.ttf"
const PASTAS_FONTE: Array[String] = ["res://scenes", "res://scripts"]
const ACENTOS: String = "çãéõáâêíóúàü"
const LARGURA_PLACAR: float = 312.0
const TEXTO_PLACAR: String = "Ultima pontuacao: 9999"

var _re_literal: RegEx


func before_each() -> void:
	_re_literal = RegEx.create_from_string("\"((?:[^\"\\\\\\n]|\\\\.)*)\"")


func _fonte() -> FontFile:
	return load(FONTE_CAMINHO) as FontFile


func _arquivos(pasta: String) -> Array[String]:
	var achados: Array[String] = []
	for nome in DirAccess.get_files_at(pasta):
		if nome.ends_with(".gd") or nome.ends_with(".tscn"):
			achados.append(pasta.path_join(nome))
	return achados


## Texto sem as linhas de comentario do GDScript (`#`), onde o texto livre pode ter acento sem ir para a tela.
func _sem_comentarios(caminho: String) -> String:
	var linhas: Array[String] = []
	for linha in FileAccess.get_file_as_string(caminho).split("\n"):
		if caminho.ends_with(".gd") and linha.strip_edges().begins_with("#"):
			continue
		linhas.append(linha)
	return "\n".join(linhas)


## Caracteres de todos os literais de texto de scenes/ e scripts/ (menu, pausa, opcoes, modos, tutorial), por arquivo.
func _caracteres_dos_literais() -> Dictionary:
	var achados: Dictionary = {}
	for pasta in PASTAS_FONTE:
		for caminho in _arquivos(pasta):
			for m in _re_literal.search_all(_sem_comentarios(caminho)):
				for c in m.get_string(1):
					if c.unicode_at(0) < 32:
						continue
					if not achados.has(c):
						achados[c] = caminho
	return achados


# C1100: todo caractere dos literais de UI do projeto existe na m5x7; os ausentes vao na mensagem.
func test_c1100_todo_caractere_dos_literais_de_ui_existe_na_m5x7() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/m5x7.ttf carrega como FontFile")
	var achados := _caracteres_dos_literais()
	assert_gt(achados.size(), 40, "a varredura achou os caracteres dos literais de scenes/ e scripts/")
	var ausentes: Array[String] = []
	for c in achados:
		if not fonte.has_char(c.unicode_at(0)):
			ausentes.append("'%s' (U+%04X, %s)" % [c, c.unicode_at(0), achados[c]])
	assert_eq(ausentes.size(), 0, "caracteres de UI ausentes na m5x7: %s" % ", ".join(ausentes))


# C1101: os acentos do portugues existem na m5x7 (falha = escolha de fonte do dono, nunca contornada).
func test_c1101_acentos_do_portugues_existem_na_m5x7() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/m5x7.ttf carrega como FontFile")
	var ausentes: Array[String] = []
	for c in ACENTOS:
		if not fonte.has_char(c.unicode_at(0)):
			ausentes.append(c)
	assert_eq(ausentes.size(), 0, "acentos ausentes na m5x7: %s" % ", ".join(ausentes))


# C1102: o texto mais largo do placar, em TAMANHO_TEXTO (32 px), cabe nos 312 px do placar com a m5x7 real.
func test_c1102_ultima_pontuacao_9999_cabe_em_312_px_a_32_px() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/m5x7.ttf carrega como FontFile")
	assert_eq(UiHelpers.TAMANHO_TEXTO, 32, "o tamanho do texto do placar e 32 px (2x o nativo)")
	var largura := fonte.get_string_size(TEXTO_PLACAR, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
	assert_lte(largura, LARGURA_PLACAR, "'%s' em %d px mede %s e tem de caber em %s px" % [TEXTO_PLACAR, UiHelpers.TAMANHO_TEXTO, str(largura), str(LARGURA_PLACAR)])
