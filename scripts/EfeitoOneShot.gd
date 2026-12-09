class_name EfeitoOneShot
extends Sprite2D
## Efeito visual de uma passada (poeira, salto, brilho, recorde; respingo sem consumidor; f748 T1): toca o clipe `play` da folha da
## esteira uma vez numa posicao do mundo e se libera no fim. Generico: nao conhece gecko, pouso nem Stage.
## Quem dispara passa o container (o no `Efeitos` da Stage); o efeito nunca e filho do Player nem da Platform.
## O quadro avanca por `_process` (duracoes do JSON, em ms) e para com a arvore pausada. O pool e o teto de efeitos
## vivos no container (`LIMITE_VIVOS`): o disparo acima do teto e descartado, nunca um 13o no. Excecao (f774 T3): os brilhos da
## pocao (`disparar_reservado`) ficam fora dessa conta, com teto proprio de quem dispara (`PocaoBrilhos`).

const PASTA := "res://assets/efeitos"
const CLIPE := &"play"
const LIMITE_VIVOS := 12

## Cache de {"frames": SpriteFrames, "pivo": Vector2} por `<pasta>/<nome>`; so sucesso entra.
static var _cache: Dictionary = {}
## Seam de teste (Callable(texto: String)); vazio em producao = `push_error`.
static var sink_erro: Callable = Callable()

var _frames: SpriteFrames = null
var _quadro: int = 0
var _acumulado_ms: float = 0.0
var _terminou: bool = false
## f797 T3: alvo cujo deslocamento em x o efeito acompanha (plataforma movel); null = fixo no mundo.
var _alvo: Node2D = null
var _x_anterior: float = 0.0
## f774 T3: alvo cuja posicao (x e y) o efeito acompanha, a `_deslocamento` dele; null = nao segue.
var _alvo_xy: Node2D = null
var _deslocamento: Vector2 = Vector2.ZERO
## f774 T3: fora do teto `LIMITE_VIVOS` (ver `disparar_reservado`).
var _reservado: bool = false


## Cria o efeito `nome` em `posicao` (global) dentro de `container`. Devolve o no, ou null quando a folha falha
## (push_error, nada na tela) ou o teto de vivos foi atingido (descartado).
static func disparar(container: Node, nome: String, posicao: Vector2, pasta: String = PASTA) -> EfeitoOneShot:
	if container == null or not is_instance_valid(container):
		return null
	if vivos(container) >= LIMITE_VIVOS:
		return null
	return _criar(container, nome, posicao, pasta, false)


## f774 T3: igual a `disparar`, mas o efeito nao conta no teto `LIMITE_VIVOS` (nem entra em `vivos`): o brilho da pocao
## tem teto proprio (quem dispara limita) e nunca come a vaga da poeira/brilho do pouso. Nao confere o teto.
static func disparar_reservado(container: Node, nome: String, posicao: Vector2, pasta: String = PASTA) -> EfeitoOneShot:
	if container == null or not is_instance_valid(container):
		return null
	return _criar(container, nome, posicao, pasta, true)


static func _criar(container: Node, nome: String, posicao: Vector2, pasta: String, reservado: bool) -> EfeitoOneShot:
	var dados := _carregar(nome, pasta)
	if dados.is_empty():
		return null
	var efeito := EfeitoOneShot.new()
	efeito._reservado = reservado
	efeito._frames = dados["frames"] as SpriteFrames
	efeito.centered = false
	# Origem do quadro (pivo do JSON) cai na posicao pedida
	efeito.offset = -(dados["pivo"] as Vector2)
	efeito.texture = efeito._frames.get_frame_texture(CLIPE, 0)
	container.add_child(efeito)
	efeito.global_position = posicao
	return efeito


## Efeitos ainda em curso no container (os ja marcados para liberar e os reservados da pocao nao contam).
static func vivos(container: Node) -> int:
	var total := 0
	for filho in container.get_children():
		if filho is EfeitoOneShot and not filho.is_queued_for_deletion() and not filho._reservado:
			total += 1
	return total


## Falha de leitura: `push_error`. `sink_erro` (valido) recebe a mensagem no lugar: seam de teste, porque a linha
## `ERROR:` da engine reprova o `.verify.mjs` mesmo quando o GUT a espera.
static func _erro(mensagem: String) -> void:
	var texto := "EfeitoOneShot: %s" % mensagem
	if sink_erro.is_valid():
		sink_erro.call(texto)
	else:
		push_error(texto)


static func _carregar(nome: String, pasta: String) -> Dictionary:
	var chave := "%s/%s" % [pasta, nome]
	if _cache.has(chave):
		return _cache[chave] as Dictionary
	var base := "%s/%s" % [chave, nome]
	var r := SheetLoader.carregar(base + ".json", base + ".png")
	if not bool(r["ok"]):
		_erro(String(r["erro"]))
		return {}
	var frames := r["frames"] as SpriteFrames
	if not frames.has_animation(CLIPE) or frames.get_frame_count(CLIPE) == 0:
		_erro("%s sem o clipe 'play'" % chave)
		return {}
	var dados := {"frames": frames, "pivo": _pivo(base + ".json")}
	_cache[chave] = dados
	return dados


## Pivo do quadro em `spritekiln.pivot` do JSON; ausente = canto do quadro (0,0).
static func _pivo(caminho_json: String) -> Vector2:
	var json := JSON.new()
	json.parse(FileAccess.get_file_as_string(caminho_json))
	var dados: Dictionary = json.data as Dictionary
	var extra: Variant = dados.get("spritekiln")
	if extra is Dictionary:
		var pivo: Variant = (extra as Dictionary).get("pivot")
		if pivo is Dictionary:
			return Vector2(float((pivo as Dictionary).get("x", 0.0)), float((pivo as Dictionary).get("y", 0.0)))
	return Vector2.ZERO


func quadro_atual() -> int:
	return _quadro


## f797 T3: o efeito acompanha so o deslocamento em x de `alvo` (delta por posicao anterior, nunca velocidade; o y fica
## no mundo). Alvo null/liberado = nao segue. Alvo liberado no meio do clipe: para de seguir e termina parado.
func seguir_x(alvo: Node2D) -> void:
	if alvo == null or not is_instance_valid(alvo) or alvo.is_queued_for_deletion():
		_alvo = null
		return
	_alvo = alvo
	_x_anterior = alvo.global_position.x


func _acompanhar_alvo() -> void:
	if _alvo == null:
		return
	if not is_instance_valid(_alvo) or _alvo.is_queued_for_deletion():
		_alvo = null
		return
	var x_atual: float = _alvo.global_position.x
	global_position.x += x_atual - _x_anterior
	_x_anterior = x_atual


## f774 T3: o efeito acompanha x e y de `alvo` a `deslocamento` dele. Posicao ABSOLUTA (alvo + deslocamento) a cada
## quadro, nunca delta: a rolagem da Stage move o container (`_acompanhar_rolagem_dos_efeitos`) e um delta somaria
## o scroll duas vezes. Alvo null/liberado = nao segue; liberado no meio do clipe: para onde estava e termina.
func seguir(alvo: Node2D, deslocamento: Vector2 = Vector2.ZERO) -> void:
	if alvo == null or not is_instance_valid(alvo) or alvo.is_queued_for_deletion():
		_alvo_xy = null
		return
	_alvo_xy = alvo
	_deslocamento = deslocamento
	global_position = alvo.global_position + deslocamento


func _acompanhar_alvo_xy() -> void:
	if _alvo_xy == null:
		return
	if not is_instance_valid(_alvo_xy) or _alvo_xy.is_queued_for_deletion():
		_alvo_xy = null
		return
	global_position = _alvo_xy.global_position + _deslocamento


## Duracao do quadro `i` em ms (frame_duration relativo / velocidade, como a esteira grava).
func duracao_ms(i: int) -> float:
	return _frames.get_frame_duration(CLIPE, i) / _frames.get_animation_speed(CLIPE) * 1000.0


func _process(delta: float) -> void:
	if _terminou or _frames == null:
		return
	if is_inside_tree() and get_tree().paused:
		return
	_acompanhar_alvo()
	_acompanhar_alvo_xy()
	_acumulado_ms += delta * 1000.0
	while _acumulado_ms >= duracao_ms(_quadro):
		_acumulado_ms -= duracao_ms(_quadro)
		if _quadro + 1 >= _frames.get_frame_count(CLIPE):
			_terminou = true
			queue_free()
			return
		_quadro += 1
		texture = _frames.get_frame_texture(CLIPE, _quadro)
