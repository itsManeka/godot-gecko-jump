extends GutTest

# Overlay de derrota (DerrotaOverlay): retangulos do handoff 7.3 (valores literais da tabela, nao da formula do codigo),
# foco e ordem, Diario sem `Jogar de novo`, toque (soltar dentro aciona, fundo consumido) e a acao `pause` = Menu.
const ALTA := Vector2(360.0, 800.0)
const PEQUENA := Vector2(360.0, 640.0)

var _jogou: int = 0
var _ranking: int = 0
var _menu: int = 0


func before_each() -> void:
	_jogou = 0
	_ranking = 0
	_menu = 0


func _novo(tamanho: Vector2, jogar_de_novo: bool = true, safe: Rect2 = Rect2()) -> DerrotaOverlay:
	var o := DerrotaOverlay.new()
	add_child_autofree(o)
	var area := safe if safe.size != Vector2.ZERO else Rect2(Vector2.ZERO, tamanho)
	o.aplicar_layout(tamanho, area)
	o.definir_permite_jogar_de_novo(jogar_de_novo)
	o.jogar_de_novo.connect(func() -> void: _jogou += 1)
	o.ver_ranking.connect(func() -> void: _ranking += 1)
	o.menu.connect(func() -> void: _menu += 1)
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


func _total() -> int:
	return _jogou + _ranking + _menu


# Toca (aperta e solta) no centro do retangulo
func _tocar(o: DerrotaOverlay, r: Rect2) -> void:
	var c := r.get_center()
	o.tratar_evento(_toque(c, true))
	o.tratar_evento(_toque(c, false))


func test_c1397_altura_398_com_tres_botoes_e_314_no_diario() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_painel() == Rect2(8, 105, 344, 430), "360x640 completo: painel (8,105,344,430), veio %s" % o.rect_painel())
	assert_true(o.rect_conteudo() == Rect2(32, 121, 296, 398), "conteudo completo (32,121,296,398), veio %s" % o.rect_conteudo())
	var diario := _novo(PEQUENA, false)
	assert_true(diario.rect_painel() == Rect2(8, 147, 344, 346), "360x640 Diario: painel (8,147,344,346), veio %s" % diario.rect_painel())
	assert_true(diario.rect_conteudo() == Rect2(32, 163, 296, 314), "conteudo Diario (32,163,296,314), veio %s" % diario.rect_conteudo())
	var alta := _novo(ALTA)
	assert_eq(alta.rect_conteudo().position.y, 201.0, "360x800 completo: y0 = 201")
	assert_eq(alta.rect_conteudo().size.x, 296.0, "conteudo de 296 px")
	assert_eq(alta.rect_conteudo().position.x, 32.0, "x = origem_x(296) = 32")
	var alta_diario := _novo(ALTA, false)
	assert_eq(alta_diario.rect_conteudo().position.y, 243.0, "360x800 Diario: y0 = 243")


func test_c1397_retangulos_dos_elementos_batem_com_a_tabela() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_titulo() == Rect2(32, 121, 296, 60), "titulo (32,121,296,60), veio %s" % o.rect_titulo())
	assert_true(o.rect_pontos() == Rect2(32, 193, 296, 34), "pontos (32,193,296,34), veio %s" % o.rect_pontos())
	assert_true(o.rect_resumo() == Rect2(32, 239, 296, 68), "resumo (32,239,296,68), veio %s" % o.rect_resumo())
	assert_true(o.rect_jogar_de_novo() == Rect2(32, 319, 296, 72), "Jogar de novo (32,319,296,72), veio %s" % o.rect_jogar_de_novo())
	assert_true(o.rect_ver_ranking() == Rect2(32, 403, 296, 52), "Ver ranking (32,403,296,52), veio %s" % o.rect_ver_ranking())
	assert_true(o.rect_menu() == Rect2(32, 467, 296, 52), "Menu (32,467,296,52), veio %s" % o.rect_menu())
	var d := _novo(PEQUENA, false)
	assert_true(d.rect_titulo() == Rect2(32, 163, 296, 60), "Diario titulo (32,163,296,60), veio %s" % d.rect_titulo())
	assert_true(d.rect_pontos() == Rect2(32, 235, 296, 34), "Diario pontos (32,235,296,34), veio %s" % d.rect_pontos())
	assert_true(d.rect_resumo() == Rect2(32, 281, 296, 68), "Diario resumo (32,281,296,68), veio %s" % d.rect_resumo())
	assert_true(d.rect_jogar_de_novo() == Rect2(), "Diario: Jogar de novo oculto, retangulo vazio")
	assert_true(d.rect_ver_ranking() == Rect2(32, 361, 296, 52), "Diario Ver ranking (32,361,296,52), veio %s" % d.rect_ver_ranking())
	assert_true(d.rect_menu() == Rect2(32, 425, 296, 52), "Diario Menu (32,425,296,52), veio %s" % d.rect_menu())


func test_c1398_linhas_de_34_px_e_folga_de_12_px_entre_blocos() -> void:
	var o := _novo(PEQUENA)
	assert_eq(o.rect_resumo_linha(0).size.y, 34.0, "linha 1 do resumo = 34 px")
	assert_eq(o.rect_resumo_linha(1).size.y, 34.0, "linha 2 do resumo = 34 px")
	assert_eq(o.rect_resumo_linha(1).position.y - o.rect_resumo_linha(0).position.y, 34.0, "linhas empilhadas")
	var blocos: Array[Rect2] = [
		o.rect_titulo(), o.rect_pontos(), o.rect_resumo(), o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu()
	]
	for i in range(1, blocos.size()):
		var folga: float = (blocos[i] as Rect2).position.y - (blocos[i - 1] as Rect2).end.y
		assert_eq(folga, 12.0, "folga entre o bloco %d e o anterior = 12 px (y = altura + 12)" % i)
	assert_eq(o.rect_resumo_linha(1).end.y, o.rect_resumo().end.y, "as 2 linhas fecham o resumo")


func test_c1398_trocar_o_texto_do_resumo_nao_move_nenhum_retangulo() -> void:
	var o := _novo(PEQUENA)
	var antes: Array[Rect2] = [
		o.rect_titulo(), o.rect_pontos(), o.rect_resumo(), o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu(),
		o.rect_painel(), o.rect_resumo_linha(0), o.rect_resumo_linha(1)
	]
	var enviando: Array[String] = ["Enviando...", "Pode jogar de novo."]
	var sem_recorde: Array[String] = ["Nao foi recorde hoje", "Nada a enviar."]
	o.definir_resumo(enviando)
	o.definir_resumo(sem_recorde)
	o.definir_pontos("1.240")
	var depois: Array[Rect2] = [
		o.rect_titulo(), o.rect_pontos(), o.rect_resumo(), o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu(),
		o.rect_painel(), o.rect_resumo_linha(0), o.rect_resumo_linha(1)
	]
	for i in antes.size():
		assert_true(antes[i] == depois[i], "retangulo %d igual depois de trocar o resumo" % i)


func test_alvos_de_toque_de_pelo_menos_48_px() -> void:
	var o := _novo(PEQUENA)
	for r in [o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu()]:
		assert_true((r as Rect2).size.x >= 48.0 and (r as Rect2).size.y >= 48.0, "botao >= 48x48, veio %s" % (r as Rect2).size)


func test_foco_inicial_e_ordem_em_ciclo() -> void:
	var o := _novo(PEQUENA)
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.JOGAR_DE_NOVO, "foco inicial = Jogar de novo")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.VER_RANKING, "ui_down -> Ver ranking")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.MENU, "ui_down -> Menu")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.JOGAR_DE_NOVO, "ui_down em ciclo volta ao primeiro")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.MENU, "ui_up em ciclo vai ao ultimo")


func test_diario_foco_pula_o_botao_oculto() -> void:
	var o := _novo(PEQUENA, false)
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.VER_RANKING, "foco inicial = primeiro botao visivel")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.MENU, "ui_down -> Menu")
	o.tratar_evento(_acao("ui_down"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.VER_RANKING, "ciclo pula Jogar de novo")
	o.tratar_evento(_acao("ui_up"))
	assert_eq(o.foco_atual(), DerrotaOverlay.Botao.MENU, "ui_up pula Jogar de novo")


func test_ui_accept_aciona_o_botao_com_foco_exatamente_uma_vez() -> void:
	var o := _novo(PEQUENA)
	o.tratar_evento(_acao("ui_accept"))
	assert_eq([_jogou, _ranking, _menu], [1, 0, 0], "Enter no foco inicial = so jogar_de_novo")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_accept"))
	assert_eq([_jogou, _ranking, _menu], [1, 1, 0], "Enter em Ver ranking = so ver_ranking")
	o.tratar_evento(_acao("ui_down"))
	o.tratar_evento(_acao("ui_accept"))
	assert_eq([_jogou, _ranking, _menu], [1, 1, 1], "Enter em Menu = so menu")


func test_toque_em_cada_botao_emite_exatamente_um_sinal() -> void:
	var o := _novo(PEQUENA)
	_tocar(o, o.rect_jogar_de_novo())
	assert_eq([_jogou, _ranking, _menu], [1, 0, 0], "toque em Jogar de novo")
	_tocar(o, o.rect_ver_ranking())
	assert_eq([_jogou, _ranking, _menu], [1, 1, 0], "toque em Ver ranking")
	_tocar(o, o.rect_menu())
	assert_eq([_jogou, _ranking, _menu], [1, 1, 1], "toque em Menu")


func test_botoes_acionaveis_com_o_resumo_em_qualquer_estado() -> void:
	var o := _novo(PEQUENA)
	for estado in RankingResumoDerrota.Estado.values():
		o.definir_resumo(RankingResumoDerrota.linhas(estado))
		var antes := _total()
		_tocar(o, o.rect_jogar_de_novo())
		_tocar(o, o.rect_ver_ranking())
		_tocar(o, o.rect_menu())
		assert_eq(_total() - antes, 3, "3 botoes acionaveis no estado %d do resumo" % estado)


func test_c1399_pause_emite_menu_e_so_ele() -> void:
	var o := _novo(PEQUENA)
	var consumido := o.tratar_evento(_acao("pause"))
	assert_true(consumido, "a acao pause e consumida")
	assert_eq([_jogou, _ranking, _menu], [0, 0, 1], "pause emite menu e so ele")


func test_c1399_toque_no_fundo_fora_do_painel_nao_emite_e_e_consumido() -> void:
	var o := _novo(PEQUENA)
	var fora := Vector2(4.0, 20.0)
	assert_false(o.rect_painel().has_point(fora), "ponto de teste fora do painel")
	assert_true(o.tratar_evento(_toque(fora, true)), "toque no fundo consumido")
	assert_true(o.tratar_evento(_toque(fora, false)), "soltar no fundo consumido")
	assert_eq(_total(), 0, "toque no fundo nao emite nenhum sinal")
	assert_true(o.esta_aberto(), "o overlay segue aberto")
	var dentro_do_painel := Vector2(20.0, 200.0)
	o.tratar_evento(_toque(dentro_do_painel, true))
	o.tratar_evento(_toque(dentro_do_painel, false))
	assert_eq(_total(), 0, "toque no painel fora dos botoes nao emite")


func test_c1399_botao_oculto_no_diario_nao_recebe_foco_nem_toque() -> void:
	var o := _novo(PEQUENA, false)
	# Onde ficaria o CTA no layout completo (319..391): no Diario esse ponto cai no resumo/Ver ranking, nunca em Jogar de novo
	_tocar(o, Rect2(32, 319, 296, 72))
	assert_eq(_jogou, 0, "toque onde o CTA estaria nao aciona jogar_de_novo")
	for i in 4:
		o.tratar_evento(_acao("ui_down"))
		assert_ne(o.foco_atual(), DerrotaOverlay.Botao.JOGAR_DE_NOVO, "foco nunca para no botao oculto")
	o._acionar(DerrotaOverlay.Botao.JOGAR_DE_NOVO)
	assert_eq(_jogou, 0, "acionar o botao oculto nao emite")


func test_c1400_soltar_fora_do_botao_nao_aciona_e_dentro_aciona_um_sinal() -> void:
	var o := _novo(PEQUENA)
	var alvo := o.rect_ver_ranking()
	o.tratar_evento(_toque(alvo.get_center(), true))
	o.tratar_evento(_toque(Vector2(alvo.get_center().x, alvo.end.y + 30.0), false))
	assert_eq(_total(), 0, "soltar fora do retangulo nao aciona")
	o.tratar_evento(_toque(alvo.get_center(), true))
	o.tratar_evento(_toque(alvo.get_center() + Vector2(10.0, 0.0), false))
	assert_eq([_jogou, _ranking, _menu], [0, 1, 0], "soltar dentro aciona exatamente 1 sinal")


func test_fechado_nao_consome_nem_emite() -> void:
	var o := _novo(PEQUENA)
	o.fechar()
	assert_false(o.tratar_evento(_toque(o.rect_menu().get_center(), true)), "fechado nao consome toque")
	assert_false(o.tratar_evento(_acao("pause")), "fechado nao trata pause")
	assert_eq(_total(), 0, "fechado nao emite")


func test_camada_11_acima_da_pausa() -> void:
	var o := _novo(PEQUENA)
	assert_eq(o.layer, 11, "camada 11")
	assert_gt(o.layer, PauseOverlay.CAMADA, "acima do PauseOverlay")
