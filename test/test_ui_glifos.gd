extends GutTest
## Cobertura de glifos da fonte de UI (Jersey 15): os literais de texto do projeto, os acentos do portugues e os
## textos dos `telas/*.yaml` aprovados existem na fonte, e o texto mais largo do placar cabe na largura util do painel.

const FONTE_CAMINHO: String = "res://fonts/Jersey15-Regular.ttf"
const PASTAS_FONTE: Array[String] = ["res://scenes", "res://scripts"]
const ACENTOS: String = "çãéõáâêíóúàü"
const LARGURA_PLACAR: float = 312.0
const TEXTO_PLACAR: String = "Última pontuação: 9999"
## Textos dos `esteira-sprites/jogos/gecko-jump/telas/*.yaml` aprovados no oraculo da esteira (lista fixa: um clone do
## jogo nao tem a esteira). Os literais do jogo adotam os acentos na T7.
const TEXTOS_DOS_YAML: Array[String] = [
	"Opções", "Música", "Efeitos", "Você", "Sensibilidade", "Ver tutorial", "Privacidade", "Voltar", "Pausado",
	"Continuar", "Reiniciar", "Sair", "Fim de jogo", "Sua posição: 12", "Jogar de novo", "Ver ranking", "Modo: Clássico",
	"Última pontuação: 128", "Melhor pontuação: 1024", "Suba o máximo que der", "antes do relógio zerar.",
	"Cada pouso certo dá tempo.", "Contra o tempo", "Clássico", "Ver política", "Só dados do ranking.",
	"Seu recorde fica aqui.", "Apagar meus dados", "Próximo envio: 2 min", "Recorde enviado!", "3 a 24 caracteres",
	"Apagar seus dados", "do ranking?", "Seu recorde local fica.", "70%", "100%", "40%", "Seu apelido", "GeckoMestre",
	"Salvar", "Cancelar", "Apagar", "Apelido: GeckoMestre", "Definir apelido", "Geral", "Semana", "Hoje", "Ranking",
	"Luna", "Pixel", "Mochi", "Gecko", "Nuvem", "Tico", "Bia", "Modos", "arte", "do modo", "OK", "Jogar", "Normal",
	"Apertado", "Desligado", "Com foco", "Já jogado hoje", "128", "6s", "1024", "2480",
]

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


# C1100: todo caractere dos literais de UI do projeto existe na Jersey; os ausentes vao na mensagem.
func test_c1100_todo_caractere_dos_literais_de_ui_existe_na_jersey() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/Jersey15-Regular.ttf carrega como FontFile")
	var achados := _caracteres_dos_literais()
	assert_gt(achados.size(), 40, "a varredura achou os caracteres dos literais de scenes/ e scripts/")
	var ausentes: Array[String] = []
	for c in achados:
		if not fonte.has_char(c.unicode_at(0)):
			ausentes.append("'%s' (U+%04X, %s)" % [c, c.unicode_at(0), achados[c]])
	assert_eq(ausentes.size(), 0, "caracteres de UI ausentes na Jersey: %s" % ", ".join(ausentes))


# C1533 [mutacao]: nenhuma palavra da lista fechada aparece sem acento em literal visivel de scenes/, scripts/ e Stage.tscn.
func test_c1533_palavras_da_lista_fechada_nao_aparecem_sem_acento_em_literal_visivel() -> void:
	var re_palavra := RegEx.create_from_string("\\b(Opcoes|Voce|Musica|Ultima|pontuacao|Proximo|conexao|Ninguem|Ja|Classico|invisivel|politica|So dados)\\b")
	var arquivos: Array[String] = []
	for pasta in PASTAS_FONTE:
		arquivos.append_array(_arquivos(pasta))
	assert_true(arquivos.has("res://scenes/Stage.tscn"), "C1533: a varredura inclui Stage.tscn")
	assert_gt(arquivos.size(), 20, "C1533: a lista de arquivos varridos nao e vazia")
	var achados: Array[String] = []
	for caminho in arquivos:
		for m in _re_literal.search_all(_sem_comentarios(caminho)):
			var achou := re_palavra.search(m.get_string(1))
			if achou != null:
				achados.append("%s: \"%s\"" % [caminho, m.get_string(1)])
	assert_eq(achados.size(), 0, "C1533: literais visiveis sem acento: %s" % ", ".join(achados))


# C1101: os acentos do portugues existem na Jersey (falha = escolha de fonte do dono, nunca contornada).
func test_c1101_acentos_do_portugues_existem_na_jersey() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/Jersey15-Regular.ttf carrega como FontFile")
	var ausentes: Array[String] = []
	for c in ACENTOS:
		if not fonte.has_char(c.unicode_at(0)):
			ausentes.append(c)
	assert_eq(ausentes.size(), 0, "acentos ausentes na Jersey: %s" % ", ".join(ausentes))


# C1518: todo texto dos `telas/*.yaml` aprovados (acentos incluidos) tem glifo na Jersey; os ausentes vao na mensagem.
func test_c1518_todo_texto_dos_yaml_aprovados_tem_glifo_na_jersey() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/Jersey15-Regular.ttf carrega como FontFile")
	assert_gt(TEXTOS_DOS_YAML.size(), 30, "a lista fixa traz os textos dos yaml aprovados")
	var ausentes: Array[String] = []
	for texto in TEXTOS_DOS_YAML:
		for c in texto:
			if not fonte.has_char(c.unicode_at(0)):
				ausentes.append("'%s' (U+%04X) em '%s'" % [c, c.unicode_at(0), texto])
	assert_eq(ausentes.size(), 0, "glifos ausentes na Jersey: %s" % ", ".join(ausentes))
	assert_false(fonte.has_char("☃".unicode_at(0)), "a medicao distingue glifo ausente (boneco de neve nao existe na Jersey)")


# C1515: o texto mais largo do placar ("Última pontuação: 9999", medido na Jersey), em TAMANHO_TEXTO (27 px), cabe nos
# 312 px do placar; o apelido de 11 caracteres cabe nos 140 px da coluna.
func test_c1515_ultima_pontuacao_9999_cabe_em_312_px_e_apelido_de_11_em_140_px() -> void:
	var fonte := _fonte()
	assert_not_null(fonte, "a fonte res://fonts/Jersey15-Regular.ttf carrega como FontFile")
	assert_eq(UiHelpers.TAMANHO_TEXTO, 27, "o tamanho do texto do placar e 27 px (1x o nativo)")
	for apelido in ["WWWWWWWWWWW", "abcdefghijk", "mmmmmmmmmmm"]:
		var saida := RankingTelaDados.formatar_apelido_px(apelido, fonte, UiHelpers.TAMANHO_TEXTO, RankingTelaConstantes.COLUNA_APELIDO_W)
		var largura_apelido := fonte.get_string_size(saida, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
		assert_lte(largura_apelido, 140.0, "apelido '%s' -> '%s' mede %s px e cabe em 140 px" % [apelido, saida, str(largura_apelido)])
	var largura := fonte.get_string_size(TEXTO_PLACAR, HORIZONTAL_ALIGNMENT_LEFT, -1, UiHelpers.TAMANHO_TEXTO).x
	assert_lte(largura, LARGURA_PLACAR, "'%s' em %d px mede %s e tem de caber em %s px" % [TEXTO_PLACAR, UiHelpers.TAMANHO_TEXTO, str(largura), str(LARGURA_PLACAR)])
