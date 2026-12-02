# Gecko Jump

Plataforma vertical infinita, so retrato (tambem no desktop/itch.io): resolucao logica 360x640 (ADR 0015). O gecko so pisa nas plataformas da cor dele (4 cores); a cada
pouso troca de cor e ganha 1 ponto. Prototipo da game jam #1JAM Chroma rumo a versao final (web/itch.io + Android).

## Contexto obrigatorio

Antes de tocar codigo: [`docs/planejamento-implementacao.md`](../docs/planejamento-implementacao.md) (roadmap, epic atual, regras de trabalho) e [`docs/adr/`](../docs/adr/README.md). Backlog e bugs conhecidos: issues do GitHub. Todo problema encontrado vira issue (sintoma, causa, criterio de aceite).

## Stack

- **Godot 4.7.2** (`config_version=5`, `CharacterBody2D`). GDScript 4 (`@onready`, `@export`, tipagem). Autoloads `Global` (`scripts/Global.gd`), `UiSfx` (`scripts/UiSfx.gd`, sons de UI; regras em `architecture/efeitos-sonoros.md`) e `MusicManager` (`scripts/MusicManager.gd`, musica em loop; regras em `architecture/musica.md`), `ChumGames` (addon `addons/chumgames/`, cliente do ranking online) e `RankingService` (`scripts/RankingService.gd`, envio da partida ao ranking; ambiente pelo `ranking_local.cfg` fora do git, modelo em `ranking_local.cfg.example`; sem ele, ou sob suite/bot/smoke, fica desligado; ADR 0017). Addon GUT v9.7.1 vendorizado em `addons/gut/` (plugin habilitado no `project.godot`).
- Executavel fora do PATH: `workspace-config.json` → `ecosystems.game-gecko.tools` (dev-workspace) ou env `GODOT_PATH`.
- CI: `.github/workflows/ci.yml` (jobs `verify`, `export-web` e agregador `CI`); Godot 4.7.2 vem da action `.github/actions/setup-godot` (trocar versao = atualizar la `GODOT_VERSION` e as duas somas SHA-512; o resto deriva delas).

## Comandos

| Acao                                                 | Comando                                                                                                                                                                                                                                                                                |
| ---------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Importar                                             | `<godot> --headless --path . --import`                                                                                                                                                                                                                                                 |
| Rodar sem janela                                     | `<godot> --headless --path . --quit-after <frames>`                                                                                                                                                                                                                                    |
| Jogar (janela)                                       | `<godot> --path .`                                                                                                                                                                                                                                                                     |
| Oraculo completo (import, compile, GUT, run de 10 s) | `node .verify.mjs <wave>`                                                                                                                                                                                                                                                              |
| So os testes GUT                                     | `<godot> --headless --fixed-fps 600 --path . -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit` (`--fixed-fps 600` como no `.verify.mjs`; le o `.gutconfig.json`, cujo `pre_run_script` isola o recorde real; outro `-gconfig` sem ele grava no `user://best_score.cfg` de quem joga) |
| Export web                                           | `<godot> --headless --path . --export-release "Web" export/web/index.html` (sem threads; servir `export/web/` por servidor estatico, nao `file://`)                                                                                                                                    |

## Estrutura

```
scenes/    Stage (fluxo, pontuacao), Player, Platform, RunningPlatforms (gerador),
           ScrollLevel (scroll vindo da curva de dificuldade + avanco suavizado quando o gecko sobe acima do limite de topo), PowerUpHud (icone colorido e barra de duracao do power-up ativo, parados, desenho pela fonte unica PowerUpDesenho), TouchControls (toque -> acoes de input, esquemas A/B selecionaveis (nomes de apresentacao Flick e Joy invisivel), B padrao; ADR 0013), TouchHint (dica das zonas),
           PauseBotao / PauseOverlay (pausa por toque, clique e acao `pause`: Continuar/Reiniciar/Opcoes/Sair, Diario sem Reiniciar; ADR 0008), OpcoesBotao / OptionsScreen (volumes, modo de toque, sensibilidade do modo Flick (A) com ele ativo, Ver tutorial, Privacidade → PrivacidadeScreen / ApagarDadosDialogo),
           TutorialCard (card da 1a partida e reabertura modal), LevelUpFrame (vinheta branca nas 4 bordas da safe area que pulsa N vezes na subida de estagio), ModoBotao / ModosScreen (botao `Modo: <rotulo>` acima do Play e tela de modos em carrossel; so com o jogo nao iniciado), RankingBotao / RankingTela (botao Ranking no slot do menu e tela de ranking; so com o jogo nao iniciado) / RankingLista (lista rolavel da tela de ranking: linhas, rodape, arrasto e barra; filha da RankingTela, por codigo, sem `.tscn`), DerrotaOverlay (overlay de fim de jogo com o resumo do envio e Jogar de novo / Ver ranking / Menu; abre so no fim da animacao de derrota)
scripts/   Global.gd (autoload: plataformas, estado), Enums.gd (cores, tipos de plataforma, COR_INICIAL),
           ScoreKeeper.gd (pontuacao e recorde, sem I/O), BestScoreStore.gd (recorde por modo: `user://best_score_<id>.cfg`; Classico em `user://best_score.cfg`) / OptionsStore.gd (opcoes em user://; buses Music/SFX),
           PlatformTypePicker.gd (tipo do gerador, sem cena),
           StaticPlatformColors.gd (cores das estaticas iniciais, sem cena),
           RowSeed.gd (rng por linha da partida com seed: indice pelo y local e canais layout/cor_movel, sem cena; `ScrollLevel.semente`),
           InitialRows.gd (ys das linhas iniciais pela altura visivel, sem cena),
           MovingRowFill.gd (x pre-colocados das linhas moveis a partir do ponto de nascimento, sem cena),
           ReachableColors.gd (cor do gecko alcancavel no pouso e nas plataformas moveis, sem cena),
           PlayArea.gd (largura jogavel 360, fonte unica de wrap, fantasma, cor do pouso e gerador),
           TouchClassifier.gd (lado do toque para o esquema B, sem cena),
           TouchMode.gd (modos de toque A/B, nomes Flick e Joy invisivel: enum, padrao B e validacao do valor salvo, sem cena),
           TouchTuning.gd (valores de sensacao do toque — zona morta, flick, janela, rearme e sensibilidade do A — um simbolo cada),
           TouchScheme.gd / TouchSchemes.gd / TouchSchemeA/B.gd (contrato e esquemas de toque, sem cena; ADR 0013),
           DifficultyCurve.gd / DifficultyStage.gd (curva de dificuldade, sem cena; ADR 0007), PlatformModifier(s).gd + PlatformNarrower/PlatformCrumble/PlatformColorCycle.gd (mecanicas de plataforma, sem cena; ADR 0009/0010),
           DifficultyState.gd (progresso da partida: pontos e tempo, snapshot, sinal `estagio_mudou`, sem cena),
           PowerUp.gd / PowerUpState.gd (contrato do power-up com hooks virtuais de padrao neutro `ignora_cor()`/`fator_scroll()` e estado agregado de ativo/carga; sem cena; ADR 0014), PowerUps.gd (registro nome -> script; producao registra camaleao, desacelera e segunda_chance, fakes so via `registrar`), PowerUpCamaleao.gd / PowerUpDesacelera.gd (power-ups reais: cor livre por 5 s e scroll x fator por 5 s, duracao e fator de `power_ups.tres`), PowerUpConfig.gd (`ressources/power_ups.tres`: duracoes e fator, fallback do ADR quando ausente/invalido), PowerUpDraw.gd (sorteio do tipo por `raridade_power_up` e `pesos_power_ups` da curva; rng dedicado), PowerUpDesenho.gd (fonte unica dos comandos de desenho: os 3 tipos reais viram textura 32x32 colorida (`assets/powerup-*.png`); glifo 4x4 derivado do nome so para tipo sem forma, fakes), PowerUpIcone.gd (icone 32x32 sobre a plataforma elegivel, centrado, base 4 px acima do topo do visual; so o desenho flutua, ±2 px em ~1,2 s, o HUD fica parado), PowerUpDeTeste.gd (fake dos testes, nunca no registro de producao),
           CameraFollow.gd (limite de topo do gecko = 0,40 da altura visivel e avanco suavizado do excesso de subida, sem cena),
           PauseState.gd (pausa = `get_tree().paused`, nunca `Global.iniciado`; sem cena; ADR 0008),
           TutorialFlag.gd (flag "tutorial ja visto" no OptionsStore), DebugArgs.gd (args de usuario do nativo debug, `--nome=valor` depois de `--`), ModoTutorialVisto.gd (`?tutorial=` dos smokes, so debug), ModoProgressoInicial.gd (`?progresso=` dos smokes, so debug), ModoPowerUpInicial.gd (`?powerup=` dos smokes: power-up ativo ao iniciar a partida, so debug), ModoTempoInicial.gd (`?tempo=<s>` dos smokes: duracao do Contra o tempo, so debug), ModoDiaInicial.gd (`?dia=<int>` dos smokes: dia UTC forcado do Desafio diario via `Global.relogio_do_dia()`, so debug), ModoToqueInicial.gd (`?toque=` dos smokes, so debug), ModoMolduraFixa.gd (`?moldura=fixa`, so debug), ModoMolduraLenta.gd (`?moldura=lenta`, pulso em camera lenta dos smokes, so debug),
           UiHelpers.gd (pele texturizada do kit `assets/ui/` (`estilo_*`), estilo de caixa, label e chave do mouse das telas de UI, sem cena), MenuLayout.gd (retangulos do menu e slots reservados pela safe area, sem cena), GameMode.gd / GameModes.gd / GameModeRule.gd / ClassicoRule.gd / PuroRule.gd / TempoRule.gd (relogio da partida na Stage, regra sem estado) / GameModeTeste.gd (modos de jogo, sem cena: id estavel e chave do recorde, registro com instancias reusadas e ciclo do seletor, hook de regra da Stage; Classico e o padrao, teste so com a flag de debug), TempoConfig.gd (duracao do Contra o tempo de `ressources/tempo.tres`, fallback 60 quando ausente/invalido), GameModesDebug.gd (decide `?modos=teste`, so debug), ranking online (ADR 0017; regras em `architecture/ranking-online.md`; sem cena): RankingConfigJogo.gd (le `ranking_local.cfg`), RankingDesligamento.gd (desliga sob automacao), PoliticaEnvioRanking.gd (decide se a partida envia), RankingPeriodo.gd (chaves de dia/semana UTC), RecordePeriodoStore.gd / EnvioDiarioStore.gd (melhores de periodo e "Diario ja enviado" em `user://`), RankingPrivacidade.gd (URL da politica por ambiente), RankingDadosLocais.gd (limpeza local do apagar meus dados; ADR 0017), RankingTelaDados.gd (modelo puro da tela de ranking: estados, linhas e formatacao, sem cena) / RankingTelaConstantes.gd (medidas da tela de ranking) / RankingResumoDerrota.gd (linhas do resumo do envio na derrota, modelo puro, sem cena)
test/      testes GUT (`test_*.gd`, `extends GutTest`); `test_landing_restart.gd` regressao do pouso/reinicio (issue #3), sem skip
test/smoke/ roteiros do game-smoke (export web): `gecko.smoke.json` (fluxo), `retrato-*` (telas de celular) e
           `janela-larga-1280x720` (coluna logica de 360 em escala 1x, com barras laterais); mudou input, fluxo de inicio/derrota ou tempos? ajuste-os.
           Todos usam `?tutorial=visto`, menos `tutorial.smoke.json` (1a partida com `user://` limpo); `estagio.smoke.json` (`?progresso=`) prova a subida de `dificuldade.estagio`; `power-up.smoke.json` (`?powerup=`) prova `powerup.ativo|restante|carga` da ponte; `camaleao.smoke.json` e `desacelera.smoke.json` (`?powerup=camaleao|desacelera`) provam ativar, duracao e expirar dos power-ups reais; `toque-modo-{a,b}.smoke.json` (`?toque=a|b`) prova a direcao/diagonal/flick do modo de toque por `player.x/y`; `camera-cruza-limite.smoke.json` (regra real, sem `semderrota`) toca so quando `alvo.alinhado` da ponte e true (`alvo.dx` = distancia em x ate a plataforma da cor do gecko na linha de cima) e prova o cruzamento do limite da camera (`player.y` em repouso abaixo de 160); `?semderrota=1` em pontua, estagio e nos roteiros longos (queda pela borda segue); roteiros longos esperam `playing` antes de cada rajada; `modos.smoke.json` (`?modos=teste`) prova o seletor de modo (abrir, trocar, OK; ciclo classico -> puro -> tempo -> zen -> teste) e o campo `modo` da ponte; `modo-puro.smoke.json` prova o Puro sem power-up e `modo-tempo.smoke.json` (`?tempo=<s>`) prova o Contra o tempo: relogio na ponte e `lost` ao zerar; `modo-zen.smoke.json` prova o Zen: sem power-up, queda sem derrota e saida pela pausa (`Sair`) ao menu; a derrota nao recarrega sozinha: o roteiro espera `lost` e toca `KeyP` (Menu) ou um botao do overlay de derrota
addons/    GUT v9.7.1 e chumgames (vendorizados; nao editar)
assets/    gecko-<cor>.png (4 folhas 256x384, celula 64x64, uma linha por animacao; `ressources/gecko_<cor>.tres` monta o SpriteFrames), fontes em `assets/src/` (`.gdignore`; original antigo em `assets/src/_orig/Gecko.png`), plataformas `plataforma-<cor>.png` 96×40 (cor por textura, `NinePatchRect`; ADR 0016); fonts/, sounds/ (jump, lose)
export/    saida de build (ignorada; so o .gdignore e versionado, para o Godot nao importar o build)
ressources/ curva_dificuldade.tres (curva de dificuldade, editada no inspector, com `raridade_power_up` e `pesos_power_ups` por estagio; ADR 0007) e power_ups.tres (duracao dos power-ups e fator do Desacelera; ADR 0014) e tempo.tres (duracao do Contra o tempo; ADR 0014)
```

## Convencoes

- Stack doc do workspace: `.claude/dev-stacks/godot.md` (convencoes GDScript 4, armadilhas de export).
- Cena e script com o mesmo nome em PascalCase; funcoes/variaveis em `snake_case`; constantes em `UPPER_CASE`.
- Comunicacao entre cenas por sinais; estado global so no autoload.
- Recorde e configuracoes em `user://`, nunca em `res://`.
- Paleta: `#f6db61`, `#79cf5a`, `#5987e9`, `#ec4848` (`scripts/Enums.gd`).
- Assets: copiar o original para `assets/src/_orig/` antes de substituir.

## Git

Trunk: branch a partir de `main`, PR para `main`, merge pelo dono. Commits pequenos (conventional commits).

## Indice

(sem indice). Agentes e memorias sao globais do workspace.
