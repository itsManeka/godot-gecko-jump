extends GutTest

# Overlay de derrota (DerrotaOverlay): retangulos de `derrota.yaml` (f752 T4; valores literais, nao da formula do codigo),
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


func test_c1701_placa_336x456_titulo_rotulo_e_numero_batem_com_o_yaml() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_painel() == Rect2(12, 92, 336, 456), "360x640: placa (12,92,336,456), veio %s" % o.rect_painel())
	assert_true(o.rect_titulo() == Rect2(8, 108, 344, 48), "titulo (8,108,344,48), veio %s" % o.rect_titulo())
	assert_true(o.rect_rotulo_pontos() == Rect2(8, 164, 344, 24), "rotulo Pontos y=164 h=24, veio %s" % o.rect_rotulo_pontos())
	assert_true(o.rect_pontos() == Rect2(8, 188, 344, 64), "numero (8,188,344,64), veio %s" % o.rect_pontos())
	var alta := _novo(ALTA)
	assert_true(alta.rect_painel() == Rect2(12, 172, 336, 456), "360x800: placa (12,172,336,456), veio %s" % alta.rect_painel())
	assert_eq(alta.rect_titulo().position.y, 188.0, "360x800: titulo em y=188")
	assert_eq(alta.rect_rotulo_pontos().position.y, 244.0, "360x800: rotulo Pontos em y=244")


func test_c1702_rect_pontos_e_o_numero_e_o_centro_acompanha_a_safe_area() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_pontos() == Rect2(8, 188, 344, 64), "rect_pontos = retangulo do numero, veio %s" % o.rect_pontos())
	assert_eq(o.rect_pontos().get_center(), Vector2(180, 220), "360x640: centro (180,220)")
	assert_eq(_novo(ALTA).rect_pontos().get_center(), Vector2(180, 300), "360x800: centro (180,300)")
	# safe area com posicao != (0,0): o centro segue o numero na tela (CanvasLayer), nao o da viewport
	var com_safe := _novo(PEQUENA, true, Rect2(20, 60, 340, 540))
	assert_eq(com_safe.rect_pontos().get_center(), Vector2(190, 230), "safe (20,60,340,540): centro (190,230)")
	var numero: Label = com_safe._numero
	# O pop do numero (f752 T6) acaba no repouso do layout: so entao o no esta no centro de `rect_pontos`
	com_safe._pop_tween.pause()
	com_safe._pop_tween.custom_step(1.0)
	var centro_no := Rect2(numero.position, numero.size).get_center()
	assert_almost_eq(centro_no.x, com_safe.rect_pontos().get_center().x, 1.0, "o no do numero esta no x de rect_pontos")
	assert_almost_eq(centro_no.y, com_safe.rect_pontos().get_center().y, 1.0, "o no do numero esta no y de rect_pontos")


func test_c1703_recorde_novo_mostra_2_icones_56x56_centrados_no_numero() -> void:
	var o := _novo(PEQUENA)
	o.definir_recorde_novo(true)
	assert_true(o.icones_recorde_visiveis(), "recorde novo: os 2 icones visiveis")
	assert_true(o.rect_icone_recorde(0) == Rect2(48, 192, 56, 56), "icone esquerdo (48,192,56,56), veio %s" % o.rect_icone_recorde(0))
	assert_true(o.rect_icone_recorde(1) == Rect2(256, 192, 56, 56), "icone direito (256,192,56,56), veio %s" % o.rect_icone_recorde(1))
	for i in 2:
		assert_eq(o.rect_icone_recorde(i).get_center().y, o.rect_pontos().get_center().y, "icone %d centrado na vertical no numero" % i)
		assert_true(o.rect_pontos() == Rect2(8, 188, 344, 64), "icone %d nao entra no rect_pontos (continua o retangulo do numero)" % i)
		assert_not_null((o._icones_recorde[i] as TextureRect).texture, "icone %d com o quadro 2 do kit" % i)


func test_c1704_sem_recorde_novo_os_icones_somem_e_nada_se_move() -> void:
	var o := _novo(PEQUENA)
	assert_false(o._icones_recorde[0].visible or o._icones_recorde[1].visible, "sem recorde novo: icones ocultos")
	var antes: Array[Rect2] = [
		o.rect_painel(), o.rect_titulo(), o.rect_rotulo_pontos(), o.rect_pontos(), o.rect_resumo(),
		o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu()
	]
	o.definir_recorde_novo(true)
	o.definir_recorde_novo(false)
	assert_false(o.icones_recorde_visiveis(), "voltar a falso oculta os icones")
	var depois: Array[Rect2] = [
		o.rect_painel(), o.rect_titulo(), o.rect_rotulo_pontos(), o.rect_pontos(), o.rect_resumo(),
		o.rect_jogar_de_novo(), o.rect_ver_ranking(), o.rect_menu()
	]
	for i in antes.size():
		assert_true(antes[i] == depois[i], "retangulo %d igual com e sem recorde" % i)


func test_c1705_pontos_e_numero_ficam_em_nos_separados() -> void:
	var o := _novo(PEQUENA)
	o.definir_pontos("1.240")
	assert_eq(o._pontos.text, "Pontos", "o rotulo mostra so \"Pontos\"")
	assert_eq(o._numero.text, "1.240", "o numero mostra so \"1.240\"")
	assert_gt(o._raiz.get_child_count(), 0, "o conteudo mora na raiz (f752 T6)")
	for filho in o._raiz.get_children():
		if filho is Label:
			assert_false((filho as Label).text.contains("Pontos: "), "nenhum no contem \"Pontos: \", veio \"%s\"" % (filho as Label).text)


func test_c1706_botoes_e_resumo_batem_com_o_yaml() -> void:
	var o := _novo(PEQUENA)
	assert_true(o.rect_jogar_de_novo() == Rect2(24, 328, 312, 72), "Jogar de novo cta (24,328,312,72), veio %s" % o.rect_jogar_de_novo())
	assert_true(o.rect_ver_ranking() == Rect2(24, 416, 312, 52), "Ver ranking (24,416,312,52), veio %s" % o.rect_ver_ranking())
	assert_true(o.rect_menu() == Rect2(24, 476, 312, 52), "Menu (24,476,312,52), veio %s" % o.rect_menu())
	assert_eq(o.rect_resumo_linha(0).position.y, 258.0, "resumo linha 1 em y=258")
	assert_eq(o.rect_resumo_linha(1).position.y, 286.0, "resumo linha 2 em y=286")
	assert_eq(o._linhas[0].label_settings.font_size, UiHelpers.kit().tamanho_fonte("placa"), "linha 1 no estilo placa")
	assert_eq(o._linhas[1].label_settings.font_size, UiHelpers.kit().tamanho_fonte("placa_sec"), "linha 2 no estilo placa_sec")
	assert_null(o._icones[DerrotaOverlay.Botao.JOGAR_DE_NOVO], "o CTA nao leva icone")
	assert_not_null(o._icones[DerrotaOverlay.Botao.VER_RANKING].texture, "Ver ranking com o icone trofeu")
	assert_not_null(o._icones[DerrotaOverlay.Botao.MENU].texture, "Menu com o icone casa")
	assert_eq(o._icones[DerrotaOverlay.Botao.VER_RANKING].texture, UiHelpers.kit().icone_texturas("trofeu")[0], "a textura e a do trofeu")
	assert_eq(o._icones[DerrotaOverlay.Botao.MENU].texture, UiHelpers.kit().icone_texturas("casa")[0], "a textura e a da casa")
	var alta := _novo(ALTA)
	assert_true(alta.rect_jogar_de_novo() == Rect2(24, 408, 312, 72), "360x800: Jogar de novo em y=408, veio %s" % alta.rect_jogar_de_novo())


func test_c1707_diario_2_botoes_bloco_recentrado_dentro_da_safe_area() -> void:
	for tamanho: Vector2 in [PEQUENA, ALTA]:
		for safe: Rect2 in [Rect2(Vector2.ZERO, tamanho), Rect2(20, 60, 340, tamanho.y - 100)]:
			var d := _novo(tamanho, false, safe)
			assert_true(d.rect_jogar_de_novo() == Rect2(), "Diario %s: Jogar de novo oculto" % tamanho)
			assert_true(d.rect_ver_ranking().size.y > 0.0 and d.rect_menu().size.y > 0.0, "Diario %s: 2 botoes" % tamanho)
			assert_eq(d.rect_painel().size, Vector2(336, 368), "Diario %s: placa 336x368" % tamanho)
			assert_true(safe.encloses(d.rect_painel()), "Diario %s com safe %s: placa dentro da safe area, veio %s" % [tamanho, safe, d.rect_painel()])
			assert_eq(d.rect_painel().get_center().y, safe.get_center().y, "Diario %s: bloco centrado na vertical da safe" % tamanho)
			assert_eq(d.rect_menu().position.y - d.rect_ver_ranking().end.y, 8.0, "Diario: vao de 8 entre os 2 botoes")
			assert_eq(d.rect_painel().end.y - d.rect_menu().end.y, 20.0, "Diario: margem de base de 20")
			var completo := _novo(tamanho, true, safe)
			assert_true(safe.encloses(completo.rect_painel()), "completo %s com safe %s: placa dentro da safe area" % [tamanho, safe])


func test_c1398_vaos_16_apos_o_cta_8_entre_botoes_e_14_apos_o_resumo() -> void:
	var o := _novo(PEQUENA)
	assert_eq(o.rect_resumo_linha(0).size.y, 28.0, "linha 1 do resumo = 28 px")
	assert_eq(o.rect_resumo_linha(1).size.y, 28.0, "linha 2 do resumo = 28 px")
	assert_eq(o.rect_resumo_linha(1).position.y - o.rect_resumo_linha(0).position.y, 28.0, "linhas empilhadas")
	assert_eq(o.rect_jogar_de_novo().position.y - o.rect_resumo().end.y, 14.0, "vao resumo -> CTA = 14 px")
	assert_eq(o.rect_ver_ranking().position.y - o.rect_jogar_de_novo().end.y, 16.0, "vao CTA -> Ver ranking = 16 px")
	assert_eq(o.rect_menu().position.y - o.rect_ver_ranking().end.y, 8.0, "vao entre os botoes comuns = 8 px")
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
	# Onde ficaria o CTA no layout completo (328..400): no Diario esse ponto cai no resumo/Ver ranking, nunca em Jogar de novo
	_tocar(o, Rect2(24, 328, 312, 72))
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
