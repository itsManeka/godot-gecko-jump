extends CharacterBody2D

class_name Platform

# f562 T5 (D5): emitido no colapso, antes do queue_free; o Stage toca o platform_break no player dele (sobrevive a
# plataforma). Sem ouvinte (Platform montada fora do Stage) nada acontece. Inerte com Global.sem_derrota.
signal colapsou

# Velocidade de movimento da plataforma (negativa = esquerda)
@export var speed = 0
# Cor da plataforma (definida no editor)
@export var color: Enums.COLOR = Enums.COLOR.AMARELO

# Tremor horizontal do Visual nos ultimos segundos do atraso de desmoronamento
const AVISO_TREMOR_S := 0.3
const TREMOR_AMPLITUDE := 2.0
# Aviso de troca de cor (nos ultimos segundos do ciclo): alterna cor atual/proxima a ~6 Hz e pulsa o alfa
# (pista nao cromatica, legivel a daltonico). Sem icone fixo.
const AVISO_FASES_POR_S := 12.0
const AVISO_ALFA_BAIXO := 0.55
# Camada de fisica do corpo do gecko (Player, camada padrao 1)
const CAMADA_GECKO := 1
# Plataforma que pisca: invisivel = fantasma (alfa baixo, sem colisao); aviso = flicker de alfa (10 ciclos/s = 20 fases/s,
# ver PISCA_AVISO_FASES_POR_S) mantendo a cor.
# O alfa vive no proprio no (nao em Visual.modulate, canal do aviso da cicladora).
const PISCA_ALFA_FANTASMA := 0.2
const PISCA_AVISO_ALFA_BAIXO := 0.35
const PISCA_AVISO_FASES_POR_S := 20.0

# Rachadura: estagio 1 ao iniciar (atraso > AVISO_TREMOR_S), 2 em _tempo_restante <= AVISO_TREMOR_S, 3 em <= 0.1
const RACHADURA_ESTAGIO_3_S := 0.1
var _estagio_rachadura := 0
# Verdadeiro depois que o desmoronamento termina (colisao desligada de vez)
var desmoronada := false
var _travada := false
var _cor_pendente := -1
var _tempo_aviso := 0.0
var _em_aviso_visual := false
var _desmoronando := false
var _atraso_total := 0.0
var _tempo_restante := 0.0
var _modificadores: Array = []
# Largura exibida (px logicos), fatias [ponta_L, miolo, ponta_R], quadro 0 do idle da cor atual e topo do desenho nele
var _largura := LARGURA_PREFAB
var _fatias: Array[Control] = []
var _miolo: Control = null
var _quadro: AtlasTexture = null
var _topo_desenho := 0
# Linha da superficie (1a linha opaca do miolo) no quadro da cor atual: ancora as fatias, nao o bbox
var _superficie_miolo := 0
# Clipe corrente da folha da cor (idle em loop; land toca uma vez e volta ao idle, ou ao estagio de rachadura se ha
# um; break toca uma vez no colapso e libera o no), indice do quadro nele e tempo ja gasto no quadro (s)
const CLIPE_IDLE := &"idle"
const CLIPE_LAND := &"land"
const CLIPE_CRACK := &"crack"
const CLIPE_BREAK := &"break"
# Troca real de cor: change_out (familia da cor antiga) -> neutro -> change_in (familia da cor nova) -> idle. O neutro
# nao e clipe da folha: segura a silhueta (ultimo quadro do change_out, igual nas 4 cores) por NEUTRO_S entre as familias.
const CLIPE_CHANGE_OUT := &"change_out"
const CLIPE_CHANGE_IN := &"change_in"
const CLIPE_NEUTRO := &"neutro"
const NEUTRO_S := 0.04
# Tolerancia da soma de duracoes em float (a soma de 5 quadros nao fecha exata)
const EPS_QUADRO_S := 0.000001
var _frames_atual: SpriteFrames = null
var _clipe: StringName = CLIPE_IDLE
var _idx_quadro := 0
var _t_quadro := 0.0
var _snapshot: DifficultySnapshot = null
# Invisivel por piscar: a colisao fica desligada. _pisca_pendente = reaparecer adiado porque o gecko (mesma cor)
# ainda sobrepoe o corpo; a colisao liga no frame em que ele sai.
var _pisca_oculta := false
var _pisca_pendente := false
var _tempo_aviso_pisca := 0.0
# Tipo de power-up desta plataforma (&"" = nenhum) e o icone filho; o icone nunca entra em Global.platforms
var tipo_power_up: StringName = &""
var icone_power_up: Node2D = null
# Icone ja coletado, tocando o `collect` (f748 T3): referencia separada, para `icone_power_up` ser null no pouso. Vira
# null no fim do clipe (o icone se libera); plataforma liberada antes leva o icone junto (e filho dela).
var icone_em_coleta: PowerUpIcone = null
# Margem transparente (px) abaixo do desenho de cada item no quadro 32 x 32 do `idle` (a menor entre os quadros; o
# teste a remede no PNG). Tipo sem item (glifo) = 0.
const MARGEM_PE_ITEM := {
	&"camaleao": 4.0,
	&"segunda_chance": 5.0,
	&"desacelera": 7.0,
}
# Quanto (px) o desenho do item afunda na linha da superficie
const AFUNDA_ICONE_PX := 1.0
# Desvio horizontal (px/s, negativo = esquerda) somado a `speed` pelo modificador de movimento; 0 = sem efeito
var desvio_vx: float = 0.0

# Desenho em 3 fatias por codigo (ponta_L, miolo, ponta_R) do quadro 128 da familia da cor. O quadro tem folga de 16 px
# de cada lado da peca de 96: as pontas vem das colunas 0..36 e 92..128 (20 px do corpo + a folga, que passa para fora
# da borda), o miolo repete 1:1 as colunas 36..92.
const QUADRO_PX := 128.0
const PONTA_PX := 20.0
const FOLGA_PX := 16.0
const COL_MIOLO := 36.0
const COL_MIOLO_FIM := 92.0
const COL_PONTA_DIR := 92.0
# Largura nominal do prefab (colisao e visual)
const LARGURA_PREFAB := 120.0

# Referencias aos nós filhos. Canais visuais, um dono cada: textura das fatias = cor (_aplicar_cor/aviso),
# Visual.modulate.a = pulso do aviso da cicladora, Platform.modulate.a = piscante, Visual.position.x = tremor.
@onready var visual: Node2D = $Visual
@onready var shape = $CollisionShape2D
# f562 T5: cue da rachadura (sem tipo: o teste troca por um espiao)
@onready var crackaudio = $CrackAudio

# Inicializa a plataforma
func _ready():
	# Movimento livre (MOTION_MODE_FLOATING), sem logica de chao: a plataforma so desliza no eixo X
	motion_mode = MOTION_MODE_FLOATING
	Global.add_platform(self)
	_criar_fatias()
	_aplicar_textura(color)
	# Os nos filhos so existem aqui: o ao_criar dos modificadores (ex.: set_largura) roda neste ponto
	for modificador in _modificadores:
		modificador.ao_criar(self, _snapshot)
	_atualizar_pisca(0.0, true)
	_posicionar_icone()
	_regra_de_cor_no_nascimento()

# Sai de Global.platforms sempre que sai da arvore (queue_free do gerador, troca de cena, saida de tela)
func _exit_tree():
	Global.remove_platform(self)

# Guarda a lista de modificadores e o snapshot; o gerador chama antes do add_child
func definir_modificadores(lista: Array, snapshot: DifficultySnapshot) -> void:
	_modificadores = lista
	_snapshot = snapshot

# Soma 1 modificador a lista (lista nova: a do gerador e compartilhada); antes do add_child. O palco da aula marca a racha assim.
func acrescentar_modificador(modificador: PlatformModifier) -> void:
	_modificadores = _modificadores + [modificador]

# Power-up sorteado pelo gerador (vazio = nenhum). Com tipo, a plataforma ganha um icone filho (Node2D sem colisao);
# o gerador chama antes do add_child e o icone se posiciona no _ready (o Visual so existe ali).
func definir_power_up(tipo: StringName) -> void:
	tipo_power_up = tipo
	if tipo == &"":
		return
	var icone := PowerUpIcone.new()
	icone.tipo = tipo
	icone_power_up = icone
	add_child(icone)
	# Toca o spawn e entra em idle (o relogio so corre com o icone na tela)
	icone.iniciar_spawn()

# Topo real do desenho (1a linha de pixels do quadro, com os enfeites) no espaco da Platform; varia por familia (a
# ancora e a superficie do miolo, nao o bbox). O Visual nao tem scale.
func topo_visual() -> float:
	return visual.position.y + _fatias[0].position.y + _topo_desenho

# f753 T5: y global do topo da colisao (a superficie onde o gecko pisa); a Stage decide "a vista" por ele (y >= 0 da area de jogo)
func topo_global() -> float:
	var forma: RectangleShape2D = shape.shape as RectangleShape2D
	return global_position.y + shape.position.y - forma.size.y / 2.0

# f753 T5: plataforma do tipo que racha (modificador de desmoronamento), antes e depois de o gecko pousar nela
func e_que_racha() -> bool:
	for modificador in _modificadores:
		if modificador is PlatformCrumble:
			return true
	return false

# Mecanicas cujo efeito esta plataforma carrega de fato: menores sem estreitar e piscante inerte nao contam. A speed por
# linha nao esta aqui (e da linha). So leitura.
func mecanicas_com_efeito() -> Array[StringName]:
	var nomes: Array[StringName] = []
	for modificador in _modificadores:
		if modificador is PlatformNarrower and _largura >= LARGURA_PREFAB:
			continue
		if modificador is PlatformBlink and not modificador.esta_ativo():
			continue
		var nome: StringName = PlatformModifiers.nome_de(modificador)
		if nome != &"":
			nomes.append(nome)
	return nomes

# Retangulo da colisao em coordenadas do viewport (ja com o deslocamento da camera)
func retangulo_na_tela() -> Rect2:
	var forma: RectangleShape2D = shape.shape as RectangleShape2D
	return get_global_transform_with_canvas() * Rect2(shape.position - forma.size / 2.0, forma.size)

# Icone centrado no x da plataforma e apoiado na linha da superficie, com o desenho AFUNDA_ICONE_PX abaixo dela. A
# linha nao depende da familia, entao a troca de cor nao reposiciona.
func _posicionar_icone() -> void:
	if icone_power_up == null:
		return
	var margem: float = MARGEM_PE_ITEM.get(tipo_power_up, 0.0)
	icone_power_up.position = Vector2(0.0, linha_superficie_pes() + AFUNDA_ICONE_PX + margem - PowerUpIcone.LADO_PX / 2.0)


# f522 T3 (C603): so com o efeito de cor livre ativo a regra vigente e aplicada no nascimento (piscar oculto
# segue atravessavel). Sem efeito nada muda: vale o default da cena (solida) ate a 1a reavaliacao do Player,
# como antes do power-up.
func _regra_de_cor_no_nascimento() -> void:
	if Global.cor_livre:
		player_color_changed(Global.cor_gecko)

# Pouso confirmado do jogador: despacha o hook aos modificadores e devolve o power-up da plataforma
# (consumido aqui: o tipo zera e o icone passa a `icone_em_coleta`, que toca o collect e se libera; &"" = nao tinha ou
# ja foi coletado)
func notificar_pouso() -> StringName:
	_iniciar_land()
	var tipo: StringName = _consumir_power_up()
	for modificador in _modificadores:
		modificador.ao_pousar(self, _snapshot)
	return tipo


# Coleta unica: devolve o tipo desta plataforma e limpa o seu power-up (o icone toca o collect e se libera ao fim)
func _consumir_power_up() -> StringName:
	var tipo: StringName = tipo_power_up
	tipo_power_up = &""
	if icone_power_up != null:
		var icone := icone_power_up as PowerUpIcone
		icone_power_up = null
		if is_instance_valid(icone):
			icone_em_coleta = icone
			icone.coleta_concluida.connect(_ao_fim_da_coleta, CONNECT_ONE_SHOT)
			# Sem o clipe `collect` o icone se libera na hora (e o sinal limpa a referencia)
			icone.iniciar_coleta()
	return tipo

func _ao_fim_da_coleta() -> void:
	icone_em_coleta = null

# Largura da colisao e do visual; o shape e duplicado por instancia (o sub_resource da cena e compartilhado).
# Sem scale no corpo; AreaCheck fica como esta; o notifier so tem `scale.y` fixo na cena para cobrir a altura do visual (ADR 0016).
func set_largura(largura: float) -> void:
	var forma: RectangleShape2D = (shape.shape as RectangleShape2D).duplicate()
	forma.size.x = largura
	shape.shape = forma
	# As 3 fatias cobrem a largura pedida em px logicos, sem scale; ficam centradas em x
	_largura = largura
	_atualizar_fatias()

# Inicia a contagem do desmoronamento (uma vez); ao fim a colisao some de vez e a plataforma sai da arvore
func iniciar_desmoronamento(atraso: float) -> void:
	if _desmoronando or desmoronada:
		return
	_desmoronando = true
	_atraso_total = atraso
	_tempo_restante = atraso
	# Fora da arvore (sem pai) o AudioStreamPlayer nao toca: sem cue, sem erro
	if not Global.sem_derrota and is_inside_tree():
		crackaudio.play()
	if atraso > AVISO_TREMOR_S:
		_definir_estagio_rachadura(1)

func _avancar_desmoronamento(delta: float) -> void:
	if desmoronada:
		return
	_tempo_restante -= delta
	if _tempo_restante <= 0.0:
		_desmoronando = false
		desmoronada = true
		shape.disabled = true
		visual.position.x = 0.0
		# A plataforma toca o break (colisao ja desligada) e so e liberada ao fim do clipe (_fim_do_clipe)
		_iniciar_break()
		if not Global.sem_derrota:
			colapsou.emit()
		return
	if _tempo_restante <= RACHADURA_ESTAGIO_3_S:
		_definir_estagio_rachadura(3)
	elif _tempo_restante <= AVISO_TREMOR_S:
		_definir_estagio_rachadura(2)
	if _tempo_restante <= minf(AVISO_TREMOR_S, _atraso_total):
		visual.position.x = TREMOR_AMPLITUDE if int(_tempo_restante * 40.0) % 2 == 0 else -TREMOR_AMPLITUDE

# Estagio da rachadura = quadro do clipe crack do corpo (1..3 -> quadros 0..2, parado); 0 = sem rachadura (idle)
func _definir_estagio_rachadura(estagio: int) -> void:
	_estagio_rachadura = estagio
	# Durante o land o estagio so e guardado: ao fim do land o clipe vira o crack desse estagio
	if _clipe == CLIPE_LAND or _em_troca():
		return
	if estagio > 0:
		_definir_clipe(CLIPE_CRACK, estagio - 1)
	elif _clipe == CLIPE_CRACK:
		_definir_clipe(CLIPE_IDLE, 0)

# Clipe corrente e quadro nele (leitura publica para teste e para os proximos clipes)
func clipe_corrente() -> StringName:
	return _clipe

func quadro_corrente() -> int:
	return _idx_quadro

# Pouso confirmado: toca o land uma vez. Desmoronada (a quebra ja esta em curso) e invisivel por piscar nao o recebem;
# pouso repetido durante o land nao empilha nem reinicia o clipe.
func _iniciar_land() -> void:
	if desmoronada or _pisca_oculta or _clipe == CLIPE_LAND or _em_troca():
		return
	_definir_clipe(CLIPE_LAND, 0)

func _definir_clipe(clipe: StringName, indice: int) -> void:
	_clipe = clipe
	_idx_quadro = indice
	_t_quadro = 0.0
	_atualizar_quadro()

# Fim do land: o estagio de rachadura (se ja nasceu) prevalece sobre o idle
func _fim_do_clipe() -> void:
	if _clipe == CLIPE_BREAK:
		queue_free()
		return
	if _clipe == CLIPE_CHANGE_OUT:
		_definir_clipe(CLIPE_NEUTRO, 0)
		return
	if _clipe != CLIPE_LAND and _clipe != CLIPE_CHANGE_IN:
		return
	if _estagio_rachadura >= 1:
		_definir_clipe(CLIPE_CRACK, _estagio_rachadura - 1)
	else:
		_definir_clipe(CLIPE_IDLE, 0)

# Avanca o relogio do clipe (idle em loop, land uma vez); os demais clipes seguem o estagio, nao o tempo
func _avancar_clipe(delta: float) -> void:
	if _clipe == CLIPE_NEUTRO:
		_t_quadro += delta
		if _t_quadro + EPS_QUADRO_S >= NEUTRO_S:
			_iniciar_change_in()
		return
	# Modo idle parado (so smoke debug): o idle fica no quadro 0; os demais clipes avancam normalmente
	if Global.idle_parado and _clipe == CLIPE_IDLE:
		return
	if _frames_atual == null or not [CLIPE_IDLE, CLIPE_LAND, CLIPE_BREAK, CLIPE_CHANGE_OUT, CLIPE_CHANGE_IN].has(_clipe):
		return
	var velocidade := _frames_atual.get_animation_speed(_clipe)
	var total := _frames_atual.get_frame_count(_clipe)
	if velocidade <= 0.0 or total == 0:
		return
	_t_quadro += delta
	var mudou := false
	while true:
		var duracao := _frames_atual.get_frame_duration(_clipe, _idx_quadro) / velocidade
		if duracao <= 0.0 or _t_quadro + EPS_QUADRO_S < duracao:
			break
		_t_quadro = maxf(_t_quadro - duracao, 0.0)
		if _idx_quadro + 1 < total:
			_idx_quadro += 1
			mudou = true
		elif _frames_atual.get_animation_loop(_clipe):
			_idx_quadro = 0
			mudou = true
		else:
			_fim_do_clipe()
			return
	if mudou:
		_atualizar_quadro()

# Recorte do quadro corrente da cor nas fatias
func _atualizar_quadro() -> void:
	if _frames_atual == null:
		return
	# O neutro mostra o ultimo quadro do change_out (a silhueta)
	var clipe := CLIPE_CHANGE_OUT if _clipe == CLIPE_NEUTRO else _clipe
	var total := _frames_atual.get_frame_count(clipe)
	if total == 0:
		return
	_idx_quadro = clampi(_idx_quadro, 0, total - 1)
	var indice := total - 1 if _clipe == CLIPE_NEUTRO else _idx_quadro
	_quadro = _frames_atual.get_frame_texture(clipe, indice) as AtlasTexture
	_atualizar_fatias()

# Troca real de cor em curso (change_out, neutro ou change_in)
func _em_troca() -> bool:
	return _clipe == CLIPE_CHANGE_OUT or _clipe == CLIPE_NEUTRO or _clipe == CLIPE_CHANGE_IN

# Familia da cor no desenho (folha e topo) sem tocar no quadro: cada fase da troca escolhe a sua
func _usar_familia(cor: int) -> void:
	var sf := PlatformVisuais.frames(cor)
	if sf == null:
		return
	_frames_atual = sf
	_topo_desenho = PlatformVisuais.topo_desenho(cor)
	_superficie_miolo = PlatformVisuais.superficie_miolo(cor)

# Sai do neutro: change_in na familia da cor nova (sem o clipe na folha, vai direto ao idle)
func _iniciar_change_in() -> void:
	_usar_familia(color)
	var tem := _frames_atual != null and _frames_atual.has_animation(CLIPE_CHANGE_IN) and _frames_atual.get_frame_count(CLIPE_CHANGE_IN) > 0
	_definir_clipe(CLIPE_CHANGE_IN if tem else CLIPE_IDLE, 0)

# Inicio da troca visual: change_out na familia da cor antiga (a cor logica e a colisao ja mudaram). Break em curso nao
# e interrompido; sem folha ou sem o clipe a textura da cor nova entra direto.
func _iniciar_troca_visual(antiga: int) -> void:
	if _clipe == CLIPE_BREAK:
		return
	# Desmoronada e rachando: o estagio da rachadura (pista de perigo) segue visivel; a familia nova entra direto no crack
	if desmoronada or _clipe == CLIPE_CRACK:
		_aplicar_textura(color)
		return
	var sf_antiga := PlatformVisuais.frames(antiga)
	if sf_antiga == null or not sf_antiga.has_animation(CLIPE_CHANGE_OUT) or sf_antiga.get_frame_count(CLIPE_CHANGE_OUT) == 0:
		_aplicar_textura(color)
		return
	_usar_familia(antiga)
	_definir_clipe(CLIPE_CHANGE_OUT, 0)

# Colapso: toca o break (6 quadros, uma vez). Sem folha carregada ou sem o clipe nao ha o que esperar: libera ja.
func _iniciar_break() -> void:
	# Colapso no meio da troca: o break e da familia da cor corrente
	if _em_troca():
		_usar_familia(color)
	if _frames_atual == null or not _frames_atual.has_animation(CLIPE_BREAK) or _frames_atual.get_frame_count(CLIPE_BREAK) == 0:
		queue_free()
		return
	_definir_clipe(CLIPE_BREAK, 0)

# Processa o movimento da plataforma
func _physics_process(delta):
	if _desmoronando:
		_avancar_desmoronamento(delta)
	if _cor_pendente >= 0 and not desmoronada and not _gecko_prenderia(_cor_pendente):
		_aplicar_cor(_cor_pendente)
	for modificador in _modificadores:
		# O relogio do piscar so corre com a partida em andamento (o menu/derrota nao o avanca) e fora do modo sem derrota
		if modificador is PlatformBlink and not _pisca_corre():
			continue
		# f795: o ciclo de cor so corre com a partida iniciada (overlay de derrota e menu zeram `iniciado`). Sem o termo
		# do modo sem derrota: la `iniciado` segue verdadeiro e o ciclo continua.
		if modificador is PlatformColorCycle and not Global.is_iniciado():
			continue
		modificador.ao_processar(self, delta)
	# Aviso congelado junto do ciclo: parado mantem o visual que tinha (nao chama _limpar_aviso_visual)
	if Global.is_iniciado():
		_atualizar_aviso(delta)
	_atualizar_pisca(delta)
	# f756 T7: fora da partida o clipe de troca de cor (change_out/neutro/change_in) congela atras do overlay de derrota;
	# idle, land, crack e break seguem como antes (idle parado so por `Global.idle_parado`)
	if Global.is_iniciado() or not _em_troca():
		_avancar_clipe(delta)
	if !Global.is_iniciado():
		return

	velocity = Vector2(-speed + desvio_vx, 0)
	move_and_slide()

# Verdadeiro quando a plataforma realmente anda: tem velocidade base e a partida ja comecou.
# Modificador de movimento so avanca a fase com isto (evita deriva antes da partida e em plataforma parada).
func em_movimento() -> bool:
	return speed != 0 and Global.is_iniciado()

# Define a velocidade de movimento da plataforma
func set_speed(new_speed):
	speed = new_speed

# Define a cor da plataforma
func set_color(new_color):
	color = new_color

# Retorna a cor atual da plataforma
func get_color():
	return color

# Ativa/desativa a colisão baseado na cor do jogador. Cor livre (Camaleao, f522 T3): qualquer cor colide.
# Desmoronada e invisivel por piscar nunca reativam — a excecao vale tambem com cor livre.
func player_color_changed(player_color):
	if desmoronada or _pisca_oculta or _pisca_pendente:
		shape.disabled = true  # Desmoronada e invisivel por piscar nunca reativam
	elif Global.cor_livre or player_color == color:
		shape.disabled = false  # Mesma cor ou cor livre (Camaleao): jogador pode colidir
	else:
		shape.disabled = true   # Jogador passa através (cor diferente)

# Modificador de ciclo de cor desta plataforma (nulo se nao for cicladora)
func obter_ciclo() -> PlatformColorCycle:
	for modificador in _modificadores:
		if modificador is PlatformColorCycle:
			return modificador
	return null

# O gecko esta nesta plataforma: o ciclo congela (Global registra a cada player_color_changed)
func esta_travada() -> bool:
	return _travada

func definir_travada(valor: bool) -> void:
	_travada = valor

# Em curso de desmoronamento (o atraso conta e a plataforma ainda colide, mas esta prestes a sumir). Leitor
# publico para ReachableColors.entradas_de_plataformas (f526 T3): o alvo da Segunda chance exclui quem esta assim.
func esta_desmoronando() -> bool:
	return _desmoronando

# Invisivel por piscar (fantasma sem colisao). Leitor publico para ReachableColors.entradas_de_plataformas (f526 T3).
func esta_pisca_oculta() -> bool:
	return _pisca_oculta

# Troca a cor da plataforma (ciclo). Se o gecko esta com o corpo sobreposto e a troca a tornaria solida,
# a troca espera ele sair (evita prende-lo dentro da colisao).
# Com a troca adiada (_cor_pendente) o ciclo ja avancou o indice: ciclo.cor_atual() difere de `color` ate a troca
# aplicar. Inofensivo para a previsao: o gecko esta sobreposto, entao nao ha pouso nem candidata nessa plataforma.
func trocar_cor(nova: int) -> void:
	if _gecko_prenderia(nova):
		_cor_pendente = nova
		return
	_aplicar_cor(nova)

func _aplicar_cor(nova: int) -> void:
	var antiga := int(color)
	color = nova as Enums.COLOR
	_cor_pendente = -1
	_limpar_aviso_visual()
	player_color_changed(Global.cor_gecko)
	_iniciar_troca_visual(antiga)

# Fim do aviso (ou troca aplicada): alfa e relogio do aviso voltam ao normal
func _limpar_aviso_visual() -> void:
	_tempo_aviso = 0.0
	_em_aviso_visual = false
	visual.modulate = Color.WHITE

# A cor da plataforma e a familia da esteira (quadro 0 do idle nas fatias), nunca o modulate
func _aplicar_textura(cor: int) -> void:
	var sf := PlatformVisuais.frames(cor)
	if sf == null:
		return
	_frames_atual = sf
	_topo_desenho = PlatformVisuais.topo_desenho(cor)
	_superficie_miolo = PlatformVisuais.superficie_miolo(cor)
	_atualizar_quadro()


# Cria as 3 fatias (Controls inertes: o jogo e de toque, nada captura mouse nem foco)
func _criar_fatias() -> void:
	var ponta_esq := _nova_textura_rect("PontaEsq")
	_miolo = Control.new()
	_miolo.name = "Miolo"
	_miolo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_miolo.focus_mode = Control.FOCUS_NONE
	# O miolo repete a regiao de origem em escala 1:1; a ultima repeticao e recortada pelo proprio Control
	_miolo.clip_contents = true
	var ponta_dir := _nova_textura_rect("PontaDir")
	_fatias = [ponta_esq, _miolo, ponta_dir]
	for i in _fatias.size():
		visual.add_child(_fatias[i])
		visual.move_child(_fatias[i], i)
	_atualizar_fatias()


# TextureRect inerte com um AtlasTexture proprio (o recorte muda por quadro e por largura)
func _nova_textura_rect(nome: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = nome
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.focus_mode = Control.FOCUS_NONE
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var recorte := AtlasTexture.new()
	recorte.filter_clip = true
	rect.texture = recorte
	return rect


# Geometria (largura) e recorte (quadro da cor) das fatias. O corpo (ponta 20 + miolo + ponta 20) soma _largura; as
# pontas passam FOLGA_PX para fora da borda do corpo (a folga do quadro e usada pelo break)
func _atualizar_fatias() -> void:
	if _fatias.is_empty():
		return
	# Visual em pixel inteiro: largura arredondada (.5 para longe de zero) e bordas inteiras, para as fatias encostarem
	# sem vao (a fracao deixava um risco vazio). Com largura impar a borda direita fica 1 px alem da esquerda. A colisao
	# segue a largura pedida, sem arredondar.
	var largura := roundf(_largura)
	var miolo_w := maxf(largura - 2.0 * PONTA_PX, 0.0)
	var esq := -floorf(largura / 2.0)
	var dir := esq + largura
	# Ancora a superficie do miolo (nao o bbox, que traz enfeites) na base desenhada dos pes do gecko: topo da colisao
	# (lido do shape) + FOLGA_PES_GECKO. Linha inteira (as fatias ja estao em pixel inteiro). A colisao nao muda.
	var forma := shape.shape as RectangleShape2D
	var topo_colisao: float = shape.position.y - forma.size.y / 2.0
	var y: float = roundf(topo_colisao + PlatformVisuais.FOLGA_PES_GECKO - float(_superficie_miolo))
	_posicionar_textura(_fatias[0] as TextureRect, Vector2(esq - FOLGA_PX, y), COL_MIOLO, 0.0)
	_miolo.position = Vector2(esq + PONTA_PX, y)
	_miolo.size = Vector2(miolo_w, QUADRO_PX)
	_ajustar_repeticoes(miolo_w)
	_posicionar_textura(_fatias[2] as TextureRect, Vector2(dir - PONTA_PX, y), QUADRO_PX - COL_PONTA_DIR, COL_PONTA_DIR)


# f756 T5: y (espaco da Platform) da linha da superficie do miolo, sempre inteiro (a fatia e arredondada em
# _atualizar_fatias). O Player ancora o sprite nessa linha para os dois arredondarem juntos na tela.
func linha_superficie_pes() -> float:
	if _fatias.is_empty():
		return shape.position.y - (shape.shape as RectangleShape2D).size.y / 2.0 + PlatformVisuais.FOLGA_PES_GECKO
	return visual.position.y + (_fatias[0] as Control).position.y + float(_superficie_miolo)


# Repeticoes 1:1 do miolo (56 px de origem cada) ate cobrir miolo_w; sobra e recortada pelo Control
func _ajustar_repeticoes(miolo_w: float) -> void:
	var largura_rep := COL_MIOLO_FIM - COL_MIOLO
	var quantas := int(ceilf(miolo_w / largura_rep))
	while _miolo.get_child_count() > quantas:
		var sobra := _miolo.get_child(_miolo.get_child_count() - 1)
		_miolo.remove_child(sobra)
		sobra.queue_free()
	while _miolo.get_child_count() < quantas:
		_miolo.add_child(_nova_textura_rect("Repeticao%d" % _miolo.get_child_count()))
	for i in quantas:
		_posicionar_textura(_miolo.get_child(i) as TextureRect, Vector2(i * largura_rep, 0.0), largura_rep, COL_MIOLO)


# Posiciona o TextureRect e recorta o quadro da cor: `largura_origem` colunas a partir de `coluna`, exibidas 1:1
func _posicionar_textura(rect: TextureRect, posicao: Vector2, largura_origem: float, coluna: float) -> void:
	rect.position = posicao
	rect.size = Vector2(largura_origem, QUADRO_PX)
	if _quadro == null:
		return
	var recorte := rect.texture as AtlasTexture
	recorte.atlas = _quadro.atlas
	recorte.region = Rect2(_quadro.region.position + Vector2(coluna, 0.0), Vector2(largura_origem, QUADRO_PX))

# Verdadeiro se a cor `nova` tornaria a plataforma solida para o gecko que ainda sobrepoe o corpo dela
func _gecko_prenderia(nova: int) -> bool:
	if desmoronada or nova != int(Global.cor_gecko) or not shape.disabled:
		return false
	return _gecko_sobrepoe_corpo()

# Verdadeiro se o corpo do gecko sobrepoe a forma de colisao desta plataforma agora
func _gecko_sobrepoe_corpo() -> bool:
	if not is_inside_tree():
		return false
	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = shape.shape
	consulta.transform = shape.global_transform
	consulta.collision_mask = CAMADA_GECKO
	consulta.collide_with_bodies = true
	return not get_world_2d().direct_space_state.intersect_shape(consulta, 1).is_empty()

# Aviso visual nos segundos finais do ciclo: cor atual/proxima alternando e alfa pulsando; fora dele, normal
func _atualizar_aviso(delta: float) -> void:
	var ciclo := obter_ciclo()
	var avisar := ciclo != null and ciclo.em_aviso() and not _travada and not desmoronada
	if not avisar:
		if _em_aviso_visual:
			_limpar_aviso_visual()
			_aplicar_textura(color)
		return
	_em_aviso_visual = true
	_tempo_aviso += delta
	var fase_proxima := int(_tempo_aviso * AVISO_FASES_POR_S) % 2 == 1
	_aplicar_textura(ciclo.proxima_cor() if fase_proxima else color)
	visual.modulate = Color(1.0, 1.0, 1.0, AVISO_ALFA_BAIXO if fase_proxima else 1.0)

# Modificador de piscar desta plataforma (nulo se nao for piscante)
func obter_pisca() -> PlatformBlink:
	for modificador in _modificadores:
		if modificador is PlatformBlink:
			return modificador
	return null

# O relogio do piscar corre so com a partida iniciada e fora do modo sem derrota (inerte)
func _pisca_corre() -> bool:
	return Global.is_iniciado() and not Global.sem_derrota

# Aplica visibilidade/colisao/aviso do piscar. `inicial` aplica o estado de nascimento mesmo antes da partida.
func _atualizar_pisca(delta: float, inicial: bool = false) -> void:
	var pisca := obter_pisca()
	if pisca == null:
		return
	if _pisca_pendente:
		_resolver_pisca_pendente()
	var inerte := Global.sem_derrota or not pisca.esta_ativo()
	if not inerte and not inicial and not Global.is_iniciado():
		return
	# Travada (gecko em cima) nunca some; o relogio do modificador ja esta congelado
	var visivel := inerte or _travada or pisca.esta_visivel()
	_definir_pisca_oculta(not visivel)
	_atualizar_alfa_pisca(pisca, delta, inerte)

func _definir_pisca_oculta(oculta: bool) -> void:
	if oculta == _pisca_oculta:
		return
	_pisca_oculta = oculta
	if oculta:
		_pisca_pendente = false
		shape.disabled = true
		return
	# Reaparecer: com o gecko (mesma cor) sobrepondo o corpo, a colisao espera ele sair
	if int(Global.cor_gecko) == int(color) and not desmoronada and _gecko_sobrepoe_corpo():
		_pisca_pendente = true
		shape.disabled = true
		return
	player_color_changed(Global.cor_gecko)

func _resolver_pisca_pendente() -> void:
	if int(Global.cor_gecko) == int(color) and _gecko_sobrepoe_corpo():
		return
	_pisca_pendente = false
	player_color_changed(Global.cor_gecko)

func _atualizar_alfa_pisca(pisca: PlatformBlink, delta: float, inerte: bool) -> void:
	var alfa := 1.0
	if _pisca_oculta:
		alfa = PISCA_ALFA_FANTASMA
		_tempo_aviso_pisca = 0.0
	elif pisca.em_aviso() and not _travada and not desmoronada and not inerte:
		_tempo_aviso_pisca += delta
		if int(_tempo_aviso_pisca * PISCA_AVISO_FASES_POR_S) % 2 == 1:
			alfa = PISCA_AVISO_ALFA_BAIXO
	else:
		_tempo_aviso_pisca = 0.0
	modulate.a = alfa

# Remove a plataforma quando sai da tela
func _on_VisibilityNotifier2D_screen_exited():
	queue_free()
