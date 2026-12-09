class_name Nevoa
extends CanvasLayer

# Nuvem da base (f619 T2/T6, refeita na f749 T4): CanvasLayer na mesma layer do Fundo (abaixo do mundo), criado pela Stage
# logo depois dele (a ordem da arvore a poe acima do fundo); fica atras de plataformas, gecko, level_up_frame,
# HUD e pausa (decisao do dono no gate T5). So desenho, todo Control com mouse_filter IGNORE (o toque passa).
# Faixas ancoradas em y = H e sobrepostas na mesma faixa de altura fixa (composicao da esteira, cena.py Base): cada faixa
# e uma textura repetida na horizontal que desliza na propria velocidade; velocidade, altura e periodo vem do JSON da base
# (FundoBiomas.base()), o offset e comum aos grupos. A tinta e por bioma (f749 T4b): 1 grupo de faixas por bioma (4 grupos),
# cada um com as texturas `base-N.png` da pasta do bioma; a opacidade de cada grupo segue o crossfade do `fundo` (lida a
# cada atualizacao, entao a nuvem que sai e a que entra somam 1); sem `fundo`, o grupo de `bioma` fica em 1 e os demais em
# 0. A opacidade e 1.0 em todo regime (nuvem opaca como a da esteira, decisao do dono no portao da nuvem): nada visivel reage ao gecko; a
# NevoaRegra segue com as distancias do regime. Desliza so com a partida iniciada (parada no menu, congelada na pausa
# porque a arvore pausa).
# Oculta (visible = false) no Zen e sob Global.sem_derrota; o modo e lido de Global (nunca da regra injetada na Stage) e
# reavaliado em _ready e por `reavaliar()`. Numeros do regime: NevoaRegime/NevoaRegra.

const LAYER_NEVOA: int = Fundo.LAYER_FUNDO

# Gecko lido para o y (injetado pela Stage; null = zona segura)
var jogador: Node2D = null
# Fundo cujo crossfade a tinta segue (injetado pela Stage, criado antes da nuvem; null = so o grupo de `bioma`)
var fundo: Fundo = null
# Seams de teste (setar ANTES do add_child): definicao das faixas ({arquivo, velocidade, altura, periodo}; vazio = JSON
# da base) e a textura de cada uma (vazio = `arquivo` na pasta de cada bioma; preenchido = a mesma em todos os grupos)
var faixas_def: Array = []
var texturas: Array[Texture2D] = []
# Bioma ativo sem `fundo` (indice de FundoBiomas.PASTAS)
var bioma: int = 0

var _faixa: Control = null
# Por bioma: o Control do grupo e os TextureRect das faixas dele
var _grupos: Array[Control] = []
var _imagens_por_grupo: Array = []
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


# Cria 1 grupo por bioma, cada um com um TextureRect por faixa (a ordem do JSON = a ordem de desenho); o deslocamento,
# a velocidade e o periodo sao por faixa e comuns aos grupos
func _montar_faixas() -> void:
	var definicao: Array = faixas_def if not faixas_def.is_empty() else FundoBiomas.base()
	for i in range(definicao.size()):
		var faixa_json: Dictionary = definicao[i]
		_deslocamentos.append(0.0)
		_velocidades.append(float(faixa_json["velocidade"]))
		_periodos.append(float(faixa_json["periodo"]))
	for g in range(FundoBiomas.QUANTIDADE):
		var pasta: String = FundoBiomas.RAIZ + FundoBiomas.PASTAS[g] + "/"
		var grupo := Control.new()
		grupo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var imagens_do_grupo: Array[TextureRect] = []
		for i in range(definicao.size()):
			var imagem := TextureRect.new()
			imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			imagem.stretch_mode = TextureRect.STRETCH_TILE
			if i < texturas.size():
				imagem.texture = texturas[i]
			else:
				var caminho: String = pasta + str((definicao[i] as Dictionary)["arquivo"])
				if ResourceLoader.exists(caminho):
					imagem.texture = load(caminho) as Texture2D
			grupo.add_child(imagem)
			imagens_do_grupo.append(imagem)
		_faixa.add_child(grupo)
		_grupos.append(grupo)
		_imagens_por_grupo.append(imagens_do_grupo)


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
	_aplicar_grupos()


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
	for grupo: Array in _imagens_por_grupo:
		for i in range(grupo.size()):
			var imagem: TextureRect = grupo[i]
			imagem.position = Vector2(_deslocamentos[i] - _periodos[i], 0.0)
			imagem.size = Vector2(float(PlayArea.LARGURA) + _periodos[i], _altura)


# Opacidade e visibilidade de cada grupo: a do `fundo` (crossfade), ou 1 no bioma ativo e 0 nos demais sem ele
func _aplicar_grupos() -> void:
	var tinta: Color = cor_tinta()
	for g in range(_grupos.size()):
		var alfa: float = _alfa_do_grupo(g)
		_grupos[g].modulate = Color(tinta.r, tinta.g, tinta.b, alfa)
		_grupos[g].visible = alfa > 0.0


# Tinta fria do relogio (f774 T4): a mesma do `fundo` (fade e cor); sem `fundo` a nuvem fica sem tinta
func cor_tinta() -> Color:
	return fundo.cor_tinta() if is_instance_valid(fundo) else Color.WHITE


func _alfa_do_grupo(grupo: int) -> float:
	if is_instance_valid(fundo):
		return fundo.opacidade(grupo)
	return 1.0 if grupo == _grupo_ativo() else 0.0


# Grupo do bioma ativo: o do fundo, ou `bioma` sem ele
func _grupo_ativo() -> int:
	var ativo: int = fundo.bioma if is_instance_valid(fundo) else bioma
	return clampi(ativo, 0, FundoBiomas.QUANTIDADE - 1)


func faixa() -> Control:
	return _faixa


# TextureRect de cada faixa do grupo (-1 = bioma ativo), na ordem do JSON
func imagens(grupo: int = -1) -> Array[TextureRect]:
	return _imagens_por_grupo[_grupo_ativo() if grupo < 0 else clampi(grupo, 0, FundoBiomas.QUANTIDADE - 1)]


# Grupos (1 por bioma) e seus Controls
func grupos() -> Array[Control]:
	return _grupos


# Faixas por grupo
func quantidade() -> int:
	return _deslocamentos.size()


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
