extends GutTest

# Cenarios C1023-C1025 (f563 T2): funcoes puras de MusicRules, sem cena nem AudioServer.


func test_c1023_clip_para_estagio_clamp() -> void:
	# Abaixo da faixa (-1) e no inicio (0) caem em e0.
	assert_eq(MusicRules.clip_para_estagio(-1), 0, "clip_para_estagio: -1 deve virar 0")
	assert_eq(MusicRules.clip_para_estagio(0), 0, "clip_para_estagio: 0 deve virar 0")
	# Dentro da faixa e identidade.
	assert_eq(MusicRules.clip_para_estagio(1), 1, "clip_para_estagio: 1 deve ficar 1")
	assert_eq(MusicRules.clip_para_estagio(2), 2, "clip_para_estagio: 2 deve ficar 2")
	assert_eq(MusicRules.clip_para_estagio(3), 3, "clip_para_estagio: 3 deve ficar 3")
	# Pos-e3 mantem e3 (nunca indice fora do AudioStreamInteractive).
	assert_eq(MusicRules.clip_para_estagio(4), 3, "clip_para_estagio: 4 deve virar 3 (pos-e3 mantem e3)")
	assert_eq(MusicRules.clip_para_estagio(99), 3, "clip_para_estagio: 99 deve virar 3 (pos-e3 mantem e3)")


func test_c1024_db_alvo_combinacoes() -> void:
	# Com foco e sem pausa: 0 dB.
	assert_eq(MusicRules.db_alvo(false, false), 0.0, "db_alvo: sem pausa e com foco deve ser 0.0")
	# Com foco e pausado: -12 dB.
	assert_eq(MusicRules.db_alvo(true, false), -12.0, "db_alvo: pausado com foco deve ser -12.0")
	# Sem foco: silencio, pausado ou nao.
	assert_true(MusicRules.db_alvo(false, true) <= -80.0, "db_alvo: sem foco e nao pausado deve ser silencio")
	assert_true(MusicRules.db_alvo(true, true) <= -80.0, "db_alvo: sem foco e pausado deve ser silencio")
	# Constante exata da atenuacao.
	assert_eq(MusicRules.ATENUACAO_PAUSA_DB, -12.0, "ATENUACAO_PAUSA_DB deve ser exatamente -12.0")


func test_c1025_constantes_de_fade() -> void:
	assert_eq(MusicRules.DURACAO_FADE_PAUSA, 0.15, "DURACAO_FADE_PAUSA deve ser 0.15")
	assert_true(MusicRules.DURACAO_CROSSFADE >= 0.25, "DURACAO_CROSSFADE deve ser >= 0.25 (faixa 6.3)")
	assert_true(MusicRules.DURACAO_CROSSFADE <= 0.50, "DURACAO_CROSSFADE deve ser <= 0.50 (faixa 6.3)")
