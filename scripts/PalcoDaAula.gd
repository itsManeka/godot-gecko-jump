class_name PalcoDaAula
extends RefCounted
## f769 T7: palco da aula extraido do `Stage.gd` (f754 T20/T24, f777 T1). Suspende o mundo real (ScrollLevel + Global.platforms),
## instancia as plataformas dos descritores de `TutorialPalco` num no proprio (`PalcoAula`, filho da Stage) e posiciona o
## gecko; `restaurar` devolve tudo como estava. Nao e o construtor de descritores (esse e `TutorialPalco`, intocado) nem o
## runner da aula (que fica na Stage). Le e escreve na Stage so o que ja era dela: `player`, `points`, `pointslabel`,
## `_ultima_plataforma`, `_pousos_seguidos` e a publicacao de estado. A Stage mantem a API publica e as constantes
## `*_PALCO_S`, delegando para ca.

const PLATAFORMA_CENA: PackedScene = preload("res://scenes/Platform.tscn")
const NO: String = "PalcoAula"
# f756 #67: meta com o `id` do descritor em cada plataforma do palco (a seta da aula e a conclusao do passo falam por id)
const META_ID: StringName = &"id_palco"
# f754 T24: atraso (s) da plataforma que racha do palco (`ui.yaml`: "cai 1 s depois do pouso"); o palco nao tem DifficultySnapshot
const ATRASO_RACHA_S: float = 1.0
# f777 T1: plataforma que muda de cor / pisca no palco; valores do estagio final de `ressources/curva_dificuldade.tres`
# (um teste os trava contra o `.tres`). A fase fixa do pisca (2.0 s) a deixa visivel por 1.0 s (aviso nos ultimos 0.6 s) antes de sumir.
const PERIODO_CICLO_S: float = 3.0
const DURACAO_VISIVEL_S: float = 3.0
const DURACAO_INVISIVEL_S: float = 1.2
const AVISO_PISCA_S: float = 0.6
const FASE_PISCA_S: float = 2.0

# Mundo real suspenso = ha palco
var suspenso: bool = false
var no: Node2D = null
# Plataforma sob o gecko no palco (alvo da queda) e a cor da variante dele (a queda nao troca a cor por a da base)
var base: Platform = null
var cor_gecko: int = -1
# Plataforma em que a ultima queda reposicionou o gecko (null = nenhuma desde a montagem)
var reposto_em: Platform = null
# Estado do mundo no instante da suspensao (plataformas, gecko, pontos, ultima plataforma pisada)
var mundo_salvo: Dictionary = {}

var _stage: Node2D = null
# Plataformas que racham do palco montado (a quebrada se libera: o palco so a ve por esta lista)
var _rachas: Array = []


func _init(stage: Node2D) -> void:
	_stage = stage


## Monta o palco de um passo a partir dos descritores de `TutorialPalco.montar(passo)["atores"]`. Na 1a vez suspende o
## mundo real (guarda o estado dele); numa chamada com palco ja montado libera o palco anterior e monta o novo, sem tocar o
## mundo guardado. `{"ok": true}` ou `{"ok": false, "erro": ...}` (sem gecko, sem plataforma sob ele: nada muda).
func montar(descritores: Array) -> Dictionary:
	var gecko: Dictionary = {}
	for descritor in descritores:
		if descritor is Dictionary and descritor.get("tipo") == TutorialPalco.TIPO_GECKO:
			gecko = descritor
	if gecko.is_empty():
		return {"ok": false, "erro": "Stage.montar_palco: descritores sem gecko"}
	var indice_base: int = _indice_da_base(descritores, gecko)
	if indice_base < 0:
		return {"ok": false, "erro": "Stage.montar_palco: nenhuma plataforma sob o gecko"}
	var scroll_level: ScrollLevel = _stage.get_node_or_null("ScrollLevel") as ScrollLevel
	if not suspenso:
		_suspender_mundo(scroll_level)
	else:
		_liberar()
	# Cada palco comeca a contar os pousos do zero (os 3 do `subir` nao herdam o do `cor` nem o do `troca`)
	_stage.zerar_pousos_seguidos()
	reposto_em = null
	_rachas = []
	no = Node2D.new()
	no.name = NO
	_stage.add_child(no)
	# Atras do gecko (o container dele e o irmao seguinte): as plataformas do palco nao cobrem o personagem
	_stage.move_child(no, _stage.player.get_parent().get_index())
	var plataformas: Array[Platform] = []
	for descritor in descritores:
		if descritor is Dictionary and descritor.get("tipo") == TutorialPalco.TIPO_PLATAFORMA:
			plataformas.append(_montar_plataforma(descritor, _item_da_plataforma(descritores, str(descritor.get("id", "")))))
	base = plataformas[indice_base]
	cor_gecko = int(gecko["cor"])
	_posicionar_gecko(float(gecko["x"]))
	return {"ok": true}


## Libera so o palco (o mundo real continua suspenso ate `restaurar`)
func desmontar() -> void:
	_liberar()


## Fim da aula: libera o palco e religa o mundo real exatamente como estava na suspensao, com o gecko de volta na posicao e
## cor dela (velocidade 0), os pontos do instante e a sequencia de pousos zerada.
func restaurar() -> void:
	if not suspenso:
		return
	_liberar()
	var plataformas: Array = []
	for plataforma in mundo_salvo["plataformas"]:
		if is_instance_valid(plataforma):
			plataformas.append(plataforma)
	Global.platforms = plataformas
	var scroll_level: ScrollLevel = _stage.get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level != null:
		scroll_level.retomar()
	suspenso = false
	_restaurar_gecko()
	_stage.points = int(mundo_salvo["pontos"])
	_stage.pointslabel.text = str(mundo_salvo["texto_pontos"])
	_stage._ultima_plataforma = mundo_salvo["ultima_plataforma"] if is_instance_valid(mundo_salvo["ultima_plataforma"]) else null
	_stage.zerar_pousos_seguidos()
	mundo_salvo = {}
	_stage._republicar_estado()


## Queda no palco (regra Zen) leva o gecko a ultima plataforma do palco que ele pisou ou, sem pouso ainda, a base dele. Sobre
## a base ele mantem a cor da variante (a base pode ser de outra cor, como o `troca`) e ela segue solida.
func reposicionar(body) -> bool:
	var alvo: Platform = _alvo_solido()
	if alvo == null:
		return false
	reposto_em = alvo
	var cor: int = cor_gecko if alvo == base else int(alvo.color)
	body.reaparecer_sobre(alvo, cor)
	if alvo == base:
		alvo.shape.disabled = false
	_stage._publicar_estado(GameState.STATE_PLAYING, true)
	return true


# Indice (entre as plataformas, na ordem dos descritores) da que esta sob o gecko: mesmo topo e x dentro da largura; -1 sem
func _indice_da_base(descritores: Array, gecko: Dictionary) -> int:
	var indice: int = -1
	for descritor in descritores:
		if not (descritor is Dictionary and descritor.get("tipo") == TutorialPalco.TIPO_PLATAFORMA):
			continue
		indice += 1
		var mesmo_topo: bool = is_equal_approx(float(descritor["y"]), float(gecko["y"]))
		var dentro: bool = absf(float(descritor["x"]) - float(gecko["x"])) <= float(descritor["w"]) / 2.0
		if mesmo_topo and dentro:
			return indice
	return -1


# Suspende o mundo real: guarda o que a aula nao pode alterar e tira as plataformas dele de Global.platforms
func _suspender_mundo(scroll_level: ScrollLevel) -> void:
	var player = _stage.player
	mundo_salvo = {
		"plataformas": Global.platforms,
		"posicao": player.global_position,
		"cor": int(player.color),
		"plataforma_do_gecko": player.actual_platform,
		"pode_trocar_cor": player.can_change_color,
		"no_chao": player.on_ground,
		"pulando": player.jumping,
		"guarda_reaparecimento": player._guarda_reaparecimento,
		"pontos": _stage.points,
		"texto_pontos": _stage.pointslabel.text,
		"ultima_plataforma": _stage._ultima_plataforma,
	}
	Global.platforms = []
	if scroll_level != null:
		scroll_level.suspender()
	suspenso = true


# Instancia uma plataforma do palco (velocidade 0, cor e largura do descritor) com o TOPO da colisao em `y` e o centro em `x`
func _montar_plataforma(descritor: Dictionary, item: StringName = &"") -> Platform:
	var plataforma: Platform = PLATAFORMA_CENA.instantiate()
	plataforma.set_color(int(descritor["cor"]))
	# Item e racha antes do add_child (o icone se posiciona no _ready); a racha do palco cai apos um atraso fixo: sem snapshot
	plataforma.definir_power_up(item)
	if bool(descritor.get("racha", false)):
		var racha := PlatformCrumble.new()
		racha.atraso_fixo = ATRASO_RACHA_S
		plataforma.acrescentar_modificador(racha)
		_rachas.append(plataforma)
	# f777 T1: muda de cor / pisca do palco, deterministicos (sequencia e fase fixas; rng local so para o `iniciar`, nunca o global)
	var cicla: Array = descritor.get("cicla", [])
	if not cicla.is_empty():
		var ciclo := PlatformColorCycle.new()
		ciclo.iniciar(int(cicla[0]), PERIODO_CICLO_S, RandomNumberGenerator.new())
		ciclo.definir_sequencia(cicla)
		plataforma.acrescentar_modificador(ciclo)
	if bool(descritor.get("pisca", false)):
		var pisca := PlatformBlink.new()
		pisca.iniciar(RandomNumberGenerator.new(), DURACAO_VISIVEL_S, DURACAO_INVISIVEL_S, AVISO_PISCA_S)
		pisca.definir_fase(FASE_PISCA_S)
		plataforma.acrescentar_modificador(pisca)
	plataforma.set_meta(META_ID, str(descritor.get("id", "")))
	no.add_child(plataforma)
	plataforma.set_largura(float(descritor["w"]))
	plataforma.global_position = Vector2(float(descritor["x"]), float(descritor["y"]))
	plataforma.global_position.y += float(descritor["y"]) - plataforma.topo_global()
	return plataforma


# Tipo de power-up do item (descritor `item` de `TutorialPalco`) preso a plataforma `id_plataforma`; &"" = nenhum
func _item_da_plataforma(descritores: Array, id_plataforma: String) -> StringName:
	for descritor in descritores:
		if descritor is Dictionary and descritor.get("tipo") == TutorialPalco.TIPO_ITEM and descritor.get("plataforma") == id_plataforma:
			return descritor["power_up"]
	return &""


# Gecko sobre a base do palco com a cor da variante e velocidade 0. E teleporte, nao pouso (`reaparecer_sobre`: sem ponto, sem
# `pousou_na_cor`); a base fica solida mesmo com cor diferente da do gecko (a plataforma do pouso nunca e reavaliada).
func _posicionar_gecko(x: float) -> void:
	var player = _stage.player
	player.reaparecer_sobre(base, cor_gecko)
	player.global_position = Vector2(x, player.global_position.y)
	base.shape.disabled = false
	_stage._publicar_estado(GameState.STATE_PLAYING, true)


# Libera as plataformas do palco (e o no dele); o mundo real segue como esta
func _liberar() -> void:
	_stage.player.actual_platform = null
	_stage.player.sem_pousou_na_cor_em = null
	_stage.player.so_pousou_na_cor_em.clear()
	reposto_em = null
	_rachas = []
	base = null
	if no != null and is_instance_valid(no):
		# remove_child dispara o _exit_tree das plataformas na hora: saem de Global.platforms sem esperar o queue_free
		_stage.remove_child(no)
		no.queue_free()
	no = null


# Gecko como no instante da suspensao: posicao, cor (reavalia a colisao das plataformas do mundo), plataforma e estado de chao
func _restaurar_gecko() -> void:
	var player = _stage.player
	var plataforma: Variant = mundo_salvo["plataforma_do_gecko"]
	player.actual_platform = plataforma if is_instance_valid(plataforma) else null
	player.velocity = Vector2.ZERO
	player.global_position = mundo_salvo["posicao"]
	player.set_color(int(mundo_salvo["cor"]))
	player.can_change_color = bool(mundo_salvo["pode_trocar_cor"])
	player.on_ground = bool(mundo_salvo["no_chao"])
	player.jumping = bool(mundo_salvo["pulando"])
	player._guarda_reaparecimento = bool(mundo_salvo["guarda_reaparecimento"])


# Alvo da queda no palco: a ultima plataforma pisada, senao a base, senao qualquer do palco; so as que nao racharam (a racha
# desmoronada ou em contagem nunca recebe o gecko) e nunca o vazio. null = palco sem plataforma solida.
func _alvo_solido() -> Platform:
	var ultima: Variant = _stage._ultima_plataforma
	if is_instance_valid(ultima) and ultima.get_parent() == no and _solido(ultima):
		return ultima as Platform
	var plataforma_base: Variant = base
	if is_instance_valid(plataforma_base) and _solido(plataforma_base):
		return plataforma_base as Platform
	if no != null and is_instance_valid(no):
		for filho in no.get_children():
			if filho is Platform and _solido(filho):
				return filho as Platform
	return null


## Id do descritor da plataforma do palco ("" = nao e do palco)
func id_de(plataforma: Variant) -> String:
	if plataforma is Platform and is_instance_valid(plataforma):
		return str((plataforma as Platform).get_meta(META_ID, ""))
	return ""


## Plataformas do palco (no proprio do palco) de ids em `ids`
func plataformas_de_ids(ids: Array) -> Array[Platform]:
	var achadas: Array[Platform] = []
	if no == null or not is_instance_valid(no):
		return achadas
	for filho in no.get_children():
		if filho is Platform and ids.has(id_de(filho)):
			achadas.append(filho as Platform)
	return achadas


## Plataformas do palco com o menor topo (a linha de cima: onde o passo `subir` conclui)
func plataformas_da_linha_de_cima() -> Array[Platform]:
	var achadas: Array[Platform] = []
	if no == null or not is_instance_valid(no):
		return achadas
	var menor: float = INF
	for filho in no.get_children():
		if filho is Platform:
			menor = minf(menor, (filho as Platform).topo_global())
	for filho in no.get_children():
		if filho is Platform and is_equal_approx((filho as Platform).topo_global(), menor):
			achadas.append(filho as Platform)
	return achadas


## Linhas do palco, de baixo para cima (maior topo primeiro): cada linha e o conjunto de plataformas de mesmo topo (a 1a e a
## do chao). A seta da aula `subir` segue a cor do gecko pela linha acima da plataforma pousada.
func linhas() -> Array:
	var topos: Array[float] = []
	if no == null or not is_instance_valid(no):
		return []
	for filho in no.get_children():
		if not filho is Platform:
			continue
		var topo: float = (filho as Platform).topo_global()
		var achado: bool = false
		for existente in topos:
			if is_equal_approx(existente, topo):
				achado = true
		if not achado:
			topos.append(topo)
	topos.sort()
	topos.reverse()
	var resultado: Array = []
	for topo in topos:
		var linha: Array[Platform] = []
		for filho in no.get_children():
			if filho is Platform and is_equal_approx((filho as Platform).topo_global(), topo):
				linha.append(filho as Platform)
		resultado.append(linha)
	return resultado


## y global do topo do icone do item preso a plataforma `id_plataforma` (o que o jogador ve; o descritor traz o y da esteira,
## que o jogo desloca ao apoiar o icone na superficie da plataforma). NAN sem item.
func topo_do_item(id_plataforma: String) -> float:
	for plataforma in plataformas_de_ids([id_plataforma]):
		var icone := plataforma.icone_power_up
		if icone != null and is_instance_valid(icone):
			return icone.global_position.y - PowerUpIcone.LADO_PX / 2.0
	return NAN


## A racha do palco ja quebrou ou esta quebrando: a queda depois disso deixa o passo sem como ser cumprido (o gecko volta a base)
func racha_comprometida() -> bool:
	# A racha que quebrou por completo sai do palco (libera-se): por isso guarda-se a referencia e "liberada" tambem vale
	for racha: Variant in _rachas:
		if not is_instance_valid(racha) or (racha as Platform).desmoronada or (racha as Platform).esta_desmoronando():
			return true
	return false


func _solido(plataforma: Platform) -> bool:
	return not plataforma.desmoronada and not plataforma.esta_desmoronando() and not plataforma.esta_pisca_oculta()
