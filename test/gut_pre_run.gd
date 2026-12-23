extends GutHookScript

# Pre-run do GUT (.gutconfig.json), antes de qualquer teste. Troca o `Global.pontuacao` do autoload por um
# ScoreKeeper sem ligacao ao store de producao: nenhum teste grava o user://best_score.cfg real.

const OPTIONS_TEST_PATH := "user://options_test_suite.cfg"
const DIARIO_TEST_PATH := "user://desafio_diario_test_suite.cfg"
const RECORDE_PERIODO_TEST_PATH := "user://recorde_periodo_test_suite.cfg"
const ENVIO_DIARIO_TEST_PATH := "user://ranking_envio_diario_test_suite.cfg"
const APELIDO_TEST_PATH := "user://ranking_apelido_test_suite.cfg"
const REGISTRO_PARTIDAS_TEST_PATH := "user://registro_partidas_test_suite.json"
const RegistroPartidasScript := preload("res://scripts/RegistroPartidas.gd")
const EnvioDiarioScript := preload("res://scripts/EnvioDiarioStore.gd")
const ApelidoScript := preload("res://scripts/RankingApelidoStore.gd")
const DiarioStoreScript := preload("res://scripts/DesafioDiarioStore.gd")
const RecordePeriodoScript := preload("res://scripts/RecordePeriodoStore.gd")


func run():
	# Antes do options store: usar_options_store escolhe o keeper do modo e nao pode religar ao store real.
	Global.isolar_recordes()
	# Opcoes: o Global le o user://options.cfg real no boot (so leitura); aqui o store vira um de caminho temporario
	# (sem arquivo = volumes 1.0, reaplicados nos buses), entao nenhum teste grava o arquivo real.
	DirAccess.remove_absolute(OPTIONS_TEST_PATH)
	Global.usar_options_store(OptionsStore.new(OPTIONS_TEST_PATH))
	# Diario (T3): mesmo padrao do options — o caminho padrao do store do dia vira um de teste; nenhum
	# teste grava o user://desafio_diario.cfg real (vale tambem quando T6 ligar a Stage sem caminho injetado).
	DirAccess.remove_absolute(DIARIO_TEST_PATH)
	DiarioStoreScript.isolar_caminho_padrao(DIARIO_TEST_PATH)
	# Melhores de periodo (T3): mesmo padrao do diario — o caminho padrao vira um de teste; nenhum teste grava
	# o user://recorde_periodo.cfg real.
	DirAccess.remove_absolute(RECORDE_PERIODO_TEST_PATH)
	RecordePeriodoScript.isolar_caminho_padrao(RECORDE_PERIODO_TEST_PATH)
	# Dia do ultimo envio do Diario ao ranking (T6): mesmo padrao; nenhum teste grava o arquivo real.
	DirAccess.remove_absolute(ENVIO_DIARIO_TEST_PATH)
	EnvioDiarioScript.isolar_caminho_padrao(ENVIO_DIARIO_TEST_PATH)
	# Apelido local do ranking (f671): mesmo padrao; nenhum teste grava o user://ranking_apelido.cfg real.
	DirAccess.remove_absolute(APELIDO_TEST_PATH)
	DirAccess.remove_absolute(APELIDO_TEST_PATH + ".tmp")
	ApelidoScript.isolar_caminho_padrao(APELIDO_TEST_PATH)
	# Registro local de partidas: mesmo padrao; nenhum teste grava o user://registro_partidas.json real.
	DirAccess.remove_absolute(REGISTRO_PARTIDAS_TEST_PATH)
	DirAccess.remove_absolute(REGISTRO_PARTIDAS_TEST_PATH + ".tmp")
	RegistroPartidasScript.isolar_caminho_padrao(REGISTRO_PARTIDAS_TEST_PATH)
	# Ranking online (T5): o RankingService ja nasce DESLIGADO sob GUT (decisor de desligamento, antes de ler o
	# arquivo local), entao nenhuma suite cria sessao anonima, fila ou conexao. Defesa extra: sem client no addon.
	ChumGames.configure(null)
	# Janela da suite com area visivel fixa em 360x640 (content_scale_aspect KEEP): cena instanciada na raiz
	# le altura e layout de VisibleArea e nao depende do tamanho da janela headless.
	var raiz := Engine.get_main_loop().root as Window
	raiz.content_scale_size = Vector2i(360, 640)
	raiz.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
