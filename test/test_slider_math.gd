extends GutTest

# Matematica pura do slider de volume (SliderMath): posicao -> valor, passo de teclado e rotulo.
# Trilho do `opcoes.yaml`: x 48..312 (264 de largura).


# C1688 [mutacao]: x do toque -> 0..100 no trilho novo (48..312)
func test_c1688_x_48_vale_0_x_312_vale_100_e_x_180_vale_50() -> void:
	assert_eq(SliderMath.valor_de_x(48.0), 0, "C1688: x = 48 (borda esquerda da trilha) vale 0")
	assert_eq(SliderMath.valor_de_x(312.0), 100, "C1688: x = 312 (borda direita da trilha) vale 100")
	assert_eq(SliderMath.valor_de_x(180.0), 50, "C1688: x = 180 (meio da trilha) vale 50")
	assert_eq(SliderMath.valor_de_x(114.0), 25, "C1688: x = 114 (1/4 da trilha) vale 25")


func test_c196_x_fora_da_trilha_fica_limitado() -> void:
	assert_eq(SliderMath.valor_de_x(-80.0), 0, "x < 48 vale 0")
	assert_eq(SliderMath.valor_de_x(1000.0), 100, "x > 312 vale 100")


# C1688: fora da trilha (dentro da area de toque, que vai de 16 a 344) satura em 0/100, nunca negativo nem acima de 100
func test_c1688_fora_do_trilho_dentro_da_area_de_toque_satura_em_0_e_100() -> void:
	assert_eq(SliderMath.valor_de_x(47.0), 0, "C1688: x = 47 continua em 0 (limitado)")
	assert_eq(SliderMath.valor_de_x(16.0), 0, "C1688: x = 16 (borda esquerda da area de toque) vale 0")
	assert_eq(SliderMath.valor_de_x(313.0), 100, "C1688: x = 313 continua em 100 (limitado)")
	assert_eq(SliderMath.valor_de_x(344.0), 100, "C1688: x = 344 (borda direita da area de toque) vale 100")
	assert_eq(SliderMath.x_do_valor(0), 48.0, "C1688: valor 0 no x 48.0")
	assert_eq(SliderMath.x_do_valor(100), 312.0, "C1688: valor 100 no x 312.0")
	assert_eq(SliderMath.X_MIN + SliderMath.LARGURA_TRILHA + SliderMath.X_MIN, 360.0, "C1688: margens simetricas somam 360")


func test_c197_passo_de_teclado_de_5_limitado_em_0_e_100() -> void:
	assert_eq(SliderMath.passo(97, 1), 100, "97 + 5 limita em 100")
	assert_eq(SliderMath.passo(3, -1), 0, "3 - 5 limita em 0")
	assert_eq(SliderMath.passo(50, 1), 55, "50 + 5 = 55")
	assert_eq(SliderMath.passo(50, -1), 45, "50 - 5 = 45")


func test_c198_rotulo_mudo_em_0_e_percentual_nos_demais() -> void:
	assert_eq(SliderMath.rotulo(0), "mudo", "0 vale mudo")
	assert_eq(SliderMath.rotulo(1), "1%", "1 vale 1%")
	assert_eq(SliderMath.rotulo(100), "100%", "100 vale 100%")


func test_x_do_valor_e_inverso_de_valor_de_x_nas_pontas_e_no_meio() -> void:
	assert_eq(SliderMath.x_do_valor(0), 48.0, "valor 0 no x 48")
	assert_eq(SliderMath.x_do_valor(100), 312.0, "valor 100 no x 312")
	assert_eq(SliderMath.x_do_valor(50), 180.0, "valor 50 no x 180")
