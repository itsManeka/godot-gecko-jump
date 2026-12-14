extends GutTest

# f673 T5: o overlay de derrota ligado na Stage real. Abre so no fim da animacao (nunca no Zen), as 3 saidas ajustam as
# flags de Global e recarregam a Stage 1x pela seam `recarregar_cena`, a Stage nova consome a flag de `Ver ranking`, e o
# mundo congela atras do overlay sem pausar a arvore (D2). Servico de ranking desligado: nenhum envio, nenhum sinal.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const FRAMES: int = 20

var _modo_original: StringName
var _espelho_original: bool
var _stages: Array[Node] = []


# Stage que so registra os pedidos de abertura do ranking (a abertura real faria rede e dialogo)
class StageRankingEspia:
	extends "res://scenes/Stage.gd"
	var pedidos: Array = []

	func abrir_ranking(modo_id: String = "", escopo: String = "all") -> void:
		pedidos.append([modo_id, escopo])


func before_each() -> void:
	_modo_original = Global.get_modo_jogo()
	_espelho_original = Global.tutorial_visto_espelho
	Global.isolar_recordes()
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
	Global.ranking_ao_nascer_modo = ""
	RankingService.ligado = false
	_stages = []


func after_each() -> void:
	get_tree().paused = false
	for stage: Node in _stages:
		if is_instance_valid(stage):
			if stage.get_parent() != null:
				stage.get_parent().remove_child(stage)
			stage.free()
	_stages = []
	Global.iniciado = false
	Global.iniciar_ao_nascer = false
	Global.ranking_ao_nascer_modo = ""
	Global.set_modo_jogo(_modo_original, false)
	Global.tutorial_visto_espelho = _espelho_original
	Global.platforms = []
	# As derrotas destes testes gravam recorde nos keepers em memoria: zera-os para nao vazar aos arquivos seguintes
	Global.isolar_recordes()


func _stage(id: StringName, espia: bool = false) -> Node:
	Global.iniciado = false
	Global.set_modo_jogo(id, false)
	var stage: Node = load(STAGE_SCENE).instantiate()
	if espia:
		stage.set_script(StageRankingEspia)
	stage.recarregar_cena = func() -> void: pass
	add_child(stage)
	stage.apply_layout(VISIVEL, SAFE)
	_stages.append(stage)
	return stage


func _derrotar(stage: Node, pontos: int = 7) -> void:
	stage._on_Play_button_down()
	stage.points = pontos
	stage._encerrar_partida(stage.player)


# Stage derrotada com a seam de recarga contando os pedidos
func _stage_derrotada(id: StringName, recargas: Array) -> Node:
	var stage := _stage(id)
	stage.recarregar_cena = func() -> void: recargas.append(1)
	_derrotar(stage)
	stage._on_animacao_derrota_terminou()
	return stage


func test_c1401_overlay_so_abre_no_fim_da_animacao_e_nunca_no_zen() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	assert_false(stage.derrota_overlay.visible, "C1401: fechado ao nascer")
	_derrotar(stage)
	assert_false(stage.derrota_overlay.visible, "C1401: a derrota em si nao abre o overlay")
	assert_false(stage.derrota_overlay.esta_aberto(), "C1401: nao esta aberto antes do fim da animacao")
	stage._on_animacao_derrota_terminou()
	assert_true(stage.derrota_overlay.visible, "C1401: abre em _on_animacao_derrota_terminou")
	assert_true(stage.derrota_overlay.esta_aberto(), "C1401: aberto apos o fim da animacao")
	var zen := _stage(GameModes.ID_ZEN)
	zen._on_Play_button_down()
	zen._on_animacao_derrota_terminou()
	assert_false(zen.derrota_overlay.visible, "C1401: no Zen nenhuma chamada abre o overlay")


func test_c1402_cada_saida_ajusta_a_flag_e_recarrega_uma_vez() -> void:
	var recargas: Array = []
	var jogar := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	jogar.derrota_overlay.jogar_de_novo.emit()
	assert_true(Global.iniciar_ao_nascer, "C1402: Jogar de novo liga iniciar_ao_nascer")
	assert_eq(Global.ranking_ao_nascer_modo, "", "C1402: Jogar de novo nao pede o ranking")
	assert_eq(recargas.size(), 1, "C1402: Jogar de novo recarrega 1 vez")
	Global.iniciar_ao_nascer = false
	recargas.clear()
	var menu := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	Global.iniciar_ao_nascer = true
	menu.derrota_overlay.menu.emit()
	assert_false(Global.iniciar_ao_nascer, "C1402: Menu zera iniciar_ao_nascer")
	assert_eq(Global.ranking_ao_nascer_modo, "", "C1402: Menu nao pede o ranking")
	assert_eq(recargas.size(), 1, "C1402: Menu recarrega 1 vez")
	recargas.clear()
	var ranking := _stage_derrotada(GameModes.ID_PURO, recargas)
	ranking.derrota_overlay.ver_ranking.emit()
	assert_false(Global.iniciar_ao_nascer, "C1402: Ver ranking nao inicia a partida")
	assert_eq(Global.ranking_ao_nascer_modo, "puro", "C1402: Ver ranking guarda o modo da partida")
	assert_eq(recargas.size(), 1, "C1402: Ver ranking recarrega 1 vez")
	ranking.derrota_overlay.menu.emit()
	assert_eq(recargas.size(), 1, "C1402: segunda saida na mesma Stage nao recarrega de novo")


func test_c1411_jogar_de_novo_passa_iniciar_true_e_modo_vazio_ao_helper() -> void:
	var recargas: Array = []
	var stage := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	stage.derrota_overlay.jogar_de_novo.emit()
	assert_true(Global.iniciar_ao_nascer, "C1411: Jogar de novo passa iniciar=true ao helper")
	assert_eq(Global.ranking_ao_nascer_modo, "", "C1411: Jogar de novo passa o modo vazio ao helper")
	assert_eq(recargas.size(), 1, "C1411: Jogar de novo recarrega 1 vez")


func test_c1412_ver_ranking_passa_iniciar_false_e_o_modo_atual_ao_helper() -> void:
	var recargas: Array = []
	var stage := _stage_derrotada(GameModes.ID_PURO, recargas)
	stage.derrota_overlay.ver_ranking.emit()
	assert_false(Global.iniciar_ao_nascer, "C1412: Ver ranking passa iniciar=false ao helper")
	assert_eq(Global.ranking_ao_nascer_modo, "puro", "C1412: Ver ranking passa o modo atual ao helper")
	assert_eq(recargas.size(), 1, "C1412: Ver ranking recarrega 1 vez")


func test_c1413_menu_passa_iniciar_false_e_modo_vazio_ao_helper() -> void:
	var recargas: Array = []
	var stage := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	Global.iniciar_ao_nascer = true
	stage.derrota_overlay.menu.emit()
	assert_false(Global.iniciar_ao_nascer, "C1413: Menu passa iniciar=false ao helper")
	assert_eq(Global.ranking_ao_nascer_modo, "", "C1413: Menu passa o modo vazio ao helper")
	assert_eq(recargas.size(), 1, "C1413: Menu recarrega 1 vez")


func test_c1414_guarda_de_reentrada_do_helper_recarrega_uma_vez() -> void:
	var recargas: Array = []
	var stage := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	stage.derrota_overlay.menu.emit()
	stage.derrota_overlay.jogar_de_novo.emit()
	stage.derrota_overlay.ver_ranking.emit()
	assert_eq(recargas.size(), 1, "C1414: segunda e terceira saidas na mesma Stage nao recarregam de novo")


func test_c1403_stage_nova_com_a_flag_abre_o_ranking_do_dia_e_zera() -> void:
	Global.ranking_ao_nascer_modo = "classico"
	var com_flag := _stage(GameModes.ID_CLASSICO, true)
	assert_eq(com_flag.pedidos.size(), 1, "C1403: abrir_ranking chamado 1 vez com a flag")
	assert_eq(com_flag.pedidos[0], ["classico", "daily"], "C1403: abrir_ranking(modo, daily)")
	assert_eq(Global.ranking_ao_nascer_modo, "", "C1403: a flag e zerada ao consumir")
	var sem_flag := _stage(GameModes.ID_CLASSICO, true)
	assert_eq(sem_flag.pedidos.size(), 0, "C1403: sem flag nenhuma abertura")
	var recargas: Array = []
	var diario := _stage_derrotada(GameModes.ID_DIARIO, recargas)
	diario.derrota_overlay.ver_ranking.emit()
	assert_eq(Global.ranking_ao_nascer_modo, "diario", "C1403: Diario guarda o modo na flag")
	var seguinte := _stage(GameModes.ID_DIARIO, true)
	assert_eq(seguinte.pedidos.size(), 1, "C1403: Diario abre o ranking 1 vez")
	assert_eq(seguinte.pedidos[0], ["diario", "daily"], "C1403: Diario tambem abre no escopo daily")


func test_c1404_overlay_aberto_nao_pausa_e_mantem_lost_e_recorde() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	_derrotar(stage, 9)
	var recorde: int = Global.get_best_score()
	stage._on_animacao_derrota_terminou()
	assert_false(get_tree().paused, "C1404: abrir o overlay nao pausa a arvore")
	assert_false(stage._pausar(), "C1404: _pausar recusa com o overlay aberto")
	assert_false(get_tree().paused, "C1404: a arvore segue rodando")
	assert_eq(stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1404: o estado publicado segue lost")
	assert_eq(Global.get_best_score(), recorde, "C1404: o recorde fica igual ao gravado na derrota")
	assert_eq(recorde, 9, "C1404: o recorde e o da partida (9)")


func test_c1405_mundo_congela_atras_do_overlay() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	stage._on_Play_button_down()
	await wait_physics_frames(10)
	var scroll: Node = stage.get_node("ScrollLevel")
	var antes: float = scroll.position_scrolled
	await wait_physics_frames(10)
	assert_gt(scroll.position_scrolled, antes, "C1405: controle, o scroll corre com a partida iniciada")
	stage.points = 3
	stage._encerrar_partida(stage.player)
	stage._on_animacao_derrota_terminou()
	assert_false(Global.is_iniciado(), "C1405: o overlay aberto congela pelo gate de iniciado")
	var y_scroll: float = scroll.running_platforms.position.y
	var rolado: float = scroll.position_scrolled
	await wait_physics_frames(FRAMES)
	assert_eq(scroll.position_scrolled, rolado, "C1405: scroll parado atras do overlay")
	assert_eq(scroll.running_platforms.position.y, y_scroll, "C1405: plataformas paradas atras do overlay")
	assert_eq(stage.ultimo_estado.get("state", ""), GameState.STATE_LOST, "C1405: lost segue publicado")


func test_c1406_sem_rede_o_overlay_segue_aberto_e_os_botoes_acionaveis() -> void:
	RankingService.ligado = false
	var recargas: Array = []
	var stage := _stage_derrotada(GameModes.ID_CLASSICO, recargas)
	await wait_physics_frames(FRAMES)
	var overlay: DerrotaOverlay = stage.derrota_overlay
	assert_true(overlay.esta_aberto(), "C1406: sem envio_concluido o overlay segue aberto")
	assert_gt(overlay.rect_jogar_de_novo().size.x, 0.0, "C1406: Jogar de novo visivel e com area")
	assert_gt(overlay.rect_ver_ranking().size.x, 0.0, "C1406: Ver ranking com area")
	assert_gt(overlay.rect_menu().size.x, 0.0, "C1406: Menu com area")
	overlay.ver_ranking.emit()
	assert_eq(recargas.size(), 1, "C1406: Ver ranking aciona sem resposta do envio")


func test_c1704_icones_de_recorde_seguem_o_predicado_do_efeito_recorde() -> void:
	var com_recorde := _stage(GameModes.ID_CLASSICO)
	_derrotar(com_recorde, 12)
	com_recorde._on_animacao_derrota_terminou()
	assert_true(com_recorde.derrota_overlay.icones_recorde_visiveis(), "C1704: pontos 12 > melhor 0 num modo que grava: 2 icones")
	var zerado := _stage(GameModes.ID_CLASSICO)
	_derrotar(zerado, 0)
	zerado._on_animacao_derrota_terminou()
	assert_false(zerado.derrota_overlay.icones_recorde_visiveis(), "C1704: 0 pontos nao e recorde: sem icones")
	var diario := _stage(GameModes.ID_DIARIO)
	_derrotar(diario, 4)
	diario._on_animacao_derrota_terminou()
	assert_false(diario.derrota_overlay.icones_recorde_visiveis(), "C1704: o Diario nao grava recorde: sem icones")


func test_resumo_e_pontos_chegam_ao_overlay_e_diario_oculta_jogar_de_novo() -> void:
	var stage := _stage(GameModes.ID_CLASSICO)
	_derrotar(stage, 12)
	stage._on_animacao_derrota_terminou()
	assert_eq(stage.derrota_overlay._numero.text, "12", "pontos formatados como o HUD, sozinhos no numero")
	assert_eq(stage.derrota_overlay._pontos.text, "Pontos", "o rotulo \"Pontos\" fica separado do numero")
	stage._definir_resumo(RankingResumoDerrota.Estado.ENVIADO)
	assert_eq(stage.derrota_overlay._linhas[0].text, "Enviado!", "mudanca do resumo chega ao overlay aberto")
	assert_gt(stage.derrota_overlay.rect_jogar_de_novo().size.x, 0.0, "Classico mostra Jogar de novo")
	var diario := _stage(GameModes.ID_DIARIO)
	_derrotar(diario, 4)
	diario._on_animacao_derrota_terminou()
	assert_eq(diario.derrota_overlay.rect_jogar_de_novo().size.x, 0.0, "Diario oculta Jogar de novo")
