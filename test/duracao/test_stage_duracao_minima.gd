extends GutTest

# f722 T1: menor partida plausivel do gecko, medida na Stage real (sem mudar producao).
# `duration_ms` enviado ao ranking = `roundi(tempo_partida * 1000.0)` (Stage.gd, `_registrar_no_ranking`); `tempo_partida`
# so soma o delta da fisica com a partida iniciada (60 ticks/s, `project.godot` sem `physics_ticks_per_second`) e o envio
# so existe com `pontos > 0`, sempre depois da derrota. Cada execucao: Play, segurar `jump` (+ direcao) ate o 1o ponto
# real, soltar/mudar a direcao e esperar a derrota. A medida e determinista (delta fixo), nao depende do relogio de parede.
# O piso: 70% do menor `duration_ms` medido, arredondado a 100 ms e nunca acima de 1000 ms. Menor medido: 1667 ms (Classico,
# Tempo e Puro) e 1767 ms (Diario), com JUMP_POWER -520.
# Roda fora da suite principal: o `.verify.mjs` abre um processo por grupo (sufixo `_g1`, `_g2`, `_g3` no nome do teste) com
# `--fixed-fps 60`, 1 quadro por tick. Teste sem sufixo de grupo nao roda, e o `.verify.mjs` reprova pela contagem.
# Nao acelerar por `Engine.physics_ticks_per_second`/`time_scale`: `ReachableColors.tempo_de_pulo` le a taxa e o jogo mudaria.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const PISO_MS := 1000
const SEMENTES := 8
const POLITICAS := 12
const LIMITE_TICKS := 1500
const DIRECOES := ["", "ui_left", "ui_right"]
# Zen nao tem derrota nem envio ao ranking (reposiciona o gecko ao cair; `_registrar_no_ranking` so envia com derrota)
const MODOS_SEM_PARTIDA_ENVIADA := [GameModes.ID_ZEN]

# Stage da partida anterior, fora da arvore: segura as texturas no cache ate a proxima nascer (ver `_jogar`)
var _stage_anterior: Node = null


func _soltar_stage_anterior() -> void:
	if _stage_anterior != null:
		_stage_anterior.free()
		_stage_anterior = null


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	_soltar_stage_anterior()
	Input.action_release("jump")
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.dia_inicial = ModoDiaInicial.SEM_OVERRIDE
	randomize()
	Global.platforms = []
	Global.iniciado = false


# Uma partida: `antes` = direcao segurada ate o 1o ponto, `depois` = direcao apos ele; `solta` solta o pulo ao pontuar
# `teto_ticks`: uma partida que passa do menor tick de derrota ja medido nao pode ser a menor, entao e cortada
func _jogar(
	modo: StringName, semente: int, indice: int, antes: String, depois: String, solta: bool, teto_ticks: int
) -> Dictionary:
	Global.set_modo_jogo(modo, false)
	# O sorteio de cor do pouso usa o RNG global: semeado, a mesma execucao repete o mesmo tempo
	seed(semente)
	var stage: Node = load(STAGE_SCENE).instantiate()
	if modo == GameModes.ID_DIARIO:
		# Dia UTC forcado e distinto por execucao: o Diario so deixa uma tentativa por dia e a fase vem da data
		Global.dia_inicial = 20000 + (semente - 1) * POLITICAS + indice + 1
	else:
		stage.semente_partida = semente
	add_child_autofree(stage)
	_soltar_stage_anterior()
	await wait_process_frames(2)
	stage._on_Play_button_down()
	Input.action_press("jump")
	if antes != "":
		Input.action_press(antes)
	var tick_ponto: int = -1
	var tick_derrota: int = -1
	for tick in range(teto_ticks):
		await get_tree().physics_frame
		if tick_ponto < 0 and stage.points >= 1:
			tick_ponto = tick
			if solta:
				Input.action_release("jump")
			if depois != antes:
				if antes != "":
					Input.action_release(antes)
				if depois != "":
					Input.action_press(depois)
		if stage.player.is_end():
			tick_derrota = tick
			break
	var resultado := {
		"semente": semente,
		"antes": antes,
		"depois": depois,
		"solta": solta,
		"pontos": stage.points,
		"tick_ponto": tick_ponto,
		"tick_derrota": tick_derrota,
		"duracao_ms": roundi(stage.tempo_partida * 1000.0),
	}
	Input.action_release("jump")
	Input.action_release("ui_left")
	Input.action_release("ui_right")
	remove_child(stage)
	_stage_anterior = stage
	await get_tree().process_frame
	Global.platforms = []
	Global.iniciado = false
	return resultado


# Varre sementes x direcoes (antes/depois) x soltar-ou-nao; a menor `duration_ms` entre as partidas que pontuaram
# (`pontos > 0`, as unicas enviadas) e terminaram em derrota. `enviaveis` conta as que fecharam dentro do teto de ticks
# (a partida cortada pelo teto nao pode ser a menor e nao entra na conta)
func _medir_modo(modo: StringName, primeira: int, ultima: int) -> Dictionary:
	var politicas: Array = []
	for antes in DIRECOES:
		for depois in DIRECOES:
			politicas.append([antes, depois, true])
		politicas.append([antes, antes, false])
	assert_eq(politicas.size(), POLITICAS, "politicas por semente (o dia do Diario depende da conta)")
	var execucoes: int = 0
	var enviaveis: int = 0
	var menor: Dictionary = {}
	var teto: int = LIMITE_TICKS
	var simuladas: int = 0
	for semente in range(primeira, ultima + 1):
		var sem_ponto := {}
		for indice in range(politicas.size()):
			var p: Array = politicas[indice]
			execucoes += 1
			# Politicas com o mesmo `antes` so diferem depois do 1o ponto: se ele nao veio, a partida seria a mesma, tick a
			# tick. O Diario joga todas: la cada execucao e outro dia, logo outra fase
			if sem_ponto.has(p[0]) and modo != GameModes.ID_DIARIO:
				continue
			var r: Dictionary = await _jogar(modo, semente, indice, p[0], p[1], p[2], teto)
			simuladas += 1
			if int(r["tick_ponto"]) < 0:
				sem_ponto[p[0]] = true
			if int(r["pontos"]) > 0 and int(r["tick_derrota"]) >= 0:
				enviaveis += 1
				if menor.is_empty() or int(r["duracao_ms"]) < int(menor["duracao_ms"]):
					menor = r
					teto = int(r["tick_derrota"]) + 1
	print("MEDIDA modo=%s sementes=%d-%d execucoes=%d simuladas=%d enviaveis=%d menor=%s" % [modo, primeira, ultima, execucoes, simuladas, enviaveis, menor])
	return {"execucoes": execucoes, "enviaveis": enviaveis, "menor": menor}


func _afirmar_piso(id: String, modo: StringName, primeira: int = 1, ultima: int = SEMENTES) -> void:
	var medida: Dictionary = await _medir_modo(modo, primeira, ultima)
	assert_gt(int(medida["enviaveis"]), 0, "%s %s: nenhuma partida com pontos > 0 e derrota (medicao vazia)" % [id, modo])
	var menor_ms: int = int(medida["menor"].get("duracao_ms", 0))
	assert_gte(
		menor_ms,
		PISO_MS,
		"%s %s: menor duration_ms medida (%d) abaixo do piso %d" % [id, modo, menor_ms, PISO_MS]
	)


func test_c1430_classico_menor_partida_com_pontos_dura_o_piso_g1() -> void:
	await _afirmar_piso("C1430", GameModes.ID_CLASSICO)


func test_c1431_tempo_menor_partida_com_pontos_dura_o_piso_g2() -> void:
	await _afirmar_piso("C1431", GameModes.ID_TEMPO)


func test_c1432_puro_menor_partida_com_pontos_dura_o_piso_g3() -> void:
	await _afirmar_piso("C1432", GameModes.ID_PURO)


# O Diario joga o dobro de partidas dos outros (nada se repete): metade das sementes em cada um dos grupos mais curtos
func test_c1432_diario_primeira_metade_menor_partida_dura_o_piso_g1() -> void:
	@warning_ignore("integer_division")
	await _afirmar_piso("C1432", GameModes.ID_DIARIO, 1, SEMENTES / 2)


func test_c1432_diario_segunda_metade_menor_partida_dura_o_piso_g2() -> void:
	@warning_ignore("integer_division")
	await _afirmar_piso("C1432", GameModes.ID_DIARIO, SEMENTES / 2 + 1, SEMENTES)


func test_c1432_zen_e_declarado_sem_partida_enviada_g3() -> void:
	# Modo inaplicavel declarado, nao omitido: o Zen nunca envia partida (sem derrota), logo nao tem piso de duracao
	var modo_zen := GameModes.de_id(GameModes.ID_ZEN)
	assert_eq(modo_zen.id, GameModes.ID_ZEN, "C1432: o Zen existe no registro")
	assert_true(MODOS_SEM_PARTIDA_ENVIADA.has(modo_zen.id), "C1432: Zen declarado sem partida enviada")
	assert_false(GameModes.lista().filter(func(m: GameMode) -> bool: return m.id == GameModes.ID_ZEN).is_empty())
