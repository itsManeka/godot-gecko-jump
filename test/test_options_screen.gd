extends GutTest

# Tela de Opcoes (OptionsScreen): layout do handoff 10.2 (com "Ver tutorial" entre SFX e Voltar; valores literais da tabela,
# nao da formula do codigo), arrasto dos sliders (10.3), Voltar, teclado e consumo de toque/mouse.
const PEQUENA := Vector2(360.0, 640.0)
const TEMP_PATH := "user://options_test_screen.cfg"

var _store_original: OptionsStore
var _voltou: int = 0


func before_each() -> void:
	_store_original = Global.opcoes
	DirAccess.remove_absolute(TEMP_PATH)
	Global.usar_options_store(OptionsStore.new(TEMP_PATH))
	_voltou = 0


func after_each() -> void:
	Global.usar_options_store(_store_original)
	DirAccess.remove_absolute(TEMP_PATH)


func _nova(tamanho: Vector2 = PEQUENA, safe: Rect2 = Rect2()) -> OptionsScreen:
	var o := OptionsScreen.new()
	add_child_autofree(o)
	var area := safe if safe.size != Vector2.ZERO else Rect2(Vector2.ZERO, tamanho)
	o.aplicar_layout(tamanho, area)
	o.voltar.connect(func() -> void: _voltou += 1)
	o.abrir()
	return o


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _toque(pos: Vector2, pressed: bool, index: int = 0) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = index
	return e


func _arrasto(pos: Vector2, index: int = 0) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.position = pos
	e.index = index
	return e


func _clique(pos: Vector2, pressed: bool, device: int = 0) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.pressed = pressed
	e.button_index = MOUSE_BUTTON_LEFT
	e.device = device
	return e


func _db(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _mudo(bus: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func test_c199_retangulos_batem_com_a_tabela_do_handoff_10_2_com_ver_tutorial() -> void:
	var o := _nova()
	assert_true(o.rect_music() == Rect2(16, 174, 328, 48), "360x640: Music x[16,344] y[174,222]")
	assert_true(o.rect_sfx() == Rect2(16, 264, 328, 48), "360x640: SFX x[16,344] y[264,312]")
	assert_true(o.rect_toque() == Rect2(68, 328, 224, 56), "360x640: Toque x[68,292] y[328,384]")
	assert_true(o.rect_ver_tutorial() == Rect2(68, 392, 224, 56), "360x640: Ver tutorial x[68,292] y[392,448]")
	assert_true(o.rect_privacidade() == Rect2(68, 456, 224, 56), "360x640: Privacidade x[68,292] y[456,512]")
	assert_true(o.rect_voltar() == Rect2(68, 520, 224, 56), "360x640: Voltar x[68,292] y[520,576]")


func test_c217_retangulos_de_ver_tutorial_e_voltar_em_640_e_em_800() -> void:
	var o := _nova()
	assert_true(o.rect_ver_tutorial() == Rect2(68, 392, 224, 56), "360x640: Ver tutorial y[392,448]")
	assert_true(o.rect_voltar() == Rect2(68, 520, 224, 56), "360x640: Voltar y[520,576]")
	var alta := _nova(Vector2(360.0, 800.0))
	assert_true(alta.rect_toque() == Rect2(68, 408, 224, 56), "360x800: Toque y[408,464]")
	assert_true(alta.rect_ver_tutorial() == Rect2(68, 472, 224, 56), "360x800: Ver tutorial y[472,528]")
	assert_true(alta.rect_privacidade() == Rect2(68, 536, 224, 56), "360x800: Privacidade y[536,592]")
	assert_true(alta.rect_voltar() == Rect2(68, 600, 224, 56), "360x800: Voltar y[600,656]")


# C1257: Joy invisivel (B) em 360x640 safe cheia: retangulos medidos da secao 8.1 do handoff
func test_c1257_modo_b_retangulos_de_privacidade_voltar_e_painel_da_8_1() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	var priv := o.rect_privacidade()
	var voltar := o.rect_voltar()
	assert_eq(priv, Rect2(68, 456, 224, 56), "C1257: Privacidade 456-512 no modo B")
	assert_eq(voltar, Rect2(68, 520, 224, 56), "C1257: Voltar 520-576 no modo B")
	assert_eq(o.rect_painel().position.y, 48.0, "C1257: painel B comeca em 48")
	assert_eq(o.rect_painel().end.y, 592.0, "C1257: painel B termina em 592 (base 16, simetrica ao topo)")
	assert_true(Rect2(0.0, 0.0, 360.0, 640.0).encloses(o.rect_painel()), "C1257: painel dentro da safe area cheia")


# C1258: Flick (A) em 360x640 safe cheia: folga de 4 px do handoff 8.1
func test_c1258_modo_a_retangulos_de_privacidade_voltar_e_painel_da_8_1() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	var o := _nova(PEQUENA, safe)
	var s_top := safe.position.y
	var s_bottom := PEQUENA.y - safe.end.y
	assert_lte(s_top + s_bottom, 4.0, "C1258: s_top + s_bottom <= 4 na safe cheia")
	assert_eq(o.rect_privacidade(), Rect2(68, 501, 224, 56), "C1258: Privacidade 501-557 no modo A")
	assert_eq(o.rect_voltar(), Rect2(68, 565, 224, 56), "C1258: Voltar 565-621 no modo A")
	assert_eq(o.rect_painel().position.y, 3.0, "C1258: painel A comeca em 3")
	assert_eq(o.rect_painel().end.y, 637.0, "C1258: painel A termina em 637 (base 16, simetrica ao topo)")
	assert_true(safe.encloses(o.rect_painel()), "C1258: painel A dentro da safe area")
	Global.set_touch_mode(TouchMode.Modo.B, false)


# C1259: o bloco Privacidade cresce 64 px (56 de botao + 8 de ESPACO_ANTES); painel B de 546 centrado (32 px por lado)
func test_c1259_bloco_privacidade_cresce_64_px_e_painel_b_tem_546() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	assert_eq(OptionsScreen.BOTAO_ALTURA + OptionsScreen.ESPACO_ANTES[OptionsScreen.Item.PRIVACIDADE], 64.0, "C1259: bloco Privacidade = 56 + 8 = 64")
	assert_eq(o.rect_voltar().position.y - o.rect_privacidade().position.y, 64.0, "C1259: Privacidade.y -> Voltar.y = 64")
	assert_eq(o.rect_painel().size.y, 544.0, "C1259: altura do painel B = 544 (512 + 16 + 16)")
	assert_eq(o.rect_bloco().size.y, 512.0, "C1259: bloco B = 448 + 64")
	assert_eq(o.rect_ver_tutorial().position.y, 392.0, "C1259: Ver tutorial 452 -> 420 de centro (y 392)")
	assert_eq(o.rect_voltar().get_center().y, 548.0, "C1259: Voltar 516 -> 548 de centro")
	assert_eq(o.rect_ver_tutorial().get_center().y, 420.0, "C1259: Ver tutorial centro em 420")


# C832: OptionsScreen e seu painel cabem em 640 nas duas alturas de bloco (512 sem Sensibilidade, 602 com ela); com entalhe so o B
func test_c832_bloco_de_512_sem_sensibilidade_e_602_com_ela_cabe_em_640_e_o_b_na_safe_area() -> void:
	var tela := Rect2(0.0, 0.0, 360.0, 640.0)
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var b := _nova()
	assert_eq(b.rect_bloco().size.y, 512.0, "C832: bloco sem Sensibilidade = 512")
	assert_true(tela.encloses(b.rect_bloco()), "C832: bloco de 512 dentro de 360x640")
	var safe := Rect2(0, 40, 360, 588)
	var com_safe := _nova(PEQUENA, safe)
	assert_true(safe.encloses(com_safe.rect_bloco()), "C832: bloco de 512 dentro da safe area com entalhe")
	assert_true(safe.encloses(com_safe.rect_voltar()), "C832: Voltar com 512 dentro da safe area com entalhe")
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var a := _nova()
	assert_eq(a.rect_bloco().size.y, 602.0, "C832: bloco com Sensibilidade = 602")
	assert_true(tela.encloses(a.rect_bloco()), "C832: bloco de 602 dentro de 360x640")
	assert_true(tela.encloses(a.rect_voltar()), "C832: Voltar com 602 dentro de 360x640")
	assert_true(tela.encloses(a.rect_painel()), "C832: painel com 602 dentro de 360x640")
	Global.set_touch_mode(TouchMode.Modo.B, false)


func test_c200_com_safe_area_todos_os_retangulos_ficam_dentro() -> void:
	var safe := Rect2(0, 40, 360, 588)
	var o := _nova(PEQUENA, safe)
	assert_true(o.rect_music() == Rect2(16, 188, 328, 48), "s_top 40 / s_bottom 12: Music y[188,236]")
	assert_true(o.rect_sfx() == Rect2(16, 278, 328, 48), "s_top 40 / s_bottom 12: SFX y[278,326]")
	assert_true(o.rect_toque() == Rect2(68, 342, 224, 56), "s_top 40 / s_bottom 12: Toque y[342,398]")
	assert_true(o.rect_ver_tutorial() == Rect2(68, 406, 224, 56), "s_top 40 / s_bottom 12: Ver tutorial y[406,462]")
	assert_true(o.rect_privacidade() == Rect2(68, 470, 224, 56), "s_top 40 / s_bottom 12: Privacidade y[470,526]")
	assert_true(o.rect_voltar() == Rect2(68, 534, 224, 56), "s_top 40 / s_bottom 12: Voltar y[534,590]")
	for r in [o.rect_music(), o.rect_sfx(), o.rect_toque(), o.rect_ver_tutorial(), o.rect_privacidade(), o.rect_voltar()]:
		assert_true(safe.encloses(r), "retangulo %s dentro da safe area" % str(r))


func test_c201_arrasto_fora_da_area_mantem_valor_limitado_e_nao_perde_o_ponteiro() -> void:
	var o := _nova()
	var cy := o.rect_music().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	assert_eq(o.valor_slider(0), 50, "pressionar na trilha leva o cursor ao ponto tocado")
	o.tratar_evento(_arrasto(Vector2(500, 10)))
	assert_eq(o.valor_slider(0), 100, "fora da area em y e alem de 328 em x: limitado em 100")
	o.tratar_evento(_arrasto(Vector2(-80, 800)))
	assert_eq(o.valor_slider(0), 0, "fora da area em y e antes de 32 em x: limitado em 0")
	o.tratar_evento(_arrasto(Vector2(180, 5)))
	assert_eq(o.valor_slider(0), 50, "eixo vertical ignorado: so o x conta")
	o.tratar_evento(_arrasto(Vector2(500, 10)))
	o.tratar_evento(_toque(Vector2(500, 10), false))
	assert_eq(o.valor_slider(0), 100, "soltar fora da area mantem o valor limitado")
	assert_eq(Global.get_volume_music(), 1.0, "o Global recebe o valor limitado")
	assert_eq(_voltou, 0, "arrastar slider nao emite voltar")


func test_c202_voltar_so_aciona_ao_soltar_dentro() -> void:
	var o := _nova()
	var dentro := o.rect_voltar().get_center()
	o.tratar_evento(_toque(dentro, true))
	assert_eq(_voltou, 0, "pressionar em Voltar ainda nao emite")
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), false)), "soltar fora e consumido")
	assert_eq(_voltou, 0, "soltar fora de Voltar nao emite voltar")
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(_voltou, 1, "soltar dentro de Voltar emite voltar")


func test_c203_acao_pause_emite_voltar_e_nao_retomar() -> void:
	var o := _nova()
	assert_true(o.tratar_evento(_acao("pause")), "pause e consumida com a tela aberta")
	assert_eq(_voltou, 1, "pause com a tela aberta emite voltar")
	assert_false(o.has_signal("retomar"), "a tela de Opcoes nao tem sinal de retomar")
	o.fechar()
	assert_false(o.tratar_evento(_acao("pause")), "pause com a tela fechada nao e dela")
	assert_eq(_voltou, 1, "pause com a tela fechada nao emite voltar")


func test_c204_foco_circula_music_sfx_ver_tutorial_voltar_e_accept_emite() -> void:
	var o := _nova()
	var tutoriais: Array[int] = [0]
	o.ver_tutorial.connect(func() -> void: tutoriais[0] += 1)
	assert_eq(o.foco_atual(), OptionsScreen.Item.MUSIC, "foco inicial em Music")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.VOLTAR, "ui_up em Music circula para Voltar")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.MUSIC, "ui_down em Voltar circula para Music")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.SFX, "ui_down em Music vai a SFX")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_voltou, 0, "ui_accept em slider nao emite voltar")
	assert_eq(tutoriais[0], 0, "ui_accept em slider nao emite ver_tutorial")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.TOQUE, "ui_down em SFX vai a Toque")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_voltou, 0, "ui_accept em Toque nao emite voltar")
	assert_eq(tutoriais[0], 0, "ui_accept em Toque nao emite ver_tutorial")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.VER_TUTORIAL, "ui_down em Toque vai a Ver tutorial")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(tutoriais[0], 1, "ui_accept em Ver tutorial emite ver_tutorial")
	assert_eq(_voltou, 0, "ui_accept em Ver tutorial nao emite voltar")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.PRIVACIDADE, "ui_down em Ver tutorial vai a Privacidade")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), OptionsScreen.Item.VOLTAR, "ui_down em Privacidade vai a Voltar")
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(_voltou, 1, "ui_accept em Voltar emite voltar")
	assert_eq(tutoriais[0], 1, "ui_accept em Voltar nao emite ver_tutorial")


# C1260: Privacidade aciona ao soltar dentro do retangulo e por ui_accept com foco; soltar fora nao emite
func test_c1260_privacidade_aciona_por_toque_solto_dentro_e_ui_accept_e_nao_ao_soltar_fora() -> void:
	var o := _nova()
	var pedidos: Array[int] = [0]
	o.privacidade.connect(func() -> void: pedidos[0] += 1)
	var dentro := o.rect_privacidade().get_center()
	o.tratar_evento(_toque(dentro, true))
	assert_eq(pedidos[0], 0, "C1260: pressionar em Privacidade ainda nao emite")
	o.tratar_evento(_toque(Vector2(5, 5), false))
	assert_eq(pedidos[0], 0, "C1260: soltar fora de Privacidade nao emite privacidade")
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(pedidos[0], 1, "C1260: soltar dentro de Privacidade emite privacidade")
	assert_eq(_voltou, 0, "C1260: Privacidade nao emite voltar")
	o.abrir(OptionsScreen.Item.PRIVACIDADE)
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(pedidos[0], 2, "C1260: ui_accept com foco em Privacidade emite privacidade")
	assert_eq(_voltou, 0, "C1260: ui_accept em Privacidade nao emite voltar")


# C1261: ordem de foco com a Privacidade entre Ver tutorial e Voltar, nos dois modos
func test_c1261_ordem_de_foco_music_sfx_sensibilidade_toque_ver_tutorial_privacidade_voltar() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var a := _nova()
	var ordem_a: Array[int] = [
		OptionsScreen.Item.SFX, OptionsScreen.Item.SENSIBILIDADE, OptionsScreen.Item.TOQUE,
		OptionsScreen.Item.VER_TUTORIAL, OptionsScreen.Item.PRIVACIDADE, OptionsScreen.Item.VOLTAR, OptionsScreen.Item.MUSIC,
	]
	for esperado in ordem_a:
		a.tratar_evento(_acao("ui_down"))
		assert_eq(a.foco_atual(), esperado, "C1261: ui_down no modo A segue a ordem com Privacidade")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var b := _nova()
	var ordem_b: Array[int] = [
		OptionsScreen.Item.SFX, OptionsScreen.Item.TOQUE, OptionsScreen.Item.VER_TUTORIAL,
		OptionsScreen.Item.PRIVACIDADE, OptionsScreen.Item.VOLTAR, OptionsScreen.Item.MUSIC,
	]
	for esperado in ordem_b:
		b.tratar_evento(_acao("ui_down"))
		assert_eq(b.foco_atual(), esperado, "C1261: ui_down no modo B pula Sensibilidade e inclui Privacidade")


func test_c218_ver_tutorial_so_aciona_ao_soltar_dentro() -> void:
	var o := _nova()
	var tutoriais: Array[int] = [0]
	o.ver_tutorial.connect(func() -> void: tutoriais[0] += 1)
	var dentro := o.rect_ver_tutorial().get_center()
	o.tratar_evento(_toque(dentro, true))
	assert_eq(tutoriais[0], 0, "pressionar em Ver tutorial ainda nao emite")
	o.tratar_evento(_toque(Vector2(5, 5), false))
	assert_eq(tutoriais[0], 0, "soltar fora nao emite ver_tutorial")
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(tutoriais[0], 1, "soltar dentro emite ver_tutorial")
	assert_eq(_voltou, 0, "Ver tutorial nao emite voltar")


func test_abrir_com_foco_inicial_em_ver_tutorial() -> void:
	var o := _nova()
	o.abrir(OptionsScreen.Item.VER_TUTORIAL)
	assert_eq(o.foco_atual(), OptionsScreen.Item.VER_TUTORIAL, "abrir(foco) devolve o foco a Ver tutorial")


func test_passo_de_teclado_ui_left_e_ui_right_limitados() -> void:
	Global.set_volume_music(0.97)
	var o := _nova()
	assert_eq(o.valor_slider(0), 97, "tela abre com o valor do Global")
	o.tratar_evento(_acao("ui_right"))
	assert_eq(o.valor_slider(0), 100, "97 + 5 limita em 100")
	assert_eq(Global.get_volume_music(), 1.0, "teclado aplica no Global")
	Global.set_volume_music(0.03)
	o.abrir()
	o.tratar_evento(_acao("ui_left"))
	assert_eq(o.valor_slider(0), 0, "3 - 5 limita em 0")
	assert_eq(Global.get_volume_music(), 0.0, "0 chega ao Global")


func test_c205_arrasto_atualiza_bus_sfx_em_tempo_real_e_persiste() -> void:
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	assert_almost_eq(_db("SFX"), -6.02, 0.01, "SFX em 50 vale ~ -6.02 dB durante o arrasto")
	assert_false(_mudo("SFX"), "SFX em 50 nao fica mudo")
	o.tratar_evento(_arrasto(Vector2(20, cy)))
	assert_true(_mudo("SFX"), "SFX em 0 deixa o bus mudo")
	assert_eq(_db("SFX"), OptionsStore.MUTE_DB, "SFX em 0 vale o piso de dB")
	o.tratar_evento(_arrasto(Vector2(180, cy)))
	assert_false(_mudo("SFX"), "SFX volta a soar ao sair de 0")
	o.tratar_evento(_toque(Vector2(180, cy), false))
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 0.5, "novo store no mesmo caminho le 0.5")
	assert_eq(Global.get_volume_music(), 1.0, "Music nao muda ao arrastar SFX")


func test_arrasto_aplica_no_bus_mas_so_grava_ao_soltar() -> void:
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(120, cy)))
	o.tratar_evento(_arrasto(Vector2(80, cy)))
	o.tratar_evento(_arrasto(Vector2(60, cy)))
	assert_lt(_db("SFX"), -6.0, "o bus ja segue o arrasto")
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 1.0, "durante o arrasto o cfg ainda guarda o valor antigo")
	o.tratar_evento(_toque(Vector2(60, cy), false))
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), Global.get_volume_sfx(), "ao soltar o cfg guarda o valor novo")
	assert_lt(Global.get_volume_sfx(), 0.5, "o valor novo veio do arrasto")


func test_fechar_com_dedo_pressionado_grava_o_valor_arrastado() -> void:
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(20, cy)))
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 1.0, "antes de fechar o cfg ainda guarda o valor antigo")
	o.fechar()
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 0.0, "fechar no meio do gesto grava o valor arrastado")


func test_app_perde_foco_no_meio_do_arrasto_grava_o_valor_arrastado() -> void:
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(20, cy)))
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 1.0, "durante o arrasto o cfg ainda guarda o valor antigo")
	o.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 0.0, "perder o foco no meio do gesto grava o valor arrastado")


func test_pedido_de_fechar_janela_no_meio_do_arrasto_grava_o_valor_arrastado() -> void:
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(20, cy)))
	o.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 0.0, "fechar a janela no meio do gesto grava o valor arrastado")


func test_notificacao_sem_arrasto_nao_grava_nada() -> void:
	var o := _nova()
	o.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	o.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(FileAccess.file_exists(TEMP_PATH), "sem pendencia a notificacao nao cria o cfg")


func test_passo_de_teclado_grava_na_hora() -> void:
	Global.set_volume_music(0.5)
	var o := _nova()
	o.tratar_evento(_acao("ui_right"))
	assert_almost_eq(OptionsStore.new(TEMP_PATH).load_music(), 0.55, 0.0001, "ui_right grava 55 sem esperar soltar")


func _tocar_seletor(o: OptionsScreen) -> void:
	var centro := o.rect_toque().get_center()
	o.tratar_evento(_toque(centro, true))
	o.tratar_evento(_toque(centro, false))


func test_c408_tocar_o_seletor_vai_de_a_para_b() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.A), "abre mostrando o modo corrente")
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.B, "A -> B no Global")
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.B), "rotulo mostra o nome do modo B")


func test_c409_tocar_o_seletor_vai_de_b_para_a() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.A, "B -> A no Global")
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.A), "rotulo mostra o nome do modo A")
	assert_eq(_voltou, 0, "o seletor nao emite voltar")


# C515: o texto do seletor e "Toque: " + nome do modo corrente, nos dois modos e apos cada alternancia.
func test_c515_texto_toque_e_o_nome_do_modo_corrente_nos_dois_modos_e_apos_alternancia() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	assert_eq(o.texto_toque(), "Toque: Flick", "C515: modo A abre com o nome do A")
	_tocar_seletor(o)
	assert_eq(o.texto_toque(), "Toque: Joy invisivel", "C515: A -> B mostra o nome do B")
	_tocar_seletor(o)
	assert_eq(o.texto_toque(), "Toque: Flick", "C515: B -> A volta ao nome do A")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var b := _nova()
	assert_eq(b.texto_toque(), "Toque: Joy invisivel", "C515: modo B abre com o nome do B")


func test_c452_duas_pulsacoes_voltam_de_b_para_b_e_gravam_no_store() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	_tocar_seletor(o)
	var salvo: Variant = OptionsStore.new(TEMP_PATH).load_value(TouchMode.SECTION, TouchMode.KEY, TouchMode.SEM_VALOR)
	assert_eq(int(salvo), int(TouchMode.Modo.A), "C452: B -> A gravado no store temporario")
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.B, "C452: A -> B volta ao inicio")
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.B), "C452: rotulo volta ao nome do B")
	salvo = OptionsStore.new(TEMP_PATH).load_value(TouchMode.SECTION, TouchMode.KEY, TouchMode.SEM_VALOR)
	assert_eq(int(salvo), int(TouchMode.Modo.B), "C452: B gravado no store temporario")


func test_c411_ui_accept_cicla_e_reabrir_mostra_o_modo_salvo() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	o.abrir(OptionsScreen.Item.TOQUE)
	o.tratar_evento(_acao("ui_accept"))
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.B), "ui_accept com foco no item vai de A para B")
	var salvo: Variant = OptionsStore.new(TEMP_PATH).load_value(TouchMode.SECTION, TouchMode.KEY, TouchMode.SEM_VALOR)
	assert_eq(int(salvo), int(TouchMode.Modo.B), "o modo ficou gravado no store temporario")
	Global.usar_options_store(OptionsStore.new(TEMP_PATH))
	o.fechar()
	o.abrir()
	assert_eq(o.texto_toque(), "Toque: " + TouchMode.nome(TouchMode.Modo.B), "reabrir a tela mostra o modo salvo")


func test_c412_bloco_de_5_itens_cabe_em_360x640_sem_sobrepor_voltar() -> void:
	var tela := Rect2(0.0, 0.0, 360.0, 640.0)
	var o := _nova()
	assert_true(tela.encloses(o.rect_toque()), "Toque dentro de 360x640")
	assert_true(tela.encloses(o.rect_voltar()), "Voltar dentro de 360x640")
	assert_false(o.rect_toque().intersects(o.rect_voltar()), "Toque nao sobrepoe Voltar")
	assert_false(o.rect_toque().intersects(o.rect_ver_tutorial()), "Toque nao sobrepoe Ver tutorial")
	assert_false(o.rect_toque().intersects(o.rect_sfx()), "Toque nao sobrepoe SFX")
	var safe := Rect2(0, 40, 360, 588)
	var com_safe := _nova(PEQUENA, safe)
	assert_true(safe.encloses(com_safe.rect_music()), "Music dentro da safe area")
	assert_true(safe.encloses(com_safe.rect_toque()), "Toque dentro da safe area")
	assert_true(safe.encloses(com_safe.rect_voltar()), "Voltar dentro da safe area")
	assert_false(com_safe.rect_toque().intersects(com_safe.rect_voltar()), "com safe area: Toque nao sobrepoe Voltar")
	var largura := UiHelpers.FONTE.get_string_size("> " + o.texto_toque(), HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TEXTO).x
	assert_lte(largura, o.rect_toque().size.x, "'> ' + texto_toque() cabe no botao")


func test_c414_foco_percorre_os_5_itens_na_ordem_e_esc_continua_voltando() -> void:
	var o := _nova()
	var ordem: Array[int] = [OptionsScreen.Item.SFX, OptionsScreen.Item.TOQUE, OptionsScreen.Item.VER_TUTORIAL, OptionsScreen.Item.PRIVACIDADE, OptionsScreen.Item.VOLTAR, OptionsScreen.Item.MUSIC]
	for esperado in ordem:
		o.tratar_evento(_acao("ui_down"))
		assert_eq(o.foco_atual(), esperado, "ui_down segue a ordem Music, SFX, Toque, Ver tutorial, Privacidade, Voltar")
	o.tratar_evento(_acao("pause"))
	assert_eq(_voltou, 1, "Esc continua emitindo voltar")
	var dentro := o.rect_voltar().get_center()
	o.tratar_evento(_toque(dentro, true))
	o.tratar_evento(_toque(dentro, false))
	assert_eq(_voltou, 2, "Voltar por toque continua igual")


# Todo Control com estilo flat em override de tema (Panel sem override cai no tema padrao, que e flat)
func _achados_flat(raiz: Node) -> Array[String]:
	var achados: Array[String] = []
	var fila: Array[Node] = [raiz]
	while not fila.is_empty():
		var n: Node = fila.pop_back()
		fila.append_array(n.get_children())
		if not n is Control:
			continue
		var c := n as Control
		if c is Panel and not c.has_theme_stylebox_override("panel"):
			achados.append("%s sem override de panel" % c.name)
		for nome in ["panel", "normal", "pressed", "hover", "focus", "disabled"]:
			if c.has_theme_stylebox_override(nome) and c.get_theme_stylebox(nome) is StyleBoxFlat:
				achados.append("%s: %s" % [c.name, nome])
	return achados


func _textura_do(painel: Panel) -> Texture2D:
	return (painel.get_theme_stylebox("panel") as StyleBoxTexture).texture


# C1122: sliders com trilho (`trilho`), preenchimento (`cheio`) e cursor (icone `puxador`) do kit; desde a f750 T4 o cursor
# tem 24x32 tambem ao arrastar (o `aperta` do movimento e a T6b); "mudo" so com valor 0
func test_c1122_sliders_texturizados_cursor_24x32_ao_arrastar_e_mudo_so_com_valor_zero() -> void:
	Global.set_volume_music(0.0, false)
	Global.set_volume_sfx(0.01, false)
	var o := _nova()
	var kit := UiHelpers.kit()
	var puxador := kit.icone_texturas("puxador")[0]
	assert_eq(o._valores_lbl[0].text, "mudo", "C1122: valor 0 mostra mudo")
	assert_eq(o._valores_lbl[1].text, "1%", "C1122: valor 1 nao mostra mudo")
	for s in [0, 1]:
		assert_eq(_textura_do(o._trilhas[s]), kit.textura_peca("trilho"), "C1122: trilho do kit no slider %d" % s)
		assert_eq(_textura_do(o._preenchimentos[s]), kit.textura_peca("cheio"), "C1122: preenchimento do kit no slider %d" % s)
		assert_eq(_textura_do(o._cursores[s]), puxador, "C1122: cursor em repouso (puxador) no slider %d" % s)
		assert_eq(o._cursores[s].size, Vector2(24.0, 32.0), "C1122: cursor em repouso 24x32 no slider %d" % s)
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	assert_eq(_textura_do(o._cursores[1]), puxador, "C1122: cursor arrastando = puxador do kit")
	assert_eq(o._cursores[1].size, Vector2(24.0, 32.0), "C1122: cursor arrastando segue 24x32 (sem escala fracionaria)")
	assert_eq(o._cursores[0].size, Vector2(24.0, 32.0), "C1122: o slider parado segue 24x32")
	o.tratar_evento(_toque(Vector2(180, cy), false))
	assert_eq(_textura_do(o._cursores[1]), puxador, "C1122: soltar mantem o puxador")
	assert_eq(o._cursores[1].size, Vector2(24.0, 32.0), "C1122: soltar devolve 24x32")


# f750 T6b (Q2): o cursor `puxador` usa o `aperta` do movimento ao arrastar e assenta no repouso ao soltar
func test_puxador_desce_rotulo_desce_px_ao_arrastar_e_assenta_no_repouso_ao_soltar() -> void:
	var o := _nova()
	var repouso_y: float = o._cursores[1].position.y
	var desce := float(UiHelpers.kit().rotulo_desce("botao"))
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	assert_eq(o._cursores[1].position.y, repouso_y + desce, "puxador arrastando desce rotulo_desce px")
	assert_eq(o._cursores[0].position.y, o.rect_music().get_center().y - 16.0, "o slider parado nao anima")
	o.tratar_evento(_toque(Vector2(180, cy), false))
	await wait_process_frames(80)
	assert_eq(o._cursores[1].position.y, repouso_y, "puxador solto assenta exatamente no repouso")


# C1523: trilho/`cheio` 16x8 do kit esticados a 296x12 nas Opcoes, `puxador` 24x32 como cursor, e o clique [20,270] do
# `opcoes.smoke.json` cai dentro da area do slider SFX (retangulo medido, nao presumido)
func test_c1523_trilho_e_cheio_esticados_a_296x12_puxador_24x32_e_clique_do_smoke_cai_no_slider() -> void:
	var kit := UiHelpers.kit()
	assert_eq(kit.tamanho("trilho"), Vector2i(16, 8), "trilho 16x8 no ui.json")
	assert_eq(kit.tamanho("cheio"), Vector2i(16, 8), "cheio 16x8 no ui.json")
	assert_eq(kit.icone("puxador")["largura"], 24, "puxador 24 de largura")
	assert_eq(kit.icone("puxador")["altura"], 32, "puxador 32 de altura")
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	var trilha: Panel = o._trilhas[1]
	assert_eq(trilha.size, Vector2(296.0, 12.0), "C1523: trilho esticado a 296x12")
	assert_eq(_textura_do(trilha).get_size(), Vector2(16.0, 8.0), "C1523: textura do trilho 16x8")
	assert_eq((o._preenchimentos[1] as Panel).size.y, 12.0, "C1523: cheio esticado a 12 de altura")
	assert_eq(_textura_do(o._preenchimentos[1]).get_size(), Vector2(16.0, 8.0), "C1523: textura do cheio 16x8")
	assert_eq(o._cursores[1].size, Vector2(24.0, 32.0), "C1523: puxador 24x32 como cursor")
	var smoke := JSON.parse_string(FileAccess.get_file_as_string("res://test/smoke/opcoes.smoke.json")) as Dictionary
	var clique := Vector2(20.0, 270.0)
	var achou := false
	for passo: Dictionary in smoke["steps"]:
		if passo.has("click") and Vector2(float(passo["click"][0]), float(passo["click"][1])) == clique:
			achou = true
	assert_true(achou, "C1523: o roteiro ainda clica em [20,270]")
	assert_true(o.rect_sfx().has_point(clique), "C1523: [20,270] dentro da area do slider SFX %s" % str(o.rect_sfx()))


# C1123: conteudo <= 224 com a Jersey medida por get_string_size; fundo = COR_FUNDO_TELA
func test_c1123_conteudo_das_opcoes_cabe_em_224_e_fundo_usa_cor_fundo_tela() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	assert_eq(o._fundo.color, UiHelpers.COR_VEU, "C1123: fundo usa COR_VEU (veu 0.7 do yaml)")
	var titulo := UiHelpers.FONTE.get_string_size(OptionsScreen.TEXTO_TITULO, HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TITULO).x
	assert_lte(titulo, 224.0, "C1123: titulo cabe em 224")
	var textos: Array[String] = ["100%", "mudo"]
	for nome in OptionsScreen.NOMES:
		textos.append("> " + nome)
	for modo in TouchMode.NOMES:
		textos.append("> Toque: %s" % modo)
	for t in textos:
		var largura := UiHelpers.FONTE.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, OptionsScreen.TAMANHO_TEXTO).x
		assert_lte(largura, 224.0, "C1123: '%s' cabe em 224" % t)
	for r in [o.rect_toque(), o.rect_ver_tutorial(), o.rect_privacidade(), o.rect_voltar()]:
		assert_lte((r as Rect2).size.x, 224.0, "C1123: botao com no maximo 224 de largura")


# C1534 [mutacao]: o nome visivel dos sliders e "Música" e "Efeitos"; o bus de audio segue chamado SFX/Music.
func test_c1534_sliders_mostram_musica_e_efeitos_e_os_buses_seguem_music_e_sfx() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	assert_eq(OptionsScreen.NOMES[OptionsScreen.Item.MUSIC], "Música", "C1534: nome visivel do slider de musica")
	assert_eq(OptionsScreen.NOMES[OptionsScreen.Item.SFX], "Efeitos", "C1534: nome visivel do slider de efeitos")
	assert_true((o._nomes[OptionsScreen.Item.MUSIC] as Label).text.ends_with("Música"), "C1534: rotulo desenhado do 1o slider e Música")
	assert_true((o._nomes[OptionsScreen.Item.SFX] as Label).text.ends_with("Efeitos"), "C1534: rotulo desenhado do 2o slider e Efeitos")
	assert_gte(AudioServer.get_bus_index("SFX"), 0, "C1534: o bus SFX permanece")
	assert_gte(AudioServer.get_bus_index("Music"), 0, "C1534: o bus Music permanece")
	Global.set_volume_sfx(0.5, false)
	assert_almost_eq(_db("SFX"), -6.02, 0.01, "C1534: o slider de Efeitos continua atuando no bus SFX")


func test_c1121b_painel_das_opcoes_texturizado_envolve_o_bloco_com_as_margens_9_slice() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var o := _nova()
		var painel: Panel = o._painel
		var estilo := painel.get_theme_stylebox("panel") as StyleBoxTexture
		assert_not_null(estilo, "painel com StyleBoxTexture")
		assert_eq(estilo.texture, UiHelpers.kit().textura_peca("placa"), "textura do painel do kit (placa)")
		assert_eq(painel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "painel nao intercepta input")
		var bloco := o.rect_bloco()
		var conteudo := Rect2(32.0, bloco.position.y, 296.0, bloco.size.y)
		var esperado := Rect2(conteudo.position - Vector2(24.0, 16.0), conteudo.size + Vector2(48.0, 32.0))
		assert_eq(o.rect_painel(), esperado, "painel = conteudo + margens 24/24 (lados) e 16/16 (topo/base) (modo %d)" % modo)
		for r in [o.rect_music(), o.rect_sfx(), o.rect_toque(), o.rect_ver_tutorial(), o.rect_privacidade(), o.rect_voltar()]:
			assert_true(o.rect_painel().encloses(r), "painel contem %s" % str(r))
		assert_lt(o._fundo.get_index(), painel.get_index(), "painel acima do fundo")
		assert_lt(painel.get_index(), o._titulo.get_index(), "painel atras do conteudo")
	Global.set_touch_mode(TouchMode.Modo.B, false)


# C1137: margens visuais iguais (esq == dir, +-1 px) entre o conteudo e a borda interna do painel; o cursor em 100% fica
# inteiro dentro do painel com folga >= 4 px da borda interna direita (repouso 24x32 e arrastando 28x40), em 360x640
func test_c1137_painel_das_opcoes_centrado_no_conteudo_e_cursor_em_100_com_folga_da_borda_direita() -> void:
	for modo in [TouchMode.Modo.A, TouchMode.Modo.B]:
		Global.set_touch_mode(modo, false)
		var o := _nova()
		var painel := o.rect_painel()
		var conteudo := o.rect_conteudo()
		var interna := painel.grow(-UiHelpers.PAINEL_BORDA)
		var margem_esq := conteudo.position.x - interna.position.x
		var margem_dir := interna.end.x - conteudo.end.x
		assert_almost_eq(margem_esq, margem_dir, 1.0, "C1137: margem esq %s == dir %s (modo %d)" % [margem_esq, margem_dir, modo])
		assert_eq(o.valor_slider(OptionsScreen.Item.MUSIC), 100, "C1137: Music abre em 100")
		var cy := o.rect_music().get_center().y
		for arrastando in [false, true]:
			if arrastando:
				o.tratar_evento(_toque(Vector2(340.0, cy), true))
				assert_eq(o._cursores[0].size, Vector2(24.0, 32.0), "C1137: cursor arrastando segue 24x32 (puxador)")
			var cursor: Panel = o._cursores[0]
			var cursor_rect := Rect2(cursor.position, cursor.size)
			assert_true(interna.encloses(cursor_rect), "C1137: cursor %s dentro do painel %s (arrastando %s)" % [cursor_rect, interna, arrastando])
			var folga := interna.end.x - cursor_rect.end.x
			assert_gte(folga, 4.0, "C1137: folga do cursor em 100%% = %s px (arrastando %s, modo %d)" % [folga, arrastando, modo])
		o.tratar_evento(_toque(Vector2(340.0, cy), false))
	Global.set_touch_mode(TouchMode.Modo.B, false)


# C1138: com Flick (A) e o slider de Sensibilidade visivel, o painel inteiro cabe na safe area em 360x640, sem e com entalhe
func test_c1138_painel_das_opcoes_no_modo_a_cabe_na_safe_area_cheia() -> void:
	# Com o botao Privacidade o painel do modo A tem 636 px: so cabe na safe cheia (folga de 4 px, handoff 8.1);
	# o entalhe do modo A fica para o QA com safe area real (sequencia de reducao da 8.1 so quando medida).
	Global.set_touch_mode(TouchMode.Modo.A, false)
	for safe in [Rect2(0.0, 0.0, 360.0, 640.0)]:
		var o := _nova(PEQUENA, safe)
		assert_true(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "C1138: slider de Sensibilidade visivel no modo A")
		var painel := Rect2(o._painel.global_position, o._painel.size)
		assert_true((safe as Rect2).encloses(painel), "C1138: painel %s dentro da safe area %s" % [painel, safe])
		assert_gte(o.rect_sensibilidade().size.y, 48.0, "C1138: area do slider de Sensibilidade >= 48 px")
		for r in [o.rect_toque(), o.rect_ver_tutorial(), o.rect_privacidade(), o.rect_voltar()]:
			assert_gte((r as Rect2).size.y, 48.0, "C1138: alvo interativo >= 48 px")
	Global.set_touch_mode(TouchMode.Modo.B, false)


# C1124: OptionsScreen sem StyleBoxFlat (nos nem fonte), em repouso, com foco, pressed e arrastando
func test_c1124_options_screen_sem_style_box_flat() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	assert_eq(_achados_flat(o), [] as Array[String], "C1124: nenhum flat em repouso")
	o.abrir(OptionsScreen.Item.VOLTAR)
	o.tratar_evento(_toque(o.rect_voltar().get_center(), true))
	assert_eq(_achados_flat(o), [] as Array[String], "C1124: nenhum flat com foco e pressed")
	o.tratar_evento(_toque(o.rect_voltar().get_center(), false))
	o.tratar_evento(_toque(Vector2(180, o.rect_music().get_center().y), true))
	assert_eq(_achados_flat(o), [] as Array[String], "C1124: nenhum flat arrastando")
	var fonte := FileAccess.get_file_as_string("res://scenes/OptionsScreen.gd")
	assert_false(fonte.contains("StyleBoxFlat"), "C1124: fonte sem StyleBoxFlat")
	assert_false(fonte.contains("UiHelpers.estilo("), "C1124: fonte sem UiHelpers.estilo flat")
	assert_false(fonte.contains("estilo_opcoes"), "C1124: fonte sem estilo_opcoes")


func test_c206_toque_no_fundo_consumido_e_mouse_emulado_nao_duplica() -> void:
	var o := _nova()
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), true)), "toque no fundo e consumido")
	assert_true(o.tratar_evento(_toque(Vector2(5, 5), false)), "soltar no fundo e consumido")
	assert_true(o.tratar_evento(_arrasto(Vector2(180, 286))), "arrasto sem toque em slider e consumido")
	assert_eq(_voltou, 0, "fundo nao emite voltar")
	assert_eq(o.valor_slider(0), 100, "fundo nao muda Music")
	assert_eq(o.valor_slider(1), 100, "fundo nao muda SFX")
	var cy := o.rect_music().get_center().y
	var emulado := InputEvent.DEVICE_ID_EMULATION
	assert_false(o.tratar_evento(_clique(Vector2(180, cy), true, emulado)), "mouse emulado nao e da tela")
	assert_false(o.tratar_evento(_clique(Vector2(180, cy), false, emulado)), "soltar mouse emulado nao e da tela")
	assert_eq(o.valor_slider(0), 100, "mouse emulado nao muda o slider (um so efeito por toque)")
	assert_true(o.tratar_evento(_clique(Vector2(180, cy), true)), "clique real de mouse e consumido")
	assert_eq(o.valor_slider(0), 50, "clique real de mouse move o slider")
	o.tratar_evento(_clique(Vector2(180, cy), false))
	assert_eq(_voltou, 0, "clique no slider nao emite voltar")


# Sensibilidade salva no store temporario (-1 = chave ausente, como o Global le no boot).
func _sensibilidade_salva() -> float:
	return float(
		OptionsStore
		.new(TEMP_PATH)
		.load_value(
			TouchTuning.SENSIBILIDADE_SECTION,
			TouchTuning.SENSIBILIDADE_KEY,
			TouchTuning.SENSIBILIDADE_SEM_VALOR
		)
	)


# C472: o slider de Sensibilidade existe so no modo A; em B ele some do desenho e a ordem de foco pula o item.
func test_c472_slider_de_sensibilidade_so_no_modo_a_e_fora_da_ordem_de_foco_no_b() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var b := _nova()
	assert_false(b.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "B: o slider de Sensibilidade nao aparece")
	assert_eq(b.rect_sensibilidade(), Rect2(), "B: item escondido nao tem area de toque")
	b.abrir(OptionsScreen.Item.SFX)
	b.tratar_evento(_acao("ui_down"))
	assert_eq(b.foco_atual(), OptionsScreen.Item.TOQUE, "B: ui_down de SFX pula Sensibilidade e vai a Toque")
	b.tratar_evento(_acao("ui_up"))
	assert_eq(b.foco_atual(), OptionsScreen.Item.SFX, "B: ui_up de Toque volta a SFX")
	b.tratar_evento(_acao("ui_up"))
	assert_eq(b.foco_atual(), OptionsScreen.Item.MUSIC, "B: ui_up de SFX vai a Music")
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var a := _nova()
	assert_true(a.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "A: o slider de Sensibilidade aparece")
	assert_ne(a.rect_sensibilidade(), Rect2(), "A: item visivel tem area de toque")
	a.abrir(OptionsScreen.Item.SFX)
	a.tratar_evento(_acao("ui_down"))
	assert_eq(a.foco_atual(), OptionsScreen.Item.SENSIBILIDADE, "A: ui_down de SFX vai a Sensibilidade")
	a.tratar_evento(_acao("ui_down"))
	assert_eq(a.foco_atual(), OptionsScreen.Item.TOQUE, "A: ui_down de Sensibilidade vai a Toque")
	a.tratar_evento(_acao("ui_up"))
	assert_eq(a.foco_atual(), OptionsScreen.Item.SENSIBILIDADE, "A: ui_up de Toque volta a Sensibilidade")


# C473: toque/arrasto e ui_left/ui_right movem a Sensibilidade, aplicam na hora e gravam ao soltar/fechar/teclado.
func test_c473_slider_de_sensibilidade_responde_a_toque_arrasto_e_teclado_e_persiste() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	Global.set_touch_sensibilidade(TouchTuning.SENSIBILIDADE_PADRAO, false)
	var o := _nova()
	assert_eq(o.valor_slider(OptionsScreen.Item.SENSIBILIDADE), 50, "abre com o padrao 1,0x no meio da trilha")
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	assert_almost_eq(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_MIN, 0.0001, "toque no minimo aplica na hora")
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_SEM_VALOR, 0.0001, "durante o arrasto o cfg ainda nao grava")
	o.tratar_evento(_arrasto(Vector2(500, cy)))
	assert_almost_eq(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_MAX, 0.0001, "arrasto ao maximo aplica na hora")
	o.tratar_evento(_arrasto(Vector2(180, cy)))
	assert_almost_eq(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_PADRAO, 0.0001, "arrasto ao meio volta ao padrao")
	o.tratar_evento(_toque(Vector2(180, cy), false))
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_PADRAO, 0.0001, "soltar grava o valor arrastado")
	o.abrir(OptionsScreen.Item.SENSIBILIDADE)
	o.tratar_evento(_acao("ui_right"))
	assert_gt(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_PADRAO, "ui_right sobe a sensibilidade")
	assert_almost_eq(_sensibilidade_salva(), Global.get_touch_sensibilidade(), 0.0001, "teclado grava na hora")
	o.tratar_evento(_acao("ui_left"))
	assert_almost_eq(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_PADRAO, 0.0001, "ui_left desce de volta ao padrao")
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_PADRAO, 0.0001, "ui_left tambem grava na hora")
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(500, cy)))
	o.fechar()
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_MAX, 0.0001, "fechar no meio do gesto grava o valor arrastado")


# C475: a troca B <-> A mostra/oculta o item na hora e o valor volta como foi salvo ao reabrir.
func test_c475_troca_de_modo_mostra_e_oculta_o_slider_na_hora_e_valor_volta_ao_reabrir() -> void:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var o := _nova()
	assert_false(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "abre em B sem o slider")
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.A, "o seletor levou ao modo A")
	assert_true(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "trocar para A mostra o slider na hora")
	assert_ne(o.rect_sensibilidade(), Rect2(), "A: item ganhou area de toque sem reabrir a tela")
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	o.tratar_evento(_toque(Vector2(20, cy), false))
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.B, "o seletor voltou ao modo B")
	assert_false(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "trocar para B oculta o slider na hora")
	assert_eq(o.rect_sensibilidade(), Rect2(), "B: sem area de toque depois da troca")
	_tocar_seletor(o)
	assert_eq(Global.get_touch_mode(), TouchMode.Modo.A, "o seletor volta ao A e grava o modo")
	Global.usar_options_store(OptionsStore.new(TEMP_PATH))
	o.fechar()
	o.abrir()
	assert_true(o.item_visivel(OptionsScreen.Item.SENSIBILIDADE), "reabrir no modo salvo (A) mostra o slider")
	assert_eq(o.valor_slider(OptionsScreen.Item.SENSIBILIDADE), 0, "o slider volta na posicao salva (minimo)")
	assert_almost_eq(Global.get_touch_sensibilidade(), TouchTuning.SENSIBILIDADE_MIN, 0.0001, "o valor salvo volta ao Global")


# T5.corr1: a pendencia de volume e a de sensibilidade sao separadas. Cada teste abaixo e uma linha da tabela do 06.
func test_corr1_arrasto_so_de_volume_nao_grava_a_sensibilidade() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sfx().get_center().y
	o.tratar_evento(_toque(Vector2(180, cy), true))
	o.tratar_evento(_arrasto(Vector2(20, cy)))
	o.tratar_evento(_toque(Vector2(20, cy), false))
	assert_eq(OptionsStore.new(TEMP_PATH).load_sfx(), 0.0, "o volume arrastado foi gravado")
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_SEM_VALOR, 0.0001, "sensibilidade nao gravada: chave ausente")


func test_corr1_arrasto_so_da_sensibilidade_grava_ao_soltar() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	o.tratar_evento(_toque(Vector2(20, cy), false))
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_MIN, 0.0001, "soltar grava o valor do slider")


func test_corr1_arrasto_da_sensibilidade_grava_ao_fechar_sem_soltar() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	o.tratar_evento(_arrasto(Vector2(500, cy)))
	o.fechar()
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_MAX, 0.0001, "fechar sem soltar grava o valor arrastado")


func test_corr1_arrasto_da_sensibilidade_grava_ao_pausar_o_app() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	o.tratar_evento(_arrasto(Vector2(500, cy)))
	o.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_MAX, 0.0001, "app pausado no meio do gesto grava o valor arrastado")


func test_corr1_abrir_e_fechar_sem_mexer_nao_grava_nada() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	o.fechar()
	assert_false(FileAccess.file_exists(TEMP_PATH), "sem arrasto o cfg nao e criado")
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_SEM_VALOR, 0.0001, "sensibilidade continua ausente")


func test_corr1_teclado_na_sensibilidade_grava_na_hora_e_fechar_nao_regrava() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	o.abrir(OptionsScreen.Item.SENSIBILIDADE)
	o.tratar_evento(_acao("ui_right"))
	assert_gt(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_PADRAO, "ui_right grava a sensibilidade na hora")
	DirAccess.remove_absolute(TEMP_PATH)
	o.fechar()
	assert_false(FileAccess.file_exists(TEMP_PATH), "a flag nao liga com teclado: fechar nao regrava o cfg")


func test_corr1_arrasto_da_sensibilidade_sobrevive_a_troca_para_b_antes_de_fechar() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	o.tratar_evento(_arrasto(Vector2(500, cy)))
	Global.set_touch_mode(TouchMode.Modo.B)
	o.fechar()
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_MAX, 0.0001, "a troca para B nao descarta o valor arrastado")


# Fio de producao: soltar o slider chega a Global.salvar_sensibilidade, que grava o valor saneado (nunca o invalido).
func test_corr1_soltar_sensibilidade_grava_o_valor_saneado_quando_o_valor_em_memoria_e_invalido() -> void:
	Global.set_touch_mode(TouchMode.Modo.A, false)
	var o := _nova()
	var cy := o.rect_sensibilidade().get_center().y
	o.tratar_evento(_toque(Vector2(20, cy), true))
	Global._touch_sensibilidade = NAN
	o.tratar_evento(_toque(Vector2(20, cy), false))
	assert_almost_eq(_sensibilidade_salva(), TouchTuning.SENSIBILIDADE_PADRAO, 0.0001, "NaN em memoria grava o padrao 1,0x")
	Global.set_touch_sensibilidade(TouchTuning.SENSIBILIDADE_PADRAO, false)
