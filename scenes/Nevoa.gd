class_name Nevoa
extends CanvasLayer

# Nuvem da base (f619 T2/T6, refeita na f749 T4): CanvasLayer na mesma layer do Fundo (abaixo do mundo), criado pela Stage
# logo depois dele (a ordem da arvore a poe acima do fundo); fica atras de plataformas, gecko, TouchHint, level_up_frame,
# HUD e pausa (decisao do dono no gate T5). So desenho, todo Control com mouse_filter IGNORE (o toque passa).
# Faixas ancoradas em y = H e sobrepostas na mesma faixa de altura fixa (composicao da esteira, cena.py Base): cada faixa
# e uma textura repetida na horizontal que desliza na propria velocidade; velocidade, altura e periodo vem do JSON da base
# (FundoBiomas.base()), a tinta e a do bioma `bioma` (0 = manha ate a T4b ligar ao bioma corrente). So a opacidade reage
# ao gecko (NevoaRegra). Desliza so com a partida iniciada (parada no menu, congelada na pausa porque a arvore pausa).
# Oculta (visible = false) no Zen e sob Global.sem_derrota; o modo e lido de Global (nunca da regra injetada na Stage) e
# reavaliado em _ready e por `reavaliar()`. Numeros do regime: NevoaRegime/NevoaRegra.

const LAYER_NEVOA: int = Fundo.LAYER_FUNDO

# Gecko lido para o y (injetado pela Stage; null = zona segura)
var jogador: Node2D = null
# Seams de teste (setar ANTES do add_child): definicao das faixas ({arquivo, velocidade, altura, periodo}; vazio = JSON
# da base) e a textura de cada uma (vazio = `arquivo` na pasta do bioma)
var faixas_def: Array = []
var texturas: Array[Texture2D] = []
# Bioma da tinta (indice de FundoBiomas.PASTAS)
var bioma: int = 0

var _faixa: Control = null
var _imagens: Array[TextureRect] = []
# Por faixa: deslocamento em [0, periodo) (o wrap no periodo fecha o loop sem costura), velocidade (px/s) e periodo (px)
var _deslocamentos: Array[float] = []
var _velocidades: Array[float] = []
var _periodos: Array[float] = []
var _altura: float = NevoaRegime.ALTURA_MENU
var _opacidade: float = NevoaRegime.OPACIDADE_MENU


func _init() -> void:
	layer = LAYER_NEVOA
	_faixa = Control.new()
	_faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faixa.clip_contents = true
	add_child(_faixa)


func _ready() -> void:
	_montar_faixas()
	reavaliar()
	atualizar()


func _process(delta: float) -> void:
	if not visible:
		return
	_avancar_deslocamento(delta)
	atualizar()


# Cria um TextureRect por faixa (a ordem do JSON = a ordem de desenho)
func _montar_faixas() -> void:
	var definicao: Array = faixas_def if not faixas_def.is_empty() else FundoBiomas.base()
	var pasta: String = FundoBiomas.RAIZ + FundoBiomas.PASTAS[clampi(bioma, 0, FundoBiomas.QUANTIDADE - 1)] + "/"
	for i in range(definicao.size()):
		var faixa_json: Dictionary = definicao[i]
		var imagem := TextureRect.new()
		imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		imagem.stretch_mode = TextureRect.STRETCH_TILE
		if i < texturas.size():
			imagem.texture = texturas[i]
		else:
			var caminho: String = pasta + str(faixa_json["arquivo"])
			if ResourceLoader.exists(caminho):
				imagem.texture = load(caminho) as Texture2D
		_faixa.add_child(imagem)
		_imagens.append(imagem)
		_deslocamentos.append(0.0)
		_velocidades.append(float(faixa_json["velocidade"]))
		_periodos.append(float(faixa_json["periodo"]))


# Oculta no Zen e sob sem_derrota (onde nao ha derrota pela base); visivel nos demais. Modo lido de Global.
func reavaliar() -> void:
	visible = not (Global.get_modo_jogo() == GameModes.ID_ZEN or Global.sem_derrota)


# Recalcula altura e opacidade pelo estado vigente e posiciona as faixas na base
func atualizar() -> void:
	var altura_tela: float = VisibleArea.visible_size(get_viewport()).y
	var em_partida: bool = Global.is_iniciado()
	var y: float = jogador.global_position.y if is_instance_valid(jogador) else 0.0
	_altura = NevoaRegra.altura(em_partida, y, altura_tela)
	_opacidade = NevoaRegra.opacidade(em_partida, y, altura_tela)
	_faixa.position = Vector2(0.0, altura_tela - _altura)
	_faixa.size = Vector2(float(PlayArea.LARGURA), _altura)
	_faixa.modulate.a = _opacidade
	_posicionar_imagens()


# Desliza em `delta` s so com a partida iniciada; negativo nunca anda para tras
func avancar(delta: float) -> void:
	if _avancar_deslocamento(delta):
		_posicionar_imagens()


# So os deslocamentos (sem reposicionar); true se andou. O `_process` posiciona uma vez, pelo `atualizar`
func _avancar_deslocamento(delta: float) -> bool:
	if not Global.is_iniciado():
		return false
	var andou: bool = false
	for i in range(_deslocamentos.size()):
		if _periodos[i] <= 0.0:
			continue
		_deslocamentos[i] = fposmod(_deslocamentos[i] + _velocidades[i] * maxf(delta, 0.0), _periodos[i])
		andou = true
	return andou


# Imagem de (tela + periodo) de largura: o wrap em [0, periodo) mantem a tela sempre coberta, sem costura
func _posicionar_imagens() -> void:
	for i in range(_imagens.size()):
		_imagens[i].position = Vector2(_deslocamentos[i] - _periodos[i], 0.0)
		_imagens[i].size = Vector2(float(PlayArea.LARGURA) + _periodos[i], _altura)


func faixa() -> Control:
	return _faixa


# TextureRect de cada faixa, na ordem do JSON
func imagens() -> Array[TextureRect]:
	return _imagens


func quantidade() -> int:
	return _imagens.size()


# Deslocamento horizontal (px, em [0, periodo)) da faixa `i`
func deslocamento(i: int) -> float:
	return _deslocamentos[i]


# Periodo do loop (px) da faixa `i` (vem do JSON)
func periodo(i: int) -> float:
	return _periodos[i]


# Velocidade (px/s) da faixa `i` (vem do JSON)
func velocidade(i: int) -> float:
	return _velocidades[i]


func altura_atual() -> float:
	return _altura


func opacidade_atual() -> float:
	return _opacidade
