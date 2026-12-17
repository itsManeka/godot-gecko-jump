extends GutTest

# f752 T16: validacao estatica dos 3 roteiros novos que usam o seam `?ranking=falso` (test/smoke/{apelido,apagar-dados,
# ranking-foco}.smoke.json). Nao sobe export nem navegador (o game-smoke do `final` os joga). Os cliques sao conferidos
# contra os retangulos reais das telas no viewport 360x640 (escala 1), nunca por literal.

const PASTA: String = "res://test/smoke/"
const STAGE: String = "res://scenes/Stage.tscn"
const NOVOS: Array[String] = ["apelido", "apagar-dados", "ranking-foco"]
# f847 T12: roteiros das telas de conta (tambem com `?ranking=falso`); os acima ficam como estao
const NOVOS_CONTA: Array[String] = ["derrota-convite-sem-conta", "conta-google", "conta-entrada"]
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
		"apagar_primario": apagar.rect_primario().get_center(),
		"menu_ranking": stage.ranking_botao.rect_botao().get_center(),
		"play": (stage.get_node("CanvasLayer/Play") as Control).get_global_rect().get_center(),
	}
	# f847 T12: alvos das telas de conta (Ranking com o convite, linha Conta da Privacidade, ContaTela por passo)
	centros["ranking_convite"] = stage.ranking_tela.rect_item(RankingTela.Item.CONVITE).get_center()
	centros["ranking_voltar"] = stage.ranking_tela.rect_item(RankingTela.Item.VOLTAR).get_center()
	centros["privacidade_conta"] = stage.privacidade_screen.rect_conta().get_center()
	var conta: ContaTela = add_child_autofree(ContaTela.new())
	conta.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	centros["conta_entrar_email"] = conta.rect_acao(ContaTela.Acao.IR_ENTRAR).get_center()
	centros["conta_google"] = conta.rect_acao(ContaTela.Acao.GOOGLE).get_center()
	centros["conta_voltar"] = conta.rect_acao(ContaTela.Acao.VOLTAR).get_center()
	conta.fluxo.voltar_a_conta()
	conta.fluxo.iniciar_google("")
	conta.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	centros["google_cancelar"] = conta.rect_acao(ContaTela.Acao.VOLTAR).get_center()
	conta.fluxo.voltar_a_conta()
	conta.fluxo.escolher(ContaFluxo.Passo.ENTRAR)
	conta.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	centros["campo_email"] = conta.rect_item(ContaTela.Item.CAMPO_EMAIL).get_center()
	centros["campo_senha"] = conta.rect_item(ContaTela.Item.CAMPO_SENHA).get_center()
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
	# f847 T10.corr1: o dialogo fecha direto ao salvar, sem o clique no OK
	_confere_cliques("apelido", ["play", "pausa_opcoes", "privacidade", "definir_apelido", "apelido_salvar"], centros)
	# f847 T9.corr2: so conta real verificada tem apelido, entao o roteiro que abre o dialogo usa o seam `?conta=sem-apelido`
	assert_true("conta=sem-apelido" in str(_carregar("apelido").get("path", "")), "T9.corr2: apelido abre com a conta real sem apelido")
	assert_true("conta=sem-apelido" in str(_carregar("ranking-foco").get("path", "")), "T9.corr2: ranking-foco abre com a conta real sem apelido")
	_confere_cliques("apagar-dados", ["play", "pausa_opcoes", "privacidade", "apagar_meus_dados", "apagar_primario", "apagar_primario", "apagar_primario"], centros)
	_confere_cliques("ranking-foco", ["menu_ranking", "apelido_salvar"], centros)
	var passos_foco := _passos("ranking-foco")
	assert_true((passos_foco[passos_foco.size() - 1] as Dictionary).has("shots"), "C1733: ranking-foco termina com a rajada do Ranking")
	# Nenhum roteiro anterior passa a usar o parametro do seam
	for nome in _nomes_da_pasta():
		if NOVOS.has(nome) or NOVOS_CONTA.has(nome):
			continue
		assert_false(PARAMETRO in str(_carregar(nome).get("path", "")), "C1733: o roteiro pre-existente %s nao usa ?ranking=falso" % nome)


# Texto que os passos `press` do roteiro digitam (Enter = "|"): KeyX = x, DigitN = N, Shift+Digit2 = "@", Period = "."
func _texto_digitado(nome: String) -> String:
	var texto: String = ""
	for passo in _passos(nome):
		if not (passo as Dictionary).has("press"):
			continue
		var tecla: String = str(passo["press"])
		if tecla == "KeyP":
			# a acao `pause` (Menu do overlay de derrota), nao texto
			continue
		if tecla.begins_with("Key"):
			texto += tecla.substr(3).to_lower()
		elif tecla.begins_with("Digit"):
			texto += tecla.substr(5)
		elif tecla == "Shift+Digit2":
			texto += "@"
		elif tecla == "Period":
			texto += "."
		elif tecla == "Enter":
			texto += "|"
		else:
			texto += "<%s>" % tecla
	return texto


func _confere_roteiro_de_conta(nome: String) -> void:
	var spec := _carregar(nome)
	assert_gt(spec.size(), 0, "%s existe e parseia como objeto JSON" % nome)
	var caminho: String = str(spec.get("path", ""))
	assert_true(caminho.begins_with("index.html?"), "%s abre index.html com query string" % nome)
	assert_true(PARAMETRO in caminho, "%s abre com ?ranking=falso" % nome)
	assert_true("tutorial=visto" in caminho, "%s pula o tutorial" % nome)
	assert_eq(spec.get("viewport", []), [360.0, 640.0], "%s joga em 360x640 (escala 1)" % nome)
	var passos := _passos(nome)
	assert_eq((passos[0] as Dictionary).get("expect", {}), {"state": "menu"}, "%s espera o menu antes de agir" % nome)
	for i in passos.size():
		var passo: Dictionary = passos[i]
		if passo.has("expect"):
			assert_gte(int(passo.get("timeout_ms", 0)), TIMEOUT_MIN_MS, "%s: todo expect tem timeout_ms >= 3000" % nome)
		if passo.has("shots"):
			var anterior: Dictionary = passos[i - 1]
			assert_gte(int(anterior.get("wait", 0)), 250, "%s: a rajada %s vem depois de esperar a entrada da tela" % [nome, str(passo.get("name", ""))])


# C2170 [mutacao]: derrota sem conta -> convite do ranking -> continuar sem conta -> Menu; cada clique cai no centro do alvo real
func test_c2170_roteiro_derrota_convite_continuar_sem_conta_termina_no_menu_com_cliques_nos_alvos_reais() -> void:
	var nome: String = "derrota-convite-sem-conta"
	var centros := _centros()
	_confere_roteiro_de_conta(nome)
	_confere_cliques(
		nome,
		["play", "menu_ranking", "ranking_convite", "conta_voltar", "ranking_voltar", "play"],
		centros
	)
	assert_false("semderrota" in str(_carregar(nome).get("path", "")), "C2170: derrota com a regra real (sem semderrota)")
	var estados: Array = []
	for passo in _passos(nome):
		if (passo as Dictionary).has("expect"):
			estados.append((passo["expect"] as Dictionary).get("state", null))
	assert_eq(estados, ["menu", "playing", "lost", "menu", "menu", "playing"], "C2170: menu, partida, derrota, Menu, Menu depois de continuar sem conta e outra partida (nao travou)")
	assert_eq(_texto_digitado(nome), "", "C2170: sem conta real o Ranking nao abre o dialogo de apelido: nada a digitar")
	var passos := _passos(nome)
	assert_true((passos[passos.size() - 2] as Dictionary).has("click"), "C2170: o Play do Menu inicia a partida depois de continuar sem conta")


# C2171 [mutacao]: tela de conta -> Google (falso) mostra codigo e link -> Cancelar volta a Conta
func test_c2171_roteiro_google_mostra_codigo_e_link_e_cancelar_volta_a_conta() -> void:
	var nome: String = "conta-google"
	var centros := _centros()
	_confere_roteiro_de_conta(nome)
	_confere_cliques(
		nome,
		["play", "pausa_opcoes", "privacidade", "privacidade_conta", "conta_google", "google_cancelar", "conta_voltar"],
		centros
	)
	var nomes_de_shots: Array = []
	for passo in _passos(nome):
		if (passo as Dictionary).has("shots"):
			nomes_de_shots.append(str(passo.get("name", "")))
	assert_eq(
		nomes_de_shots,
		["conta-menu", "google-codigo-e-link", "conta-apos-cancelar", "privacidade-apos-conta"],
		"C2171: Conta, Google com codigo e link, Conta de novo apos Cancelar e a Privacidade"
	)
	assert_ne(centros["google_cancelar"], centros["conta_voltar"], "C2171: o Cancelar do Google nao e o Voltar do menu Conta (alvos distintos)")


# C2172: entrada no falso (digitacao por press; sonda `Shift+Digit2` e `Period`): e-mail, senha e envio por Enter
func test_c2172_roteiro_de_entrada_digita_email_e_senha_e_envia_com_enter() -> void:
	var nome: String = "conta-entrada"
	var centros := _centros()
	_confere_roteiro_de_conta(nome)
	_confere_cliques(nome, ["play", "pausa_opcoes", "privacidade", "privacidade_conta", "conta_entrar_email", "campo_senha"], centros)
	var email: String = RankingBackendFalso.CONTA_EXISTENTE_EMAIL
	var senha: String = RankingBackendFalso.CONTA_EXISTENTE_SENHA
	assert_eq(_texto_digitado(nome), "%s%s|" % [email, senha], "C2172: digita o e-mail e a senha da conta existente do falso (o e-mail direto no foco inicial, um clique no campo de senha) e envia com Enter")
