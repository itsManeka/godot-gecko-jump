# Estrutura do codigo

## Contexto

Mapa de `scenes/` e `scripts/`: quem e cada arquivo e o que ele decide. O `.claude/CLAUDE.md` so aponta para cá. Regras
de negocio dos modos e power-ups: [`modos-e-power-ups.md`](modos-e-power-ups.md); musica, sons e ranking tem arquivo
proprio nesta pasta. Valores numericos (duracoes, fatores, limites) vivem nos `.tres` e nas constantes de cada script,
nunca aqui.

## Regras

### `scenes/`

- Stage (fluxo, pontuacao), Player, Platform (corpo em 3 fatias montadas por codigo e clipes da folha da cor; ADR 0016), RunningPlatforms (gerador).
- ScrollLevel: scroll vindo da curva de dificuldade, com avanco suavizado quando o gecko sobe acima do limite de topo.
- PowerUpHud: pastilha do power-up ativo com o `idle` do item pego (pocao ou relogio, anima pelas duracoes do clipe) e a
  barra de duracao; pastilha da carga com o `idle` do `coracao`, logo abaixo da ativa ou, sem temporizado, no lugar
  dela. Os icones vem da fonte unica `PowerUpDesenho` e animam pelo tempo.
- TouchControls: toque -> acoes de input, esquemas A/B selecionaveis (nomes de apresentacao Flick e Joy invisivel), B
  padrao (ADR 0013).
- PauseBotao / PauseOverlay: pausa por toque, clique e acao `pause` (Continuar/Reiniciar/Opcoes/Sair, Diario sem
  Reiniciar; ADR 0008).
- OpcoesBotao / OptionsScreen: volumes, modo de toque, sensibilidade do modo Flick (A) com ele ativo, Ver tutorial,
  Privacidade -> PrivacidadeScreen / ApagarDadosDialogo.
- TutorialAula: pecas visuais da aula (veu da zona, frase, `dedo`, `aponta` sobre o alvo, `check`, botao Pular e, no roteiro
  de teclado, as teclas `tecla` do passo), montadas por codigo sobre a partida parada; a aula de 10 passos e o unico
  tutorial (ADR 0021). Reabre pelo "Ver tutorial" das opcoes (sem touchscreen, abre a aula de teclado).
- LevelUpFrame: vinheta branca nas 4 bordas da safe area que pulsa na troca de bioma (varios estagios da curva podem mostrar o mesmo).
- ModoBotao / ModosScreen: botao `Modo: <rotulo>` acima do Play e tela de modos em carrossel; so com o jogo nao iniciado.
- RankingBotao / RankingTela: botao Ranking no slot do menu e tela de ranking; so com o jogo nao iniciado.
  RankingLista (lista rolavel: linhas, rodape, arrasto e barra) e filha da RankingTela, por codigo, sem `.tscn`.
- DerrotaOverlay: fim de jogo com o resumo do envio e Jogar de novo / Ver ranking / Menu; abre so no fim da animacao de
  derrota.
- ContaTela: telas de conta do ranking numa cena so, montada por codigo na camada 12 (abaixo do dialogo de apelido):
  menu Conta, Entrar, Criar conta, Recuperar senha, Google (nativo ou por codigo) e Verificar e-mail. Abre so por acao do
  jogador (nunca no boot). Regras em [ADR 0023](../docs/adr/0023-conta-no-ranking-online.md) e
  [ADR 0024](../docs/adr/0024-login-google-nativo-no-android.md).
- Fundo: fundo de gameplay (CanvasLayer abaixo do jogo, criado pela Stage): um grupo por bioma com ceu e tres camadas
  de parallax, offset comum e particulas animadas pela folha da esteira; o bioma segue o campo `bioma` do estagio com crossfade e, no Zen,
  e sorteado uma vez por partida. As particulas caem em diagonal para a esquerda (como na esteira, com wrap na largura)
  e descem tambem com o scroll, num parallax proprio acima da camada mais proxima; paradas no menu e na pausa. Com o
  relogio ativo, multiplica a tinta fria nos sprites (fade proprio) e deriva as particulas pelo fator do scroll.
- Nevoa: nuvem da base (CanvasLayer na mesma camada do fundo, criada logo depois dele): duas faixas opacas por bioma
  com a tinta do bioma; a opacidade de cada grupo segue o crossfade do Fundo, e a tinta fria do relogio vem do Fundo.
  Oculta no Zen e sob sem derrota.

### `scripts/` — nucleo e estado

- Global.gd (autoload: plataformas, estado), Enums.gd (cores, tipos de plataforma, COR_INICIAL).
- ScoreKeeper.gd (pontuacao e recorde, sem I/O), BestScoreStore.gd (recorde por modo: `user://best_score_<id>.cfg`;
  Classico em `user://best_score.cfg`), OptionsStore.gd (opcoes em `user://`; buses Music/SFX).
- PlatformTypePicker.gd (tipo do gerador), StaticPlatformColors.gd (cores das estaticas iniciais), ambos sem cena.
- RowSeed.gd (rng por linha da partida com seed: indice pelo y local e canais layout/cor_movel; `ScrollLevel.semente`),
  InitialRows.gd (ys das linhas iniciais pela altura visivel), MovingRowFill.gd (x pre-colocados das linhas moveis a
  partir do ponto de nascimento), ReachableColors.gd (cor do gecko alcancavel no pouso e nas plataformas moveis), todos
  sem cena.
- PlayArea.gd: largura jogavel, fonte unica de wrap, fantasma, cor do pouso e gerador.
- CameraFollow.gd: limite de topo do gecko e avanco suavizado do excesso de subida, sem cena.
- PauseState.gd: pausa = `get_tree().paused`, nunca `Global.iniciado`; sem cena (ADR 0008).
- TutorialFlag.gd: flag do tutorial no OptionsStore: `tutorial/visto` (a aula). Nao ha flag por mecanica (ADR 0021).
- TutorialDados.gd: le e valida os roteiros `assets/tutorial/<nome>.json` (copias do export da esteira): `primeira_partida`
  (toque) e `primeira_partida_teclado`; a Stage escolhe qual abrir pelo dispositivo. Sem cena.
- TutorialEventos.gd: barramento dos eventos do tutorial (`evento(nome)`), criado pela Stage e injetado no Player.
- TutorialRunner.gd: runner puro da aula (passo ativo por `quando`/`conclui`), sem UI nem no (ADR 0019; so a aula, ADR 0021).
- TutorialPalco.gd: monta o palco de um passo (plataformas, gecko e itens) em descritores puros, sem cena nem `Global`.
- PalcoDaAula.gd: aplica o palco do passo na partida: suspende o mundo real (scroll e plataformas), instancia as
  plataformas dos descritores do `TutorialPalco` num no proprio da Stage, posiciona o gecko e restaura o mundo ao sair.
  A Stage mantem a API publica do palco e delega para ele; o runner da aula segue na Stage.
- TutorialPassoDados.gd: modelo de apresentacao de um passo (frase, alvo, gesto do dedo), sem cena.
- RegistroPartidas.gd: registro local das partidas encerradas em `user://registro_partidas.json` (os 100 mais recentes) e
  uma linha de log por registro, so em build debug. Sem cena.

### `scripts/` — efeitos one-shot (poeira, salto, brilho, recorde; `respingo` sem consumidor)

- EfeitoOneShot.gd (Sprite2D, sem cena): componente generico dos efeitos da esteira. `disparar(container, nome, posicao)`
  carrega a folha de `assets/efeitos/<nome>/` (cache por nome), toca o clipe `play` uma vez na posicao global pedida,
  com a origem no pivo do JSON, e libera o no ao fim. `seguir_x(alvo)` faz o efeito acompanhar o x de um alvo (ex.:
  plataforma movel), so no x; sem alvo, o x fica fixo. `seguir(alvo, deslocamento)` acompanha x e y (posicao absoluta
  a cada quadro, nunca delta) e `disparar_reservado` cria o efeito fora do teto `LIMITE_VIVOS` (teto de quem dispara). O teto de vivos por container e a constante `LIMITE_VIVOS`: o
  disparo acima dele e descartado. Falha de leitura ou clipe ausente vira erro e nenhum no; pausa da arvore congela o
  quadro. Quem chama decide quando e onde disparar; o componente nao conhece gecko, pouso nem Stage.

### `scripts/` — gecko (folha e cores)

- SheetLoader.gd monta o `SpriteFrames` a partir da folha e do JSON da esteira (`assets/gecko/`, celula 64x64).
- GeckoFrames.gd le e parseia o JSON uma vez (cache) e entrega o `SpriteFrames` por cor, recolorido na carga sobre
  `assets/gecko/gecko.png` (verde = original).
- GeckoVariantes.gd traz as rampas das 4 cores (3 tons de corpo cada); PaletaRecolor.gd aplica a troca dos 3 tons.
  Mudar a cor de uma variante = editar a rampa, nunca o PNG.

### `scripts/` — toque

- TouchClassifier.gd (lado do toque para o esquema B), TouchMode.gd (modos A/B, nomes Flick e Joy invisivel: enum, padrao
  B e validacao do valor salvo), TouchTuning.gd (valores de sensacao do toque — zona morta, flick, janela, rearme e
  sensibilidade do A — um simbolo cada), TouchScheme.gd / TouchSchemes.gd / TouchSchemeA/B.gd (contrato e esquemas; ADR
  0013). Todos sem cena.

### `scripts/` — dificuldade e plataformas

- DifficultyCurve.gd / DifficultyStage.gd (curva de dificuldade; ADR 0007), DifficultyState.gd (progresso da partida:
  pontos e tempo, snapshot, sinal `estagio_mudou`).
- PlatformModifier(s).gd + PlatformNarrower/PlatformCrumble/PlatformColorCycle.gd (mecanicas de plataforma; ADR
  0009/0010). Todos sem cena. A troca de cor da cicladora e o aviso da plataforma so correm com a partida iniciada
  (`Global.is_iniciado()`): ficam parados no menu e sob o overlay de derrota, e seguem no modo sem derrota (#63).
- PlatformVisuais.gd: cor -> familia da esteira (`assets/plataformas/<familia>/`), carregada pelo `SheetLoader.gd` com
  cache por familia, o topo do desenho de cada familia (`TOPO_DESENHO`, bbox com enfeites) e a superficie do miolo
  (`SUPERFICIE_MIOLO`, que ancora as fatias da `Platform` aos pes do gecko com `FOLGA_PES_GECKO` = 2,604, a base cheia do pe; o `Player` ancora o sprite pousado nessa linha). Sem cena (ADR 0016).

### `scripts/` — power-ups

- PowerUp.gd / PowerUpState.gd: contrato com hooks virtuais de padrao neutro `ignora_cor()`/`fator_scroll()` e estado
  agregado de ativo/carga; sem cena (ADR 0014).
- PowerUps.gd: registro nome -> script; producao registra camaleao, desacelera e segunda_chance, fakes so via
  `registrar`.
- PowerUpCamaleao.gd / PowerUpDesacelera.gd: power-ups reais (cor livre; scroll multiplicado por um fator). Duracao e
  fator vem de `power_ups.tres`.
- PowerUpConfig.gd: le `ressources/power_ups.tres`, com o fallback do ADR quando ausente ou invalido.
- PowerUpDraw.gd: sorteio do tipo por `raridade_power_up` e `pesos_power_ups` da curva; rng dedicado.
- PowerUpDesenho.gd: fonte unica dos comandos de desenho; os 3 tipos reais viram o quadro 32x32 do clipe `idle` do item
  da esteira (`assets/itens/{pocao,relogio,coracao}/`, lidos pelo `SheetLoader`); glifo 4x4 derivado do nome so para
  tipo sem forma (fakes).
- PowerUpIcone.gd: icone 32x32 sobre a plataforma elegivel, centrado, apoiado na superficie da plataforma (ADR 0020); ciclo spawn ->
  idle (loop) -> collect; anima pelas `durations` do JSON (`tempo` injetavel, so avanca em `_process`). Sem flutuacao
  por codigo: o `idle` ja move o item.
- PowerUpDeTeste.gd: fake dos testes, nunca no registro de producao.
- PowerUpEfeitoVisual.gd: estado visual do temporizado ativo, derivado do `PowerUpState` (pocao pelo `cor_livre()`,
  relogio pelo `fator_scroll()`): cor do ciclo da pocao, periodo e parada na cor real no aviso de fim. Sem cena e sem rng.
- PocaoBrilhos.gd: emissor dos brilhos em volta do gecko com a pocao ativa: cadencia constante, posicoes por tabela fixa
  e teto proprio de vivos; os brilhos nascem no `Efeitos` da Stage e seguem o gecko. Sem cena.

### `scripts/` — fundo, nuvem e medicao de FPS

- FundoBiomas.gd: tabela bioma -> cenario, lida de `assets/cenarios/<bioma>/cena.json` (texturas, fatores de parallax,
  particulas e faixas da base). Ordem dos biomas: manha, ceu, por_do_sol, noite. Falha de leitura vira erro explicito,
  nunca tabela parcial. Sem cena.
- FundoParallax.gd: regra pura do offset com wrap na altura da propria textura e da quantidade de tiles por camada.
- NevoaRegime.gd (constantes da nuvem) e NevoaRegra.gd (altura e opacidade pelo regime; opacidade efetiva de N faixas
  sobrepostas). Velocidade, periodo e altura de cada faixa vem do `cena.json` da base, nao daqui.
- FundoCamuflagem.gd: medida de camuflagem do fundo por bioma, contra as cores do jogo (diferenca de cor em Lab sobre
  os pixels visiveis de cada PNG); usada pelo teste de camuflagem. Sem cena.
- FpsMedicao.gd (agregador puro) e FpsColetor.gd (no coletor): instrumento de FPS, ligado pela flag `--fps` so em build
  nativo de debug; a Stage cria o coletor com a flag. Comando e registro em [`docs/medicao-fps-cenario.md`](../docs/medicao-fps-cenario.md).

### `scripts/` — modos de debug dos smokes (so build debug)

- DebugArgs.gd: args de usuario do nativo debug, `--nome=valor` depois de `--`.
- ModoCorInicial.gd (`?cor=mel|grama|gelo|cogumelo`: cor inicial do gecko e da 1a linha, via `Global.cor_inicial_efetiva()`;
  release ignora).
- ModoTutorialVisto.gd (`?tutorial=`), ModoProgressoInicial.gd (`?progresso=`), ModoPowerUpInicial.gd (`?powerup=`:
  power-up ativo ao iniciar), ModoTempoInicial.gd (`?tempo=<s>`: duracao do Contra o tempo), ModoDiaInicial.gd
  (`?dia=<int>`: dia UTC forcado do Desafio diario via `Global.relogio_do_dia()`), ModoToqueInicial.gd (`?toque=`),
  ModoMolduraFixa.gd (`?moldura=fixa`), ModoMolduraLenta.gd (`?moldura=lenta`: pulso em camera lenta), ModoSemDerrota.gd
  (`?semderrota=1`), ModoSemRolagem.gd (`?semrolagem=1`: zera a rolagem da curva; camera e queda seguem), ModoIdleParado.gd (`?idleparado=1`: o `idle` das plataformas e dos itens fica no quadro 0),
  ModoRankingFalso.gd (`?ranking=falso`, nativo `-- --ranking=falso`: liga o `RankingService` sob automacao com o
  transporte falso RankingBackendFalso.gd, sem rede e sem tocar os arquivos locais do jogador; so debug).
  ModoContaFalso.gd (`?conta=anonima|real|sem-apelido|nao-verificada`: estado de conta simulado pelo falso; so com
  `?ranking=falso`, so debug; release e valor fora da lista sao ignorados).

### `scripts/` — UI e modos de jogo

- UiKit.gd: leitor do kit (`assets/ui/kit/ui.json`, fonte de verdade): pecas por estado (`StyleBoxTexture`), estilos de
  texto (escala x nativo), icones e o bloco `movimento`. Sem cena.
- UiMovimento.gd: tweens do kit (`aperta`/`solta`, `entra_tela`/`sai_tela`, `pop`, `recorde`) em deslocamento de pixel
  inteiro, com as duracoes do `ui.json`. Sem cena.
- UiHelpers.gd: fabricas de estilo sobre o `UiKit` (`estilo_*`), fonte e tamanhos do jogo, veus (`COR_VEU`, `COR_FAIXA`),
  estilo de caixa, label e chave do mouse das telas, e a peca de icone + rotulo agrupados no centro do botao (menu e pausa);
  MenuLayout.gd: retangulos do menu e slots reservados pela safe area. Ambos sem cena.
- GameMode.gd / GameModes.gd / GameModeRule.gd / ClassicoRule.gd / PuroRule.gd / TempoRule.gd / GameModeTeste.gd: modos de
  jogo, sem cena. Id estavel e chave do recorde, registro com instancias reusadas e ciclo do seletor, hook de regra da
  Stage (TempoRule = relogio da partida, regra sem estado). Classico e o padrao; o modo de teste so com a flag de debug.
- TempoConfig.gd: duracao do Contra o tempo de `ressources/tempo.tres`, com fallback quando ausente ou invalido.
- GameModesDebug.gd: decide `?modos=teste`, so debug.

### `scripts/` — ranking online (ADR 0017; regras em `ranking-online.md`; sem cena)

- RankingConfigJogo.gd (le `ranking_local.cfg`), RankingDesligamento.gd (desliga sob automacao), PoliticaEnvioRanking.gd
  (decide se a partida envia), RankingPeriodo.gd (chaves de dia/semana UTC).
- RecordePeriodoStore.gd / EnvioDiarioStore.gd: melhores de periodo e "Diario ja enviado" em `user://`.
- RankingPrivacidade.gd (URL da politica por ambiente), RankingDadosLocais.gd (limpeza local do apagar meus dados).
- RankingTelaDados.gd (modelo puro da tela: estados, linhas e formatacao) / RankingTelaConstantes.gd (medidas da tela) /
  RankingResumoDerrota.gd (linhas do resumo do envio na derrota).
- ContaFluxo.gd (maquina de passos e validacao local das telas de conta, sem rede e sem guardar e-mail nem senha),
  ContaErros.gd (texto proprio e destino de tela de cada `error_code` de conta; nunca o `message` do addon),
  ContaAcoes.gd (predicados de visibilidade das acoes de conta, a partir de ranking ligado e conta real). Regras em
  [ADR 0023](../docs/adr/0023-conta-no-ranking-online.md).
- GoogleNativo.gd: ponte do plugin Android `GeckoGoogle` (gera o nonce, uma chamada por vez, desfecho tipado). O
  `RankingService` a usa quando ha Android, plugin e `google_web_client_id`; senao, login por codigo.

### `android/plugin-google/` e `addons/gecko_google/` (login Google nativo)

- `android/plugin-google/`: fonte Kotlin e projeto Gradle proprio do plugin (`.gdignore`); build e API no README da pasta.
- `addons/gecko_google/`: `EditorExportPlugin` que inclui o AAR e as dependencias Maven so no export Android. O AAR
  (`bin/`) e ignorado pelo git, a pasta fica fora do `.pck` e `android/build/` nunca e editado.

### `test/support/` e `test/medicao/` (medicao com o bot, fora do jogo)

- `test/support/BotJogador.gd`: joga a Stage real so com as acoes de entrada, vendo o que esta na tela, com atraso e erro
  de mira por perfil. Emite o `screen_exited` que o headless nao emite; sem isso as plataformas se acumulam.
- `test/support/EstatisticasMedicao.gd`: agregacao pura das partidas por curva e perfil (testada na suite principal).
- `test/medicao/`: lote de medicao (`lote_medicao.gd`, fora da suite) e o lancador `rodar-lote.mjs` (comando no README).

### `assets/`

- `assets/efeitos/<nome>/` (`poeira`, `salto`, `brilho`, `respingo`, `recorde`): png e json do export da esteira, sem edicao;
  cada um tem so o clipe `play` (lido pelo `EfeitoOneShot`). `_normal`/`_emissive` nao entram. `respingo` nao tem
  consumidor no jogo (o disparo da queda saiu); o asset fica por decisao do dono.
- `assets/itens/<item>/` (`pocao` = camaleao, `relogio` = desacelera, `coracao` = segunda chance): 32x32 com os clipes
  `idle` (loop), `spawn`, `collect` e `warn`. O `warn` fica carregado e sem gatilho no jogo (fora do contrato dos itens).
- `assets/src/_orig/` guarda os 3 PNG estaticos antigos do power-up (`powerup-camaleao`, `powerup-desacelera`,
  `powerup-segunda-chance`), so como historico.
- `assets/gecko/`: folha e JSON da esteira, verde como cor base. Fontes de arte em `assets/src/` (`.gdignore`);
  `assets/src/_orig/` e so historico. `assets/gecko-amarelo.png` nao e lido pelo jogo, mas fica: e entrada dos geradores dos icones de modo (`assets/src/modos/classico.py` e `diario.py`; mapa, `M-PER-06`).
- `assets/cenarios/<bioma>/`: `cena.json` (nome, texturas do ceu e das camadas, fator de parallax, particulas e faixas da
  base) e as PNG do bioma; `assets/cenarios/base/` tem a nuvem da base. Fonte de verdade do fundo e da nuvem: o JSON.
- `assets/particulas/<elemento>/`: folha animada das particulas do fundo (`loop`), lida pelo carregador de folha.
- Antigo fundo e nevoa so em `assets/src/_orig/` (historico).
- `assets/plataformas/<familia>/<familia>.{png,json}`: folha animada de cada familia (`grama` = verde, `mel` = amarelo,
  `gelo` = azul, `cogumelo` = vermelho; ADR 0016). `assets/plataforma-<cor>.png` 96x40 ficam so para o cartao de tutorial;
  `fonts/`, `sounds/`.

## Integracao

- A Stage conduz a partida e consome as regras de `scripts/`; as cenas se falam por sinais, o estado global fica no
  autoload `Global`.
- Efeitos da esteira (poeira, salto, brilho, recorde): quem decide e o gatilho, nao o efeito. O Player dispara
  poeira e brilho no pouso e salto ao decolar; andar no chao nao dispara efeito (sem poeira de corrida). A Platform
  avisa o colapso (`colapsou`) e a Stage dispara a poeira da quebra, o `brilho` da pega do item e toca o
  clipe `hurt` do gecko no resgate da Segunda chance; a queda na base nao dispara efeito do mundo; na derrota, so o `recorde` da placa.
  Os efeitos do mundo entram no no `Efeitos` da Stage, nunca como filhos do Player ou da Platform. O `Efeitos` recebe o
  mesmo deslocamento das plataformas (scroll da curva e avanco da camera), entao o efeito acompanha a rolagem; nao e
  filho das plataformas porque a aula as esconde e suspende. A poeira, o brilho e o salto do pouso e da decolagem seguem
  a plataforma movel em que nasceram: o Player passa a plataforma ao efeito (`seguir_x`), que aplica so o delta de x
  dela a cada quadro, sem reparentar. Alvo liberado ou marcado para liberar: o efeito para de seguir e termina o clipe parado.
  A poeira da quebra nao segue (a plataforma colapsa e e liberada).
- Os efeitos do gecko nascem na base da colisao do corpo (o topo da plataforma quando pousado). A poeira de pouso sai so
  no pouso vindo do ar: andar para a plataforma vizinha troca a cor e pontua com o brilho, sem a poeira; a poeira de
  colapso so dispara com a partida viva.
- O `recorde` vive na `CamadaRecorde` da Stage (layer acima do `DerrotaOverlay`). E decidido em `_encerrar_partida`
  (queda ou fim por regra, com o melhor lido antes de gravar) e disparado so ao abrir a placa da derrota.
- Power-up na plataforma: o icone toca `spawn`, fica em `idle` e, na coleta, toca `collect` antes de sair. A coleta
  devolve o tipo na hora; o clipe e so visual. Na pega, a Stage toca o clipe `powerup` do gecko.
- Efeito do power-up ativo: a Stage, a cada frame de fisica, avanca o `PowerUpEfeitoVisual`, aplica a cor do ciclo pelo
  override visual do Player (`definir_cor_visual`/`limpar_cor_visual`, so os frames exibidos), avanca o `PocaoBrilhos` e
  passa o relogio ao `Fundo` (`definir_relogio`). Regras em [`modos-e-power-ups.md`](modos-e-power-ups.md).
- Os roteiros de `test/smoke/` dependem do `window.__GAME_STATE__` (`GameState.gd`) e dos seams `Modo*.gd`. O roteiro
  `gecko-troca-de-cor.smoke.json` cobre a troca de cor a cada pouso no modo Zen, sem `semderrota`; so estado e pontos, porque nao ha
  ponte para a cor do gecko.

## Gotchas

- Mudou input, fluxo de inicio/derrota ou tempos? Ajuste os roteiros de smoke.
- Rampa nova = mesmos 3 hex em `GeckoVariantes.gd` e nos dados da esteira; os testes de recolor travam o hex.
- O cache de `GeckoFrames` guarda JSON e `SpriteFrames`; `limpar_cache()` descarta os dois.
- Fatores de parallax tem de ser iguais nos quatro `cena.json`: o offset do crossfade e um so para os biomas
  (`FundoBiomas.verificar_fator_unico` confere). Bioma novo com fator diferente quebra a troca sem pulo.
- Na noite a quantidade de particulas e uma constante do jogo, que sobrepoe o `n` do JSON; os outros biomas usam o JSON.
- A nuvem nao tem fator de parallax: a opacidade de cada grupo vem de `fundo.opacidade()`; sem `Fundo` injetado, so o
  grupo do bioma ativo aparece.
