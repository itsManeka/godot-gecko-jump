class_name TutorialRunner
extends RefCounted
## Maquina de passos do tutorial (f753 T3, ADR 0019). Puro: sem Node/Control, sem `Global`. Recebe o dicionario de um
## roteiro (ja validado por `TutorialDados`) e consome eventos de jogo (`StringName`).
##
## Passo ativa quando chega o `quando` e conclui quando chega o `conclui`. Ao concluir, o runner emite para si o
## sintetico `passo_anterior`, que ativa o proximo passo do `guiado` (quando = `passo_anterior`). `dica` tem 1 passo:
## ativa na 1a chegada do `quando`, conclui no `conclui` e nao reativa. Evento desconhecido, fora de ordem ou o proprio
## `passo_anterior` vindo de fora e ignorado sem erro: so o runner emite `passo_anterior`.

const EVENTO_PASSO_ANTERIOR := &"passo_anterior"

var _passos: Array = []
var _indice: int = 0  # passo que ativa (se !_ativo) ou esta ativo (se _ativo)
var _ativo: bool = false
var _concluido: bool = false
var _erro: String = ""


## Carrega o roteiro. Devolve `{"ok": true}` ou `{"ok": false, "erro": String}` (mensagem de `TutorialDados`); com erro
## o runner fica fechado e ignora todo evento.
func configurar(dados: Variant) -> Dictionary:
	_passos = []
	_indice = 0
	_ativo = false
	_concluido = false
	var r := TutorialDados.validar(dados)
	if not r["ok"]:
		_erro = str(r["erro"])
		return r
	_erro = ""
	_passos = (r["dados"] as Dictionary)["passos"] as Array
	return {"ok": true}


## Consome um evento de jogo.
func consumir(evento: StringName) -> void:
	if _passos.is_empty() or _concluido or evento == EVENTO_PASSO_ANTERIOR:
		return
	var passo := _passos[_indice] as Dictionary
	if _ativo:
		if str(passo["conclui"]) == String(evento):
			_concluir()
	elif str(passo["quando"]) == String(evento):
		_ativo = true


func _concluir() -> void:
	_ativo = false
	_indice += 1
	if _indice >= _passos.size():
		_concluido = true
		return
	# sintetico `passo_anterior`: ativa o proximo passo que espera por ele
	if str((_passos[_indice] as Dictionary)["quando"]) == String(EVENTO_PASSO_ANTERIOR):
		_ativo = true


## Ha um passo ativo (aula/dica aberta).
func aberto() -> bool:
	return _ativo


## Ultimo passo concluido: o roteiro acabou.
func concluido() -> bool:
	return _concluido


## Mensagem do ultimo `configurar` que falhou ("" = ok).
func erro() -> String:
	return _erro


## Passo ativo: `{id, ensina, texto, alvo, alvos, nos, gestos, palco}` do JSON crus (`ensina` e lido por `TutorialPalco`
## para marcar a plataforma que racha, vazio quando omitido; `alvo` pode ser null; `nos`, `gestos` e
## `palco` sao listas, vazias quando o passo omite o campo), ou `{}` sem passo ativo. Sem `Control`: quem apresenta e
## `TutorialPassoDados`.
func passo_ativo() -> Dictionary:
	if not _ativo:
		return {}
	var passo := _passos[_indice] as Dictionary
	return {
		"id": passo["id"],
		"ensina": passo.get("ensina", ""),
		"texto": passo.get("texto", ""),
		"alvo": passo.get("alvo"),
		"alvos": passo.get("alvos", []),
		"nos": passo.get("nos", []),
		"gestos": passo.get("gestos", []),
		"palco": passo.get("palco", []),
	}
