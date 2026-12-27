extends CharacterBody2D

# Sinal emitido quando o jogador ganha um ponto
signal add_point
# Sinal emitido quando o pouso coleta o power-up da plataforma (tipo vazio nunca viaja)
signal power_up_coletado(tipo)

# Constantes de movimento e física
const SPEED = 160                   # Velocidade horizontal do jogador
const GRAVITY = 20                  # Força da gravidade aplicada por frame
const JUMP_POWER = -520             # Força do pulo (negativa para ir para cima)
const GHOST_HALF_WIDTH = 32.0       # Meia largura visual do gecko (frame 64x64 a escala 1 = 64): o fantasma aparece quando ela cruza a borda
const ESPERA_MAXIMA_S = 0.6         # Quanto o gecko pode esperar apos o pouso na linha de cima e ainda ter a cor valida
# f753 T4 (D3): `andou` sai a cada LIMIAR_ANDOU_PX acumulados por comando do jogador (24 px = ~0,15 s de corrida a SPEED 160).
# EPSILON_ANDOU absorve o erro de ponto flutuante da soma de varios ticks (9 ticks de 1/60 s dao 23,999...).
const LIMIAR_ANDOU_PX := 24.0
const EPSILON_ANDOU := 0.001
# #76: limite SO do aviso do clamp do sprite (o clamp segue em 1,5 px). O maximo medido no jogo sobre plataforma movel e
# 2,33 px = arredondamento 0,5 + 0,418 da linha do pe + 0,075 do safe_margin + 1,33 de um tick de scroll.
const LIMITE_AVISO_CLAMP_PX := 2.5

# Cor atual do jogador (definida no editor)
@export var color: Enums.COLOR = Enums.COR_INICIAL

# Referencias aos nós filhos
@onready var sprite = $AnimatedSprite2D
@onready var collision = $CollisionShape2D
@onready var detector = $DetectorPlataforma/CollisionShape2D
@onready var jumpaudio = $JumpAudio
@onready var ghost = $Ghost

# Variáveis de estado do jogador
var on_ground = false              # Se o jogador está no chão
var can_change_color = false       # Se pode mudar de cor na próxima plataforma
var actual_platform : Platform = null  # Plataforma atual em que o jogador está
var _plataforma_chao: Platform = null  # f756 T5: plataforma pisada no ultimo tick de fisica (ancora do sprite); null no ar
var _plataforma_chao_anterior: Platform = null  # f756 T8 corr6: o `_plataforma_chao` de ANTES do ultimo tick de fisica (o gecko ja estava em pe nela); null = veio do ar
var _clamp_avisado := false       # f756 T5 corr1: o aviso de debug do clamp do sprite ja saiu neste episodio (evita 1 por frame)
var jumping = true                 # Se o jogador está pulando
var end = false                    # Se o jogo terminou para este jogador
var _land_ativa := false             # o clipe land (pouso com troca de cor) esta tocando; idle espera o fim, walk/jump/fall e lose interrompem
var _pouso_vindo_do_ar := true       # f769 T3: o pouso em curso veio do ar (poeira so nele); chamada direta a change_color_random fica no padrao true
var _guarda_reaparecimento := false # f526 T4: o reaparecimento (Segunda chance) nao e pouso (Q2); segura o bloco de pouso mesmo com can_change_color rearmando, ate o proximo pulo
var rng: RandomNumberGenerator = null  # Sorteio da cor no pouso; null usa o global (so teste fixa semente)
var dificuldade: DifficultyState = null  # Injetada pela Stage (scroll vigente para a previsao); null = cena isolada
var power_up_estado: PowerUpState = null  # Injetado pela Stage (fator do scroll efetivo na previsao, f522 T4); null = neutro
var pouso_inicial_aberto: Callable = Callable()  # Injetado pela Stage (`points < 0`: o 1o pouso da partida ainda nao aconteceu); invalido = sem isencao (f756 T8 corr9)
var efeitos: Node = null  # f748 T5: container `Efeitos` do mundo da Stage (injetado por ela); null = cena isolada, sem efeitos
# Fator forcado pela regra do modo (f527: Zen = 0.0), o mesmo que a Stage entrega ao ScrollLevel; 1.0 = neutro
var fator_scroll_forcado: float = 1.0
# f726 T1: decolagens desta partida (a Stage e recriada a cada partida); so a ponte de smoke le (`player.pulos`)
var pulos: int = 0
# Deslocamento horizontal acumulado da partida (px, com sinal), sem o salto do wrap nem o do reaparecimento; so a ponte
# de smoke le (`player.dx`)
var deslocamento_x: float = 0.0
# f753 T4: barramento dos eventos do tutorial (injetado pela Stage, ADR 0019); null = cena isolada, nao emite
var tutorial_eventos: TutorialEventos = null
# f754 T20 corr1: plataforma em que o pouso NAO emite `pousou_na_cor` (a de partida do passo `cor`/`troca` da aula, de cor
# igual a do gecko); a Stage a arma ao montar o passo e a solta ao liberar o palco. null = todo pouso emite.
var sem_pousou_na_cor_em: Platform = null
# f756 #67: conjunto de plataformas em que o pouso EMITE `pousou_na_cor` (o passo `racha` conclui na `proxima`, o `subir` na linha
# de cima do palco). Vazio = sem restricao; com itens, o pouso fora do conjunto nao emite. A Stage o arma ao montar o passo.
var so_pousou_na_cor_em: Array[Platform] = []
var _cor_visual: int = -1  # f774 T2: cor (Enums.COLOR) so visual do ciclo da pocao; -1 = sem override (frames de `color`)
var _andou_acumulado: float = 0.0  # f753 T4: px percorridos por comando do jogador desde o ultimo `andou`
var _pisou_na_rachada: bool = false  # f753 T5: pousou numa plataforma que ja comecou a rachar e ainda nao saiu dela
var _rachada_pisada: Platform = null  # f753 T5: a plataforma rachada do pouso (pode ser liberada: checar is_instance_valid)

# Inicializa o jogador definindo sua cor inicial
func _ready():
	# Chao para cima e sem snap ao chao (floor_snap_length = 0): o movimento vertical nao e corrigido ao pousar
	up_direction = Vector2.UP
	motion_mode = MOTION_MODE_GROUNDED
	floor_snap_length = 0.0
	sprite.animation_finished.connect(_on_sprite_animation_finished)
	if Global.cor_inicial_nome != "":
		# Seam `?cor=` (so debug): o gecko nasce na cor pedida, a mesma da 1a linha de plataformas
		color = Global.cor_inicial_efetiva()
		Global.cor_gecko = color
	_aplicar_visual_da_cor()

# Partida acabou (Stage liberada): a cor guardada em Global volta ao inicio antes da Stage seguinte gerar plataformas.
# O _ready do Player chegaria tarde: ScrollLevel/RunningPlatforms (antes dele na Stage) ja geram no proprio _ready.
func _exit_tree() -> void:
	Global.cor_gecko = Global.cor_inicial_efetiva()

# Atualiza o fantasma a cada frame (tambem apos game over, quando a animacao "lose" troca sem physics)
func _process(_delta):
	_ancorar_sprite_ao_chao()
	_sync_ghost()

# f756 T5: com o gecko no chao, o sprite (so ele; colisao, fisica e y de pouso nao mudam) ancora a base cheia do pe na
# linha inteira da superficie da fatia em que pisa: os dois sao desenhados na mesma fracao de y e o arredondamento da
# tela (camera rolando) nao os separa. No ar o sprite volta a origem do corpo.
func _ancorar_sprite_ao_chao() -> void:
	var deslocamento := 0.0
	if is_instance_valid(_plataforma_chao) and _plataforma_chao.is_inside_tree() and is_on_floor():
		deslocamento = offset_visual_no_chao(_plataforma_chao)
	sprite.position.y = deslocamento

# Deslocamento y do sprite que leva a base cheia do pe (base da colisao + FOLGA_PES_GECKO) para a linha da superficie da
# fatia da plataforma (arredondada). Limitado a 1,5 px: acima disso o corpo nao esta de fato sobre ela.
func offset_visual_no_chao(plataforma: Platform) -> float:
	var superficie: float = plataforma.to_global(Vector2(0.0, plataforma.linha_superficie_pes())).y
	var base_colisao: float = collision.position.y + (collision.shape as RectangleShape2D).size.y / 2.0
	var base_sprite: float = global_position.y + base_colisao + PlatformVisuais.FOLGA_PES_GECKO
	# Alvo = a linha da superficie ja arredondada para pixel inteiro: o sprite cai num inteiro exato e arredonda sem
	# empate (superficie em .5 + erro de float de 1e-5 no y do corpo separava os dois por 1 px)
	_avisar_se_clamp_atua(roundf(superficie) - base_sprite)
	return clampf(roundf(superficie) - base_sprite, -1.5, 1.5)

# f756 T5 corr1: so em build debug, avisa 1x por episodio quando o deslocamento bruto passa de LIMITE_AVISO_CLAMP_PX
# (corpo nao esta de fato sobre a plataforma). Entre o clamp e o limite o clamp atua calado: e o atraso normal da
# plataforma movel sob scroll (#76). Nao muda o valor devolvido por offset_visual_no_chao.
func _avisar_se_clamp_atua(bruto: float) -> void:
	var estourou: bool = absf(bruto) > LIMITE_AVISO_CLAMP_PX
	if estourou and not _clamp_avisado and OS.is_debug_build():
		push_warning("Player: offset visual no chao %.2f px passa de %.1f px; clamp em 1,5 px (plataforma mal sincronizada?)" % [bruto, LIMITE_AVISO_CLAMP_PX])
	_clamp_avisado = estourou

# Plataforma que o corpo pisa neste tick (normal de chao no ultimo move_and_slide); null no ar
func _plataforma_do_chao() -> Platform:
	if not is_on_floor():
		return null
	for i in get_slide_collision_count():
		var colisao := get_slide_collision(i)
		var plataforma := colisao.get_collider() as Platform
		if plataforma != null and colisao.get_normal().y < -0.5:
			return plataforma
	return null

# Copia animacao, frame, flip e cor do sprite real; o fantasma so aparece do outro lado da borda (sem colisao)
func _sync_ghost() -> void:
	ghost.sprite_frames = sprite.sprite_frames
	if ghost.animation != sprite.animation:
		ghost.animation = sprite.animation
	ghost.frame = sprite.frame
	ghost.flip_h = sprite.flip_h
	ghost.modulate = sprite.modulate
	if position.x < GHOST_HALF_WIDTH:
		ghost.position = Vector2(PlayArea.LARGURA, sprite.position.y)
		ghost.visible = true
	elif position.x > PlayArea.LARGURA - GHOST_HALF_WIDTH:
		ghost.position = Vector2(-PlayArea.LARGURA, sprite.position.y)
		ghost.visible = true
	else:
		ghost.visible = false

# Processa a física e input do jogador a cada frame
func _physics_process(delta):
	# Para o movimento se o jogo acabou ou não iniciou
	if end || !Global.is_iniciado():
		return
	
	# Verifica se deve mudar de cor ao tocar uma nova plataforma. A guarda do reaparecimento (f526 T4) vale mais
	# que can_change_color: o teleporte dispara o body_entered do DetectorPlataforma no frame fisico seguinte e
	# rearma a flag, mas o reaparecimento nao e pouso (Q2) - sem ponto, sem coleta e sem sorteio de cor.
	if is_on_floor() && can_change_color && !_guarda_reaparecimento:
		can_change_color = false
		_descartar_plataforma_liberada()
		_reparar_plataforma_do_pouso()
		if _pouso_em_plataforma_de_outra_cor():
			_rejeitar_pouso_de_outra_cor()
		else:
			_processar_pouso()
	
	# Processa movimento horizontal
	if Input.is_action_pressed("ui_right"):
		velocity.x = SPEED
		sprite.flip_h = false
		_acumular_andou(delta)
		if on_ground:
			_tocar(&"walk")
	elif Input.is_action_pressed("ui_left"):
		velocity.x = -SPEED
		sprite.flip_h = true
		_acumular_andou(delta)
		if on_ground:
			_tocar(&"walk")
	else:
		velocity.x = 0
		if on_ground:
			_tocar(&"idle")
	
	# Processa o pulo
	if Input.is_action_pressed("jump"):
		if on_ground:
			# f748 T6 corr1: impulso e salto saem 1x por decolagem. No tick seguinte ao impulso is_on_floor ainda vale do
			# tick anterior (on_ground volta a true): com a tecla segurada, velocity.y ja negativa barra o reimpulso
			# (JUMP_POWER e jumpaudio de novo), a mesma guarda que limita o salto.
			if velocity.y >= 0.0:
				jumpaudio.play()
				velocity.y = JUMP_POWER
				on_ground = false
				pulos += 1
				_disparar_efeito_do_salto()
				_emitir_tutorial(&"pulou")
	
	# Aplica gravidade
	velocity.y += GRAVITY
	
	# Gerencia estado de chão e animações
	if is_on_floor():
		on_ground = true
		jumping = false
	else:
		on_ground = false
		if velocity.y < 0:
			_tocar_subida()
			jumping = true
			actual_platform = null
			Global.player_color_changed(color, actual_platform)
			# f526 T4: o pulo derruba a guarda do reaparecimento - o pouso seguinte e pouso de verdade
			_guarda_reaparecimento = false
		else:
			jumping = false
			_tocar(&"fall")
	
	_observar_saida_da_rachada()

	# Aplica o movimento
	var x_antes_do_movimento: float = position.x
	move_and_slide()
	# Somado antes do wrap, para a volta pela borda nao entrar na conta
	deslocamento_x += position.x - x_antes_do_movimento
	_plataforma_chao_anterior = _plataforma_chao
	_plataforma_chao = _plataforma_do_chao()

	# Wrap horizontal: o centro que cruza uma borda reaparece do lado oposto (velocity intacta)
	var x_antes_do_wrap: float = position.x
	position.x = wrap_x(position.x, PlayArea.LARGURA)
	if position.x != x_antes_do_wrap:
		_emitir_tutorial(&"cruzou_a_borda")
		_reavaliar_colisao_apos_wrap()

# f935 (#75): o detector pode entrar na subida, o pulo zera a referencia e um apice baixo nao gera novo `body_entered`.
# Referencia nula no pouso = a plataforma realmente pisada, para guarda de cor, aviso, sorteio e trava verem a mesma.
# `is_inside_tree` cobre a plataforma ja removida do palco da aula e ainda nao liberada. Referencia valida nao muda.
func _reparar_plataforma_do_pouso() -> void:
	if actual_platform == null and is_instance_valid(_plataforma_chao) and _plataforma_chao.is_inside_tree():
		actual_platform = _plataforma_chao

# Pouso valido: avisa a plataforma (com a cor do pouso) antes de sortear a nova cor, coleta, troca de cor e da o ponto
func _processar_pouso() -> void:
	# Avisa a plataforma do pouso (com a cor do pouso) antes de sortear a nova cor; liberada = sem aviso
	if is_instance_valid(actual_platform):
		# O pouso devolve o power-up da plataforma (coletado 1x, icone some); vazio = nao havia
		var tipo: StringName = actual_platform.notificar_pouso()
		# f753 T5: o pouso que dispara a rachadura arma o `saiu_da_que_racha` (so plataforma que racha, nunca a normal)
		if actual_platform.esta_desmoronando():
			_pisou_na_rachada = true
			_rachada_pisada = actual_platform
		if tipo != &"":
			power_up_coletado.emit(tipo)
			_emitir_tutorial(&"pegou_power_up")
	# f769 T3: pouso real = o gecko estava sem chao no tick anterior. `on_ground` ainda guarda o estado do tick
	# anterior aqui (so e reatribuido mais abaixo): true = ja estava no chao (andou para a plataforma vizinha ou a
	# plataforma deslizou por baixo), e ai a troca de cor e o ponto seguem, mas sem a poeira do pouso.
	_pouso_vindo_do_ar = not on_ground
	change_color_random()
	emit_signal("add_point")
	var fora_do_conjunto: bool = not so_pousou_na_cor_em.is_empty() and not so_pousou_na_cor_em.has(actual_platform)
	if (sem_pousou_na_cor_em == null or actual_platform != sem_pousou_na_cor_em) and not fora_do_conjunto:
		_emitir_tutorial(&"pousou_na_cor")

# f756 T8 corr5 (issue #65, 09 #33): invariante do pouso. O gecko so pousa em plataforma da cor dele neste instante (a cor
# antes do sorteio) ou de qualquer cor com o camaleao (Global.cor_livre): a mesma regra de Platform.player_color_changed.
# Plataforma de outra cor so chega aqui solida por estado velho (travada do pouso anterior, ou nascida solida antes da
# 1a reavaliacao; a de partida e isenta, abaixo). Modo sem derrota (smoke debug) NAO e isento (f756 T8 corr6, ADR 0010): a Platform nao tem ramo de
# sem_derrota (outra cor = atravessavel) e o gecko fica na cor do nascimento, entao la o pouso so vale na plataforma dessa cor.
# A base do palco da aula (`sem_pousou_na_cor_em`, null fora da aula) e isenta: o pouso nela conta (ponto) e so nao emite `pousou_na_cor`.
func _pouso_em_plataforma_de_outra_cor() -> bool:
	if Global.cor_livre or not is_instance_valid(actual_platform):
		return false
	if sem_pousou_na_cor_em != null and actual_platform == sem_pousou_na_cor_em:
		return false
	# f756 T8 corr9 (09 #39): o pouso inicial da partida e isento. A plataforma de partida nasce solida de qualquer cor ate a 1a
	# reavaliacao (Platform.gd, por desenho): o gecko cai nela ao iniciar, e esse pouso (points -1 -> 0, nao conta) nao e estado velho.
	# So a Stage sabe se ele ja aconteceu (`points < 0`); Player isolado (sem injecao) nao tem a isencao.
	if pouso_inicial_aberto.is_valid() and bool(pouso_inicial_aberto.call()):
		return false
	return int(actual_platform.color) != int(color)

# Pouso rejeitado: sem ponto, sem coleta, sem sorteio. Reavalia a colisao pela cor vigente (como o pulo) para a plataforma
# deixar de ser solida e o gecko cair.
func _rejeitar_pouso_de_outra_cor() -> void:
	actual_platform = null
	Global.player_color_changed(color, actual_platform)

# f756 T8 corr1 (issue #65): dar a volta na tela larga a plataforma e reavalia a colisao pela cor vigente, a mesma
# reavaliacao do pulo (velocity.y < 0: actual_platform = null + player_color_changed). Sem isso a plataforma travada
# (de outra cor, solida desde o pouso) seguia solida do outro lado. Camaleao (cor livre) a mantem solida pela Platform.
func _reavaliar_colisao_apos_wrap() -> void:
	# So reavalia quando a plataforma do gecko e de outra cor (a regra de colisao de Platform.player_color_changed) e o camaleao
	# esta desligado. Mesma cor, camaleao ou sem plataforma: nada muda (actual_platform e a trava ficam como estao)
	if not is_instance_valid(actual_platform) or int(actual_platform.color) == int(color) or Global.cor_livre:
		return
	actual_platform = null
	Global.player_color_changed(color, actual_platform)

# f753 T5: `saiu_da_que_racha` so depois de pisar numa plataforma que racha e deixar de estar nela (pulo, queda ou
# plataforma liberada); sair de plataforma normal, ou sem nunca ter pisado na rachada, nao emite
func _observar_saida_da_rachada() -> void:
	if not _pisou_na_rachada:
		return
	if is_instance_valid(_rachada_pisada) and actual_platform == _rachada_pisada:
		return
	_pisou_na_rachada = false
	_rachada_pisada = null
	_emitir_tutorial(&"saiu_da_que_racha")

# f753 T4: evento do tutorial pelo barramento injetado; sem barramento (null) nao faz nada
func _emitir_tutorial(nome: StringName) -> void:
	if tutorial_eventos != null:
		tutorial_eventos.emitir(nome)

# f753 T4 (D3): so o comando do jogador (tecla pressionada) soma px; empurrao, queda e rolagem nao passam por aqui.
# Cada LIMIAR_ANDOU_PX acumulado emite 1 `andou` e o resto fica para o proximo.
func _acumular_andou(delta: float) -> void:
	_andou_acumulado += SPEED * delta
	if _andou_acumulado + EPSILON_ANDOU >= LIMIAR_ANDOU_PX:
		_andou_acumulado = maxf(_andou_acumulado - LIMIAR_ANDOU_PX, 0.0)
		_emitir_tutorial(&"andou")

# Detecta quando o jogador entra em contato com uma plataforma
func _on_DetectorPlataforma_body_entered(_body):
	if _body is Platform:
		actual_platform = _body
		# f756 T8 corr6 (09 #36): re-entrada do detector na MESMA plataforma em que o gecko ja estava em pe (passo na borda,
		# plataforma movel, flush da fisica) nao e pouso: sem ponto, sem sorteio, sem queda. O pouso vindo do ar tem o chao
		# anterior null; outra plataforma (mesmo sem passar pelo ar) segue pela guarda da cor.
		if is_instance_valid(_plataforma_chao_anterior) and _body == _plataforma_chao_anterior:
			return
		can_change_color = true

# Define uma nova cor para o jogador e atualiza a visualização
func set_color(new_color):
	color = new_color
	_aplicar_visual_da_cor()
	_descartar_plataforma_liberada()
	Global.player_color_changed(color, actual_platform)

# f774 T2: cor so visual (ciclo da pocao): troca os frames de sprite e fantasma mantendo clipe/quadro, sem tocar
# `color`, `Global.cor_gecko` nem `Global.player_color_changed` (a regra de colisao nao ve a cor exibida)
func definir_cor_visual(cor: int) -> void:
	_cor_visual = cor
	_aplicar_visual_da_cor()

# f774 T2: encerra o override; volta aos frames de `color` (a vigente, mesmo se `set_color` rodou durante o override).
# Sem override ativo os frames ja sao os de `color`: _trocar_frames sai sem trocar nada (idempotente).
func limpar_cor_visual() -> void:
	_cor_visual = -1
	_aplicar_visual_da_cor()

# A cor esta na arte (um SpriteFrames por cor, recolorido na carga por GeckoFrames), nao no modulate: sprite e
# fantasma trocam de frames mantendo animation/frame correntes e o modulate fica branco (sem tingir)
func _aplicar_visual_da_cor() -> void:
	# f774 T2: com override visual ativo (ciclo da pocao) os frames sao os da cor do override, nao os de `color`
	var cor_exibida: int = _cor_visual if _cor_visual >= 0 else int(color)
	var frames := GeckoFrames.da_cor(cor_exibida)
	if frames == null:
		push_warning("Player: SpriteFrames da cor %s ausente" % str(cor_exibida))
		return
	_trocar_frames(sprite, frames, true)
	_trocar_frames(ghost, frames, false)
	sprite.modulate = Color.WHITE
	ghost.modulate = Color.WHITE

# Troca o SpriteFrames sem perder a animacao, o quadro e o progresso; o fantasma nunca toca sozinho.
# A cena nao traz frames: a 1a atribuicao (no _ready) parte do clipe idle, quadro 0, parado.
func _trocar_frames(no: AnimatedSprite2D, frames: SpriteFrames, manter_tocando: bool) -> void:
	if no.sprite_frames == frames:
		return
	if no.sprite_frames == null:
		no.sprite_frames = frames
		no.animation = &"idle"
		no.frame = 0
		return
	var anim: StringName = no.animation
	var quadro: int = no.frame
	var progresso: float = no.frame_progress
	var tocava: bool = no.is_playing()
	no.sprite_frames = frames
	if no.animation != anim and frames.has_animation(anim):
		no.animation = anim
	if manter_tocando and tocava and not no.is_playing():
		no.play(anim)
	no.set_frame_and_progress(quadro, progresso)

# Toca a animacao de movimento respeitando o land em curso: idle espera o fim; walk, jump e fall
# interrompem e limpam a flag. A fisica nao passa por aqui: so a animacao
func _tocar(anim: StringName) -> void:
	if _land_ativa:
		if anim == &"idle":
			return
		_land_ativa = false
	sprite.play(anim)

# Subida: jump toca uma vez ao decolar e vira rise quando termina; nao reinicia a cada frame fisico
func _tocar_subida() -> void:
	if sprite.animation == &"jump" or sprite.animation == &"rise":
		return
	_tocar(&"jump")

# Pouso com troca de cor: land toca uma vez e a flag segura o idle ate o fim. Reaparecimento (resgate) nao chama
func _iniciar_land() -> void:
	_land_ativa = true
	# f748 T7: a pega do item no mesmo pouso toca o powerup antes do land (o sinal sai antes da troca de cor): ele vence
	if not (sprite.animation == &"powerup" and sprite.is_playing()):
		sprite.play(&"land")
	_disparar_efeitos_do_pouso()

# f748 T7: clipe powerup da pega do item. Mesmo mecanismo do land: a flag segura o idle ate o fim; walk/jump/fall/lose
# interrompem e a limpam. So a animacao: nao mexe em fisica nem em pontuacao.
func tocar_powerup() -> void:
	if end or not sprite.sprite_frames.has_animation(&"powerup"):
		return
	_land_ativa = true
	sprite.play(&"powerup")

# f748 T8: clipe hurt do resgate da Segunda chance (chamado apos reaparecer_sobre). Mesmo mecanismo do powerup: a flag
# segura o idle ate o fim; walk/jump/fall/lose interrompem. So animacao: nao mexe em fisica nem em pontuacao.
func tocar_hurt() -> void:
	if end or not sprite.sprite_frames.has_animation(&"hurt"):
		return
	_land_ativa = true
	sprite.play(&"hurt")

# f748 T5: poeira e brilho da troca de cor, 1 de cada por pouso, na base do quadro do gecko (o sprite e centrado, o quadro
# tem a altura inteira da folha). So o pouso chega aqui (reaparecimento e set_color avulso nao); sem sorteio e sem tocar RNG.
func _disparar_efeitos_do_pouso() -> void:
	if efeitos == null or not is_instance_valid(efeitos):
		return
	var pes: Vector2 = _pes_global()
	# f769 T3: o brilho acompanha a troca de cor (toda troca); a poeira so no pouso vindo do ar
	# f797 T3: poeira e brilho acompanham o x da plataforma do pouso (movel); sem plataforma = fixos
	if _pouso_vindo_do_ar:
		_seguir_plataforma(EfeitoOneShot.disparar(efeitos, "poeira", pes))
	_seguir_plataforma(EfeitoOneShot.disparar(efeitos, "brilho", pes))

# f797 T3: o efeito recem-disparado (null-safe: teto de vivos ou folha ausente) segue o x de actual_platform; null = fixo
func _seguir_plataforma(efeito: EfeitoOneShot) -> void:
	if efeito != null and actual_platform != null and is_instance_valid(actual_platform):
		efeito.seguir_x(actual_platform)

# f748 T6: salto no instante do decolar (1 por pulo, nunca por frame de subida); na mesma base do pouso. Sem RNG.
func _disparar_efeito_do_salto() -> void:
	if efeitos == null or not is_instance_valid(efeitos):
		return
	# f797 T3: antes de `actual_platform = null` (o decolar roda antes dessa linha no mesmo tick), o salto segue a plataforma
	_seguir_plataforma(EfeitoOneShot.disparar(efeitos, "salto", _pes_global()))

# f769 T2: pes do gecko = base da colisao do corpo (topo da plataforma quando pousado), em coordenada global. Antes era
# sprite + altura_do_quadro/2 (+32 px), ~4,6 px abaixo da base da colisao (+27,40): a poeira nascia dentro da plataforma.
# Escolhida a base da colisao (nao a opaca do quadro) por ser a unica que o jogo garante igual ao topo da plataforma, em
# todo clipe e sem depender do recorte transparente da folha. O shape tem rotation PI e e um retangulo centrado: o centro
# global e invariante e a base e centro.y + size.y/2. O x segue o do sprite (centrado no corpo).
func _pes_global() -> Vector2:
	var forma: RectangleShape2D = collision.shape as RectangleShape2D
	return Vector2(sprite.global_position.x, collision.global_position.y + forma.size.y / 2.0)

# Fim de land volta ao idle; fim de jump com o gecko ainda subindo passa a rise. Sinal tardio de clipe ja
# interrompido (animation diferente) nao mexe em nada
func _on_sprite_animation_finished() -> void:
	if sprite.animation == &"land" or sprite.animation == &"powerup" or sprite.animation == &"hurt":
		_land_ativa = false
		sprite.play(&"idle")
	elif sprite.animation == &"jump" and velocity.y < 0:
		sprite.play(&"rise")

# Plataforma liberada (saiu da tela) vira null: parametro tipado recusa objeto liberado antes de qualquer checagem
func _descartar_plataforma_liberada() -> void:
	if not is_instance_valid(actual_platform):
		actual_platform = null

# Muda a cor do jogador para uma cor aleatória
func change_color_random():
	_descartar_plataforma_liberada()
	if Global.sem_derrota:
		# Modo sem derrota (smoke debug): sem sorteio, a cor fica COR_INICIAL
		set_color(Global.cor_inicial_efetiva())
		_iniciar_land()
		return
	# Janela de chegada: do pulo (dt_chegada, pelo scroll vigente) ate a espera maxima apos o pouso na linha de cima.
	# Sem dificuldade injetada (Player isolado) = dt 0 e sem espera: cor do instante do pouso, como antes.
	var dt_chegada: float = 0.0
	var espera: float = 0.0
	if dificuldade != null:
		dt_chegada = ReachableColors.tempo_de_pulo(scroll_efetivo())
		espera = ESPERA_MAXIMA_S
	set_color(
		ReachableColors.cor_no_pouso(Global.platforms, actual_platform, PlayArea.LARGURA, rng, dt_chegada, espera)
	)
	_iniciar_land()

# f526 T4: reposiciona o gecko sobre a plataforma alvo da Segunda chance - teleporte de resgate, nao pouso (Q2).
# Base do corpo no topo do shape dela (sem interpenetrar; o x e o dela no instante do teleporte - a fisica cuida
# do que vem depois: como em qualquer pouso, a gravidade cola o gecko no topo enquanto a plataforma desce com o
# scroll ou anda em x). Velocity zerada, estado de chao coerente, actual_platform apontando para a alvo e colisao
# reavaliada pela cor vigente (ou cor livre, se o Camaleao esta ativo - este metodo nunca toca Global.cor_livre).
# `cor_a_assumir >= 0` diferente da cor atual = fallback do ADR 0014 (o gecko assume a cor da plataforma);
# -1 ou igual mantem a cor. Sem lose_game e sem animacao de derrota: quem chama e o resgate da Stage (T5).
func reaparecer_sobre(plataforma: Platform, cor_a_assumir: int = -1) -> void:
	velocity = Vector2.ZERO
	on_ground = true
	jumping = false
	can_change_color = false
	_guarda_reaparecimento = true
	actual_platform = plataforma
	if cor_a_assumir >= 0 and int(cor_a_assumir) != int(color):
		# Fallback: assume a cor da alvo (set_color ja reavalia as demais plataformas pelo Global)
		set_color(cor_a_assumir)
	else:
		# Cor mantida: so reavalia a colisao das demais pela cor vigente
		Global.player_color_changed(color, plataforma)
	# O Global nao reavalia a plataforma atual (o pouso normal conta com ela solida desde o ultimo pulo); no
	# fallback a alvo vinha atravessavel (era de outra cor) - sem isto o gecko cairia dentro dela no frame seguinte.
	plataforma.player_color_changed(color)
	global_position = Vector2(plataforma.global_position.x, _y_no_topo(plataforma))


# y global que poe a base do corpo do gecko exatamente no topo do shape da plataforma (tocando, sem interpenetrar).
# O shape do Player tem rotation PI e e um retangulo centrado: o AABB e invariante a rotacao de 180 graus.
func _y_no_topo(plataforma: Platform) -> float:
	var forma_alvo: RectangleShape2D = plataforma.shape.shape as RectangleShape2D
	var topo: float = plataforma.global_position.y + plataforma.shape.position.y - forma_alvo.size.y / 2.0
	var forma_corpo: RectangleShape2D = collision.shape as RectangleShape2D
	var base_corpo: float = collision.position.y + forma_corpo.size.y / 2.0
	return topo - base_corpo

# Scroll vigente da partida (curva do estagio vezes o fator do power-up de desaceleracao, f522 T4):
# a previsao de cor da janela de chegada usa o scroll que de fato move o mundo. Sem dificuldade = 0.
func scroll_efetivo() -> float:
	if dificuldade == null:
		return 0.0
	var fator: float = power_up_estado.fator_scroll() if power_up_estado != null else 1.0
	return DifficultySnapshot.de(dificuldade).get_scroll() * fator * fator_scroll_forcado

# Retorna se o jogador está atualmente pulando
func is_jumping() -> bool:
	return jumping

# Retorna se o jogo terminou para este jogador
func is_end() -> bool:
	return end

# Termina o jogo para o jogador (quando perde)
func lose_game():
	end = true
	collision.call_deferred("set_disabled", true)
	detector.call_deferred("set_disabled", true)
	_land_ativa = false
	sprite.play(&"lose")

# Wrap horizontal puro: x > width volta por width; x < 0 entra por width; x em [0, width] nao muda
static func wrap_x(x: float, width: float) -> float:
	if x > width:
		return x - width
	if x < 0.0:
		return x + width
	return x
