extends GutTest

# f748 T10 (C1675-C1678): `recorde` na derrota com recorde novo, na Stage real (sem ScrollLevel). A derrota entra por
# `_encerrar_partida`. O melhor geral e semeado no keeper de teste ANTES da derrota. f797 T2: a queda pela borda nao
# dispara mais efeito nenhum; C1945/C1953/C1954 provam isso em todos os containers da Stage, e C1946 conta todos os
# `EfeitoOneShot` da Stage (so o `recorde` pode estar la), sem filtro.
const STAGE_SCENE := "res://scenes/Stage.tscn"
const RegraDeTeste := preload("res://test/support/RegraDeTeste.gd")
const VISIVEL := Vector2(360.0, 640.0)
const SAFE := Rect2(0.0, 0.0, 360.0, 640.0)
const PLATFORM_SCENE := "res://scenes/Platform.tscn"
const X_QUEDA := 40.0
const Y_QUEDA := 720.0

var _stage: Node = null
var _p: Node = null
var _plataformas_original: Array = []
var _iniciado_original := false
var _tutorial_espelho_original := false
var _sem_derrota_original := false
var _keeper_original: ScoreKeeper
var _cor_original: Enums.COLOR
var _cor_livre_original := false


func before_each() -> void:
	_plataformas_original = Global.platforms
	_iniciado_original = Global.iniciado
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	_sem_derrota_original = Global.sem_derrota
	_cor_original = Global.cor_gecko
	_cor_livre_original = Global.cor_livre
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false
	Global.cor_livre = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	PowerUps.restaurar_padrao()


func after_each() -> void:
	if is_instance_valid(_p):
		_p.end = true
	get_tree().paused = false
	Global.platforms = _plataformas_original
	Global.iniciado = _iniciado_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.sem_derrota = _sem_derrota_original
	Global.cor_gecko = _cor_original
	Global.cor_livre = _cor_livre_original
	Global.pontuacao = _keeper_original
	PowerUps.restaurar_padrao()
	_stage = null
	_p = null


func _novo_stage(regra: GameModeRule = null) -> void:
	_stage = load(STAGE_SCENE).instantiate()
	if regra != null:
		_stage.regra = regra
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	await wait_frames(2)
	_stage.apply_layout(VISIVEL, SAFE)
	Global.platforms = []
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false


func _regra_sem_gravar() -> GameModeRule:
	var r = RegraDeTeste.new()
	r.cair_encerra = true
	r.grava = false
	return r


func _derrota_com(pontos: int) -> void:
	_stage.points = pontos
	_stage._encerrar_partida(_p)


func _candidata(cor: Enums.COLOR, x: float, y: float) -> Platform:
	var plat: Platform = load(PLATFORM_SCENE).instantiate()
	plat.set_color(cor)
	add_child_autofree(plat)
	plat.global_position = Vector2(x, y)
	var teto: Platform = load(PLATFORM_SCENE).instantiate()
	teto.set_color(cor)
	add_child_autofree(teto)
	teto.global_position = Vector2(x, y - InitialRows.ESPACAMENTO)
	teto.set("_pisca_oculta", true)
	return plat


func _cair() -> void:
	_stage.call("_on_Play_button_down")
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)


# Todo `EfeitoOneShot` da Stage, em qualquer container (Efeitos, camada do recorde, ...)
func _efeitos_na_stage() -> Array:
	return _stage.find_children("*", "EfeitoOneShot", true, false)


# A placa abre no fim da animacao de derrota (`_abrir_derrota_overlay`); o `recorde` so nasce aqui (f748 T10 corr1)
func _abrir_placa() -> void:
	_stage._abrir_derrota_overlay()


func _recordes() -> Array:
	var lista: Array = []
	for filho in (_stage.get("camada_recorde") as Node).get_children():
		if filho is EfeitoOneShot:
			lista.append(filho)
	return lista


func test_recorde_vive_numa_canvaslayer_da_stage_acima_do_overlay_de_derrota_e_nao_no_efeitos() -> void:
	Global.set_score(1)
	await _novo_stage()
	_derrota_com(4)
	_abrir_placa()
	var camada: CanvasLayer = _stage.get("camada_recorde") as CanvasLayer
	assert_not_null(camada, "a Stage cria a CanvasLayer do recorde")
	assert_eq(camada.get_parent(), _stage, "a camada do recorde e filha da Stage")
	assert_gt(camada.layer, DerrotaOverlay.CAMADA, "a camada do recorde fica acima da do DerrotaOverlay")
	assert_eq(camada.layer, DerrotaOverlay.CAMADA + 1, "a camada e CAMADA + 1")
	assert_eq(_recordes().size(), 1, "fixture: o recorde nasceu na camada")
	var no_mundo := 0
	for filho in (_stage.get("efeitos") as Node).get_children():
		if filho is EfeitoOneShot:
			no_mundo += 1
	assert_eq(no_mundo, 0, "nenhum recorde no Efeitos do mundo (ficava atras do veu)")


func test_derrota_com_pontos_acima_do_melhor_dispara_1_recorde_sobre_a_placa_de_pontos() -> void:
	Global.set_score(5)
	await _novo_stage()
	assert_eq(_recordes().size(), 0, "fixture: nenhum efeito antes da derrota")
	_derrota_com(8)
	assert_eq(_recordes().size(), 0, "encerrar a partida nao dispara o recorde (a queda dura ~0,5 s; sai na placa)")
	_abrir_placa()
	var lista := _recordes()
	assert_eq(lista.size(), 1, "pontos 8 > melhor 5: 1 recorde")
	var alvo: Vector2 = _stage.derrota_overlay.rect_pontos().get_center()
	assert_eq((lista[0] as Node2D).global_position, alvo, "o recorde nasce no centro da placa de pontos da derrota")
	assert_eq(Global.get_best_score(), 8, "fixture: o melhor foi gravado depois de decidir")


func test_derrota_com_pontos_igual_ou_abaixo_do_melhor_nao_dispara_recorde() -> void:
	Global.set_score(5)
	await _novo_stage()
	_derrota_com(5)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "pontos == melhor: nenhum recorde")
	await _novo_stage()
	_derrota_com(3)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "pontos < melhor: nenhum recorde")


func test_modo_que_nao_grava_recorde_nunca_dispara_recorde_mesmo_acima_do_melhor() -> void:
	await _novo_stage(_regra_sem_gravar())
	assert_false(_stage.regra.grava_recorde(), "fixture: a regra nao grava recorde (Zen/Diario)")
	_derrota_com(9)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "grava_recorde falso: nenhum recorde com pontos acima do melhor")
	await _novo_stage(ZenRule.new())
	assert_false(_stage.regra.grava_recorde(), "fixture: o Zen nao grava recorde")
	_derrota_com(9)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "Zen: nenhum recorde com pontos acima do melhor")


func test_derrota_com_zero_pontos_nao_dispara_recorde_mesmo_com_melhor_zero() -> void:
	assert_eq(Global.get_best_score(), 0, "fixture: melhor geral 0")
	await _novo_stage()
	_derrota_com(0)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "0 pontos: nenhum recorde")
	await _novo_stage()
	_derrota_com(-1)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "partida sem ponto (points -1): nenhum recorde")


func test_reiniciar_e_perder_de_novo_com_os_mesmos_pontos_nao_repete_o_recorde() -> void:
	Global.set_score(2)
	await _novo_stage()
	_derrota_com(6)
	_abrir_placa()
	assert_eq(_recordes().size(), 1, "fixture: a 1a derrota bateu o recorde (6 > 2)")
	var primeira := _stage
	remove_child(primeira)
	primeira.queue_free()
	await get_tree().process_frame
	await _novo_stage()
	_derrota_com(6)
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "mesmos 6 pontos com o recorde ja em 6: nenhum recorde (nao relê depois de gravar)")


func test_reinicio_zera_o_recorde_pendente_da_derrota_que_nao_abriu_a_placa() -> void:
	Global.set_score(2)
	await _novo_stage()
	# Seam de recarga (o GUT nao troca a cena do runner): o reinicio acontece na mesma Stage
	_stage.recarregar_cena = func() -> void: pass
	# Derrota com recorde: a queda decide, a placa nao abre (reinicio antes do fim da animacao)
	_derrota_com(6)
	assert_eq(_recordes().size(), 0, "fixture: a queda nao disparou o recorde (ele espera a placa)")
	_stage._recarregar_stage()
	_abrir_placa()
	assert_eq(_recordes().size(), 0, "reinicio zerou o recorde pendente: a placa aberta depois do reinicio nao mostra o recorde da derrota anterior")


func test_recorde_novo_so_aparece_quando_a_placa_abre_e_nao_na_queda() -> void:
	Global.set_score(5)
	await _novo_stage()
	_derrota_com(8)
	assert_eq(_recordes().size(), 0, "encerrar a partida (queda) nao dispara o recorde")
	_abrir_placa()
	assert_eq(_recordes().size(), 1, "abrir a placa da derrota dispara 1 recorde")
	assert_eq(_recordes()[0].get_parent(), _stage.get("camada_recorde"), "o recorde mora na camada_recorde")


# C1945 [mutacao]: a queda pela borda no Classico (encerra a partida) nao cria efeito em nenhum container da Stage
func test_C1945_queda_pela_borda_classico_nao_cria_efeito_em_nenhum_container() -> void:
	await _novo_stage()
	var antes: int = _efeitos_na_stage().size()
	_cair()
	assert_true(_p.is_end(), "fixture: a queda encerrou a partida no Classico")
	assert_eq(_efeitos_na_stage().size(), antes, "C1945: a queda pela borda nao cria nenhum EfeitoOneShot na Stage")


# C1953 [mutacao]: o resgate da Segunda chance nao cria efeito novo em nenhum container da Stage
func test_C1953_resgate_da_segunda_chance_nao_cria_efeito_novo_em_nenhum_container() -> void:
	await _novo_stage()
	var plat := _candidata(Global.cor_gecko, 180.0, 120.0)
	_stage.call("_on_Play_button_down")
	_stage.call("_coletar_power_up", &"segunda_chance")
	# a coleta ja dispara o brilho (T7): o que a queda acrescenta conta
	var antes: int = _efeitos_na_stage().size()
	_p.global_position = Vector2(X_QUEDA, Y_QUEDA)
	_stage._on_CheckPlayer_body_exited(_p)
	assert_eq(_p.actual_platform, plat, "fixture: o gecko foi resgatado (partida segue)")
	assert_false(_p.is_end(), "fixture: resgate nao encerra")
	assert_eq(_efeitos_na_stage().size(), antes, "C1953: o resgate da Segunda chance nao cria nenhum EfeitoOneShot novo")


# C1954 [mutacao]: a reposicao do Zen apos a queda nao cria efeito novo em nenhum container da Stage
func test_C1954_reposicao_do_zen_nao_cria_efeito_novo_em_nenhum_container() -> void:
	await _novo_stage(ZenRule.new())
	var plat := _candidata(Global.cor_gecko, 180.0, 120.0)
	var antes: int = _efeitos_na_stage().size()
	_cair()
	assert_eq(_p.actual_platform, plat, "fixture: o Zen reposicionou o gecko")
	assert_false(_p.is_end(), "fixture: Zen nao encerra")
	assert_eq(_efeitos_na_stage().size(), antes, "C1954: a reposicao do Zen nao cria nenhum EfeitoOneShot novo")


# C1946 [mutacao]: pela queda real (Classico, pontos 8 > melhor 5) o `recorde` da placa segue nascendo e e o unico
# EfeitoOneShot da Stage (sem filtro: todos os containers)
func test_C1946_recorde_da_placa_de_derrota_e_o_unico_efeito_da_stage() -> void:
	Global.set_score(5)
	await _novo_stage()
	_stage.points = 8
	_cair()
	assert_true(_p.is_end(), "fixture: a queda encerrou a partida no Classico")
	_abrir_placa()
	assert_eq(_recordes().size(), 1, "C1946: o recorde nasce na placa de derrota")
	assert_eq(_recordes()[0].get_parent(), _stage.get("camada_recorde"), "C1946: o recorde mora na camada_recorde")
	assert_eq(_efeitos_na_stage().size(), 1, "C1946: nenhum outro EfeitoOneShot na Stage na queda/derrota (so o recorde)")
