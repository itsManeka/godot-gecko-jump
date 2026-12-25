extends Node2D

# Script principal que gerencia o fluxo do jogo

# Pontuação atual (inicia em -1 para começar em 0 no primeiro ponto)
var points = -1
# Estado se o jogo foi iniciado
var started = false
# Espessura da faixa de derrota (abaixo da borda inferior visivel)
const CHECK_THICKNESS: float = 40.0
# Medidas do HUD (as de 360x640 do Stage.tscn); y do menu relativo ao topo da safe area
const HUD_RIGHT_MARGIN: float = 8.0
const HUD_TOP_MARGIN: float = 8.0
const POINTS_WIDTH: float = 160.0
const POINTS_HEIGHT: float = 48.0
# f528 T6 (D3): Play desabilitado com o texto do dia ("Ja jogado hoje", sem contagem regressiva), no estilo
# existente de Play desabilitado. O texto do dia usa a fonte 27 (TAMANHO_TEXTO de UiHelpers) e o botao alarga
# (MenuLayout.play estendido, 296x72) para caber. A geometria do menu inteiro vem de MenuLayout (spec 5.3).
const TEXTO_DIA_JA_JOGADO: String = "Já jogado hoje"
const TAMANHO_TEXTO_DIA: int = UiHelpers.TAMANHO_TEXTO
# Estilo do Button (nome do Godot) -> estado do kit (normal/apertado/desligado/foco)
const ESTADOS_KIT_DO_PLAY: Dictionary = {"normal": "normal", "hover": "normal", "pressed": "apertado", "disabled": "desligado", "focus": "foco"}
# Chaves do ctx do dia (f528 T6), citadas pela Stage e pela regra do Diario so via PartidaCtx
const CTX_DIA: String = PartidaCtx.DIA
const CTX_DIA_DA_STAGE: String = PartidaCtx.DIA_DA_STAGE
const CTX_STORE_DIARIO: String = PartidaCtx.STORE_DIARIO
# Curva de producao (estagios da dificuldade); o estado de cada partida e criado em _ready a partir dela
const CURVA_DIFICULDADE: DifficultyCurve = preload("res://ressources/curva_dificuldade.tres")
# f530 T4: script do Player (nao tem class_name), so para ler ESPERA_MAXIMA_S — a mesma espera maxima do
# sorteio de cor do pouso, agora tambem o fim da janela de chegada do campo `alvo` da ponte.
const SCRIPT_PLAYER := preload("res://scenes/Player.gd")
# Chaves do ctx da partida entregue as regras de modo (definidas em PartidaCtx; a Stage e as regras citam so a constante)
const CTX_PONTOS: String = PartidaCtx.PONTOS
const CTX_INICIADO: String = PartidaCtx.INICIADO
const CTX_TEMPO: String = PartidaCtx.TEMPO
# Disparado a cada inicio efetivo da partida (a guarda de started impede repeticao)
signal partida_iniciada
# f673 T3: o estado do resumo do envio ao ranking mudou (o overlay de derrota, quando aberto, relê estado e linhas)
signal resumo_derrota_mudou
# f673 T3 (D4): prazo so de apresentacao do `Enviando...`; passado, o resumo cai em `Na fila`. Nao cancela o envio.
const PRAZO_RESUMO_S: float = 10.0
# Curva desta Stage (seam de teste/medicao, setada ANTES do add_child); null = producao, atribuida em _ready
var curva_dificuldade: DifficultyCurve = null
# Bioma do ultimo aviso de subida (nasce no bioma do inicio da partida): o aviso so sai na troca de bioma
var _bioma_avisado: int = 0
# Fundo de gameplay (f559 T5, filho da Stage, criado em _ready)
var fundo: Fundo = null
# Nevoa reativa na base (f619 T2, filha da Stage, criada em _ready)
var nevoa: Nevoa = null
# Container dos efeitos one-shot (f748 T1, `EfeitoOneShot.disparar(efeitos, ...)`), criado em _ready
var efeitos: Node2D = null
# f769 T1: ultimo `running_platforms.position.y` do ScrollLevel ja repassado ao `efeitos` (NAN = ainda nao lido)
var _scroll_y_visto: float = NAN
# f748 T10: CanvasLayer do `recorde` (layer = DerrotaOverlay.CAMADA + 1), criada em _ready
var camada_recorde: CanvasLayer = null
# Fonte do sorteio de bioma do Zen (f559 T6): seam de teste, setada ANTES do add_child; null = o Fundo cria a propria
var fundo_rng: RandomNumberGenerator = null
# Camada de toque (filha da Stage, criada em _ready)
var touch_controls: TouchControls = null
# Botao de pausa por toque e overlay de pausa (filhos da Stage, criados em _ready)
var pause_botao: PauseBotao = null
# f754 T3: apresentacao da aula (pecas do passo ativo; `camada_aula` = CanvasLayer do HUD, criada em _ready) e a flag
# "ja visto" (store: Global.opcoes)
var camada_aula: CanvasLayer = null
var tutorial_aula: TutorialAula = null
var tutorial_flag: TutorialFlag = null
# Callable() -> bool que substitui DisplayServer.is_touchscreen_available() na decisao de abrir a aula e na variante da
# reabertura (teste)
var touchscreen_disponivel: Callable = Callable()
# f527 T6: recarga da cena pedida por Sair na pausa; f528 T5 tambem pela troca de modo que cruza a fronteira do
# Diario no menu (a fase de fundo muda de origem: dia x sorteio). Callable injetavel em teste: o GUT nao pode
# trocar a cena do proprio runner, entao registra o pedido; invalido (producao) recarrega.
var recarregar_cena: Callable = Callable()
var pause_overlay: PauseOverlay = null
var pause_state: PauseState = null
# f673 T5: overlay de derrota (layer 11, filho da Stage, criado em _ready); abre no fim da animacao de derrota
var derrota_overlay: DerrotaOverlay = null
# `Ver ranking` da derrota abre a tela no escopo do dia
const ESCOPO_RANKING_DERROTA: String = "daily"
# Uma saida do overlay por Stage: toque duplo antes da troca real de cena nao recarrega duas vezes
var _saida_derrota_pedida: bool = false
# Tela de Opcoes (filha da Stage, criada em _ready)
var options_screen: OptionsScreen = null
var privacidade_screen: PrivacidadeScreen = null
var apagar_dialogo: ApagarDadosDialogo = null
var apelido_dialogo: ApelidoDialogo = null
# f847 T9: tela de conta (camada 12), criada so ao abrir (nunca no boot nem na abertura do menu); `_bloqueio_codigo` = codigo do
# bloqueio que reteve o recorde desta partida (`ACCOUNT_REQUIRED`/`EMAIL_NOT_VERIFIED`/`NICKNAME_REQUIRED`) e `_origem_conta`
# = tela por baixo da conta (a que recebe `entrada_suspensa` enquanto a conta esta aberta)
enum OrigemConta { NENHUMA, PRIVACIDADE, RANKING, DERROTA }
# `_passo_antes_do_apelido`: a conta ja pode ter apelido (nenhum passo de conta antes do dialogo)
const PASSO_LIVRE: int = -1
var conta_tela: ContaTela = null
var _bloqueio_codigo: String = ""
var _origem_conta: int = OrigemConta.NENHUMA
# Botao Ranking do menu e tela de ranking (filhos da Stage, criados em _ready); a tela so abre com o jogo nao iniciado
var ranking_botao: RankingBotao = null
var ranking_tela: RankingTela = null
# Botao Opcoes do menu (filho da Stage, criado em _ready) e origem da tela aberta (menu x pausa)
var opcoes_botao: OpcoesBotao = null
var _opcoes_do_menu: bool = false
# Botao Modo do menu e tela Modos (filhos da Stage, criados em _ready); exclusivos com a tela de Opcoes
var modo_botao: ModoBotao = null
var modos_screen: ModosScreen = null
# `jump` segurado ao fechar a tela Modos (Espaco = ui_accept = jump): nao inicia a partida ate soltar
var _aguardar_soltar_jump: bool = false
# Valor de power_ups_habilitados antes da regra do modo (a troca de modo no menu reavalia a partir dele)
var _power_ups_base: bool = true
# Safe area (coordenadas logicas) da ultima apply_layout; usada pelo HUD (T4)
var safe_area: Rect2 = Rect2()
# Tamanho visivel da ultima apply_layout (f526 T5): area de candidatura do reaparecimento da Segunda chance
var _tamanho_visivel: Vector2 = Vector2(360.0, 640.0)
# Ultimo estado montado para a ponte do smoke (ver GameState); lido pelos testes sem JavaScriptBridge
var ultimo_estado: Dictionary = {}
# Dificuldade da partida (DifficultyState): nasce em _ready, zera a cada Stage nova (reload da cena). Consumidores leem o snapshot
var dificuldade: DifficultyState = null
# Estado de power-up da partida (PowerUpState): membro da Stage, nunca de Global; nasce zerado em cada
# Stage nova (o reload da cena em _recarregar_cena_real recria tudo) e recebe tick junto da dificuldade
var power_up_estado: PowerUpState = null
# f774 T5: efeito visual do power-up temporizado (pocao = Camaleao, relogio = Desacelera): estado derivado de `power_up_estado`,
# emissor dos brilhos da pocao e a cor (Enums.COLOR) so visual hoje aplicada ao gecko (-1 = nenhuma; evita reaplicar por frame)
var efeito_visual: PowerUpEfeitoVisual = null
var pocao_brilhos: PocaoBrilhos = null
var _cor_visual_aplicada: int = -1
# Gancho para os modos (f524): falso = nenhuma plataforma nasce com icone e a coleta e ignorada.
# Padrao true; nenhum modo muda nesta feature (so o gancho).
var power_ups_habilitados: bool = true
# Regra do modo de jogo da partida (hook f523): lida de Global.modo_jogo em _ready quando o chamador nao a setou.
# Seam de teste/modos: setar ANTES do add_child (o _ready le `power_ups_habilitados()` da regra antes da copia ao ScrollLevel).
var regra: GameModeRule = null
# Ultima plataforma pisada (a do ultimo ponto); pode ser liberada (checar is_instance_valid antes de ler). f527 T4
var _ultima_plataforma: Node2D = null
# Faixa de HUD da duracao do power-up (filha da Stage, criada em _ready)
var power_up_hud: PowerUpHud = null
# Valor anterior do espelho de cor livre (f522 T3): a borda — ativacao/expiracao do Camaleao — forca a
# reavaliacao da colisao de todas as plataformas no mesmo frame (ver _physics_process).
var _cor_livre_anterior: bool = false
# Seed da partida (int ou null) repassada ao ScrollLevel em _enter_tree (f517 T4): setada pelo chamador antes do add_child
var semente_partida: Variant = null
# Dia UTC usado como seed desta Stage (f528 T5, D2a): guardado em _enter_tree quando a regra do modo persistido
# pede a seed do dia (Diario); DIA_INVALIDO (-1) = relogio invalido ou modo sem seed do dia — a sentinela nunca
# vira seed (o validador devolve null). O bloqueio/gasto da tentativa e o reload da virada (T6) leem daqui.
var _dia_da_stage: int = DiaUtc.DIA_INVALIDO
# f528 T6: store do Desafio diario desta Stage (so no Diario): a tentativa e o resultado do dia passam por
# ele — nunca pelo best_score_* do modo. Nasce no _ready (uma leitura por Stage; o reload da cena re-le o
# disco, entao o estado de outra Stage/sessao chega) e entra no ctx para a regra consultar a tentativa.
var _store_diario: DesafioDiarioStore = null
# f528 T6 (D3): rotulo original do Play e o estado do dia avaliado na UI (decide largura/texto no layout)
var _texto_play_original: String = ""
var _ui_dia_bloqueada: bool = false
# Estagio da dificuldade na ultima publicacao da ponte; mudanca por tempo republica 1x (ver _physics_process)
var _estagio_publicado: int = 0
# Moldura de aviso de subida de estagio (filha da Stage, criada em _ready) e o `aviso` da ultima publicacao da ponte
var level_up_frame: LevelUpFrame = null
var _aviso_publicado: bool = false
# Alpha da moldura na ultima publicacao (arredondado a 0,01): durante o pulso republica a cada mudanca (prova do smoke)
var _alpha_publicado: float = 0.0
# Par arredondado de player.x/y na ultima publicacao da ponte
var _posicao_publicada: Vector2i = Vector2i.ZERO
# f726 T1: `player.pulos` da ultima publicacao; a decolagem republica 1x mesmo sem outra mudanca
var _pulos_publicado: int = 0
# `player.dx` (inteiro) da ultima publicacao
var _dx_publicado: int = 0
# Campo `powerup` (ativo, restante em segundos inteiros, carga) da ultima publicacao: a mudanca de segundo republica 1x
var _powerup_publicado: Dictionary = {}
# Relogio restante (inteiro, segundos para cima) da ultima publicacao (f524 T5): a mudanca de segundo republica 1x
var _relogio_publicado: int = 0
# f530 T4: campo `alvo` ({alinhado, dx}) da ultima publicacao: a movel da linha de cima anda sem mover o gecko,
# entao a mudanca do par tem gatilho proprio junto do de posicao (ver _physics_process), nunca por frame
var _alvo_publicado: Dictionary = {"alinhado": false, "dx": 0}
# f563 T9: campo `musica` ({estagio, atenuado}) da ultima publicacao; a troca de clipe por estagio republica 1x
var _musica_publicada: Dictionary = {"estagio": 0, "atenuado": false}
# Correcao f530: o campo `alvo` so e calculado (varredura de Global.platforms) quando a ponte publica de fato (web
# debug, o mesmo decisor de GameState.publish); release/headless/desktop ficam no padrao sem varrer plataformas
var _alvo_ativo: bool = GameState.deve_publicar(OS.has_feature("web"), OS.is_debug_build())
# y do limite de topo da camera (fracao da altura visivel em CameraFollow); recalculado a cada apply_layout
var _limite_camera: float = 0.0
# Relogio da partida em segundos (f524 T3): membro da Stage (nunca da regra, que e instancia reusada); nasce em 0 a cada
# Stage nova. So corre com a partida iniciada, no delta da fisica (pausa congela a arvore; power-up nao o escala).
var tempo_partida: float = 0.0
# Registro local de partidas. Seam de teste: setado ANTES do fim da partida; null = o store do caminho padrao
var registro_partidas: RegistroPartidas = null
# So build debug grava (o publicado nao toca o arquivo: gravar cheio custa o quadro da derrota) e so ele alimenta o
# observador (`_observar_partida`). Seam de teste
var registra_partidas: bool = OS.is_debug_build()
# Acompanha estagios e mecanicas desta partida (criado em _ready com a curva da Stage)
var observador: ObservadorPartida = null
# Partida em que a aula rodou fica fora do registro inteira, mesmo que a aula termine e o jogo siga
var _partida_com_aula: bool = false
# 1 gravacao por partida (cada Stage e uma partida)
var _partida_registrada: bool = false
# f670 T6: melhores de periodo do ranking (dia/semana por modo). Seam de teste: setado ANTES do fim da partida; null =
# o store do caminho padrao, criado na 1a consulta da Stage (uma leitura por Stage).
var recorde_periodo: RecordePeriodoStore = null
# f670 T6: unix (float) das chaves de dia/semana do ranking. Seam de teste; invalido = Global.relogio_do_dia() e, sem
# ele, o relogio do sistema.
var relogio_ranking: Callable = Callable()
# f673 T3: resumo do envio da partida para o overlay de derrota (em memoria; a Stage e recarregada, nada persiste).
# `_decisao_ranking` = ultima decisao de `PoliticaEnvioRanking` ({enviar, motivo}); `_resumo_escuta` = ainda aceita o
# sinal de envio (so depois do disparo desta partida, ate o 1o sinal valido); `_resumo_espera_s` = prazo de apresentacao.
var _decisao_ranking: Dictionary = {}
var _resumo_estado: int = RankingResumoDerrota.Estado.OCULTO
var _resumo_modo: String = ""
var _resumo_escuta: bool = false
# f693 T2b: id do envio DESTA partida (`enviar_partida_sem_esperar`; 0 = nenhum). O resumo so aceita o sinal desse id:
# SENT/DROPPED de item antigo da fila (flush do `_ligar`) nao leva o id e nunca fecha o resumo.
var _id_envio_ranking: int = 0
var _resumo_espera_s: float = 0.0
# f748 T10: melhor geral lido por `_registrar_no_ranking` ANTES de `Global.set_score` (base da deteccao de recorde novo)
var _melhor_geral_antes: int = 0
# f748 T10 corr1: recorde novo decidido na queda (`_encerrar_partida`) e disparado so ao abrir a placa da derrota
# (`_abrir_derrota_overlay`), que consome o campo. Zerado em `_recarregar_stage` (todo reinicio) e por padrao em cada Stage nova.
var _recorde_novo_pendente: bool = false
# f673 T3b: posicao `#N hoje` do jogador (0 = sem numero) e se a consulta `get_my_rank` ainda e aguardada. So o ENVIADO usa.
var _resumo_posicao: int = 0
var _posicao_espera: bool = false

# f753 T5: barramento dos eventos do tutorial (ADR 0019). A Stage o cria e entrega ao Player; o runner (T6) escuta `evento`.
var tutorial_eventos: TutorialEventos = TutorialEventos.new()
# f753 T5: partida em modo aula (a T6 liga ao abrir a aula); so ela emite `aula_comeca` ao iniciar
var aula_ativa: bool = false
# f753 T5: `pontuou_3` sai no 3o pouso seguido com o scroll andando; a queda zera a sequencia
const POUSOS_PARA_PONTUOU_3: int = 3
var _pousos_seguidos: int = 0
# f753 T6: runner da aula (`primeira_partida`, guiado), ADR 0019. O runner consome o barramento; a apresentacao da aula
# (f754 T3) e `tutorial_aula`.
const AULA_NOME: String = "primeira_partida"
# f776 T5: roteiro da aula sem toque (teclado: setas e ESPACO); mesmos ids de passo e eventos
const AULA_NOME_TECLADO: String = "primeira_partida_teclado"
# f776 T5: roteiro da aula aberta nesta partida ("" = nenhuma)
var aula_nome: String = ""
# f754 T3: tempo (s) em que o `check` fica sobre o gecko ao concluir um passo, antes de trocar o palco e as pecas pelas do
# passo seguinte (a Stage conta pelo `_process`: a pausa congela)
const DURACAO_CHECK_S: float = 0.8
# Ids dos passos da aula (`assets/tutorial/primeira_partida.json`) que concluem em `pousou_na_cor` na plataforma-alvo;
# nesses, voltar a plataforma de partida (base do palco) nao conclui
const PASSOS_SEM_POUSO_NA_BASE: Array[String] = ["cor", "troca", "muda_cor", "pisca"]
# f756 #67: passos que concluem em `pousou_na_cor` so no pouso em certas plataformas do palco (guarda `Player.so_pousou_na_cor_em`):
# `racha` na ultima plataforma de `alvos` (a `proxima`); `subir` em qualquer plataforma da linha de cima do palco
const PASSOS_POUSO_NO_ULTIMO_ALVO: Array[String] = ["racha"]
const PASSOS_POUSO_NA_LINHA_DE_CIMA: Array[String] = ["subir"]
# f756 #67 corr4: nestes passos a seta aponta, na linha acima da plataforma pousada, a de cor igual a do gecko (`alvos` = fallback por linha)
const PASSOS_SETA_SEGUE_A_COR: Array[String] = ["subir"]
# Passos cuja queda, depois de a racha quebrar (ou comecar a quebrar), remonta o palco do passo (racha inteira de novo)
const PASSOS_QUE_REMONTAM_COM_A_RACHA_CAIDA: Array[String] = ["racha"]
# Indice, em `alvos` do passo, do alvo para o qual a seta aponta (anda a cada pouso no alvo atual; volta ao cair)
var _alvo_da_seta: int = 0
# Id da plataforma que a seta aponta nos passos de PASSOS_SETA_SEGUE_A_COR ("" = ainda nao calculado: vale a linha 1)
var _seta_da_cor: String = ""
# Aula com apresentacao na tela (verdadeiro do 1o passo montado ate a conclusao, o Pular, a falha ou a derrota). Um
# predicado so para zonas mortas, HUD de power-up e ponte: a pausa esconde a apresentacao mas a aula segue aberta.
var _aula_aberta: bool = false
# Id do passo montado na tela (palco e pecas) e o relogio restante do `check` (> 0 = passo concluido, troca pendente)
var _passo_da_aula: String = ""
var _check_restante: float = 0.0
# f754 T3 corr1: o ultimo passo concluiu e o `check` dele esta na tela; so quando o relogio vence a aula fecha (visto + mundo)
var _aula_concluindo: bool = false
var _runner_aula: TutorialRunner = null
# Regra do modo guardada enquanto a aula usa a do Zen (null = a regra vigente e a do modo)
var _regra_do_modo: GameModeRule = null
# "Ver tutorial" das Opcoes pede a aula nesta partida, mesmo com `tutorial/visto` gravado, em qualquer modo e sem touchscreen
# (f754 T6, D6). Na Stage recarregada vem de `Global.aula_ao_nascer`, consumida no `_ready`.
var _aula_reaberta: bool = false
# f754 T6 (C1860): a aula reaberta em Zen/Tempo/Diario roda como Classico so nessa partida (a Stage nasceu com a regra do
# Classico; o modo salvo em `Global` nao muda). Partida emprestada nao grava recorde, resultado do dia nem ranking do modo salvo.
var _partida_emprestada: bool = false

# f754 T20 (D5): palco da aula, isolado do gerador. `montar_palco` suspende o mundo real (ScrollLevel + Global.platforms),
# instancia as plataformas dos descritores de `TutorialPalco` num no proprio (`PalcoAula`, filho da Stage) e posiciona o
# gecko; `restaurar_mundo` devolve tudo como estava. A aula so liga isto na T3.
const PALCO_NO: String = PalcoDaAula.NO
const ATRASO_RACHA_PALCO_S: float = PalcoDaAula.ATRASO_RACHA_S
const PERIODO_CICLO_PALCO_S: float = PalcoDaAula.PERIODO_CICLO_S
const DURACAO_VISIVEL_PALCO_S: float = PalcoDaAula.DURACAO_VISIVEL_S
const DURACAO_INVISIVEL_PALCO_S: float = PalcoDaAula.DURACAO_INVISIVEL_S
const AVISO_PISCA_PALCO_S: float = PalcoDaAula.AVISO_PISCA_S
const FASE_PISCA_PALCO_S: float = PalcoDaAula.FASE_PISCA_S
# f769 T7: o palco (estado e montagem) vive em `PalcoDaAula`; a Stage guarda a API publica e estas leituras
var _palco_aula: PalcoDaAula = PalcoDaAula.new(self)
# Mundo real suspenso = ha palco (a camera, a guarda de scroll do `pontuou_3` e os pontos da aula leem este flag)
var _mundo_suspenso: bool:
	get:
		return _palco_aula.suspenso
# Plataforma sob o gecko no palco (alvo da queda)
var _palco_base: Platform:
	get:
		return _palco_aula.base
# Estado do mundo no instante da suspensao (plataformas, gecko, pontos, ultima plataforma pisada)
var _mundo_salvo: Dictionary:
	get:
		return _palco_aula.mundo_salvo

# f751 T7: y de repouso do `Pontos` (o do ultimo layout) e o pop em curso (null = nenhum)
var _pontos_y_repouso: float = 0.0
var _pop_pontos_tween: Tween = null
# Auxiliar do aperta/solta do Play (`_criar_rotulo_mov_play`) e o deslocamento do rotulo ja aplicado as peles
var _play_mov: Control = null

# Referencias aos nós da interface e jogo
@onready var animation = $AnimationPlayer
@onready var logo: TextureRect = $CanvasLayer/Logo
@onready var pointslabel = $CanvasLayer/Pontos
@onready var player = $Node2D/Player
@onready var playbutton = $CanvasLayer/Play
@onready var lastscore = $CanvasLayer/Last
@onready var bestscore = $CanvasLayer/Best
@onready var faixaplacar: Panel = $CanvasLayer/FaixaPlacar
@onready var loseaudio = $LoseAudio
# f562 T3: cue do pouso que pontua (sem tipo: o teste troca por um espiao)
@onready var landpointaudio = $LandPointAudio
# f562 T4: cue do aviso de subida de estagio (sem tipo: o teste troca por um espiao)
@onready var stageupaudio = $StageUpAudio
# f562 T5 (D5): cue do colapso de plataforma (sem tipo: o teste troca por um espiao); vive na Stage para sobreviver
# a plataforma, que se libera no colapso
@onready var platformbreakaudio = $PlatformBreakAudio
# f562 T6: cues de power-up (coleta, expiracao do temporizado, resgate da Segunda chance); sem tipo: o teste troca por espiao
@onready var powerupcollectaudio = $PowerUpCollectAudio
@onready var powerupexpireaudio = $PowerUpExpireAudio
@onready var secondchancesaveaudio = $SecondChanceSaveAudio
# f562 T3 (D4): atenuacao do land_point quando o mesmo pouso coletou um power-up (cue de menor prioridade, -6 dB)
const LAND_POINT_ATENUADO_DB: float = -6.0
# f562 T3 (D4): o pouso em curso coletou um power-up (a coleta e emitida antes do ponto); consumida em add_point
var _coleta_no_pouso: bool = false
# f562 T3: cooldown de 40 ms do land_point; relogio em ms injetavel (teste), invalido = Time.get_ticks_msec()
const LAND_POINT_COOLDOWN_MS: int = 40
const LAND_POINT_SEM_PLAY_MS: int = -1000000
var relogio_ms: Callable = Callable()
var _ultimo_land_point_ms: int = LAND_POINT_SEM_PLAY_MS

# Repassa a seed da partida ao ScrollLevel em _enter_tree (f517 T4, D1): roda antes do _ready de qualquer filho,
# entao as linhas do .tscn ja recebem os rngs no _enter_tree do ScrollLevel. Quem seta semente_partida e o chamador,
# ANTES do add_child (nenhum chamador de producao seta); a seed passa por SeedPartida.validar (f528 T1): valor
# invalido vira null (sem seed), nunca chega ao ScrollLevel como String/float/negativo. f528 T5 (D2a): sem
# semente_partida, o modo persistido em Global decide — usa_seed_do_dia() (Diario) atribui o dia UTC vigente como
# seed e guarda o dia usado em _dia_da_stage; quem setou antes do add_child (teste, debug) vence o dia; modo sem
# seed do dia segue sorteado como hoje. O Diario nunca toca Global.aplicar_seed.
func _enter_tree() -> void:
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level == null:
		return
	if semente_partida != null:
		scroll_level.semente = SeedPartida.validar(semente_partida)
		return
	# f754 T6: partida emprestada do Classico (Ver tutorial em Zen/Tempo/Diario) nao usa a seed do dia
	if (Global.aula_ao_nascer and not _modo_com_aula()) or not GameModes.de_id(Global.get_modo_jogo()).regra.usa_seed_do_dia():
		scroll_level.semente = null
		return
	var dia: int = _dia_utc_atual()
	_dia_da_stage = dia
	scroll_level.semente = SeedPartida.validar(dia)


# Dia UTC vigente pelo relogio do dia (f528 T5): Global.relogio_do_dia e o ponto de injecao do DiaUtc — os smokes
# debug (`?dia=`) e os testes injetam ANTES do add_child; sem injecao vale o relogio do sistema. Lido a cada
# chamada (nao cacheia), como limite_tempo_s. Relogio invalido devolve a sentinela, que nunca vira seed.
func _dia_utc_atual() -> int:
	return DiaUtc.new(Global.relogio_do_dia()).dia_atual()

# Ao sair da arvore (troca de cena): a flag de cor livre e espelho deste no, nao estado global — a Stage
# seguinte nao herda o efeito de uma partida que ja acabou (mesmo padrao do Player com Global.cor_gecko)
func _exit_tree() -> void:
	Global.cor_livre = false
	if Global.plataforma_adicionada.is_connected(_conectar_plataforma):
		Global.plataforma_adicionada.disconnect(_conectar_plataforma)
	if RankingService.dados_apagados.is_connected(_on_dados_apagados):
		RankingService.dados_apagados.disconnect(_on_dados_apagados)
	if RankingService.apelido_alterado.is_connected(_on_apelido_alterado):
		RankingService.apelido_alterado.disconnect(_on_apelido_alterado)
	if RankingService.envio_da_partida_concluido.is_connected(_on_envio_da_partida_concluido):
		RankingService.envio_da_partida_concluido.disconnect(_on_envio_da_partida_concluido)
	if RankingService.posicao_obtida.is_connected(_on_posicao_obtida):
		RankingService.posicao_obtida.disconnect(_on_posicao_obtida)
	if RankingService.envio_bloqueado.is_connected(_on_envio_bloqueado):
		RankingService.envio_bloqueado.disconnect(_on_envio_bloqueado)
	if RankingService.envio_concluido.is_connected(_on_envio_concluido_retido):
		RankingService.envio_concluido.disconnect(_on_envio_concluido_retido)
	if RankingService.conta_alterada.is_connected(_on_conta_alterada):
		RankingService.conta_alterada.disconnect(_on_conta_alterada)

# Inicializa a tela do jogo
func _ready():
	# Avanco da camera do topo (issue #46) roda depois do Player: mesma prioridade 0 da arvore (Stage vem antes dos
	# filhos), entao a Stage precisa de prioridade 1 de physics para ler o y do gecko ja movido neste frame
	process_physics_priority = 1

	# f754 T6: "Ver tutorial" pela pausa (ou do menu em modo sem aula) recarregou a Stage pedindo a aula; flag consumida uma vez
	_aula_reaberta = Global.aula_ao_nascer
	Global.aula_ao_nascer = false

	# f562 T5: plataformas que nascem depois (sinal) e as ja presentes agora (uma vez)
	Global.plataforma_adicionada.connect(_conectar_plataforma)
	for plataforma in Global.platforms:
		_conectar_plataforma(plataforma)

	# Atualiza displays de pontuação
	lastscore.text = "Última pontuação: " + str(Global.get_last_score())
	bestscore.text = "Melhor pontuação: " + str(Global.get_best_score())

	# Configura estado inicial
	Global.set_iniciado(false)
	_aplicar_pele_do_menu()
	_aplicar_estilo_pontos()
	_aplicar_visibilidade_pontos()
	if regra == null:
		if _aula_reaberta and not _modo_com_aula():
			_partida_emprestada = true
			regra = GameModes.de_id(GameModes.ID_CLASSICO).regra
		else:
			regra = GameModes.de_id(Global.get_modo_jogo()).regra
	# f528 T6: store do dia quando o modo pede (Diario) e o rotulo original do Play para a UI do dia restaurar
	_store_do_dia()
	_texto_play_original = texto_play()
	# O gancho so desliga: quem setou `power_ups_habilitados = false` antes do add_child continua valendo
	_power_ups_base = power_ups_habilitados
	power_ups_habilitados = power_ups_habilitados and regra.power_ups_habilitados()
	if curva_dificuldade == null:
		curva_dificuldade = CURVA_DIFICULDADE
	dificuldade = DifficultyState.new(curva_dificuldade)
	observador = ObservadorPartida.new(curva_dificuldade)
	# Estado de power-up zerado a cada Stage nova (ativo e carga vazios; nunca em Global)
	power_up_estado = PowerUpState.new()
	efeito_visual = PowerUpEfeitoVisual.new(power_up_estado)
	pocao_brilhos = PocaoBrilhos.new()
	# f562 T6 (D2): cue da expiracao ligado ao sinal do estado (nunca varrendo por tick)
	power_up_estado.expirou.connect(_on_power_up_expirou)
	# Progresso inicial de debug (?progresso=, 0.0 fora do web debug): a partida ja nasce nesse ponto da curva
	dificuldade.progresso_inicial = Global.progresso_inicial
	_bioma_avisado = dificuldade.bioma()
	# Linhas do .tscn e as de ScrollLevel._ready ja nasceram (estagio 0); as novas recebem o estado
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level != null:
		scroll_level.dificuldade = dificuldade
		# Estado de power-up injetado no mesmo padrao da dificuldade (f522 T1: ponto de efeito; o consumo
		# do fator de scroll e da feature do Desacelera, T4)
		scroll_level.power_up_estado = power_up_estado
		# Gancho dos modos: copiado UMA vez aqui (_ready); o modo (f524) deve setar `power_ups_habilitados`
		# na Stage antes do add_child, mudar depois do _ready nao chega as linhas
		scroll_level.power_ups_habilitados = power_ups_habilitados
	# O Player le o scroll vigente da mesma dificuldade para prever a cor da janela de chegada
	player.dificuldade = dificuldade
	_aplicar_fator_scroll_forcado()
	_aplicar_visibilidade_recorde(true)
	player.power_up_estado = power_up_estado
	# f756 T8 corr9: o pouso inicial (points < 0, ver add_point) e isento da guarda de pouso em outra cor do Player
	player.pouso_inicial_aberto = func() -> bool: return points < 0
	player.visible = false
	player.add_point.connect(_on_player_add_point)
	player.power_up_coletado.connect(_coletar_power_up)
	partida_iniciada.connect(_ativar_power_up_inicial)
	_publicar_estado(GameState.STATE_MENU, true)
	# f526 T5: o sinal da linha de derrota dispara durante o flush de queries da fisica; o resgate da
	# Segunda chance reavalia colisao de plataformas (T4) e isso so e licito fora do flush. Conectado
	# diferido o handler roda no fim do mesmo frame (o padrao do call_deferred do lose_game); derrota e
	# resgate seguem atomicos no handler e nada muda para quem chama o metodo direto.
	var check: Area2D = $CheckPlayer as Area2D
	var ao_sair_da_faixa := Callable(self, "_on_CheckPlayer_body_exited")
	if check.body_exited.is_connected(ao_sair_da_faixa):
		check.body_exited.disconnect(ao_sair_da_faixa)
	check.body_exited.connect(ao_sair_da_faixa, CONNECT_DEFERRED)

	# Fundo (CanvasLayer layer -1: abaixo do jogo, do level_up_frame e do HUD); le o delta de position_scrolled
	fundo = Fundo.new()
	fundo.scroll_level = scroll_level
	# Bioma: estagio da dificuldade (inclui ?progresso=) ou, no Zen, 1 sorteado na partida (f559 T6)
	fundo.dificuldade = dificuldade
	fundo.sorteia_bioma = regra is ZenRule
	fundo.rng = fundo_rng
	add_child(fundo)
	# Musica (autoload): a Stage nova nasce no menu em e0 e sem a atenuacao da pausa (a que sobrou de um Sair ou de um
	# reload). A faixa vigente continua tocando; so a troca de clipe e o volume mudam.
	MusicManager.definir_estagio(0)
	MusicManager.definir_pausado(false)
	# f563 T9: o estado do menu ja foi publicado acima; repete com a musica zerada (sem herdar a da Stage anterior)
	_republicar_estado()
	# Nevoa reativa na base (f619 T2/T6, CanvasLayer na layer do fundo): logo depois dele, entao acima do fundo e abaixo
	# do mundo (plataformas, gecko), da dica, da moldura, do HUD e da pausa; visibilidade lida de Global (Zen e
	# sem_derrota ocultam), reavaliada em _mostrar_menu(true)
	nevoa = Nevoa.new()
	nevoa.jogador = player
	nevoa.fundo = fundo
	add_child(nevoa)
	# Container dos efeitos one-shot (f748 T1): no mundo da Stage, abaixo da UI; nunca filho do Player/Platform
	efeitos = Node2D.new()
	efeitos.name = "Efeitos"
	add_child(efeitos)
	# Ponto de partida da rolagem lido ja aqui (o ScrollLevel, filho, esta pronto): o 1o delta nao se perde
	if scroll_level != null and scroll_level.running_platforms != null:
		_scroll_y_visto = scroll_level.running_platforms.position.y
	player.efeitos = efeitos
	player.tutorial_eventos = tutorial_eventos
	tutorial_eventos.evento.connect(_on_tutorial_evento)
	# f748 T10: camada propria do `recorde`, acima do overlay de derrota (veu e placa); coordenada de tela
	camada_recorde = CanvasLayer.new()
	camada_recorde.name = "CamadaRecorde"
	camada_recorde.layer = DerrotaOverlay.CAMADA + 1
	add_child(camada_recorde)
	# Camada de toque de um polegar (criada por codigo; inerte fora de partida em curso)
	touch_controls = TouchControls.new()
	touch_controls.player = player
	add_child(touch_controls)
	# Moldura de subida de estagio (CanvasLayer 0: acima do jogo, abaixo do HUD layer 1 e da pausa layer 10); nasce apagada.
	# Pausavel (herda o modo da Stage): pausar a arvore congela o pulso.
	level_up_frame = LevelUpFrame.new()
	level_up_frame.fixa = Global.moldura_fixa
	level_up_frame.lenta = Global.moldura_lenta
	add_child(level_up_frame)
	dificuldade.estagio_mudou.connect(_on_estagio_mudou)
	# Apresentacao da aula: depois da camada de toque e antes do botao de pausa (abaixo dele no z-order), na camada do HUD. So
	# o Pular recebe toque. Pular ou o ultimo passo concluem a aula e gravam a flag; derrota antes disso nao grava (a aula
	# some com a cena e volta na partida seguinte).
	tutorial_flag = TutorialFlag.new(Global.opcoes)
	camada_aula = CanvasLayer.new()
	camada_aula.name = "CamadaAula"
	camada_aula.layer = 1
	tutorial_aula = TutorialAula.new()
	tutorial_aula.visible = false
	tutorial_aula.pular_pressionado.connect(_pular_aula)
	camada_aula.add_child(tutorial_aula)
	add_child(camada_aula)
	# Faixa de HUD da duracao do power-up (layer do HUD): so le o estado da partida e se a aula esta aberta
	power_up_hud = PowerUpHud.new()
	power_up_hud.estado = power_up_estado
	power_up_hud.aula_aberta = aula_aberta
	power_up_hud.fonte_relogio = _relogio_para_hud
	add_child(power_up_hud)
	# Botao e overlay de pausa: filhos depois de touch_controls (o _input chega a eles antes). So o overlay
	# e ALWAYS (retoma com a arvore pausada); a Stage segue pausavel.
	pause_botao = PauseBotao.new()
	pause_botao.player = player
	pause_botao.pausar_pedido.connect(_pausar)
	add_child(pause_botao)
	pause_overlay = PauseOverlay.new()
	pause_overlay.retomar.connect(_retomar)
	pause_overlay.opcoes.connect(_abrir_opcoes_da_pausa)
	pause_overlay.sair.connect(_sair_da_pausa)
	pause_overlay.reiniciar.connect(_reiniciar_da_pausa)
	add_child(pause_overlay)
	# Overlay de derrota (layer 11): so abre em _on_animacao_derrota_terminou; as 3 saidas recarregam a Stage
	derrota_overlay = DerrotaOverlay.new()
	derrota_overlay.jogar_de_novo.connect(_jogar_de_novo_da_derrota)
	derrota_overlay.ver_ranking.connect(_ver_ranking_da_derrota)
	derrota_overlay.menu.connect(_menu_da_derrota)
	derrota_overlay.conta_pedida.connect(_conta_do_bloqueio)
	add_child(derrota_overlay)
	resumo_derrota_mudou.connect(_atualizar_resumo_do_overlay)
	# Botao Opcoes do menu: filho da Stage, entao o toque nele e consumido antes do _input da Stage (nao inicia a partida)
	opcoes_botao = OpcoesBotao.new()
	opcoes_botao.acionado.connect(_abrir_opcoes_do_menu)
	add_child(opcoes_botao)
	# Botao Modo e tela Modos: depois do botao Opcoes e antes da tela de Opcoes/revisao; o toque neles e consumido antes
	# do _input da Stage (nao inicia a partida) e o toque no Play, fora dos retangulos, segue para a Stage
	modo_botao = ModoBotao.new()
	modo_botao.acionado.connect(_abrir_modos_do_menu)
	# Ordem visual e do foco: Modo, Play, Opcoes. O foco nasce no Play: ui_up leva ao Modo, ui_down leva ao Opcoes, e cada
	# um devolve o foco ao Play na tecla oposta
	# Ranking entra na ordem depois do Opcoes (Modo, Play, Opcoes, Ranking): o foco do Ranking tambem e "alheio" aos outros
	ranking_botao = RankingBotao.new()
	ranking_botao.acionado.connect(_abrir_ranking_do_menu)
	modo_botao.foco_alheio = func() -> bool: return opcoes_botao.tem_foco() or ranking_botao.tem_foco()
	opcoes_botao.foco_alheio = func() -> bool: return modo_botao.tem_foco() or ranking_botao.tem_foco()
	opcoes_botao.foco_adiante.connect(func() -> void: ranking_botao.focar(true))
	ranking_botao.foco_voltou.connect(func() -> void: opcoes_botao.focar(true))
	ranking_botao.foco_por_tecla.connect(_aguardar_soltar_seta)
	add_child(ranking_botao)
	# A seta para cima (ui_up) tambem e `jump`: o ui_up que leva o foco ao Modo nao inicia a partida ate soltar a tecla
	# (o mesmo vale para o ui_up que devolve o foco do Opcoes ao Play e para o ui_up com o foco no Modo)
	modo_botao.foco_por_tecla.connect(_aguardar_soltar_seta)
	opcoes_botao.foco_por_tecla.connect(_aguardar_soltar_seta)
	add_child(modo_botao)
	modo_botao.definir_modo(GameModes.de_id(Global.get_modo_jogo()))
	# Rotulo de Modo/Opcoes/Ranking assenta `rotulo_sobe` px acima em repouso (f751 T2); o apertado desce `rotulo_desce`
	for botao_do_menu in [modo_botao._rotulo, opcoes_botao._rotulo, ranking_botao._rotulo]:
		UiHelpers.repouso_com_sobe(botao_do_menu as Control, "botao")
	modos_screen = ModosScreen.new()
	modos_screen.fechado.connect(_fechar_modos)
	add_child(modos_screen)
	# Tela de Opcoes (ALWAYS, camada acima do overlay): Voltar devolve ao overlay (pausa) ou ao menu
	options_screen = OptionsScreen.new()
	options_screen.voltar.connect(_voltar_opcoes)
	options_screen.ver_tutorial.connect(_ver_tutorial)
	options_screen.privacidade.connect(_abrir_privacidade)
	add_child(options_screen)
	# Subtela Privacidade (camada 12) e dialogo de apagar (camada 13), ALWAYS: Privacidade fecha as Opcoes e abre a
	# subtela; Voltar devolve as Opcoes com foco em Privacidade
	privacidade_screen = PrivacidadeScreen.new()
	privacidade_screen.voltar.connect(_voltar_privacidade)
	privacidade_screen.apagar_pedido.connect(_abrir_apagar_dados)
	privacidade_screen.apelido_pedido.connect(_abrir_apelido)
	privacidade_screen.conta_pedida.connect(_abrir_conta_da_privacidade)
	add_child(privacidade_screen)
	apagar_dialogo = ApagarDadosDialogo.new()
	add_child(apagar_dialogo)
	# Tela de ranking (camada 12): depois da Privacidade/apagar e ANTES do dialogo de apelido, para o `_input` do dialogo
	# (camada 14, ultimo filho) consumir primeiro
	ranking_tela = RankingTela.new()
	ranking_tela.voltar.connect(_voltar_ranking)
	ranking_tela.apelido_pedido.connect(_abrir_apelido_do_ranking)
	ranking_tela.convite_pedido.connect(_abrir_conta_do_ranking)
	add_child(ranking_tela)
	# Dialogo de apelido (camada 14): add_child DEPOIS da subtela e do apagar_dialogo, para o `_input` (ordem reversa da
	# arvore) consumir antes deles
	apelido_dialogo = ApelidoDialogo.new()
	apelido_dialogo.fechado.connect(_on_apelido_fechado)
	add_child(apelido_dialogo)
	RankingService.dados_apagados.connect(_on_dados_apagados)
	RankingService.apelido_alterado.connect(_on_apelido_alterado)
	RankingService.envio_bloqueado.connect(_on_envio_bloqueado)
	RankingService.envio_concluido.connect(_on_envio_concluido_retido)
	RankingService.conta_alterada.connect(_on_conta_alterada)
	pause_state = PauseState.new(get_tree(), _partida_ativa)

	# Layout a partir da area visivel real; refaz quando o viewport muda de tamanho
	# (stretch keep_width: so a altura varia, a largura fica em 180)
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	_on_viewport_size_changed()
	# f528 T6: UI do dia do menu avaliada ao nascer (o _on_viewport_size_changed acima ja deixou o layout pronto)
	_aplicar_ui_dia()
	# Medicao de FPS (debug nativo, `--fps=<s>`): inicia a partida e coleta o tempo de quadro; sem o flag nada nasce
	var duracao_fps: float = FpsMedicao.decide_duracao(FpsMedicao.read_raw(), OS.is_debug_build())
	if duracao_fps > 0.0:
		var coletor := FpsColetor.new()
		coletor.duracao_s = duracao_fps
		add_child(coletor)
		partida_iniciada.connect(coletor.iniciar)
		_on_Play_button_down.call_deferred()
	# f665 T3: Stage recarregada pelo Reiniciar da pausa nasce jogando (flag consumida uma vez, antes de iniciar:
	# a Stage seguinte volta a nascer no menu); o Play so gasta tentativa no Diario, que nunca reinicia
	if Global.iniciar_ao_nascer:
		Global.iniciar_ao_nascer = false
		_on_Play_button_down()
	# f673 T5 (D6): `Ver ranking` da derrota — flag consumida uma vez, depois do bloco acima (nunca coexistem)
	if Global.ranking_ao_nascer_modo != "":
		var modo_ranking: String = Global.ranking_ao_nascer_modo
		Global.ranking_ao_nascer_modo = ""
		abrir_ranking(modo_ranking, ESCOPO_RANKING_DERROTA)

# Reaplica o layout com o tamanho/safe area atuais do viewport
func _on_viewport_size_changed() -> void:
	apply_layout(VisibleArea.visible_size(get_viewport()), VisibleArea.current_safe_rect(get_window()))

# Posiciona a faixa de derrota logo abaixo da borda inferior visivel (topo em y = altura, espessura 20)
# e com a largura visivel. Tamanho injetado: testavel sem janela. Chamavel de novo (resize em runtime).
# Sobrescreve a shape e a posicao literais da CollisionShape2D do Stage.tscn (a cena guarda so o valor de 360x640).
func apply_layout(visible_size: Vector2, safe: Rect2) -> void:
	safe_area = safe
	_tamanho_visivel = visible_size
	_limite_camera = CameraFollow.limite_y(visible_size.y)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(visible_size.x, CHECK_THICKNESS)
	var collision: CollisionShape2D = $CheckPlayer/CollisionShape2D
	collision.shape = shape
	collision.position = Vector2(visible_size.x / 2.0, visible_size.y + CHECK_THICKNESS / 2.0)
	_layout_hud(visible_size, safe)
	if level_up_frame != null:
		level_up_frame.aplicar_layout(visible_size, safe)
	_remontar_pecas_da_aula()
	if power_up_hud != null:
		power_up_hud.aplicar_layout(visible_size, safe)
	if pause_botao != null:
		pause_botao.aplicar_layout(visible_size, safe)
	_atualizar_zonas_mortas()
	if pause_overlay != null:
		pause_overlay.aplicar_layout(visible_size, safe)
	if derrota_overlay != null:
		derrota_overlay.aplicar_layout(visible_size, safe)
	if opcoes_botao != null:
		opcoes_botao.aplicar_layout(visible_size, safe)
	if modo_botao != null:
		modo_botao.aplicar_layout(visible_size, safe)
	if modos_screen != null:
		modos_screen.aplicar_layout(visible_size, safe)
	if options_screen != null:
		options_screen.aplicar_layout(visible_size, safe)
	if privacidade_screen != null:
		privacidade_screen.aplicar_layout(visible_size, safe)
	if ranking_botao != null:
		ranking_botao.aplicar_layout(visible_size, safe)
	if ranking_tela != null:
		ranking_tela.aplicar_layout(visible_size, safe)
	if apagar_dialogo != null:
		apagar_dialogo.aplicar_layout(visible_size, safe)
	if apelido_dialogo != null:
		apelido_dialogo.aplicar_layout(visible_size, safe)
	if conta_tela != null:
		conta_tela.aplicar_layout(visible_size, safe)

# Zonas mortas do toque de jogo: o botao de pausa e, com a aula aberta, o retangulo do Pular do passo (do JSON, ja
# deslocado pela safe area). Refeita ao abrir/fechar a aula, a cada passo e no layout.
func _atualizar_zonas_mortas() -> void:
	if touch_controls == null or pause_botao == null:
		return
	var mortas: Array[Rect2] = [pause_botao.rect_botao()]
	if aula_aberta() and tutorial_aula.rect_pular().size != Vector2.ZERO:
		mortas.append(tutorial_aula.rect_pular())
	touch_controls.zonas_mortas = mortas

# HUD no topo da safe area: Pontos junto a borda direita visivel, menu com o y de 360x640 deslocado por safe.position.y
# e centrado na largura visivel. Posicao calculada do tamanho injetado (o pai Control so reflete o viewport real).
func _layout_hud(visible_size: Vector2, safe: Rect2) -> void:
	var top := safe.position.y + HUD_TOP_MARGIN
	var right := minf(visible_size.x, safe.end.x) - HUD_RIGHT_MARGIN
	if _pop_pontos_tween != null and _pop_pontos_tween.is_valid():
		_pop_pontos_tween.kill()
	_pop_pontos_tween = null
	_place(pointslabel, right - POINTS_WIDTH, top, right, top + POINTS_HEIGHT)
	_pontos_y_repouso = pointslabel.position.y
	# Menu: bloco unico centrado da spec 5.3 (MenuLayout). f528 T6: o Play alarga no estado do dia
	_place_rect(logo, MenuLayout.logo(visible_size, safe))
	_place_rect(playbutton, MenuLayout.play(visible_size, safe, _ui_dia_bloqueada))
	_place_rect(faixaplacar, MenuLayout.faixa_placar(visible_size, safe))
	_place_rect(lastscore, MenuLayout.last(visible_size, safe))
	_place_rect(bestscore, MenuLayout.best(visible_size, safe))

func _place(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom

func _place_rect(control: Control, rect: Rect2) -> void:
	_place(control, rect.position.x, rect.position.y, rect.end.x, rect.end.y)

# Pele texturizada do Play (CTA, 5 estados do Button -> 4 do kit) e do card do placar (placa). A margem de conteudo do CTA
# zera: o 9-slice so desenha. O movimento do texto e do Label `_play_mov` (`_criar_rotulo_mov_play`).
func _aplicar_pele_do_menu() -> void:
	# chave = nome do estilo do Button (nomes do Godot); valor = estado do kit
	var kit := UiHelpers.kit()
	for estilo_button in ESTADOS_KIT_DO_PLAY:
		var estilo: StyleBoxTexture = UiHelpers.estilo_cta(ESTADOS_KIT_DO_PLAY[estilo_button])
		estilo.set_content_margin_all(0.0)
		playbutton.add_theme_stylebox_override(estilo_button, estilo)
	# Rotulo do Play = estilo `rotulo_cta` do kit (cor e contorno do `ui.json`; `cor_desligado` no desligado). O `Button`
	# nao tem sombra de texto no tema (so o `Label` tem): o texto visivel e um Label do kit com a sombra do `rotulo_cta`
	# (`_criar_rotulo_mov_play`); o Button fica sem texto proprio.
	var ls := kit.label_settings("rotulo_cta")
	for cor in ["font_color", "font_pressed_color", "font_hover_color", "font_focus_color"]:
		playbutton.add_theme_color_override(cor, ls.font_color)
	playbutton.add_theme_color_override("font_disabled_color", kit.cor_desligado("rotulo_cta") as Color)
	playbutton.add_theme_color_override("font_outline_color", ls.outline_color)
	playbutton.add_theme_constant_override("outline_size", ls.outline_size)
	faixaplacar.add_theme_stylebox_override("panel", UiHelpers.estilo_painel())
	# Texto sobre a placa (creme) = estilo `placa` do kit (menu.yaml): cor escura e SEM contorno (`outline_size` do estilo, 0).
	var placa := kit.label_settings("placa")
	for linha: Label in [lastscore, bestscore]:
		linha.add_theme_color_override("font_color", placa.font_color)
		linha.add_theme_constant_override("outline_size", placa.outline_size)
	_criar_rotulo_mov_play()


# Aperta/solta do Play (`ui.yaml` movimento): o texto visivel do Play e um Label do kit (estilo `rotulo_cta`, com a sombra
# que o `Button` nao desenha), filho do Play e sem tocar o mouse; e ele que `UiHelpers.animar_pressao` leva com a peca
# `cta` (como o Continuar da Pausa). O `Button` segue sendo o controle (foco, button_down, disabled) e fica sem texto
# proprio.
func _criar_rotulo_mov_play() -> void:
	if _play_mov != null:
		return
	var rotulo := UiHelpers.novo_rotulo_botao(playbutton.text, UiHelpers.TAMANHO_BOTAO, HORIZONTAL_ALIGNMENT_CENTER, "rotulo_cta")
	rotulo.name = "RotuloMov"
	rotulo.size = playbutton.size
	playbutton.text = ""
	playbutton.resized.connect(_ajustar_rotulo_play)
	_play_mov = rotulo
	playbutton.add_child(_play_mov)
	UiHelpers.repouso_com_sobe(_play_mov, "cta")
	playbutton.button_down.connect(_on_play_aperta)
	playbutton.button_up.connect(_on_play_solta)
	playbutton.visibility_changed.connect(_on_play_visibilidade)


# O Label ocupa o Play inteiro (centrado no texto); a posicao dele (repouso/apertado) nao muda.
func _ajustar_rotulo_play() -> void:
	if _play_mov != null:
		_play_mov.size = playbutton.size


# Texto que o jogador ve no Play (unica fonte: o Label; o Button nao desenha texto).
func texto_play() -> String:
	var rotulo := _play_mov as Label
	return rotulo.text if rotulo != null else playbutton.text


# Texto e estilo do Label do Play: tamanho do texto e cor do estado (`desligado` do kit com o dia ja jogado); a sombra e o
# contorno seguem o `rotulo_cta` nos dois estados.
func _definir_texto_play(texto: String, tamanho: int, desligado: bool) -> void:
	var rotulo := _play_mov as Label
	if rotulo == null:
		playbutton.text = texto
		return
	rotulo.text = texto
	var kit := UiHelpers.kit()
	var ls := kit.label_settings("rotulo_cta")
	ls.font_size = tamanho
	var cor: Color = kit.cor_desligado("rotulo_cta") as Color if desligado else ls.font_color
	ls.font_color = cor
	rotulo.label_settings = ls
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)


func _on_play_aperta() -> void:
	UiHelpers.animar_pressao(_play_mov, "apertado", "cta")


func _on_play_solta() -> void:
	UiHelpers.animar_pressao(_play_mov, "normal", "cta")


# Play que reaparece (voltou ao menu) nasce em repouso: sem tween e sem estado `apertado` pendente da partida anterior.
func _on_play_visibilidade() -> void:
	if not playbutton.visible or _play_mov == null:
		return
	_play_mov.set_meta(UiHelpers.META_ESTADO, "normal")
	UiHelpers.repouso_com_sobe(_play_mov, "cta")


# `Pontos` so aparece com a partida iniciada (no menu ele poluiria o topo acima do logo)
func _aplicar_visibilidade_pontos() -> void:
	pointslabel.visible = started


# Pontos com o estilo `titulo` do kit (escala 2x, contorno e sombra do `ui.json`): o LabelSettings tem prioridade sobre os
# overrides de fonte/contorno da cena, que ficam so como fallback.
func _aplicar_estilo_pontos() -> void:
	pointslabel.label_settings = UiHelpers.kit().label_settings("titulo")
	# Caixa de 48 px: texto centrado na vertical e sem recorte (a linha de 54 px sobra igual por cima e por baixo)
	pointslabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pointslabel.clip_text = false

# Processa input para iniciar o jogo
func _process(delta):
	# Pausa terminada por outro caminho: a tela de Opcoes nao fica aberta sobre a partida rodando
	# (a origem menu roda sem pausa: ela e fechada so pelo Voltar)
	if options_screen != null and options_screen.esta_aberta() and not _opcoes_do_menu and not get_tree().paused:
		options_screen.fechar()
	if privacidade_screen != null and privacidade_screen.esta_aberta() and not _opcoes_do_menu and not get_tree().paused:
		_fechar_privacidade_e_dialogo()
	if _aguardar_soltar_jump and not Input.is_action_pressed("jump"):
		_aguardar_soltar_jump = false
	if not started and not _inicio_suspenso() and not _aguardar_soltar_jump:
		if Input.is_action_pressed("jump"):
			_on_Play_button_down()
	_sincronizar_tutorial()
	avancar_check(delta)
	_avancar_prazo_resumo(delta)

# Acumula o tempo da partida na dificuldade (DifficultyState so conta com Global.is_iniciado())
func _physics_process(delta: float) -> void:
	# Camera do topo antes de tudo: depois do Player (process_physics_priority = 1) e antes de publicar player.y na ponte
	_avancar_camera()
	_acompanhar_rolagem_dos_efeitos()
	# f754 T3: com o palco da aula montado a partida de verdade nao corre (dificuldade, power-up e relogio da partida param):
	# a partida normal comeca limpa depois da aula
	if not _mundo_suspenso:
		dificuldade.tick(delta)
	# Estado de power-up no mesmo relogio da dificuldade: fora de partida iniciada nao corre e a pausa
	# congela a arvore inteira (sem codigo de pausa proprio, ADR 0008)
	if Global.is_iniciado() and not _mundo_suspenso:
		power_up_estado.tick(delta)
	# Espelho do efeito vigente para a regra de colisao (a Platform le Global.cor_livre, f522 T3):
	# escrito pela dona do estado a cada frame, nunca pela coleta; pausa congela junto (arvore parada).
	# A escrita vem antes da reavaliacao de borda para a Platform ja ler a flag nova.
	# Entre o _ready e o 1o frame de fisica a flag guarda o valor anterior: a unica protecao contra uma Stage nova
	# herdar cor livre e o zerar em _exit_tree (teste C596).
	var cor_livre_agora: bool = power_up_estado.cor_livre()
	Global.cor_livre = cor_livre_agora
	# f522 T3: bordas da cor livre (ativacao/expiracao do Camaleao) reavaliam a colisao de todas as
	# plataformas no mesmo frame — o Player so reavalia subindo (velocity.y < 0) e, ao expirar caindo, a
	# regra de cor so voltaria no proximo pulo. A plataforma sob o gecko entra como actual_platform e a
	# Global pula a atual na reavaliacao: o gecko nao cai ao expirar em cima de cor diferente.
	if cor_livre_agora != _cor_livre_anterior:
		_cor_livre_anterior = cor_livre_agora
		Global.player_color_changed(Global.cor_gecko, player.actual_platform if is_instance_valid(player.actual_platform) else null)
	# f774 T5: efeito visual no mesmo frame do estado (expirar volta o gecko a cor real neste frame); antes do `return` da derrota
	_atualizar_efeito_visual(delta)
	# O estagio sobe por tempo sem evento de ponto/Play: republica 1x por mudanca, nunca apos a derrota
	# O mesmo vale para o `aviso` (pulso da moldura comecou ou terminou)
	if ultimo_estado.get("state", "") == GameState.STATE_LOST:
		return
	# Relogio da partida: antes da regra, para o tick que chega ao limite encerrar no mesmo tick (parado apos `lost`: o return acima)
	tempo_partida += delta if Global.is_iniciado() and not _mundo_suspenso else 0.0
	if not _mundo_suspenso:
		_observar_partida()
	# Fim de partida pela regra do modo: so com a partida iniciada (no menu nunca dispara)
	if Global.is_iniciado() and not player.is_end() and regra.fim_por_regra(_ctx_partida()):
		_encerrar_partida(player, RegistroPartidas.MOTIVO_REGRA)
		return
	if (
		dificuldade.estagio() != _estagio_publicado
		or _aviso_atual() != _aviso_publicado
		or _alpha_atual() != _alpha_publicado
		or _powerup_atual() != _powerup_publicado
		or _relogio_atual() != _relogio_publicado
		or _musica_atual() != _musica_publicada
		or player.pulos != _pulos_publicado
		or roundi(player.deslocamento_x) != _dx_publicado
	):
		_republicar_estado()
		return
	# Posicao do jogador (par arredondado) em partida: republica 1x por mudanca; parado ou fora de partida, nunca
	# f530 T4: o campo `alvo` tem o mesmo contrato junto do de posicao — a plataforma movel da linha de cima anda
	# sem tocar o gecko e a mudanca de {alinhado, dx} republica 1x, nunca por frame sem mudanca
	if (
		started
		and ultimo_estado.get("state", "") == GameState.STATE_PLAYING
		and (_posicao_atual() != _posicao_publicada or _alvo_atual(GameState.STATE_PLAYING) != _alvo_publicado)
	):
		_republicar_estado()

# f753 T5: evento do tutorial pelo barramento da Stage
func _emitir_tutorial(nome: StringName) -> void:
	if tutorial_eventos != null:
		tutorial_eventos.emitir(nome)

# f754 T3: a aula esta aberta (apresentacao montada e a aula nao terminou); pausa nao a fecha. Predicado unico da zona morta,
# do HUD de power-up (`PowerUpHud.aula_aberta`) e do campo `tutorial` da ponte.
func aula_aberta() -> bool:
	return _aula_aberta

# f753 T6: ha passo ativo da aula (a ponte dos smokes segue `aula_aberta`)
func tutorial_runner_ativo() -> bool:
	return _runner_aula != null and _runner_aula.aberto()

# f753 T6: `?tutorial=visto` (smoke debug) liga `Global.tutorial_forcado_visto` (flag propria do seam, alem do espelho),
# sem gravar o `.cfg`: a aula fica desligada.
func _tutorial_forcado_visto() -> bool:
	return Global.tutorial_forcado_visto

# f753 T6 (D9): a aula so abre em Classico e Puro (no Zen o mundo ja e parado; Tempo e Diario tem relogio/tentativa)
func _modo_com_aula() -> bool:
	var modo: StringName = Global.get_modo_jogo()
	return modo == GameModes.ID_CLASSICO or modo == GameModes.ID_PURO

# f776 T5 (D5): dispositivo com toque (touchscreen ou `?dica=1`/toque detectado) = aula de toque; sem = aula de teclado
func _dispositivo_tem_toque() -> bool:
	return Global.toque_detectado or _tem_touchscreen()

func _nome_da_aula() -> String:
	return AULA_NOME if _dispositivo_tem_toque() else AULA_NOME_TECLADO

func _deve_abrir_aula() -> bool:
	# f754 T6: "Ver tutorial" e pedido explicito e fura as guardas (visto gravado, modo sem aula)
	if _aula_reaberta:
		return true
	if tutorial_flag.visto():
		return false
	return _modo_com_aula()

# f753 T6: no inicio efetivo da partida decide a aula.`aula_ativa` setado antes (seam de teste) vale como esta.
func _preparar_tutorial_da_partida() -> void:
	var forcado: bool = _tutorial_forcado_visto()
	if not forcado and not aula_ativa:
		aula_ativa = _deve_abrir_aula()
	_aula_reaberta = false
	if aula_ativa:
		_iniciar_aula()

func _runner_de(nome: String) -> TutorialRunner:
	var carregado: Dictionary = TutorialDados.carregar(nome)
	if not bool(carregado["ok"]):
		push_warning(str(carregado["erro"]))
		return null
	var runner := TutorialRunner.new()
	var configurado: Dictionary = runner.configurar(carregado["dados"])
	if not bool(configurado["ok"]):
		push_warning(str(configurado["erro"]))
		return null
	return runner

# Aula: a regra efetiva e a do Zen (cair reposiciona, mundo parado, sem recorde) ate o passo `subir`
func _iniciar_aula() -> void:
	aula_nome = _nome_da_aula()
	_runner_aula = _runner_de(aula_nome)
	if _runner_aula == null:
		aula_ativa = false
		aula_nome = ""
		return
	if regra is ZenRule:
		return
	_regra_do_modo = regra
	regra = ZenRule.new()
	_aplicar_fator_scroll_forcado()

func _on_tutorial_evento(nome: StringName) -> void:
	if _runner_aula != null:
		# Passo concluido com o `check` na tela: o runner ja esta no passo seguinte, mas o palco ainda e o do anterior, e um 2o
		# evento (ex.: outro `pousou_na_cor`) pularia um passo. Os eventos esperam a troca de palco.
		if _check_restante > 0.0:
			return
		_runner_aula.consumir(nome)
		_avancar_aula()

# f754 T3: o passo ativo do runner mudou. O 1o (`aula_comeca`) monta palco e pecas; ao concluir um passo o `check` aparece
# sobre o gecko e a troca para o passo seguinte espera `DURACAO_CHECK_S` (`avancar_check`). Aula concluida (`pontuou_3` no
# ultimo passo) grava `visto` e devolve o mundo; a regra do Zen vale da abertura ate a conclusao (D5: sem a volta do modo).
func _avancar_aula() -> void:
	if _runner_aula.concluido():
		# Ultimo passo: o `check` aparece e a aula so fecha (visto + mundo) quando o relogio dele vence (`avancar_check`)
		if _passo_da_aula == "":
			_encerrar_aula(true)
			return
		_aula_concluindo = true
		_mostrar_check_do_passo()
		return
	var passo: Dictionary = _runner_aula.passo_ativo()
	if passo.is_empty():
		return
	if _passo_da_aula == "":
		_apresentar_passo(passo)
	elif str(passo["id"]) != _passo_da_aula:
		_mostrar_check_do_passo()

# `check` sobre o topo-centro do gecko (corpo do Player) ao concluir um passo; a troca de palco fica pendente
func _mostrar_check_do_passo() -> void:
	var forma := player.collision.shape as RectangleShape2D
	var topo_do_gecko := Vector2(player.global_position.x, player.global_position.y + player.collision.position.y - forma.size.y / 2.0)
	tutorial_aula.mostrar_check(topo_do_gecko)
	_check_restante = DURACAO_CHECK_S

# Relogio do `check` (o `_process` da Stage chama; a pausa congela): vencido, troca palco e pecas pelas do passo ativo
func avancar_check(delta: float) -> void:
	if _check_restante <= 0.0:
		return
	_check_restante -= delta
	if _check_restante > 0.0:
		return
	_check_restante = 0.0
	if _aula_concluindo:
		_encerrar_aula(true)
		return
	if _runner_aula == null or _runner_aula.passo_ativo().is_empty():
		tutorial_aula.esconder_check()
		return
	_apresentar_passo(_runner_aula.passo_ativo())

# Monta o palco e as pecas do passo (dado de `TutorialPassoDados`, atores de `TutorialPalco`, alvo = ator do `aponta`).
# Qualquer dado invalido aborta a aula: aviso, mundo devolvido, `visto` nao grava.
func _apresentar_passo(passo: Dictionary) -> void:
	var dado: Dictionary = TutorialPassoDados.de_passo(passo)
	if not bool(dado["ok"]):
		_abortar_aula(str(dado["erro"]))
		return
	var palco: Dictionary = TutorialPalco.montar(passo)
	if not bool(palco["ok"]):
		_abortar_aula(str(palco["erro"]))
		return
	var montado: Dictionary = montar_palco(palco["atores"])
	if not bool(montado["ok"]):
		_abortar_aula(str(montado["erro"]))
		return
	_alvo_da_seta = 0
	_seta_da_cor = ""
	if not _montar_pecas(dado["dado"], palco, passo):
		_abortar_aula(tutorial_aula.erro)
		return
	_passo_da_aula = str(passo["id"])
	# f754 T20 corr1 (09 #6): em `cor`/`troca` voltar a plataforma de partida (a base do palco, de cor igual a do gecko) nao e
	# pousar na cor. Guarda na fonte do evento (o `Player`): o pouso em si (ponto, sorteio de cor, coleta) segue como era.
	_armar_guarda_do_passo(_passo_da_aula, passo.get("alvos", []))
	_aula_aberta = true
	_atualizar_aula_visivel()
	_atualizar_zonas_mortas()
	_republicar_estado()

# f754 T20 corr1 (09 #6) + f777 T2: nos passos de `PASSOS_SEM_POUSO_NA_BASE` voltar a plataforma de partida (a base do palco, de cor
# igual a do gecko) nao e pousar na cor. Guarda na fonte do evento (o `Player`): o pouso em si (ponto, sorteio de cor, coleta) segue
# como era. Chamada pela apresentacao do passo e pelos testes do palco (o palco sintetico nao passa pelo runner).
func _armar_guarda_do_passo(id_passo: String, alvos: Array = []) -> void:
	player.sem_pousou_na_cor_em = _palco_base if PASSOS_SEM_POUSO_NA_BASE.has(id_passo) else null
	# f756 #67: `racha` conclui so ao pousar na `proxima` (ultimo alvo) e `subir` so na linha de cima; o resto do palco nao emite
	player.so_pousou_na_cor_em.clear()
	if PASSOS_POUSO_NA_LINHA_DE_CIMA.has(id_passo):
		player.so_pousou_na_cor_em.assign(_palco_aula.plataformas_da_linha_de_cima())
	elif PASSOS_POUSO_NO_ULTIMO_ALVO.has(id_passo) and not alvos.is_empty():
		player.so_pousou_na_cor_em.assign(_palco_aula.plataformas_de_ids([str(alvos.back())]))

# Id do alvo para o qual a seta aponta: o `_alvo_da_seta`-esimo de `alvos` (passo com 1 alvo ou sem lista: o `alvo` do passo)
func _id_da_seta(passo: Dictionary) -> Variant:
	var alvos: Variant = passo.get("alvos", [])
	if PASSOS_SETA_SEGUE_A_COR.has(str(passo.get("id", ""))) and alvos is Array:
		if _seta_da_cor == "":
			_seta_da_cor = _id_da_seta_pela_cor(null, alvos)
		if _seta_da_cor != "":
			return _seta_da_cor
	if alvos is Array and not (alvos as Array).is_empty():
		return (alvos as Array)[clampi(_alvo_da_seta, 0, (alvos as Array).size() - 1)]
	return passo.get("alvo")

func _montar_pecas(dado: Dictionary, palco: Dictionary, passo: Dictionary) -> bool:
	var id_alvo: Variant = _id_da_seta(passo)
	var ponto: Dictionary = TutorialPalco.ponto_alvo(palco, id_alvo)
	var alvo: Variant = ponto["ponto"] if bool(ponto["ok"]) else null
	# f756 #67: o descritor do item traz o y da esteira; no jogo o icone se apoia na superficie da plataforma e a seta fica acima dele
	if alvo is Vector2:
		for ator: Dictionary in palco["atores"]:
			if str(ator["id"]) == str(id_alvo) and ator["tipo"] == TutorialPalco.TIPO_ITEM:
				var topo: float = _palco_aula.topo_do_item(str(ator["plataforma"]))
				if not is_nan(topo):
					alvo = Vector2((alvo as Vector2).x, topo)
	return tutorial_aula.montar(dado, alvo, _tamanho_visivel, safe_area)

# f756 #67: pouso na aula (add_point): a seta anda para o alvo seguinte de `alvos` quando o gecko pousa no alvo atual (ou adiante)
func _avancar_seta_ao_pousar() -> void:
	if not _aula_aberta or _check_restante > 0.0 or _runner_aula == null:
		return
	var alvos: Array = _runner_aula.passo_ativo().get("alvos", [])
	if PASSOS_SETA_SEGUE_A_COR.has(_passo_da_aula):
		_seguir_a_cor_da_seta(player.actual_platform, alvos)
		return
	var j: int = alvos.find(_palco_aula.id_de(player.actual_platform))
	if j >= _alvo_da_seta and j + 1 < alvos.size():
		_alvo_da_seta = j + 1
		_remontar_pecas_da_aula()

# f756 #67: depois da queda a seta volta ao alvo seguinte ao da plataforma em que o gecko foi reposto (ou ao 1o, se ela nao e alvo)
func _realinhar_seta_apos_queda() -> void:
	if not _aula_aberta or _runner_aula == null:
		return
	var alvos: Array = _runner_aula.passo_ativo().get("alvos", [])
	if PASSOS_SETA_SEGUE_A_COR.has(_passo_da_aula):
		_seguir_a_cor_da_seta(_palco_aula.reposto_em, alvos)
		return
	var j: int = alvos.find(_palco_aula.id_de(_palco_aula.reposto_em))
	var novo: int = j + 1 if j >= 0 and j + 1 < alvos.size() else 0
	if novo != _alvo_da_seta:
		_alvo_da_seta = novo
		_remontar_pecas_da_aula()

# f756 #67 corr4: a seta aponta, na linha acima de `referencia` (null = a base do palco), a plataforma de cor igual a do gecko;
# nenhuma com a cor (camaleao) = o alvo de `alvos` daquela linha. "" = sem linha acima (a seta fica como esta).
func _id_da_seta_pela_cor(referencia: Variant, alvos: Array) -> String:
	var linhas: Array = _palco_aula.linhas()
	var origem: Variant = referencia if is_instance_valid(referencia) else _palco_aula.base
	if not is_instance_valid(origem):
		return ""
	var indice: int = -1
	for i in linhas.size():
		if (linhas[i] as Array).has(origem):
			indice = i
	if indice < 0 and is_instance_valid(referencia):
		return _id_da_seta_pela_cor(null, alvos)
	if indice < 0 or indice + 1 >= linhas.size():
		return ""
	for candidata: Platform in linhas[indice + 1]:
		if int(candidata.color) == int(player.color):
			return _palco_aula.id_de(candidata)
	if alvos.is_empty():
		return ""
	return str(alvos[clampi(indice, 0, alvos.size() - 1)])

# Pouso (ou queda) em `referencia`: a seta vai para a plataforma da linha acima com a cor do gecko; remonta so se mudou
func _seguir_a_cor_da_seta(referencia: Variant, alvos: Array) -> void:
	var novo: String = _id_da_seta_pela_cor(referencia, alvos)
	if novo != "" and novo != _seta_da_cor:
		_seta_da_cor = novo
		_remontar_pecas_da_aula()

# f756 #67: remonta o palco do passo ativo (racha inteira de novo, gecko na base, seta no 1o alvo)
func _remontar_passo_da_aula() -> void:
	if not _aula_aberta or _runner_aula == null or _check_restante > 0.0:
		return
	var passo: Dictionary = _runner_aula.passo_ativo()
	if passo.is_empty() or str(passo["id"]) != _passo_da_aula:
		return
	_apresentar_passo(passo)

# Layout novo com a aula aberta: refaz so as pecas do passo montado (o palco fica); nada durante o `check` pendente
func _remontar_pecas_da_aula() -> void:
	if not _aula_aberta or _runner_aula == null or _check_restante > 0.0:
		return
	var passo: Dictionary = _runner_aula.passo_ativo()
	if passo.is_empty():
		return
	var dado: Dictionary = TutorialPassoDados.de_passo(passo)
	var palco: Dictionary = TutorialPalco.montar(passo)
	if bool(dado["ok"]) and bool(palco["ok"]):
		_montar_pecas(dado["dado"], palco, passo)

func _abortar_aula(erro: String) -> void:
	push_warning(erro)
	_encerrar_aula(false)

# Pular conclui a aula como a conclusao do ultimo passo: grava `visto`, devolve o mundo e a regra do modo
func _pular_aula() -> void:
	if not _aula_aberta:
		return
	_encerrar_aula(true)

# Fim da aula (conclusao, Pular ou falha de dado): apresentacao fora, mundo e regra do modo de volta, runner solto.
func _encerrar_aula(gravar: bool) -> void:
	_aula_aberta = false
	_aula_concluindo = false
	_check_restante = 0.0
	_passo_da_aula = ""
	_alvo_da_seta = 0
	tutorial_aula.esconder_check()
	tutorial_aula.visible = false
	restaurar_mundo()
	_restaurar_regra_do_modo()
	_runner_aula = null
	aula_nome = ""
	aula_ativa = false
	if gravar:
		tutorial_flag.marcar()  # aula concluida
	_atualizar_zonas_mortas()
	_republicar_estado()

# A apresentacao so aparece com a aula aberta e sem pausa; a pausa a congela em repouso
func _atualizar_aula_visivel() -> void:
	if tutorial_aula == null:
		return
	var coberta: bool = pause_state != null and pause_state.esta_pausado()
	tutorial_aula.visible = _aula_aberta and not coberta
	tutorial_aula.congelar(coberta)

func _restaurar_regra_do_modo() -> void:
	if _regra_do_modo == null:
		return
	regra = _regra_do_modo
	_regra_do_modo = null
	_aplicar_fator_scroll_forcado()

# f754 T20: ha palco montado (mundo real suspenso)
func palco_montado() -> bool:
	return _mundo_suspenso

# f754 T20 (D5): monta o palco de um passo a partir dos descritores de `TutorialPalco.montar(passo)["atores"]`. Na 1a vez
# suspende o mundo real (guarda o estado dele); numa chamada com palco ja montado libera o palco anterior e monta o novo,
# sem tocar o mundo guardado. Devolve `{"ok": true}` ou `{"ok": false, "erro": ...}` (descritores sem gecko, sem
# plataforma sob ele ou sem player: nada muda). A aula nao pontua nem grava recorde: os pontos voltam em `restaurar_mundo`.
func montar_palco(descritores: Array) -> Dictionary:
	return _palco_aula.montar(descritores)

# Libera so o palco (o mundo real continua suspenso ate `restaurar_mundo`)
func desmontar_palco() -> void:
	_palco_aula.desmontar()

# f754 T20: fim da aula (conclusao ou Pular): libera o palco e religa o mundo real exatamente como estava na suspensao,
# com o gecko de volta na posicao e cor dela (velocidade 0), os pontos do instante e a sequencia de pousos zerada.
func restaurar_mundo() -> void:
	_palco_aula.restaurar()

# f562 T5 (D5): liga o sinal `colapsou` da plataforma no momento em que ela entra em Global.platforms (o gerador as
# cria fora do Stage.gd); idempotente.
func _conectar_plataforma(plataforma: Platform) -> void:
	if not is_instance_valid(plataforma):
		return
	# f748 T8: a plataforma vai amarrada ao ouvinte (o sinal `colapsou` nao leva argumento): o ponto da poeira e o dela
	var ouvinte := Callable(self, "_on_plataforma_colapsou").bind(plataforma)
	if not plataforma.colapsou.is_connected(ouvinte):
		plataforma.colapsou.connect(ouvinte)

# `colapsou` so e emitido fora de Global.sem_derrota (Platform), entao a poeira herda a mesma guarda. A plataforma ainda
# esta na arvore (so se libera ao fim do clipe break).
func _on_plataforma_colapsou(plataforma: Platform) -> void:
	platformbreakaudio.play()
	# f769 T3: so com a partida viva; depois da derrota (`lose_game` poe `end`) a plataforma que colapsa nao poe poeira no mundo
	if player.is_end():
		return
	if efeitos != null and is_instance_valid(efeitos) and is_instance_valid(plataforma):
		EfeitoOneShot.disparar(efeitos, "poeira", plataforma.global_position)

# Aplica o avanco da camera do topo (issue #46) no ScrollLevel, que sobe o mundo quando o gecko passa do limite.
# A guarda de partida iniciada e a do proprio ScrollLevel (a mesma do scroll da curva); sem ScrollLevel (Stage
# isolada em teste) ou antes do primeiro apply_layout nao ha o que avancar.
func _avancar_camera() -> void:
	# f754 T20: com palco montado o mundo esta suspenso e a camera nao o empurra (o topo de `subir.e` esta acima do limite)
	if _limite_camera <= 0.0 or _mundo_suspenso:
		return
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level == null:
		return
	scroll_level.avancar_camera(player, _limite_camera)

# f769 T1: o container `efeitos` recebe, a cada frame de fisica, o mesmo delta que `running_platforms.position.y` recebeu
# (scroll da curva, que corre antes da Stage, e `avancar_camera`, acima); sem delta (rolagem parada, aula suspensa) nada muda.
func _acompanhar_rolagem_dos_efeitos() -> void:
	if efeitos == null or not is_instance_valid(efeitos):
		return
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level == null or scroll_level.running_platforms == null:
		return
	var y: float = scroll_level.running_platforms.position.y
	if not is_nan(_scroll_y_visto):
		efeitos.position.y += y - _scroll_y_visto
	_scroll_y_visto = y

# f769 T7 corr1: o palco da aula (PalcoDaAula) recomeca a contagem de `pontuou_3`; setter publico no lugar do acesso ao membro privado
func zerar_pousos_seguidos() -> void:
	_pousos_seguidos = 0

# Par arredondado (pixels logicos) da posicao do jogador, o mesmo publicado em `player.x/y`
func _posicao_atual() -> Vector2i:
	return Vector2i(roundi(player.global_position.x), roundi(player.global_position.y))

# Subida de estagio em partida: so a troca de bioma avisa (a moldura pulsa N vezes, N = bioma novo); estagio no mesmo
# bioma nao troca fundo nem musica. Depois da derrota nao pulsa.
func _on_estagio_mudou(novo: int) -> void:
	if _partida_perdida():
		return
	var bioma: int = dificuldade.bioma_do_estagio(novo)
	if bioma == _bioma_avisado:
		return
	_bioma_avisado = bioma
	fundo.ao_mudar_estagio(bioma)
	# O clipe segue o bioma do fundo (clamp pos-e3 e Zen sem troca ja resolvidos por ele)
	MusicManager.definir_estagio(fundo.bioma)
	level_up_frame.pulsar(bioma)
	stageupaudio.play()

func _partida_perdida() -> bool:
	return ultimo_estado.get("state", "") == GameState.STATE_LOST

func _aviso_atual() -> bool:
	return level_up_frame != null and level_up_frame.pulsando()

# Alpha da moldura (0-1, arredondado a 0,01) enquanto pulsa; 0 com a moldura apagada
func _alpha_atual() -> float:
	if not _aviso_atual():
		return 0.0
	return snappedf(level_up_frame.alpha(), 0.01)

# Tecla de navegacao que tambem e `jump` (seta para cima): a partida nao inicia ate ela ser solta
func _aguardar_soltar_seta() -> void:
	_aguardar_soltar_jump = Input.is_action_pressed("jump")

# No menu so o Play (toque, clique ou foco + aceitar) e a acao `jump` iniciam a partida: toque fora dos botoes nao
# inicia. A TouchControls (filha) recebe o toque antes do Play e ainda esta inerte, entao o toque que inicia pelo Play
# nao vira tap de jogo. A partida nao inicia enquanto a tela de Opcoes esta aberta (tecla `jump` e toque ficam suspensos)
func _inicio_suspenso() -> bool:
	var modos := modos_screen != null and modos_screen.esta_aberta()
	var privacidade := privacidade_screen != null and privacidade_screen.esta_aberta()
	var ranking := ranking_tela != null and ranking_tela.esta_aberta()
	var conta := conta_tela != null and conta_tela.esta_aberta()
	return modos or privacidade or ranking or conta or (options_screen != null and options_screen.esta_aberta())

# Acao `pause` com a arvore rodando: pausa (ignorada fora de partida ativa). Com o overlay aberto, quem escuta
# e o proprio overlay (ALWAYS), que consome o evento antes daqui.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not (event is InputEventKey and (event as InputEventKey).echo):
		# Consome so quando a pausa de fato acontece: no menu e na derrota a acao segue para quem a escuta
		if _pausar():
			get_viewport().set_input_as_handled()

func _partida_ativa() -> bool:
	return PauseState.partida_ativa(started, player.is_end())

func _tem_touchscreen() -> bool:
	if touchscreen_disponivel.is_valid():
		return bool(touchscreen_disponivel.call())
	return DisplayServer.is_touchscreen_available()

# Aula fora de partida ativa (animacao de derrota) some; nao grava a flag nem mexe no mundo (a Stage recarrega)
func _sincronizar_tutorial() -> void:
	if _aula_aberta and not _partida_ativa():
		_aula_aberta = false
		_aula_concluindo = false
		_check_restante = 0.0
		tutorial_aula.esconder_check()
		tutorial_aula.visible = false
		_atualizar_zonas_mortas()

# Pausa a arvore (Global.iniciado nao muda), cancela o toque de jogo em curso e abre o overlay — com o botao
# Sair quando a regra do modo permite (predicado unico `permite_sair_pela_pausa()`, o mesmo da acao)
func _pausar() -> bool:
	# f673 T5: com o overlay de derrota aberto a arvore nunca pausa (o envio ao ranking segue rodando)
	if derrota_overlay != null and derrota_overlay.esta_aberto():
		return false
	if pause_state.esta_pausado() or not pause_state.pausar():
		return false
	touch_controls.cancelar_tudo()
	pause_botao.cancelar()
	pause_overlay.definir_permite_sair(regra.permite_sair_pela_pausa())
	pause_overlay.definir_permite_reiniciar(regra.permite_reiniciar_pela_pausa())
	pause_overlay.abrir()
	_atualizar_aula_visivel()
	MusicManager.definir_pausado(true)
	_republicar_estado()
	return true

func _retomar() -> void:
	pause_state.retomar()
	pause_overlay.fechar()
	options_screen.fechar()
	_fechar_privacidade_e_dialogo()
	_atualizar_aula_visivel()
	MusicManager.definir_pausado(false)
	_republicar_estado()

# Opcoes pela pausa: o overlay sai de cena (fechar o deixa invisivel e sem entrada) e a arvore segue pausada
func _abrir_opcoes_da_pausa() -> void:
	# Opcoes toma o lugar do overlay: sai na hora, sem a saida de `sai_tela` (f751 T7)
	pause_overlay.fechar(true)
	options_screen.abrir()


# f527 T6 (D5): Sair da pausa — so a regra do modo permite (o mesmo predicado `permite_sair_pela_pausa()` que
# decide a visibilidade do botao). Despausa a arvore e recarrega a Stage: a nova nasce no menu (`started ==
# false`), com o recorde so se a regra grava (f665 T3, `_encerrar_pela_pausa`) e sem som/animacao de derrota.
# `recarregar_cena` (via `_recarregar_stage`): Callable injetavel em teste (o GUT nao pode trocar a cena do
# proprio runner); sem injecao vale o reload real (`_recarregar_cena_real`).
# Sair zera a flag "iniciar ao nascer" por seguranca: sobra de recarga falha nao faz a proxima Stage nascer jogando.
func _sair_da_pausa() -> void:
	if not regra.permite_sair_pela_pausa():
		return
	Global.iniciar_ao_nascer = false
	_encerrar_pela_pausa()


# f665 T3: Reiniciar da pausa — so a regra do modo permite (o mesmo predicado `permite_reiniciar_pela_pausa()` que
# mostra o botao; falso no Diario: acao ignorada, nada muda). Liga a flag "iniciar ao nascer" de Global e encerra como
# o Sair: a Stage recarregada (mesmo modo, `Global.modo_jogo` intacto) nasce jogando, sem gastar tentativa nova.
func _reiniciar_da_pausa() -> void:
	if not regra.permite_reiniciar_pela_pausa():
		return
	Global.iniciar_ao_nascer = true
	_encerrar_pela_pausa(true, RegistroPartidas.MOTIVO_REINICIAR)


# f665 T3: encerramento comum de Sair e Reiniciar: grava Last/Best com os pontos atuais so se a regra grava recorde
# (Classico/Puro/Tempo/teste; Zen e Diario nao; nunca negativo, points inicia em -1) — sem som nem animacao de derrota e
# sem tocar o resultado do dia —, devolve a arvore, fecha overlay/opcoes e a musica e recarrega a Stage.
func _encerrar_pela_pausa(registrar: bool = true, motivo: String = RegistroPartidas.MOTIVO_SAIR) -> void:
	# `registrar` falso = partida descartada ("Ver tutorial" pela pausa); partida emprestada do Classico nunca grava
	# O registro local vale em todo modo (inclusive os que nao gravam recorde)
	if registrar:
		_registrar_partida_local(motivo)
	if registrar and not _partida_emprestada and regra.grava_recorde():
		# f670 T6 (H1): a saida pela pausa tambem manda ao ranking, antes de gravar o recorde (so quando a regra grava)
		_registrar_no_ranking(maxi(0, points))
		Global.set_score(maxi(0, points))
	pause_state.retomar()
	pause_overlay.fechar()
	options_screen.fechar()
	_fechar_privacidade_e_dialogo()
	MusicManager.definir_pausado(false)
	_recarregar_stage()


# f528 T5: recarga da Stage (a mesma do fim da animacao de derrota). A seam `recarregar_cena` registra o pedido
# em teste (o GUT nao pode trocar a cena do proprio runner); sem injecao vale o reload real de `_recarregar_cena_real`,
# que recria a cena e roda o _enter_tree desta Stage de novo (modo persistido + seed do dia, se for o caso).
func _recarregar_stage() -> void:
	# f748 T10 corr1: todo reinicio (Jogar de novo, Ver ranking, Menu, Reiniciar da pausa, Sair) zera o recorde pendente
	_recorde_novo_pendente = false
	# f774 T5: reinicio e volta ao menu partem sem override de cor, sem brilhos novos e sem tinta
	_limpar_efeito_visual()
	if recarregar_cena.is_valid():
		recarregar_cena.call()
		return
	_recarregar_cena_real()

# Opcoes pelo menu (so com o jogo nao iniciado): Play, Last, Best e o botao saem de cena; a arvore nao esta pausada
func _abrir_opcoes_do_menu() -> void:
	if started or options_screen.esta_aberta() or modos_screen.esta_aberta() or privacidade_screen.esta_aberta():
		return
	_opcoes_do_menu = true
	_mostrar_menu(false)
	options_screen.abrir()

# Modo pelo menu (so com o jogo nao iniciado): Play, Last, Best e os botoes saem de cena; a arvore nao esta pausada
func _abrir_modos_do_menu() -> void:
	if started or modos_screen.esta_aberta() or options_screen.esta_aberta():
		return
	if not modos_screen.abrir(GameModes.de_id(Global.get_modo_jogo())):
		return
	_mostrar_menu(false)

# OK: aplica o modo exibido, fecha a tela e devolve o menu com Best/Last do modo escolhido (foco no botao Modo).
# f528 T5 (D2a): troca que cruza a fronteira do Diario (entrar ou sair) recarrega a Stage no menu — a fase de
# fundo nasce da seed do dia (ou sorteada) sem reload no Play; trocas entre modos sem seed do dia (inclusive
# reconfirmar o Diario) seguem sem recarga, atualizando tudo in place como antes.
func _fechar_modos(modo: GameMode) -> void:
	UiSfx.back()
	modos_screen.fechar()
	Global.set_modo_jogo(modo.id)
	var atual: GameMode = GameModes.de_id(Global.get_modo_jogo())
	# Fronteira antes de trocar a regra: `regra` ainda e a do modo anterior ao OK
	var recarregar := atual.regra.usa_seed_do_dia() != regra.usa_seed_do_dia()
	regra = atual.regra
	# f559 T6: entrar no Zen sorteia o bioma, sair volta ao do estagio (so quando o valor muda)
	fundo.definir_sorteio(regra is ZenRule)
	power_ups_habilitados = _power_ups_base and regra.power_ups_habilitados()
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level != null:
		scroll_level.power_ups_habilitados = power_ups_habilitados
	_aplicar_fator_scroll_forcado()
	_aplicar_visibilidade_recorde(not started)
	# f528 T6: placar e Play reavaliados com o modo vigente (C787: o Best do Diario le o resultado do dia)
	_aplicar_ui_dia()
	modo_botao.definir_modo(atual)
	_aguardar_soltar_jump = Input.is_action_pressed("jump")
	if not started:
		_mostrar_menu(true)
		modo_botao.focar(true)
	_republicar_estado()
	if recarregar:
		_recarregar_stage()

# Entrega o fator de scroll da regra do modo (f527) ao ScrollLevel e ao Player (a previsao de cor do pouso usa o
# scroll que de fato move o mundo). Reaplicado na troca de modo do menu, sem reload.
# `?semrolagem=1` (so debug) zera o fator em qualquer modo.
func _aplicar_fator_scroll_forcado() -> void:
	var fator: float = 0.0 if Global.sem_rolagem else regra.fator_scroll_forcado()
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level != null:
		scroll_level.fator_forcado = fator
	player.fator_scroll_forcado = fator

# Voltar: fecha a tela e devolve o menu (foco no botao Opcoes) ou o overlay de pausa (foco em Opcoes, ainda pausado)
# (o foco do menu segue a ordem visual Modo, Play, Opcoes)
func _voltar_opcoes() -> void:
	UiSfx.back()
	# Origem pausa: o overlay entra no lugar das Opcoes, que saem na hora (sem sobrepor a saida animada); origem menu: sem tela entrando, saida animada
	options_screen.fechar(not _opcoes_do_menu)
	_republicar_estado()
	if _opcoes_do_menu:
		_opcoes_do_menu = false
		if not started:
			_mostrar_menu(true)
			opcoes_botao.focar(true)
		return
	pause_overlay.abrir(PauseOverlay.Botao.OPCOES)

# Privacidade: Opcoes some e a subtela assume a entrada (a origem pausa x menu nao muda)
func _abrir_privacidade() -> void:
	# Privacidade toma o lugar das Opcoes: saem na hora, sem sobrepor a saida animada
	options_screen.fechar(true)
	privacidade_screen.definir_apelido(RankingService.apelido_local())
	privacidade_screen.abrir()
	_republicar_estado()

# Voltar (ou Esc/P) da subtela: devolve Opcoes com foco em Privacidade
func _voltar_privacidade() -> void:
	UiSfx.back()
	# Opcoes retomam o lugar da Privacidade: sai na hora, sem sobrepor a saida animada
	privacidade_screen.fechar(true)
	options_screen.abrir(OptionsScreen.Item.PRIVACIDADE)
	_republicar_estado()

# Apagar meus dados: o dialogo (camada acima) fica sobre a subtela, que segue aberta por baixo
func _abrir_apagar_dados() -> void:
	apagar_dialogo.abrir()

# Apelido: o dialogo (camada 14) fica sobre a subtela, que segue aberta por baixo sem consumir entrada
func _abrir_apelido() -> void:
	# O servidor so aceita apelido de conta real com e-mail verificado (`403 ACCOUNT_REQUIRED`/`EMAIL_NOT_VERIFIED`): sem isso
	# o pedido vai para a tela de conta, no passo que resolve (o apelido e pedido depois do login)
	var passo := _passo_antes_do_apelido()
	if passo != PASSO_LIVRE:
		_origem_conta = OrigemConta.PRIVACIDADE
		privacidade_screen.entrada_suspensa = true
		_abrir_conta(passo)
		return
	privacidade_screen.entrada_suspensa = true
	apelido_dialogo.abrir(RankingService.apelido_local())

# Dialogo fechado (salvo, cancelado ou fechado junto da subtela): a subtela volta a tratar entrada, o rotulo recebe o
# apelido salvo e o foco volta ao item Apelido
func _on_apelido_fechado(salvo: bool, nome: String) -> void:
	privacidade_screen.entrada_suspensa = false
	ranking_tela.entrada_suspensa = false
	_liberar_entrada_da_derrota()
	if salvo:
		privacidade_screen.definir_apelido(nome)
		ranking_tela.definir_apelido(nome)
	if privacidade_screen.esta_aberta():
		privacidade_screen.focar(PrivacidadeScreen.Item.APELIDO)
	if ranking_tela.esta_aberta():
		ranking_tela.focar(RankingTela.Item.APELIDO)

# Apelido do servico mudou (aceito, carregado ou limpo pelo apagar dados): atualiza o rotulo da subtela e da tela de ranking
func _on_apelido_alterado(nome: String) -> void:
	if privacidade_screen != null:
		privacidade_screen.definir_apelido(nome)
	if ranking_tela != null:
		ranking_tela.definir_apelido(nome)

# Ranking pelo botao do menu: modo do menu e escopo Geral. O seletor da tela e local (nao mexe em Global.modo_jogo).
func _abrir_ranking_do_menu() -> void:
	abrir_ranking("", RankingTela.ESCOPO_PADRAO)

# Entrada publica da tela de ranking (botao do menu e, depois, o fim da partida): so com o jogo nao iniciado e sem outra
# tela aberta. `modo_id` vazio = modo do menu. Na entrada o apelido do servidor e pedido sem esperar (o sinal
# `apelido_alterado` atualiza o rotulo) e, fora do Zen, sem apelido e com o ranking ligado, o dialogo abre 1x por visita.
func abrir_ranking(modo_id: String = "", escopo: String = RankingTela.ESCOPO_PADRAO) -> void:
	if started or ranking_tela.esta_aberta() or options_screen.esta_aberta() or modos_screen.esta_aberta():
		return
	if privacidade_screen.esta_aberta():
		return
	if apagar_dialogo.esta_aberta():
		return
	if apelido_dialogo.esta_aberto():
		return
	_mostrar_menu(false)
	ranking_tela.abrir(modo_id, escopo)
	var apelido: String = RankingService.apelido_local()
	ranking_tela.definir_apelido(apelido)
	RankingService.carregar_apelido()
	_republicar_estado()
	# Sem conta real com e-mail verificado nada abre sozinho (o servidor recusaria o apelido): so a lista e o convite
	if ranking_tela.modo_id() != "zen" and apelido.is_empty() and ranking_tela.ranking_ligado and _passo_antes_do_apelido() == PASSO_LIVRE:
		_abrir_apelido_do_ranking()

# Voltar (ou pause) da tela: devolve o menu com o mesmo modo e o foco no botao Ranking
func _voltar_ranking() -> void:
	UiSfx.back()
	ranking_tela.fechar()
	_aguardar_soltar_jump = Input.is_action_pressed("jump")
	if not started:
		_mostrar_menu(true)
		ranking_botao.focar(true)
	_republicar_estado()

# Apelido pela tela de ranking: o dialogo (camada 14) fica sobre ela, com a entrada da tela suspensa ate `fechado`
func _abrir_apelido_do_ranking() -> void:
	var passo := _passo_antes_do_apelido()
	if passo != PASSO_LIVRE:
		_abrir_conta_do_ranking_no_passo(passo)
		return
	ranking_tela.entrada_suspensa = true
	apelido_dialogo.abrir(RankingService.apelido_local())

# Passo da `ContaTela` que vem antes de poder ter apelido: sem conta real = Conta; real com e-mail nao verificado = Verificar
# e-mail (o mesmo roteamento do bloqueio `EMAIL_NOT_VERIFIED` da derrota); `PASSO_LIVRE` = o dialogo pode abrir. Servico
# desligado (conta desconhecida) nao bloqueia: o dialogo segue o comportamento de sempre.
func _passo_antes_do_apelido() -> int:
	if not RankingService.ligado:
		return PASSO_LIVRE
	var dados: Dictionary = RankingService.conta()
	if not ContaAcoes.conta_real(dados):
		return ContaFluxo.Passo.CONTA
	if not ContaAcoes.email_verificado(dados):
		return ContaFluxo.Passo.VERIFICAR_EMAIL
	return PASSO_LIVRE

# Envio barrado por `NICKNAME_REQUIRED`: o mesmo dialogo, com o texto de contexto do ranking (o score retido sai no
# `set_nickname` do addon). Quem roteia o bloqueio (entrada publica) chama isto.
func abrir_apelido_do_bloqueio() -> void:
	if apelido_dialogo == null or apelido_dialogo.esta_aberto():
		return
	apelido_dialogo.abrir(RankingService.apelido_local(), ApelidoDialogo.CONTEXTO_RANKING)

# ---- f847 T9: conta (entradas e roteamento por bloqueio) ----

# Linha Conta da Privacidade: a tela de conta abre por cima, a subtela segue por baixo sem consumir entrada
func _abrir_conta_da_privacidade() -> void:
	_origem_conta = OrigemConta.PRIVACIDADE
	privacidade_screen.entrada_suspensa = true
	_abrir_conta(ContaFluxo.Passo.CONTA)

# Convite do rodape do ranking: "Entrar para aparecer" (sem conta real) vai ao passo Conta; "Verificar e-mail" (conta real com
# e-mail nao verificado, 09 linha 45) vai ao passo Verificar e-mail, o mesmo do `_passo_antes_do_apelido`
func _abrir_conta_do_ranking() -> void:
	var passo := _passo_antes_do_apelido()
	_abrir_conta_do_ranking_no_passo(ContaFluxo.Passo.CONTA if passo == PASSO_LIVRE else passo)

func _abrir_conta_do_ranking_no_passo(passo: int) -> void:
	_origem_conta = OrigemConta.RANKING
	ranking_tela.entrada_suspensa = true
	_abrir_conta(passo)

# Acao do recorde retido na derrota: o destino vem do codigo do bloqueio (`ContaErros.destino`); a derrota nunca espera nem
# fecha (Jogar de novo e Menu seguem acionaveis ao voltar)
func _conta_do_bloqueio() -> void:
	_origem_conta = OrigemConta.DERROTA
	derrota_overlay.entrada_suspensa = true
	var destino: int = ContaErros.destino(_bloqueio_codigo)
	if destino == ContaErros.Destino.APELIDO:
		abrir_apelido_do_bloqueio()
	elif destino == ContaErros.Destino.VERIFICAR_EMAIL:
		_abrir_conta(ContaFluxo.Passo.VERIFICAR_EMAIL)
	else:
		_abrir_conta(ContaFluxo.Passo.CONTA)

# Cria a tela so na primeira abertura (nunca no boot): filha da Stage por ultimo, na camada 12 abaixo do apelido (14)
func _abrir_conta(passo: int) -> void:
	if conta_tela == null:
		conta_tela = ContaTela.new()
		conta_tela.fechado.connect(_on_conta_fechada)
		conta_tela.passo_alterado.connect(_on_conta_passo_alterado)
		add_child(conta_tela)
		conta_tela.aplicar_layout(_tamanho_visivel, safe_area)
	conta_tela.abrir(passo)
	_republicar_estado()

func _on_conta_fechada(_concluida: bool) -> void:
	_liberar_entrada_da_derrota()
	privacidade_screen.entrada_suspensa = false
	ranking_tela.entrada_suspensa = false
	_origem_conta = OrigemConta.NENHUMA
	if ranking_tela.esta_aberta():
		ranking_tela.atualizar_conta()
	_republicar_estado()

# Passo que a tela de conta nao desenha: o apelido abre no dialogo proprio (a tela de conta sai antes, para o dialogo, que
# fica antes dela na arvore, receber a entrada)
func _on_conta_passo_alterado(passo: int) -> void:
	if passo != ContaFluxo.Passo.APELIDO or conta_tela == null:
		return
	var origem := _origem_conta
	conta_tela.fechar(false)
	_origem_conta = origem
	_suspender_origem_da_conta()
	abrir_apelido_do_bloqueio()

func _suspender_origem_da_conta() -> void:
	if _origem_conta == OrigemConta.PRIVACIDADE:
		privacidade_screen.entrada_suspensa = true
	elif _origem_conta == OrigemConta.RANKING:
		ranking_tela.entrada_suspensa = true
	elif _origem_conta == OrigemConta.DERROTA:
		derrota_overlay.entrada_suspensa = true

func _liberar_entrada_da_derrota() -> void:
	if derrota_overlay != null:
		derrota_overlay.entrada_suspensa = false

# A conta do servico mudou (entrou, saiu): o convite do ranking acompanha
func _on_conta_alterada() -> void:
	if ranking_tela != null:
		ranking_tela.atualizar_conta()

# Sair da conta: volta a sem conta; o recorde local e o apelido do aparelho ficam (so a sessao do ranking sai)
func sair_da_conta() -> void:
	if not ContaAcoes.sair_visivel(RankingService.ligado, ContaAcoes.conta_real(RankingService.conta())):
		return
	RankingService.sair()
	if ranking_tela != null:
		ranking_tela.atualizar_conta()

# Envio desta partida retido por conta (`envio_bloqueado`, so QUEUED com `blocked_by`: QUEUED por rede nunca chega aqui). Chega
# depois de `envio_da_partida_concluido` (resumo ja em NA_FILA) ou, fora de ordem, ainda em ENVIANDO. Codigo sem destino
# (desconhecido) nao muda o resumo.
func _on_envio_bloqueado(codigo: String) -> void:
	if _id_envio_ranking <= 0 or not RankingService.ligado:
		return
	if ContaErros.destino(codigo) == ContaErros.Destino.NENHUM:
		return
	var estados: Array[int] = [
		RankingResumoDerrota.Estado.ENVIANDO,
		RankingResumoDerrota.Estado.NA_FILA,
		RankingResumoDerrota.Estado.PRECISA_CONTA,
	]
	if not estados.has(_resumo_estado):
		return
	_resumo_escuta = false
	if _resumo_estado == RankingResumoDerrota.Estado.PRECISA_CONTA and codigo != _bloqueio_codigo:
		_bloqueio_codigo = codigo
		resumo_derrota_mudou.emit()
		return
	_bloqueio_codigo = codigo
	_definir_resumo(RankingResumoDerrota.Estado.PRECISA_CONTA)

# Recorde retido que saiu depois do login (`score_flushed` do addon vira `envio_concluido(SENT, modo)`): o resumo vai a
# enviado. So vale no estado "precisa de conta" e para o modo desta partida (DROPPED nao o fecha: um SENT posterior ainda chega).
func _on_envio_concluido_retido(estado_envio: int, modo_id: String) -> void:
	if _resumo_estado != RankingResumoDerrota.Estado.PRECISA_CONTA or modo_id != _resumo_modo:
		return
	if estado_envio != int(ChumGamesClient.SubmitState.SENT):
		return
	_bloqueio_codigo = ""
	_definir_resumo(RankingResumoDerrota.Estado.ENVIADO)
	_pedir_posicao()

func _fechar_privacidade_e_dialogo() -> void:
	if conta_tela != null and conta_tela.esta_aberta():
		conta_tela.fechar(false)
	if apelido_dialogo != null and apelido_dialogo.esta_aberto():
		apelido_dialogo.fechar()
	if apagar_dialogo != null and apagar_dialogo.esta_aberta():
		apagar_dialogo.fechar()
	if privacidade_screen != null:
		privacidade_screen.fechar()

# Dados do ranking apagados no servidor: o cache de periodo da Stage nao pode regravar o que foi removido
func _on_dados_apagados() -> void:
	if recorde_periodo != null:
		recorde_periodo.limpar()
	# Apagar os dados encerra a sessao do ranking: a conta volta a sem conta e o convite reaparece
	if ranking_tela != null:
		ranking_tela.atualizar_conta()

# Ver tutorial (f754 T6, D6): fecha Opcoes e abre a aula agora, sobre o runner, por pedido explicito (vale sem touchscreen).
# A flag `tutorial/visto` nao muda (concluir ou Pular so a regravam como estava). Origem pausa: a partida em curso e descartada
# (sem recorde nem ranking) e a Stage recarregada nasce jogando, em aula. Origem menu: a partida inicia aqui mesmo; em
# Zen/Tempo/Diario (sem aula) a Stage recarrega com a regra do Classico so nessa partida, sem trocar o modo salvo.
func _ver_tutorial() -> void:
	if started:
		Global.aula_ao_nascer = true
		Global.iniciar_ao_nascer = true
		_encerrar_pela_pausa(false)
		return
	_opcoes_do_menu = false
	options_screen.fechar(true)
	if _modo_com_aula():
		_aula_reaberta = true
		_on_Play_button_down()
		return
	Global.aula_ao_nascer = true
	Global.iniciar_ao_nascer = true
	_recarregar_stage()

# Republica o ultimo estado com os volumes e o estagio atuais (ponte do smoke); estado ainda nao publicado nao e inventado
func _republicar_estado() -> void:
	if ultimo_estado.is_empty():
		return
	var player_dict: Dictionary = ultimo_estado.get("player", {}) as Dictionary
	_publicar_estado(str(ultimo_estado.get("state", "")), bool(player_dict.get("alive", true)))

# f527 T5 (D1): Last, Best e a faixa so aparecem com o menu visivel E a regra do modo mostrando recorde (Zen: nunca)
func _aplicar_visibilidade_recorde(menu_visivel: bool) -> void:
	var visivel: bool = menu_visivel and regra.mostra_recorde()
	lastscore.visible = visivel
	bestscore.visible = visivel
	faixaplacar.visible = visivel

func _mostrar_menu(valor: bool) -> void:
	playbutton.visible = valor
	# O Logo segue a mesma regra de visibilidade do Play: so no menu
	logo.visible = valor
	_aplicar_visibilidade_recorde(valor)
	if valor:
		# f619 T2: menu de volta (inclui o fim de _fechar_modos): visibilidade da nevoa reavaliada com o modo de Global
		nevoa.reavaliar()
		# f528 T6: menu de volta a aparecer (Opcoes/Modos fecharam): UI do dia reavaliada (C787/C779)
		_aplicar_ui_dia()
		opcoes_botao.mostrar()
		modo_botao.mostrar()
		ranking_botao.mostrar()
	else:
		opcoes_botao.ocultar()
		modo_botao.ocultar()
		ranking_botao.ocultar()

# Perda de foco da janela ou da aba pausa a partida (idempotente; fora de partida ativa _pausar ignora). Nao retoma
# ao recuperar o foco: a retomada e do jogador, por Continuar.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_pausar()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		# Android/web em segundo plano: mesmo efeito da perda de foco (idempotente, so partida ativa)
		_pausar()

# Detecta quando o jogador sai da área de jogo (perde)
func _on_CheckPlayer_body_exited(body):
	# Corpo ja fora da arvore (a liberacao da Stage dispara o sinal no teardown): nada a decidir
	if not body.is_inside_tree():
		return
	if !body.is_jumping() && !body.is_end():
		_pousos_seguidos = 0  # f753 T5: a queda zera a sequencia de `pontuou_3`
		# f527 T4: a regra do modo pode trocar a queda por reposicionamento (Zen); sem derrota e sem gastar carga
		if regra.reposiciona_ao_cair():
			_reposicionar_na_ultima_plataforma(body)
			return
		# A regra do modo decide se cair encerra (Classico: sim, como sempre); falso = carga intacta (Q5)
		if not regra.ao_cair(_ctx_partida()):
			return
		# f526 T5: com carga guardada o reaparecimento substitui a derrota; sem carga ou sem
		# candidata visivel (Q3) vale a derrota padrao
		if _tentar_reaparecimento(body):
			return
		_encerrar_partida(body)

# f748 T10 (D2=A): `recorde` sobre a placa de pontos da derrota (centro do `rect_pontos` do overlay, sem editar o overlay).
# Vive no `Efeitos` da Stage, como os demais one-shots.
func _disparar_recorde() -> void:
	if camada_recorde == null or not is_instance_valid(camada_recorde) or derrota_overlay == null:
		return
	EfeitoOneShot.disparar(camada_recorde, "recorde", derrota_overlay.rect_pontos().get_center())

# f527 T4 (Zen): devolve o gecko a ultima plataforma pisada, com a cor dela (D4); pontos intactos (D2). Sem pisada
# ainda ou com a ultima ja liberada (D3), cai na escolha da Segunda chance (SegundaChanceAlvo) com a cor da escolhida.
# Sem candidata, vale a plataforma solida mais proxima; sem plataforma alguma nao ha o que fazer (o gecko segue caindo).
func _reposicionar_na_ultima_plataforma(body) -> void:
	# f754 T20: com palco montado o alvo e uma plataforma do palco (nunca do mundo suspenso)
	# f756 #67: com a racha do passo `racha` quebrada (ou quebrando) a base pode nao alcancar a `proxima`: o passo remonta inteiro
	# (adiado: o sinal de saida do corpo corre durante a consulta de fisica, que nao aceita montar plataforma)
	if _mundo_suspenso and _aula_aberta and _check_restante <= 0.0 and PASSOS_QUE_REMONTAM_COM_A_RACHA_CAIDA.has(_passo_da_aula) and _palco_aula.racha_comprometida():
		_remontar_passo_da_aula.call_deferred()
		return
	if _mundo_suspenso and _palco_aula.reposicionar(body):
		_realinhar_seta_apos_queda()
		return
	var alvo: Platform = null
	var cor: int = -1
	if is_instance_valid(_ultima_plataforma):
		alvo = _ultima_plataforma as Platform
		cor = int(alvo.color)
	else:
		_ultima_plataforma = null
		var entradas: Array = ReachableColors.entradas_de_plataformas(Global.platforms)
		var escolha: Dictionary = SegundaChanceAlvo.escolher(
			entradas,
			body.global_position,
			int(Global.cor_gecko),
			_tamanho_visivel.x,
			_tamanho_visivel.y,
			player.scroll_efetivo()
		)
		if int(escolha["indice"]) >= 0:
			alvo = escolha["entrada"]["plataforma"]
			cor = int(escolha["cor"])
		else:
			# Sem candidata da Segunda chance: no Zen a partida nao encerra e, sem novo body_exited, ficaria presa
			# com o gecko caindo. Vale a plataforma solida mais proxima da queda, de qualquer cor (cor dela assumida)
			var indice: int = _mais_proxima_solida(entradas, body.global_position)
			if indice < 0:
				return
			alvo = entradas[indice]["plataforma"]
			cor = int(entradas[indice]["cor"])
	body.reaparecer_sobre(alvo, cor)
	_publicar_estado(GameState.STATE_PLAYING, true)


# f527 correcao 2: indice da entrada solida (nem desmoronada, nem desmoronando, nem invisivel por piscar) acima da
# linha de derrota mais proxima de `ponto` (dx ciente do wrap horizontal); -1 sem nenhuma
func _mais_proxima_solida(entradas: Array, ponto: Vector2) -> int:
	var melhor: int = -1
	var melhor_distancia: float = INF
	for i in range(entradas.size()):
		var e: Dictionary = entradas[i]
		if float(e["y"]) > _tamanho_visivel.y:
			continue
		if not SegundaChanceAlvo.e_solida(e):
			continue
		var dx_abs: float = absf(float(e["x"]) - ponto.x)
		var dx: float = minf(dx_abs, _tamanho_visivel.x - dx_abs)
		var distancia: float = Vector2(dx, float(e["y"]) - ponto.y).length()
		if distancia < melhor_distancia:
			melhor_distancia = distancia
			melhor = i
	return melhor

# f526 T5: gasta a carga da Segunda chance na linha de derrota. O alvo vem do predicado puro de T3 (a
# Stage nunca recalcula a escolha) e o reposicionamento e o teleporte de resgate de T4; a carga so sai
# no caminho que de fato reaparece. Sem carga, sem candidata visivel (Q3: derrota padrao com a carga
# guardada) ou regra do modo que nao encerra: false. Sem som, sem animacao e sem encerrar: a partida
# segue em curso e a ponte ve carga 0 no mesmo frame do consumo.
func _tentar_reaparecimento(body) -> bool:
	if power_up_estado.carga() <= 0:
		return false
	var escolha: Dictionary = SegundaChanceAlvo.escolher(
		ReachableColors.entradas_de_plataformas(Global.platforms),
		SegundaChanceAlvo.ponto_de_reaparicao(_tamanho_visivel.x, _tamanho_visivel.y),
		int(Global.cor_gecko),
		_tamanho_visivel.x,
		_tamanho_visivel.y,
		player.scroll_efetivo(),
		SegundaChanceAlvo.JANELA_CENTRAL
	)
	if int(escolha["indice"]) < 0:
		# Q3: sem candidata visivel a carga fica guardada e vale a derrota padrao
		return false
	body.reaparecer_sobre(escolha["entrada"]["plataforma"], int(escolha["cor"]))
	power_up_estado.consumir_carga()
	_conceder_camaleao_do_revive()
	secondchancesaveaudio.play()
	# f748 T8: clipe hurt do gecko ja sobre a plataforma alvo; so animacao (posicao/velocity do reaparecimento intactas)
	body.tocar_hurt()
	_publicar_estado(GameState.STATE_PLAYING, true) # f526 T5: carga 0 na ponte no mesmo frame do consumo
	return true

# f756 T8 corr1 (issue #66): depois de reviver o gecko ganha o camaleao existente por SegundaChanceAlvo.CAMALEAO_REVIVE_S.
# Mesmo mecanismo da pocao (PowerUpState.coletar): o HUD, o espelho de cor livre e a expiracao ja existem. Um camaleao que
# ja corre com tempo igual ou maior fica como esta (o revive nunca encurta); outro temporizado ativo e substituido, como
# em qualquer coleta de temporizado (1 por partida).
func _conceder_camaleao_do_revive() -> void:
	var ativo: PowerUp = power_up_estado.ativo()
	if ativo != null and ativo.nome == &"camaleao" and power_up_estado.restante() >= SegundaChanceAlvo.CAMALEAO_REVIVE_S:
		return
	var camaleao: PowerUp = PowerUps.resolver(&"camaleao")
	if camaleao == null:
		return
	camaleao.duracao = SegundaChanceAlvo.CAMALEAO_REVIVE_S
	power_up_estado.coletar(camaleao)


# Encerra a partida (derrota por queda ou fim por regra): grava o recorde so se a regra do modo permite
func _encerrar_partida(body, motivo: String = RegistroPartidas.MOTIVO_QUEDA) -> void:
	_registrar_partida_local(motivo)
	# f774 T5: o clipe `lose` toca com a cor real do gecko (sem override do ciclo) e os efeitos visuais cessam
	_limpar_efeito_visual()
	body.lose_game()
	level_up_frame.interromper()
	stageupaudio.stop()
	_sincronizar_tutorial()
	loseaudio.play()
	# f670 T6: o ranking decide com os melhores de ANTES de Global.set_score (depois, os pontos nunca batem o geral)
	# f754 T6: partida emprestada (aula reaberta em Zen/Tempo/Diario) nao entra no ranking nem no recorde do modo salvo
	if _partida_emprestada:
		_decisao_ranking = {}
		_id_envio_ranking = 0
		_melhor_geral_antes = Global.get_best_score()
	else:
		_registrar_no_ranking(points)
	_iniciar_resumo_derrota()
	# f748 T10: recorde novo decidido com o melhor lido por `_registrar_no_ranking` (ANTES de gravar; nunca relido depois).
	# O disparo nao acontece aqui: a queda dura ~0,5 s e o `recorde` sumiria antes da placa; ele sai em `_abrir_derrota_overlay`.
	var grava: bool = regra.grava_recorde() and not _partida_emprestada
	_recorde_novo_pendente = grava and maxi(0, points) > 0 and maxi(0, points) > _melhor_geral_antes
	if grava:
		Global.set_score(points)
	# f528 T6 (D7): o resultado do dia vive no DesafioDiarioStore, sempre no DIA DA STAGE — o do inicio:
	# virada no meio da partida nao muda o dia de gravacao (C784) — e nunca no best_score_* do modo (C781).
	# Stage Diario sem dia (seed setada pelo chamador em teste) nao grava nada no store.
	var store_dia: DesafioDiarioStore = _store_do_dia()
	if store_dia != null and _dia_da_stage != DiaUtc.DIA_INVALIDO:
		store_dia.gravar_resultado(_dia_da_stage, points)
	_publicar_estado(GameState.STATE_LOST, false)
	animation.play("lose_animation")

# Plataformas vivas para o observador (a lista global pode guardar referencia ja liberada)
func _observar_partida() -> void:
	# Roda em todo quadro: fora de partida nada e montado, e com todas as mecanicas vistas so os estagios interessam
	if not Global.is_iniciado():
		return
	# Build publicado (registra_partidas falso) nao alimenta o observador: sem registro nem bot, nada le o acompanhamento
	if not registra_partidas:
		return
	var vivas: Array = [] if observador.todas_mecanicas_vistas() else Global.platforms.filter(
		func(p: Variant) -> bool: return is_instance_valid(p) and p is Platform
	)
	observador.observar(points, tempo_partida, vivas)


# Registro local da partida encerrada: so partida iniciada e normal (fora debug, aula e emprestada), 1 vez
func _registrar_partida_local(motivo: String) -> void:
	if not registra_partidas:
		return
	if not started or _partida_registrada:
		return
	if _partida_com_aula or _partida_emprestada or Global.partida_de_debug():
		return
	_partida_registrada = true
	# Ultima observacao: o ponto ou o estagio do mesmo quadro do encerramento entra no registro
	_observar_partida()
	if registro_partidas == null:
		registro_partidas = RegistroPartidas.new()
	var estagio: int = 0
	for indice: int in observador.estagios:
		estagio = maxi(estagio, indice)
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	registro_partidas.registrar({
		"data_hora": Time.get_datetime_string_from_system(true) + "Z",
		"pontos": maxi(0, points),
		"duracao": tempo_partida,
		"modo": String(Global.get_modo_jogo()),
		"semente": scroll_level.semente if scroll_level != null else null,
		"estagio": estagio,
		"limiares": observador.estagios,
		"mecanicas": observador.mecanicas,
		"curva": curva_dificuldade.identificador,
		"motivo": motivo,
	})


# Snapshot da partida entregue a regra do modo. f528 T6: no Diario acrescenta o dia vigente, o dia guardado
# pela Stage e o store do dia (a regra consulta a tentativa; gasto e gravacao sao sempre da Stage, no dia
# guardado) — o _ctx_partida roda por frame de fisica, entao as chaves extras so entram no modo que as usa.
func _ctx_partida() -> Dictionary:
	var ctx := {CTX_PONTOS: points, CTX_INICIADO: Global.is_iniciado(), CTX_TEMPO: tempo_partida}
	if regra != null and regra.usa_seed_do_dia():
		ctx[CTX_DIA] = _dia_utc_atual()
		ctx[CTX_DIA_DA_STAGE] = _dia_da_stage
		ctx[CTX_STORE_DIARIO] = _store_do_dia()
	return ctx


# f528 T6: store do dia desta Stage, so enquanto o modo vigente usa a seed do dia (Diario): criado sob demanda
# (uma leitura por Stage) e null nos demais modos — a UI e o gasto nunca olham o store num modo sem dia, mesmo
# depois de uma troca Diario -> Classico na mesma Stage (a recarga da fronteira vem em seguida).
func _store_do_dia() -> DesafioDiarioStore:
	if regra == null or not regra.usa_seed_do_dia():
		return null
	if _store_diario == null:
		_store_diario = DesafioDiarioStore.new()
	return _store_diario

# f670 T6: decide e dispara o envio da partida ao ranking. DEVE rodar antes de Global.set_score/gravar_resultado: o
# melhor geral e o de periodo lidos aqui sao os ANTERIORES a esta partida. Fire-and-forget: a chamada ao
# RankingService nunca recebe `await` (a derrota/recarga nao espera a rede; a corrotina vive no autoload). Partida de
# debug nunca envia nem toca os melhores de periodo (H4); so Classico/Puro/Tempo os mantem.
# Diario: `ja_enviado_hoje()` e lido aqui, mas a marcacao so vem depois da resposta do envio adiado. Sem corrida real:
# o Diario tem 1 tentativa por dia (DesafioDiarioStore), entao nao ha 2a partida do dia antes da resposta.
func _registrar_no_ranking(pontos_brutos: int) -> void:
	_id_envio_ranking = 0
	var pontos: int = maxi(0, pontos_brutos)
	var modo_id: StringName = Global.get_modo_jogo()
	var debug: bool = Global.partida_de_debug()
	var de_periodo: bool = (
		modo_id == GameModes.ID_CLASSICO or modo_id == GameModes.ID_PURO or modo_id == GameModes.ID_TEMPO
	)
	var melhor_geral: int = Global.get_best_score()
	_melhor_geral_antes = melhor_geral
	var chave_dia: String = ""
	var chave_semana: String = ""
	var melhor_dia: int = 0
	var melhor_semana: int = 0
	if de_periodo:
		var unix: float = _unix_do_ranking()
		chave_dia = RankingPeriodo.chave_dia(unix)
		chave_semana = RankingPeriodo.chave_semana(unix)
		var store: RecordePeriodoStore = _store_recorde_periodo()
		melhor_dia = store.melhor_do_dia(String(modo_id), chave_dia)
		melhor_semana = store.melhor_da_semana(String(modo_id), chave_semana)
	var decisao: Dictionary = PoliticaEnvioRanking.decide(
		modo_id, pontos, melhor_geral, melhor_dia, melhor_semana, debug, RankingService.ja_enviado_hoje()
	)
	_decisao_ranking = decisao
	if de_periodo and not debug and pontos > 0:
		_store_recorde_periodo().registrar(String(modo_id), chave_dia, chave_semana, pontos)
	if not bool(decisao["enviar"]):
		return
	var duracao_ms: int = roundi(tempo_partida * 1000.0)
	# Diario: o dia que a Stage guardou ao nascer (o da seed) e o dia marcado como enviado, nunca o do envio
	var dia_da_partida: int = _dia_da_stage if modo_id == GameModes.ID_DIARIO else -1
	_id_envio_ranking = RankingService.enviar_partida_sem_esperar(
		String(modo_id), pontos, duracao_ms, _seed_do_ranking(modo_id), dia_da_partida
	)


# f670 T6: seed enviada. Diario: o dia UTC que ESTA Stage guardou ao nascer (nunca o dia vigente na recarga); os
# demais modos: a seed da partida validada (null = sem seed, a regra comum).
func _seed_do_ranking(modo_id: StringName) -> Variant:
	if modo_id == GameModes.ID_DIARIO:
		return SeedPartida.validar(_dia_da_stage)
	var scroll_level: ScrollLevel = get_node_or_null("ScrollLevel") as ScrollLevel
	if scroll_level == null:
		return null
	return SeedPartida.validar(scroll_level.semente)


# f673 T3: resumo do envio para o overlay. Estado atual e as 2 linhas (consultados pelo overlay e pelos testes).
func resumo_derrota_estado() -> int:
	return _resumo_estado


func resumo_derrota_linhas() -> Array[String]:
	return RankingResumoDerrota.linhas(_resumo_estado, _resumo_modo, _resumo_posicao, _bloqueio_codigo)


# Chamado no `_encerrar_partida`, logo depois de `_registrar_no_ranking` (que guardou a decisao e deixou o envio
# deferido). Servico desligado ou `enviar == false` resolvem na hora; so o envio de fato disparado espera o sinal
# (ate `PRAZO_RESUMO_S` como apresentacao). O sinal so e ouvido a partir daqui: o emitido antes do disparo e ignorado.
func _iniciar_resumo_derrota() -> void:
	_resumo_modo = String(Global.get_modo_jogo())
	_resumo_espera_s = 0.0
	_resumo_posicao = 0
	_posicao_espera = false
	_bloqueio_codigo = ""
	var enviar: bool = bool(_decisao_ranking.get("enviar", false))
	var motivo: String = String(_decisao_ranking.get("motivo", ""))
	var inicial: int = RankingResumoDerrota.estado(
		RankingService.ligado, enviar, motivo, RankingResumoDerrota.NAO_CHEGOU, ""
	)
	_resumo_escuta = RankingService.ligado and enviar and _id_envio_ranking > 0
	if _resumo_escuta and not RankingService.envio_da_partida_concluido.is_connected(_on_envio_da_partida_concluido):
		RankingService.envio_da_partida_concluido.connect(_on_envio_da_partida_concluido)
	_definir_resumo(inicial)


# f693 T2b: desfecho do envio DESTA partida. Outro id (outra partida, outro modo, item antigo da fila, que nem tem id) ou
# fora da escuta (depois do 1o sinal valido) e ignorado; o `codigo` vem no proprio sinal.
func _on_envio_da_partida_concluido(id_partida: int, estado_envio: int, codigo: String) -> void:
	if not _resumo_escuta or id_partida != _id_envio_ranking:
		return
	_resumo_escuta = false
	_definir_resumo(RankingResumoDerrota.estado(true, true, "", estado_envio, codigo))
	if _resumo_estado == RankingResumoDerrota.Estado.ENVIADO:
		_pedir_posicao()


# f673 T3b (D1 = A): depois do SENT desta partida, 1 consulta `get_my_rank(modo, "daily")` em segundo plano. Nunca `await`
# aqui (botao e fluxo de derrota seguem livres); a resposta so muda o texto da linha 1 pelo sinal `posicao_obtida`.
func _pedir_posicao() -> void:
	_posicao_espera = true
	if not RankingService.posicao_obtida.is_connected(_on_posicao_obtida):
		RankingService.posicao_obtida.connect(_on_posicao_obtida)
	RankingService.consultar_posicao_sem_esperar(_resumo_modo, ESCOPO_RANKING_DERROTA)


# Posicao de outro modo, sem consulta pendente ou ja resolvida e ignorada; o ENVIADO e o unico estado que mostra numero.
func _on_posicao_obtida(modo_id: String, posicao: int) -> void:
	if not _posicao_espera or modo_id != _resumo_modo or posicao <= 0:
		return
	_posicao_espera = false
	if _resumo_estado != RankingResumoDerrota.Estado.ENVIADO or posicao == _resumo_posicao:
		return
	_resumo_posicao = posicao
	resumo_derrota_mudou.emit()


# Prazo de apresentacao (D4): sem sinal em `PRAZO_RESUMO_S` o `Enviando...` cai em `Na fila`; a escuta segue aberta, entao
# um SENT/DROPPED tardio ainda atualiza. `delta` vem do `_process` (testes injetam o tempo simulado).
func _avancar_prazo_resumo(delta: float) -> void:
	if not _resumo_escuta or _resumo_estado != RankingResumoDerrota.Estado.ENVIANDO:
		return
	_resumo_espera_s += delta
	if _resumo_espera_s >= PRAZO_RESUMO_S:
		_definir_resumo(RankingResumoDerrota.Estado.NA_FILA)


func _definir_resumo(estado: int) -> void:
	if estado == _resumo_estado:
		return
	_resumo_estado = estado
	resumo_derrota_mudou.emit()


func _unix_do_ranking() -> float:
	if relogio_ranking.is_valid():
		return float(relogio_ranking.call())
	var relogio_do_dia: Callable = Global.relogio_do_dia()
	if relogio_do_dia.is_valid():
		return float(relogio_do_dia.call())
	return Time.get_unix_time_from_system()


func _store_recorde_periodo() -> RecordePeriodoStore:
	if recorde_periodo == null:
		recorde_periodo = RecordePeriodoStore.new()
	return recorde_periodo


# Recarga real da Stage (troca de cena). Fallback de `_recarregar_stage`; a track da animacao de derrota NAO a chama.
func _recarregar_cena_real() -> void:
	get_tree().change_scene_to_file("res://scenes/Stage.tscn")


# Method track no fim de `lose_animation` (1,5 s): a derrota nao recarrega mais a cena sozinha. No Zen (sem derrota)
# nada acontece. O estado publicado segue `lost` (`_encerrar_partida`).
func _on_animacao_derrota_terminou() -> void:
	if regra.reposiciona_ao_cair():
		return
	_abrir_derrota_overlay()


# f673 T5 (D2): abre o overlay sem pausar a arvore (pausaria os timers do envio) e congela o mundo atras dele pelo gate
# `Global.set_iniciado(false)`, que scroll, geracao de linhas e Player ja respeitam. O estado publicado segue `lost`.
func _abrir_derrota_overlay() -> void:
	if derrota_overlay == null or derrota_overlay.esta_aberto():
		return
	_congelar_mundo(true)
	derrota_overlay.definir_permite_jogar_de_novo(regra.permite_reiniciar_pela_pausa())
	derrota_overlay.definir_pontos(str(maxi(points, 0)))
	_atualizar_resumo_do_overlay()
	# f752 T4: os 2 icones `recorde` da placa seguem o mesmo predicado do efeito (`_recorde_novo_pendente`, consumido abaixo)
	derrota_overlay.definir_recorde_novo(_recorde_novo_pendente)
	derrota_overlay.abrir()
	# f748 T10 corr1 (D2-A): o `recorde` sai com a placa aberta (sobre os pontos), nao na queda; consome o campo
	if _recorde_novo_pendente:
		_recorde_novo_pendente = false
		_disparar_recorde()


func _congelar_mundo(congelar: bool) -> void:
	Global.set_iniciado(not congelar)


# Empurra as 2 linhas do estado atual do resumo (abertura e cada mudanca do estado do envio)
func _atualizar_resumo_do_overlay() -> void:
	if derrota_overlay != null:
		# Retido por falta de conta: o botao de conta aparece com o rotulo do destino; a derrota segue acionavel
		var precisa := _resumo_estado == RankingResumoDerrota.Estado.PRECISA_CONTA
		var rotulo: String = String(RankingResumoDerrota.texto_precisa_conta(_bloqueio_codigo)[1]) if precisa else ""
		derrota_overlay.definir_precisa_conta(precisa, rotulo)
		derrota_overlay.definir_resumo(resumo_derrota_linhas())


# Saidas do overlay: cada uma ajusta as flags de Global e recarrega a Stage 1x pela seam `_recarregar_stage`
func _jogar_de_novo_da_derrota() -> void:
	_sair_da_derrota(true, "")


func _ver_ranking_da_derrota() -> void:
	_sair_da_derrota(false, String(Global.get_modo_jogo()))


func _menu_da_derrota() -> void:
	_sair_da_derrota(false, "")


# Corpo unico das 3 saidas: guarda de reentrada (1 saida por Stage) + flags de Global + recarga 1x
# Unica escrita de Global.iniciar_ao_nascer / ranking_ao_nascer_modo na derrota
func _sair_da_derrota(iniciar: bool, ranking_modo: String) -> void:
	if _saida_derrota_pedida:
		return
	_saida_derrota_pedida = true
	Global.iniciar_ao_nascer = iniciar
	Global.ranking_ao_nascer_modo = ranking_modo
	_recarregar_stage()

# Callback para quando o jogador ganha um ponto
func _on_player_add_point():
	# f527 T4: a plataforma do pouso (a pontuada) e o alvo do reposicionamento do Zen; sem tipo: pode ser liberada depois
	_ultima_plataforma = player.actual_platform
	add_point()
	_contar_pouso_seguido()
	_avancar_seta_ao_pousar()


# f753 T5: conta o pouso so com o scroll andando (mundo parado da aula nao conta); o 3o seguido emite `pontuou_3`
func _contar_pouso_seguido() -> void:
	# f754 T20: o palco e estatico, entao o pouso nele conta mesmo com o scroll em 0; sem palco a guarda segue valendo
	if player.scroll_efetivo() <= 0.0 and not _mundo_suspenso:
		return
	_pousos_seguidos += 1
	if _pousos_seguidos == POUSOS_PARA_PONTUOU_3:
		_emitir_tutorial(&"pontuou_3")

# Coleta do pouso do jogador: resolve o tipo no registro e guarda no estado da partida. Com o gancho de
# modos desligado e sem palco montado a coleta e ignorada (o estado segue vazio); tipo desconhecido nao ativa nada.
func _coletar_power_up(tipo: StringName) -> void:
	if tipo == &"":
		return
	# f754 T24: com palco montado o feedback vale mesmo com power-ups desligados (Puro, Zen, Diario); sem palco, a coleta e ignorada
	if not power_ups_habilitados and not _coleta_sem_efeito():
		return
	var power_up: PowerUp = PowerUps.resolver(tipo)
	if power_up == null:
		return
	# f754 T24: com palco montado os ticks do mundo estao congelados e o efeito nunca expiraria (vazaria para o jogo real):
	# so o feedback (som, clipe do gecko e brilho); a `pegou_power_up` do Player basta para concluir o passo
	if not _coleta_sem_efeito():
		power_up_estado.coletar(power_up)
		_coleta_no_pouso = true
	powerupcollectaudio.play()
	# f748 T7: clipe powerup do gecko + brilho na posicao do item (o icone ja esta em `collect`; sem ele, a plataforma)
	player.tocar_powerup()
	if efeitos == null or not is_instance_valid(efeitos):
		return
	EfeitoOneShot.disparar(efeitos, "brilho", _posicao_do_item_coletado())


# f754 T24: coleta so com feedback (palco da aula montado: ticks do mundo congelados, o efeito nunca expiraria)
func _coleta_sem_efeito() -> bool:
	return _mundo_suspenso


# Posicao global do item recem-coletado: o icone em `collect` da plataforma do pouso; sem ele, a propria plataforma
func _posicao_do_item_coletado() -> Vector2:
	var plataforma: Platform = player.actual_platform if is_instance_valid(player.actual_platform) else null
	if plataforma == null:
		return player.global_position
	if is_instance_valid(plataforma.icone_em_coleta):
		return plataforma.icone_em_coleta.global_position
	return plataforma.global_position


# f774 T5: o efeito visual so vive com a partida iniciada, o gecko vivo e o mundo real a correr (aula suspensa e derrota nao ligam)
func _efeito_visual_permitido() -> bool:
	return Global.is_iniciado() and not _mundo_suspenso and not player.is_end()


# f774 T5: liga/desliga o ciclo de cor e os brilhos da pocao (Camaleao) e a tinta fria do relogio (Desacelera) a cada frame de
# fisica. Mundo suspenso (palco da aula): nada avanca. Fora da partida viva: tudo limpo. `cor_livre`/colisao nao passam por aqui.
func _atualizar_efeito_visual(delta: float) -> void:
	if efeito_visual == null:
		return
	if _mundo_suspenso:
		return
	if not _efeito_visual_permitido():
		_limpar_efeito_visual()
		return
	efeito_visual.avancar(delta)
	var pocao: bool = efeito_visual.pocao_ativa()
	var cor_visual: int = -1
	if pocao and not efeito_visual.ciclo_parado_na_cor_real():
		cor_visual = efeito_visual.cor_do_ciclo()
	_aplicar_cor_visual(cor_visual)
	pocao_brilhos.avancar(delta, pocao, player, efeitos)
	if fundo != null and is_instance_valid(fundo):
		fundo.definir_relogio(efeito_visual.relogio_ativo(), power_up_estado.fator_scroll())


# f774 T5: so chama o Player quando a cor visual muda (-1 = volta aos frames de `Player.color`)
func _aplicar_cor_visual(cor: int) -> void:
	if cor == _cor_visual_aplicada:
		return
	_cor_visual_aplicada = cor
	if cor < 0:
		player.limpar_cor_visual()
	else:
		player.definir_cor_visual(cor)


# f774 T5: derrota, volta ao menu e reinicio: override do gecko, cadencia dos brilhos e tinta do fundo zerados
func _limpar_efeito_visual() -> void:
	if efeito_visual == null:
		return
	_aplicar_cor_visual(-1)
	pocao_brilhos.avancar(0.0, false, player, efeitos)
	if fundo != null and is_instance_valid(fundo):
		fundo.definir_relogio(false)


# Texto do campo `powerup.efeito` da ponte: o efeito visual que de fato esta na tela ("" fora da partida viva)
func _efeito_publicado() -> String:
	if efeito_visual == null or not _efeito_visual_permitido():
		return ""
	if efeito_visual.pocao_ativa():
		return "pocao"
	if efeito_visual.relogio_ativo():
		return "relogio"
	return ""


# f562 T6 (D2): expiracao do temporizado (Camaleao/Desacelera) so toca em partida em curso
func _on_power_up_expirou(_power_up: PowerUp) -> void:
	if str(ultimo_estado.get("state", "")) != GameState.STATE_PLAYING:
		return
	powerupexpireaudio.play()

# Power-up inicial de debug (`?powerup=`, Global.power_up_inicial) ao iniciar a partida. "" = nenhum; o PowerUpDeTeste
# nao esta no registro de producao, entao e resolvido aqui; os demais nomes passam pelo registro (desconhecido = nada).
func _ativar_power_up_inicial() -> void:
	var nome: String = Global.power_up_inicial
	if nome == "":
		return
	var power_up: PowerUp = null
	if StringName(nome) == PowerUpDeTeste.NOME_PADRAO:
		power_up = PowerUpDeTeste.new()
	else:
		power_up = PowerUps.resolver(StringName(nome))
	if power_up == null:
		return
	power_up_estado.coletar(power_up)

# Campo `powerup` da ponte lido do estado da partida: restante arredondado para cima (como GameState.build)
func _powerup_atual() -> Dictionary:
	var ativo: PowerUp = power_up_estado.ativo()
	return {
		"ativo": "" if ativo == null else String(ativo.nome),
		"restante": ceili(power_up_estado.restante()),
		"carga": power_up_estado.carga(),
		"efeito": _efeito_publicado(),
	}

# f563 T9: campo `musica` da ponte ({estagio, atenuado}) lido do MusicManager (autoload): o clipe vigente e a
# atenuacao da pausa. A pausa congela a fisica, entao _pausar/_retomar/_sair_da_pausa republicam por conta propria.
func _musica_atual() -> Dictionary:
	return {"estagio": MusicManager.estagio_atual(), "atenuado": MusicManager.esta_atenuado()}


# Relogio restante do Contra o tempo (f524 T5): max(0, limite - tempo) para cima, inteiro. Fora do modo `tempo` e 0
# (o campo nunca muda nos outros modos). Le o limite a cada chamada (Global.limite_tempo_s: seam ou .tres).
func _relogio_atual() -> int:
	if Global.get_modo_jogo() != GameModes.ID_TEMPO or _partida_emprestada:
		return 0
	return ceili(maxf(0.0, Global.limite_tempo_s() - tempo_partida))


# f530 T4: campo `alvo` da ponte — {alinhado: bool, dx: int} do pouso reto lido da arvore: as elegiveis da linha
# de cima da plataforma de apoio (excluida ela mesma, como em cor_no_pouso), da cor do gecko, na MESMA janela de
# chegada do sorteio de cor de Player.change_color_random (dt_chegada = tempo_de_pulo(scroll_efetivo) pelo scroll
# que de fato move o mundo, espera = ESPERA_MAXIMA_S), reduzidas ao par do gecko com wrap horizontal. Sem apoio
# (gecko no ar) ou fora de playing: {alinhado: false, dx: 0} — o roteiro de smoke nao toca fora da partida.
func _alvo_atual(state: String) -> Dictionary:
	if not _alvo_ativo or state != GameState.STATE_PLAYING or not is_instance_valid(player.actual_platform):
		return {"alinhado": false, "dx": 0}
	var alvos: Array = ReachableColors.alvos_da_linha_acima(
		ReachableColors.entradas_de_plataformas(Global.platforms, player.actual_platform),
		player.actual_platform.global_position.y,
		int(Global.cor_gecko),
		float(PlayArea.LARGURA),
		ReachableColors.tempo_de_pulo(player.scroll_efetivo()),
		SCRIPT_PLAYER.ESPERA_MAXIMA_S
	)
	return ReachableColors.alinhamento_do_alvo(alvos, player.global_position.x)

# f527 T8: relogio entregue ao HUD. Ativo = a regra do modo atual tem relogio e a partida nao esta em `lost`;
# o restante e o ultimo publicado (o HUD nao conhece modo nem estado publicado).
func _relogio_para_hud() -> Dictionary:
	var tem: bool = regra.tem_relogio()
	var perdida: bool = ultimo_estado.get("state", "") == GameState.STATE_LOST
	var publicado: Dictionary = ultimo_estado.get("relogio", {})
	return {"ativo": tem and not perdida, "restante": float(publicado.get("restante", 0))}


# f751 T7: `pop` do numero quando os pontos mudam. O pop parte da posicao de repouso do layout (`_pontos_y_repouso`), nunca
# da corrente: um pop em curso e morto e o rotulo volta ao repouso antes do seguinte, entao rajadas de pontos nao acumulam
# deslocamento. Posicao sempre em pixel inteiro (UiMovimento); sem escala.
func _pop_pontos() -> void:
	_cancelar_pop_pontos()
	var mov := UiHelpers.movimento()
	if not mov.pronto():
		return
	_pop_pontos_tween = mov.pop(pointslabel)
	if _pop_pontos_tween != null:
		_pop_pontos_tween.finished.connect(_cancelar_pop_pontos)

# Mata o pop em curso e devolve o rotulo ao repouso do layout (tambem apos o fim natural do pop e a cada apply_layout)
func _cancelar_pop_pontos() -> void:
	if _pop_pontos_tween != null and _pop_pontos_tween.is_valid():
		_pop_pontos_tween.kill()
	_pop_pontos_tween = null
	pointslabel.position = Vector2(pointslabel.position.x, _pontos_y_repouso)

# Adiciona um ponto à pontuação e atualiza a interface
func add_point():
	# points inicia em -1: o pouso inicial na plataforma de partida leva a 0 e nao conta; o 1o ponto real leva 0 -> 1
	var points_antes: int = points
	var coleta_no_pouso: bool = _coleta_no_pouso
	_coleta_no_pouso = false
	if points < 0:
		# Ponto de partida: vira 0 sem consultar a regra do modo (a regra de pontuacao nunca ve esse ponto)
		points = 0
	else:
		# Pontos efetivos de 1 ponto bruto pela regra do modo (Classico: 1)
		points += regra.pontuar(1)
	# f754 T20: os pontos da aula (palco) nao entram na curva de dificuldade; `restaurar_mundo` devolve os do mundo
	if not _mundo_suspenso:
		dificuldade.set_pontos(points)
	var texto_pontos := str(points)
	var pontos_mudou: bool = pointslabel.text != texto_pontos
	pointslabel.text = texto_pontos
	if pontos_mudou:
		_pop_pontos()
	# f562 T3: som do pouso que pontua (0 -> 1...; nao no pouso inicial nem depois da derrota); com coleta no mesmo pouso atenua (D4)
	if SfxRegras.pontua_som(points_antes, str(ultimo_estado.get("state", ""))):
		var agora_ms: int = int(relogio_ms.call()) if relogio_ms.is_valid() else Time.get_ticks_msec()
		# Suprimido pelo cooldown: nao muda volume nem toca
		if SfxRegras.cooldown_livre(agora_ms, _ultimo_land_point_ms, LAND_POINT_COOLDOWN_MS):
			_ultimo_land_point_ms = agora_ms
			landpointaudio.volume_db = LAND_POINT_ATENUADO_DB if coleta_no_pouso else 0.0
			landpointaudio.play()
	# Ponto tardio depois da derrota nao republica: o estado publicado segue `lost`, com o score do instante da queda.
	if ultimo_estado.get("state", "") == GameState.STATE_LOST:
		return
	_publicar_estado(GameState.STATE_PLAYING, true)

# Inicia o jogo escondendo menus e mostrando o jogador
func _on_Play_button_down():
	# Idempotente: toque + button_down emulado, toque durante a derrota ou jump preso nao reiniciam nada
	if started:
		return
	# f528 T6: o mesmo predicado do estado do botao decide as tres entradas de inicio (Play, acao `jump` do
	# _process, toque do _input). Bloqueado, nada comeca — sem started, sem tutorial, sem som, sem
	# partida_iniciada; liberado, a tentativa do dia e gasta ANTES do started (conta mesmo que o app feche
	# logo depois, D7), sempre no dia que a Stage guardou ao nascer.
	if not _pode_iniciar():
		_bloquear_inicio()
		return
	# f562 T7: cue do Play (button_down, jump e toque passam por aqui); so depois do predicado, o botao desabilitado nao toca
	UiSfx.click()
	var store_dia: DesafioDiarioStore = _store_do_dia()
	if store_dia != null:
		store_dia.gastar_tentativa(_dia_da_stage)
	started = true
	_aplicar_visibilidade_pontos()
	# Musica da partida: o bioma de agora (estagio vigente com ?progresso=, ou o sorteado do Zen)
	MusicManager.definir_estagio(fundo.bioma)
	partida_iniciada.emit()
	_mostrar_menu(false)
	player.visible = true
	Global.set_iniciado(true)
	_preparar_tutorial_da_partida()
	if aula_ativa:
		_partida_com_aula = true
		_emitir_tutorial(&"aula_comeca")
	_publicar_estado(GameState.STATE_PLAYING, true)


# f528 T6: predicado UNICO do inicio, citado nos dois lados — a acao que inicia (as tres entradas) e o
# estado do Play no menu (C779, sem divergencia entre o que o botao promete e o que a acao faz). A regra
# do modo decide com o ctx vigente; o Diario nega o dia ja jogado, o relogio invalido e a Stage aberta na
# virada (o bloqueio dessa recarga com a seed do dia novo, C783); os demais seguem o default neutro (true,
# inicio como hoje, C786).
func _pode_iniciar() -> bool:
	return regra.pode_iniciar(_ctx_partida())


# f528 T6: o predicado negou o inicio. So o Diario chega aqui; o caso acionavel e a virada com a Stage
# aberta (dia da Stage != dia vigente, dia novo valido com tentativa disponivel): recarrega a Stage no
# menu — a nova nasce com a seed do dia novo e o Play seguinte gasta a tentativa de d+1 (a do dia antigo
# segue intacta, C783). Dia ja jogado ou relogio invalido (sentinela): nada comeca (C776/C785).
func _bloquear_inicio() -> void:
	var store_dia: DesafioDiarioStore = _store_do_dia()
	if store_dia == null:
		return
	var dia: int = _dia_utc_atual()
	if dia == DiaUtc.DIA_INVALIDO or dia == _dia_da_stage:
		return
	if not store_dia.tentativa_disponivel(dia):
		return
	_recarregar_stage()


# f528 T6 (D3/D4): UI do dia no menu — reavaliada ao nascer a Stage (menu aberto), na troca de modo
# (_fechar_modos) e quando o menu volta a aparecer (_mostrar_menu(true)). O estado do Play e o MESMO
# predicado do inicio (`_pode_iniciar`): bloqueado, o botao mostra o texto do dia no estilo do Play
# desabilitado (D3, "Ja jogado hoje", sem contagem regressiva); o placar do Diario le o resultado do dia
# vigente (D4: o recorde proprio do dia — o Best do menu; o Last e a partida do dia, a mesma coisa num
# modo de uma tentativa), nunca o best_score_* do modo. Nao reavalia por frame: a virada com a Stage
# aberta e resolvida pela recarga do primeiro inicio bloqueado (C783), nao por polling do relogio.
func _aplicar_ui_dia() -> void:
	var bloqueado: bool = not _pode_iniciar()
	_ui_dia_bloqueada = bloqueado
	playbutton.disabled = bloqueado
	if bloqueado:
		_definir_texto_play(TEXTO_DIA_JA_JOGADO, TAMANHO_TEXTO_DIA, true)
	else:
		_definir_texto_play(_texto_play_original, UiHelpers.TAMANHO_BOTAO, false)
	var store_dia: DesafioDiarioStore = _store_do_dia()
	if store_dia != null:
		var resultado: int = store_dia.resultado_do(_dia_utc_atual())
		bestscore.text = "Melhor pontuação: " + str(resultado)
		lastscore.text = "Última pontuação: " + str(resultado)
	else:
		bestscore.text = "Melhor pontuação: " + str(Global.get_best_score())
		lastscore.text = "Última pontuação: " + str(Global.get_last_score())
	_layout_hud(_tamanho_visivel, safe_area)

# Monta e publica o estado na ponte do smoke (no-op fora de web debug); score nunca negativo (points inicia em -1)
func _publicar_estado(state: String, alive: bool) -> void:
	_estagio_publicado = dificuldade.estagio()
	_aviso_publicado = _aviso_atual() and state != GameState.STATE_LOST
	_posicao_publicada = _posicao_atual()
	_alpha_publicado = _alpha_atual() if state != GameState.STATE_LOST else 0.0
	_powerup_publicado = _powerup_atual()
	_relogio_publicado = _relogio_atual()
	_alvo_publicado = _alvo_atual(state)
	_musica_publicada = _musica_atual()
	_pulos_publicado = player.pulos
	_dx_publicado = roundi(player.deslocamento_x)
	ultimo_estado = GameState.build(
		maxi(points, 0),
		Global.get_best_score(),
		state,
		alive,
		roundi(Global.get_volume_music() * 100.0),
		roundi(Global.get_volume_sfx() * 100.0),
		aula_aberta(),
		_estagio_publicado,
		_aviso_publicado,
		float(_posicao_publicada.x),
		float(_posicao_publicada.y),
		_alpha_publicado,
		str(_powerup_publicado["ativo"]),
		float(_powerup_publicado["restante"]),
		int(_powerup_publicado["carga"]),
		String(Global.get_modo_jogo()),
		_relogio_publicado,
		bool(_alvo_publicado["alinhado"]),
		int(_alvo_publicado["dx"]),
		player.is_on_floor(),
		int(_musica_publicada["estagio"]),
		bool(_musica_publicada["atenuado"]),
		str(_powerup_publicado["efeito"]),
		_pulos_publicado,
		float(_dx_publicado),
	)
	GameState.publish(ultimo_estado)
