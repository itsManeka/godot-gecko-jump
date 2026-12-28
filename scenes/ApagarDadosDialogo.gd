class_name ApagarDadosDialogo
extends CanvasLayer

# Dialogo de apagar os dados do ranking, em 2 passos (f752 T3, `apagar_dados.yaml`): pergunta -> confirmacao -> pedido ao
# servico. Placa 336x306; Apagar `botao` 288x52 e Cancelar `cta` 288x64 (o maior); movimento (f752 T6): conteudo em `_raiz` (`entra_tela`/`sai_tela`).
# Overlay modal (camada 13, `process_mode = ALWAYS`, fundo COR_VEU); todo toque/clique e consumido e o fundo
# nao fecha nada. Botao aciona ao soltar com o dedo dentro do retangulo; Esc/P (acao `pause`) = Cancelar (ou `OK` no
# sucesso e na conta que caiu, este com `fechado(false)`: nada foi apagado). Texto sem acento. Nenhum retangulo muda entre passos e estados: so o texto e o rotulo trocam.
# O foco inicial e sempre o Cancelar (o destrutivo nunca nasce focado) em todo passo e estado; no sucesso e na conta que
# caiu, sem Cancelar, fica no `OK`. O passo 2 so abre por `Continuar`; nao ha timer escondido. O prazo do pedido e o do transporte do addon
# (o servico nao tem timer proprio), entao o dialogo so espera a resposta; os pontos de `Apagando...` ciclam em `_process`.
# Cancelar com o pedido em voo fecha sem desfazer: a resposta que chegar depois nao reabre nem muda o dialogo (o servico
# ainda limpa o local e emite `dados_apagados`). Fechar so esconde: nao libere o no com pedido em voo.

# Emitido ao fechar: `apagou` e true so quando o jogador fechou o sucesso (`OK`/`pause`).
signal fechado(apagou: bool)

enum Estado { PERGUNTA, CONFIRMACAO, APAGANDO, SUCESSO, SEM_CONEXAO, ERRO_SERVIDOR, CONTA_CAIU }
enum Item { PRIMARIO, CANCELAR }

# Acima da subtela Privacidade (PrivacidadeScreen.CAMADA = 12)
const CAMADA: int = 13
const COR_FUNDO: Color = UiHelpers.COR_VEU

# Medidas em px logicos de 360x640 de `esteira-sprites/jogos/gecko-jump/telas/apagar_dados.yaml` (y do yaml - (-153), o
# topo da placa, = offset relativo ao topo da placa `y0`; `ancora: meio`; `x: centro` de 336 = 12).
const LARGURA: float = 360.0
const PLACA_X: float = 12.0
const PLACA_LARGURA: float = 336.0
const PLACA_ALTURA: float = 306.0
const X: float = 36.0
const CONTEUDO_LARGURA: float = 288.0
const TEXTO_Y: float = 24.0
const TEXTO_ALTURA: float = 64.0
const TEXTO_SEC_Y: float = 94.0
const TEXTO_SEC_ALTURA: float = 28.0
# Apagar (`botao` 288x52) acima; Cancelar (`cta` 288x64, o maior) embaixo
const PRIMARIO_Y: float = 138.0
const PRIMARIO_ALTURA: float = 52.0
const CANCELAR_Y: float = 218.0
const CANCELAR_ALTURA: float = 64.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const TAMANHO_CTA: int = UiHelpers.TAMANHO_BOTAO
# Pontos de `Apagando...`: um passo a cada 0,4 s (`Apagando`, `Apagando.`, `Apagando..`, `Apagando...`).
const INTERVALO_PONTOS: float = 0.4
const PONTOS_MAX: int = 3

const TEXTO_CANCELAR: String = "Cancelar"
const LINHA_RECORDE: String = "Seu recorde local fica."
const LINHA_NADA_APAGADO: String = "Nada foi apagado."

# Seam de teste: objeto com `apagar_meus_dados() -> int` (enum `RankingService.ResultadoApagar`); null = autoload.
var servico: Object = null

var _estado: int = Estado.PERGUNTA
var _foco: int = Item.CANCELAR
var _aberta: bool = false
# Contador do pedido: cancelar, reabrir e novo pedido o incrementam; resposta de pedido antigo e ignorada.
var _pedido: int = 0
var _pontos: int = PONTOS_MAX
var _acumulado: float = 0.0
var _fundo: ColorRect
var _raiz: Control
var _tweens: Array[Tween] = []
var _painel: Panel
var _texto: Label
var _texto_sec: Label
var _molduras: Array[Panel] = []
var _botao_paineis: Array[Panel] = []
var _botao_rotulos: Array[Label] = []
var _rects: Array[Rect2] = []
var _rect_texto: Rect2 = Rect2()
var _rect_texto_sec: Rect2 = Rect2()
var _rect_painel: Rect2 = Rect2()
var _tamanho: Vector2 = Vector2(LARGURA, 640.0)
var _toques: Dictionary = {}
var _pressionado: int = -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		_rects.append(Rect2())
	aplicar_layout(Vector2(LARGURA, 640.0), Rect2(Vector2.ZERO, Vector2(LARGURA, 640.0)))


func _ready() -> void:
	layer = CAMADA
	visible = false
	_fundo = ColorRect.new()
	_fundo.color = COR_FUNDO
	_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fundo.focus_mode = Control.FOCUS_NONE
	add_child(_fundo)
	# Conteudo numa raiz propria: a entrada sobe so ela (`entra_tela`), o veu fica parado
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_painel = _novo_panel(UiHelpers.estilo_painel())
	_raiz.add_child(_painel)
	_texto = UiHelpers.novo_label_placa("", "placa")
	_raiz.add_child(_texto)
	_texto_sec = UiHelpers.novo_label_placa("", "placa_sec")
	_raiz.add_child(_texto_sec)
	for i in 2:
		var cta := i == Item.CANCELAR
		var moldura := _novo_panel(UiHelpers.estilo_cta("foco") if cta else UiHelpers.estilo_botao("foco"))
		_raiz.add_child(moldura)
		_molduras.append(moldura)
		var painel := _novo_panel(UiHelpers.estilo_cta("normal") if cta else UiHelpers.estilo_botao("normal"))
		_raiz.add_child(painel)
		var rotulo := UiHelpers.novo_rotulo_botao("", TAMANHO_CTA if cta else TAMANHO_TEXTO)
		painel.add_child(rotulo)
		_botao_paineis.append(painel)
		_botao_rotulos.append(rotulo)
	_posicionar()
	_atualizar_visual()


func _process(delta: float) -> void:
	if not _aberta or _estado != Estado.APAGANDO:
		return
	_acumulado += delta
	if _acumulado >= INTERVALO_PONTOS:
		_acumulado = fmod(_acumulado, INTERVALO_PONTOS)
		_pontos = (_pontos + 1) % (PONTOS_MAX + 1)
		_atualizar_visual()


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Processa um evento de entrada; devolve true se foi consumido (dialogo aberto consome todo toque).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberta:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		_tratar_ponteiro(toque.index, toque.pressed, toque.position)
		return true
	if event is InputEventScreenDrag:
		return true
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		return mov.device != InputEvent.DEVICE_ID_EMULATION and _toques.has(UiHelpers.DEDO_MOUSE)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Centra a placa de 306 px na altura visivel da safe area: y0 = s_top + floor((U - 306) / 2) (640 -> 167).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	var y0 := s_top + floorf((util - PLACA_ALTURA) / 2.0)
	_rect_texto = Rect2(X, y0 + TEXTO_Y, CONTEUDO_LARGURA, TEXTO_ALTURA)
	_rect_texto_sec = Rect2(X, y0 + TEXTO_SEC_Y, CONTEUDO_LARGURA, TEXTO_SEC_ALTURA)
	_rects[Item.PRIMARIO] = Rect2(X, y0 + PRIMARIO_Y, CONTEUDO_LARGURA, PRIMARIO_ALTURA)
	_rects[Item.CANCELAR] = Rect2(X, y0 + CANCELAR_Y, CONTEUDO_LARGURA, CANCELAR_ALTURA)
	_rect_painel = Rect2(PLACA_X, y0, PLACA_LARGURA, PLACA_ALTURA)
	if _fundo != null:
		_posicionar()
		_atualizar_visual()


func rect_texto() -> Rect2:
	return _rect_texto


## Linha secundaria (`placa_sec`): "Seu recorde local fica." e as variantes de estado.
func rect_texto_sec() -> Rect2:
	return _rect_texto_sec


func rect_primario() -> Rect2:
	return _rects[Item.PRIMARIO]


func rect_cancelar() -> Rect2:
	return _rects[Item.CANCELAR]


func rect_painel() -> Rect2:
	return _rect_painel


func estado_atual() -> int:
	return _estado


# Item com foco (enum Item).
func foco_atual() -> int:
	return _foco


func esta_aberta() -> bool:
	return _aberta


# Linha 1 do texto (em `Apagando` leva os pontos do ciclo).
func texto_linha1() -> String:
	if _estado == Estado.APAGANDO:
		return "Apagando" + ".".repeat(_pontos)
	return _textos(_estado)[0]


func texto_linha2() -> String:
	return _textos(_estado)[1]


# Rotulo do botao primario sem o marcador de foco.
func texto_primario() -> String:
	return _textos(_estado)[2]


func texto_cancelar() -> String:
	return TEXTO_CANCELAR


# Cancelar so some nos estados de um botao so (sucesso e conta que caiu).
func item_visivel(item: int) -> bool:
	return item != Item.CANCELAR or (_estado != Estado.SUCESSO and _estado != Estado.CONTA_CAIU)


# Item aceita acao: visivel e, no primario, fora de `Apagando`.
func item_habilitado(item: int) -> bool:
	if not item_visivel(item):
		return false
	return item != Item.PRIMARIO or _estado != Estado.APAGANDO


# Abre no passo 1 com o foco no Cancelar.
func abrir() -> void:
	_pedido += 1
	_estado = Estado.PERGUNTA
	_aberta = true
	_toques.clear()
	_pressionado = -1
	_foco = _foco_padrao()
	_parar_tweens()
	visible = true
	_atualizar_visual()
	# Veu aparece e o conteudo sobe `entra_tela.px` (f752 T6); o consumo de toque vale desde o 1o frame (`_aberta`)
	_tweens = UiHelpers.tela_entra(_raiz, _fundo)


# Fecha por fora (a Stage encerra a pausa): so esconde, nao apaga nada. `imediato` = some na hora, sem a saida.
func fechar(imediato: bool = false) -> void:
	if _aberta:
		_fechar(false, imediato)


func _textos(estado: int) -> Array[String]:
	match estado:
		Estado.CONFIRMACAO:
			return ["Isso não tem volta.", LINHA_RECORDE, "Apagar mesmo"]
		Estado.APAGANDO:
			return ["Apagando...", "Aguarde.", "Apagar mesmo"]
		Estado.SUCESSO:
			return ["Dados apagados.", LINHA_RECORDE, "OK"]
		Estado.SEM_CONEXAO:
			return ["Sem conexão", LINHA_NADA_APAGADO, "Tentar de novo"]
		Estado.ERRO_SERVIDOR:
			return ["Servidor com problema", LINHA_NADA_APAGADO, "Tentar de novo"]
		Estado.CONTA_CAIU:
			return ["Entre de novo na conta", LINHA_NADA_APAGADO, "OK"]
	return ["Apagar seus dados\ndo ranking?", LINHA_RECORDE, "Continuar"]


# Foco de todo passo e estado: o Cancelar; sem ele (sucesso), o `OK`.
func _foco_padrao() -> int:
	return Item.CANCELAR if item_visivel(Item.CANCELAR) else Item.PRIMARIO


func _mudar_estado(novo: int) -> void:
	_estado = novo
	_foco = _foco_padrao()
	_toques.clear()
	_pressionado = -1
	_atualizar_visual()


func _fechar(apagou: bool, imediato: bool = false) -> void:
	var estava_visivel := visible
	_aberta = false
	_pedido += 1
	_toques.clear()
	_pressionado = -1
	_sair(estava_visivel, imediato)
	fechado.emit(apagou)


# Saida: o conteudo e o veu apagam em `sai_tela.ms` sem deslocar nada; so depois o dialogo some.
func _sair(estava_visivel: bool, imediato: bool) -> void:
	_parar_tweens()
	if not estava_visivel:
		visible = false
		return
	if imediato:
		_terminar_saida()
		return
	_tweens = UiHelpers.tela_sai(_raiz, _fundo)
	if _tweens.is_empty():
		_terminar_saida()
	else:
		_tweens[0].finished.connect(_terminar_saida)


func _parar_tweens() -> void:
	for t in _tweens:
		if t != null and t.is_valid():
			t.kill()
	_tweens.clear()
	UiHelpers.tela_repouso(_raiz, _fundo)


func _terminar_saida() -> void:
	if _aberta:
		return
	visible = false
	UiHelpers.tela_repouso(_raiz, _fundo)


# Ao apertar `Apagar mesmo`/`Tentar de novo`: vai a `Apagando` e dispara o pedido no fim do frame (fire-and-forget de
# corrotina: o Godot nao deixa chama-la sem `await`, como em `RankingService.enviar_partida_sem_esperar`).
func _pedir() -> void:
	_pedido += 1
	_pontos = PONTOS_MAX
	_acumulado = 0.0
	_mudar_estado(Estado.APAGANDO)
	_executar.call_deferred(_pedido)


func _executar(id: int) -> void:
	var alvo: Object = servico
	if alvo == null:
		alvo = RankingService
	if not alvo.has_method("apagar_meus_dados"):
		_mudar_estado(Estado.ERRO_SERVIDOR)
		return
	var resultado: Variant = await alvo.apagar_meus_dados()
	# Cancelado, reaberto ou refeito enquanto esperava: a resposta antiga nao muda nada.
	if id != _pedido or _estado != Estado.APAGANDO:
		return
	_mudar_estado(_estado_do_resultado(int(resultado)))


func _estado_do_resultado(resultado: int) -> int:
	if resultado == RankingService.ResultadoApagar.APAGADO:
		return Estado.SUCESSO
	if resultado == RankingService.ResultadoApagar.ERRO_SERVIDOR:
		return Estado.ERRO_SERVIDOR
	if resultado == RankingService.ResultadoApagar.CONTA_CAIU:
		return Estado.CONTA_CAIU
	# SEM_CONEXAO e DESLIGADO (o botao de T5 nao deixa chegar aqui): "Sem conexao".
	return Estado.SEM_CONEXAO


func _posicionar() -> void:
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_texto.position = _rect_texto.position
	_texto.size = _rect_texto.size
	_texto_sec.position = _rect_texto_sec.position
	_texto_sec.size = _rect_texto_sec.size
	for i in 2:
		var r: Rect2 = _rects[i]
		_molduras[i].position = r.position
		_molduras[i].size = r.size
		_botao_paineis[i].position = r.position
		_botao_paineis[i].size = r.size
		_botao_rotulos[i].size = r.size


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null and key.echo:
		return false
	if event.is_action_pressed("pause"):
		_fechar(_estado == Estado.SUCESSO)
		return true
	if event.is_action_pressed("ui_down"):
		_mover_foco()
		return true
	if event.is_action_pressed("ui_up"):
		_mover_foco()
		return true
	if event.is_action_pressed("ui_accept"):
		_acionar(_foco)
		return true
	return false


# Alterna o foco entre os itens habilitados (sao no maximo 2); so toca o cue quando o item muda.
func _mover_foco() -> void:
	var outro := Item.CANCELAR if _foco == Item.PRIMARIO else Item.PRIMARIO
	if item_habilitado(outro):
		_foco = outro
		UiSfx.focus()
	_atualizar_visual()


func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	_tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)
	return true


func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> void:
	if pressionado:
		var item := _item_em(pos)
		_toques[dedo] = item
		_pressionado = item if item != -1 and item_habilitado(item) else -1
		_atualizar_visual()
		return
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	_atualizar_visual()
	if inicio != -1 and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)


func _acionar(item: int) -> void:
	if not item_habilitado(item):
		return
	UiSfx.click()
	if item == Item.CANCELAR:
		_fechar(false)
		return
	match _estado:
		Estado.PERGUNTA:
			_mudar_estado(Estado.CONFIRMACAO)
		Estado.SUCESSO:
			_fechar(true)
		Estado.CONTA_CAIU:
			_fechar(false)
		_:
			# CONFIRMACAO (`Apagar mesmo`), SEM_CONEXAO e ERRO_SERVIDOR (`Tentar de novo`, sem repetir os passos)
			_pedir()


func _item_em(pos: Vector2) -> int:
	for i in 2:
		if item_visivel(i) and (_rects[i] as Rect2).has_point(pos):
			return i
	return -1


func _atualizar_visual() -> void:
	if _molduras.is_empty():
		return
	_texto.text = texto_linha1()
	_texto_sec.text = texto_linha2()
	var nomes: Array[String] = [texto_primario(), texto_cancelar()]
	for i in 2:
		var cta := i == Item.CANCELAR
		var visivel := item_visivel(i)
		var habilitado := item_habilitado(i)
		var estado := "normal"
		if not habilitado:
			estado = "desligado"
		elif _pressionado == i:
			estado = "apertado"
		_molduras[i].visible = habilitado and _foco == i
		_botao_paineis[i].visible = visivel
		var estilo := UiHelpers.estilo_cta(estado) if cta else UiHelpers.estilo_botao(estado)
		_botao_paineis[i].add_theme_stylebox_override("panel", estilo)
		_botao_rotulos[i].text = ("> " if habilitado and _foco == i else "") + nomes[i]
		# Botao desligado (Apagar em `Apagando`): cor `cor_desligado` do kit, sem cor nova
		var cor := UiHelpers.cor_rotulo("rotulo_cta" if cta else "rotulo", not habilitado)
		if _botao_rotulos[i].label_settings != null:
			_botao_rotulos[i].label_settings.font_color = cor
		_botao_rotulos[i].add_theme_color_override("font_color", cor)
		UiHelpers.animar_pressao(_botao_rotulos[i], estado, "cta" if cta else "botao")


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p
