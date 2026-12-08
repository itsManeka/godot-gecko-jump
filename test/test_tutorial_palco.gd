extends GutTest

# f754 T10: construtor de palco da aula (`TutorialPalco`). O caso feliz le o `primeira_partida.json` real; os casos de
# erro usam palco sintetico montado a mao. Valores esperados (152, 204, ids, cores) escritos aqui, nao calculados.


func _passo(id_passo: String) -> Dictionary:
	var r := TutorialDados.carregar("primeira_partida")
	assert_true(r["ok"], "primeira_partida carrega: %s" % str(r.get("erro", "")))
	for passo: Dictionary in r["dados"]["passos"]:
		if passo["id"] == id_passo:
			return passo
	fail_test("passo %s ausente de primeira_partida.json" % id_passo)
	return {}


func _montado(id_passo: String) -> Dictionary:
	var m := TutorialPalco.montar(_passo(id_passo))
	assert_true(m["ok"], "passo %s monta: %s" % [id_passo, str(m.get("erro", ""))])
	return m


func _ator(montado: Dictionary, id: String) -> Dictionary:
	for ator: Dictionary in montado["atores"]:
		if ator["id"] == id:
			return ator
	fail_test("ator %s ausente do palco montado" % id)
	return {}


func _plataforma(id: String, familia: String, x: float = 100.0, y: float = 400.0, w: float = 100.0) -> Dictionary:
	return {"id": id, "plataforma": familia, "x": x, "y": y, "w": w}


func _gecko(variante: String = "amarelo", sobre: String = "chao", dx: float = 0.0) -> Dictionary:
	return {"id": "gecko", "personagem": true, "variante": variante, "sobre": sobre, "dx": dx}


func _passo_com_palco(palco: Array) -> Dictionary:
	return {"id": "sintetico", "palco": palco}


# C1825 [mutacao]
func test_familia_desconhecida_devolve_erro_nomeado_e_nao_cai_em_mel() -> void:
	var r := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "pedra"), _gecko()]))
	assert_false(r["ok"], "familia pedra: ok false (nao cai em mel)")
	var erro := str(r["erro"])
	assert_true(erro.contains("pedra"), "erro nomeia a familia: %s" % erro)
	assert_true(erro.contains("chao"), "erro nomeia o id do ator: %s" % erro)
	assert_true(erro.contains("sintetico"), "erro nomeia o passo: %s" % erro)


# C1826 [mutacao]
func test_gecko_sobre_id_inexistente_erro_e_sobre_valido_usa_x_mais_dx_e_topo() -> void:
	var r := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel"), _gecko("amarelo", "fantasma", 0.0)]))
	assert_false(r["ok"], "sobre inexistente: ok false")
	assert_true(str(r["erro"]).contains("fantasma"), "erro nomeia o id inexistente: %s" % str(r["erro"]))
	var andar := _ator(_montado("andar"), "gecko")
	assert_eq(andar["x"], 152.0, "andar: x = 180 + (-28)")
	assert_eq(andar["y"], 520.0, "andar: y = topo do chao")
	var pular := _ator(_montado("pular"), "gecko")
	assert_eq(pular["x"], 204.0, "pular: x = 180 + 24")
	assert_eq(pular["y"], 520.0, "pular: y = topo do chao")


# C1827 [mutacao]
func test_familia_vira_cor_pelo_inverso_de_platform_visuais() -> void:
	var esperado := {
		"mel": Enums.COLOR.AMARELO, "gelo": Enums.COLOR.AZUL,
		"cogumelo": Enums.COLOR.VERMELHO, "grama": Enums.COLOR.VERDE,
	}
	for familia: String in esperado:
		assert_eq(TutorialPalco.cor_da_familia(familia), esperado[familia], "familia %s -> cor do enum" % familia)
		var r := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", familia), _gecko()]))
		assert_true(r["ok"], "familia %s monta" % familia)
		assert_eq((r["atores"][0] as Dictionary)["cor"], esperado[familia], "descritor da familia %s leva a cor" % familia)
	for cor: int in PlatformVisuais.FAMILIAS:
		assert_eq(TutorialPalco.cor_da_familia(PlatformVisuais.FAMILIAS[cor]), cor, "inverso de PlatformVisuais cobre a cor %d" % cor)


# C1828 [mutacao]
func test_variante_do_gecko_vira_cor_e_desconhecida_devolve_erro() -> void:
	var esperado := {"amarelo": Enums.COLOR.AMARELO, "verde": Enums.COLOR.VERDE, "azul": Enums.COLOR.AZUL}
	for variante: String in esperado:
		var r := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel"), _gecko(variante)]))
		assert_true(r["ok"], "variante %s monta" % variante)
		assert_eq((r["atores"][1] as Dictionary)["cor"], esperado[variante], "variante %s -> cor do enum" % variante)
	var ruim := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel"), _gecko("roxo")]))
	assert_false(ruim["ok"], "variante roxo: ok false, sem fallback")
	assert_true(str(ruim["erro"]).contains("roxo"), "erro nomeia a variante: %s" % str(ruim["erro"]))


# C1829 [mutacao]
func test_alvo_por_id_do_palco_devolve_o_ator_certo() -> void:
	var cor := _passo("cor")
	var certa := TutorialPalco.ponto_do_passo(cor)
	assert_true(certa["ok"], "alvo certa resolve")
	assert_eq(certa["ponto"], Vector2(96.0, 420.0), "certa = (centro x, topo y) da plataforma certa")
	var troca := TutorialPalco.ponto_do_passo(_passo("troca"))
	assert_true(troca["ok"], "alvo nova resolve")
	assert_eq(troca["ponto"], Vector2(264.0, 420.0), "nova = (centro x, topo y) da plataforma nova")
	var subir := TutorialPalco.ponto_do_passo(_passo("subir"))
	assert_true(subir["ok"], "alvo a resolve")
	assert_eq(subir["ponto"], Vector2(150.0, 420.0), "a = plataforma a (nao b em 290,420 nem c em 90,320)")


# C1830 [mutacao]
func test_alvo_nulo_ou_fora_do_palco_devolve_sem_alvo_nomeado() -> void:
	for id_passo: String in ["andar", "pular"]:
		var r := TutorialPalco.ponto_do_passo(_passo(id_passo))
		assert_false(r["ok"], "passo %s com alvo null: ok false" % id_passo)
		assert_true(str(r["erro"]).contains("sem alvo"), "passo %s: erro nomeia 'sem alvo': %s" % [id_passo, str(r["erro"])])
		assert_true(str(r["erro"]).contains("nao pede alvo"), "passo %s: alvo null e o caso 'nao pede alvo': %s" % [id_passo, str(r["erro"])])
		assert_false(r.has("ponto"), "passo %s: nenhum ponto (nem (0,0))" % id_passo)
	var fora := TutorialPalco.ponto_alvo(_montado("cor"), "inexistente")
	assert_false(fora["ok"], "id fora do palco: ok false")
	assert_true(str(fora["erro"]).contains("sem alvo"), "id fora: erro nomeia 'sem alvo': %s" % str(fora["erro"]))
	assert_false(fora.has("ponto"), "id fora: nenhum ponto")


# C1831 [mutacao]
func test_palco_invalido_devolve_erro_e_palco_omitido_devolve_lista_vazia() -> void:
	var duplicado := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel"), _plataforma("chao", "gelo"), _gecko()]))
	assert_false(duplicado["ok"], "id duplicado: ok false")
	assert_true(str(duplicado["erro"]).contains("duplicado"), "erro diz duplicado: %s" % str(duplicado["erro"]))
	var sem_gecko := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel")]))
	assert_false(sem_gecko["ok"], "0 gecko: ok false")
	assert_true(str(sem_gecko["erro"]).contains("gecko"), "erro nomeia o gecko: %s" % str(sem_gecko["erro"]))
	var outro := _gecko()
	outro["id"] = "gecko2"
	var dois := TutorialPalco.montar(_passo_com_palco([_plataforma("chao", "mel"), _gecko(), outro]))
	assert_false(dois["ok"], "2 gecko: ok false")
	assert_true(str(dois["erro"]).contains("gecko"), "erro nomeia o gecko: %s" % str(dois["erro"]))
	var omitido := TutorialPalco.montar({"id": "sem_palco"})
	assert_true(omitido["ok"], "palco omitido nao e erro")
	assert_eq((omitido["atores"] as Array).size(), 0, "palco omitido = lista vazia")


# C1832/C1914 [it]: os 10 passos do JSON real montam e cada chao fica com o topo do JSON
func test_os_10_passos_reais_montam_e_cada_chao_fica_com_o_topo_do_json() -> void:
	var topo_chao := {
		"andar": 520.0, "pular": 520.0, "borda": 520.0, "cor": 520.0, "troca": 520.0,
		"power_up": 520.0, "racha": 520.0, "muda_cor": 520.0, "pisca": 520.0, "subir": 520.0,
	}
	assert_eq(topo_chao.size(), 10, "os 10 passos do JSON entram na conta")
	for id_passo: String in topo_chao:
		var m := _montado(id_passo)
		var chao := _ator(m, "chao")
		assert_eq(chao["y"], topo_chao[id_passo], "passo %s: chao com topo em y do JSON" % id_passo)
		assert_eq(chao["tipo"], "plataforma", "passo %s: chao e plataforma" % id_passo)
		assert_eq(_ator(m, "gecko")["tipo"], "gecko", "passo %s: tem o gecko" % id_passo)


# Palco sintetico do passo power_up/racha: chao, certa (420), item `pocao` (150, 396) 24 px acima da certa e o gecko
func _palco_com_item(item: Dictionary = {}) -> Array:
	var pocao := item if not item.is_empty() else {"id": "pocao", "sprite": "export/pocao", "clipe": "idle", "x": 150, "y": 396}
	return [
		_plataforma("chao", "gelo", 120.0, 520.0, 104.0),
		_plataforma("certa", "gelo", 150.0, 420.0, 104.0),
		pocao,
		_gecko("azul", "chao", 20.0),
	]


func _passo_aula(ensina: String, alvo: Variant, palco: Array) -> Dictionary:
	return {"id": "sintetico", "ensina": ensina, "alvo": alvo, "palco": palco}


# C1882 [mutacao]
func test_item_sprite_pocao_vira_camaleao_preso_a_plataforma_imediatamente_abaixo() -> void:
	var r := TutorialPalco.montar(_passo_aula("power_up", "pocao", _palco_com_item()))
	assert_true(r["ok"], "palco com item monta: %s" % str(r.get("erro", "")))
	var item := _ator(r, "pocao")
	assert_eq(item["tipo"], "item", "o ator sprite vira descritor de item")
	assert_eq(item["power_up"], &"camaleao", "export/pocao -> tipo camaleao (inverso de PowerUpDesenho)")
	assert_eq(item["plataforma"], "certa", "item preso a plataforma imediatamente abaixo (certa, nao o chao)")
	assert_eq(TutorialPalco.tipo_do_item("relogio"), &"desacelera", "o inverso cobre os demais itens")
	var invertido := TutorialPalco.montar(_passo_aula("power_up", "pocao", [
		_gecko("azul", "chao", 20.0),
		{"id": "pocao", "sprite": "export/pocao", "x": 150, "y": 396},
		_plataforma("certa", "gelo", 150.0, 420.0, 104.0),
		_plataforma("chao", "gelo", 120.0, 520.0, 104.0),
	]))
	assert_eq(_ator(invertido, "pocao")["plataforma"], "certa", "ordem do JSON invertida: segue a imediatamente abaixo")
	var fora := TutorialPalco.montar(_passo_aula("power_up", "pocao", _palco_com_item({"id": "pocao", "sprite": "export/pocao", "x": 300, "y": 396})))
	assert_false(fora["ok"], "item fora da largura de qualquer plataforma: erro")
	assert_true(str(fora["erro"]).contains("pocao"), "erro nomeia o item: %s" % str(fora["erro"]))
	var abaixo := TutorialPalco.montar(_passo_aula("power_up", "pocao", _palco_com_item({"id": "pocao", "sprite": "export/pocao", "x": 150, "y": 560})))
	assert_false(abaixo["ok"], "item abaixo de todas as plataformas: erro, nunca solto")
	var desconhecido := TutorialPalco.montar(_passo_aula("power_up", "pocao", _palco_com_item({"id": "pocao", "sprite": "export/banana", "x": 150, "y": 396})))
	assert_false(desconhecido["ok"], "sprite desconhecido: erro")
	assert_true(str(desconhecido["erro"]).contains("banana"), "erro nomeia o sprite: %s" % str(desconhecido["erro"]))


# C1883 [mutacao]
func test_passo_ensina_racha_marca_so_a_plataforma_do_alvo() -> void:
	var r := TutorialPalco.montar(_passo_aula("racha", "certa", _palco_com_item()))
	assert_true(r["ok"], "passo racha monta: %s" % str(r.get("erro", "")))
	assert_true(_ator(r, "certa")["racha"], "a plataforma de alvo do passo racha racha")
	assert_false(_ator(r, "chao")["racha"], "a outra plataforma nao racha")
	var outro := TutorialPalco.montar(_passo_aula("power_up", "certa", _palco_com_item()))
	assert_false(_ator(outro, "certa")["racha"], "passo sem ensina racha nunca marca")
	assert_false(_ator(outro, "chao")["racha"], "passo sem ensina racha nunca marca (chao)")
	for alvo: Variant in ["pocao", "fantasma", null]:
		var ruim := TutorialPalco.montar(_passo_aula("racha", alvo, _palco_com_item()))
		assert_false(ruim["ok"], "alvo %s nao e plataforma do palco: erro" % str(alvo))
		assert_true(str(ruim["erro"]).contains("racha"), "erro nomeia a racha: %s" % str(ruim["erro"]))


# C1897 [mutacao]: a `alvo` do passo muda_cor leva a sequencia [cor da familia, cor da variante do gecko]
func test_C1897_passo_ensina_muda_cor_marca_a_alvo_com_a_sequencia_da_familia_para_a_cor_do_gecko() -> void:
	var r := TutorialPalco.montar(_passo_aula("muda_cor", "certa", _palco_com_item()))
	assert_true(r["ok"], "passo muda_cor monta: %s" % str(r.get("erro", "")))
	var esperado: Array = [TutorialPalco.cor_da_familia("gelo"), TutorialPalco.cor_da_variante("azul")]
	assert_eq(_ator(r, "certa").get("cicla", []), esperado, "C1897: cicla = [cor da familia, cor do gecko]")
	assert_false(_ator(r, "certa").get("pisca", false), "C1897: muda_cor nao marca pisca")


# C1898 [mutacao]
func test_C1898_passo_ensina_pisca_marca_a_alvo_como_piscante_e_nao_cicla() -> void:
	var r := TutorialPalco.montar(_passo_aula("pisca", "certa", _palco_com_item()))
	assert_true(r["ok"], "passo pisca monta: %s" % str(r.get("erro", "")))
	assert_true(_ator(r, "certa").get("pisca", false), "C1898: a alvo do passo pisca pisca")
	assert_true(_ator(r, "certa").get("cicla", []).is_empty(), "C1898: pisca nao marca cicla")


# C1899 [mutacao]
func test_C1899_so_a_alvo_marca_e_passo_sem_muda_cor_ou_pisca_nunca_marca() -> void:
	for ensina: String in ["muda_cor", "pisca"]:
		var r := TutorialPalco.montar(_passo_aula(ensina, "certa", _palco_com_item()))
		assert_true(_ator(r, "chao").get("cicla", []).is_empty(), "C1899: o chao nao cicla (%s)" % ensina)
		assert_false(_ator(r, "chao").get("pisca", false), "C1899: o chao nao pisca (%s)" % ensina)
	for ensina: String in ["racha", "power_up", "cor", ""]:
		var outro := TutorialPalco.montar(_passo_aula(ensina, "certa", _palco_com_item()))
		assert_true(outro["ok"], "passo %s monta" % ensina)
		for id_ator: String in ["certa", "chao"]:
			assert_true(_ator(outro, id_ator).get("cicla", []).is_empty(), "C1899: passo '%s' nunca marca cicla (%s)" % [ensina, id_ator])
			assert_false(_ator(outro, id_ator).get("pisca", false), "C1899: passo '%s' nunca marca pisca (%s)" % [ensina, id_ator])


# C1900 [mutacao]
func test_C1900_alvo_ausente_ou_nao_plataforma_em_muda_cor_e_pisca_e_erro_nomeado_com_o_passo() -> void:
	for ensina: String in ["muda_cor", "pisca"]:
		for alvo: Variant in ["pocao", "fantasma", null]:
			var ruim := TutorialPalco.montar(_passo_aula(ensina, alvo, _palco_com_item()))
			assert_false(ruim["ok"], "C1900: alvo %s do %s nao e plataforma: erro" % [str(alvo), ensina])
			assert_true(str(ruim.get("erro", "")).contains(ensina), "C1900: erro nomeia o passo %s: %s" % [ensina, str(ruim.get("erro", ""))])
			assert_true(str(ruim.get("erro", "")).contains("sintetico"), "C1900: erro traz o id do passo: %s" % str(ruim.get("erro", "")))
			assert_false(ruim.has("atores"), "C1900: nenhum ator devolvido (nao cria ator solto)")


# C1884 [mutacao]
func test_ponto_alvo_do_item_e_o_x_y_do_json_e_o_da_plataforma_continua_centro_e_topo() -> void:
	var r := TutorialPalco.montar(_passo_aula("power_up", "pocao", _palco_com_item()))
	var pocao := TutorialPalco.ponto_alvo(r, "pocao")
	assert_true(pocao["ok"], "alvo pocao resolve")
	assert_eq(pocao["ponto"], Vector2(150.0, 396.0), "item = (x, y) do JSON, nao o topo da plataforma de baixo")
	var certa := TutorialPalco.ponto_alvo(r, "certa")
	assert_eq(certa["ponto"], Vector2(150.0, 420.0), "plataforma = (centro x, topo y)")
