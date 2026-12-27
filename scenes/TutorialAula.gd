class_name TutorialAula
extends Control
## Pecas visuais da aula do tutorial (f754 T2), montadas por codigo: veu da zona, frase (estilo do kit), `dedo` com os
## gestos `toque`/`arrasta`/`arrasta_esq`, `aponta` sobre o alvo, `check` sobre o jogador e o botao Pular. So arte: toda
## peca ignora o mouse (`MOUSE_FILTER_IGNORE`), exceto o Pular (`STOP`), para nao roubar toque do jogo.
## Dado: o `dado` de `TutorialPassoDados.de_passo` (frase, veu, gesto, `nos`) e o ponto do alvo como `Vector2` (ou null =
## "sem alvo": o `aponta` fica invisivel). Veu, posicao e passos do gesto vem do JSON da aula (`assets/tutorial/*.json`),
## nada de constante paralela. O palco (plataformas) e da Stage (T20); a Stage liga esta cena (T3).
## Animacao por tempo acumulado (`avancar`), sem Tween: `congelar()` leva as pecas ao repouso e para o `_process`
## (rajada `still` do smoke).

## Pular apertado (o botao e o unico que recebe toque).
signal pular_pressionado

const CAMINHO_PADRAO: String = "res://assets/tutorial/primeira_partida.json"
const VIEWPORT_PADRAO: Vector2 = Vector2(360.0, 640.0)
const GESTO_ESQ: String = "arrasta_esq"
const GESTO_BASE_ESQ: String = "arrasta"
const PECA_PULAR: String = "botao_hud"
const ESTILO_PULAR: String = "rotulo"
## So quando o passo nao traz o no de texto da frase (os do JSON da esteira trazem).
const FRASE_Y_PADRAO: float = 84.0
const FRASE_ALTURA_PADRAO: float = 40.0
## f776 T5: teclas do roteiro de teclado (`tipo: botao`, `peca: tecla`): so arte, no estado do JSON (D1: `normal`).
const PECA_TECLA: String = "tecla"
const ESTILO_TECLA: String = "texto"
const ESTILO_TECLA_RESERVA: String = "rotulo"
const ANCORA_BASE: String = "base"

static var _config_padrao: Dictionary = {}

var veu: ColorRect
var frase: Label
var dedo: TextureRect
var aponta: TextureRect
var check: TextureRect
var pular: Button
## Teclas montadas do passo (f776 T5); cada uma guarda o `id` do JSON no meta `id` e o estado no meta `estado`.
var teclas: Array[Control] = []
var erro: String = ""

var _area: Rect2 = Rect2(Vector2.ZERO, VIEWPORT_PADRAO)
var _rotulo_pular: Label = null
var _gesto: Dictionary = {}
var _dedo_texturas: Array[Texture2D] = []
var _aponta_def: Dictionary = {}
var _alvo: Variant = null
var _t_dedo: float = 0.0
var _t_aponta: float = 0.0
var _congelado: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	veu = ColorRect.new()
	_ignorar(veu)
	frase = UiHelpers.novo_label("", 1, 0)
	_ignorar(frase)
	dedo = _nova_imagem()
	aponta = _nova_imagem()
	check = _nova_imagem()
	pular = Button.new()
	pular.focus_mode = Control.FOCUS_NONE
	pular.visible = false
	pular.pressed.connect(func() -> void: pular_pressionado.emit())
	pular.button_down.connect(_pular_estado.bind("apertado"))
	pular.button_up.connect(_pular_estado.bind("normal"))
	add_child(pular)
	set_process(true)


func _ignorar(peca: Control) -> void:
	peca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	peca.focus_mode = Control.FOCUS_NONE
	peca.visible = false
	add_child(peca)


func _nova_imagem() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP
	_ignorar(t)
	return t


## Monta as pecas do passo. `alvo` = `Vector2` (topo-centro do alvo) ou null ("sem alvo"). `safe` vazio = viewport
## inteiro. `config` = blocos `gestos`/`aponta`/`feito` do JSON; bloco ausente cai no de `primeira_partida.json`.
## Devolve false e preenche `erro` se faltar dado (nunca imprime).
func montar(dado: Dictionary, alvo: Variant = null, viewport: Vector2 = VIEWPORT_PADRAO, safe: Rect2 = Rect2(), config: Dictionary = {}) -> bool:
	erro = ""
	_t_dedo = 0.0
	_t_aponta = 0.0
	_gesto = {}
	_aponta_def = {}
	_alvo = null
	position = Vector2.ZERO
	size = viewport
	var tela := Rect2(Vector2.ZERO, viewport)
	_area = tela if safe.size == Vector2.ZERO else safe
	var cfg := _config_completa(config)
	var ok := _montar_veu(dado, tela)
	ok = _montar_frase(dado) and ok
	_montar_pular(dado)
	ok = _montar_teclas(dado) and ok
	ok = _montar_dedo(dado, cfg) and ok
	ok = _montar_aponta(alvo, cfg) and ok
	ok = _montar_check(cfg) and ok
	return ok


func _falha(mensagem: String) -> bool:
	if erro == "":
		erro = "TutorialAula: %s" % mensagem
	return false


func _config_completa(config: Dictionary) -> Dictionary:
	if _config_padrao.is_empty():
		var lido: Variant = JSON.parse_string(FileAccess.get_file_as_string(CAMINHO_PADRAO))
		if lido is Dictionary:
			_config_padrao = lido as Dictionary
	var saida: Dictionary = {}
	for chave: String in ["gestos", "aponta", "feito"]:
		saida[chave] = config[chave] if config.has(chave) else _config_padrao.get(chave, {})
	return saida


func _y_json(y: float) -> float:
	return y + _area.position.y


static func _dentro(r: Rect2, area: Rect2) -> Rect2:
	var x := clampf(r.position.x, area.position.x, maxf(area.position.x, area.end.x - r.size.x))
	var y := clampf(r.position.y, area.position.y, maxf(area.position.y, area.end.y - r.size.y))
	return Rect2(Vector2(x, y), r.size)


func _no_do_tipo(dado: Dictionary, tipo: String, com_texto: bool = false) -> Dictionary:
	var nos: Variant = dado.get("nos", [])
	if nos is Array:
		for no: Variant in (nos as Array):
			if no is Dictionary and (no as Dictionary).get("tipo") == tipo:
				if not com_texto or String((no as Dictionary).get("texto", "")) != "":
					return no as Dictionary
	return {}


func _montar_veu(dado: Dictionary, tela: Rect2) -> bool:
	var no: Variant = dado.get("veu")
	veu.visible = no is Dictionary
	if not (no is Dictionary):
		return true
	var vd := no as Dictionary
	for chave: String in ["cor", "opacidade", "x", "y", "w", "h"]:
		if not vd.has(chave):
			veu.visible = false
			return _falha("passo %s: veu sem %s" % [str(dado.get("id", "?")), chave])
	var cor := Color.html(String(vd["cor"]))
	cor.a = float(vd["opacidade"])
	veu.color = cor
	var r := tela.intersection(Rect2(float(vd["x"]), float(vd["y"]), float(vd["w"]), float(vd["h"])))
	veu.position = r.position
	veu.size = r.size
	return true


func _montar_frase(dado: Dictionary) -> bool:
	var texto := String(dado.get("frase", ""))
	frase.visible = texto != ""
	if texto == "":
		return true
	var kit := UiHelpers.kit()
	var no := _no_do_tipo(dado, "texto")
	var estilo := String(no.get("estilo", "nome"))
	if not kit.tem_estilo_texto(estilo):
		frase.visible = false
		return _falha("estilo de texto inexistente no kit: %s" % estilo)
	var ls := kit.label_settings(estilo)
	frase.text = texto
	frase.label_settings = ls
	frase.add_theme_font_size_override("font_size", kit.tamanho_fonte(estilo))
	frase.add_theme_color_override("font_color", ls.font_color)
	var r := Rect2(_area.position.x, _y_json(FRASE_Y_PADRAO), _area.size.x, FRASE_ALTURA_PADRAO)
	if not no.is_empty():
		r = Rect2(float(no["x"]), _y_json(float(no["y"])), float(no["w"]), float(no["h"]))
	# O Label nao fica menor que a propria linha: com a caixa do JSON mais baixa que ela o texto sairia no topo e desceria
	# (a linha 54 px na caixa de 40). Como o storyboard, a linha fica centrada na caixa do JSON (a caixa cresce para os dois lados).
	var altura := maxf(r.size.y, frase.get_minimum_size().y)
	r = Rect2(r.position.x, r.position.y - floorf((altura - r.size.y) / 2.0), r.size.x, altura)
	r = _dentro(r, _area)
	frase.position = r.position
	frase.size = r.size
	return true


# O Pular e o `botao` do HUD (`peca: botao_hud`) com texto; a tecla `ESPAÇO` tambem e `botao` com texto, mas de `peca: tecla`.
func _no_pular(dado: Dictionary) -> Dictionary:
	var nos: Variant = dado.get("nos", [])
	if nos is Array:
		for no: Variant in (nos as Array):
			if not (no is Dictionary):
				continue
			var d := no as Dictionary
			if d.get("tipo") == "botao" and String(d.get("peca", PECA_PULAR)) == PECA_PULAR and String(d.get("texto", "")) != "":
				return d
	return {}


func _y_tecla(no: Dictionary) -> float:
	if String(no.get("ancora", "topo")) == ANCORA_BASE:
		return float(no["y"]) + _area.end.y - VIEWPORT_PADRAO.y
	return _y_json(float(no["y"]))


func _liberar_teclas() -> void:
	for t: Control in teclas:
		if is_instance_valid(t):
			remove_child(t)
			t.free()
	teclas.clear()


## Monta as teclas do passo (so arte, `MOUSE_FILTER_IGNORE`): estilo do kit pelo `estado` do no, icone ou texto no centro.
func _montar_teclas(dado: Dictionary) -> bool:
	_liberar_teclas()
	var nos: Variant = dado.get("nos", [])
	if not (nos is Array):
		return true
	var ok := true
	var kit := UiHelpers.kit()
	for item: Variant in (nos as Array):
		if not (item is Dictionary):
			continue
		var no := item as Dictionary
		if no.get("tipo") != "botao" or String(no.get("peca", "")) != PECA_TECLA:
			continue
		# Tecla estatica: o JSON exportado traz so `normal`; `apertado` so aparece na demo do storyboard (o jogo nao le o input aqui)
		var estado := String(no.get("estado", "normal"))
		var corpo := Panel.new()
		_ignorar(corpo)
		corpo.visible = true
		var estilo := kit.estilo_peca(PECA_TECLA, estado)
		if estilo == null:
			ok = _falha("estado de tecla inexistente no kit: %s" % estado)
		else:
			corpo.add_theme_stylebox_override("panel", estilo)
		var r := _dentro(Rect2(float(no["x"]), _y_tecla(no), float(no["w"]), float(no["h"])), _area)
		corpo.position = r.position
		corpo.size = r.size
		corpo.set_meta(&"id", String(no.get("id", "")))
		corpo.set_meta(&"estado", estado)
		if String(no.get("texto", "")) != "":
			var fonte := ESTILO_TECLA if kit.tem_estilo_texto(ESTILO_TECLA) else ESTILO_TECLA_RESERVA
			var rotulo := UiHelpers.novo_rotulo_botao(String(no["texto"]), kit.tamanho_fonte(fonte))
			rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rotulo.size = r.size
			corpo.add_child(rotulo)
			UiHelpers.repouso_com_sobe(rotulo, PECA_TECLA)
		elif String(no.get("icone", "")) != "":
			ok = _icone_da_tecla(corpo, String(no["icone"]), r.size) and ok
		teclas.append(corpo)
	return ok


func _icone_da_tecla(corpo: Panel, icone: String, tamanho_tecla: Vector2) -> bool:
	var kit := UiHelpers.kit()
	var texturas := kit.icone_texturas(icone)
	if texturas.is_empty():
		return _falha("icone da tecla ausente no kit: %s" % icone)
	var medidas := kit.icone(icone)
	var imagem := TextureRect.new()
	imagem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	imagem.stretch_mode = TextureRect.STRETCH_KEEP
	imagem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imagem.focus_mode = Control.FOCUS_NONE
	imagem.texture = texturas[0]
	imagem.size = Vector2(float(medidas["largura"]), float(medidas["altura"]))
	imagem.position = ((tamanho_tecla - imagem.size) / 2.0).floor()
	corpo.add_child(imagem)
	return true


## Retangulo de cada tecla montada, pelo `id` do JSON.
func rects_teclas() -> Dictionary:
	var saida: Dictionary = {}
	for t: Control in teclas:
		saida[String(t.get_meta(&"id", ""))] = Rect2(t.position, t.size)
	return saida


func _montar_pular(dado: Dictionary) -> void:
	var no := _no_pular(dado)
	pular.visible = not no.is_empty()
	if no.is_empty():
		return
	var kit := UiHelpers.kit()
	var r := _dentro(Rect2(float(no["x"]), _y_json(float(no["y"])), float(no["w"]), float(no["h"])), _area)
	pular.position = r.position
	pular.size = r.size
	var estados: Dictionary = {"normal": "normal", "hover": "normal", "pressed": "apertado", "disabled": "desligado"}
	for slot: String in estados:
		var estilo := kit.estilo_peca(PECA_PULAR, String(estados[slot]))
		if estilo != null:
			pular.add_theme_stylebox_override(slot, estilo)
	pular.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if _rotulo_pular != null:
		_rotulo_pular.queue_free()
	_rotulo_pular = UiHelpers.novo_rotulo_botao(String(no["texto"]), kit.tamanho_fonte(ESTILO_PULAR))
	_rotulo_pular.size = r.size
	pular.add_child(_rotulo_pular)
	UiHelpers.repouso_com_sobe(_rotulo_pular, PECA_PULAR)


func _pular_estado(estado: String) -> void:
	if _rotulo_pular != null and is_instance_valid(_rotulo_pular):
		UiHelpers.animar_pressao(_rotulo_pular, estado, PECA_PULAR)


func _montar_dedo(dado: Dictionary, cfg: Dictionary) -> bool:
	dedo.visible = false
	var gesto := String(dado.get("gesto", "nenhum"))
	if gesto == "nenhum":
		return true
	var definicao := _definicao_gesto(gesto, cfg)
	if definicao.is_empty():
		return false
	var em: Variant = dado.get("gesto_em", [])
	if not (em is Array) or (em as Array).size() != 2:
		return _falha("gesto %s sem posicao em (x, y)" % gesto)
	var kit := UiHelpers.kit()
	var icone := String(definicao["icone"])
	_dedo_texturas = kit.icone_texturas(icone)
	if _dedo_texturas.is_empty():
		return _falha("icone do gesto ausente no kit: %s" % icone)
	var tamanho := kit.icone(icone)
	dedo.size = Vector2(float(tamanho["largura"]), float(tamanho["altura"]))
	definicao["origem"] = Vector2(float((em as Array)[0]), float((em as Array)[1]))
	var ciclo := 0.0
	for p: Variant in (definicao["passos"] as Array):
		ciclo += float((p as Dictionary)["ms"])
	definicao["ciclo"] = ciclo
	_gesto = definicao
	dedo.visible = true
	_pose_dedo()
	return true


## `passos` normalizados ({ms, quadro, move: Vector2}); `arrasta_esq` sem bloco proprio = `arrasta` com `move` invertido.
func _definicao_gesto(gesto: String, cfg: Dictionary) -> Dictionary:
	var gestos: Dictionary = cfg["gestos"]
	var chave := gesto
	var sinal := 1.0
	if gesto == GESTO_ESQ and not gestos.has(GESTO_ESQ):
		chave = GESTO_BASE_ESQ
		sinal = -1.0
	if not gestos.has(chave):
		_falha("gesto %s sem definicao em gestos do JSON" % gesto)
		return {}
	var bruto := gestos[chave] as Dictionary
	for campo: String in ["icone", "ponta", "passos"]:
		if not bruto.has(campo):
			_falha("gestos.%s sem %s" % [chave, campo])
			return {}
	var passos: Array = []
	for p: Variant in (bruto["passos"] as Array):
		var pd := p as Dictionary
		var movimento := Vector2.ZERO
		if pd.has("move"):
			var m := pd["move"] as Array
			movimento = Vector2(float(m[0]), float(m[1])) * sinal
		passos.append({"ms": float(pd["ms"]), "quadro": int(pd["quadro"]), "move": movimento})
	var ponta := bruto["ponta"] as Array
	return {"icone": String(bruto["icone"]), "ponta": Vector2(float(ponta[0]), float(ponta[1])), "passos": passos}


func _montar_aponta(alvo: Variant, cfg: Dictionary) -> bool:
	aponta.visible = false
	if not (alvo is Vector2):
		# Sem alvo agora: o `aponta` fica invisivel mas montado
		_aponta_def = {}
		if (cfg["aponta"] as Dictionary).is_empty():
			return true
	var bloco := cfg["aponta"] as Dictionary
	for campo: String in ["icone", "folga", "sobe", "ms"]:
		if not bloco.has(campo):
			aponta.visible = false
			return _falha("bloco aponta sem %s" % campo)
	var kit := UiHelpers.kit()
	var texturas := kit.icone_texturas(String(bloco["icone"]))
	if texturas.is_empty():
		aponta.visible = false
		return _falha("icone do aponta ausente no kit")
	var tamanho := kit.icone(String(bloco["icone"]))
	aponta.texture = texturas[0]
	aponta.size = Vector2(float(tamanho["largura"]), float(tamanho["altura"]))
	_aponta_def = {"folga": float(bloco["folga"]), "sobe": bloco["sobe"], "ms": float(bloco["ms"])}
	_alvo = alvo if alvo is Vector2 else null
	aponta.visible = _alvo is Vector2
	_pose_aponta()
	return true


func _montar_check(cfg: Dictionary) -> bool:
	check.visible = false
	var bloco := cfg["feito"] as Dictionary
	if not bloco.has("icone") or not bloco.has("folga"):
		return _falha("bloco feito sem icone ou folga")
	var kit := UiHelpers.kit()
	var texturas := kit.icone_texturas(String(bloco["icone"]))
	if texturas.is_empty():
		return _falha("icone do check ausente no kit")
	var tamanho := kit.icone(String(bloco["icone"]))
	check.texture = texturas[0]
	check.size = Vector2(float(tamanho["largura"]), float(tamanho["altura"]))
	check.set_meta(&"folga", float(bloco["folga"]))
	return true


## `check` centrado sobre `ponto` (topo-centro do jogador), a `folga` do JSON acima dele. O `aponta` e o `dedo` somem junto (o
## passo ja foi cumprido e a seta ou a mao cairiam sobre o gecko); o proximo `montar` os traz de volta.
func mostrar_check(ponto: Vector2) -> void:
	var folga: float = check.get_meta(&"folga", 0.0)
	var r := _dentro(Rect2(Vector2(ponto.x - check.size.x / 2.0, ponto.y - check.size.y - folga).round(), check.size), Rect2(Vector2.ZERO, size))
	check.position = r.position
	check.visible = true
	aponta.visible = false
	dedo.visible = false


func esconder_check() -> void:
	check.visible = false


## Retangulo do Pular em coordenadas do viewport (zona morta do toque); vazio se o passo nao tem Pular.
func rect_pular() -> Rect2:
	return Rect2(pular.position, pular.size) if pular.visible else Rect2()


## Retangulo de cada peca visivel, por nome.
func rects() -> Dictionary:
	var saida: Dictionary = {}
	for par: Array in [["veu", veu], ["frase", frase], ["dedo", dedo], ["aponta", aponta], ["check", check], ["pular", pular]]:
		var peca := par[1] as Control
		if peca.visible:
			saida[par[0]] = Rect2(peca.position, peca.size)
	return saida


## Leva as pecas animadas ao repouso (t = 0) e liga/desliga o avanco do `_process`.
func congelar(valor: bool = true) -> void:
	_congelado = valor
	if valor:
		_t_dedo = 0.0
		_t_aponta = 0.0
		_pose_dedo()
		_pose_aponta()


func _process(delta: float) -> void:
	if not _congelado:
		avancar(delta * 1000.0)


## Avanca a animacao do `dedo` e do `aponta` em `delta_ms` (laco no fim do ciclo).
func avancar(delta_ms: float) -> void:
	if not _gesto.is_empty():
		var ciclo: float = _gesto["ciclo"]
		_t_dedo = fposmod(_t_dedo + delta_ms, ciclo) if ciclo > 0.0 else 0.0
		_pose_dedo()
	if not _aponta_def.is_empty():
		var sobe := _aponta_def["sobe"] as Array
		var total: float = float(_aponta_def["ms"]) * sobe.size()
		_t_aponta = fposmod(_t_aponta + delta_ms, total) if total > 0.0 else 0.0
		_pose_aponta()


func _pose_dedo() -> void:
	if _gesto.is_empty():
		return
	var restante := _t_dedo
	var deslocamento := Vector2.ZERO
	var quadro := 0
	for p: Variant in (_gesto["passos"] as Array):
		var pd := p as Dictionary
		var ms: float = pd["ms"]
		var mover: Vector2 = pd["move"]
		quadro = int(pd["quadro"])
		if restante < ms:
			deslocamento += mover * (restante / ms)
			break
		restante -= ms
		deslocamento += mover
	var origem: Vector2 = _gesto["origem"]
	var ponta: Vector2 = _gesto["ponta"]
	dedo.position = (origem - ponta + deslocamento).round()
	dedo.texture = _dedo_texturas[mini(quadro, _dedo_texturas.size() - 1)]


func _pose_aponta() -> void:
	if _aponta_def.is_empty() or not (_alvo is Vector2):
		return
	var sobe := _aponta_def["sobe"] as Array
	var passo := int(_t_aponta / float(_aponta_def["ms"])) % sobe.size()
	var alvo := _alvo as Vector2
	var y := alvo.y - aponta.size.y - float(_aponta_def["folga"]) - float(sobe[passo])
	var r := _dentro(Rect2(Vector2(alvo.x - aponta.size.x / 2.0, y).round(), aponta.size), Rect2(Vector2.ZERO, size))
	aponta.position = r.position
