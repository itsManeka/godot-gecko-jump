extends GutTest

# MenuLayout (spec 5.3 da direcao de arte, ordem Logo/Modo/Play/Opcoes/slots/card): retangulos literais da tabela
# (nunca recalculados pela formula no teste) nas 6 variantes de safe area.

const VARIANTES: Array = [
	# 360x640 sem entalhe (play_top 272)
	{
		"nome": "360x640",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 0.0, 360.0, 640.0),
		"logo": Rect2(24.0, 34.0, 312.0, 128.0),
		"modo": Rect2(32.0, 208.0, 296.0, 52.0),
		"play": Rect2(32.0, 272.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 356.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 420.0, 296.0, 52.0),
		"remover": Rect2(32.0, 484.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 548.0, 328.0, 84.0),
		"last": Rect2(24.0, 554.0, 312.0, 34.0),
		"best": Rect2(24.0, 592.0, 312.0, 34.0),
	},
	# 360x640 com entalhe padrao (s_top 40, s_bottom 12; play_top 260)
	{
		"nome": "360x640 entalhe",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 40.0, 360.0, 588.0),
		"logo": Rect2(24.0, 48.0, 312.0, 128.0),
		"modo": Rect2(32.0, 196.0, 296.0, 52.0),
		"play": Rect2(32.0, 260.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 344.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 408.0, 296.0, 52.0),
		"remover": Rect2(32.0, 472.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 536.0, 328.0, 84.0),
		"last": Rect2(24.0, 542.0, 312.0, 34.0),
		"best": Rect2(24.0, 580.0, 312.0, 34.0),
	},
	# 360x640 com entalhe extremo (s_top 60, s_bottom 0; play_top 272)
	{
		"nome": "360x640 entalhe extremo",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 60.0, 360.0, 580.0),
		"logo": Rect2(24.0, 64.0, 312.0, 128.0),
		"modo": Rect2(32.0, 208.0, 296.0, 52.0),
		"play": Rect2(32.0, 272.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 356.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 420.0, 296.0, 52.0),
		"remover": Rect2(32.0, 484.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 548.0, 328.0, 84.0),
		"last": Rect2(24.0, 554.0, 312.0, 34.0),
		"best": Rect2(24.0, 592.0, 312.0, 34.0),
	},
	# 360x800 sem entalhe (play_top 364, Play centrado na safe area)
	{
		"nome": "360x800",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 0.0, 360.0, 800.0),
		"logo": Rect2(24.0, 80.0, 312.0, 128.0),
		"modo": Rect2(32.0, 300.0, 296.0, 52.0),
		"play": Rect2(32.0, 364.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 448.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 512.0, 296.0, 52.0),
		"remover": Rect2(32.0, 576.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 640.0, 328.0, 84.0),
		"last": Rect2(24.0, 646.0, 312.0, 34.0),
		"best": Rect2(24.0, 684.0, 312.0, 34.0),
	},
	# 360x800 com entalhe (s_top 40, s_bottom 12; play_top 378)
	{
		"nome": "360x800 entalhe",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 40.0, 360.0, 748.0),
		"logo": Rect2(24.0, 107.0, 312.0, 128.0),
		"modo": Rect2(32.0, 314.0, 296.0, 52.0),
		"play": Rect2(32.0, 378.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 462.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 526.0, 296.0, 52.0),
		"remover": Rect2(32.0, 590.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 654.0, 328.0, 84.0),
		"last": Rect2(24.0, 660.0, 312.0, 34.0),
		"best": Rect2(24.0, 698.0, 312.0, 34.0),
	},
	# 360x924 com entalhe (s_top 40, s_bottom 20; play_top 436)
	{
		"nome": "360x924 entalhe",
		"visivel": Vector2(360.0, 924.0),
		"safe": Rect2(0.0, 40.0, 360.0, 864.0),
		"logo": Rect2(24.0, 136.0, 312.0, 128.0),
		"modo": Rect2(32.0, 372.0, 296.0, 52.0),
		"play": Rect2(32.0, 436.0, 296.0, 72.0),
		"opcoes": Rect2(32.0, 520.0, 296.0, 52.0),
		"ranking": Rect2(32.0, 584.0, 296.0, 52.0),
		"remover": Rect2(32.0, 648.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 712.0, 328.0, 84.0),
		"last": Rect2(24.0, 718.0, 312.0, 34.0),
		"best": Rect2(24.0, 756.0, 312.0, 34.0),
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


# C1112 [mutacao]: em 360x640 o Play sobe ate o card caber com 8 px de margem (y 272, nao o centro 284); em 360x800 centra
func test_c1112_em_360x640_play_sobe_ate_o_card_caber_e_em_360x800_fica_centrado() -> void:
	var baixo := Vector2(360.0, 640.0)
	var safe_baixo := Rect2(0.0, 0.0, 360.0, 640.0)
	assert_eq(MenuLayout.play(baixo, safe_baixo).position.y, 272.0, "360x640: Play em y 272 (nao 284)")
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
