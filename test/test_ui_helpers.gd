extends GutTest
## Helper de UI: valores esperados lidos do HEAD de OptionsScreen/OpcoesBotao/PauseOverlay (literais, nao calculados).

const COR_BOTAO: Color = Color("#5b8a4a")
const PRETO: Color = Color(0.0, 0.0, 0.0, 1.0)


func test_dedo_mouse_e_1000() -> void:
	assert_eq(UiHelpers.DEDO_MOUSE, 1000)


## O nativo e as escalas vem do `ui.json` (`fontes.pixel.nativo` = 27; escalas 1, 2 e 3 dos estilos).
func test_fonte_nativo_e_27_e_tamanhos_ui_sao_multiplos_inteiros() -> void:
	var kit := UiKit.padrao()
	assert_true(kit.ok, "o kit embarcado carrega")
	assert_eq(UiHelpers.FONTE_NATIVO, kit.tamanho_fonte("texto"), "nativo = estilo `texto` (escala 1) do ui.json")
	assert_eq(UiHelpers.FONTE_NATIVO, 27)
	assert_gt(UiHelpers.TAMANHOS_UI.size(), 0)
	for t in UiHelpers.TAMANHOS_UI:
		assert_eq(t % UiHelpers.FONTE_NATIVO, 0, "tamanho %d fora da grade nativa de 27" % t)


func test_tamanhos_ui_so_27_54_e_81() -> void:
	var esperado: Array[int] = [27, 54, 81]
	assert_eq(UiHelpers.TAMANHOS_UI, esperado, "TAMANHOS_UI deve ser [27, 54, 81]")
	for fora in [16, 20, 26, 32, 36, 64]:
		assert_false(UiHelpers.TAMANHOS_UI.has(fora), "tamanho %d fora da escala da Jersey" % fora)


func test_papeis_da_escala_ui_seguem_os_estilos_do_kit() -> void:
	var kit := UiKit.padrao()
	assert_eq(UiHelpers.TAMANHO_TITULO, 54, "TAMANHO_TITULO")
	assert_eq(UiHelpers.TAMANHO_BOTAO, 54, "TAMANHO_BOTAO")
	assert_eq(UiHelpers.TAMANHO_TEXTO, 27, "TAMANHO_TEXTO")
	assert_eq(UiHelpers.TAMANHO_TITULO, kit.tamanho_fonte("titulo"), "TAMANHO_TITULO = estilo `titulo` do ui.json")
	assert_eq(UiHelpers.TAMANHO_BOTAO, kit.tamanho_fonte("rotulo_cta"), "TAMANHO_BOTAO = estilo `rotulo_cta` do ui.json")
	assert_eq(UiHelpers.TAMANHO_TEXTO, kit.tamanho_fonte("texto"), "TAMANHO_TEXTO = estilo `texto` do ui.json")
	assert_eq(UiHelpers.RAIO_BOTAO, 8, "RAIO_BOTAO")


func test_estilo_opcoes_botao_tem_raio_8_borda_e_cor() -> void:
	var s: StyleBoxFlat = UiHelpers.estilo_opcoes(COR_BOTAO, 2, PRETO, COR_BOTAO)
	assert_eq(s.bg_color, COR_BOTAO)
	assert_eq(s.border_color, PRETO)
	assert_eq(s.border_width_left, 2)
	assert_eq(s.border_width_top, 2)
	assert_eq(s.border_width_right, 2)
	assert_eq(s.border_width_bottom, 2)
	assert_eq(s.corner_radius_top_left, 8)
	assert_eq(s.corner_radius_bottom_right, 8)


func test_estilo_opcoes_borda_1_do_botao_mantem_raio_8() -> void:
	var s: StyleBoxFlat = UiHelpers.estilo_opcoes(COR_BOTAO, 1, PRETO, COR_BOTAO)
	assert_eq(s.border_width_left, 1)
	assert_eq(s.corner_radius_top_right, 8)


func test_estilo_opcoes_outros_fundos_ficam_retos() -> void:
	var fundos: Array[Color] = [Color(0, 0, 0, 0), Color(0, 0, 0, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0.6)]
	for f in fundos:
		var s: StyleBoxFlat = UiHelpers.estilo_opcoes(f, 1, PRETO, COR_BOTAO)
		assert_eq(s.corner_radius_top_left, 0, "fundo %s" % f)
		assert_eq(s.corner_radius_bottom_left, 0, "fundo %s" % f)
		assert_eq(s.bg_color, f)


func test_estilo_opcoes_botao_sem_borda_fica_reto() -> void:
	var s: StyleBoxFlat = UiHelpers.estilo_opcoes(COR_BOTAO, 0, PRETO, COR_BOTAO)
	assert_eq(s.corner_radius_top_left, 0)
	assert_eq(s.border_width_left, 0)


func test_estilo_raio_explicito_para_pausa_e_opcoes_botao() -> void:
	var pausa: StyleBoxFlat = UiHelpers.estilo(Color(0, 0, 0, 0), 2, PRETO, 4)
	assert_eq(pausa.corner_radius_top_left, 4)
	assert_eq(pausa.border_width_top, 2)
	var reto: StyleBoxFlat = UiHelpers.estilo(COR_BOTAO, 1, PRETO, 0)
	assert_eq(reto.corner_radius_top_left, 0)


func test_c1109_estilo_e_estilo_opcoes_seguem_stylebox_flat_e_overlay_mantem_valor() -> void:
	assert_true(UiHelpers.estilo(COR_BOTAO, 1, PRETO, 0) is StyleBoxFlat, "estilo")
	assert_true(UiHelpers.estilo_opcoes(COR_BOTAO, 1, PRETO, COR_BOTAO) is StyleBoxFlat, "estilo_opcoes")
	assert_eq(UiHelpers.COR_FAIXA, Color(0.0, 0.0, 0.0, 0.6), "COR_FAIXA mantem preto 0.6")


# C1536 [mutacao]: veu #052018 a 0.7 nos seis overlays (Apagar dados, Apelido, Derrota, Pausa, Opcoes, Privacidade);
# cada assert le a cor da instancia montada (o `_fundo` do overlay, criado no `_ready`).
func test_c1536_veu_052018_a_07_nos_seis_overlays() -> void:
	var veu := Color(5.0 / 255.0, 32.0 / 255.0, 24.0 / 255.0, 0.7)
	var apagar: ApagarDadosDialogo = add_child_autofree(ApagarDadosDialogo.new())
	assert_eq(apagar._fundo.color, veu, "C1536: Apagar dados com veu #052018 a 0.7")
	var apelido: ApelidoDialogo = add_child_autofree(ApelidoDialogo.new())
	assert_eq(apelido._fundo.color, veu, "C1536: Apelido com veu #052018 a 0.7")
	var derrota: DerrotaOverlay = add_child_autofree(DerrotaOverlay.new())
	assert_eq(derrota._fundo.color, veu, "C1536: Derrota com veu #052018 a 0.7")
	var pausa: PauseOverlay = add_child_autofree(PauseOverlay.new())
	assert_eq(pausa._fundo.color, veu, "C1536: Pausa com veu #052018 a 0.7")
	var opcoes: OptionsScreen = add_child_autofree(OptionsScreen.new())
	assert_eq(opcoes._fundo.color, veu, "C1536: Opcoes com veu #052018 a 0.7")
	var privacidade: PrivacidadeScreen = add_child_autofree(PrivacidadeScreen.new())
	assert_eq(privacidade._fundo.color, veu, "C1536: Privacidade com veu #052018 a 0.7")
	assert_eq(UiHelpers.COR_VEU, veu, "C1536: constante COR_VEU = #052018 a 0.7")


# C1537 [mutacao]: COR_FAIXA (RankingLista, faixa do placar, tutorial) mantem o preto 0.6; faixa a 0.7 reprova
func test_c1537_cor_faixa_mantem_preto_06_e_nao_e_o_veu() -> void:
	assert_eq(UiHelpers.COR_FAIXA, Color(0.0, 0.0, 0.0, 0.6), "C1537: COR_FAIXA = preto 0.6 (valor atual)")
	assert_ne(UiHelpers.COR_FAIXA, UiHelpers.COR_VEU, "C1537: faixa nao e o veu")


func test_c1110_cor_fundo_tela_e_ink_contorno_a_70_por_cento() -> void:
	var c: Color = UiHelpers.COR_FUNDO_TELA
	assert_eq([c.r8, c.g8, c.b8], [5, 32, 24], "ink_contorno #052018")
	assert_almost_eq(c.a, 0.7, 0.001, "alfa 70%")


func test_novo_label_desenho_do_pause_overlay() -> void:
	var l: Label = autofree(UiHelpers.novo_label("Pausado", UiHelpers.TAMANHO_TEXTO, 2))
	assert_eq(l.text, "Pausado")
	assert_eq(l.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(l.focus_mode, Control.FOCUS_NONE)
	assert_eq(l.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	assert_eq(l.vertical_alignment, VERTICAL_ALIGNMENT_CENTER)
	assert_eq(l.get_theme_font("font"), load("res://fonts/Jersey15-Regular.ttf"))
	assert_eq(l.get_theme_font_size("font_size"), 27)
	assert_eq(l.get_theme_color("font_color"), Color(1.0, 1.0, 1.0, 1.0))
	assert_eq(l.get_theme_color("font_outline_color"), PRETO)
	assert_eq(l.get_theme_constant("outline_size"), 2)


func test_novo_rotulo_botao_claro_sem_contorno_e_rect_painel_simetrico() -> void:
	var l: Label = autofree(UiHelpers.novo_rotulo_botao("Play", UiHelpers.TAMANHO_TEXTO))
	assert_eq(l.get_theme_color("font_color"), Color.html("#fffdf5"))
	assert_eq(l.label_settings.outline_size, 0)
	assert_eq(l.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	var caixa := UiHelpers.rect_painel(Rect2(32.0, 100.0, 296.0, 400.0))
	assert_eq(caixa, Rect2(8.0, 84.0, 344.0, 432.0), "margens 24/24 nos lados, 16 no topo e 16 na base")


# C1525: margens de conteudo do painel refeitas contra as margens 14 da `placa` (ui.json): nenhuma abaixo delas e sem
# assimetria entre topo e base nem entre esquerda e direita
func test_c1525_margens_do_painel_contra_a_placa_de_margem_14_sem_assimetria() -> void:
	var kit := UiHelpers.kit()
	var m := kit.margens("placa")
	assert_eq(int(m["esquerda"]), 14, "placa: margem 14 no ui.json")
	var minima := float(m["esquerda"])
	assert_gte(UiHelpers.PAINEL_TOPO, minima, "topo >= margem da placa")
	assert_gte(UiHelpers.PAINEL_BASE, minima, "base >= margem da placa")
	assert_gte(UiHelpers.PAINEL_MARGENS_H.x, minima, "esquerda >= margem da placa")
	assert_gte(UiHelpers.PAINEL_MARGENS_H.y, minima, "direita >= margem da placa")
	assert_eq(UiHelpers.PAINEL_TOPO, UiHelpers.PAINEL_BASE, "topo e base iguais (sem assimetria)")
	assert_eq(UiHelpers.PAINEL_MARGENS_H.x, UiHelpers.PAINEL_MARGENS_H.y, "esquerda e direita iguais")
	var estilo := UiHelpers.estilo_painel()
	assert_eq(estilo.texture, kit.textura_peca("placa"), "painel usa a textura da placa")
	assert_eq(estilo.texture_margin_left, 14.0, "9-slice da placa: margem 14 lida do ui.json")
	assert_eq(estilo.expand_margin_left, 0.0, "placa sem folga")


# C1521 [mutacao]: rotulo do botao = estilo `rotulo`: `#fffdf5`, sombra de 2 px `#3a1f10` (shadow_offset e shadow_color do
# LabelSettings iguais ao ui.json); rotulo do CTA = `rotulo_cta`
func test_c1521_rotulo_do_botao_tem_cor_e_sombra_do_estilo_rotulo_e_o_cta_usa_rotulo_cta() -> void:
	var dados := JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/kit/ui.json")) as Dictionary
	var estilo := (dados["estilos"] as Dictionary)["rotulo"] as Dictionary
	var l: Label = autofree(UiHelpers.novo_rotulo_botao("OK", UiHelpers.TAMANHO_TEXTO))
	var ls := l.label_settings
	assert_not_null(ls, "o rotulo do botao usa LabelSettings do kit")
	assert_eq(ls.font_color, Color.html(String(estilo["cor"])), "cor do rotulo = #fffdf5 do ui.json")
	assert_eq(ls.shadow_offset, Vector2(0.0, float(estilo["sombra"])), "sombra do rotulo = 2 px do ui.json (offset 1 reprova)")
	assert_eq(ls.shadow_offset.y, 2.0, "sombra de 2 px")
	assert_eq(ls.shadow_color, Color.html(String(estilo["cor_contorno"])), "cor da sombra = #3a1f10 do ui.json")
	assert_eq(ls.shadow_color, Color.html("#3a1f10"), "sombra #3a1f10")
	var cta: Label = autofree(UiHelpers.novo_rotulo_botao("Play", UiHelpers.TAMANHO_BOTAO))
	var estilo_cta := (dados["estilos"] as Dictionary)["rotulo_cta"] as Dictionary
	assert_eq(cta.label_settings.font_size, 54, "rotulo do CTA = escala 2 (rotulo_cta)")
	assert_eq(cta.label_settings.outline_size, int(estilo_cta["contorno"]) * UiKit.OUTLINE_POR_PX, "CTA: contorno do rotulo_cta")
	assert_eq(cta.label_settings.shadow_offset, Vector2(0.0, float(estilo_cta["sombra"])), "CTA: sombra do rotulo_cta")
	assert_eq(cta.label_settings.outline_color, Color.html(String(estilo_cta["cor_contorno"])), "CTA: cor do contorno do rotulo_cta")


# C1522 [mutacao]: apertado desce o rotulo `rotulo_desce` px (3 no botao, 4 no CTA) e o repouso volta a 0
func test_c1522_apertado_desce_o_rotulo_rotulo_desce_px_e_o_repouso_volta_a_zero() -> void:
	var passa := float(UiHelpers.movimento().px("solta", "passa"))
	var dados := JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/kit/ui.json")) as Dictionary
	var pecas := dados["pecas"] as Dictionary
	assert_eq(UiHelpers.deslocamento_rotulo("apertado"), Vector2(0.0, float((pecas["botao"] as Dictionary)["rotulo_desce"])), "botao apertado desce rotulo_desce")
	assert_eq(UiHelpers.deslocamento_rotulo("apertado").y, 3.0, "botao desce 3 px")
	assert_eq(UiHelpers.deslocamento_rotulo("apertado", "cta"), Vector2(0.0, float((pecas["cta"] as Dictionary)["rotulo_desce"])), "cta apertado desce rotulo_desce")
	assert_eq(UiHelpers.deslocamento_rotulo("apertado", "cta").y, 4.0, "cta desce 4 px")
	for repouso in ["normal", "desligado", "foco"]:
		assert_eq(UiHelpers.deslocamento_rotulo(repouso), Vector2.ZERO, "%s: rotulo no repouso (0)" % repouso)
	var botao: OpcoesBotao = add_child_autofree(OpcoesBotao.new())
	botao.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	assert_eq(botao._rotulo.position, Vector2.ZERO, "OpcoesBotao em repouso: rotulo em 0")
	botao._pressed = true
	botao._atualizar_visual()
	assert_eq(botao._rotulo.position, Vector2(0.0, 3.0), "OpcoesBotao apertado: rotulo desce 3 px")
	botao._pressed = false
	botao._atualizar_visual()
	assert_eq(botao._rotulo.position, Vector2(0.0, -passa), "OpcoesBotao solto: rotulo passa solta.passa px acima de 0")
	await wait_process_frames(80)
	assert_eq(botao._rotulo.position, Vector2.ZERO, "OpcoesBotao solto: rotulo assenta em 0 depois de solta.ms")


# C1532 [mutacao]: botao do kit apertado desce o rotulo rotulo_desce px e solto volta ao repouso; o puxador usa `aperta`
# ao arrastar (Q2); botao `desligado` nao anima. O tween avanca por quadros (nenhuma espera em tempo real).
func test_c1532_botao_apertado_desce_rotulo_solto_volta_puxador_aperta_e_desligado_nao_anima() -> void:
	var kit := UiHelpers.kit()
	var botao: OpcoesBotao = add_child_autofree(OpcoesBotao.new())
	botao.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	botao.tratar_evento(_toque_tela(true, botao.rect_botao().get_center()))
	assert_eq(botao._rotulo.position.y, float(kit.rotulo_desce("botao")), "C1532: botao pressionado desce o rotulo rotulo_desce px")
	botao.tratar_evento(_toque_tela(false, botao.rect_botao().get_center()))
	assert_eq(botao._rotulo.position.y, -1.0, "C1532: solto passa 1 px acima do repouso")
	await wait_process_frames(80)
	assert_eq(botao._rotulo.position, Vector2.ZERO, "C1532: solto volta exatamente ao repouso")
	# puxador: `aperta` ao arrastar (repouso do cursor muda com o valor; a posicao final e a do repouso)
	var cursor := Panel.new()
	add_child_autofree(cursor)
	var repouso := Vector2(50.0, 60.0)
	UiHelpers.animar_pressao(cursor, "apertado", "botao", repouso)
	assert_eq(cursor.position, repouso + Vector2(0.0, float(kit.rotulo_desce("botao"))), "C1532: puxador arrastando desce rotulo_desce px")
	UiHelpers.animar_pressao(cursor, "normal", "botao", repouso)
	await wait_process_frames(80)
	assert_eq(cursor.position, repouso, "C1532: puxador solto assenta no repouso")
	# desligado nao anima: nunca sai do repouso, nem apos ter sido apertado
	var rotulo := Label.new()
	add_child_autofree(rotulo)
	UiHelpers.animar_pressao(rotulo, "desligado")
	assert_eq(rotulo.position, Vector2.ZERO, "C1532: botao desligado nao anima (rotulo no repouso)")
	UiHelpers.animar_pressao(rotulo, "apertado")
	UiHelpers.animar_pressao(rotulo, "desligado")
	assert_eq(rotulo.position, Vector2.ZERO, "C1532: apertado -> desligado volta direto ao repouso, sem solta")


# C1679 [mutacao]: acessos de estilo do kit devolvem textura nao nula; `foco` difere do repouso; estado inexistente nao quebra
func test_c1679_estilo_linha_campo_e_aba_tem_textura_e_foco_difere_do_repouso() -> void:
	for estado in ["normal", "foco", "desligado", "apertado"]:
		assert_not_null(UiHelpers.estilo_linha(estado).texture, "C1679: linha %s com textura" % estado)
		assert_not_null(UiHelpers.estilo_campo(estado).texture, "C1679: campo %s com textura" % estado)
		assert_not_null(UiHelpers.estilo_aba(estado).texture, "C1679: aba %s com textura" % estado)
	assert_ne(UiHelpers.estilo_linha("foco").texture, UiHelpers.estilo_linha("normal").texture, "C1679: linha foco difere do repouso")
	assert_ne(UiHelpers.estilo_campo("foco").texture, UiHelpers.estilo_campo("normal").texture, "C1679: campo foco difere do repouso")
	assert_ne(UiHelpers.estilo_aba("foco").texture, UiHelpers.estilo_aba("normal").texture, "C1679: aba foco difere do repouso")
	assert_eq(UiHelpers.estilo_linha("inexistente").texture, UiHelpers.estilo_linha("normal").texture, "C1679: linha estado inexistente cai em normal")
	assert_eq(UiHelpers.estilo_campo("inexistente").texture, UiHelpers.estilo_campo("normal").texture, "C1679: campo estado inexistente cai em normal")
	assert_eq(UiHelpers.estilo_aba("inexistente").texture, UiHelpers.estilo_aba("normal").texture, "C1679: aba estado inexistente cai em normal")


# C1680 [mutacao]: estilos sobre a placa resolvem do ui.json (tamanho e cor do arquivo, nenhuma cor no codigo)
func test_c1680_estilos_da_placa_resolvem_do_ui_json_com_tamanho_e_cor_do_arquivo() -> void:
	var dados := JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/kit/ui.json")) as Dictionary
	var estilos := dados["estilos"] as Dictionary
	var nativo := int(((dados["fontes"] as Dictionary)["pixel"] as Dictionary)["nativo"])
	# valores hardcodados com origem: assets/ui/kit/ui.json (estilos.<nome>.escala e .cor)
	var esperado := {
		"placa": [1, "#3a1f10"],
		"placa_esq": [1, "#3a1f10"],
		"placa_sec": [1, "#7a5636"],
		"titulo_placa": [2, "#3a1f10"],
		"numero_placa": [3, "#3a1f10"],
	}
	for nome: String in esperado:
		var l: Label = autofree(UiHelpers.novo_label_placa("x", nome))
		var par: Array = esperado[nome]
		assert_not_null(l.label_settings, "C1680: %s com LabelSettings do kit" % nome)
		assert_eq(l.label_settings.font_size, int(par[0]) * nativo, "C1680: %s tamanho = escala x nativo do ui.json" % nome)
		assert_eq(l.label_settings.font_color, Color.html(par[1]), "C1680: %s cor hardcodada confere" % nome)
		assert_eq(l.label_settings.font_color, Color.html(String((estilos[nome] as Dictionary)["cor"])), "C1680: %s cor = a do ui.json" % nome)
	var esq: Label = autofree(UiHelpers.novo_label_placa("x", "placa_esq"))
	assert_eq(esq.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT, "C1680: placa_esq alinha a esquerda (alinha esq)")


# C1681 [mutacao]: "Ver politica" indisponivel usa exatamente `UiKit.cor_desligado`; disponivel mantem a cor normal
func test_c1681_ver_politica_indisponivel_usa_cor_desligado_do_kit() -> void:
	var kit := UiKit.padrao()
	var tela: PrivacidadeScreen = add_child_autofree(PrivacidadeScreen.new())
	var item := PrivacidadeScreen.Item.VER_POLITICA
	tela.configurar_ranking(true, "")
	assert_false(tela.item_habilitado(item), "fixture: sem URL a politica esta indisponivel")
	assert_eq(tela._botao_rotulos[item].label_settings.font_color, kit.cor_desligado("rotulo") as Color, "C1681: indisponivel = cor_desligado do kit")
	assert_ne(kit.cor_desligado("rotulo") as Color, kit.label_settings("rotulo").font_color, "fixture: cor desligada difere da normal")
	tela.configurar_ranking(true, "dev")
	assert_true(tela.item_habilitado(item), "fixture: ambiente dev tem URL")
	assert_eq(tela._botao_rotulos[item].label_settings.font_color, kit.label_settings("rotulo").font_color, "C1681: disponivel = cor normal do rotulo")


func _toque_tela(pressionado: bool, pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = pressionado
	ev.position = pos
	return ev


func test_novo_label_alinhamento_explicito_das_opcoes() -> void:
	var esq: Label = autofree(UiHelpers.novo_label("Music", UiHelpers.FONTE_NATIVO, 1, HORIZONTAL_ALIGNMENT_LEFT))
	var dir: Label = autofree(UiHelpers.novo_label("", UiHelpers.FONTE_NATIVO, 1, HORIZONTAL_ALIGNMENT_RIGHT))
	assert_eq(esq.horizontal_alignment, HORIZONTAL_ALIGNMENT_LEFT)
	assert_eq(dir.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	assert_eq(esq.get_theme_font_size("font_size"), 27)
	assert_eq(esq.get_theme_constant("outline_size"), 1)


const USER_KIT_SEM_PUXADOR := "user://ui_helpers_kit_sem_puxador.json"


func after_each() -> void:
	if FileAccess.file_exists(USER_KIT_SEM_PUXADOR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_KIT_SEM_PUXADOR))


## Kit igual ao embarcado, sem o icone `puxador` (o PNG faltando = lista de texturas vazia).
func _kit_sem_puxador() -> UiKit:
	var dados: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(UiKit.CAMINHO_PADRAO))
	(dados["icones"] as Dictionary).erase("puxador")
	var arq := FileAccess.open(USER_KIT_SEM_PUXADOR, FileAccess.WRITE)
	arq.store_string(JSON.stringify(dados))
	arq.close()
	return UiKit.carregar(USER_KIT_SEM_PUXADOR, "res://assets/ui/kit/")


func test_estilo_cursor_com_o_kit_real_tem_a_textura_do_puxador() -> void:
	var s := UiHelpers.estilo_cursor()
	assert_not_null(s.texture, "estilo_cursor com o kit real traz a textura do puxador")
	assert_eq(s.texture.resource_path, "res://assets/ui/kit/icone-puxador.png", "textura = icone-puxador.png do kit")


func test_estilo_cursor_sem_o_icone_puxador_devolve_estilo_sem_textura_e_sem_erro() -> void:
	var kit := _kit_sem_puxador()
	assert_true(kit.ok, "kit sem puxador carrega: %s" % kit.erro)
	assert_eq(kit.icone_texturas("puxador").size(), 0, "fixture: kit sem texturas do puxador")
	var s := UiHelpers.estilo_cursor(false, kit)
	assert_not_null(s, "estilo devolvido mesmo sem o icone")
	assert_null(s.texture, "sem o icone `puxador` o estilo fica sem textura (sem crash)")
