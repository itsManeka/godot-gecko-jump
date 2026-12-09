extends GutTest

# f774 T5 (C1991-C1996): efeito visual dos power-ups temporizados ligado na Stage real: ciclo de cor e brilhos da pocao
# (Camaleao), tinta fria do relogio (Desacelera) e o campo `powerup.efeito` da ponte. O estado do efeito e atualizado
# chamando `_atualizar_efeito_visual(delta)` a mao (tempo determinista, sem esperar o relogio de fisica).

const STAGE_SCENE := "res://scenes/Stage.tscn"

var _stage: Node = null
var _player: Node = null
var _sem_derrota_original := false
var _iniciado_original := false
var _plataformas_original: Array = []
var _tutorial_espelho_original := false
var _power_up_inicial_original := ""


func before_each() -> void:
	_sem_derrota_original = Global.sem_derrota
	_iniciado_original = Global.iniciado
	_plataformas_original = Global.platforms
	_tutorial_espelho_original = Global.tutorial_visto_espelho
	_power_up_inicial_original = Global.power_up_inicial
	Global.tutorial_visto_espelho = true
	Global.sem_derrota = true
	Global.power_up_inicial = ""
	Global.platforms = []
	Global.iniciado = false
	PowerUps.restaurar_padrao()


func after_each() -> void:
	get_tree().paused = false
	_stage = null
	_player = null
	Global.sem_derrota = _sem_derrota_original
	Global.iniciado = _iniciado_original
	Global.platforms = _plataformas_original
	Global.tutorial_visto_espelho = _tutorial_espelho_original
	Global.power_up_inicial = _power_up_inicial_original
	Global.cor_livre = false


func _novo_stage() -> void:
	_stage = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	_player = _stage.get_node("Node2D/Player")


func _iniciar() -> void:
	_stage.call("_on_Play_button_down")


func _estado() -> PowerUpState:
	return _stage.get("power_up_estado") as PowerUpState


func _visual() -> PowerUpEfeitoVisual:
	return _stage.get("efeito_visual") as PowerUpEfeitoVisual


func _fundo() -> Fundo:
	return _stage.get("fundo") as Fundo


func _efeitos() -> Node:
	return _stage.get("efeitos") as Node


func _coletar(nome: StringName) -> void:
	_estado().coletar(PowerUps.resolver(nome))


func _atualizar(delta: float) -> void:
	_stage.call("_atualizar_efeito_visual", delta)


func _efeito_publicado() -> String:
	return str(_stage.call("_efeito_publicado"))


func _fisica(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _frames_da_cor(cor: int) -> SpriteFrames:
	return GeckoFrames.da_cor(cor)


# Avanca o ciclo um periodo por vez ate a cor dele diferir da cor real do gecko (4 cores: no maximo 2 passos)
func _ligar_ciclo_diferente_de(cor_real: int) -> int:
	for i in 5:
		_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S)
		if _visual().cor_do_ciclo() != cor_real:
			break
	return _visual().cor_do_ciclo()


func _expirar_o_temporizado() -> void:
	_estado().tick(10.0)


# C1991
func test_camaleao_liga_o_ciclo_cor_livre_segue_e_expirar_volta_a_cor_real_no_mesmo_frame() -> void:
	await _novo_stage()
	_iniciar()
	var cor_real: int = int(_player.color)
	var cor_gecko: int = int(Global.cor_gecko)
	_coletar(&"camaleao")
	await _fisica(1)
	var cor_ciclo: int = _ligar_ciclo_diferente_de(cor_real)
	assert_ne(cor_ciclo, cor_real, "fixture: a cor do ciclo difere da real")
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_ciclo), "ciclo ligado: o gecko mostra a cor do ciclo")
	assert_true(Global.cor_livre, "Global.cor_livre segue ligada com o Camaleao")
	assert_eq(int(_player.color), cor_real, "Player.color nunca muda com o ciclo")
	assert_eq(int(Global.cor_gecko), cor_gecko, "Global.cor_gecko nunca muda com o ciclo")
	_expirar_o_temporizado()
	_atualizar(0.0)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "expirou: o gecko volta a cor real no mesmo frame")
	assert_eq(_efeito_publicado(), "", "expirou: sem efeito publicado")


# C1992
func test_desacelera_liga_o_relogio_e_expirar_ou_trocar_de_power_up_desliga() -> void:
	await _novo_stage()
	_iniciar()
	_coletar(&"desacelera")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_gt(_fundo().tinta_relogio(), 0.0, "relogio ligado: a tinta sobe")
	assert_eq(float(_fundo().get("_fator_deriva")), _estado().fator_scroll(), "relogio ligado: a deriva usa o fator de scroll")
	assert_lt(float(_fundo().get("_fator_deriva")), 1.0, "relogio ligado: a deriva fica mais lenta")
	_expirar_o_temporizado()
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 0.0, "expirou: a tinta volta a zero")
	assert_eq(float(_fundo().get("_fator_deriva")), 1.0, "expirou: a deriva volta ao normal")


func test_trocar_camaleao_por_desacelera_nao_deixa_o_ciclo_ligado_e_o_inverso_desliga_o_relogio() -> void:
	await _novo_stage()
	_iniciar()
	var cor_real: int = int(_player.color)
	_coletar(&"camaleao")
	_ligar_ciclo_diferente_de(cor_real)
	_coletar(&"desacelera")
	_atualizar(0.0)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "Camaleao -> Desacelera: o ciclo some e o gecko volta a cor real")
	assert_eq(_efeito_publicado(), "relogio", "Camaleao -> Desacelera: so o relogio fica ativo")
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 1.0, "Camaleao -> Desacelera: tinta cheia")
	_coletar(&"camaleao")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 0.0, "Desacelera -> Camaleao: a tinta do relogio some")
	assert_eq(_efeito_publicado(), "pocao", "Desacelera -> Camaleao: so a pocao fica ativa")


func test_camaleao_ativo_emite_brilhos_no_container_de_efeitos() -> void:
	await _novo_stage()
	_iniciar()
	_coletar(&"camaleao")
	var antes: int = _efeitos().get_child_count()
	_atualizar(PocaoBrilhos.PERIODO_S)
	assert_gt(_efeitos().get_child_count(), antes, "pocao ativa: o brilho nasce no container Efeitos")
	assert_eq((_stage.get("pocao_brilhos") as PocaoBrilhos).vivos(), 1, "1 brilho de pocao vivo")


# C1993
func test_derrota_mantem_a_cor_real_e_apaga_brilhos_novos_e_tinta() -> void:
	await _novo_stage()
	_iniciar()
	var cor_real: int = int(_player.color)
	_coletar(&"camaleao")
	_ligar_ciclo_diferente_de(cor_real)
	_atualizar(PocaoBrilhos.PERIODO_S)
	_stage.call("_encerrar_partida", _player)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "derrota: o clipe lose usa a cor real, sem override")
	var filhos: int = _efeitos().get_child_count()
	_atualizar(PocaoBrilhos.PERIODO_S * 3.0)
	assert_eq(_efeitos().get_child_count(), filhos, "derrota: nenhum brilho novo")
	assert_eq(_efeito_publicado(), "", "derrota: efeito vazio")
	_stage.call("_publicar_estado", GameState.STATE_LOST, false)
	assert_eq(((_stage.get("ultimo_estado") as Dictionary)["powerup"] as Dictionary)["efeito"], "", "derrota: a ponte publica efeito vazio")


func test_derrota_com_o_relogio_zera_a_tinta() -> void:
	await _novo_stage()
	_iniciar()
	_coletar(&"desacelera")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 1.0, "fixture: tinta cheia")
	_stage.call("_encerrar_partida", _player)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 0.0, "derrota: a tinta do relogio vai a zero")


func test_reinicio_e_volta_ao_menu_limpam_override_brilhos_e_tinta() -> void:
	await _novo_stage()
	_iniciar()
	_stage.set("recarregar_cena", func() -> void: pass)
	var cor_real: int = int(_player.color)
	_coletar(&"camaleao")
	_ligar_ciclo_diferente_de(cor_real)
	_stage.call("_recarregar_stage")
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "reinicio: o gecko volta a cor real")
	_expirar_o_temporizado()
	_coletar(&"desacelera")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 1.0, "fixture: tinta cheia")
	_stage.call("_recarregar_stage")
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 0.0, "reinicio: a tinta zera")


# C1994
func test_partida_nao_iniciada_coletar_nao_liga_efeito_algum() -> void:
	await _novo_stage()
	var cor_real: int = int(_player.color)
	_coletar(&"camaleao")
	_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "antes do Play: sem ciclo de cor")
	assert_eq(_efeito_publicado(), "", "antes do Play: efeito vazio")
	_coletar(&"desacelera")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), 0.0, "antes do Play: sem tinta do relogio")
	assert_eq(_efeito_publicado(), "", "antes do Play: efeito vazio com o relogio")


func test_aula_coletar_nao_liga_efeito_e_mundo_suspenso_nao_avanca_ciclo_nem_fade() -> void:
	await _novo_stage()
	_iniciar()
	var palco: PalcoDaAula = _stage.get("_palco_aula") as PalcoDaAula
	palco.suspenso = true
	var cor_real: int = int(_player.color)
	_stage.call("_coletar_power_up", &"camaleao")
	_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S)
	assert_null(_estado().ativo(), "aula: a coleta so da feedback, nada fica ativo")
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_real), "aula: sem ciclo de cor")
	assert_eq(_efeito_publicado(), "", "aula: efeito vazio")
	palco.suspenso = false
	# efeito ja ligado e o mundo suspende: nada avanca (ciclo e fade congelam)
	_coletar(&"desacelera")
	_atualizar(0.0)
	_fundo().avancar_tinta(1.0)
	var tinta: float = _fundo().tinta_relogio()
	assert_eq(tinta, 1.0, "fixture: tinta cheia")
	palco.suspenso = true
	_expirar_o_temporizado()
	_atualizar(1.0)
	_fundo().avancar_tinta(1.0)
	assert_eq(_fundo().tinta_relogio(), tinta, "mundo suspenso: o fade nao avanca")
	palco.suspenso = false
	_coletar(&"camaleao")
	_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S)
	var cor_antes: int = _visual().cor_do_ciclo()
	palco.suspenso = true
	_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S * 3.0)
	assert_eq(_visual().cor_do_ciclo(), cor_antes, "mundo suspenso: o ciclo nao avanca")


# C1995
func test_resgate_da_segunda_chance_com_o_ciclo_ativo_nao_quebra_o_override() -> void:
	await _novo_stage()
	_iniciar()
	var cor_real: int = int(_player.color)
	_coletar(&"camaleao")
	var cor_ciclo: int = _ligar_ciclo_diferente_de(cor_real)
	var plataforma: Platform = load("res://scenes/Platform.tscn").instantiate()
	plataforma.color = Enums.COR_INICIAL
	_stage.add_child(plataforma)
	plataforma.global_position = Vector2(100.0, 300.0)
	var cores: Array = Enums.COLOR.values()
	var nova: int = int(cores[(cores.find(cor_real) + 1) % cores.size()])
	_player.reaparecer_sobre(plataforma, nova)
	assert_eq(int(_player.color), nova, "o resgate assume a cor da plataforma")
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(cor_ciclo), "resgate com o ciclo ativo: o frame do ciclo e mantido")
	_atualizar(PowerUpEfeitoVisual.PERIODO_CICLO_S)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(_visual().cor_do_ciclo()), "o ciclo segue depois do resgate")
	_expirar_o_temporizado()
	_atualizar(0.0)
	assert_eq(_player.sprite.sprite_frames, _frames_da_cor(nova), "expirou depois do resgate: a cor real e a assumida")


# C1996
func test_ponte_publica_powerup_efeito_pocao_relogio_vazio_e_carga_so() -> void:
	await _novo_stage()
	_iniciar()
	_stage.call("_publicar_estado", GameState.STATE_PLAYING, true)
	assert_eq(_ponte_efeito(), "", "sem power-up: efeito vazio")
	_coletar(&"camaleao")
	_stage.call("_publicar_estado", GameState.STATE_PLAYING, true)
	assert_eq(_ponte_efeito(), "pocao", "Camaleao: efeito pocao")
	_coletar(&"desacelera")
	_stage.call("_publicar_estado", GameState.STATE_PLAYING, true)
	assert_eq(_ponte_efeito(), "relogio", "Desacelera: efeito relogio")
	_expirar_o_temporizado()
	_coletar(&"segunda_chance")
	_stage.call("_publicar_estado", GameState.STATE_PLAYING, true)
	assert_eq(_ponte_efeito(), "", "carga so: efeito vazio")
	assert_eq(int(((_stage.get("ultimo_estado") as Dictionary)["powerup"] as Dictionary)["carga"]), 1, "fixture: a carga esta guardada")


func _ponte_efeito() -> String:
	return str(((_stage.get("ultimo_estado") as Dictionary)["powerup"] as Dictionary)["efeito"])
