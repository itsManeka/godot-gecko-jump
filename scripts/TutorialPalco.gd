class_name TutorialPalco
extends RefCounted
## Construtor do palco da aula (f754 T10, D5). Le o campo `palco` de um passo do roteiro
## (`assets/tutorial/primeira_partida.json`) e devolve descritores puros dos atores: plataformas
## `{id, tipo: "plataforma", cor, x, y, w}` (x = centro, y = topo da superficie) e o gecko
## `{id, tipo: "gecko", cor, x, y}` em `x(sobre) + dx`, `y(sobre)`. Sem cena, sem `Global`: quem monta o palco
## na Stage e a T20. Familia -> cor pelo inverso de `PlatformVisuais.FAMILIAS` e variante -> cor pelos nomes de
## `Enums.COLOR` (so as que `GeckoVariantes` conhece); nenhuma tabela paralela e nada cai em fallback.
## f754 T24: ator `sprite` (`export/<item>`) vira item `{id, tipo: "item", power_up, x, y, plataforma}` (x, y do JSON; `plataforma` = a
## imediatamente abaixo) e a plataforma de `alvo` do passo `ensina: racha` sai com `racha: true`.
## Todo erro vem como `{"ok": false, "erro": "TutorialPalco: ..."}` nomeando o passo e o ator.

const TIPO_PLATAFORMA := "plataforma"
const TIPO_GECKO := "gecko"
const TIPO_ITEM := "item"


## Monta o palco do passo. `{"ok": true, "atores": Array[Dictionary]}` na ordem do JSON; campo `palco` omitido
## (ou vazio) = lista vazia, nao erro. Palco nao vazio exige exatamente 1 gecko.
static func montar(passo: Dictionary) -> Dictionary:
	var id_passo := str(passo.get("id", "?"))
	var bruto: Variant = passo.get("palco", [])
	if not (bruto is Array):
		return _erro("passo %s: palco nao e lista" % id_passo)
	var palco := bruto as Array
	var atores: Array[Dictionary] = []
	if palco.is_empty():
		return {"ok": true, "atores": atores}
	var por_id := {}
	var geckos: Array[Dictionary] = []
	for i in palco.size():
		var item: Variant = palco[i]
		if not (item is Dictionary):
			return _erro("passo %s: ator %d nao e um objeto" % [id_passo, i])
		var ator := item as Dictionary
		var id := str(ator.get("id", ""))
		if id.is_empty() or typeof(ator.get("id")) != TYPE_STRING:
			return _erro("passo %s: ator %d sem id" % [id_passo, i])
		if por_id.has(id):
			return _erro("passo %s: id duplicado no palco: %s" % [id_passo, id])
		var eh_gecko := bool(ator.get("personagem", false))
		var descritor: Dictionary = {"ok": true, "ator": {}}
		if not eh_gecko:
			descritor = _item(id_passo, id, ator) if ator.has("sprite") else _plataforma(id_passo, id, ator)
		if not bool(descritor["ok"]):
			return descritor
		por_id[id] = ator
		atores.append(descritor["ator"] if not eh_gecko else {"id": id, "tipo": TIPO_GECKO})
		if eh_gecko:
			geckos.append(atores[atores.size() - 1])
	var vinculado := _vincular_itens(id_passo, atores)
	if not bool(vinculado["ok"]):
		return vinculado
	var marcado := _marcar_racha(id_passo, passo, atores)
	if not bool(marcado["ok"]):
		return marcado
	if geckos.size() != 1:
		return _erro("passo %s: o palco precisa de exatamente 1 gecko (tem %d)" % [id_passo, geckos.size()])
	var gecko := geckos[0]
	var bruto_gecko := por_id[gecko["id"]] as Dictionary
	var resolvido := _gecko(id_passo, bruto_gecko, atores)
	if not bool(resolvido["ok"]):
		return resolvido
	gecko.merge(resolvido["ator"], true)
	var ensinado := _marcar_muda_cor_e_pisca(id_passo, passo, atores, int(gecko["cor"]))
	if not bool(ensinado["ok"]):
		return ensinado
	return {"ok": true, "atores": atores}


## Ponto (centro x, topo y) do ator de id `alvo` num palco ja montado. `alvo` nulo/vazio ou fora do palco =
## `{"ok": false, "erro": "TutorialPalco: sem alvo ..."}`; nunca `(0, 0)`.
static func ponto_alvo(montado: Dictionary, alvo: Variant) -> Dictionary:
	if alvo == null or str(alvo).is_empty():
		return _erro("sem alvo: o passo nao pede alvo")
	for ator: Dictionary in montado.get("atores", []):
		if ator["id"] == str(alvo):
			return {"ok": true, "ponto": Vector2(float(ator["x"]), float(ator["y"]))}
	return _erro("sem alvo: id fora do palco: %s" % str(alvo))


## Atalho: monta o palco do passo e resolve o `alvo` dele.
static func ponto_do_passo(passo: Dictionary) -> Dictionary:
	var montado := montar(passo)
	if not bool(montado["ok"]):
		return montado
	return ponto_alvo(montado, passo.get("alvo", null))


## Cor do enum da familia de plataforma (inverso de `PlatformVisuais.FAMILIAS`); desconhecida = -1.
static func cor_da_familia(familia: String) -> int:
	for cor: int in PlatformVisuais.FAMILIAS:
		if PlatformVisuais.FAMILIAS[cor] == familia:
			return cor
	return -1


## Cor do enum da variante do gecko (nome minusculo da cor em `Enums.COLOR`, so as de `GeckoVariantes`); desconhecida = -1.
static func cor_da_variante(variante: String) -> int:
	for nome: String in Enums.COLOR.keys():
		if nome.to_lower() == variante:
			var cor: int = Enums.COLOR[nome]
			if GeckoVariantes.VARIANTES.has(cor):
				return cor
	return -1


static func _plataforma(id_passo: String, id: String, ator: Dictionary) -> Dictionary:
	var familia := str(ator.get("plataforma", ""))
	var cor := cor_da_familia(familia)
	if cor < 0:
		return _erro("passo %s: ator %s: familia de plataforma desconhecida: %s" % [id_passo, id, familia])
	for campo: String in ["x", "y", "w"]:
		if not _numero(ator.get(campo)):
			return _erro("passo %s: ator %s: campo %s ausente ou nao numerico" % [id_passo, id, campo])
	return {"ok": true, "ator": {
		"id": id, "tipo": TIPO_PLATAFORMA, "cor": cor,
		"x": float(ator["x"]), "y": float(ator["y"]), "w": float(ator["w"]), "racha": false,
	}}


## Tipo de power-up do item da esteira (inverso de `PowerUpDesenho.ITENS`, sem tabela paralela); desconhecido = `&""`.
static func tipo_do_item(item: String) -> StringName:
	for tipo: StringName in PowerUpDesenho.ITENS:
		if PowerUpDesenho.ITENS[tipo] == item:
			return tipo
	return &""


## Ator `sprite` (`export/<item>`): item de power-up em (x, y) do JSON. A plataforma de baixo entra em `_vincular_itens`.
static func _item(id_passo: String, id: String, ator: Dictionary) -> Dictionary:
	var sprite := str(ator.get("sprite", ""))
	var tipo := tipo_do_item(sprite.get_file())
	if tipo == &"":
		return _erro("passo %s: ator %s: sprite desconhecido: %s" % [id_passo, id, sprite])
	for campo: String in ["x", "y"]:
		if not _numero(ator.get(campo)):
			return _erro("passo %s: ator %s: campo %s ausente ou nao numerico" % [id_passo, id, campo])
	return {"ok": true, "ator": {
		"id": id, "tipo": TIPO_ITEM, "power_up": tipo, "x": float(ator["x"]), "y": float(ator["y"]), "plataforma": "",
	}}


## Prende cada item a plataforma imediatamente abaixo (x dentro da largura, topo mais proximo sob o item).
static func _vincular_itens(id_passo: String, atores: Array[Dictionary]) -> Dictionary:
	for item in atores:
		if item["tipo"] != TIPO_ITEM:
			continue
		var melhor := ""
		var menor := INF
		for plataforma in atores:
			if plataforma["tipo"] != TIPO_PLATAFORMA:
				continue
			var descida := float(plataforma["y"]) - float(item["y"])
			var dentro := absf(float(plataforma["x"]) - float(item["x"])) <= float(plataforma["w"]) / 2.0
			if dentro and descida >= 0.0 and descida < menor:
				menor = descida
				melhor = str(plataforma["id"])
		if melhor.is_empty():
			return _erro("passo %s: ator %s: item sem plataforma abaixo" % [id_passo, item["id"]])
		item["plataforma"] = melhor
	return {"ok": true}


## Passo `ensina: racha`: a plataforma de `alvo` racha (sem campo novo no JSON da esteira); outro passo nunca marca.
static func _marcar_racha(id_passo: String, passo: Dictionary, atores: Array[Dictionary]) -> Dictionary:
	if str(passo.get("ensina", "")) != "racha":
		return {"ok": true}
	var alvo: Variant = passo.get("alvo", null)
	if alvo != null:
		for ator in atores:
			if ator["id"] == str(alvo) and ator["tipo"] == TIPO_PLATAFORMA:
				ator["racha"] = true
				return {"ok": true}
	return _erro("passo %s: alvo da racha nao e plataforma do palco: %s" % [id_passo, str(alvo)])


## Passo `ensina: muda_cor`: a plataforma de `alvo` ganha `cicla` = `[cor da familia, cor do gecko]` (a ultima cor fica);
## `ensina: pisca`: ganha `pisca: true`. Outro passo nunca marca; sem `alvo` plataforma do palco = erro nomeado.
static func _marcar_muda_cor_e_pisca(id_passo: String, passo: Dictionary, atores: Array[Dictionary], cor_gecko: int) -> Dictionary:
	var ensina := str(passo.get("ensina", ""))
	if ensina != "muda_cor" and ensina != "pisca":
		return {"ok": true}
	var alvo: Variant = passo.get("alvo", null)
	if alvo != null:
		for ator in atores:
			if ator["id"] == str(alvo) and ator["tipo"] == TIPO_PLATAFORMA:
				if ensina == "muda_cor":
					ator["cicla"] = [int(ator["cor"]), cor_gecko]
				else:
					ator["pisca"] = true
				return {"ok": true}
	return _erro("passo %s: alvo do %s nao e plataforma do palco: %s" % [id_passo, ensina, str(alvo)])


static func _gecko(id_passo: String, ator: Dictionary, atores: Array[Dictionary]) -> Dictionary:
	var id := str(ator["id"])
	var variante := str(ator.get("variante", ""))
	var cor := cor_da_variante(variante)
	if cor < 0:
		return _erro("passo %s: ator %s: variante do gecko desconhecida: %s" % [id_passo, id, variante])
	var sobre := str(ator.get("sobre", ""))
	var base: Dictionary = {}
	for outro in atores:
		if outro["id"] == sobre and outro["tipo"] == TIPO_PLATAFORMA:
			base = outro
	if base.is_empty():
		return _erro("passo %s: ator %s: sobre aponta para id inexistente: %s" % [id_passo, id, sobre])
	var dx: Variant = ator.get("dx", 0)
	if not _numero(dx):
		return _erro("passo %s: ator %s: dx nao numerico" % [id_passo, id])
	return {"ok": true, "ator": {"cor": cor, "x": float(base["x"]) + float(dx), "y": float(base["y"])}}


static func _numero(valor: Variant) -> bool:
	return typeof(valor) == TYPE_INT or typeof(valor) == TYPE_FLOAT


static func _erro(mensagem: String) -> Dictionary:
	return {"ok": false, "erro": "TutorialPalco: %s" % mensagem}
