extends GutTest

# Validacao estatica dos roteiros de smoke (test/smoke/*.smoke.json): seed no path, passos `expect` e contrato do
# runner (chaves publicadas pela ponte GameState, operadores eq/ne/gt/gte/lt/lte) e orcamento de tempo das rajadas
# `moving: true` desde o Play (issue #40). Nao sobe export nem navegador.

const PASTA: String = "res://test/smoke/"
const ROTEIROS: Array[String] = [
	"camaleao",
	"camera-cruza-limite",
	"desacelera",
	"estagio",
	"estagio-alto",
	"fundo-e3",
	"fundo-nevoa",
	"gecko",
	"janela-larga-1280x720",
	"musica",
	"pausa-foco",
	"power-up",
	"power-up-efeito",
	"power-up-efeito-relogio",
	"retrato-1080x2400",
	"retrato-1080x2772",
	"retrato-1170x2532",
	"retrato-720x1280",
	"retrato-pontua-1080x2772",
	"retrato-queda-720x1280",
	"toque",
	"toque-modo-a",
	"toque-modo-b",
	"tutorial",
	"tutorial-reabertura",
	"tutorial-teclado",
]
const ROTEIROS_LONGOS: Array[String] = [
	"gecko",
	"retrato-1080x2400",
	"retrato-1080x2772",
	"retrato-1170x2532",
	"retrato-720x1280",
]
# Fonte unica no codigo de producao (GameState): o teste estatico dos roteiros e o C804 usam a mesma lista/validador
const CHAVES_PUBLICADAS: Array[String] = GameState.CHAVES_PUBLICADAS
# Roteiros dos modos de jogo (seletor, Puro, Contra o tempo, Diario): fora de ROTEIROS porque o do Tempo espera `lost`
# pelo relogio e o do Diario espera `lost` pela queda do dia.
const ROTEIROS_MODOS: Array[String] = ["modos", "modo-puro", "modo-tempo", "modo-zen", "modo-diario"]
const ROTEIROS_SEMDERROTA: Array[String] = [
	"camaleao",
	"desacelera",
	"retrato-pontua-1080x2772",
	"estagio",
	"estagio-alto",
	"gecko",
	"musica",
	"pausa-foco",
	"power-up",
	"power-up-efeito",
	"power-up-efeito-relogio",
	"toque",
	"toque-modo-a",
	"toque-modo-b",
	"tutorial-reabertura",
	"retrato-1080x2400",
	"retrato-1080x2772",
	"retrato-1170x2532",
	"retrato-720x1280",
	"janela-larga-1280x720",
]
# f726 T3: roteiros que param a rolagem da curva (`semrolagem=1`); todos tambem usam `semderrota=1`.
const ROTEIROS_SEMROLAGEM: Array[String] = [
	"toque",
	"toque-modo-b",
	"retrato-1080x2772",
	"estagio-aviso-lenta",
	"estagio-aviso-lenta-1280x720",
	"estagio-aviso-lenta-1920x1080",
]
# Roteiros de test/smoke fora de ROTEIROS (sem as regras de orcamento/timeout/derrota dessa lista): o `expect` de cada um
# e conferido contra as chaves e operadores do contrato (`test_expect_usa_so_chaves_e_operadores_do_contrato`) e a lista
# serve ao C1863, que exige todo arquivo da pasta listado; roteiro novo entra numa lista, nao fica solto.
const ROTEIROS_FORA_DAS_LISTAS: Array[String] = [
	"apagar-dados",
	"apelido",
	"conta-entrada",
	"conta-google",
	"derrota-convite-sem-conta",
	"derrota-ranking",
	"derrota-ver-ranking",
	"estagio-1",
	"estagio-2",
	"estagio-aviso",
	"estagio-aviso-3",
	"estagio-aviso-fixa",
	"estagio-aviso-fixa-1280x720",
	"estagio-aviso-fixa-1920x1080",
	"estagio-aviso-lenta",
	"estagio-aviso-lenta-1280x720",
	"estagio-aviso-lenta-1920x1080",
	"gecko-troca-de-cor",
	"opcoes",
	"opcoes-persistencia",
	"pausa-retomada",
	"pausa-sair-reiniciar",
	"privacidade",
	"ranking",
	"ranking-foco",
	"segunda-chance",
]
const OPERADORES: Array[String] = ["eq", "ne", "gt", "gte", "lt", "lte"]
# Power-ups reais do registro de producao (ADR 0014); o roteiro de cada um passa `?powerup=<nome>` (so-debug).
const POWERUPS_REAIS: Array[String] = ["camaleao", "desacelera"]
# Duracao temporizada de Camaleao e Desacelera (ADR 0014: 5 s de tempo de jogo).
const DURACAO_POWERUP_MS: int = 5000
const TIMEOUT_MIN_APOS_QUEDA_MS: int = 3000
# Orcamento do tempo nominal (wait + (shots-1)*every) do Play ate o ultimo print de uma rajada moving true: a recarga
# pos-derrota so ocorre ~2,3 s depois do Play; 1,5 s deixa folga para a sobrecarga do screenshot (issue #40).
const ORCAMENTO_RAJADA_MOVING_MS: int = 1500
const FREEZE_SHOTS_PADRAO: int = 4
# Periodo de uma cor da cicladora (PlatformColorCycle, 3 s): o roteiro estagio-alto espera mais que isso entre os prints.
const TROCA_COR_MS: int = 3000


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


func _expects(nome: String) -> Array:
	var out: Array = []
	for passo in _passos(nome):
		if passo.has("expect"):
			out.append(passo)
	return out


func _checar_roteiro_com_seed(nome: String) -> void:
	var spec := _carregar(nome)
	assert_gt(spec.size(), 0, "o roteiro deve existir e parsear como objeto JSON")
	var caminho: String = str(spec.get("path", ""))
	assert_true(caminho.begins_with("index.html?"), "o path deve ser index.html com query string")
	assert_true("seed=" in caminho, "o path deve carregar seed=")


func _arquivos_com_sufixo(pasta: String, sufixo: String) -> Array[String]:
	var achados: Array[String] = []
	for nome in DirAccess.get_files_at(pasta):
		if nome.ends_with(sufixo):
			achados.append(nome)
	achados.sort()
	return achados


# C1863: a aula guiada tem os dois roteiros (1a partida e reabertura); a dica de toque (dica-toque*) e as dicas em partida
# nao tem mais roteiro nem lista
func test_c1863_tutorial_e_reabertura_listados_sem_dica_toque_e_sem_dicas_em_partida() -> void:
	var smokes: Array[String] = _arquivos_com_sufixo(PASTA, ".smoke.json")
	for nome in ["tutorial", "tutorial-reabertura"]:
		assert_true(ROTEIROS.has(nome), "C1863: %s esta em ROTEIROS" % nome)
		assert_true(smokes.has(nome + ".smoke.json"), "C1863: o roteiro %s existe" % nome)
	assert_true(ROTEIROS_SEMDERROTA.has("tutorial-reabertura"), "C1863: a reabertura usa semderrota")
	assert_false(ROTEIROS_SEMDERROTA.has("tutorial"), "C1863: o tutorial NAO usa semderrota (o passo racha nunca concluiria)")
	for removido in ["dica-toque", "dica-toque-a", "dica-borda", "dica-power-up", "dica-racha"]:
		assert_false(smokes.has(removido + ".smoke.json"), "C1863: o roteiro %s foi removido" % removido)
		assert_false(ROTEIROS.has(removido), "C1863: %s fora de ROTEIROS" % removido)
		assert_false(ROTEIROS_SEMDERROTA.has(removido), "C1863: %s fora de ROTEIROS_SEMDERROTA" % removido)
	for arquivo in smokes:
		var nome: String = arquivo.trim_suffix(".smoke.json")
		assert_false(nome.begins_with("dica"), "C1863: nenhum roteiro de dica sobra em test/smoke (%s)" % nome)
		assert_true(ROTEIROS.has(nome) or ROTEIROS_MODOS.has(nome) or ROTEIROS_COM_SELETOR.has(nome) or ROTEIROS_FORA_DAS_LISTAS.has(nome), "C1863: %s esta em alguma lista do validador" % nome)
	var caminho: String = str(_carregar("tutorial").get("path", ""))
	assert_true("seed=" in caminho and "dica=1" in caminho, "C1863: o tutorial tem seed e forca o toque (dica=1)")
	assert_false("tutorial=visto" in caminho, "C1863: o tutorial roda com user:// limpo (sem o seam visto)")
	assert_eq(_erros_do_roteiro("tutorial"), [], "C1863: todo passo do tutorial e valido no contrato do runner")
	var pular_aula: int = 0
	for passo in _passos("tutorial"):
		if passo.get("click", []) == [308.0, 32.0]:
			pular_aula += 1
	assert_eq(pular_aula, 1, "C1863: o tutorial conclui pelo Pular da aula em (308,32), nunca o (272,112) do card")


# C2021 [mutacao]: o roteiro de teclado esta registrado, joga com `user://` limpo e sem seam de toque/visto, e o `expect` de
# aula aberta depois do Play e o que o deixa vermelho se a aula de teclado nao abre
func test_c2021_tutorial_teclado_esta_registrado_sem_seams_e_espera_a_aula_aberta() -> void:
	var nome: String = "tutorial-teclado"
	var smokes: Array[String] = _arquivos_com_sufixo(PASTA, ".smoke.json")
	assert_true(smokes.has(nome + ".smoke.json"), "C2021: o roteiro %s existe" % nome)
	assert_true(ROTEIROS.has(nome), "C2021: %s esta em ROTEIROS" % nome)
	assert_false(ROTEIROS_SEMDERROTA.has(nome), "C2021: %s nao usa semderrota" % nome)
	_checar_roteiro_com_seed(nome)
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_false("dica=1" in caminho, "C2021: sem `?dica=1` (a aula de teclado exige nao haver toque)")
	assert_false("tutorial=visto" in caminho, "C2021: sem `?tutorial=visto` (user:// limpo)")
	assert_false("semderrota" in caminho, "C2021: sem semderrota")
	assert_eq(_erros_do_roteiro(nome), [], "C2021: todo passo e valido no contrato do runner")
	var passos := _passos(nome)
	var i_play: int = -1
	for i in passos.size():
		if _inicia_partida(passos, i):
			i_play = i
			break
	assert_gte(i_play, 0, "C2021: o roteiro inicia a partida pelo Play")
	var aberta_depois_do_play: bool = false
	var teclas: int = 0
	var pular_aula: int = 0
	for i in range(maxi(i_play, 0), passos.size()):
		var passo: Dictionary = passos[i]
		if passo.has("expect") and passo["expect"].get("tutorial", null) == "aberto":
			aberta_depois_do_play = true
		if passo.has("down"):
			teclas += 1
		if passo.get("click", []) == [308.0, 32.0]:
			pular_aula += 1
	assert_true(aberta_depois_do_play, "C2021: espera `tutorial: aberto` depois do Play (vermelho se a aula de teclado nao abre)")
	assert_gt(teclas, 0, "C2021: joga por teclado (down de seta/Espaco)")
	assert_eq(pular_aula, 1, "C2021: conclui pelo Pular da aula em (308,32)")


# C1881: a dica em partida saiu: so a aula guiada em assets/tutorial e nenhum roteiro dica-borda/-power-up/-racha; cada
# nome de ROTEIROS tem o seu arquivo
func test_c1881_so_primeira_partida_em_assets_tutorial_e_sem_smokes_de_dica_em_partida() -> void:
	assert_eq(_arquivos_com_sufixo("res://assets/tutorial/", ".json"), ["primeira_partida.json", "primeira_partida_teclado.json"], "assets/tutorial: so a aula de toque e a de teclado")
	var smokes: Array[String] = _arquivos_com_sufixo(PASTA, ".smoke.json")
	for removido in ["dica-borda", "dica-power-up", "dica-racha"]:
		assert_false(smokes.has(removido + ".smoke.json"), "C1881: o roteiro %s foi removido" % removido)
		assert_false(ROTEIROS.has(removido), "C1881: %s fora de ROTEIROS" % removido)
		assert_false(ROTEIROS_SEMDERROTA.has(removido), "C1881: %s fora de ROTEIROS_SEMDERROTA" % removido)
	for nome in ROTEIROS:
		assert_true(smokes.has(nome + ".smoke.json"), "C1881: o roteiro %s de ROTEIROS existe em test/smoke" % nome)


# C2173: os roteiros das telas de conta estao numa lista do validador, parseiam e so esperam chaves publicadas pela ponte
func test_c2173_roteiros_de_conta_estao_listados_e_validos_no_contrato_do_runner() -> void:
	for nome in ["derrota-convite-sem-conta", "conta-google", "conta-entrada"]:
		assert_true(ROTEIROS_FORA_DAS_LISTAS.has(nome), "C2173: %s esta em ROTEIROS_FORA_DAS_LISTAS" % nome)
		assert_gt(_passos(nome).size(), 0, "C2173: %s existe e tem passos" % nome)
		assert_eq(_erros_do_roteiro(nome), [], "C2173: todo passo de %s e valido no contrato do runner" % nome)
		for passo in _expects(nome):
			assert_eq(_chaves_nao_publicadas(passo["expect"]).size(), 0, "C2173: %s so espera chaves publicadas" % nome)


func test_gecko_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("gecko")


func test_janela_larga_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("janela-larga-1280x720")


func test_retrato_1080x2400_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("retrato-1080x2400")


func test_retrato_1080x2772_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("retrato-1080x2772")


func test_retrato_1170x2532_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("retrato-1170x2532")


func test_retrato_720x1280_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("retrato-720x1280")


func test_retrato_queda_parseia_e_tem_seed() -> void:
	_checar_roteiro_com_seed("retrato-queda-720x1280")


func test_retrato_pontua_parseia_com_seed_e_semderrota() -> void:
	_checar_roteiro_com_seed("retrato-pontua-1080x2772")
	var caminho: String = str(_carregar("retrato-pontua-1080x2772").get("path", ""))
	assert_true("semderrota=1" in caminho, "o roteiro pontua deve ligar o modo sem derrota (semderrota=1)")


func test_cada_roteiro_tem_expect_e_state_lost_so_na_queda() -> void:
	for nome in ROTEIROS:
		assert_gt(_expects(nome).size(), 0, "cada roteiro deve ter ao menos um passo expect")
		var espera_lost: bool = false
		for passo in _expects(nome):
			var estado: Variant = passo["expect"].get("state", null)
			if typeof(estado) == TYPE_STRING and estado == "lost":
				espera_lost = true
		if nome == "retrato-queda-720x1280":
			assert_true(espera_lost, "o roteiro de queda deve esperar state lost")
		else:
			assert_false(espera_lost, "so o roteiro de queda espera state lost (o gecko pode ja estar no menu)")


func test_roteiros_longos_nao_dependem_do_gecko_sobreviver() -> void:
	for nome in ROTEIROS_LONGOS:
		var passos := _passos(nome)
		var rajadas: int = 0
		for i in passos.size():
			var passo: Dictionary = passos[i]
			if passo.has("expect"):
				assert_false(passo["expect"].has("score"), "nenhum expect dos roteiros longos le score")
				assert_false(passo["expect"].has("player.alive"), "nenhum expect dos roteiros longos le player.alive")
			if str(passo.get("name", "")).ends_with("-pulo2"):
				rajadas += 1
				assert_eq(passo.get("moving", null), false, "a rajada pulo2 deve declarar moving false")
			if passo.get("down", "") == "ArrowLeft":
				var seguinte: Dictionary = passos[i + 1]
				assert_eq(seguinte.get("expect", {}), {"state": {"ne": "playing"}}, "o expect apos a seta deve ser state ne playing")
				assert_gte(int(seguinte.get("timeout_ms", 0)), TIMEOUT_MIN_APOS_QUEDA_MS, "o expect apos a seta deve ter timeout_ms >= 3000")
		assert_eq(rajadas, 2, "cada roteiro longo deve ter 2 rajadas pulo2 (partida 1 e 2)")


func test_roteiros_longos_esperam_state_playing_antes_de_cada_rajada_de_pulo() -> void:
	for nome in ROTEIROS_LONGOS:
		var passos := _passos(nome)
		var protegidos: int = 0
		for i in passos.size():
			if passos[i].get("down", "") != "Space":
				continue
			# o `down Space` abre uma rajada pulo1/pulo2 quando o 1o `shots` depois dele tem esse nome
			var j: int = i + 1
			while j < passos.size() and not passos[j].has("shots"):
				j += 1
			if j >= passos.size():
				continue
			var rajada: String = str(passos[j].get("name", ""))
			if not (rajada.ends_with("-pulo1") or rajada.ends_with("-pulo2")):
				continue
			assert_gt(i, 0, "%s: o down Space de %s nao pode ser o 1o passo" % [nome, rajada])
			var anterior: Dictionary = passos[i - 1]
			assert_eq(anterior.get("expect", {}), {"state": "playing"}, "%s: o down Space de %s deve ser precedido por expect state playing" % [nome, rajada])
			assert_gte(int(anterior.get("timeout_ms", 0)), TIMEOUT_MIN_APOS_QUEDA_MS, "%s: o expect antes de %s deve ter timeout_ms >= 3000" % [nome, rajada])
			protegidos += 1
		assert_eq(protegidos, 4, "%s: 4 rajadas de pulo (2 por partida) devem ter o expect state playing antes" % nome)


func test_expect_apos_queda_ou_animacao_tem_timeout_de_ao_menos_3s() -> void:
	for nome in ROTEIROS:
		for passo in _expects(nome):
			assert_true(passo.has("timeout_ms"), "todo expect deve declarar timeout_ms")
			assert_gte(int(passo.get("timeout_ms", 0)), TIMEOUT_MIN_APOS_QUEDA_MS, "todo expect deve ter timeout_ms >= 3000")


func test_expect_usa_so_chaves_e_operadores_do_contrato() -> void:
	for nome in ROTEIROS + ROTEIROS_FORA_DAS_LISTAS:
		for passo in _expects(nome):
			var exigencia: Dictionary = passo["expect"]
			assert_gt(exigencia.size(), 0, "expect nao pode ser vazio")
			assert_eq(_chaves_nao_publicadas(exigencia).size(), 0, "a chave do expect deve ser uma das publicadas pela ponte: %s" % str(_chaves_nao_publicadas(exigencia)))
			for chave in exigencia.keys():
				var valor: Variant = exigencia[chave]
				if typeof(valor) == TYPE_DICTIONARY:
					assert_eq(valor.size(), 1, "o objeto de comparacao deve ter exatamente um operador")
					for operador in valor.keys():
						assert_true(OPERADORES.has(str(operador)), "o operador deve ser eq/ne/gt/gte/lt/lte")


# Um `down Space`, um `click` ou um `tap` (toque no Play) inicia a partida quando, depois dele, so `wait`/`up` precedem um `expect` com state eq "playing".
func _inicia_partida(passos: Array, i: int) -> bool:
	if passos[i].get("down", "") != "Space" and not passos[i].has("click") and not passos[i].has("tap"):
		return false
	var j: int = i + 1
	while j < passos.size() and (passos[j].has("wait") or passos[j].has("up")):
		j += 1
	if j >= passos.size() or not passos[j].has("expect"):
		return false
	return passos[j]["expect"].get("state", null) == "playing"


# State do 1o `expect` depois do passo `i` (pulando so `wait`/`up`); null quando nao ha expect direto — serve para
# conferir que uma acao bloqueada (clique no Play desabilitado, `jump` no menu com o dia gasto) mantem o estado.
func _estado_do_proximo_expect(passos: Array, i: int) -> Variant:
	var j: int = i + 1
	while j < passos.size() and (passos[j].has("wait") or passos[j].has("up")):
		j += 1
	if j >= passos.size() or not passos[j].has("expect"):
		return null
	return passos[j]["expect"].get("state", null)


func _estouros_de_orcamento(nome: String) -> Array[String]:
	return _estouros_do_spec(nome, _carregar(nome))


func _estouros_do_spec(nome: String, spec: Dictionary) -> Array[String]:
	var freeze: int = FREEZE_SHOTS_PADRAO
	var freeze_spec: Variant = spec.get("freeze_shots", null)
	if (typeof(freeze_spec) == TYPE_FLOAT or typeof(freeze_spec) == TYPE_INT) and freeze_spec == floorf(float(freeze_spec)) and freeze_spec > 1:
		freeze = int(freeze_spec)
	var passos: Array = spec.get("steps", [])
	var acumulado: int = 0
	var estouros: Array[String] = []
	for i in passos.size():
		var passo: Dictionary = passos[i]
		if _inicia_partida(passos, i):
			acumulado = 0
		if passo.has("wait"):
			acumulado += int(passo["wait"])
		if passo.has("shots"):
			var shots: int = int(passo["shots"])
			acumulado += maxi(shots - 1, 0) * int(passo.get("every", 200))
			if passo.get("moving", false) == true and shots >= freeze and acumulado > ORCAMENTO_RAJADA_MOVING_MS:
				estouros.append("%s/%s: %d ms" % [nome, str(passo.get("name", "")), acumulado])
	return estouros


func test_rajada_moving_true_termina_dentro_do_orcamento_desde_o_play() -> void:
	for nome in ROTEIROS:
		var estouros := _estouros_de_orcamento(nome)
		assert_eq(estouros.size(), 0, "rajada moving true fora do orcamento de %d ms desde o Play (roteiro/rajada: %s)" % [ORCAMENTO_RAJADA_MOVING_MS, ", ".join(estouros)])


func test_falha_do_orcamento_cita_roteiro_e_nome_da_rajada() -> void:
	var spec: Dictionary = {
		"steps": [
			{"down": "Space"},
			{"wait": 150},
			{"up": "Space"},
			{"expect": {"state": "playing"}},
			{"shots": 4, "every": 600, "name": "rajada-longa", "moving": true},
		]
	}
	var estouros := _estouros_do_spec("roteiro-x", spec)
	assert_eq(estouros.size(), 1, "a rajada de 1950 ms deve estourar o orcamento")
	assert_true(estouros[0].begins_with("roteiro-x/rajada-longa:"), "a falha deve citar roteiro e nome da rajada")


func _spec_sintetico(rajada: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var spec: Dictionary = extra.duplicate()
	spec["steps"] = [
		{"down": "Space"},
		{"wait": 150},
		{"up": "Space"},
		{"expect": {"state": "playing"}},
		rajada,
	]
	return spec


func test_rajada_moving_com_menos_shots_que_freeze_nao_entra_no_orcamento() -> void:
	var curta := _spec_sintetico({"shots": 3, "every": 800, "name": "curta", "moving": true})
	assert_eq(_estouros_do_spec("s", curta).size(), 0, "rajada moving com 3 prints (< freeze 4) fica fora do orcamento mesmo acima de 1500 ms")
	var no_limite := _spec_sintetico({"shots": 4, "every": 500, "name": "limite", "moving": true})
	assert_eq(_estouros_do_spec("s", no_limite).size(), 1, "rajada moving com 4 prints (== freeze) entra no orcamento e estoura")


func test_freeze_shots_do_spec_com_fallback_4_e_moving_false_ignorada() -> void:
	var com_chave := _spec_sintetico({"shots": 2, "every": 1600, "name": "dois", "moving": true}, {"freeze_shots": 2})
	assert_eq(_estouros_do_spec("s", com_chave).size(), 1, "com freeze_shots 2 a rajada de 2 prints entra no orcamento")
	var sem_3 := _spec_sintetico({"shots": 3, "every": 800, "name": "tres", "moving": true})
	assert_eq(_estouros_do_spec("s", sem_3).size(), 0, "sem a chave o fallback e 4: 3 prints fica fora")
	var sem_4 := _spec_sintetico({"shots": 4, "every": 500, "name": "quatro", "moving": true})
	assert_eq(_estouros_do_spec("s", sem_4).size(), 1, "sem a chave o fallback e 4: 4 prints entra")
	var invalido_3 := _spec_sintetico({"shots": 3, "every": 800, "name": "tres", "moving": true}, {"freeze_shots": 1})
	assert_eq(_estouros_do_spec("s", invalido_3).size(), 0, "freeze_shots 1 nao e valido (so inteiro > 1): fallback 4, 3 prints fica fora")
	var invalido_4 := _spec_sintetico({"shots": 4, "every": 500, "name": "quatro", "moving": true}, {"freeze_shots": 1})
	assert_eq(_estouros_do_spec("s", invalido_4).size(), 1, "freeze_shots 1 nao e valido: fallback 4, 4 prints entra")
	var fracionario := _spec_sintetico({"shots": 3, "every": 800, "name": "tres", "moving": true}, {"freeze_shots": 2.5})
	assert_eq(_estouros_do_spec("s", fracionario).size(), 0, "freeze_shots 2.5 nao e inteiro: fallback 4, 3 prints fica fora")
	var texto := _spec_sintetico({"shots": 3, "every": 800, "name": "tres", "moving": true}, {"freeze_shots": "2"})
	assert_eq(_estouros_do_spec("s", texto).size(), 0, "freeze_shots \"2\" (texto) nao e numero: fallback 4, 3 prints fica fora")
	var parada := _spec_sintetico({"shots": 8, "every": 400, "name": "queda", "moving": false})
	assert_eq(_estouros_do_spec("s", parada).size(), 0, "rajada moving false e ignorada em qualquer tamanho")


func test_orcamento_reinicia_por_partida() -> void:
	var longo: Array[String] = _estouros_de_orcamento("gecko")
	assert_eq(longo.size(), 0, "o roteiro real gecko deve caber no orcamento (partida 2 medida desde o seu Play)")
	var spec := _carregar("gecko")
	var passos: Array = spec["steps"]
	var inicios: int = 0
	for i in passos.size():
		if _inicia_partida(passos, i):
			inicios += 1
	assert_gte(inicios, 2, "o gecko tem ao menos 2 partidas, cada uma com o seu proprio Play")


func _indice_expect(nome: String, chave: String, operador: String) -> int:
	var passos := _passos(nome)
	for i in passos.size():
		if not passos[i].has("expect"):
			continue
		var valor: Variant = passos[i]["expect"].get(chave, null)
		if typeof(valor) == TYPE_DICTIONARY and valor.has(operador):
			return i
	return -1


func test_roteiro_estagio_prova_a_subida_com_seed_progresso_e_termina_vivo() -> void:
	_checar_roteiro_com_seed("estagio")
	var caminho: String = str(_carregar("estagio").get("path", ""))
	assert_true("seed=464" in caminho, "o roteiro estagio usa a seed da propria feature")
	assert_true("semderrota=1" in caminho, "o roteiro estagio liga semderrota")
	assert_true("progresso=" in caminho, "o roteiro estagio passa progresso=")
	assert_true("tutorial=visto" in caminho, "o roteiro estagio pula o tutorial")
	var i_eq0: int = _indice_expect("estagio", "dificuldade.estagio", "eq")
	var i_gte1: int = _indice_expect("estagio", "dificuldade.estagio", "gte")
	assert_gte(i_eq0, 0, "deve haver expect dificuldade.estagio eq 6")
	assert_gt(i_gte1, i_eq0, "expect estagio gte 7 vem depois do eq 6")
	var passos := _passos("estagio")
	# Indices da curva c-escada-suave-1: 6 = ultimo estagio do bioma 0, 7 = 1o do bioma 1
	assert_eq(passos[i_eq0]["expect"]["dificuldade.estagio"]["eq"], 6.0, "o eq e contra o ultimo estagio do bioma 0")
	assert_eq(passos[i_gte1]["expect"]["dificuldade.estagio"]["gte"], 7.0, "o gte e contra o 1o estagio do bioma 1")
	assert_gte(int(passos[i_gte1].get("timeout_ms", 0)), 8000, "o gte 7 espera ao menos 8 s")
	var ultimo: Dictionary = passos[passos.size() - 1]
	assert_eq(ultimo.get("expect", {}), {"state": "playing"}, "o roteiro estagio termina com expect state playing")


func test_semderrota_so_na_lista_explicita_e_pontua_termina_vivo() -> void:
	var nome_pontua: String = "retrato-pontua-1080x2772"
	var passos := _passos(nome_pontua)
	var tem_score_gte_1: bool = false
	for passo in _expects(nome_pontua):
		var exigencia: Dictionary = passo["expect"]
		var score: Variant = exigencia.get("score", null)
		if typeof(score) == TYPE_DICTIONARY and score.has("gte") and float(score["gte"]) == 1.0:
			tem_score_gte_1 = true
	assert_eq(tem_score_gte_1, true, "o roteiro pontua deve ter expect score gte 1")
	var ultimo: Dictionary = passos[passos.size() - 1]
	assert_eq(ultimo.get("expect", {}), {"state": "playing"}, "o roteiro pontua deve terminar com expect state playing (gecko vivo)")
	for nome in ROTEIROS:
		var caminho: String = str(_carregar(nome).get("path", ""))
		assert_eq("semderrota" in caminho, ROTEIROS_SEMDERROTA.has(nome), "semderrota so nos roteiros da lista explicita (pontua, estagio e longos)")


func test_estagio_alto_prova_ultimo_estagio_com_progresso_1_e_semderrota() -> void:
	var nome: String = "estagio-alto"
	_checar_roteiro_com_seed(nome)
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_true("progresso=1.0" in caminho, "o roteiro estagio-alto passa progresso=1.0 (estagio mais alto)")
	assert_true("semderrota=1" in caminho, "o roteiro estagio-alto liga semderrota")
	assert_true(ROTEIROS.has(nome), "o roteiro estagio-alto deve estar em ROTEIROS")
	assert_true(ROTEIROS_SEMDERROTA.has(nome), "o roteiro estagio-alto deve estar em ROTEIROS_SEMDERROTA")
	var i_gte3: int = _indice_expect(nome, "dificuldade.estagio", "gte")
	assert_gte(i_gte3, 0, "deve haver expect dificuldade.estagio gte")
	var passos := _passos(nome)
	# Na curva c-escada-suave-1 o teto (bioma 3) e o indice 9
	assert_eq(passos[i_gte3]["expect"]["dificuldade.estagio"]["gte"], 9.0, "o gte e contra o estagio do teto (bioma 3)")
	assert_gte(int(passos[i_gte3].get("timeout_ms", 0)), TIMEOUT_MIN_APOS_QUEDA_MS, "o expect do teto deve ter timeout_ms >= 3000")
	var i_antes: int = _indice_shots(nome, "antes-troca")
	var i_depois: int = _indice_shots(nome, "depois-troca")
	assert_gte(i_antes, 0, "o roteiro estagio-alto tira o print antes-troca")
	assert_gt(i_depois, i_antes, "o print depois-troca vem depois do antes-troca")
	# O formato do smoke nao tem OU: a partida pode acabar por queda nos 3,3 s, entao nenhum expect de state depois do antes-troca
	if i_antes >= 0:
		for i in range(i_antes + 1, passos.size()):
			var exigencia: Dictionary = passos[i].get("expect", {})
			assert_false(exigencia.has("state"), "passo %d: sem expect state depois do antes-troca (aceita playing ou queda)" % i)
	var espera_ms: int = 0
	for i in range(maxi(i_antes + 1, 0), maxi(i_depois, 0)):
		if passos[i].has("wait"):
			espera_ms += int(passos[i]["wait"])
	assert_gt(espera_ms, TROCA_COR_MS, "entre antes-troca e depois-troca ha mais de 3 s (um periodo de cor da cicladora)")


func test_power_up_parseia_usa_powerup_teste_e_so_chaves_publicadas() -> void:
	var nome: String = "power-up"
	_checar_roteiro_com_seed(nome)
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_true("powerup=teste" in caminho, "o roteiro power-up passa powerup=teste")
	assert_true("semderrota=1" in caminho, "o roteiro power-up liga semderrota")
	assert_true("tutorial=visto" in caminho, "o roteiro power-up pula o tutorial")
	assert_true(CHAVES_PUBLICADAS.has("powerup.ativo"), "powerup.ativo e chave publicada")
	assert_true(CHAVES_PUBLICADAS.has("powerup.restante"), "powerup.restante e chave publicada")
	assert_true(CHAVES_PUBLICADAS.has("powerup.carga"), "powerup.carga e chave publicada")
	var chaves_powerup: int = 0
	for passo in _expects(nome):
		for chave in passo["expect"].keys():
			assert_true(CHAVES_PUBLICADAS.has(str(chave)), "chave do expect publicada pela ponte: %s" % str(chave))
			if str(chave).begins_with("powerup."):
				chaves_powerup += 1
	assert_gt(chaves_powerup, 0, "o roteiro power-up confere a ponte do powerup")


func _indice_shots(nome: String, rotulo: String) -> int:
	var passos := _passos(nome)
	for i in passos.size():
		if str(passos[i].get("name", "")) == rotulo:
			return i
	return -1


# Valor de `powerup=` do path (ate o proximo `&`); vazio quando o path nao traz o parametro.
func _nome_powerup(caminho: String) -> String:
	var idx: int = caminho.find("powerup=")
	if idx < 0:
		return ""
	var resto: String = caminho.substr(idx + "powerup=".length())
	var fim: int = resto.find("&")
	if fim < 0:
		return resto
	return resto.substr(0, fim)


# Valor inteiro de `<chave>=` do path (ate o proximo `&`); -1 quando ausente, vazia ou nao inteira.
func _valor_query_int(caminho: String, chave: String) -> int:
	var busca: String = chave + "="
	var idx: int = caminho.find(busca)
	if idx < 0:
		return -1
	var resto: String = caminho.substr(idx + busca.length())
	var fim: int = resto.find("&")
	if fim >= 0:
		resto = resto.substr(0, fim)
	if not resto.is_valid_int():
		return -1
	return resto.to_int()


func test_camaleao_e_desacelera_parseiam_com_seed_e_powerup_real() -> void:
	for nome in ["camaleao", "desacelera"]:
		_checar_roteiro_com_seed(nome)
		var caminho: String = str(_carregar(nome).get("path", ""))
		assert_true(POWERUPS_REAIS.has(_nome_powerup(caminho)), "?powerup= deve ser um power-up real (camaleao ou desacelera)")
		assert_eq(_nome_powerup(caminho), nome, "?powerup= deve ser o proprio nome do roteiro")


func test_roteiro_powerup_real_ativa_com_o_nome_e_expira_dentro_da_duracao() -> void:
	for nome in ["camaleao", "desacelera"]:
		var passos := _passos(nome)
		var i_ativo: int = -1
		var i_expira: int = -1
		for i in passos.size():
			if not passos[i].has("expect"):
				continue
			var exigencia: Dictionary = passos[i]["expect"]
			if i_ativo < 0 and exigencia.get("powerup.ativo", null) == nome:
				i_ativo = i
			elif i_ativo >= 0 and i_expira < 0 and exigencia.get("powerup.ativo", null) == "":
				i_expira = i
		assert_gte(i_ativo, 0, "%s: deve haver expect powerup.ativo igual ao nome do power-up" % nome)
		assert_gt(i_expira, i_ativo, "%s: deve haver expect powerup.ativo vazio depois da ativacao" % nome)
		if i_ativo >= 0:
			var restante: Variant = passos[i_ativo]["expect"].get("powerup.restante", null)
			assert_true(typeof(restante) == TYPE_DICTIONARY and restante.has("gt"), "%s: a ativacao confere powerup.restante gt 0" % nome)
		if i_expira >= 0:
			assert_gte(int(passos[i_expira].get("timeout_ms", 0)), DURACAO_POWERUP_MS, "%s: a expiracao deve ter timeout_ms >= a duracao de 5 s" % nome)


# Centros (seta direita e OK) do seletor de modos em 360x640 (viewport 360x640 = escala 1), lidos dos rects da ModosScreen.
func _centros_do_seletor() -> Dictionary:
	var tela := ModosScreen.new()
	tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	var centros: Dictionary = {"seta": tela.rect_seta_dir().get_center(), "ok": tela.rect_ok().get_center()}
	tela.free()
	return centros


# O clique do roteiro (px do viewport 360x640) cai a no maximo 1 px do centro dado.
func _click_no_centro(clique: Variant, centro: Vector2) -> bool:
	if not _coordenadas_ok(clique, 2):
		return false
	return Vector2(float(clique[0]), float(clique[1])).distance_to(centro) <= 1.0


const ROTEIROS_COM_SELETOR: Array[String] = [
	"modos", "modo-diario", "modo-puro", "modo-tempo", "modo-zen", "pausa-diario", "fundo-nevoa", "gecko-troca-de-cor"
]


# C1171: os cliques de seta e OK dos 8 roteiros que abrem o seletor batem com os rects atuais da ModosScreen (lidos do
# no, nunca copiados); a coordenada da tela antiga ([328,240] e [180,518]) nao sobra em nenhum deles.
func test_c1171_cliques_do_seletor_dos_8_roteiros_batem_com_os_rects_da_modos_screen() -> void:
	var centros: Dictionary = _centros_do_seletor()
	assert_eq(ROTEIROS_COM_SELETOR.size(), 8, "C1171: 8 roteiros abrem o seletor")
	for nome in ROTEIROS_COM_SELETOR:
		assert_eq(_carregar(nome).get("viewport", []), [360.0, 640.0], "C1171: %s joga em 360x640 (escala 1)" % nome)
		var setas: int = 0
		var oks: int = 0
		for passo in _passos(nome):
			if not passo.has("click"):
				continue
			var clique: Array = passo["click"]
			assert_ne(clique, [328.0, 240.0], "C1171: %s sem a seta da tela antiga" % nome)
			assert_ne(clique, [180.0, 518.0], "C1171: %s sem o OK da tela antiga" % nome)
			if _click_no_centro(clique, centros["seta"]):
				setas += 1
			elif _click_no_centro(clique, centros["ok"]):
				oks += 1
		assert_gt(setas, 0, "C1171: %s clica no centro da seta direita %s" % [nome, centros["seta"]])
		assert_gt(oks, 0, "C1171: %s clica no centro do OK %s" % [nome, centros["ok"]])


func _valores_expect(nome: String, chave: String) -> Array:
	var out: Array = []
	for passo in _expects(nome):
		if passo["expect"].has(chave):
			out.append(passo["expect"][chave])
	return out


func test_roteiros_dos_modos_parseiam_com_seed_tutorial_e_so_chaves_publicadas() -> void:
	for nome in ROTEIROS_MODOS:
		_checar_roteiro_com_seed(nome)
		var caminho: String = str(_carregar(nome).get("path", ""))
		assert_true("tutorial=visto" in caminho, "%s: o roteiro pula o tutorial" % nome)
		assert_gt(_expects(nome).size(), 0, "%s: deve ter ao menos um passo expect" % nome)
		for passo in _expects(nome):
			assert_gte(int(passo.get("timeout_ms", 0)), TIMEOUT_MIN_APOS_QUEDA_MS, "%s: todo expect deve ter timeout_ms >= 3000" % nome)
			for chave in passo["expect"].keys():
				assert_true(CHAVES_PUBLICADAS.has(str(chave)), "%s: chave do expect publicada pela ponte: %s" % [nome, str(chave)])
				var valor: Variant = passo["expect"][chave]
				if typeof(valor) == TYPE_DICTIONARY:
					assert_eq(valor.size(), 1, "%s: o objeto de comparacao tem um operador" % nome)
					for operador in valor.keys():
						assert_true(OPERADORES.has(str(operador)), "%s: operador eq/ne/gt/gte/lt/lte" % nome)


func test_modos_smoke_cicla_classico_puro_tempo_zen_teste_e_volta() -> void:
	var caminho: String = str(_carregar("modos").get("path", ""))
	assert_true("modos=teste" in caminho, "o roteiro dos modos liga a lista com teste")
	var ids: Array = []
	for passo in _expects("modos"):
		var exigencia: Dictionary = passo["expect"]
		if exigencia.get("state", "") == "menu" and exigencia.has("modo") and (ids.is_empty() or ids[ids.size() - 1] != exigencia["modo"]):
			ids.append(exigencia["modo"])
	var esperados: Array = []
	for modo in GameModes.lista(true):
		esperados.append(String(modo.id))
	esperados.append(esperados[0])
	assert_eq(ids, esperados, "C716: o roteiro percorre a lista de debug (classico -> puro -> tempo -> zen -> diario -> teste) e volta ao primeiro")
	assert_eq(ids, ["classico", "puro", "tempo", "zen", "diario", "teste", "classico"], "C716: ordem literal do roteiro de modos")
	# o registro cicla igual nas duas direcoes (seta direita e esquerda) com a lista de debug
	var lista: Array[GameMode] = GameModes.lista(true)
	var modo: GameMode = lista[0]
	var vistos: Array = []
	for i in lista.size() + 1:
		vistos.append(String(modo.id))
		modo = GameModes.proximo(modo, lista)
	assert_eq(vistos, ["classico", "puro", "tempo", "zen", "diario", "teste", "classico"], "seta direita: classico -> puro -> tempo -> zen -> diario -> teste -> classico")
	var voltando: Array = []
	modo = lista[0]
	for i in lista.size() + 1:
		voltando.append(String(modo.id))
		modo = GameModes.anterior(modo, lista)
	assert_eq(voltando, ["classico", "teste", "diario", "zen", "tempo", "puro", "classico"], "seta esquerda: classico -> teste -> diario -> zen -> tempo -> puro -> classico")


func test_roteiro_puro_joga_com_modo_puro_e_powerup_vazio() -> void:
	var nome: String = "modo-puro"
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_true("progresso=" in caminho, "o roteiro puro adianta o progresso (raridade de power-up alta)")
	assert_true("semderrota=1" in caminho, "o roteiro puro liga semderrota")
	assert_true(_valores_expect(nome, "modo").has("puro"), "o roteiro confere modo puro")
	var vazios: int = 0
	for valor in _valores_expect(nome, "powerup.ativo"):
		assert_eq(valor, "", "no Puro powerup.ativo so e esperado vazio")
		vazios += 1
	assert_gt(vazios, 0, "o roteiro puro confere powerup.ativo vazio")


func test_roteiro_zen_joga_sem_derrota_cai_e_sai_pela_pausa_ao_menu() -> void:
	var nome: String = "modo-zen"
	assert_true(ROTEIROS_MODOS.has(nome), "C740: o roteiro zen esta em ROTEIROS_MODOS")
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_true("progresso=" in caminho, "o roteiro zen adianta o progresso")
	assert_true(_valores_expect(nome, "modo").has("zen"), "o roteiro confere modo zen")
	var vazios: int = 0
	for valor in _valores_expect(nome, "powerup.ativo"):
		assert_eq(valor, "", "no Zen powerup.ativo so e esperado vazio")
		vazios += 1
	assert_gt(vazios, 0, "o roteiro zen confere powerup.ativo vazio")
	var passos := _passos(nome)
	var i_queda: int = -1
	for i in passos.size():
		if passos[i].get("down", "") == "ArrowLeft" or passos[i].get("down", "") == "ArrowRight":
			i_queda = i
			break
	assert_gte(i_queda, 0, "a queda proposital usa down de seta (sem gesto)")
	assert_true(passos[i_queda + 2].has("up"), "a seta e solta depois do wait")
	var i_pos_queda: int = -1
	for i in range(i_queda + 3, passos.size()):
		if passos[i].has("expect"):
			i_pos_queda = i
			break
	assert_gte(i_pos_queda, 0, "ha expect depois da queda")
	assert_eq(passos[i_pos_queda]["expect"].get("state", null), "playing", "depois da queda o Zen segue playing")
	var i_escape: int = -1
	for i in range(i_pos_queda, passos.size()):
		if passos[i].get("down", "") == "Escape":
			i_escape = i
			break
	assert_gte(i_escape, 0, "a pausa abre pela tecla da acao pause")
	var ultimo: Dictionary = passos[passos.size() - 1]
	var ultimo_expect: Dictionary = {}
	for i in range(passos.size() - 1, i_escape, -1):
		if passos[i].has("expect"):
			ultimo_expect = passos[i]["expect"]
			break
	assert_eq(ultimo_expect.get("state", null), "menu", "depois de Sair a ponte volta a state menu")
	assert_eq(ultimo_expect.get("modo", null), "zen", "e o modo segue zen")
	assert_true(ultimo.has("shots"), "o roteiro termina com o print do menu")


func test_roteiro_tempo_usa_tempo_curto_e_termina_em_lost_com_gecko_vivo() -> void:
	var nome: String = "modo-tempo"
	var caminho: String = str(_carregar(nome).get("path", ""))
	var idx: int = caminho.find("tempo=")
	assert_gte(idx, 0, "o roteiro tempo passa ?tempo=<s>")
	var resto: String = caminho.substr(idx + "tempo=".length())
	var fim: int = resto.find("&")
	var segundos: String = resto if fim < 0 else resto.substr(0, fim)
	assert_true(segundos.is_valid_float() and segundos.to_float() > 0.0 and segundos.to_float() <= 10.0, "o ?tempo= e um relogio curto (1 a 10 s)")
	assert_true("semderrota=1" in caminho, "sem derrota por queda: so o relogio encerra a partida")
	assert_true(_valores_expect(nome, "modo").has("tempo"), "o roteiro confere modo tempo")
	var i_playing: int = -1
	var i_lost: int = -1
	var passos := _passos(nome)
	for i in passos.size():
		if not passos[i].has("expect"):
			continue
		var exigencia: Dictionary = passos[i]["expect"]
		if i_playing < 0 and exigencia.get("state", "") == "playing" and exigencia.has("relogio.restante"):
			i_playing = i
		elif i_playing >= 0 and i_lost < 0 and exigencia.get("state", "") == "lost":
			i_lost = i
	assert_gte(i_playing, 0, "deve haver expect playing com relogio.restante")
	assert_gt(i_lost, i_playing, "o expect lost vem depois do playing")
	if i_lost >= 0:
		assert_false(passos[i_lost]["expect"].has("player.alive"), "a ponte publica alive=false em todo lost: o roteiro nao le player.alive no lost")
		assert_true(_valores_expect(nome, "relogio.restante").size() >= 2, "o fim por relogio e provado por relogio.restante (gt 0 no playing, eq 0 depois)")
		assert_gte(int(passos[i_lost].get("timeout_ms", 0)), int(segundos.to_float() * 1000.0), "o timeout do lost cobre o relogio curto")


func test_roteiro_diario_valida_passos_e_seletor_com_6_entradas() -> void:
	var nome: String = "modo-diario"
	assert_true(ROTEIROS_MODOS.has(nome), "C793: o roteiro do Diario esta registrado em ROTEIROS_MODOS")
	var spec := _carregar(nome)
	assert_gt(spec.size(), 0, "o roteiro do Diario existe e parseia como objeto JSON")
	var caminho: String = str(spec.get("path", ""))
	assert_true("modos=teste" in caminho, "o roteiro do Diario liga a lista de debug (modos=teste)")
	assert_true("progresso=1.0" in caminho, "o roteiro joga com progresso 1.0 (raridade maxima) para provar que nenhum power-up nasce")
	var dia: int = _valor_query_int(caminho, "dia")
	assert_true(dia >= 0 and dia <= SeedSource.MAX_SEED, "o ?dia= e um inteiro na faixa 0..MAX_SEED (ModoDiaInicial)")
	# C793: o seletor de debug tem 6 entradas e o Diario e o 5o (depois do Zen, antes do teste): as setas do roteiro
	# batem com a posicao no registro — e o ciclo do modos.smoke.json percorre essas mesmas 6 entradas.
	var lista_debug: Array[GameMode] = GameModes.lista(true)
	assert_eq(lista_debug.size(), 6, "C793: a lista de debug tem 6 entradas (classico, puro, tempo, zen, diario, teste)")
	var indice_diario: int = -1
	for i in lista_debug.size():
		if String(lista_debug[i].id) == "diario":
			indice_diario = i
	assert_eq(indice_diario, 4, "o Diario e o 5o modo da lista de debug")
	var passos := _passos(nome)
	var centros: Dictionary = _centros_do_seletor()
	var setas: int = 0
	var fechou_seletor: bool = false
	for passo in passos:
		if fechou_seletor:
			break
		if not passo.has("click"):
			continue
		if _click_no_centro(passo["click"], centros["seta"]):
			setas += 1
		elif _click_no_centro(passo["click"], centros["ok"]):
			fechou_seletor = true
	assert_true(fechou_seletor, "a selecao fecha com o OK do seletor")
	assert_eq(setas, indice_diario, "as setas ate o Diario batem com a sua posicao no seletor (4 a partir do classico)")
	# modos.smoke.json percorre as 6 entradas: 6 confirmacoes (OK) e a ponte passa por cada id da lista de debug
	var oks: int = 0
	for passo in _passos("modos"):
		if passo.has("click") and _click_no_centro(passo["click"], centros["ok"]):
			oks += 1
	assert_eq(oks, 6, "C793: modos.smoke.json confirma o seletor 6 vezes (uma por entrada da lista de debug)")
	var ids_modos: Array = _valores_expect("modos", "modo")
	for modo_debug in lista_debug:
		assert_true(ids_modos.has(String(modo_debug.id)), "C793: modos.smoke.json confere o modo %s pela ponte" % modo_debug.id)
	# a partida do dia: ponte modo diario, powerup.ativo vazio, playing -> lost -> menu com o dia gasto
	assert_true(_valores_expect(nome, "modo").has("diario"), "o roteiro confere o modo diario pela ponte")
	var vazios: int = 0
	for valor in _valores_expect(nome, "powerup.ativo"):
		assert_eq(valor, "", "no Diario powerup.ativo so e esperado vazio (nenhum icone nasce)")
		vazios += 1
	assert_gt(vazios, 0, "o roteiro confere powerup.ativo vazio com progresso 1.0")
	var i_playing: int = -1
	var i_lost: int = -1
	var i_menu_depois: int = -1
	for i in passos.size():
		if not passos[i].has("expect"):
			continue
		var exigencia: Dictionary = passos[i]["expect"]
		if i_playing < 0 and exigencia.get("state", null) == "playing":
			i_playing = i
		elif i_playing >= 0 and i_lost < 0 and exigencia.get("state", null) == "lost":
			i_lost = i
		elif i_lost >= 0 and i_menu_depois < 0 and exigencia.get("state", null) == "menu":
			i_menu_depois = i
	assert_gte(i_playing, 0, "o roteiro prova o Play (state playing)")
	assert_gt(i_lost, i_playing, "a queda encerra a partida (lost depois do playing)")
	assert_gt(i_menu_depois, i_lost, "a derrota volta ao menu com o dia jogado")
	var inicio_menu: int = maxi(i_menu_depois, 0)
	# menu bloqueado: clicar no Play desabilitado mantem state menu
	var cliques_no_play: int = 0
	for i in range(inicio_menu, passos.size()):
		if not (passos[i].has("click") and passos[i]["click"] == [180.0, 296.0]):
			continue
		cliques_no_play += 1
		assert_eq(_estado_do_proximo_expect(passos, i), "menu", "clicar no Play desabilitado mantem state menu")
	assert_gte(cliques_no_play, 1, "o roteiro clica no botao Play desabilitado (centro logico (180,296) do Play da Stage)")
	# o jump no menu bloqueado: um antes do reload e outro depois, ambos mantem state menu
	var i_primeiro_jump: int = -1
	var i_ultimo_jump: int = -1
	var i_reload: int = -1
	for i in range(inicio_menu, passos.size()):
		if passos[i].has("reload") and passos[i]["reload"] == true:
			i_reload = i
		if not (passos[i].has("down") and passos[i]["down"] == "Space"):
			continue
		if i_primeiro_jump < 0:
			i_primeiro_jump = i
		i_ultimo_jump = i
		assert_eq(_estado_do_proximo_expect(passos, i), "menu", "o jump no menu com o dia jogado mantem state menu")
	assert_lt(i_primeiro_jump, i_ultimo_jump, "o roteiro da jump no menu bloqueado ao menos 2 vezes")
	assert_gte(i_reload, i_primeiro_jump, "o reload vem depois do 1o jump bloqueado")
	assert_lt(i_reload, i_ultimo_jump, "o ultimo jump bloqueado acontece depois do reload (dia jogado lido do disco)")
	# passos validos (contrato do game-smoke): cada passo declara exatamente uma acao do runner
	assert_eq(_erros_do_roteiro(nome), [], "todo passo do Diario e valido no contrato do runner")


func test_nome_de_powerup_invalido_reprova() -> void:
	assert_false(POWERUPS_REAIS.has(_nome_powerup("index.html?seed=1&semderrota=1&powerup=fantasma")), "powerup fora da lista de power-ups reais reprova")
	assert_eq(_nome_powerup("index.html?seed=1&semderrota=1"), "", "path sem powerup= nao traz nome")
	assert_true(POWERUPS_REAIS.has(_nome_powerup("index.html?seed=1&powerup=camaleao&semderrota=1")), "powerup= no meio da query e lido ate o &")


# Chaves de um `expect` que a ponte nao publica, pelo validador de producao (GameState.chave_publicada); o mesmo
# helper valida os roteiros reais (test_expect_usa_so_chaves_e_operadores_do_contrato) e o roteiro fake do C804.
func _chaves_nao_publicadas(exigencia: Dictionary) -> Array[String]:
	var ruins: Array[String] = []
	for chave in exigencia.keys():
		if not GameState.chave_publicada(str(chave)):
			ruins.append(str(chave))
	return ruins


func test_C804_chaves_publicadas_incluem_alvo_e_chave_inexistente_reprova() -> void:
	assert_true(GameState.chave_publicada("alvo.alinhado"), "C804: alvo.alinhado e chave publicada")
	assert_true(GameState.chave_publicada("alvo.dx"), "C804: alvo.dx e chave publicada")
	# a ponte de verdade publica cada chave alvo.* declarada (o teste cai se o montador deixar uma de fora)
	var publicado: Dictionary = GameState.build(0, 0, "menu", true)["alvo"] as Dictionary
	for chave in ["alinhado", "dx"]:
		assert_true(publicado.has(chave), "C804: GameState.build publica alvo.%s" % chave)
	# roteiro fake: expect com as chaves novas passa pelo validador de producao; chave inexistente reprova
	var fake_ok: Dictionary = {"expect": {"alvo.alinhado": true, "alvo.dx": {"lt": 20}}}
	assert_eq(_chaves_nao_publicadas(fake_ok["expect"]).size(), 0, "C804: expect com alvo.alinhado e alvo.dx passa no validador")
	var fake_ruim: Dictionary = {"expect": {"alvo.cor": true}}
	assert_eq(_chaves_nao_publicadas(fake_ruim["expect"]), ["alvo.cor"], "C804: chave inexistente (alvo.cor) reprova no validador")


func test_C1_expect_player_on_floor_e_aceito_pelo_validador() -> void:
	var expect_pousado: Dictionary = {"player.on_floor": true}
	assert_true(CHAVES_PUBLICADAS.has("player.on_floor"), "C1: player.on_floor consta no contrato da ponte")
	assert_eq(_chaves_nao_publicadas(expect_pousado).size(), 0, "C1: expect player.on_floor passa pelo validador")


# f530 T5: corte de player.y em repouso apos cruzar o limite (medido na T1 em 180x320: antes 169-180, depois 145-152).
# f565 T9: 2x do valor de 180x320 (160 -> 320) em 360x640; limite de topo da camera = 256.
const CORTE_Y_CRUZOU: float = 320.0


func test_C810_camera_cruza_limite_esta_registrado_com_seed_e_regra_real() -> void:
	var nome: String = "camera-cruza-limite"
	assert_true(ROTEIROS.has(nome), "C810: o roteiro camera-cruza-limite esta em ROTEIROS")
	_checar_roteiro_com_seed(nome)
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_true("seed=472" in caminho, "C810: seed fixa na URL")
	assert_true("tutorial=visto" in caminho, "C810: pula o tutorial")
	assert_true("toque=b" in caminho, "C810: modo de toque B")
	assert_false("semderrota" in caminho, "C810: joga a regra real, sem semderrota (D2)")
	assert_false("powerup" in caminho, "C810: sem power-up (D4)")
	assert_false(ROTEIROS_SEMDERROTA.has(nome), "C810: nao esta na lista de roteiros sem derrota")


func test_C811_camera_cruza_limite_prova_alinhado_corte_e_termina_vivo() -> void:
	var nome: String = "camera-cruza-limite"
	var passos := _passos(nome)
	assert_gt(passos.size(), 0, "C811: o roteiro tem passos")
	for passo in _expects(nome):
		for chave in passo["expect"].keys():
			assert_true(CHAVES_PUBLICADAS.has(str(chave)), "C811: chave publicada pela ponte: %s" % str(chave))
			var valor: Variant = passo["expect"][chave]
			if typeof(valor) == TYPE_DICTIONARY:
				assert_eq(valor.size(), 1, "C811: um operador por comparacao")
				for operador in valor.keys():
					assert_true(OPERADORES.has(str(operador)), "C811: operador valido")
	var alinhados: int = 0
	for valor in _valores_expect(nome, "alvo.alinhado"):
		assert_eq(valor, true, "C811: alvo.alinhado so e esperado true")
		alinhados += 1
	assert_gte(alinhados, 4, "C811: varios pousos alinhados antes de cruzar o limite")
	var i_corte: int = _indice_expect(nome, "player.y", "lt")
	assert_gte(i_corte, 0, "C811: ha expect player.y lt <corte>")
	assert_eq(passos[i_corte]["expect"]["player.y"]["lt"], CORTE_Y_CRUZOU, "C811: o corte e 2x o medido na T1 (repouso apos cruzar < 320, de < 160 em 180x320)")
	var ultimo_expect: Dictionary = {}
	for i in range(passos.size() - 1, -1, -1):
		if passos[i].has("expect"):
			ultimo_expect = passos[i]["expect"]
			break
	assert_eq(ultimo_expect.get("player.y", null), {"gte": 0.0}, "C811: ao fim player.y gte 0")
	assert_eq(ultimo_expect.get("state", null), "playing", "C811: ao fim state playing")
	assert_eq(ultimo_expect.get("player.alive", null), true, "C811: ao fim player.alive true")


func test_C812_camera_cruza_limite_usa_retrato_720x1280_e_tem_shots_do_cruzamento() -> void:
	var nome: String = "camera-cruza-limite"
	var spec := _carregar(nome)
	assert_eq(spec.get("viewport", null), [720.0, 1280.0], "C812: viewport 720x1280 (altura logica 640, limite 256)")
	var i_corte: int = _indice_expect(nome, "player.y", "lt")
	var i_shots: int = _indice_shots(nome, "cruzou-limite")
	assert_gt(i_shots, i_corte, "C812: o print do cruzamento vem depois do expect do corte")
	assert_gt(_indice_shots(nome, "camera-cruza-fim"), i_shots, "C812: o print final vem depois do do cruzamento")


# C840 (f565 T9): os roteiros de toque em viewport 720x1280 sao 2x o logico 360x640; cada arrasto convertido para px
# logicos respeita a zona morta (12) e o flick vertical (48), os valores de TouchTuning dobrados (ajuste 1.0).
const ZONA_MORTA_LOGICA: float = 12.0
const FLICK_LOGICO: float = 48.0
const LARGURA_LOGICA: float = 360.0


func test_C840_drags_dos_roteiros_720x1280_respeitam_zona_morta_e_flick_2x() -> void:
	for nome in ["toque-modo-a", "toque-modo-b"]:
		var spec := _carregar(nome)
		var vp: Array = spec.get("viewport", [])
		assert_eq(vp.size(), 2, "C840: %s declara viewport" % nome)
		if vp.size() != 2:
			continue
		var escala: float = float(vp[0]) / LARGURA_LOGICA
		var total_movimentos: int = 0
		assert_eq(escala, 2.0, "C840: %s usa viewport 720 = 2x o logico 360" % nome)
		var passos: Array = spec.get("steps", [])
		for passo in passos:
			var movimentos: Array = []
			if passo.has("drag"):
				var d: Array = passo["drag"]
				movimentos.append([d[0], d[1], d[2], d[3]])
			if passo.has("touches"):
				for toque in passo["touches"]:
					if toque.has("from") and toque.has("to"):
						movimentos.append([toque["from"][0], toque["from"][1], toque["to"][0], toque["to"][1]])
			total_movimentos += movimentos.size()
			for m in movimentos:
				var dx: float = absf(float(m[2]) - float(m[0])) / escala
				var dy: float = absf(float(m[3]) - float(m[1])) / escala
				var dist: float = maxf(dx, dy)
				assert_gte(dist, ZONA_MORTA_LOGICA, "C840: %s arrasto de %.1f px logicos abaixo da zona morta 12" % [nome, dist])
				if dy > dx:
					assert_gte(dy, FLICK_LOGICO, "C840: %s flick vertical de %.1f px logicos abaixo do flick 48" % [nome, dy])
		assert_gt(total_movimentos, 0, "C840: %s sem nenhum arrasto" % nome)


# --- f568 T5: passos de toque/foco (tap, hold, hidden, blur, still) e roteiros toque/toque-modo-*/pausa-foco ---

# Acoes do runner (game-smoke.mjs validateSpec): cada passo declara exatamente uma.
const ACOES_RUNNER: Array[String] = ["down", "up", "press", "click", "tap", "hold", "drag", "touches", "wait", "shots", "expect", "reload", "blur", "hidden"]
const ROTEIROS_DE_TOQUE_E_FOCO: Array[String] = ["toque", "toque-modo-a", "toque-modo-b", "pausa-foco"]
const SEED_PAUSA_FOCO: int = 568
# Limite de pulo do toque.smoke.json: medido no export debug (pousado em 375-377, no ar apos o pulo y cai para 304).
const LIMITE_Y_PULO_TOQUE: float = 340.0


func _numero(valor: Variant) -> bool:
	return typeof(valor) == TYPE_FLOAT or typeof(valor) == TYPE_INT


func _coordenadas_ok(valor: Variant, tamanho: int) -> bool:
	if typeof(valor) != TYPE_ARRAY or (valor as Array).size() != tamanho:
		return false
	for item in valor:
		if not _numero(item):
			return false
	return true


# Erros de um passo no contrato do runner (uma mensagem por violacao); vazio = passo valido.
func _erros_do_passo(passo: Dictionary) -> Array[String]:
	var erros: Array[String] = []
	var declaradas: int = 0
	for acao in ACOES_RUNNER:
		if passo.has(acao):
			declaradas += 1
	if declaradas != 1:
		erros.append("o passo deve declarar exatamente uma acao do runner (declara %d)" % declaradas)
	if passo.has("tap") and not _coordenadas_ok(passo["tap"], 2):
		erros.append("tap exige [x, y] numericos")
	if passo.has("hold") and not (_coordenadas_ok(passo["hold"], 3) and float(passo["hold"][2]) >= 0.0):
		erros.append("hold exige [x, y, ms] numericos com ms >= 0")
	for chave in ["hidden", "blur"]:
		if passo.has(chave) and typeof(passo[chave]) != TYPE_BOOL:
			erros.append("%s exige booleano" % chave)
	if passo.has("still"):
		if typeof(passo["still"]) != TYPE_BOOL:
			erros.append("still exige booleano")
		elif not passo.has("shots"):
			erros.append("still so vale em passo shots")
		elif passo["still"] == true and passo.get("moving", null) == true:
			erros.append("still nao combina com moving true")
		elif passo["still"] and not (_numero(passo["shots"]) and float(passo["shots"]) == floorf(float(passo["shots"])) and float(passo["shots"]) >= 2.0):
			erros.append("still exige shots >= 2")
	return erros


func _erros_do_roteiro(nome: String) -> Array[String]:
	var erros: Array[String] = []
	var passos := _passos(nome)
	if passos.is_empty():
		erros.append("%s: roteiro sem passos" % nome)
	for i in passos.size():
		for erro in _erros_do_passo(passos[i]):
			erros.append("%s steps[%d]: %s" % [nome, i, erro])
	return erros


func test_C841_passo_invalido_reprova_com_a_mensagem_do_caso() -> void:
	var casos: Array = [
		[{"tap": []}, "tap exige [x, y] numericos"],
		[{"tap": [10]}, "tap exige [x, y] numericos"],
		[{"hold": [10, 20]}, "hold exige [x, y, ms] numericos com ms >= 0"],
		[{"hold": [10, 20, -1]}, "hold exige [x, y, ms] numericos com ms >= 0"],
		[{"hidden": "true"}, "hidden exige booleano"],
		[{"hidden": 1}, "hidden exige booleano"],
		[{"blur": "true"}, "blur exige booleano"],
		[{"blur": 1}, "blur exige booleano"],
		[{"shots": 1, "still": true}, "still exige shots >= 2"],
		[{"shots": 2.5, "still": true}, "still exige shots >= 2"],
		[{"shots": 2, "still": "true"}, "still exige booleano"],
		[{"wait": 100, "still": true}, "still so vale em passo shots"],
		[{"shots": 2, "still": true, "moving": true}, "still nao combina com moving true"],
		[{"tap": [10, 20], "wait": 100}, "o passo deve declarar exatamente uma acao do runner (declara 2)"],
	]
	for caso in casos:
		assert_eq(_erros_do_passo(caso[0]), [caso[1]], "C841: %s deve reprovar com '%s'" % [str(caso[0]), caso[1]])


func test_C842_passo_valido_de_cada_tipo_e_aceito() -> void:
	var validos: Array = [
		{"tap": [10, 20]},
		{"hold": [10, 20, 0]},
		{"hidden": true},
		{"blur": false},
		{"shots": 2, "every": 100, "name": "rajada", "still": true},
	]
	for passo in validos:
		assert_eq(_erros_do_passo(passo), [], "C842: %s e um passo valido" % str(passo))


func test_C843_roteiros_de_toque_e_foco_passam_no_validador_de_uma_acao_por_passo() -> void:
	for nome in ROTEIROS_DE_TOQUE_E_FOCO:
		assert_gt(_passos(nome).size(), 0, "C843: %s existe e tem passos" % nome)
		assert_eq(_erros_do_roteiro(nome), [], "C843: todo passo de %s e valido no contrato do runner" % nome)


func test_C844_toque_usa_tap_e_hold_sem_click_e_confere_player_y() -> void:
	var nome: String = "toque"
	var passos := _passos(nome)
	var i_tap_play: int = -1
	var taps_de_jogo: int = 0
	var holds_de_jogo: int = 0
	for i in passos.size():
		assert_false(passos[i].has("click"), "C844: %s nao tem click (passo %d)" % [nome, i])
		var e_tap: bool = passos[i].has("tap")
		if not e_tap and not passos[i].has("hold"):
			continue
		if e_tap and i_tap_play < 0:
			i_tap_play = i
			assert_eq(_estado_do_proximo_expect(passos, i), "playing", "C844: o tap no Play e seguido de expect state playing")
			continue
		if e_tap:
			taps_de_jogo += 1
		else:
			holds_de_jogo += 1
		var seguinte: Dictionary = passos[i + 1] if i + 1 < passos.size() else {}
		var exigencia: Dictionary = seguinte.get("expect", {})
		assert_eq(exigencia.get("player.y", null), {"lt": LIMITE_Y_PULO_TOQUE}, "C844: o passo %d e seguido de expect player.y lt %.0f (medido no export)" % [i, LIMITE_Y_PULO_TOQUE])
	assert_gte(i_tap_play, 0, "C844: o Play e por tap")
	assert_gte(taps_de_jogo, 1, "C844: ao menos 1 tap de jogo")
	assert_gte(holds_de_jogo, 1, "C844: ao menos 1 hold de jogo")


# `expect` do passo `i` ({} quando o indice sai do roteiro ou o passo e outra acao).
func _expect_em(passos: Array, i: int) -> Dictionary:
	if i < 0 or i >= passos.size():
		return {}
	return passos[i].get("expect", {})


# Valor do operador de uma chave do expect (`{"player.pulos": {"eq": 1}}` -> 1.0); null quando a chave ou o operador faltam.
func _operando(exigencia: Dictionary, chave: String, operador: String) -> Variant:
	var comparacao: Variant = exigencia.get(chave, null)
	return (comparacao as Dictionary).get(operador, null) if typeof(comparacao) == TYPE_DICTIONARY else null


func _indices_de(passos: Array, acao: String) -> Array[int]:
	var indices: Array[int] = []
	for i in passos.size():
		if passos[i].has(acao):
			indices.append(i)
	return indices


func test_C2229_toque_prova_o_pulo_pelo_contador_no_tap_e_no_hold() -> void:
	var passos := _passos("toque")
	var taps := _indices_de(passos, "tap")
	var holds := _indices_de(passos, "hold")
	assert_eq(taps.size(), 2, "C2229: tap do Play e tap de pulo")
	assert_eq(holds.size(), 1, "C2229: um hold")
	if taps.size() != 2 or holds.size() != 1:
		return
	var apos_tap := _expect_em(passos, taps[1] + 1)
	assert_eq(_operando(apos_tap, "player.y", "lt"), LIMITE_Y_PULO_TOQUE, "C2229: player.y apos o tap")
	assert_eq(_operando(apos_tap, "player.pulos", "eq"), 1.0, "C2229: pulos eq 1 no mesmo objeto, apos o tap")
	var antes_do_hold := _expect_em(passos, holds[0] - 1)
	assert_eq(antes_do_hold.get("player.on_floor", null), true, "C2229: on_floor true antes do hold")
	assert_eq(_operando(antes_do_hold, "player.pulos", "eq"), 1.0, "C2229: pulos eq 1 antes do hold")
	var apos_hold := _expect_em(passos, holds[0] + 1)
	assert_eq(_operando(apos_hold, "player.y", "lt"), LIMITE_Y_PULO_TOQUE, "C2229: player.y apos o hold")
	assert_eq(_operando(apos_hold, "player.pulos", "gte"), 2.0, "C2229: pulos gte 2 no mesmo objeto, apos o hold")
	assert_eq(_operando(apos_hold, "player.pulos", "eq"), null, "C2229: o hold pode pular 2x, nunca eq 2")


func test_C2230_toque_modo_b_prova_o_pulo_pelo_contador_sem_on_floor_false() -> void:
	var passos := _passos("toque-modo-b")
	var gestos := _indices_de(passos, "touches")
	assert_eq(gestos.size(), 3, "C2230: gesto reto, arrasto e diagonal")
	if gestos.size() != 3:
		return
	assert_eq(_operando(_expect_em(passos, gestos[0] + 1), "player.pulos", "eq"), 1.0, "C2230: pulos eq 1 apos o gesto reto")
	var arrasto := _expect_em(passos, gestos[1] + 1)
	assert_eq(_operando(arrasto, "player.dx", "lt"), -11.0, "C2230: o arrasto anda para a esquerda")
	assert_eq(_operando(arrasto, "player.pulos", "eq"), 1.0, "C2230: o arrasto nao pulou")
	var diagonal := _expect_em(passos, gestos[2] + 1)
	assert_eq(_operando(diagonal, "player.pulos", "eq"), 2.0, "C2230: pulos eq 2 apos a diagonal")
	assert_eq(_operando(_expect_em(passos, gestos[2] + 2), "player.dx", "lt"), -51.0, "C2230: player.dx lt -51 apos a diagonal")
	for passo in _expects("toque-modo-b"):
		assert_ne(passo["expect"].get("player.on_floor", null), false, "C2230: sem expect player.on_floor false")


func test_C5141_toque_modo_b_prova_o_lado_pelo_dx_e_mantem_a_faixa_do_pulo_reto() -> void:
	var passos := _passos("toque-modo-b")
	var gestos := _indices_de(passos, "touches")
	assert_eq(gestos.size(), 3, "C5141: gesto reto, arrasto e diagonal")
	if gestos.size() != 3:
		return
	var arrasto := _expect_em(passos, gestos[1] + 1)
	assert_eq(_operando(arrasto, "player.dx", "lt"), -11.0, "C5141: dx lt -11 apos o arrasto")
	assert_eq(_operando(arrasto, "player.pulos", "eq"), 1.0, "C5141: o mesmo expect mantem pulos eq 1")
	assert_eq(_operando(_expect_em(passos, gestos[2] + 2), "player.dx", "lt"), -51.0, "C5141: dx lt -51 apos a diagonal")
	assert_eq(_operando(_expect_em(passos, gestos[0] + 2), "player.x", "gt"), 180.0, "C5141: pulo reto, x gt 180")
	assert_eq(_operando(_expect_em(passos, gestos[0] + 3), "player.x", "lt"), 200.0, "C5141: pulo reto, x lt 200")
	for passo in _expects("toque-modo-b"):
		var limite: Variant = _operando(passo["expect"], "player.x", "lt")
		assert_false(limite == 180.0 or limite == 140.0, "C5141: sem expect player.x lt 180 nem lt 140")


# f726 T2: o roteiro do aviso lento le o pico segurado, imprime com `holds`, solta com `L` e so entao espera o apagado
func _checar_sequencia_do_aviso_lento(nome: String, cenario: String) -> void:
	var passos := _passos(nome)
	var i_pico: int = _indice_expect(nome, "dificuldade.alpha", "gte")
	assert_gte(i_pico, 0, "%s: ha expect dificuldade.alpha gte" % cenario)
	assert_gt(passos.size(), i_pico + 3, "%s: ha print, liberacao e expect depois do pico" % cenario)
	if i_pico < 0 or passos.size() <= i_pico + 3:
		return
	assert_eq(_operando(_expect_em(passos, i_pico), "dificuldade.alpha", "gte"), 0.99, "%s: o pico e alpha gte 0.99" % cenario)
	assert_true(passos[i_pico + 1].has("shots"), "%s: o print vem logo depois do pico" % cenario)
	assert_eq(passos[i_pico + 1].get("holds", null), true, "%s: o print e holds true" % cenario)
	assert_eq(passos[i_pico + 2].get("press", null), "KeyL", "%s: a liberacao vem depois do print" % cenario)
	var apagado := _expect_em(passos, i_pico + 3)
	assert_eq(apagado.get("dificuldade.aviso", null), false, "%s: depois da liberacao o aviso apaga" % cenario)
	assert_eq(_operando(apagado, "dificuldade.alpha", "eq"), 0.0, "%s: depois da liberacao alpha 0" % cenario)


func test_c2240_aviso_lento_segura_imprime_libera_e_apaga() -> void:
	_checar_sequencia_do_aviso_lento("estagio-aviso-lenta", "C2240")


func test_c2241_aviso_lento_1280x720_segura_imprime_libera_e_apaga() -> void:
	_checar_sequencia_do_aviso_lento("estagio-aviso-lenta-1280x720", "C2241")


func test_c2242_aviso_lento_1920x1080_segura_imprime_libera_e_apaga() -> void:
	_checar_sequencia_do_aviso_lento("estagio-aviso-lenta-1920x1080", "C2242")


func test_c2250_semrolagem_so_na_lista_explicita_e_sempre_com_semderrota() -> void:
	var com_parametro: Array[String] = []
	for arquivo in _arquivos_com_sufixo(PASTA, ".smoke.json"):
		var nome: String = arquivo.get_file().trim_suffix(".smoke.json")
		var caminho: String = str(_carregar(nome).get("path", ""))
		if "semrolagem=1" in caminho:
			com_parametro.append(nome)
			assert_true("semderrota=1" in caminho, "C2250: %s com semrolagem=1 tambem tem semderrota=1" % nome)
	com_parametro.sort()
	var esperado: Array[String] = ROTEIROS_SEMROLAGEM.duplicate()
	esperado.sort()
	assert_eq(com_parametro, esperado, "C2250: semrolagem=1 so nos roteiros da lista explicita, sem falta nem sobra")


func test_c2251_toque_modo_b_nao_exige_player_y_gt_380() -> void:
	var tem_limite_do_pulo: bool = false
	for passo in _expects("toque-modo-b"):
		var exigencia: Dictionary = passo["expect"]
		assert_ne(_operando(exigencia, "player.y", "gt"), 380.0, "C2251: sem expect player.y gt 380")
		if _operando(exigencia, "player.y", "lt") == LIMITE_Y_PULO_TOQUE:
			tem_limite_do_pulo = true
	assert_true(tem_limite_do_pulo, "C2251: o expect player.y lt 340 permanece")


func test_c2252_retrato_1080x2772_espera_a_derrota_20s_e_mantem_as_rajadas_moving() -> void:
	var nome: String = "retrato-1080x2772"
	var timeouts: Array = []
	for passo in _expects(nome):
		var estado: Variant = passo["expect"].get("state", null)
		if typeof(estado) == TYPE_DICTIONARY and estado.get("ne", "") == "playing":
			timeouts.append(passo.get("timeout_ms", null))
	assert_eq(timeouts, [20000.0], "C2252: o expect state ne playing tem timeout_ms 20000")
	var rajadas: Array = []
	for passo in _passos(nome):
		if passo.get("moving", false) == true:
			rajadas.append([str(passo["name"]), int(passo["shots"]), int(passo["every"])])
	var esperadas: Array = [
		["partida1-inicio", 3, 100],
		["partida1-pulo1", 4, 150],
		["partida2-inicio", 3, 100],
		["partida2-pulo1", 4, 150],
	]
	assert_eq(rajadas, esperadas, "C2252: as rajadas moving sao as mesmas")


func test_C845_inicia_partida_reconhece_tap_e_reinicia_o_orcamento_da_rajada() -> void:
	var curta: Dictionary = {"shots": 4, "every": 400, "name": "apos-tap", "moving": true}
	var spec_tap: Dictionary = {"steps": [{"wait": 2000}, {"tap": [360, 640]}, {"expect": {"state": "playing"}}, curta]}
	assert_eq(_estouros_do_spec("s", spec_tap).size(), 0, "C845: o tap no Play reinicia o orcamento (1200 ms desde o tap, nao 3200 desde o inicio)")
	var longa: Dictionary = {"shots": 4, "every": 600, "name": "apos-tap-longa", "moving": true}
	var spec_longa: Dictionary = {"steps": [{"tap": [360, 640]}, {"expect": {"state": "playing"}}, longa]}
	var estouros := _estouros_do_spec("s", spec_longa)
	assert_eq(estouros.size(), 1, "C845: rajada moving de 1800 ms depois do tap estoura o orcamento de 1500 ms")
	assert_true(estouros.size() == 1 and (estouros[0] as String).begins_with("s/apos-tap-longa:"), "C845: a falha cita roteiro e rajada")


# Indice do 1o passo depois de `desde` com `chave` igual a `valor`; -1 quando nao ha.
func _indice_passo_com(passos: Array, desde: int, chave: String, valor: Variant) -> int:
	for i in range(desde + 1, passos.size()):
		if passos[i].has(chave) and passos[i][chave] == valor:
			return i
	return -1


# Indice da 1a rajada (`shots`) depois de `desde` com `marca` (`still`/`moving`) true; -1 quando nao ha.
func _indice_rajada(passos: Array, desde: int, marca: String) -> int:
	for i in range(desde + 1, passos.size()):
		if passos[i].has("shots") and passos[i].get(marca, false) == true:
			return i
	return -1


# Indice do 1o passo depois de `desde` cujo `click` tem as coordenadas inteiras (x, y); -1 quando nao ha.
func _indice_click_inteiro(passos: Array, desde: int, alvo: Vector2i) -> int:
	for i in range(desde + 1, passos.size()):
		if not passos[i].has("click"):
			continue
		var c: Array = passos[i]["click"]
		if c.size() == 2 and Vector2i(int(c[0]), int(c[1])) == alvo:
			return i
	return -1


func test_C846_pausa_foco_pausa_em_hidden_e_blur_e_so_continuar_retoma() -> void:
	var nome: String = "pausa-foco"
	var passos := _passos(nome)
	var inicio: int = -1
	var rajadas_moving: Array[int] = []
	for chave in ["hidden", "blur"]:
		var i_on: int = _indice_passo_com(passos, inicio, chave, true)
		assert_gte(i_on, 0, "C846: %s tem {%s: true}" % [nome, chave])
		var i_off: int = _indice_passo_com(passos, i_on, chave, false)
		assert_gt(i_off, i_on, "C846: %s: {%s: false} vem depois do true" % [nome, chave])
		if i_on < 0 or i_off <= i_on:
			return
		var i_still_pausa: int = _indice_rajada(passos, i_on, "still")
		assert_gt(i_still_pausa, i_on, "C846: %s: a rajada still vem depois de %s true" % [nome, chave])
		assert_lt(i_still_pausa, i_off, "C846: %s: a rajada still de pausa vem antes de %s false" % [nome, chave])
		var i_still_volta: int = _indice_rajada(passos, i_off, "still")
		assert_gt(i_still_volta, i_off, "C846: %s: o foco de volta (%s false) segue pausado (rajada still depois)" % [nome, chave])
		var i_click: int = _indice_click_inteiro(passos, maxi(i_still_volta, i_off), Vector2i(180, 242))
		assert_gt(i_click, i_still_volta, "C846: %s: Continuar (click 180,242) vem depois do still do foco de volta" % nome)
		var i_moving: int = _indice_rajada(passos, i_click, "moving")
		assert_gt(i_moving, i_click, "C846: %s: a rajada moving vem depois de Continuar (%s)" % [nome, chave])
		inicio = i_moving
		rajadas_moving.append(i_moving)
	assert_eq(passos[passos.size() - 1].get("moving", null), true, "C846: o roteiro fecha com rajada moving")
	assert_eq(rajadas_moving[1], passos.size() - 1, "C846: a rajada moving do ultimo par e o passo final")


func test_C847_pausa_foco_esta_registrado_com_seed_568_unica() -> void:
	var nome: String = "pausa-foco"
	assert_true(ROTEIROS.has(nome), "C847: pausa-foco esta em ROTEIROS")
	_checar_roteiro_com_seed(nome)
	var caminho: String = str(_carregar(nome).get("path", ""))
	assert_eq(_valor_query_int(caminho, "seed"), SEED_PAUSA_FOCO, "C847: seed 568")
	assert_true("tutorial=visto" in caminho, "C847: pula o tutorial")
	assert_eq("semderrota=1" in caminho, ROTEIROS_SEMDERROTA.has(nome), "C847: semderrota=1 so se esta na lista explicita")
	var dono_da_seed: Array[String] = []
	var pasta := DirAccess.open(PASTA)
	assert_not_null(pasta, "C847: a pasta de roteiros abre")
	if pasta == null:
		return
	for arquivo in pasta.get_files():
		if not arquivo.ends_with(".smoke.json"):
			continue
		var outro: String = arquivo.trim_suffix(".smoke.json")
		if _valor_query_int(str(_carregar(outro).get("path", "")), "seed") == SEED_PAUSA_FOCO:
			dono_da_seed.append(outro)
	assert_eq(dono_da_seed, ["pausa-foco"], "C847: a seed 568 e so do pausa-foco")


func test_C848_toque_modo_a_com_semderrota_esta_nas_duas_listas() -> void:
	var nome: String = "toque-modo-a"
	_checar_roteiro_com_seed(nome)
	var tem_semderrota: bool = "semderrota=1" in str(_carregar(nome).get("path", ""))
	assert_eq(ROTEIROS.has(nome), tem_semderrota, "C848: toque-modo-a esta em ROTEIROS quando mantem semderrota=1")
	assert_eq(ROTEIROS_SEMDERROTA.has(nome), tem_semderrota, "C848: toque-modo-a esta em ROTEIROS_SEMDERROTA quando mantem semderrota=1")


func test_c963_fundo_nevoa_esta_listado_e_tem_shots_em_360x640() -> void:
	var nome: String = "fundo-nevoa"
	assert_true(ROTEIROS.has(nome), "C963: fundo-nevoa esta em ROTEIROS")
	_checar_roteiro_com_seed(nome)
	var spec := _carregar(nome)
	var caminho: String = str(spec.get("path", ""))
	assert_true("tutorial=visto" in caminho, "C963: pula o tutorial")
	assert_false("semderrota" in caminho, "C963: partida sem semderrota (a nevoa reage perto da borda)")
	var viewport: Array = spec.get("viewport", [])
	assert_eq(viewport.size(), 2, "C963: o roteiro declara viewport")
	if viewport.size() == 2:
		assert_eq(float(viewport[0]), 360.0, "C963: shots em 360 de largura")
		assert_eq(float(viewport[1]), 640.0, "C963: shots em 640 de altura")
	var nomes_de_shots: Array = []
	for passo in _passos(nome):
		if passo.has("shots"):
			nomes_de_shots.append(str(passo.get("name", "")))
	assert_eq(nomes_de_shots, ["menu-classico-nevoa", "menu-zen-sem-nevoa", "menu-classico-volta", "perigo-classico"], "C963: os 4 quadros do roteiro")
	assert_true(_valores_expect(nome, "modo").has("zen"), "C963: o roteiro confere o modo zen pela ponte")
	assert_eq(_erros_do_roteiro(nome), [], "C963: todo passo do roteiro e valido no contrato do runner")


func test_C1056_roteiro_musica_sobe_estagio_atenua_na_pausa_e_solta_na_retomada() -> void:
	var nome: String = "musica"
	assert_true(ROTEIROS.has(nome), "C1056: musica esta em ROTEIROS")
	_checar_roteiro_com_seed(nome)
	assert_eq(_erros_do_roteiro(nome), [], "C1056: todo passo e valido no contrato do runner")
	var passos := _passos(nome)
	var i_sobe: int = _indice_expect(nome, "musica.estagio", "gte")
	assert_gte(i_sobe, 0, "C1056: ha expect musica.estagio gte")
	assert_eq(passos[i_sobe]["expect"]["musica.estagio"]["gte"], 1.0, "C1056: o estagio da musica sobe a >= 1")
	var i_pausa: int = -1
	var i_retoma: int = -1
	for i in range(i_sobe + 1, passos.size()):
		if not passos[i].has("expect"):
			continue
		var atenuado: Variant = passos[i]["expect"].get("musica.atenuado", null)
		if i_pausa < 0 and atenuado == true:
			i_pausa = i
		elif i_pausa >= 0 and i_retoma < 0 and atenuado == false:
			i_retoma = i
	assert_gt(i_pausa, i_sobe, "C1056: musica.atenuado true (pausa) vem depois de subir o estagio")
	assert_gt(i_retoma, i_pausa, "C1056: musica.atenuado false (retomada) vem depois da pausa")
	assert_true(CHAVES_PUBLICADAS.has("musica.estagio"), "C1056: musica.estagio e chave publicada")
	assert_true(CHAVES_PUBLICADAS.has("musica.atenuado"), "C1056: musica.atenuado e chave publicada")


# C1997 (f774): os roteiros do efeito visual ativam cada power-up real e provam `powerup.efeito` mudando ao ativar e voltando a ""
func test_c1997_roteiros_power_up_efeito_provam_o_campo_ao_ativar_e_ao_expirar() -> void:
	assert_true(CHAVES_PUBLICADAS.has("powerup.efeito"), "C1997: powerup.efeito e chave publicada")
	var esperado: Dictionary = {"power-up-efeito": ["camaleao", "pocao"], "power-up-efeito-relogio": ["desacelera", "relogio"]}
	for nome in esperado.keys():
		assert_true(ROTEIROS.has(nome), "C1997: %s esta em ROTEIROS" % nome)
		assert_true(ROTEIROS_SEMDERROTA.has(nome), "C1997: %s esta em ROTEIROS_SEMDERROTA" % nome)
		_checar_roteiro_com_seed(nome)
		var caminho: String = str(_carregar(nome).get("path", ""))
		assert_eq(_nome_powerup(caminho), esperado[nome][0], "C1997: %s ativa o power-up %s" % [nome, esperado[nome][0]])
		assert_true("tutorial=visto" in caminho, "C1997: %s pula o tutorial" % nome)
		assert_eq(_erros_do_roteiro(nome), [], "C1997: todo passo de %s e valido no contrato do runner" % nome)
		var i_ativo: int = -1
		var i_volta: int = -1
		var passos := _passos(nome)
		for i in passos.size():
			if not passos[i].has("expect"):
				continue
			var efeito: Variant = passos[i]["expect"].get("powerup.efeito", null)
			if i_ativo < 0 and efeito == esperado[nome][1]:
				i_ativo = i
			elif i_ativo >= 0 and i_volta < 0 and efeito == "":
				i_volta = i
		assert_gte(i_ativo, 0, "C1997: %s espera powerup.efeito %s ao ativar" % [nome, esperado[nome][1]])
		assert_gt(i_volta, i_ativo, "C1997: %s espera powerup.efeito vazio depois de expirar" % nome)
		if i_volta >= 0:
			assert_gte(int(passos[i_volta].get("timeout_ms", 0)), DURACAO_POWERUP_MS, "C1997: %s: a volta a vazio cobre a duracao de 5 s" % nome)


# C5563 (f729 T5): o primeiro expect de cada roteiro espera o boot com timeout_ms 20000 (com os roteiros rodando juntos a
# ponte demora mais que boot_ms + 3 s); o teste conta os roteiros conferidos e exige pelo menos 57.
const TIMEOUT_BOOT_MS: float = 20000.0
const ROTEIROS_CONFERIDOS_MINIMO: int = 57


func test_C5563_primeiro_expect_de_cada_roteiro_espera_o_boot_20s() -> void:
	var conferidos: int = 0
	for arquivo in _arquivos_com_sufixo(PASTA, ".smoke.json"):
		var nome: String = arquivo.trim_suffix(".smoke.json")
		var passos := _passos(nome)
		if passos.is_empty() or not passos[0].has("expect"):
			continue
		conferidos += 1
		assert_eq(float(passos[0].get("timeout_ms", 0)), TIMEOUT_BOOT_MS, "C5563: %s steps[0].expect espera o boot com timeout_ms 20000" % nome)
	assert_gte(conferidos, ROTEIROS_CONFERIDOS_MINIMO, "C5563: pelo menos 57 roteiros conferidos (conferidos: %d)" % conferidos)
