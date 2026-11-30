extends GutTest

# f665 T3: Sair e Reiniciar da pausa por modo. Stage real com a recarga espiada pela seam `recarregar_cena` (o GUT nao
# troca a cena do proprio runner). Classico/Puro/Tempo/teste gravam Last/Best com os pontos atuais (nunca negativo),
# sem som nem animacao de derrota; Zen e Diario nao gravam; o Diario so tem Sair (Reiniciar oculto e ignorado). O
# Reiniciar liga a flag "iniciar ao nascer" de Global, consumida uma vez pela Stage nova. Recordes isolados por teste
# (`Global.isolar_recordes`) e store do dia no caminho isolado pelo gut_pre_run.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const DIA_BASE := 19675
const CAMINHO_STORE := "user://desafio_diario_test_suite.cfg"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const SAIR := &"sair"
const REINICIAR := &"reiniciar"

var _modo_original: StringName
var _dia_inicial_original: int
var _teste_habilitado_original: bool
var _espelho_original: bool
var _flag_ao_entrar: bool = false
var _recargas: Array = []


func before_each() -> void:
	_flag_ao_entrar = Global.iniciar_ao_nascer
	Global.iniciar_ao_nascer = false
	_modo_original = Global.get_modo_jogo()
	_dia_inicial_original = Global.dia_inicial
	_teste_habilitado_original = Global.modos_teste_habilitado
	_espelho_original = Global.tutorial_visto_espelho
	DirAccess.remove_absolute(CAMINHO_STORE)
	Global.isolar_recordes()
	Global.aplicar_dia_inicial(str(DIA_BASE), true)
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_recargas = []


func after_each() -> void:
	get_tree().paused = false
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
	Global.set_modo_jogo(_modo_original, false)
	Global.dia_inicial = _dia_inicial_original
	Global.modos_teste_habilitado = _teste_habilitado_original
	Global.tutorial_visto_espelho = _espelho_original
	Global.platforms = []
	MusicManager.definir_pausado(false)
	DirAccess.remove_absolute(CAMINHO_STORE)


# Spy do store do dia: conta as gravacoes de resultado (o Sair do Diario nunca grava)
class StoreEspiao:
	extends DesafioDiarioStore
	var gravacoes: int = 0

	func gravar_resultado(dia: int, pontos: int) -> void:
		gravacoes += 1
		super(dia, pontos)


func _stage(id: StringName) -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(id, false)
	_recargas.clear()
	var stage: Node = load(STAGE_SCENE).instantiate()
	stage.recarregar_cena = func() -> void: _recargas.append("recarga")
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	return stage


func _liberar(stage: Node) -> void:
	remove_child(stage)
	stage.free()


# Last e Best do modo: o segundo `set_score` deixa Last = `last` e Best = max(best, last)
func _semear(id: StringName, last: int, best: int) -> void:
	var keeper := Global.keeper_do_modo(id)
	keeper.set_score(best)
	keeper.set_score(last)


# Partida com `pontos`, pausa e a acao pedida; devolve o que ficou depois (a Stage e liberada antes de voltar)
func _executar(id: StringName, acao: StringName, pontos: int, last0: int, best0: int) -> Dictionary:
	_semear(id, last0, best0)
	var stage := _stage(id)
	stage._on_Play_button_down()
	stage.points = pontos
	assert_true(stage._pausar(), "fixture: a pausa abriu o overlay (%s)" % id)
	var atenuado_na_pausa: bool = MusicManager.esta_atenuado()
	if acao == SAIR:
		stage._sair_da_pausa()
	else:
		stage._reiniciar_da_pausa()
	var keeper := Global.keeper_do_modo(id)
	var r := {
		"last": keeper.last,
		"best": keeper.best,
		"recargas": _recargas.size(),
		"pausada": get_tree().paused,
		"overlay_aberto": stage.pause_overlay.esta_aberto(),
		"opcoes_abertas": stage.options_screen.esta_aberta(),
		"atenuado_na_pausa": atenuado_na_pausa,
		"atenuado_depois": MusicManager.esta_atenuado(),
		"lose_tocando": stage.loseaudio.playing,
		"animacao": String(stage.animation.current_animation),
		"jogador_terminou": stage.player.is_end(),
		"flag": Global.iniciar_ao_nascer,
		"modo": Global.get_modo_jogo(),
	}
	_liberar(stage)
	Global.iniciar_ao_nascer = false
	return r


# Grava Last = pontos e Best = max(best0, pontos), sem som/animacao de derrota e com 1 recarga
func _confere_grava(r: Dictionary, pontos: int, best0: int, tag: String) -> void:
	assert_eq(r["last"], pontos, "%s: Last = pontos atuais" % tag)
	assert_eq(r["best"], maxi(best0, pontos), "%s: Best = max(Best anterior, pontos)" % tag)
	assert_eq(r["recargas"], 1, "%s: recarga pedida 1x" % tag)
	assert_false(r["lose_tocando"], "%s: sem som de derrota" % tag)
	assert_ne(r["animacao"], "lose_animation", "%s: sem animacao de derrota" % tag)
	assert_false(r["jogador_terminou"], "%s: sem lose_game" % tag)


func test_c1150_sair_no_classico_com_7_pontos_grava_last_e_best_sem_som_nem_animacao() -> void:
	for best0 in [3, 12]:
		var r := _executar(GameModes.ID_CLASSICO, SAIR, 7, 1, best0)
		_confere_grava(r, 7, best0, "C1150 Sair Classico Best anterior %d" % best0)


func test_c1151_reiniciar_no_classico_com_7_pontos_grava_last_e_best_sem_som_nem_animacao() -> void:
	for best0 in [3, 12]:
		var r := _executar(GameModes.ID_CLASSICO, REINICIAR, 7, 1, best0)
		_confere_grava(r, 7, best0, "C1151 Reiniciar Classico Best anterior %d" % best0)


func test_c1152_tempo_com_n_pontos_sair_e_reiniciar_gravam_last_sem_som_nem_animacao() -> void:
	for acao in [SAIR, REINICIAR]:
		var r := _executar(GameModes.ID_TEMPO, acao, 4, 1, 2)
		_confere_grava(r, 4, 2, "C1152 %s Tempo" % acao)


func test_c1153_puro_segue_o_classico_sair_e_reiniciar_gravam_last_e_best() -> void:
	for acao in [SAIR, REINICIAR]:
		var r := _executar(GameModes.ID_PURO, acao, 6, 1, 3)
		_confere_grava(r, 6, 3, "C1153 %s Puro" % acao)


func test_c1164_modo_teste_segue_o_classico_sair_e_reiniciar_gravam_last_e_best() -> void:
	Global.modos_teste_habilitado = true
	var modo_teste: GameMode = GameModes.lista(true).back()
	assert_ne(modo_teste.id, GameModes.ID_CLASSICO, "fixture: o ultimo do seletor com a flag e o modo de teste")
	for acao in [SAIR, REINICIAR]:
		var r := _executar(modo_teste.id, acao, 5, 1, 2)
		_confere_grava(r, 5, 2, "C1164 %s teste" % acao)


func test_c1154_pausa_antes_do_primeiro_ponto_grava_last_zero_nunca_negativo() -> void:
	for acao in [SAIR, REINICIAR]:
		var r := _executar(GameModes.ID_CLASSICO, acao, -1, 5, 9)
		assert_eq(r["last"], 0, "C1154 %s: points == -1 grava Last = 0, nunca -1" % acao)
		assert_eq(r["best"], 9, "C1154 %s: Best anterior preservado" % acao)
		assert_eq(r["recargas"], 1, "C1154 %s: recarga pedida 1x" % acao)


func test_c1155_zen_sair_e_reiniciar_nao_alteram_last_nem_best() -> void:
	for acao in [SAIR, REINICIAR]:
		var r := _executar(GameModes.ID_ZEN, acao, 8, 5, 9)
		assert_eq(r["last"], 5, "C1155 %s: Last do Zen intacto" % acao)
		assert_eq(r["best"], 9, "C1155 %s: Best do Zen intacto" % acao)
		assert_eq(r["recargas"], 1, "C1155 %s: recarga pedida 1x" % acao)


func test_c1156_diario_sair_nao_grava_resultado_nem_devolve_tentativa_nem_toca_recordes() -> void:
	_semear(GameModes.ID_CLASSICO, 5, 9)
	_semear(GameModes.ID_DIARIO, 2, 4)
	var stage := _stage(GameModes.ID_DIARIO)
	var espiao := StoreEspiao.new(CAMINHO_STORE)
	stage._store_diario = espiao
	stage._on_Play_button_down()
	stage.points = 6
	assert_true(stage._pausar(), "fixture: a pausa abriu o overlay no Diario")
	stage._sair_da_pausa()
	var recargas := _recargas.size()
	var gravacoes := espiao.gravacoes
	var pausada := get_tree().paused
	_liberar(stage)
	var disco := DesafioDiarioStore.new(CAMINHO_STORE)
	assert_eq(recargas, 1, "C1156: o Sair do Diario pede a recarga 1x")
	assert_false(pausada, "C1156: o Sair do Diario despausa a arvore")
	assert_eq(gravacoes, 0, "C1156: gravar_resultado nao e chamado")
	assert_eq(disco.resultado_do(DIA_BASE), 0, "C1156: resultado do dia segue 0")
	assert_false(disco.tentativa_disponivel(DIA_BASE), "C1156: a tentativa gasta no Play segue gasta")
	assert_eq(Global.keeper_do_modo(GameModes.ID_DIARIO).last, 2, "C1156: Last do Diario intacto")
	assert_eq(Global.keeper_do_modo(GameModes.ID_DIARIO).best, 4, "C1156: Best do Diario intacto")
	assert_eq(Global.keeper_do_modo(GameModes.ID_CLASSICO).last, 5, "C1156: Last do Classico intacto")
	assert_eq(Global.keeper_do_modo(GameModes.ID_CLASSICO).best, 9, "C1156: Best do Classico intacto")


func test_c1157_diario_acao_de_reiniciar_chamada_direto_nao_faz_nada() -> void:
	var stage := _stage(GameModes.ID_DIARIO)
	stage._on_Play_button_down()
	stage.points = 3
	assert_true(stage._pausar(), "fixture: a pausa abriu o overlay no Diario")
	stage._reiniciar_da_pausa()
	var pausada := get_tree().paused
	var aberto: bool = stage.pause_overlay.esta_aberto()
	var recargas := _recargas.size()
	var flag := Global.iniciar_ao_nascer
	_liberar(stage)
	assert_true(pausada, "C1157: a arvore segue pausada")
	assert_true(aberto, "C1157: o overlay segue aberto")
	assert_eq(recargas, 0, "C1157: recarregar_cena nao e chamado")
	assert_false(flag, "C1157: a flag de nascer jogando nao liga")


func test_c1158_sair_nao_liga_a_flag_e_reiniciar_liga_mantendo_o_modo() -> void:
	for id in [GameModes.ID_CLASSICO, GameModes.ID_TEMPO, GameModes.ID_ZEN]:
		var sair := _executar(id, SAIR, 2, 0, 0)
		assert_false(sair["flag"], "C1158 %s: Sair nao liga a flag (nasce no menu)" % id)
		assert_eq(sair["modo"], id, "C1158 %s: Sair mantem o modo" % id)
		var reiniciar := _executar(id, REINICIAR, 2, 0, 0)
		assert_true(reiniciar["flag"], "C1158 %s: Reiniciar liga a flag" % id)
		assert_eq(reiniciar["modo"], id, "C1158 %s: Reiniciar mantem o modo" % id)


func test_sair_zera_a_flag_de_nascer_jogando_sobrada() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	stage._on_Play_button_down()
	stage.points = 3
	assert_true(stage._pausar(), "fixture: a pausa abriu o overlay")
	Global.iniciar_ao_nascer = true
	stage._sair_da_pausa()
	var flag := Global.iniciar_ao_nascer
	_liberar(stage)
	assert_false(flag, "Sair zera a flag semeada (sobra de recarga falha)")


func test_c1159_flag_e_consumida_uma_vez_e_a_stage_seguinte_nasce_no_menu() -> void:
	Global.iniciar_ao_nascer = true
	var primeira := _stage(GameModes.ID_CLASSICO)
	var iniciada: bool = primeira.started
	var estado := String(primeira.ultimo_estado.get("state", ""))
	var flag_depois := Global.iniciar_ao_nascer
	var tutorial_aberto: bool = primeira.tutorial_card.esta_aberto()
	var iniciado_global := Global.is_iniciado()
	_liberar(primeira)
	assert_true(iniciada, "C1159: a Stage com a flag nasce com a partida iniciada")
	assert_eq(estado, String(GameState.STATE_PLAYING), "C1159: pelo caminho do Play (estado playing)")
	assert_true(iniciado_global, "C1159: Global.is_iniciado true")
	assert_false(flag_depois, "C1159: a flag foi zerada ao consumir")
	assert_false(tutorial_aberto, "C1159: Reiniciar nao reabre o tutorial ja visto")
	var segunda := _stage(GameModes.ID_CLASSICO)
	var segunda_iniciada: bool = segunda.started
	_liberar(segunda)
	assert_false(segunda_iniciada, "C1159: a segunda Stage nasce no menu")


func test_c1160_sair_sai_do_estado_de_pausa() -> void:
	var r := _executar_com_opcoes(SAIR)
	_confere_saiu_da_pausa(r, "C1160 Sair")


func test_c1160_reiniciar_sai_do_estado_de_pausa() -> void:
	var r := _executar_com_opcoes(REINICIAR)
	_confere_saiu_da_pausa(r, "C1160 Reiniciar")


func _executar_com_opcoes(acao: StringName) -> Dictionary:
	var stage := _stage(GameModes.ID_CLASSICO)
	stage._on_Play_button_down()
	stage.points = 2
	stage._pausar()
	stage._abrir_opcoes_da_pausa()
	var r := {"opcoes_antes": stage.options_screen.esta_aberta(), "atenuado_na_pausa": MusicManager.esta_atenuado()}
	if acao == SAIR:
		stage._sair_da_pausa()
	else:
		stage._reiniciar_da_pausa()
	r["pausada"] = get_tree().paused
	r["overlay_aberto"] = stage.pause_overlay.esta_aberto()
	r["opcoes_abertas"] = stage.options_screen.esta_aberta()
	r["atenuado_depois"] = MusicManager.esta_atenuado()
	_liberar(stage)
	Global.iniciar_ao_nascer = false
	return r


func _confere_saiu_da_pausa(r: Dictionary, tag: String) -> void:
	assert_true(r["opcoes_antes"], "%s: fixture: Opcoes abertas antes da acao" % tag)
	assert_true(r["atenuado_na_pausa"], "%s: fixture: a musica estava atenuada na pausa" % tag)
	assert_false(r["pausada"], "%s: get_tree().paused false" % tag)
	assert_false(r["overlay_aberto"], "%s: overlay fechado" % tag)
	assert_false(r["opcoes_abertas"], "%s: Opcoes fechadas" % tag)
	assert_false(r["atenuado_depois"], "%s: MusicManager.definir_pausado(false) aplicado" % tag)


func test_c1161_a_flag_nasce_zerada_neste_arquivo() -> void:
	assert_false(_flag_ao_entrar, "C1161: nenhum teste anterior deixou a flag ligada em Global")
	assert_false(Global.iniciar_ao_nascer, "C1161: a fixture zerou a flag")


func test_c1162_o_overlay_mostra_o_que_a_acao_executa_por_modo() -> void:
	# [modo, Reiniciar visivel/acionavel]: Diario oculta e ignora; os demais mostram e executam
	for caso in [[GameModes.ID_CLASSICO, true], [GameModes.ID_DIARIO, false], [GameModes.ID_ZEN, true]]:
		var id: StringName = caso[0]
		var esperado: bool = caso[1]
		var stage := _stage(id)
		stage._on_Play_button_down()
		stage._pausar()
		var overlay: PauseOverlay = stage.pause_overlay
		assert_true(overlay.permite_sair, "C1162 %s: Sair visivel" % id)
		assert_eq(overlay.permite_reiniciar, esperado, "C1162 %s: Reiniciar visivel == predicado da regra" % id)
		assert_eq(overlay.permite_reiniciar, stage.regra.permite_reiniciar_pela_pausa(), "C1162 %s: overlay == regra" % id)
		assert_eq(overlay.rect_reiniciar().size.x > 0.0, esperado, "C1162 %s: botao ocupa area so se visivel" % id)
		overlay.reiniciar.emit()
		assert_eq(_recargas.size(), 1 if esperado else 0, "C1162 %s: a acao executa so se o botao aparece" % id)
		assert_eq(get_tree().paused, not esperado, "C1162 %s: a arvore despausa so se a acao executou" % id)
		get_tree().paused = false
		Global.iniciar_ao_nascer = false
		_liberar(stage)
