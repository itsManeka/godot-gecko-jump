extends GutTest

# Fiacao da tela de ranking na Stage real: botao do menu, abrir/fechar, dialogo de apelido, `carregar_apelido` na entrada e
# `apelido_alterado` no rotulo. O cliente da lista e um duplo (sem rede); o servico real so liga no teste do perfil.
const STAGE_SCENE := "res://scenes/Stage.tscn"


class DuploLista:
	extends RefCounted
	var chamadas: int = 0

	func get_leaderboard(_modo: String, _escopo: String, _limite: int, _fresco: bool = false) -> ChumGamesClient.Result:
		chamadas += 1
		return _falha()

	func get_my_rank(_modo: String, _escopo: String) -> ChumGamesClient.Result:
		return _falha()

	func _falha() -> ChumGamesClient.Result:
		var r := ChumGamesClient.Result.new()
		r.ok = false
		r.error_code = "OFFLINE"
		return r


# Transporte duplo do `ChumGamesHttp`: conta os pedidos de perfil (`GET .../v1/me`) e responde 200 com o `nickname`.
class DuploHttpPerfil:
	extends ChumGamesHttp
	var nickname: String = "Ana"
	var perfis: int = 0

	func request(
		method: String, url: String, _headers: PackedStringArray, _body: String
	) -> ChumGamesHttpResponse:
		if method == "GET" and url.ends_with("/v1/me"):
			perfis += 1
		var corpo := {"data": {"uid": "uid-teste", "nickname": nickname}}
		return ChumGamesHttpResponse.from_status(200, JSON.stringify(corpo))


var _estado_ranking_salvo: Dictionary = {}


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_limpar_apelido()


func after_each() -> void:
	_restaurar_estado_ranking()
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false
	_limpar_apelido()


func _limpar_apelido() -> void:
	RankingApelidoStore.new().limpar()


func _salvar_estado_ranking() -> void:
	_estado_ranking_salvo = {
		"ligado": RankingService.ligado,
		"flush_disparos": RankingService.flush_disparos,
		"motivo_desligado": RankingService.motivo_desligado,
		"config_error": ChumGames._config_error,
	}


func _restaurar_estado_ranking() -> void:
	if _estado_ranking_salvo.is_empty():
		return
	var salvo := _estado_ranking_salvo
	_estado_ranking_salvo = {}
	ChumGames.configure(null)
	ChumGames._config_error = salvo["config_error"]
	RankingService.ligado = salvo["ligado"]
	RankingService.flush_disparos = salvo["flush_disparos"]
	RankingService.motivo_desligado = salvo["motivo_desligado"]


# Stage no menu com a tela de ranking ligada/desligada por injecao e a lista sem rede.
func _novo_stage(ligado: bool = true) -> Node:
	var stage: Node = add_child_autofree(load(STAGE_SCENE).instantiate())
	await wait_frames(2)
	stage.ranking_tela.configurar_ranking(ligado)
	stage.ranking_tela.cliente = DuploLista.new()
	return stage


func _acao(nome: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = nome
	ev.pressed = true
	return ev


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar_no_dialogo(stage: Node, r: Rect2) -> void:
	stage.apelido_dialogo.tratar_evento(_toque(r.get_center(), true))
	stage.apelido_dialogo.tratar_evento(_toque(r.get_center(), false))


func test_c1372_botao_abre_a_tela_com_o_modo_do_menu_e_escopo_geral_e_trocar_modo_nao_altera_o_global() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage()
	var modo_menu: String = String(Global.get_modo_jogo())
	stage.ranking_botao.acionado.emit()
	assert_true(stage.ranking_tela.esta_aberta(), "C1372: o botao abre a tela")
	assert_eq(stage.ranking_tela.modo_id(), modo_menu, "C1372: modo do menu")
	assert_eq(stage.ranking_tela.escopo_atual(), "all", "C1372: escopo Geral")
	assert_false(stage.playbutton.visible, "C1372: o menu sai de cena")
	stage.ranking_tela.focar(RankingTela.Item.PILULA)
	stage.ranking_tela.tratar_evento(_acao("ui_right"))
	await wait_process_frames(2)
	assert_ne(stage.ranking_tela.modo_id(), modo_menu, "C1372: a tela trocou de modo localmente")
	assert_eq(String(Global.get_modo_jogo()), modo_menu, "C1372: trocar modo na tela nao altera Global.get_modo_jogo()")


func test_c1373_zen_abre_em_5_6_sem_pedido_e_sem_dialogo_de_apelido() -> void:
	var stage := await _novo_stage(true)
	var duplo: DuploLista = stage.ranking_tela.cliente
	stage.abrir_ranking("zen")
	await wait_process_frames(2)
	assert_true(stage.ranking_tela.esta_aberta(), "C1373: tela aberta")
	assert_eq(stage.ranking_tela.estado_atual(), RankingTelaDados.Estado.ZEN, "C1373: estado 5.6")
	assert_eq(duplo.chamadas, 0, "C1373: nenhum pedido ao servidor no Zen")
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1373: sem dialogo de apelido no Zen")


func test_c1374_sem_apelido_ligado_fora_do_zen_abre_o_dialogo_1x_cancelar_nao_reabre_e_nova_visita_abre() -> void:
	var stage := await _novo_stage(true)
	stage.ranking_botao.acionado.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1374: abre o dialogo na entrada")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_cancelar())
	await wait_process_frames(3)
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1374: Cancelar fecha")
	assert_true(stage.ranking_tela.esta_aberta(), "C1374: a tela segue aberta")
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1374: nao reabre na mesma visita")
	assert_eq(stage.ranking_tela.foco_atual(), RankingTela.Item.APELIDO, "C1374: foco volta ao botao de apelido")
	stage.ranking_tela.voltar.emit()
	assert_false(stage.ranking_tela.esta_aberta(), "C1374: visita encerrada")
	stage.ranking_botao.acionado.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1374: nova visita abre o dialogo de novo")


func test_c1375_ranking_desligado_nao_abre_o_dialogo_de_apelido_sozinho() -> void:
	var stage := await _novo_stage(false)
	stage.ranking_botao.acionado.emit()
	await wait_process_frames(2)
	assert_true(stage.ranking_tela.esta_aberta(), "C1375: a tela abre desligada")
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1375: desligado nao abre o dialogo sozinho")


# Liga o autoload `RankingService` real ao duplo (seam `usar`), com sessao valida em disco temporario.
func _ligar_servico_real(duplo: DuploHttpPerfil, dir: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("session", "id_token", "tk")
	cfg.set_value("session", "refresh_token", "rt")
	cfg.set_value("session", "uid", "uid-teste")
	cfg.set_value("session", "expires_at", Time.get_unix_time_from_system() + 3600.0)
	var sessao := dir.path_join("sessao.cfg")
	cfg.save(sessao)
	var config := ChumGamesConfig.for_dev("https://api-teste.exemplo.test/api", "chave-de-teste", "gecko-jump")
	var caminhos := {"sessao": sessao, "fila": dir.path_join("fila.json")}
	assert_true(RankingService.usar(config, duplo, caminhos), "o servico real liga com o duplo")


func test_c1376_carregar_apelido_na_entrada_e_apelido_alterado_atualiza_o_rotulo_inclusive_vazio() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	_salvar_estado_ranking()
	var dir := OS.get_temp_dir().path_join("gecko_f672_t6_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(dir)
	var stage := await _novo_stage(true)
	var duplo: DuploHttpPerfil = add_child_autofree(DuploHttpPerfil.new())
	_ligar_servico_real(duplo, dir)
	stage.ranking_botao.acionado.emit()
	await wait_until(func() -> bool: return duplo.perfis >= 1, 5.0)
	assert_eq(duplo.perfis, 1, "C1376: carregar_apelido pediu o perfil 1x na entrada")
	await wait_until(
		func() -> bool: return stage.ranking_tela.texto_item(RankingTela.Item.APELIDO) == "Apelido: Ana", 5.0
	)
	assert_eq(stage.ranking_tela.texto_item(RankingTela.Item.APELIDO), "Apelido: Ana", "C1376: o perfil atualiza o rotulo")
	RankingService.apelido_alterado.emit("Bia")
	assert_eq(stage.ranking_tela.texto_item(RankingTela.Item.APELIDO), "Apelido: Bia", "C1376: apelido_alterado atualiza o rotulo")
	RankingService.apelido_alterado.emit("")
	assert_eq(stage.ranking_tela.texto_item(RankingTela.Item.APELIDO), "Definir apelido", "C1376: \"\" do apagar volta a Definir apelido")
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nome))
	DirAccess.remove_absolute(dir)


func test_c1377_voltar_e_pause_devolvem_o_menu_com_o_mesmo_modo_e_foco_no_ranking() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage(true)
	var modo_menu: String = String(Global.get_modo_jogo())
	for acao in ["ui_accept", "pause"]:
		stage.ranking_botao.acionado.emit()
		assert_true(stage.ranking_tela.esta_aberta(), "C1377 (%s): aberta" % acao)
		stage.ranking_tela.tratar_evento(_acao(acao))
		assert_false(stage.ranking_tela.esta_aberta(), "C1377 (%s): fechou" % acao)
		assert_true(stage.playbutton.visible, "C1377 (%s): menu de volta" % acao)
		assert_true(stage.ranking_botao.tem_foco(), "C1377 (%s): foco no Ranking" % acao)
		assert_eq(String(Global.get_modo_jogo()), modo_menu, "C1377 (%s): mesmo modo selecionado" % acao)


func test_c1378_nao_abre_com_started_nem_com_outra_tela_e_abrir_ranking_tempo_daily_abre_direto() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage(true)
	stage._abrir_opcoes_do_menu()
	stage._abrir_ranking_do_menu()
	assert_false(stage.ranking_tela.esta_aberta(), "C1378: outra tela aberta bloqueia")
	stage.options_screen.fechar()
	stage._opcoes_do_menu = false
	stage._on_Play_button_down()
	await wait_frames(2)
	stage._abrir_ranking_do_menu()
	assert_false(stage.ranking_tela.esta_aberta(), "C1378: started bloqueia")
	stage.queue_free()
	await get_tree().process_frame
	Global.iniciado = false
	var outro := await _novo_stage(true)
	outro.abrir_ranking("tempo", "daily")
	assert_true(outro.ranking_tela.esta_aberta(), "C1378: abrir_ranking abre direto")
	assert_eq(outro.ranking_tela.modo_id(), "tempo", "C1378: modo pedido")
	assert_eq(outro.ranking_tela.escopo_atual(), "daily", "C1378: escopo pedido")


func test_abrir_ranking_recusa_com_o_dialogo_de_apelido_aberto() -> void:
	var stage := await _novo_stage(true)
	stage.apelido_dialogo.abrir("Zeca")
	stage.abrir_ranking("classico", "all")
	assert_false(stage.ranking_tela.esta_aberta(), "dialogo de apelido aberto bloqueia abrir_ranking")


func test_abrir_ranking_recusa_com_o_dialogo_de_apagar_aberto() -> void:
	var stage := await _novo_stage(true)
	stage.apagar_dialogo.abrir()
	stage.abrir_ranking("classico", "all")
	assert_false(stage.ranking_tela.esta_aberta(), "dialogo de apagar dados aberto bloqueia abrir_ranking")


func test_abrir_ranking_sem_dialogo_aberto_continua_abrindo() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage(true)
	stage.abrir_ranking("classico", "all")
	assert_true(stage.ranking_tela.esta_aberta(), "sem dialogo aberto abre a tela")


func test_c1379_apelido_pedido_abre_o_dialogo_com_o_apelido_local_suspende_a_entrada_e_restaura_em_fechado() -> void:
	RankingApelidoStore.new().gravar("Zeca")
	var stage := await _novo_stage(true)
	stage.ranking_botao.acionado.emit()
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1379: com apelido salvo a entrada nao abre o dialogo")
	stage.ranking_tela.apelido_pedido.emit()
	assert_true(stage.apelido_dialogo.esta_aberto(), "C1379: apelido_pedido abre o dialogo")
	assert_eq(stage.apelido_dialogo.campo().text, "Zeca", "C1379: dialogo com apelido_local()")
	assert_true(stage.ranking_tela.entrada_suspensa, "C1379: entrada da tela suspensa durante o dialogo")
	assert_false(stage.ranking_tela.tratar_evento(_acao("ui_accept")), "C1379: a tela nao trata entrada suspensa")
	_tocar_no_dialogo(stage, stage.apelido_dialogo.rect_cancelar())
	assert_false(stage.apelido_dialogo.esta_aberto(), "C1379: dialogo fechado")
	assert_false(stage.ranking_tela.entrada_suspensa, "C1379: entrada restaurada em fechado")
	assert_eq(stage.ranking_tela.foco_atual(), RankingTela.Item.APELIDO, "C1379: foco volta ao apelido")
