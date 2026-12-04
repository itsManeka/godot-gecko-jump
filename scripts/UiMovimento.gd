class_name UiMovimento
extends RefCounted
## Movimento do kit como dado (f750 T6): tweens dos botoes e das telas lidos do bloco `movimento` do `ui.json`
## (via `UiKit.movimento()`). Toda duracao e deslocamento vem do JSON; nenhum numero e copiado para constante.
## Deslocamento sempre em pixel inteiro (posicao de `Control`, nunca `scale`), e todo tween termina no repouso.
## Cada metodo devolve o `Tween` (do proprio no) ou null se o no nao esta na arvore.

var _mov: Dictionary = {}


## `kit` null = kit padrao do jogo. Kit com falha (`ok == false`) deixa o movimento vazio (`pronto()` falso).
func _init(kit: UiKit = null) -> void:
	var k := kit if kit != null else UiKit.padrao()
	if k.ok:
		_mov = k.movimento()


func pronto() -> bool:
	return not _mov.is_empty()


## Valor inteiro do JSON (`ms("solta", "ms")`, `ms("aperta", "segura_ms")`...). Chave ausente falha alto.
func ms(bloco: String, chave: String) -> int:
	return int((_mov[bloco] as Dictionary)[chave])


## Deslocamento em px do JSON (`entra_tela.px`, `solta.passa`, `recorde.vezes`).
func px(bloco: String, chave: String) -> int:
	return int((_mov[bloco] as Dictionary)[chave])


## Passos de `pop.px`, em px inteiros.
func passos_pop() -> Array[int]:
	var saida: Array[int] = []
	for v: Variant in ((_mov["pop"] as Dictionary)["px"] as Array):
		saida.append(int(v))
	return saida


## Pressao do botao: o rotulo desce `desce_px` (`UiKit.rotulo_desce`) na hora e fica `aperta.segura_ms`.
func aperta(rotulo: Control, desce_px: int) -> Tween:
	if rotulo == null or not rotulo.is_inside_tree():
		return null
	_y(rotulo, rotulo.position.y + desce_px)
	var t := rotulo.create_tween()
	t.tween_interval(ms("aperta", "segura_ms") / 1000.0)
	return t


## Soltura: passa `solta.passa` px acima do repouso por `solta.ms` e assenta em `repouso_y`.
func solta(rotulo: Control, repouso_y: float) -> Tween:
	if rotulo == null or not rotulo.is_inside_tree():
		return null
	_y(rotulo, repouso_y - px("solta", "passa"))
	var t := rotulo.create_tween()
	t.tween_interval(ms("solta", "ms") / 1000.0)
	t.tween_callback(_y.bind(rotulo, repouso_y))
	return t


## Entrada de tela: parte `entra_tela.px` px abaixo do repouso e sobe a ele em `entra_tela.ms`, a passos de 1 px.
func entra_tela(no: Control) -> Tween:
	if no == null or not no.is_inside_tree():
		return null
	var repouso := no.position.y
	var dist := float(px("entra_tela", "px"))
	_y(no, repouso + dist)
	var t := no.create_tween()
	t.tween_method(
		func(f: float) -> void: _y(no, repouso + float(roundi(dist * (1.0 - f)))), 0.0, 1.0, ms("entra_tela", "ms") / 1000.0
	)
	return t


## Saida de tela: some (alfa 0) em `sai_tela.ms`.
func sai_tela(no: Control) -> Tween:
	if no == null or not no.is_inside_tree():
		return null
	var t := no.create_tween()
	t.tween_property(no, "modulate:a", 0.0, ms("sai_tela", "ms") / 1000.0)
	return t


## Pop: aplica `pop.px` em sequencia (deslocamento sobre o repouso), dividindo `pop.ms` em partes iguais; o ultimo
## passo do JSON e 0 (volta ao repouso).
func pop(no: Control) -> Tween:
	if no == null or not no.is_inside_tree():
		return null
	var repouso := no.position.y
	var passos := passos_pop()
	var fatia := ms("pop", "ms") / 1000.0 / passos.size()
	_y(no, repouso + passos[0])
	var t := no.create_tween()
	for i in range(1, passos.size()):
		t.tween_interval(fatia)
		t.tween_callback(_y.bind(no, repouso + passos[i]))
	t.tween_interval(fatia)
	return t


## Recorde: pisca `recorde.vezes` vezes, cada uma `recorde.pisca_ms` apagado e `pisca_ms` aceso; termina visivel.
func recorde(no: Control) -> Tween:
	if no == null or not no.is_inside_tree():
		return null
	var meio := ms("recorde", "pisca_ms") / 1000.0
	var t := no.create_tween()
	for i in px("recorde", "vezes"):
		t.tween_callback(_visivel.bind(no, false))
		t.tween_interval(meio)
		t.tween_callback(_visivel.bind(no, true))
		t.tween_interval(meio)
	return t


static func _y(no: Control, y: float) -> void:
	if is_instance_valid(no):
		no.position = Vector2(no.position.x, y)


static func _visivel(no: Control, valor: bool) -> void:
	if is_instance_valid(no):
		no.visible = valor
