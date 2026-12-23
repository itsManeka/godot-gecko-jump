class_name BotJogador
extends RefCounted
# Bot de medicao com perfil humano: joga a Stage real so com `ui_left`, `ui_right` e `jump`.
# Ve apenas as plataformas dentro da area visivel, com o atraso do perfil (o estado do proprio gecko e o atual), e mira com
# um erro sorteado por alvo numa RNG propria: nunca consome a RNG global, que decide a partida.

const PERFIL_PERFEITO: StringName = &"perfeito"
const PERFIL_DONO: StringName = &"dono"
const PERFIL_CASUAL: StringName = &"casual"
## Atraso de reacao em ticks de fisica (60 por segundo) e desvio padrao do erro de mira em px. `dono` calibrado pelo lote
## (test/medicao/) para a mediana das partidas do dono; `casual` e pior que ele.
const PERFIS := {
	PERFIL_PERFEITO: {"atraso_ticks": 0, "erro_mira_px": 0.0},
	PERFIL_DONO: {"atraso_ticks": 10, "erro_mira_px": 10.0},
	PERFIL_CASUAL: {"atraso_ticks": 12, "erro_mira_px": 14.0},
}
const ACOES := ["ui_left", "ui_right", "jump"]
const TICKS_POR_S := 60.0
const MAXIMO_TICKS_DE_VOO := 90
# Zona morta da mira (px): pouco mais que um passo do gecko por tick
const ZONA_MORTA_PX := 3.0
# Altura minima (px) para uma plataforma contar como "acima" do gecko parado
const DEGRAU_MINIMO_PX := 8.0
# Folga (px) para reconhecer a plataforma sob os pes: cobre o quanto a rolagem a moveu durante o atraso
const FOLGA_DO_CHAO_PX := 24.0
const MARGEM_DA_BORDA_PX := 4.0
# Abaixo desta fracao da tela, sem nada acima, o gecko aceita pular para o lado ou para baixo
const FRACAO_DE_PERIGO := 0.7
# Penalidade de pontuacao de um alvo que avisa que vai sumir ou trocar para outra cor
const PENALIDADE_AVISO := 200.0
# Em voo, o alvo atual so e trocado se deixar de valer (mudar de direcao no ar custa o pouso)
const BONUS_DO_ALVO := 400.0
# Espera: ate onde olhar para cima e com quantos ticks de antecedencia se posicionar
const ALTURA_DE_ESPERA_PX := 130.0
const TICKS_DE_ANTECIPACAO := 40
# Ticks antes de a plataforma sob os pes sair pela lateral em que o gecko aceita pular para o lado ou para baixo
const TICKS_DE_SAIDA := 12
# Sobra (px) de alcance e de plataforma na tela exigida para sair do chao
const FOLGA_DO_PULO_PX := 16.0


# Sem renderer (headless) o `VisibleOnScreenNotifier2D` nunca emite `screen_exited`: as plataformas que saem da tela nao se
# liberam, acumulam sem limite e continuam pesando no sorteio de cor alcancavel (o jogo medido nao seria o do aparelho).
# Aqui o sinal sai da geometria, na transicao de dentro para fora da area visivel.
class SaidaDeTela:
	extends RefCounted

	var _arvore: SceneTree
	# Notificador -> ja esteve dentro da tela
	var _vistos: Dictionary = {}

	func _init(stage: Node) -> void:
		_arvore = stage.get_tree()
		for no in stage.find_children("*", "VisibleOnScreenNotifier2D", true, false):
			_vistos[no] = false
		_arvore.node_added.connect(_ao_entrar)

	func avancar() -> void:
		for no in _vistos.keys():
			if not is_instance_valid(no):
				_vistos.erase(no)
				continue
			var notificador := no as VisibleOnScreenNotifier2D
			if not notificador.is_inside_tree():
				continue
			var area := Rect2(Vector2.ZERO, VisibleArea.visible_size(notificador.get_viewport()))
			var dentro: bool = area.intersects(notificador.get_global_transform_with_canvas() * notificador.rect)
			if _vistos[no] and not dentro:
				notificador.screen_exited.emit()
			_vistos[no] = dentro

	func encerrar() -> void:
		_arvore.node_added.disconnect(_ao_entrar)

	func _ao_entrar(no: Node) -> void:
		if no is VisibleOnScreenNotifier2D:
			_vistos[no] = false


var atraso_ticks: int = 0
var erro_mira_px: float = 0.0
var _rng := RandomNumberGenerator.new()
var _historico: Array[Dictionary] = []
var _alvo: int = 0
var _erro: float = 0.0


func _init(perfil: StringName = PERFIL_PERFEITO, semente: int = 0) -> void:
	assert(PERFIS.has(perfil), "perfil de bot desconhecido: %s" % perfil)
	atraso_ticks = int(PERFIS[perfil]["atraso_ticks"])
	erro_mira_px = float(PERFIS[perfil]["erro_mira_px"])
	_rng.seed = semente


# So o que esta na tela entra; cada entrada traz apenas o que o jogador enxerga
static func fotografar_plataformas(plataformas: Array) -> Array[Dictionary]:
	var vistas: Array[Dictionary] = []
	for plataforma in plataformas:
		if not is_instance_valid(plataforma) or not plataforma.is_inside_tree():
			continue
		var p := plataforma as Platform
		var area := Rect2(Vector2.ZERO, VisibleArea.visible_size(p.get_viewport()))
		var retangulo: Rect2 = p.retangulo_na_tela()
		if not area.intersects(retangulo):
			continue
		var ciclo: PlatformColorCycle = p.obter_ciclo()
		var troca: bool = ciclo != null and ciclo.em_aviso() and not p.esta_travada()
		var pisca: PlatformBlink = p.obter_pisca()
		vistas.append({
			"id": p.get_instance_id(),
			"x": retangulo.get_center().x,
			"topo": retangulo.position.y,
			"largura": retangulo.size.x,
			"cor": int(p.color),
			"proxima_cor": int(ciclo.proxima_cor()) if troca else -1,
			"vai_sumir": pisca != null and pisca.esta_ativo() and pisca.em_aviso(),
			"oculta": p.esta_pisca_oculta(),
			"desmoronada": p.desmoronada,
		})
	return vistas


static func fotografar(player: CharacterBody2D, plataformas: Array) -> Dictionary:
	var forma: RectangleShape2D = player.collision.shape as RectangleShape2D
	var base_local := Vector2(0.0, player.collision.position.y + forma.size.y / 2.0)
	var base: Vector2 = player.get_global_transform_with_canvas() * base_local
	return {
		"gecko": {
			"x": base.x,
			"base_y": base.y,
			"vy": player.velocity.y,
			"no_chao": player.on_ground,
			"cor": int(player.color),
			"cor_livre": Global.cor_livre,
		},
		"altura": VisibleArea.visible_size(player.get_viewport()).y,
		"plataformas": fotografar_plataformas(plataformas),
	}


# Recebe a foto do tick atual e decide com as plataformas de `atraso_ticks` atras.
# Devolve {"esquerda", "direita", "pulo", "alvo" (id ou 0), "mira_x" (NAN sem movimento)}
func decidir(foto: Dictionary) -> Dictionary:
	_historico.append(foto)
	while _historico.size() > atraso_ticks + 2:
		_historico.pop_front()
	var indice: int = maxi(_historico.size() - 1 - atraso_ticks, 0)
	var vistas: Array = _historico[indice]["plataformas"]
	var anteriores: Dictionary = {}
	if indice > 0:
		for p in _historico[indice - 1]["plataformas"]:
			anteriores[p["id"]] = p
	var gecko: Dictionary = foto["gecko"]
	var rolagem: float = _rolagem(vistas, anteriores)
	var alvo: Dictionary = _escolher_alvo(gecko, float(foto["altura"]), vistas, anteriores, rolagem)
	var decisao := {"esquerda": false, "direita": false, "pulo": false, "alvo": 0, "mira_x": NAN}
	if alvo.is_empty():
		_alvo = 0
		_aproximar_sem_cair(decisao, gecko, vistas, anteriores)
		return decisao
	if alvo["id"] != _alvo:
		_alvo = alvo["id"]
		_erro = _rng.randfn(0.0, erro_mira_px) if erro_mira_px > 0.0 else 0.0
	decisao["alvo"] = _alvo
	decisao["pulo"] = bool(gecko["no_chao"])
	_mover_para(decisao, float(gecko["x"]), float(alvo["mira_x"]) + _erro)
	return decisao


# Velocidade de descida da tela (px/s), medida nas plataformas vistas nos dois quadros
static func _rolagem(vistas: Array, anteriores: Dictionary) -> float:
	var soma := 0.0
	var quantas := 0
	for p in vistas:
		if anteriores.has(p["id"]):
			soma += float(p["topo"]) - float(anteriores[p["id"]]["topo"])
			quantas += 1
	return soma / quantas * TICKS_POR_S if quantas > 0 else 0.0


# Ticks ate o gecko descer na superficie `altura` px acima dele (que desce com a rolagem); 0 = nao alcanca
static func _ticks_ate_pousar(altura: float, impulso: float, rolagem: float) -> int:
	var esteve_acima := false
	for k in range(1, MAXIMO_TICKS_DE_VOO + 1):
		var subida: float = (impulso * k - 0.5 * 20.0 * k * (k + 1)) / TICKS_POR_S
		if subida >= altura - rolagem * k / TICKS_POR_S:
			esteve_acima = true
		elif esteve_acima:
			return k
	return 0


static func _distancia_com_wrap(de: float, ate: float) -> float:
	return fposmod(ate - de + PlayArea.LARGURA / 2.0, PlayArea.LARGURA) - PlayArea.LARGURA / 2.0


static func _da_cor_do_gecko(gecko: Dictionary, p: Dictionary) -> bool:
	return bool(gecko["cor_livre"]) or int(p["cor"]) == int(gecko["cor"])


# A plataforma mais alta que o gecko alcanca; a mira e a posicao prevista na hora do pouso
func _escolher_alvo(
	gecko: Dictionary, altura_tela: float, vistas: Array, anteriores: Dictionary, rolagem: float
) -> Dictionary:
	# `no_chao` ainda vale no tick seguinte a decolagem: subindo, ja e voo
	var no_chao: bool = gecko["no_chao"] and float(gecko["vy"]) >= 0.0
	# Ao decolar a engine soma ao pulo a velocidade da plataforma, que desce com a rolagem: o pulo sai mais fraco
	var impulso: float = -float(_impulso_do_pulo()) - maxf(rolagem, 0.0) if no_chao else -float(gecko["vy"])
	var em_perigo: bool = (
		float(gecko["base_y"]) > altura_tela * FRACAO_DE_PERIGO or (no_chao and _chao_saindo(gecko, vistas, anteriores))
	)
	var melhor: Dictionary = {}
	var melhor_nota := -INF
	for p in vistas:
		if p["oculta"] or p["desmoronada"] or not _da_cor_do_gecko(gecko, p):
			continue
		var altura: float = float(gecko["base_y"]) - float(p["topo"])
		if no_chao and altura <= DEGRAU_MINIMO_PX:
			# Parado: so para o lado ou para baixo quando a tela esta levando o gecko, e nunca na plataforma atual
			if not em_perigo or altura > -DEGRAU_MINIMO_PX:
				continue
		var ticks: int = _ticks_ate_pousar(altura, impulso, rolagem)
		if ticks == 0:
			continue
		var previsto: float = float(p["x"])
		if anteriores.has(p["id"]):
			previsto += (float(p["x"]) - float(anteriores[p["id"]]["x"])) * ticks
		# A plataforma nao da a volta na tela (o gecko da): vale o pedaco dela que estara visivel no pouso
		var meia: float = float(p["largura"]) / 2.0
		var esquerda: float = maxf(previsto - meia, 0.0)
		var direita: float = minf(previsto + meia, PlayArea.LARGURA)
		# Do chao o pulo exige folga; em voo ele ja foi dado
		var folga: float = FOLGA_DO_PULO_PX if no_chao else 0.0
		if direita - esquerda < MARGEM_DA_BORDA_PX + folga:
			continue
		var x: float = (esquerda + direita) / 2.0
		if direita - esquerda > 2.0 * FOLGA_DO_PULO_PX:
			x = clampf(previsto, esquerda + FOLGA_DO_PULO_PX, direita - FOLGA_DO_PULO_PX)
		var distancia: float = absf(_distancia_com_wrap(float(gecko["x"]), x))
		# O alcance e ate a borda do pedaco visivel, medido do meio dele (a mira pode estar fora do meio)
		var ate_o_meio: float = absf(_distancia_com_wrap(float(gecko["x"]), (esquerda + direita) / 2.0))
		if ate_o_meio - (direita - esquerda) / 2.0 > _velocidade_do_gecko() * ticks / TICKS_POR_S - folga:
			continue
		var nota: float = altura - 0.1 * distancia
		if p["id"] == _alvo and not no_chao:
			nota += BONUS_DO_ALVO
		var proxima: int = p["proxima_cor"]
		if p["vai_sumir"] or (proxima >= 0 and proxima != int(gecko["cor"]) and not gecko["cor_livre"]):
			nota -= PENALIDADE_AVISO
		if nota > melhor_nota:
			melhor_nota = nota
			melhor = {"id": p["id"], "mira_x": x}
	return melhor


static func _sob_os_pes(gecko: Dictionary, p: Dictionary) -> bool:
	return (
		absf(float(gecko["base_y"]) - float(p["topo"])) <= FOLGA_DO_CHAO_PX
		and absf(float(p["x"]) - float(gecko["x"])) <= float(p["largura"]) / 2.0 + FOLGA_DO_CHAO_PX
	)


# A plataforma sob os pes esta levando o gecko para fora pela lateral (ela nao da a volta na tela: some e ele cai)
static func _chao_saindo(gecko: Dictionary, vistas: Array, anteriores: Dictionary) -> bool:
	for p in vistas:
		if _sob_os_pes(gecko, p) and anteriores.has(p["id"]):
			var passo: float = float(p["x"]) - float(anteriores[p["id"]]["x"])
			var futuro: float = float(p["x"]) + passo * TICKS_DE_SAIDA
			return futuro < 0.0 or futuro > PlayArea.LARGURA
	return false


# Sem alvo ao alcance, parado: anda para onde a plataforma da cor acima vai estar, sem sair de cima da atual
func _aproximar_sem_cair(decisao: Dictionary, gecko: Dictionary, vistas: Array, anteriores: Dictionary) -> void:
	var x: float = gecko["x"]
	var base: float = gecko["base_y"]
	if not gecko["no_chao"]:
		_cair_para_a_mais_proxima(decisao, gecko, vistas)
		return
	var atual: Dictionary = {}
	var mira := NAN
	var menor := INF
	for p in vistas:
		if p["oculta"] or p["desmoronada"]:
			continue
		var altura: float = base - float(p["topo"])
		if _sob_os_pes(gecko, p):
			atual = p
		elif altura > DEGRAU_MINIMO_PX and altura <= ALTURA_DE_ESPERA_PX and _da_cor_do_gecko(gecko, p):
			var futuro: float = float(p["x"])
			if anteriores.has(p["id"]):
				futuro += (float(p["x"]) - float(anteriores[p["id"]]["x"])) * TICKS_DE_ANTECIPACAO
			if futuro < 0.0 or futuro > PlayArea.LARGURA:
				continue
			var distancia: float = absf(_distancia_com_wrap(x, futuro))
			if distancia < menor:
				menor = distancia
				mira = futuro
	if atual.is_empty():
		return
	# Nada vindo: volta ao meio da plataforma, de onde alcanca os dois lados
	if is_nan(mira):
		mira = float(atual["x"])
	# Andando nao se da a volta na tela: a plataforma nao da, e do outro lado o gecko cairia
	var limite: float = maxf(float(atual["largura"]) / 2.0 - MARGEM_DA_BORDA_PX, 0.0)
	var minimo: float = maxf(float(atual["x"]) - limite, MARGEM_DA_BORDA_PX)
	var maximo: float = minf(float(atual["x"]) + limite, PlayArea.LARGURA - MARGEM_DA_BORDA_PX)
	if minimo > maximo:
		return
	var destino: float = clampf(mira, minimo, maximo)
	decisao["mira_x"] = destino
	decisao["esquerda"] = destino - x < -ZONA_MORTA_PX
	decisao["direita"] = destino - x > ZONA_MORTA_PX


# Em voo sem alvo ao alcance: tenta mesmo assim a plataforma da cor abaixo mais perto na horizontal
func _cair_para_a_mais_proxima(decisao: Dictionary, gecko: Dictionary, vistas: Array) -> void:
	var x: float = gecko["x"]
	var menor := INF
	var mira := NAN
	for p in vistas:
		if p["oculta"] or p["desmoronada"] or not _da_cor_do_gecko(gecko, p) or float(p["topo"]) < float(gecko["base_y"]):
			continue
		var distancia: float = absf(_distancia_com_wrap(x, float(p["x"])))
		if distancia < menor:
			menor = distancia
			mira = float(p["x"])
	if not is_nan(mira):
		_mover_para(decisao, x, mira)


static func _mover_para(decisao: Dictionary, x: float, mira: float) -> void:
	decisao["mira_x"] = mira
	var distancia: float = _distancia_com_wrap(x, mira)
	decisao["esquerda"] = distancia < -ZONA_MORTA_PX
	decisao["direita"] = distancia > ZONA_MORTA_PX


static func _impulso_do_pulo() -> float:
	return preload("res://scenes/Player.gd").JUMP_POWER


static func _velocidade_do_gecko() -> float:
	return preload("res://scenes/Player.gd").SPEED


static func aplicar(decisao: Dictionary) -> void:
	_definir_acao("ui_left", decisao["esquerda"])
	_definir_acao("ui_right", decisao["direita"])
	_definir_acao("jump", decisao["pulo"])


static func soltar() -> void:
	for acao in ACOES:
		Input.action_release(acao)


static func _definir_acao(acao: String, apertada: bool) -> void:
	if apertada:
		Input.action_press(acao)
	else:
		Input.action_release(acao)


# Joga a partida de uma Stage ja na arvore, do Play ate a derrota ou o teto de ticks (`cortada`). Quem chama fixa a
# semente (`seed()` e `semente_partida`) e libera a Stage.
func jogar(stage: Node, teto_ticks: int) -> Dictionary:
	_historico.clear()
	_alvo = 0
	soltar()
	var saidas := SaidaDeTela.new(stage)
	stage._on_Play_button_down()
	var ticks := 0
	while ticks < teto_ticks and not stage.player.is_end():
		await stage.get_tree().physics_frame
		ticks += 1
		saidas.avancar()
		aplicar(decidir(fotografar(stage.player, Global.platforms)))
	saidas.encerrar()
	soltar()
	return {
		"pontos": maxi(stage.points, 0),
		"ticks": ticks,
		"duracao_s": stage.tempo_partida,
		"cortada": not stage.player.is_end(),
		"estagio": stage.dificuldade.estagio(),
		"estagios": stage.observador.estagios.duplicate(true),
		"mecanicas": stage.observador.mecanicas.duplicate(true),
	}
