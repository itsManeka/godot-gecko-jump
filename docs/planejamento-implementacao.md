# Plano de Implementacao — Gecko Jump

> **Fonte de verdade** do projeto. Chats limpos (`/feature`, `/epic` em contexto zerado) leem este arquivo antes de
> tocar codigo. Briefing original: [`planejamento-design/briefing-original.md`](planejamento-design/briefing-original.md).
> Design provisorio das telas de pausa, opcoes, tutorial e dica de toque:
> [`planejamento-design/handoff-telas-novas.md`](planejamento-design/handoff-telas-novas.md).
> Decisoes com justificativa: [`adr/`](adr/README.md). Backlog: issues do GitHub (`gh issue list -R itsManeka/godot-gecko-jump`).

## Contexto

Gecko Jump e uma plataforma vertical infinita: o gecko so pisa nas plataformas da cor dele (4 cores); a cada pouso
troca de cor e ganha 1 ponto. Nasceu na game jam #1JAM Chroma em Godot 3 (~460 linhas de GDScript). Objetivo:
**jogo completo para celular (Android) e web (itch.io)**, web publicado primeiro.

Restricoes que guiam as decisoes:

1. **Celular primeiro.** Tela retrato, um polegar, sessao curta ([ADR 0002](adr/0002-tela-mobile-largura-180.md),
   [ADR 0003](adr/0003-controle-de-um-polegar.md)).
2. **Pixel art de verdade.** Pixel quadrado em qualquer tela; arte final feita no Aseprite ([ADR 0004](adr/0004-arte-no-aseprite-com-rascunho-por-ia.md)).
3. **Tudo verificavel pela linha de comando** (Godot headless,
   [ADR 0005](adr/0005-desenvolvimento-headless-e-mcp-isolado.md)), com o gate de "pronto" em 3 camadas
   ([ADR 0006](adr/0006-oraculo-de-jogo-em-3-camadas.md)): testes GUT; smoke do export web + bot nativo; o dono joga
   so sensacao, dificuldade, legibilidade, audio e toque.
4. **Escopo final:** mecanica de cores + power-ups + modos de jogo. Mudar mecanica e rebalancear e permitido em
   features proprias.

## Ambiente

| Item                    | Onde                                                                                                                              |
| ----------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| Godot 4.7.2 (alvo)      | `D:/Dev/.tools/godot-4.7.2/Godot_v4.7.2-stable_win64_console.exe` + templates em `%APPDATA%/Godot/export_templates/4.7.2.stable/` |
| Aseprite (fork pessoal) | `dev-workspace/ecossistemas/ferramentas/aseprite/build/bin/aseprite.exe`                                                          |
| Android SDK / JDK       | `D:/android/Sdk`; JDK 21 (Liberica) confirmado no build Android com o Gradle do Godot 4.7.2 (17 nao necessario)                   |
| Oraculo do repo         | `node .verify.mjs <wave>`                                                                                                         |

No dev-workspace, os caminhos ficam em `workspace-config.json` → `ecosystems.game-gecko.tools`; fora dele, use a
env `GODOT_PATH`.

## Roadmap

| Fase                | Conteudo                                                                                         | Issues                 | Estado                         |
| ------------------- | ------------------------------------------------------------------------------------------------ | ---------------------- | ------------------------------ |
| 1. Preparacao       | `.gitignore`, oraculo headless, CLAUDE.md, baseline jogado                                       | PR #2                  | concluida (2026-11-08)         |
| 2. Migracao Godot 4 | Projeto, cenas e scripts no 4.7; export web pela CLI; rename do gerador                          | #8, #14                | epic 1, concluida (2026-11-09) |
| 3. Base solida      | Testes GUT; bugs da lista de plataformas, vazamento, aviso de import, cor inicial; recorde salvo | #7, #3, #4, #5, #6, #9 | epic 1, concluida (2026-11-09) |

Divisao em epics (as fases 1 a 3 acima formam o E1):

| Epic                                                | Conteudo                                                                                                                                          | Issues                                               | Estado                              |
| --------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------- | ----------------------------------- |
| E1. Migracao e base solida                          | Migracao para Godot 4.7, oraculo headless, testes GUT, bugs da jam, recorde salvo (fases 1 a 3)                                                   | #8, #14, #7, #3, #4, #5, #6, #9                      | concluido (2026-11-09)              |
| E2. CI, tela mobile e jogabilidade da base          | CI, roteiros de smoke, tela 180 px, borda lateral, linhas moveis, cor alcancavel                                                                  | #28, #26, #15, #25, #24, #23 (+ #38, achada no epic) | QA concluido em 2026-11-11 (PR #31) |
| E3. Controles, dificuldade e pausa/opcoes/tutorial  | Primeiro as issues herdadas do E2; depois toque, dificuldade, pausa, opcoes, tutorial e camera que acompanha o gecko no alto                      | #36, #37, #39, #40, #42, #11, #10, #12, #44-#48      | entregue em 2026-11-18 (PR do epic) |
| E4. Conteudo                                        | Power-ups, modos de jogo, gerador com seed                                                                                                        | #16, #17, #49, #50                                   | entregue em 2026-11-24 (PR do epic) |
| E5. Ranking online por modo                         | Ranking por modo de jogo; depende do E4 e do ChumGames E1; design em [`handoff-ranking-online.md`](planejamento-design/handoff-ranking-online.md) | #29                                                  | concluido                           |
| E6. Arte final e audio                              | Arte final em pixel art, sons e musica                                                                                                            | #18, #13                                             | entregue em 2026-11-30 (PR #58)     |
| E7. Publicacao                                      | Web no itch.io (v1.0.0 em 2026-12-26, v1.0.1 em 2026-12-28); APK 1.0.1 conferido em aparelho; Play Store fica no E8                               | #19, #20                                             | entregue em 2026-12-28              |
| E8. Monetizacao e Play Store                        | Anuncios, remocao paga e publicacao na Play Store                                                                                                 | #30                                                  | planejado                           |
| E9. Arte manual pela esteira de sprites             | Arte final da esteira de sprites, feature por feature (bloco E9 abaixo)                                                                           | #54                                                  | entregue em 2026-12-14 (PR do epic) |
| ChumGames E1 (ecossistema proprio, fora deste repo) | Backend Firebase compartilhado de ranking + addon Godot; pre-requisito do E5                                                                      | —                                                    | concluido                           |

Herdadas do E2 no E3: #36 (EOL dos `.import`), #37 (enum `MOVE_TO_LEFT`/`MOVE_TO_RIGHT` invertido) e #39 (smoke
intermitente por sorteio da partida).

Ordem: E3 → E4 → E5 → E6 → E7 → E8 (cada um depende do anterior). Todo epic termina com uma feature de QA em que o
dono joga o que a maquina nao julga (Godot e export web; Android quando existir).

Dificuldade: uma curva unica em `ressources/curva_dificuldade.tres` (estagios com interpolacao, avaliados por pontos e tempo de partida) controla scroll, velocidade das plataformas moveis, o K da garantia de cor (`DifficultyStage.k`: quao rara fica a garantia da cor do gecko nas moveis; K maior = mais dificil, K = 1 = facil demais) e a proporcao de plataformas estaticas. A curva atual tem 10 estagios, teto aos 150 pontos ou 225 s, mecanicas estreando entre 8 e 48 pontos (speed por linha, desmoronar, seno, troca de cor, vai-e-vem, pisca) e o cenario e a musica mudando aos 52,5, 105 e 150 pontos. Valores e decisao em [ADR 0007](adr/0007-curva-de-dificuldade-em-resource.md).

## Epic 1 — Migracao e base solida

Escopo: fases 2 e 3. **A mecanica fica igual a original** (velocidade e scroll fixos, regra de cor; a dificuldade progressiva entrou no E3).

**Estado: concluido em 2026-11-09.** O dono jogou 3 partidas seguidas no Godot 4.7.2 e no export web, sem erro no
console nem vazamento ao fechar, com o recorde mantido entre sessoes. O QA achou e corrigiu as plataformas moveis que
saiam uma por linha (#22). Problemas de jogabilidade herdados da jam ficaram como issues para os proximos epics: #23
(linha sem plataforma da cor do gecko), #24 (linha movel comeca vazia) e #25 (gecko sai pela lateral).

1. Migracao 3.6 → 4.7 (#8): `KinematicBody2D`→`CharacterBody2D`, `onready`/`export`→`@onready`/`@export`,
   `change_scene`→`change_scene_to_file`, preset `HTML5`→`Web` sem threads, GDScript tipado. Atualizar o README
   (versao do Godot, como rodar).
2. Rename `RuningPlatforms` → `RunningPlatforms` (#14), com `--import` depois de mover.
3. Testes GUT headless chamados pelo `.verify.mjs` (#7); um teste de pouso → reinicio → pouso que falha com o #3.
4. Bugs #3, #4, #5, #6. Criterio: zero `SCRIPT ERROR`/`ERROR:` em 3 partidas seguidas e ao fechar.
5. Recorde em `user://` (#9), inclusive no export web.
6. QA: `.verify.mjs` + GUT + o dono joga 3 partidas seguidas no Godot 4 e no export web.

## Epic 2 — CI, tela mobile e jogabilidade da base

Escopo: CI, tela mobile e os problemas de jogabilidade herdados da jam (#23, #24, #25). Controles de toque,
dificuldade e pausa/opcoes/tutorial ficaram para o E3.

**Estado: QA concluido em 2026-11-11** (PR #31). Camada 1 (GUT, 173 testes) e camada 2 (smoke
dos 7 roteiros + bot nativo contra a `main`) verdes. O dono jogou 4 partidas no Godot (3 na janela padrao, 1 em
1280x720) e 3 no export web em retrato emulado (720x1280, 1080x2400, 1170x2532), sem erro no console nem `leaked at
exit`. Observacoes do dono: com a garantia de cor o jogo ficou bem mais facil (entra na curva de dificuldade, #10 no
E3); em 1170x2532 sobram barras nos quatro lados pela escala inteira, aceitavel. Pendente para o E3: conferir a costura
lateral com toque no aparelho (o jogo ainda nao le toque, #11).

1. CI (#28): workflow com `verify`, `export-web` e agregador `CI`; Godot fixado por action local.
2. Roteiros de smoke (#26): 7 roteiros em `test/smoke/`, jogados no export web.
3. Tela de 180 px de largura com `keep_width` + escala inteira e HUD na safe area (#15,
   [ADR 0002](adr/0002-tela-mobile-largura-180.md)).
4. Gerador de plataformas cobre a altura visivel (#15).
5. Borda lateral com wrap (#25).
6. Linhas moveis preenchidas desde o inicio (#24).
7. Cor alcancavel em toda janela de K plataformas moveis (#23); a #38, achada no QA, foi corrigida no epic.
8. Janela larga com a coluna de 180 centralizada e barras laterais.
9. Gate em 3 camadas ([ADR 0006](adr/0006-oraculo-de-jogo-em-3-camadas.md)).

## Epic 3 — Controles, dificuldade e pausa/opcoes/tutorial

Escopo: as issues herdadas do E2 (#36, #37, #39, #40, #42), toque (#11) e modos de toque alternaveis (#47), dificuldade (#10) e pausa, opcoes e tutorial (#12).

**Estado: entregue em 2026-11-18** (branch `epic/gecko-e3-controles-e-progressao`, PR do epic). Padrao de toque B
fixado no playtest de 2026-11-17; a segunda rodada de playtest do dono (2026-11-18) passou sem problema. A camada
automatica esta verde no HEAD: o oraculo do repo (`.verify.mjs final`: import, compile, GUT, run), os roteiros de smoke no
export web de debug e o game-bot nativo contra a `main`. O PR fecha #10, #11, #12, #36, #37, #39, #40, #42, #44, #45, #46,
#47 e #48; #49 e #50 (melhorias pedidas no playtest) vao para o E4.

1. Dificuldade progressiva (#10, [ADR 0007](adr/0007-curva-de-dificuldade-em-resource.md)): a curva em
   `ressources/curva_dificuldade.tres` troca os literais de scroll, velocidade das moveis, K da garantia de cor e
   proporcao de estaticas por estagios com interpolacao, avaliados por pontos e tempo da partida (plato em 150 pontos ou
   225 s). Sem texto de nivel: so o aviso visual de subida (item 6). Calibracao fina pelo playtest do dono (pendente).
2. Pausa (#12, [ADR 0008](adr/0008-pausa-por-tree-paused.md)): acao `pause` (Esc, P, start do controle), botao de
   toque no canto superior esquerdo, pausa automatica ao perder o foco e overlay Continuar/Opcoes, por
   `get_tree().paused`. Pausa por foco no web e no Android: verificacao manual no playtest do dono.
3. Opcoes (#12): buses `Music` e `SFX` (os sons do jogo vao para `SFX`; `Music` toca a faixa em loop de cada
   bioma desde o E6), volumes salvos em `user://options.cfg` (mesma escrita atomica do recorde) e aplicados no boot e ao mudar. Tela de Opcoes (sliders
   Music/SFX e Voltar) aberta pelo botao Opcoes do menu inicial e pelo overlay de pausa; o arrasto aplica o volume na hora
   e grava ao soltar. Persistencia apos recarga no web: provada pelo smoke do QA do epic; nivel audivel no aparelho:
   verificacao manual no playtest do dono.
4. Tutorial da 1a partida (#12): card com os controles (variante de toque ou de teclado, pela mesma conta da dica)
   aberto na 1a partida, que fecha no 1o pouso ou em Pular, com fade de 0.3 s; a flag `tutorial/visto` em
   `user://options.cfg` so grava ao concluir ou pular (derrota antes do 1o pouso reabre o card). O item "Ver tutorial"
   de Opcoes reabre o card em modo modal, sobre o fundo da pausa, sem mudar a flag. Os smokes forcam o tutorial como visto
   por `?tutorial=visto` (so em build debug); `tutorial.smoke.json` joga a 1a partida com `user://` limpo.
5. Plataformas que piscam ([ADR 0012](adr/0012-plataformas-que-piscam.md)): mecanica da curva que faz parte das
   plataformas somirem (sem colisao) e voltarem em ritmo fixo, no ultimo estagio. Aviso visivel antes de sumir, nao
   cromatico; gecko em cima segura o ciclo; fora da linha inicial e exclusiva da cicladora. Calibracao de ritmo e
   legibilidade fica para o playtest do dono.
6. Aviso de subida de estagio (#10): vinheta branca nas 4 bordas da safe area (alpha de pico na borda, decaindo para o
   miolo transparente) que pulsa N vezes (N = estagio novo) nas 3 subidas, sem texto. Sinal `estagio_mudou` do
   `DifficultyState`; a ponte publica `dificuldade.aviso` para os smokes. O som do aviso fica para a #43. O visual da
   moldura original foi redesenhado para vinheta (fecha #45). Sensacao e legibilidade sobre fundo claro: verificacao manual no playtest do dono.
7. Modos de toque alternaveis (#47, [ADR 0013](adr/0013-modos-de-toque-alternaveis.md)): dois esquemas selecionaveis
   nas Opcoes — Flick (A, arrastar + flick, um polegar) e Joy invisivel (B, dois polegares, zonas invisiveis, padrao do playtest) — com pulo
   reto, correcao de direcao no ar e comeco a andar no press. O esquema C prototipado foi descartado no playtest e
   podado do codigo, dos testes e dos textos; save antigo com ele cai no B. O modo Flick (A) tem sensibilidade ajustavel nas Opcoes
   (um controle que escala a zona morta e o dy do flick; o padrao reproduz 6 px / 24 px; faixa 0,5x a 2x provisoria) e o
   flick nao repula no arrasto vertical longo nem falha com FPS baixo (#48). Valores de sensacao em um simbolo cada
   (`scripts/TouchTuning.gd`). Os roteiros de smoke por modo (`toque-modo-{a,b}.smoke.json`) provam direcao, diagonal e
   flick por `player.x/y`.
8. Legibilidade das fontes da UI (#42): a fonte pixel tem tamanho nativo de 16 px
   ([nota de medicao](fonte-pixel-tamanho-nativo.md)); toda a UI usa so multiplos inteiros dele (`UiHelpers`: titulo,
   placar e Play em 32; texto, botoes de menu e dica em 16), com o import sem hinting nem subpixel, para as hastes sairem
   com espessura uniforme. Texto sobre as plataformas (placar Last/Best e dica de toque) ganha uma faixa de fundo
   translucida, na mesma cor do fundo da pausa (contraste acima de 4,5:1 sobre a plataforma amarela). Legibilidade no
   aparelho: verificacao manual no playtest do dono.
9. Camera que acompanha o gecko no alto (#46): quando o gecko sobe acima do limite de topo (0,40 da altura visivel,
   `scripts/CameraFollow.gd`), o mundo avanca o excesso suavizado em parcelas por frame, convergindo ao limite
   (plataformas, gatilho de linhas novas e gecko deslocados juntos), entao ele nunca sai pelo topo; o scroll da curva de dificuldade segue como piso (nunca diminui) e,
   sem partida iniciada (menu), nada se move. Sem roteiro de smoke: nenhum roteiro com seed fixa leva o gecko ao limite
   de forma deterministica (#48); cobertura por GUT e a sensacao do limite pelo playtest do dono.

## Epic 4 — Conteudo

Escopo: power-ups e modos de jogo (#16, #17). Criterios e frases de aceite de cada power-up em
[ADR 0014](adr/0014-power-ups-e-modos-de-jogo.md); regras de negocio e armadilhas dos dois subsistemas em
[architecture/modos-e-power-ups.md](../architecture/modos-e-power-ups.md).

**Estado: entregue em 2026-11-24** (branch `epic/gecko-e4-conteudo`; QA tecnico verde, PR do epic aberto pelo
fechamento). O que sobrou para o dono e o playtest manual (sensacao, dificuldade, legibilidade fina e toque no
aparelho) e o merge do PR.

1. Infra de power-ups (f521): contrato `PowerUp` com hooks virtuais de padrao neutro (`ignora_cor()`/`fator_scroll()`)
   agregados no `PowerUpState` (ativo/carga), registro `PowerUps`, sorteio `PowerUpDraw` (raridade e pesos por estagio
   da curva, com rng dedicado que nao desloca o layout), icone 16x16 na plataforma elegivel, HUD de duracao e ponte
   `powerup.ativo|restante|carga` com `?powerup=` so-debug.
2. Bloco A (f522): **Camaleao** — 5 s pisando em plataforma de qualquer cor, com a regra de cor reavaliada na ativacao
   e na expiracao (mesmo com o gecko caindo; a plataforma sob o gecko fica travada); **Desacelera** — 5 s com o
   deslocamento do scroll x 0,5, e a previsao de cor usa o scroll efetivo nos dois consumos (`avancar_camera`, moveis
   horizontais e o tempo da dificuldade ficam fora). Duracao e fator em `ressources/power_ups.tres` (fallback do ADR
   quando ausente/invalido); raridade 0,04 por plataforma elegivel e pesos 2:2 na curva. Icone unico e monocromatico
   (branco/preto) na plataforma e no HUD pela fonte unica `PowerUpDesenho` (Camaleao: 4 quadrantes; Desacelera:
   ampulheta) — a cor nunca e a unica pista.
3. Ajuste pos-registro (f522 T10): `PowerUps._padrao()` deixou de ser vazio e a curva ganhou `pesos_power_ups`, entao o
   jogo real passa a sortear icones em ~4% das plataformas elegiveis; os testes que nao tratam de power-up seguem
   deterministicos (curva sintetica sem pesos, rng dedicado ao power-up ou `power_ups_habilitados = false`),
   inventariados por grep na task.
4. Bloco B (Segunda chance): carga unica, sem tempo, maximo 1 guardada, raridade 0,8% (peso 1 nos 4 estagios da curva).
   Ao cruzar a linha de derrota com a carga, a partida segue, a carga vai a 0 e o gecko reaparece na plataforma visivel
   mais proxima da cor dele; sem nenhuma dessa cor, na mais proxima de qualquer cor, e o gecko assume a cor dela. O
   reaparecimento nao conta como pouso (sem ponto, sem sorteio de cor). Sem carga, ou sem plataforma visivel, vale a
   derrota padrao. Scripts: `scripts/PowerUpSegundaChance.gd` (efeito neutro, o consumo fica na Stage) e
   `scripts/SegundaChanceAlvo.gd` (escolha pura da plataforma de reaparicao).
5. Gerador deterministico com seed (f517): a semente da partida vira a seed de cada linha (`RowSeed`), com canais
   separados de layout e de cor movel para um canal nunca deslocar o outro, e `?seed=` so-debug para repetir a
   mesma fase. Com ela vieram os ajustes herdados do E3 que entraram no E4: fracao de plataformas que caem (f518),
   camera que acompanha o gecko no alto em parcelas (#49, f519) e os nomes de apresentacao dos modos de toque
   (Flick e Joy invisivel, #50, f520).
6. Infra de modos de jogo (f523): contrato `GameMode` (id, rotulo, descricao e regra) com o registro `GameModes` na
   ordem do seletor, uma regra por modo (`GameModeRule`), recorde por modo em `user://best_score_<id>.cfg`, seletor
   em carrossel na tela de modos, relogio da partida na Stage e modo de teste so em build debug.
7. Bloco de modos (f524, f527, f528): **Puro** — o Classico sem power-ups; **Contra o tempo** — 60 s para pontuar
   (duracao em `ressources/tempo.tres`, fallback de 60), com `lost` quando o relogio zera; **Zen** — sem pressa e
   sem derrota, sem power-ups e sem recorde, com a queda devolvendo o gecko a uma plataforma; **Desafio diario** —
   uma tentativa por dia UTC, com a fase sorteada pela data (a semente da partida e o dia) e resultado que vale so
   para o dia.
8. QA final (f525): suite de smoke do repo (40 roteiros no export web) mais `game-bot` atual x referencia; a QA
   deixou a ponte de cor alvo no smoke (f530) e o residuo de float no excesso da camera (f531), que entraram
   depois no mesmo branch.

## Epic 5 — Ranking online por modo

Escopo: ranking online (#29) sobre o ChumGames. Decisoes na
[ADR 0017](adr/0017-ranking-online-politica-de-envio-e-ambientes.md); regras de negocio e armadilhas em
[architecture/ranking-online.md](../architecture/ranking-online.md); design em
[`planejamento-design/handoff-ranking-online.md`](planejamento-design/handoff-ranking-online.md).

**Estado: concluido** (branch `epic/gecko-e5-ranking-online`). O roteiro manual do dono (Godot em janela e export web
em dois perfis, aparelho fisico) passou. A camada automatica esta conferida: oraculo do repo, roteiros de smoke do ranking no export web e chamadas diretas ao backend dev.

1. Envio: Classico, Puro, Contra o tempo e Desafio diario enviam; Zen e partida de debug nunca. Politica pura,
   melhores de periodo e "Diario ja enviado" em `user://`, fila offline no addon, envio sem esperar a rede.
2. Ambiente: `ranking_local.cfg` fora do git escolhe `dev` ou `emulador`; sem ele o ranking fica desligado. Sob GUT,
   headless, `game-bot` e navegador automatizado o servico se desliga sozinho.
3. Tela de ranking: botao no slot reservado do menu, top 20 por modo e periodo (Geral, Hoje, Semana), posicao do
   jogador e estados sem conexao, erro, vazio, Zen e Diario ja enviado. O apelido abre pela Privacidade, pelo botao da
   tela e sozinho na primeira entrada sem apelido.
4. Derrota: overlay de fim de jogo com o resumo do envio e `Jogar de novo`, `Ver ranking` e `Menu` (sem `Jogar de novo`
   no Diario; sem overlay no Zen). A rede nunca bloqueia um botao e a recarga automatica deixou de existir.
5. Privacidade nas Opcoes: `Ver politica` por ambiente e `Apagar meus dados` em 2 passos (servidor e aparelho). Sem o
   `ranking_local.cfg` de prod o ranking fica desligado e a subtela mostra so o Voltar ativo; com ele, a subtela habilita
   `Ver politica` e `Apagar meus dados`.
6. Limites da QA: o smoke do export web nao exercita rede nem CORS (webdriver desliga o ranking); o caminho de rede real e
   conferido por chamadas diretas ao backend dev (plausibilidade rejeitada com `422`, CORS, apagar usuario de teste) e
   pelo roteiro manual. `duration_ms` curto so e rejeitado combinado com pontuacao alta (`minDurationMs` e 0 no
   backend). A chave web dev e restrita por API (Identity Toolkit e Secure Token), sem referrer.
7. Publicacao (build de prod): a origem do itch.io nao esta no CORS do dev (so `chumgames-dev.web.app` e `localhost`); o
   CORS de prod aceita o itch.io e o proprio host de prod. O ambiente `prod` e o `ranking_local.cfg` de prod sao gerados no
   CI so em tag `v*`, e a politica de privacidade de prod ja esta no jogo.

## Epic 6 — Arte final e audio

Escopo: arte final em pixel art, sons e musica (#18, #13).

**Estado: entregue em 2026-11-30** (PR #58, merge `e6ce13e`). O aval da Camada 3 (audio, legibilidade e sensacao no
aparelho) veio depois, com o dono; #18 e #13 estao fechadas.

1. Musica: uma faixa em loop por bioma (4 faixas, CC0), tocada no bus `Music` pelo autoload `MusicManager`; origem e
   licenca em `sounds/LICENSES.md`.
2. Efeitos sonoros: 12 SFX autorais no bus `SFX`, reproduziveis a partir de `sounds/*.sfx.json`.
3. Fonte pixel: Jersey 15 (SIL OFL 1.1); licenca em `fonts/LICENSES.md`.
4. Kit de UI em `assets/ui/kit/` (lido do `ui.json`): os slots reservados para o E5 (ranking online) e o E8 (monetizacao) ficam vazios; a arte
   dessas telas entra com cada epic, nao aqui.
5. Gecko: a arte atual (4 cores) e rascunho aceito pelo dono (decisao de 2026-11-30, #54). O acabamento manual no
   Aseprite, das plataformas inclusive, fica para um epic de arte manual que o dono abre; #54 segue aberta ate la.
6. FPS em aparelho real (Android de entrada e navegador do itch.io) e a otimizacao do fundo ficam para o E7
   (publicacao), com a medicao feita no aparelho.

## Epic 9 — Arte manual pela esteira de sprites

Escopo: trocar a arte antiga do jogo pela arte exportada da esteira de sprites (`esteira-sprites/`, fora deste repo),
feature por feature. O mapa asset a asset, com um ID `M-<area>-<nn>` por linha, esta em
[`planejamento-design/mapa-arte-esteira.md`](planejamento-design/mapa-arte-esteira.md); a coluna "Dono" dele usa os nomes
abaixo. As decisoes estao nos ADRs [0015](adr/0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md) e
[0016](adr/0016-visual-da-plataforma-ninepatch.md) (revisados no lugar) e nos ADRs
[0018](adr/0018-carregador-de-folha-e-json.md) e [0019](adr/0019-runner-de-tutorial.md) (aceitos).

**Estado: entregue em 2026-12-14, QA final aprovado pelo dono; #61 a #67 corrigidas.** O roteiro manual foi
executado pelo dono em 2026-12-10, no celular (S1) e no desktop (S2), com os achados #65 a #69 e chumgames#10; S3 nao
aplicavel. O PNG do export entra no jogo sem edicao; ajuste de arte e spec na esteira e novo export.

Features do epic (nomes usados na coluna "Dono" do mapa):

| Feature                            | Conteudo                                                                                                   |
| ---------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| E9 levantamento e design           | Mapa asset antigo -> export, revisao dos ADRs 0015 e 0016, direcao de arte e ADRs 0018 e 0019              |
| E9 personagem                      | Gecko em folha unica do export, carregador de folha e troca de cor por codigo                              |
| E9 plataformas                     | Folha animada por familia (grama, mel, gelo, cogumelo), rachadura e troca de cor por clipe                 |
| E9 itens e efeitos                 | Power-ups em folha animada e efeitos de poeira, salto, brilho, respingo e recorde                          |
| E9 cenario                         | Fundos dos 4 biomas, particulas por bioma e nevoa da base em duas fileiras                                 |
| E9 kit de UI e fonte               | Pecas de 9-slice em 4 estados, icones, fonte Jersey 15 e renomeio dos estados                              |
| E9 telas jogo e menu               | Menu, HUD, pausa e modos (carrossel e ilustracoes) montados a partir das telas da esteira                  |
| E9 telas opcoes, ranking e derrota | Opcoes, apelido, privacidade, apagar dados, ranking e derrota com as pecas e icones novos                  |
| E9 tutorial eventos e runner       | Runner puro que le os JSON de tutorial e os eventos emitidos pelo jogo                                     |
| E9 tutorial apresentacao           | Aula e dicas na tela, roteiro de teclado e remocao do cartao antigo                                        |
| E9 spike de luz dinamica           | Luz 2D sem sair da paleta: medida e nao adotada, lab removido (ADR 0022)                                   |
| E9 limpeza de docs                 | Reescrita das secoes 3 e 4 de `direcao-de-arte.md` e das citacoes da fonte antiga                          |
| E9 QA final                        | Camada automatica verde no fim do epic, jogada do dono (sensacao, legibilidade, audio) e fechamento da #54 |

**E9 personagem: feito (2026-12-03).** O gecko usa a folha unica do export, sem edicao, montada pelo carregador de folha e
JSON (ADR 0018); a troca de cor e por codigo, a partir das rampas da esteira. Portao visual aprovado pelo dono no QA final.

**E9 kit de UI e fonte: codigo feito (2026-12-04).** O kit novo (9 pecas em 4 estados, icones e movimento) vive em
`assets/ui/kit/` e e lido do `ui.json` pelo `UiKit`; a fonte e a Jersey 15, com tamanho nativo 27 px e escalas 27/54/81.
O kit antigo e a m5x7 saíram do jogo (copias em `assets/src/_orig/`). Portao visual do dono aprovado em 2026-12-04 (pecas e
icones batem com a montagem; contorno e sombra dos rotulos ficam como estao).

**E9 cenario: codigo feito (2026-12-04).** Os fundos dos 4 biomas leem o `cena.json` de cada bioma, e a nuvem da base le as faixas de `assets/cenarios/base/cena.json`
(com as PNG de cada pasta). A nuvem tem 2 faixas por bioma, opacas, com a tinta do bioma e acopladas ao crossfade do fundo; a
particula anima pela folha da esteira. Os fundos e a nevoa antigos nao estao mais em `assets/` (copias em
`assets/src/_orig/`). Medicao de FPS no PC, com folga grande sobre o alvo de 60 fps: [`medicao-fps-cenario.md`](medicao-fps-cenario.md).
A medicao num Android topo de linha e na pagina do itch.io no PC foi feita no E7, com o alvo cumprido. Faltam o Android
de entrada e o navegador do celular, que seguem para o E8.

**Fechamento do QA final do E9 (2026-12-10).** Camada automatica verde: `.verify.mjs`, roteiros de smoke no export web e
game-bot nativo. Correcao do gecko pousado: o pe e corrigido na spec da esteira e o sprite ancora na linha da plataforma
por `offset_visual_no_chao` em `scenes/Player.gd`; a colisao nao mudou. Andando, o pe levanta no quadro de passo e so o
quadro de apoio toca a linha. Achados: #65, #66 e #67 corrigidas nesta entrega e aprovadas pelo dono no replay
de 2026-12-14; #52, #68, #69 e #70 seguem para o E7; chumgames#10 fica no repo do ChumGames. O roteiro manual foi executado pelo dono em 2026-12-10, no celular (S1) e no desktop (S2); S3 nao aplicavel.

**E7. Depende de: gecko-e9-arte-manual** (epic E9).

## Epic 7 — Publicacao

**Estado: entregue em 2026-12-28.** Web publicada no itch.io por tag (v1.0.1). APK de release conferido num Galaxy S23
contra producao: toque, recorde, login, ranking e volta do segundo plano. Backup do Firestore de producao restaurado com
sucesso num banco temporario do ambiente de desenvolvimento.

Seguem para o E8: a pagina do itch.io no navegador do celular (partida, login e FPS), FPS num Android de entrada, a
leitura das plataformas dos estagios altos no aparelho, o teste da coleta de item com quem nunca jogou, a exclusao de
conta pela pagina de producao e a publicacao na Play Store. A #19 fica aberta ate o teste no navegador do
celular; a #20 foi fechada com o teste do APK.

## Regras de trabalho

- **Achado vira issue**: todo problema encontrado (bug, aviso, lacuna de teste) e cadastrado no GitHub com sintoma,
  causa (se conhecida) e criterio de aceite, mesmo fora do escopo da tarefa. `gh issue list` antes, para nao duplicar.
- Branch a partir de `main`, PR para `main`, merge pelo dono. Commits pequenos (conventional commits).
- Guardar o original de um sprite antes de substitui-lo (`assets/src/_orig/`).
- Gate de "pronto" em 3 camadas ([ADR 0006](adr/0006-oraculo-de-jogo-em-3-camadas.md)): GUT (`.verify.mjs`); smoke do
  export web + bot nativo; o dono joga so sensacao, dificuldade, legibilidade, audio e toque, com a camada 2 verde.

## Baseline (2026-11-08, Godot 3.6.3)

A 1a partida funciona do inicio ao fim. Problemas conhecidos estao nas issues #3 a #6 (colisao por cor quebra apos
reiniciar, vazamento ao fechar, aviso de import, cor inicial). O `.verify.mjs` roda sem input e nao exercita o
pouso; a cobertura de gameplay vem com os testes GUT (#7).
