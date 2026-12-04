class_name FundoBiomas
extends RefCounted

# Tabela bioma -> cenario do fundo: 4 biomas, cada um com [ceu, c0, c1, c2]. A fonte e o `cena.json` de cada pasta em
# `assets/cenarios/<pasta>/` (export da esteira de sprites), lido em runtime: texturas, fator de cada camada,
# particulas e definicao da base. O bioma ativo segue o estagio da partida (sorteado no Zen); quem escolhe e a cena `Fundo`.
# Falha de leitura do JSON = erro explicito (`ok` false + `erro`), nunca tabela parcial silenciosa.

const QUANTIDADE: int = 4
const CEU: int = 0
const CAMADA_0: int = 1
const CAMADA_1: int = 2
const CAMADA_2: int = 3

const RAIZ: String = "res://assets/cenarios/"
# Ordem decidida: bioma 0 = manha, 1 = ceu, 2 = por_do_sol, 3 = noite
const PASTAS: Array[String] = ["manha", "ceu", "por_do_sol", "noite"]
const PASTA_BASE: String = "base"
const NOITE: int = 3
# Particulas da noite: constante do jogo que sobrepoe `particulas.n` do JSON so na noite (decisao do dono, f749 G1/Q3)
const PARTICULAS_NOITE: int = 12
const CAMADAS: int = 3

# Cache de leitura (cena.json parseado de cada bioma, texturas e base); preenchido sob demanda
static var _cenas: Array = []
static var _texturas: Array = []
static var _base: Dictionary = {}

# Tabela [ceu, c0, c1, c2] de cada bioma (mantida ate o Fundo migrar para as funcoes abaixo)
static var TEXTURAS: Array = _montar_texturas()

# Sprite 8x8 da particula ambiental de cada bioma (legado; sai quando a particula passar a vir do SheetLoader)
const PARTICULAS: Array = [
	preload("res://assets/fundo/e0-particula.png"),
	preload("res://assets/fundo/e1-particula.png"),
	preload("res://assets/fundo/e2-particula.png"),
	preload("res://assets/fundo/e3-particula.png"),
]


# Textura da particula do bioma; indice fora de 0..3 vale o mais proximo
static func particula(bioma: int) -> Texture2D:
	return PARTICULAS[clampi(bioma, 0, QUANTIDADE - 1)]


# [ceu, c0, c1, c2] do bioma; indice fora de 0..3 vale o mais proximo. Vazio se o cenario nao pode ser lido
static func texturas(bioma: int) -> Array:
	var indice: int = clampi(bioma, 0, QUANTIDADE - 1)
	if _texturas.is_empty():
		_texturas = _carregar_texturas()
	return _texturas[indice]


# Nome do bioma lido do `cena.json` (manha, ceu, por_do_sol, noite)
static func nome(bioma: int) -> String:
	return str(_cena(bioma).get("nome", ""))


# Fator de parallax das camadas c0, c1, c2 do bioma, lido do JSON
static func fatores(bioma: int) -> Array[float]:
	var lista: Array[float] = []
	for camada: Dictionary in _cena(bioma).get("camadas", []):
		lista.append(float(camada["fator"]))
	return lista


# Altura em px de [ceu, c0, c1, c2] segundo o JSON
static func alturas(bioma: int) -> Array[int]:
	var cena: Dictionary = _cena(bioma)
	var lista: Array[int] = []
	if cena.is_empty():
		return lista
	lista.append(int((cena["ceu"] as Dictionary)["altura"]))
	for camada: Dictionary in cena["camadas"]:
		lista.append(int(camada["altura"]))
	return lista


# Elemento da particula (`particulas.el`: folha, fiapo, cisco, cintila)
static func particulas_el(bioma: int) -> String:
	var particulas: Variant = _cena(bioma).get("particulas")
	if particulas is Dictionary:
		return str((particulas as Dictionary).get("el", ""))
	return ""


# `particulas.n` do JSON, sem o ajuste do jogo
static func particulas_n_json(bioma: int) -> int:
	var particulas: Variant = _cena(bioma).get("particulas")
	if particulas is Dictionary:
		return int((particulas as Dictionary).get("n", 0))
	return 0


# Quantidade de particulas do bioma: a do JSON, menos na noite, que usa PARTICULAS_NOITE
static func particulas_n(bioma: int) -> int:
	if clampi(bioma, 0, QUANTIDADE - 1) == NOITE:
		return PARTICULAS_NOITE
	return particulas_n_json(bioma)


# Faixas da base lidas de `assets/cenarios/base/cena.json`: [{arquivo, velocidade, altura, periodo}]
static func base() -> Array:
	if _base.is_empty():
		var lido: Dictionary = carregar_base(RAIZ + PASTA_BASE + "/cena.json")
		if not bool(lido["ok"]):
			push_error("FundoBiomas: %s" % lido["erro"])
			return []
		_base = lido
	return (_base["faixas"] as Array).duplicate(true)


# Fator unico (Q7): o offset do crossfade e compartilhado pelos 4 grupos, entao todo bioma tem de ter os mesmos fatores.
# Devolve "" quando consistente, ou a mensagem que explica a divergencia.
static func verificar_fator_unico(cenas: Array) -> String:
	if cenas.is_empty():
		return "sem cenas para conferir os fatores"
	var referencia: Array = _fatores_de(cenas[0] as Dictionary)
	for i in range(1, cenas.size()):
		var fatores_i: Array = _fatores_de(cenas[i] as Dictionary)
		if fatores_i != referencia:
			return (
				"fator de parallax do bioma %d (%s) difere do bioma 0 (%s): o offset do crossfade e compartilhado pelos 4 grupos (C908), o fator tem de ser unico"
				% [i, str(fatores_i), str(referencia)]
			)
	return ""


# Le e valida um `cena.json` de bioma: {"ok", "erro", "cena"}
static func carregar(caminho_json: String) -> Dictionary:
	var dados: Variant = _ler_json(caminho_json)
	if dados is String:
		return _erro(dados as String)
	return parse(dados as Dictionary)


# Le e valida `base/cena.json`: {"ok", "erro", "faixas"}
static func carregar_base(caminho_json: String) -> Dictionary:
	var dados: Variant = _ler_json(caminho_json)
	if dados is String:
		return _erro(dados as String)
	var faixas: Variant = _faixas((dados as Dictionary).get("faixas"), "faixas")
	if faixas is String:
		return _erro(faixas as String)
	return {"ok": true, "erro": "", "faixas": faixas}


# Valida o dicionario de um bioma (puro, sem disco). Em falha: {"ok": false, "erro": ..., "cena": {}}
static func parse(dados: Dictionary) -> Dictionary:
	if not (dados.get("nome") is String) or (dados["nome"] as String).is_empty():
		return _erro("JSON sem 'nome'")
	if not _numero(dados.get("largura")):
		return _erro("JSON sem 'largura'")
	var ceu: Variant = dados.get("ceu")
	if not (ceu is Dictionary) or not ((ceu as Dictionary).get("arquivo") is String) or not _numero((ceu as Dictionary).get("altura")):
		return _erro("JSON sem 'ceu' com 'arquivo' e 'altura'")
	var camadas: Variant = dados.get("camadas")
	if not (camadas is Array) or (camadas as Array).size() != CAMADAS:
		return _erro("JSON sem 'camadas' (esperadas %d)" % CAMADAS)
	for camada: Variant in (camadas as Array):
		if not (camada is Dictionary) or not ((camada as Dictionary).get("arquivo") is String):
			return _erro("camada sem 'arquivo'")
		if not _numero((camada as Dictionary).get("fator")) or not _numero((camada as Dictionary).get("altura")):
			return _erro("camada '%s' sem 'fator'/'altura' numericos" % (camada as Dictionary)["arquivo"])
	var particulas: Variant = dados.get("particulas")
	if not (particulas is Dictionary) or not ((particulas as Dictionary).get("el") is String) or not _numero((particulas as Dictionary).get("n")):
		return _erro("JSON sem 'particulas' com 'el' e 'n'")
	var faixas: Variant = _faixas(dados.get("base"), "base")
	if faixas is String:
		return _erro(faixas as String)
	return {"ok": true, "erro": "", "cena": dados.duplicate(true)}


static func _montar_texturas() -> Array:
	var tabela: Array = []
	for bioma in range(QUANTIDADE):
		tabela.append(texturas(bioma))
	return tabela


static func _carregar_texturas() -> Array:
	var tabela: Array = []
	for bioma in range(QUANTIDADE):
		var cena: Dictionary = _cena(bioma)
		var lista: Array = []
		if not cena.is_empty():
			var pasta: String = RAIZ + PASTAS[bioma] + "/"
			var arquivos: Array[String] = [str((cena["ceu"] as Dictionary)["arquivo"])]
			for camada: Dictionary in cena["camadas"]:
				arquivos.append(str(camada["arquivo"]))
			for arquivo in arquivos:
				var textura: Texture2D = null
				if ResourceLoader.exists(pasta + arquivo):
					textura = load(pasta + arquivo) as Texture2D
				if textura == null:
					push_error("FundoBiomas: textura nao encontrada: %s%s" % [pasta, arquivo])
					lista = []
					break
				lista.append(textura)
		tabela.append(lista)
	return tabela


# cena.json parseado do bioma (cache); {} e erro no log se o arquivo nao pode ser lido
static func _cena(bioma: int) -> Dictionary:
	if _cenas.is_empty():
		for pasta in PASTAS:
			var lido: Dictionary = carregar(RAIZ + pasta + "/cena.json")
			if not bool(lido["ok"]):
				push_error("FundoBiomas: %s" % lido["erro"])
			_cenas.append(lido["cena"] if bool(lido["ok"]) else {})
	return _cenas[clampi(bioma, 0, QUANTIDADE - 1)]


static func _fatores_de(cena: Dictionary) -> Array:
	var lista: Array = []
	for camada: Dictionary in cena.get("camadas", []):
		lista.append(float(camada["fator"]))
	return lista


# Dictionary do JSON, ou String com o erro
static func _ler_json(caminho_json: String) -> Variant:
	if not FileAccess.file_exists(caminho_json):
		return "JSON nao encontrado: %s" % caminho_json
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(caminho_json)) != OK:
		return "JSON invalido em %s (linha %d)" % [caminho_json, json.get_error_line()]
	if not (json.data is Dictionary):
		return "JSON de %s nao e um objeto" % caminho_json
	return json.data


# Lista de faixas validada, ou String com o erro
static func _faixas(valor: Variant, rotulo: String) -> Variant:
	if not (valor is Array) or (valor as Array).is_empty():
		return "JSON sem '%s'" % rotulo
	var lista: Array = []
	for faixa: Variant in (valor as Array):
		if not (faixa is Dictionary) or not ((faixa as Dictionary).get("arquivo") is String):
			return "faixa de '%s' sem 'arquivo'" % rotulo
		for chave: String in ["velocidade", "altura", "periodo"]:
			if not _numero((faixa as Dictionary).get(chave)):
				return "faixa '%s' sem '%s' numerico" % [(faixa as Dictionary)["arquivo"], chave]
		lista.append((faixa as Dictionary).duplicate())
	return lista


static func _numero(valor: Variant) -> bool:
	return valor is float or valor is int


static func _erro(mensagem: String) -> Dictionary:
	return {"ok": false, "erro": mensagem, "cena": {}, "faixas": []}
