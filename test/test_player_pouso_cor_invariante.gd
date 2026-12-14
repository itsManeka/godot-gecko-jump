extends GutTest

# f756 T8 corr5 (issue #65, 09 #33): invariante do pouso. O gecko so pousa (ponto, sorteio de cor, coleta) em plataforma da cor
# DELE no instante do pouso (cor antes do sorteio), ou de qualquer cor com o camaleao (Global.cor_livre). Fisica real da
# engine (Player + Platform reais, sem ticks a mao): o pouso acontece pelo body_entered do DetectorPlataforma + is_on_floor.
const PLAYER := "res://scenes/Player.tscn"
const PLATFORM := "res://scenes/Platform.tscn"
const FRAMES_DE_QUEDA := 90

var _p: Node
var _pl: Node


func before_each() -> void:
	Global.platforms = []
	Global.cor_livre = false
	Global.sem_derrota = false
	Global.iniciado = true


func after_each() -> void:
	Input.action_release("ui_right")
	Input.action_release("ui_left")
	Global.cor_livre = false
	Global.sem_derrota = false
	Global.platforms = []
	Global.iniciado = false


# Plataforma em (px, 200) da cor dada; gecko da cor dada caindo de (gx, 100). A plataforma nasce solida (default da cena).
func _montar(cor_plataforma: int, cor_gecko: int, px: float, gx: float) -> void:
	_pl = add_child_autofree(load(PLATFORM).instantiate())
	_pl.position = Vector2(px, 200.0)
	_pl.speed = 0
	_pl.color = cor_plataforma
	_p = add_child_autofree(load(PLAYER).instantiate())
	_p.color = cor_gecko
	_p.rng = RandomNumberGenerator.new()
	_p.rng.seed = 7
	_p.position = Vector2(gx, 100.0)
	Global.cor_gecko = cor_gecko
	watch_signals(_p)


# H1: o gecko pousou em X (X travada e solida na cor antiga, a cor dele mudou), saiu de X sem pular (actual_platform segue em X)
# e cai de volta em X, que ainda esta solida e de outra cor.
func test_travada_obsoleta_de_outra_cor_nao_vira_pouso() -> void:
	_montar(Enums.COLOR.VERDE, Enums.COLOR.AMARELO, 180.0, 180.0)
	await wait_physics_frames(1)
	Global.platforms = [_pl]
	_pl.definir_travada(true)
	_pl.shape.disabled = false
	_p.actual_platform = _pl
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_not_emitted(_p, "add_point", "plataforma travada de outra cor nao da ponto no pouso")
	assert_eq(int(_p.color), int(Enums.COLOR.AMARELO), "a cor do gecko nao e sorteada por um pouso invalido")
	assert_gt(_p.position.y, 200.0, "o gecko atravessa a plataforma de outra cor (cai)")
	assert_true(_pl.shape.disabled, "a plataforma de outra cor deixa de ser solida")


# H2: plataforma de outra cor ainda solida (nasce solida ate a 1a reavaliacao do Player) sob o gecko: nao e pouso.
func test_plataforma_de_outra_cor_ainda_solida_nao_vira_pouso() -> void:
	_montar(Enums.COLOR.VERDE, Enums.COLOR.AMARELO, 180.0, 180.0)
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_not_emitted(_p, "add_point", "plataforma de outra cor ainda solida nao da ponto")
	assert_eq(int(_p.color), int(Enums.COLOR.AMARELO), "a cor do gecko nao muda")
	assert_gt(_p.position.y, 200.0, "o gecko cai atraves dela")


# Cenario do dono: o gecko cruza a borda direita (wrap) e cai numa plataforma de outra cor do outro lado
func test_wrap_e_queda_em_plataforma_de_outra_cor_nao_vira_pouso() -> void:
	_montar(Enums.COLOR.VERDE, Enums.COLOR.AMARELO, 20.0, 359.0)
	Input.action_press("ui_right")
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_not_emitted(_p, "add_point", "pouso depois do wrap em plataforma de outra cor nao da ponto")
	assert_eq(int(_p.color), int(Enums.COLOR.AMARELO), "a cor do gecko nao muda depois do wrap")


# Controle: pouso em plataforma da mesma cor segue valido (ponto + sorteio)
func test_pouso_na_mesma_cor_segue_valido() -> void:
	_montar(Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, 180.0, 180.0)
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "pouso na mesma cor da 1 ponto")
	assert_same(_p.actual_platform, _pl, "o gecko pousou na plataforma")


# Controle: com o camaleao (cor livre) qualquer cor vale
func test_camaleao_ativo_pousa_em_qualquer_cor() -> void:
	_montar(Enums.COLOR.VERDE, Enums.COLOR.AMARELO, 180.0, 180.0)
	Global.cor_livre = true
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "camaleao: pouso em outra cor da 1 ponto")


# Controle: a base do palco da aula (sem_pousou_na_cor_em) segue pousavel mesmo de outra cor (ponto, sem o evento)
func test_base_do_palco_da_aula_segue_pousavel_em_outra_cor() -> void:
	_montar(Enums.COLOR.VERDE, Enums.COLOR.AMARELO, 180.0, 180.0)
	_p.sem_pousou_na_cor_em = _pl
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "base do palco da aula: o pouso segue dando ponto")


# f756 T8 corr6 (A1, 09 #36): modo sem derrota fixa a cor do nascimento; o pouso na plataforma dessa cor vale (ponto)
func test_sem_derrota_pousa_em_plataforma_da_cor_do_gecko() -> void:
	_montar(Enums.COR_INICIAL, Enums.COR_INICIAL, 180.0, 180.0)
	Global.sem_derrota = true
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "sem derrota: o pouso na plataforma da cor do gecko da ponto")
	assert_same(_p.actual_platform, _pl, "sem derrota: o gecko pousou na plataforma da cor dele")


# f756 T8 corr6 (A2, 09 #36): sem derrota nao isenta a guarda; a Platform nao tem ramo de sem_derrota (outra cor = atravessavel),
# entao plataforma de outra cor solida por estado velho (nasce solida) nao vira pouso
func test_sem_derrota_plataforma_de_outra_cor_solida_por_estado_velho_nao_vira_pouso() -> void:
	var outra: int = Enums.COLOR.VERDE if int(Enums.COR_INICIAL) != int(Enums.COLOR.VERDE) else Enums.COLOR.AZUL
	_montar(outra, Enums.COR_INICIAL, 180.0, 180.0)
	Global.sem_derrota = true
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_not_emitted(_p, "add_point", "sem derrota: plataforma de outra cor nao da ponto")
	assert_eq(int(_p.color), int(Enums.COR_INICIAL), "sem derrota: a cor do gecko segue a do nascimento")
	assert_gt(_p.position.y, 200.0, "sem derrota: o gecko atravessa a plataforma de outra cor (cai)")
	assert_true(_pl.shape.disabled, "sem derrota: a plataforma de outra cor deixa de ser solida")


# f756 T8 corr6 (B1, 09 #36): o gecko pousou em X (mesma cor), a cor dele mudou no sorteio e X segue travada e solida sob ele. O
# detector sai/volta em X sem o gecko sair de cima dela: re-entrada na MESMA plataforma nao e pouso (nem ponto, nem sorteio, nem queda)
func test_reentrada_do_detector_na_mesma_plataforma_em_que_ja_estava_nao_e_pouso() -> void:
	_montar(Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, 180.0, 180.0)
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "fixture: o gecko pousou em X (1 ponto)")
	assert_same(_p.actual_platform, _pl, "fixture: o gecko esta em X")
	assert_true(_p.is_on_floor(), "fixture: o gecko esta em pe em X")
	# a cor mudou no sorteio do pouso; X fica travada e solida na cor antiga
	_p.color = Enums.COLOR.AZUL
	Global.cor_gecko = Enums.COLOR.AZUL
	_pl.definir_travada(true)
	var y_em_pe: float = _p.position.y
	var detector: Area2D = _p.get_node("DetectorPlataforma")
	detector.body_entered.emit(_pl)
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "re-entrada em X nao da ponto")
	assert_eq(int(_p.color), int(Enums.COLOR.AZUL), "re-entrada em X nao sorteia a cor")
	assert_false(_pl.shape.disabled, "X segue solida: o gecko nao e derrubado")
	assert_almost_eq(_p.position.y, y_em_pe, 1.0, "o gecko segue em pe onde estava")


# f756 T8 corr8 (09 #38): o inverso da re-entrada. Em pe em X, o gecko pula (sai do chao: `_plataforma_chao` vira null no ar) e
# volta a X pelo ar: e pouso de verdade (ponto + sorteio) quando X e solida para ele (mesma cor). Fisica real, sem emitir sinal.
func test_pular_de_x_e_voltar_a_x_pelo_ar_e_pouso_com_ponto() -> void:
	_montar(Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, 180.0, 180.0)
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "fixture: o gecko pousou em X (1 ponto)")
	assert_true(_p.is_on_floor(), "fixture: o gecko esta em pe em X")
	# a cor do sorteio do 1o pouso volta a de X: o segundo pouso e valido (mesma cor)
	_p.color = Enums.COLOR.AMARELO
	Global.cor_gecko = Enums.COLOR.AMARELO
	Input.action_press("jump")
	await wait_physics_frames(3)
	Input.action_release("jump")
	assert_false(_p.is_on_floor(), "fixture: o gecko saiu do chao (pulou)")
	assert_null(_p._plataforma_chao, "fixture: no ar o chao do tick e null")
	assert_lt(_p.position.y, 200.0, "fixture: o gecko esta acima de X")
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_true(_p.is_on_floor(), "o gecko voltou ao chao")
	assert_same(_p.actual_platform, _pl, "voltou a X: X e a plataforma atual")
	assert_signal_emit_count(_p, "add_point", 2, "voltar a X pelo ar e pouso: 2 pontos")


# f756 T8 corr6 (B3, 09 #36): no chao em X, o gecko passa para Y (outra instancia, outra cor) sem sair do chao (costura/borda):
# e pouso em Y de outra cor, rejeitado: sem ponto, e Y deixa de ser solida
func test_no_chao_em_x_passa_para_y_de_outra_cor_sem_sair_do_chao_nao_pontua_e_y_deixa_de_ser_solida() -> void:
	_montar(Enums.COLOR.AMARELO, Enums.COLOR.AMARELO, 100.0, 100.0)
	var y: Node = add_child_autofree(load(PLATFORM).instantiate())
	y.position = Vector2(260.0, 200.0)
	y.speed = 0
	y.color = Enums.COLOR.VERDE
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "fixture: o gecko pousou em X (1 ponto)")
	_p.color = Enums.COLOR.AZUL
	Global.cor_gecko = Enums.COLOR.AZUL
	_p.position.x = 260.0
	await wait_physics_frames(FRAMES_DE_QUEDA)
	assert_signal_emit_count(_p, "add_point", 1, "passar de X para Y de outra cor nao da ponto")
	assert_eq(int(_p.color), int(Enums.COLOR.AZUL), "a cor do gecko nao e sorteada pelo pouso rejeitado em Y")
	assert_true(y.shape.disabled, "Y de outra cor deixa de ser solida")
