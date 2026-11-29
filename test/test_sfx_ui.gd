extends GutTest

# f562 T7: cues ui_click e ui_back (helper UiSfx + gatilhos nas funcoes de acao das telas).
const STAGE := "res://scenes/Stage.tscn"
const WAV_CLICK := "res://sounds/ui_click.wav"
const WAV_BACK := "res://sounds/ui_back.wav"
const TELAS := [
	"res://scenes/PauseOverlay.gd",
	"res://scenes/OptionsScreen.gd",
	"res://scenes/ModosScreen.gd",
	"res://scenes/TutorialCard.gd",
	"res://scenes/PauseBotao.gd",
	"res://scenes/OpcoesBotao.gd",
	"res://scenes/ModoBotao.gd",
]

var _stage: Node
var _p: Node
var _click_original = null
var _back_original = null
var _keeper_original: ScoreKeeper
var _tempo: Array = [0]


# Substituto de um AudioStreamPlayer: conta os play()
class Espiao:
	extends Node
	var plays: int = 0

	func play(_from_position: float = 0.0) -> void:
		plays += 1


# Regra que nega o inicio da partida (o estado "Ja jogado hoje" do Desafio diario usa o mesmo predicado)
class RegraBloqueada:
	extends GameModeRule

	func pode_iniciar(_ctx: Dictionary) -> bool:
		return false


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	_keeper_original = Global.pontuacao
	Global.pontuacao = ScoreKeeper.new()
	_click_original = UiSfx._click
	_back_original = UiSfx._back
	# Relogio que avanca 1 s por consulta: nenhum click do teste cai no cooldown de 70 ms do anterior
	_tempo = [0]
	UiSfx.relogio_ms = func() -> int:
		_tempo[0] += 1000
		return _tempo[0]
	UiSfx.resetar()


func after_each() -> void:
	get_tree().paused = false
	UiSfx._click = _click_original
	UiSfx._back = _back_original
	UiSfx.relogio_ms = Callable()
	UiSfx.resetar()
	if is_instance_valid(_p):
		_p.end = true
	Global.platforms = []
	Global.iniciado = false
	Global.pontuacao = _keeper_original


func _espiao_click() -> Espiao:
	var espiao := Espiao.new()
	add_child_autofree(espiao)
	UiSfx._click = espiao
	return espiao


func _espiao_back() -> Espiao:
	var espiao := Espiao.new()
	add_child_autofree(espiao)
	UiSfx._back = espiao
	return espiao


func _spawn_stage(regra: GameModeRule = null) -> void:
	_stage = load(STAGE).instantiate()
	if regra != null:
		_stage.regra = regra
	var scroll: Node = _stage.get_node("ScrollLevel")
	_stage.remove_child(scroll)
	scroll.free()
	add_child_autofree(_stage)
	_p = _stage.get_node("Node2D/Player")
	_p.set_physics_process(false)
	_p.jumping = false
	Global.platforms = []


func _toque(pos: Vector2, pressed: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	e.index = 0
	return e


func _tocar(overlay: PauseOverlay, r: Rect2) -> void:
	overlay.tratar_evento(_toque(r.get_center(), true))
	overlay.tratar_evento(_toque(r.get_center(), false))


func _fonte(caminho: String) -> String:
	return FileAccess.get_file_as_string(caminho)


# C993
func test_c993_helper_e_always_e_carrega_como_autoload() -> void:
	assert_true(ProjectSettings.has_setting("autoload/UiSfx"), "C993: UiSfx registrado como autoload no project.godot")
	var no: Node = get_tree().root.get_node_or_null("UiSfx")
	assert_not_null(no, "C993: UiSfx na raiz da arvore")
	assert_eq(no.process_mode, Node.PROCESS_MODE_ALWAYS, "C993: UiSfx com process_mode ALWAYS")
	var script := load("res://scripts/UiSfx.gd") as GDScript
	assert_not_null(script, "C993: UiSfx.gd carrega")
	assert_true(script.can_instantiate(), "C993: UiSfx.gd compila (o .verify-compile.gd varre scripts/)")


# C994
func test_c994_pausado_continuar_e_opcoes_chegam_ao_helper() -> void:
	var click := _espiao_click()
	var overlay := PauseOverlay.new()
	add_child_autofree(overlay)
	overlay.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	overlay.abrir()
	get_tree().paused = true
	assert_true(get_tree().paused, "fixture: arvore pausada")
	_tocar(overlay, overlay.rect_continuar())
	assert_eq(click.plays, 1, "C994: Continuar com a arvore pausada aciona o helper 1 vez")
	_tocar(overlay, overlay.rect_opcoes())
	assert_eq(click.plays, 2, "C994: Opcoes com a arvore pausada aciona o helper")


# C994: Sair oculto (regra do modo nao permite) nao aciona nem toca
func test_c994_sair_oculto_nao_toca() -> void:
	var click := _espiao_click()
	var overlay := PauseOverlay.new()
	add_child_autofree(overlay)
	overlay.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	overlay.abrir()
	overlay._acionar(PauseOverlay.Botao.SAIR)
	assert_eq(click.plays, 0, "C994: Sair oculto nao toca")


# C995
func test_c995_botao_desabilitado_nao_aciona_o_helper() -> void:
	_spawn_stage(RegraBloqueada.new())
	var click := _espiao_click()
	_stage.playbutton.disabled = true
	_stage.playbutton.button_down.emit()
	assert_eq(click.plays, 0, "C995: Play bloqueado (Ja jogado hoje) nao toca")
	assert_false(_stage.started, "fixture: a partida nao comecou")


# C996
func test_c996_click_respeita_cooldown_de_70_ms() -> void:
	var click := _espiao_click()
	var agora: Array = [1000]
	UiSfx.relogio_ms = func() -> int: return agora[0]
	UiSfx.click()
	assert_eq(click.plays, 1, "C996: 1o click toca")
	agora[0] = 1040
	UiSfx.click()
	assert_eq(click.plays, 1, "C996: 2o click 40 ms depois cai no cooldown")
	agora[0] = 1100
	UiSfx.click()
	assert_eq(click.plays, 2, "C996: click 100 ms depois do ultimo que tocou toca")
	agora[0] = 1169
	UiSfx.click()
	assert_eq(click.plays, 2, "C996: 69 ms depois ainda e cooldown")
	agora[0] = 1170
	UiSfx.click()
	assert_eq(click.plays, 3, "C996: 70 ms depois toca")


# C997
func test_c997_play_aciona_click_via_button_down() -> void:
	_spawn_stage()
	var click := _espiao_click()
	_stage.playbutton.button_down.emit()
	assert_eq(click.plays, 1, "C997: button_down do Play aciona ui_click 1 vez")
	assert_true(_stage.started, "fixture: a partida comecou")
	_stage.playbutton.button_down.emit()
	assert_eq(click.plays, 1, "C997: button_down com a partida em curso nao toca de novo")


# C998
func test_c998_voltar_opcoes_toca_back_uma_vez() -> void:
	_spawn_stage()
	var back := _espiao_back()
	var click := _espiao_click()
	_stage._voltar_opcoes()
	assert_eq(back.plays, 1, "C998: _voltar_opcoes aciona ui_back 1 vez")
	assert_eq(click.plays, 0, "C998: Voltar nao toca ui_click")


# C999
func test_c999_fechar_modos_toca_back_uma_vez() -> void:
	_spawn_stage()
	var back := _espiao_back()
	_stage._fechar_modos(GameModes.de_id(Global.get_modo_jogo()))
	assert_eq(back.plays, 1, "C999: _fechar_modos aciona ui_back 1 vez")


# C1000
func test_c1000_fechar_tutorial_revisao_toca_back_uma_vez() -> void:
	_spawn_stage()
	var back := _espiao_back()
	_stage._fechar_tutorial_revisao()
	assert_eq(back.plays, 1, "C1000: _fechar_tutorial_revisao aciona ui_back 1 vez")


# C1001
func test_c1001_wavs_na_faixa_com_sfx_json_par_e_gatilhos_sem_node_path() -> void:
	for caminho in [WAV_CLICK, WAV_BACK]:
		var wav: AudioStreamWAV = load(caminho) as AudioStreamWAV
		assert_not_null(wav, "%s importado como AudioStreamWAV" % caminho)
		assert_between(wav.get_length(), 0.06, 0.09, "C1001: duracao de %s fora de 0,06-0,09 s" % caminho)
		var par: String = (caminho as String).replace(".wav", ".sfx.json")
		assert_true(FileAccess.file_exists(par), "C1001: %s sem o .sfx.json par" % caminho)
	for tela in TELAS:
		var fonte: String = _fonte(tela)
		assert_true(fonte.contains("UiSfx."), "C1001: %s sem gatilho do helper" % tela)
		assert_false(fonte.contains("get_node("), "C1001: %s com node-path (get_node)" % tela)
		assert_false(fonte.contains("Textura"), "C1001: %s referencia textura/cena renomeavel" % tela)
