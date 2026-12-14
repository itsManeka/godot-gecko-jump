extends GutTest

# f756 T8 corr9 (09 #39): o pouso inicial da partida vale em plataforma de qualquer cor. A plataforma de partida nasce
# solida ate a 1a reavaliacao de cor (por desenho, Platform.gd) e o pouso inicial leva `points` de -1 a 0 sem contar
# (Stage.add_point). A guarda do Player (#65) nao pode trata-lo como estado velho: a Stage injeta no Player a leitura
# `points < 0`. Stage real, sem `sem_derrota`; o gecko nao e movido no pouso inicial: cai de onde nasce.

const STAGE_SCENE := "res://scenes/Stage.tscn"
const ALTURA_QUEDA_PX := 60.0
const MEIA_LARGURA_PX := 16.0
const CAMINHO_DIARIO := "user://f756_corr9_diario.cfg"

var _stage: Node = null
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
	PowerUps.restaurar_padrao()


func after_each() -> void:
	get_tree().paused = false
	_stage = null
	Global.sem_derrota = _sem_derrota_original
	Global.iniciado = _iniciado_original
	Global.platforms = _plataformas_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.cor_gecko = _cor_original
	Global.cor_livre = _cor_livre_original
	Global.set_modo_jogo(_modo_original, false)
	PowerUps.restaurar_padrao()
	if FileAccess.file_exists(CAMINHO_DIARIO):
		DirAccess.remove_absolute(CAMINHO_DIARIO)


func _novo_stage(modo: StringName = GameModes.ID_CLASSICO) -> Node:
	Global.set_modo_jogo(modo, false)
	_stage = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	if modo == GameModes.ID_DIARIO:
		# tentativa do dia num arquivo proprio: o Play gasta a tentativa, nunca a do user:// real
		_stage.set("_store_diario", DesafioDiarioStore.new(CAMINHO_DIARIO))
	return _stage


func _player():
	return _stage.get_node("Node2D/Player")


func _iniciar_partida() -> void:
	_stage.call("_on_Play_button_down")


# Plataforma estatica e plana mais proxima abaixo do gecko, no alcance horizontal dele (a que ele pisa ao cair)
func _plataforma_sob_o_gecko() -> Platform:
	var origem: Vector2 = _player().global_position
	var escolhida: Platform = null
	for p in Global.platforms:
		if not is_instance_valid(p) or not (p is Platform):
			continue
		var plat := p as Platform
		if plat.global_position.y < origem.y + 5.0:
			continue
		var meia: float = MEIA_LARGURA_PX
		var retangulo := plat.shape.shape as RectangleShape2D
		if retangulo != null:
			meia = retangulo.size.x * 0.5 * absf(plat.shape.global_scale.x) + MEIA_LARGURA_PX
		if absf(plat.shape.global_position.x - origem.x) > meia:
			continue
		if escolhida == null or plat.global_position.y < escolhida.global_position.y:
			escolhida = plat
	return escolhida


# Plataforma estatica e plana mais baixa, diferente da dada (alvo do pouso seguinte, sem nada abaixo dela)
func _plataforma_mais_baixa(evitar: Platform) -> Platform:
	var escolhida: Platform = null
	for p in Global.platforms:
		if not is_instance_valid(p) or not (p is Platform):
			continue
		var plat := p as Platform
		if plat == evitar or plat.obter_pisca() != null or plat.obter_ciclo() != null or plat.speed != 0:
			continue
		if escolhida == null or plat.global_position.y > escolhida.global_position.y:
			escolhida = plat
	return escolhida


func _outra_cor(de: Enums.COLOR) -> Enums.COLOR:
	return Enums.COLOR.AZUL if de != Enums.COLOR.AZUL else Enums.COLOR.VERDE


# N frames de fisica crus pelo sinal da SceneTree (disparam com a arvore pausada)
func _fisica(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _estado_publicado() -> String:
	return str(_stage.get("ultimo_estado").get("state", ""))


# Sair da arvore dispara body_exited do CheckPlayer (derrota falsa tocaria audio fora da arvore)
func _desconectar_derrota_falsa() -> void:
	if _stage == null:
		return
	var area: Area2D = _stage.get_node_or_null("CheckPlayer") as Area2D
	if area == null:
		return
	var chamada := Callable(_stage, "_on_CheckPlayer_body_exited")
	if area.body_exited.is_connected(chamada):
		area.body_exited.disconnect(chamada)


# Monta a partida: plataforma de partida (sob o gecko) na cor pedida, partida iniciada ANTES do 1o tick de fisica
# (Global.iniciado so liga no Play; o gecko nao e movido) e 60 ticks de queda.
func _partida_com_plataforma(modo: StringName, outra_cor: bool) -> Platform:
	await _novo_stage(modo)
	var player = _player()
	var partida := _plataforma_sob_o_gecko()
	assert_ne(partida, null, "fixture: plataforma de partida sob o gecko")
	if outra_cor:
		partida.set_color(_outra_cor(player.color))
	else:
		partida.set_color(player.color)
	assert_false(partida.shape.disabled, "fixture: a plataforma de partida nasce solida")
	assert_eq(_stage.get("points"), -1, "fixture: antes do 1o pouso points = -1")
	_iniciar_partida()
	await _fisica(60)
	return partida


func _assert_pouso_inicial_valido(partida: Platform, rotulo: String) -> void:
	var player = _player()
	assert_true(player.is_on_floor(), "%s: gecko em pe na plataforma de partida" % rotulo)
	assert_eq(player.actual_platform, partida, "%s: o gecko esta na plataforma de partida" % rotulo)
	assert_eq(_stage.get("points"), 0, "%s: pouso inicial vale (points == 0)" % rotulo)
	assert_eq(_estado_publicado(), "playing", "%s: estado publicado playing" % rotulo)


# (a) partida em plataforma de outra cor: o pouso inicial vale
func test_partida_em_plataforma_de_outra_cor_pouso_inicial_vale() -> void:
	var partida := await _partida_com_plataforma(GameModes.ID_CLASSICO, true)
	_assert_pouso_inicial_valido(partida, "outra cor")
	_desconectar_derrota_falsa()


# (b) partida em plataforma da cor do gecko: o pouso vale
func test_partida_em_plataforma_da_cor_do_gecko_pouso_inicial_vale() -> void:
	var partida := await _partida_com_plataforma(GameModes.ID_CLASSICO, false)
	_assert_pouso_inicial_valido(partida, "mesma cor")
	_desconectar_derrota_falsa()


# Pouso em plataforma ainda solida de outra cor (estado velho) depois do pouso inicial: segue rejeitado (#65)
func _pouso_seguinte_em_outra_cor_e_rejeitado(partida: Platform, rotulo: String) -> void:
	var player = _player()
	var alvo := _plataforma_mais_baixa(partida)
	assert_ne(alvo, null, "%s: fixture: segunda plataforma" % rotulo)
	alvo.set_color(_outra_cor(player.color))
	alvo.shape.disabled = false  # estado velho: de outra cor e ainda solida
	var pontos_antes: int = _stage.get("points")
	player.global_position = Vector2(alvo.global_position.x, alvo.global_position.y - ALTURA_QUEDA_PX)
	player.velocity = Vector2.ZERO
	await _fisica(30)
	assert_eq(_stage.get("points"), pontos_antes, "%s: pouso em outra cor ainda solida nao pontua (points segue 0)" % rotulo)
	assert_ne(player.actual_platform, alvo, "%s: o gecko atravessa a plataforma de outra cor" % rotulo)
	assert_eq(_stage.get("points"), 0, "%s: points segue 0" % rotulo)


# (c) armadilha do #65: depois do pouso inicial valido (partida da mesma cor), a guarda volta a rejeitar
func test_depois_do_pouso_inicial_da_mesma_cor_pouso_em_outra_cor_segue_rejeitado() -> void:
	var partida := await _partida_com_plataforma(GameModes.ID_CLASSICO, false)
	_assert_pouso_inicial_valido(partida, "mesma cor")
	await _pouso_seguinte_em_outra_cor_e_rejeitado(partida, "mesma cor")
	_desconectar_derrota_falsa()


# (c) o mesmo depois do pouso inicial valido em plataforma de outra cor
func test_depois_do_pouso_inicial_de_outra_cor_pouso_em_outra_cor_segue_rejeitado() -> void:
	var partida := await _partida_com_plataforma(GameModes.ID_CLASSICO, true)
	_assert_pouso_inicial_valido(partida, "outra cor")
	await _pouso_seguinte_em_outra_cor_e_rejeitado(partida, "outra cor")
	_desconectar_derrota_falsa()


# (d) puro, tempo, zen e diario: o pouso inicial em outra cor tambem vale
func test_pouso_inicial_em_outra_cor_vale_nos_modos_puro_tempo_zen_e_diario() -> void:
	for modo in [GameModes.ID_PURO, GameModes.ID_TEMPO, GameModes.ID_ZEN, GameModes.ID_DIARIO]:
		var partida := await _partida_com_plataforma(modo, true)
		_assert_pouso_inicial_valido(partida, "modo %s" % String(modo))
		_desconectar_derrota_falsa()
		_stage.queue_free()
		await get_tree().process_frame
		Global.platforms = []
		Global.iniciado = false
