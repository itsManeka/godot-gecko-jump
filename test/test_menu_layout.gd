extends GutTest

# MenuLayout (spec 5.3 da direcao de arte): retangulos do bloco unificado de H_BLOCO = 556 px, valores literais da tabela
# (nunca recalculados pela formula no teste) nas 6 variantes de safe area da spec.

# [visivel, safe, logo, play, play_estendido, modo, faixa, last, best, opcoes, ranking, remover]
const VARIANTES: Array = [
	# 360x640 sem entalhe (y0 = 42)
	{
		"nome": "360x640",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 0.0, 360.0, 640.0),
		"logo": Rect2(24.0, 42.0, 312.0, 96.0),
		"play": Rect2(56.0, 158.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 158.0, 296.0, 72.0),
		"modo": Rect2(32.0, 246.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 314.0, 328.0, 84.0),
		"last": Rect2(24.0, 320.0, 312.0, 34.0),
		"best": Rect2(24.0, 358.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 418.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 482.0, 264.0, 52.0),
		"remover": Rect2(32.0, 546.0, 296.0, 52.0),
	},
	# 360x640 com entalhe padrao (s_top 40, s_bottom 12; y0 = 56)
	{
		"nome": "360x640 entalhe",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 40.0, 360.0, 588.0),
		"logo": Rect2(24.0, 56.0, 312.0, 96.0),
		"play": Rect2(56.0, 172.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 172.0, 296.0, 72.0),
		"modo": Rect2(32.0, 260.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 328.0, 328.0, 84.0),
		"last": Rect2(24.0, 334.0, 312.0, 34.0),
		"best": Rect2(24.0, 372.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 432.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 496.0, 264.0, 52.0),
		"remover": Rect2(32.0, 560.0, 296.0, 52.0),
	},
	# 360x640 com entalhe extremo (s_top 60, s_bottom 0; y0 = 72)
	{
		"nome": "360x640 entalhe extremo",
		"visivel": Vector2(360.0, 640.0),
		"safe": Rect2(0.0, 60.0, 360.0, 580.0),
		"logo": Rect2(24.0, 72.0, 312.0, 96.0),
		"play": Rect2(56.0, 188.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 188.0, 296.0, 72.0),
		"modo": Rect2(32.0, 276.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 344.0, 328.0, 84.0),
		"last": Rect2(24.0, 350.0, 312.0, 34.0),
		"best": Rect2(24.0, 388.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 448.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 512.0, 264.0, 52.0),
		"remover": Rect2(32.0, 576.0, 296.0, 52.0),
	},
	# 360x800 sem entalhe (y0 = 122)
	{
		"nome": "360x800",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 0.0, 360.0, 800.0),
		"logo": Rect2(24.0, 122.0, 312.0, 96.0),
		"play": Rect2(56.0, 238.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 238.0, 296.0, 72.0),
		"modo": Rect2(32.0, 326.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 394.0, 328.0, 84.0),
		"last": Rect2(24.0, 400.0, 312.0, 34.0),
		"best": Rect2(24.0, 438.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 498.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 562.0, 264.0, 52.0),
		"remover": Rect2(32.0, 626.0, 296.0, 52.0),
	},
	# 360x800 com entalhe (s_top 40, s_bottom 12; y0 = 136)
	{
		"nome": "360x800 entalhe",
		"visivel": Vector2(360.0, 800.0),
		"safe": Rect2(0.0, 40.0, 360.0, 748.0),
		"logo": Rect2(24.0, 136.0, 312.0, 96.0),
		"play": Rect2(56.0, 252.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 252.0, 296.0, 72.0),
		"modo": Rect2(32.0, 340.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 408.0, 328.0, 84.0),
		"last": Rect2(24.0, 414.0, 312.0, 34.0),
		"best": Rect2(24.0, 452.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 512.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 576.0, 264.0, 52.0),
		"remover": Rect2(32.0, 640.0, 296.0, 52.0),
	},
	# 360x924 com entalhe (s_top 40, s_bottom 20; y0 = 194)
	{
		"nome": "360x924 entalhe",
		"visivel": Vector2(360.0, 924.0),
		"safe": Rect2(0.0, 40.0, 360.0, 864.0),
		"logo": Rect2(24.0, 194.0, 312.0, 96.0),
		"play": Rect2(56.0, 310.0, 248.0, 72.0),
		"play_estendido": Rect2(32.0, 310.0, 296.0, 72.0),
		"modo": Rect2(32.0, 398.0, 296.0, 52.0),
		"faixa": Rect2(16.0, 466.0, 328.0, 84.0),
		"last": Rect2(24.0, 472.0, 312.0, 34.0),
		"best": Rect2(24.0, 510.0, 312.0, 34.0),
		"opcoes": Rect2(48.0, 570.0, 264.0, 52.0),
		"ranking": Rect2(48.0, 634.0, 264.0, 52.0),
		"remover": Rect2(32.0, 698.0, 296.0, 52.0),
	},
]


# C1111: cada retangulo da tabela 5.3, nas 6 variantes de safe area.
func test_c1111_retangulos_literais_da_tabela_nas_6_variantes() -> void:
	assert_eq(VARIANTES.size(), 6, "6 variantes da spec")
	for v in VARIANTES:
		var vis: Vector2 = v["visivel"]
		var safe: Rect2 = v["safe"]
		var n: String = v["nome"]
		assert_eq(MenuLayout.logo(vis, safe), v["logo"], "%s: Logo" % n)
		assert_eq(MenuLayout.play(vis, safe), v["play"], "%s: Play normal" % n)
		assert_eq(MenuLayout.play(vis, safe, true), v["play_estendido"], "%s: Play estendido" % n)
		assert_eq(MenuLayout.modo(vis, safe), v["modo"], "%s: Modo" % n)
		assert_eq(MenuLayout.faixa_placar(vis, safe), v["faixa"], "%s: FaixaPlacar" % n)
		assert_eq(MenuLayout.last(vis, safe), v["last"], "%s: Last" % n)
		assert_eq(MenuLayout.best(vis, safe), v["best"], "%s: Best" % n)
		assert_eq(MenuLayout.opcoes(vis, safe), v["opcoes"], "%s: Opcoes" % n)
		assert_eq(MenuLayout.slot_ranking(vis, safe), v["ranking"], "%s: slot Ranking" % n)
		assert_eq(MenuLayout.slot_remover(vis, safe), v["remover"], "%s: slot Remover" % n)


# C1111: o bloco inteiro cabe na safe area nas 6 variantes (fim do slot Remover <= fim da safe area)
func test_c1111_bloco_cabe_na_safe_area_nas_6_variantes() -> void:
	for v in VARIANTES:
		var safe: Rect2 = v["safe"]
		var remover: Rect2 = v["remover"]
		assert_lte(remover.end.y, safe.end.y, "%s: Remover dentro da safe area" % v["nome"])
		assert_gte((v["logo"] as Rect2).position.y, safe.position.y, "%s: Logo dentro da safe area" % v["nome"])


# C1111: x pela largura util (s_left deslocado): origem_x = s_left + floor((W_util - w) / 2)
func test_c1111_x_acompanha_a_largura_util_da_safe_area() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(40.0, 0.0, 320.0, 640.0)
	assert_eq(MenuLayout.play(vis, safe).position.x, 76.0, "Play 248 em W_util 320 com s_left 40")
	assert_eq(MenuLayout.logo(vis, safe).position.x, 44.0, "Logo 312 em W_util 320 com s_left 40")


# C1112 [mutacao]: com U < 556 a origem nao sobe acima de s_top (clamp de max)
func test_c1112_origem_nao_sobe_acima_do_topo_da_safe_area_com_u_pequeno() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(0.0, 100.0, 360.0, 300.0)
	assert_eq(MenuLayout.origem_y(vis, safe), 100.0, "U = 300: y0 = s_top")
	assert_eq(MenuLayout.play(vis, safe).position.y, 216.0, "Play em s_top + 116")


# C1112: Play 248x72 no normal e 296x72 no estendido (Ja jogado hoje)
func test_c1112_play_normal_248x72_e_estendido_296x72() -> void:
	var vis := Vector2(360.0, 640.0)
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	assert_eq(MenuLayout.play(vis, safe).size, Vector2(248.0, 72.0), "Play normal")
	assert_eq(MenuLayout.play(vis, safe, true).size, Vector2(296.0, 72.0), "Play estendido")
