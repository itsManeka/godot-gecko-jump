extends GutTest

# Curva de producao = candidata escolhida (test/medicao/curvas/c-escada-suave.tres), roteiros de smoke coerentes com ela
# (C5365) e estreia das mecanicas na Stage real (C5366). Os valores esperados saem da candidata, nunca da producao.
# Ajuste da curva de producao muda os dois arquivos (producao e candidata), ou a comparacao passa a ser com outra candidata.

const PRODUCAO := "res://ressources/curva_dificuldade.tres"
const CANDIDATA := "res://test/medicao/curvas/c-escada-suave.tres"
const STAGE := "res://scenes/Stage.tscn"
const ROTEIROS := "res://test/smoke/"
const TOL := 0.000001

# roteiro -> [bioma no progresso= da URL, bioma ao fim da espera, mecanica que o nome promete (&"" = a troca de bioma)]
const PROMESSAS := {
	"estagio": [0, 1, &""],
	"estagio-1": [1, 1, &"speed_por_linha"],
	"estagio-2": [2, 2, &"plataformas_que_caem"],
	"estagio-alto": [3, 3, &"plataformas_que_piscam"],
	"estagio-aviso": [1, 2, &""],
	"estagio-aviso-3": [2, 3, &""],
	"estagio-aviso-fixa": [1, 2, &""],
	"estagio-aviso-fixa-1280x720": [1, 2, &""],
	"estagio-aviso-fixa-1920x1080": [1, 2, &""],
	"estagio-aviso-lenta": [1, 2, &""],
	"estagio-aviso-lenta-1280x720": [0, 1, &""],
	"estagio-aviso-lenta-1920x1080": [0, 1, &""],
	"fundo-e3": [3, 3, &""],
	"musica": [0, 1, &""],
}


func before_each() -> void:
	Global.tutorial_visto_espelho = true
	Global.platforms = []
	Global.set_iniciado(false)
	Global.progresso_inicial = 0.0


func after_each() -> void:
	Global.platforms = []
	Global.set_iniciado(false)
	Global.progresso_inicial = 0.0


func _ler(caminho: String) -> DifficultyCurve:
	return load(caminho) as DifficultyCurve


func _exportadas(recurso: Resource) -> Array:
	var nomes: Array = []
	for p in recurso.get_property_list():
		var uso: int = p["usage"]
		if uso & PROPERTY_USAGE_SCRIPT_VARIABLE and uso & PROPERTY_USAGE_STORAGE:
			nomes.append(p["name"])
	return nomes


func test_c5364_producao_e_igual_a_candidata_campo_a_campo() -> void:
	var producao := _ler(PRODUCAO)
	var candidata := _ler(CANDIDATA)
	var campos_da_curva: Array = _exportadas(candidata)
	assert_true(
		campos_da_curva.has("identificador") and campos_da_curva.has("pontos_plato") and campos_da_curva.has("segundos_plato"),
		"a lista de propriedades exportadas da curva foi lida"
	)
	for campo: String in campos_da_curva:
		if campo != "estagios":
			assert_eq(producao.get(campo), candidata.get(campo), "curva: %s" % campo)
	assert_eq(producao.estagios.size(), candidata.estagios.size(), "mesmo numero de estagios")
	var campos: Array = _exportadas(candidata.estagios[0])
	assert_true(campos.has("bioma") and campos.has("pesos_power_ups"), "a lista de campos do estagio foi lida")
	for i in mini(producao.estagios.size(), candidata.estagios.size()):
		for campo: String in campos:
			assert_eq(producao.estagios[i].get(campo), candidata.estagios[i].get(campo), "estagio %d: %s" % [i, campo])
	assert_eq(producao.identificador, "c-escada-suave-1", "identificador novo")
	assert_ne(producao.identificador, "atual-1", "diferente da curva anterior")


func _roteiro(nome: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROTEIROS + nome + ".smoke.json"))


func _progresso_da_url(roteiro: Dictionary) -> float:
	for parametro: String in String(roteiro["path"]).get_slice("?", 1).split("&"):
		if parametro.begins_with("progresso="):
			return parametro.get_slice("=", 1).to_float()
	return -1.0


# Tempo (s) que o roteiro espera pela subida: o maior timeout dos expects de estagio, aviso ou clipe
func _janela(roteiro: Dictionary) -> float:
	var maior: float = 0.0
	for passo: Dictionary in roteiro["steps"]:
		var esperado: Dictionary = passo.get("expect", {})
		if esperado.has("dificuldade.estagio") or esperado.has("dificuldade.aviso") or esperado.has("musica.estagio"):
			maior = maxf(maior, float(passo.get("timeout_ms", 0)) / 1000.0)
	return maior


func _conferir_roteiro(nome: String, curva: DifficultyCurve) -> void:
	var promessa: Array = PROMESSAS[nome]
	var roteiro: Dictionary = _roteiro(nome)
	var p: float = _progresso_da_url(roteiro)
	assert_between(p, 0.0, 1.0, "%s: progresso= na URL" % nome)
	var inicio: int = curva.indice_estagio(p)
	var fim: int = curva.indice_estagio(minf(p + _janela(roteiro) / curva.segundos_plato, 1.0))
	assert_eq(curva.bioma_do_estagio(inicio), promessa[0], "%s: bioma no progresso=%.2f" % [nome, p])
	assert_eq(curva.bioma_do_estagio(fim), promessa[1], "%s: bioma ao fim da espera" % nome)
	if promessa[2] != &"":
		assert_true(curva.estagios[inicio].mecanicas.has(promessa[2]), "%s: liga %s" % [nome, promessa[2]])
	var conferidos: int = 0
	for passo: Dictionary in roteiro["steps"]:
		var esperado: Dictionary = passo.get("expect", {})
		if esperado.has("dificuldade.estagio"):
			conferidos += 1
			var condicao: Dictionary = esperado["dificuldade.estagio"]
			if condicao.has("eq"):
				assert_eq(int(condicao["eq"]), inicio, "%s: estagio afirmado" % nome)
			else:
				var minimo: int = int(condicao["gte"])
				assert_between(minimo, inicio, fim, "%s: estagio alcancavel" % nome)
				assert_eq(curva.bioma_do_estagio(minimo), promessa[1], "%s: o gte prova o bioma final" % nome)
		if esperado.has("musica.estagio"):
			conferidos += 1
			var clipe: Dictionary = esperado["musica.estagio"]
			if clipe.has("eq"):
				assert_eq(int(clipe["eq"]), promessa[0], "%s: clipe inicial" % nome)
			else:
				assert_eq(int(clipe["gte"]), promessa[1], "%s: clipe do bioma final" % nome)
	assert_gt(conferidos, 0, "%s: o roteiro afirma estagio ou clipe" % nome)


func test_c5365_progresso_dos_roteiros_da_o_estagio_o_bioma_e_a_mecanica_prometidos() -> void:
	var no_disco: Array = Array(DirAccess.get_files_at(ROTEIROS)).filter(
		func(arquivo: String) -> bool: return arquivo.begins_with("estagio") and arquivo.ends_with(".smoke.json")
	)
	for arquivo: String in no_disco:
		assert_true(PROMESSAS.has(arquivo.trim_suffix(".smoke.json")), "roteiro sem promessa: %s" % arquivo)
	var curva := _ler(PRODUCAO)
	for nome: String in PROMESSAS:
		_conferir_roteiro(nome, curva)


func _stage() -> Node:
	return add_child_autofree(load(STAGE).instantiate())


func test_c5366_stage_real_liga_cicladora_vai_e_vem_e_pisca_no_ponto_da_candidata() -> void:
	var candidata := _ler(CANDIDATA)
	for mecanica: StringName in [
		PlatformModifiers.PLATAFORMAS_QUE_MUDAM_DE_COR,
		PlatformModifiers.MOVIMENTO_VAI_E_VEM,
		PlatformModifiers.PLATAFORMAS_QUE_PISCAM,
	]:
		var indice: int = 0
		while not candidata.estagios[indice].mecanicas.has(mecanica):
			indice += 1
		var ponto: int = roundi(candidata.estagios[indice].progresso_inicio * candidata.pontos_plato)
		assert_lt(ponto, 120, "%s estreia antes de 120 pontos" % mecanica)
		var stage: Node = _stage()
		stage.dificuldade.set_pontos(ponto - 1)
		assert_false(stage.dificuldade.snapshot().get_mecanicas().has(mecanica), "%s: desligada em %d" % [mecanica, ponto - 1])
		stage.dificuldade.set_pontos(ponto)
		assert_true(stage.dificuldade.snapshot().get_mecanicas().has(mecanica), "%s: ligada em %d" % [mecanica, ponto])
