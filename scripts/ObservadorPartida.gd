class_name ObservadorPartida
extends RefCounted
# Acompanha UMA partida e anota por qual limiar cada estagio foi alcancado e quando cada mecanica apareceu na tela.
# So leitura: nao sorteia, nao conecta sinal e nao escreve em estado de jogo. O dono chama observar() a cada tick.

const LIMIAR_PONTOS: StringName = &"pontos"
const LIMIAR_TEMPO: StringName = &"tempo"
## Todas as mecanicas que podem ser anotadas (os nomes do registro de PlatformModifiers)
const MECANICAS_CONHECIDAS: Array[StringName] = [
	PlatformModifiers.PLATAFORMAS_MENORES,
	PlatformModifiers.PLATAFORMAS_QUE_CAEM,
	PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR,
	PlatformModifiers.SPEED_POR_LINHA,
	PlatformModifiers.MOVIMENTO_SENO,
	PlatformModifiers.MOVIMENTO_VAI_E_VEM,
	PlatformModifiers.PLATAFORMAS_QUE_PISCAM,
]

## Indice do estagio (>= 1; o 0 nao tem limiar) -> {"limiar": StringName, "pontos": int, "segundos": float}
var estagios: Dictionary = {}
## Nome da mecanica (PlatformModifiers) -> {"segundos": float, "pontos": int} da 1a vez em que apareceu
var mecanicas: Dictionary = {}

var _curva: DifficultyCurve


func _init(curva: DifficultyCurve) -> void:
	_curva = curva


## `pontos` negativos (a Stage inicia em -1) contam como 0; `segundos` = relogio da partida; `plataformas` = as vivas
## (Global.platforms). Fora de partida iniciada nada e anotado.
func observar(pontos: int, segundos: float, plataformas: Array) -> void:
	if not Global.is_iniciado():
		return
	var pontos_validos: int = maxi(pontos, 0)
	_observar_estagios(pontos_validos, segundos)
	if not todas_mecanicas_vistas():
		_observar_mecanicas(pontos_validos, segundos, plataformas)


## Nada mais a descobrir nas plataformas: so os estagios seguem sendo observados
func todas_mecanicas_vistas() -> bool:
	return MECANICAS_CONHECIDAS.all(func(nome: StringName) -> bool: return mecanicas.has(nome))


# Salto de varios estagios anota todos com o mesmo instante. O limiar e por estagio: `pontos` se o canal dos pontos ja
# chega ao progresso_inicio dele (inclusive no empate com o tempo), senao `tempo`.
func _observar_estagios(pontos: int, segundos: float) -> void:
	var alcancado: int = _curva.indice_estagio(_curva.progresso(pontos, segundos))
	var por_pontos: float = _curva.progresso(pontos, 0.0)
	for indice in range(1, alcancado + 1):
		if estagios.has(indice):
			continue
		var pelos_pontos: bool = por_pontos >= _curva.estagios[indice].progresso_inicio
		var limiar: StringName = LIMIAR_PONTOS if pelos_pontos else LIMIAR_TEMPO
		estagios[indice] = {"limiar": limiar, "pontos": pontos, "segundos": segundos}


func _observar_mecanicas(pontos: int, segundos: float, plataformas: Array) -> void:
	for plataforma in plataformas:
		if not _conta(plataforma):
			continue
		var nomes: Array[StringName] = plataforma.mecanicas_com_efeito()
		# Speed por linha e informacao da linha, nao da plataforma
		var linha: Node = plataforma.get_parent()
		if linha.has_method(&"tem_speed_variada") and linha.tem_speed_variada():
			nomes.append(PlatformModifiers.SPEED_POR_LINHA)
		for nome in nomes:
			if not mecanicas.has(nome):
				mecanicas[nome] = {"segundos": segundos, "pontos": pontos}


# Plataforma viva, fora do palco da aula e dentro da area visivel
func _conta(plataforma: Platform) -> bool:
	if not is_instance_valid(plataforma) or not plataforma.is_inside_tree():
		return false
	if plataforma.has_meta(PalcoDaAula.META_ID):
		return false
	var area := Rect2(Vector2.ZERO, VisibleArea.visible_size(plataforma.get_viewport()))
	return area.intersects(plataforma.retangulo_na_tela())
