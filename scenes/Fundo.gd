class_name Fundo
extends CanvasLayer

# Fundo de gameplay (f559 T5/T6): CanvasLayer abaixo do jogo (layer < 0) criado pela Stage.
# - Um grupo de sprites por bioma (e0..e3 = FundoBiomas.texturas, lidas do cena.json), todos vivos e posicionados pelo MESMO offset:
#   - Ceu: 1 textura fixa no topo da tela (fator 0, sem offset, sem repeticao).
#   - Camadas c0/c1/c2 (360xH, H lido da textura): tiles repetidos ceil(H_tela/H_tex)+1 com wrap na altura da propria
#     textura, fatores do cena.json (FundoBiomas.fatores; o offset e compartilhado, entao o fator e unico: o do bioma 0).
# - Particulas (f749 T3): `particulas.el`/`n` do cena.json (a noite usa FundoBiomas.PARTICULAS_NOITE); folha animada
#   carregada pelo SheetLoader (clipe `loop`). O quadro e escolhido pelo tempo de deriva (determinista, sem Timer do
#   AnimatedSprite2D) e so avanca em grupo visivel. A deriva e diagonal como a da esteira (cena.py): desce e vai para a
#   esquerda (dx = -0,5 dy) com wrap em 360, e desce tambem com o scroll acumulado vezes FATOR_PARALLAX_PARTICULA.
# - O bioma ativo (`bioma`) segue o bioma do estagio da dificuldade (troca com crossfade de DURACAO_CROSSFADE, sem pulo de offset,
#   porque o offset e acumulado uma vez so, nunca por grupo). Sem ciclo por distancia; apos o ultimo estagio fica nele.
# - Zen (`sorteia_bioma`): sorteia 1 bioma ao iniciar a partida, sem crossfade, e o mantem (estagio nao troca).
#   O sorteio usa `rng` injetavel; sem ele, um RandomNumberGenerator proprio (ja nasce com seed aleatoria): nunca RNG global.
# O offset acumula o delta de ScrollLevel.position_scrolled (curva + avanco da camera) so com a partida iniciada, a
# arvore nao pausada e o scroll nao forcado a 0 (Zen); delta negativo ou zero nunca anda para tras.

const LAYER_FUNDO: int = -1
const LARGURA_TELA: float = 360.0
# Duracao do crossfade entre biomas (s)
const DURACAO_CROSSFADE: float = 1.2
# Tolerancia ao somar deltas fixos: a soma que chega a duracao (menos EPS) fecha o crossfade em 1/0 exatos
const EPS_CROSSFADE: float = 0.000001
# Particulas ambientais: deriva lenta (px/s, do jogo, nao do JSON), seed fixa do layout e lado do quadro (px)
const VELOCIDADE_PARTICULA: float = 8.0
# Parallax das particulas: fracao do scroll acumulado somada ao y (acima da c2 = 0,3, para ficarem a frente do cenario)
const FATOR_PARALLAX_PARTICULA: float = 0.4
const SEMENTE_PARTICULAS: int = 559
const LADO_PARTICULA: float = 16.0
const RAIZ_PARTICULAS: String = "res://assets/particulas/"
const CLIPE_PARTICULA: StringName = &"loop"
# Relogio ativo (f774 T4, D1 = A): tinta fria (palette.gpl, nevoa_brilho 154,176,201) multiplicada so no Fundo e na Nevoa,
# com fade linear de DURACAO_FADE_TINTA; as particulas derivam a fator_scroll() vezes a velocidade normal
const TINTA_RELOGIO: Color = Color8(154, 176, 201)
const DURACAO_FADE_TINTA: float = 0.3

# Bioma ativo (alvo do crossfade); indice em FundoBiomas
var bioma: int = 0
# Zen: sorteia o bioma no inicio da partida e o mantem (sem troca por estagio)
var sorteia_bioma: bool = false
# Fonte do sorteio do Zen (injetavel; null = RandomNumberGenerator proprio criado na 1a vez)
var rng: RandomNumberGenerator = null
# Dificuldade da partida (injetada pela Stage): bioma inicial = estagio vigente (inclui progresso_inicial)
var dificuldade: DifficultyState = null
# Scroll de onde o delta e lido (injetado pela Stage; null = fundo parado)
var scroll_level: ScrollLevel = null
# Scroll acumulado valido (px): so cresce
var acumulado: float = 0.0

# Por bioma: [ceu, c0, c1, c2]; vazio = FundoBiomas.texturas de cada bioma
var _tabela: Array = []
# Fator de parallax de c0, c1, c2; vazio = os do cena.json do bioma 0
var _fatores: Array[float] = []
var _ultimo_scroll: float = 0.0
# Por bioma: o Sprite2D do ceu
var _ceus: Array = []
# Por bioma e por camada (c0, c1, c2): os Sprite2D dos tiles
var _tiles: Array = []
var _altura_tela: float = 0.0
# Seed do layout das particulas (constante por padrao: mesma seed = mesmas posicoes)
var semente_particulas: int = SEMENTE_PARTICULAS
# Por bioma: os Sprite2D das particulas
var _particulas: Array = []
# Por bioma e por particula: Vector3(x, y inicial, fator de velocidade)
var _particulas_base: Array = []
# Por bioma: SpriteFrames da particula (SheetLoader), a fase de cada particula (s) e o quadro atual de cada uma
var _particulas_frames: Array = []
var _particulas_fase: Array = []
var _particulas_quadro: Array = []
# SpriteFrames ja lidos, por elemento (folha, fiapo, ...)
var _frames_por_el: Dictionary = {}
# Tempo de deriva acumulado (s): so cresce com a partida iniciada e a arvore nao pausada
var _deriva: float = 0.0
# Relogio: alvo do fade da tinta, intensidade atual (0..1) e multiplicador da deriva das particulas
var _relogio: bool = false
var _tinta: float = 0.0
var _fator_deriva: float = 1.0
# Opacidade de cada grupo (bioma)
var _alfa: Array[float] = []
var _fade_ativo: bool = false
var _fade_decorrido: float = 0.0
# Opacidades no instante em que o crossfade (ou a troca que o interrompeu) comecou
var _fade_de: Array[float] = []


func _init() -> void:
	layer = LAYER_FUNDO


func _ready() -> void:
	if _tabela.is_empty():
		_tabela = _tabela_do_json()
	if scroll_level != null:
		_ultimo_scroll = scroll_level.position_scrolled
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	reconstruir()
	_iniciar_bioma()


# Tabela de todos os biomas lida do cena.json; falha de leitura = erro e tabela vazia (nunca tabela parcial)
func _tabela_do_json() -> Array:
	var tabela: Array = []
	for g in range(FundoBiomas.QUANTIDADE):
		var texturas: Array = FundoBiomas.texturas(g)
		if texturas.size() != FundoBiomas.CAMADAS + 1:
			push_error("Fundo: bioma %d sem texturas (cena.json ilegivel)" % g)
			return []
		tabela.append(texturas)
	return tabela


# Substitui a tabela por 1 so bioma [ceu, c0, c1, c2] (teste ou arte nova) e refaz os tiles, mantendo o offset.
# `fatores` (c0, c1, c2) opcional; vazio = os do cena.json
func definir_texturas(texturas: Array, fatores: Array[float] = []) -> void:
	_tabela = [texturas]
	_fatores = fatores
	bioma = 0
	if is_inside_tree():
		reconstruir()


func _process(delta: float) -> void:
	atualizar()
	avancar_crossfade(delta)
	avancar_particulas(delta)
	avancar_tinta(delta)


# Liga/desliga o efeito do relogio: a tinta vai ao alvo com fade linear de DURACAO_FADE_TINTA (a partir do valor atual,
# sem salto) e as particulas derivam a `fator` vezes a velocidade normal (o fator_scroll() do power-up; desligado = 1)
func definir_relogio(ativo: bool, fator: float = 1.0) -> void:
	_relogio = ativo
	_fator_deriva = clampf(fator, 0.0, 1.0) if ativo else 1.0


# Avanca o fade da tinta em `delta` s; congela com delta <= 0 e com a arvore pausada
func avancar_tinta(delta: float) -> void:
	if is_inside_tree() and get_tree().paused:
		return
	var alvo: float = 1.0 if _relogio else 0.0
	var nova: float = move_toward(_tinta, alvo, maxf(delta, 0.0) / DURACAO_FADE_TINTA)
	if nova == _tinta:
		return
	_tinta = nova
	_aplicar_alfas()


# Intensidade da tinta (0 = sem tinta, 1 = cheia)
func tinta_relogio() -> float:
	return _tinta


# Cor multiplicada nos sprites do fundo (e na nuvem): branco sem tinta, TINTA_RELOGIO com a tinta cheia
func cor_tinta() -> Color:
	return Color.WHITE.lerp(TINTA_RELOGIO, _tinta)


# Multiplicador vigente da deriva das particulas (1 = normal)
func fator_deriva() -> float:
	return _fator_deriva


# Deriva das particulas: so com a partida iniciada e a arvore nao pausada (o Zen deriva; menu e pausa param)
func avancar_particulas(delta: float) -> void:
	if not Global.is_iniciado() or get_tree().paused:
		return
	_deriva += maxf(delta, 0.0) * _fator_deriva
	_posicionar_particulas()


# Sprites das particulas do grupo (-1 = bioma ativo)
func particulas(grupo: int = -1) -> Array:
	return _particulas[_grupo_valido(grupo)]


# Le o delta do scroll e acumula quando a partida esta ativa; sempre registra o ultimo valor lido (o scroll que
# andou parado/pausado/no Zen e descartado, nao volta como pulo depois)
func atualizar() -> void:
	if scroll_level == null:
		return
	var atual: float = scroll_level.position_scrolled
	var delta: float = atual - _ultimo_scroll
	_ultimo_scroll = atual
	if delta <= 0.0:
		return
	if not Global.is_iniciado() or get_tree().paused or is_zero_approx(scroll_level.fator_forcado):
		return
	acumulado += delta
	atualizar_posicoes()


func _on_viewport_size_changed() -> void:
	reconstruir()


# Liga ou desliga o sorteio do Zen (troca de modo no menu); so age quando o valor muda. Ligar sorteia na hora, desligar
# volta ao bioma do estagio vigente; nos dois casos sem crossfade.
func definir_sorteio(ativo: bool) -> void:
	if ativo == sorteia_bioma:
		return
	sorteia_bioma = ativo
	_iniciar_bioma()


# Subida de estagio em partida que troca de bioma: crossfade para o bioma novo. No Zen o bioma e fixo na partida inteira.
func ao_mudar_estagio(bioma_novo: int) -> void:
	if sorteia_bioma:
		return
	trocar_bioma(bioma_novo)


# Troca o bioma ativo (alvo) com crossfade a partir das opacidades de agora; trocar durante um crossfade recomeca a
# duracao dali, entao nenhum grupo fica preso em alfa intermediario. Indice alem dos biomas vale o ultimo.
func trocar_bioma(novo: int) -> void:
	var alvo: int = _bioma_valido(novo)
	if alvo == bioma:
		return
	bioma = alvo
	_fade_de = _alfa.duplicate()
	_fade_decorrido = 0.0
	_fade_ativo = true


# Avanca o crossfade em `delta` segundos; ao chegar na duracao os grupos ficam em 1/0 exatos
func avancar_crossfade(delta: float) -> void:
	if not _fade_ativo:
		return
	_fade_decorrido += maxf(delta, 0.0)
	if _fade_decorrido >= DURACAO_CROSSFADE - EPS_CROSSFADE:
		_fixar_alfas()
		return
	var t: float = _fade_decorrido / DURACAO_CROSSFADE
	for g in range(_alfa.size()):
		var alvo: float = 1.0 if g == bioma else 0.0
		_alfa[g] = lerpf(_fade_de[g], alvo, t)
	_aplicar_alfas()


func crossfade_ativo() -> bool:
	return _fade_ativo


# Opacidade (0..1) do grupo do bioma (-1 = o ativo)
func opacidade(grupo: int = -1) -> float:
	return _alfa[_grupo_valido(grupo)]


# Offset (px, em [0, H_tex)) da camada 0..2 no grupo (-1 = bioma ativo); o scroll acumulado e o mesmo em todos os grupos
func offset_camada(indice: int, grupo: int = -1) -> float:
	var textura: Texture2D = _tabela[_grupo_valido(grupo)][indice + 1]
	return FundoParallax.offset(acumulado, fator_camada(indice), float(textura.get_height()))


# Fator de parallax da camada 0..2 (cena.json); camada sem fator = 0 (parada)
func fator_camada(indice: int) -> float:
	if _fatores.is_empty():
		_fatores = FundoBiomas.fatores(0)
	return _fatores[indice] if indice >= 0 and indice < _fatores.size() else 0.0


# Quadro atual (indice do clipe `loop`) da particula `indice` do grupo (-1 = bioma ativo)
func quadro_particula(indice: int, grupo: int = -1) -> int:
	return (_particulas_quadro[_grupo_valido(grupo)] as Array)[indice]


func ceu(grupo: int = -1) -> Sprite2D:
	if _ceus.is_empty():
		return null
	return _ceus[_grupo_valido(grupo)]


func tiles_da_camada(indice: int, grupo: int = -1) -> Array:
	return _tiles[_grupo_valido(grupo)][indice]


# Retangulos (coordenadas da tela) dos tiles da camada, para conferir a cobertura
func retangulos_camada(indice: int, grupo: int = -1) -> Array[Rect2]:
	var retangulos: Array[Rect2] = []
	for tile: Sprite2D in _tiles[_grupo_valido(grupo)][indice]:
		retangulos.append(Rect2(tile.position, tile.texture.get_size()))
	return retangulos


# Refaz ceu e tiles de todos os grupos pela altura visivel atual e pelas texturas; o offset acumulado nao reinicia
func reconstruir() -> void:
	if _tabela.is_empty():
		return
	_altura_tela = VisibleArea.visible_size(get_viewport()).y
	for sprite: Sprite2D in _ceus:
		remove_child(sprite)
		sprite.queue_free()
	_ceus = []
	for camadas: Array in _tiles:
		for lista: Array in camadas:
			for tile: Sprite2D in lista:
				remove_child(tile)
				tile.queue_free()
	_tiles = []
	for texturas: Array in _tabela:
		_ceus.append(_novo_sprite(texturas[FundoBiomas.CEU]))
		var camadas: Array = []
		for indice in range(FundoBiomas.CAMADAS):
			var textura: Texture2D = texturas[indice + 1]
			var lista: Array = []
			for k in range(FundoParallax.quantidade_tiles(_altura_tela, float(textura.get_height()))):
				lista.append(_novo_sprite(textura))
			camadas.append(lista)
		_tiles.append(camadas)
	_reconstruir_particulas()
	_normalizar_alfas()
	atualizar_posicoes()
	_posicionar_particulas()
	_aplicar_alfas()


# Recria as particulas de todos os grupos (layout pela seed, sem acumular as anteriores); acima das camadas, sem colisao
func _reconstruir_particulas() -> void:
	for lista: Array in _particulas:
		for sprite: Sprite2D in lista:
			remove_child(sprite)
			sprite.queue_free()
	_particulas = []
	_particulas_base = []
	_particulas_frames = []
	_particulas_fase = []
	_particulas_quadro = []
	var fonte := RandomNumberGenerator.new()
	fonte.seed = semente_particulas
	for g in range(_tabela.size()):
		var frames: SpriteFrames = _frames_da_particula(FundoBiomas.particulas_el(g))
		var quantidade: int = FundoBiomas.particulas_n(g) if frames != null else 0
		var ciclo: float = _duracao_do_ciclo(frames)
		var sprites: Array = []
		var bases: Array = []
		var fases: Array = []
		var quadros: Array = []
		for i in range(quantidade):
			var x: float = fonte.randf_range(0.0, LARGURA_TELA - LADO_PARTICULA)
			var y: float = fonte.randf_range(0.0, _altura_tela)
			var fator: float = fonte.randf_range(0.6, 1.4)
			var fase: float = fonte.randf_range(0.0, ciclo)
			var quadro: int = _quadro_em(frames, _deriva + fase)
			sprites.append(_novo_sprite(frames.get_frame_texture(CLIPE_PARTICULA, quadro)))
			bases.append(Vector3(x, y, fator))
			fases.append(fase)
			quadros.append(quadro)
		_particulas.append(sprites)
		_particulas_base.append(bases)
		_particulas_frames.append(frames)
		_particulas_fase.append(fases)
		_particulas_quadro.append(quadros)


# SpriteFrames do elemento (`assets/particulas/<el>/<el>.json` + `.png`, via SheetLoader), com cache; falha = erro e null
func _frames_da_particula(elemento: String) -> SpriteFrames:
	if _frames_por_el.has(elemento):
		return _frames_por_el[elemento]
	var pasta: String = RAIZ_PARTICULAS + elemento + "/" + elemento
	var lido: Dictionary = SheetLoader.carregar(pasta + ".json", pasta + ".png")
	var frames: SpriteFrames = null
	if bool(lido["ok"]) and (lido["frames"] as SpriteFrames).has_animation(CLIPE_PARTICULA):
		frames = lido["frames"]
	else:
		push_error("Fundo: particula '%s' ilegivel (%s)" % [elemento, lido["erro"] if not bool(lido["ok"]) else "sem clipe loop"])
	_frames_por_el[elemento] = frames
	return frames


# Duracao de um quadro (s): a duracao relativa do JSON dividida pela velocidade do clipe (SheetLoader: 1000 = ms do JSON)
func _duracao_do_quadro(frames: SpriteFrames, quadro: int) -> float:
	return frames.get_frame_duration(CLIPE_PARTICULA, quadro) / frames.get_animation_speed(CLIPE_PARTICULA)


func _duracao_do_ciclo(frames: SpriteFrames) -> float:
	if frames == null:
		return 0.0
	var total: float = 0.0
	for quadro in range(frames.get_frame_count(CLIPE_PARTICULA)):
		total += _duracao_do_quadro(frames, quadro)
	return total


# Quadro do clipe `loop` no instante `tempo` (s): soma das duracoes do JSON, com wrap no ciclo
func _quadro_em(frames: SpriteFrames, tempo: float) -> int:
	var ciclo: float = _duracao_do_ciclo(frames)
	if ciclo <= 0.0:
		return 0
	var restante: float = fposmod(tempo, ciclo)
	var ultimo: int = frames.get_frame_count(CLIPE_PARTICULA) - 1
	for quadro in range(ultimo):
		var duracao: float = _duracao_do_quadro(frames, quadro)
		if restante < duracao:
			return quadro
		restante -= duracao
	return ultimo


# Posicao de cada particula pela deriva vigente e pelo scroll acumulado: deriva diagonal como a esteira (x = base.x -
# 0,5 * deriva, y = base.y + deriva, ambos vezes a velocidade e o fator da particula), mais o parallax do scroll no y
# (acumulado * FATOR_PARALLAX_PARTICULA); x reenvolve em 360 e y na altura da tela. O quadro so avanca em grupo visivel
# (opacidade > 0)
func _posicionar_particulas() -> void:
	if _altura_tela <= 0.0:
		return
	for g in range(_particulas.size()):
		var sprites: Array = _particulas[g]
		var bases: Array = _particulas_base[g]
		var visivel: bool = g < _alfa.size() and _alfa[g] > 0.0
		for i in range(sprites.size()):
			var base: Vector3 = bases[i]
			var x: float = fposmod(base.x - 0.5 * base.z * VELOCIDADE_PARTICULA * _deriva, LARGURA_TELA)
			var y: float = fposmod(base.y + _deriva * VELOCIDADE_PARTICULA * base.z + acumulado * FATOR_PARALLAX_PARTICULA, _altura_tela)
			(sprites[i] as Sprite2D).position = Vector2(x, y)
			if visivel:
				var quadro: int = _quadro_em(_particulas_frames[g], _deriva + float((_particulas_fase[g] as Array)[i]))
				(_particulas_quadro[g] as Array)[i] = quadro
				(sprites[i] as Sprite2D).texture = (_particulas_frames[g] as SpriteFrames).get_frame_texture(CLIPE_PARTICULA, quadro)


# Posiciona o ceu (fixo no topo) e os tiles de cada camada de cada grupo pelo offset vigente
func atualizar_posicoes() -> void:
	if _ceus.is_empty():
		return
	for g in range(_tabela.size()):
		var ceu_g: Sprite2D = _ceus[g]
		ceu_g.position = Vector2.ZERO
		for indice in range(FundoBiomas.CAMADAS):
			var textura: Texture2D = _tabela[g][indice + 1]
			var altura: float = float(textura.get_height())
			var offset: float = FundoParallax.offset(acumulado, fator_camada(indice), altura)
			var k: int = 0
			for tile: Sprite2D in _tiles[g][indice]:
				tile.position = Vector2(0.0, FundoParallax.y_do_tile(offset, altura, k))
				k += 1


# Bioma do inicio da partida, sem crossfade: o sorteado (Zen) ou o estagio vigente (modos com estagio)
func _iniciar_bioma() -> void:
	var alvo: int = _sortear() if sorteia_bioma else _estagio_inicial()
	bioma = _bioma_valido(alvo)
	_fixar_alfas()


func _estagio_inicial() -> int:
	if dificuldade == null:
		return 0
	return dificuldade.bioma()


# 1 bioma de 0..N-1 pelo rng injetado (ou o proprio, criado na 1a vez)
func _sortear() -> int:
	if rng == null:
		rng = RandomNumberGenerator.new()
	return rng.randi_range(0, _tabela.size() - 1)


func _bioma_valido(indice: int) -> int:
	return clampi(indice, 0, maxi(_tabela.size() - 1, 0))


func _grupo_valido(grupo: int) -> int:
	return bioma if grupo < 0 else _bioma_valido(grupo)


# Opacidades 1/0 exatas (bioma ativo = 1) e fim do crossfade
func _fixar_alfas() -> void:
	_fade_ativo = false
	_fade_decorrido = 0.0
	for g in range(_alfa.size()):
		_alfa[g] = 1.0 if g == bioma else 0.0
	_aplicar_alfas()


# Mantem o vetor de opacidades do tamanho da tabela (tabela nova = recomeca em 1/0 no bioma ativo)
func _normalizar_alfas() -> void:
	bioma = _bioma_valido(bioma)
	if _alfa.size() == _tabela.size():
		return
	_alfa = []
	_fade_de = []
	for g in range(_tabela.size()):
		_alfa.append(1.0 if g == bioma else 0.0)
	_fade_ativo = false
	_fade_decorrido = 0.0


# Passa a opacidade de cada grupo aos sprites dele; opacidade 0 desliga o desenho
func _aplicar_alfas() -> void:
	var tinta: Color = cor_tinta()
	for g in range(_ceus.size()):
		var alfa: float = _alfa[g]
		var sprites: Array = [_ceus[g]]
		for lista: Array in _tiles[g]:
			sprites.append_array(lista)
		if g < _particulas.size():
			sprites.append_array(_particulas[g])
		for sprite: Sprite2D in sprites:
			sprite.modulate = Color(tinta.r, tinta.g, tinta.b, alfa)
			sprite.visible = alfa > 0.0


func _novo_sprite(textura: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = textura
	sprite.centered = false
	add_child(sprite)
	return sprite
