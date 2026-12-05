extends GutTest

# Clipes idle e land da Platform (folha da cor): idle em loop ao nascer, land no pouso e volta ao idle, sem empilhar e
# com o estagio de rachadura prevalecendo sobre o idle ao fim do land.
const PLATAFORMA_CENA := "res://scenes/Platform.tscn"
const JSON_GRAMA := "res://assets/plataformas/grama/grama.json"

var _cor_original: Enums.COLOR


func before_each() -> void:
	_cor_original = Global.cor_gecko
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func after_each() -> void:
	Global.cor_gecko = _cor_original
	Global.platforms = []
	Global.iniciado = false
	Global.sem_derrota = false


func _nova(cor: Enums.COLOR = Enums.COLOR.VERDE, modificadores: Array = []) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	if not modificadores.is_empty():
		p.definir_modificadores(modificadores, DifficultySnapshot.new())
	add_child_autofree(p)
	return p


# Duracoes (s) dos quadros de um clipe lidas do JSON da esteira (nao do SpriteFrames sob teste)
func _duracoes_s(clipe: String) -> Array:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_GRAMA))
	var ms: Array = json["spritekiln"]["animations"][clipe]["directions"]["s"]["durations"]
	var saida: Array = []
	for d in ms:
		saida.append(float(d) / 1000.0)
	return saida


func _soma(valores: Array) -> float:
	var total := 0.0
	for v in valores:
		total += float(v)
	return total


# C1558
func test_plataforma_recem_criada_toca_o_idle_em_loop_nas_4_cores() -> void:
	var duracoes := _duracoes_s("idle")
	for cor in Enums.COLOR.values():
		var p := _nova(cor)
		assert_eq(p.clipe_corrente(), &"idle", "cor %d nasce no idle" % cor)
		assert_eq(p.quadro_corrente(), 0, "cor %d nasce no quadro 0" % cor)
		assert_true(PlatformVisuais.frames(cor).get_animation_loop(&"idle"), "cor %d: idle em loop" % cor)
		p._avancar_clipe(float(duracoes[0]) + 0.001)
		assert_eq(p.quadro_corrente(), 1, "cor %d: o idle avanca para o quadro 1" % cor)
		p._avancar_clipe(_soma(duracoes))
		assert_eq(p.clipe_corrente(), &"idle", "cor %d: o idle segue em loop depois de uma volta" % cor)


# C1559
func test_pouso_poe_o_land_e_ao_somar_as_duracoes_do_json_volta_ao_idle() -> void:
	var duracoes := _duracoes_s("land")
	assert_eq(duracoes.size(), 5, "land do JSON tem 5 quadros")
	var p := _nova()
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "pouso poe o land")
	assert_eq(p.quadro_corrente(), 0, "land comeca no quadro 0")
	var soma := _soma(duracoes)
	p._avancar_clipe(soma - float(duracoes[4]))
	assert_eq(p.clipe_corrente(), &"land", "soma menos o ultimo quadro: ainda no land")
	assert_eq(p.quadro_corrente(), 4, "no ultimo quadro do land")
	p._avancar_clipe(float(duracoes[4]) - 0.01)
	assert_eq(p.clipe_corrente(), &"land", "faltando 10 ms: segue no land")
	p._avancar_clipe(0.02)
	assert_eq(p.clipe_corrente(), &"idle", "soma completa: volta ao idle")
	assert_eq(p.quadro_corrente(), 0, "idle recomeca no quadro 0")


# C1560
func test_pouso_em_plataforma_desmoronada_ou_oculta_por_piscar_nao_poe_o_land() -> void:
	var p := _nova()
	p.iniciar_desmoronamento(0.05)
	p._physics_process(0.06)
	assert_true(p.desmoronada, "desmoronada")
	var antes := p.clipe_corrente()
	p.notificar_pouso()
	assert_ne(p.clipe_corrente(), &"land", "desmoronada nao recebe o land")
	assert_eq(p.clipe_corrente(), antes, "o clipe corrente permanece o mesmo")
	Global.iniciado = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var blink := PlatformBlink.new()
	blink.iniciar(rng, 3.0, 1.0, 0.5)
	blink.definir_fase(3.5)
	var q := _nova(Enums.COLOR.AMARELO, [blink])
	assert_true(q.esta_pisca_oculta(), "fase 3.5: invisivel por piscar")
	q.notificar_pouso()
	assert_eq(q.clipe_corrente(), &"idle", "oculta por piscar nao recebe o land")
	assert_true(q.esta_pisca_oculta(), "segue oculta")


# C1561
func test_dois_pousos_em_sequencia_terminam_em_idle_uma_vez_sem_empilhar() -> void:
	var duracoes := _duracoes_s("land")
	var soma := _soma(duracoes)
	var p := _nova()
	p.notificar_pouso()
	p._avancar_clipe(float(duracoes[0]) + float(duracoes[1]) + 0.001)
	assert_eq(p.clipe_corrente(), &"land", "no meio do land")
	var quadro := p.quadro_corrente()
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "o 2o pouso nao troca o clipe")
	assert_eq(p.quadro_corrente(), quadro, "o 2o pouso nao reinicia nem empilha o land")
	p._avancar_clipe(soma)
	assert_eq(p.clipe_corrente(), &"idle", "um land so: termina em idle")
	p._avancar_clipe(soma)
	assert_eq(p.clipe_corrente(), &"idle", "nenhum land fantasma depois do idle")


func _afirmar_crack_no_fim_do_land(p: Platform, rotulo: String) -> void:
	var soma := _soma(_duracoes_s("land"))
	assert_eq(p.clipe_corrente(), &"land", "%s: land em curso" % rotulo)
	p._avancar_clipe(soma + 0.001)
	assert_eq(p.clipe_corrente(), &"crack", "%s: ao fim do land o estagio de crack prevalece (nao idle)" % rotulo)
	assert_eq(p.quadro_corrente(), 0, "%s: estagio 1 = quadro 0 do crack (quadro 13 da folha)" % rotulo)


# C1562
func test_pouso_e_desmoronamento_no_mesmo_frame_nas_duas_ordens_terminam_no_estagio_de_crack_1() -> void:
	var a := _nova()
	a.notificar_pouso()
	a.iniciar_desmoronamento(1.0)
	_afirmar_crack_no_fim_do_land(a, "pouso e depois desmoronamento")
	var b := _nova()
	b.iniciar_desmoronamento(1.0)
	assert_eq(b.clipe_corrente(), &"crack", "a rachadura nasce no clipe crack")
	b.notificar_pouso()
	_afirmar_crack_no_fim_do_land(b, "desmoronamento e depois pouso")
