extends GutTest

# f753 T6 / f754 T3: a Stage liga o runner da aula (`primeira_partida`) ao barramento de eventos (ADR 0019) e
# apresenta a aula (palco + pecas). A aula usa a regra do Zen do inicio ate a conclusao ou o Pular; flags gravadas em
# `user://` de um arquivo temporario (Global.opcoes trocado por teste e restaurado depois). Os eventos de jogo entram pelo
# barramento da Stage (`tutorial_eventos.emitir`), sem depender de fisica; `Global.toque_detectado` forcado por teste (a aula
# so abre com toque, D2 b) e o `check` de cada passo avancado pelo relogio da Stage (`avancar_check`).
const STAGE_SCENE := "res://scenes/Stage.tscn"
const TEST_PATH := "user://test_stage_tutorial_aula.cfg"
const AULA_ATE_SUBIR: Array[StringName] = [
	&"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up", &"pousou_na_cor",
	&"pousou_na_cor", &"pousou_na_cor"
]
# Variante (cor) do gecko de cada passo, na ordem do JSON (`variante` do ator gecko do `palco`)
const COR_DOS_PASSOS: Array[int] = [
	Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, Enums.COLOR.AMARELO,
	Enums.COLOR.VERDE, Enums.COLOR.AZUL, Enums.COLOR.AMARELO, Enums.COLOR.AZUL, Enums.COLOR.VERMELHO, Enums.COLOR.AZUL,
]

var _opcoes_anteriores: OptionsStore = null
var _cor_original: Enums.COLOR


func before_each() -> void:
	_limpar()
	Global.iniciado = false
	_opcoes_anteriores = Global.opcoes
	_cor_original = Global.cor_gecko
	Global.usar_options_store(OptionsStore.new(TEST_PATH))
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = true
	Global.platforms = []


func after_each() -> void:
	_soltar_acoes()
	get_tree().paused = false
	Global.iniciado = false
	Global.usar_options_store(_opcoes_anteriores)
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.toque_detectado = false
	Global.platforms = []
	Global.cor_gecko = _cor_original
	_limpar()


func _limpar() -> void:
	for p in [TEST_PATH, TEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _novo_stage() -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	return stage


# Libera a Stage no meio do teste e zera o estado de partida que ela deixou (para a Stage seguinte do mesmo teste)
func _liberar(stage: Node) -> void:
	remove_child(stage)
	stage.free()
	Global.iniciado = false
	Global.tutorial_visto_espelho = false
	Global.tutorial_forcado_visto = false
	Global.platforms = []


func _semear(chave: String, valor: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(TEST_PATH)
	cfg.set_value("tutorial", chave, valor)
	cfg.save(TEST_PATH)


func _valor_no_cfg(chave: String) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK:
		return null
	return cfg.get_value("tutorial", chave, null)


func _chaves_de_dica_no_cfg() -> Array[String]:
	var achadas: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK or not cfg.has_section("tutorial"):
		return achadas
	for chave in cfg.get_section_keys("tutorial"):
		if chave.begins_with("dica_"):
			achadas.append(chave)
	return achadas


func _perder(stage: Node) -> void:
	var player = stage.get_node("Node2D/Player")
	player.jumping = false
	stage._on_CheckPlayer_body_exited(player)


# Cada evento entra e o relogio da Stage vence o `check` pendente (a troca de palco), como o jogo real entre dois eventos
func _emitir(stage: Node, eventos: Array[StringName]) -> void:
	for evento in eventos:
		stage.tutorial_eventos.emitir(evento)
		stage.avancar_check(stage.DURACAO_CHECK_S)


func _frase(stage: Node) -> String:
	return (stage.tutorial_aula as TutorialAula).frase.text


func test_c1774_aula_cair_reposiciona_sem_derrota_sem_game_over_e_sem_recorde() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_ativa, "controle: 1a partida em Classico abre a aula")
	assert_true(stage.regra is ZenRule, "controle: a regra efetiva da aula e a do Zen")
	var melhor_antes: int = Global.get_best_score()
	var ultima_antes: int = Global.get_last_score()
	_perder(stage)
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "aula: cair nao derrota")
	assert_false(stage.player.is_end(), "o gecko segue vivo")
	assert_ne(stage.animation.current_animation, "lose_animation", "sem animacao de game over")
	assert_eq(Global.get_best_score(), melhor_antes, "sem recorde gravado")
	assert_eq(Global.get_last_score(), ultima_antes, "sem ultima pontuacao gravada")


func test_c1775_mundo_parado_ate_o_fim_da_aula_e_depois_a_regra_do_modo_volta() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var scroll_level: ScrollLevel = stage.get_node("ScrollLevel") as ScrollLevel
	assert_eq(stage.player.fator_scroll_forcado, 0.0, "aula: mundo parado no Player")
	assert_eq(scroll_level.fator_forcado, 0.0, "aula: mundo parado no ScrollLevel")
	_emitir(stage, AULA_ATE_SUBIR)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "controle: o passo subir ativou")
	assert_true(stage.regra is ZenRule, "no passo subir a regra segue a do Zen (D5)")
	assert_eq(stage.player.fator_scroll_forcado, 0.0, "no passo subir o mundo segue parado no Player")
	assert_eq(scroll_level.fator_forcado, 0.0, "no passo subir o mundo segue parado no ScrollLevel")
	_perder(stage)
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "no passo subir cair reposiciona (Zen)")
	_emitir(stage, [&"pousou_na_cor"])
	assert_false(stage.regra is ZenRule, "concluida a aula a regra volta a do modo")
	assert_eq(stage.player.fator_scroll_forcado, 1.0, "a tela desce (fator do Classico) no Player")
	assert_eq(scroll_level.fator_forcado, 1.0, "a tela desce (fator do Classico) no ScrollLevel")
	_perder(stage)
	assert_eq(stage.ultimo_estado["state"], GameState.STATE_LOST, "depois da aula cair e derrota de verdade")


func test_c1776_concluir_a_aula_grava_visto() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	assert_null(_valor_no_cfg("visto"), "antes do ultimo passo concluir nada foi gravado")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(_valor_no_cfg("visto"), true, "pousou_na_cor no passo subir conclui a aula e grava tutorial/visto")
	assert_false(stage.aula_ativa, "aula encerrada")
	assert_false(stage.tutorial_runner_ativo(), "sem passo ativo depois da aula")


func test_c1776_abandonar_a_aula_no_meio_nao_grava() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou"])
	_perder(stage)
	_liberar(stage)
	assert_null(_valor_no_cfg("visto"), "abandonar a aula no meio nao grava tutorial/visto")


# Inicia a partida no modo pedido (Stage nova) e devolve o que a aula fez: aula ligada, runner criado e regra trocada
func _jogar_no_modo(modo: StringName) -> Dictionary:
	Global.set_modo_jogo(modo, false)
	var stage := await _novo_stage()
	var regra_do_modo: GameModeRule = stage.regra
	stage._on_Play_button_down()
	var achado := {
		"iniciou": stage.started,
		"aula": stage.aula_ativa,
		"runner": stage._runner_aula != null,
		"regra_trocada": stage.regra != regra_do_modo,
	}
	_liberar(stage)
	return achado


func test_c1777_aula_so_abre_em_classico_e_puro() -> void:
	var classico := await _jogar_no_modo(GameModes.ID_CLASSICO)
	assert_true(classico["aula"], "classico: a aula abre")
	assert_true(classico["regra_trocada"], "classico: a regra efetiva da aula e a do Zen")
	var puro := await _jogar_no_modo(GameModes.ID_PURO)
	assert_true(puro["aula"], "puro: a aula abre")
	var zen := await _jogar_no_modo(GameModes.ID_ZEN)
	assert_true(zen["iniciou"], "controle: o zen inicia a partida")
	assert_false(zen["aula"], "zen: a aula nao abre")
	assert_false(zen["runner"], "zen: o runner da aula nao liga")
	assert_false(zen["regra_trocada"], "zen: a regra do modo nao muda")
	var tempo := await _jogar_no_modo(GameModes.ID_TEMPO)
	assert_true(tempo["iniciou"], "controle: o tempo inicia a partida")
	assert_false(tempo["aula"], "tempo: a aula nao abre")
	assert_false(tempo["runner"], "tempo: o runner da aula nao liga")
	assert_false(tempo["regra_trocada"], "tempo: a regra do modo nao muda")
	# Diario: sem Play (nao gasta a tentativa do dia); a decisao do inicio da partida e a mesma
	Global.set_modo_jogo(GameModes.ID_DIARIO, false)
	var diario := await _novo_stage()
	var regra_do_diario: GameModeRule = diario.regra
	diario._preparar_tutorial_da_partida()
	assert_false(diario.aula_ativa, "diario: a aula nao abre")
	assert_null(diario._runner_aula, "diario: o runner da aula nao liga")
	assert_same(diario.regra, regra_do_diario, "diario: a regra do modo nao muda")


func test_c1780_seam_tutorial_visto_nao_abre_aula_e_nao_grava() -> void:
	Global.aplicar_modo_tutorial("visto", true)
	assert_true(Global.tutorial_visto_espelho, "controle: o seam ligou o espelho")
	var stage := await _novo_stage()
	stage._ver_tutorial()
	assert_true(stage.started, "controle: a partida iniciou (Ver tutorial inicia do menu)")
	assert_false(stage.aula_ativa, "seam: a aula nao abre (nem com Ver tutorial)")
	assert_null(stage._runner_aula, "seam: sem runner da aula")
	assert_false(stage.tutorial_runner_ativo(), "seam: nenhum runner ativo")
	assert_null(_valor_no_cfg("visto"), "seam: nenhuma flag de aula gravada")
	assert_eq(_chaves_de_dica_no_cfg().size(), 0, "seam: nenhuma flag de dica gravada")


# C1880: com a aula vista, o que antes disparava dica em partida (power-up e racha a vista, gecko a 10 px da lateral) nao
# faz nada: nenhum runner, nenhuma chave `tutorial/dica_*` no cfg e a infra da dica nao existe mais na Stage
func test_c1880_aula_vista_com_power_up_racha_e_borda_visiveis_nao_dispara_dica_nem_grava_flag() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	(stage.get_node("ScrollLevel") as Node).set_physics_process(false)
	var pl: Platform = load("res://scenes/Platform.tscn").instantiate()
	pl.definir_modificadores([PlatformCrumble.new()], null)
	add_child_autofree(pl)
	pl.definir_power_up(&"desacelerar")
	var forma := RectangleShape2D.new()
	forma.size = Vector2(120.0, 20.0)
	pl.shape.shape = forma
	pl.shape.position = Vector2.ZERO
	pl.global_position = Vector2(180.0, 90.0)
	Global.platforms = [pl]
	assert_true(pl.e_que_racha(), "controle: a plataforma racha")
	assert_ne(pl.tipo_power_up, &"", "controle: a plataforma tem power-up")
	stage._on_Play_button_down()
	assert_false(stage.aula_ativa, "controle: aula vista nao abre")
	stage.player.global_position = Vector2(10.0, 300.0)
	await wait_physics_frames(5)
	assert_false(stage.tutorial_runner_ativo(), "nenhum runner de dica ativo com a plataforma e a borda a vista")
	assert_eq(_chaves_de_dica_no_cfg().size(), 0, "nenhuma chave tutorial/dica_* gravada no cfg")
	assert_false("tutorial_dica" in stage, "a apresentacao da dica nao existe mais na Stage")


# T6.corr1 #2: o seam tem flag propria; so `aplicar_modo_tutorial` a liga e nada a desliga no processo
func test_seam_forcado_visto_liga_so_pela_flag_propria_e_nao_por_marcar_com_escrita_falha() -> void:
	Global.usar_options_store(OptionsStore.new("user://naoexiste_tutorial/x.cfg"))
	var stage := await _novo_stage()
	stage.tutorial_flag.marcar()
	assert_true(Global.tutorial_visto_espelho, "controle: marcar() ligou o espelho com a escrita falhando")
	assert_false(Global.tutorial_forcado_visto, "marcar() nao liga a flag do seam")
	stage._on_Play_button_down()
	assert_false(stage.aula_ativa, "visto pelo espelho: a aula nao abre")
	assert_false(stage.tutorial_runner_ativo(), "visto pelo espelho: nenhum runner ativo")


func test_seam_forcado_visto_nenhum_evento_desliga_a_flag_no_processo() -> void:
	Global.aplicar_modo_tutorial("visto", true)
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_perder(stage)
	stage.tutorial_flag.marcar()
	assert_true(Global.tutorial_forcado_visto, "partida, derrota e marcar() nao desligam a flag do seam")


func test_c1783_ver_tutorial_reabre_a_aula_mesmo_com_visto() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	stage._ver_tutorial()
	assert_true(stage.started, "Ver tutorial inicia a partida do menu")
	assert_true(stage.aula_ativa, "Ver tutorial reabre a aula com visto=true")
	assert_true(stage.tutorial_runner_ativo(), "a aula tem passo ativo")
	assert_true(stage.regra is ZenRule, "a aula reaberta usa a regra do Zen")
	_liberar(stage)
	var sem_pedido := await _novo_stage()
	sem_pedido._on_Play_button_down()
	assert_false(sem_pedido.aula_ativa, "controle: sem Ver tutorial a aula vista nao abre")


func test_c1784_a_aula_abre_a_apresentacao_na_camada_do_hud_e_so_o_pular_recebe_toque() -> void:
	var stage := await _novo_stage()
	assert_false(stage.tutorial_aula.visible, "no menu a apresentacao esta oculta")
	stage._on_Play_button_down()
	assert_true(stage.aula_ativa, "controle: a aula abriu")
	assert_true(stage.tutorial_aula.visible, "a apresentacao da aula esta visivel")
	assert_eq(stage.tutorial_aula.get_parent(), stage.camada_aula, "a apresentacao vive na camada do HUD")
	assert_eq(stage.tutorial_aula.mouse_filter, Control.MOUSE_FILTER_IGNORE, "a raiz da aula nao rouba toque do jogo")
	assert_eq(stage.tutorial_aula.pular.mouse_filter, Control.MOUSE_FILTER_STOP, "so o Pular recebe toque")


func test_c1786_runner_ativo_com_passo_ativo_e_a_ponte_segue_a_aula_aberta() -> void:
	_semear("visto", true)
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_false(stage.tutorial_runner_ativo(), "sem aula aberta: false")
	stage._republicar_estado()
	assert_eq(stage.ultimo_estado["tutorial"], "fechado", "a ponte segue a aula (fechada)")
	_liberar(stage)
	_limpar()
	var aula := await _novo_stage()
	aula._on_Play_button_down()
	assert_true(aula.tutorial_runner_ativo(), "aula com passo ativo: true")
	assert_eq(aula.ultimo_estado["tutorial"], "aberto", "a ponte espelha a aula aberta")
	aula.tutorial_aula.pular_pressionado.emit()
	assert_false(aula.tutorial_runner_ativo(), "Pular conclui a aula: sem passo ativo")
	assert_eq(aula.ultimo_estado["tutorial"], "fechado", "a ponte espelha a aula fechada")


# C1842 [mutacao]: a aula abre na 1a partida com `user://` limpo, monta o palco do passo ativo (T20/T10) e avanca com os
# eventos reais; ao concluir um passo o palco so troca depois do `check`; evento fora de ordem nao avanca
func test_c1842_aula_abre_monta_o_palco_do_passo_e_avanca_trocando_o_palco_apos_o_check() -> void:
	var stage := await _novo_stage()
	assert_false(FileAccess.file_exists(TEST_PATH), "fixture: user:// limpo")
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "C1842: a aula abre na 1a partida")
	assert_true(stage.palco_montado(), "C1842: o palco do passo ativo esta montado")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "andar", "C1842: abre no passo andar")
	assert_eq(_frase(stage), "Arraste aqui", "C1842: a frase e a do passo andar")
	assert_eq(stage.player.global_position.x, 152.0, "C1842: o gecko esta no palco de andar (chao 180 - 28)")
	stage.tutorial_eventos.emitir(&"pontuou_3")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "andar", "C1842: evento fora de ordem nao avanca")
	assert_eq(_frase(stage), "Arraste aqui", "C1842: evento fora de ordem nao troca a frase")
	var passos: Array[Dictionary] = [
		{"evento": &"andou", "frase": "Toque aqui", "gecko_x": 204.0, "plataformas": 1},
		{"evento": &"pulou", "frase": "Saia pela borda", "gecko_x": 290.0, "plataformas": 2},
		{"evento": &"cruzou_a_borda", "frase": "Pise na sua cor", "gecko_x": 204.0, "plataformas": 3},
		{"evento": &"pousou_na_cor", "frase": "Siga a cor nova", "gecko_x": 106.0, "plataformas": 3},
		{"evento": &"pousou_na_cor", "frase": "Pouse na\nplataforma", "gecko_x": 140.0, "plataformas": 2},
		{"evento": &"pegou_power_up", "frase": "Pule, vai cair", "gecko_x": 140.0, "plataformas": 3},
		{"evento": &"pousou_na_cor", "frase": "Espere a cor", "gecko_x": 140.0, "plataformas": 2},
		{"evento": &"pousou_na_cor", "frase": "Pule ao voltar", "gecko_x": 140.0, "plataformas": 2},
		{"evento": &"pousou_na_cor", "frase": "Suba sem cair", "gecko_x": 234.0, "plataformas": 7},
	]
	var frase_anterior: String = _frase(stage)
	var gecko_anterior: float = stage.player.global_position.x
	for passo: Dictionary in passos:
		stage.tutorial_eventos.emitir(passo["evento"])
		assert_true(stage.tutorial_aula.check.visible, "C1842: %s: o check aparece ao concluir o passo" % passo["evento"])
		assert_eq(_frase(stage), frase_anterior, "C1842: %s: a frase so troca depois do check" % passo["evento"])
		assert_eq(stage.player.global_position.x, gecko_anterior, "C1842: %s: o palco so troca depois do check" % passo["evento"])
		stage.avancar_check(stage.DURACAO_CHECK_S)
		assert_eq(_frase(stage), passo["frase"], "C1842: %s: frase do passo seguinte" % passo["evento"])
		assert_eq(stage.player.global_position.x, passo["gecko_x"], "C1842: %s: gecko no palco do passo seguinte" % passo["evento"])
		assert_eq(Global.platforms.size(), passo["plataformas"], "C1842: %s: plataformas do palco do passo seguinte" % passo["evento"])
		frase_anterior = _frase(stage)
		gecko_anterior = stage.player.global_position.x
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_false(stage.aula_aberta(), "C1842: pousou_na_cor no subir conclui a aula")
	assert_false(stage.palco_montado(), "C1842: o palco sai ao concluir")


# C1842: com o `check` na tela os eventos esperam a troca (um 2o `pousou_na_cor` nao pula o passo `troca`)
func test_c1842_evento_durante_o_check_nao_pula_o_passo() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "cor", "fixture: passo cor")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "troca", "fixture: passo troca (check pendente)")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "troca", "C1842: 2o pouso durante o check nao conclui o passo troca")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(_frase(stage), "Siga a cor nova", "C1842: apos o check o palco e o do passo troca")


func _plataformas_com_item() -> Array:
	return Global.platforms.filter(func(p: Platform) -> bool: return is_instance_valid(p) and p.tipo_power_up != &"")


func _plataformas_que_racham() -> Array:
	return Global.platforms.filter(func(p: Platform) -> bool: return is_instance_valid(p) and p.e_que_racha())


# C1895 [mutacao]: a aula avanca por eventos reais na ordem nova (borda depois de pular, power_up com item depois de troca, racha
# depois dele); evento de outro passo nao avanca; ao fim do subir grava `visto` e restaura o mundo
func test_c1895_aula_por_eventos_reais_na_ordem_nova_e_evento_de_outro_passo_nao_avanca() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "borda", "C1895: depois de pular o palco e o da borda")
	assert_eq(_frase(stage), "Saia pela borda", "C1895: a frase e a da borda")
	stage.tutorial_eventos.emitir(&"saiu_da_que_racha")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "borda", "C1895: saiu_da_que_racha no passo borda nao avanca")
	assert_eq(_frase(stage), "Saia pela borda", "C1895: o evento de outro passo nao troca a frase")
	assert_eq(_plataformas_com_item().size(), 0, "C1895: a borda nao tem item na tela")
	_emitir(stage, [&"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "power_up", "C1895: depois de troca o palco e o do power_up")
	assert_eq(_plataformas_com_item().size(), 1, "C1895: o power_up tem o item na tela")
	assert_eq(_plataformas_que_racham().size(), 0, "C1895: o power_up nao tem plataforma que racha")
	stage.tutorial_eventos.emitir(&"pontuou_3")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "power_up", "C1895: pontuou_3 no passo power_up nao avanca")
	_emitir(stage, [&"pegou_power_up"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "C1895: depois do power_up o palco e o da racha")
	assert_eq(_frase(stage), "Pule, vai cair", "C1895: a frase e a da racha")
	assert_eq(_plataformas_que_racham().size(), 1, "C1895: a racha tem 1 plataforma que racha")
	assert_eq(_plataformas_com_item().size(), 0, "C1895: a racha nao tem item")
	_emitir(stage, [&"pousou_na_cor", &"pousou_na_cor", &"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "C1895: depois da racha, muda_cor e pisca o passo e o subir")
	assert_null(_valor_no_cfg("visto"), "C1895: antes de concluir o subir nada foi gravado")
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(_valor_no_cfg("visto"), true, "C1895: ao fim do subir a aula grava visto")
	assert_false(stage.aula_aberta(), "C1895: a aula fecha")
	assert_false(stage.palco_montado(), "C1895: o mundo e restaurado")


# C1896 [mutacao]: a cadeia de variantes vem do JSON (borda amarelo, power_up azul, racha amarelo, subir azul) e o subir segue
# como no portao T16 (palco e variante identicos aos de antes)
func test_c1896_cadeia_de_variantes_do_json_e_subir_identico_ao_do_portao() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var ids := ["andar", "pular", "borda", "cor", "troca", "power_up", "racha", "muda_cor", "pisca", "subir"]
	for i in ids.size():
		if i > 0:
			_emitir(stage, [AULA_ATE_SUBIR[i - 1]])
		assert_eq(stage._runner_aula.passo_ativo()["id"], ids[i], "C1896: passo %d e %s" % [i, ids[i]])
		assert_eq(int(stage.player.color), COR_DOS_PASSOS[i], "C1896: %s: o gecko monta com a variante do palco do JSON" % ids[i])
		assert_eq(int(Global.cor_gecko), COR_DOS_PASSOS[i], "C1896: %s: Global.cor_gecko acompanha a variante" % ids[i])
	assert_eq(_frase(stage), "Suba sem cair", "C1896: o subir segue com a frase do portao T16")
	assert_eq(stage.player.global_position.x, 234.0, "C1896: o subir segue com o gecko do portao (264 - 30)")
	assert_eq(Global.platforms.size(), 7, "C1896: o subir segue com as 7 plataformas do portao")


func _plataformas_que_ciclam() -> Array:
	return Global.platforms.filter(func(p: Platform) -> bool: return is_instance_valid(p) and p.obter_ciclo() != null)


func _plataformas_que_piscam() -> Array:
	return Global.platforms.filter(func(p: Platform) -> bool: return is_instance_valid(p) and p.obter_pisca() != null)


func _variante_do_json(passo: Dictionary) -> String:
	for ator: Dictionary in passo["palco"]:
		if ator.get("personagem", false):
			return str(ator["variante"])
	return ""


# C1912 [mutacao]: a cadeia de variantes vem do JSON (muda_cor azul, pisca vermelho, subir azul) e o subir segue identico ao
# aprovado (palco e variante); a variante montada na Stage e a lida do JSON
func test_C1912_cadeia_de_variantes_muda_cor_pisca_subir_vem_do_json_e_o_subir_e_identico_ao_aprovado() -> void:
	var carregado := TutorialDados.carregar("primeira_partida")
	assert_true(carregado["ok"], "fixture: primeira_partida carrega")
	var do_json := {}
	for passo: Dictionary in carregado["dados"]["passos"]:
		do_json[passo["id"]] = _variante_do_json(passo)
	assert_eq(do_json["muda_cor"], "azul", "C1912: o JSON monta o gecko do muda_cor azul")
	assert_eq(do_json["pisca"], "vermelho", "C1912: o JSON monta o gecko do pisca vermelho")
	assert_eq(do_json["subir"], "azul", "C1912: o JSON monta o gecko do subir azul")
	var cor_da_variante := {"azul": Enums.COLOR.AZUL, "vermelho": Enums.COLOR.VERMELHO}
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up", &"pousou_na_cor"])
	for id_passo: String in ["muda_cor", "pisca", "subir"]:
		assert_eq(stage._runner_aula.passo_ativo()["id"], id_passo, "C1912: passo %s ativo" % id_passo)
		assert_eq(int(stage.player.color), int(cor_da_variante[do_json[id_passo]]), "C1912: %s: o gecko monta com a variante do JSON" % id_passo)
		assert_eq(int(Global.cor_gecko), int(cor_da_variante[do_json[id_passo]]), "C1912: %s: Global.cor_gecko acompanha" % id_passo)
		if id_passo != "subir":
			_emitir(stage, [&"pousou_na_cor"])
	assert_eq(_frase(stage), "Suba sem cair", "C1912: o subir segue com a frase aprovada")
	assert_eq(stage.player.global_position.x, 234.0, "C1912: o subir segue com o gecko aprovado (264 - 30)")
	assert_eq(Global.platforms.size(), 7, "C1912: o subir segue com as 7 plataformas aprovadas")


# C1913 [mutacao]: depois da racha o palco e o do muda_cor, depois o do pisca, depois o subir; evento de outro passo nao avanca;
# ao fim do subir grava `visto` e restaura o mundo
func test_C1913_aula_por_eventos_reais_racha_muda_cor_pisca_subir_e_evento_de_outro_passo_nao_avanca() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor", &"pousou_na_cor", &"pegou_power_up"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "fixture: no passo racha")
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "muda_cor", "C1913: depois da racha o palco e o do muda_cor")
	assert_eq(_frase(stage), "Espere a cor", "C1913: a frase e a do muda_cor")
	assert_eq(_plataformas_que_ciclam().size(), 1, "C1913: o muda_cor tem 1 plataforma que muda de cor")
	assert_eq(_plataformas_que_piscam().size(), 0, "C1913: o muda_cor nao tem plataforma que pisca")
	for outro: StringName in [&"saiu_da_que_racha", &"pontuou_3", &"pegou_power_up"]:
		_emitir(stage, [outro])
		assert_eq(stage._runner_aula.passo_ativo()["id"], "muda_cor", "C1913: %s no passo muda_cor nao avanca" % outro)
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "pisca", "C1913: depois do muda_cor o palco e o do pisca")
	assert_eq(_frase(stage), "Pule ao voltar", "C1913: a frase e a do pisca")
	assert_eq(_plataformas_que_piscam().size(), 1, "C1913: o pisca tem 1 plataforma que pisca")
	assert_eq(_plataformas_que_ciclam().size(), 0, "C1913: o pisca nao tem plataforma que muda de cor")
	for outro: StringName in [&"saiu_da_que_racha", &"pontuou_3", &"pegou_power_up"]:
		_emitir(stage, [outro])
		assert_eq(stage._runner_aula.passo_ativo()["id"], "pisca", "C1913: %s no passo pisca nao avanca" % outro)
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "C1913: depois do pisca o passo e o subir")
	assert_eq(Global.platforms.size(), 7, "C1913: o subir tem as 7 plataformas")
	assert_eq(_plataformas_que_ciclam().size() + _plataformas_que_piscam().size(), 0, "C1913: o subir nao cicla nem pisca")
	assert_null(_valor_no_cfg("visto"), "C1913: antes de concluir o subir nada foi gravado")
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(_valor_no_cfg("visto"), true, "C1913: ao fim do subir a aula grava visto")
	assert_false(stage.aula_aberta(), "C1913: a aula fecha")
	assert_false(stage.palco_montado(), "C1913: o mundo e restaurado")


# f777 T6: abre a aula no passo `id_passo` pelos eventos reais de AULA_ATE_SUBIR (cada passo conclui pelo evento da lista)
func _abrir_no_passo(id_passo: String) -> Node:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var i := 0
	while stage._runner_aula.passo_ativo()["id"] != id_passo and i < AULA_ATE_SUBIR.size():
		_emitir(stage, [AULA_ATE_SUBIR[i]])
		i += 1
	assert_eq(stage._runner_aula.passo_ativo()["id"], id_passo, "fixture: aula aberta no passo %s" % id_passo)
	return stage


# Marca `aponta` na `alvo`: visivel, centrado no x dela e acima do topo
func _aponta_sobre(stage: Node, alvo: Platform, rotulo: String) -> void:
	var aponta: TextureRect = stage.tutorial_aula.aponta
	assert_true(aponta.visible, "%s: o aponta esta visivel" % rotulo)
	assert_almost_eq(aponta.position.x + aponta.size.x / 2.0, alvo.global_position.x, 1.0, "%s: o aponta esta centrado na alvo" % rotulo)
	assert_lt(aponta.position.y + aponta.size.y, alvo.topo_global(), "%s: o aponta fica acima da alvo" % rotulo)


func _passos_da(plataforma: Platform, n: int) -> void:
	for i in n:
		plataforma._physics_process(0.125)


# C1915 [mutacao]: o passo muda_cor aberto por eventos reais (JSON real): a `alvo` cicla para a cor do gecko apos o periodo, frase e
# `aponta` na `alvo`, o pouso conclui e mostra o `check`
func test_C1915_passo_muda_cor_aberto_por_eventos_reais_alvo_cicla_para_a_cor_do_gecko_e_o_pouso_conclui() -> void:
	var stage := await _abrir_no_passo("muda_cor")
	assert_eq(_frase(stage), "Espere a cor", "C1915: a frase e a do muda_cor")
	var ciclam := _plataformas_que_ciclam()
	assert_eq(ciclam.size(), 1, "C1915: o palco tem 1 plataforma que muda de cor (a alvo)")
	var alvo: Platform = ciclam[0]
	var cor_familia: int = TutorialPalco.cor_da_familia("cogumelo")
	var cor_gecko: int = int(stage.player.color)
	assert_eq(cor_gecko, int(Enums.COLOR.AZUL), "fixture: gecko azul no muda_cor")
	assert_ne(cor_familia, cor_gecko, "fixture: a familia da alvo tem cor diferente da do gecko")
	assert_eq(alvo.obter_ciclo().get_sequencia(), [cor_familia, cor_gecko] as Array[int], "C1915: sequencia [cor da familia, cor do gecko]")
	assert_eq(int(alvo.color), cor_familia, "C1915: a alvo nasce na cor da familia")
	_aponta_sobre(stage, alvo, "C1915")
	_passos_da(alvo, 23)
	assert_eq(int(alvo.color), cor_familia, "C1915: antes do periodo a cor nao muda")
	_passos_da(alvo, 1)
	assert_eq(int(alvo.color), cor_gecko, "C1915: apos o periodo a alvo esta na cor do gecko")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_true(stage.tutorial_aula.check.visible, "C1915: o pouso conclui o passo e mostra o check")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "pisca", "C1915: depois do check o passo e o pisca")


# C1916 [mutacao]: o passo pisca aberto por eventos reais (JSON real): a `alvo` some e volta com o relogio, frase e `aponta` na `alvo`,
# o pouso conclui e mostra o `check`
func test_C1916_passo_pisca_aberto_por_eventos_reais_alvo_some_e_volta_e_o_pouso_conclui() -> void:
	var stage := await _abrir_no_passo("pisca")
	assert_eq(_frase(stage), "Pule ao voltar", "C1916: a frase e a do pisca")
	var piscam := _plataformas_que_piscam()
	assert_eq(piscam.size(), 1, "C1916: o palco tem 1 plataforma que pisca (a alvo)")
	var alvo: Platform = piscam[0]
	assert_eq(int(alvo.color), int(stage.player.color), "fixture: a alvo tem a cor do gecko (solida quando visivel)")
	_aponta_sobre(stage, alvo, "C1916")
	assert_false(alvo.esta_pisca_oculta(), "C1916: a alvo nasce visivel")
	assert_false(alvo.shape.disabled, "C1916: a alvo nasce solida")
	_passos_da(alvo, 7)
	assert_false(alvo.esta_pisca_oculta(), "C1916: ainda visivel antes de 1 s")
	_passos_da(alvo, 1)
	assert_true(alvo.esta_pisca_oculta(), "C1916: a alvo some com o relogio")
	assert_true(alvo.shape.disabled, "C1916: invisivel = sem colisao")
	_passos_da(alvo, 10)
	assert_false(alvo.esta_pisca_oculta(), "C1916: a alvo volta no ciclo")
	assert_false(alvo.shape.disabled, "C1916: volta solida")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_true(stage.tutorial_aula.check.visible, "C1916: o pouso conclui o passo e mostra o check")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "C1916: depois do check o passo e o subir")


# Achado da T2: queda com a `alvo` do pisca invisivel reposiciona o gecko sobre plataforma solida (a base), nunca sobre a invisivel
func test_queda_com_a_alvo_do_pisca_invisivel_reposiciona_sobre_plataforma_solida() -> void:
	var stage := await _abrir_no_passo("pisca")
	var alvo: Platform = _plataformas_que_piscam()[0]
	var chao: Platform = stage._palco_base
	assert_ne(alvo, chao, "fixture: a alvo nao e a base do palco")
	stage._ultima_plataforma = alvo
	_passos_da(alvo, 8)
	assert_true(alvo.esta_pisca_oculta(), "fixture: a alvo do pisca esta invisivel")
	stage.player.jumping = false
	stage.player.global_position = Vector2(alvo.global_position.x, 720.0)
	stage._on_CheckPlayer_body_exited(stage.player)
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "queda no palco nao derrota")
	assert_same(stage.player.actual_platform, chao, "o gecko e reposto sobre a plataforma solida (a base), nao sobre a invisivel")
	assert_false(stage.player.actual_platform.esta_pisca_oculta(), "a plataforma-alvo da queda esta visivel")


# C1843 [mutacao]: Pular conclui a aula, grava tutorial/visto e a aula nao reabre na partida seguinte
func test_c1843_pular_conclui_a_aula_grava_visto_e_nao_reabre() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "fixture: aula aberta")
	assert_null(_valor_no_cfg("visto"), "fixture: nada gravado antes do Pular")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_eq(_valor_no_cfg("visto"), true, "C1843: Pular grava tutorial/visto")
	assert_false(stage.aula_aberta(), "C1843: Pular fecha a aula")
	assert_false(stage.aula_ativa, "C1843: a aula nao segue ativa")
	assert_null(stage._runner_aula, "C1843: o runner da aula e solto")
	assert_false(stage.palco_montado(), "C1843: o palco sai e o mundo volta")
	assert_false(stage.tutorial_aula.visible, "C1843: a apresentacao some")
	_liberar(stage)
	var nova := await _novo_stage()
	nova._on_Play_button_down()
	assert_false(nova.aula_aberta(), "C1843: a aula nao reabre na partida seguinte")
	assert_false(nova.aula_ativa, "C1843: a aula nao fica ativa na partida seguinte")


# C1844 [mutacao]: `?tutorial=visto` ou `visto` ja gravado: a aula nao abre e nenhum runner de aula fica ativo
func test_c1844_com_visto_gravado_ou_seam_a_aula_nao_abre_e_nao_ha_runner_ativo() -> void:
	_semear("visto", true)
	var gravado := await _novo_stage()
	gravado._on_Play_button_down()
	assert_true(gravado.started, "fixture: a partida iniciou")
	assert_false(gravado.aula_aberta(), "C1844: visto gravado: a aula nao abre")
	assert_null(gravado._runner_aula, "C1844: visto gravado: sem runner da aula")
	assert_false(gravado.tutorial_runner_ativo(), "C1844: visto gravado: nenhum runner ativo")
	_liberar(gravado)
	_limpar()
	Global.aplicar_modo_tutorial("visto", true)
	var forcado := await _novo_stage()
	forcado._on_Play_button_down()
	assert_true(forcado.started, "fixture: a partida iniciou")
	assert_false(forcado.aula_aberta(), "C1844: ?tutorial=visto: a aula nao abre")
	assert_null(forcado._runner_aula, "C1844: ?tutorial=visto: sem runner da aula")
	assert_false(forcado.tutorial_runner_ativo(), "C1844: ?tutorial=visto: nenhum runner ativo")


const ROTEIRO_TOQUE := "primeira_partida"
const ROTEIRO_TECLADO := "primeira_partida_teclado"
const FRASE_POWER_UP := "Pouse na\nplataforma"
const IDS_DOS_PASSOS: Array[String] = ["andar", "pular", "borda", "cor", "troca", "power_up", "racha", "muda_cor", "pisca", "subir"]


# Stage nova com o dispositivo pedido (`toque` = touchscreen disponivel; `detectado` = `Global.toque_detectado`)
func _stage_do_dispositivo(toque: bool, detectado: bool = false) -> Node:
	Global.toque_detectado = detectado
	var stage := await _novo_stage()
	stage.touchscreen_disponivel = func() -> bool: return toque
	return stage


# C1845 [mutacao] (D5, invertido pela f776 T5): sem touchscreen e sem `?dica=1` a aula abre, agora a de teclado
func test_c1845_sem_touch_a_aula_de_teclado_abre_e_com_touchscreen_a_de_toque() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_true(stage.started, "fixture: a partida iniciou")
	assert_true(stage.aula_aberta(), "C1845: sem toque a aula abre")
	assert_true(stage.aula_ativa, "C1845: sem toque a aula fica ativa")
	assert_true(stage.palco_montado(), "C1845: sem toque ha palco")
	assert_null(_valor_no_cfg("visto"), "C1845: abrir a aula nao grava visto")
	assert_true(stage.tutorial_runner_ativo(), "C1845: sem toque o runner da aula esta ativo")
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "C1845: o roteiro sem toque e o de teclado")
	_liberar(stage)
	var com_touchscreen := await _stage_do_dispositivo(true)
	com_touchscreen._on_Play_button_down()
	assert_true(com_touchscreen.aula_aberta(), "controle: com touchscreen a aula abre")
	assert_eq(com_touchscreen.aula_nome, ROTEIRO_TOQUE, "controle: com touchscreen o roteiro e o de toque")


# C2010 [mutacao]: sem touchscreen, `toque_detectado=false`, `user://` limpo, Classico: abre `primeira_partida_teclado`
func test_c2010_sem_touchscreen_em_classico_abre_a_aula_primeira_partida_teclado() -> void:
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	var stage := await _stage_do_dispositivo(false)
	assert_false(FileAccess.file_exists(TEST_PATH), "fixture: user:// limpo")
	assert_false(Global.toque_detectado, "fixture: sem toque detectado")
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "C2010: a aula abre")
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "C2010: o roteiro aberto em Classico e primeira_partida_teclado")
	assert_eq(stage.tutorial_aula.frase.text, "Ande com setas", "C2010: a frase do 1o passo e a do teclado")
	assert_eq(stage.tutorial_aula.teclas.size(), 2, "C2010: o 1o passo mostra as duas setas")


# C2011 [mutacao]: idem em Puro
func test_c2011_sem_touchscreen_em_puro_abre_a_aula_primeira_partida_teclado() -> void:
	Global.set_modo_jogo(GameModes.ID_PURO, false)
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_true(stage.aula_aberta(), "C2011: a aula abre em Puro")
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "C2011: o roteiro aberto em Puro e primeira_partida_teclado")


# C2012 [mutacao] (D5): touchscreen disponivel OU toque detectado abre a de toque
func test_c2012_com_touchscreen_ou_toque_detectado_abre_a_aula_de_toque() -> void:
	var com_tela := await _stage_do_dispositivo(true)
	com_tela._on_Play_button_down()
	assert_true(com_tela.aula_aberta(), "C2012: com touchscreen a aula abre")
	assert_eq(com_tela.aula_nome, ROTEIRO_TOQUE, "C2012: com touchscreen abre primeira_partida")
	assert_eq(com_tela.tutorial_aula.teclas.size(), 0, "C2012: a aula de toque nao desenha teclas")
	_liberar(com_tela)
	var detectado := await _stage_do_dispositivo(false, true)
	detectado._on_Play_button_down()
	assert_true(detectado.aula_aberta(), "C2012: com toque detectado a aula abre")
	assert_eq(detectado.aula_nome, ROTEIRO_TOQUE, "C2012: toque detectado sem touchscreen tambem abre primeira_partida")


# C2013 [mutacao]: concluir a aula de teclado grava `visto`; depois disso nova partida sem touchscreen nao abre aula
func test_c2013_concluir_a_aula_de_teclado_grava_visto_e_a_partida_seguinte_nao_abre_aula() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "fixture: aula de teclado aberta")
	_emitir(stage, AULA_ATE_SUBIR)
	assert_null(_valor_no_cfg("visto"), "fixture: nada gravado antes do ultimo passo")
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(_valor_no_cfg("visto"), true, "C2013: concluir a aula de teclado grava tutorial/visto")
	assert_false(stage.aula_aberta(), "C2013: a aula fecha")
	_liberar(stage)
	var nova := await _stage_do_dispositivo(false)
	nova._on_Play_button_down()
	assert_true(nova.started, "fixture: a partida seguinte iniciou")
	assert_false(nova.aula_ativa, "C2013: depois de vista, sem touchscreen nao abre aula")
	assert_false(nova.aula_aberta(), "C2013: depois de vista, sem touchscreen a aula nao abre")
	assert_eq(nova.aula_nome, "", "C2013: nenhum roteiro aberto")


# C2014 [mutacao]: Pular na aula de teclado grava `visto` (o Pular e o botao do HUD, nao a tecla `ESPAÇO`)
func test_c2014_pular_na_aula_de_teclado_grava_visto() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	_emitir(stage, [&"andou"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "pular", "fixture: passo pular (tem a tecla ESPAÇO)")
	assert_eq(stage.tutorial_aula.rects_teclas().size(), 1, "fixture: o passo pular desenha a tecla ESPAÇO")
	assert_null(_valor_no_cfg("visto"), "fixture: nada gravado antes do Pular")
	var espaco := stage.tutorial_aula.rects_teclas()["tecla_espaco"] as Rect2
	assert_ne(stage.tutorial_aula.rect_pular(), espaco, "C2014: o Pular nao e a tecla ESPAÇO")
	stage.tutorial_aula.pular.pressed.emit()
	assert_eq(_valor_no_cfg("visto"), true, "C2014: o Pular do HUD grava tutorial/visto")
	assert_false(stage.aula_aberta(), "C2014: o Pular fecha a aula de teclado")
	assert_null(stage._runner_aula, "C2014: o runner da aula e solto")


# C2015 [mutacao] (D2): "Ver tutorial" sem touchscreen abre a de teclado mesmo com `visto`; com touchscreen, a de toque
func test_c2015_ver_tutorial_abre_a_aula_do_dispositivo_mesmo_com_visto() -> void:
	_semear("visto", true)
	var sem_toque := await _stage_do_dispositivo(false)
	sem_toque._ver_tutorial()
	assert_true(sem_toque.started, "fixture: Ver tutorial inicia a partida")
	assert_true(sem_toque.aula_aberta(), "C2015: Ver tutorial sem touchscreen abre a aula com visto=true")
	assert_eq(sem_toque.aula_nome, ROTEIRO_TECLADO, "C2015: sem touchscreen abre a de teclado")
	_liberar(sem_toque)
	var com_toque := await _stage_do_dispositivo(true)
	com_toque._ver_tutorial()
	assert_true(com_toque.aula_aberta(), "C2015: Ver tutorial com touchscreen abre a aula com visto=true")
	assert_eq(com_toque.aula_nome, ROTEIRO_TOQUE, "C2015: com touchscreen abre a de toque")


func _soltar_acoes() -> void:
	for acao: StringName in [&"ui_right", &"ui_left", &"jump"]:
		Input.action_release(acao)


# C2018 [mutacao]: `andou`/`pulou` saem do input real do jogo (`ui_right`, `jump`) e avancam o passo da aula de teclado
func test_c2018_andou_e_pulou_do_runner_avancam_o_passo_por_ui_right_e_jump() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "fixture: aula de teclado")
	await wait_physics_frames(6)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "andar", "fixture: abre no passo andar")
	Input.action_press(&"ui_right")
	for i in 40:
		if stage._runner_aula.passo_ativo()["id"] != "andar":
			break
		await wait_physics_frames(1)
	_soltar_acoes()
	assert_eq(stage._runner_aula.passo_ativo()["id"], "pular", "C2018: ui_right segurado conclui o passo andar (andou)")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage.tutorial_aula.frase.text, "Aperte ESPAÇO", "fixture: palco do passo pular montado")
	await wait_physics_frames(8)
	Input.action_press(&"jump")
	for i in 40:
		if stage._runner_aula.passo_ativo()["id"] != "pular":
			break
		await wait_physics_frames(1)
	_soltar_acoes()
	assert_eq(stage._runner_aula.passo_ativo()["id"], "borda", "C2018: jump conclui o passo pular (pulou)")


# C2018: os 10 passos do JSON real de teclado completam em sequencia por eventos injetados (cada um com as teclas do passo)
func test_c2018_os_10_passos_do_json_de_teclado_completam_em_sequencia_por_eventos() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	var json := JSON.parse_string(FileAccess.get_file_as_string("res://assets/tutorial/primeira_partida_teclado.json")) as Dictionary
	var passos := json["passos"] as Array
	assert_eq(passos.size(), 10, "fixture: o JSON de teclado tem 10 passos")
	for i in passos.size():
		var id := String((passos[i] as Dictionary)["id"])
		if i > 0:
			_emitir(stage, [AULA_ATE_SUBIR[i - 1]])
		assert_eq(stage._runner_aula.passo_ativo()["id"], IDS_DOS_PASSOS[i], "C2018: passo %d e %s" % [i, IDS_DOS_PASSOS[i]])
		assert_eq(id, IDS_DOS_PASSOS[i], "C2018: o JSON de teclado segue a mesma ordem de ids")
		var esperadas := 0
		for no: Variant in ((passos[i] as Dictionary)["nos"] as Array):
			if (no as Dictionary).get("peca") == "tecla":
				esperadas += 1
		assert_eq(stage.tutorial_aula.teclas.size(), esperadas, "C2018: %s: as teclas do passo estao na tela" % id)
	_emitir(stage, [&"pousou_na_cor"])
	assert_false(stage.aula_aberta(), "C2018: o ultimo passo conclui a aula")
	assert_eq(_valor_no_cfg("visto"), true, "C2018: a aula de teclado concluida grava visto")


# C1846 [mutacao]: o `check` aparece sobre o gecko ao concluir cada passo e some ao entrar no seguinte
func test_c1846_check_aparece_sobre_o_gecko_ao_concluir_cada_passo_e_some_no_seguinte() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var check: TextureRect = stage.tutorial_aula.check
	assert_false(check.visible, "fixture: sem check no 1o passo")
	for evento: StringName in AULA_ATE_SUBIR:
		stage.tutorial_eventos.emitir(evento)
		assert_true(check.visible, "C1846: %s: o check aparece ao concluir o passo" % evento)
		var centro_x: float = check.position.x + check.size.x / 2.0
		assert_almost_eq(centro_x, stage.player.global_position.x, 1.0, "C1846: %s: o check esta centrado no gecko" % evento)
		assert_lt(check.position.y + check.size.y, stage.player.global_position.y, "C1846: %s: o check fica acima do gecko" % evento)
		stage.avancar_check(stage.DURACAO_CHECK_S)
		assert_false(check.visible, "C1846: %s: o check some ao entrar no passo seguinte" % evento)


# C1849 [mutacao]: a regra Zen vale a aula inteira (inclui o passo `subir`) e volta a do modo ao concluir ou Pular
func test_c1849_regra_zen_vale_a_aula_inteira_e_volta_a_do_modo_ao_concluir() -> void:
	var stage := await _novo_stage()
	var regra_do_modo: GameModeRule = stage.regra
	stage._on_Play_button_down()
	assert_true(stage.regra is ZenRule, "C1849: a aula abre na regra Zen")
	for evento: StringName in AULA_ATE_SUBIR:
		_emitir(stage, [evento])
		assert_true(stage.regra is ZenRule, "C1849: %s: a regra segue Zen em todos os passos" % evento)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "fixture: no passo subir")
	assert_true(stage.regra is ZenRule, "C1849: a regra segue Zen no passo subir")
	_emitir(stage, [&"pousou_na_cor"])
	assert_same(stage.regra, regra_do_modo, "C1849: concluir devolve a regra do modo")


# C1876 [mutacao] (09 #1): o ultimo passo mostra o `check` e so depois da janela dele grava `visto` e devolve o mundo
func test_c1876_ultimo_passo_mostra_o_check_e_so_depois_grava_visto_e_restaura_o_mundo() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "fixture: no ultimo passo")
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_true(stage.tutorial_aula.check.visible, "C1876: o check do ultimo passo aparece")
	assert_true(stage.aula_aberta(), "C1876: a aula segue aberta durante a janela do check")
	assert_true(stage.palco_montado(), "C1876: o palco segue montado durante a janela do check")
	assert_null(_valor_no_cfg("visto"), "C1876: visto nao grava antes de a janela do check acabar")
	stage.avancar_check(stage.DURACAO_CHECK_S / 2.0)
	assert_true(stage.aula_aberta(), "C1876: meia janela: a aula ainda esta aberta")
	assert_null(_valor_no_cfg("visto"), "C1876: meia janela: visto ainda nao gravou")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_false(stage.aula_aberta(), "C1876: vencida a janela a aula fecha")
	assert_false(stage.palco_montado(), "C1876: vencida a janela o mundo volta")
	assert_eq(_valor_no_cfg("visto"), true, "C1876: vencida a janela grava tutorial/visto")
	assert_false(stage.tutorial_aula.check.visible, "C1876: o check some ao fechar")


# C1876 (borda a): Pular dentro da janela do `check` final fecha a aula, grava `visto` e devolve o mundo uma vez so
func test_c1876_pular_dentro_da_janela_do_check_final_fecha_uma_vez_so() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	assert_true(stage.tutorial_aula.check.visible, "fixture: janela do check final aberta")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_false(stage.aula_aberta(), "C1876: Pular na janela fecha a aula")
	assert_false(stage.palco_montado(), "C1876: Pular na janela devolve o mundo")
	assert_eq(_valor_no_cfg("visto"), true, "C1876: Pular na janela grava tutorial/visto")
	assert_eq(stage._check_restante, 0.0, "C1876: a janela do check acaba junto com a aula")
	var plataformas_do_mundo: Array = Global.platforms.duplicate()
	var pontos: int = stage.points
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(Global.platforms, plataformas_do_mundo, "C1876: o relogio vencido depois do Pular nao mexe no mundo de novo")
	assert_eq(stage.points, pontos, "C1876: o relogio vencido depois do Pular nao mexe nos pontos de novo")
	assert_false(stage._aula_concluindo, "C1876: a conclusao pendente morreu com o Pular")
	assert_false(stage.aula_ativa, "C1876: a aula nao volta a ficar ativa")


# C1876 (borda b): evento durante a janela do `check` final nao reabre nem avanca nada
func test_c1876_evento_durante_a_janela_do_check_final_e_ignorado() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, AULA_ATE_SUBIR)
	stage.tutorial_eventos.emitir(&"pousou_na_cor")
	var restante: float = stage._check_restante
	assert_gt(restante, 0.0, "fixture: janela do check final aberta")
	var frase_antes: String = _frase(stage)
	for evento: StringName in [&"pontuou_3", &"andou", &"pulou", &"pousou_na_cor"]:
		stage.tutorial_eventos.emitir(evento)
	assert_true(stage.aula_aberta(), "C1876: evento na janela nao fecha a aula antes da hora")
	assert_eq(stage._check_restante, restante, "C1876: evento na janela nao mexe no relogio do check")
	assert_eq(_frase(stage), frase_antes, "C1876: evento na janela nao troca a frase")
	assert_null(_valor_no_cfg("visto"), "C1876: evento na janela nao grava visto")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_false(stage.aula_aberta(), "C1876: a janela vence e a aula fecha")
	assert_eq(_valor_no_cfg("visto"), true, "C1876: grava visto ao vencer")


# Gecko assentado no chao do palco, pousos armados (o `reaparecer_sobre` do palco segura o 1o pouso com a guarda)
func _armar_pouso(stage: Node) -> void:
	await wait_physics_frames(6)
	stage.player._guarda_reaparecimento = false
	stage.player.can_change_color = true


# Plataforma do palco (diferente do chao) da cor do gecko: a "outra da cor" (cor `certa` do passo cor / verde do troca)
func _outra_da_cor(stage: Node, chao: Platform) -> Platform:
	for item in Global.platforms:
		var plataforma := item as Platform
		if is_instance_valid(plataforma) and plataforma != chao and int(plataforma.color) == int(stage.player.color):
			return plataforma
	return null


# C1878 [mutacao] (09 #6): em `cor`/`troca` o pouso de volta na plataforma de partida nao conclui o passo; em outra da cor, sim
func _voltar_ao_chao_nao_conclui_e_outra_da_cor_conclui(stage: Node, id_passo: String, id_seguinte: String) -> void:
	var eventos: Array[StringName] = []
	stage.tutorial_eventos.evento.connect(func(nome: StringName) -> void: eventos.append(nome))
	assert_eq(stage._runner_aula.passo_ativo()["id"], id_passo, "fixture: passo %s" % id_passo)
	var chao: Platform = stage._palco_base
	var cor_do_gecko: int = int(stage.player.color)
	await _armar_pouso(stage)
	var pontos: int = stage.points
	await wait_physics_frames(3)
	assert_gt(stage.points, pontos, "fixture: o pouso de volta no chao foi registrado (ponto)")
	assert_eq(eventos.count(&"pousou_na_cor"), 0, "C1878: %s: pouso de volta no chao nao emite pousou_na_cor" % id_passo)
	assert_eq(stage._runner_aula.passo_ativo()["id"], id_passo, "C1878: %s: pouso de volta no chao nao conclui o passo" % id_passo)
	assert_false(stage.tutorial_aula.check.visible, "C1878: %s: sem check depois do pouso no chao" % id_passo)
	# Outra plataforma da cor do gecko (nao precisa ser o alvo da seta): o pouso conclui
	stage.player.set_color(cor_do_gecko)
	var outra := _outra_da_cor(stage, chao)
	assert_not_null(outra, "fixture: o palco de %s tem outra plataforma da cor do gecko" % id_passo)
	stage.player.global_position = Vector2(outra.global_position.x, outra.topo_global() - 60.0)
	stage.player.velocity = Vector2.ZERO
	stage.player.can_change_color = false
	for i in 300:
		if eventos.has(&"pousou_na_cor"):
			break
		await wait_physics_frames(1)
	assert_true(eventos.has(&"pousou_na_cor"), "C1878: %s: pouso em outra plataforma da cor emite pousou_na_cor" % id_passo)
	assert_eq(stage._runner_aula.passo_ativo()["id"], id_seguinte, "C1878: %s: pouso em outra da cor conclui o passo" % id_passo)
	assert_true(stage.tutorial_aula.check.visible, "C1878: %s: o check aparece ao concluir" % id_passo)


func test_c1878_passo_cor_pouso_de_volta_no_chao_nao_conclui_e_pouso_em_outra_da_cor_conclui() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda"])
	await _voltar_ao_chao_nao_conclui_e_outra_da_cor_conclui(stage, "cor", "troca")


# C1878 (borda a): `troca` (gecko verde sobre o chao mel): de volta no chao nao conclui, na verde conclui
func test_c1878_passo_troca_gecko_verde_de_volta_no_chao_nao_conclui_e_na_verde_conclui() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda", &"pousou_na_cor"])
	assert_eq(int(stage.player.color), int(Enums.COLOR.VERDE), "fixture: gecko verde no passo troca")
	assert_ne(int(stage._palco_base.color), int(Enums.COLOR.VERDE), "fixture: o chao do passo troca nao e verde")
	await _voltar_ao_chao_nao_conclui_e_outra_da_cor_conclui(stage, "troca", "power_up")


func test_c1849_pular_devolve_a_regra_do_modo() -> void:
	var stage := await _novo_stage()
	var regra_do_modo: GameModeRule = stage.regra
	stage._on_Play_button_down()
	assert_true(stage.regra is ZenRule, "fixture: a aula abre na regra Zen")
	stage.tutorial_aula.pular_pressionado.emit()
	assert_same(stage.regra, regra_do_modo, "C1849: Pular devolve a regra do modo")
	assert_eq(stage.player.fator_scroll_forcado, regra_do_modo.fator_scroll_forcado(), "C1849: o scroll volta ao do modo")


# f777 T2 C1908: os passos cor e troca seguem com a regra #6 (a base do palco e a plataforma sem pouso na cor), agora pela lista
func test_C1908_passos_cor_e_troca_seguem_com_a_regra_6_pela_lista_de_passos() -> void:
	var stage := await _novo_stage()
	stage._on_Play_button_down()
	var lista: Array = stage.PASSOS_SEM_POUSO_NA_BASE
	assert_true(lista.has("cor"), "C1908: a lista de passos sem pouso na base tem cor")
	assert_true(lista.has("troca"), "C1908: a lista de passos sem pouso na base tem troca")
	_emitir(stage, [&"andou", &"pulou", &"cruzou_a_borda"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "cor", "fixture: passo cor")
	assert_not_null(stage._palco_base, "fixture: o palco do passo cor tem base")
	assert_same(stage.player.sem_pousou_na_cor_em, stage._palco_base, "C1908: cor: a base do palco e a plataforma sem pouso na cor")
	_emitir(stage, [&"pousou_na_cor"])
	assert_eq(stage._runner_aula.passo_ativo()["id"], "troca", "fixture: passo troca")
	assert_same(stage.player.sem_pousou_na_cor_em, stage._palco_base, "C1908: troca: a base do palco segue sem pouso na cor")


# --- f756 #67: seta acima do item, seta que segue `alvos` e conclusao do `racha`/`subir` por pouso na plataforma certa ---


# Passos ja concluidos pelos eventos de AULA_ATE_SUBIR ate o `id_passo` ficar ativo (Stage ja com a partida iniciada)
func _ir_ao_passo(stage: Node, id_passo: String) -> void:
	var i := 0
	while stage._runner_aula.passo_ativo()["id"] != id_passo and i < AULA_ATE_SUBIR.size():
		_emitir(stage, [AULA_ATE_SUBIR[i]])
		i += 1
	assert_eq(stage._runner_aula.passo_ativo()["id"], id_passo, "fixture: aula aberta no passo %s" % id_passo)


# Plataforma do palco montado pelo `id` do descritor
func _do_palco(stage: Node, id: String) -> Platform:
	var achadas: Array[Platform] = stage._palco_aula.plataformas_de_ids([id])
	assert_eq(achadas.size(), 1, "fixture: o palco tem a plataforma %s" % id)
	return achadas[0] if achadas.size() == 1 else null


# Pouso pelo caminho do sinal do Player (sem fisica): o ponto guarda a plataforma pisada e a Stage anda a seta
func _pisar(stage: Node, plataforma: Platform) -> void:
	stage.player.actual_platform = plataforma
	stage.player.add_point.emit()


# Pouso real (fisica): o gecko, da cor da plataforma, cai de 60 px acima ate o pouso; devolve a conta de pousos vistos
func _pousar_em(stage: Node, plataforma: Platform) -> void:
	var pousos: Array[int] = [0]
	var contar := func() -> void: pousos[0] += 1
	stage.player.add_point.connect(contar)
	stage.player._guarda_reaparecimento = false
	stage.player.set_color(int(plataforma.color))
	stage.player.global_position = Vector2(plataforma.global_position.x, plataforma.topo_global() - 60.0)
	stage.player.velocity = Vector2.ZERO
	stage.player.can_change_color = false
	for i in 300:
		if pousos[0] > 0:
			break
		await wait_physics_frames(1)
	stage.player.add_point.disconnect(contar)
	assert_gt(pousos[0], 0, "fixture: o gecko pousou em %s" % plataforma.get_meta(PalcoDaAula.META_ID, "?"))


# Retangulo visivel do icone do item (32 x 32 centrado no no do icone) e o da seta `aponta`
func _rect_do_item(plataforma: Platform) -> Rect2:
	var lado := float(PowerUpIcone.LADO_PX)
	return Rect2(plataforma.icone_power_up.global_position - Vector2(lado, lado) / 2.0, Vector2(lado, lado))


func _verifica_seta_acima_do_item(stage: Node, rotulo: String) -> void:
	var com_item := _plataformas_com_item()
	assert_eq(com_item.size(), 1, "%s: fixture: o palco tem 1 plataforma com item" % rotulo)
	if com_item.size() != 1:
		return
	var item := _rect_do_item(com_item[0])
	var aponta: TextureRect = stage.tutorial_aula.aponta
	assert_true(aponta.visible, "%s: a seta esta visivel" % rotulo)
	var seta := Rect2(aponta.position, aponta.size)
	assert_false(seta.intersects(item), "%s: a seta nao cobre o item (seta %s, item %s)" % [rotulo, str(seta), str(item)])
	assert_lte(seta.end.y, item.position.y, "%s: a seta fica acima do item" % rotulo)
	assert_almost_eq(seta.get_center().x, item.get_center().x, 1.0, "%s: a seta esta centrada no item" % rotulo)


# Item apoiado (pocao): o topo do quadro 32 x 32 fica 27 px acima da linha da superficie
func _verifica_topo_do_item_apoiado(rotulo: String) -> void:
	var com_item := _plataformas_com_item()
	assert_eq(com_item.size(), 1, "%s: fixture: o palco tem 1 plataforma com item" % rotulo)
	if com_item.size() != 1:
		return
	var plataforma: Platform = com_item[0]
	var linha_global: float = plataforma.to_global(Vector2(0.0, plataforma.linha_superficie_pes())).y
	assert_almost_eq(_rect_do_item(plataforma).position.y, linha_global - 27.0, 0.001, "%s: topo do item apoiado" % rotulo)


# C5165 [mutacao]
func test_c5165_seta_acima_do_item_apoiado_na_aula_de_toque() -> void:
	var stage := await _abrir_no_passo("power_up")
	_verifica_topo_do_item_apoiado("toque")
	_verifica_seta_acima_do_item(stage, "toque")


# C5166 [mutacao]
func test_c5166_seta_acima_do_item_apoiado_na_aula_de_teclado() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "fixture: aula de teclado")
	_ir_ao_passo(stage, "power_up")
	_verifica_topo_do_item_apoiado("teclado")
	_verifica_seta_acima_do_item(stage, "teclado")


# Aula do dispositivo (toque ou teclado) aberta no passo `power_up`
func _aula_no_power_up(toque: bool) -> Node:
	var stage := await _stage_do_dispositivo(toque, toque)
	stage._on_Play_button_down()
	assert_eq(stage.aula_nome, ROTEIRO_TOQUE if toque else ROTEIRO_TECLADO, "fixture: aula do dispositivo")
	_ir_ao_passo(stage, "power_up")
	return stage


# C5167 [mutacao]
func test_c5167_frase_do_power_up_de_toque_no_dado_e_no_balao_da_stage() -> void:
	var stage := await _aula_no_power_up(true)
	var passo: Dictionary = TutorialPassoDados.de_passo(stage._runner_aula.passo_ativo())
	assert_true(passo["ok"], "C5167: o passo vira dado")
	assert_eq(passo.get("dado", {}).get("frase"), FRASE_POWER_UP, "C5167: frase do dado")
	assert_eq(_frase(stage), FRASE_POWER_UP, "C5167: frase do balao")


# Retangulo do texto desenhado de cada linha da frase (nao a caixa do Label): largura da linha e altura dos glifos pela
# linha de base, mais 2 px de contorno por lado (e a sombra embaixo)
func _linhas_desenhadas(frase: Label) -> Array[Rect2]:
	var ls := frase.label_settings
	var servidor := TextServerManager.get_primary_interface()
	var rid: RID = ls.font.get_rids()[0]
	var topo: float = frase.position.y + (frase.size.y - frase.get_minimum_size().y) / 2.0
	var passo_y: float = ls.font.get_height(ls.font_size) + ls.line_spacing
	var saida: Array[Rect2] = []
	var linhas := frase.text.split("\n")
	for i in linhas.size():
		var base: float = topo + i * passo_y + ls.font.get_ascent(ls.font_size)
		var cima := INF
		var baixo := -INF
		for letra: String in linhas[i]:
			var glifo: int = servidor.font_get_glyph_index(rid, ls.font_size, letra.unicode_at(0), 0)
			var tamanho: Vector2 = servidor.font_get_glyph_size(rid, Vector2i(ls.font_size, 0), glifo)
			if tamanho.y <= 0.0:
				continue
			var deslocamento: Vector2 = servidor.font_get_glyph_offset(rid, Vector2i(ls.font_size, 0), glifo)
			cima = minf(cima, base + deslocamento.y)
			baixo = maxf(baixo, base + deslocamento.y + tamanho.y)
		assert_lt(cima, baixo, "fixture: a linha %d tem glifos" % i)
		var largura: float = ls.font.get_string_size(linhas[i], HORIZONTAL_ALIGNMENT_LEFT, -1, ls.font_size).x
		var x: float = frase.position.x + (frase.size.x - largura) / 2.0
		saida.append(Rect2(x - 2.0, cima - 2.0, largura + 4.0, baixo - cima + 4.0 + ls.shadow_offset.y))
	return saida


func _verifica_geometria_da_frase(stage: Node, rotulo: String) -> void:
	for altura: float in [640.0, 924.0]:
		for com_safe: bool in [false, true]:
			var caso := "%s h=%d safe=%s" % [rotulo, int(altura), str(com_safe)]
			var tamanho := Vector2(360.0, altura)
			var safe := Rect2(0.0, 32.0, 360.0, altura - 32.0) if com_safe else Rect2()
			stage.apply_layout(tamanho, safe)
			var area := safe if com_safe else Rect2(Vector2.ZERO, tamanho)
			var aula: TutorialAula = stage.tutorial_aula
			var frase: Label = aula.frase
			assert_eq(frase.text, FRASE_POWER_UP, "%s: fixture: a frase do power_up" % caso)
			assert_eq(frase.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER, "%s: fixture: frase centrada" % caso)
			assert_eq(frase.get_line_count(), 2, "%s: 2 linhas" % caso)
			var pular: Rect2 = aula.rect_pular()
			var pausa: Rect2 = stage.pause_botao.rect_botao()
			assert_true(pular.has_area(), "%s: controle: o Pular tem area" % caso)
			assert_true(pausa.has_area(), "%s: controle: a pausa tem area" % caso)
			assert_true(aula.aponta.visible, "%s: controle: a seta esta visivel" % caso)
			var seta := Rect2(aula.aponta.position, aula.aponta.size)
			var linhas := _linhas_desenhadas(frase)
			assert_eq(linhas.size(), 2, "%s: 2 linhas medidas" % caso)
			for linha: Rect2 in linhas:
				assert_lte(linha.size.x, 328.0, "%s: linha ate 328 px (%s)" % [caso, str(linha)])
				assert_true(area.encloses(linha), "%s: linha dentro da area (%s em %s)" % [caso, str(linha), str(area)])
				assert_false(linha.intersects(pular), "%s: linha nao encosta no Pular (%s x %s)" % [caso, str(linha), str(pular)])
				assert_false(linha.intersects(pausa), "%s: linha nao encosta na pausa (%s x %s)" % [caso, str(linha), str(pausa)])
				assert_false(linha.intersects(seta), "%s: linha nao encosta na seta (%s x %s)" % [caso, str(linha), str(seta)])
			var fonte: Font = frase.label_settings.font
			for letra: String in frase.text.replace("\n", ""):
				assert_true(fonte.has_char(letra.unicode_at(0)), "%s: a fonte tem '%s'" % [caso, letra])
			var em_1_linha: float = fonte.get_string_size("Pouse na plataforma", HORIZONTAL_ALIGNMENT_LEFT, -1, frase.label_settings.font_size).x
			assert_gt(em_1_linha, 328.0, "%s: controle: em 1 linha passa de 328" % caso)


# C5169 [mutacao]
func test_c5169_frase_em_2_linhas_sem_encostar_em_nada_na_aula_de_toque() -> void:
	var stage := await _aula_no_power_up(true)
	_verifica_geometria_da_frase(stage, "toque")


# C5170 [mutacao]
func test_c5170_frase_em_2_linhas_sem_encostar_em_nada_na_aula_de_teclado() -> void:
	var stage := await _aula_no_power_up(false)
	_verifica_geometria_da_frase(stage, "teclado")


# Pouso real no item: o check aparece e a seta some; no passo seguinte (com alvo) ela volta
func _verifica_seta_some_no_check(stage: Node, rotulo: String) -> void:
	var com_item := _plataformas_com_item()
	assert_eq(com_item.size(), 1, "%s: fixture: o palco tem 1 plataforma com item" % rotulo)
	if com_item.size() != 1:
		return
	var aula: TutorialAula = stage.tutorial_aula
	assert_true(aula.aponta.visible, "%s: controle: a seta visivel antes do pouso" % rotulo)
	assert_false(aula.check.visible, "%s: controle: sem check antes do pouso" % rotulo)
	await _armar_pouso(stage)
	await _pousar_em(stage, com_item[0])
	assert_true(aula.check.visible, "%s: o check aparece no pouso no item" % rotulo)
	assert_false(aula.aponta.visible, "%s: a seta some junto do check" % rotulo)
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "%s: fixture: o passo seguinte tem alvo" % rotulo)
	assert_true(aula.aponta.visible, "%s: a seta volta no passo seguinte" % rotulo)


# C5302 [mutacao]
func test_c5302_seta_some_quando_o_check_aparece_na_aula_de_toque() -> void:
	var stage := await _aula_no_power_up(true)
	await _verifica_seta_some_no_check(stage, "toque")


func test_c5302_seta_some_quando_o_check_aparece_na_aula_de_teclado() -> void:
	var stage := await _aula_no_power_up(false)
	await _verifica_seta_some_no_check(stage, "teclado")


# Bloco A (#67, linha 11): a seta `aponta` do passo power_up fica acima do item (apoiado na plataforma), sem cobri-lo
func test_f756_a_seta_do_power_up_fica_acima_do_item_sem_cobri_lo_na_aula_de_toque() -> void:
	var stage := await _abrir_no_passo("power_up")
	_verifica_seta_acima_do_item(stage, "toque")


func test_f756_a_seta_do_power_up_fica_acima_do_item_sem_cobri_lo_na_aula_de_teclado() -> void:
	var stage := await _stage_do_dispositivo(false)
	stage._on_Play_button_down()
	assert_eq(stage.aula_nome, ROTEIRO_TECLADO, "fixture: aula de teclado")
	_ir_ao_passo(stage, "power_up")
	_verifica_seta_acima_do_item(stage, "teclado")


# Pouso do `subir` com a cor que o sorteio deu ao gecko (a Stage le a cor do gecko no `add_point`)
func _pisar_com_cor(stage: Node, plataforma: Platform, cor: int) -> void:
	stage.player.set_color(cor)
	_pisar(stage, plataforma)


# Bloco B (corr4, 09 #35): a seta do `subir` segue a cor do gecko; na montagem aponta a da linha 1 com a cor dele (azul -> a)
func test_f756_seta_do_subir_comeca_na_plataforma_da_linha_1_com_a_cor_do_gecko() -> void:
	var stage := await _abrir_no_passo("subir")
	_aponta_sobre(stage, _do_palco(stage, "a"), "subir inicio")
	_pisar_com_cor(stage, _do_palco(stage, "b"), int(_do_palco(stage, "d").color))
	_aponta_sobre(stage, _do_palco(stage, "d"), "pouso em b com cor de d: a seta vai para a da linha 2 com a cor, d")


func test_f756_pouso_em_a_com_cor_sorteada_de_d_aponta_a_seta_sobre_d() -> void:
	var stage := await _abrir_no_passo("subir")
	_pisar_com_cor(stage, _do_palco(stage, "a"), int(_do_palco(stage, "d").color))
	_aponta_sobre(stage, _do_palco(stage, "d"), "pouso em a com cor de d: a seta vai para d")


func test_f756_pouso_em_a_com_cor_sorteada_de_c_aponta_a_seta_sobre_c() -> void:
	var stage := await _abrir_no_passo("subir")
	_pisar_com_cor(stage, _do_palco(stage, "a"), int(_do_palco(stage, "c").color))
	_aponta_sobre(stage, _do_palco(stage, "c"), "pouso em a com cor de c: a seta vai para c")


func test_f756_pouso_em_c_ou_d_aponta_a_seta_sobre_a_da_linha_de_cima_com_a_cor_do_gecko() -> void:
	var stage := await _abrir_no_passo("subir")
	_pisar_com_cor(stage, _do_palco(stage, "c"), int(_do_palco(stage, "f").color))
	_aponta_sobre(stage, _do_palco(stage, "f"), "pouso em c com cor de f: a seta vai para f")
	_pisar_com_cor(stage, _do_palco(stage, "d"), int(_do_palco(stage, "e").color))
	_aponta_sobre(stage, _do_palco(stage, "e"), "pouso em d com cor de e: a seta vai para e")


func test_f756_camaleao_com_cor_que_a_linha_acima_nao_tem_aponta_o_alvo_de_alvos_da_linha() -> void:
	var stage := await _abrir_no_passo("subir")
	var livre_antes: bool = Global.cor_livre
	Global.cor_livre = true
	var cor_de_a: int = int(_do_palco(stage, "a").color)
	_pisar_com_cor(stage, _do_palco(stage, "a"), cor_de_a)
	_aponta_sobre(stage, _do_palco(stage, "c"), "camaleao em a, nenhuma da linha 2 tem a cor: o alvo de alvos da linha 2 (c)")
	_pisar_com_cor(stage, _do_palco(stage, "c"), int(_do_palco(stage, "c").color))
	_aponta_sobre(stage, _do_palco(stage, "e"), "camaleao em c, nenhuma da linha 3 tem a cor: o alvo de alvos da linha 3 (e)")
	Global.cor_livre = livre_antes


# Bloco B (#67, linha 13): no `racha` a seta fica na racha e, depois do pouso nela, passa para a `proxima`
func test_f756_seta_do_racha_vai_da_racha_para_a_proxima_depois_do_pouso_na_racha() -> void:
	var stage := await _abrir_no_passo("racha")
	_aponta_sobre(stage, _do_palco(stage, "racha"), "racha inicio")
	_pisar(stage, _do_palco(stage, "racha"))
	_aponta_sobre(stage, _do_palco(stage, "proxima"), "pouso na racha: a seta vai para a proxima")


# Bloco B (corr4): depois da queda a seta aponta, na linha acima da plataforma onde o gecko foi reposto, a de cor igual a dele;
# reposto na base, a da linha 1 com a cor dele
func test_f756_depois_da_queda_a_seta_aponta_a_linha_acima_do_reposto_com_a_cor_do_gecko() -> void:
	var stage := await _abrir_no_passo("subir")
	_pisar_com_cor(stage, _do_palco(stage, "c"), int(_do_palco(stage, "f").color))
	_aponta_sobre(stage, _do_palco(stage, "f"), "fixture: a seta ja esta em f")
	stage._ultima_plataforma = _do_palco(stage, "b")
	_perder(stage)
	assert_same(stage.player.actual_platform, _do_palco(stage, "b"), "fixture: o gecko foi reposto em b (mel)")
	_aponta_sobre(stage, _do_palco(stage, "d"), "reposto em b (mel): a seta vai para d, a da linha 2 com a cor dele")
	stage._ultima_plataforma = null
	_perder(stage)
	assert_same(stage.player.actual_platform, stage._palco_base, "fixture: sem ultima pisada o gecko volta a base")
	_aponta_sobre(stage, _do_palco(stage, "a"), "reposto na base: a seta vai para a da linha 1 com a cor dele (a)")


# Bloco C (#67, linha 12): o `subir` conclui ao pousar em `e` ou em `f` (linha de cima), com o check e depois `visto`
func test_f756_subir_conclui_ao_pousar_em_e() -> void:
	var stage := await _abrir_no_passo("subir")
	await _armar_pouso(stage)
	await _pousar_em(stage, _do_palco(stage, "e"))
	assert_true(stage._aula_concluindo, "subir conclui ao pousar em e")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(_valor_no_cfg("visto"), true, "concluir o subir em e grava tutorial/visto")


func test_f756_subir_conclui_ao_pousar_em_f() -> void:
	var stage := await _abrir_no_passo("subir")
	await _armar_pouso(stage)
	await _pousar_em(stage, _do_palco(stage, "f"))
	assert_true(stage._aula_concluindo, "subir conclui ao pousar em f")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(_valor_no_cfg("visto"), true, "concluir o subir em f grava tutorial/visto")


# Bloco C: 3 pousos seguidos em plataformas de baixo (o `pontuou_3` antigo) nao concluem mais o `subir`
func test_f756_subir_nao_conclui_com_pousos_em_a_b_c_e_d() -> void:
	var stage := await _abrir_no_passo("subir")
	var eventos: Array[StringName] = []
	stage.tutorial_eventos.evento.connect(func(nome: StringName) -> void: eventos.append(nome))
	await _armar_pouso(stage)
	for id: String in ["a", "b", "c", "d"]:
		await _pousar_em(stage, _do_palco(stage, id))
	assert_true(eventos.has(&"pontuou_3"), "fixture: o jogo ainda emite pontuou_3 (3 pousos seguidos)")
	assert_eq(eventos.count(&"pousou_na_cor"), 0, "pouso fora da linha de cima nao emite pousou_na_cor")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "subir", "3 pousos em a/b/c/d nao concluem o subir")
	assert_false(stage._aula_concluindo, "sem conclusao pendente")
	assert_null(_valor_no_cfg("visto"), "nada gravado")


# Bloco C (#67, linha 13): sair da racha nao conclui mais o passo; pousar na racha tambem nao; pousar na `proxima` conclui
func test_f756_racha_nao_conclui_ao_sair_da_racha_nem_ao_pousar_nela() -> void:
	var stage := await _abrir_no_passo("racha")
	var eventos: Array[StringName] = []
	stage.tutorial_eventos.evento.connect(func(nome: StringName) -> void: eventos.append(nome))
	await _armar_pouso(stage)
	await _pousar_em(stage, _do_palco(stage, "racha"))
	assert_eq(eventos.count(&"pousou_na_cor"), 0, "pouso na racha nao emite pousou_na_cor")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "pousar na racha nao conclui o passo")
	stage.tutorial_eventos.emitir(&"saiu_da_que_racha")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "sair da racha nao conclui o passo")
	assert_false(stage.tutorial_aula.check.visible, "sem check depois de sair da racha")


func test_f756_racha_conclui_ao_pousar_na_proxima() -> void:
	var stage := await _abrir_no_passo("racha")
	await _armar_pouso(stage)
	await _pousar_em(stage, _do_palco(stage, "proxima"))
	assert_true(stage.tutorial_aula.check.visible, "pousar na proxima conclui o passo e mostra o check")
	stage.avancar_check(stage.DURACAO_CHECK_S)
	assert_eq(stage._runner_aula.passo_ativo()["id"], "muda_cor", "depois do check o passo e o muda_cor")


# Bloco C (#67, linha 13): a racha quebrou (ou quebra) e o gecko caiu: o palco do passo remonta (racha inteira, gecko na base, seta na racha)
func test_f756_queda_depois_da_quebra_da_racha_remonta_o_palco_do_passo() -> void:
	var stage := await _abrir_no_passo("racha")
	var racha := _do_palco(stage, "racha")
	_pisar(stage, racha)
	_aponta_sobre(stage, _do_palco(stage, "proxima"), "fixture: a seta ja esta na proxima")
	racha.iniciar_desmoronamento(0.01)
	assert_true(racha.esta_desmoronando(), "fixture: a racha comecou a quebrar")
	var id_da_racha_antiga: int = racha.get_instance_id()
	stage._ultima_plataforma = racha
	_perder(stage)
	await wait_process_frames(2)
	var nova := _do_palco(stage, "racha")
	assert_ne(nova.get_instance_id(), id_da_racha_antiga, "o palco remontou: a racha e outra instancia")
	assert_false(nova.esta_desmoronando(), "a racha do palco remontado esta inteira")
	assert_false(nova.desmoronada, "a racha do palco remontado nao quebrou")
	assert_true(nova.e_que_racha(), "a racha do palco remontado segue sendo a que racha")
	assert_same(stage.player.actual_platform, stage._palco_base, "o gecko volta a base do palco")
	assert_eq(stage.player.global_position.x, 140.0, "o gecko volta a posicao de partida do passo (130 + 10)")
	_aponta_sobre(stage, nova, "palco remontado: a seta volta para a racha")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "o passo segue o racha")


# Bloco C, caminho real: o gecko pousa na racha, ela quebra por completo (fisica e relogio do jogo), ele cai pelo CheckPlayer e o
# palco do passo remonta sozinho (sem chamar o handler de queda a mao)
func test_f756_racha_que_quebra_com_o_gecko_em_cima_remonta_o_palco_pela_queda_real() -> void:
	var stage := await _abrir_no_passo("racha")
	await _armar_pouso(stage)
	var id_antigo: int = _do_palco(stage, "racha").get_instance_id()
	await _pousar_em(stage, _do_palco(stage, "racha"))
	var remontou := false
	for i in 4000:
		var atuais: Array[Platform] = stage._palco_aula.plataformas_de_ids(["racha"])
		if atuais.size() == 1 and atuais[0].get_instance_id() != id_antigo:
			remontou = true
			break
		await wait_physics_frames(1)
	var atual_dbg: Array[Platform] = stage._palco_aula.plataformas_de_ids(["racha"])
	var dbg := "n=%d y=%s ap=%s state=%s" % [atual_dbg.size(), str(stage.player.global_position), str(stage._palco_aula.id_de(stage.player.actual_platform)), str(stage.ultimo_estado["state"])]
	if atual_dbg.size() == 1:
		dbg += " desm=%s ando=%s shape_off=%s" % [str(atual_dbg[0].desmoronada), str(atual_dbg[0].esta_desmoronando()), str(atual_dbg[0].shape.disabled)]
	assert_true(remontou, "a queda real depois da quebra remontou o palco do passo racha: %s" % dbg)
	if not remontou:
		return
	var nova := _do_palco(stage, "racha")
	assert_false(nova.esta_desmoronando(), "a racha do palco remontado esta inteira")
	assert_false(nova.desmoronada, "a racha do palco remontado nao quebrou")
	assert_ne(stage.ultimo_estado["state"], GameState.STATE_LOST, "a queda na aula nao derrota")
	assert_eq(stage._runner_aula.passo_ativo()["id"], "racha", "o passo segue o racha")


# f756 T8 corr3 (bloco B, 06-rereview-1 Aviso 1): pouso pelo caminho real. Diferente de `_pousar_em`, NAO troca a cor do gecko antes
# do pouso: a cor que ele assume vem do sorteio do Player (change_color_random -> ReachableColors.cor_no_pouso)
func _pousar_pelo_sorteio_em(stage: Node, plataforma: Platform) -> void:
	var pousos: Array[int] = [0]
	var contar := func() -> void: pousos[0] += 1
	stage.player.add_point.connect(contar)
	stage.player._guarda_reaparecimento = false
	stage.player.global_position = Vector2(plataforma.global_position.x, plataforma.topo_global() - 60.0)
	stage.player.velocity = Vector2.ZERO
	stage.player.can_change_color = false
	for i in 300:
		if pousos[0] > 0:
			break
		await wait_physics_frames(1)
	stage.player.add_point.disconnect(contar)
	assert_gt(pousos[0], 0, "fixture: o gecko pousou em %s" % plataforma.get_meta(PalcoDaAula.META_ID, "?"))


# f756 T8 corr3 (bloco B): o pouso na racha sorteia a cor da proxima (a unica candidata da linha de cima), sem set_color previo
func test_f756_pouso_na_racha_sorteia_a_cor_da_proxima_pelo_caminho_real() -> void:
	var stage := await _abrir_no_passo("racha")
	await _armar_pouso(stage)
	var racha := _do_palco(stage, "racha")
	var proxima := _do_palco(stage, "proxima")
	await _pousar_pelo_sorteio_em(stage, racha)
	assert_eq(int(stage.player.color), int(proxima.color), "pouso na racha: a cor do gecko e a sorteada, igual a da proxima")
	_assert_seta_na_cor_do_gecko(stage, "pouso na racha")


# f756 T8 corr3 (bloco B): no subir o gecko (azul) pousa em `a` (gelo) e o sorteio da a cor de `c` ou `d` (a linha de cima),
# entao o caminho a -> c -> e e jogavel sem set_color previo
func test_f756_pouso_em_a_no_subir_sorteia_cor_de_c_ou_d_pelo_caminho_real() -> void:
	var stage := await _abrir_no_passo("subir")
	await _armar_pouso(stage)
	var a := _do_palco(stage, "a")
	var cores_de_cima: Array[int] = [int(_do_palco(stage, "c").color), int(_do_palco(stage, "d").color)]
	assert_eq(int(stage.player.color), int(a.color), "fixture: o gecko do subir tem a cor de a")
	await _pousar_pelo_sorteio_em(stage, a)
	assert_has(cores_de_cima, int(stage.player.color), "pouso em a: a cor sorteada e a de c ou d")
	_assert_seta_na_cor_do_gecko(stage, "pouso em a")


# f756 T8 corr6 (C, 09 #35): a regra do dono, a seta segue a cor do gecko. A plataforma sob a seta (a de x igual ao centro dela, a
# de topo mais proximo abaixo da ponta) tem a cor que o gecko tem agora
func _assert_seta_na_cor_do_gecko(stage: Node, rotulo: String) -> void:
	var aponta: TextureRect = stage.tutorial_aula.aponta
	var ponta_y: float = aponta.position.y + aponta.size.y
	var centro_x: float = aponta.position.x + aponta.size.x / 2.0
	var apontada: Platform = null
	for item in Global.platforms:
		var plataforma := item as Platform
		if not is_instance_valid(plataforma) or absf(plataforma.global_position.x - centro_x) > 1.0:
			continue
		if plataforma.topo_global() < ponta_y:
			continue
		if apontada == null or plataforma.topo_global() < apontada.topo_global():
			apontada = plataforma
	assert_not_null(apontada, "%s: a seta aponta alguma plataforma" % rotulo)
	assert_eq(int(apontada.color), int(stage.player.color), "%s: a plataforma apontada pela seta tem a cor do gecko" % rotulo)
