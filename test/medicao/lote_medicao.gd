extends GutTest

# Lote de medicao do bot na Stage real, fora da suite principal (subpasta; prefixo `lote_`). Rodar por
# `node test/medicao/rodar-lote.mjs`, que passa a tarefa por variavel de ambiente (o GUT recusa argumento de usuario).
# Modo `fatia`: joga as sementes LOTE_DE..LOTE_ATE de um perfil numa curva e grava as partidas cruas.
# Modo `juntar`: le as fatias e grava o JSON final, agregado por EstatisticasMedicao.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const CURVA_PADRAO := "res://ressources/curva_dificuldade.tres"
const PASTA_PADRAO := "res://export/medicao/"
# 240 s simulados a 60 ticks por segundo
const TETO_TICKS := 14400
const MECANICAS: Array[StringName] = [
	PlatformModifiers.PLATAFORMAS_MENORES,
	PlatformModifiers.PLATAFORMAS_QUE_CAEM,
	PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR,
	PlatformModifiers.SPEED_POR_LINHA,
	PlatformModifiers.MOVIMENTO_SENO,
	PlatformModifiers.MOVIMENTO_VAI_E_VEM,
	PlatformModifiers.PLATAFORMAS_QUE_PISCAM,
]


func before_all() -> void:
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = true
	Global.sem_derrota = false
	Global.cor_livre = false
	Global.progresso_inicial = 0.0


func test_lote() -> void:
	var modo := OS.get_environment("LOTE_MODO")
	if modo == "fatia":
		await _fatia()
	elif modo == "juntar":
		_juntar()
	else:
		fail_test("LOTE_MODO ausente: rode por test/medicao/rodar-lote.mjs")


func _pasta() -> String:
	var pasta := OS.get_environment("LOTE_PASTA")
	return PASTA_PADRAO if pasta == "" else pasta.trim_suffix("/") + "/"


func _jogar(curva: DifficultyCurve, perfil: StringName, semente: int, parametros: Dictionary) -> Dictionary:
	Global.platforms = []
	Global.iniciado = false
	Global.pontuacao = ScoreKeeper.new()
	Global.cor_gecko = Global.cor_inicial_efetiva()
	# O sorteio de cor do pouso usa a RNG global: semeada, a mesma semente repete a partida em qualquer fatia
	seed(semente)
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.semente_partida = semente
	stage.curva_dificuldade = curva
	add_child(stage)
	await wait_process_frames(2)
	var bot := BotJogador.new(perfil, semente)
	bot.definir_parametros(parametros, semente)
	var resultado: Dictionary = await bot.jogar(stage, TETO_TICKS)
	resultado["forma"] = bot.forma
	stage.queue_free()
	await wait_process_frames(2)
	resultado["curva"] = curva.identificador
	resultado["perfil"] = String(perfil)
	resultado["semente"] = semente
	return resultado


func _fatia() -> void:
	var inicio: int = Time.get_ticks_msec()
	var caminho := OS.get_environment("LOTE_CURVA")
	var curva: DifficultyCurve = load(CURVA_PADRAO if caminho == "" else caminho)
	var perfil := StringName(OS.get_environment("LOTE_PERFIL"))
	var de := int(OS.get_environment("LOTE_DE"))
	var ate := int(OS.get_environment("LOTE_ATE"))
	var parametros: Dictionary = BotJogador.PERFIS[perfil].duplicate()
	# Calibracao: atraso e erro podem ser trocados sem editar o perfil
	if OS.get_environment("LOTE_ATRASO") != "":
		parametros["atraso_ticks"] = int(OS.get_environment("LOTE_ATRASO"))
	if OS.get_environment("LOTE_ERRO") != "":
		parametros["erro_mira_px"] = float(OS.get_environment("LOTE_ERRO"))
	if OS.get_environment("LOTE_FORMA") != "":
		parametros["forma_desvio"] = float(OS.get_environment("LOTE_FORMA"))
	var partidas: Array = []
	var ticks := 0
	for semente in range(de, ate + 1):
		var r: Dictionary = await _jogar(
			curva, perfil, semente, parametros
		)
		ticks += int(r["ticks"])
		partidas.append(r)
	var segundos: float = (Time.get_ticks_msec() - inicio) / 1000.0
	var nome := "parte-%s-%s-%05d-%05d.json" % [curva.identificador, perfil, de, ate]
	_gravar(
		_pasta() + nome,
		{
			"commit": OS.get_environment("LOTE_COMMIT"),
			"sujo": OS.get_environment("LOTE_SUJO") == "1",
			"curva": curva.identificador,
			"estagios_da_curva": curva.estagios.size(),
			"perfil": String(perfil),
			"parametros": parametros,
			"sementes": [de, ate],
			"teto_ticks": TETO_TICKS,
			"ticks": ticks,
			"duracao_lote_s": segundos,
			"partidas": partidas,
		}
	)
	assert_eq(partidas.size(), ate - de + 1, "uma partida por semente")
	var pontos: Array = partidas.map(func(p: Dictionary) -> int: return p["pontos"])
	gut.p(
		"LOTE %s n=%d mediana=%.1f melhor=%d cortadas=%d ticks=%d em %.1f s (%.0f ticks/s)"
		% [
			nome,
			partidas.size(),
			EstatisticasMedicao.mediana(pontos),
			pontos.max(),
			partidas.filter(func(p: Dictionary) -> bool: return p["cortada"]).size(),
			ticks,
			segundos,
			ticks / maxf(segundos, 0.001),
		]
	)


func _juntar() -> void:
	var pasta := _pasta()
	var arquivos: Array = Array(DirAccess.get_files_at(pasta)).filter(
		func(a: String) -> bool: return a.begins_with("parte-") and a.ends_with(".json")
	)
	arquivos.sort()
	assert_gt(arquivos.size(), 0, "ha fatias para juntar em %s" % pasta)
	var partidas: Array = []
	var universos: Dictionary = {}
	var lotes: Dictionary = {}
	var repetidas: Array = []
	var vistas: Dictionary = {}
	var commits: Dictionary = {}
	var sujo := false
	for arquivo: String in arquivos:
		var parte: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(pasta + arquivo))
		var curva := String(parte["curva"])
		var perfil := String(parte["perfil"])
		commits[parte["commit"]] = true
		sujo = sujo or bool(parte["sujo"])
		universos[curva] = {"estagios": int(parte["estagios_da_curva"]), "mecanicas": MECANICAS}
		var chave := "%s/%s" % [curva, perfil]
		if not lotes.has(chave):
			lotes[chave] = {
				"curva": curva, "perfil": perfil, "parametros": parte["parametros"],
				"sementes": [], "n": 0, "ticks": 0, "duracao_lote_s": 0.0,
			}
		var lote: Dictionary = lotes[chave]
		assert_eq(str(lote["parametros"]), str(parte["parametros"]), "%s: mesmos parametros em toda fatia" % arquivo)
		lote["sementes"].append(parte["sementes"])
		lote["ticks"] += int(parte["ticks"])
		lote["duracao_lote_s"] += float(parte["duracao_lote_s"])
		for partida: Dictionary in parte["partidas"]:
			var id := "%s/%d" % [chave, int(partida["semente"])]
			if vistas.has(id):
				repetidas.append(id)
			vistas[id] = true
			lote["n"] += 1
			partidas.append(partida)
	assert_eq(repetidas.size(), 0, "nenhuma semente contada duas vezes: %s" % str(repetidas.slice(0, 3)))
	assert_eq(commits.size(), 1, "as fatias sao do mesmo commit: %s" % str(commits.keys()))
	if not repetidas.is_empty():
		return
	var saida := pasta + "medicao.json"
	_gravar(
		saida,
		{
			"commit": commits.keys()[0],
			"sujo": sujo,
			"teto_ticks": TETO_TICKS,
			"lotes": lotes.values(),
			"resultados": EstatisticasMedicao.agregar(partidas, universos),
		}
	)
	gut.p("LOTE juntado: %d partidas em %s" % [partidas.size(), saida])


func _gravar(caminho: String, dados: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(caminho.get_base_dir())
	var arquivo := FileAccess.open(caminho, FileAccess.WRITE)
	assert_not_null(arquivo, "arquivo de saida aberto: %s" % caminho)
	if arquivo == null:
		return
	arquivo.store_string(JSON.stringify(dados, "\t"))
	arquivo.close()
