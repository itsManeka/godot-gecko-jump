extends GutTest

# f774 T4: efeito do relogio no Fundo e na Nevoa (D1 = A): tinta fria de palette.gpl com fade linear de 0,3 s e deriva
# das particulas a fator_scroll() vezes. O tempo e dirigido a mao (avancar_tinta/avancar_particulas), sem esperar frames.
const LARGURA := 360
const ALTURA := 640
const PALETA := "res://assets/src/palette.gpl"
const EPS := 0.0001
var _fundo: Fundo


func before_each() -> void:
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	get_tree().paused = false
	Global.platforms = []
	Global.iniciado = false


func _spawn_fundo() -> Fundo:
	var sv := SubViewport.new()
	sv.size = Vector2i(LARGURA, ALTURA)
	add_child_autofree(sv)
	var fundo := Fundo.new()
	sv.add_child(fundo)
	await wait_process_frames(1)
	fundo.set_process(false)
	_fundo = fundo
	return fundo


# Cor (r, g, b) da linha `nome` do palette.gpl
func _cor_da_paleta(nome: String) -> Color:
	for linha in FileAccess.get_file_as_string(PALETA).split("\n"):
		var partes := linha.strip_edges().split("\t")
		if partes.size() == 2 and partes[1] == nome:
			var rgb := partes[0].split(" ", false)
			return Color8(int(rgb[0]), int(rgb[1]), int(rgb[2]))
	return Color.MAGENTA


func test_sem_relogio_a_tinta_e_zero_e_o_fundo_fica_branco() -> void:
	var fundo := await _spawn_fundo()
	fundo.avancar_tinta(1.0)
	assert_eq(fundo.tinta_relogio(), 0.0, "sem relogio a tinta fica em 0")
	assert_eq(fundo.cor_tinta(), Color.WHITE, "sem relogio nenhum sprite do fundo e tingido")
	assert_eq(fundo.ceu().modulate, Color(1, 1, 1, 1), "o ceu do bioma ativo segue branco opaco")


func test_c1986_fade_de_0_3_s_linear_liga_e_desliga() -> void:
	var fundo := await _spawn_fundo()
	assert_eq(Fundo.DURACAO_FADE_TINTA, 0.3, "C1986: a duracao do fade e 0,3 s")
	fundo.definir_relogio(true)
	fundo.avancar_tinta(0.15)
	assert_almost_eq(fundo.tinta_relogio(), 0.5, EPS, "C1986: em 0,15 s a tinta vale 0,5")
	fundo.avancar_tinta(0.15)
	assert_almost_eq(fundo.tinta_relogio(), 1.0, EPS, "C1986: em 0,3 s a tinta vale 1,0")
	fundo.avancar_tinta(5.0)
	assert_eq(fundo.tinta_relogio(), 1.0, "C1986: depois de 0,3 s a tinta nao passa de 1")
	fundo.definir_relogio(false)
	fundo.avancar_tinta(0.15)
	assert_almost_eq(fundo.tinta_relogio(), 0.5, EPS, "C1986: desligar desce 1 -> 0,5 em 0,15 s")
	fundo.avancar_tinta(0.15)
	assert_almost_eq(fundo.tinta_relogio(), 0.0, EPS, "C1986: desligar chega a 0 em 0,3 s")
	fundo.avancar_tinta(5.0)
	assert_eq(fundo.tinta_relogio(), 0.0, "C1986: depois de 0,3 s a tinta nao passa de 0")


func test_c1987_fade_congela_na_pausa_e_religar_parte_do_valor_atual() -> void:
	var fundo := await _spawn_fundo()
	fundo.definir_relogio(true)
	fundo.avancar_tinta(0.09)
	var antes: float = fundo.tinta_relogio()
	assert_almost_eq(antes, 0.3, EPS, "fixture: 0,09 s de fade = 0,3")
	fundo.avancar_tinta(0.0)
	assert_eq(fundo.tinta_relogio(), antes, "C1987: delta 0 congela a tinta")
	get_tree().paused = true
	fundo.avancar_tinta(0.1)
	assert_eq(fundo.tinta_relogio(), antes, "C1987: com a arvore pausada a tinta fica no valor do instante")
	get_tree().paused = false
	fundo.avancar_tinta(0.03)
	assert_almost_eq(fundo.tinta_relogio(), 0.4, EPS, "C1987: despausar retoma dali (0,3 + 0,1)")
	# religar no meio do fade de saida: parte do valor atual, sem salto
	fundo.definir_relogio(false)
	fundo.avancar_tinta(0.06)
	var meio: float = fundo.tinta_relogio()
	assert_almost_eq(meio, 0.2, EPS, "fixture: o fade de saida desceu 0,2")
	fundo.definir_relogio(true)
	assert_eq(fundo.tinta_relogio(), meio, "C1987: religar nao salta a tinta")
	fundo.avancar_tinta(0.03)
	assert_almost_eq(fundo.tinta_relogio(), meio + 0.1, EPS, "C1987: religar sobe a partir do valor atual")


func test_c1988_particulas_derivam_a_fator_scroll_vezes_a_velocidade() -> void:
	var fundo := await _spawn_fundo()
	Global.iniciado = true
	var bases: Array = fundo._particulas_base[0]
	bases[0] = Vector3(100.0, 100.0, 1.0)
	fundo.avancar_particulas(1.0)
	var y_normal: float = (fundo.particulas(0)[0] as Sprite2D).position.y
	assert_almost_eq(y_normal, 100.0 + Fundo.VELOCIDADE_PARTICULA, 0.01, "C1988: sem relogio a deriva e a normal (8 px em 1 s)")
	fundo.definir_relogio(true, 0.5)
	assert_eq(fundo.fator_deriva(), 0.5, "C1988: o fator do relogio vira o multiplicador da deriva")
	fundo.avancar_particulas(1.0)
	var y_lento: float = (fundo.particulas(0)[0] as Sprite2D).position.y
	assert_almost_eq(y_lento - y_normal, 0.5 * Fundo.VELOCIDADE_PARTICULA, 0.01, "C1988: com 0,5 o deslocamento de 1 s e metade do normal")
	fundo.definir_relogio(false, 0.5)
	assert_eq(fundo.fator_deriva(), 1.0, "C1988: desligado a deriva volta a normal")
	fundo.avancar_particulas(1.0)
	var y_volta: float = (fundo.particulas(0)[0] as Sprite2D).position.y
	assert_almost_eq(y_volta - y_lento, Fundo.VELOCIDADE_PARTICULA, 0.01, "C1988: desligado o deslocamento de 1 s volta a 8 px")


func test_c1989_so_fundo_e_nevoa_recebem_a_tinta_da_paleta_e_plataforma_e_gecko_nao() -> void:
	var fundo := await _spawn_fundo()
	var nevoa := Nevoa.new()
	nevoa.fundo = fundo
	fundo.get_parent().add_child(nevoa)
	nevoa.set_process(false)
	var plataforma := load("res://scenes/Platform.tscn").instantiate() as Platform
	fundo.get_parent().add_child(plataforma)
	var jogador: CharacterBody2D = load("res://scenes/Player.tscn").instantiate() as CharacterBody2D
	fundo.get_parent().add_child(jogador)
	await wait_process_frames(1)
	var plat_modulate: Color = plataforma.modulate
	var jog_modulate: Color = jogador.modulate
	var jog_cor: int = int(jogador.get("color"))
	var alfa_fundo: float = fundo.ceu().modulate.a
	fundo.definir_relogio(true, 0.5)
	fundo.avancar_tinta(1.0)
	nevoa.atualizar()
	var tinta: Color = _cor_da_paleta("nevoa_brilho")
	assert_ne(tinta, Color.MAGENTA, "fixture: nevoa_brilho existe no palette.gpl")
	assert_eq(Fundo.TINTA_RELOGIO, tinta, "C1989: a cor da tinta e a de palette.gpl (nevoa_brilho)")
	var ceu: Color = fundo.ceu().modulate
	assert_eq(Color(ceu.r, ceu.g, ceu.b), tinta, "C1989: o ceu do Fundo recebe a tinta")
	assert_eq(ceu.a, alfa_fundo, "C1989: a tinta nao mexe no alfa do crossfade")
	for sprite: Sprite2D in fundo.particulas(0):
		assert_eq(Color(sprite.modulate.r, sprite.modulate.g, sprite.modulate.b), tinta, "C1989: a particula do Fundo recebe a tinta")
	var grupo: Color = nevoa.grupos()[fundo.bioma].modulate
	assert_eq(Color(grupo.r, grupo.g, grupo.b), tinta, "C1989: a Nevoa recebe a tinta")
	assert_eq(plataforma.modulate, plat_modulate, "C1989: Platform.modulate inalterado")
	assert_eq(jogador.modulate, jog_modulate, "C1989: Player.modulate inalterado")
	assert_eq(int(jogador.get("color")), jog_cor, "C1989: Player.color inalterado")
