extends GutTest

# Integracao da Stage com o MusicManager (autoload): a Stage so chama a API; o clipe segue o bioma do Fundo e a pausa
# atenua o player. Stage real em SubViewport 360x640 com a fisica desligada (os testes dirigem os eventos a mao); o
# sorteio do Zen usa um RandomNumberGenerator injetado cuja seed e achada pela propria engine.
const STAGE := "res://scenes/Stage.tscn"
const STAGE_GD := "res://scenes/Stage.gd"
const LARGURA := 360
const EPS_DB := 0.5

var _sv: SubViewport
var _stage: Node
var _p: Node


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.iniciado = false
	Global.progresso_inicial = 0.0
	_restaurar_musica()


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(_p):
		_p.end = true
	Global.set_modo_jogo(GameModes.ID_CLASSICO)
	Global.platforms = []
	Global.iniciado = false
	Global.progresso_inicial = 0.0
	_restaurar_musica()


func _restaurar_musica() -> void:
	MusicManager.definir_estagio(0)
	MusicManager.definir_pausado(false)


func _spawn_stage(regra: GameModeRule, rng: RandomNumberGenerator = null) -> void:
	_sv = SubViewport.new()
	_sv.size = Vector2i(LARGURA, 640)
	add_child_autofree(_sv)
	_stage = load(STAGE).instantiate()
	_stage.regra = regra
	_stage.fundo_rng = rng
	_sv.add_child(_stage)
	_p = _stage.get_node("Node2D/Player")
	(_stage.get_node("ScrollLevel") as ScrollLevel).set_physics_process(false)
	_p.set_physics_process(false)
	_stage.set_physics_process(false)
	await wait_process_frames(1)


# Indice do 1o estagio da curva da Stage que mostra o bioma
func _indice_do_bioma(bioma: int) -> int:
	var curva: DifficultyCurve = _stage.curva_dificuldade
	for i in range(curva.estagios.size()):
		if curva.bioma_do_estagio(i) == bioma:
			return i
	return -1


func _descartar_stage() -> void:
	_p.end = true
	_sv.queue_free()
	await wait_process_frames(1)
	Global.iniciado = false


# RandomNumberGenerator com seed tal que a proxima chamada randi_range(0, 3) devolve `valor`
func _rng_para(valor: int) -> RandomNumberGenerator:
	for semente in range(1, 200000):
		var sonda := RandomNumberGenerator.new()
		sonda.seed = semente
		if sonda.randi_range(0, FundoBiomas.QUANTIDADE - 1) == valor:
			var rng := RandomNumberGenerator.new()
			rng.seed = semente
			return rng
	return null


func test_stage_nova_no_menu_vai_para_e0_e_destrava_a_atenuacao() -> void:
	MusicManager.definir_estagio(2)
	MusicManager.definir_pausado(true)
	assert_eq(MusicManager.estagio_atual(), 2, "C1044: pre-condicao, a musica esta em e2")
	assert_true(MusicManager.esta_atenuado(), "C1044: pre-condicao, a musica esta atenuada")
	await _spawn_stage(ClassicoRule.new())
	assert_eq(MusicManager.estagio_atual(), 0, "C1044: a Stage nova no menu leva a musica a e0")
	assert_false(MusicManager.esta_atenuado(), "C1044: a Stage nova destrava a atenuacao da pausa")


func test_estagio_mudou_leva_a_musica_ao_bioma_do_fundo_com_clamp_e_no_zen_sem_troca() -> void:
	await _spawn_stage(ClassicoRule.new())
	_stage._on_estagio_mudou(_indice_do_bioma(2))
	assert_eq(MusicManager.estagio_atual(), 2, "C1045: estagio do bioma 2 leva a musica a e2")
	assert_eq(MusicManager.estagio_atual(), _stage.fundo.bioma, "C1045: a musica acompanha o bioma do fundo")
	# Indice alem da curva nao declara bioma: vale o proprio indice e o fundo o limita a e3
	_stage._on_estagio_mudou(_stage.curva_dificuldade.estagios.size() + 1)
	assert_eq(MusicManager.estagio_atual(), 3, "C1045: estagio alem do ultimo fica em e3 (clamp pos-e3)")
	assert_eq(MusicManager.estagio_atual(), _stage.fundo.bioma, "C1045: o clamp e o do bioma do fundo")
	await _descartar_stage()
	_restaurar_musica()
	var rng := _rng_para(1)
	assert_not_null(rng, "C1045: pre-condicao, seed que sorteia o bioma 1")
	await _spawn_stage(ZenRule.new(), rng)
	assert_eq(_stage.fundo.bioma, 1, "C1045: pre-condicao, o Zen sorteou o bioma 1")
	_stage._on_estagio_mudou(_indice_do_bioma(2))
	assert_eq(MusicManager.estagio_atual(), _stage.fundo.bioma, "C1045: no Zen a musica segue o bioma sorteado, nao o estagio")
	assert_eq(MusicManager.estagio_atual(), 1, "C1045: no Zen o estagio 2 nao leva a musica a e2")


func test_derrota_nao_troca_a_faixa_no_estagio_mudou() -> void:
	Global.progresso_inicial = 0.7
	await _spawn_stage(ClassicoRule.new())
	assert_eq(_stage.fundo.bioma, 2, "C1046: pre-condicao, o fundo nasce no bioma 2")
	assert_eq(MusicManager.estagio_atual(), 0, "C1046: pre-condicao, a musica segue em e0 no menu")
	var trocas_antes: int = MusicManager.trocas()
	_stage._publicar_estado(GameState.STATE_LOST, false)
	_stage._on_estagio_mudou(_indice_do_bioma(3))
	assert_eq(MusicManager.estagio_atual(), 0, "C1046: depois da derrota a faixa permanece a anterior")
	assert_eq(MusicManager.trocas(), trocas_antes, "C1046: depois da derrota nenhuma troca de clipe")


func test_play_leva_a_musica_ao_estagio_vigente_e_no_zen_ao_bioma_sorteado_sem_trocar_na_partida() -> void:
	Global.progresso_inicial = 0.7
	await _spawn_stage(ClassicoRule.new())
	assert_eq(MusicManager.estagio_atual(), 0, "C1047: pre-condicao, no menu a musica e e0")
	_stage._on_Play_button_down()
	assert_eq(MusicManager.estagio_atual(), 2, "C1047: ao Play com progresso de estagio 2 a faixa passa a e2")
	await _descartar_stage()
	_restaurar_musica()
	Global.progresso_inicial = 0.0
	var rng := _rng_para(3)
	assert_not_null(rng, "C1047: pre-condicao, seed que sorteia o bioma 3")
	await _spawn_stage(ZenRule.new(), rng)
	assert_eq(MusicManager.estagio_atual(), 0, "C1047: pre-condicao, no menu do Zen a musica e e0")
	_stage._on_Play_button_down()
	assert_eq(_stage.fundo.bioma, 3, "C1047: pre-condicao, o Zen sorteou o bioma 3")
	assert_eq(MusicManager.estagio_atual(), 3, "C1047: ao Play no Zen a faixa vai para o bioma sorteado")
	var trocas_no_play: int = MusicManager.trocas()
	_stage._on_estagio_mudou(_indice_do_bioma(1))
	_stage._on_estagio_mudou(_indice_do_bioma(2))
	assert_eq(MusicManager.estagio_atual(), 3, "C1047: no Zen a faixa nao troca durante a partida")
	assert_eq(MusicManager.trocas(), trocas_no_play, "C1047: no Zen nenhuma troca de clipe depois do Play")


func test_pausa_atenua_retomar_e_sair_destravam_e_a_stage_nova_volta_a_0_db() -> void:
	await _spawn_stage(ZenRule.new(), _rng_para(0))
	_stage._on_Play_button_down()
	var recargas: Array = []
	_stage.recarregar_cena = func() -> void: recargas.append(1)
	assert_false(MusicManager.esta_atenuado(), "C1048: pre-condicao, partida rodando sem atenuacao")
	_stage._pausar()
	assert_true(MusicManager.esta_atenuado(), "C1048: pausar atenua a musica")
	_stage._retomar()
	assert_false(MusicManager.esta_atenuado(), "C1048: retomar tira a atenuacao")
	_stage._pausar()
	assert_true(MusicManager.esta_atenuado(), "C1048: pausar de novo atenua a musica")
	_stage._sair_da_pausa()
	assert_eq(recargas.size(), 1, "C1048: Sair pede 1 recarga da Stage")
	assert_false(get_tree().paused, "C1048: Sair despausa a arvore")
	assert_false(MusicManager.esta_atenuado(), "C1048: Sair deixa a musica sem atenuacao")
	await _spawn_stage(ClassicoRule.new())
	var player: AudioStreamPlayer = MusicManager.player_musica()
	await wait_until(func() -> bool: return absf(player.volume_db) < EPS_DB, 5.0)
	assert_almost_eq(player.volume_db, 0.0, EPS_DB, "C1048: depois da Stage nova o nivel volta a 0 dB")


func test_stage_nao_guarda_player_nem_backend_da_musica() -> void:
	var texto: String = FileAccess.get_file_as_string(STAGE_GD)
	assert_ne(texto, "", "C1049: pre-condicao, Stage.gd lido")
	assert_true(texto.contains("MusicManager."), "C1049: a Stage fala com a musica so pela API do autoload")
	assert_false(texto.contains("AudioStreamPlayer"), "C1049: Stage.gd nao tem player de musica")
	assert_false(texto.contains("AudioStreamInteractive"), "C1049: Stage.gd nao conhece o backend")
	assert_false(texto.contains("player_musica"), "C1049: Stage.gd nao pega o player do autoload")
	assert_false(texto.contains("stream_interativo"), "C1049: Stage.gd nao pega o stream do autoload")
