extends Node
## Lab f765 (T3): instancia a Stage real do jogo e liga uma de 4 variantes de luz. Nada daqui entra no jogo.
##   baseline = sem luz            luz = PointLight2D sem correcao (referencia)
##   A        = luz + WorldEnvironment.adjustment_color_correction com a LUT da paleta (LUT nativa, filtro do motor)
##   B        = luz + shader de tela (LutB.gdshader) numa CanvasLayer abaixo da UI: LUT OKLab nearest + dither + zona morta
## Escolha: argumento de usuario `--variante=<nome>` (nativo: `godot ... res://lab/f765-luz/LabLuz.tscn -- --variante=B`)
## ou `?variante=<nome>` na URL (export web). Captura: `--captura=<arquivo.png> [--quadros=<n>]` grava o viewport
## (360x640) no quadro n (padrao 90) e sai. `--tinta=1` / `?tinta=1` desliga o shader (Q2 do G1: tinta/fade fora da LUT).
## Luz: o jogo desenha o cenario em varias CanvasLayers e `Light2D`/`CanvasModulate` so valem no canvas em que estao;
## por isso o lab acrescenta as mesmas luzes (e, so com `--ambiente=escuro`, o mesmo escuro) em cada CanvasLayer de cenario da Stage.
## v2 (decisao do dono, G-EXCECAO pos-T4): partida sem menu em toda cena, ambiente neutro, captura por ticks de fisica.

const VARIANTES := ["baseline", "luz", "A", "B"]
const SEED := 42
const QUADROS_PADRAO := 90
const QUADRO_CAMADAS := 3
const PALETA := "res://lab/f765-luz/paleta.json"
const SHADER_B := "res://lab/f765-luz/LutB.gdshader"
const STAGE := "res://scenes/Stage.tscn"
const AMBIENTE := Color(0.33, 0.38, 0.55)
const RAIO_LUZ := 110.0
const POSICAO_LUZ_FIXA := Vector2(260.0, 150.0)
const DESLOCAMENTOS_LUZ: Array[Vector2] = [Vector2.ZERO, Vector2(0.0, -70.0)]
## Camada da CanvasLayer do shader B: 1 = a do menu/HUD da Stage, e a dela e desenhada depois (a B vai antes na arvore).
const CAMADA_SHADER := 1
## T4: cenas de teste. estatica = menu parado; tinta = tinta fria do relogio cheia (partida iniciada, Desacelera);
## crossfade = troca de bioma congelada no meio (opacidade 0,5); pocao = Camaleao ativo (gecko ciclando cor).
## `--efeito=0` roda o mesmo protocolo da cena sem o efeito (base da mascara tinta/fade: diff com a captura com efeito).
const CENAS := ["estatica", "tinta", "crossfade", "pocao"]
const TICK_CENA := 10
const TICKS_APOS_EVENTO := 40
const TICKS_LIMITE_EXTRA := 900
const DURACAO_LAB_S := 999.0
const CONFIG_POWER_UPS := "res://ressources/power_ups.tres"

var variante: String = "luz"
var captura: String = ""
var quadros_ate_captura: int = QUADROS_PADRAO
var shader_ativo: bool = true
var cena: String = "estatica"
var com_efeito: bool = true
## Web: no quadro da captura a arvore para (tela parada) e o Playwright tira o print; nativo: o lab grava o PNG e sai.
var congelar: bool = false
var _tick_evento := -1
var _ticks := 0
var _pausado := false
var _pronta := false
var _quadros_pausado := 0
var _congelado := false
## `--semui=1` esconde as CanvasLayers de UI/HUD (layer >= 1, ou com botao/texto/painel) para gerar a mascara de UI por diff
## com o `baseline` no mesmo tick. v2: ambiente NEUTRO por padrao (luz so soma, sem CanvasModulate); o escuro da v1 so por
## flag explicita `--ambiente=escuro` (fora das medidas da v2).
var sem_ui: bool = false
var sem_fundo: bool = false
var ambiente_cor: Color = Color.WHITE
var _camadas_ui: Array[CanvasLayer] = []

var _stage: Node
var _textura_luz: GradientTexture2D
var _seguidor: Node2D
var _material_b: ShaderMaterial
var _quadro := 0
## Luzes presas ao gecko por canvas: {"luz": PointLight2D, "deslocamento": Vector2, "tela": bool (coordenada de tela)}
var _presas: Array[Dictionary] = []
var _fixas: Array[PointLight2D] = []


static func _args() -> Dictionary:
	var saida := {}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var partes := arg.substr(2).split("=", true, 1)
			saida[partes[0]] = partes[1]
	if OS.has_feature("web"):
		var q: Variant = JavaScriptBridge.eval("window.location.search", true)
		if q is String:
			for par in (q as String).trim_prefix("?").split("&"):
				var kv := par.split("=", true, 1)
				if kv.size() == 2:
					saida[kv[0]] = kv[1]
	return saida


func _ready() -> void:
	var args := _args()
	variante = String(args.get("variante", variante))
	captura = String(args.get("captura", ""))
	quadros_ate_captura = int(args.get("quadros", QUADROS_PADRAO))
	shader_ativo = String(args.get("tinta", "0")) != "1"
	cena = String(args.get("cena", cena))
	com_efeito = String(args.get("efeito", "1")) != "0"
	congelar = String(args.get("congelar", "0")) == "1"
	sem_ui = String(args.get("semui", "0")) == "1"
	sem_fundo = String(args.get("semfundo", "0")) == "1"
	if String(args.get("ambiente", "")) == "escuro":
		ambiente_cor = AMBIENTE
	get_tree().process_frame.connect(_apos_quadro)
	if sem_ui or sem_fundo:
		RenderingServer.frame_pre_draw.connect(_esconder_ui)
	if not VARIANTES.has(variante):
		push_error("LabLuz: variante desconhecida '%s' (validas: %s)" % [variante, VARIANTES])
		variante = "luz"
	if not CENAS.has(cena):
		push_error("LabLuz: cena desconhecida '%s' (validas: %s)" % [cena, CENAS])
		cena = "estatica"
	Global.aplicar_seed(SEED)
	if variante == "B":
		_montar_b()  # antes da Stage na arvore: com a mesma camada, a da Stage (menu/HUD) desenha por cima
	_stage = (load(STAGE) as PackedScene).instantiate()
	_stage.set("semente_partida", SEED)
	add_child(_stage)
	_seguidor = _stage.find_child("Player", true, false) as Node2D
	if variante != "baseline":
		_textura_luz = _fazer_textura()
		_acender(self, false)
	if variante == "A":
		_montar_a()
	_log("LAB-F765 variante=%s cena=%s efeito=%s semui=%s ambiente=%s shader_ativo=%s metodo=%s renderer=%s" % [variante, cena, com_efeito, sem_ui, ambiente_cor, shader_ativo, RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])


func _fazer_textura() -> GradientTexture2D:
	var textura := GradientTexture2D.new()
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color.WHITE)
	gradiente.set_color(1, Color(1, 1, 1, 0))
	textura.gradient = gradiente
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1.0, 0.5)
	textura.width = 128
	textura.height = 128
	return textura


## Escuro de ambiente + 2 luzes presas ao gecko + 1 fixa, no canvas de `pai`.
func _acender(pai: Node, em_tela: bool) -> void:
	if ambiente_cor != Color.WHITE:
		var escuro := CanvasModulate.new()
		escuro.color = ambiente_cor
		pai.add_child(escuro)
	for deslocamento in DESLOCAMENTOS_LUZ:
		var luz := _nova_luz(pai, deslocamento)
		_presas.append({"luz": luz, "deslocamento": deslocamento, "tela": em_tela})
	_fixas.append(_nova_luz(pai, POSICAO_LUZ_FIXA))


func _nova_luz(pai: Node, posicao: Vector2) -> PointLight2D:
	var luz := PointLight2D.new()
	luz.texture = _textura_luz
	luz.texture_scale = RAIO_LUZ / 64.0
	luz.energy = 1.4
	luz.color = Color(1.0, 0.95, 0.8)
	luz.position = posicao
	pai.add_child(luz)
	return luz


## CanvasLayer da Stage sem widget de UI (botao, texto, painel) = cenario: recebe o mesmo escuro e as mesmas luzes.
func _acender_camadas_de_cenario() -> void:
	var acesas := []
	for camada: Node in _stage.find_children("*", "CanvasLayer", true, false):
		if _e_cenario(camada):
			_acender(camada, true)
			acesas.append("%s(layer %d)" % [camada.name, (camada as CanvasLayer).layer])
	print("LAB-F765 camadas_de_cenario_acesas=%s" % [acesas])


## CanvasLayer sem widget de UI (botao, texto, painel) e com algo desenhado = cenario.
func _e_cenario(camada: Node) -> bool:
	if (camada as CanvasLayer).layer >= CAMADA_SHADER:
		return false  # layer >= 1 desenha depois do shader B: menu/HUD (botao de pausa, painel do power-up, pontos)
	return camada.find_children("*", "BaseButton", true, false).is_empty() \
			and camada.find_children("*", "Label", true, false).is_empty() \
			and camada.find_children("*", "Panel", true, false).is_empty() \
			and not camada.find_children("*", "CanvasItem", true, false).is_empty()


## `--semui=1` junta as CanvasLayers de UI/HUD; `--semfundo=1` junta as do fundo (layer < 0: ceu, parallax, particulas), cuja
## diferenca para o `baseline` e a regiao que tinta fria e crossfade de bioma tocam (mascara de efeito de b/c).
func _coletar_ui() -> void:
	for camada: Node in _stage.find_children("*", "CanvasLayer", true, false):
		var layer := camada as CanvasLayer
		if sem_fundo:
			if layer.layer < 0:
				_camadas_ui.append(layer)
		elif not _e_cenario(camada):
			_camadas_ui.append(layer)
	print("LAB-F765 camadas_de_ui_escondidas=%s" % [_camadas_ui.map(func(c: CanvasLayer) -> String: return "%s(layer %d)" % [c.name, c.layer])])


func _montar_a() -> void:
	var lut := LutF765.construir(LutF765.carregar_paleta(PALETA))
	var ambiente := Environment.new()
	ambiente.adjustment_enabled = true
	ambiente.adjustment_color_correction = LutF765.textura_3d(lut)
	var mundo := WorldEnvironment.new()
	mundo.environment = ambiente
	add_child(mundo)


func _montar_b() -> void:
	var lut := LutF765.construir(LutF765.carregar_paleta(PALETA))
	_material_b = ShaderMaterial.new()
	_material_b.shader = load(SHADER_B) as Shader
	_material_b.set_shader_parameter("lut", LutF765.textura_2d(lut))
	_material_b.set_shader_parameter("n", LutF765.N)
	_material_b.set_shader_parameter("deslocamento", LutF765.SHIFT)
	_material_b.set_shader_parameter("dither_amp", LutF765.DITHER_AMP)
	_material_b.set_shader_parameter("ativo", shader_ativo)
	var camada := CanvasLayer.new()
	camada.layer = CAMADA_SHADER
	var cobertura := ColorRect.new()
	cobertura.material = _material_b
	cobertura.set_anchors_preset(Control.PRESET_FULL_RECT)
	cobertura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(cobertura)
	add_child(camada)


## Q2 do G1: o jogo liga o shader so fora de tinta fria e fade de bioma.
func definir_shader_ativo(ativo: bool) -> void:
	shader_ativo = ativo
	if _material_b != null:
		_material_b.set_shader_parameter("ativo", ativo)


func _process(_delta: float) -> void:
	_quadro += 1
	if _quadro == QUADRO_CAMADAS and variante != "baseline":
		_acender_camadas_de_cenario()
	if (sem_ui or sem_fundo) and _quadro == QUADRO_CAMADAS:
		_coletar_ui()
	_seguir_luzes()


## A Stage religa o botao de pausa e os pontos a cada quadro (depois do _process do lab): esconde-los so antes de desenhar.
func _esconder_ui() -> void:
	for camada_ui in _camadas_ui:
		if is_instance_valid(camada_ui):
			camada_ui.visible = false


func _seguir_luzes() -> void:
	if is_instance_valid(_seguidor):
		for presa in _presas:
			var luz := presa["luz"] as PointLight2D
			var base := _seguidor.get_global_transform_with_canvas().origin if presa["tela"] else _seguidor.global_position
			luz.global_position = base + (presa["deslocamento"] as Vector2)


## v2: tudo que decide a cena conta em ticks de fisica (60/s, deterministico com a seed), nao em quadros de render: no web o
## numero de quadros de render ate o tick N varia com a carga, o de ticks nao.
func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks == TICK_CENA:
		_iniciar_cena()
	if cena == "tinta" and com_efeito and _ticks == TICK_CENA + 2:
		var fundo: Variant = _stage.get("fundo")
		if fundo != null:
			fundo.avancar_tinta(0.35)  # a tinta e do _process do fundo (tempo de render): o lab a leva a 1,0 de forma deterministica
	if _pausado or _ticks < quadros_ate_captura or not (captura != "" or congelar):
		return
	_pronta = _cena_pronta()
	if not _pronta and _ticks < quadros_ate_captura + TICKS_LIMITE_EXTRA:
		return
	_pausado = true
	get_tree().paused = true  # Stage e fundo param; o lab segue pelo sinal process_frame, que a pausa nao interrompe


## Depois da pausa espera 3 quadros de render (luzes na posicao final, imagem do quadro parado) e finaliza.
func _apos_quadro() -> void:
	if not _pausado or _congelado:
		return
	_seguir_luzes()
	_quadros_pausado += 1
	if _quadros_pausado < 3:
		return
	_congelado = true
	_log("LAB-F765 estado %s pronta=%s" % [_estado(), _pronta])
	if captura != "":
		_capturar(_pronta)
	else:
		_log("LAB-F765 luzes=%s" % _luzes())


## Estado que prova a cena (tinta, crossfade, efeito publicado), logado no quadro da captura.
func _estado() -> String:
	var fundo: Variant = _stage.get("fundo")
	var partes := ["cena=%s" % cena, "variante=%s" % variante, "ticks=%d" % _ticks, "quadro=%d" % _quadro, "iniciado=%s" % Global.is_iniciado(), "stage_started=%s" % _stage.get("started"),"efeito_publicado='%s'" % _stage.call("_efeito_publicado")]
	if fundo != null:
		partes.append("tinta=%.3f" % fundo.tinta_relogio())
		partes.append("crossfade=%s opacidade=%.3f bioma=%d" % [fundo.crossfade_ativo(), fundo.opacidade(), fundo.bioma])
	return " ".join(partes)


## Posicao de tela (viewport 360x640) das luzes de todos os canvases + raio: base da mascara de zona morta do O2.
func _luzes() -> String:
	var pontos: PackedStringArray = []
	var todas: Array[PointLight2D] = []
	for presa in _presas:
		todas.append(presa["luz"] as PointLight2D)
	todas.append_array(_fixas)
	for luz in todas:
		if is_instance_valid(luz):
			var p := luz.get_global_transform_with_canvas().origin
			pontos.append("%.1f,%.1f" % [p.x, p.y])
	return "%s raio=%.1f" % [";".join(pontos), RAIO_LUZ]


## v2: TODA cena roda em partida (sem menu): o lab aperta o Play pelo proprio handler da Stage, com a aula desligada e sem
## derrota pelos seams de debug de `Global` (so no lab). Depois vem o efeito da cena.
func _iniciar_cena() -> void:
	Global.tutorial_forcado_visto = true
	Global.tutorial_visto_espelho = true
	Global.sem_derrota = true
	_stage.call("_on_Play_button_down")
	var fundo: Variant = _stage.get("fundo")
	match cena:
		"tinta", "pocao":
			if com_efeito:
				var config: Variant = load(CONFIG_POWER_UPS)
				var power_up: PowerUp = PowerUpDesacelera.new(config) if cena == "tinta" else PowerUpCamaleao.new(config)
				power_up.duracao = DURACAO_LAB_S
				(_stage.get("power_up_estado") as PowerUpState).coletar(power_up)
				_tick_evento = _ticks
		"crossfade":
			if fundo != null:
				(fundo as Node).set_process(false)  # o lab conduz o fundo (tambem sem efeito, para a mascara so ter o fade)
				if com_efeito:
					fundo.trocar_bioma((int(fundo.bioma) + 1) % 2)
					fundo.avancar_crossfade(0.6)  # 0,6 s dos 1,2 s = opacidade 0,5


func _cena_pronta() -> bool:
	var fundo: Variant = _stage.get("fundo")
	if not com_efeito:
		return true
	match cena:
		"tinta":
			return fundo != null and fundo.tinta_relogio() >= 1.0 and str(_stage.call("_efeito_publicado")) == "relogio"
		"crossfade":
			return fundo != null and fundo.crossfade_ativo() and absf(fundo.opacidade() - 0.5) < 0.05
		"pocao":
			return _tick_evento > 0 and _ticks - _tick_evento >= TICKS_APOS_EVENTO and str(_stage.call("_efeito_publicado")) == "pocao"
	return true


func _log(texto: String) -> void:
	print(texto)
	if OS.has_feature("web"):
		push_warning(texto)  # o game-smoke so guarda no console.log as linhas WARNING:


func _capturar(pronta: bool) -> void:
	var imagem := get_viewport().get_texture().get_image()
	var erro := imagem.save_png(captura)
	var lateral := FileAccess.open(captura.get_basename() + ".txt", FileAccess.WRITE)
	if lateral != null:
		lateral.store_line("luzes=%s" % _luzes())
		lateral.store_line("estado=%s pronta=%s" % [_estado(), pronta])
	print("LAB-F765 captura=%s tamanho=%s erro=%d" % [captura, imagem.get_size(), erro])
	get_tree().quit(0 if (erro == OK and pronta) else 1)
