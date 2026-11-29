class_name Nevoa
extends CanvasLayer

# Nevoa reativa na base (f619 T2/T6): CanvasLayer na mesma layer do Fundo (abaixo do mundo), criado pela Stage logo
# depois dele (a ordem da arvore a poe acima do fundo); fica atras de plataformas, gecko, TouchHint, level_up_frame,
# HUD e pausa (decisao do dono no gate T5). So desenho, todo Control com mouse_filter IGNORE (o toque passa).
# 1 camada de altura fixa ancorada em y = H; so a opacidade reage ao gecko (NevoaRegra). Desliza em loop horizontal
# so com a partida iniciada (parada no menu, congelada na pausa porque a arvore pausa). Oculta (visible = false) no
# Zen e sob Global.sem_derrota; o modo e lido de Global (nunca da regra injetada na Stage) e reavaliado em _ready e
# por `reavaliar()`. Todos os numeros do regime vem de NevoaRegime/NevoaRegra (estrutura recuperada de ed77620).

const LAYER_NEVOA: int = Fundo.LAYER_FUNDO
# Asset da T4: carregado so se existir (sem ele a nevoa fica sem textura e nao erra)
const CAMINHO_TEXTURA: String = "res://assets/nevoa.png"

# Gecko lido para o y (injetado pela Stage; null = zona segura)
var jogador: Node2D = null
# Textura do deslize (seam de teste: setar ANTES do add_child; null = o asset, se existir)
var textura: Texture2D = null

var _faixa: Control = null
var _imagem: TextureRect = null
# Deslocamento em [0, periodo): o wrap na largura da textura fecha o loop sem costura
var _deslocamento: float = 0.0
var _altura: float = NevoaRegime.ALTURA_MENU
var _opacidade: float = NevoaRegime.OPACIDADE_MENU


func _init() -> void:
	layer = LAYER_NEVOA
	_faixa = Control.new()
	_faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_faixa.clip_contents = true
	_imagem = TextureRect.new()
	_imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagem.stretch_mode = TextureRect.STRETCH_TILE
	_faixa.add_child(_imagem)
	add_child(_faixa)


func _ready() -> void:
	if textura == null and ResourceLoader.exists(CAMINHO_TEXTURA):
		textura = load(CAMINHO_TEXTURA) as Texture2D
	_imagem.texture = textura
	reavaliar()
	atualizar()


func _process(delta: float) -> void:
	if not visible:
		return
	_avancar_deslocamento(delta)
	atualizar()


# Oculta no Zen e sob sem_derrota (onde nao ha derrota pela base); visivel nos demais. Modo lido de Global.
func reavaliar() -> void:
	visible = not (Global.get_modo_jogo() == GameModes.ID_ZEN or Global.sem_derrota)


# Recalcula altura e opacidade pelo estado vigente e posiciona a faixa na base
func atualizar() -> void:
	var altura_tela: float = VisibleArea.visible_size(get_viewport()).y
	var em_partida: bool = Global.is_iniciado()
	var y: float = jogador.global_position.y if is_instance_valid(jogador) else 0.0
	_altura = NevoaRegra.altura(em_partida, y, altura_tela)
	_opacidade = NevoaRegra.opacidade(em_partida, y, altura_tela)
	_faixa.position = Vector2(0.0, altura_tela - _altura)
	_faixa.size = Vector2(float(PlayArea.LARGURA), _altura)
	_faixa.modulate.a = _opacidade
	_posicionar_imagem()


# Desliza em `delta` s so com a partida iniciada; negativo nunca anda para tras; sem textura nao ha periodo
func avancar(delta: float) -> void:
	if _avancar_deslocamento(delta):
		_posicionar_imagem()


# So o deslocamento (sem reposicionar); true se andou. O `_process` posiciona uma vez, pelo `atualizar`
func _avancar_deslocamento(delta: float) -> bool:
	if not Global.is_iniciado():
		return false
	var tamanho_periodo: float = periodo()
	if tamanho_periodo <= 0.0:
		return false
	_deslocamento = fposmod(_deslocamento + NevoaRegime.VELOCIDADE_DESLIZE * maxf(delta, 0.0), tamanho_periodo)
	return true


# Largura (px) da textura = periodo do loop; 0 sem textura
func periodo() -> float:
	return float(textura.get_width()) if textura != null else 0.0


# Imagem de (tela + periodo) de largura: o wrap em [0, periodo) mantem a tela sempre coberta, sem costura
func _posicionar_imagem() -> void:
	var tamanho_periodo: float = periodo()
	_imagem.position = Vector2(_deslocamento - tamanho_periodo, 0.0)
	_imagem.size = Vector2(float(PlayArea.LARGURA) + tamanho_periodo, _altura)


func faixa() -> Control:
	return _faixa


func imagem() -> TextureRect:
	return _imagem


# Deslocamento horizontal (px, em [0, periodo))
func deslocamento() -> float:
	return _deslocamento


func altura_atual() -> float:
	return _altura


func opacidade_atual() -> float:
	return _opacidade
