extends GutTest

# f752 T7: varredura de layout das 6 telas refeitas (Opcoes, Privacidade, Apelido, Apagar dados, Derrota, Ranking) em 360x640 e
# 360x800 e as constantes remedidas conferidas contra o yaml da esteira. Como o `test_telas_layout.gd` (f751): a posicao medida e
# a de repouso, os `rect_*` das telas sao o layout final (o tween de entrada de `_raiz` move so o no, termina no mesmo lugar e nunca
# altera um `rect_*`), entao nada aqui mede no de arvore logo apos `abrir()` e nao ha espera de quadros.
#
# Limites copiados de `ui.yaml:limites` da esteira (esteira-sprites/jogos/gecko-jump/ui.yaml, 2026-12-07; o repo nao le a
# esteira): alvo 48 (menor lado de tudo que se toca), margem 8 (da borda lateral ao que se toca), espaco 8 (entre dois alvos de
# toque). Tudo (alvo ou nao) fica dentro da safe area. Mesmos valores do `test_telas_layout.gd`.
const ALVO_MIN: float = 48.0
const MARGEM_MIN: float = 8.0
const ESPACO_MIN: float = 8.0

# Marcadores das violacoes (o verificador devolve texto; o teste negativo procura o marcador)
const K_FORA: String = "fora da safe area"
const K_ALVO: String = "alvo menor que"
const K_MARGEM: String = "margem lateral menor que"
const K_ESPACO: String = "espaco menor que"

const TEMP_OPCOES: String = "user://test_telas_layout_f752_opcoes.cfg"

# As 6 telas; `apelido_teclado` (placa compacta com o teclado virtual aberto) e `derrota_diario` (sem `Jogar de novo`) sao os
# outros 2 layouts de cada uma.
const TELAS: Array[String] = [
	"opcoes", "privacidade", "apelido", "apelido_teclado", "apagar_dados", "derrota", "derrota_diario", "ranking"
]

# [nome, tamanho visivel, safe area]
const VIEWPORTS: Array = [
	["360x640", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0)],
	["360x800", Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0)],
]

var _store_original: OptionsStore = null


func before_each() -> void:
	_store_original = Global.opcoes
	DirAccess.remove_absolute(TEMP_OPCOES)
	Global.usar_options_store(OptionsStore.new(TEMP_OPCOES))
	# Modo A (Flick): e o que mostra o slider de Sensibilidade, o pior caso de altura das Opcoes
	Global.set_touch_mode(TouchMode.Modo.A)


func after_each() -> void:
	Global.usar_options_store(_store_original)
	DirAccess.remove_absolute(TEMP_OPCOES)


func _item(nome: String, rect: Rect2, alvo: bool) -> Dictionary:
	return {"nome": nome, "rect": rect, "alvo": alvo}


# Menor distancia entre dois retangulos (0 se tocam ou se cobrem); mesma medida do `test_telas_layout.gd`.
func _separacao(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return maxf(dx, dy)


# Verificador de uma tela: cada item e {nome, rect, alvo}. Devolve uma linha por violacao (vazio = tela conforme).
func _verificar(tela: String, viewport: String, safe: Rect2, itens: Array) -> Array[String]:
	var achados: Array[String] = []
	var alvos: Array = []
	for item: Dictionary in itens:
		var r: Rect2 = item["rect"]
		var id := "%s %s %s" % [tela, viewport, item["nome"]]
		if not safe.encloses(r):
			achados.append("%s %s %s (rect %s)" % [id, K_FORA, safe, r])
		if not bool(item["alvo"]):
			continue
		alvos.append(item)
		var menor: float = minf(r.size.x, r.size.y)
		if menor < ALVO_MIN:
			achados.append("%s %s %s (rect %s)" % [id, K_ALVO, ALVO_MIN, r])
		var esquerda: float = r.position.x - safe.position.x
		var direita: float = safe.end.x - r.end.x
		if esquerda < MARGEM_MIN or direita < MARGEM_MIN:
			achados.append("%s %s %s (rect %s)" % [id, K_MARGEM, MARGEM_MIN, r])
	for i in alvos.size():
		for j in range(i + 1, alvos.size()):
			var a: Rect2 = alvos[i]["rect"]
			var b: Rect2 = alvos[j]["rect"]
			var sep: float = _separacao(a, b)
			if sep < ESPACO_MIN:
				achados.append("%s %s: %s x %s %s %s (separacao %s)" % [tela, viewport, alvos[i]["nome"], alvos[j]["nome"], K_ESPACO, ESPACO_MIN, sep])
	return achados


func _contem(achados: Array[String], marcador: String) -> int:
	var n := 0
	for linha in achados:
		if linha.contains(marcador):
			n += 1
	return n


# Opcoes (modo A: com a Sensibilidade): placa, 3 sliders (area de toque de 48), Toque, Ver tutorial, Privacidade e Voltar.
func _itens_opcoes(vis: Vector2, safe: Rect2) -> Array:
	var o := OptionsScreen.new()
	add_child_autofree(o)
	o.aplicar_layout(vis, safe)
	assert_gt(o.rect_sensibilidade().size.y, 0.0, "fixture: o modo A mostra o slider de Sensibilidade")
	return [
		_item("placa", o.rect_bloco(), false),
		_item("slider Musica", o.rect_music(), true),
		_item("slider Efeitos", o.rect_sfx(), true),
		_item("slider Sensibilidade", o.rect_sensibilidade(), true),
		_item("Toque", o.rect_toque(), true),
		_item("Ver tutorial", o.rect_ver_tutorial(), true),
		_item("Privacidade", o.rect_privacidade(), true),
		_item("Voltar", o.rect_voltar(), true),
	]


func _itens_privacidade(vis: Vector2, safe: Rect2) -> Array:
	var p := PrivacidadeScreen.new()
	add_child_autofree(p)
	p.configurar_ranking(true, "dev")
	p.aplicar_layout(vis, safe)
	return [
		_item("placa", p.rect_painel(), false),
		_item("titulo", p.rect_titulo(), false),
		_item("texto do apelido", p.rect_apelido_texto(), false),
		_item("Definir apelido", p.rect_apelido(), true),
		_item("Ver politica", p.rect_politica(), true),
		_item("aviso", p.rect_aviso(), false),
		_item("Apagar meus dados", p.rect_apagar(), true),
		_item("Voltar", p.rect_voltar(), true),
	]


# Apelido: o campo de texto e alvo (o `LineEdit` recebe o toque); `teclado` liga a placa compacta (sem titulo).
func _itens_apelido(vis: Vector2, safe: Rect2, teclado: bool) -> Array:
	var a := ApelidoDialogo.new()
	add_child_autofree(a)
	if teclado:
		a.teclado_aberto = func() -> bool: return true
		a.atualizar_teclado()
		assert_true(a.teclado_ativo(), "fixture: o teclado virtual esta aberto")
	a.aplicar_layout(vis, safe)
	var itens: Array = [
		_item("placa", a.rect_painel(), false),
		_item("dica", a.rect_dica(), false),
		_item("campo", a.rect_campo(), true),
		_item("Salvar", a.rect_salvar(), true),
		_item("Cancelar", a.rect_cancelar(), true),
	]
	if not teclado:
		itens.append(_item("titulo", a.rect_titulo(), false))
	return itens


func _itens_apagar(vis: Vector2, safe: Rect2) -> Array:
	var g := ApagarDadosDialogo.new()
	add_child_autofree(g)
	g.aplicar_layout(vis, safe)
	return [
		_item("placa", g.rect_painel(), false),
		_item("texto", g.rect_texto(), false),
		_item("texto secundario", g.rect_texto_sec(), false),
		_item("Apagar", g.rect_primario(), true),
		_item("Cancelar", g.rect_cancelar(), true),
	]


# Derrota com os 3 botoes (`jogar_de_novo`) ou sem `Jogar de novo` (Diario: o botao oculto nao tem retangulo).
func _itens_derrota(vis: Vector2, safe: Rect2, jogar_de_novo: bool) -> Array:
	var d := DerrotaOverlay.new()
	add_child_autofree(d)
	d.aplicar_layout(vis, safe)
	d.definir_permite_jogar_de_novo(jogar_de_novo)
	var itens: Array = [
		_item("placa", d.rect_painel(), false),
		_item("titulo", d.rect_titulo(), false),
		_item("rotulo Pontos", d.rect_rotulo_pontos(), false),
		_item("pontos", d.rect_pontos(), false),
		_item("icone recorde esq", d.rect_icone_recorde(0), false),
		_item("icone recorde dir", d.rect_icone_recorde(1), false),
		_item("resumo", d.rect_resumo(), false),
		_item("Ver ranking", d.rect_ver_ranking(), true),
		_item("Menu", d.rect_menu(), true),
	]
	if jogar_de_novo:
		itens.append(_item("Jogar de novo", d.rect_jogar_de_novo(), true))
	else:
		assert_eq(d.rect_jogar_de_novo(), Rect2(), "fixture: sem Jogar de novo o retangulo e vazio")
	return itens


# Ranking: alvos = fechar, setas e as 3 abas (o plano T5); o seletor de modo (`pilula`, texto de 200 px entre as setas) e a lista
# arrastavel nao entram como botao. `Tentar de novo` so aparece offline/erro, mas o retangulo do layout existe sempre.
func _itens_ranking(vis: Vector2, safe: Rect2) -> Array:
	var r := RankingTela.new()
	add_child_autofree(r)
	r.configurar_ranking(false)
	r.configurar_ja_enviado(false)
	r.aplicar_layout(vis, safe)
	return [
		_item("titulo", r.rect_titulo(), false),
		_item("fechar", r.rect_voltar(), true),
		_item("seta esq", r.rect_item(RankingTela.Item.SETA_ESQ), true),
		_item("seletor de modo", r.rect_item(RankingTela.Item.PILULA), false),
		_item("seta dir", r.rect_item(RankingTela.Item.SETA_DIR), true),
		_item("aba Geral", r.rect_item(RankingTela.Item.ESC_GERAL), true),
		_item("aba Semana", r.rect_item(RankingTela.Item.ESC_SEMANA), true),
		_item("aba Hoje", r.rect_item(RankingTela.Item.ESC_HOJE), true),
		_item("lista", r.rect_lista(), false),
		_item("rodape", r.rect_rodape(), false),
		_item("Tentar de novo", r.rect_item(RankingTela.Item.TENTAR), true),
		_item("apelido", r.rect_item(RankingTela.Item.APELIDO), true),
	]


func _itens_da_tela(tela: String, vis: Vector2, safe: Rect2) -> Array:
	match tela:
		"opcoes":
			return _itens_opcoes(vis, safe)
		"privacidade":
			return _itens_privacidade(vis, safe)
		"apelido":
			return _itens_apelido(vis, safe, false)
		"apelido_teclado":
			return _itens_apelido(vis, safe, true)
		"apagar_dados":
			return _itens_apagar(vis, safe)
		"derrota":
			return _itens_derrota(vis, safe, true)
		"derrota_diario":
			return _itens_derrota(vis, safe, false)
	return _itens_ranking(vis, safe)


# C1725 [mutacao]: varredura por tela x viewport; retangulos na safe area, alvo >= 48, margem lateral >= 8, espaco >= 8.
func test_c1725_telas_cabem_na_safe_area_com_alvo_48_margem_8_e_espaco_8_em_360x640_e_360x800() -> void:
	var violacoes: Array[String] = []
	var varridos := 0
	for v: Array in VIEWPORTS:
		var vis: Vector2 = v[1]
		var safe: Rect2 = v[2]
		for tela: String in TELAS:
			var itens: Array = _itens_da_tela(tela, vis, safe)
			assert_gt(itens.size(), 3, "C1725: %s %s tem retangulos para medir" % [tela, v[0]])
			varridos += 1
			violacoes.append_array(_verificar(tela, v[0], safe, itens))
	assert_eq(varridos, TELAS.size() * VIEWPORTS.size(), "C1725: 8 layouts x 2 viewports varridos")
	var primeira: String = violacoes[0].substr(0, 56) if not violacoes.is_empty() else "nenhuma"
	assert_eq(violacoes.size(), 0, "C1725: violacoes de layout, a 1a: %s" % primeira)


# C1726 [mutacao]: o verificador reprova o caso invertido (rect fora da safe area, alvo de 40 px, espaco de 4 px e margem de 4).
func test_c1726_verificador_reprova_rect_fora_alvo_de_40_e_espaco_de_4() -> void:
	var safe := Rect2(0.0, 0.0, 360.0, 640.0)
	# Base da producao: o fechar real do Ranking (48x48, margem 8) e um vizinho a 8 px; encolher o fechar quebra esta base
	var ranking := RankingTela.new()
	add_child_autofree(ranking)
	ranking.aplicar_layout(Vector2(360.0, 640.0), safe)
	var fechar: Rect2 = ranking.rect_voltar()
	var da_producao: Array = [
		_item("fechar", fechar, true),
		_item("vizinho", Rect2(fechar.position.x, fechar.end.y + ESPACO_MIN, ALVO_MIN, ALVO_MIN), true),
	]
	assert_eq(_verificar("neg", "producao", safe, da_producao).size(), 0, "C1726: o fechar real do Ranking e um vizinho a 8 px passam limpos")
	# Base conforme no limite exato: alvo de 48, margem de 8 e vao de 8 entre os dois alvos
	var conforme: Array = [
		_item("a", Rect2(MARGEM_MIN, 100.0, 344.0, ALVO_MIN), true),
		_item("b", Rect2(MARGEM_MIN, 100.0 + ALVO_MIN + ESPACO_MIN, 344.0, ALVO_MIN), true),
	]
	assert_eq(_verificar("neg", "base", safe, conforme).size(), 0, "C1726: o caso conforme (alvo 48, margem 8, vao 8) passa limpo")

	var fora: Array[String] = _verificar("neg", "fora", safe, [_item("x", Rect2(300.0, 600.0, 100.0, 100.0), false)])
	assert_eq(_contem(fora, K_FORA), 1, "C1726: rect fora da safe area e reprovado")

	var pequeno: Array[String] = _verificar("neg", "alvo", safe, [_item("x", Rect2(100.0, 100.0, 40.0, 40.0), true)])
	assert_eq(_contem(pequeno, K_ALVO), 1, "C1726: alvo de 40 px e reprovado")

	var colado: Array[String] = _verificar(
		"neg", "espaco", safe, [_item("a", Rect2(100.0, 100.0, 48.0, 48.0), true), _item("b", Rect2(100.0, 152.0, 48.0, 48.0), true)]
	)
	assert_eq(_contem(colado, K_ESPACO), 1, "C1726: espaco de 4 px entre alvos e reprovado")

	var encostado: Array[String] = _verificar("neg", "margem", safe, [_item("x", Rect2(4.0, 100.0, 48.0, 48.0), true)])
	assert_eq(_contem(encostado, K_MARGEM), 1, "C1726: margem lateral de 4 px e reprovada")

	# Caso invertido inteiro: dois alvos de 40 px a 4 px um do outro, saindo pela direita da safe area
	var invertido: Array[String] = _verificar(
		"neg",
		"invertido",
		safe,
		[_item("a", Rect2(340.0, 100.0, 40.0, 40.0), true), _item("b", Rect2(340.0, 144.0, 40.0, 40.0), true)]
	)
	assert_eq(_contem(invertido, K_FORA), 2, "C1726: os 2 retangulos do caso invertido saem da safe area")
	assert_eq(_contem(invertido, K_ALVO), 2, "C1726: os 2 alvos de 40 px do caso invertido sao reprovados")
	assert_eq(_contem(invertido, K_MARGEM), 2, "C1726: a margem lateral negativa do caso invertido e reprovada")
	assert_eq(_contem(invertido, K_ESPACO), 1, "C1726: o espaco de 4 px do caso invertido e reprovado")


# C1727 [mutacao]: constantes remedidas conferidas contra o yaml (valores escritos a mao a partir de `telas/ranking.yaml`,
# `derrota.yaml` e `apelido.yaml`; nunca recalculados da implementacao).
func test_c1727_constantes_remedidas_da_lista_do_ranking_da_derrota_e_do_campo_conferem_com_o_yaml() -> void:
	# ranking.yaml: painel `linha` 344x44, passo 48 (y=192, 240, 288...)
	assert_eq(RankingLista.LINHA_ALTURA, 44.0, "C1727: RankingLista.LINHA_ALTURA = 44 (yaml linha 344x44)")
	assert_eq(RankingLista.LINHA_PASSO, 48.0, "C1727: RankingLista.LINHA_PASSO = 48 (yaml: y=192, 240, 288...)")
	assert_eq(RankingTela.LINHA_ALTURA, 44.0, "C1727: RankingTela.LINHA_ALTURA = 44")
	assert_eq(RankingTela.LINHA_PASSO, 48.0, "C1727: RankingTela.LINHA_PASSO = 48")

	# Por viewport: [nome, visivel, safe, y do rodape (base-44), y do numero da derrota, y do campo do apelido]
	# 640: derrota y0 = (640 - 456) / 2 = 92 (+96 do numero = 188, yaml -132 em `meio`); apelido y0 = 154 (+108 = 262, yaml -58 em `meio`)
	# 800: derrota y0 = 172 (+96 = 268); apelido y0 = 234 (+108 = 342)
	var casos: Array = [
		["360x640", Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0), 596.0, 188.0, 262.0],
		["360x800", Vector2(360.0, 800.0), Rect2(0.0, 0.0, 360.0, 800.0), 756.0, 268.0, 342.0],
	]
	for c: Array in casos:
		var nome: String = c[0]
		var vis: Vector2 = c[1]
		var safe: Rect2 = c[2]
		var r := RankingTela.new()
		add_child_autofree(r)
		r.configurar_ranking(false)
		r.configurar_ja_enviado(false)
		r.aplicar_layout(vis, safe)
		assert_eq(r.rect_voltar(), Rect2(304.0, 8.0, 48.0, 48.0), "C1727: %s fechar do ranking = 48x48 em (304, 8)" % nome)
		assert_eq(r.rect_item(RankingTela.Item.SETA_ESQ), Rect2(40.0, 72.0, 48.0, 48.0), "C1727: %s seta esq 48x48 em (40, 72)" % nome)
		assert_eq(r.rect_item(RankingTela.Item.SETA_DIR), Rect2(272.0, 72.0, 48.0, 48.0), "C1727: %s seta dir 48x48 em (272, 72)" % nome)
		assert_eq(r.rect_item(RankingTela.Item.ESC_GERAL), Rect2(8.0, 132.0, 108.0, 48.0), "C1727: %s aba Geral 108x48 em (8, 132)" % nome)
		assert_eq(r.rect_item(RankingTela.Item.ESC_SEMANA), Rect2(126.0, 132.0, 108.0, 48.0), "C1727: %s aba Semana 108x48 em (126, 132)" % nome)
		assert_eq(r.rect_item(RankingTela.Item.ESC_HOJE), Rect2(244.0, 132.0, 108.0, 48.0), "C1727: %s aba Hoje 108x48 em (244, 132)" % nome)
		assert_eq(r.rect_lista(), Rect2(8.0, 192.0, 344.0, 384.0), "C1727: %s lista = 8 linhas de passo 48 em (8, 192), ate y=576" % nome)
		assert_eq(r.rect_rodape(), Rect2(8.0, float(c[3]), 344.0, 28.0), "C1727: %s rodape 344x28 em base-44" % nome)

		var d := DerrotaOverlay.new()
		add_child_autofree(d)
		d.aplicar_layout(vis, safe)
		d.definir_permite_jogar_de_novo(true)
		assert_eq(d.rect_pontos(), Rect2(8.0, float(c[4]), 344.0, 64.0), "C1727: %s rect_pontos da derrota = (8, y, 344, 64)" % nome)

		var a := ApelidoDialogo.new()
		add_child_autofree(a)
		a.aplicar_layout(vis, safe)
		assert_eq(a.rect_campo(), Rect2(36.0, float(c[5]), 288.0, 52.0), "C1727: %s rect_campo do apelido = (36, y, 288, 52)" % nome)
