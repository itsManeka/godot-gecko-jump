extends GutTest

# f935 T1 (#75): o pouso pode chegar com `actual_platform` nula (o detector entrou na subida, o pulo zerou a referencia e
# o apice baixo nao gera novo `body_entered`). O pouso e reparado pela plataforma realmente pisada antes da guarda de cor.
# Stage real, sem `sem_derrota`. O detector entra e a referencia e zerada pela fisica (velocidade inicial de subida);
# so o apice e posto a mao (posicao e velocidade do corpo), nunca o detector nem `actual_platform`.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const PLAYER := "res://scenes/Player.tscn"
const PLATAFORMA := "res://scenes/Platform.tscn"
const VELOCIDADE_SUBIDA := 340.0
const PES_ABAIXO_DO_TOPO_PX := 42.0  # o detector comeca abaixo de P e entra nela na subida
# Apice posto a mao (posicao do corpo, nunca o detector nem `actual_platform`): o detector so segue sobre P com os pes
# ate ~0,6 px acima do topo, e a colisao de mao unica empurra o corpo alem disso num apice so de fisica.
const PES_ACIMA_DO_TOPO_NO_APICE_PX := 0.3
const ATRASO_LONGO := 100.0
const TICKS_EM_PE := 30
const SEMENTE := 3


class Espiao:
	extends PlatformModifier
	var pousos := 0

	func ao_pousar(_plataforma: Platform, _snapshot: DifficultySnapshot) -> void:
		pousos += 1


var _stage: Node = null
var _entradas_do_detector: Array[float] = []
var _modo_original: StringName = GameModes.ID_CLASSICO
var _sem_derrota_original := false
var _iniciado_original := false
var _plataformas_original: Array = []
var _tutorial_espelho_original := false
var _cor_original: Enums.COLOR
var _cor_livre_original := false


func before_each() -> void:
	_modo_original = Global.get_modo_jogo()
	_sem_derrota_original = Global.sem_derrota
	_iniciado_original = Global.iniciado
	_plataformas_original = Global.platforms
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	_cor_original = Global.cor_gecko
	_cor_livre_original = Global.cor_livre
	Global.tutorial_visto_espelho = true
	Global.sem_derrota = false
	Global.cor_livre = false
	Global.platforms = []
	Global.iniciado = false
	Global.cor_gecko = Enums.COR_INICIAL
	PlatformModifiers.restaurar_padrao()
	PowerUps.restaurar_padrao()
	_entradas_do_detector = []


func after_each() -> void:
	get_tree().paused = false
	_desconectar_derrota_falsa()
	_stage = null
	Global.sem_derrota = _sem_derrota_original
	Global.iniciado = _iniciado_original
	Global.platforms = _plataformas_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.cor_gecko = _cor_original
	Global.cor_livre = _cor_livre_original
	Global.set_modo_jogo(_modo_original, false)
	PlatformModifiers.restaurar_padrao()
	PowerUps.restaurar_padrao()


func _desconectar_derrota_falsa() -> void:
	if _stage == null:
		return
	var area: Area2D = _stage.get_node_or_null("CheckPlayer") as Area2D
	if area == null:
		return
	var chamada := Callable(_stage, "_on_CheckPlayer_body_exited")
	if area.body_exited.is_connected(chamada):
		area.body_exited.disconnect(chamada)


func _player():
	return _stage.get_node("Node2D/Player")


func _outra_cor(de: int) -> int:
	return Enums.COLOR.AZUL if de != Enums.COLOR.AZUL else Enums.COLOR.VERDE


func _fisica(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _plataforma_solta(cor: int, modificadores: Array, power_up: StringName) -> Platform:
	var pl: Platform = load(PLATAFORMA).instantiate()
	pl.set_color(cor)
	var snapshot := DifficultySnapshot.new(
		DifficultyStage.SCROLL_PADRAO,
		DifficultyStage.SPEED_PADRAO,
		DifficultyStage.K_PADRAO,
		DifficultyStage.PROPORCAO_PADRAO,
		[],
		DifficultyStage.LARGURA_PLATAFORMA_PADRAO,
		ATRASO_LONGO
	)
	pl.definir_modificadores(modificadores, snapshot)
	pl.definir_power_up(power_up)
	return pl


# Partida real com o pouso inicial feito (points 0); depois so sobram a plataforma P (cor do gecko) e uma de outra cor na
# linha de cima (o sorteio do pouso em P e determinado). O gecko parte de baixo de P ja subindo. Devolve P no 1o tick em
# que o gecko tem chao, ANTES do bloco de pouso desse tick.
func _ate_o_primeiro_tick_com_chao(modificadores: Array = [], power_up: StringName = &"") -> Platform:
	Global.set_modo_jogo(GameModes.ID_CLASSICO, false)
	_stage = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	_stage.call("_on_Play_button_down")
	await _fisica(60)
	var player = _player()
	assert_eq(_stage.get("points"), 0, "fixture: pouso inicial feito")
	assert_true(player.is_on_floor(), "fixture: gecko em pe depois do pouso inicial")
	_desconectar_derrota_falsa()
	# Sem plataforma de origem o sorteio e livre: P e o gecko ficam numa cor DIFERENTE da que a semente daria sem origem,
	# para o pouso sem reparo trocar de cor e desligar P (derivado da mesma semente, nunca escolhido por tentativa)
	var sem_origem := RandomNumberGenerator.new()
	sem_origem.seed = SEMENTE
	player.set_color(_outra_cor(ReachableColors.escolher_cor_gecko([], sem_origem)))
	for antiga in Global.platforms.duplicate():
		antiga.queue_free()
	var forma_corpo: RectangleShape2D = player.collision.shape as RectangleShape2D
	var base_corpo: float = player.collision.position.y + forma_corpo.size.y / 2.0
	var x: float = player.global_position.x
	var topo: float = player.global_position.y + base_corpo - 20.0
	var p := _plataforma_solta(player.color, modificadores, power_up)
	_stage.add_child(p)
	p.global_position = Vector2(x, topo)
	p.global_position.y += topo - p.topo_global()
	var acima := _plataforma_solta(_outra_cor(player.color), [], &"")
	_stage.add_child(acima)
	acima.global_position = Vector2(x, p.global_position.y - InitialRows.ESPACAMENTO)
	player.rng = RandomNumberGenerator.new()
	player.rng.seed = SEMENTE
	player.get_node("DetectorPlataforma").body_entered.connect(
		func(corpo: Node) -> void:
			if corpo == p:
				_entradas_do_detector.append(player.velocity.y)
	)
	# 1 tick no ar antes da subida: sair do chao soma a velocidade da plataforma antiga (a rolagem) ao corpo
	var partida_da_subida := Vector2(x, topo + PES_ABAIXO_DO_TOPO_PX - base_corpo)
	player.global_position = partida_da_subida
	player.velocity = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.global_position = partida_da_subida
	player.velocity = Vector2(0.0, -VELOCIDADE_SUBIDA)
	var pulos_antes: int = player.pulos
	for i in 30:
		await get_tree().physics_frame
		if not _entradas_do_detector.is_empty() and player.actual_platform == null:
			break
	assert_lt(player.velocity.y, 0.0, "precondicao: o gecko ainda sobe quando a referencia e zerada")
	player.global_position.y = p.topo_global() - PES_ACIMA_DO_TOPO_NO_APICE_PX - base_corpo
	player.velocity = Vector2.ZERO
	for i in 30:
		await get_tree().physics_frame
		if player._plataforma_chao == p:
			break
	assert_eq(player._plataforma_chao, p, "precondicao: o gecko tem chao em P")
	assert_null(player.actual_platform, "precondicao: o pouso chega com actual_platform nula")
	assert_true(player.can_change_color, "precondicao: a troca de cor esta armada")
	assert_eq(_entradas_do_detector.size(), 1, "precondicao: o detector entrou em P uma vez")
	assert_lt(_entradas_do_detector.max(), 0.0, "precondicao: entrou na subida")
	assert_false(Input.is_action_pressed("jump"), "precondicao: sem comando de pulo")
	assert_eq(player.pulos, pulos_antes, "precondicao: sem pulo")
	return p


func test_c5367_pouso_com_plataforma_nula_pontua_e_o_gecko_segue_em_pe() -> void:
	var p := await _ate_o_primeiro_tick_com_chao()
	var player = _player()
	var pontos_antes: int = _stage.get("points")
	var pulos_antes: int = player.pulos
	var ticks_em_pe := 0
	for i in TICKS_EM_PE:
		await get_tree().physics_frame
		if player.is_on_floor() and player._plataforma_chao == p:
			ticks_em_pe += 1
	assert_eq(ticks_em_pe, TICKS_EM_PE, "o gecko segue em pe em P nos ticks seguintes")
	assert_eq(_stage.get("points"), pontos_antes + 1, "o pouso deu exatamente 1 ponto")
	assert_eq(player.actual_platform, p, "a referencia foi reparada com a plataforma pisada")
	assert_eq(player.pulos, pulos_antes, "nenhum pulo depois do pouso")
	assert_false(Input.is_action_pressed("jump"), "jump solto")


func test_c5368_pouso_com_plataforma_nula_avisa_coleta_trava_e_mantem_solida() -> void:
	var p := await _ate_o_primeiro_tick_com_chao([PlatformCrumble.new()], &"desacelera")
	var player = _player()
	assert_false(p.esta_desmoronando(), "fixture: rachadura ainda nao armada")
	watch_signals(player)
	await _fisica(TICKS_EM_PE)
	assert_true(p.esta_desmoronando(), "a rachadura foi armada pelo pouso")
	assert_signal_emit_count(player, "power_up_coletado", 1, "o power-up foi coletado 1 vez")
	assert_true(p.esta_travada(), "P esta travada")
	assert_false(p.shape.disabled, "P segue solida")


func test_c5369_pouso_com_plataforma_nula_em_outra_cor_e_rejeitado() -> void:
	var espiao := Espiao.new()
	var p := await _ate_o_primeiro_tick_com_chao([PlatformCrumble.new(), espiao], &"desacelera")
	var player = _player()
	var pontos_antes: int = _stage.get("points")
	var outra: int = _outra_cor(player.color)
	assert_false(p.shape.disabled, "fixture: P solida antes do pouso")
	player.color = outra
	watch_signals(player)
	await _fisica(TICKS_EM_PE)
	assert_eq(_stage.get("points"), pontos_antes, "sem ponto")
	assert_eq(player.color, outra, "a cor do gecko nao e sorteada")
	assert_eq(espiao.pousos, 0, "P nao recebe notificar_pouso")
	assert_false(p.esta_desmoronando(), "sem rachadura")
	assert_eq(p.tipo_power_up, &"desacelera", "o power-up continua em P")
	assert_signal_emit_count(player, "power_up_coletado", 0, "nada coletado")
	assert_true(p.shape.disabled, "P deixa de ser solida")
	assert_gt(player.global_position.y, p.topo_global(), "o gecko caiu abaixo do topo de P")


func test_c5370_processar_pouso_com_plataforma_liberada_nao_avisa_nem_quebra() -> void:
	var espiao := Espiao.new()
	var player: Node = load(PLAYER).instantiate()
	add_child_autofree(player)
	player.set_physics_process(false)
	player.set_process(false)
	var base := _plataforma_solta(Enums.COR_INICIAL, [espiao], &"")
	add_child_autofree(base)
	player.actual_platform = base
	base.free()
	watch_signals(player)
	player._processar_pouso()
	assert_engine_error_count(0, "sem erro de engine nem push_error")
	assert_eq(espiao.pousos, 0, "a plataforma liberada nao recebe o pouso")
	assert_signal_emit_count(player, "add_point", 1, "o ponto sai 1 vez")


# Plataforma do palco da aula ja removida da arvore e ainda nao liberada: nao serve de referencia do pouso
func test_reparo_ignora_plataforma_pisada_fora_da_arvore() -> void:
	var player: Node = load(PLAYER).instantiate()
	add_child_autofree(player)
	player.set_physics_process(false)
	player.set_process(false)
	var base := _plataforma_solta(Enums.COR_INICIAL, [], &"")
	add_child_autofree(base)
	player._plataforma_chao = base
	player._reparar_plataforma_do_pouso()
	assert_eq(player.actual_platform, base, "controle: na arvore, a plataforma pisada vira a referencia")
	player.actual_platform = null
	remove_child(base)
	player._reparar_plataforma_do_pouso()
	assert_null(player.actual_platform, "fora da arvore, a referencia segue nula")
