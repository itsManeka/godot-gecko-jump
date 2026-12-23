extends GutTest

# f521 T3: icone de power-up na plataforma e sorteio no gerador. O sorteio usa rng dedicado (derivado do rng da
# linha por XOR), entao o layout da seed (tipo da linha, x, cor, mecanicas) nao muda com a raridade. So as linhas
# criadas por ScrollLevel.create_new_running_platform (indice >= 1) sao elegiveis; as 5 do .tscn e as extras nao.

const NIVEL_SCENE := "res://scenes/ScrollLevel.tscn"
const GERADOR_SCENE := "res://scenes/RunningPlatforms.tscn"
const SEMENTE := 20260
const LINHAS_CRIADAS := 6
const TIPO_A: StringName = &"teste"
const TIPO_B: StringName = &"outro"

# Sequencia literal (golden) com a SEMENTE e o estado de _estado(), sem o sorteio de power-up. Regenerada quando a
# mistura da seed em RowSeed passou a ser aritmetica int64 propria (estavel entre plataformas): mesma seed, outro layout.
# f769 T4: linhas 7 e 11 regeneradas pela ancora da cicladora (linha movel nunca tem cicladora logo depois de cicladora:
# a plataforma suprimida deixa de consumir o rng do ciclo, e o resto da linha vem de outro ponto da sequencia).
# f565 T7: regenerado pela producao 360x640 (estaticas em 10/180/350, spawns 420 e -60, speed 120 do estagio 0).
# Uma string por linha: tipo|speed|x:cor:mecanicas por plataforma.
const LAYOUT_HEAD: Array[String] = [
	"1|120.00|262.0:2:,104.0:3:,-54.0:3:,420.0:2:",
	"1|120.00|262.0:2:,104.0:1:,-54.0:0:,420.0:2:",
	"0|120.00|10.0:1:,180.0:2:,350.0:0:",
	"2|-120.00|98.0:2:,256.0:3:,414.0:1:,-60.0:2:",
	"0|120.00|10.0:0:,180.0:1:,350.0:0:",
	"2|-120.00|98.0:2:,256.0:3:,414.0:1:,-60.0:2:",
	"1|120.00|262.0:2:,104.0:0:,-54.0:0:,420.0:2:",
	"2|-83.75|86.6:2:PlatformSineMotion,233.1:3:PlatformSineMotion,379.7:0:PlatformColorCycle+PlatformSineMotion,-60.0:2:PlatformSineMotion",
	"0|80.00|10.0:2:PlatformColorCycle,180.0:0:PlatformColorCycle,350.0:0:",
	"0|80.00|10.0:3:,180.0:2:,350.0:3:PlatformColorCycle",
	"0|80.00|10.0:1:,180.0:1:PlatformColorCycle,350.0:1:",
	"2|-81.68|85.7:2:PlatformColorCycle+PlatformSineMotion,231.3:3:PlatformSineMotion,377.0:0:PlatformBlink,-60.0:2:PlatformColorCycle",
	"0|80.00|10.0:1:PlatformBlink,180.0:3:PlatformColorCycle,350.0:2:PlatformColorCycle",
]

var _cor_original: Enums.COLOR


func before_each() -> void:
	PlatformModifiers.restaurar_padrao()
	PowerUps.limpar()
	PowerUps.registrar(TIPO_A, PowerUpDeTeste)
	PowerUps.registrar(TIPO_B, PowerUpDeTeste)
	_cor_original = Global.cor_gecko
	Global.cor_gecko = Enums.COLOR.AZUL
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	PlatformModifiers.restaurar_padrao()
	PowerUps.restaurar_padrao()
	Global.cor_gecko = _cor_original
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func _estagio(inicio: float, mecanicas: Array[StringName], raridade: float) -> DifficultyStage:
	var estagio := DifficultyStage.new()
	estagio.progresso_inicio = inicio
	estagio.mecanicas = mecanicas
	estagio.speed_moveis = 80.0
	estagio.variacao_speed_linha = 0.25
	estagio.proporcao_cicladoras = 0.5
	estagio.proporcao_oscilantes = 0.5
	estagio.proporcao_piscantes = 0.5
	estagio.proporcao_estaticas = 0.5
	estagio.raridade_power_up = raridade
	estagio.pesos_power_ups = {TIPO_A: 1.0, TIPO_B: 1.0}
	return estagio


func _estado(raridade: float) -> DifficultyState:
	var vazio: Array[StringName] = []
	var ligadas: Array[StringName] = [
		PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR,
		PlatformModifiers.MOVIMENTO_SENO,
		PlatformModifiers.PLATAFORMAS_QUE_PISCAM,
		PlatformModifiers.SPEED_POR_LINHA,
	]
	var curva := DifficultyCurve.new()
	curva.estagios = [_estagio(0.0, vazio, raridade), _estagio(0.5, ligadas, raridade)]
	var estado := DifficultyState.new(curva)
	estado.progresso_inicial = 1.0
	return estado


# Nivel com a seed da partida; as linhas do .tscn recebem o estado (raridade) se `estado_nas_iniciais`, para provar que
# so a flag (nao a raridade) as deixa sem icone. As linhas criadas (indice >= 1) sempre recebem o estado.
func _nivel(raridade: float, estado_nas_iniciais: bool = false) -> ScrollLevel:
	var nivel: ScrollLevel = load(NIVEL_SCENE).instantiate()
	var estado := _estado(raridade)
	nivel.semente = SEMENTE
	nivel.dificuldade = estado
	if estado_nas_iniciais:
		for linha in nivel.get_node("RunningPlatforms").get_children():
			linha.dificuldade = estado
	Global.set_iniciado(false)
	add_child_autofree(nivel)
	for k in LINHAS_CRIADAS:
		nivel.create_new_running_platform(InitialRows.Y_TOPO - InitialRows.ESPACAMENTO * (k + 1))
	await wait_physics_frames(3)
	return nivel


func _plataformas(linha: Node) -> Array:
	var filhas: Array = []
	for filha in linha.get_children():
		if filha is Platform:
			filhas.append(filha)
	return filhas


func _tem_icone(plataforma) -> bool:
	return plataforma.tipo_power_up != &"" and is_instance_valid(plataforma.icone_power_up)


func _layout(nivel: ScrollLevel) -> Array[String]:
	var saida: Array[String] = []
	for linha in nivel.running_platforms.get_children():
		var partes := PackedStringArray()
		for p in _plataformas(linha):
			var mecanicas := PackedStringArray()
			for m in p._modificadores:
				mecanicas.append(String(m.get_script().get_global_name()))
			partes.append("%.1f:%d:%s" % [p.position.x, p.color, "+".join(mecanicas)])
		saida.append("%d|%.2f|%s" % [int(linha.platform_type), linha.speed, ",".join(partes)])
	return saida


# Indices das linhas que diferem do esperado (mensagem curta, sem dump do array)
func _divergentes(atual: Array[String], esperado: Array[String]) -> Array[int]:
	var indices: Array[int] = []
	for i in maxi(atual.size(), esperado.size()):
		if i >= atual.size() or i >= esperado.size() or atual[i] != esperado[i]:
			indices.append(i)
	return indices


# Mapa "indice da linha/indice da plataforma" -> tipo de power-up (so quem tem icone)
func _icones(nivel: ScrollLevel) -> Dictionary:
	var mapa: Dictionary = {}
	var i: int = 0
	for linha in nivel.running_platforms.get_children():
		var j: int = 0
		for p in _plataformas(linha):
			if _tem_icone(p):
				mapa["%d/%d" % [i, j]] = p.tipo_power_up
			j += 1
		i += 1
	return mapa


func _layout_com(raridade: float, registrar: bool) -> Array[String]:
	if not registrar:
		PowerUps.limpar()
	var nivel: ScrollLevel = await _nivel(raridade)
	return _layout(nivel)


func test_c546_layout_da_seed_identico_ao_head_com_raridade_0_raridade_1_e_sem_sorteio() -> void:
	var rotulos: Array[String] = ["raridade 0", "raridade 1", "raridade 1 sem tipo registrado"]
	var layouts: Array = []
	layouts.append(await _layout_com(0.0, true))
	layouts.append(await _layout_com(1.0, true))
	layouts.append(await _layout_com(1.0, false))
	for n in layouts.size():
		var atual: Array[String] = layouts[n]
		assert_eq(
			atual.size(),
			LAYOUT_HEAD.size(),
			"linhas geradas (%s) difere do HEAD; ATUAL=%s" % [rotulos[n], " ## ".join(atual)]
		)
		assert_eq(
			_divergentes(atual, LAYOUT_HEAD).size(),
			0,
			"layout (%s) divergiu do HEAD nas linhas %s" % [rotulos[n], _divergentes(atual, LAYOUT_HEAD)]
		)


func test_c547_raridade_1_so_linhas_de_fluxo_tem_icone_e_flag_so_no_create_new_running_platform() -> void:
	var nivel: ScrollLevel = await _nivel(1.0, true)
	var linhas: Array = nivel.running_platforms.get_children()
	var iniciais: int = linhas.size() - LINHAS_CRIADAS
	assert_gte(iniciais, 5, "as 5 linhas do .tscn (mais as extras) existem antes das criadas")
	for i in linhas.size():
		var linha: Node = linhas[i]
		var plataformas := _plataformas(linha)
		assert_gt(plataformas.size(), 0, "linha %d tem plataformas" % i)
		if i < iniciais:
			assert_false(linha.power_ups_elegivel, "linha inicial %d nunca e elegivel" % i)
		else:
			assert_true(linha.power_ups_elegivel, "linha de fluxo %d e elegivel" % i)
		for p in plataformas:
			assert_eq(_tem_icone(p), i >= iniciais, "icone na linha %d (inicial = sem, fluxo = com)" % i)


func test_c548_mesma_seed_duas_vezes_mesmos_icones_e_tipos() -> void:
	var primeiro: ScrollLevel = await _nivel(1.0)
	var a: Dictionary = _icones(primeiro)
	primeiro.queue_free()
	await wait_physics_frames(2)
	Global.platforms = []
	var segundo: ScrollLevel = await _nivel(1.0)
	var b: Dictionary = _icones(segundo)
	assert_gt(a.size(), 10, "raridade 1 gera icones em varias plataformas")
	var tipos: Dictionary = {}
	for chave in a:
		tipos[a[chave]] = true
	assert_eq(tipos.size(), 2, "os dois tipos registrados aparecem no sorteio")
	assert_eq(a.size(), b.size(), "mesma seed: mesma quantidade de icones")
	var divergentes: Array = []
	for chave in a:
		if not b.has(chave) or b[chave] != a[chave]:
			divergentes.append(chave)
	assert_eq(divergentes.size(), 0, "mesma seed: icone/tipo diferente em %s" % [divergentes])


func test_c549_sem_derrota_com_raridade_1_nenhum_icone_nasce() -> void:
	Global.sem_derrota = true
	var nivel: ScrollLevel = await _nivel(1.0)
	var com_icone: int = 0
	var total: int = 0
	for linha in nivel.running_platforms.get_children():
		for p in _plataformas(linha):
			total += 1
			if _tem_icone(p):
				com_icone += 1
	assert_gt(total, 10, "a partida gerou plataformas")
	assert_eq(com_icone, 0, "sem_derrota: nenhum icone nasce (D5)")


func test_c550_icone_node2d_sem_colisao_16x16_centrado_apoiado_na_superficie_e_global_platforms_igual() -> void:
	var sem: ScrollLevel = await _nivel(0.0)
	var contagem_sem: int = Global.platforms.size()
	sem.queue_free()
	await wait_physics_frames(2)
	Global.platforms = []
	var com: ScrollLevel = await _nivel(1.0)
	assert_eq(Global.platforms.size(), contagem_sem, "icone nao entra em Global.platforms")
	var verificadas: int = 0
	for linha in com.running_platforms.get_children():
		for p in _plataformas(linha):
			if not _tem_icone(p):
				continue
			var icone: Node2D = p.icone_power_up
			assert_false(icone is CollisionObject2D, "icone nao e corpo de colisao")
			assert_eq(icone.get_children().size(), 0, "icone sem filhos (sem CollisionShape2D)")
			assert_eq(icone.position.x, 0.0, "icone centrado no x da plataforma")
			var topo: float = p.topo_visual()
			var topo_bbox: float = p.get_node("Visual").position.y + (p.get_node("Visual/PontaEsq") as Control).position.y + float(PlatformVisuais.topo_desenho(p.color))
			assert_eq(topo, topo_bbox, "topo do visual = topo do desenho (y da fatia + TOPO_DESENHO da familia)")
			# Tipos fake desenham o glifo, sem margem transparente: a base do quadro afunda 1 px na superficie
			assert_eq(icone.position.y + 16.0, p.linha_superficie_pes() + 1.0, "base do icone 1 px abaixo da linha da superficie")
			assert_eq(icone.get("tamanho"), Vector2(32, 32), "icone 32x32 (16x16 em 1x)")
			verificadas += 1
	assert_gt(verificadas, 0, "ao menos um icone verificado")


# f748 T3: ciclo spawn/idle/collect do icone. Plataforma real da cena, parada em (0, 0), com o tipo real `camaleao`
# (pocao: spawn 6 quadros / 430 ms, collect 6 quadros / 380 ms). O relogio e conduzido por `avancar` (sem esperar tempo).
const PLATAFORMA_SCENE := "res://scenes/Platform.tscn"
const TIPO_REAL: StringName = &"camaleao"


func _plataforma_com(tipo: StringName) -> Platform:
	Global.platforms = []
	var plataforma: Platform = load(PLATAFORMA_SCENE).instantiate()
	plataforma.definir_power_up(tipo)
	add_child_autofree(plataforma)
	return plataforma


func _icones_filhos(plataforma: Platform) -> Array:
	return plataforma.get_children().filter(func(n: Node) -> bool: return n is PowerUpIcone)


func _total_s(clipe: StringName) -> float:
	var total: int = 0
	for d in PowerUpDesenho.duracoes_ms(TIPO_REAL, clipe):
		total += d
	return total / 1000.0


# C1648 [mutacao]: o tipo volta no pouso e tipo_power_up zera no mesmo frame, com o icone ainda vivo em collect
func test_c1648_pouso_devolve_o_tipo_e_zera_no_mesmo_frame_com_icone_ainda_vivo() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	var tipo: StringName = plataforma.notificar_pouso()
	assert_eq(tipo, TIPO_REAL, "o pouso devolve o tipo da plataforma")
	assert_eq(plataforma.tipo_power_up, &"", "tipo_power_up zerado no mesmo frame")
	assert_true(is_instance_valid(plataforma.icone_em_coleta), "icone segue vivo durante o collect")
	assert_false(plataforma.icone_em_coleta.is_queued_for_deletion(), "icone nao foi enfileirado para liberar")
	assert_eq(plataforma.icone_em_coleta.clipe, PowerUpIcone.CLIPE_COLLECT, "icone toca o collect")


# C1649 [mutacao]: o icone vive durante o collect e e liberado so ao fim (soma das durations, 6 quadros)
func test_c1649_icone_vive_durante_o_collect_e_e_liberado_so_ao_fim() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	assert_eq(PowerUpDesenho.duracoes_ms(TIPO_REAL, PowerUpIcone.CLIPE_COLLECT).size(), 6, "collect tem 6 quadros")
	plataforma.notificar_pouso()
	var icone: PowerUpIcone = plataforma.icone_em_coleta
	var total: float = _total_s(PowerUpIcone.CLIPE_COLLECT)
	icone.avancar(total - 0.001)
	assert_true(is_instance_valid(icone) and not icone.is_queued_for_deletion(), "1 simulate antes do fim: existe")
	icone.avancar(0.002)
	assert_true(icone.is_queued_for_deletion(), "apos o fim do clipe o icone e liberado")
	await wait_process_frames(2)
	assert_false(is_instance_valid(icone), "icone liberado de fato")
	assert_eq(plataforma.icone_em_coleta, null, "a referencia de coleta e solta ao fim")


# C1650 [mutacao]: 2a coleta no mesmo pouso devolve &"" sem reabrir o icone nem duplicar o tipo
func test_c1650_segunda_coleta_devolve_vazio_sem_reabrir_o_icone() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	assert_eq(plataforma.notificar_pouso(), TIPO_REAL, "1a coleta devolve o tipo")
	var icone: PowerUpIcone = plataforma.icone_em_coleta
	assert_eq(plataforma.notificar_pouso(), &"", "2a coleta devolve &\"\"")
	assert_eq(plataforma.tipo_power_up, &"", "tipo segue zerado")
	assert_eq(plataforma.icone_power_up, null, "2a coleta nao abre outro icone")
	assert_eq(plataforma.icone_em_coleta, icone, "o mesmo icone segue em collect")
	assert_eq(_icones_filhos(plataforma).size(), 1, "um icone so na plataforma")


# C1651: plataforma liberada no meio do collect leva o icone junto, sem erro e sem no orfao
func test_c1651_plataforma_liberada_no_meio_do_collect_leva_o_icone_sem_orfao() -> void:
	var filhos_antes: int = get_child_count()
	var plataforma := _plataforma_com(TIPO_REAL)
	plataforma.notificar_pouso()
	var icone: PowerUpIcone = plataforma.icone_em_coleta
	icone.avancar(0.1)
	assert_true(is_instance_valid(icone), "fixture: icone em collect")
	plataforma.queue_free()
	await wait_process_frames(2)
	assert_false(is_instance_valid(icone), "o icone foi junto com a plataforma")
	assert_eq(get_child_count(), filhos_antes, "nada sobra na raiz do teste")


# C1652 [mutacao]: icone_power_up e null logo apos o pouso (o icone em coleta fica em referencia separada)
func test_c1652_icone_power_up_e_null_logo_apos_o_pouso() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	assert_true(is_instance_valid(plataforma.icone_power_up), "fixture: nasce com icone")
	plataforma.notificar_pouso()
	assert_eq(plataforma.icone_power_up, null, "icone_power_up null apos o pouso")
	assert_true(is_instance_valid(plataforma.icone_em_coleta), "o icone vive na referencia de coleta")


# C1653: plataforma sem power-up devolve &"" e nao cria icone nem referencia de collect
func test_c1653_plataforma_sem_power_up_nao_cria_icone_nem_referencia_de_collect() -> void:
	var plataforma := _plataforma_com(&"")
	assert_eq(plataforma.notificar_pouso(), &"", "sem power-up devolve &\"\"")
	assert_eq(plataforma.icone_power_up, null, "sem icone")
	assert_eq(plataforma.icone_em_coleta, null, "sem referencia de collect")
	assert_eq(_icones_filhos(plataforma).size(), 0, "nenhum icone filho")


# C1654: spawn toca uma vez e entra em idle em loop; coletar durante o spawn ainda devolve o tipo
func test_c1654_spawn_toca_uma_vez_e_entra_em_idle_e_coleta_no_spawn_devolve_o_tipo() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	var icone: PowerUpIcone = plataforma.icone_power_up
	var total: float = _total_s(PowerUpIcone.CLIPE_SPAWN)
	assert_eq(PowerUpDesenho.duracoes_ms(TIPO_REAL, PowerUpIcone.CLIPE_SPAWN).size(), 6, "spawn tem 6 quadros")
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_SPAWN, "nasce tocando o spawn")
	icone.avancar(total - 0.001)
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_SPAWN, "antes do fim do spawn segue nele")
	icone.avancar(0.002)
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_IDLE, "ao fim do spawn entra em idle")
	icone.avancar(5.0)
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_IDLE, "o spawn nao volta: idle em loop")
	var outra := _plataforma_com(TIPO_REAL)
	assert_eq(outra.icone_power_up.clipe, PowerUpIcone.CLIPE_SPAWN, "fixture: 2a plataforma ainda no spawn")
	assert_eq(outra.notificar_pouso(), TIPO_REAL, "coleta durante o spawn devolve o tipo")
	assert_eq(outra.icone_em_coleta.clipe, PowerUpIcone.CLIPE_COLLECT, "o icone passa do spawn ao collect")


# f841 T1: item apoiado na superficie (pocao: y = linha - 11)

# Avanca os clipes da troca de cor ate o idle, coletando os clipes vistos e os passos em que linha ou icone saem do lugar
func _trocar_conferindo(plataforma: Platform, cor: int, linha: float) -> Dictionary:
	var vistos: Dictionary = {}
	var fora: Array[String] = []
	plataforma.trocar_cor(cor)
	for passo in 200:
		vistos[plataforma.clipe_corrente()] = true
		if plataforma.linha_superficie_pes() != linha or plataforma.icone_power_up.position.y != linha - 11.0:
			fora.append("passo %d (%s)" % [passo, plataforma.clipe_corrente()])
		if plataforma.clipe_corrente() == Platform.CLIPE_IDLE:
			break
		plataforma._avancar_clipe(0.01)
	return {"vistos": vistos, "fora": fora}


# C5160 [mutacao]
func test_c5160_cicladora_entre_superficie_39_e_40_nao_move_a_linha_nem_o_icone() -> void:
	Global.platforms = []
	var plataforma: Platform = load(PLATAFORMA_SCENE).instantiate()
	plataforma.set_color(Enums.COLOR.VERDE)
	plataforma.definir_power_up(TIPO_REAL)
	add_child_autofree(plataforma)
	var linha: float = plataforma.linha_superficie_pes()
	assert_eq(plataforma.icone_power_up.position.y, linha - 11.0, "icone apoiado no nascimento")
	assert_ne(PlatformVisuais.superficie_miolo(Enums.COLOR.VERDE), PlatformVisuais.superficie_miolo(Enums.COLOR.VERMELHO), "controle: as familias tem superficies diferentes")
	for cor: int in [Enums.COLOR.VERMELHO, Enums.COLOR.VERDE]:
		var antes: int = plataforma.color
		var r := _trocar_conferindo(plataforma, cor, linha)
		assert_ne(int(plataforma.color), antes, "controle: a cor mudou")
		assert_true(r["vistos"].has(Platform.CLIPE_CHANGE_OUT) and r["vistos"].has(Platform.CLIPE_CHANGE_IN), "controle: a troca visual passou por change_out e change_in")
		assert_eq(plataforma.clipe_corrente(), Platform.CLIPE_IDLE, "controle: a troca terminou")
		assert_eq(plataforma._superficie_miolo, PlatformVisuais.superficie_miolo(cor), "controle: a familia nova esta no desenho")
		assert_eq(r["fora"].size(), 0, "linha e icone parados na troca para a cor %d: %s" % [cor, r["fora"]])


# C5161 [mutacao]
func test_c5161_tipo_sem_item_usa_margem_zero_sem_erro() -> void:
	var plataforma := _plataforma_com(TIPO_A)
	assert_eq(PowerUpDesenho.frames_do_tipo(TIPO_A), null, "controle: tipo sem item")
	assert_eq(plataforma.icone_power_up.position.y, plataforma.linha_superficie_pes() - 15.0, "glifo com margem 0")
	assert_push_error_count(0)


# C5162 [mutacao]
func test_c5162_spawn_idle_e_collect_usam_a_mesma_ancora() -> void:
	var plataforma := _plataforma_com(TIPO_REAL)
	var icone: PowerUpIcone = plataforma.icone_power_up
	var y: float = plataforma.linha_superficie_pes() - 11.0
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_SPAWN, "controle: nasce no spawn")
	assert_eq(icone.position.y, y, "ancora durante o spawn")
	icone.avancar(_total_s(PowerUpIcone.CLIPE_SPAWN) + 0.001)
	assert_eq(icone.clipe, PowerUpIcone.CLIPE_IDLE, "controle: spawn terminou")
	assert_eq(icone.position.y, y, "ancora no idle")
	plataforma.notificar_pouso()
	assert_eq(plataforma.icone_em_coleta.clipe, PowerUpIcone.CLIPE_COLLECT, "controle: em collect")
	assert_eq(plataforma.icone_em_coleta.position.y, y, "ancora no collect")


func test_c551_sem_rng_na_linha_sorteia_pelo_ramo_aleatorio_proprio() -> void:
	var gerador: Node2D = load(GERADOR_SCENE).instantiate()
	gerador.platform_type = Enums.PLATFORM_TYPE.STATIC
	gerador.dificuldade = _estado(1.0)
	gerador.power_ups_elegivel = true
	gerador.position = Vector2(0, 100)
	add_child_autofree(gerador)
	var plataformas := _plataformas(gerador)
	assert_eq(plataformas.size(), 3, "linha estatica sem rng gera 3 plataformas")
	for p in plataformas:
		assert_true(_tem_icone(p), "sem rng e raridade 1: toda plataforma elegivel tem icone")
