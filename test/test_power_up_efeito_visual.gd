extends GutTest

# f774 T1: estado visual derivado do power-up (PowerUpEfeitoVisual). Logica pura: PowerUpState real com power-ups reais
# (Camaleao, Desacelera) ou fakes com cor_livre/duracao proprias. Sem cena, sem I/O, sem RNG.

const PERIODO := 0.15
const DURACAO_LONGA := 10.0


# Temporizado com cor livre (ou nao) e nome proprio: prova que o estado vem de cor_livre, nunca do nome.
class PowerUpLivreFalso:
	extends PowerUp
	var _livre: bool = true

	func _init(nome_fake: StringName, livre_fake: bool) -> void:
		nome = nome_fake
		duracao = 5.0
		_livre = livre_fake

	func ignora_cor() -> bool:
		return _livre


# Carga guardada (duracao 0): vai para o slot de carga do PowerUpState, nao para o temporizado.
class FakeCarga:
	extends PowerUp

	func _init() -> void:
		nome = &"carga_falsa"
		duracao = 0.0


func _cfg(duracao_camaleao: float, duracao_desacelera: float) -> PowerUpConfig:
	var cfg := PowerUpConfig.new()
	cfg.duracao_camaleao_s = duracao_camaleao
	cfg.duracao_desacelera_s = duracao_desacelera
	cfg.fator_desacelera = PowerUpConfig.FATOR_PADRAO
	return cfg


func _camaleao(duracao: float) -> PowerUp:
	return PowerUpCamaleao.new(_cfg(duracao, DURACAO_LONGA))


func _desacelera(duracao: float) -> PowerUp:
	return PowerUpDesacelera.new(_cfg(DURACAO_LONGA, duracao))


func test_sem_ativo_tudo_falso() -> void:
	var estado := PowerUpState.new()
	var efeito := PowerUpEfeitoVisual.new(estado)
	efeito.avancar(1.0)
	assert_false(efeito.pocao_ativa(), "sem ativo: pocao falsa")
	assert_false(efeito.relogio_ativo(), "sem ativo: relogio falso")
	assert_false(efeito.ciclo_parado_na_cor_real(), "sem ativo: sem aviso de fim")


func test_camaleao_liga_pocao_e_nao_relogio() -> void:
	var estado := PowerUpState.new()
	estado.coletar(_camaleao(DURACAO_LONGA))
	var efeito := PowerUpEfeitoVisual.new(estado)
	assert_true(efeito.pocao_ativa(), "Camaleao ativo: pocao verdadeira")
	assert_false(efeito.relogio_ativo(), "Camaleao ativo: relogio falso")


func test_desacelera_liga_relogio_e_nao_pocao() -> void:
	var estado := PowerUpState.new()
	estado.coletar(_desacelera(DURACAO_LONGA))
	var efeito := PowerUpEfeitoVisual.new(estado)
	assert_false(efeito.pocao_ativa(), "Desacelera ativo: pocao falsa")
	assert_true(efeito.relogio_ativo(), "Desacelera ativo: relogio verdadeiro")


func test_c1972_ciclo_percorre_as_4_cores_em_ordem_por_periodo() -> void:
	var estado := PowerUpState.new()
	estado.coletar(_camaleao(DURACAO_LONGA))
	var efeito := PowerUpEfeitoVisual.new(estado)
	var cores: Array = Enums.COLOR.values()
	assert_eq(efeito.cor_do_ciclo(), cores[0], "inicio: 1a cor de Enums.COLOR")
	efeito.avancar(0.14)
	assert_eq(efeito.cor_do_ciclo(), cores[0], "em 0,14 s a cor ainda e a inicial")
	efeito.avancar(0.01)
	assert_eq(efeito.cor_do_ciclo(), cores[1], "em 0,15 s a cor e a 2a")
	efeito.avancar(PERIODO)
	assert_eq(efeito.cor_do_ciclo(), cores[2], "em 0,30 s a cor e a 3a")
	efeito.avancar(PERIODO)
	assert_eq(efeito.cor_do_ciclo(), cores[3], "em 0,45 s a cor e a 4a")
	efeito.avancar(PERIODO)
	assert_eq(efeito.cor_do_ciclo(), cores[0], "apos 4 periodos volta a 1a cor")


func test_c1973_troca_camaleao_por_desacelera_liga_relogio_e_reinicia_ciclo() -> void:
	var estado := PowerUpState.new()
	estado.coletar(_camaleao(DURACAO_LONGA))
	var efeito := PowerUpEfeitoVisual.new(estado)
	var cores: Array = Enums.COLOR.values()
	efeito.avancar(PERIODO * 2.0)
	assert_eq(efeito.cor_do_ciclo(), cores[2], "fixture: ciclo na 3a cor antes da troca")
	estado.coletar(_desacelera(DURACAO_LONGA))
	assert_false(efeito.pocao_ativa(), "troca para Desacelera: pocao cai a falso")
	assert_true(efeito.relogio_ativo(), "troca para Desacelera: relogio sobe a verdadeiro")
	efeito.avancar(0.0)
	estado.coletar(_camaleao(DURACAO_LONGA))
	efeito.avancar(0.0)
	assert_eq(efeito.cor_do_ciclo(), cores[0], "religar o Camaleao comeca na 1a cor (acumulado reiniciou)")


func test_c1974_carga_guardada_e_sem_ativo_nao_ligam_nada() -> void:
	var estado := PowerUpState.new()
	estado.coletar(FakeCarga.new())
	var efeito := PowerUpEfeitoVisual.new(estado)
	assert_eq(estado.carga(), 1, "fixture: carga guardada")
	assert_false(efeito.pocao_ativa(), "so carga guardada: pocao falsa")
	assert_false(efeito.relogio_ativo(), "so carga guardada: relogio falso")
	estado.coletar(_camaleao(2.0))
	assert_true(efeito.pocao_ativa(), "fixture: Camaleao ativo com a carga ainda guardada")
	estado.tick(2.5)
	assert_null(estado.ativo(), "fixture: o temporizado expirou")
	assert_false(efeito.pocao_ativa(), "expirou: pocao desliga")
	assert_false(efeito.relogio_ativo(), "expirou: relogio segue falso com a carga guardada")


func test_c1975_aviso_de_fim_no_limite_exato_de_um_segundo() -> void:
	var no_limite := PowerUpState.new()
	no_limite.coletar(_camaleao(1.0))
	assert_true(PowerUpEfeitoVisual.new(no_limite).ciclo_parado_na_cor_real(), "restante 1.0: aviso de fim ligado")
	var logo_depois := PowerUpState.new()
	logo_depois.coletar(_camaleao(1.01))
	assert_false(PowerUpEfeitoVisual.new(logo_depois).ciclo_parado_na_cor_real(), "restante 1.01: aviso de fim desligado")


func test_c1976_avancar_so_acumula_delta_e_estado_vem_de_cor_livre() -> void:
	var estado := PowerUpState.new()
	estado.coletar(_camaleao(DURACAO_LONGA))
	var efeito := PowerUpEfeitoVisual.new(estado)
	var cores: Array = Enums.COLOR.values()
	efeito.avancar(0.0)
	efeito.avancar(0.0)
	assert_eq(efeito.cor_do_ciclo(), cores[0], "delta 0: ciclo congelado, indice inalterado")
	efeito.avancar(PERIODO)
	assert_eq(efeito.cor_do_ciclo(), cores[1], "delta de um periodo avanca 1 cor")
	var outro_nome := PowerUpState.new()
	outro_nome.coletar(PowerUpLivreFalso.new(&"nome_qualquer", true))
	assert_true(PowerUpEfeitoVisual.new(outro_nome).pocao_ativa(), "cor livre verdadeira liga a pocao com outro nome")
	var nome_camaleao := PowerUpState.new()
	nome_camaleao.coletar(PowerUpLivreFalso.new(&"camaleao", false))
	assert_false(PowerUpEfeitoVisual.new(nome_camaleao).pocao_ativa(), "nome camaleao sem cor livre nao liga a pocao")
