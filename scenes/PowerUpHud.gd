class_name PowerUpHud
extends CanvasLayer

# HUD da duracao do power-up no layout de `hud_powerup.yaml` (f751 T6). Coordenadas do yaml sao relativas ao topo do
# retrato: somam `safe.position.y`. Power-up ativo = pastilha `botao_hud` 96x60 (sem toque) com o icone do item do
# power-up ativo (clipe `idle` de PowerUpDesenho: pocao/relogio; anima pela troca de quadro nas duracoes do clipe, sem
# escala), os segundos "Ns" (estilo `texto`, a direita) e a barra `trilho` + `cheio` 80x8 (esvazia pela direita).
# Carga guardada (Segunda chance) = segunda pastilha: logo abaixo da ativa quando ha temporizado; sozinha ocupa o slot
# da ativa (x252,y64). Sprite da fonte unica PowerUpDesenho. Relogio `m:ss` do modo Tempo = canto esquerdo, abaixo da
# pausa, fora das pastilhas e da coluna do meio. Cada elemento some quando o seu estado some; com a aula do tutorial aberta
# (`aula_aberta`) tudo fica oculto. Cores vem das pecas do kit, nunca cor de plataforma.

# Pastilha do power-up ativo (x absoluto; y relativo ao topo da safe area)
const PASTILHA_X: float = 252.0
const PASTILHA_Y: float = 64.0
const PASTILHA_W: float = 96.0
const PASTILHA_H: float = 60.0
# Vao entre as pastilhas empilhadas (so com ativo + carga) e altura da pastilha da carga
const PASTILHA_VAO: float = 8.0
const PASTILHA_CARGA_H: float = 48.0
# Elementos da pastilha ativa
const ICONE_X: float = 258.0
const ICONE_Y: float = 66.0
const ICONE_TAM: float = 32.0
const SEGUNDOS_X: float = 292.0
const SEGUNDOS_Y: float = 68.0
const SEGUNDOS_W: float = 48.0
const SEGUNDOS_H: float = 28.0
const BARRA_X: float = 260.0
const BARRA_Y: float = 104.0
const BARRA_W: float = 80.0
const BARRA_H: float = 8.0
# Icone da carga, centrado na pastilha da carga
const CARGA_TAM: float = 32.0
# Relogio m:ss do modo Tempo (esquerda, abaixo do botao de pausa)
const RELOGIO_X: float = 8.0
const RELOGIO_Y: float = 64.0
const RELOGIO_W: float = 80.0
const RELOGIO_H: float = 32.0
const SEGUNDOS_POR_MINUTO: int = 60
# Pecas e icone do kit
const PECA_PASTILHA: StringName = &"botao_hud"
const PECA_TRILHO: StringName = &"trilho"
const PECA_CHEIO: StringName = &"cheio"
# Tipo cuja carga a segunda pastilha mostra (idle do item `coracao`)
const TIPO_CARGA: StringName = &"segunda_chance"
const ESTILO_SEGUNDOS: String = "texto"

# Estado de power-up da Stage e o predicado "a aula do tutorial esta aberta" (injetados por quem cria o HUD; sem predicado
# o HUD nunca se oculta)
var estado: PowerUpState = null
var aula_aberta: Callable = Callable()
# Fonte do relogio injetada pela Stage: Callable que devolve {"ativo": bool, "restante": float} (ativo = o modo tem
# relogio e a partida nao acabou); sem fonte, o relogio nunca aparece
var fonte_relogio: Callable = Callable()
# Quantas vezes a largura inteira da barra mudou (e o cheio foi redimensionado); o teste prova o cache por ela
var barra_atualizacoes: int = 0

var _relogio: Label = null
var _y0: float = 0.0
var _largura: float = 360.0
var _pastilha: Panel = null
var _pastilha_carga: Panel = null
var _icone: _Desenho = null
var _trilho: Panel = null
var _cheio: Panel = null
var _carga: _Desenho = null
var _segundos: Label = null
# Idle do item do tipo ativo: tipo mostrado, tempo acumulado (ms) no ciclo e quadro corrente
var _tipo_icone: StringName = &""
var _tempo_icone_ms: float = 0.0
var _quadro_icone: int = 0
# Duracoes (ms) do idle do tipo mostrado e a soma, lidas uma vez por troca de tipo
var _duracoes_icone: Array[int] = []
var _total_icone_ms: float = 0.0
# Idle do item da carga (`coracao`): tempo acumulado (ms) no ciclo e quadro corrente
var _tempo_carga_ms: float = 0.0
var _quadro_carga: int = 0
# Largura inteira (px, ceil) com que a barra foi montada; -1 = ainda nao montada
var _barra_px: int = -1


# Controle que so executa uma lista de comandos de desenho (textura, retangulos e poligonos)
class _Desenho:
	extends Control

	var comandos: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE

	func definir(novos: Array) -> void:
		if novos == comandos:
			return
		comandos = novos
		queue_redraw()

	func _draw() -> void:
		PowerUpDesenho.desenhar(self, comandos)


func _init() -> void:
	# Mesmo layer do HUD (Pontos/pausa): acima do jogo, abaixo do overlay de pausa
	layer = 1
	var kit: UiKit = UiKit.padrao()
	_pastilha = _novo_painel(kit, PECA_PASTILHA)
	_pastilha_carga = _novo_painel(kit, PECA_PASTILHA)
	_trilho = _novo_painel(kit, PECA_TRILHO)
	_cheio = _novo_painel(kit, PECA_CHEIO)
	_icone = _Desenho.new()
	_carga = _Desenho.new()
	_segundos = UiHelpers.novo_label("", UiHelpers.TAMANHO_TEXTO, 2)
	if kit.ok and kit.label_settings(ESTILO_SEGUNDOS) != null:
		_segundos.label_settings = kit.label_settings(ESTILO_SEGUNDOS)
	_segundos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_segundos.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_relogio = UiHelpers.novo_label("", UiHelpers.TAMANHO_TEXTO, 2)
	if kit.ok and kit.label_settings(ESTILO_SEGUNDOS) != null:
		_relogio.label_settings = kit.label_settings(ESTILO_SEGUNDOS)
	_relogio.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Ordem de desenho: pastilhas atras, conteudo na frente
	for no in [_pastilha, _pastilha_carga, _trilho, _cheio, _icone, _carga, _segundos, _relogio]:
		(no as Control).visible = false
		add_child(no)
	_carga.definir(comandos_do_tipo(TIPO_CARGA))
	aplicar_layout(Vector2(_largura, 640.0), Rect2(0.0, 0.0, _largura, 640.0))


func _process(delta: float) -> void:
	avancar_icone(delta)
	avancar_carga(delta)
	atualizar()


# Painel sem toque que desenha a peca do kit (sem kit valido fica sem estilo)
static func _novo_painel(kit: UiKit, peca: StringName) -> Panel:
	var painel := Panel.new()
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.focus_mode = Control.FOCUS_NONE
	var estilo: StyleBox = kit.estilo_peca(String(peca)) if kit.ok else null
	if estilo == null:
		estilo = StyleBoxEmpty.new()
	painel.add_theme_stylebox_override("panel", estilo)
	return painel


# Reposiciona os elementos a partir do topo da safe area (largura visivel injetada: testavel sem janela)
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_y0 = safe.position.y
	_largura = visible_size.x
	_pastilha.position = rect_pastilha().position
	_pastilha.size = rect_pastilha().size
	_pastilha_carga.position = rect_pastilha_carga().position
	_pastilha_carga.size = rect_pastilha_carga().size
	_icone.position = rect_icone().position
	_icone.size = rect_icone().size
	_trilho.position = rect_barra().position
	_trilho.size = rect_barra().size
	_cheio.position = rect_barra().position
	_cheio.size = Vector2(float(maxi(_barra_px, 0)), BARRA_H)
	_carga.position = rect_carga().position
	_carga.size = rect_carga().size
	_segundos.position = rect_segundos().position
	_segundos.size = rect_segundos().size
	_relogio.position = rect_relogio().position
	_relogio.size = rect_relogio().size


# Pastilha do power-up ativo
func rect_pastilha() -> Rect2:
	return Rect2(PASTILHA_X, _y0 + PASTILHA_Y, PASTILHA_W, PASTILHA_H)


# Alias da pastilha ativa (nome antigo da faixa)
func rect_faixa() -> Rect2:
	return rect_pastilha()


# Pastilha da carga guardada, mesma coluna da ativa: com temporizado ativo fica logo abaixo dela; sem ativo ocupa o slot
# da ativa (x252,y64), sem vao. A posicao depende so do estado do ativo, nunca do tempo.
func rect_pastilha_carga() -> Rect2:
	var y: float = _y0 + PASTILHA_Y
	if _tem_ativo():
		y += PASTILHA_H + PASTILHA_VAO
	return Rect2(PASTILHA_X, y, PASTILHA_W, PASTILHA_CARGA_H)


func _tem_ativo() -> bool:
	return estado != null and estado.ativo() != null


func rect_icone() -> Rect2:
	return Rect2(ICONE_X, _y0 + ICONE_Y, ICONE_TAM, ICONE_TAM)


# Area 80x8 da barra (trilho)
func rect_barra() -> Rect2:
	return Rect2(BARRA_X, _y0 + BARRA_Y, BARRA_W, BARRA_H)


# Parte cheia da barra: x esquerdo fixo, largura proporcional ao restante (esvazia pela direita)
func rect_barra_cheia() -> Rect2:
	return Rect2(BARRA_X, _y0 + BARRA_Y, BARRA_W * fracao(), BARRA_H)


func rect_segundos() -> Rect2:
	return Rect2(SEGUNDOS_X, _y0 + SEGUNDOS_Y, SEGUNDOS_W, SEGUNDOS_H)


# Icone da carga: 32x32 centrado na pastilha da carga
func rect_carga() -> Rect2:
	var pastilha: Rect2 = rect_pastilha_carga()
	return Rect2(pastilha.get_center() - Vector2(CARGA_TAM, CARGA_TAM) / 2.0, Vector2(CARGA_TAM, CARGA_TAM))


# Relogio do modo Tempo
func rect_relogio() -> Rect2:
	return Rect2(RELOGIO_X, _y0 + RELOGIO_Y, RELOGIO_W, RELOGIO_H)


# `m:ss` dos segundos restantes, arredondado para cima (0.2 s -> 0:01); negativo conta como 0
static func formatar_relogio(restante_s: float) -> String:
	var total: int = ceili(maxf(0.0, restante_s))
	var minutos: int = floori(float(total) / float(SEGUNDOS_POR_MINUTO))
	return "%d:%02d" % [minutos, total % SEGUNDOS_POR_MINUTO]


func texto_relogio() -> String:
	return _relogio.text


func relogio_visivel() -> bool:
	return _relogio.visible


# Fracao do tempo que resta (0 a 1) do temporizado ativo
func fracao() -> float:
	if estado == null or estado.ativo() == null or estado.ativo().duracao <= 0.0:
		return 0.0
	return clampf(estado.restante() / estado.ativo().duracao, 0.0, 1.0)


func texto_segundos() -> String:
	return _segundos.text


func pastilha_visivel() -> bool:
	return _pastilha.visible


func pastilha_carga_visivel() -> bool:
	return _pastilha_carga.visible


func icone_visivel() -> bool:
	return _icone.visible


func barra_visivel() -> bool:
	return _trilho.visible


func segundos_visivel() -> bool:
	return _segundos.visible


func carga_visivel() -> bool:
	return _carga.visible


# Quadro atual do icone do tipo ativo e quantos quadros o clipe `idle` dele tem (0 = tipo sem item, cai no glifo)
func quadro_icone() -> int:
	return _quadro_icone


func total_quadros_icone() -> int:
	return PowerUpDesenho.duracoes_ms(_tipo_icone).size()


# Escala e tamanho do no do icone (o idle anima so pela troca de quadro)
func escala_icone() -> Vector2:
	return _icone.scale


func tamanho_icone() -> Vector2:
	return _icone.size


func comandos_icone() -> Array:
	return _icone.comandos


func comandos_carga() -> Array:
	return _carga.comandos


# Quadro do clipe para o tempo (ms) acumulado no ciclo, pelas duracoes (ms) de cada quadro; ultimo se passar do fim
static func _quadro_em(duracoes: Array[int], tempo_ms: float) -> int:
	var acumulado: float = 0.0
	for i in duracoes.size():
		acumulado += float(duracoes[i])
		if tempo_ms < acumulado:
			return i
	return maxi(duracoes.size() - 1, 0)


# Tipo do power-up ativo (vazio sem ativo)
func _tipo_ativo() -> StringName:
	if estado == null or estado.ativo() == null:
		return &""
	return estado.ativo().nome


# Troca o tipo mostrado no icone: reinicia o ciclo no quadro 0 e redesenha no mesmo frame
func _sincronizar_tipo_icone() -> void:
	var tipo: StringName = _tipo_ativo()
	if tipo == &"":
		return
	if tipo == _tipo_icone and not _icone.comandos.is_empty():
		return
	_tipo_icone = tipo
	_tempo_icone_ms = 0.0
	_quadro_icone = 0
	_duracoes_icone = PowerUpDesenho.duracoes_ms(tipo)
	_total_icone_ms = 0.0
	for d in _duracoes_icone:
		_total_icone_ms += float(d)
	_icone.definir(PowerUpDesenho.comandos(tipo, 0))


# Avanca o idle do icone do tipo ativo pelo tempo injetado (s): o quadro e funcao do tempo acumulado e das duracoes (ms)
# do clipe `idle` do item; tipo sem item (sem duracoes) fica no glifo, parado
func avancar_icone(delta: float) -> void:
	_sincronizar_tipo_icone()
	if _tipo_icone == &"":
		return
	if _total_icone_ms <= 0.0:
		return
	_tempo_icone_ms = fposmod(_tempo_icone_ms + delta * 1000.0, _total_icone_ms)
	var quadro: int = _quadro_em(_duracoes_icone, _tempo_icone_ms)
	if quadro == _quadro_icone:
		return
	_quadro_icone = quadro
	_icone.definir(PowerUpDesenho.comandos(_tipo_icone, quadro))


# Quadro corrente do idle do `coracao` na carga
func quadro_carga() -> int:
	return _quadro_carga


# Avanca o idle do item da carga pelo tempo injetado (s): o quadro e funcao do tempo acumulado e das duracoes (ms) de
# cada quadro do clipe; tempo parado (delta 0) mantem o quadro
func avancar_carga(delta: float) -> void:
	var duracoes: Array[int] = PowerUpDesenho.duracoes_ms(TIPO_CARGA)
	var total_ms: float = 0.0
	for d in duracoes:
		total_ms += float(d)
	if total_ms <= 0.0:
		return
	_tempo_carga_ms = fposmod(_tempo_carga_ms + delta * 1000.0, total_ms)
	var quadro: int = duracoes.size() - 1
	var acumulado: float = 0.0
	for i in duracoes.size():
		acumulado += float(duracoes[i])
		if _tempo_carga_ms < acumulado:
			quadro = i
			break
	if quadro == _quadro_carga:
		return
	_quadro_carga = quadro
	_carga.definir(PowerUpDesenho.comandos(TIPO_CARGA, quadro))


# Sincroniza visibilidade e desenho com o estado atual (a cada frame; a pausa congela o estado sozinha)
func atualizar() -> void:
	var oculta: bool = aula_aberta.is_valid() and bool(aula_aberta.call())
	var ativo: PowerUp = null
	if estado != null:
		ativo = estado.ativo()
	var mostra_ativo: bool = ativo != null and not oculta
	var mostra_carga: bool = estado != null and estado.carga() > 0 and not oculta
	_pastilha.visible = mostra_ativo
	_icone.visible = mostra_ativo
	_trilho.visible = mostra_ativo
	_segundos.visible = mostra_ativo
	_pastilha_carga.visible = mostra_carga
	_carga.visible = mostra_carga
	# A carga sobe/desce no mesmo frame em que o ativo aparece/expira
	_pastilha_carga.position = rect_pastilha_carga().position
	_carga.position = rect_carga().position
	if mostra_ativo:
		_sincronizar_tipo_icone()
		_atualizar_barra()
		_segundos.text = "%ds" % ceili(estado.restante())
	else:
		_cheio.visible = false
	_atualizar_relogio(oculta)


# Relogio: so no Contra o tempo, com a partida iniciada e antes de `lost`; a aula do tutorial so o oculta (o texto
# fica e volta ao fechar a aula)
func _atualizar_relogio(oculta: bool) -> void:
	var relogio: Dictionary = fonte_relogio.call() if fonte_relogio.is_valid() else {}
	var ativo: bool = bool(relogio.get("ativo", false)) and Global.is_iniciado()
	if ativo:
		_relogio.text = formatar_relogio(float(relogio.get("restante", 0)))
	_relogio.visible = ativo and not oculta


# Redimensiona o cheio so quando a largura inteira (ceil, 0..80 px) muda; 0 px = sem cheio. A barra depende SO da
# largura: nenhuma cor varia por tipo.
func _atualizar_barra() -> void:
	var px: int = ceili(rect_barra_cheia().size.x)
	if px == _barra_px:
		_cheio.visible = px > 0
		return
	_barra_px = px
	barra_atualizacoes += 1
	_cheio.size = Vector2(float(px), BARRA_H)
	_cheio.visible = px > 0


# Largura inteira (px) do cheio no momento
func largura_cheio() -> float:
	return _cheio.size.x if _cheio.visible else 0.0


# Desenho do icone por tipo: fachada da fonte unica PowerUpDesenho (a mesma do icone da plataforma).
static func comandos_do_tipo(nome: StringName) -> Array:
	return PowerUpDesenho.comandos(nome)
