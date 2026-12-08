class_name TutorialPassoDados
extends RefCounted
## Modelo de apresentacao de um passo do tutorial (f754 T1). Puro: sem Node/Control, sem `Global`. Recebe o dicionario
## de `TutorialRunner.passo_ativo()` e devolve o dado que a apresentacao usa: `frase` (`texto`, no maximo 4 palavras),
## `alvo` (id do palco ou null), `alvos` (lista), `gesto` do dedo (`nenhum`, `toque`, `arrasta` ou `arrasta_esq`) com
## `gesto_em` e `gesto_base` do JSON, `veu` (no `tipo: veu` de `nos` ou null) e os campos crus `nos` e `palco`.
## Devolve `{"ok": true, "dado": Dictionary}` ou `{"ok": false, "erro": String}` com a mensagem nomeando o passo e o
## campo; erro nunca trunca a frase nem cai em gesto padrao.

const MAX_PALAVRAS := 4
const GESTOS_VALIDOS: Array[String] = ["toque", "arrasta", "arrasta_esq"]
const GESTO_NENHUM := "nenhum"


## Le um passo ja montado pelo runner (ou um dicionario de teste) e valida frase, alvo, gesto e listas.
static func de_passo(passo: Dictionary) -> Dictionary:
	var id := str(passo.get("id", "?"))
	if typeof(passo.get("texto")) != TYPE_STRING:
		return _erro(id, "campo texto ausente ou nao e texto")
	var frase := passo["texto"] as String
	var palavras := frase.split(" ", false).size()
	if palavras > MAX_PALAVRAS:
		return _erro(id, "frase com %d palavras (maximo %d): %s" % [palavras, MAX_PALAVRAS, frase])
	var alvo: Variant = passo.get("alvo")
	if alvo != null and typeof(alvo) != TYPE_STRING:
		return _erro(id, "campo alvo nao e texto nem null")
	var alvos: Variant = passo.get("alvos", [])
	if not (alvos is Array):
		return _erro(id, "campo alvos nao e lista")
	var gestos: Variant = passo.get("gestos", [])
	if not (gestos is Array):
		return _erro(id, "campo gestos nao e lista")
	var lista := gestos as Array
	if lista.size() > 1:
		return _erro(id, "mais de um gesto no passo (%d): o dedo mostra um so" % lista.size())
	var gesto := GESTO_NENHUM
	var gesto_em: Array = []
	var gesto_base: Variant = null
	if lista.size() == 1:
		var entrada: Variant = lista[0]
		if not (entrada is Dictionary) or typeof((entrada as Dictionary).get("gesto")) != TYPE_STRING:
			return _erro(id, "gesto sem campo gesto (texto)")
		gesto = (entrada as Dictionary)["gesto"] as String
		if not GESTOS_VALIDOS.has(gesto):
			return _erro(id, "gesto desconhecido: %s (esperado toque, arrasta ou arrasta_esq)" % gesto)
		var em: Variant = (entrada as Dictionary).get("em", [])
		if not (em is Array):
			return _erro(id, "gesto %s: campo em nao e lista" % gesto)
		gesto_em = em as Array
		gesto_base = (entrada as Dictionary).get("base")
	var nos: Variant = passo.get("nos", [])
	if not (nos is Array):
		return _erro(id, "campo nos nao e lista")
	var veu: Variant = null
	var lista_nos := nos as Array
	for no: Variant in lista_nos:
		if no is Dictionary and (no as Dictionary).get("tipo") == "veu":
			if veu != null:
				return _erro(id, "mais de um veu em nos")
			veu = no
	var palco: Variant = passo.get("palco", [])
	if not (palco is Array):
		return _erro(id, "campo palco nao e lista")
	return {
		"ok": true,
		"dado": {
			"id": id,
			"frase": frase,
			"alvo": alvo,
			"alvos": alvos,
			"gesto": gesto,
			"gesto_em": gesto_em,
			"gesto_base": gesto_base,
			"veu": veu,
			"nos": nos,
			"palco": palco,
		},
	}


static func _erro(id: String, mensagem: String) -> Dictionary:
	return {"ok": false, "erro": "TutorialPassoDados: passo %s: %s" % [id, mensagem]}
