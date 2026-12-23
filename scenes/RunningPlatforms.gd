extends Node2D

# Gerador de grupos de plataformas em movimento

# Prefab da plataforma para instanciar
const pre_platform = preload("res://scenes/Platform.tscn")

# Tipo de plataforma que este gerador cria (definido no editor)
@export var platform_type: Enums.PLATFORM_TYPE = Enums.PLATFORM_TYPE.STATIC

# Só o gerador inicial liga: garante 1 estática com a cor inicial do jogador (Enums.COR_INICIAL)
@export var garantir_cor_inicial: bool = false

# Referencias aos nós filhos
@onready var generate_timer = $Timer
@onready var check_generate = $CheckGenerate

# Velocidade de movimento das plataformas geradas
var speed = 0

# Sorteio das moveis: null = randi() global; teste injeta um rng de seed fixa
var rng: RandomNumberGenerator = null

# RNG separado para a cor das moveis (canal cor_movel da RowSeed): o consumo e condicionado a janela do
# gecko (ReachableColors), entao nao pode compartilhar o rng do layout (deslocaria tipo/x/mecanicas conforme
# a jogada). null = cai no rng (testes que injetam so rng) ou, sem rng, no sorteio global como hoje.
var rng_cor_movel: RandomNumberGenerator = null

# Estado de dificuldade da partida (injetado antes do add_child); null = snapshot do estagio 0
var dificuldade: DifficultyState = null

# Ultimas K-1 cores criadas por este gerador (historico da janela, ordem de criacao)
var _cores_criadas: Array = []

# Cor do gecko lida no 1o preenchimento (-1 = ainda nao leu); so leitura, para teste
var primeira_cor_gecko_lida: int = -1

# Snapshot e modificadores de plataforma lidos no nascimento da linha (null = ainda nao lidos)
var _snapshot_nascimento: DifficultySnapshot = null
var _modificadores: Array = []
# A mecanica de ciclo de cor esta ligada neste gerador (nunca na linha garantir_cor_inicial)
var _ciclo_ligado: bool = false
# rng das sequencias das cicladoras: o do gerador (teste) ou um proprio quando rng e null
var _rng_ciclo: RandomNumberGenerator = null
# A mecanica de speed por linha esta ligada neste gerador (nunca na linha garantir_cor_inicial)
var _speed_variada: bool = false
# A speed desta linha movel foi de fato sorteada com variacao maior que zero
var _speed_sorteada: bool = false
# Mecanicas de movimento oscilante ligadas (nomes separados); cada oscilante ganha instancia propria
var _seno_ligado: bool = false
var _vai_e_vem_ligado: bool = false
# A mecanica que pisca esta ligada neste gerador (nunca na linha garantir_cor_inicial)
var _pisca_ligado: bool = false
# A mecanica plataformas_que_caem esta ligada neste gerador (nunca na linha garantir_cor_inicial); quem cai e sorteado
# por plataforma (proporcao_que_caem), nunca na lista compartilhada
var _queda_ligada: bool = false
# rng dedicado do sorteio de quem cai (derivado da semente do gerador, sem consumir o rng do layout); criado so no 1o sorteio
var _rng_queda: RandomNumberGenerator = null
# Mistura a semente do gerador para o rng da queda nao repetir a sequencia do rng do gerador nem a do piscar
const SEMENTE_CAI: int = 0xCA1DA
# rng dedicado do piscar (derivado da semente do gerador, sem consumir o rng dele); criado so no 1o sorteio
var _rng_pisca: RandomNumberGenerator = null
# Mistura a semente do gerador para o rng do piscar nao repetir a sequencia do rng do gerador
const SEMENTE_PISCA: int = 0x5B11C
# Ancora: a plataforma criada imediatamente antes (movel) piscou / quantas piscaram na linha estatica em curso
var _pisca_anterior: bool = false
var _piscantes_na_linha: int = 0
# Ancora com cicladora: a cicladora nao e apoio garantido (a cor pode mudar na janela de chegada). Entre duas plataformas
# moveis consecutivas nunca ha piscante ao lado de cicladora: a anterior era cicladora / a piscante anterior e neutralizada.
# Cicladora tambem nunca vem logo depois de cicladora na linha movel; na linha estatica so 2 das 3 podem ciclar (#52).
var _ciclo_anterior: bool = false
var _cicladoras_na_linha: int = 0
var _ultima_pisca: PlatformBlink = null
# Linha elegivel ao sorteio de power-up: so ScrollLevel.create_new_running_platform liga (linhas de fluxo)
var power_ups_elegivel: bool = false
# Gancho da Stage (f524, repassado pelo ScrollLevel no nascimento): falso = esta linha nunca sorteia
# power-up, mesmo elegivel (nenhum icone nasce); padrao true
var power_ups_habilitados: bool = true
# Estado de power-up da partida (injetado pelo ScrollLevel antes do add_child, f522 T4); null = scroll cheio
var power_up_estado: PowerUpState = null
# Fator de scroll forcado pela regra do modo (f527; repassado pelo ScrollLevel no nascimento, a mesma fonte do
# ScrollLevel.fator_forcado e do Player.fator_scroll_forcado); 1.0 = neutro
var fator_forcado: float = 1.0
# rng dedicado do sorteio de power-up (derivado da semente do gerador, sem consumir o rng do layout nem o da cor)
var _rng_power_up: RandomNumberGenerator = null
# Mistura a semente do gerador para o rng do power-up nao repetir a sequencia dos demais
const SEMENTE_POWER_UP: int = 0x90E5B1

# Inicializa o gerador de plataformas
func _ready():
	# Speed e proporcao lidas do snapshot vigente no nascimento: a linha mantem a speed ate sair
	var snapshot: DifficultySnapshot = _snapshot()
	_ler_mecanicas(snapshot)
	speed = snapshot.get_speed_moveis()

	# Resolve tipos de plataforma aleatórios (sorteio em PlatformTypePicker)
	platform_type = PlatformTypePicker.resolve(platform_type, rng, snapshot.get_proporcao_estaticas())

	# Configura comportamento baseado no tipo (Platform.gd: velocity = -speed, entao speed > 0 anda a esquerda)
	match platform_type:
		Enums.PLATFORM_TYPE.STATIC:
			create_static_platforms()
		Enums.PLATFORM_TYPE.MOVE_TO_LEFT:
			# Nasce a direita (x da cena, 420) e anda para a esquerda
			_variar_speed(snapshot)
			preencher_linha()
		Enums.PLATFORM_TYPE.MOVE_TO_RIGHT:
			# Nasce a esquerda (x = -60) e anda para a direita
			check_generate.position.x = -60
			_variar_speed(snapshot)
			speed *= -1
			preencher_linha()

# Speed da linha = speed do estagio x fator sorteado uma vez (rng do gerador; sem rng, um proprio).
# Sem a mecanica e em sem_derrota a speed fica como esta (linha inicial: _ler_mecanicas nem liga a mecanica).
func _variar_speed(snapshot: DifficultySnapshot) -> void:
	if not _speed_variada or Global.sem_derrota:
		return
	var fonte: RandomNumberGenerator = rng
	if fonte == null:
		fonte = RandomNumberGenerator.new()
		fonte.randomize()
	speed *= RowSpeedVariation.fator(fonte, snapshot.get_variacao_speed_linha())
	_speed_sorteada = snapshot.get_variacao_speed_linha() > 0.0

# Leitura: a linha anda com speed variada (linha estatica, inicial e sem derrota: falso)
func tem_speed_variada() -> bool:
	return _speed_sorteada

# Define o tipo de plataforma que será gerada
func set_platform_type(type):
	platform_type = type

# Callback do timer - cria nova plataforma e para o timer
func _on_Timer_timeout():
	new_platform()
	generate_timer.stop()

# Cria um conjunto de 3 plataformas estáticas
func create_static_platforms():
	var position_x = 10
	var cores: Array = []
	_piscantes_na_linha = 0
	_cicladoras_na_linha = 0
	# Plataformas criadas (add_child ao fim): se a linha ficar sem nenhuma plana (sem piscar e sem ciclar) a ultima
	# piscante vira inerte, entao a linha sempre tem apoio garantido na janela de chegada
	var criadas: Array = []
	var planas: int = 0
	var ultima_pisca: PlatformBlink = null
	if garantir_cor_inicial:
		cores = StaticPlatformColors.sortear(Global.cor_inicial_efetiva(), rng)
	for i in 3:
		var platform = pre_platform.instantiate()
		if Global.sem_derrota:
			# Modo sem derrota (smoke debug): cor unica, a plataforma de origem nunca desliga
			platform.set_color(Global.cor_inicial_efetiva())
		else:
			platform.set_color(cores[i] if not cores.is_empty() else Enums.get_random_color(rng))
		platform.position.x = position_x
		_aplicar_mecanicas(platform)
		_aplicar_power_up(platform)
		platform.set_speed(0)  # Plataformas estáticas não se movem
		if platform.obter_pisca() != null:
			ultima_pisca = platform.obter_pisca()
		elif platform.obter_ciclo() == null:
			planas += 1
		criadas.append(platform)
		position_x += 170
	if planas == 0 and ultima_pisca != null:
		_neutralizar_pisca(ultima_pisca)
	for platform in criadas:
		add_child(platform)

# Linha movel nasce preenchida: plataformas pre-colocadas (posicoes em MovingRowFill) e a do ponto de nascimento
# criada na hora, sem esperar o timer; o ciclo area_exited -> timer segue a partir dela
func preencher_linha():
	var spawn_x: float = check_generate.position.x
	# Plataforma anda em direcao oposta ao sinal de speed (Platform.gd: velocity = -speed)
	for x in MovingRowFill.initial_xs(spawn_x, speed > 0, MovingRowFill.LARGURA_PADRAO, absf(speed)):
		_criar_plataforma(x)
	new_platform()

# Cria uma nova plataforma em movimento
func new_platform():
	_criar_plataforma(check_generate.position.x)

# Foto vigente da dificuldade; sem estado injetado = estagio 0
func _snapshot() -> DifficultySnapshot:
	return DifficultySnapshot.de(dificuldade)

# Cor da proxima plataforma movel: garante a cor do gecko (Global) em toda janela de K (K vigente) criadas por este
# gerador; preencher_linha e new_platform passam por aqui, entao compartilham o historico
func _cor_movel() -> int:
	if Global.sem_derrota:
		return Global.cor_inicial_efetiva()
	var cor_gecko: int = Global.cor_gecko
	if primeira_cor_gecko_lida < 0:
		primeira_cor_gecko_lida = cor_gecko
	# K relido a cada plataforma criada (pode mudar no meio da linha)
	var k: int = _snapshot().get_k()
	var cor: int = ReachableColors.cor_plataforma_movel(
		cor_gecko, _cores_criadas, rng_cor_movel if rng_cor_movel != null else rng, k
	)
	_cores_criadas.append(cor)
	var maximo: int = maxi(k - 1, 0)
	while _cores_criadas.size() > maximo:
		_cores_criadas.pop_front()
	return cor


# Instancia uma plataforma movel em x com cor sorteada
func _criar_plataforma(x: float):
	var platform = pre_platform.instantiate()
	platform.set_color(_cor_movel())
	platform.position.x = x
	platform.set_speed(0 if Global.sem_derrota else speed)
	_aplicar_mecanicas(platform)
	_aplicar_power_up(platform)
	add_child(platform)

# Sorteio do power-up da plataforma (rng dedicado, depois dos demais sorteios): so linha elegivel, com o
# gancho da Stage ligado, e nunca em sem_derrota (D5). Sem tipo registrado com peso ou com raridade 0 o
# sorteio devolve vazio sem consumir rng.
func _aplicar_power_up(platform: Platform) -> void:
	if not power_ups_elegivel or not power_ups_habilitados or Global.sem_derrota:
		return
	platform.definir_power_up(PowerUpDraw.sortear(_fonte_power_up(), _snapshot_nascimento))

# rng dedicado do power-up: semente derivada da do gerador (reprodutivel em teste); sem rng, aleatorio proprio
func _fonte_power_up() -> RandomNumberGenerator:
	if _rng_power_up == null:
		_rng_power_up = RandomNumberGenerator.new()
		if rng == null:
			_rng_power_up.randomize()
		else:
			_rng_power_up.seed = rng.seed ^ SEMENTE_POWER_UP
	return _rng_power_up

# Resolve os modificadores do snapshot do nascimento; linha com garantir_cor_inicial (Q5) nunca desmorona
func _ler_mecanicas(snapshot: DifficultySnapshot) -> void:
	_snapshot_nascimento = snapshot
	_modificadores = []
	_ciclo_ligado = false
	_speed_variada = false
	_seno_ligado = false
	_vai_e_vem_ligado = false
	_pisca_ligado = false
	_queda_ligada = false
	for modificador in PlatformModifiers.resolver(snapshot):
		if garantir_cor_inicial and not modificador.vale_em_linha_inicial():
			continue
		if modificador is PlatformCrumble:
			# Quem cai e sorteado por plataforma (instancia propria no sorteio), nunca na lista compartilhada
			_queda_ligada = true
			continue
		if modificador is PlatformSineMotion or modificador is PlatformPingPongMotion:
			# Estado por plataforma (fase): nunca na lista compartilhada; o sorteio cria a instancia propria
			if modificador is PlatformSineMotion:
				_seno_ligado = true
			else:
				_vai_e_vem_ligado = true
			continue
		if modificador is RowSpeedVariation:
			# Mecanica de linha: aplicada na speed no _ready, nunca na lista de plataforma
			_speed_variada = true
			continue
		if modificador is PlatformColorCycle:
			# Estado por plataforma: nunca entra na lista compartilhada da linha; cada cicladora ganha instancia propria
			_ciclo_ligado = true
			continue
		if modificador is PlatformBlink:
			# Estado por plataforma (fase): instancia propria no sorteio, nunca na lista compartilhada
			_pisca_ligado = true
			continue
		_modificadores.append(modificador)

# Entrega a lista de modificadores a plataforma antes do add_child (gerador fora da arvore le na 1a criacao)
func _aplicar_mecanicas(platform: Platform) -> void:
	if _snapshot_nascimento == null:
		_ler_mecanicas(_snapshot())
	var lista: Array = _modificadores
	var cicladora: bool = false
	# O sorteio e sempre consumido; a ancora so suprime: linha movel nunca tem cicladora logo depois de cicladora (f769 T4)
	# e a linha estatica tem no maximo 2 cicladoras (#52), para sempre haver plataforma de cor fixa cobrindo a janela.
	if _ciclo_ligado and _sorteia_cicladora() and _ancora_ciclo_livre():
		cicladora = true
		_cicladoras_na_linha += 1
		lista = _modificadores.duplicate()
		lista.append(_novo_ciclo(platform.color))
	var oscilante: PlatformModifier = _sorteia_oscilante()
	if oscilante != null:
		if is_same(lista, _modificadores):
			lista = _modificadores.duplicate()
		lista.append(oscilante)
	var piscante: PlatformBlink = _sorteia_piscante(cicladora)
	if piscante != null:
		if is_same(lista, _modificadores):
			lista = _modificadores.duplicate()
		lista.append(piscante)
	# Independente das demais mecanicas: piscante/cicladora/oscilante tambem podem cair
	if _sorteia_que_cai():
		if is_same(lista, _modificadores):
			lista = _modificadores.duplicate()
		lista.append(PlatformCrumble.new())
	platform.definir_modificadores(lista, _snapshot_nascimento)

# Sorteio de quem cai (rng dedicado, aplicado depois dos demais sorteios): nunca com a mecanica desligada (inclui a linha
# inicial) nem em sem_derrota; fracao >= 1.0 cai e <= 0.0 nao cai, ambos sem consumir rng; so o intervalo aberto sorteia.
func _sorteia_que_cai() -> bool:
	if not _queda_ligada or Global.sem_derrota:
		return false
	var proporcao: float = _snapshot_nascimento.get_proporcao_que_caem()
	if proporcao >= 1.0:
		return true
	if proporcao <= 0.0:
		return false
	return _fonte_queda().randf() < proporcao

# rng dedicado da queda: semente derivada da do gerador (reprodutivel em teste); sem rng, aleatorio proprio
func _fonte_queda() -> RandomNumberGenerator:
	if _rng_queda == null:
		_rng_queda = RandomNumberGenerator.new()
		if rng == null:
			_rng_queda.randomize()
		else:
			_rng_queda.seed = rng.seed ^ SEMENTE_CAI
	return _rng_queda

# Sorteio do piscar (rng dedicado, so consumido quando a plataforma e elegivel):
# - nunca com a mecanica desligada, em sem_derrota (D5) ou numa cicladora (D6);
# - ancora: estatica so pisca se ainda nao piscaram 2 da linha de 3 (>= 1 fica estavel); movel nunca pisca logo depois
#   de outra piscante na sequencia de criacao.
func _sorteia_piscante(cicladora: bool) -> PlatformBlink:
	var estatica: bool = platform_type == Enums.PLATFORM_TYPE.STATIC
	var ciclo_antes: bool = _ciclo_anterior
	_ciclo_anterior = cicladora
	if not _pisca_ligado or Global.sem_derrota or cicladora:
		# Movel cicladora logo depois de uma piscante: a piscante vira inerte (o par ficaria sem apoio garantido)
		if cicladora and _pisca_anterior and not estatica and _ultima_pisca != null:
			_neutralizar_pisca(_ultima_pisca)
		_sem_piscante_anterior()
		return null
	var proporcao: float = _snapshot_nascimento.get_proporcao_piscantes()
	if proporcao <= 0.0 or not _ancora_livre(estatica, ciclo_antes):
		_sem_piscante_anterior()
		return null
	var fonte: RandomNumberGenerator = _fonte_pisca()
	if fonte.randf() >= proporcao:
		_sem_piscante_anterior()
		return null
	var pisca := PlatformBlink.new()
	pisca.iniciar(
		fonte,
		_snapshot_nascimento.get_duracao_visivel(),
		_snapshot_nascimento.get_duracao_invisivel(),
		_snapshot_nascimento.get_aviso_pisca(),
		proporcao
	)
	_pisca_anterior = true
	_piscantes_na_linha += 1
	_ultima_pisca = pisca
	return pisca

# Ancora da cicladora: em linha movel, a plataforma logo depois de uma cicladora nunca e cicladora (_ciclo_anterior
# vale a criada anterior deste gerador); em linha estatica, no maximo 2 cicladoras por linha (#52)
func _ancora_ciclo_livre() -> bool:
	if platform_type == Enums.PLATFORM_TYPE.STATIC:
		return _cicladoras_na_linha < 2
	return not _ciclo_anterior

# Ancora do piscar: estatica so pisca se ainda nao piscaram 2 da linha de 3; movel nao pisca logo depois de piscante
# nem de cicladora
func _ancora_livre(estatica: bool, ciclo_antes: bool) -> bool:
	if estatica:
		return _piscantes_na_linha < 2
	return not (_pisca_anterior or ciclo_antes)

# A sequencia deixou de ter piscante anterior: solta tambem a referencia a ultima piscante
func _sem_piscante_anterior() -> void:
	_pisca_anterior = false
	_ultima_pisca = null

# Piscante que vira inerte (sempre visivel e solida): so o PlatformBlink e desligado, a plataforma segue como esta
func _neutralizar_pisca(pisca: PlatformBlink) -> void:
	pisca.iniciar(_fonte_pisca(), 0.0, 0.0, 0.0, 0.0)

# rng dedicado do piscar: semente derivada da do gerador (reprodutivel em teste); sem rng, aleatorio proprio
func _fonte_pisca() -> RandomNumberGenerator:
	if _rng_pisca == null:
		_rng_pisca = RandomNumberGenerator.new()
		if rng == null:
			_rng_pisca.randomize()
		else:
			_rng_pisca.seed = rng.seed ^ SEMENTE_PISCA
	return _rng_pisca

# Sorteio do movimento: so plataforma movel (nunca estatica nem linha inicial), com a mecanica ligada no nascimento.
# proporcao_oscilantes decide quem oscila; entre as oscilantes, proporcao_vai_e_vem decide o tipo (so quando as duas
# mecanicas estao ligadas; com uma so, todas as oscilantes sao dela). Devolve instancia propria com a fase sorteada.
func _sorteia_oscilante() -> PlatformModifier:
	if platform_type == Enums.PLATFORM_TYPE.STATIC or garantir_cor_inicial:
		return null
	if not (_seno_ligado or _vai_e_vem_ligado):
		return null
	var proporcao: float = _snapshot_nascimento.get_proporcao_oscilantes()
	if proporcao <= 0.0 or _sorteio() >= proporcao:
		return null
	var vai_e_vem: bool = _vai_e_vem_ligado
	if _seno_ligado and _vai_e_vem_ligado:
		vai_e_vem = _sorteio() < _snapshot_nascimento.get_proporcao_vai_e_vem()
	var movimento: PlatformModifier = PlatformPingPongMotion.new() if vai_e_vem else PlatformSineMotion.new()
	movimento.iniciar(_fonte_rng())
	return movimento

# Sorteio em [0, 1): rng do gerador ou randf global sem rng
func _sorteio() -> float:
	return randf() if rng == null else rng.randf()

# rng das sequencias/fases: o do gerador (teste) ou um proprio quando rng e null.
# Compartilhado com o ciclo de cor: mudar o numero de sorteios de uma mecanica desloca a outra para a mesma semente
# (so afeta a reprodutibilidade de teste).
func _fonte_rng() -> RandomNumberGenerator:
	if _rng_ciclo == null:
		_rng_ciclo = rng
		if _rng_ciclo == null:
			_rng_ciclo = RandomNumberGenerator.new()
			_rng_ciclo.randomize()
	return _rng_ciclo

# Sorteio da cicladora: proporcao_cicladoras do snapshot do nascimento, pelo rng do gerador (randf global sem rng)
func _sorteia_cicladora() -> bool:
	var proporcao: float = _snapshot_nascimento.get_proporcao_cicladoras()
	if proporcao <= 0.0:
		return false
	return _sorteio() < proporcao

# Instancia propria de PlatformColorCycle: sequencia sorteada a partir da cor da plataforma e forcada a ter a cor do gecko
func _novo_ciclo(cor_inicial: int) -> PlatformColorCycle:
	var periodo: float = _snapshot_nascimento.get_periodo_ciclo()
	var ciclo := PlatformColorCycle.new()
	ciclo.iniciar(cor_inicial, periodo, _fonte_rng())
	var alcance_s: float = _alcance_s(periodo)
	ciclo.definir_sequencia(
		ReachableColors.forcar_cor_cicladora(ciclo.get_sequencia(), int(Global.cor_gecko), periodo, alcance_s)
	)
	return ciclo

# Tempo em que a plataforma recem-nascida segue alcancavel: o tempo de pulo ate a linha dela (pelo scroll do snapshot do
# nascimento) mais 1 periodo de espera em cima, com piso de 2 periodos (a cor do indice 0 e a ja pintada na plataforma).
func _alcance_s(periodo: float) -> float:
	var fator: float = power_up_estado.fator_scroll() if power_up_estado != null else 1.0
	var pulo: float = ReachableColors.tempo_de_pulo(_snapshot_nascimento.get_scroll() * fator * fator_forcado)
	return maxf(pulo, periodo) + periodo

# Inicia o timer para gerar próxima plataforma
func start_generate_timer():
	generate_timer.start(0.3)

# Gera nova plataforma quando a anterior sai da área
func _on_CheckGenerate_area_exited(_area):
	# f769 T13: o mundo suspenso pela aula (ScrollLevel.suspender, process_mode DISABLED) tira os corpos do espaco de fisica e o
	# Godot avisa a saida de cada plataforma que estava na area: nao e a saida de uma plataforma andando, e gerar uma nova aqui
	# sobrepoe a que ja existe. Linha que nao processa nao gera.
	if is_inside_tree() and not can_process():
		return
	if platform_type != Enums.PLATFORM_TYPE.STATIC:
		start_generate_timer()

# Remove o gerador quando sai da tela
func _on_VisibilityNotifier2D_screen_exited():
	queue_free()
