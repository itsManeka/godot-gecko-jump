extends GutTest

# Seam `?cor=` (smoke debug, prints do gecko pousado por familia): release sempre vazio; so as 4 familias valem em
# debug; com a cor aplicada, o gecko E a 1a linha de plataformas nascem nela.

const GERADOR_SCENE := "res://scenes/RunningPlatforms.tscn"
const PLAYER_SCENE := "res://scenes/Player.tscn"
const FAMILIAS := {
	"mel": Enums.COLOR.AMARELO,
	"grama": Enums.COLOR.VERDE,
	"gelo": Enums.COLOR.AZUL,
	"cogumelo": Enums.COLOR.VERMELHO,
}

var _cor_original: Enums.COLOR


func before_each() -> void:
	_cor_original = Global.cor_gecko
	Global.platforms = []
	Global.sem_derrota = false
	Global.cor_inicial_nome = ""


func after_each() -> void:
	Global.cor_inicial_nome = ""
	Global.sem_derrota = false
	Global.cor_gecko = _cor_original
	Global.platforms = []
	Global.iniciado = false


func test_release_ignora_o_parametro() -> void:
	for nome in FAMILIAS:
		assert_eq(ModoCorInicial.decide(nome, false), "", "release: sempre vazio, mesmo com '%s'" % nome)


func test_debug_com_nome_valido_devolve_o_nome_nas_4_familias() -> void:
	for nome in FAMILIAS:
		assert_eq(ModoCorInicial.decide(nome, true), nome, "debug: '%s' devolve o nome" % nome)
		assert_eq(ModoCorInicial.cor_de(nome, -1), int(FAMILIAS[nome]), "'%s' mapeia para a cor da familia" % nome)


func test_debug_ausente_invalido_vazio_e_nao_string_devolvem_vazio() -> void:
	assert_eq(ModoCorInicial.decide(null, true), "", "ausente (null): vazio")
	assert_eq(ModoCorInicial.decide("", true), "", "string vazia: vazio")
	assert_eq(ModoCorInicial.decide("Gelo", true), "", "maiuscula: vazio")
	assert_eq(ModoCorInicial.decide(" gelo", true), "", "espaco: vazio")
	assert_eq(ModoCorInicial.decide("azul", true), "", "nome de cor (nao de familia): vazio")
	assert_eq(ModoCorInicial.decide("lava", true), "", "familia desconhecida: vazio")
	assert_eq(ModoCorInicial.decide(1, true), "", "int: vazio")
	assert_eq(ModoCorInicial.decide(&"gelo", true), "", "StringName nao e String: vazio")
	assert_eq(ModoCorInicial.decide(["gelo"], true), "", "Array: vazio")


func test_sem_o_parametro_a_cor_inicial_efetiva_e_a_padrao() -> void:
	Global.aplicar_cor_inicial(null, true)
	assert_eq(Global.cor_inicial_efetiva(), Enums.COR_INICIAL, "sem ?cor= vale Enums.COR_INICIAL")
	Global.aplicar_cor_inicial("gelo", false)
	assert_eq(Global.cor_inicial_efetiva(), Enums.COR_INICIAL, "release com ?cor=gelo: vale Enums.COR_INICIAL")


func test_cor_gelo_define_a_cor_do_gecko_e_a_da_1a_linha_de_plataformas() -> void:
	Global.aplicar_cor_inicial("gelo", true)
	Global.sem_derrota = true
	var player: Node = add_child_autofree(load(PLAYER_SCENE).instantiate())
	assert_eq(player.color, Enums.COLOR.AZUL, "gecko nasce AZUL com ?cor=gelo")
	assert_eq(Global.cor_gecko, Enums.COLOR.AZUL, "Global.cor_gecko acompanha o gecko")
	var gerador: Node2D = load(GERADOR_SCENE).instantiate()
	gerador.platform_type = Enums.PLATFORM_TYPE.STATIC
	gerador.garantir_cor_inicial = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	gerador.rng = rng
	Global.set_iniciado(true)
	add_child_autofree(gerador)
	var plataformas: Array = []
	for filho in gerador.get_children():
		if filho is Platform:
			plataformas.append(filho)
	assert_eq(plataformas.size(), 3, "a 1a linha tem 3 plataformas")
	for p in plataformas:
		assert_eq(p.color, Enums.COLOR.AZUL, "plataforma da 1a linha nasce AZUL com ?cor=gelo")


func test_cor_gelo_sem_semderrota_garante_plataforma_da_cor_do_gecko_na_1a_linha() -> void:
	Global.aplicar_cor_inicial("gelo", true)
	var gerador: Node2D = load(GERADOR_SCENE).instantiate()
	gerador.platform_type = Enums.PLATFORM_TYPE.STATIC
	gerador.garantir_cor_inicial = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	gerador.rng = rng
	Global.set_iniciado(true)
	add_child_autofree(gerador)
	var azuis := 0
	for filho in gerador.get_children():
		if filho is Platform and filho.color == Enums.COLOR.AZUL:
			azuis += 1
	assert_gte(azuis, 1, "a 1a linha garante ao menos 1 plataforma AZUL (cor do gecko)")
