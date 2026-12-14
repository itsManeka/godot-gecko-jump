extends GutTest

# f756 T7 (09 linha 20): fora da partida (menu/overlay de derrota zeram `iniciado`) a plataforma nao inicia nem avanca a
# troca de cor visual (change_out/neutro/change_in e `_cor_pendente`); o clipe de troca em curso congela atras do overlay.
# Land, crack, break e idle seguem a regra de antes.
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
	await get_tree().process_frame


func _nova(cor: Enums.COLOR) -> Platform:
	var p: Platform = load(PLATAFORMA_CENA).instantiate()
	p.set_color(cor)
	add_child_autofree(p)
	return p


# Soma (s) das duracoes dos quadros de um clipe, lida do JSON da esteira (nao do SpriteFrames sob teste)
func _soma_duracoes_s(clipe: String) -> float:
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(JSON_GRAMA))
	var total := 0.0
	for d in json["spritekiln"]["animations"][clipe]["directions"]["s"]["durations"]:
		total += float(d) / 1000.0
	return total


func test_troca_de_cor_em_curso_nao_avanca_quadro_fora_da_partida_e_retoma_ao_iniciar() -> void:
	Global.set_iniciado(true)
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.VERDE)
	p.trocar_cor(Enums.COLOR.VERMELHO)
	assert_eq(p.clipe_corrente(), &"change_out", "a troca abre no change_out")
	assert_eq(p.quadro_corrente(), 0, "no quadro 0 do change_out")
	Global.set_iniciado(false)
	for i in 5:
		p._physics_process(1.0)
	assert_eq(p.clipe_corrente(), &"change_out", "fora da partida o change_out nao termina")
	assert_eq(p.quadro_corrente(), 0, "fora da partida o change_out nao avanca quadro")
	Global.set_iniciado(true)
	p._physics_process(_soma_duracoes_s("change_out") + 0.001)
	assert_ne(p.clipe_corrente(), &"change_out", "com a partida iniciada a troca volta a andar")


func test_troca_pendente_aplicada_fora_da_partida_comeca_o_change_out_mas_nao_o_avanca() -> void:
	Global.cor_gecko = Enums.COLOR.AZUL
	var p := _nova(Enums.COLOR.VERDE)
	p._cor_pendente = Enums.COLOR.VERMELHO
	p._physics_process(0.1)
	assert_eq(p.color, Enums.COLOR.VERMELHO, "a cor logica pendente e aplicada (colisao nao depende da partida)")
	assert_eq(p.clipe_corrente(), &"change_out", "a troca visual comeca no change_out")
	for i in 5:
		p._physics_process(1.0)
	assert_eq(p.clipe_corrente(), &"change_out", "fora da partida o change_out aplicado nao termina")
	assert_eq(p.quadro_corrente(), 0, "fora da partida o change_out aplicado nao avanca quadro")


func test_land_fora_da_partida_segue_animando_ate_o_idle() -> void:
	var p := _nova(Enums.COLOR.VERDE)
	p.notificar_pouso()
	assert_eq(p.clipe_corrente(), &"land", "pouso poe o land")
	p._physics_process(_soma_duracoes_s("land") + 0.001)
	assert_eq(p.clipe_corrente(), &"idle", "fora da partida o land segue e volta ao idle")
