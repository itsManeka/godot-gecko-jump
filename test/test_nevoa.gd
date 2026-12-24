extends GutTest

# f619 T2: cena Nevoa (visibilidade, input, ordem, fiacao ao gecko, deslize e loop). Nenhum literal do regime aqui: os
# esperados saem das constantes de NevoaRegime / de NevoaRegra. A textura do teste e gerada em memoria (nao depende do
# asset final); a largura dela e um multiplo exato da velocidade de deslize, entao o periodo cabe em passos de 1 s.
const STAGE := "res://scenes/Stage.tscn"
const ALTURA := 640.0
const EPS := 0.0001
# Fixtures da nuvem (f749 T4): periodo e altura da definicao em memoria, como no JSON da base
const PERIODO: int = 360
const ALTURA_FAIXA: int = 80
const ARQUIVOS_SEM_LITERAL: Array[String] = [
	"res://scenes/Nevoa.gd",
	"res://scripts/NevoaRegra.gd",
]
# Numeros do regime da nuvem que so podem existir no JSON da base e em NevoaRegime (velocidades, periodo, alturas antigas e novas)
const LITERAIS_DO_REGIME: Array[float] = [6.0, 14.0, 360.0, 80.0, 12.0, 24.0]
var _sv: SubViewport
var _stage: Node
var _nevoa: Nevoa
var _jogador: Node2D


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	get_tree().paused = false
	Global.iniciado = false
	Global.sem_derrota = false
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	Global.platforms = []


func _textura_teste(largura: int) -> Texture2D:
	var imagem := Image.create(largura, 1, false, Image.FORMAT_RGBA8)
	imagem.fill(Color(1.0, 1.0, 1.0, 0.0))
	return ImageTexture.create_from_image(imagem)


# Faixas de fixture (velocidade e periodo vem da definicao, como no JSON): 1 por velocidade
func _faixas_teste(velocidades: Array[float]) -> Array:
	var definicao: Array = []
	for v in velocidades:
		definicao.append({"arquivo": "fixture.png", "velocidade": v, "altura": ALTURA_FAIXA, "periodo": PERIODO})
	return definicao


# Nevoa avulsa num SubViewport 360x640 com o gecko falso em y; `dirigir` desliga o _process (o teste chama a mao).
# `velocidades` vazio = a definicao e as texturas reais (JSON da base + manha); preenchido = fixture em memoria
func _spawn_nevoa(y: float, iniciada: bool, dirigir: bool = true, velocidades: Array[float] = []) -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, int(ALTURA))
	add_child_autofree(_sv)
	_jogador = Node2D.new()
	_jogador.position = Vector2(180.0, y)
	_sv.add_child(_jogador)
	_nevoa = Nevoa.new()
	_nevoa.jogador = _jogador
	if not velocidades.is_empty():
		_nevoa.faixas_def = _faixas_teste(velocidades)
		for v in velocidades:
			_nevoa.texturas.append(_textura_teste(PERIODO))
	_sv.add_child(_nevoa)
	if dirigir:
		_nevoa.set_process(false)
	Global.iniciado = iniciada
	await wait_process_frames(1)
	_nevoa.atualizar()


func _spawn_stage(regra: GameModeRule = null) -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, int(ALTURA))
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	if regra != null:
		_stage.regra = regra
	_sv.add_child(_stage)
	await wait_process_frames(1)


func _controles(no: Node) -> Array[Control]:
	var achados: Array[Control] = []
	for filho in no.get_children():
		if filho is Control:
			achados.append(filho)
		achados.append_array(_controles(filho))
	return achados


# a vem antes de b na ordem de desenho: layer menor, ou mesmo layer e indice menor na arvore
func _abaixo(a: CanvasLayer, b: CanvasLayer) -> bool:
	if a.layer != b.layer:
		return a.layer < b.layer
	return a.get_index() < b.get_index()


# Layer do CanvasLayer que desenha o no; 0 no canvas padrao (o mundo de jogo nao esta em CanvasLayer)
func _layer_de(no: CanvasItem) -> int:
	var camada: CanvasLayer = no.get_canvas_layer_node()
	return camada.layer if camada != null else 0


# C945
func test_c945_zen_oculta_a_nevoa() -> void:
	Global.set_modo_jogo(GameModes.ID_ZEN)
	await _spawn_nevoa(400.0, false)
	assert_false(_nevoa.visible, "C945: Zen oculta a nevoa")


# C946
func test_c946_sem_derrota_oculta_a_nevoa_fora_do_zen() -> void:
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	Global.sem_derrota = true
	await _spawn_nevoa(400.0, false)
	assert_false(_nevoa.visible, "C946: sem_derrota oculta a nevoa no Classico")


# C947
func test_c947_classico_mostra_a_nevoa() -> void:
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	await _spawn_nevoa(400.0, false)
	assert_true(_nevoa.visible, "C947: Classico mostra a nevoa")


# C948
func test_c948_puro_mostra_a_nevoa() -> void:
	Global.set_modo_jogo(GameModes.ID_PURO)
	await _spawn_nevoa(400.0, false)
	assert_true(_nevoa.visible, "C948: Puro mostra a nevoa")


# C949
func test_c949_tempo_mostra_a_nevoa() -> void:
	Global.set_modo_jogo(GameModes.ID_TEMPO)
	await _spawn_nevoa(400.0, false)
	assert_true(_nevoa.visible, "C949: Tempo mostra a nevoa")


# C950
func test_c950_diario_mostra_a_nevoa() -> void:
	Global.set_modo_jogo(GameModes.ID_DIARIO)
	await _spawn_nevoa(400.0, false)
	assert_true(_nevoa.visible, "C950: Diario mostra a nevoa")


# C951
func test_c951_troca_de_modo_no_menu_reavalia_a_visibilidade() -> void:
	Global.set_modo_jogo(GameModes.ID_ZEN)
	await _spawn_stage()
	assert_false(_stage.nevoa.visible, "C951: Zen no _ready oculta")
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_CLASSICO))
	assert_true(_stage.nevoa.visible, "C951: _fechar_modos para Classico mostra")
	_stage._fechar_modos(GameModes.de_id(GameModes.ID_ZEN))
	assert_false(_stage.nevoa.visible, "C951: _fechar_modos para Zen oculta")
	Global.set_modo_jogo(GameModes.ID_PURO)
	_stage._mostrar_menu(true)
	assert_true(_stage.nevoa.visible, "C951: _mostrar_menu(true) com Puro mostra")
	Global.set_modo_jogo(GameModes.ID_ZEN)
	_stage._mostrar_menu(true)
	assert_false(_stage.nevoa.visible, "C951: _mostrar_menu(true) com Zen oculta")


# C952
func test_c952_modo_vem_de_global_e_nao_da_regra_da_stage() -> void:
	Global.set_modo_jogo(GameModes.ID_ZEN)
	await _spawn_stage(ClassicoRule.new())
	assert_false(_stage.nevoa.visible, "C952: regra Classico com Global em Zen oculta")


# C953
func test_c953_todo_control_da_nevoa_ignora_o_mouse() -> void:
	await _spawn_nevoa(400.0, true)
	var controles: Array[Control] = _controles(_nevoa)
	assert_gt(controles.size(), 1, "C953: a nevoa tem Controls aninhados")
	var ruins: Array = []
	for controle in controles:
		if controle.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			ruins.append(String(controle.name))
	assert_eq(ruins.size(), 0, "C953: ha Control que nao ignora o mouse")


# C954
func test_c954_ordem_acima_do_fundo_e_abaixo_de_moldura_hud_e_pausa() -> void:
	await _spawn_stage()
	var nevoa: CanvasLayer = _stage.nevoa
	assert_true(_abaixo(_stage.fundo, nevoa), "C954: nevoa acima do fundo")
	assert_lt(nevoa.layer, _layer_de(_stage.player as Node2D), "C954: a nevoa tambem fica abaixo do mundo (gecko)")
	var acima: Dictionary = {
		"level_up_frame": _stage.level_up_frame,
		"power_up_hud": _stage.power_up_hud,
		"pause_botao": _stage.pause_botao,
		"hud": _stage.get_node("CanvasLayer"),
		"camada_aula": _stage.camada_aula,
		"pause_overlay": _stage.pause_overlay,
	}
	for nome in acima:
		var camada := acima[nome] as CanvasLayer
		assert_not_null(camada, "C954: %s e um CanvasLayer" % nome)
		if camada != null:
			assert_true(_abaixo(nevoa, camada), "C954: a nevoa fica abaixo de %s" % nome)


# C964
func test_c964_nevoa_atras_do_mundo_acima_do_fundo_e_abaixo_do_resto() -> void:
	await _spawn_stage()
	var nevoa: Nevoa = _stage.nevoa
	var mundo: Node2D = _stage.get_node("Node2D") as Node2D
	assert_true(_abaixo(_stage.fundo, nevoa), "C964: nevoa desenhada acima do fundo")
	assert_lt(nevoa.layer, _layer_de(mundo), "C964: nevoa abaixo das plataformas (canvas do mundo)")
	assert_lt(nevoa.layer, _layer_de(_stage.player as Node2D), "C964: nevoa abaixo do gecko")
	var acima: Dictionary = {
		"level_up_frame": _stage.level_up_frame,
		"power_up_hud": _stage.power_up_hud,
		"hud": _stage.get_node("CanvasLayer"),
	}
	for nome in acima:
		var camada := acima[nome] as CanvasLayer
		assert_not_null(camada, "C964: %s e um CanvasLayer" % nome)
		if camada != null:
			assert_lt(nevoa.layer, camada.layer, "C964: a nevoa fica abaixo de %s" % nome)


# C955
func test_c955_gecko_em_dois_y_muda_a_opacidade_aplicada_como_na_regra() -> void:
	await _spawn_nevoa(0.0, true)
	var y_seguro: float = ALTURA - NevoaRegime.DISTANCIA_SEGURA
	var y_perigo: float = ALTURA - NevoaRegime.DISTANCIA_PERIGO
	var y_a: float = y_seguro + (y_perigo - y_seguro) * 0.25
	var y_b: float = y_seguro + (y_perigo - y_seguro) * 0.75
	_jogador.position.y = y_a
	_nevoa.atualizar()
	var opacidade_a: float = _nevoa.faixa().modulate.a
	assert_almost_eq(opacidade_a, NevoaRegra.opacidade(true, y_a, ALTURA), EPS, "C955: opacidade em y_a igual a da regra")
	assert_almost_eq(_nevoa.faixa().size.y, NevoaRegra.altura(true, y_a, ALTURA), EPS, "C955: altura em y_a igual a da regra")
	_jogador.position.y = y_b
	_nevoa.atualizar()
	var opacidade_b: float = _nevoa.faixa().modulate.a
	assert_almost_eq(opacidade_b, NevoaRegra.opacidade(true, y_b, ALTURA), EPS, "C955: opacidade em y_b igual a da regra")
	assert_almost_eq(_nevoa.faixa().size.y, NevoaRegra.altura(true, y_b, ALTURA), EPS, "C955: altura em y_b igual a da regra")
	assert_gte(opacidade_b, opacidade_a, "C955: mais perto da borda, nunca menos opaca (nuvem opaca: iguais)")
	assert_almost_eq(_nevoa.faixa().position.y + _nevoa.faixa().size.y, ALTURA, EPS, "C955: a faixa termina na base")
	# Menu: regime de menu, independente do y
	Global.iniciado = false
	for y in [y_a, y_b]:
		_jogador.position.y = y
		_nevoa.atualizar()
		assert_almost_eq(_nevoa.faixa().modulate.a, NevoaRegime.OPACIDADE_MENU, EPS, "C955: menu usa a opacidade de menu")
		assert_almost_eq(_nevoa.faixa().size.y, NevoaRegime.ALTURA_MENU, EPS, "C955: menu usa a altura de menu")


# C1484
func test_c1484_base_com_duas_faixas_de_80_px_de_altura() -> void:
	await _spawn_nevoa(0.0, true)
	assert_eq(_nevoa.quantidade(), 2, "C1484: a nuvem expoe 2 faixas")
	assert_eq(_nevoa.imagens().size(), 2, "C1484: 2 TextureRect, uma por faixa")
	assert_eq(NevoaRegra.altura(true, 0.0, ALTURA), 80.0, "C1484: NevoaRegra.altura = 80 (nao a faixa unica de 24 px)")
	assert_lte(NevoaRegra.altura(true, 0.0, ALTURA), 96.0, "C1484: altura dentro do teto da tela (tela.yaml base.altura_max)")
	assert_eq(_nevoa.altura_atual(), 80.0, "C1484: altura aplicada = 80")
	for i in range(_nevoa.quantidade()):
		assert_eq(_nevoa.imagens()[i].size.y, 80.0, "C1484: a faixa %d tem 80 px de altura" % i)
		assert_not_null(_nevoa.imagens()[i].texture, "C1484: a faixa %d tem a textura do bioma" % i)


# Soma de alfa dos grupos da nuvem e quantos estao visiveis
func _soma_alfa_grupos(nevoa: Nevoa) -> float:
	var soma: float = 0.0
	for grupo in nevoa.grupos():
		soma += grupo.modulate.a
	return soma


func _visiveis(nevoa: Nevoa) -> int:
	var n: int = 0
	for grupo in nevoa.grupos():
		if grupo.visible:
			n += 1
	return n


# C1491
func test_c1491_tinta_da_nuvem_segue_o_bioma_ativo() -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(360, int(ALTURA))
	add_child_autofree(_sv)
	_nevoa = Nevoa.new()
	_nevoa.bioma = 2
	_sv.add_child(_nevoa)
	await wait_process_frames(1)
	_nevoa.atualizar()
	var imagens: Array[TextureRect] = _nevoa.imagens()
	assert_eq(imagens.size(), 2, "C1491: 2 faixas no grupo ativo")
	for i in range(imagens.size()):
		assert_eq(imagens[i].texture.resource_path, "res://assets/cenarios/por_do_sol/base-%d.png" % i, "C1491: a faixa %d usa a textura do bioma 2 (por_do_sol)" % i)
	assert_eq(_visiveis(_nevoa), 1, "C1491: so o grupo do bioma ativo fica visivel")
	assert_almost_eq(_nevoa.grupos()[2].modulate.a, 1.0, EPS, "C1491: o grupo do bioma 2 esta opaco")


# C1492
func test_c1492_crossfade_soma_alfa_1_e_fora_dele_so_um_grupo_visivel() -> void:
	await _spawn_stage()
	var fundo: Fundo = _stage.fundo
	fundo.set_process(false)
	var nevoa: Nevoa = _stage.nevoa
	nevoa.set_process(false)
	nevoa.atualizar()
	assert_eq(_visiveis(nevoa), 1, "C1492: fora do crossfade so 1 grupo visivel")
	fundo.trocar_bioma(1)
	fundo.avancar_crossfade(Fundo.DURACAO_CROSSFADE * 0.25)
	nevoa.atualizar()
	assert_true(fundo.crossfade_ativo(), "C1492: crossfade em curso")
	assert_eq(_visiveis(nevoa), 2, "C1492: no meio do crossfade as nuvens do bioma que sai e do que entra aparecem")
	assert_almost_eq(_soma_alfa_grupos(nevoa), 1.0, EPS, "C1492: alfa do que sai + alfa do que entra = 1 (sem pulo nem buraco)")
	for g in range(FundoBiomas.QUANTIDADE):
		assert_almost_eq(nevoa.grupos()[g].modulate.a, fundo.opacidade(g), EPS, "C1492: o alfa do grupo %d e o lido do Fundo" % g)
	fundo.avancar_crossfade(Fundo.DURACAO_CROSSFADE)
	nevoa.atualizar()
	assert_false(fundo.crossfade_ativo(), "C1492: crossfade encerrado")
	assert_eq(_visiveis(nevoa), 1, "C1492: apos o crossfade so 1 grupo visivel")
	assert_almost_eq(nevoa.grupos()[1].modulate.a, 1.0, EPS, "C1492: o bioma que entrou fica opaco")


# C1493
func test_c1493_stage_liga_a_nevoa_ao_fundo_e_a_troca_de_estagio_troca_a_nuvem() -> void:
	await _spawn_stage()
	var nevoa: Nevoa = _stage.nevoa
	assert_eq(nevoa.fundo, _stage.fundo, "C1493: a nevoa le o Fundo criado antes dela")
	var retangulos: int = 0
	for controle in _controles(nevoa):
		if controle is TextureRect:
			retangulos += 1
	assert_eq(retangulos, 8, "C1493: 4 grupos x 2 faixas = 8 TextureRect")
	_stage.fundo.set_process(false)
	nevoa.set_process(false)
	var curva: DifficultyCurve = _stage.curva_dificuldade
	var primeiro_do_bioma_1: int = 0
	while curva.bioma_do_estagio(primeiro_do_bioma_1) != 1:
		primeiro_do_bioma_1 += 1
	_stage._on_estagio_mudou(primeiro_do_bioma_1)
	_stage.fundo.avancar_crossfade(Fundo.DURACAO_CROSSFADE)
	nevoa.atualizar()
	assert_eq(nevoa.imagens()[0].texture.resource_path, "res://assets/cenarios/ceu/base-0.png", "C1493: a troca de estagio trocou a nuvem para a do bioma 1")


# C956
func test_c956_menu_nao_desliza_e_partida_iniciada_desliza() -> void:
	await _spawn_nevoa(0.0, false)
	for i in range(5):
		_nevoa._process(1.0)
	for i in range(_nevoa.quantidade()):
		assert_eq(_nevoa.deslocamento(i), 0.0, "C956: no menu o offset da faixa %d nao avanca" % i)
	Global.iniciado = true
	_nevoa._process(1.0)
	for i in range(_nevoa.quantidade()):
		assert_gt(_nevoa.deslocamento(i), 0.0, "C956: em partida iniciada o offset da faixa %d avanca" % i)


# C1485
func test_c1485_velocidades_das_faixas_vem_do_json_da_base() -> void:
	await _spawn_nevoa(0.0, true)
	assert_eq(_nevoa.velocidade(0), 6.0, "C1485: faixa 0 a 6 px/s (JSON)")
	assert_eq(_nevoa.velocidade(1), 14.0, "C1485: faixa 1 a 14 px/s (JSON)")
	_nevoa.avancar(1.0)
	assert_eq(_nevoa.deslocamento(0), 6.0, "C1485: em 1 s a faixa 0 percorre 6 px")
	assert_eq(_nevoa.deslocamento(1), 14.0, "C1485: em 1 s a faixa 1 percorre 14 px, nao 12")


# C1485
func test_c1485_fixture_com_velocidades_3_e_9_faz_as_faixas_andarem_3_e_9() -> void:
	var velocidades: Array[float] = [3.0, 9.0]
	await _spawn_nevoa(0.0, true, true, velocidades)
	_nevoa.avancar(1.0)
	assert_eq(_nevoa.deslocamento(0), 3.0, "C1485: a faixa 0 da fixture anda 3")
	assert_eq(_nevoa.deslocamento(1), 9.0, "C1485: a faixa 1 da fixture anda 9")


# C1486
func test_c1486_loop_sem_costura_por_fposmod_com_periodo_360() -> void:
	await _spawn_nevoa(0.0, true)
	assert_eq(_nevoa.periodo(0), 360.0, "C1486: periodo da faixa 0 = 360 (JSON)")
	assert_eq(_nevoa.periodo(1), 360.0, "C1486: periodo da faixa 1 = 360 (JSON)")
	for i in range(26):
		_nevoa.avancar(1.0)
	assert_eq(_nevoa.deslocamento(1), 4.0, "C1486: a 14 px/s apos 26 s (364 px) o offset e 4, nao 364")
	assert_eq(_nevoa.deslocamento(0), 156.0, "C1486: a 6 px/s apos 26 s (156 px) o offset segue na janela")
	_nevoa.atualizar()
	assert_eq(_nevoa.imagens()[1].position.x, _nevoa.deslocamento(1) - _nevoa.periodo(1), "C1486: a imagem cobre a tela")


# C1488
func test_c1488_nenhum_literal_do_regime_fora_do_arquivo_de_constantes() -> void:
	var valores: Array[float] = LITERAIS_DO_REGIME.duplicate()
	var mapa: Dictionary = (load("res://scripts/NevoaRegime.gd") as GDScript).get_script_constant_map()
	for chave in mapa:
		var v: Variant = mapa[chave]
		if (v is float or v is int) and not is_zero_approx(float(v)) and not is_equal_approx(float(v), 1.0):
			valores.append(float(v))
	assert_gt(valores.size(), 0, "C958: o regime tem constantes numericas")
	var numero := RegEx.create_from_string("(?<![A-Za-z_0-9.])[0-9]+(?:\\.[0-9]+)?")
	var texto_entre_aspas := RegEx.create_from_string("\"[^\"]*\"")
	var achados: Array[String] = []
	for caminho in ARQUIVOS_SEM_LITERAL:
		assert_true(FileAccess.file_exists(caminho), "C958: arquivo varrido existe: %s" % caminho)
		for linha in FileAccess.get_file_as_string(caminho).split("\n"):
			var codigo: String = texto_entre_aspas.sub(linha.get_slice("#", 0), "", true)
			for m in numero.search_all(codigo):
				for valor in valores:
					if is_equal_approx(float(m.get_string()), valor):
						achados.append("%s: %s" % [caminho, linha.strip_edges()])
	gut.p(str(achados))
	assert_eq(achados.size(), 0, "C958: literal do regime fora de NevoaRegime")


# C959
func test_c959_pausa_congela_a_nevoa_sem_erro_e_despausar_retoma() -> void:
	await _spawn_nevoa(0.0, true, false)
	await wait_process_frames(3)
	assert_gt(_nevoa.deslocamento(1), 0.0, "C959: antes da pausa a nevoa desliza")
	get_tree().paused = true
	await get_tree().process_frame
	var congelado: float = _nevoa.deslocamento(1)
	for i in range(5):
		await get_tree().process_frame
	assert_eq(_nevoa.deslocamento(1), congelado, "C959: pausada, o offset nao avanca")
	assert_true(_nevoa.visible, "C959: a nevoa segue visivel na pausa")
	get_tree().paused = false
	await wait_process_frames(3)
	assert_gt(_nevoa.deslocamento(1), congelado, "C959: despausada, o offset retoma")


# C960
func test_c960_semderrota_do_boot_oculta_a_nevoa_ate_no_menu() -> void:
	Global.sem_derrota = true
	await _spawn_stage()
	assert_false(_stage.started, "C960: a partida ainda nao iniciou")
	assert_false(Global.is_iniciado(), "C960: Global nao esta iniciado")
	assert_false(_stage.nevoa.visible, "C960: sem_derrota do boot oculta a nevoa no menu")
