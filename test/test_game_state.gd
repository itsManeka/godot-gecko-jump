extends GutTest

# Montador e publicador do estado (ponte `window.__GAME_STATE__`). Logica pura: sem arvore de cena.


func test_build_valores_literais_menu_jogando_derrotado() -> void:
	# (a) default: menu zerado
	var menu: Dictionary = GameState.build(0, 0, "menu", true)
	assert_eq(menu["score"], 0, "menu: score 0")
	assert_eq(menu["best"], 0, "menu: best 0")
	assert_eq(menu["state"], "menu", "menu: state")
	assert_eq((menu["player"] as Dictionary)["alive"], true, "menu: player.alive")
	assert_eq(typeof(menu["score"]), TYPE_INT, "menu: score e int")
	assert_eq(typeof(menu["best"]), TYPE_INT, "menu: best e int")
	assert_eq(typeof((menu["player"] as Dictionary)["alive"]), TYPE_BOOL, "menu: alive e bool")

	# (b) comum: partida em andamento
	var jogando: Dictionary = GameState.build(7, 12, "playing", true)
	assert_eq(jogando["score"], 7, "jogando: score 7")
	assert_eq(jogando["best"], 12, "jogando: best 12")
	assert_eq(jogando["state"], "playing", "jogando: state")
	assert_eq((jogando["player"] as Dictionary)["alive"], true, "jogando: player.alive")

	# (c) degenerado: derrota com alive=false no instante da queda
	var derrotado: Dictionary = GameState.build(3, 12, "lost", false)
	assert_eq(derrotado["score"], 3, "derrotado: score 3")
	assert_eq(derrotado["best"], 12, "derrotado: best 12")
	assert_eq(derrotado["state"], "lost", "derrotado: state")
	assert_eq((derrotado["player"] as Dictionary)["alive"], false, "derrotado: player.alive false")
	assert_eq(typeof((derrotado["player"] as Dictionary)["alive"]), TYPE_BOOL, "derrotado: alive e bool")


func test_build_publica_volumes_de_opcoes() -> void:
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	assert_eq((padrao["volume"] as Dictionary)["music"], 100, "padrao: music 100")
	assert_eq((padrao["volume"] as Dictionary)["sfx"], 100, "padrao: sfx 100")
	var mudo: Dictionary = GameState.build(2, 4, "playing", true, 35, 0)
	assert_eq((mudo["volume"] as Dictionary)["music"], 35, "music 35")
	assert_eq((mudo["volume"] as Dictionary)["sfx"], 0, "sfx 0")
	assert_eq(typeof((mudo["volume"] as Dictionary)["sfx"]), TYPE_INT, "sfx e int")


func test_build_publica_tutorial_aberto_e_fechado() -> void:
	assert_eq(GameState.build(0, 0, "menu", true)["tutorial"], "fechado", "padrao: fechado")
	assert_eq(GameState.build(0, 0, "playing", true, 100, 100, true)["tutorial"], "aberto", "aberto")


func test_build_publica_dificuldade_estagio_int_default_0() -> void:
	# (a) default: sem o parametro, estagio 0 e int (nao float)
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	var dif_padrao: Dictionary = padrao["dificuldade"] as Dictionary
	assert_eq(dif_padrao["estagio"], 0, "padrao: dificuldade.estagio 0")
	assert_eq(typeof(dif_padrao["estagio"]), TYPE_INT, "padrao: estagio e int")
	# (b) comum: parametro passado publica o mesmo valor
	var em_estagio: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2)
	assert_eq((em_estagio["dificuldade"] as Dictionary)["estagio"], 2, "estagio 2 publicado")
	assert_eq(typeof((em_estagio["dificuldade"] as Dictionary)["estagio"]), TYPE_INT, "estagio 2 e int")
	# (c) degenerado: round-trip JSON preserva o int (JSON devolve float, int() restaura)
	var texto: String = JSON.stringify(GameState.build(0, 0, "playing", true, 100, 100, false, 3))
	var volta: Dictionary = JSON.parse_string(texto) as Dictionary
	assert_eq(int((volta["dificuldade"] as Dictionary)["estagio"]), 3, "round-trip preserva estagio 3")


func test_build_publica_dificuldade_aviso_bool_default_false() -> void:
	# (a) default: sem o argumento, aviso false (bool) e o estagio segue
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	var dif_padrao: Dictionary = padrao["dificuldade"] as Dictionary
	assert_eq(dif_padrao["aviso"], false, "padrao: dificuldade.aviso false")
	assert_eq(typeof(dif_padrao["aviso"]), TYPE_BOOL, "padrao: aviso e bool")
	# (b) comum: aviso true reflete o argumento e o estagio segue
	var avisando: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2, true)
	var dif_avisando: Dictionary = avisando["dificuldade"] as Dictionary
	assert_eq(dif_avisando["aviso"], true, "aviso true publicado")
	assert_eq(dif_avisando["estagio"], 2, "estagio segue com aviso true")
	# (c) degenerado: aviso false explicito; round-trip JSON preserva o bool
	var apagado: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2, false)
	assert_eq((apagado["dificuldade"] as Dictionary)["aviso"], false, "aviso false explicito")
	var volta: Dictionary = JSON.parse_string(JSON.stringify(avisando)) as Dictionary
	assert_eq((volta["dificuldade"] as Dictionary)["aviso"], true, "round-trip preserva aviso true")


func test_build_publica_dificuldade_alpha_float_default_zero() -> void:
	# (a) default: sem o argumento, alpha 0.0 (float)
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	var dif_padrao: Dictionary = padrao["dificuldade"] as Dictionary
	assert_eq(dif_padrao["alpha"], 0.0, "padrao: dificuldade.alpha 0")
	assert_eq(typeof(dif_padrao["alpha"]), TYPE_FLOAT, "padrao: alpha e float")
	# (b) comum: alpha passado e publicado, o aviso e o estagio seguem
	var pulsando: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 1, true, 0.0, 0.0, 0.75)
	var dif_pulsando: Dictionary = pulsando["dificuldade"] as Dictionary
	assert_eq(dif_pulsando["alpha"], 0.75, "alpha 0.75 publicado")
	assert_eq(dif_pulsando["aviso"], true, "aviso segue")
	assert_eq(dif_pulsando["estagio"], 1, "estagio segue")
	# (c) degenerado: round-trip JSON preserva o valor
	var volta: Dictionary = JSON.parse_string(JSON.stringify(pulsando)) as Dictionary
	assert_eq((volta["dificuldade"] as Dictionary)["alpha"], 0.75, "round-trip preserva alpha")


func test_build_publica_player_xy_inteiros_arredondados() -> void:
	# (a) default: sem posicao, 0/0 inteiros
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	assert_eq((padrao["player"] as Dictionary)["x"], 0, "padrao: player.x 0")
	assert_eq((padrao["player"] as Dictionary)["y"], 0, "padrao: player.y 0")
	# (b) comum: positivo arredonda para cima, negativo para o mais proximo
	var pos: Dictionary = (
		GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 12.6, -12.4)["player"] as Dictionary
	)
	assert_eq(pos["x"], 13, "12.6 -> 13")
	assert_eq(pos["y"], -12, "-12.4 -> -12")
	assert_eq(typeof(pos["x"]), TYPE_INT, "player.x e int")
	assert_eq(typeof(pos["y"]), TYPE_INT, "player.y e int")
	# (c) degenerado: sinais trocados
	var inv: Dictionary = (
		GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, -12.6, 12.4)["player"] as Dictionary
	)
	assert_eq(inv["x"], -13, "-12.6 -> -13")
	assert_eq(inv["y"], 12, "12.4 -> 12")


func test_C1_build_publica_player_on_floor_e_chave() -> void:
	# (a) default: chamadas existentes continuam definindo o booleano como false
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	var player_padrao: Dictionary = padrao["player"] as Dictionary
	assert_eq(player_padrao["on_floor"], false, "C1: on_floor false por padrao")
	assert_eq(typeof(player_padrao["on_floor"]), TYPE_BOOL, "C1: on_floor e bool")
	assert_true(GameState.chave_publicada("player.on_floor"), "C1: player.on_floor e chave publicada")
	# (b) comum: estado real informado no fim dos argumentos e publicado no player
	var pousado: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 0.0, 0.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, true)
	var player_pousado: Dictionary = pousado["player"] as Dictionary
	assert_eq(player_pousado["on_floor"], true, "C1: publica on_floor true")
	# (c) degenerado: false explicito nao altera campos existentes
	var no_ar: Dictionary = GameState.build(3, 9, "playing", true, 40, 50, false, 2, false, 30.0, 70.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, false)
	var player_no_ar: Dictionary = no_ar["player"] as Dictionary
	assert_eq(player_no_ar["on_floor"], false, "C1: publica on_floor false")
	assert_eq(player_no_ar["alive"], true, "C1: player.alive preservado")
	assert_eq(player_no_ar["x"], 30, "C1: player.x preservado")
	assert_eq(player_no_ar["y"], 70, "C1: player.y preservado")


func test_build_publica_powerup_padrao_e_restante_arredondado_para_cima() -> void:
	# (a) default: sem os parametros, ativo "", restante 0, carga 0 (int)
	var padrao: Dictionary = (GameState.build(0, 0, "menu", true)["powerup"]) as Dictionary
	assert_eq(padrao["ativo"], "", "padrao: powerup.ativo vazio")
	assert_eq(padrao["restante"], 0, "padrao: powerup.restante 0")
	assert_eq(padrao["carga"], 0, "padrao: powerup.carga 0")
	assert_eq(typeof(padrao["restante"]), TYPE_INT, "padrao: restante e int")
	# (b) comum: restante fracionario arredonda para cima
	var ativo: Dictionary = (
		GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 0.0, 0.0, 0.0, "teste", 1.2, 1)["powerup"]
		as Dictionary
	)
	assert_eq(ativo["ativo"], "teste", "powerup.ativo publicado")
	assert_eq(ativo["restante"], 2, "1.2 s -> 2 (para cima)")
	assert_eq(ativo["carga"], 1, "powerup.carga publicado")
	assert_eq(typeof(ativo["restante"]), TYPE_INT, "restante e int")
	# (c) degenerado: restante exato nao sobe; os demais campos seguem
	var estado: Dictionary = GameState.build(3, 9, "playing", true, 40, 50, false, 2, false, 0.0, 0.0, 0.0, "teste", 1.0)
	assert_eq((estado["powerup"] as Dictionary)["restante"], 1, "1.0 s -> 1")
	assert_eq(estado["score"], 3, "score segue")
	assert_eq((estado["dificuldade"] as Dictionary)["estagio"], 2, "dificuldade segue")


func test_build_alive_false_preserva_posicao_e_demais_campos() -> void:
	var estado: Dictionary = GameState.build(3, 9, "lost", false, 40, 50, false, 2, false, 30.0, 70.0)
	var jogador: Dictionary = estado["player"] as Dictionary
	assert_eq(jogador["alive"], false, "alive false")
	assert_eq(jogador["x"], 30, "x preservado")
	assert_eq(jogador["y"], 70, "y preservado")
	assert_eq(estado["score"], 3, "score igual")
	assert_eq((estado["volume"] as Dictionary)["music"], 40, "volume igual")
	assert_eq((estado["dificuldade"] as Dictionary)["estagio"], 2, "dificuldade igual")


func test_C590_build_publica_modo_classico_por_padrao_e_id_informado() -> void:
	# (a) default: sem o parametro, o modo publicado e o Classico
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	assert_eq(padrao["modo"], "classico", "C590: modo padrao classico")
	# (b) comum: id informado (ultimo parametro) vai ao campo
	var teste: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2, false, 0.0, 0.0, 0.0, "", 0.0, 0, "teste")
	assert_eq(teste["modo"], "teste", "C590: id teste publicado")
	# (c) degenerado: as chaves antigas seguem iguais com o campo novo presente
	assert_eq(teste["score"], 7, "C590: score inalterado")
	assert_eq(teste["best"], 12, "C590: best inalterado")
	assert_eq(teste["state"], "playing", "C590: state inalterado")
	assert_eq(teste["tutorial"], "fechado", "C590: tutorial inalterado")
	assert_eq((teste["dificuldade"] as Dictionary)["estagio"], 2, "C590: dificuldade.estagio inalterado")


func _nova_stage() -> Node:
	var stage: Node = (load("res://scenes/Stage.tscn") as PackedScene).instantiate()
	add_child_autofree(stage)
	return stage


func test_stage_republica_so_quando_par_arredondado_muda() -> void:
	# f776 T5: sem touchscreen a 1a partida abre a aula de teclado; o teste mede a ponte da partida, entao a aula ja foi vista
	var visto_antes: bool = Global.tutorial_visto_espelho
	Global.tutorial_visto_espelho = true
	var stage: Node = _nova_stage()
	stage._on_Play_button_down()
	# y abaixo do limite de topo da camera (f489, 0,40 de 640 = 256): acima dele a Stage devolveria o gecko ao limite
	stage.player.global_position = Vector2(50.0, 360.0)
	stage._physics_process(0.016)
	assert_eq((stage.ultimo_estado["player"] as Dictionary)["x"], 50, "publicou x inicial")
	# parado: mesmo par -> nao republica (o dicionario publicado e o mesmo objeto)
	var antes: Dictionary = stage.ultimo_estado
	stage._physics_process(0.016)
	assert_same(stage.ultimo_estado, antes, "parado nao republica")
	# mudanca sub-pixel que nao troca o arredondado: nao republica
	stage.player.global_position = Vector2(50.2, 360.0)
	stage._physics_process(0.016)
	assert_same(stage.ultimo_estado, antes, "mesmo par arredondado nao republica")
	# par muda -> republica
	stage.player.global_position = Vector2(53.0, 361.0)
	stage._physics_process(0.016)
	var jogador: Dictionary = stage.ultimo_estado["player"] as Dictionary
	assert_eq(jogador["x"], 53, "republicou x")
	assert_eq(jogador["y"], 361, "republicou y")
	Global.tutorial_visto_espelho = visto_antes


func test_stage_fora_de_partida_nao_publica_posicao() -> void:
	var stage: Node = _nova_stage()
	var menu: Dictionary = stage.ultimo_estado
	stage.player.global_position = Vector2(90.0, 200.0)
	stage._physics_process(0.016)
	assert_same(stage.ultimo_estado, menu, "menu: posicao nova nao republica")


func test_C2224_build_publica_player_pulos_int_zero_por_padrao_sem_mudar_o_resto() -> void:
	# (a) default: sem o ultimo argumento, 0 (int)
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)["player"] as Dictionary
	assert_eq(padrao.get("pulos"), 0, "C2224: player.pulos 0 por padrao")
	assert_eq(typeof(padrao.get("pulos")), TYPE_INT, "C2224: player.pulos e int")
	assert_true(GameState.chave_publicada("player.pulos"), "C2224: player.pulos e chave publicada")
	# (b) comum: 3 publica 3, e as demais chaves de player ficam iguais
	var sem: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 30.0, 70.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, true, 0, false, "")["player"] as Dictionary
	var com: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 30.0, 70.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, true, 0, false, "", 3)["player"] as Dictionary
	assert_eq(com.get("pulos"), 3, "C2224: player.pulos 3 publicado")
	var com_sem_pulos: Dictionary = com.duplicate()
	com_sem_pulos.erase("pulos")
	assert_eq(com_sem_pulos, {"alive": true, "x": 30, "y": 70, "on_floor": true, "dx": 0}, "C2224: demais chaves de player")
	assert_eq(sem.get("pulos"), 0, "C2224: sem o ultimo argumento segue 0")


func test_C5136_build_publica_player_dx_int_zero_por_padrao_sem_mudar_o_resto() -> void:
	var sem: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 30.0, 70.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, true, 0, false, "", 3)["player"] as Dictionary
	assert_eq(sem.get("dx"), 0, "C5136: player.dx 0 por padrao")
	assert_eq(typeof(sem.get("dx")), TYPE_INT, "C5136: player.dx e int")
	assert_true(GameState.chave_publicada("player.dx"), "C5136: player.dx e chave publicada")
	var com: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 30.0, 70.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, true, 0, false, "", 3, -51.4)["player"] as Dictionary
	assert_eq(com.get("dx"), -51, "C5136: -51.4 publica -51")
	assert_eq(typeof(com.get("dx")), TYPE_INT, "C5136: player.dx publicado e int")
	var com_sem_dx: Dictionary = com.duplicate()
	com_sem_dx.erase("dx")
	assert_eq(com_sem_dx, {"alive": true, "x": 30, "y": 70, "on_floor": true, "pulos": 3}, "C5136: demais chaves de player")


func test_json_stringify_parseia_de_volta_igual() -> void:
	var estado: Dictionary = GameState.build(5, 9, "lost", false)
	var texto: String = JSON.stringify(estado)
	var parseado: Variant = JSON.parse_string(texto)
	assert_true(parseado is Dictionary, "JSON valido e vira dicionario")
	var volta: Dictionary = parseado as Dictionary
	# JSON parseia numeros como float: compara como int para nao acusar 'Float/Int comparison'
	assert_eq(int(volta["score"]), 5, "score volta igual")
	assert_eq(int(volta["best"]), 9, "best volta igual")
	assert_eq(volta["state"], "lost", "state volta igual")
	assert_true(volta["player"] is Dictionary, "player continua aninhado")
	assert_eq((volta["player"] as Dictionary)["alive"], false, "player.alive volta igual")


func test_deve_publicar_so_em_web_debug() -> void:
	assert_true(GameState.deve_publicar(true, true), "web + debug publica")
	assert_false(GameState.deve_publicar(true, false), "web release nao publica")
	assert_false(GameState.deve_publicar(false, true), "desktop debug nao publica")
	assert_false(GameState.deve_publicar(false, false), "desktop release nao publica")


func test_publish_no_headless_e_no_op() -> void:
	# O ambiente do GUT (headless) nao e web: a trava deve barrar, e publish nao chama JavaScriptBridge nem lanca
	assert_false(GameState.deve_publicar(OS.has_feature("web"), OS.is_debug_build()), "headless nao publica")
	GameState.publish(GameState.build(1, 2, "playing", true))


func test_C695_build_publica_relogio_restante_zero_por_padrao_e_chave_publicada() -> void:
	# (a) default: sem o argumento, relogio.restante 0 (int); chamadas antigas seguem com o campo zerado
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	assert_eq((padrao["relogio"] as Dictionary)["restante"], 0, "C695: relogio.restante 0 por padrao")
	assert_eq(typeof((padrao["relogio"] as Dictionary)["restante"]), TYPE_INT, "C695: relogio.restante e int")
	# (b) comum: valor passado (ultimo parametro) aparece no campo
	var tempo: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2, false, 0.0, 0.0, 0.0, "", 0.0, 0, "tempo", 42)
	assert_eq((tempo["relogio"] as Dictionary)["restante"], 42, "C695: relogio.restante 42 publicado")
	# (c) degenerado: o campo novo nao altera os antigos
	assert_eq(tempo["modo"], "tempo", "C695: modo segue")
	assert_eq(tempo["score"], 7, "C695: score segue")
	var chaves: Array = load("res://test/test_smoke_roteiros.gd").get_script_constant_map()["CHAVES_PUBLICADAS"]
	assert_true(chaves.has("relogio.restante"), "C695: relogio.restante esta em CHAVES_PUBLICADAS")


func test_C802_build_publica_alvo_padrao_e_valores_informados_inteiros() -> void:
	# (a) default: sem o grupo, alvo fica alinhado false e dx 0 (int)
	var padrao: Dictionary = GameState.build(0, 0, "menu", true)
	var alvo_padrao: Dictionary = padrao["alvo"] as Dictionary
	assert_eq(alvo_padrao["alinhado"], false, "C802: alvo.alinhado padrao false")
	assert_eq(alvo_padrao["dx"], 0, "C802: alvo.dx padrao 0")
	assert_eq(typeof(alvo_padrao["dx"]), TYPE_INT, "C802: alvo.dx padrao e int")
	# (b) comum: valores informados (ultimo grupo de parametros) vao ao campo exatos
	var mirando: Dictionary = GameState.build(7, 12, "playing", true, 100, 100, false, 2, false, 0.0, 0.0, 0.0, "", 0.0, 0, "classico", 0, true, -37)
	var alvo: Dictionary = mirando["alvo"] as Dictionary
	assert_eq(alvo["alinhado"], true, "C802: alvo.alinhado true publicado")
	assert_eq(alvo["dx"], -37, "C802: alvo.dx -37 publicado exato")
	assert_eq(typeof(alvo["dx"]), TYPE_INT, "C802: alvo.dx publicado e int")
	# (c) degenerado: round-trip JSON preserva bool e o inteiro
	var volta: Dictionary = JSON.parse_string(JSON.stringify(mirando)) as Dictionary
	assert_eq((volta["alvo"] as Dictionary)["alinhado"], true, "C802: round-trip preserva alinhado")
	assert_eq(int((volta["alvo"] as Dictionary)["dx"]), -37, "C802: round-trip preserva dx -37")


func _valor_por_caminho(estado: Dictionary, chave: String) -> Variant:
	var atual: Variant = estado
	for parte in chave.split("."):
		if typeof(atual) != TYPE_DICTIONARY or not (atual as Dictionary).has(parte):
			return null
		atual = (atual as Dictionary)[parte]
	return atual


func test_C1054_chaves_publicadas_incluem_musica_e_build_publica_cada_uma() -> void:
	assert_true(GameState.chave_publicada("musica.estagio"), "C1054: musica.estagio e chave publicada")
	assert_true(GameState.chave_publicada("musica.atenuado"), "C1054: musica.atenuado e chave publicada")
	var estado: Dictionary = GameState.build(0, 0, "menu", true)
	for chave in GameState.CHAVES_PUBLICADAS:
		assert_ne(_valor_por_caminho(estado, chave), null, "C1054: build publica a chave %s" % chave)
	# padroes: estagio 0 (int) e sem atenuacao
	var musica: Dictionary = estado["musica"] as Dictionary
	assert_eq(musica["estagio"], 0, "C1054: musica.estagio padrao 0")
	assert_eq(typeof(musica["estagio"]), TYPE_INT, "C1054: musica.estagio e int")
	assert_eq(musica["atenuado"], false, "C1054: musica.atenuado padrao false")


func _folhas(no: Dictionary, prefixo: String, saida: Array[String]) -> void:
	for chave in no.keys():
		var caminho: String = prefixo + str(chave)
		if typeof(no[chave]) == TYPE_DICTIONARY:
			_folhas(no[chave] as Dictionary, caminho + ".", saida)
		else:
			saida.append(caminho)


func test_chaves_publicadas_sao_exatamente_as_folhas_do_build_e_validador_recusa_inventada() -> void:
	var folhas: Array[String] = []
	_folhas(GameState.build(0, 0, "menu", true), "", folhas)
	for caminho in folhas:
		assert_true(GameState.CHAVES_PUBLICADAS.has(caminho), "o build publica %s e CHAVES_PUBLICADAS nao lista" % caminho)
	for chave in GameState.CHAVES_PUBLICADAS:
		assert_true(folhas.has(chave), "CHAVES_PUBLICADAS lista %s e o build nao publica" % chave)
	assert_eq(folhas.size(), GameState.CHAVES_PUBLICADAS.size(), "mesmas chaves nos dois lados, sem duplicata")
	assert_true(GameState.chave_publicada("tutorial"), "tutorial e chave publicada")
	assert_false(GameState.chave_publicada("inventada.xyz"), "o validador estrito recusa chave inventada")
	assert_false(GameState.chave_publicada("volume"), "no intermediario nao e chave de expect")


func test_C1055_build_publica_musica_com_os_valores_informados() -> void:
	var estado: Dictionary = GameState.build(1, 2, "playing", true, 100, 100, false, 0, false, 0.0, 0.0, 0.0, "", 0.0, 0, "classico", 0, false, 0, false, 2, true)
	assert_eq(_valor_por_caminho(estado, "musica.estagio"), 2, "C1055: build publica musica.estagio 2")
	assert_eq(_valor_por_caminho(estado, "musica.atenuado"), true, "C1055: build publica musica.atenuado true")


func test_C1055_stage_publica_musica_igual_ao_music_manager() -> void:
	var stage: Node = _nova_stage()
	MusicManager.definir_estagio(2)
	MusicManager.definir_pausado(true)
	stage._republicar_estado()
	var publicado: Dictionary = stage.ultimo_estado["musica"] as Dictionary
	assert_eq(publicado["estagio"], MusicManager.estagio_atual(), "C1055: ponte musica.estagio igual ao MusicManager")
	assert_eq(publicado["estagio"], 2, "C1055: musica.estagio 2 publicado pela Stage")
	assert_eq(publicado["atenuado"], MusicManager.esta_atenuado(), "C1055: ponte musica.atenuado igual ao MusicManager")
	assert_eq(publicado["atenuado"], true, "C1055: musica.atenuado true publicado pela Stage")
	MusicManager.definir_estagio(0)
	MusicManager.definir_pausado(false)
	stage._republicar_estado()
	var solto: Dictionary = stage.ultimo_estado["musica"] as Dictionary
	assert_eq(solto["estagio"], 0, "C1055: musica.estagio volta a 0")
	assert_eq(solto["atenuado"], false, "C1055: musica.atenuado volta a false")


func test_C803_campos_anteriores_iguais_com_e_sem_alvo_e_publicacao_inalterada() -> void:
	var sem_alvo: Dictionary = GameState.build(7, 12, "playing", true, 40, 50, true, 2, true, 30.0, 70.0, 0.5, "teste", 1.2, 1, "tempo", 42)
	var com_alvo: Dictionary = GameState.build(7, 12, "playing", true, 40, 50, true, 2, true, 30.0, 70.0, 0.5, "teste", 1.2, 1, "tempo", 42, true, 9)
	var antigos_sem: Dictionary = sem_alvo.duplicate()
	var antigos_com: Dictionary = com_alvo.duplicate()
	antigos_sem.erase("alvo")
	antigos_com.erase("alvo")
	assert_eq(antigos_com, antigos_sem, "C803: os campos anteriores ficam identicos com e sem alvo")
	assert_eq(sem_alvo["alvo"], {"alinhado": false, "dx": 0}, "C803: sem o grupo o alvo e o padrao")
	# release e headless seguem sem ponte: a trava nao depende do campo novo
	assert_false(GameState.deve_publicar(false, false), "C803: release nao publica com alvo")
	assert_false(GameState.deve_publicar(OS.has_feature("web"), OS.is_debug_build()), "C803: headless nao publica com alvo")
	GameState.publish(com_alvo)
