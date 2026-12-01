extends GutTest

# RecordePeriodoStore (T3 da f670): melhores do dia e da semana por modo, em user:// com caminho injetavel.
# Cenarios C1185-C1190. Todo cenario de arquivo usa TEST_PATH (user:// de teste); o caminho real so entra
# no snapshot do before_all/after_all (intacto) e no isolamento do pre_run (C1190).
# preload em vez do nome global: roda igual com ou sem o cache de classes do editor.

const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")

const TEST_PATH := "user://test_recorde_periodo.cfg"
const CAMINHO_REAL := RecordePeriodoScript.CAMINHO_PADRAO
const DIA_1 := "2026-12-01"
const DIA_2 := "2026-12-02"
const SEMANA_49 := "2026-W49"
const SEMANA_50 := "2026-W50"
const CLASSICO := "classico"
const PURO := "puro"
const TEMPO := "tempo"

var _real_existed_before := false
var _real_bytes_before := PackedByteArray()


func before_all() -> void:
	_real_existed_before = FileAccess.file_exists(CAMINHO_REAL)
	if _real_existed_before:
		_real_bytes_before = FileAccess.get_file_as_bytes(CAMINHO_REAL)


func after_all() -> void:
	_limpar_arquivos()
	_assert_caminho_real_intacto("after_all")
	assert_false(FileAccess.file_exists(TEST_PATH), "nenhum TEST_PATH sobra ao fim da suite")
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"), "nenhum .tmp de TEST_PATH sobra ao fim da suite")


func before_each() -> void:
	_limpar_arquivos()


func after_each() -> void:
	_limpar_arquivos()


# C1185 [mutacao]: virada de dia zera o melhor do dia e MANTEM o da semana (mesma chave_semana).
func test_c1185_virada_de_dia_zera_o_melhor_do_dia_e_mantem_o_da_semana() -> void:
	var store := RecordePeriodoScript.new(TEST_PATH)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 30)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 30, "C1185: melhor do dia 1 e 30 antes da virada")
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_2), 0, "C1185: consulta no dia 2 sem registro vale 0")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_49), 30, "C1185: consulta na semana 49 sem virada vale 30")
	store.registrar(CLASSICO, DIA_2, SEMANA_49, 12)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_2), 12, "C1185: virada de dia zera o melhor do dia (12 < 30 antigo)")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_49), 30, "C1185: virada de dia mantem o melhor da semana (30)")
	var novo := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(novo.melhor_do_dia(CLASSICO, DIA_2), 12, "C1185: melhor do dia persiste em nova instancia")
	assert_eq(novo.melhor_da_semana(CLASSICO, SEMANA_49), 30, "C1185: melhor da semana persiste em nova instancia")


# C1186 [mutacao]: virada de semana zera dia e semana; chave diferente da guardada devolve 0.
func test_c1186_virada_de_semana_zera_dia_e_semana_e_chave_diferente_vale_zero() -> void:
	var store := RecordePeriodoScript.new(TEST_PATH)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 30)
	store.registrar(CLASSICO, DIA_2, SEMANA_50, 7)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_2), 7, "C1186: dia 2 guarda so o 7 da nova semana")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_50), 7, "C1186: semana 50 zerada na virada, guarda o 7")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1186: semana 49 nao guardada mais vale 0")
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 0, "C1186: dia 1 nao guardado mais vale 0")
	assert_eq(store.melhor_da_semana(CLASSICO, ""), 0, "C1186: chave vazia vale 0")


# C1187 [mutacao]: arquivo ausente, corrompido ou de tipo errado = 0, sem push_error.
func test_c1187_arquivo_ausente_corrompido_ou_tipo_errado_vale_zero() -> void:
	var ausente := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(ausente.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: arquivo ausente vale 0 no dia")
	assert_eq(ausente.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1187: arquivo ausente vale 0 na semana")

	_escrever_texto(TEST_PATH, "@@ nao e cfg")
	var lixo := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(lixo.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: arquivo corrompido vale 0 no dia")

	_escrever_texto(TEST_PATH, "{\"classico\": {\"chave_dia\": \"2026-12-01\", \"melhor_dia\": 3")
	var truncado := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(truncado.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: JSON truncado vale 0 no dia")
	assert_eq(truncado.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1187: JSON truncado vale 0 na semana")

	_escrever_texto(TEST_PATH, "[30, \"2026-12-01\", \"2026-W49\"]")
	var array := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(array.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: array no lugar de secao vale 0")

	_escrever_secao_sem_campo(CLASSICO, 30, SEMANA_49, 30)
	var sem_campo := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(sem_campo.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: secao sem chave_dia vale 0")
	assert_eq(sem_campo.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1187: secao sem chave_dia e descartada inteira")

	_escrever_secao(CLASSICO, DIA_1, "30", SEMANA_49, 30)
	var tipo_errado := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(tipo_errado.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: melhor_dia String vale 0")
	assert_eq(tipo_errado.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1187: secao de tipo errado e descartada inteira")

	_escrever_secao(CLASSICO, DIA_1, 30, SEMANA_49, -4)
	var negativo := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(negativo.melhor_da_semana(CLASSICO, SEMANA_49), 0, "C1187: melhor_semana negativo vale 0")
	assert_eq(negativo.melhor_do_dia(CLASSICO, DIA_1), 0, "C1187: secao com negativo e descartada inteira")


# C1188 [mutacao]: modos isolados; registrar em classico nao altera puro nem tempo.
func test_c1188_modos_isolados_registrar_nao_altera_os_outros() -> void:
	var store := RecordePeriodoScript.new(TEST_PATH)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 50)
	assert_eq(store.melhor_do_dia(PURO, DIA_1), 0, "C1188: puro continua 0 apos registrar classico")
	assert_eq(store.melhor_da_semana(TEMPO, SEMANA_49), 0, "C1188: tempo continua 0 apos registrar classico")
	store.registrar(PURO, DIA_1, SEMANA_49, 5)
	store.registrar(TEMPO, DIA_1, SEMANA_49, 9)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 50, "C1188: classico segue 50 apos puro e tempo")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_49), 50, "C1188: semana do classico segue 50")
	assert_eq(store.melhor_do_dia(PURO, DIA_1), 5, "C1188: puro guarda o proprio 5")
	assert_eq(store.melhor_do_dia(TEMPO, DIA_1), 9, "C1188: tempo guarda o proprio 9")


# C1189 [mutacao]: registrar com pontos menor ou igual ao melhor do periodo nao rebaixa.
func test_c1189_registrar_nao_rebaixa_e_empate_mantem() -> void:
	var store := RecordePeriodoScript.new(TEST_PATH)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 30)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 30)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 30, "C1189: empate mantem 30 no dia")
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 12)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 30, "C1189: menor nao rebaixa o dia (segue 30)")
	assert_eq(store.melhor_da_semana(CLASSICO, SEMANA_49), 30, "C1189: menor nao rebaixa a semana (segue 30)")
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 31)
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 31, "C1189: maior sobe o dia para 31")


# C1190: o pre_run isola o caminho padrao do store; a suite nao grava o user:// real.
func test_c1190_suite_nao_cria_arquivo_do_store_em_user_real() -> void:
	assert_ne(RecordePeriodoScript.caminho_padrao(), CAMINHO_REAL, "C1190: caminho padrao isolado pelo pre_run")
	var store := RecordePeriodoScript.new()
	assert_ne(store.caminho, CAMINHO_REAL, "C1190: store sem caminho cai no isolado")
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 3)
	assert_true(FileAccess.file_exists(store.caminho), "C1190: gravou no caminho isolado")
	_assert_caminho_real_intacto("C1190")


# C1247: limpar numa instancia ja carregada zera o cache; registrar depois grava so a partida nova.
func test_c1247_limpar_em_instancia_carregada_nao_regrava_o_apagado() -> void:
	var store := RecordePeriodoScript.new(TEST_PATH)
	store.registrar(CLASSICO, DIA_1, SEMANA_49, 40)
	store.limpar()
	assert_false(FileAccess.file_exists(TEST_PATH), "C1247: limpar apaga o arquivo")
	assert_eq(store.melhor_do_dia(CLASSICO, DIA_1), 0, "C1247: cache zerado depois do limpar")
	store.registrar(PURO, DIA_1, SEMANA_49, 6)
	var novo := RecordePeriodoScript.new(TEST_PATH)
	assert_eq(novo.melhor_do_dia(CLASSICO, DIA_1), 0, "C1247: classico apagado nao volta no arquivo")
	assert_eq(novo.melhor_do_dia(PURO, DIA_1), 6, "C1247: o arquivo tem so a partida nova")


func _limpar_arquivos() -> void:
	_apagar(TEST_PATH)
	_apagar(TEST_PATH + ".tmp")
	_apagar(RecordePeriodoScript.caminho_padrao())
	_apagar(RecordePeriodoScript.caminho_padrao() + ".tmp")


func _apagar(caminho: String) -> void:
	if FileAccess.file_exists(caminho):
		DirAccess.remove_absolute(caminho)


func _escrever_texto(caminho: String, texto: String) -> void:
	var f := FileAccess.open(caminho, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


# Escreve uma secao crua (sem validacao) em TEST_PATH para fixture de arquivo de tipo errado.
func _escrever_secao(modo: String, chave_dia: Variant, melhor_dia: Variant, chave_semana: Variant, melhor_semana: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(modo, "chave_dia", chave_dia)
	cfg.set_value(modo, "melhor_dia", melhor_dia)
	cfg.set_value(modo, "chave_semana", chave_semana)
	cfg.set_value(modo, "melhor_semana", melhor_semana)
	cfg.save(TEST_PATH)


# Secao sem a chave do dia (campo faltando): so os outros tres campos gravados.
func _escrever_secao_sem_campo(modo: String, melhor_dia: Variant, chave_semana: Variant, melhor_semana: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(modo, "melhor_dia", melhor_dia)
	cfg.set_value(modo, "chave_semana", chave_semana)
	cfg.set_value(modo, "melhor_semana", melhor_semana)
	cfg.save(TEST_PATH)


func _assert_caminho_real_intacto(rotulo: String) -> void:
	var existe := FileAccess.file_exists(CAMINHO_REAL)
	assert_eq(existe, _real_existed_before, "%s: existencia do recorde_periodo.cfg real inalterada" % rotulo)
	if existe and _real_existed_before:
		assert_eq(
			FileAccess.get_file_as_bytes(CAMINHO_REAL),
			_real_bytes_before,
			"%s: bytes do recorde_periodo.cfg real inalterados" % rotulo
		)
