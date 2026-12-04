class_name ApelidoDialogo
extends CanvasLayer

# Dialogo de apelido do ranking online (handoff 6): pede 3 a 24 caracteres e salva pelo servico. Montado por codigo, no
# molde de `ApagarDadosDialogo`: camada 14 (acima de Apagar = 13), `process_mode = ALWAYS` (roda com a arvore pausada),
# fundo COR_FUNDO_OVERLAY, painel do kit. Texto sem acento.
# Entrada de texto: um `LineEdit` real (so ele abre o teclado do sistema), entao o `_input` do dialogo NAO consome
# toque/clique dentro do retangulo do campo; todo o resto e consumido e o fundo nao fecha nada. Botao aciona ao soltar
# com o dedo dentro do retangulo. Com o campo focado so Esc cancela: a letra P (acao `pause`) e o Espaco (`ui_accept`)
# sao inseridos no texto aqui mesmo (a tela de baixo consome a acao antes do `LineEdit` e engoliria a tecla); Enter
# salva so com Salvar habilitado. Sem o campo focado, `pause` cancela (no sucesso, fecha como salvo).
# Cancelar/Esc fecha sem gravar em qualquer estado, tambem com o pedido em voo: o contador `_pedido` ignora a resposta
# tardia. O prazo do pedido e o do transporte do addon (sem timer proprio); os pontos de `Verificando...` ciclam em
# `_process` a cada 0,4 s, como `Apagando...`. Fechar so esconde: nao libere o no com pedido em voo.
# O cache do apelido e do servico (`RankingService`), nunca do dialogo.

# Emitido ao fechar: `salvo` e true so quando o jogador fechou o sucesso; `apelido` = o devolvido pelo servidor ("" sem salvar).
signal fechado(salvo: bool, apelido: String)

enum Estado { EDITANDO, VALIDANDO, SUCESSO, RECUSADO, INVALIDO, SEM_CONEXAO, ERRO_SERVIDOR }
enum Item { CAMPO, SALVAR, CANCELAR, OK }

# Acima do Apagar dados (ApagarDadosDialogo.CAMADA = 13)
const CAMADA: int = 14
const COR_FUNDO: Color = UiHelpers.COR_FUNDO_OVERLAY

# Medidas em px logicos de 360x640 (handoff 6.2), relativas ao topo do bloco (y0)
const LARGURA: float = 360.0
const X: float = 32.0
const CONTEUDO_LARGURA: float = 296.0
const BLOCO_ALTURA: float = 314.0
const TITULO_ALTURA: float = 60.0
const LINHA_Y: float = 72.0
const LINHA_ALTURA: float = 34.0
const DICA_LARGURA: float = 220.0
const CONTADOR_X: float = 264.0
const CONTADOR_LARGURA: float = 64.0
const CAMPO_Y: float = 118.0
const MENSAGEM_Y: float = 182.0
const MENSAGEM_ALTURA: float = 68.0
const BOTOES_Y: float = 262.0
const BOTAO_ALTURA: float = 52.0
const BOTAO_LARGURA: float = 144.0
const CANCELAR_X: float = 184.0
const MARGEM_CAMPO_H: int = 32
const MARGEM_CAMPO_V: int = 6
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const TAMANHO_TITULO: int = UiHelpers.TAMANHO_TITULO
const CONTORNO_TEXTO: int = 2
const CONTORNO_TITULO: int = 4
# Se `"> Cancelar"` medir mais que isto (px, fonte 32), o rotulo focado sai sem o prefixo (handoff 6.5).
const LARGURA_ROTULO_MAX: float = 130.0
# Pontos de `Verificando...`: um passo a cada 0,4 s (`Verificando`, `.`, `..`, `...`).
const INTERVALO_PONTOS: float = 0.4
const PONTOS_MAX: int = 3
# Layout com teclado virtual aberto (handoff 6.3): sem titulo, y0 = s_top + 24, conteudo de 242 px.
const COMPACTO_Y0: float = 24.0
const COMPACTO_ALTURA: float = 242.0
const COMPACTO_CAMPO_Y: float = 46.0
const COMPACTO_MENSAGEM_Y: float = 110.0
const COMPACTO_BOTOES_Y: float = 190.0

const TEXTO_TITULO: String = "Seu apelido"
const TEXTO_DICA: String = "3 a 24 caracteres"
const TEXTO_SALVAR: String = "Salvar"
const TEXTO_CANCELAR: String = "Cancelar"
const TEXTO_OK: String = "OK"
const PREFIXO_FOCO: String = "> "

# Seam de teste: objeto com `definir_apelido(nome) -> int` (enum `RankingApelido.ResultadoApelido`) e, opcional,
# `apelido_local() -> String`; null = autoload `RankingService`.
var servico: Object = null
# Seam de teste do teclado virtual: `func() -> bool`; invalido = `DisplayServer.virtual_keyboard_get_height() > 0`.
var teclado_aberto: Callable = Callable()

var _estado: int = Estado.EDITANDO
var _foco: int = Item.CAMPO
var _aberto: bool = false
var _atual: String = ""
var _salvo: String = ""
# Contador do pedido: cancelar, reabrir e novo pedido o incrementam; resposta de pedido antigo e ignorada.
var _pedido: int = 0
var _pontos: int = PONTOS_MAX
var _acumulado: float = 0.0
var _fundo: ColorRect
var _painel: Panel
var _titulo: Label
var _dica: Label
var _contador: Label
var _mensagem: Label
var _campo: LineEdit
var _molduras: Array[Panel] = []
var _botao_paineis: Array[Panel] = []
var _botao_rotulos: Array[Label] = []
var _rects: Array[Rect2] = []
var _rect_titulo: Rect2 = Rect2()
var _rect_dica: Rect2 = Rect2()
var _rect_contador: Rect2 = Rect2()
var _rect_mensagem: Rect2 = Rect2()
var _rect_painel: Rect2 = Rect2()
var _tamanho: Vector2 = Vector2(LARGURA, 640.0)
var _safe: Rect2 = Rect2(Vector2.ZERO, Vector2(LARGURA, 640.0))
var _teclado_ativo: bool = false
var _toques: Dictionary = {}
var _pressionado: int = -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 4:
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
	_painel = _novo_panel(UiHelpers.estilo_painel())
	add_child(_painel)
	_titulo = UiHelpers.novo_label(TEXTO_TITULO, TAMANHO_TITULO, CONTORNO_TITULO, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_titulo)
	_dica = UiHelpers.novo_label(TEXTO_DICA, TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_LEFT)
	add_child(_dica)
	_contador = UiHelpers.novo_label("", TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_RIGHT)
	add_child(_contador)
	_mensagem = UiHelpers.novo_label("", TAMANHO_TEXTO, CONTORNO_TEXTO, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_mensagem)
	for i in 4:
		var moldura := _novo_panel(UiHelpers.estilo_botao("foco"))
		add_child(moldura)
		_molduras.append(moldura)
		if i == Item.CAMPO:
			_campo = _novo_campo()
			add_child(_campo)
			_botao_paineis.append(null)
			_botao_rotulos.append(null)
			continue
		var painel := _novo_panel(UiHelpers.estilo_botao("normal"))
		add_child(painel)
		var rotulo := UiHelpers.novo_rotulo_botao("", TAMANHO_TEXTO)
		painel.add_child(rotulo)
		_botao_paineis.append(painel)
		_botao_rotulos.append(rotulo)
	_posicionar()
	_atualizar_visual()


func _process(delta: float) -> void:
	if not _aberto:
		return
	atualizar_teclado()
	if _estado != Estado.VALIDANDO:
		return
	_acumulado += delta
	if _acumulado >= INTERVALO_PONTOS:
		_acumulado = fmod(_acumulado, INTERVALO_PONTOS)
		_pontos = (_pontos + 1) % (PONTOS_MAX + 1)
		_atualizar_visual()


func _input(event: InputEvent) -> void:
	if tratar_evento(event):
		get_viewport().set_input_as_handled()


# Processa um evento de entrada; devolve true se foi consumido (dialogo aberto consome tudo, menos o toque no campo).
func tratar_evento(event: InputEvent) -> bool:
	if not _aberto:
		return false
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		return _tratar_ponteiro(toque.index, toque.pressed, toque.position)
	if event is InputEventScreenDrag:
		var arrasto := event as InputEventScreenDrag
		return not _no_campo(arrasto.position)
	if event is InputEventMouseButton:
		return _tratar_mouse(event as InputEventMouseButton)
	if event is InputEventMouseMotion:
		var mov := event as InputEventMouseMotion
		return mov.device != InputEvent.DEVICE_ID_EMULATION and _toques.has(UiHelpers.DEDO_MOUSE)
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		return _tratar_acao(event)
	return false


# Centra o bloco de 314 px na altura visivel da safe area: y0 = s_top + floor((U - 314) / 2) (640 -> 163).
func aplicar_layout(visible_size: Vector2, safe: Rect2) -> void:
	_tamanho = visible_size
	_safe = safe
	var s_top := safe.position.y
	var s_bottom := visible_size.y - safe.end.y
	var util := visible_size.y - s_top - s_bottom
	var y0: float
	var altura: float
	var linha_y: float
	var campo_y: float
	var mensagem_y: float
	var botoes_y: float
	if _teclado_ativo:
		# Handoff 6.3: sem titulo, bloco ancorado no topo (y0 = s_top + 24, conteudo de 242 px).
		y0 = s_top + COMPACTO_Y0
		altura = COMPACTO_ALTURA
		linha_y = 0.0
		campo_y = COMPACTO_CAMPO_Y
		mensagem_y = COMPACTO_MENSAGEM_Y
		botoes_y = COMPACTO_BOTOES_Y
		_rect_titulo = Rect2()
	else:
		y0 = s_top + floorf((util - BLOCO_ALTURA) / 2.0)
		altura = BLOCO_ALTURA
		linha_y = LINHA_Y
		campo_y = CAMPO_Y
		mensagem_y = MENSAGEM_Y
		botoes_y = BOTOES_Y
		_rect_titulo = Rect2(X, y0, CONTEUDO_LARGURA, TITULO_ALTURA)
	_rect_dica = Rect2(X, y0 + linha_y, DICA_LARGURA, LINHA_ALTURA)
	_rect_contador = Rect2(CONTADOR_X, y0 + linha_y, CONTADOR_LARGURA, LINHA_ALTURA)
	_rects[Item.CAMPO] = Rect2(X, y0 + campo_y, CONTEUDO_LARGURA, BOTAO_ALTURA)
	_rect_mensagem = Rect2(X, y0 + mensagem_y, CONTEUDO_LARGURA, MENSAGEM_ALTURA)
	_rects[Item.SALVAR] = Rect2(X, y0 + botoes_y, BOTAO_LARGURA, BOTAO_ALTURA)
	_rects[Item.CANCELAR] = Rect2(CANCELAR_X, y0 + botoes_y, BOTAO_LARGURA, BOTAO_ALTURA)
	_rects[Item.OK] = Rect2(X, y0 + botoes_y, CONTEUDO_LARGURA, BOTAO_ALTURA)
	_rect_painel = UiHelpers.rect_painel(Rect2(X, y0, CONTEUDO_LARGURA, altura))
	if _fundo != null:
		_posicionar()
		_atualizar_visual()


# Reavalia o teclado virtual (seam `teclado_aberto` ou o do sistema) e refaz o layout so quando ele abriu ou fechou;
# texto, foco, estado e mensagem nao mudam.
func atualizar_teclado() -> void:
	var aberto := _consultar_teclado()
	if aberto != _teclado_ativo:
		_teclado_ativo = aberto
		aplicar_layout(_tamanho, _safe)


func teclado_ativo() -> bool:
	return _teclado_ativo


func titulo_visivel() -> bool:
	return _titulo != null and _titulo.visible


func _consultar_teclado() -> bool:
	if teclado_aberto.is_valid():
		return bool(teclado_aberto.call())
	# Sem suporte (desktop, headless) a chamada imprime erro de engine: so consulta com o recurso presente.
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return false
	return DisplayServer.virtual_keyboard_get_height() > 0


# Largura (px) de um texto na fonte do jogo em fonte 32; usada na decisao do prefixo `"> "` e nos testes.
static func largura_texto(texto: String) -> float:
	return UiHelpers.FONTE.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1.0, TAMANHO_TEXTO).x


func rect_painel() -> Rect2:
	return _rect_painel


func rect_titulo() -> Rect2:
	return _rect_titulo


func rect_dica() -> Rect2:
	return _rect_dica


func rect_contador() -> Rect2:
	return _rect_contador


func rect_mensagem() -> Rect2:
	return _rect_mensagem


# Retangulo de um item (enum Item); o `OK` ocupa o lugar de Salvar+Cancelar so no sucesso.
func rect_item(item: int) -> Rect2:
	return _rects[item]


func rect_campo() -> Rect2:
	return _rects[Item.CAMPO]


func rect_salvar() -> Rect2:
	return _rects[Item.SALVAR]


func rect_cancelar() -> Rect2:
	return _rects[Item.CANCELAR]


func rect_ok() -> Rect2:
	return _rects[Item.OK]


func campo() -> LineEdit:
	return _campo


func estado_atual() -> int:
	return _estado


# Item com foco (enum Item).
func foco_atual() -> int:
	return _foco


func esta_aberto() -> bool:
	return _aberto


# Linha 1 da mensagem (em `Verificando` leva os pontos do ciclo).
func mensagem_linha1() -> String:
	return _linhas_mensagem()[0]


func mensagem_linha2() -> String:
	return _linhas_mensagem()[1]


func texto_contador() -> String:
	return RankingApelido.contador(_texto_campo())


func texto_item(item: int) -> String:
	match item:
		Item.SALVAR:
			return TEXTO_SALVAR
		Item.CANCELAR:
			return TEXTO_CANCELAR
		Item.OK:
			return TEXTO_OK
	return ""


# Rotulo desenhado do botao (com o prefixo de foco quando ele cabe).
func rotulo_botao(item: int) -> String:
	return _botao_rotulos[item].text if item != Item.CAMPO and _botao_rotulos.size() > item else ""


# `"> Cancelar"` cabe no botao de 144 px com margem (medido, nao suposto).
func prefixo_cabe() -> bool:
	return largura_texto(PREFIXO_FOCO + TEXTO_CANCELAR) <= LARGURA_ROTULO_MAX


# Item aparece: Salvar e Cancelar fora do sucesso; `OK` so no sucesso; o campo sempre.
func item_visivel(item: int) -> bool:
	if item == Item.OK:
		return _estado == Estado.SUCESSO
	if item == Item.SALVAR or item == Item.CANCELAR:
		return _estado != Estado.SUCESSO
	return true


# Item aceita acao: visivel e, conforme o estado, campo editavel / Salvar com texto valido.
func item_habilitado(item: int) -> bool:
	if not item_visivel(item):
		return false
	if item == Item.CAMPO:
		return _estado != Estado.VALIDANDO and _estado != Estado.SUCESSO
	if item == Item.SALVAR:
		if _estado == Estado.VALIDANDO or _estado == Estado.RECUSADO or _estado == Estado.INVALIDO:
			return false
		var local := RankingApelido.estado_local(_texto_campo(), _atual)
		return local == RankingApelido.Estado.VALIDO or local == RankingApelido.Estado.NO_LIMITE
	return true


# Abre com o campo no apelido atual ("" = sem apelido) e o foco nele; reinicia todo estado.
func abrir(apelido_atual: String = "") -> void:
	_pedido += 1
	_atual = apelido_atual
	_salvo = ""
	_estado = Estado.EDITANDO
	_pontos = PONTOS_MAX
	_acumulado = 0.0
	_aberto = true
	_toques.clear()
	_pressionado = -1
	_foco = Item.CAMPO
	_campo.text = apelido_atual
	_campo.caret_column = _campo.text.length()
	visible = true
	atualizar_teclado()
	_atualizar_visual()


# Fecha por fora (a Stage encerra a pausa): so esconde, nao grava nada.
func fechar() -> void:
	if _aberto:
		_fechar(false, "")


func _texto_campo() -> String:
	return _campo.text if _campo != null else ""


func _linhas_mensagem() -> Array[String]:
	match _estado:
		Estado.VALIDANDO:
			return ["Verificando" + ".".repeat(_pontos), ""]
		Estado.SUCESSO:
			return ["Apelido salvo!", ""]
		Estado.RECUSADO:
			return ["Apelido nao permitido.", "Escolha outro."]
		Estado.INVALIDO:
			return ["Apelido invalido.", "Use letras e numeros."]
		Estado.SEM_CONEXAO:
			return ["Sem conexao.", "Conecte e salve de novo."]
		Estado.ERRO_SERVIDOR:
			return ["Servidor com problema", "Tente em instantes."]
	return [RankingApelido.texto_estado(RankingApelido.estado_local(_texto_campo(), _atual)), ""]


# Foco de cada estado: Cancelar com o pedido em voo, `OK` no sucesso, o campo nos demais.
func _foco_padrao() -> int:
	if _estado == Estado.VALIDANDO:
		return Item.CANCELAR
	if _estado == Estado.SUCESSO:
		return Item.OK
	return Item.CAMPO


func _mudar_estado(novo: int) -> void:
	_estado = novo
	_foco = _foco_padrao()
	_toques.clear()
	_pressionado = -1
	_atualizar_visual()


func _fechar(salvo: bool, apelido: String) -> void:
	_aberto = false
	_pedido += 1
	_toques.clear()
	_pressionado = -1
	if _campo != null and _campo.has_focus():
		_campo.release_focus()
	visible = false
	fechado.emit(salvo, apelido)


# Ao apertar Salvar: vai a `Verificando` e dispara o pedido no fim do frame (fire-and-forget de corrotina: o Godot nao
# deixa chama-la sem `await`, como em `ApagarDadosDialogo._pedir`).
func _pedir() -> void:
	_pedido += 1
	_pontos = PONTOS_MAX
	_acumulado = 0.0
	_mudar_estado(Estado.VALIDANDO)
	_executar.call_deferred(_pedido, RankingApelido.normalizar(_texto_campo()))


func _executar(id: int, texto: String) -> void:
	var alvo: Object = servico
	if alvo == null:
		alvo = RankingService
	if not alvo.has_method("definir_apelido"):
		_mudar_estado(Estado.ERRO_SERVIDOR)
		return
	var resultado: Variant = await alvo.definir_apelido(texto)
	# Cancelado, reaberto ou refeito enquanto esperava: a resposta antiga nao muda nada.
	if id != _pedido or _estado != Estado.VALIDANDO:
		return
	var proximo := _estado_do_resultado(int(resultado))
	if proximo == Estado.SUCESSO:
		_salvo = _apelido_devolvido(alvo, texto)
		_campo.text = _salvo
	_mudar_estado(proximo)


# O apelido que o servidor devolveu fica no cache do servico; sem ele, o texto enviado (ja normalizado).
func _apelido_devolvido(alvo: Object, enviado: String) -> String:
	if alvo.has_method("apelido_local"):
		var local: Variant = alvo.apelido_local()
		if local is String and not (local as String).is_empty():
			return local as String
	return enviado


func _estado_do_resultado(resultado: int) -> int:
	match resultado:
		RankingApelido.ResultadoApelido.SALVO:
			return Estado.SUCESSO
		RankingApelido.ResultadoApelido.RECUSADO:
			return Estado.RECUSADO
		RankingApelido.ResultadoApelido.INVALIDO:
			return Estado.INVALIDO
		RankingApelido.ResultadoApelido.SEM_CONEXAO, RankingApelido.ResultadoApelido.DESLIGADO:
			# DESLIGADO (a Privacidade nao deixa chegar aqui): tratado como sem conexao.
			return Estado.SEM_CONEXAO
	return Estado.ERRO_SERVIDOR


func _posicionar() -> void:
	_painel.position = _rect_painel.position
	_painel.size = _rect_painel.size
	_fundo.position = Vector2.ZERO
	_fundo.size = Vector2(LARGURA, _tamanho.y)
	_titulo.visible = not _teclado_ativo
	_colocar(_titulo, _rect_titulo)
	_colocar(_dica, _rect_dica)
	_colocar(_contador, _rect_contador)
	_colocar(_mensagem, _rect_mensagem)
	for i in 4:
		var r: Rect2 = _rects[i]
		_molduras[i].position = r.position
		_molduras[i].size = r.size
		if i == Item.CAMPO:
			_colocar(_campo, r)
			continue
		_colocar(_botao_paineis[i], r)
		_botao_rotulos[i].size = r.size


func _colocar(no: Control, r: Rect2) -> void:
	no.position = r.position
	no.size = r.size


func _no_campo(pos: Vector2) -> bool:
	return item_habilitado(Item.CAMPO) and (_rects[Item.CAMPO] as Rect2).has_point(pos)


func _tratar_acao(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if key != null:
		if not key.pressed:
			return false
		if _foco == Item.CAMPO and item_habilitado(Item.CAMPO):
			return _tratar_tecla_no_campo(key)
		if key.echo:
			return false
	if event.is_action_pressed("pause"):
		if _estado == Estado.SUCESSO:
			_fechar(true, _salvo)
		else:
			_fechar(false, "")
		return true
	if event.is_action_pressed("ui_down"):
		_mover_foco(1)
		return true
	if event.is_action_pressed("ui_up"):
		_mover_foco(-1)
		return true
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_mover_horizontal()
		return true
	if event.is_action_pressed("ui_accept"):
		_acionar(_foco)
		return true
	return false


# Tecla com o campo focado: so Esc cancela; Enter salva; cima/baixo trocam o foco; P e Espaco entram no texto;
# o resto (letras, setas laterais, apagar, Home/End) segue para o `LineEdit`.
func _tratar_tecla_no_campo(key: InputEventKey) -> bool:
	if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
		if key.echo:
			return true
		_fechar(false, "")
		return true
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		if not key.echo:
			_acionar(Item.SALVAR)
		return true
	if key.is_action_pressed("ui_down"):
		if not key.echo:
			_mover_foco(1)
		return true
	if key.is_action_pressed("ui_up"):
		if not key.echo:
			_mover_foco(-1)
		return true
	if key.is_action_pressed("pause") or key.keycode == KEY_SPACE:
		_inserir_no_campo(key)
		return true
	return false


func _inserir_no_campo(key: InputEventKey) -> void:
	var letra: String = ""
	if key.unicode > 0:
		letra = String.chr(key.unicode)
	elif key.keycode == KEY_SPACE:
		letra = " "
	elif key.keycode >= KEY_A and key.keycode <= KEY_Z:
		letra = String.chr(key.keycode)
		if not key.shift_pressed:
			letra = letra.to_lower()
	if not letra.is_empty():
		# Como as demais letras (`LineEdit` nativo): a selecao e substituida, nao acrescida.
		if _campo.has_selection():
			var de: int = _campo.get_selection_from_column()
			var ate: int = _campo.get_selection_to_column()
			_campo.delete_text(de, ate)
			_campo.caret_column = de
		_campo.insert_text_at_caret(letra)
		# `insert_text_at_caret` nao emite `text_changed`: o estado e o contador se refazem aqui.
		_on_texto_mudou(_campo.text)


# Itens com foco possivel, na ordem campo, Salvar, Cancelar (ou so o `OK`); botao `disabled` sai da ordem.
func _itens_foco() -> Array[int]:
	var itens: Array[int] = []
	for i: int in [Item.CAMPO, Item.SALVAR, Item.CANCELAR, Item.OK]:
		if item_habilitado(i):
			itens.append(i)
	return itens


func _mover_foco(passo: int) -> void:
	var itens := _itens_foco()
	if itens.is_empty():
		return
	var indice := itens.find(_foco)
	var novo: int = itens[posmod(indice + passo, itens.size())] if indice != -1 else itens[0]
	_definir_foco(novo)


func _mover_horizontal() -> void:
	if _foco == Item.SALVAR and item_habilitado(Item.CANCELAR):
		_definir_foco(Item.CANCELAR)
	elif _foco == Item.CANCELAR and item_habilitado(Item.SALVAR):
		_definir_foco(Item.SALVAR)


func _definir_foco(novo: int) -> void:
	if novo != _foco:
		_foco = novo
		UiSfx.focus()
	_atualizar_visual()


func _tratar_mouse(mouse: InputEventMouseButton) -> bool:
	if mouse.device == InputEvent.DEVICE_ID_EMULATION or mouse.button_index != MOUSE_BUTTON_LEFT:
		return false
	return _tratar_ponteiro(UiHelpers.DEDO_MOUSE, mouse.pressed, mouse.position)


# Devolve true se consumiu o evento: o toque dentro do campo segue para o `LineEdit` (foco e teclado do sistema).
func _tratar_ponteiro(dedo: int, pressionado: bool, pos: Vector2) -> bool:
	if pressionado:
		if _no_campo(pos):
			return false
		var item := _item_em(pos)
		_toques[dedo] = item
		_pressionado = item if item != -1 and item_habilitado(item) else -1
		_atualizar_visual()
		return true
	if not _toques.has(dedo) and _no_campo(pos):
		return false
	var inicio: int = _toques.get(dedo, -1)
	_toques.erase(dedo)
	_pressionado = -1
	_atualizar_visual()
	if inicio != -1 and (_rects[inicio] as Rect2).has_point(pos):
		_acionar(inicio)
	return true


func _acionar(item: int) -> void:
	if item == Item.CAMPO or not item_habilitado(item):
		return
	UiSfx.click()
	match item:
		Item.CANCELAR:
			_fechar(false, "")
		Item.OK:
			_fechar(true, _salvo)
		Item.SALVAR:
			_pedir()


func _item_em(pos: Vector2) -> int:
	for i: int in [Item.SALVAR, Item.CANCELAR, Item.OK]:
		if item_visivel(i) and (_rects[i] as Rect2).has_point(pos):
			return i
	return -1


func _on_texto_mudou(_texto: String) -> void:
	if _estado == Estado.VALIDANDO or _estado == Estado.SUCESSO:
		return
	# Recusado, invalido, sem conexao e erro de servidor valem ate o texto mudar: a mensagem passa a ser a do tamanho.
	_estado = Estado.EDITANDO
	_atualizar_visual()


func _on_texto_enviado(_texto: String) -> void:
	_acionar(Item.SALVAR)


# O toque ou o clique deu foco ao campo por fora do dialogo.
func _on_campo_foco() -> void:
	if _aberto and _foco != Item.CAMPO and item_habilitado(Item.CAMPO):
		_foco = Item.CAMPO
		_atualizar_visual()


func _atualizar_visual() -> void:
	if _molduras.is_empty():
		return
	var linhas := _linhas_mensagem()
	_mensagem.text = linhas[0] + "\n" + linhas[1]
	_contador.text = RankingApelido.contador(_texto_campo())
	var campo_ativo := item_habilitado(Item.CAMPO)
	_campo.editable = campo_ativo
	_campo.focus_mode = Control.FOCUS_ALL if campo_ativo else Control.FOCUS_NONE
	_molduras[Item.CAMPO].visible = campo_ativo and _foco == Item.CAMPO
	var com_prefixo := prefixo_cabe()
	for i: int in [Item.SALVAR, Item.CANCELAR, Item.OK]:
		var visivel := item_visivel(i)
		var habilitado := item_habilitado(i)
		var estado := "normal"
		if not habilitado:
			estado = "desligado"
		elif _pressionado == i:
			estado = "apertado"
		var focado := habilitado and _foco == i
		_molduras[i].visible = focado
		_botao_paineis[i].visible = visivel
		_botao_paineis[i].add_theme_stylebox_override("panel", UiHelpers.estilo_botao(estado))
		var prefixo := PREFIXO_FOCO if focado and (com_prefixo or i == Item.OK) else ""
		_botao_rotulos[i].text = prefixo + texto_item(i)
		_botao_rotulos[i].position = UiHelpers.deslocamento_rotulo(estado)
	_sincronizar_foco_do_campo()


func _sincronizar_foco_do_campo() -> void:
	if not _aberto or not _campo.is_inside_tree():
		return
	if _foco == Item.CAMPO and item_habilitado(Item.CAMPO):
		if not _campo.has_focus() and _campo.is_visible_in_tree():
			_campo.grab_focus()
	elif _campo.has_focus():
		_campo.release_focus()


func _novo_panel(estilo: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.focus_mode = Control.FOCUS_NONE
	p.add_theme_stylebox_override("panel", estilo)
	return p


# Campo de texto: pilula do kit, fonte do jogo, ate 24 caracteres; a moldura de foco e o painel `_molduras[CAMPO]`.
func _novo_campo() -> LineEdit:
	var c := LineEdit.new()
	c.max_length = RankingApelido.MAX
	c.virtual_keyboard_enabled = true
	c.context_menu_enabled = false
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.add_theme_font_override("font", UiHelpers.FONTE)
	c.add_theme_font_size_override("font_size", TAMANHO_TEXTO)
	# Texto escuro (estilo `placa` do kit) sobre a peca `campo`, clara
	c.add_theme_color_override("font_color", UiHelpers.cor_texto_campo())
	c.add_theme_color_override("font_uneditable_color", UiHelpers.cor_texto_campo())
	c.add_theme_color_override("caret_color", UiHelpers.cor_texto_campo())
	c.add_theme_stylebox_override("normal", _estilo_campo("normal"))
	c.add_theme_stylebox_override("read_only", _estilo_campo("desligado"))
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	c.text_changed.connect(_on_texto_mudou)
	c.text_submitted.connect(_on_texto_enviado)
	c.focus_entered.connect(_on_campo_foco)
	return c


func _estilo_campo(estado: String) -> StyleBoxTexture:
	var s := UiHelpers.estilo_campo(estado)
	s.content_margin_left = MARGEM_CAMPO_H
	s.content_margin_right = MARGEM_CAMPO_H
	s.content_margin_top = MARGEM_CAMPO_V
	s.content_margin_bottom = MARGEM_CAMPO_V
	return s
