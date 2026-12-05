extends GutTest

# f561 T7: ilustracoes 128x128 dos modos (assets/modos/<id>.png), carregadas por id estavel e exibidas na ModosScreen.

const IDS: Array[String] = ["classico", "puro", "tempo", "zen", "diario"]

# sha256 das ilustracoes FINAIS, origem: esteira-sprites/jogos/gecko-jump/export/ilustracoes/<id>.png (sha256sum, 2026-12-05).
# O repo nao le a esteira: a constante e a copia do hash do export (P6 do 01-requirements da f751).
const HASH_EXPORT: Dictionary = {
	"classico": "f4398b874b3d56c57b8574d482612739f19234c62566d276f5b1610c7caa6bb8",
	"puro": "da696422cb9542cfb68ce0d98613a711dfefc3b06bb4fc66826f8e5a3f3fd081",
	"tempo": "18e8e7f5d1cce06248004b64c61e43adc884858c1966c18b533e72903ce806e4",
	"zen": "b624c438029f22bc00a8b4e0db74e13b2580776c0b1c7bd173076873bfbfe77c",
	"diario": "9305a76a042307cc28a4c283b915f3d9858ab5ecb715e7febb11daea7bcc75f3",
}
# origem: esteira-sprites/jogos/gecko-jump/export/ilustracoes/logo.png (sha256sum, 2026-12-05)
const HASH_LOGO_EXPORT: String = "5075fd72348fe778e04a805070a3cf28fb0064bcfa27b5fb21ea45d7a19635e3"

var _tela: ModosScreen


func before_each() -> void:
	_tela = ModosScreen.new()
	add_child_autofree(_tela)


func after_each() -> void:
	Global.set_iniciado(false)


func _textura_do_modo(indice: int) -> Texture2D:
	return GameModes.imagem(GameModes.lista(false)[indice])


func _assert_textura(indice: int, id: String) -> void:
	var tex := _textura_do_modo(indice)
	assert_not_null(tex, "textura de %s carregada" % id)
	if tex == null:
		return
	assert_eq(tex.get_size(), Vector2(128.0, 128.0), "%s 128x128" % id)
	assert_eq(tex.resource_path, "res://assets/modos/%s.png" % id, "%s vem de assets/modos/%s.png" % [id, id])


func test_classico_carrega_128x128_de_assets_modos() -> void:
	assert_eq(String(GameModes.lista(false)[0].id), "classico", "primeiro da lista e o Classico")
	_assert_textura(0, "classico")


func test_puro_carrega_128x128_de_assets_modos() -> void:
	_assert_textura(1, "puro")


func test_tempo_carrega_128x128_de_assets_modos() -> void:
	_assert_textura(2, "tempo")


func test_zen_carrega_128x128_de_assets_modos() -> void:
	_assert_textura(3, "zen")


func test_diario_carrega_128x128_de_assets_modos() -> void:
	_assert_textura(4, "diario")


func test_c1178_cinco_imagens_distintas_por_pixels_par_a_par() -> void:
	var dados: Array[PackedByteArray] = []
	for i in IDS.size():
		var tex := _textura_do_modo(i)
		assert_not_null(tex, "C1178: textura %s existe" % IDS[i])
		if tex == null:
			return
		dados.append(tex.get_image().get_data())
	var iguais := 0
	for a in IDS.size():
		for b in range(a + 1, IDS.size()):
			if dados[a] == dados[b]:
				iguais += 1
	assert_eq(iguais, 0, "C1178: pares de imagens com pixels identicos (de 10)")


func test_c1179_trocar_de_modo_troca_a_textura_exibida() -> void:
	var lista: Array[GameMode] = GameModes.lista(false)
	assert_true(_tela.abrir(lista[0], lista), "abre com o jogo nao iniciado")
	var tex_a := _tela.imagem_modo().texture
	assert_not_null(tex_a, "C1179: modo A exibe textura")
	assert_eq(tex_a.resource_path, "res://assets/modos/classico.png", "C1179: modo A = classico")
	var ev := InputEventKey.new()
	ev.keycode = KEY_RIGHT
	ev.physical_keycode = KEY_RIGHT
	ev.pressed = true
	ev.echo = false
	_tela.tratar_evento(ev)
	var tex_b := _tela.imagem_modo().texture
	assert_not_null(tex_b, "C1179: modo B exibe textura")
	assert_eq(_tela.modo_exibido().id, &"puro", "C1179: proximo = puro")
	assert_eq(tex_b.resource_path, "res://assets/modos/puro.png", "C1179: modo B = puro")
	assert_ne(tex_a.get_image().get_data(), tex_b.get_image().get_data(), "C1179: textura mudou ao navegar")


func test_c1179_lista_com_teste_navega_ate_o_fim_sem_erro() -> void:
	var lista: Array[GameMode] = GameModes.lista(true)
	assert_eq(lista.size(), 6, "lista de debug tem 6 modos")
	assert_true(_tela.abrir(lista[0], lista), "abre com a lista de debug")
	var ev := InputEventKey.new()
	ev.keycode = KEY_RIGHT
	ev.physical_keycode = KEY_RIGHT
	ev.pressed = true
	for i in lista.size() - 1:
		_tela.tratar_evento(ev)
	assert_eq(_tela.modo_exibido().id, lista[5].id, "chegou ao modo de teste")
	assert_null(_tela.imagem_modo().texture, "modo de teste sem ilustracao: textura nula")


func test_c1180_modo_teste_sem_arquivo_mostra_slot_neutro_sem_erro() -> void:
	var teste: GameMode = GameModes.lista(true)[5]
	assert_eq(teste.id, GameModeTeste.ID, "ultimo da lista de debug e o teste")
	assert_null(GameModes.imagem(teste), "teste sem ilustracao devolve null")


func test_c1180_chave_deriva_do_id_nao_do_nome() -> void:
	var original := GameModes.classico()
	var renomeado := GameMode.new(original.id, "Outro rotulo", "Outro nome", "Outra descricao.", ClassicoRule.new())
	var a := GameModes.imagem(original)
	var b := GameModes.imagem(renomeado)
	assert_not_null(b, "mesmo id carrega imagem mesmo com nome alterado")
	assert_eq(b, a, "mesmo id, mesma textura")
	var outro_id := GameMode.new(&"inexistente", original.rotulo, original.nome, original.descricao, ClassicoRule.new())
	assert_null(GameModes.imagem(outro_id), "id sem arquivo nao reaproveita a imagem do nome")


func test_c1181_textureRect_nearest_e_escala_inteira_de_128() -> void:
	var ret := _tela.imagem_modo()
	assert_eq(ret.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "filtro Nearest")
	var lado := _tela.rect_imagem().size
	assert_eq(lado, Vector2(128.0, 128.0), "rect da imagem 128x128 (escala 1x)")
	assert_eq(ret.size, lado, "TextureRect do tamanho do slot")
	assert_eq(fmod(ret.size.x, 128.0), 0.0, "largura multipla inteira de 128")
	assert_eq(fmod(ret.size.y, 128.0), 0.0, "altura multipla inteira de 128")


func test_c1591_cada_modo_e_o_png_do_export_com_sha256_e_128x128() -> void:
	var lista: Array[GameMode] = GameModes.lista(false)
	for i in IDS.size():
		var id: String = IDS[i]
		var tex := GameModes.imagem(lista[i])
		assert_not_null(tex, "C1591: %s carregado pelo GameModes" % id)
		if tex == null:
			continue
		assert_eq(FileAccess.get_sha256(tex.resource_path), HASH_EXPORT[id], "C1591: %s = PNG do export (sha256)" % id)
		assert_eq(tex.get_size(), Vector2(128.0, 128.0), "C1591: %s 128x128" % id)


func test_c1592_logo_312_de_largura_com_canto_transparente() -> void:
	assert_eq(FileAccess.get_sha256("res://assets/ui/logo.png"), HASH_LOGO_EXPORT, "C1592: logo = PNG do export (sha256)")
	var tex := load("res://assets/ui/logo.png") as Texture2D
	assert_not_null(tex, "C1592: logo carregado")
	if tex == null:
		return
	assert_eq(tex.get_width(), 312, "C1592: logo com 312 px de largura")
	var img := tex.get_image()
	assert_eq(img.get_pixel(0, 0).a, 0.0, "C1592: canto superior esquerdo com alfa 0")
	assert_eq(img.get_pixel(img.get_width() - 1, img.get_height() - 1).a, 0.0, "C1592: canto inferior direito com alfa 0")


func test_c1593_ui_json_lista_icones_e_tamanho_dos_png_bate() -> void:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/kit/ui.json"))
	assert_true(dados is Dictionary, "C1593: ui.json e um objeto")
	if not (dados is Dictionary):
		return
	var icones: Dictionary = (dados as Dictionary).get("icones", {})
	var esperados: Dictionary = {"seta_esq": 1, "seta_dir": 1, "marca": 2, "lua": 1, "calendario": 1, "relogio": 8}
	for nome in esperados:
		assert_true(icones.has(nome), "C1593: ui.json lista %s" % nome)
		if icones.has(nome):
			var info_esperada: Dictionary = icones[nome]
			assert_eq(int(info_esperada["quadros"]), esperados[nome], "C1593: %s com %d quadros" % [nome, esperados[nome]])
	for nome in icones:
		var info: Dictionary = icones[nome]
		var quadros := int(info["quadros"])
		for i in quadros:
			var sufixo := "" if i == 0 else "-%d" % i
			var caminho := "res://assets/ui/kit/icone-%s%s.png" % [nome, sufixo]
			var tex := load(caminho) as Texture2D
			assert_not_null(tex, "C1593: %s existe" % caminho)
			if tex == null:
				continue
			assert_eq(tex.get_size(), Vector2(float(info["largura"]), float(info["altura"])), "C1593: %s bate com ui.json" % caminho)
