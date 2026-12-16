extends GutTest

# f752 T16: validacao estatica dos 3 roteiros novos que usam o seam `?ranking=falso` (test/smoke/{apelido,apagar-dados,
# ranking-foco}.smoke.json). Nao sobe export nem navegador (o game-smoke do `final` os joga). Os cliques sao conferidos
# contra os retangulos reais das telas no viewport 360x640 (escala 1), nunca por literal.

const PASTA: String = "res://test/smoke/"
const STAGE: String = "res://scenes/Stage.tscn"
const NOVOS: Array[String] = ["apelido", "apagar-dados", "ranking-foco"]
const PARAMETRO: String = "ranking=falso"
# Tween de entrada das telas (~180 ms) + folga: o roteiro espera isto antes de cada rajada
const ESPERA_MIN_MS: int = 300
const TIMEOUT_MIN_MS: int = 3000
const TOLERANCIA_CENTRO: float = 1.0

var _espelho_original: bool
var _modo_toque_original: int


func before_each() -> void:
	_espelho_original = Global.tutorial_visto_espelho
	_modo_toque_original = Global.get_touch_mode()
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false


func after_each() -> void:
	Global.set_touch_mode(_modo_toque_original, false)
	Global.tutorial_visto_espelho = _espelho_original
	Global.platforms = []
	Global.iniciado = false


func _carregar(nome: String) -> Dictionary:
	var arquivo := FileAccess.open(PASTA + nome + ".smoke.json", FileAccess.READ)
	if arquivo == null:
		return {}
	var parsed: Variant = JSON.parse_string(arquivo.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _passos(nome: String) -> Array:
	return _carregar(nome).get("steps", [])


# Centros (logicos = px do viewport 360x640) dos alvos que os roteiros novos clicam, lidos dos nos reais.
func _centros() -> Dictionary:
	Global.set_touch_mode(TouchMode.Modo.B, false)
	var stage: Node = add_child_autofree(load(STAGE).instantiate())
	var scroll: Node = stage.get_node("ScrollLevel")
	stage.remove_child(scroll)
	scroll.free()
	stage.apply_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var pausa: PauseOverlay = stage.pause_overlay
	pausa.definir_permite_sair(true)
	pausa.definir_permite_reiniciar(true)
	var apelido := ApelidoDialogo.new()
	var apagar := ApagarDadosDialogo.new()
	# Os roteiros rodam com `?ranking=falso` (ranking ligado): a Privacidade ganha a linha Conta e a placa mede 552 (+30 px nos
	# botoes abaixo do topo); o GUT roda com o ranking desligado, entao liga o mesmo estado da subtela antes de medir
	stage.privacidade_screen.configurar_ranking(true, "")
	var centros: Dictionary = {
		"pausa_opcoes": pausa.rect_opcoes().get_center(),
		"privacidade": stage.options_screen.rect_privacidade().get_center(),
		"definir_apelido": stage.privacidade_screen.rect_apelido().get_center(),
		"apagar_meus_dados": stage.privacidade_screen.rect_apagar().get_center(),
		"apelido_salvar": apelido.rect_salvar().get_center(),
		"apelido_ok": apelido.rect_ok().get_center(),
		"apagar_primario": apagar.rect_primario().get_center(),
		"menu_ranking": stage.ranking_botao.rect_botao().get_center(),
		"play": (stage.get_node("CanvasLayer/Play") as Control).get_global_rect().get_center(),
	}
	apelido.free()
	apagar.free()
	return centros


func _cliques(nome: String) -> Array[Vector2]:
	var saida: Array[Vector2] = []
	for passo in _passos(nome):
		if (passo as Dictionary).has("click"):
			var c: Array = (passo as Dictionary)["click"]
			saida.append(Vector2(float(c[0]), float(c[1])))
	return saida


func _confere_cliques(nome: String, alvos: Array[String], centros: Dictionary) -> void:
	var cliques := _cliques(nome)
	assert_eq(cliques.size(), alvos.size(), "C1733: %s tem %d cliques" % [nome, alvos.size()])
	for i in mini(cliques.size(), alvos.size()):
		var centro: Vector2 = centros[alvos[i]]
		assert_true(cliques[i].distance_to(centro) <= TOLERANCIA_CENTRO, "C1733: %s clique %d %s fora do centro de %s %s" % [nome, i, cliques[i], alvos[i], centro])


func _nomes_da_pasta() -> Array[String]:
	var saida: Array[String] = []
	var pasta := DirAccess.open(PASTA)
	assert_not_null(pasta, "a pasta de roteiros abre")
	if pasta == null:
		return saida
	for arquivo in pasta.get_files():
		if arquivo.ends_with(".smoke.json"):
			saida.append(arquivo.trim_suffix(".smoke.json"))
	return saida


func test_c1733_roteiros_novos_abrem_com_o_seam_esperam_o_estado_e_clicam_os_alvos_novos() -> void:
	var centros := _centros()
	for nome in NOVOS:
		var spec := _carregar(nome)
		assert_gt(spec.size(), 0, "C1733: %s existe e parseia como objeto JSON" % nome)
		var caminho: String = str(spec.get("path", ""))
		assert_true(caminho.begins_with("index.html?"), "C1733: %s abre index.html com query string" % nome)
		assert_true(PARAMETRO in caminho, "C1733: %s abre com ?ranking=falso" % nome)
		assert_true("tutorial=visto" in caminho, "C1733: %s pula o tutorial" % nome)
		assert_eq(spec.get("viewport", []), [360.0, 640.0], "C1733: %s joga em 360x640 (escala 1)" % nome)
		var passos := _passos(nome)
		assert_eq((passos[0] as Dictionary).get("expect", {}), {"state": "menu"}, "C1733: %s espera o menu antes de agir" % nome)
		var viu_playing: bool = false
		for i in passos.size():
			var passo: Dictionary = passos[i]
			if passo.has("expect"):
				assert_gte(int(passo.get("timeout_ms", 0)), TIMEOUT_MIN_MS, "C1733: %s: todo expect tem timeout_ms >= 3000" % nome)
				if (passo["expect"] as Dictionary).get("state", null) == "playing":
					viu_playing = true
			# o unico clique antes do `playing` e o que inicia a partida: o centro do Play real do menu
			var inicia_pelo_play: bool = false
			if passo.has("click"):
				var c: Array = passo["click"]
				inicia_pelo_play = not viu_playing and Vector2(float(c[0]), float(c[1])).distance_to(centros["play"]) <= TOLERANCIA_CENTRO
			if passo.has("click") and nome != "ranking-foco" and not inicia_pelo_play:
				assert_true(viu_playing, "C1733: %s so clica nos overlays depois de esperar playing" % nome)
			if passo.has("shots"):
				var anterior: Dictionary = passos[i - 1]
				assert_gte(int(anterior.get("wait", 0)), ESPERA_MIN_MS, "C1733: %s: a rajada %s vem depois de esperar a entrada da tela (>= 300 ms)" % [nome, str(passo.get("name", ""))])
	_confere_cliques("apelido", ["play", "pausa_opcoes", "privacidade", "definir_apelido", "apelido_salvar", "apelido_ok"], centros)
	_confere_cliques("apagar-dados", ["play", "pausa_opcoes", "privacidade", "apagar_meus_dados", "apagar_primario", "apagar_primario", "apagar_primario"], centros)
	_confere_cliques("ranking-foco", ["menu_ranking", "apelido_salvar", "apelido_ok"], centros)
	var passos_foco := _passos("ranking-foco")
	assert_true((passos_foco[passos_foco.size() - 1] as Dictionary).has("shots"), "C1733: ranking-foco termina com a rajada do Ranking")
	# Nenhum roteiro anterior passa a usar o parametro do seam
	for nome in _nomes_da_pasta():
		if NOVOS.has(nome):
			continue
		assert_false(PARAMETRO in str(_carregar(nome).get("path", "")), "C1733: o roteiro pre-existente %s nao usa ?ranking=falso" % nome)
