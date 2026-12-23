extends Node

# Script global que gerencia o estado do jogo

# Lista de todas as plataformas ativas no jogo
var platforms = []
# f665 T3: "iniciar ao nascer" — ligada pelo Reiniciar da pausa antes da recarga da cena e consumida (zerada) pela
# Stage nova no fim do _ready, que entao inicia a partida pelo caminho do Play. Sobrevive a troca de cena (autoload).
var iniciar_ao_nascer: bool = false
# f754 T6: "aula ao nascer" — ligada por Opcoes > Ver tutorial (pausa, ou menu em modo sem aula) junto de `iniciar_ao_nascer`;
# a Stage nova a consome (zera) no inicio do _ready e abre a aula por pedido explicito. Molde de `iniciar_ao_nascer`.
var aula_ao_nascer: bool = false
# f673 T5: "ver ranking ao nascer" — ligada por `Ver ranking` no overlay de derrota com o id do modo da partida; a Stage nova
# a consome (zera) no fim do _ready e abre a tela de ranking no escopo do dia. Vazia = nao abre. Molde de `iniciar_ao_nascer`.
var ranking_ao_nascer_modo: String = ""
# Estado se o jogo foi iniciado
var iniciado : bool = false
# Pontuação da partida e recorde (regra em ScoreKeeper).
# Publico de proposito (seam de teste): test/test_score_keeper.gd sobrescreve `Global.pontuacao` por atribuicao
# em before_each/after_each. Trocar por reset explicito exige atualizar esse teste.
var pontuacao: ScoreKeeper = ScoreKeeper.new()
# Modo de jogo selecionado (id em GameModes) e um ScoreKeeper por modo; `pontuacao` aponta para o do modo atual.
# Cada keeper nasce ligado ao BestScoreStore do seu modo (criacao preguicosa), exceto com os recordes isolados
# (suite de testes): ai nenhum keeper tem store e nada grava em user:// real.
signal modo_jogo_changed(id: StringName)
const MODO_SECTION := "modo"
const MODO_KEY := "jogo"
var modo_jogo: StringName = GameModes.ID_CLASSICO
var _keepers: Dictionary = {}
var _stores: Dictionary = {}
var _recordes_isolados: bool = false
# Caminho do recorde do Classico (os demais modos ficam no mesmo diretorio). Publico de proposito (seam de teste):
# o teste do 1o carregamento aponta para um diretorio temporario e nunca toca o user://best_score.cfg real.
var caminho_recorde_classico: String = BestScoreStore.DEFAULT_PATH

# 1o carregamento: `pontuacao` nasce sem store (valor de campo); liga o keeper do modo atual (Classico) ao store dele,
# carregando o recorde salvo. `usar_options_store` so reaplica o modo quando ele muda, entao sem isto o Classico nunca
# seria ligado ao store.
func _iniciar_keeper() -> void:
	pontuacao = keeper_do_modo(modo_jogo)

# Keeper do modo; cria (e liga ao store do modo, salvo isolamento) na 1a consulta. O id ja vem resolvido por GameModes.
func keeper_do_modo(id: StringName) -> ScoreKeeper:
	var chave := String(id)
	if _keepers.has(chave):
		return _keepers[chave]
	var keeper := ScoreKeeper.new()
	if not _recordes_isolados:
		var store := BestScoreStore.para_modo(id, caminho_recorde_classico)
		keeper.load_best(store.load_best())
		keeper.best_changed.connect(store.save_best)
		_stores[chave] = store
	_keepers[chave] = keeper
	return keeper

# Store de recorde do modo; null quando o keeper nao tem persistencia (recordes isolados ou modo ainda sem keeper).
func store_do_modo(id: StringName) -> BestScoreStore:
	return _stores.get(String(id))

# Descarta keepers e stores e passa a criar keepers sem store (usado pelo pre-run do GUT). `pontuacao` volta a
# apontar para um keeper limpo do modo atual.
func isolar_recordes() -> void:
	_recordes_isolados = true
	_keepers.clear()
	_stores.clear()
	pontuacao = keeper_do_modo(modo_jogo)

# Troca o modo na hora (so com a partida nao iniciada); grava no store de opcoes so com `persistir`.
func set_modo_jogo(id: Variant, persistir: bool = true) -> void:
	if iniciado:
		return
	var modo := GameModes.de_id(id)
	_aplicar_modo(modo.id)
	if persistir:
		opcoes.save_value(MODO_SECTION, MODO_KEY, String(modo.id))

func get_modo_jogo() -> StringName:
	return modo_jogo

func _aplicar_modo(id: StringName) -> void:
	modo_jogo = id
	pontuacao = keeper_do_modo(id)
	modo_jogo_changed.emit(id)
# Cor corrente do gecko (lida pelos geradores de plataforma). Volta a Enums.COR_INICIAL a cada partida nova:
# o Player a reseta ao sair da arvore (Player._exit_tree), antes de a Stage seguinte gerar as plataformas.
var cor_gecko: Enums.COLOR = Enums.COR_INICIAL
# Cor livre do power-up da partida (f522): espelho de leitura do PowerUpState da Stage — a Stage escreve
# por frame e zera ao sair da arvore (como o Player faz com cor_gecko); o estado nunca vive aqui alem da
# flag. Lida pela regra de colisao da Platform (f522 T3).
var cor_livre: bool = false

# Seed forcada via SeedSource (so smoke debug): true quando `aplicar_seed` recebeu um inteiro. Lida por `partida_de_debug`.
var seed_forcada: bool = false

# Aplica a seed do RNG: null = sorteio livre (producao), inteiro = sequencia fixa (smoke debug).
func aplicar_seed(valor: Variant) -> void:
	seed_forcada = valor != null
	if valor == null:
		randomize()
	else:
		seed(int(valor))

# f670 T4: helper unico "partida de debug" — agrega TODAS as flags de debug (nunca envia ao ranking nem atualiza os
# melhores de periodo). Lido a cada chamada; em release todas as flags ficam nos defaults e o helper devolve false.
func partida_de_debug() -> bool:
	return (
		sem_derrota
		or sem_rolagem
		or progresso_inicial > 0.0
		or power_up_inicial != ""
		or cor_inicial_nome != ""
		or tempo_inicial_s > 0.0
		or dia_inicial != ModoDiaInicial.SEM_OVERRIDE
		or modos_teste_habilitado
		or moldura_fixa
		or moldura_lenta
		or seed_forcada
	)

# Toque detectado: so em memoria (volta a cada recarga da pagina). A Stage e recriada a cada partida,
# entao o estado "ja detectei toque" vive aqui (escolhe a variante do tutorial).
var toque_detectado: bool = false

# Dica de toque forcada (so smoke debug via `?dica=1`): liga toque_detectado sem dispositivo de toque. Nunca liga em release.
func aplicar_modo_dica(raw: Variant, is_debug: bool) -> void:
	toque_detectado = ModoDicaToque.decide(raw, is_debug)

# Modo sem derrota (so smoke debug via `?semderrota=1`): o gecko nao perde. Nunca liga em release.
var sem_derrota: bool = false

# Aplica o modo sem derrota a partir do valor bruto do parametro e da flag de build.
func aplicar_modo_sem_derrota(raw: Variant, is_debug: bool) -> void:
	sem_derrota = ModoSemDerrota.decide(raw, is_debug)

# Rolagem parada (so smoke debug via `?semrolagem=1`): a curva nao desce o mundo. Nunca liga em release.
var sem_rolagem: bool = false

# Aplica a rolagem parada a partir do valor bruto do parametro e da flag de build.
func aplicar_modo_sem_rolagem(raw: Variant, is_debug: bool) -> void:
	sem_rolagem = ModoSemRolagem.decide(raw, is_debug)

# Modo idle parado (so smoke debug via `?idleparado=1`): o clipe `idle` das plataformas e dos itens fica no quadro 0. Nunca liga em release.
var idle_parado: bool = false

# Aplica o modo idle parado a partir do valor bruto do parametro e da flag de build.
func aplicar_modo_idle_parado(raw: Variant, is_debug: bool) -> void:
	idle_parado = ModoIdleParado.decide(raw, is_debug)

# Progresso inicial da dificuldade (so smoke debug via `?progresso=`): 0.0 em release e sem o parametro.
var progresso_inicial: float = 0.0

# Aplica o progresso inicial a partir do valor bruto do parametro e da flag de build.
func aplicar_progresso_inicial(raw: Variant, is_debug: bool) -> void:
	progresso_inicial = ModoProgressoInicial.decide(raw, is_debug)

# Power-up ativo desde o inicio da partida (so smoke debug via `?powerup=`): "" em release e sem o parametro.
var power_up_inicial: String = ""

# Aplica o power-up inicial a partir do valor bruto do parametro e da flag de build.
func aplicar_power_up_inicial(raw: Variant, is_debug: bool) -> void:
	power_up_inicial = ModoPowerUpInicial.decide(raw, is_debug)

# Cor inicial da partida (so smoke debug via `?cor=mel|grama|gelo|cogumelo`): "" em release e sem o parametro.
var cor_inicial_nome: String = ""

# Aplica a cor inicial a partir do valor bruto do parametro e da flag de build; o gecko ja parte dela.
func aplicar_cor_inicial(raw: Variant, is_debug: bool) -> void:
	cor_inicial_nome = ModoCorInicial.decide(raw, is_debug)
	cor_gecko = cor_inicial_efetiva()

# Fonte unica da cor de inicio (gecko, 1a linha e modo sem derrota): a do seam `?cor=` ou Enums.COR_INICIAL.
func cor_inicial_efetiva() -> Enums.COLOR:
	return ModoCorInicial.cor_de(cor_inicial_nome, Enums.COR_INICIAL) as Enums.COLOR

# Duracao do Contra o tempo forcada (so smoke debug via `?tempo=<s>`): 0.0 = sem override (vale o `.tres`).
var tempo_inicial_s: float = 0.0

# Aplica o tempo forcado a partir do valor bruto do parametro e da flag de build.
func aplicar_tempo_inicial(raw: Variant, is_debug: bool) -> void:
	tempo_inicial_s = ModoTempoInicial.decide(raw, is_debug)

# Dia UTC forcado do Desafio diario (so smoke debug via `?dia=<int>`): ModoDiaInicial.SEM_OVERRIDE = relogio real.
var dia_inicial: int = ModoDiaInicial.SEM_OVERRIDE

# Aplica o dia forcado a partir do valor bruto do parametro e da flag de build.
func aplicar_dia_inicial(raw: Variant, is_debug: bool) -> void:
	dia_inicial = ModoDiaInicial.decide(raw, is_debug)

# Relogio do DiaUtc: com `?dia=` valido (debug) devolve o unix do inicio desse dia; sem override devolve o
# Callable vazio (DiaUtc usa o relogio do sistema). Lido a cada chamada, como `limite_tempo_s`.
func relogio_do_dia() -> Callable:
	if dia_inicial == ModoDiaInicial.SEM_OVERRIDE:
		return Callable()
	var dia := dia_inicial
	return func() -> float: return float(dia * DiaUtc.SEGUNDOS_POR_DIA)

# Limite de tempo vigente do Contra o tempo: o seam de debug (se aplicado) ou o leitor do `.tres`.
# Lido a cada chamada (nao cacheia o numero): vale mesmo se o seam for aplicado depois do registro montado.
func limite_tempo_s(caminho: String = TempoConfig.CAMINHO_PADRAO) -> float:
	if tempo_inicial_s > 0.0:
		return tempo_inicial_s
	return TempoConfig.carregar(caminho).duracao_vigente()

# Inclui o modo de teste no seletor (so debug, parametro `?modos=teste`). Nunca liga em release.
func aplicar_modos_teste(raw: Variant, is_debug: bool) -> void:
	modos_teste_habilitado = GameModesDebug.decide(raw, is_debug)

# Moldura de subida de estagio fixa (so smoke debug via `?moldura=fixa`): fica acesa ate interromper. Nunca em release.
var moldura_fixa: bool = false

# Aplica a moldura fixa a partir do valor bruto do parametro e da flag de build.
func aplicar_moldura_fixa(raw: Variant, is_debug: bool) -> void:
	moldura_fixa = ModoMolduraFixa.decide(raw, is_debug)

# Moldura de subida de estagio em pulso lento (so smoke debug via `?moldura=lenta`): duracoes do pulso multiplicadas
# para o print do runner pegar o Tween real no meio. Nunca liga em release.
var moldura_lenta: bool = false

# Aplica o pulso lento a partir do valor bruto do parametro e da flag de build.
func aplicar_moldura_lenta(raw: Variant, is_debug: bool) -> void:
	moldura_lenta = ModoMolduraLenta.decide(raw, is_debug)

# Modos de jogo: quando true, o registro GameModes expoe o 2o modo de teste (`teste`) alem do Classico.
# Ligado so em debug pelo parametro `?modos=teste` (decisor do seletor de debug); default false = release
# e qualquer build sem o parametro. Modo `teste` salvo lido com a flag desligada cai no Classico.
var modos_teste_habilitado: bool = false

# Espelho em memoria do "tutorial visto" (TutorialFlag.marcar): impede a aula de reaparecer na mesma sessao se a
# gravacao em disco falhar. Publico de proposito (seam de teste: before_each reseta).
var tutorial_visto_espelho: bool = false

# Seam `?tutorial=visto` (so smoke debug): a Stage desliga aula e dicas por esta flag propria, e nao pelo espelho (o
# espelho tambem liga em `TutorialFlag.marcar()`, mesmo com a escrita falhando). Ligada so por `aplicar_modo_tutorial`;
# nenhum evento a desliga no processo. Publico de proposito (seam de teste: before_each reseta).
var tutorial_forcado_visto: bool = false

# Tutorial forcado como visto (so smoke debug via `?tutorial=visto`): liga a flag do seam e o espelho em memoria (a aula
# nao reaparece), nunca grava o `.cfg`. Nunca liga em release.
func aplicar_modo_tutorial(raw: Variant, is_debug: bool) -> void:
	if ModoTutorialVisto.decide(raw, is_debug):
		tutorial_visto_espelho = true
		tutorial_forcado_visto = true

# Inicializa o gerador de números aleatórios e liga o recorde salvo ao ScoreKeeper
func _ready():
	aplicar_seed(SeedSource.decide(SeedSource.read_raw(), OS.is_debug_build()))
	aplicar_modo_sem_derrota(ModoSemDerrota.read_raw(), OS.is_debug_build())
	aplicar_modo_sem_rolagem(ModoSemRolagem.read_raw(), OS.is_debug_build())
	aplicar_modo_idle_parado(ModoIdleParado.read_raw(), OS.is_debug_build())
	aplicar_modo_dica(ModoDicaToque.read_raw(), OS.is_debug_build())
	aplicar_modo_tutorial(ModoTutorialVisto.read_raw(), OS.is_debug_build())
	aplicar_progresso_inicial(ModoProgressoInicial.read_raw(), OS.is_debug_build())
	aplicar_power_up_inicial(ModoPowerUpInicial.read_raw(), OS.is_debug_build())
	aplicar_cor_inicial(ModoCorInicial.read_raw(), OS.is_debug_build())
	aplicar_tempo_inicial(ModoTempoInicial.read_raw(), OS.is_debug_build())
	aplicar_dia_inicial(ModoDiaInicial.read_raw(), OS.is_debug_build())
	aplicar_moldura_fixa(ModoMolduraFixa.read_raw(), OS.is_debug_build())
	aplicar_moldura_lenta(ModoMolduraLenta.read_raw(), OS.is_debug_build())
	# Antes do store: o `teste` salvo so e lido como modo quando a flag de debug esta ligada.
	aplicar_modos_teste(GameModesDebug.read_raw(), OS.is_debug_build())
	_iniciar_keeper()
	usar_options_store(OptionsStore.new())
	# Depois do store: o modo forcado por `?toque=` (so smoke debug) vence o salvo, sem gravar.
	aplicar_modo_toque_inicial(ModoToqueInicial.read_raw(), OS.is_debug_build())

# Opcoes de audio: store publico de proposito (seam de teste; test/gut_pre_run.gd o troca por um de caminho temporario).
var opcoes: OptionsStore
var _volume_music: float = OptionsStore.DEFAULT_VOLUME
var _volume_sfx: float = OptionsStore.DEFAULT_VOLUME

# Define o store das opcoes, le os volumes salvos e aplica nos buses.
func usar_options_store(store: OptionsStore) -> void:
	opcoes = store
	# Modo salvo: ausente/invalido/desconhecido (ou `teste` sem a flag) = Classico. Nao grava.
	# So reaplica quando o modo lido difere do atual (reatribuir `pontuacao` e emitir o sinal a cada troca de store
	# descartaria um keeper atribuido de fora e avisaria sem mudanca).
	var lido: StringName = GameModes.de_id(store.load_value(MODO_SECTION, MODO_KEY, "")).id
	if lido != modo_jogo:
		_aplicar_modo(lido)
	_volume_music = store.load_music()
	_volume_sfx = store.load_sfx()
	_aplicar_bus("Music", _volume_music)
	_aplicar_bus("SFX", _volume_sfx)
	_touch_mode = TouchMode.de_valor(store.load_value(TouchMode.SECTION, TouchMode.KEY, TouchMode.SEM_VALOR))
	touch_mode_changed.emit(_touch_mode)
	_touch_sensibilidade = TouchTuning.sensibilidade_de_valor(
		store.load_value(
			TouchTuning.SENSIBILIDADE_SECTION,
			TouchTuning.SENSIBILIDADE_KEY,
			TouchTuning.SENSIBILIDADE_SEM_VALOR
		)
	)
	touch_sensibilidade_changed.emit(_touch_sensibilidade)

# Modo de toque (TouchMode): consultado por TouchControls; o sinal avisa a troca.
signal touch_mode_changed(modo: int)
var _touch_mode: TouchMode.Modo = TouchMode.padrao()

# Aplica o modo na hora; grava no store so com `persistir`.
func set_touch_mode(m: int, persistir: bool = true) -> void:
	_touch_mode = TouchMode.de_valor(m)
	if persistir:
		opcoes.save_value(TouchMode.SECTION, TouchMode.KEY, int(_touch_mode))
	touch_mode_changed.emit(_touch_mode)

func get_touch_mode() -> TouchMode.Modo:
	return _touch_mode

# Sensibilidade do modo A (TouchTuning): 1,0 = comportamento padrao; valor invalido cai no padrao. O sinal avisa a
# troca (a TouchControls reinjeta no esquema A).
signal touch_sensibilidade_changed(valor: float)
var _touch_sensibilidade: float = TouchTuning.SENSIBILIDADE_PADRAO

# Aplica a sensibilidade na hora; grava no store so com `persistir` (o slider das Opcoes aplica no arrasto sem gravar).
func set_touch_sensibilidade(v: float, persistir: bool = true) -> void:
	_touch_sensibilidade = TouchTuning.sensibilidade_de_valor(v)
	if persistir:
		opcoes.save_value(TouchTuning.SENSIBILIDADE_SECTION, TouchTuning.SENSIBILIDADE_KEY, _touch_sensibilidade)
	touch_sensibilidade_changed.emit(_touch_sensibilidade)

func get_touch_sensibilidade() -> float:
	return _touch_sensibilidade

# Grava no store a sensibilidade atual (ao soltar o slider, fechar as Opcoes ou sair do app), como `salvar_volumes`.
func salvar_sensibilidade() -> void:
	opcoes.save_value(TouchTuning.SENSIBILIDADE_SECTION, TouchTuning.SENSIBILIDADE_KEY, TouchTuning.sensibilidade_de_valor(_touch_sensibilidade))

# Aplica o modo forcado por `?toque=` (so smoke debug; release devolve SEM_FORCA). Nunca grava no store.
func aplicar_modo_toque_inicial(raw: Variant, is_debug: bool) -> void:
	var forcado := ModoToqueInicial.decide(raw, is_debug)
	if forcado != ModoToqueInicial.SEM_FORCA:
		set_touch_mode(forcado, false)

# Aplica no bus sempre; grava no store so com `persistir` (arrasto de slider aplica sem gravar e grava ao soltar).
func set_volume_music(v: float, persistir: bool = true) -> void:
	_volume_music = clampf(v, 0.0, 1.0)
	_aplicar_bus("Music", _volume_music)
	if persistir:
		opcoes.save_music(_volume_music)

func set_volume_sfx(v: float, persistir: bool = true) -> void:
	_volume_sfx = clampf(v, 0.0, 1.0)
	_aplicar_bus("SFX", _volume_sfx)
	if persistir:
		opcoes.save_sfx(_volume_sfx)

# Grava no store os dois volumes atuais.
func salvar_volumes() -> void:
	opcoes.save_music(_volume_music)
	opcoes.save_sfx(_volume_sfx)

func get_volume_music() -> float:
	return _volume_music

func get_volume_sfx() -> float:
	return _volume_sfx

# Aplica o volume linear no bus: dB pela conversao do store e mudo em 0.
func _aplicar_bus(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, OptionsStore.volume_linear_to_db(linear))
	AudioServer.set_bus_mute(idx, linear <= 0.0)

# f562 T5: emitido ao entrar na lista de plataformas ativas (a Stage liga o sinal `colapsou` aqui)
signal plataforma_adicionada(platform: Platform)

# Adiciona uma nova plataforma à lista de plataformas ativas
func add_platform(platform: Platform):
	platforms.append(platform)
	plataforma_adicionada.emit(platform)

# Notifica todas as plataformas sobre a mudança de cor do jogador
# Ativa/desativa colisão baseado na cor
func player_color_changed(player_color, actual_platform: Platform):
	cor_gecko = player_color
	for platform in platforms:
		if not is_instance_valid(platform):
			continue
		var p := platform as Platform
		if not p:
			continue
		# A plataforma do gecko fica travada (o ciclo de cor congela); as demais destravam e reavaliam a colisao
		p.definir_travada(platform == actual_platform)
		if platform != actual_platform:
			p.player_color_changed(player_color)

# Atualiza a plataforma atual quando o jogador muda de cor
func att_actual_platform(player_color, actual_platform):
	var platform_index = platforms.find(actual_platform, 0)
	if platform_index != -1 and is_instance_valid(platforms[platform_index]):
		platforms[platform_index].player_color_changed(player_color)

# Remove uma plataforma da lista (quando sai de tela)
func remove_platform(platform):
	var platform_index = platforms.find(platform, 0)
	if platform_index != -1:
		platforms.remove_at(platform_index)

# Define se o jogo foi iniciado
func set_iniciado(b: bool):
	iniciado = b

# Retorna se o jogo foi iniciado
func is_iniciado() -> bool:
	return iniciado

# Define a pontuação atual e atualiza o recorde se necessário
func set_score(score):
	pontuacao.set_score(score)

# Retorna a última pontuação obtida
func get_last_score() -> int:
	return pontuacao.last

# Retorna a melhor pontuação alcançada
func get_best_score() -> int:
	return pontuacao.best
