# Mapa de arte: asset antigo -> asset da esteira

Mapa do que o jogo carrega hoje (`assets/`, `ressources/`) para o que a esteira de sprites exporta. Cada linha tem um ID
estavel `M-<area>-<nn>`, que as features do E9 citam. Este arquivo descreve estado e decisao; nao e log de mudancas.

- Fonte da arte: `esteira-sprites/ESTADO.md` (rodadas 4 a 8) e `esteira-sprites/jogos/gecko-jump/{export,tela.yaml,ui.yaml}`
  (caminhos do workspace, fora deste repo). Medidas novas vem dos `export/*/*.json` e `cena.json`; medidas antigas, do
  HEAD deste repo (`arquivo:linha`).
- Data do levantamento: 2026-12-03. Branch `epic/gecko-e9-arte-manual`, HEAD `c9fd7b6`.
- Regra do epic: o PNG do export entra sem edicao; ajuste de arte = spec na esteira e novo export, nunca edicao do PNG.
  O original antigo vai para `assets/src/_orig/` antes de substituir; o `.png` removido so sai depois do ultimo consumidor
  trocado (ver coluna "Consumidor": um asset com consumidor de outra feature nao pode ser apagado pela feature da arte).
- Escopo desta parte: personagem, plataformas, itens, efeitos e cenario (fundo e nevoa). Kit de UI, fonte, telas, logo,
  modos e tutorial ficam em parte propria do mesmo arquivo.
- Coluna "Dono" = nome da feature do E9 (bloco E9 de `docs/planejamento-implementacao.md`).
- Convencao dos clipes no export: a tag do JSON leva sufixo de direcao (`idle_e`, `idle_s`, `play_s`, `loop_s`) e os
  quadros se chamam `<tag>_<n>` (ex.: `idle_e_0`). O carregador de folha lida com o sufixo (decisao dele).

## Personagem

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-PER-01 | `assets/gecko-{verde,amarelo,azul,vermelho}.png` (4 folhas 256x384, celula 64x64) | `ressources/gecko_amarelo.tres:3`, `gecko_azul.tres:3`, `gecko_verde.tres:3`, `gecko_vermelho.tres:3` | `export/gecko/gecko.png` + `gecko.json` (1 folha 512x576, 48 quadros de 64x64) | formato: 4 folhas por cor -> 1 folha com a cor da variante base (`verde`, `tela.yaml:33`); a cor passa a ser por codigo. Celula 64x64 igual | E9 personagem | `test/test_player_frames_cor.gd:95` (PNG por cor); `gecko.smoke.json` |
| M-PER-02 | `ressources/gecko_<cor>.tres` (SpriteFrames por cor) | `scenes/Player.gd:169-175` (`caminho_frames_da_cor`), `scenes/Player.tscn:3,18,23` (`gecko_amarelo.tres` como padrao do sprite e do fantasma) | sem arquivo de destino: o SpriteFrames sai do carregador de folha + `gecko.json` | os 4 `.tres` saem; `_aplicar_visual_da_cor` (`Player.gd:159-167`) passa a recolorir em vez de trocar de frames | E9 personagem | `test/test_player_frames_cor.gd:14,76` (existencia dos `.tres`) |
| M-PER-03 | animacoes `idle`, `run`, `jump`, `fall`, `color_change`; `lose` citada em `Player.gd:31` | `scenes/Player.gd:100,105` (`run`), `:109` (`idle`), `:128` (`jump`), `:136` (`fall`), `:204` (`color_change`) | 9 clipes de `gecko.json`: `idle_e` (quadros 0-7), `walk_e` (8-15), `jump_e` (16-19), `rise_e` (20-21), `fall_e` (22-23), `land_e` (24-27), `powerup_e` (28-35), `hurt_e` (36-39), `lose_e` (40-47) | nomes: `run` -> `walk`; `jump` passa a ter `jump` + `rise`; `land`, `powerup` e `hurt` sao clipes novos. `color_change` nao tem clipe de mesmo nome: o que o pouso com troca de cor toca fica para a feature (a troca de cor e por codigo, ver M-PER-04). Duracao por quadro vem do JSON (`duration`, 140 ms no `idle_e_0`) | E9 personagem | `gecko.smoke.json`; `test_landing_restart` (regressao do pouso, citado no `.claude/CLAUDE.md`) |
| M-PER-04 | cor do gecko = folha por cor; `modulate` branco | `scenes/Player.gd:157-167` (cor "na arte", `modulate = WHITE`), `:219-236` (`change_color_random`) | rampas `jogo.variantes` em `esteira-sprites/jogos/gecko-jump/tela.yaml:34-38` (3 tons por cor: sombra, base, luz) | verde `#4aae5f/#7fdb5a/#b2ee62`, amarelo `#f5be3c/#fce65e/#fffa92`, azul `#5c5fc8/#5991ff/#61aff9`, vermelho `#cd294c/#ff443e/#ff7a62`. Troca por shader de paleta ou recolor na carga: em aberto, dono decide | E9 personagem | `test/test_player_frames_cor.gd` (4 cores) |
| M-PER-05 | hitbox, detector e fantasma do wrap | `scenes/Player.tscn:8` (corpo 20,55 x 57,04), `:28` (posicao), `:40-41` (detector), `scenes/Player.gd:12` (`GHOST_HALF_WIDTH = 32`), `:58-72` (`_sync_ghost` copia `sprite_frames`, animacao e quadro) | (nao e arte) | sem mudanca de tamanho: celula 64x64 antes e depois, entao hitbox e meia largura do fantasma ficam. `_sync_ghost` precisa copiar o que o carregador entregar (clipe e quadro) | E9 personagem | `test_landing_restart`; `gecko.smoke.json` |
| M-PER-06 | `assets/gecko-amarelo.png` como amostra do cartao de tutorial | `scenes/TutorialCard.gd:49` (`GECKO_ARQUIVO`) | sem destino: o cartao com mini-sprites e removido | o PNG antigo so pode sair depois que o cartao sair; por isso a remocao de `gecko-amarelo.png` espera o dono desta linha | E9 tutorial apresentacao | `test/test_tutorial_card.gd:284,318` |

## Plataformas

Cor -> familia (resolvido na esteira, so registrado): verde = `grama`, amarelo = `mel`, azul = `gelo`, vermelho =
`cogumelo`. Mapa de cor do jogo: `scripts/PlatformVisuais.gd:8-11` (`Enums.COLOR.*`).

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-PLA-01 | `assets/plataforma-{amarelo,verde,azul,vermelho}.png` (96x40, textura unica por cor) | `scripts/PlatformVisuais.gd:8-11`; `scenes/Platform.tscn:3` (amarelo como textura padrao do `Corpo`); `scenes/TutorialCard.gd:384` (legenda do cartao, `plataforma-%s.png`) | `export/{mel,grama,gelo,cogumelo}/<familia>.png` + `.json` (1024x768, quadro 128x128, 28 quadros) | textura parada 96x40 -> folha animada com 6 clipes: `idle_s` (0-7), `land_s` (8-12), `crack_s` (13-15), `break_s` (16-21), `change_out_s` (22-23), `change_in_s` (24-27). Quadro 96x40 -> 128x128, peca de 96 no centro e folga para a quebra. Os consumidores de `TutorialCard` seguem com o PNG antigo ate o cartao sair | E9 plataformas (cartao: E9 tutorial apresentacao) | `test/test_platform_visual.gd:43,48,53,58`; `test_platform_troca_de_cor.gd:43,48,195,201`; `test_tutorial_card.gd:286,287,300` |
| M-PLA-02 | geometria do `NinePatchRect` `Corpo` | `scenes/Platform.tscn:20-30` (offset x -60..60, y -16..24 = 120x40; margens 20/20; miolo `axis_stretch_horizontal = 1`), `scenes/Platform.gd:140-149` (`set_largura`) | 3 fatias por familia (ponta, miolo, ponta), pela largura do jogo | pontas de 20 e miolo repetivel de 56 se mantem (ADR 0016 e rodada 5 do `ESTADO.md`; nao estao no `.json`). Largura continua (120 -> 88) segue do jogo; a esteira entrega uma largura canonica e o jogo estica como hoje | E9 plataformas | `test_platform_visual.gd` |
| M-PLA-03 | topo visual e margem | `scenes/Platform.gd:103-104` (`topo_visual() = visual.position.y + corpo.position.y`, hoje -16 pela cena `Platform.tscn:24`); `Platform.gd:55` (`ICONE_FOLGA = 4.0`) e `:110` (base do icone = `topo_visual() - ICONE_FOLGA - 16`) | topo do desenho em y = 0 do quadro de 128 (`ESTADO.md` rodada 5: "o personagem pisa em y = 0") | origem: topo da peca estava a 16 px do topo do `NinePatchRect` 96x40 -> passa a ser y = 0 do quadro 128. `topo_visual()`, `ICONE_FOLGA`, o `VisibleOnScreenNotifier2D` (`Platform.tscn:49-51`, escala 6,4042 x 2,5 ajustada ao visual de 40 de altura) e o offset do `Corpo` precisam ser refeitos; colisao (`Platform.tscn:44-47`, 118,95 x 21,73) e codigo e nao muda | E9 plataformas | `test_platform_visual.gd`; `estagio*.smoke.json` |
| M-PLA-04 | `assets/plataforma-rachadura-{1,2,3}.png` (96x40, overlay) | `scripts/PlatformVisuais.gd:16-18`; `scenes/Platform.gd:63` (`overlay`), `:186-189` (`_definir_estagio_rachadura`); `scenes/Platform.tscn:32-42` (no `OverlayRachadura`) | clipe `crack_s` (3 quadros, 13-15) de cada familia | overlay em `NinePatchRect` separado -> quadro do mesmo corpo; o no `OverlayRachadura` e `PlatformVisuais.rachadura` saem. Ponto aberto da esteira: rachadura fina a 1x (vira ajuste de spec, nunca edicao do PNG) | E9 plataformas | `test/test_platform_rachadura.gd:48,237` |
| M-PLA-05 | `assets/plataforma-pedacos.png` (64x12) | `scripts/PlatformVisuais.gd:22` (`PEDACOS`); `scripts/PlatformPedacos.gd:55` (`emitir`); `scenes/Platform.gd:192-198` (`_emitir_pedacos`, no colapso) | clipe `break_s` (6 quadros, 16-21) | burst de partículas por codigo a partir de uma tira 64x12 -> clipe de quebra na propria plataforma; `PlatformPedacos` sai ou vira so o disparo | E9 plataformas | testes de `PlatformPedacos` e do colapso (achar por `grep` na feature) |
| M-PLA-06 | troca de cor (textura trocada) | `scenes/Platform.gd:73` (`_aplicar_textura(color)` no `_ready`), `:204-205` (`_aplicar_cor` com `_cor_pendente`) | clipes `change_out_s` (22-23) e `change_in_s` (24-27) + quadro neutro (silhueta branca identica entre as cores) | troca instantanea de textura -> saida pelo quadro neutro e entrada na cor nova; a troca com aviso da cicladora e o `_cor_pendente` continuam sendo do jogo | E9 plataformas | `test/test_platform_troca_de_cor.gd:43,48,195,201` (travam o nome do PNG) |
| M-PLA-07 | pouso na plataforma (sem arte hoje) | `scenes/Player.gd:87-89` (pouso chama `notificar_pouso`), `scenes/Platform.gd:122-126` | clipe `land_s` (5 quadros, 8-12) | clipe novo, disparado no pouso; o `idle_s` (8 quadros, 140 ms) passa a animar a plataforma parada. Tremor, alfa do pisca, movimento e largura continuam sendo do jogo | E9 plataformas | `test_landing_restart`; `estagio*.smoke.json` |

## Itens (power-ups)

Mapa power-up -> export, com a fonte de cada par (nenhum e "confirmado" alem dela):

- `camaleao` -> `pocao`: so o comentario `scripts/PowerUpDesenho.gd:6` ("camaleao = pocao arco-iris"); a esteira nao tem mapa proprio.
- `desacelera` -> `relogio`: o mesmo comentario (`PowerUpDesenho.gd:6`, "cronometro") e `esteira-sprites/jogos/gecko-jump/ui.yaml:39` (`relogio`: "power-up ativo no HUD", quadro 0 do `idle`). O `ui.yaml` nao diz o nome do power-up do jogo.
- `segunda_chance` -> `coracao`: so o comentario `PowerUpDesenho.gd:6`.

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-ITE-01 | `assets/powerup-camaleao.png` (32x32) | `scripts/PowerUpDesenho.gd:16` | `export/pocao/pocao.png` + `.json` (256x128, quadro 32x32, 24 quadros) | PNG parado que enche o quadro de 32 -> folha animada; o item ocupa ~22x18 px dentro do quadro de 32 (aceito pelo dono, rodada 4). Clipes: `idle_s` (0-7, 130 ms), `spawn_s` (8-13), `collect_s` (14-19), `warn_s` (20-23; sem uso no jogo hoje) | E9 itens e efeitos | `camaleao.smoke.json`, `power-up.smoke.json` |
| M-ITE-02 | `assets/powerup-desacelera.png` (32x32) | `scripts/PowerUpDesenho.gd:17` | `export/relogio/relogio.png` + `.json` (mesma estrutura de M-ITE-01) | idem M-ITE-01 | E9 itens e efeitos | `desacelera.smoke.json` |
| M-ITE-03 | `assets/powerup-segunda-chance.png` (32x32) | `scripts/PowerUpDesenho.gd:18` | `export/coracao/coracao.png` + `.json` (mesma estrutura) | idem M-ITE-01 | E9 itens e efeitos | `segunda-chance.smoke.json` |
| M-ITE-04 | base do icone sobre a plataforma e flutuacao | `scripts/PowerUpIcone.gd:9` (`TAMANHO_PX = 32`); `scenes/Platform.gd:96-99` (cria o icone), `:106-110` (base 4 px acima do topo do visual, centro em `topo - 4 - 16`) | (nao e arte) | tamanho do quadro igual (32), mas o conteudo do item e menor (~22x18): a base do item deixa de coincidir com a base do quadro. A folga entre o desenho e a base do quadro precisa ser medida no export e compensada na posicao (`ICONE_FOLGA`). O jogo flutua o icone por codigo (±2 px); o clipe `idle_s` nao o substitui | E9 itens e efeitos | `power-up.smoke.json` |
| M-ITE-05 | icone do power-up no HUD | `scenes/PowerUpHud.gd:12` (`ALTURA = 32.0`) | `relogio` (quadro 0 do `idle_s`), por `ui.yaml:39` | o HUD usa um quadro parado. O que o HUD mostra para pocao e coracao nao esta em nenhuma tela da esteira conferida: lacuna (ver "Lacunas") | E9 telas jogo e menu | `power-up.smoke.json`, `camaleao.smoke.json`, `desacelera.smoke.json` |

## Efeitos

O jogo nao tem hoje ponto de disparo de efeito de animacao: o `grep` por `brilho|poeira|faisca|CPUParticles2D` em
`scenes/` e `scripts/` so encontra o burst de pedacos da plataforma (`scripts/PlatformPedacos.gd:55`, chamado em
`scenes/Platform.gd:198`). O levantamento da esteira cita brilhos da troca de cor e poeira de corrida; no HEAD o que existe
na troca de cor e a animacao `color_change` (`Player.gd:204`), e na corrida a animacao `run` (`Player.gd:100,105`).
A coluna "Consumidor" abaixo traz o ponto de codigo candidato (decidido pela feature), nao um disparo existente. O agrupamento
vem de `esteira-sprites/jogos/gecko-jump/tela.yaml:26-29` (`pes`: poeira, salto; `corpo`: brilho; `base`: respingo).

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-EFE-01 | sem asset (poeira de corrida/pouso por codigo, se existir) | candidato: `scenes/Player.gd:83-93` (pouso) | `export/poeira/poeira.png` + `.json` (288x48, 6 quadros de 48x48, 60 ms, clipe `play_s`) | efeito novo; no HEAD nao ha disparo | E9 itens e efeitos | smokes de pouso (`gecko`, `estagio*`) |
| M-EFE-02 | sem asset | candidato: `scenes/Player.gd:111-116` (pulo) | `export/salto/salto.png` + `.json` (288x48, 6 quadros de 48x48, `play_s`) | efeito novo | E9 itens e efeitos | `gecko.smoke.json` |
| M-EFE-03 | sem asset (brilho da troca de cor) | candidato: `scenes/Player.gd:92` e `:201-204` (`change_color_random`, `_iniciar_color_change`) | `export/brilho/brilho.png` + `.json` (288x48, 6 quadros de 48x48, `play_s`) | efeito novo; forma unica (estrela). A direcao de arte pede a forma da cor nova (rodada 6, em aberto) | E9 itens e efeitos | `gecko.smoke.json` |
| M-EFE-04 | sem asset | candidato: queda/zona da base (`scenes/Nevoa.gd`, ver M-CEN-07) | `export/respingo/respingo.png` + `.json` (384x64, 6 quadros de 64x64, `play_s`) | efeito novo; quadro maior (64) que os demais efeitos (48) | E9 itens e efeitos | `fundo-nevoa.smoke.json` (se o ponto for a base) |
| M-EFE-05 | sem asset | candidato: overlay de derrota (`DerrotaOverlay`, ver `ui.yaml:38` que o lista como `recorde`) | `export/recorde/recorde.png` + `.json` (288x48, 6 quadros de 48x48, `play_s`) | efeito novo; faiscas fracas sobre a placa (em aberto da esteira) | E9 itens e efeitos | `derrota-ranking.smoke.json`, `derrota-ver-ranking.smoke.json` |

## Cenario (fundo e nevoa)

Biomas (resolvido na esteira, so registrado): `e0` = `manha` (substitui a floresta e a cachoeira), `e1` = `ceu`,
`e2` = `por_do_sol`, `e3` = `noite`. Os fundos antigos sao substituidos, nao misturados. Particula por bioma, no `cena.json`
(`particulas.el`, `n` = 9): manha = `folha`, ceu = `fiapo`, por_do_sol = `cisco`, noite = `cintila`.
Fatores de parallax `0,05 / 0,15 / 0,30` e `ceu` de 1034 px: iguais nos dois lados (`tela.yaml:6,8`; `cena.json`).

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-CEN-01 | `assets/fundo/e0-{ceu,c0,c1,c2}.png` (360x1034, 1270, 976, 1558) | `scripts/FundoBiomas.gd:15-18`; leitura em `:56-57` (`texturas`) | `export/cenarios/manha/{ceu,c0,c1,c2}.png` + `cena.json` (360x1034, 1100, 1240, 1420) | tema: floresta -> `manha`. Alturas das camadas: c0 1270 -> 1100, c1 976 -> 1240, c2 1558 -> 1420 (todas >= 960, `tela.yaml:9`); largura 360 e `ceu` 1034 iguais. A lista de texturas passa a ser lida do `cena.json` | E9 cenario | `fundo-e3.smoke.json`; testes de `FundoBiomas` (achar por `grep`) |
| M-CEN-02 | `assets/fundo/e1-{ceu,c0,c1,c2}.png` (360x1034, 1152, 1256, 1286) | `scripts/FundoBiomas.gd:21-24` | `export/cenarios/ceu/...` + `cena.json` | alturas: c0 1152 -> 1100, c1 1256 -> 1240, c2 1286 -> 1420 | E9 cenario | idem |
| M-CEN-03 | `assets/fundo/e2-{ceu,c0,c1,c2}.png` (360x1034, 1236 em c0/c1/c2) | `scripts/FundoBiomas.gd:27-30` | `export/cenarios/por_do_sol/...` + `cena.json` | alturas: c0 1236 -> 1100, c1 1236 -> 1240, c2 1236 -> 1420 | E9 cenario | idem |
| M-CEN-04 | `assets/fundo/e3-{ceu,c0,c1,c2}.png` (360x1034, 1236 em c0/c1/c2) | `scripts/FundoBiomas.gd:33-36` | `export/cenarios/noite/...` + `cena.json` | alturas: c0 1236 -> 1100, c1 1236 -> 1240, c2 1236 -> 1420 | E9 cenario | `fundo-e3.smoke.json` |
| M-CEN-05 | `assets/fundo/e{0..3}-particula.png` (8x8, parado) | `scripts/FundoBiomas.gd:43-46`, `:51-52` (`particula`); `scenes/Fundo.gd:22` (quantidade e deriva), `:94` (`avancar_particulas`), `:235` (`_reconstruir_particulas`), `:262` (`_posicionar_particulas`) | `export/{folha,fiapo,cisco,cintila}/<nome>.png` + `.json` (128x16, 8 quadros de 16x16, 110 ms, clipe `loop_s`); escolha por bioma em `cena.json` (`particulas.el`) | 1 sprite 8x8 parado -> folha de 8 quadros de 16 px (duas vezes o lado); `n` = 9 por bioma no JSON (hoje a quantidade varia por bioma, `Fundo.gd:22`). Deriva continua sendo do jogo (`tela.yaml:15`, 8 px/s). `fiapo` ficou reprovado pelo revisor e aprovado pelo dono | E9 cenario | `fundo-e3.smoke.json`; testes de `Fundo` (achar por `grep`) |
| M-CEN-06 | `assets/fundo/fundo.json` (nao lido; nenhum `.gd`/`.tscn` o cita) | sem consumidor encontrado por `grep` de `fundo.json` | provavel substituto: `cena.json` de cada bioma (hipotese, a confirmar lendo o arquivo) | confirmar na feature; se for so metadado do fundo antigo, sai junto com `fundo/e*` | E9 cenario | nenhum encontrado |
| M-CEN-07 | `assets/nevoa.png` (360x24, 1 faixa) | `scenes/Nevoa.gd:14` (`CAMINHO_TEXTURA`), `:93-95` (periodo = largura da textura); `scripts/NevoaRegime.gd:8-10` (altura 24), `:22` (`CAMADAS = 1`), `:25` (`VELOCIDADE_DESLIZE = 12`) | `export/cenarios/base/{base-0,base-1}.png` + `cena.json` (e a tinta por bioma em `export/cenarios/<bioma>/base-{0,1}.png`, todas 360x80) | 1 faixa de 24 px a 12 px/s -> 2 faixas de 80 px, velocidades 6 e 14 px/s, periodo 360 (`cena.json`, `base`), com tinta por bioma. Altura maxima da zona: 96 (`tela.yaml:13`) contra `ALTURA_MAXIMA = 24` (`NevoaRegime.gd:13`). Opacidades (0,35 / 0,45 / 0,70, `NevoaRegime.gd:15-17`) e distancias ficam do jogo; `CAMADAS = 1` e `TETO_OPACIDADE_EFETIVA` (`:23`) assumem 1 camada e mudam com 2 | E9 cenario | `test/test_nevoa_asset.gd:6`; `fundo-nevoa.smoke.json` |

## Fora do E9 (itens e personagens do export sem uso no jogo)

Existem em `esteira-sprites/jogos/gecko-jump/export/` e nao tem consumidor no jogo: sem destino, nenhuma feature os leva.

| Item | Motivo |
|---|---|
| `moeda` | item sem uso no jogo |
| `estrela` | item sem uso no jogo |
| `chave` | item sem uso no jogo |
| `bomba` | item sem uso no jogo |
| `gema` | item sem uso no jogo |
| `raposa` | personagem de prova da esteira |
| `coelho` | personagem de prova da esteira |
| `porquinho` | personagem de prova da esteira |
| `manequim` | molde de prova da esteira |
| `gecko_fogo` | variacao de prova do gecko |

Arquivos auxiliares de cada export (`*_normal.png`, `*_emissive.png`, `gecko/folha-portao.png`) nao tem consumidor previsto
no jogo; a feature dona de cada asset confirma antes de ignora-los.

## Lacunas e premissas desta parte

| Lacuna | Fonte | Dono |
|---|---|---|
| Pares `camaleao` -> `pocao` e `segunda_chance` -> `coracao` vem so de comentario de codigo; `desacelera` -> `relogio` tem tambem `ui.yaml:39` | `scripts/PowerUpDesenho.gd:6`; `ui.yaml:39` | E9 itens e efeitos |
| O HUD de pocao e coracao nao esta em nenhuma tela da esteira (so `relogio`): decidir ou pedir tela na esteira | `ui.yaml:39`; `scenes/PowerUpHud.gd:12` | E9 telas jogo e menu |
| Nenhum efeito tem ponto de disparo no HEAD; os candidatos acima sao proposta | `grep` em `scenes/` e `scripts/` (so `PlatformPedacos.gd:55`) | E9 itens e efeitos |
| `color_change` do pouso nao tem clipe de mesmo nome no `gecko.json` | `scenes/Player.gd:204`; tags de `gecko.json` | E9 personagem |
| Troca de cor do gecko: shader de paleta ou recolor na carga | `tela.yaml:34-38` | E9 personagem |
| `assets/fundo/fundo.json` sem consumidor e nao lido | `grep` de `fundo.json` | E9 cenario |
| Em aberto herdado da esteira: faiscas do `recorde` fracas sobre a placa | `ESTADO.md` (rodada 7) | E9 itens e efeitos |
| Em aberto herdado da esteira: rachadura fina a 1x | `ESTADO.md` (rodada 5) | E9 plataformas |
| Em aberto herdado da esteira: FPS de cenario + base no aparelho | roadmap do epic | E9 cenario |
