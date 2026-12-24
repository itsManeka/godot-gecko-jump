class_name BotJogador
extends RefCounted
# Bot de medicao com perfil humano: joga a Stage real so com `ui_left`, `ui_right` e `jump`.
# Ve apenas as plataformas dentro da area visivel, com o atraso do perfil (o estado do proprio gecko e o atual), e mira com
# um erro sorteado por alvo numa RNG propria: nunca consome a RNG global, que decide a partida.

const PERFIL_PERFEITO: StringName = &"perfeito"
const PERFIL_DONO: StringName = &"dono"
const PERFIL_CASUAL: StringName = &"casual"
## Atraso de reacao em ticks de fisica (60 por segundo), desvio padrao do erro de mira em px e variacao entre partidas
## (`forma_desvio`: cada partida multiplica atraso e erro por `exp(N(0, forma_desvio))`, sorteado pela semente). `dono`
## calibrado pelo lote (test/medicao/) para as partidas do dono; `casual` e pior que ele.
const PERFIS := {
	PERFIL_PERFEITO: {"atraso_ticks": 0, "erro_mira_px": 0.0, "forma_desvio": 0.0},
	PERFIL_DONO: {"atraso_ticks": 10, "erro_mira_px": 10.5, "forma_desvio": 0.3},
	PERFIL_CASUAL: {"atraso_ticks": 12, "erro_mira_px": 14.0, "forma_desvio": 0.4},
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
# Plano de andar antes de pular: de quantos em quantos ticks e ate quando
const PASSO_DO_PLANO := 6
const HORIZONTE_DO_PLANO := 60
# Ticks antes de a plataforma sob os pes sair pela lateral em que o gecko aceita pular para o lado ou para baixo
const TICKS_DE_SAIDA := 12
# Ticks antes de a deriva do chao levar o gecko a dar a volta na tela em que ele pula
const TICKS_ANTES_DA_VOLTA := 4
# Sobras (px) exigidas para sair do chao: no alcance horizontal e acima da plataforma
const FOLGA_DO_PULO_PX := 4.0
const FOLGA_DA_SUBIDA_PX := 2.0
# Distancia (px) da borda do pedaco visivel em que a mira do pouso fica, quando ele e largo o bastante
const RECUO_DA_MIRA_PX := 16.0
# Abaixo desta fracao da tela o gecko desce mesmo havendo plataforma acima a caminho
const FRACAO_DE_DESESPERO := 0.85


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
var forma: float = 1.0
var _rng := RandomNumberGenerator.new()
var _historico: Array[Dictionary] = []
var _alvo: int = 0
var _erro: float = 0.0
# Rolagem sem os trancos da camera
var _rolagem_base: float = 0.0


func _init(perfil: StringName = PERFIL_PERFEITO, semente: int = 0) -> void:
	assert(PERFIS.has(perfil), "perfil de bot desconhecido: %s" % perfil)
	definir_parametros(PERFIS[perfil], semente)
	_rng.seed = semente


## Aplica os parametros de um perfil a esta partida, com a forma do dia sorteada numa RNG propria (nunca a global)
func definir_parametros(parametros: Dictionary, semente: int) -> void:
	var desvio: float = float(parametros.get("forma_desvio", 0.0))
	forma = 1.0
	if desvio > 0.0:
		var sorteio := RandomNumberGenerator.new()
		sorteio.seed = hash("forma %d" % semente)
		forma = exp(sorteio.randfn(0.0, desvio))
	atraso_ticks = roundi(float(parametros["atraso_ticks"]) * forma)
	erro_mira_px = float(parametros["erro_mira_px"]) * forma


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
			# O gecko atravessa (o jogador ve o chao deixar de segurar)
			"solida": not p.shape.disabled,
		})
	return vistas


static func fotografar(player: CharacterBody2D, plataformas: Array) -> Dictionary:
	var forma: RectangleShape2D = player.collision.shape as RectangleShape2D
	var base_local := Vector2(0.0, player.collision.position.y + forma.size.y / 2.0)
	var base: Vector2 = player.get_global_transform_with_canvas() * base_local
	return {
		"gecko": {
			"x": base.x,
			"meia_largura": forma.size.x / 2.0,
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
	var cena: Dictionary = _montar_cena(foto, vistas, anteriores)
	var decisao := {"esquerda": false, "direita": false, "pulo": false, "alvo": 0, "mira_x": NAN}
	if cena["no_chao"]:
		_decidir_no_chao(decisao, cena)
	else:
		_decidir_no_ar(decisao, cena)
	return decisao


# O que o bot sabe neste tick: o proprio gecko (atual) e as plataformas vistas, com a velocidade medida entre dois quadros
func _montar_cena(foto: Dictionary, vistas: Array, anteriores: Dictionary) -> Dictionary:
	var gecko: Dictionary = foto["gecko"]
	# A camera desloca a tela toda, gecko junto: so muda a altura relativa a rolagem, que sobe devagar
	var medida: float = _rolagem(vistas, anteriores)
	if medida <= _rolagem_base or _rolagem_base == 0.0:
		_rolagem_base = medida
	else:
		_rolagem_base = move_toward(_rolagem_base, medida, 0.5)
	var rolagem: float = _rolagem_base
	# `no_chao` ainda vale no tick seguinte a decolagem: subindo, ja e voo
	var no_chao: bool = gecko["no_chao"] and float(gecko["vy"]) >= 0.0
	var alvos: Array = []
	var atual: Dictionary = {}
	for p in vistas:
		var vx: float = float(p["x"]) - float(anteriores[p["id"]]["x"]) if anteriores.has(p["id"]) else 0.0
		if p["oculta"] or p["desmoronada"]:
			continue
		var visto := {"id": p["id"], "x": float(p["x"]), "vx": vx, "topo": float(p["topo"]), "meia": float(p["largura"]) / 2.0}
		# A de topo mais perto dos pes, quando mais de uma cabe na folga
		if (
			no_chao and _sob_os_pes(gecko, p)
			and (atual.is_empty() or absf(float(gecko["base_y"]) - visto["topo"]) < absf(float(gecko["base_y"]) - atual["topo"]))
		):
			atual = visto
			visto["solida"] = p.get("solida", true)
		if _da_cor_do_gecko(gecko, p):
			var proxima: int = p["proxima_cor"]
			# De outra cor (so com o camaleao, que acaba no meio do voo) vale como a que avisa: so sem opcao melhor
			visto["aviso"] = (
				p["vai_sumir"] or (proxima >= 0 and proxima != int(gecko["cor"])) or int(p["cor"]) != int(gecko["cor"])
			)
			alvos.append(visto)
	# Descida da plataforma sob os pes (o proprio gecko a mostra): a engine a soma ao pulo na decolagem
	var descida: float = rolagem
	if no_chao and _historico.size() > 1 and _historico[-2]["gecko"]["no_chao"]:
		descida = (float(gecko["base_y"]) - float(_historico[-2]["gecko"]["base_y"])) * TICKS_POR_S
	return {
		"x": float(gecko["x"]),
		"y": float(gecko["base_y"]),
		"vy": float(gecko["vy"]),
		"meia": float(gecko.get("meia_largura", 0.0)),
		"no_chao": no_chao,
		"altura": float(foto["altura"]),
		"rolagem": rolagem,
		"descida": descida,
		"alvos": alvos,
		"atual": atual,
	}


func _decidir_no_chao(decisao: Dictionary, cena: Dictionary) -> void:
	var impulso: float = -float(_impulso_do_pulo()) - maxf(cena["descida"], 0.0)
	if _chao_acaba(cena):
		_pular_antes_de_perder_o_chao(decisao, cena, impulso)
		return
	var saindo: bool = _chao_saindo(cena)
	var y: float = cena["y"]
	var alvo: Dictionary = _melhor_salto(cena, impulso, true)
	if alvo.is_empty():
		var passo: Variant = _planejar(cena, impulso, true)
		if passo != null:
			_alvo = 0
			_andar(decisao, cena, passo)
			return
		var em_perigo: bool = saindo or y > float(cena["altura"]) * FRACAO_DE_PERIGO
		# Com plataforma acima a caminho e chao firme, descer so no fim da tela: esperar vale mais que perder altura
		if em_perigo and not saindo and y <= float(cena["altura"]) * FRACAO_DE_DESESPERO:
			em_perigo = is_nan(_mira_acima(cena))
		if em_perigo:
			alvo = _melhor_salto(cena, impulso, false)
			if alvo.is_empty():
				var desvio: Variant = _planejar(cena, impulso, false)
				if desvio != null:
					_alvo = 0
					_andar(decisao, cena, desvio)
					return
	if alvo.is_empty():
		_alvo = 0
		_aproximar_sem_cair(decisao, cena)
		return
	_mirar(decisao, cena, alvo)
	decisao["pulo"] = true


# O chao some agora (o gecko ja atravessa a plataforma, ou a deriva dela o leva a dar a volta na tela, o que a torna
# atravessavel): pular mesmo sem salto garantido, porque ficar e cair
func _pular_antes_de_perder_o_chao(decisao: Dictionary, cena: Dictionary, impulso: float) -> void:
	var alvo: Dictionary = _melhor_salto(cena, impulso, true)
	if alvo.is_empty():
		alvo = _melhor_salto(cena, impulso, false)
	if alvo.is_empty():
		_alvo = 0
		var mira: float = _mira_acima(cena)
		if not is_nan(mira):
			_mover_para(decisao, cena["x"], clampf(mira, MARGEM_DA_BORDA_PX, PlayArea.LARGURA - MARGEM_DA_BORDA_PX))
	else:
		_mirar(decisao, cena, alvo)
	decisao["pulo"] = true


static func _chao_acaba(cena: Dictionary) -> bool:
	var atual: Dictionary = cena["atual"]
	if atual.is_empty():
		return false
	var futuro: float = float(cena["x"]) + float(atual["vx"]) * TICKS_ANTES_DA_VOLTA
	return not atual["solida"] or futuro < 0.0 or futuro >= PlayArea.LARGURA


# Em voo mantem o alvo enquanto ele valer; sem nenhum ao alcance, segue para o ultimo ou para a mais proxima abaixo
func _decidir_no_ar(decisao: Dictionary, cena: Dictionary) -> void:
	var alvo: Dictionary = _melhor_salto(cena, -float(cena["vy"]), false)
	if not alvo.is_empty():
		_mirar(decisao, cena, alvo)
		return
	for p in cena["alvos"]:
		if p["id"] == _alvo:
			# Mira no pedaco visivel: fora da tela o caminho curto com a volta levaria para o outro lado
			var mira: float = clampf(float(p["x"]) + _erro, MARGEM_DA_BORDA_PX, PlayArea.LARGURA - MARGEM_DA_BORDA_PX)
			_mover_para(decisao, cena["x"], mira)
			return
	_cair_para_a_mais_proxima(decisao, cena)


func _mirar(decisao: Dictionary, cena: Dictionary, alvo: Dictionary) -> void:
	if alvo["id"] != _alvo:
		_alvo = alvo["id"]
		_erro = _rng.randfn(0.0, erro_mira_px) if erro_mira_px > 0.0 else 0.0
	decisao["alvo"] = _alvo
	_mover_para(decisao, cena["x"], float(alvo["mira_x"]) + _erro)


# Ponto de mira de um pouso em `p` saindo de `x` com `ticks` de voo daqui a `espera` ticks; NAN = nao alcanca
static func _mira_do_pouso(x: float, meia_gecko: float, p: Dictionary, espera: int, ticks: int, folga: float) -> float:
	var previsto: float = p["x"] + p["vx"] * (espera + ticks)
	var meia: float = p["meia"]
	# A plataforma nao da a volta na tela (o gecko da): vale o pedaco dela que estara visivel no pouso
	var esquerda: float = maxf(previsto - meia, 0.0)
	var direita: float = minf(previsto + meia, PlayArea.LARGURA)
	if direita - esquerda < folga:
		return NAN
	var mira: float = (esquerda + direita) / 2.0
	if direita - esquerda > 2.0 * RECUO_DA_MIRA_PX:
		mira = clampf(previsto, esquerda + RECUO_DA_MIRA_PX, direita - RECUO_DA_MIRA_PX)
	var alcance: float = _velocidade_do_gecko() * ticks / TICKS_POR_S
	var chegada: float = fposmod(x + clampf(_distancia_com_wrap(x, mira), -alcance, alcance), PlayArea.LARGURA)
	# Para pousar basta a borda do corpo do gecko tocar a da plataforma
	return mira if absf(chegada - previsto) <= meia + meia_gecko - folga else NAN


# A plataforma mais alta que o salto dado agora alcanca; `so_acima` descarta as do mesmo nivel e as de baixo
func _melhor_salto(cena: Dictionary, impulso: float, so_acima: bool) -> Dictionary:
	var no_chao: bool = cena["no_chao"]
	var rolagem: float = cena["rolagem"]
	var folga: float = FOLGA_DO_PULO_PX if no_chao else 0.0
	var melhor: Dictionary = {}
	var melhor_nota := -INF
	for p in cena["alvos"]:
		if no_chao and not cena["atual"].is_empty() and p["id"] == cena["atual"]["id"]:
			continue
		var altura: float = float(cena["y"]) - float(p["topo"])
		if so_acima and altura <= DEGRAU_MINIMO_PX:
			continue
		var ticks: int = _ticks_ate_pousar(altura + (FOLGA_DA_SUBIDA_PX if no_chao else 0.0), impulso, rolagem)
		if ticks == 0:
			continue
		var mira: float = _mira_do_pouso(cena["x"], cena["meia"], p, 0, ticks, folga)
		if is_nan(mira):
			continue
		var nota: float = altura - 0.1 * absf(_distancia_com_wrap(cena["x"], mira))
		if p["id"] == _alvo and not no_chao:
			nota += BONUS_DO_ALVO
		if p["aviso"]:
			nota -= PENALIDADE_AVISO
		if nota > melhor_nota:
			melhor_nota = nota
			melhor = {"id": p["id"], "mira_x": mira}
	return melhor


# Andar (ou esperar) sobre a plataforma atual antes de pular: o 1o momento futuro em que um salto alcanca algum alvo.
# Devolve o sentido (-1, 0 ou 1) ou null se nenhum dos momentos serve
func _planejar(cena: Dictionary, impulso: float, so_acima: bool) -> Variant:
	var atual: Dictionary = cena["atual"]
	if atual.is_empty():
		return null
	var rolagem: float = cena["rolagem"]
	var limite: float = atual["meia"] + cena["meia"] - MARGEM_DA_BORDA_PX
	for espera in range(PASSO_DO_PLANO, HORIZONTE_DO_PLANO + 1, PASSO_DO_PLANO):
		var y: float = float(cena["y"]) + float(cena["descida"]) * espera / TICKS_POR_S
		if y > float(cena["altura"]):
			break
		var chao: float = atual["x"] + atual["vx"] * espera
		# Posicoes possiveis: parado (levado pela plataforma) ou andando para um lado, sem sair dela nem da tela
		var posicoes: Array = []
		for sentido in [0, -1, 1]:
			var x: float = (
				float(cena["x"]) + atual["vx"] * espera + sentido * _velocidade_do_gecko() * espera / TICKS_POR_S
			)
			x = clampf(x, chao - limite, chao + limite)
			if x >= MARGEM_DA_BORDA_PX and x <= PlayArea.LARGURA - MARGEM_DA_BORDA_PX:
				posicoes.append([sentido, x])
		for p in cena["alvos"]:
			if p["id"] == atual["id"] or p["aviso"]:
				continue
			var altura: float = y - (float(p["topo"]) + rolagem * espera / TICKS_POR_S)
			if so_acima and altura <= DEGRAU_MINIMO_PX:
				continue
			var ticks: int = _ticks_ate_pousar(altura + FOLGA_DA_SUBIDA_PX, impulso, rolagem)
			if ticks == 0:
				continue
			for posicao in posicoes:
				if not is_nan(_mira_do_pouso(posicao[1], cena["meia"], p, espera, ticks, FOLGA_DO_PULO_PX)):
					return posicao[0]
	return null


# Um passo no sentido dado, sem sair da plataforma sob os pes pela tela
func _andar(decisao: Dictionary, cena: Dictionary, sentido: int) -> void:
	decisao["mira_x"] = float(cena["x"]) + sentido * ZONA_MORTA_PX * 2.0
	var x: float = cena["x"]
	decisao["esquerda"] = sentido < 0 and x > MARGEM_DA_BORDA_PX
	decisao["direita"] = sentido > 0 and x < PlayArea.LARGURA - MARGEM_DA_BORDA_PX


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
	# Ja acima dela (alvo abaixo, ou fim da descida): o proximo tick que passar da superficie e o pouso
	var esteve_acima: bool = altura <= 0.0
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


# Onde estara (em `TICKS_DE_ANTECIPACAO`) a plataforma da cor acima que menos exige andar; NAN = nenhuma a caminho
func _mira_acima(cena: Dictionary) -> float:
	var mira := NAN
	var menor := INF
	for p in cena["alvos"]:
		var altura: float = float(cena["y"]) - float(p["topo"])
		if altura <= DEGRAU_MINIMO_PX or altura > ALTURA_DE_ESPERA_PX:
			continue
		var futuro: float = p["x"] + p["vx"] * TICKS_DE_ANTECIPACAO
		if (
			futuro + p["meia"] < MARGEM_DA_BORDA_PX
			or futuro - p["meia"] > PlayArea.LARGURA - MARGEM_DA_BORDA_PX
		):
			continue
		var distancia: float = absf(_distancia_com_wrap(cena["x"], futuro))
		if distancia < menor:
			menor = distancia
			mira = futuro
	return mira


static func _sob_os_pes(gecko: Dictionary, p: Dictionary) -> bool:
	return (
		absf(float(gecko["base_y"]) - float(p["topo"])) <= FOLGA_DO_CHAO_PX
		and absf(float(p["x"]) - float(gecko["x"])) <= float(p["largura"]) / 2.0 + FOLGA_DO_CHAO_PX
	)


# A plataforma sob os pes esta levando o gecko para fora pela lateral (ela nao da a volta na tela: some e ele cai)
static func _chao_saindo(cena: Dictionary) -> bool:
	var atual: Dictionary = cena["atual"]
	if atual.is_empty():
		return false
	var futuro: float = atual["x"] + atual["vx"] * TICKS_DE_SAIDA
	return futuro < 0.0 or futuro > PlayArea.LARGURA


# Sem salto a vista, parado: anda para onde a plataforma da cor acima vai estar, sem sair de cima da atual
func _aproximar_sem_cair(decisao: Dictionary, cena: Dictionary) -> void:
	var atual: Dictionary = cena["atual"]
	if atual.is_empty():
		return
	var x: float = cena["x"]
	var mira: float = _mira_acima(cena)
	# Nada vindo: volta ao meio da plataforma, de onde alcanca os dois lados
	if is_nan(mira):
		mira = atual["x"]
	# O corpo pode sobrar para fora da plataforma; o centro do gecko nao passa da borda da tela
	var limite: float = maxf(atual["meia"] + cena["meia"] - MARGEM_DA_BORDA_PX, 0.0)
	var minimo: float = maxf(atual["x"] - limite, MARGEM_DA_BORDA_PX)
	var maximo: float = minf(atual["x"] + limite, PlayArea.LARGURA - MARGEM_DA_BORDA_PX)
	if minimo > maximo:
		return
	# O sentido e o do caminho mais curto com a volta na tela, ainda que o andar pare na borda para pular dali
	var destino: float = clampf(x + _distancia_com_wrap(x, mira), minimo, maximo)
	decisao["mira_x"] = destino
	decisao["esquerda"] = destino - x < -ZONA_MORTA_PX
	decisao["direita"] = destino - x > ZONA_MORTA_PX


# Em voo sem alvo ao alcance: tenta mesmo assim a plataforma da cor abaixo mais perto na horizontal
func _cair_para_a_mais_proxima(decisao: Dictionary, cena: Dictionary) -> void:
	var x: float = cena["x"]
	var menor := INF
	var mira := NAN
	for p in cena["alvos"]:
		if float(p["topo"]) < float(cena["y"]):
			continue
		var distancia: float = absf(_distancia_com_wrap(x, p["x"]))
		if distancia < menor:
			menor = distancia
			mira = p["x"]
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
	_rolagem_base = 0.0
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
