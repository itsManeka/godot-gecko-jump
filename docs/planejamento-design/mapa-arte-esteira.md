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
- Escopo: personagem, plataformas, itens, efeitos e cenario (fundo e nevoa), depois kit de UI, fonte, telas, logo,
  imagens dos modos e tutorial. Cada area tem tabela propria; as secoes "Fora do E9" e "Lacunas e premissas" reunem o que sobra sem destino.
- Medidas da interface: `export/ui/ui.json` (largura e altura canonicas, `folga`, margens, descida do rotulo) e o tamanho do
  proprio PNG (a peca `botao` tem 40x44 canonico e o PNG 46x50, porque a `folga` de 3 px entra dos dois lados). As telas
  em `esteira-sprites/jogos/gecko-jump/telas/*.yaml` fixam posicao e tamanho em px logicos de 360x640 (`ancora: meio` e
  `base` contam a partir do meio e da base da tela).
- Coluna "Dono" = nome da feature do E9 (bloco E9 de `docs/planejamento-implementacao.md`).
- Convencao dos clipes no export: a tag do JSON leva sufixo de direcao (`idle_e`, `idle_s`, `play_s`, `loop_s`) e os
  quadros se chamam `<tag>_<n>` (ex.: `idle_e_0`). O carregador de folha lida com o sufixo (decisao dele).

## Personagem

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-PER-01 (feito) | `assets/gecko-{verde,amarelo,azul,vermelho}.png` (4 folhas 256x384, celula 64x64) | `ressources/gecko_amarelo.tres:3`, `gecko_azul.tres:3`, `gecko_verde.tres:3`, `gecko_vermelho.tres:3` | `export/gecko/gecko.png` + `gecko.json` (1 folha 512x576, 48 quadros de 64x64) | formato: 4 folhas por cor -> 1 folha com a cor da variante base (`verde`, `tela.yaml:33`); a cor passa a ser por codigo. Celula 64x64 igual | E9 personagem | `test/test_player_frames_cor.gd:95` (PNG por cor); `gecko.smoke.json` |
| M-PER-02 (feito) | `ressources/gecko_<cor>.tres` (SpriteFrames por cor) | `scenes/Player.gd:169-175` (`caminho_frames_da_cor`), `scenes/Player.tscn:3,18,23` (`gecko_amarelo.tres` como padrao do sprite e do fantasma) | sem arquivo de destino: o SpriteFrames sai do carregador de folha + `gecko.json` | os 4 `.tres` saem; `_aplicar_visual_da_cor` (`Player.gd:159-167`) passa a recolorir em vez de trocar de frames | E9 personagem | `test/test_player_frames_cor.gd:14,76` (existencia dos `.tres`) |
| M-PER-03 (feito) | animacoes `idle`, `run`, `jump`, `fall`, `color_change`; `lose` citada em `Player.gd:31` | `scenes/Player.gd:100,105` (`run`), `:109` (`idle`), `:128` (`jump`), `:136` (`fall`), `:204` (`color_change`) | 9 clipes de `gecko.json`: `idle_e` (quadros 0-7), `walk_e` (8-15), `jump_e` (16-19), `rise_e` (20-21), `fall_e` (22-23), `land_e` (24-27), `powerup_e` (28-35), `hurt_e` (36-39), `lose_e` (40-47) | nomes: `run` -> `walk`; `jump` passa a ter `jump` + `rise`; `land`, `powerup` e `hurt` sao clipes novos. `color_change` nao tem clipe de mesmo nome: o pouso com troca de cor toca `land` (4 quadros) (a troca de cor e por codigo, ver M-PER-04). Duracao por quadro vem do JSON (`duration`, 140 ms no `idle_e_0`) | E9 personagem | `gecko.smoke.json`; `test_landing_restart` (regressao do pouso, citado no `.claude/CLAUDE.md`) |
| M-PER-04 (feito) | cor do gecko = folha por cor; `modulate` branco | `scenes/Player.gd:157-167` (cor "na arte", `modulate = WHITE`), `:219-236` (`change_color_random`) | rampas `jogo.variantes` em `esteira-sprites/jogos/gecko-jump/tela.yaml:34-38` (3 tons por cor: sombra, base, luz) | verde `#4aae5f/#7fdb5a/#b2ee62`, amarelo `#f5be3c/#fce65e/#fffa92`, azul `#5c5fc8/#5991ff/#61aff9`, vermelho `#cd294c/#ff443e/#ff7a62`. Troca por recolor na carga (`scripts/PaletaRecolor.gd` + `scripts/GeckoFrames.gd`, um `SpriteFrames` por cor, rampas em `scripts/GeckoVariantes.gd`) | E9 personagem | `test/test_player_frames_cor.gd` (4 cores) |
| M-PER-05 (feito) | hitbox, detector e fantasma do wrap | `scenes/Player.tscn:8` (corpo 20,55 x 57,04), `:28` (posicao), `:40-41` (detector), `scenes/Player.gd:12` (`GHOST_HALF_WIDTH = 32`), `:58-72` (`_sync_ghost` copia `sprite_frames`, animacao e quadro) | (nao e arte) | sem mudanca de tamanho: celula 64x64 antes e depois, entao hitbox e meia largura do fantasma ficam. `_sync_ghost` precisa copiar o que o carregador entregar (clipe e quadro) | E9 personagem | `test_landing_restart`; `gecko.smoke.json` |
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

## Kit de UI

Todo o kit entra por `scripts/UiHelpers.gd` (pele texturizada de 9-slice, sem cena). O export tem 9 pecas, cada uma em 4
estados (`export/ui/<peca>-{normal,apertado,desligado,foco}.png`), mais icones e `ui.json`. As pecas do export sao
canonicas e pequenas (ex.: `botao` 40x44) e o jogo as estica em 9-slice ate o tamanho da tela (296x52); o miolo e chapado,
entao esticar e repetir.

**Renomeio de estado (vale para `botao`, `cta` e todas as pecas):** `normal` fica igual; `pressed` -> `apertado`,
`disabled` -> `desligado`, `focus` -> `foco`. O HEAD tem o nome antigo em quatro lugares, todos a trocar juntos: os oito
`preload` de `scripts/UiHelpers.gd:48-51` (botao) e `:54-57` (cta), a lista `ESTADOS_BOTAO` (`:45`), as chaves de
`TEX_PAUSA` (`:65-66`) e as strings `"pressed"`/`"focus"` que os chamadores passam a `estilo_botao()`/`estilo_cta()`
(lista na linha M-KIT-01; inclui `"disabled"` em `ModosScreen.gd:127`). Mudanca de comportamento junto: `focus` do HEAD e um PNG maior (300x56 e 300x76) desenhado 2 px
alem do botao (`FOCO_FOLGA = 2`, `UiHelpers.gd:35,114,120`); no export `foco` tem o mesmo tamanho dos outros estados e a
folga (3 px) ja esta dentro do PNG.

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-KIT-01 | `assets/ui/botao-{normal,pressed,disabled,focus}.png` (296x52; `focus` 300x56; margens 32/32/26/26) | `scripts/UiHelpers.gd:26,47-52,111-114` (`estilo_botao`); chamadores: `ApagarDadosDialogo.gd:87,90,405`, `ApelidoDialogo.gd:134,143,733,780`, `DerrotaOverlay.gd:367`, `ModoBotao.gd:48,204`, `ModosScreen.gd:127,463,481`, `OpcoesBotao.gd:48,203`, `OptionsScreen.gd:116,138,607`, `PauseOverlay.gd:93,99,334`, `PrivacidadeScreen.gd:101,104,385`, `RankingBotao.gd:43,187`, `RankingTela.gd:823,825,883`, `TutorialCard.gd:362,369,373` | `export/ui/botao-{normal,apertado,desligado,foco}.png` (46x50 cada = 40x44 canonico + folga 3; `ui.json`: margens 17/17/17/19, `rotulo_desce` 3, `rotulo_sobe` 2, estilo `rotulo`) | tamanho de slot 296x52 igual, mas a base do 9-slice passa de 296x52 (margens 32/32/26/26) para 40x44 (margens 17/17/17/19); estados renomeados (ver acima); `foco` deixa de ser PNG maior. Rotulo: `COR_ROTULO_BOTAO` `#052018` sem contorno (`UiHelpers.gd:13,16`) passa a `#fffdf5` com sombra de 2 px em `#3a1f10` (estilo `rotulo` de `ui.json`); apertado desce o rotulo 3 px (o HEAD desloca 2, `ESTADO.md` rodada 7) | E9 kit de UI e fonte | `test/test_ui_kit.gd`, `test/test_ui_tamanhos.gd` e os de botao de cada tela (levantamento na secao de testes); smokes com clique no botao: `tutorial-reabertura.smoke.json`, `opcoes.smoke.json`, `pausa-*.smoke.json` |
| M-KIT-02 | `assets/ui/cta-{normal,pressed,disabled,focus}.png` (296x72; `focus` 300x76; margens 36/36/30/30) | `scripts/UiHelpers.gd:27,53-58,117-120` (`estilo_cta`); `scenes/Stage.gd:556` (Play); `scenes/DerrotaOverlay.gd:366` | `export/ui/cta-{normal,apertado,desligado,foco}.png` (62x70 cada = 56x64 canonico + folga 3; margens 23/23/23/27, `rotulo_desce` 4, `rotulo_sobe` 3, estilo `rotulo_cta` = fonte em escala 2 com contorno e sombra) | base 296x72 (margens 36/36/30/30) -> 56x64 (margens 23/23/23/27); a altura do slot passa a variar por tela (72 no menu e na derrota, 64 em `apagar_dados` e `apelido`: `telas/*.yaml`); estados renomeados | E9 kit de UI e fonte | `tutorial.smoke.json` (Play); smokes de modo que tocam o Play |
| M-KIT-03 | `assets/ui/painel.png` (44x35; margens e/d/c/b 27/16/16/18, miolo chapado) | `scripts/UiHelpers.gd:37-42,59,123-126` (`estilo_painel`, `rect_painel`); chamadores: `ApagarDadosDialogo.gd:82`, `ApelidoDialogo.gd:123`, `DerrotaOverlay.gd:80`, `ModosScreen.gd:122`, `OptionsScreen.gd:111`, `PauseOverlay.gd:85`, `PrivacidadeScreen.gd:96`, `RankingTela.gd:156`, `Stage.gd:564` (faixa do placar), `TutorialCard.gd:113` | `export/ui/placa-{normal,apertado,desligado,foco}.png` (40x40, `folga` 0; margens 14/14/14/14; estilo `placa`: texto `#3a1f10` sobre creme) | confirmado nas telas: `pausa`, `opcoes`, `apelido`, `privacidade`, `apagar_dados`, `derrota` e `menu` usam `peca: placa` onde o HEAD usa o painel. Base 44x35 com margens assimetricas -> 40x40 com margens iguais; as margens de conteudo `PAINEL_MARGENS_H`, `PAINEL_TOPO`, `PAINEL_BASE`, `PAINEL_BORDA` (`UiHelpers.gd:39-42`) sao refeitas contra a borda nova. Cor: o painel do HEAD e `#4a5878` (`ESTADO.md` rodada 7); a placa e creme com texto `#3a1f10` (`ui.json`, estilos `placa`, `titulo_placa`, `placa_sec`) | E9 kit de UI e fonte | `test/test_ui_kit.gd`; os testes de geometria de painel de cada tela (levantamento na secao de testes) |
| M-KIT-04 | `assets/ui/slider-trilho.png` (296x12; margens 6/6/0/0) | `scripts/UiHelpers.gd:28,60,144-146` (`estilo_trilho`); `scenes/OptionsScreen.gd:128` | `export/ui/trilho-*.png` (16x8; margens 6/6/3/3; `folga` 0) | 296x12 -> 16x8 canonico esticado (`opcoes.yaml`: trilho de 264x12, recuado meia largura do puxador); margens verticais 0 -> 3; ganha 4 estados que o slider nao usa. O mesmo `trilho` e a barra de tempo do HUD (M-TEL-03) | E9 kit de UI e fonte | `opcoes.smoke.json`, `opcoes-persistencia.smoke.json` (clique em `[20,270]`) |
| M-KIT-05 | `assets/ui/slider-preenchimento.png` (296x12; margens 6/6/0/0) | `scripts/UiHelpers.gd:61,149-151` (`estilo_preenchimento`); `scenes/OptionsScreen.gd:131` | `export/ui/cheio-*.png` (16x8; margens 6/6/3/3) | idem M-KIT-04; o `cheio` tambem preenche a barra do HUD (`hud_powerup.yaml`, `valor: 0.6`) | E9 kit de UI e fonte | idem M-KIT-04 |
| M-KIT-06 | `assets/ui/slider-cursor.png` (24x32) | `scripts/UiHelpers.gd:29,62,154-156` (`estilo_cursor`); `scenes/OptionsScreen.gd:134,596` | `export/ui/icone-puxador.png` (24x32, 1 quadro; `ui.yaml`: "cursor do slider") | mesmo tamanho; passa de textura de cursor para icone do kit (`cursor: puxador` em `opcoes.yaml`, faixa de toque `toca_h: 48`) | E9 kit de UI e fonte | `opcoes.smoke.json` |
| M-KIT-07 | `assets/ui/slider-cursor-arrastando.png` (28x40) | `scripts/UiHelpers.gd:30,63,155-156`; `scenes/OptionsScreen.gd:596` (`estilo_cursor(arrastando)`) | sem destino: o export tem um so puxador (24x32) | o cursor maior enquanto arrasta nao tem peca; ver "Lacunas" | E9 kit de UI e fonte | `opcoes.smoke.json` |
| M-KIT-08 | `assets/ui/pausa-{normal,pressed}.png` (48x48, circulo, 2 estados) | `scripts/UiHelpers.gd:31,64-67,159-161` (`estilo_pausa`); `scenes/PauseBotao.gd:155`; `scenes/ModosScreen.gd:479` (setas); `scenes/RankingTela.gd:825,881` (usa a base da pausa quando o botao e circular; qual botao, a feature confere) | `export/ui/botao_hud-*.png` (46x50 = 40x44 + folga 3; margens 17/17/17/19; estilo `texto`; verde-petroleo escuro) para o botao de pausa; `botao-*.png` com icone para as setas e o fechar | circulo 48x48 sem 9-slice -> pilula esticada a 48x48 (`hud.yaml`: `botao_hud` 48x48 em (8,8), `fixo`); no yaml, as setas dos modos e o fechar do ranking sao `botao` 48x48 com `icone-seta_esq`/`icone-seta_dir`/`icone-fechar` (`modos.yaml`, `ranking.yaml`), nao a base da pausa | E9 kit de UI e fonte | `pausa-retomada.smoke.json` (clique em `[28,28]`, dentro de 8..56 do `hud.yaml`) |
| M-KIT-09 | `assets/ui/pausa-glifo.png` (20x24) | `scenes/PauseBotao.gd:13` (`TEX_GLIFO`) | `export/ui/icone-pausa.png` (20x22) | altura 24 -> 22 | E9 kit de UI e fonte | `pausa-*.smoke.json` (so se o glifo mexer em coordenada de clique) |
| M-KIT-10 | `assets/ui/icone-trofeu.png` (24x24) | nenhum `preload`/`load` em `scenes/` e `scripts/` (grep): orfao hoje | `export/ui/icone-trofeu.png` (24x23, 1 quadro) | passa a ser usado: `menu.yaml` (botao Ranking) e `derrota.yaml` (Ver ranking), ambos com `icone: trofeu`; altura 24 -> 23 | E9 kit de UI e fonte | `ranking.smoke.json` (clique no botao Ranking do menu, `[180,446]`) |
| M-KIT-11 | `assets/ui/icone-ad.png` (24x24) | nenhum `preload`/`load` em `scenes/` e `scripts/` (grep): orfao hoje; o slot do botao e `scripts/MenuLayout.gd:17,23,96-98` (`slot_remover`, sem node ate o E8) | sem destino: nao ha `icone-ad` em `export/ui/` e `menu.yaml` nao tem o botao Remover anuncios | hipotese registrada: manter o PNG antigo orfao ate o E8; a decisao fina (manter ou pedir a peca na esteira) e da feature dona. O PNG nao pode ser apagado por outra feature | E9 kit de UI e fonte | nenhum |
| M-KIT-12 | sem peca antiga: `botao_hud` | candidatos: `scenes/PauseBotao.gd` (HUD), `scenes/PowerUpHud.gd:12` (pastilha), `TutorialCard`/runner (botao "Pular" de 88x48 em `primeira_partida.json`) | `export/ui/botao_hud-*.png` (46x50; margens 17/17/17/19), `ui.json` estilo `texto` | peca nova: botao que fica sobre a partida, mais escuro que o `botao` (a madeira do `botao` camufla com a terra das plataformas, `ESTADO.md` rodada 7); consumidor futuro: HUD (M-TEL-02, M-TEL-03). Ver tambem M-KIT-08 | E9 kit de UI e fonte; uso por E9 telas jogo e menu | `pausa-*.smoke.json` |
| M-KIT-13 | sem peca antiga: `aba` | candidato: `scenes/RankingTela.gd` (escopo Geral, Semana, Hoje; 3 botoes de 100 px no HEAD, `ESTADO.md` rodada 7) | `export/ui/aba-*.png` (46x50; margens 17/17/17/19; estilo `rotulo`); estado `foco` = a aba escolhida | peca nova (108x48 em `ranking.yaml`); o HEAD marca a escolhida de outro jeito, o export usa `foco` para isso | E9 kit de UI e fonte; uso por E9 telas opcoes, ranking e derrota | `ranking.smoke.json` |
| M-KIT-14 | sem peca antiga: `campo` | candidato: `scenes/ApelidoDialogo.gd:91,138-139` (o campo do apelido e um `LineEdit` real, `_campo`/`_novo_campo()`) | `export/ui/campo-*.png` (46x38 = 40x32 + folga 3; margens 17/17/17/17; estilo `placa`; "campo de texto (afundado)") | peca nova: 288x52 em `apelido.yaml` | E9 kit de UI e fonte; uso por E9 telas opcoes, ranking e derrota | nenhum smoke lido cobre o apelido |
| M-KIT-15 | sem peca antiga: `linha` | candidato: `scenes/RankingLista.gd` (linhas da lista; `class_name` em `:1`; 312x34 no HEAD, `ESTADO.md` rodada 7) | `export/ui/linha-*.png` (28x28 = 24x24 + folga 2; margens 12/12/12/12; estilo `placa`); estado `foco` = a linha do jogador | peca nova: 344x44 em `ranking.yaml` (8 linhas na tela de prova, a lista do jogo rola) | E9 kit de UI e fonte; uso por E9 telas opcoes, ranking e derrota | `ranking.smoke.json` |
| M-KIT-16 | sem asset antigo (o HEAD so tem `icone-trofeu`, `icone-ad` e `pausa-glifo`) | `engrenagem`, `casa`, `reiniciar`: botoes da pausa e do menu (`pausa.yaml`, `menu.yaml`); `seta_esq`, `seta_dir`: `ModosScreen.gd:479`, `RankingTela.gd:825`; `fechar`: `RankingTela.gd`; `marca`: paginacao do carrossel de `ModosScreen.gd`; `recorde`: `DerrotaOverlay.gd` | `export/ui/icone-{engrenagem,casa,reiniciar,seta_esq,seta_dir,fechar,marca,recorde}.png` (tamanhos em `ui.json`: engrenagem 24x24, casa 22x23, reiniciar 19x21, setas 17x22, fechar 22x22, marca 12x12 com 2 quadros, recorde 44x37 com 6 quadros) | icones novos usados pelas telas; nao ha asset equivalente no HEAD (as setas de `ModosScreen.gd:479` usam a base circular da pausa, M-KIT-08). Quadros alem do 0 ficam em `icone-<nome>-<n>.png` (ex.: `icone-marca-1.png`) | E9 kit de UI e fonte; uso por E9 telas jogo e menu / E9 telas opcoes, ranking e derrota | `modos.smoke.json` (marcas), `derrota-ver-ranking.smoke.json` |
| M-KIT-17 | tweens soltos do HEAD (vinheta, fade do tutorial e do touchhint; `ESTADO.md` rodada 7) | `scenes/LevelUpFrame.gd:1`, `scenes/TutorialCard.gd:27` (`FADE_S`), `scenes/TouchHint.gd:45` (`FADE_S`) | `ui.json` bloco `movimento`: `aperta` 120 ms, `solta` 90 ms, `entra_tela` 180 ms (16 px), `sai_tela` 120 ms, `pop` 160 ms (`[-3,-4,-2,0]` px), `recorde` (3 piscadas de 90 ms) | a arte entrega tempos e pixels; quem move e o codigo do jogo (tween em px inteiros, sem escala quebrada). O HEAD nao tem pressao animada, transicao de tela, pop de pontos nem flash de recorde | E9 kit de UI e fonte | nenhum |

Pecas sem par antigo: `botao_hud`, `aba`, `campo` e `linha` (M-KIT-12 a 15).
`placa` tem par (`painel.png`, M-KIT-03) e `cheio` tem par (`slider-preenchimento.png`, M-KIT-05).

## Fonte

Troca de `fonts/m5x7.ttf` (CC0, 16 px nativa, usada so em 32 e 64 px) por `export/ui/Jersey15-Regular.ttf` (SIL OFL, 27 px
nativa) mais `Jersey15-OFL.txt`. A escolha e da esteira (`ESTADO.md`, rodada 7: so quatro das fontes medidas tem grade
inteira; a `m5x7` do jogo sai). Os estilos de `ui.json` dao as escalas inteiras: texto e rotulo 27 (escala 1), titulo e
rotulo do CTA 54 (escala 2) e `numero_placa` 81 (escala 3, os pontos da derrota).

Divergencia a resolver na feature dona: o roteiro do epic cita so `UiHelpers.gd:9` como consumidor, mas o HEAD tem seis
consumidores de codigo da fonte (M-FON-01 a 06), mais constantes de medida e cinco arquivos de teste (M-FON-07). A
feature precisa trocar todos, e `TAMANHOS_UI = [32, 64]` -> `[27, 54]` nao cobre o 81 de `numero_placa`.

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-FON-01 | `fonts/m5x7.ttf` (34300 bytes, CC0 1.0; `fonts/LICENSES.md:7,9`) | `scripts/UiHelpers.gd:9` (`FONTE`), `:70` (`FONTE_NATIVO = 16`), `:72` (`TAMANHOS_UI = [32, 64]`), `:74-76` (`TAMANHO_TITULO` 64, `TAMANHO_BOTAO` 64, `TAMANHO_TEXTO` 32); usada por `novo_label` (`:174`) | `export/ui/Jersey15-Regular.ttf` (101,8 KB) + `export/ui/Jersey15-OFL.txt` | `FONTE_NATIVO` 16 -> 27; `TAMANHOS_UI` `[32, 64]` -> `[27, 54]` (mais o 81 se `numero_placa` entrar); `TAMANHO_TEXTO` 32 -> 27; `TAMANHO_TITULO` e `TAMANHO_BOTAO` 64 -> 54 (CTA) ou 27 (botao de escala 1, conforme o estilo). Licenca CC0 -> OFL: `fonts/LICENSES.md` passa a citar a Jersey 15 (atualizacao na feature dona) | E9 kit de UI e fonte | `test/test_ui_tamanhos.gd:4,102`, `test/test_ui_helpers.gd:94`, `test/test_ui_glifos.gd:5` |
| M-FON-02 | idem | `scenes/ModoBotao.gd:16` (`preload` proprio) | idem | trocar o `preload`; o tamanho vem de `UiHelpers` | E9 kit de UI e fonte | `modos.smoke.json` |
| M-FON-03 | idem | `scenes/OpcoesBotao.gd:18` | idem | idem M-FON-02 | E9 kit de UI e fonte | `opcoes.smoke.json` |
| M-FON-04 | idem | `scenes/RankingBotao.gd:17` | idem | idem M-FON-02 | E9 kit de UI e fonte | `ranking.smoke.json` |
| M-FON-05 | idem | `scenes/TouchHint.gd:13` (`FONTE`), `:14` (`FONT_SIZE = UiHelpers.TAMANHO_TEXTO`), `:122-123` (`largura_texto` mede na fonte e no tamanho) | idem | trocar o `preload`; a largura dos textos da dica (cabem em 152 px, `:21`) muda com a fonte nova | E9 kit de UI e fonte (a dica em si: ver M-TUT-02) | `dica-toque.smoke.json`, `dica-toque-a.smoke.json`; testes de `TouchHint` (levantamento na secao de testes) |
| M-FON-06 | idem | `scenes/Stage.tscn:6` (`ext_resource` id 4), usado em `Pontos` (`:87-88`, tamanho 64), `Play` (`:102-103`, 64), `Last` (`:124-125`, 32) e `Best` (`:139-140`, 32) | idem | cena com fonte e tamanho gravados no `.tscn`; os quatro nos mudam de fonte e de tamanho (64 -> 54, 32 -> 27) | E9 kit de UI e fonte | `tutorial.smoke.json` e os que leem o placar |
| M-FON-07 | idem | constantes medidas sobre a `m5x7`: `scripts/RankingTelaConstantes.gd:4`; testes: `test/test_ranking_medicao_glifo.gd:5,32`, `test/test_ranking_tela_dados.gd:181,204`, `test/test_ui_glifos.gd:5,57,70,81`, `test/test_ui_helpers.gd:94`, `test/test_ui_tamanhos.gd:4,102` (le `fonts/m5x7.ttf.import`: `hinting = 0`, `subpixel_positioning = 0`, `oversampling = 1.0`, `antialiasing = 0`, `docs/fonte-pixel-tamanho-nativo.md:20`); licenca: `test/test_sfx_licencas.gd:160,189` (exige a linha `m5x7.ttf` em `fonts/LICENSES.md`) | idem | as medidas de glifo e de largura do ranking precisam ser refeitas com a Jersey 15; o `.import` da fonte nova precisa das mesmas quatro opcoes de pixel; o teste de licencas troca a linha esperada | E9 kit de UI e fonte | os arquivos citados na coluna "Consumidor" |

Documentos que falam da fonte antiga e nao sao codigo: `docs/fonte-pixel-tamanho-nativo.md:3,20`,
`docs/planejamento-design/direcao-de-arte.md:369,514,627,640`, `handoff-power-ups-e-modos.md:25`,
`handoff-ranking-online.md:31`, `handoff-telas-novas.md:55`; a limpeza dos que sobram fica com `E9 limpeza de docs`.

## Telas

Cada `telas/<nome>.yaml` e uma tela montada pela esteira sobre um cenario, em 360x640 (e 924 de altura). No jogo toda a UI
e codigo: as telas sao implementadas por cenas-script sem `.tscn` (so `Stage.tscn` existe), instanciadas por
`scenes/Stage.gd`. Nesta tabela "Asset antigo" e a tela do HEAD (medidas), e "Destino" e o yaml da esteira. As provas
da esteira (`menu_estados`, `menu_logo_d`, `menu_logo_e`, `prova_icones`, `ref/`) nao sao tela final e estao em "Fora do
E9".

| ID | Asset antigo (tela no HEAD) | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-TEL-01 | Menu: logo 312x96, Modo 296x52, Play 296x72, Opcoes, slot Ranking, slot Remover, faixa do placar 328x84 com `Last` e `Best` de 312x34 | `scripts/MenuLayout.gd:9-17` (tamanhos), `:20-26` (`Y_*`), `:37-41` (`play_top`), `:57-98`; `scenes/Stage.tscn:71-78` (Logo), `:95-145` (Play, FaixaPlacar, Last, Best); `scenes/Stage.gd:556,564` (pele do Play e da faixa), `:386,391,396` (`OpcoesBotao`, `ModoBotao`, `RankingBotao`) | `telas/menu.yaml` (logo `y: 44`, Modo `y: 196`, Jogar `y: 260`, Opcoes `y: 344`, Ranking `y: 408`, placa 296x84 `ancora: base` `y: -168`) | o yaml fixa y absolutos; o `play_top` do HEAD, com a safe area igual a tela de 640, da 272 (`max(172, min(284, 640 - 368))`), Modo 208, Play 272, Opcoes 356, Ranking 420: o yaml fica 12 px acima. Faixa 328x84 com duas linhas separadas -> placa 296x84 com um texto de duas linhas. Botao com texto "Jogar" no yaml, "Play" em `Stage.tscn:104`; "Modo: Classico" com acento. Icones nos botoes Opcoes (engrenagem) e Ranking (trofeu). O slot Remover anuncios (`MenuLayout.gd:17,23`) nao existe no yaml. Estado `desligado` do Play ("Ja jogado hoje", `MenuLayout.gd:64`) so na prova `menu_estados`. Logo: ver M-ILU-01 | E9 telas jogo e menu | `tutorial.smoke.json`, `tutorial-reabertura.smoke.json`, `modos.smoke.json`, `modo-*.smoke.json`, `fundo-nevoa.smoke.json`, `dica-toque*.smoke.json`: cliques em `[180,234]` (Modo), `[180,382]` (Opcoes), `[180,446]` (Ranking) e `[180,308]`/`[360,616]` a 2x (Play); todos continuam dentro dos retangulos do yaml (Modo 196..248, Opcoes 344..396, Ranking 408..460, Play 260..332) |
| M-TEL-02 | HUD: pontos em fonte 64 alinhados a direita (274x60), botao de pausa circular 48x48 | `scenes/Stage.tscn:80-93` (`Pontos`), `scenes/PauseBotao.gd:13,155`, `scenes/Stage.gd:368` | `telas/hud.yaml`: `botao_hud` com `icone: pausa` 48x48 em (8,8) `fixo`; `Pontos` estilo `titulo` (escala 2 = 54 px, contorno e sombra) em (192,8) 160x48, `alinha: dir`, `demo: pop` | pausa circular -> pilula `botao_hud`; pontos sem faixa (o HEAD nao tem a faixa que a direcao de arte pede, `ESTADO.md` rodada 7) -> texto com contorno e sombra de 2 px; fonte 64 -> 54; ganha o `pop` de 160 ms quando o numero muda | E9 telas jogo e menu | `pausa-retomada.smoke.json` (clique em `[28,28]`, dentro de 8..56), `pausa-*.smoke.json` |
| M-TEL-03 | HUD com power-up ativo: icone 32 e barra 80x8 | `scenes/PowerUpHud.gd:1,12` (`ALTURA = 32.0`), instanciado em `scenes/Stage.gd:361` | `telas/hud_powerup.yaml`: pastilha `botao_hud` 96x60 em (252,64), icone `relogio` 32x32 (o item do jogo: `export/ui/icone-relogio.png`, 26x19, 8 quadros em `icone-relogio-1..7.png`; `ui.yaml:39`), texto de segundos (estilo `texto`), barra `trilho` + `cheio` de 80x8 | pastilha escura sob os pontos (tira o azul do relogio e o laranja da barra de cima do jogo, `hud_powerup.yaml:1-3`); icone e barra no kit (M-KIT-04, 05, 12). So o `relogio` aparece: ver M-ITE-05 e "Lacunas" | E9 telas jogo e menu | `power-up.smoke.json`, `camaleao.smoke.json`, `desacelera.smoke.json` |
| M-TEL-04 | Pausa: botoes de 224x64 (Continuar, Opcoes, Reiniciar, Sair) | `scenes/PauseOverlay.gd:1,85,93,99,334`, instanciado em `scenes/Stage.gd:372`; `scenes/PauseBotao.gd` (o botao do HUD, `Stage.gd:368`) | `telas/pausa.yaml`: placa 296x396, `Pausado` (`titulo_placa`), `cta` Continuar 248x72, `botao` Opcoes (engrenagem), Reiniciar (reiniciar) e Sair (casa) de 248x52, o que destroi por ultimo e com vao maior | tamanhos 224x64 -> 248x72 e 248x52; icones nos botoes; a ordem dos botoes muda: Continuar, Reiniciar, Opcoes, Sair no HEAD (cliques `[180,326]` e `[180,406]` dos smokes) contra Continuar, Opcoes, Reiniciar, Sair no yaml. O yaml desenha os quatro botoes: o Diario nao tem Reiniciar no jogo (`.claude/CLAUDE.md` do repo, ADR 0008) e a variante nao esta desenhada | E9 telas jogo e menu | `pausa-retomada.smoke.json`, `pausa-foco.smoke.json`, `pausa-sair-reiniciar.smoke.json`, `pausa-diario.smoke.json`, `opcoes.smoke.json`, `tutorial-reabertura.smoke.json`: cliques em `[180,246]` (Continuar), `[180,326]` (Reiniciar), `[180,406]` (Opcoes) e `[180,486]` (Sair), gravados nas posicoes e na ordem antigas: cada um precisa ser relido contra o yaml |
| M-TEL-05 | Modos: carrossel (ilustracao 128, setas 48 circulares, marcas 8x8, OK) | `scenes/ModosScreen.gd:1,122,127,463,479-481`, instanciado em `scenes/Stage.gd:410`; `scenes/ModoBotao.gd` (botao `Modo:` do menu, `Stage.gd:391`) | `telas/modos.yaml`: veu 0,85; `Modos` (`titulo`); `botao` com `seta_esq`/`seta_dir` 48x48 em x 8 e 304; `placa` 136x136 para a arte do modo (quadro de 128); nome (`titulo`), descricao de tres linhas (`texto`); cinco `marca` de 20x20 (quadro 1 = a atual); `cta` OK 200x72 | o quadro da imagem do HEAD e um `estilo_botao("disabled")` (`ModosScreen.gd:127`) -> `placa`; setas circulares -> `botao` com icone; marcas 8x8 -> 12x12 nativas (20x20 no yaml); fonte 27/54. O yaml mostra cinco marcas; o modo de teste (`GameModes.lista(true)`, `GameModes.gd:98-102`) seria a sexta so em debug | E9 telas jogo e menu | `modos.smoke.json`, `modo-puro.smoke.json`, `modo-tempo.smoke.json`, `modo-zen.smoke.json`, `modo-diario.smoke.json`, `fundo-nevoa.smoke.json`, `pausa-diario.smoke.json`: cliques `[180,234]` (abre), `[312,230]` (seta direita), `[180,508]` (OK) |
| M-TEL-06 | Opcoes: tres sliders (Music/SFX/sensibilidade) e botoes de 224x56 | `scenes/OptionsScreen.gd:1,111,116,128-138,596,607`, instanciado em `scenes/Stage.gd:414`; `scenes/OpcoesBotao.gd` (botao do menu, `Stage.gd:386`) | `telas/opcoes.yaml`: placa 328x542, `Opcoes`, tres sliders (`Musica`, `Efeitos`, `Sensibilidade`: texto a esquerda, valor a direita, `trilho` 264x12 + `cheio` + `puxador`, faixa de toque 48), `Ver tutorial` e `Privacidade` 288x52, `cta` Voltar 288x72 | botoes 224x56 -> 288x52; rotulos "Music"/"SFX" em ingles no HEAD (`ESTADO.md` rodada 7) -> "Musica"/"Efeitos" no yaml; o yaml sempre mostra Sensibilidade, o jogo so a mostra com o modo de toque A (`.claude/CLAUDE.md` do repo) | E9 telas opcoes, ranking e derrota | `opcoes.smoke.json`, `opcoes-persistencia.smoke.json`, `tutorial-reabertura.smoke.json`, `privacidade.smoke.json` (cliques `[180,382]`, `[20,270]`, `[180,406]`, `[180,548]`) |
| M-TEL-07 | Apelido: dialogo com campo de texto | `scenes/ApelidoDialogo.gd:1,123,134,143,733,780`, instanciado em `scenes/Stage.gd:436` | `telas/apelido.yaml`: placa 336x332, `Seu apelido`, dica `3 a 24 caracteres`, `campo` 288x52, `cta` Salvar 288x64, `botao` Cancelar 288x52 | campo desenhado por codigo -> peca `campo` (M-KIT-14); acao principal sozinha na linha, Cancelar embaixo | E9 telas opcoes, ranking e derrota | nenhum smoke lido cobre o apelido |
| M-TEL-08 | Privacidade | `scenes/PrivacidadeScreen.gd:1,96,101,104,385`, instanciado em `scenes/Stage.gd:421` | `telas/privacidade.yaml`: placa 328x492, `Privacidade`, `Apelido: <nome>`, botoes Definir apelido, Ver politica, aviso de duas linhas, Apagar meus dados 288x52 | layout novo; aviso agrupado com o botao certo e Apagar por ultimo e mais longe | E9 telas opcoes, ranking e derrota | `privacidade.smoke.json` (cliques `[180,484]`, `[180,492]`, `[180,548]`) |
| M-TEL-09 | Apagar dados: dialogo de confirmacao | `scenes/ApagarDadosDialogo.gd:1,82,87,90,405`, instanciado em `scenes/Stage.gd:426` | `telas/apagar_dados.yaml`: placa 336x306, pergunta, `Seu recorde local fica.`, `botao` Apagar 288x52, `cta` Cancelar 288x64 | layout novo; Cancelar vira a acao principal (cta) e Apagar fica no `botao` | E9 telas opcoes, ranking e derrota | nenhum smoke lido cobre este dialogo |
| M-TEL-10 | Derrota: overlay com resumo do envio e tres botoes | `scenes/DerrotaOverlay.gd:1,80,366-367`, instanciado em `scenes/Stage.gd:379` | `telas/derrota.yaml`: placa 336x456, `Fim de jogo`, `Pontos` com `numero_placa` (escala 3) e `pop`, dois `icone-recorde` de 56x56 ao lado do numero, `Recorde enviado!`, `Sua posicao: 12`, `cta` Jogar de novo 312x72, `botao` Ver ranking (trofeu) e Menu (casa) 312x52 | pontos em fonte 81; efeito de recorde novo (M-EFE-05); icones nos botoes | E9 telas opcoes, ranking e derrota | `derrota-ver-ranking.smoke.json` (clique em `[72,46]`, o voltar do ranking: ver M-TEL-11), `modo-diario.smoke.json`, `modo-tempo.smoke.json` (esperam `lost`) |
| M-TEL-11 | Ranking: voltar 96x52, setas, escopo 3x100, 20 linhas 312x34, barra de rolagem de 4 px | `scenes/RankingTela.gd:1,156,823-883`, instanciado em `scenes/Stage.gd:430`; `scenes/RankingLista.gd:1` (linhas); `scenes/RankingBotao.gd` (botao do menu, `Stage.gd:396`) | `telas/ranking.yaml`: veu 0,85; `fechar` (`botao` 48x48 em (304,8)); `Ranking` (`titulo`); `seta_esq`/`seta_dir` 48x48 em x 40 e 272, nome do modo ao centro; tres `aba` de 108x48 (Geral, Semana, Hoje; `foco` = a escolhida); linhas `linha` 344x44 (a do jogador em `foco`) | o voltar deixa o canto superior esquerdo e vira `fechar` no canto superior direito; escopo em `aba`; linhas 312x34 -> 344x44. O yaml mostra 8 linhas e rodape; a lista rolavel do jogo continua | E9 telas opcoes, ranking e derrota | `ranking.smoke.json` e `derrota-ver-ranking.smoke.json`: o clique `[72,46]` (voltar) cai fora do `fechar` novo (x 304..352, y 8..56) e quebra |

## Logo e imagens dos modos

Logo aprovado: duas linhas, GECKO em verde e JUMP em ambar (`ESTADO.md`, rodada 8). Tamanhos do HEAD lidos do PNG e das
constantes; tamanhos novos lidos do PNG do export.

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-ILU-01 | `assets/ui/logo.png` (312x96) | `scripts/UiHelpers.gd:25` (`LOGO_TAMANHO`); `scripts/MenuLayout.gd:9,57-61` (`logo()`, centrado entre o topo e o Modo), `:30-31` (`PLAY_TOPO_MINIMO = 172` = Logo 96 + folga + Modo 52 + folga); `scenes/Stage.tscn:7,71-78` (`TextureRect` com offsets 24,42 a 336,138); `scenes/Stage.gd:181`, `:1028-1029` (visivel so no menu) | `export/ilustracoes/logo.png` (312x128) | largura 312 igual; altura 96 -> 128 (+32 px): `LOGO_TAMANHO`, `Stage.tscn` e `PLAY_TOPO_MINIMO` (172 -> 204 com a mesma folga) mudam, ou `menu.yaml` (logo em `y: 44`, Modo em `y: 196`) passa a mandar | E9 telas jogo e menu | `tutorial.smoke.json` (captura do menu); testes de `MenuLayout` (levantamento na secao de testes) |
| M-ILU-02 | `assets/modos/classico.png` (128x128) | `scripts/GameModes.gd:9` (`ID_CLASSICO`), `:105-107` (`caminho_imagem`: `res://assets/modos/%s.png`), `:110-115` (`imagem`) | `export/ilustracoes/classico.png` (128x128) | tamanho igual; muda o caminho (`assets/modos/` -> onde a feature colocar o PNG do export) e a arte | E9 telas jogo e menu | `modos.smoke.json` |
| M-ILU-03 | `assets/modos/puro.png` (128x128) | `scripts/GameModes.gd:10,106-107` | `export/ilustracoes/puro.png` (128x128) | idem M-ILU-02 | E9 telas jogo e menu | `modo-puro.smoke.json` |
| M-ILU-04 | `assets/modos/tempo.png` (128x128) | `scripts/GameModes.gd:11,106-107` | `export/ilustracoes/tempo.png` (128x128) | idem M-ILU-02 | E9 telas jogo e menu | `modo-tempo.smoke.json` |
| M-ILU-05 | `assets/modos/zen.png` (128x128) | `scripts/GameModes.gd:12,106-107` | `export/ilustracoes/zen.png` (128x128; usa o `icone-lua` de 34x38 dentro da arte) | idem M-ILU-02 | E9 telas jogo e menu | `modo-zen.smoke.json` |
| M-ILU-06 | `assets/modos/diario.png` (128x128) | `scripts/GameModes.gd:14,106-107` | `export/ilustracoes/diario.png` (128x128; usa o `icone-calendario` de 36x39 dentro da arte) | idem M-ILU-02 | E9 telas jogo e menu | `modo-diario.smoke.json`, `pausa-diario.smoke.json` |

O modo de teste (`GameModeTeste`) nao tem arquivo e `GameModes.imagem` devolve `null` para ele (`GameModes.gd:113-114`);
isso continua.

## Tutorial

Hoje: `TutorialCard` e um cartao "Como jogar" sobre a partida ja correndo, mais o `TouchHint` (dica das zonas de toque),
independente da flag. O export traz o tutorial como dado (`export/tutorial/*.json`) e uma aula jogavel; o runner que o
le e os eventos que ele espera nao existem no HEAD. Eventos, mecanicas, zonas e gestos: `ui.yaml` bloco `tutorial:`
(`:66`; mecanicas `:75-85`, eventos `:86-100`, zonas `:101`).

| ID | Asset antigo | Consumidor (HEAD) | Destino no export | O que muda (antigo -> novo) | Dono | Testes e smokes afetados |
|---|---|---|---|---|---|---|
| M-TUT-01 | `TutorialCard`: cartao 328x344 (`FUNDO`), botao Pular 112x48, regra, amostras (gecko e plataformas), legenda das 4 cores e linhas de controle | `scenes/TutorialCard.gd:19-20` (`Variante`, `Modo`), `:30-31` (`FUNDO`, `BOTAO`), `:49,50` (`GECKO_ARQUIVO`, `PLATAFORMA_TAMANHO`), `:56-68` (textos); instanciado em `scenes/Stage.gd:356` (partida) e `:442` (reabertura); abre em `:716`, fecha em `:726-728`, reabre em `:997-1001` | `export/tutorial/primeira_partida.json` (tipo `guiado`, controle `toque_b`, 5 passos: `andar` ("Arraste aqui", `aula_comeca` -> `andou`), `pular` ("Toque aqui", -> `pulou`), `cor` ("Pise na sua cor", -> `pousou_na_cor`), `troca` ("Siga a cor nova", -> `pousou_na_cor`), `subir` ("Suba sem cair", -> `pontuou_3`)) | **remove** (apresentacao): o cartao de texto com mini-sprites rotulados, `GECKO_ARQUIVO` (M-PER-06) e a legenda por `plataforma-%s.png` (M-PLA-01). **Mantem**: abrir/reabrir pelo "Ver tutorial" das opcoes (`Stage.gd:997-1001`, camada de reabertura `TutorialCard.gd:25`) e as duas variantes `TOQUE`/`TECLADO` (`:19`). A aula roda com o mundo parado e sem derrota, a regra do Zen (`GameModes.gd:64-73`, `ZenRule`); o "Pular" passa a ser `botao_hud` 88x48 em (264,8) | E9 tutorial apresentacao | `tutorial.smoke.json` (cliques `[272,112]` no Pular do cartao, 216..328 x 88..136; no JSON o Pular fica em 264..352 x 8..56: quebra), `tutorial-reabertura.smoke.json` (`[272,112]` tambem); `test/test_tutorial_card.gd` (levantamento na secao de testes) |
| M-TUT-02 | `assets/touchhint-seta.png` (48x48) e `assets/touchhint-linha.png` (2x8, tile) | `scenes/TouchHint.gd:15-16` (`preload`), `:39` (`SETA`), `:73-77` (linha tracejada em `x = 180`), `:286-290` (seta espelhada), `:13-14` (fonte); instanciado em `scenes/Stage.gd:343` | sem destino direto: o export descreve as zonas (`ui.yaml:101`: esquerda `[0,64,180,576]`, direita `[180,64,180,576]`) e os gestos `dedo`/`aponta`, nao a linha nem os blocos de texto | **remove** (apresentacao): a dica de zonas do HEAD (linha tracejada, setas e blocos de texto) sai junto com o cartao; as zonas passam a ser ensinadas pelos gestos `dedo` da aula (M-TUT-01, M-TUT-03). Consumidores a limpar: `Stage.gd:343,357` (`tutorial_card` injetado no `TouchHint`) e `Stage.gd:363` (idem no `PowerUpHud`). A fonte do `TouchHint` e de M-FON-05 | E9 tutorial apresentacao | `dica-toque.smoke.json`, `dica-toque-a.smoke.json` (`dica=1`, so mostram a dica; o clique `[360,616]` a 2x e o Play); `toque*.smoke.json`, `camera-cruza-limite.smoke.json` dependem so de zona e de logica, nao de arte |
| M-TUT-03 | sem asset antigo | candidato: o runner e a apresentacao dos passos | `export/ui/icone-dedo.png` (27x38, 2 quadros: solto e tocando; `icone-dedo-1.png`), `icone-aponta.png` (22x21; balanca `[0,1,2,3,2,1]` a 100 ms), `icone-check.png` (22x20; feito) | icones e gestos novos (`ui.yaml` `gestos`: `toque`, `arrasta`, `arrasta_esq`; ponta do dedo em `[15,11]`) | E9 tutorial apresentacao | nenhum |
| M-TUT-04 | nada ensina power-up, plataforma que racha nem borda | emitir os eventos: `Player`, `Platform`, `Stage` (a feature mapeia onde) | `export/tutorial/dica_power_up.json` (`power_up_a_vista` -> `pegou_power_up`, "Pouse no item"), `dica_racha.json` (`racha_a_vista` -> `saiu_da_que_racha`, "Pule, vai cair"), `dica_borda.json` (`perto_da_borda` -> `cruzou_a_borda`, "Saia pela borda"); tipo `dica`, um passo cada, no primeiro encontro | dicas novas; os eventos de `ui.yaml:86-98` nao existem no HEAD | E9 tutorial eventos e runner (disparo); apresentacao: E9 tutorial apresentacao | nenhum |
| M-TUT-05 | flag `tutorial/visto` | `scripts/TutorialFlag.gd:9-10` (`SECTION`, `KEY`), `:17-21` (`visto`), `:23-25` (`marcar`, liga `Global.tutorial_visto_espelho`); `scenes/Stage.gd:355` | sem destino no JSON: o export nao fala de flag | **mantem** a flag da aula; flags por mecanica (uma por dica) sao decisao do runner | E9 tutorial eventos e runner | `tutorial.smoke.json` (card some na partida 2 e apos recarregar) |
| M-TUT-06 | seam `?tutorial=visto` (so debug) | `scripts/ModoTutorialVisto.gd:12` (`VALOR_MARCADO`), `:15-19` (`decide`), `:24-29` (`read_raw`); `scripts/Global.gd:205,213` | sem destino: seam do jogo | **mantem**: todo smoke, menos `tutorial.smoke.json`, usa `?tutorial=visto` para pular o tutorial; a aula e as dicas novas precisam respeitar o mesmo seam. A ponte expoe `tutorial: aberto/fechado` (`tutorial.smoke.json`): o novo runner precisa mapear o estado dele para esse campo | E9 tutorial eventos e runner | todos os smokes com `tutorial=visto`; `tutorial.smoke.json` (`expect.tutorial`) |
| M-TUT-07 | variante de teclado do cartao | `scenes/TutorialCard.gd:19` (`TECLADO`), `:67` (`TEXTO_CONTROLE_TECLADO = "Setas e espaco"`) | `tutoriais/primeira_partida_teclado.yaml` (controle `teclado`): **sem export e sem revisao** | registrado sem destino: o roteiro existe so como yaml; falta a peca `tecla` do kit | E9 tutorial apresentacao | nenhum smoke lido cobre a variante de teclado do cartao |

## Fora do E9 (kit de UI, ilustracoes e tutorial)

Itens de `esteira-sprites/jogos/gecko-jump/` sem consumidor no jogo.

| Item | Motivo |
|---|---|
| `icone-som` (24x22, 2 quadros: ligado e mudo) | so a prova `prova_icones.yaml` o usa; nenhuma tela final do jogo mostra mudo |
| `icone-lua` e `icone-calendario` | ja estao desenhados dentro das ilustracoes `zen.png` e `diario.png`; nao sao pecas de tela |
| `telas/menu_estados.yaml`, `telas/menu_logo_d.yaml`, `telas/menu_logo_e.yaml`, `telas/prova_icones.yaml` | prova, nao tela final: estados do botao e do CTA, variantes do logo e icones nos botoes de 48x48 |
| `telas/ref/`, `telas/out/` e as pastas de saida por tela e bioma (`hud-ceu`, `menu-manha`...) | prova, nao tela final: o kit antigo so para o "antes" e as montagens geradas |
| estados `apertado`, `desligado` e `foco` de `placa`, `trilho`, `cheio` e `campo` | as telas so usam `normal` (e `foco` em `linha` e `aba`); os outros estados saem do export sem consumidor |
| `tutoriais/*.yaml` e `telas/*.yaml` | fonte da esteira; o jogo consome so o `export/` |

## Lacunas e premissas (kit, telas e tutorial)

| Lacuna | Fonte | Dono |
|---|---|---|
| Nao ha peca `tecla` no kit; o roteiro de teclado esta sem export e sem revisao | `ESTADO.md` (rodada 8, "Em aberto"); `tutoriais/primeira_partida_teclado.yaml` | E9 tutorial apresentacao |
| Dicas `muda_cor` e `pisca` (estagio 3) nao existem: so ha a mecanica e o evento no `ui.yaml` | `ui.yaml:83-84` (mecanicas), `:97-98` (`muda_cor_a_vista`, `pisca_a_vista`) | E9 tutorial apresentacao |
| Onde cada evento do tutorial e emitido (`andou`, `pulou`, `pousou_na_cor`, `pontuou_3`, `power_up_a_vista`, `racha_a_vista`, `cruzou_a_borda`...) nao esta decidido | `ui.yaml:86-98` | E9 tutorial eventos e runner |
| Cursor do slider enquanto arrasta (28x40) nao tem peca no export | `scripts/UiHelpers.gd:63`; `export/ui/ui.json` (so `puxador` 24x32) | E9 kit de UI e fonte |
| `icone-ad` sem destino (slot Remover anuncios, ADR 0015 secao 3); hipotese: manter o PNG antigo ate o E8 | `scripts/MenuLayout.gd:96-98`; `menu.yaml` | E9 kit de UI e fonte |
| Fonte: consumidores alem de `UiHelpers.gd:9` e o tamanho 81 de `numero_placa` fora de `TAMANHOS_UI` | `scenes/ModoBotao.gd:16`, `OpcoesBotao.gd:18`, `RankingBotao.gd:17`, `TouchHint.gd:13`, `Stage.tscn:6`; `ui.yaml:22` | E9 kit de UI e fonte |
| O menu do yaml fica 12 px acima do `MenuLayout` do HEAD e nao tem o slot Remover; qual vale e decisao da feature (a direcao de arte 5.3 manda a coordenada do menu) | `scripts/MenuLayout.gd:20-26,37-41`; `telas/menu.yaml` | E9 telas jogo e menu |
| Pausa do Diario (sem Reiniciar) e Opcoes sem Sensibilidade fora do modo A nao tem variante desenhada | `telas/pausa.yaml`; `telas/opcoes.yaml`; `.claude/CLAUDE.md` do repo | E9 telas jogo e menu (pausa) e E9 telas opcoes, ranking e derrota (opcoes) |
| Em aberto herdado da esteira: X do som mudo em vermelho (cor de jogo) e contorno de texto do Godot x montagem da esteira | `ESTADO.md` (rodada 7, "Em aberto") | E9 kit de UI e fonte |
| Em aberto herdado da esteira: `modos` com texto direto sobre o veu e `menu`/`ranking` soltos na tela alta (924) | `ESTADO.md` (rodada 7, "Em aberto") | E9 telas jogo e menu (menu, modos) e E9 telas opcoes, ranking e derrota (ranking) |
| Strings sem acento no HEAD (ex.: `TutorialCard.gd:62` "Opcoes") contra yaml com acento ("Opções", "Música") | `scenes/TutorialCard.gd:62`; `telas/opcoes.yaml` | E9 kit de UI e fonte (conferido tela a tela por E9 telas jogo e menu e E9 telas opcoes, ranking e derrota) |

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

## Testes e smokes por feature

Lista do que trava a arte, a contagem, a coordenada, o texto ou a fonte antigos e muda na feature dona. So entra arquivo
que depende de um desses; os que dependem so de logica ficam na secao "Lidos e sem dependencia de arte". Cada arquivo
abaixo foi lido inteiro; a coluna "Linhas" aponta o que trava. Onde a linha traz "arquivo nao relido", o numero vem das
linhas M-<area> acima e a feature dona confere antes de editar. Os testes e smokes que o `grep` achou e que o levantamento
nao leu estao na secao "Achados por grep, ainda nao lidos".

Onde a coluna "Testes e smokes afetados" das tabelas por area difere desta secao, vale esta: ela foi feita lendo cada
arquivo (ex.: M-PER-01 e M-ITE-01 a 03 citam smokes que nao travam arte nem coordenada).

Coordenadas dos smokes em px logicos de 360x640 (os de viewport 720x1280 clicam o dobro). Nas telas da esteira, `ancora:
meio` conta a partir do meio da tela (320 em 640); a conta de cada clique esta em "Cliques dos smokes contra as telas".

### E9 personagem

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/test_player_frames_cor.gd` | `:8-11` | tabela de 6 animacoes (`idle`, `run`, `jump`, `fall`, `lose`, `color_change`) com 4/4/2/2/3/3 quadros, FPS e loop | a folha nova traz 9 clipes por direcao (M-PER-03): nomes (`idle_e`, `walk_e`...), contagens e duracao por quadro vem do JSON |
| idem | `:14`, `:23-39`, `:73-76` | um `.tres` por cor em `ressources/gecko_<cor>.tres`, 6 animacoes, quadro 64x64, 4 cores = 4 recursos | os 4 `.tres` saem (M-PER-02); o quadro 64x64 se mantem |
| idem | `:42-48` | `get_frame_texture("idle", 0)` e o `SpriteFrames` do sprite e do fantasma iguais ao `.tres` amarelo | o clipe `idle` vira `idle_e` e o recurso vem do carregador de folha |
| idem | `:51-60`, `:63-70` | `jump`, `lose`, `color_change` sem loop; `idle`, `run`, `fall` com loop; FPS da tabela | loop e velocidade passam a vir do JSON |
| idem | `:91-98` | os 4 `assets/gecko-<cor>.png`, `assets/src/_orig/Gecko.png` e a cena sem `assets/Gecko.png` | os PNG por cor saem (M-PER-01); o original em `_orig` continua |
| idem | `:79-88` | hitbox (20,55 x 57,04) e detector | nao muda: celula 64x64 antes e depois (M-PER-05); fica como esta |

Nenhum smoke lido trava a arte do gecko: os de jogo leem `player.x`/`player.y` da ponte (posicao do corpo, nao do sprite).

### E9 plataformas

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/test_platform_visual.gd` | `:33-38`, `:42-62` | `Visual/Corpo` e um `NinePatchRect` cuja textura termina em `plataforma-<verde,amarelo,azul,vermelho>.png`, 4 caminhos distintos | a plataforma vira folha por familia (M-PLA-01); o caminho e o tipo do no mudam |
| idem | `:72-80` | todo `Control` da plataforma ignora mouse e foco, e existe ao menos um (`:77`) | se o corpo deixar de ser `Control` o `assert_gt` de `:77` falha: reescrever apontando o no novo, mantendo a regra |
| idem | `:90-120` | alfa do no raiz (pisca) e do `Visual` (aviso) em canais separados | nao muda: canais continuam do jogo (ADR 0016) |
| `test/test_platform_rachadura.gd` | `:44-48`, `:60-67`, `:207-259` | overlay `Visual/OverlayRachadura` com textura `plataforma-rachadura-<n>.png` nos 3 estagios e margens 20 | o overlay sai e os estagios viram quadros de `crack_s` (M-PLA-04); o limite de tempo 0,3 s / 0,1 s (`:71-107`) e logica e se mantem |
| idem | `:262-273` | `overlay.size == corpo.size` apos `set_largura(88)` | o overlay sai; a largura segue o corpo |
| idem | `:111-205` | 6 a 8 `PlatformPedacos` no colapso, gravidade 440, somem em 0,35 s, mesma semente = mesmas posicoes | `break_s` substitui o burst (M-PLA-05); a feature decide se `PlatformPedacos` sai (testes saem) ou fica so como disparo |
| `test/test_platform_troca_de_cor.gd` | `:43`, `:48`, `:195`, `:201` (linhas de M-PLA-01 e M-PLA-06; arquivo nao relido) | o nome do PNG da cor trocada | a troca passa a ser `change_out_s`, quadro neutro e `change_in_s`; a feature le o arquivo antes de editar |
| `test/test_tutorial_card.gd` | `:286-287`, `:300` | legenda e amostra pelo PNG `plataforma-<cor>.png` | pertence ao E9 tutorial apresentacao (abaixo); a plataforma so nao pode apagar o PNG antes |

Nenhum smoke lido clica ou le a arte da plataforma; `estagio*.smoke.json` e `gecko.smoke.json` nao tem clique (ver "Achados por grep").

### E9 itens e efeitos

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `scripts/PowerUpDesenho.gd` (codigo, nao teste) | `:15-19`, `:40`, `:48` | `preload` dos 3 `powerup-*.png` e `draw_texture_rect` da textura inteira no quadro 32x32 (`TAM`, `:12`) | a folha de 256x128 nao cabe nesse desenho: precisa de `AtlasTexture` ou regiao do quadro 0; o item ocupa ~22x18 dentro do quadro (M-ITE-01 a 03) |
| idem | `:25-33` | glifo 4x4 de tipo sem forma (fakes de teste) | nao muda |
| `test/test_power_up_icone.gd` | `:44`, `:51`, `:123` | o comando de desenho do icone e do HUD e 1 textura com `rect` (0,0,32,32) e cor branca; a textura tem 32x32 (`:51`); o icone cobre os 32x32 | a folha animada de 256x128 reprova `:51`; o `rect` e a textura dependem de como a feature recorta o quadro (regiao do quadro 0 ou `AtlasTexture`) |
| idem | `:28-36`, `:89-98` (C925) | mascara alfa nao vazia e silhuetas diferentes em cada par dos 3 tipos reais | continua valendo se a mascara for lida do quadro 0 de cada folha; o item de ~22x18 dentro do quadro deve diferir entre `pocao`, `relogio` e `coracao` |
| idem | `:39-46`, `:55-70` (C921, C931, C932) | o comando do icone da plataforma e o do HUD saem da mesma fonte (`PowerUpHud.comandos_do_tipo`) | nao muda por arte; muda se o HUD passar a usar o quadro animado e o icone da plataforma outro |
| idem | `:101-115`, `:117-123`, `:127-145` | glifo dos fakes, icone centrado de 32x32, flutuacao de +/-2 px | nao muda (M-ITE-04: a flutuacao e do jogo) |

Nenhum smoke lido tem clique de item: `power-up`, `camaleao`, `desacelera` e `segunda-chance` nao usam `click`, `tap`, `drag`,
`touches` nem `hold` (busca por esses cinco verbos em `test/smoke`), logo nao travam coordenada; o que mostram da arte e
por print. Ficam para ler `test_power_up_hud.gd` e `test_power_up_hud_relogio.gd` (secao "Achados por grep, ainda nao lidos").
Os efeitos (M-EFE-01 a 05) nao tem teste nem smoke que os trave hoje: nao ha ponto de disparo no HEAD; `derrota-ranking.smoke.json`
(M-EFE-05) esta na lista dos nao lidos.

### E9 cenario

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/test_nevoa_asset.gd` | `:6`, `:12-18` | `assets/nevoa.png` carregado como textura | `base-0`/`base-1` por bioma substituem a faixa unica (M-CEN-07) |
| idem | `:47-52` | largura 360 e altura igual a `NevoaRegime.ALTURA_SEGURA`, `ALTURA_MENU` e `ALTURA_PERIGO` (24) | a faixa passa a 80 px e a altura maxima da zona a 96: a regra de regime e a constante mudam junto |
| idem | `:56-75` | todo pixel visivel opaco e na cor `branco_texto` da paleta | o export traz tinta por bioma: a premissa de uma cor so nao vale; a feature decide o que continua verificado |
| idem | `:79-85` | costura em x sem salto maior que o degrau interno | vale para as duas faixas novas se o periodo de 360 se mantem |
| `test/smoke/fundo-nevoa.smoke.json` | `:7-31`, `:34-39` | cliques de Modo/seta/OK do menu e partida por Space; a nevoa e provada por print (`menu-classico-nevoa`, `menu-zen-sem-nevoa`, `perigo-classico`); `:38` espera `player.y >= 590` | os `expect` seguem; so os prints mudam com a nevoa nova; o `player.y >= 590` depende da distancia da regra (do jogo) |

`FundoBiomas` (`e0..e3`, M-CEN-01 a 05) tem testes achados por grep e nao lidos; ver "Achados por grep, ainda nao lidos".

### E9 kit de UI e fonte

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/test_ui_kit.gd` | `:8-27`, `:79-84` | dimensao exata de 18 PNG de `assets/ui/` (`botao-normal` 296x52, `botao-focus` 300x56, `cta-*` 296x72, `slider-*`, `pausa-*`, `icone-trofeu` e `icone-ad` 24x24, `logo` 312x96) | cada peca do export tem outro nome (`apertado`, `desligado`, `foco`) e outro tamanho (M-KIT-01 a 11); o logo e a ilustracao (M-ILU-01) |
| idem | `:26` | `icone-ad` 24x24 | continua enquanto o PNG ficar orfao ate o E8 (M-KIT-11); se sair, a linha sai |
| idem | `:29`, `:86-89` | `painel` maior que as margens 27+16 e 16+18 | `placa` 40x40 com margens 14 (M-KIT-03) |
| idem | `:92-100` | paleta de trabalho com 24+ cores e todo pixel visivel do kit dentro de `assets/src/palette.gpl` | premissa a conferir: o export da esteira e as cores da `placa` e do `botao_hud` precisam estar nessa paleta, ou a paleta ganha as cores |
| idem | `:111-115` | `<peca>.png.import` com `compress/mode=0` e `mipmaps/generate=false` | todo PNG novo importa com as mesmas opcoes |
| idem | `:132-148` | margens do `botao` 32/32/26/26 e do `cta` 36/36/30/30; `focus` desenha 2 px alem (`expand_margin`); estado ruim cai em `normal`; chaves de `UiHelpers.ESTADOS_BOTAO` | margens 17/17/17/19 e 23/23/23/27, estados renomeados e `foco` sem folga fora do PNG (secao Kit de UI) |
| idem | `:151-159` | margens do painel, trilho e preenchimento; cursor 24x32 e 28x40 (arrastando); pausa 48x48 em 2 estados | `trilho`/`cheio` 16x8 com margens 6/6/3/3; o cursor arrastando nao tem peca (M-KIT-07); `botao_hud` no lugar da pausa |
| `test/test_ui_tamanhos.gd` | `:4`, `:102` (linhas de M-FON-01 e M-FON-07; arquivo nao relido) | `fonts/m5x7.ttf`, o `.import` da fonte (`hinting`, `subpixel_positioning`, `oversampling`, `antialiasing`) e `TAMANHOS_UI` `[32, 64]` | `[27, 54]` mais o 81 de `numero_placa`; o `.import` da Jersey 15 com as mesmas quatro opcoes |
| `test/test_ui_helpers.gd` | `:94` (M-FON-07; nao relido) | fonte `m5x7.ttf` | troca de fonte |
| `test/test_ui_glifos.gd` | `:5`, `:57`, `:70`, `:81` (M-FON-07; nao relido) | medida de glifo sobre a `m5x7` | medidas refeitas com a Jersey 15 |
| `test/test_ranking_medicao_glifo.gd` | `:5`, `:32` (M-FON-07; nao relido) | medida de glifo e largura do ranking na `m5x7` | idem |
| `test/test_ranking_tela_dados.gd` | `:181`, `:204` (M-FON-07; nao relido) | largura das linhas do ranking na `m5x7` | idem |
| `test/test_tutorial_card.gd` | `:562-577`, `:627` | `TEX_PAINEL`, `TEX_BOTAO["normal"]`, `["focus"]`, `["pressed"]` e fonte sem `StyleBoxFlat` | a renomeacao dos estados quebra as chaves `"focus"` e `"pressed"` (`:572`, `:574`, `:627`); o dono do cartao decide se o teste sai com ele |
| `test/test_sfx_licencas.gd` | `:152-157` | cabecalho de `fonts/LICENSES.md` com 7 colunas (`Arquivo` ... `Uso comercial (E7/E8)`) | nao muda se a linha da Jersey 15 seguir as 7 colunas |
| idem | `:159-164` | a linha `m5x7.ttf` cita `CC0` e `Liberada` | a linha troca para a Jersey 15 (SIL OFL): o teste muda de fonte e de licenca |
| idem | `:180-191` | a linha `m5x7.ttf` com a URL `managore.itch.io/m5x7` e `CC0` | idem; com a linha removida o `contains` da URL falha |
| idem | `:41`, `:98` | lista aceita de licencas (sem OFL) | hoje so vale para `sounds/`; a lista da secao 7.1 de `docs/planejamento-design/direcao-de-arte.md` precisa citar a OFL (E9 limpeza de docs confere) |
| `fonts/LICENSES.md` (nao teste) | `:5`, `:7`, `:9`, `:11-12` | cabecalho de 7 colunas, linha `m5x7.ttf` (CC0), sha256 e bytes do arquivo, fonte da licenca | a feature troca a linha, o hash e a fonte da licenca pela Jersey 15 (`Jersey15-OFL.txt`) |
| `scenes/Stage.tscn` (cena, nao teste) | `:6`, `:88`, `:103`, `:125`, `:140` | `ext_resource` da fonte (id 4) e tamanhos gravados: `Pontos` 64, `Play` 64, `Last` 32, `Best` 32 | trocar a fonte e os tamanhos (M-FON-06); o contorno gravado (`:86` com 4 px; `:101`, `:123`, `:138` com 2 px) contra o contorno de 2 px mais sombra de `ui.yaml:16-17` e o ponto aberto do contorno |

Nenhum smoke depende do kit alem dos cliques de botao (ver as telas abaixo).

### E9 telas jogo e menu

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `scenes/Stage.tscn` (cena, nao teste) | `:71-78`, `:95-145` | `Logo` 312x96 (offsets 24,42 a 336,138), `Play` gravado 248x72 com texto `Play` (o codigo dimensiona o Play em 296x72, `MenuLayout.gd:10`), `FaixaPlacar` 328x84, `Last` e `Best` de 312x34 | logo de 312x128, `Jogar`, placa 296x84 (M-TEL-01, M-ILU-01) |
| `test/test_modos_ilustracoes.gd` | `:23-30`, `:69-86` | cada modo carrega `res://assets/modos/<id>.png` com 128x128 (`:29`, `:74`, `:84`) | so se a feature mudar o caminho; a arte nova 128x128 passa em `:28` |
| idem | `:53-66`, `:119-126` | 5 imagens distintas por pixel; `TextureRect` Nearest e slot 128x128 | nao muda (o yaml mostra a arte em quadro de 128 dentro da `placa` de 136) |
| `test/smoke/modos.smoke.json` | `:9`, `:13-16` (repete por modo, ate `:56`) | `[180,234]` abre o seletor, `[312,230]` seta direita, `[180,508]` OK | continuam dentro das telas do yaml (ver cliques abaixo); os prints dos 6 seletores mudam |
| `test/smoke/modo-puro.smoke.json`, `modo-tempo.smoke.json`, `modo-zen.smoke.json`, `modo-diario.smoke.json` | `modo-puro:8-12`, `modo-tempo:8-14`, `modo-zen:8-16`, `modo-diario:8-19` | os mesmos tres cliques do seletor | idem |
| `test/smoke/modo-zen.smoke.json` | `:33-38` | pausa por `Escape` e `Sair` em `[180,486]` | ver "Cliques dos smokes contra as telas" (Sair continua dentro) |
| `test/smoke/modo-diario.smoke.json` | `:35`, `:38-41` | clique no Play desabilitado `[180,308]` e jump nao saem do menu | Play em 260..332 no yaml; o estado desligado so existe na prova do menu |
| `test/smoke/pausa-retomada.smoke.json` | `:25`, `:28` | `[28,28]` botao de pausa e `[180,246]` Continuar | continuam dentro do `botao_hud` (8..56) e do Continuar (206..278) |
| `test/smoke/pausa-foco.smoke.json` | `:20`, `:31` | `[180,246]` Continuar | continua dentro |
| `test/smoke/pausa-sair-reiniciar.smoke.json` | `:21`, `:28` | `[180,326]` Reiniciar (espera `score` lt 1 em `:23`) e `[180,486]` Sair | `[180,326]` sai do lugar: ver abaixo |
| `test/smoke/pausa-diario.smoke.json` | `:30`, `:34`, nota em `:5` | `[180,326]` no vao entre Continuar e Opcoes (nada acontece) e `[180,446]` Sair, em bloco de 3 botoes (y0 162) | o yaml desenha 4 botoes; a pausa do Diario nao esta desenhada (lacuna abaixo) |
| `test/smoke/opcoes.smoke.json`, `tutorial-reabertura.smoke.json` | `opcoes:28`, `tutorial-reabertura:30` | `[180,406]` Opcoes da pausa | `[180,406]` sai do lugar: ver abaixo |

Pelo teste GUT, ficam para a feature ler: `test_menu_layout.gd`, `test_menu_slots_reservados.gd`, `test_smoke_cliques_menu.gd`,
`test_stage_hud.gd`, `test_pause_overlay.gd`, `test_modos_screen.gd` e `test_modo_botao.gd` (achados por grep, nao lidos).

### E9 telas opcoes, ranking e derrota

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/smoke/opcoes.smoke.json` | `:7`, `:11`, `:14`, `:31` | `[180,382]` Opcoes do menu, `[20,270]` slider, `[180,548]` Voltar | `[20,270]` fica 28 px a esquerda do trilho do yaml (x 48..312); `[180,548]` continua no Voltar (496..568) |
| `test/smoke/opcoes-persistencia.smoke.json` | `:7`, `:11`, `:14` | os mesmos tres cliques; `volume.sfx` e `volume.music` na ponte | idem |
| `test/smoke/privacidade.smoke.json` | `:7`, `:10`, `:13`, `:16` | `[180,382]`, `[180,484]` abre Privacidade, `[180,492]` volta, `[180,548]` Voltar das opcoes | `[180,484]` cai fora do botao Privacidade (428..480): ver abaixo; `[180,492]` continua no Voltar da subtela (470..542, `privacidade.yaml`) |
| `test/smoke/ranking.smoke.json` | `:8`, `:28`, notas em `:5` | `[180,446]` abre o ranking, `[72,46]` Voltar, e a ordem de foco por teclas (`ArrowDown` para a pilula, `ArrowRight` cicla o modo, `:11-25`) | `[72,46]` quebra; a pilula do modo vira `seta_esq`/`seta_dir` e nome (M-TEL-11), entao a ordem de foco e a navegacao por `ArrowRight` precisam ser relidas |
| `test/smoke/derrota-ver-ranking.smoke.json` | `:16`, `:21`, `:27` | `ArrowDown` do Jogar de novo para Ver ranking, `Enter` aciona, `[72,46]` Voltar do ranking | a ordem do yaml (Jogar de novo, Ver ranking, Menu) se mantem; `[72,46]` quebra |
| `test/smoke/derrota-ver-ranking.smoke.json` | `:12-15` | queda por `ArrowLeft` e espera de 2,5 s da animacao de derrota | nao muda (logica) |

Apelido e Apagar dados nao tem smoke lido (M-TEL-07, M-TEL-09). Ficam para ler: `test_options_screen.gd`,
`test_ranking_tela.gd`, `test_ranking_botao.gd`, `test_ranking_tela_dados.gd`, `test_ranking_medicao_glifo.gd`,
`test_stage_opcoes_menu.gd` (achados por grep, nao lidos).

### E9 tutorial eventos e runner

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/smoke/tutorial.smoke.json` | `:2`, `:6`, `:11`, `:15`, `:24`, `:28`, `:31`, `:35` | unico roteiro sem `?tutorial=visto` (1a partida com `user://` limpo); espera `tutorial` `aberto` em `:11` e `fechado` no resto | o novo runner precisa mapear o seu estado para o campo `tutorial` da ponte (M-TUT-06); o teste de que o card some na partida 2 e apos recarregar (M-TUT-05) vale para o fim da aula |
| `test/smoke/tutorial-reabertura.smoke.json` | `:6`, `:13`, `:20`, `:25`, `:44` | `tutorial` `fechado` mesmo com a reabertura aberta (`:13`, depois do clique em `[180,420]`) | premissa a manter: a ponte nao conta a reabertura como `aberto`; o runner e a feature de apresentacao devem preservar essa leitura ou reescrever o roteiro |
| todo smoke exceto `tutorial.smoke.json` | linha `path` (`:2`) | `?tutorial=visto` pula o tutorial | o seam (M-TUT-06) precisa continuar valendo para a aula e para as dicas novas |

Fica para ler: `test_stage_tutorial_toque.gd` (achado por grep, nao lido).

### E9 tutorial apresentacao

| Arquivo | Linhas | O que trava | Muda quando |
|---|---|---|---|
| `test/test_tutorial_card.gd` | `:89-111`, `:132-154`, `:165-270` (C195 a C198, C419 a C480, C521 a C528, C835) | o cartao: fundo 328x444 (328x512 com 3 linhas de controle; a constante `FUNDO` de `TutorialCard.gd:30` tem 344 de altura e e a base: `rect_fundo()`, em `TutorialCard.gd:240-246`, soma a ela a faixa das linhas de controle; dono da troca: `E9 tutorial apresentacao`), texto dentro de 296 px, linhas de controle por modo de toque (`Toque: Flick`...), variante teclado `Setas e espaco` | o cartao com mini-sprites e removido (M-TUT-01); a feature decide o que da reabertura continua |
| idem | `:273-288`, `:294-318`, `:321-361`, `:364-373` (C199, C1189 a C1193) | amostras do gecko (`assets/gecko-amarelo.png`, regiao 0,0,64,64), das plataformas e a legenda das 4 cores por `plataforma-<cor>.png` em `TextureRect` 96x40 | saem com o cartao; o `gecko-amarelo.png` e os 4 `plataforma-*.png` so podem ser apagados depois (M-PER-06, M-PLA-01) |
| idem | `:114-130`, `:534-552` (C196, C835, C1183) | `rect_pular` = (216,88,112,48) e o clique `[272,112]` dos smokes (`:543-544`) | o `Pular` vira `botao_hud` 88x48 em (264,8); o clique `[272,112]` cai fora |
| idem | `:376-468`, `:470-486`, `:580-640` (C200 a C202, C1185 a C1188) | soltar dentro aciona, reabertura consome o toque, `ui_accept`/`pause` fecham, fade e camadas 1 e 12, foco por `>` | so o que a reabertura mantiver (M-TUT-01); nao muda por arte, e logica do cartao |
| `test/smoke/tutorial.smoke.json` | `:13` | `[272,112]` Pular do cartao | quebra (ver abaixo) |
| `test/smoke/tutorial-reabertura.smoke.json` | `:11`, `:15`, `:33`, `:36` | `[180,420]` "Ver tutorial" e `[272,112]` Voltar da reabertura | `[180,420]` cai na borda de baixo do botao (368..420); `[272,112]` quebra |
| `test/smoke/dica-toque.smoke.json`, `dica-toque-a.smoke.json` | `dica-toque:7` e `:10`; `dica-toque-a:7`, `:10`, `:12` | `?dica=1` mostra a dica de zonas do `TouchHint` (prints `dica-toque-partida`, `dica-toque-a-partida`); `[360,616]` a 2x e o Play; `dica-toque-a` arrasta `[300,1000]` a `[460,1000]` e espera `player.x` gt 200 | a dica de zonas sai com o cartao (M-TUT-02): os prints deixam de provar algo e o roteiro e reescrito ou removido; o arrasto e o Play valem |

Fica para ler: `test_touch_hint.gd` (77 ocorrencias dos simbolos buscados; achado por grep, nao lido).

### Lidos e sem dependencia de arte

Lidos por inteiro e sem dependencia de arte, texto ou fonte; so o toque no Play (`[360,616]` a 2x = `[180,308]`, dentro do
retangulo 260..332 do menu) ou posicao do corpo e logica:

| Arquivo | Dependencia |
|---|---|
| `test/smoke/camera-cruza-limite.smoke.json` | Play `:8`, toque reto em `[540,1000]` e `player.y` do corpo (`:17-18`); a nota `:5` registra que depende da seed 472 manter `alvo.alinhado` |
| `test/smoke/toque.smoke.json` | Play `:9`, zona `[540,1000]`, `player.y` lt 340 |
| `test/smoke/toque-modo-a.smoke.json`, `toque-modo-b.smoke.json` | Play `:8`, gestos por zona e limites de `player.x`/`player.y` |
| `test/test_player_frames_cor.gd` `:79-88` | colisao do corpo (ver personagem) |
| `test/test_fundo_bioma.gd` | bioma por estagio (0 a 3, `:87-103`), crossfade de 1,2 s (`:109-123`), offset compartilhado com fator 0,30 e o 2o tile de cada camada (`:135`, `:144-145`), Zen sorteia sem crossfade (`:208-255`); so indice de bioma e opacidade, nenhuma textura. Continua valendo com as camadas novas se a contagem de biomas (`FundoBiomas.QUANTIDADE`, 4) e a ordem `e0` a `e3` se mantem |

A posicao do corpo depende da colisao da plataforma e do jogador (codigo, `Platform.tscn:44-47`, `Player.tscn:8`), que a arte nao muda (M-PLA-03, M-PER-05); se uma feature mexer nela, esses limites (`player.y` 338-360 e 290-304 em `camera-cruza-limite`, 375-377 e 304 em `toque`) precisam ser remedidos.

### Achados por grep, ainda nao lidos

Citam `res://assets/`, `m5x7`, `fonts/` ou um dos simbolos de arte; sem leitura, nao entram nas listas acima.

| Arquivo | Ocorrencias | Feature provavel |
|---|---|---|
| `test/test_ui_glifos.gd` | 12 | E9 kit de UI e fonte (linhas ja citadas na tabela do kit) |
| `test/test_fundo_parallax.gd`, `test_fundo_particulas.gd` | 2 e 4 | E9 cenario (particula 8x8 parada contra folha de 16 px, M-CEN-05) |
| `test/test_nevoa.gd`, `test_nevoa_regra.gd` | 10 e 25 | E9 cenario (`NevoaRegime`: `CAMADAS`, `ALTURA_MAXIMA`) |
| `test/test_power_up_hud.gd`, `test_power_up_hud_relogio.gd` | 8 e 11 | E9 itens e efeitos / E9 telas jogo e menu |
| `test/test_menu_layout.gd`, `test_menu_slots_reservados.gd`, `test_smoke_cliques_menu.gd`, `test_stage_hud.gd` | 22, 9, 1 e 3 | E9 telas jogo e menu (`test_smoke_cliques_menu.gd` e o guarda de coordenada do menu que os smokes citam) |
| `test/test_pause_overlay.gd`, `test_pause_botao.gd`, `test_stage_faixa_placar.gd`, `test_modos_screen.gd`, `test_modo_botao.gd` | 1, 2 (pele do kit), 2 (pele do kit), 2 e 5 | E9 telas jogo e menu |
| `test/test_options_screen.gd`, `test_ranking_tela.gd`, `test_ranking_botao.gd`, `test_stage_opcoes_menu.gd` | 1, 1, 5 e 1 | E9 telas opcoes, ranking e derrota |
| pele do kit (`TEX_BOTAO`, `TEX_PAINEL`, `TEX_PAUSA`, `estilo_*`, `FOCO_FOLGA`) | `test_menu_slots_reservados` 5, `test_modo_botao` 3, `test_modos_screen` 7, `test_options_screen` 1, `test_pause_botao` 2, `test_pause_overlay` 1, `test_stage_faixa_placar` 2, `test_ui_tamanhos` 5 (busca por esses simbolos em `test/`) | E9 kit de UI e fonte: a renomeacao `pressed`/`disabled`/`focus` e as margens novas podem quebrar qualquer um deles |
| `test/test_touch_hint.gd`, `test_stage_tutorial_toque.gd`, `test_touch_mode.gd` | 77, 2 e 2 | E9 tutorial apresentacao / eventos e runner |
| `test/test_music_faixas.gd`, `test_sfx_jump_lose.gd`, `test_music_stage.gd` | 1, 2 e 1 | fora do E9: pelo nome sao de audio (nao lidos) |
| `test/smoke/` (listagem da pasta): `camaleao`, `desacelera`, `derrota-ranking`, `estagio` e as 11 variantes `estagio-*`, `fundo-e3`, `gecko`, `janela-larga-1280x720`, `musica`, `power-up`, `retrato-*` (6 roteiros), `segunda-chance` | nao lidos | a busca por `click`, `tap`, `drag`, `touches` e `hold` em `test/smoke` so acha os 23 roteiros lidos acima: estes nao tem clique, so teclas e `expect` da ponte; o que mostram da arte e por print |

## Cliques dos smokes contra as telas

Conta feita contra `esteira-sprites/jogos/gecko-jump/telas/{pausa,opcoes,modos,privacidade}.yaml` (`ancora: meio` = 320 +
`y`, altura 640); menu, ranking e HUD vem das linhas M-TEL-01, M-TEL-02 e M-TEL-11. Retangulo = x e y, com a borda de baixo
nao inclusa.

| Clique | Onde (arquivo:linha) | HEAD | Tela da esteira | Resultado |
|---|---|---|---|---|
| `[72,46]` | `ranking.smoke.json:28`, `derrota-ver-ranking.smoke.json:27` | Voltar 24..120 x 20..72 | `fechar` 304..352 x 8..56 | quebra: espera `state` `menu` |
| `[272,112]` | `tutorial.smoke.json:13`, `tutorial-reabertura.smoke.json:15,36` | Pular do cartao 216..328 x 88..136 | `botao_hud` do JSON 264..352 x 8..56 | quebra |
| `[180,326]` | `pausa-sair-reiniciar.smoke.json:21`, `pausa-diario.smoke.json:30` | Reiniciar (4 botoes); no Diario, vao entre botoes | Opcoes 294..346 | no 4 botoes abre as Opcoes em vez de reiniciar; no Diario deixa de ser vao se o layout do yaml valer |
| `[180,406]` | `opcoes.smoke.json:28`, `tutorial-reabertura.smoke.json:30` | Opcoes da pausa | Reiniciar 374..426 | reinicia em vez de abrir as Opcoes |
| `[180,486]` | `pausa-sair-reiniciar.smoke.json:28`, `modo-zen.smoke.json:38` | Sair | Sair 442..494 | continua dentro, a 8 px da borda de baixo |
| `[180,446]` | `pausa-diario.smoke.json:34` | Sair do bloco de 3 botoes | Sair 442..494 (bloco de 4) | cai dentro, mas por acaso: o Diario nao tem layout |
| `[180,246]` | `pausa-retomada.smoke.json:28`, `pausa-foco.smoke.json:20,31`, `opcoes.smoke.json:34`, `tutorial-reabertura.smoke.json:42` | Continuar | Continuar 206..278 | continua dentro |
| `[28,28]` | `pausa-retomada.smoke.json:25` | botao de pausa 48x48 | `botao_hud` 8..56 x 8..56 | continua dentro |
| `[180,420]` | `tutorial-reabertura.smoke.json:11,33` | Ver tutorial | Ver tutorial 368..420 | cai na linha da borda de baixo: nao conta como dentro |
| `[180,484]` | `privacidade.smoke.json:10` | Privacidade | Privacidade 428..480 | quebra (4 px abaixo) |
| `[180,492]` | `privacidade.smoke.json:13` | Voltar da subtela Privacidade | `cta` Voltar 470..542 (`privacidade.yaml`) | continua dentro |
| `[180,548]` | `opcoes.smoke.json:14,31`, `opcoes-persistencia.smoke.json:14`, `privacidade.smoke.json:16`, `tutorial-reabertura.smoke.json:18,39` | Voltar das Opcoes | `cta` Voltar 496..568 | continua dentro |
| `[20,270]` | `opcoes.smoke.json:11`, `opcoes-persistencia.smoke.json:11` | slider de SFX | trilho de Efeitos 48..312 x 246..258, faixa de toque de 48 | x fica 28 px fora do trilho; depende de como o `OptionsScreen` trata o toque fora dele |
| `[312,230]` | `modos.smoke.json:13` e repetidos, `modo-*.smoke.json`, `fundo-nevoa.smoke.json:12-16` | seta direita | `seta_dir` 304..352 x 188..236 | continua dentro (6 px da borda de baixo) |
| `[180,508]` | `modos.smoke.json:16` e repetidos, `modo-*.smoke.json`, `fundo-nevoa.smoke.json:18` | OK | `cta` OK 80..280 x 496..568 | continua dentro |
| `[180,234]` | `modos.smoke.json:9` e repetidos, `modo-*.smoke.json`, `fundo-nevoa.smoke.json:10` | botao Modo | Modo 196..248 (menu) | continua dentro |
| `[180,382]` | `opcoes*.smoke.json`, `privacidade.smoke.json:7`, `tutorial-reabertura.smoke.json:8` | botao Opcoes do menu | Opcoes 344..396 (menu) | continua dentro |
| `[180,446]` | `ranking.smoke.json:8` | botao Ranking do menu | Ranking 408..460 (menu) | continua dentro |
| `[180,308]` e `[360,616]` a 2x | `modo-diario.smoke.json:35`, `camera-cruza-limite`, `toque*`, `dica-toque*` | Play | Play 260..332 (menu) | continua dentro |

Dois pontos tambem pesam nesta conta e nao sao clique: a pausa do Diario (3 botoes) nao esta desenhada, e as Opcoes do yaml
sempre mostram Sensibilidade (o jogo so a mostra no modo de toque A), o que desloca os botoes de baixo em relacao ao HEAD.

## Lacunas e premissas (testes, smokes e consolidado)

Cada linha com dono (nome de feature do E9) e a fonte conferida (`arquivo:linha`). As lacunas que as partes anteriores ja
registraram aparecem de novo aqui so para ficar com o teste ou o smoke que as trava; onde a fonte nao pode ser citada, a
linha diz "nao verificado".

| Lacuna | Fonte conferida | Teste ou smoke que trava | Dono |
|---|---|---|---|
| Peca `tecla` do kit inexistente e roteiro de teclado sem revisao nem export; dicas `muda_cor` e `pisca` inexistentes (so a mecanica e o evento) | `ui.yaml:26-44` (icones) e `:45-54` (pecas) sem `tecla`; `:83-84` (mecanicas `muda_cor`, `pisca`) e `:97-98` (eventos `muda_cor_a_vista`, `pisca_a_vista`); `ESTADO.md:612-613` (em aberto: dicas `muda_cor` e `pisca`, falta a peca `tecla`) e `ESTADO.md:607` (roteiro de teclado sem passada do revisor); `scenes/TutorialCard.gd:19,67` (variante e texto de teclado do HEAD, lidos em M-TUT-07) | `test_tutorial_card.gd:144-154` (C198, `Setas e espaco`); nenhum smoke cobre o teclado do cartao | E9 tutorial apresentacao |
| Mapa power-up -> export: `camaleao` -> `pocao` e `segunda_chance` -> `coracao` so por comentario de codigo; `desacelera` -> `relogio` por comentario e por `ui.yaml:39`; nenhum dos tres e "confirmado" alem disso | `scripts/PowerUpDesenho.gd:6` (os tres); `ui.yaml:39` (`relogio`: "power-up ativo no HUD", quadro 0 do idle) e `telas/hud_powerup.yaml:10` (icone `relogio` na pastilha do HUD) | `PowerUpDesenho.gd:15-19` (os tres `preload`); `test_power_up_icone.gd:9,44-46,51` (os tres tipos reais, rect e textura 32x32); `test_power_up_hud.gd` e `test_power_up_hud_relogio.gd` (nao lidos) | E9 itens e efeitos (o par) |
| O HUD de pocao e coracao nao esta em nenhuma tela da esteira, so o `relogio`; no HEAD o HUD e a plataforma usam a mesma lista de comandos de desenho, entao os tres ja aparecem | `telas/hud_powerup.yaml:9-12` (so `relogio`, pastilha e barra) e `ui.yaml:39`; `scripts/PowerUpDesenho.gd:4-5` | `power-up.smoke.json`, `camaleao.smoke.json`, `desacelera.smoke.json` (so ponte e print) | E9 telas jogo e menu (decidir ou pedir a tela na esteira) |
| `icone-ad` sem destino (slot Remover anuncios, ADR 0015 secao 3); hipotese: manter o PNG orfao ate o E8 | `scripts/MenuLayout.gd:17,23,96-98`; `menu.yaml` sem o botao; nenhum `preload` do PNG | `test_ui_kit.gd:26` (24x24), `:96-100` (paleta), `:111-115` (import) | E9 kit de UI e fonte |
| Fonte: consumidores alem de `UiHelpers.gd:9` e o tamanho 81 de `numero_placa` fora de `TAMANHOS_UI` | `scenes/ModoBotao.gd:16`, `scenes/OpcoesBotao.gd:18`, `scenes/RankingBotao.gd:17`, `scenes/TouchHint.gd:13`, `scenes/Stage.tscn:6`; `ui.yaml:22`; `scripts/UiHelpers.gd:72` | `test_sfx_licencas.gd:159-164,180-191`; `test_ui_tamanhos.gd:4,102`, `test_ui_glifos.gd:5,57,70,81`, `test_ui_helpers.gd:94`, `test_ranking_medicao_glifo.gd:5,32`, `test_ranking_tela_dados.gd:181,204` (os cinco ultimos com as linhas de M-FON-07, nao relidos) | E9 kit de UI e fonte |
| Em aberto herdado da esteira: faiscas do `recorde` fracas sobre a placa | `ESTADO.md:534` (rodada 7, em aberto: faiscas do `recorde` somem sobre a placa creme); `ui.yaml:38` (`recorde`) | `derrota-ver-ranking.smoke.json` so por print | E9 itens e efeitos |
| Em aberto herdado: X do som mudo em vermelho e contorno de texto do Godot contra a montagem da esteira | `ESTADO.md:534` (rodada 7, em aberto: X do `som` mudo vermelho); o item "contorno de texto do Godot contra a montagem" nao esta no "Em aberto" de `ESTADO.md:530-538` (nao verificado: veio do levantamento anterior); `scenes/Stage.tscn:86,101,123,138` (contorno de 4 e 2 px gravado) contra `ui.yaml:16-17` (contorno 2 e sombra 2) | nenhum | E9 kit de UI e fonte |
| Em aberto herdado: rachadura fina a 1x (ajuste de spec na esteira, nunca edicao do PNG) | `ESTADO.md:613` (rodada 8, em aberto: rachadura do `crack` fina a 1x) e `:284-285` (rodada 5: rachadura fina sobre a nuvem branca) | `test_platform_rachadura.gd:44-48` | E9 plataformas |
| Em aberto herdado: FPS de cenario mais base no aparelho | nao verificado: `ESTADO.md` nao tem item de FPS (busca por `fps` e `aparelho` sem resultado); a origem e so o roteiro do epic, fora do repo | `fundo-nevoa.smoke.json` so por print | E9 cenario |
| O runner que le `export/tutorial/*.json`, os eventos `andou`/`pulou` e a regra "mundo parado sem derrota" da aula nao existem no jogo | `ESTADO.md:614-615`; `ui.yaml:86-100` (eventos) | `tutorial.smoke.json:11` (`tutorial` `aberto`) | E9 tutorial eventos e runner |
| `modos` com texto direto sobre o veu e `menu`/`ranking` soltos na tela alta (924) | `ESTADO.md:533` (rodada 7, em aberto) | nenhum | E9 telas jogo e menu (menu, modos); E9 telas opcoes, ranking e derrota (ranking) |
| A ponte nao conta a reabertura do tutorial como `aberto`; o runner novo precisa manter essa leitura ou o roteiro muda | `tutorial-reabertura.smoke.json:13` | `tutorial.smoke.json:11`, `tutorial-reabertura.smoke.json:13` | E9 tutorial eventos e runner |
| Premissa da paleta: o export da esteira (placa, `botao_hud`, tinta por bioma) pode ter cores fora de `assets/src/palette.gpl` | `test_ui_kit.gd:96-100`; `test_nevoa_asset.gd:56-75` | os dois | E9 kit de UI e fonte (kit); E9 cenario (nevoa) |

## Conferencia final

Conferido em 2026-12-03, HEAD `7c31dbd` (branch `epic/gecko-e9-arte-manual`).

- **`arquivo:linha`:** 26 citacoes de consumidor e 4 trechos de contradicao foram relidos no HEAD (`ressources/gecko_amarelo.tres:3`,
  `scenes/Player.gd:169-175`, `scenes/Platform.tscn:3`, `scripts/PlatformVisuais.gd:8-11`, `scripts/FundoBiomas.gd:15-18`,
  `scripts/UiHelpers.gd:9,70,72`, `scripts/GameModes.gd:107`, `scenes/Stage.tscn:6-7`, `scenes/TutorialCard.gd:49,384`,
  `scenes/TouchHint.gd:15-16`, `scripts/MenuLayout.gd:17,96-98`, `scenes/PowerUpHud.gd:12`, `scenes/PauseBotao.gd:13`,
  `scripts/PowerUpDesenho.gd:6,16`, `scripts/NevoaRegime.gd:8`, `scenes/Nevoa.gd:14`, `scripts/ZenRule.gd:7-12`,
  `scripts/PlatformPedacos.gd:55`, `scripts/RankingTelaConstantes.gd:4`, `test/test_ui_tamanhos.gd:4`,
  `test/test_player_frames_cor.gd:95`). Todas conferem. Desde o commit `c9fd7b6` (base do levantamento) nao ha diff em `scenes/`, `scripts/`, `test/`,
  `ressources/`, `assets/` e `fonts/`, entao o codigo citado segue o mesmo no HEAD. As demais citacoes de linha nao foram
  relidas uma a uma.
- **Destinos em `export/`:** 38 caminhos de `export/` (pecas `ui`, icones, logo, modos, tutorial, cenarios, personagem e
  efeitos) existem na esteira. Nao conferidos: estados `apertado`/`desligado`/`foco`, icones restantes, camadas por bioma
  e `cena.json`.
- **Identificadores proibidos:** nenhuma referencia a pasta de artefatos do workspace, nem ID de feature, de tarefa ou
  de gate nas linhas do mapa. As ocorrencias do padrao de feature que sobram sao codigos hexadecimais de cor (ex.: `#ff443e`).
- **Coluna "Dono":** todo valor usa nomes do bloco E9 de `docs/planejamento-implementacao.md`. Celulas com mais de um
  nome (separadas por `;`) listam so nomes desse bloco. Cada uma das nove features com arte ou tela tem ao menos uma linha `M-` com o seu nome.
- **Divergencias:** nenhuma entre as referencias conferidas. O cabecalho do mapa cita o HEAD `c9fd7b6`, base do
  levantamento; desde entao so ha commits de docs.
