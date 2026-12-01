extends GutTest

# RankingDadosLocais: limpeza dos dados locais do ranking. Cenarios C1244-C1246.
# Os arquivos do ranking vivem nos caminhos isolados do pre_run. Os "outros" (recorde geral, opcoes, diario) sao
# criados nos nomes reais com sentinela, e o conteudo original (se havia) volta no after_each.

const RankingDadosScript := preload("res://scripts/RankingDadosLocais.gd")
const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")
const EnvioDiarioScript := preload("res://scripts/EnvioDiarioStore.gd")

const PRESERVADOS: Array[String] = [
	"user://best_score.cfg",
	"user://best_score_puro.cfg",
	"user://options.cfg",
	"user://desafio_diario.cfg",
]
const EXTRA := "user://test_dados_locais_extra.cfg"

var _originais := {}


func before_each() -> void:
	RankingDadosScript.restaurar_lista()
	_originais = {}
	for caminho in PRESERVADOS:
		_originais[caminho] = FileAccess.get_file_as_bytes(caminho) if FileAccess.file_exists(caminho) else null
	_apagar_ranking()


func after_each() -> void:
	RankingDadosScript.restaurar_lista()
	_apagar_ranking()
	_apagar(EXTRA)
	_apagar(EXTRA + ".tmp")
	for caminho in PRESERVADOS:
		_apagar(caminho)
		var bytes: Variant = _originais[caminho]
		if bytes != null:
			var f := FileAccess.open(caminho, FileAccess.WRITE)
			f.store_buffer(bytes as PackedByteArray)
			f.close()


# C1244 [mutacao]
func test_c1244_limpar_apaga_os_dois_arquivos_e_tmp_e_preserva_os_outros() -> void:
	var recorde := RecordePeriodoScript.new()
	recorde.registrar("classico", "2026-12-01", "2026-W49", 25)
	var envio := EnvioDiarioScript.new()
	envio.marcar(20000)
	_escrever_texto(RecordePeriodoScript.caminho_padrao() + ".tmp", "x")
	_escrever_texto(EnvioDiarioScript.caminho_padrao() + ".tmp", "x")
	var sentinelas := {}
	for caminho in PRESERVADOS:
		var texto := "[sentinela]\nvalor=\"%s\"\n" % caminho
		_escrever_texto(caminho, texto)
		sentinelas[caminho] = texto
	assert_true(FileAccess.file_exists(RecordePeriodoScript.caminho_padrao()), "C1244: recorde de periodo existe antes")
	assert_true(FileAccess.file_exists(EnvioDiarioScript.caminho_padrao()), "C1244: envio diario existe antes")

	RankingDadosScript.limpar()

	assert_false(FileAccess.file_exists(RecordePeriodoScript.caminho_padrao()), "C1244: recorde de periodo apagado")
	assert_false(FileAccess.file_exists(RecordePeriodoScript.caminho_padrao() + ".tmp"), "C1244: .tmp do recorde apagado")
	assert_false(FileAccess.file_exists(EnvioDiarioScript.caminho_padrao()), "C1244: envio diario apagado")
	assert_false(FileAccess.file_exists(EnvioDiarioScript.caminho_padrao() + ".tmp"), "C1244: .tmp do envio apagado")
	assert_eq(RecordePeriodoScript.new().melhor_do_dia("classico", "2026-12-01"), 0, "C1244: recorde volta a 0")
	assert_false(EnvioDiarioScript.new().ja_enviado(20000), "C1244: envio diario volta a nao enviado")
	for caminho in PRESERVADOS:
		assert_eq(FileAccess.get_file_as_string(caminho), sentinelas[caminho], "C1244: %s intacto" % caminho)


# C1245 [mutacao]
func test_c1245_limpar_com_arquivos_ausentes_nao_gera_erro() -> void:
	assert_false(FileAccess.file_exists(RecordePeriodoScript.caminho_padrao()), "C1245: recorde ausente")
	assert_false(FileAccess.file_exists(EnvioDiarioScript.caminho_padrao()), "C1245: envio ausente")
	RankingDadosScript.limpar()
	RankingDadosScript.limpar()
	assert_no_new_orphans()
	assert_eq(RankingDadosScript.caminhos().size(), 2, "C1245: lista base segue com 2 caminhos")
	assert_false(FileAccess.file_exists(RecordePeriodoScript.caminho_padrao()), "C1245: nada foi criado")


# C1246 [mutacao]
func test_c1246_entrada_extra_na_lista_tambem_e_apagada() -> void:
	_escrever_texto(EXTRA, "x")
	_escrever_texto(EXTRA + ".tmp", "x")
	RankingDadosScript.acrescentar_caminho(EXTRA)
	RankingDadosScript.acrescentar_caminho(EXTRA)
	assert_eq(RankingDadosScript.caminhos().size(), 3, "C1246: extra entra uma vez na lista")
	RankingDadosScript.limpar()
	assert_false(FileAccess.file_exists(EXTRA), "C1246: arquivo extra apagado")
	assert_false(FileAccess.file_exists(EXTRA + ".tmp"), "C1246: .tmp do extra apagado")


func _apagar_ranking() -> void:
	for caminho in [RecordePeriodoScript.caminho_padrao(), EnvioDiarioScript.caminho_padrao()]:
		_apagar(caminho)
		_apagar(caminho + ".tmp")


func _apagar(caminho: String) -> void:
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)


func _escrever_texto(caminho: String, texto: String) -> void:
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
