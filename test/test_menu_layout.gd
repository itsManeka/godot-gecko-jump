extends GutTest

# MenuLayout (telas/menu.yaml da esteira, f751 T2; ordem Logo/Modo/Play/Opcoes/Ranking/card/Remover): retangulos literais
# da tabela (nunca recalculados pela formula no teste) nas 6 variantes de safe area. O card (296x84) e o slot Remover (E8)
# ficam relativos ao FIM da safe area (card em base-168, Remover em base-76); o resto, relativo ao Play.

const VARIANTES: Array = [
	# 360x640 sem entalhe (play_top 260, o y do menu.yaml)
	{
		"nome": "360x640",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 0.0, 360.0, 640.0),
		"logo": Rect2(24.0, 44.0, 312.0, 128.0),
		"modo": Rect2(32.0, 196.0, 296.0, 52.0),
		"play": Rect2(32.0, 260.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 344.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 408.0, 296.0, 52.0),
		"remover": Rect2(32.0, 564.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 472.0, 296.0, 84.0),
		"last": Rect2(40.0, 487.0, 280.0, 27.0),
		"best": Rect2(40.0, 514.0, 280.0, 27.0),
	},
	# 360x640 com entalhe padrao (s_top 40, s_bottom 12; play_top 248)
	{
		"nome": "360x640 entalhe",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 40.0, 360.0, 588.0),
		"logo": Rect2(24.0, 44.0, 312.0, 128.0),
		"modo": Rect2(32.0, 184.0, 296.0, 52.0),
		"play": Rect2(32.0, 248.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 332.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 396.0, 296.0, 52.0),
		"remover": Rect2(32.0, 552.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 460.0, 296.0, 84.0),
		"last": Rect2(40.0, 475.0, 280.0, 27.0),
		"best": Rect2(40.0, 502.0, 280.0, 27.0),
	},
	# 360x640 com entalhe extremo (s_top 60, s_bottom 0; play_top 260; o Logo encosta no topo e o vao ate o Modo e 8)
	{
		"nome": "360x640 entalhe extremo",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 60.0, 360.0, 580.0),
		"logo": Rect2(24.0, 60.0, 312.0, 128.0),
		"modo": Rect2(32.0, 196.0, 296.0, 52.0),
		"play": Rect2(32.0, 260.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 344.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 408.0, 296.0, 52.0),
		"remover": Rect2(32.0, 564.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 472.0, 296.0, 84.0),
		"last": Rect2(40.0, 487.0, 280.0, 27.0),
		"best": Rect2(40.0, 514.0, 280.0, 27.0),
	},
	# 360x800 sem entalhe (play_top 364, Play centrado na safe area)
	{
		"nome": "360x800",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 0.0, 360.0, 800.0),
		"logo": Rect2(24.0, 44.0, 312.0, 128.0),
		"modo": Rect2(32.0, 300.0, 296.0, 52.0),
		"play": Rect2(32.0, 364.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 448.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 512.0, 296.0, 52.0),
		"remover": Rect2(32.0, 724.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 632.0, 296.0, 84.0),
		"last": Rect2(40.0, 647.0, 280.0, 27.0),
		"best": Rect2(40.0, 674.0, 280.0, 27.0),
	},
	# 360x800 com entalhe (s_top 40, s_bottom 12; play_top 378)
	{
		"nome": "360x800 entalhe",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 40.0, 360.0, 748.0),
		"logo": Rect2(24.0, 84.0, 312.0, 128.0),
		"modo": Rect2(32.0, 314.0, 296.0, 52.0),
		"play": Rect2(32.0, 378.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 462.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 526.0, 296.0, 52.0),
		"remover": Rect2(32.0, 712.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 620.0, 296.0, 84.0),
		"last": Rect2(40.0, 635.0, 280.0, 27.0),
		"best": Rect2(40.0, 662.0, 280.0, 27.0),
	},
	# 360x924 com entalhe (s_top 40, s_bottom 20; play_top 436)
	{
		"nome": "360x924 entalhe",
		"visivel": Vector2(360.0, 924.0),
		"safe": Rect2(0.0, 40.0, 360.0, 864.0),
		"logo": Rect2(24.0, 84.0, 312.0, 128.0),
		"modo": Rect2(32.0, 372.0, 296.0, 52.0),
		"play": Rect2(32.0, 436.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 520.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 584.0, 296.0, 52.0),
		"remover": Rect2(32.0, 828.0, 296.0, 52.0),
		"faixa": Rect2(32.0, 736.0, 296.0, 84.0),
		"last": Rect2(40.0, 751.0, 280.0, 27.0),
		"best": Rect2(40.0, 778.0, 280.0, 27.0),
	},
]


# C1111: cada retangulo da tabela revisada, nas 6 variantes de safe area.
func test_c1111_retangulos_literais_da_tabela_nas_6_variantes() -> void:
	assert_eq(VARIANTES.size(), 6, "6 variantes da spec")
	for v in VARIANTES:
		var vis: Vector2 = v["visivel"]
		var safe: Rect2 = v["safe"]
		var n: String = v["nome"]
		assert_eq(MenuLayout.logo(vis, safe), v["logo"], "%s: Logo" % n)
		assert_eq(MenuLayout.modo(vis, safe), v["modo"], "%s: Modo" % n)
		assert_eq(MenuLayout.play(vis, safe), v["play"], "%s: Play normal" % n)
		assert_eq(MenuLayout.play(vis, safe, true), v["play"], "%s: Play estendido" % n)
		assert_eq(MenuLayout.opcoes(vis, safe), v["opcoes"], "%s: Opcoes" % n)
		assert_eq(MenuLayout.slot_ranking(vis, safe), v["ranking"], "%s: slot Ranking" % n)
		assert_eq(MenuLayout.slot_remover(vis, safe), v["remover"], "%s: slot Remover" % n)
		assert_eq(MenuLayout.faixa_placar(vis, safe), v["faixa"], "%s: FaixaPlacar" % n)
		assert_eq(MenuLayout.last(vis, safe), v["last"], "%s: Last" % n)
		assert_eq(MenuLayout.best(vis, safe), v["best"], "%s: Best" % n)


# C1111: o bloco inteiro cabe na safe area nas 6 variantes (fim do card <= fim da safe area, Logo >= topo)
func test_c1111_bloco_cabe_na_safe_area_nas_6_variantes() -> void:
	for v in VARIANTES:
		var safe: Rect2 = v["safe"]
		var faixa: Rect2 = v["faixa"]
		assert_lte(faixa.end.y, safe.end.y, "%s: card dentro da safe area" % v["nome"])
		assert_gte((v["logo"] as Rect2).position.y, safe.position.y, "%s: Logo dentro da safe area" % v["nome"])


# C1111: x pela largura util (s_left deslocado): origem_x = s_left + floor((W_util - w) / 2)
func test_c1111_x_acompanha_a_largura_util_da_safe_area() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(40.0, 0.0, 320.0, 640.0)
	assert_eq(MenuLayout.play(vis, safe).position.x, 52.0, "Play 296 em W_util 320 com s_left 40")
	assert_eq(MenuLayout.logo(vis, safe).position.x, 44.0, "Logo 312 em W_util 320 com s_left 40")


# C1112: com U pequeno o Play nao sobe acima de s_top + 172 (cabe o Logo e o Modo acima dele)
func test_c1112_play_nao_sobe_acima_de_s_top_mais_172_com_u_pequeno() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(0.0, 100.0, 360.0, 300.0)
	assert_eq(MenuLayout.play(vis, safe).position.y, 272.0, "U = 300: Play em s_top + 172")
	assert_eq(MenuLayout.modo(vis, safe).position.y, 208.0, "Modo 64 px acima do Play")


# C1112 [mutacao]: em 360x640 o Play sobe ate o card caber (y 260 = 640 - 380, nao o centro 284); em 360x800 centra
func test_c1112_em_360x640_play_sobe_ate_o_card_caber_e_em_360x800_fica_centrado() -> void:
	var baixo := Vector2(360.0, 640.0)
	var safe_baixo := Rect2(0.0, 0.0, 360.0, 640.0)
	assert_eq(MenuLayout.play(baixo, safe_baixo).position.y, 260.0, "360x640: Play em y 260 (nao 284)")
	assert_lte(MenuLayout.faixa_placar(baixo, safe_baixo).end.y, 632.0, "360x640: card termina com 8 px de margem")
	var alto := Vector2(360.0, 800.0)
	assert_eq(MenuLayout.play(alto, Rect2(0.0, 0.0, 360.0, 800.0)).position.y, 364.0, "360x800: Play centrado (y 364)")


# C1112: Play 296x72 no normal e no estendido (Ja jogado hoje), mesma largura de Modo e Opcoes
func test_c1112_play_normal_e_estendido_296x72() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	assert_eq(MenuLayout.play(vis, safe).size, Vector2(296.0, 72.0), "Play normal")
	assert_eq(MenuLayout.play(vis, safe, true).size, Vector2(296.0, 72.0), "Play estendido")
	assert_eq(MenuLayout.modo(vis, safe).size.x, MenuLayout.play(vis, safe).size.x, "mesma largura do Modo")
	assert_eq(MenuLayout.opcoes(vis, safe).size.x, MenuLayout.play(vis, safe).size.x, "mesma largura do Opcoes")


# C1594 [mutacao]: Logo em y=44 na area util 360x640, largura 312 e altura = a do logo.png real (nao a constante antiga)
func test_c1594_logo_em_y44_largura_312_e_altura_real_do_png() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	var altura_png: float = float((load("res://assets/ui/logo.png") as Texture2D).get_height())
	var logo: Rect2 = MenuLayout.logo(vis, safe)
	assert_eq(logo.position.y, 44.0, "C1594: Logo em y=44")
	assert_eq(logo.size.x, 312.0, "C1594: Logo com 312 de largura")
	assert_eq(logo.size.y, altura_png, "C1594: altura do Logo = altura real do logo.png")


# C1597 [mutacao]: card 296x84 em base-168 (472 em 640, 632 em 800); o slot Remover (E8, Y_REMOVER) fica abaixo do card,
# dentro da safe area e sem intersecta-lo
func test_c1597_card_296x84_em_base_menos_168_e_slot_remover_fora_do_card() -> void:
	var casos: Array = [[Vector2(360.0, 640.0), 472.0], [Vector2(360.0, 800.0), 632.0]]
	for caso in casos:
		var vis: Vector2 = caso[0]
		var safe := Rect2(Vector2.ZERO, vis)
		var card: Rect2 = MenuLayout.faixa_placar(vis, safe)
		var remover: Rect2 = MenuLayout.slot_remover(vis, safe)
		assert_eq(card.size, Vector2(296.0, 84.0), "C1597: card 296x84 em %s" % vis)
		assert_eq(card.position.y, caso[1], "C1597: card em y=base-168 (%s)" % vis)
		assert_eq(remover.position.y, vis.y + MenuLayout.Y_REMOVER, "C1597: slot Remover em base+Y_REMOVER (%s)" % vis)
		assert_false(remover.intersects(card), "C1597: slot Remover nao intersecta o card (%s)" % vis)
		assert_true(safe.encloses(remover), "C1597: slot Remover dentro da safe area (%s)" % vis)
		assert_true(safe.encloses(card), "C1597: card dentro da safe area (%s)" % vis)


# C1599: logo/modo/play/opcoes/ranking/card dentro da safe area e sem sobreposicao, nas 6 variantes
func test_c1599_retangulos_dentro_da_safe_area_e_sem_sobreposicao_nas_variantes() -> void:
	for v in VARIANTES:
		var vis: Vector2 = v["visivel"]
		var safe: Rect2 = v["safe"]
		var rects: Dictionary = {
			"logo": MenuLayout.logo(vis, safe),
			"modo": MenuLayout.modo(vis, safe),
			"play": MenuLayout.play(vis, safe),
			"opcoes": MenuLayout.opcoes(vis, safe),
			"ranking": MenuLayout.slot_ranking(vis, safe),
			"card": MenuLayout.faixa_placar(vis, safe),
		}
		var nomes: Array = rects.keys()
		for i in range(nomes.size()):
			assert_true(safe.encloses(rects[nomes[i]]), "C1599: %s: %s dentro da safe area" % [v["nome"], nomes[i]])
			for j in range(i + 1, nomes.size()):
				assert_false((rects[nomes[i]] as Rect2).intersects(rects[nomes[j]]), "C1599: %s: %s x %s disjuntos" % [v["nome"], nomes[i], nomes[j]])
