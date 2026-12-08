extends GutTest

# f754 T4: apresentacao das 3 dicas por mecanica na Stage (power-up, racha, borda) e a flag das dicas (D4: `dicas_gravam_flag`
# ligado por padrao). A dica usa a peca da aula (`TutorialAula`) so com `aponta` no alvo do mundo real e a frase do JSON
# `assets/tutorial/dica_<mecanica>.json`; o jogo nao para. Os eventos entram pelo barramento da Stage (sem depender de fisica).
# O store da flag e um de caminho temporario (Global.opcoes trocado por teste e restaurado depois) e o espelho estatico de
# `TutorialFlag` e zerado por mecanica antes e depois de cada teste (C1855): flag gravada num teste nao pula a dica do seguinte.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_dicas.cfg"

var _opcoes_anteriores: OptionsStore = null
var _cor_original: Enums.COLOR


func before_each() -> void:
	_opcoes_anteriores = Global.opcoes
	_cor_original = Global.cor_gecko
	_preparar_ambiente()


# O que o before_each comum deixa pronto (store limpo, flags e espelho zerados); o C1855 o repete no meio do teste
func _preparar_ambiente() -> void:
	_limpar()
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = true
	Global.platforms = []
	Global.iniciado = false
	_zerar_espelho()


func after_each() -> void:
	get_tree().paused = false
	Global.iniciado = false
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = false
	Global.platforms = []
	Global.cor_gecko = _cor_original
	_zerar_espelho()
	_limpar()


# Reset do espelho estatico por mecanica (C1855): o mesmo no before_each e no after_each
func _zerar_espelho() -> void:
	TutorialFlag.limpar_espelho_mecanicas()  # C1855


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _semear(chave: String, valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(TEST_PATH)
	cfg.set_value("tutorial", chave, valor)
	cfg.save(TEST_PATH)


func _valor_no_cfg(chave: String) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK:
		return null
	if not cfg.has_section_key("tutorial", chave):
		return null
	return cfg.get_value("tutorial", chave)


func _chaves_no_cfg() -> Array[String]:
	var achadas: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK or not cfg.has_section("tutorial"):
		return achadas
	for chave in cfg.get_section_keys("tutorial"):
		achadas.append(chave)
	return achadas


# Stage em partida em curso com a aula ja vista (a dica abre) e o gerador de plataformas parado: so os eventos e as
# plataformas do teste valem. Nada espera frame depois do Play (a fisica real nao emite evento no meio do teste).
func _stage_em_curso() -> Node:
	_semear("visto", true)
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	(stage.get_node("ScrollLevel") as Node).set_physics_process(false)
	Global.platforms = []
	stage._on_Play_button_down()
	return stage


# Plataforma do mundo real em Global.platforms: `racha` (PlatformCrumble) ou `power_up` (item sobre ela)
func _plataforma(x: float, y: float, tipo: String) -> Platform:
	var pl: Platform = load("res://scenes/Platform.tscn").instantiate()
	if tipo == "racha":
		pl.definir_modificadores([PlatformCrumble.new()], null)
	add_child_autofree(pl)
	var forma := RectangleShape2D.new()
	forma.size = Vector2(120.0, 20.0)
	pl.shape.shape = forma
	pl.shape.position = Vector2.ZERO
	pl.global_position = Vector2(x, y)
	if tipo == "power_up":
		pl.tipo_power_up = &"camaleao"
	Global.platforms = [pl]
	return pl


func _dica(stage: Node) -> TutorialAula:
	return stage.tutorial_dica as TutorialAula


func _emitir(stage: Node, eventos: Array[StringName]) -> void:
	for evento in eventos:
		stage.tutorial_eventos.emitir(evento)


# Roteiro comum das 3 dicas: abre no `quando`, mostra a frase do JSON, fecha no `conclui`, grava a flag e nao reabre
func _provar_ciclo(stage: Node, mecanica: String, quando: StringName, conclui: StringName, frase: String) -> void:
	var dica := _dica(stage)
	assert_false(dica.visible, "%s: sem o evento a dica nao aparece" % mecanica)
	_emitir(stage, [quando])
	assert_true(dica.visible, "%s: a dica abre em %s" % [mecanica, quando])
	assert_eq(dica.frase.text, frase, "%s: a frase e a do JSON da dica" % mecanica)
	assert_true(dica.aponta.visible, "%s: o aponta esta sobre o alvo" % mecanica)
	assert_false(dica.pular.visible, "%s: a dica nao tem Pular" % mecanica)
	assert_false(dica.dedo.visible, "%s: a dica nao tem dedo" % mecanica)
	assert_false(stage.palco_montado(), "%s: a dica nao monta palco" % mecanica)
	assert_true(stage.tutorial_runner_ativo(), "%s: o runner da dica esta ativo" % mecanica)
	assert_null(_valor_no_cfg("dica_" + mecanica), "%s: a flag so grava ao concluir" % mecanica)
	_emitir(stage, [conclui])
	assert_false(dica.visible, "%s: a dica fecha em %s" % [mecanica, conclui])
	assert_false(stage.tutorial_runner_ativo(), "%s: sem passo ativo" % mecanica)
	assert_eq(_valor_no_cfg("dica_" + mecanica), true, "%s: grava tutorial/dica_%s" % [mecanica, mecanica])
	_emitir(stage, [quando])
	assert_false(dica.visible, "%s: a dica concluida nao reabre" % mecanica)
	assert_false(stage.tutorial_runner_ativo(), "%s: nao reabre nenhum runner" % mecanica)


func test_padrao_dicas_gravam_a_flag() -> void:
	var stage := await _stage_em_curso()
	assert_true(stage.dicas_gravam_flag, "D4: as dicas gravam a flag por padrao")
	assert_false(_dica(stage).visible, "menu/partida sem evento: a apresentacao da dica oculta")


func test_c1850_dica_power_up_abre_no_a_vista_fecha_no_conclui_grava_flag_e_nao_reabre() -> void:
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "power_up")
	_provar_ciclo(stage, "power_up", &"power_up_a_vista", &"pegou_power_up", "Pouse no item")


func test_c1851_dica_racha_abre_no_a_vista_fecha_no_conclui_grava_flag_e_nao_reabre() -> void:
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	_provar_ciclo(stage, "racha", &"racha_a_vista", &"saiu_da_que_racha", "Pule, vai cair")


func test_c1852_dica_borda_abre_no_perto_da_borda_fecha_no_conclui_grava_flag_e_nao_reabre() -> void:
	var stage := await _stage_em_curso()
	_provar_ciclo(stage, "borda", &"perto_da_borda", &"cruzou_a_borda", "Saia pela borda")


func test_aponta_da_dica_segue_a_plataforma_do_alvo_e_some_sem_alvo() -> void:
	var stage := await _stage_em_curso()
	var plataforma := _plataforma(180.0, 300.0, "racha")
	_emitir(stage, [&"racha_a_vista"])
	var aponta: TextureRect = _dica(stage).aponta
	assert_almost_eq(aponta.position.x + aponta.size.x / 2.0, 180.0, 1.0, "o aponta centra no alvo")
	assert_lt(aponta.position.y + aponta.size.y, plataforma.topo_global(), "o aponta fica acima da plataforma")
	var y_antes: float = aponta.position.y
	plataforma.global_position.y += 40.0
	stage._acompanhar_alvo_da_dica()
	assert_almost_eq(aponta.position.y, y_antes + 40.0, 1.0, "a plataforma desceu 40 px: o aponta a acompanha")
	Global.platforms = []
	stage._acompanhar_alvo_da_dica()
	assert_false(aponta.visible, "sem plataforma a vista o aponta some")
	Global.platforms = [plataforma]
	stage._acompanhar_alvo_da_dica()
	assert_true(aponta.visible, "a plataforma volta: o aponta volta")


func test_aponta_da_dica_de_borda_fica_na_lateral_oposta_ao_gecko() -> void:
	var stage := await _stage_em_curso()
	stage.player.global_position = Vector2(30.0, 400.0)
	_emitir(stage, [&"perto_da_borda"])
	var aponta: TextureRect = _dica(stage).aponta
	assert_gt(aponta.position.x + aponta.size.x / 2.0, 180.0, "gecko na esquerda: o aponta fica na lateral direita")
	stage.player.global_position = Vector2(330.0, 400.0)
	stage._acompanhar_alvo_da_dica()
	assert_lt(aponta.position.x + aponta.size.x / 2.0, 180.0, "gecko na direita: o aponta fica na lateral esquerda")


func test_dica_fica_escondida_na_pausa_e_volta_ao_retomar() -> void:
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(_dica(stage).visible, "fixture: dica aberta")
	assert_true(stage._pausar(), "fixture: a pausa abriu")
	assert_false(_dica(stage).visible, "pausada: a dica fica escondida")
	assert_true(stage.tutorial_runner_ativo(), "a pausa nao fecha a dica")
	stage._retomar()
	assert_true(_dica(stage).visible, "retomou: a dica volta")


# C1853 [mutacao] (D7 da f753): com a aula aberta a dica nao abre nem consome o evento; fechada a aula, a dica abre
func test_c1853_dica_nao_abre_com_a_aula_aberta_e_abre_depois_que_ela_fecha() -> void:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	(stage.get_node("ScrollLevel") as Node).set_physics_process(false)
	Global.platforms = []
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "fixture: a aula abre na 1a partida")
	_emitir(stage, [&"racha_a_vista"])
	assert_false(_dica(stage).visible, "C1853: aula aberta: a dica nao aparece")
	assert_false((stage._runners_dica["racha"] as TutorialRunner).aberto(), "C1853: aula aberta: o runner da dica nao abre")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_false(stage.aula_aberta(), "fixture: a aula fechou")
	_plataforma(180.0, 300.0, "racha")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(_dica(stage).visible, "C1853: fechada a aula a dica abre")
	assert_eq(_dica(stage).frase.text, "Pule, vai cair", "C1853: com a frase da dica")


# C1854 [mutacao]: o jogo nao para durante a dica: tempo da partida, dificuldade e power-up seguem contando, a arvore nao
# pausa, o mundo nao e suspenso e o scroll do modo segue
func test_c1854_o_jogo_nao_para_durante_a_dica() -> void:
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	var power_up := PowerUp.new()
	power_up.nome = &"fake_dica"
	power_up.duracao = 10.0
	stage.power_up_estado.coletar(power_up)
	_emitir(stage, [&"racha_a_vista"])
	assert_true(_dica(stage).visible, "fixture: dica aberta")
	var tempo_antes: float = stage.tempo_partida
	var dificuldade_antes: float = stage.dificuldade._segundos
	stage._physics_process(0.25)
	assert_almost_eq(stage.tempo_partida, tempo_antes + 0.25, 0.0001, "C1854: o relogio da partida segue durante a dica")
	assert_almost_eq(stage.dificuldade._segundos, dificuldade_antes + 0.25, 0.0001, "C1854: a dificuldade segue durante a dica")
	assert_almost_eq(stage.power_up_estado.restante(), 9.75, 0.0001, "C1854: o power-up segue contando durante a dica")
	assert_false(get_tree().paused, "C1854: a arvore nao pausa")
	assert_eq(Engine.time_scale, 1.0, "C1854: a escala de tempo nao muda")
	assert_false(stage.palco_montado(), "C1854: o mundo nao e suspenso")
	assert_true(stage.player.is_physics_processing(), "C1854: o gecko segue na fisica")
	assert_eq(stage.player.fator_scroll_forcado, stage.regra.fator_scroll_forcado(), "C1854: o scroll do modo segue")


# C1855 [mutacao]: o espelho estatico de `TutorialFlag` e zerado no before_each comum. O 1o teste grava a flag da racha (e
# liga o espelho); o 2o, na mesma mecanica e logo depois, ainda ve a dica abrir
func test_c1855_a_dica_racha_grava_a_flag_e_liga_o_espelho() -> void:
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	_emitir(stage, [&"racha_a_vista", &"saiu_da_que_racha"])
	assert_eq(_valor_no_cfg("dica_racha"), true, "fixture: a dica concluiu e gravou")
	assert_true(TutorialFlag.new(OptionsStore.new("user://naoexiste_tutorial/x.cfg")).visto_mecanica("racha"), "fixture: o espelho estatico ficou ligado")


# Autossuficiente (nao depende da ordem nem de `-gunit_test_name`): grava a flag, passa pelo preparo comum do before_each e
# abre uma Stage nova na mesma mecanica
func test_c1855_b_espelho_zerado_no_before_each_a_dica_racha_abre_de_novo() -> void:
	var anterior := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	_emitir(anterior, [&"racha_a_vista", &"saiu_da_que_racha"])
	assert_eq(_valor_no_cfg("dica_racha"), true, "fixture: a dica gravou a flag e ligou o espelho")
	remove_child(anterior)
	anterior.free()
	Global.iniciado = false
	_preparar_ambiente()
	var stage := await _stage_em_curso()
	_plataforma(180.0, 300.0, "racha")
	_emitir(stage, [&"racha_a_vista"])
	assert_true(stage.tutorial_runner_ativo(), "C1855: flag gravada no teste anterior nao pula a dica deste")
	assert_true(_dica(stage).visible, "C1855: a dica aparece")


# C1857 [mutacao]: `?tutorial=visto` com `dicas_gravam_flag = true` suprime as 3 dicas e nao grava nada
func test_c1857_dicas_gravam_flag_com_tutorial_visto_suprime_as_3_dicas_e_nao_grava() -> void:
	Global.aplicar_modo_tutorial("visto", true)
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	(stage.get_node("ScrollLevel") as Node).set_physics_process(false)
	Global.platforms = []
	assert_true(stage.dicas_gravam_flag, "fixture: a chave das dicas esta ligada")
	stage._on_Play_button_down()
	assert_true(stage.started, "fixture: a partida iniciou")
	assert_false(stage.aula_ativa, "fixture: a aula nao abre")
	for par: Array in [[&"power_up_a_vista", &"pegou_power_up"], [&"racha_a_vista", &"saiu_da_que_racha"], [&"perto_da_borda", &"cruzou_a_borda"]]:
		_emitir(stage, [par[0]])
		assert_false(_dica(stage).visible, "C1857: %s: nenhuma dica aparece com ?tutorial=visto" % par[0])
		assert_false(stage.tutorial_runner_ativo(), "C1857: %s: nenhum runner abre" % par[0])
		_emitir(stage, [par[1]])
	assert_eq(_chaves_no_cfg().size(), 0, "C1857: nada gravado em tutorial")
