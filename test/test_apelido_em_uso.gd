extends GutTest

# f847 T10: dialogo de apelido com o aviso de apelido em uso (`409 NICKNAME_TAKEN`) e o contexto de `NICKNAME_REQUIRED`.
# O servico e o autoload real (`RankingService.gd`) ligado no transporte falso com o seam `?conta=sem-apelido`: o
# `PUT nickname` devolve `NICKNAME_TAKEN` para "Pixel" e o `POST scores` devolve `NICKNAME_REQUIRED` sem apelido.
# Cenarios C2161 a C2165. Nenhuma rede; caminhos de teste proprios.

const ServicoScript := preload("res://scripts/RankingService.gd")
const SINAIS_AUTOMACAO := {"gut": true, "display": "windows", "game_bot_spec": "", "webdriver": true}
const APELIDO_USER := "user://gecko_t10_apelido_teste.cfg"
const ENVIADO_USER := "user://gecko_t10_enviado_teste.cfg"
const APELIDO_EM_USO := "Pixel"
const APELIDO_LIVRE := "gecko"
const APELIDO_ANTERIOR := "Anterior"

var _dir: String = ""
var _fechamentos: Array = []


func before_each() -> void:
	_fechamentos.clear()
	_dir = OS.get_temp_dir().path_join("gecko_t10_apelido_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)


func after_each() -> void:
	ChumGames.configure(null)
	await get_tree().process_frame
	for nome: String in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(nome))
	DirAccess.remove_absolute(_dir)
	for caminho: String in [APELIDO_USER, APELIDO_USER + ".tmp", ENVIADO_USER, ENVIADO_USER + ".tmp"]:
		if FileAccess.file_exists(caminho):
			DirAccess.remove_absolute(caminho)
	RankingDadosLocais.restaurar_lista()


func _servico() -> Node:
	var servico: Node = ServicoScript.new()
	servico.fonte_sinais = func() -> Dictionary: return SINAIS_AUTOMACAO
	servico.fonte_modo_falso = func() -> Variant: return "falso"
	servico.fonte_modo_conta = func() -> Variant: return "sem-apelido"
	servico.is_debug = true
	servico.caminho_config = _dir.path_join("nao_existe.cfg")
	servico.caminhos_iniciais = {"sessao": _dir.path_join("sessao.cfg"), "fila": _dir.path_join("fila.json")}
	servico.caminho_apelido = APELIDO_USER
	servico.caminho_enviado = ENVIADO_USER
	servico.aviso = func(_mensagem: String) -> void: pass
	add_child_autofree(servico)
	return servico


func _dialogo(servico: Node, atual: String = "", contexto: String = "") -> ApelidoDialogo:
	var d := ApelidoDialogo.new()
	add_child_autofree(d)
	d.servico = servico
	d.fechado.connect(func(salvo: bool, apelido: String) -> void: _fechamentos.append([salvo, apelido]))
	d.abrir(atual, contexto)
	return d


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar(d: ApelidoDialogo, r: Rect2) -> void:
	d.tratar_evento(_toque(r.get_center(), true))
	d.tratar_evento(_toque(r.get_center(), false))


func _digitar(d: ApelidoDialogo, texto: String) -> void:
	d.campo().text = ""
	d.campo().insert_text_at_caret(texto)
	# `insert_text_at_caret` nao emite `text_changed` (so a digitacao real emite): simula o sinal do motor.
	d.campo().text_changed.emit(d.campo().text)


# Salva pelo botao e espera a resposta do falso (o pedido sai no fim do frame e o transporte falso responde em frames).
func _salvar(d: ApelidoDialogo, texto: String) -> void:
	_digitar(d, texto)
	_tocar(d, d.rect_salvar())
	for i in 60:
		await get_tree().process_frame
		if i > 1 and d.estado_atual() != ApelidoDialogo.Estado.VALIDANDO:
			return


func test_c2161_apelido_em_uso_mantem_o_dialogo_aberto_com_o_aviso_e_o_texto_digitado() -> void:
	var servico := _servico()
	var d := _dialogo(servico)
	await _salvar(d, APELIDO_EM_USO)
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EM_USO, "C2161: NICKNAME_TAKEN leva ao estado de apelido em uso")
	assert_true(d.esta_aberto(), "C2161: o dialogo permanece aberto")
	assert_eq(d.texto_dica(), RankingApelido.MSG_EM_USO, "C2161: a dica exibe o texto de apelido em uso")
	assert_eq(d.mensagem_linha2(), "Escolha outro.", "C2161: a 2a linha convida a trocar")
	assert_eq(d.campo().text, APELIDO_EM_USO, "C2161: o campo preserva o texto digitado")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.CAMPO), "C2161: o campo segue editavel para trocar o apelido")
	assert_eq(_fechamentos.size(), 0, "C2161: nada fechou o dialogo")


func test_c2162_apelido_em_uso_nao_muda_o_cache_nem_emite_apelido_alterado() -> void:
	var servico := _servico()
	assert_true(RankingApelidoStore.new(APELIDO_USER).gravar(APELIDO_ANTERIOR), "C2162: fixture do cache anterior")
	watch_signals(servico)
	var d := _dialogo(servico, APELIDO_ANTERIOR)
	await _salvar(d, APELIDO_EM_USO)
	assert_ne(d.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C2162: apelido em uso nunca vira sucesso")
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EM_USO, "C2162: o pedido terminou em apelido em uso")
	assert_signal_emit_count(servico, "apelido_alterado", 0, "C2162: apelido_alterado nao emite com NICKNAME_TAKEN")
	assert_eq(servico.apelido_local(), APELIDO_ANTERIOR, "C2162: o cache do apelido segue o valor anterior")


func test_c2163_segundo_envio_com_nome_livre_salva_emite_1x_e_fecha() -> void:
	var servico := _servico()
	watch_signals(servico)
	var d := _dialogo(servico)
	await _salvar(d, APELIDO_EM_USO)
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EM_USO, "C2163: o 1o envio foi recusado por uso")
	_digitar(d, APELIDO_LIVRE)
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.EDITANDO, "C2163: trocar o texto volta a editar")
	assert_true(d.item_habilitado(ApelidoDialogo.Item.SALVAR), "C2163: Salvar volta com o nome novo")
	_tocar(d, d.rect_salvar())
	for i in 60:
		await get_tree().process_frame
		if i > 1 and d.estado_atual() != ApelidoDialogo.Estado.VALIDANDO:
			break
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C2163: o nome livre salva")
	assert_signal_emit_count(servico, "apelido_alterado", 1, "C2163: apelido_alterado emite 1x")
	assert_signal_emitted_with_parameters(servico, "apelido_alterado", [APELIDO_LIVRE])
	assert_eq(servico.apelido_local(), APELIDO_LIVRE, "C2163: o cache guarda o apelido aceito")
	_tocar(d, d.rect_ok())
	assert_false(d.esta_aberto(), "C2163: o OK fecha o dialogo")
	assert_eq(_fechamentos, [[true, APELIDO_LIVRE]], "C2163: fechou como salvo com o apelido aceito")


func test_c2164_nickname_required_abre_com_o_contexto_e_o_score_retido_sai_ao_salvar() -> void:
	var servico := _servico()
	watch_signals(ChumGames)
	var resultado: ChumGamesClient.Result = await servico.enviar_partida("classico", 10, 5000)
	assert_eq(resultado.blocked_by, "NICKNAME_REQUIRED", "C2164: o envio fica retido por falta de apelido")
	var d := _dialogo(servico, "", ApelidoDialogo.CONTEXTO_RANKING)
	assert_eq(ApelidoDialogo.CONTEXTO_RANKING.to_lower(), "escolha um apelido para entrar no ranking", "C2164: texto do contexto")
	assert_eq(d.texto_dica(), ApelidoDialogo.CONTEXTO_RANKING, "C2164: a dica abre com o texto de contexto")
	_digitar(d, APELIDO_LIVRE)
	assert_eq(d.texto_dica(), ApelidoDialogo.CONTEXTO_RANKING, "C2164: com nome valido a dica segue o contexto")
	assert_signal_emit_count(ChumGames, "score_flushed", 0, "C2164: antes de salvar nada saiu")
	_tocar(d, d.rect_salvar())
	for i in 90:
		await get_tree().process_frame
		if i > 1 and d.estado_atual() != ApelidoDialogo.Estado.VALIDANDO and get_signal_emit_count(ChumGames, "score_flushed") > 0:
			break
	assert_eq(d.estado_atual(), ApelidoDialogo.Estado.SUCESSO, "C2164: o apelido foi salvo")
	assert_signal_emit_count(ChumGames, "score_flushed", 1, "C2164: o score retido sai (score_flushed) depois de salvar")
	d.fechar(true)
	d.abrir("")
	assert_eq(d.texto_dica(), ApelidoDialogo.TEXTO_DICA, "C2164: reabrir sem contexto volta a dica padrao")


func test_c2164_contexto_nao_esconde_a_validacao_local() -> void:
	var d := _dialogo(_servico(), "", ApelidoDialogo.CONTEXTO_RANKING)
	_digitar(d, "ab")
	assert_eq(d.texto_dica(), RankingApelido.MSG_CURTO, "C2164: texto curto mostra a validacao local, nao o contexto")


func test_c2165_mensagens_locais_seguem_identicas() -> void:
	assert_eq(RankingApelido.MSG_VAZIO, "Digite seu apelido.", "C2165: vazio")
	assert_eq(RankingApelido.MSG_CURTO, "Minimo de 3 caracteres.", "C2165: curto")
	assert_eq(RankingApelido.MSG_LIMITE, "Maximo de 24 caracteres.", "C2165: limite")
	assert_eq(RankingApelido.MSG_IGUAL, "Esse ja e seu apelido.", "C2165: igual ao atual")
	var d := _dialogo(_servico())
	assert_eq(d.texto_dica(), ApelidoDialogo.TEXTO_DICA, "C2165: sem contexto a dica padrao segue igual")


func test_t10_stage_abre_o_dialogo_com_o_contexto_do_bloqueio() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	var stage: Node = add_child_autofree(load("res://scenes/Stage.tscn").instantiate())
	await wait_frames(2)
	stage.abrir_apelido_do_bloqueio()
	assert_true(stage.apelido_dialogo.esta_aberto(), "T10: a Stage abre o dialogo de apelido")
	assert_eq(stage.apelido_dialogo.texto_dica(), ApelidoDialogo.CONTEXTO_RANKING, "T10: com o texto de contexto")
	stage.apelido_dialogo.fechar(true)
	Global.platforms = []
	Global.iniciado = false


func test_t10_contexto_longo_cabe_na_largura_da_placa() -> void:
	var d := _dialogo(_servico(), "", ApelidoDialogo.CONTEXTO_RANKING)
	assert_lte(d.largura_dica(), ApelidoDialogo.PLACA_LARGURA, "T10: o contexto cabe na largura da placa")
	d.abrir("")
	var curta := d.largura_dica()
	assert_gt(curta, 0.0, "T10: dica padrao tem largura")
