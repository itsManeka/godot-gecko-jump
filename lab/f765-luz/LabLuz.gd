extends Node
## Lab f765 (T3): instancia a Stage real do jogo e liga uma de 4 variantes de luz. Nada daqui entra no jogo.
##   baseline = sem luz            luz = PointLight2D sem correcao (referencia)
##   A        = luz + WorldEnvironment.adjustment_color_correction com a LUT da paleta (LUT nativa, filtro do motor)
##   B        = luz + shader de tela (LutB.gdshader) numa CanvasLayer abaixo da UI: LUT OKLab nearest + dither + zona morta
## Escolha: argumento de usuario `--variante=<nome>` (nativo: `godot ... res://lab/f765-luz/LabLuz.tscn -- --variante=B`)
## ou `?variante=<nome>` na URL (export web). Captura: `--captura=<arquivo.png> [--quadros=<n>]` grava o viewport
## (360x640) no quadro n (padrao 90) e sai. `--tinta=1` / `?tinta=1` desliga o shader (Q2 do G1: tinta/fade fora da LUT).
## Luz: o jogo desenha o cenario em varias CanvasLayers e `Light2D`/`CanvasModulate` so valem no canvas em que estao;
## por isso o lab acrescenta o mesmo escuro + as mesmas luzes em cada CanvasLayer da Stage sem widget de UI.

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

var variante: String = "luz"
var captura: String = ""
var quadros_ate_captura: int = QUADROS_PADRAO
var shader_ativo: bool = true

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
	if not VARIANTES.has(variante):
		push_error("LabLuz: variante desconhecida '%s' (validas: %s)" % [variante, VARIANTES])
		variante = "luz"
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
	print("LAB-F765 variante=%s shader_ativo=%s renderer=%s" % [variante, shader_ativo, RenderingServer.get_video_adapter_name()])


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
	var escuro := CanvasModulate.new()
	escuro.color = AMBIENTE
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
		if camada.find_children("*", "BaseButton", true, false).is_empty() \
				and camada.find_children("*", "Label", true, false).is_empty() \
				and camada.find_children("*", "Panel", true, false).is_empty() \
				and not camada.find_children("*", "CanvasItem", true, false).is_empty():
			_acender(camada, true)
			acesas.append("%s(layer %d)" % [camada.name, (camada as CanvasLayer).layer])
	print("LAB-F765 camadas_de_cenario_acesas=%s" % [acesas])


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
	if is_instance_valid(_seguidor):
		for presa in _presas:
			var luz := presa["luz"] as PointLight2D
			var base := _seguidor.get_global_transform_with_canvas().origin if presa["tela"] else _seguidor.global_position
			luz.global_position = base + (presa["deslocamento"] as Vector2)
	if captura != "" and _quadro >= quadros_ate_captura:
		_capturar()


func _capturar() -> void:
	var imagem := get_viewport().get_texture().get_image()
	var erro := imagem.save_png(captura)
	print("LAB-F765 captura=%s tamanho=%s erro=%d" % [captura, imagem.get_size(), erro])
	get_tree().quit(0 if erro == OK else 1)
