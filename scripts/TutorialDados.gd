class_name TutorialDados
extends RefCounted
## Carregador dos roteiros do tutorial (f753 T2). Le `res://assets/tutorial/<nome>.json`, copia sem edicao dos
## JSON da esteira (`export/tutorial/`), e valida o schema minimo: `nome`, `tipo` (`guiado` ou `dica`) e `passos`
## nao vazio; por passo, `id`, `quando` e `conclui`. Devolve `{"ok": true, "dados": Dictionary}` ou
## `{"ok": false, "erro": String}` com a mensagem nomeando o campo. Sem cena, sem `Global`.

const CAMINHO_BASE := "res://assets/tutorial/"
const TIPOS: Array[String] = ["guiado", "dica"]
const CAMPOS_TOPO: Array[String] = ["nome", "tipo", "passos"]
const CAMPOS_PASSO: Array[String] = ["id", "quando", "conclui"]


## Carrega `res://assets/tutorial/<nome>.json` e valida. Arquivo ausente ou invalido devolve erro (nao vazio).
static func carregar(nome: String) -> Dictionary:
	if not nome_valido(nome):
		return _erro("nome de tutorial invalido (so a-z, 0-9 e _): %s" % nome)
	var caminho := CAMINHO_BASE + nome + ".json"
	if not FileAccess.file_exists(caminho):
		return _erro("arquivo do tutorial ausente: %s" % caminho)
	return ler_texto(FileAccess.get_file_as_string(caminho), caminho)


## Allowlist do nome do arquivo: nao vazio e so `a-z`, `0-9` e `_` (checagem por caractere; sem separador de caminho,
## sem `..`, sem prefixo `res://`, sem unicode).
static func nome_valido(nome: String) -> bool:
	if nome.is_empty():
		return false
	for i in nome.length():
		var c: int = nome.unicode_at(i)
		var minuscula: bool = c >= 97 and c <= 122
		var digito: bool = c >= 48 and c <= 57
		if not (minuscula or digito or c == 95):
			return false
	return true


## Parseia o texto do JSON e valida o resultado. Texto que nao parseia (ou e `null`) devolve erro; `origem` so entra na
## mensagem. Sintaxe quebrada imprime `ERROR: Parse JSON failed` do parser da engine: o teste usa so entradas validas.
static func ler_texto(texto: String, origem: String = "texto") -> Dictionary:
	var dados: Variant = JSON.parse_string(texto)
	if dados == null:
		return _erro("JSON invalido ou nulo em %s" % origem)
	return validar(dados)


## Valida um dicionario ja parseado (ou montado a mao em teste). Devolve o mesmo formato de `carregar`.
static func validar(dados: Variant) -> Dictionary:
	if not (dados is Dictionary):
		return _erro("tutorial nao e um objeto JSON")
	var d := dados as Dictionary
	for campo: String in CAMPOS_TOPO:
		if not d.has(campo):
			return _erro("campo obrigatorio ausente: %s" % campo)
	if not TIPOS.has(str(d["tipo"])):
		return _erro("tipo desconhecido: %s (esperado guiado ou dica)" % str(d["tipo"]))
	if not (d["passos"] is Array) or (d["passos"] as Array).is_empty():
		return _erro("campo passos vazio ou nao e lista")
	var passos := d["passos"] as Array
	for i in passos.size():
		var passo: Variant = passos[i]
		if not (passo is Dictionary):
			return _erro("passo %d nao e um objeto" % i)
		for campo: String in CAMPOS_PASSO:
			if not (passo as Dictionary).has(campo):
				return _erro("passo %d: campo obrigatorio ausente: %s" % [i, campo])
			if typeof((passo as Dictionary)[campo]) != TYPE_STRING:
				return _erro("passo %d: campo %s nao e texto" % [i, campo])
	return {"ok": true, "dados": d}


static func _erro(mensagem: String) -> Dictionary:
	return {"ok": false, "erro": "TutorialDados: %s" % mensagem}
