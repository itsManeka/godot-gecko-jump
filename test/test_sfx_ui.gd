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
var _focus_original = null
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
	_focus_original = UiSfx._focus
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
	UiSfx._focus = _focus_original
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


func _espiao_focus() -> Espiao:
	var espiao := Espiao.new()
	add_child_autofree(espiao)
	UiSfx._focus = espiao
	return espiao


func _acao(nome: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = nome
	e.pressed = true
	return e


func _tecla(keycode: Key, echo: bool = false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.pressed = true
	e.echo = echo
	return e


func _pausa(sair: bool = false) -> PauseOverlay:
	var overlay := PauseOverlay.new()
	add_child_autofree(overlay)
	overlay.definir_permite_sair(sair)
	overlay.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	overlay.abrir()
	return overlay


func _opcoes_tela() -> OptionsScreen:
	var tela := OptionsScreen.new()
	add_child_autofree(tela)
	tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	tela.abrir()
	return tela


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
func test_c1000_ver_tutorial_nao_toca_back() -> void:
	_spawn_stage()
	var back := _espiao_back()
	var reinicios: Array[int] = [0]
	_stage.recarregar_cena = func() -> void: reinicios[0] += 1
	_stage.started = true
	_stage._ver_tutorial()
	assert_eq(reinicios[0], 1, "C1000: controle: Ver tutorial pela pausa recarrega a Stage")
	assert_eq(back.plays, 0, "C1000: _ver_tutorial nao aciona ui_back (a tela do card reaberto saiu)")
	Global.aula_ao_nascer = false
	Global.iniciar_ao_nascer = false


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


# C1006
func test_c1006_pausa_ui_down_troca_o_foco_com_focus_uma_vez() -> void:
	var focus := _espiao_focus()
	var overlay := _pausa(true)
	assert_eq(focus.plays, 0, "C1006: abrir (foco inicial) nao toca")
	overlay.tratar_evento(_acao("ui_down"))
	assert_eq(overlay.foco_atual(), PauseOverlay.Botao.OPCOES, "C1006: ui_down de Continuar vai a Opcoes")
	assert_eq(focus.plays, 1, "C1006: ui_down que troca o foco aciona focus 1 vez")


# C1007
func test_c1007_pausa_ui_up_volta_de_continuar_para_sair_com_focus_uma_vez() -> void:
	var focus := _espiao_focus()
	var overlay := _pausa(true)
	overlay.tratar_evento(_acao("ui_up"))
	assert_eq(overlay.foco_atual(), PauseOverlay.Botao.SAIR, "C1007: ui_up de Continuar vai a Sair (volta)")
	assert_eq(focus.plays, 1, "C1007: ui_up aciona focus 1 vez")
	overlay.tratar_evento(_acao("ui_up"))
	assert_eq(overlay.foco_atual(), PauseOverlay.Botao.OPCOES, "C1007: ui_up de Sair vai a Opcoes")
	var dois := _pausa(false)
	dois.tratar_evento(_acao("ui_up"))
	assert_eq(dois.foco_atual(), PauseOverlay.Botao.OPCOES, "C1007: com 2 botoes ui_up de Continuar vai a Opcoes")


# C1008
func test_c1008_opcoes_ui_down_e_ui_up_tocam_focus_so_quando_o_foco_muda() -> void:
	var focus := _espiao_focus()
	var tela := _opcoes_tela()
	assert_eq(focus.plays, 0, "C1008: abrir nao toca")
	tela.tratar_evento(_acao("ui_down"))
	assert_eq(tela.foco_atual(), OptionsScreen.Item.SFX, "C1008: ui_down vai de Music a SFX")
	assert_eq(focus.plays, 1, "C1008: ui_down que muda _foco aciona focus 1 vez")
	tela.tratar_evento(_acao("ui_up"))
	assert_eq(tela.foco_atual(), OptionsScreen.Item.MUSIC, "C1008: ui_up volta a Music")
	assert_eq(focus.plays, 2, "C1008: ui_up que muda _foco aciona focus")
	tela.tratar_evento(_tecla(KEY_DOWN, true))
	assert_eq(tela.foco_atual(), OptionsScreen.Item.MUSIC, "C1008: tecla repetida (echo) nao move o foco")
	assert_eq(focus.plays, 2, "C1008: tecla repetida (echo) nao toca focus")


# Tela de Opcoes cujo `_proximo_foco` devolve sempre o mesmo item (so 1 visivel)
class OpcoesFocoPreso:
	extends OptionsScreen

	func _proximo_foco(atual: int, _passo: int) -> int:
		return atual


func test_c1008_opcoes_foco_que_nao_muda_nao_toca_focus() -> void:
	var focus := _espiao_focus()
	var tela := OpcoesFocoPreso.new()
	add_child_autofree(tela)
	tela.aplicar_layout(Vector2(360.0, 640.0), Rect2(0.0, 0.0, 360.0, 640.0))
	tela.abrir()
	tela._mover_foco(1)
	tela._mover_foco(-1)
	assert_eq(tela.foco_atual(), OptionsScreen.Item.MUSIC, "C1008: o foco nao saiu do lugar")
	assert_eq(focus.plays, 0, "C1008: _proximo_foco devolve o mesmo item: zero focus")


# C1009
func test_c1009_botoes_do_menu_tocam_focus_por_troca_e_nao_no_foco_programatico() -> void:
	var focus := _espiao_focus()
	var opcoes := OpcoesBotao.new()
	add_child_autofree(opcoes)
	var modo := ModoBotao.new()
	add_child_autofree(modo)
	opcoes.focar(true)
	modo.focar(true)
	modo.focar(false)
	opcoes.focar(false)
	assert_eq(focus.plays, 0, "C1009: focar() programatico nao toca")
	modo.tratar_evento(_acao("ui_up"))
	assert_true(modo.tem_foco(), "C1009: ui_up do Play leva o foco ao Modo")
	assert_eq(focus.plays, 1, "C1009: ui_up Play -> Modo aciona focus 1 vez")
	modo.tratar_evento(_acao("ui_down"))
	assert_false(modo.tem_foco(), "C1009: ui_down devolve o foco ao Play")
	assert_eq(focus.plays, 2, "C1009: ui_down Modo -> Play aciona focus 1 vez")
	opcoes.focar(true)
	opcoes.tratar_evento(_acao("ui_up"))
	assert_false(opcoes.tem_foco(), "C1009: ui_up do Opcoes tira o foco dele (volta ao Play)")
	assert_eq(focus.plays, 3, "C1009: ui_up Opcoes -> Play aciona focus 1 vez")
	opcoes.tratar_evento(_acao("ui_down"))
	assert_true(opcoes.tem_foco(), "C1009: ui_down do Play leva o foco ao Opcoes")
	assert_eq(focus.plays, 4, "C1009: ui_down Play -> Opcoes aciona focus 1 vez")
	opcoes.focar(false)
	var pausa := _pausa(false)
	var tela := _opcoes_tela()
	assert_true(pausa.esta_aberto() and tela.esta_aberta(), "fixture: abrir de pausa e Opcoes")
	assert_eq(focus.plays, 4, "C1009: PauseOverlay.abrir() e OptionsScreen.abrir() nao tocam")


# C1010
func test_c1010_modos_setas_do_teclado_tocam_focus_e_toque_e_accept_nao() -> void:
	var focus := _espiao_focus()
	var click := _espiao_click()
	var tela := ModosScreen.new()
	add_child_autofree(tela)
	assert_true(tela.abrir(GameModes.padrao()), "fixture: Modos abre com o jogo nao iniciado")
	tela.tratar_evento(_tecla(KEY_RIGHT))
	assert_eq(focus.plays, 1, "C1010: ui_right por teclado aciona focus 1 vez")
	tela.tratar_evento(_tecla(KEY_LEFT))
	assert_eq(focus.plays, 2, "C1010: ui_left por teclado aciona focus")
	var r := tela.rect_seta_dir()
	tela.tratar_evento(_toque(r.get_center(), true))
	tela.tratar_evento(_toque(r.get_center(), false))
	assert_eq(click.plays, 1, "fixture: o toque na seta aciona o click")
	assert_eq(focus.plays, 2, "C1010: toque na seta nao toca focus")
	tela.tratar_evento(_tecla(KEY_ENTER))
	assert_eq(focus.plays, 2, "C1010: ui_accept nao toca focus")


# C1011
func test_c1011_toque_e_mouse_nao_tocam_focus() -> void:
	var focus := _espiao_focus()
	_espiao_click()
	var retomou: Array = [0]
	var overlay := _pausa(true)
	overlay.retomar.connect(func() -> void: retomou[0] += 1)
	_tocar(overlay, overlay.rect_continuar())
	assert_eq(retomou[0], 1, "C1011: toque em Continuar aciona como antes")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = overlay.rect_opcoes().get_center()
	mouse.pressed = true
	overlay.tratar_evento(mouse)
	var solto := mouse.duplicate() as InputEventMouseButton
	solto.pressed = false
	overlay.tratar_evento(solto)
	var tela := _opcoes_tela()
	var tutorial: Array = [0]
	tela.ver_tutorial.connect(func() -> void: tutorial[0] += 1)
	var rt := tela.rect_ver_tutorial()
	tela.tratar_evento(_toque(rt.get_center(), true))
	tela.tratar_evento(_toque(rt.get_center(), false))
	assert_eq(tutorial[0], 1, "C1011: toque em Ver tutorial aciona como antes")
	var botao := OpcoesBotao.new()
	add_child_autofree(botao)
	var acionou: Array = [0]
	botao.acionado.connect(func() -> void: acionou[0] += 1)
	botao.tratar_evento(_toque(botao.rect_botao().get_center(), true))
	botao.tratar_evento(_toque(botao.rect_botao().get_center(), false))
	assert_eq(acionou[0], 1, "C1011: toque no botao do menu aciona como antes")
	assert_eq(focus.plays, 0, "C1011: toque e mouse nao tocam focus")


# C1012
func test_c1012_focus_respeita_cooldown_de_50_ms() -> void:
	var focus := _espiao_focus()
	var agora: Array = [1000]
	UiSfx.relogio_ms = func() -> int: return agora[0]
	UiSfx.focus()
	assert_eq(focus.plays, 1, "C1012: 1o focus toca")
	agora[0] = 1049
	UiSfx.focus()
	assert_eq(focus.plays, 1, "C1012: 2 trocas em < 50 ms tocam 1 vez")
	agora[0] = 1050
	UiSfx.focus()
	assert_eq(focus.plays, 2, "C1012: 50 ms depois toca")


# C1013
func test_c1013_pausado_ui_down_chega_ao_focus() -> void:
	var focus := _espiao_focus()
	var overlay := _pausa(true)
	get_tree().paused = true
	assert_true(get_tree().paused, "fixture: arvore pausada")
	overlay.tratar_evento(_acao("ui_down"))
	assert_eq(focus.plays, 1, "C1013: ui_down com a arvore pausada aciona focus")
	assert_eq(UiSfx.process_mode, Node.PROCESS_MODE_ALWAYS, "C1013: o helper toca pausado (ALWAYS)")


# C1014
func test_c1014_pausa_accept_aciona_o_botao_focado() -> void:
	_espiao_click()
	var overlay := _pausa(true)
	watch_signals(overlay)
	overlay.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(overlay, "retomar", 1, "C1014: accept em Continuar emite retomar")
	overlay.tratar_evento(_acao("ui_down"))
	overlay.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(overlay, "opcoes", 1, "C1014: accept em Opcoes emite opcoes")
	overlay.tratar_evento(_acao("ui_down"))
	overlay.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(overlay, "sair", 1, "C1014: accept em Sair emite sair")
	var sem_sair := _pausa(false)
	sem_sair.tratar_evento(_acao("ui_up"))
	sem_sair.tratar_evento(_acao("ui_down"))
	sem_sair.tratar_evento(_acao("ui_down"))
	assert_ne(sem_sair.foco_atual(), PauseOverlay.Botao.SAIR, "C1014: sem permite_sair o foco nunca fica em Sair")


# C1015
func test_c1015_opcoes_accept_aciona_botao_e_ignora_slider() -> void:
	_espiao_click()
	_espiao_back()
	var tela := _opcoes_tela()
	watch_signals(tela)
	tela.tratar_evento(_acao("ui_accept"))
	assert_signal_not_emitted(tela, "ver_tutorial", "C1015: accept em slider nao aciona")
	assert_signal_not_emitted(tela, "voltar", "C1015: accept em slider nao aciona voltar")
	tela.abrir(OptionsScreen.Item.VER_TUTORIAL)
	tela.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(tela, "ver_tutorial", 1, "C1015: accept em Ver tutorial emite ver_tutorial")
	tela.abrir(OptionsScreen.Item.VOLTAR)
	tela.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(tela, "voltar", 1, "C1015: accept em Voltar emite voltar")


# C1016
func test_c1016_botao_do_menu_accept_so_aciona_com_foco() -> void:
	_espiao_click()
	var botao := OpcoesBotao.new()
	add_child_autofree(botao)
	var modo := ModoBotao.new()
	add_child_autofree(modo)
	watch_signals(botao)
	watch_signals(modo)
	botao.tratar_evento(_acao("ui_accept"))
	modo.tratar_evento(_acao("ui_accept"))
	assert_signal_not_emitted(botao, "acionado", "C1016: Opcoes sem foco nao aciona")
	assert_signal_not_emitted(modo, "acionado", "C1016: Modo sem foco nao aciona")
	botao.focar(true)
	modo.focar(true)
	botao.tratar_evento(_tecla(KEY_SPACE))
	modo.tratar_evento(_tecla(KEY_SPACE))
	assert_signal_not_emitted(botao, "acionado", "C1016: Espaco (jump) com foco nao aciona Opcoes")
	assert_signal_not_emitted(modo, "acionado", "C1016: Espaco (jump) com foco nao aciona Modo")
	botao.tratar_evento(_acao("ui_accept"))
	modo.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(botao, "acionado", 1, "C1016: accept com foco aciona Opcoes")
	assert_signal_emit_count(modo, "acionado", 1, "C1016: accept com foco aciona Modo")


# C1017
func test_c1017_tutorial_reabertura_accept_emite_voltar_sem_focus() -> void:
	var focus := _espiao_focus()
	var card := TutorialCard.new()
	add_child_autofree(card)
	card.abrir(TutorialCard.Variante.TECLADO, TutorialCard.Modo.REABERTURA)
	watch_signals(card)
	card.tratar_evento(_acao("ui_accept"))
	assert_signal_emit_count(card, "voltar", 1, "C1017: accept na reabertura emite voltar")
	assert_eq(focus.plays, 0, "C1017: foco unico, sem troca: zero focus")
	assert_false(_fonte("res://scenes/TutorialCard.gd").contains("UiSfx.focus"), "C1017: TutorialCard sem chamada de focus")


# C1018
func test_c1018_wav_de_focus_na_faixa_e_chamadas_so_nos_tratadores_de_acao() -> void:
	var wav: AudioStreamWAV = load("res://sounds/ui_focus.wav") as AudioStreamWAV
	assert_not_null(wav, "C1018: ui_focus.wav importado")
	assert_between(wav.get_length(), 0.03, 0.05, "C1018: duracao de ui_focus.wav fora de 0,03-0,05 s")
	assert_true(FileAccess.file_exists("res://sounds/ui_focus.sfx.json"), "C1018: ui_focus.sfx.json par ausente")
	var player := UiSfx._focus as AudioStreamPlayer
	assert_not_null(player, "C1018: player de focus do UiSfx")
	assert_eq(player.bus, &"SFX", "C1018: player de focus no bus SFX")
	assert_not_null(player.stream, "C1018: player de focus com stream")
	var chamadas := 0
	for tela in TELAS:
		var funcao := ""
		for linha in _fonte(tela).split("\n"):
			if (linha as String).begins_with("func "):
				funcao = (linha as String).substr(5).get_slice("(", 0)
			if (linha as String).contains("UiSfx.focus()"):
				chamadas += 1
				assert_false(
					funcao in ["focar", "abrir", "_atualizar_visual"],
					"C1018: %s chama focus() dentro de %s" % [tela, funcao]
				)
	assert_gt(chamadas, 0, "C1018: ha chamadas de focus nos tratadores")
