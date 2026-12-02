# Handoff de design: ranking online

> Estado atual: documento de planejamento, sem codigo. Nada deste handoff esta implementado: o HEAD nao tem tela de
> ranking, overlay de derrota nem dialogo de apelido. Onde o texto descreve o alvo, diz "alvo" ou "proposta"; onde
> descreve o repo, a citacao `arquivo:linha` foi lida no HEAD.

Design das telas do ranking online (tela propria, resumo na derrota, dialogo de apelido e bloco de privacidade nas
opcoes), em 360x640 retrato, reusando o kit `assets/ui/` e `scripts/UiHelpers.gd`. Arte provisoria: nenhuma peca nova.
Legibilidade no aparelho e julgada no QA final do epic, nao aqui.

## 0. Premissas

- **Base:** resolucao logica 360x640, so retrato (`docs/planejamento-design/direcao-de-arte.md:5`;
  `scripts/MenuLayout.gd:3`).
- **Safe area:** toda posicao sai da safe area `safe` recebida pelo layout (`scripts/MenuLayout.gd:4-6`). Nenhum
  elemento usa coordenada fixa de tela.
- **Alvo de toque:** minimo de 48x48 px logicos (`direcao-de-arte.md:387`).
- **Estados de botao:** normal, pressed, disabled e focus (`scripts/UiHelpers.gd:45`, `ESTADOS_BOTAO`;
  `direcao-de-arte.md:397`).
- **Fonte:** m5x7 (`scripts/UiHelpers.gd:9`). Tamanhos permitidos so 32 e 64 (`scripts/UiHelpers.gd:72`): texto em 32,
  titulo e botao grande em 64 (`scripts/UiHelpers.gd:74-76`). Qualquer outro tamanho esta fora deste handoff.
- **Texto:** literal em portugues sem acento, como os rotulos que ja existem (`"Ja jogado hoje"`,
  `direcao-de-arte.md:398`).
- **Cor:** cor nunca e a unica pista. Toda distincao por cor leva tambem rotulo, forma ou posicao
  (`direcao-de-arte.md:228-245`). Nenhuma cor nova: valor sem origem vira `token ausente: ...`.

## 1. Tokens reutilizados

| Uso | Valor | Origem |
| --- | --- | --- |
| Fonte | `res://fonts/m5x7.ttf` | `scripts/UiHelpers.gd:9` |
| Texto (cor) | `#ffffff` | `scripts/UiHelpers.gd:10` |
| Contorno de texto | `#000000` | `scripts/UiHelpers.gd:11` |
| Rotulo de botao | `#052018` | `scripts/UiHelpers.gd:13` |
| Rotulo de botao sem contorno | contorno 0 | `scripts/UiHelpers.gd:16` |
| Overlay (fundo translucido) | `#000000` a 60% | `scripts/UiHelpers.gd:19` |
| Fundo de tela (pausa e opcoes; a tela de ranking herda como alvo) | `#052018` a 70% | `scripts/UiHelpers.gd:22` |
| Folga entre blocos do menu | 12 px | `scripts/MenuLayout.gd:29` (`FOLGA`) |
| Margem inferior do bloco de base | 8 px | `scripts/MenuLayout.gd:32` (margem de 8 px do bloco de baixo) |
| Moldura de foco do botao | `#f6db61` (amarelo base), 2 px externos | `direcao-de-arte.md:397`; `direcao-de-arte.md:92` |
| Botao padrao | 296x52 | `scripts/UiHelpers.gd:26`; `scripts/MenuLayout.gd:16` (`RANKING_TAMANHO`) |
| Botao CTA | 296x72 | `scripts/UiHelpers.gd:27` |
| Folga do foco (botao 300x56) | 2 px | `scripts/UiHelpers.gd:35` (`FOCO_FOLGA`) |
| Icone 24x24 (mini-icone do trofeu) | 24x24 | `scripts/UiHelpers.gd:33`; `direcao-de-arte.md:399` |
| Botao de pausa | 48x48 | `scripts/UiHelpers.gd:31` |
| Painel: margem horizontal do conteudo | 24 px | `scripts/UiHelpers.gd:39` (`PAINEL_MARGENS_H`) |
| Painel: margem do topo e da base | 16 px e 18 px | `scripts/UiHelpers.gd:40-41` |
| Painel: borda desenhada | 1 px | `scripts/UiHelpers.gd:42` |
| Painel 9-slice (margens de textura 27/16/16/18) | painel `painel_escuro` com filete | `scripts/UiHelpers.gd:125-126`; `direcao-de-arte.md:400` |
| Retangulo que envolve um bloco de painel | conteudo + margens | `scripts/UiHelpers.gd:130-132` (`rect_painel`) |
| Fonte de texto | 32 | `scripts/UiHelpers.gd:76` (`TAMANHO_TEXTO`) |
| Fonte de titulo e de botao grande | 64 | `scripts/UiHelpers.gd:74-75` |
| Cores das variantes (ancoras de plataforma e gecko) | `#f6db61`, `#79cf5a`, `#5987e9`, `#ec4848` | `direcao-de-arte.md:48-51` |
| Resolucao logica | 360x640 | `scripts/MenuLayout.gd:3`; `direcao-de-arte.md:5` |
| Slot reservado do ranking no menu | 296x52, `y` relativo ao Play = 148 | `scripts/MenuLayout.gd:16`, `:22`, `:91-93` |

### Tokens ausentes

- `token ausente: altura da linha de ranking, valor a fixar na secao 4 (base da conta: fonte 32 de scripts/UiHelpers.gd:76)`.
- `token ausente: largura da coluna de posicao, valor a fixar na secao 4 (o texto "#137" precisa caber na linha com fonte 32)`.
- `token ausente: cor de destaque do jogador (nenhuma cor nova; o destaque usa marcador e rotulo, direcao-de-arte.md:228-245)`.
- `token ausente: largura de glifo m5x7 em 32 px (estimativa de 10 a 12 px por caractere, direcao-de-arte.md:372, nao medida) e em 64 px (20 a 24 px, mesma linha); quem mede e a feature de implementacao, com FontFile.get_string_size (direcao-de-arte.md:381)`.

## 2. Ancoragem

Simbolos, com `safe` = area segura do layout (`scripts/MenuLayout.gd:38-39` e `:46-48`):

| Simbolo | Definicao |
| --- | --- |
| `s_top` | `safe.position.y` |
| `s_left` | `safe.position.x` |
| `s_right` | `360 - safe.end.x` |
| `U` | altura util = `safe.end.y - s_top` |
| `W_util` | largura util = `360 - s_left - s_right` |

Classes de ancoragem. Todo elemento novo declara uma delas e aplica a formula:

| Classe | Referencia | Formula de `y0` |
| --- | --- | --- |
| topo | `s_top` como base da ancora do logo (`scripts/MenuLayout.gd:58-60`) | `y0 = s_top + o`, `o` = offset a partir do topo |
| centro | meio da altura util, como o `play_top` (`scripts/MenuLayout.gd:40`) | `y0 = s_top + floor((U - h) / 2)` |
| base | fim da safe area, como `PLAY_ESPACO_ABAIXO` (`scripts/MenuLayout.gd:41`) | `y0 = safe.end.y - m - h`, `m` = 8 px (`scripts/MenuLayout.gd:32`) |

Horizontal, centralizado: `x0 = s_left + floor((W_util - w) / 2)` (`scripts/MenuLayout.gd:44-49`, `origem_x`).

## 3. Decisoes do dono

Fechadas em 2026-12-01. Sao requisito, nao sugestao.

- **Decisao 1 (onde o ranking aparece):** menu e derrota. Um botao no slot reservado do menu (`scripts/MenuLayout.gd:91-93`) abre a
   tela propria. A derrota mostra um resumo (posicao no modo e estado do envio) com atalho para a tela.
- **Decisao 2 (escopos):** Geral, Semana e Hoje nos modos Classico, Puro e Tempo. No Diario so existe Hoje, e o seletor de escopo
   some ou desabilita. No Zen nao ha ranking: a tela mostra estado proprio.
- **Decisao 3 (apelido):** pedido ao entrar no ranking sem apelido definido, nunca na primeira partida. Ate definir, o servidor
   grava `Jogador`. A tela de ranking oferece definir apelido; o apelido e editavel nas opcoes. Tem de 3 a 24
   caracteres; o servidor recusa palavrao.
- **Decisao 4 (politica de envio):** recorde do periodo. Envia quando a partida bate o melhor local de hoje, da semana ou geral do
   modo. No Diario envia a primeira partida do dia (o servidor aceita um envio por dia) e depois mostra
   "ja enviado hoje".
- **Decisao 5 (top 20):** lista rolavel. A posicao do jogador fora do top aparece numa linha fixa no rodape, por exemplo
   `#137 Voce 1.240`. Dentro do top, a linha do jogador e destacada por texto e forma, nao so por cor.
- **Decisao 6 (apagar dados):** apaga so os dados do ranking. O recorde local (`best_score_*.cfg`) fica. Pede confirmacao em 2
   passos. Sem rede, avisa e nao apaga nada local.
- **Decisao 7 (derrota):** overlay de derrota novo, entre a animacao de queda e a recarga da cena. Hoje o HEAD nao tem esse overlay:
   o fluxo de derrota muda na feature de derrota. A rede nunca bloqueia "Jogar de novo".

Nota de conflito: com tres escopos, "so recorde geral" deixaria Semana e Hoje vazias para quem tem recorde antigo. A
Decisao 4 resolve isso e fica como pre-condicao da feature de integracao.

## 4. Tela de ranking

Tela cheia em 360x640, aberta pelo botao do menu (secao 9). Alvo: o HEAD nao tem esta tela. Cobre o titulo, o Voltar, o
seletor de modo, o seletor de escopo, a lista do top 20, a linha do jogador no rodape e a entrada para o apelido. Os
estados (carregando, offline, vazio, Zen, Diario ja enviado) ficam na secao 5; o dialogo do apelido, na secao 6.

### 4.1 Regras da tela

- **Fundo e painel:** fundo `COR_FUNDO_TELA` (`scripts/UiHelpers.gd:22`) e painel 9-slice do kit
  (`scripts/UiHelpers.gd:125-126`) que ocupa a safe area inteira: `rect_painel` (`scripts/UiHelpers.gd:130-132`) sobre o
  conteudo `Rect2(x_c, s_top + 16, 312, U - 34)`, com `x_c = origem_x(312)` (`scripts/MenuLayout.gd:45-49`), 16 px de topo e
  18 px de base (`scripts/UiHelpers.gd:40-41`). A largura de conteudo 312 e a das telas Modos e Opcoes
  (`scenes/ModosScreen.gd:22-23`).
- **Modos do seletor:** a lista do registro sem o modo de teste, na ordem Classico, Puro, Tempo, Zen, Diario
  (`scripts/GameModes.gd:98`, `GameModes.lista(false)`). O rotulo e o `nome` curto de cada modo (`scripts/GameModes.gd:29`,
  `:42`, `:55`, `:68`, `:82`), nunca o rotulo longo "Contra o tempo".
- **Seletor de modo:** setas de 48x48 com a base circular da pausa (`scripts/UiHelpers.gd:31`) e os rotulos `<` e `>`
  (`scenes/ModosScreen.gd:137-138`), em volta de uma pilula de 192x52 com o nome. Toque na seta, na pilula (avanca) ou
  `ui_left`/`ui_right` com a pilula focada ciclam pelo registro (`scripts/GameModes.gd:145`, `:152`;
  `scenes/ModosScreen.gd:323-330`). O ciclo e circular. As setas nao tem estado de foco: so a pilula entra na ordem de foco
  (`token ausente: estado focus do botao circular de 48x48, scripts/UiHelpers.gd:64-67 so tem normal e pressed`).
- **Seletor de escopo (Decisao 2):** tres botoes de 96x52, `Geral`, `Semana` e `Hoje` (`all`, `weekly`, `daily`). O escolhido
  usa a pele `pressed` do botao (`scripts/UiHelpers.gd:45`) e leva a marca de 16x8 abaixo dele (a "marca atual" do
  carrossel, `scenes/ModosScreen.gd:36`, `:38`, cor `scenes/ModosScreen.gd:17`): duas pistas de forma, nenhuma de cor
  (`direcao-de-arte.md:228-245`). Escopo inicial pelo menu: `Geral`. Trocar de modo mantem o ultimo escopo escolhido.
- **Escopo no Diario (Decisao 2):** o seletor **desabilita**, nao some, para a linha nao se mexer. `Hoje` fica escolhido (pele
  `pressed` e marca); `Geral` e `Semana` usam a pele `disabled` (`direcao-de-arte.md:397`). Os tres saem da ordem de foco e
  ignoram toque. Ao voltar para Classico, Puro ou Tempo, o seletor volta ao escopo que estava antes do Diario. No Zen os
  tres ficam `disabled`, sem marca; o resto da tela e a secao 5.
- **Linha da lista:** 312x34 (`scripts/MenuLayout.gd:14`), fonte 32 (`scripts/UiHelpers.gd:76`), texto
  `COR_TEXTO` com contorno (`scripts/UiHelpers.gd:10-11`). Linha nao e alvo de toque: o minimo de 48x48
  (`direcao-de-arte.md:387`) vale so para botoes. Colunas, em x relativo ao conteudo (0 a 312):

| Coluna | x | Largura | Alinhamento | Texto |
| --- | --- | --- | --- | --- |
| Marcador do jogador | 0 | 12 | esquerda | `+` so na linha do jogador; vazio nas demais |
| Posicao | 16 | 60 | esquerda | `#1` a `#20` na lista; `#137`, `#1000` no rodape |
| Apelido | 76 | 140 | esquerda | apelido; vazio no servidor = `Jogador` (Decisao 3); na linha do jogador, `Voce` |
| Pontos | 220 | 84 | direita | pontos com `.` de milhar, ex. `1.240` |
| Calha da barra de rolagem | 304 | 8 | n/a | barra de rolagem (secao 4.4) |

- **Apelido longo:** mais de 11 caracteres vira os 8 primeiros e `...` (11 no total). A conta e 140 px / 12 px por caractere
  = 11 (pior caso da estimativa de glifo, secao 1).
- **Destaque do jogador dentro do top (Decisao 5):** tres pistas que nao dependem de cor: o rotulo `Voce` no lugar do apelido,
  o marcador `+` na coluna 0 e a faixa de fundo 312x34 com `COR_FUNDO_OVERLAY` (`scripts/UiHelpers.gd:19`) atras da linha.
  Cor nunca e a unica pista (`direcao-de-arte.md:228-245`). O apelido proprio continua visivel no botao de apelido (4.3).
- **Rodape fixo (Decisao 5):** quando o jogador esta fora do top 20, uma linha extra de 312x34, mesmas colunas e mesmas tres
  pistas, ex. `+ #137 Voce 1.240`, fora da area rolavel (nao rola com a lista). Dentro do top a linha do jogador e a da
  propria lista e o retangulo do rodape fica livre (a lista ocupa o espaco dele). Sem posicao, o retangulo do rodape leva o
  aviso `Sem posicao ainda` e a lista mantem a altura com rodape (secao 5.7).
- **Botao de apelido (Decisao 3):** botao padrao 296x52 (`scripts/UiHelpers.gd:26`) na base. Sem apelido definido: rotulo
  `Definir apelido`. Com apelido: `Apelido: <nome>`, com nome acima de 10 caracteres cortado nos 7 primeiros e `...`
  (19 caracteres no total, 228 px no pior caso, cabe nos 232 px de miolo da pilula). Toque abre o dialogo da secao 6.
- **Voltar:** botao padrao reduzido a 96x52 (`token ausente: pilula do kit so existe em 296x52, scripts/UiHelpers.gd:26; a
  textura 9-slice com margens 32/32/26/26 aceita 96 de largura, scripts/UiHelpers.gd:114`). A acao `pause` tambem aciona o
  Voltar (como na tela Modos, `scenes/ModosScreen.gd:331`). Nunca fica `disabled`, em nenhum estado de rede.

### 4.2 Retangulos em 360x640

Conta com safe area cheia (`s_top = 0`, `s_left = s_right = 0`, `U = 640`; cada px de `s_top` ou `s_bottom` desloca os valores
abaixo, secao 2). Ancora de conteudo `y_c = s_top + 16 = 16`, altura de conteudo `H_c = U - 34 = 606`. `y` absoluto =
`y_c + offset` (classe topo, `y0 = s_top + o`) para a cabeca e `y_c + H_c - m - h` (classe base) para o rodape. Folga entre
blocos 12 px (`scripts/MenuLayout.gd:29`); tamanhos de botao e foco em `scripts/UiHelpers.gd:26`, `:31`, `:35`.

| Elemento | Retangulo (x, y, w, h) | Classe e conta | Origem |
| --- | --- | --- | --- |
| Painel | (0, 0, 360, 640) | `rect_painel` do conteudo (24, 16, 312, 606) | `scripts/UiHelpers.gd:130-132` |
| Voltar | (24, 20, 96, 52) | topo, offset 4 (centrado na linha de 60) | `scripts/UiHelpers.gd:26` |
| Titulo `Ranking` | (128, 16, 208, 60) | topo, offset 0; fonte 64, texto de 7 caracteres = 140 a 168 px | `scripts/UiHelpers.gd:74`; `scenes/ModosScreen.gd:24` |
| Seta de modo `<` | (24, 90, 48, 48) | topo, offset 74 | `scripts/UiHelpers.gd:31`; `scenes/ModosScreen.gd:203` |
| Pilula do modo | (84, 88, 192, 52) | topo, offset 72; 24 + 48 + 12 = 84; ate 288 - 12 = 276 | `scripts/UiHelpers.gd:26` |
| Seta de modo `>` | (288, 90, 48, 48) | topo, offset 74; 24 + 312 - 48 = 288 | `scenes/ModosScreen.gd:204` |
| Escopo `Geral` | (24, 152, 96, 52) | topo, offset 136 | `scripts/UiHelpers.gd:26` |
| Escopo `Semana` | (132, 152, 96, 52) | 24 + 96 + 12 = 132 | `scripts/MenuLayout.gd:29` |
| Escopo `Hoje` | (240, 152, 96, 52) | 132 + 96 + 12 = 240; termina em 336 | `scripts/MenuLayout.gd:29` |
| Marca do escopo | (btn.x + 40, 208, 16, 8) | btn.x + (96 - 16) / 2; y = 152 + 56 | `scenes/ModosScreen.gd:36`, `:38` |
| Lista (area rolavel) | (24, 228, 312, 284) com rodape; (24, 228, 312, 330) sem | topo, offset 212; ver 4.3 | `scripts/MenuLayout.gd:14` |
| Rodape do jogador | (24, 524, 312, 34) | base: 570 - 12 - 34 | `scripts/MenuLayout.gd:14` |
| Botao de apelido | (32, 570, 296, 52) | base: 16 + 606 - 52 = 570; x = `origem_x(296)` | `scripts/MenuLayout.gd:45-49` |

Sobreposicao: pelo y, Voltar 20-72 e titulo 16-76 ficam acima da linha do modo (88-140); escopo 152-216 (com a marca);
lista 228-512 (com rodape); rodape 524-558; apelido 570-622, tudo com 12 px entre blocos e dentro do conteudo (16 a 622).
No x, Voltar 24-120 e titulo 128-336 nao se tocam; seta 24-72, pilula 84-276, seta 288-336; escopo 24-120, 132-228,
240-336. A moldura de foco (2 px a mais por lado, `scripts/UiHelpers.gd:35`) cabe nas folgas de 12 px e no painel (o foco
do apelido vai de 568 a 624, dentro dos 640). Nenhum retangulo se sobrepoe.

### 4.3 Area rolavel em 360x640 e 360x800+

A cabeca ocupa 0 a 200 de offset e a base do apelido 52 mais 12 de folga; o rodape, quando existe, 34 mais 12. Formula, com
`H_c = U - 34`: lista comeca no offset 212 e termina em `H_c - 110` com rodape (`L_com = H_c - 322 = U - 356`) ou em
`H_c - 64` sem rodape (`L_sem = H_c - 276 = U - 310`). Altura util `U` = altura da safe area, como em `MenuLayout`
(secao 2). Linhas inteiras visiveis = `floor(L / 34)`.

| Tela | U | H_c | L com rodape | linhas inteiras | L sem rodape | linhas inteiras |
| --- | --- | --- | --- | --- | --- | --- |
| 360x640 | 640 | 606 | 284 | 8 (e 12 px da proxima) | 330 | 9 (e 24 px) |
| 360x800 | 800 | 766 | 444 | 13 (e 2 px) | 490 | 14 (e 14 px) |
| 360x924 | 924 | 890 | 568 | 16 (e 24 px) | 614 | 18 (e 2 px) |
| 360x1034 | 1034 | 1000 | 678 | 19 (e 32 px) | 724 | 20 (sem rolagem) |

- **Top 20:** 20 linhas = 680 px. Maior que `L` em todas as telas da tabela, menos 360x1034 sem rodape: ali a lista cabe e a
  rolagem fica inerte. Deslocamento maximo = `max(0, 680 - L)` (em 360x640 com rodape: 396 px). A ultima linha sempre chega
  ao fim da area, acima do rodape, porque o rodape fica fora do retangulo da lista: rolar nunca corta o rodape nem esconde o
  `#20`. Menos de 20 scores: `n * 34` px, sem rolagem se couber.
- **Piso:** com `U` menor que 640 (safe area com recorte), a lista perde 1 px por px de `s_top`/`s_bottom`. Quatro linhas
  (136 px) com rodape exigem `U >= 492`; abaixo disso o rodape deve ser dispensado ate 4 linhas. Celular em retrato pequeno
  de 360x640 com safe cheia nao chega nesse piso.

### 4.4 Rolagem, foco e teclado

- **Rolagem por toque:** arrasto vertical dentro do retangulo da lista move o conteudo junto com o dedo, sem inercia
  (`token ausente: limiar de arrasto vertical e inercia; o carrossel usa 32 px so no horizontal, scenes/ModosScreen.gd:48; quem
  mede e a feature de implementacao`). Toque curto numa linha nao faz nada.
- **Barra de rolagem:** barra de 4 px de largura, `COR_TEXTO`, no x 308 a 312 da calha, altura proporcional
  `max(34, L * L / total)`, posicao proporcional ao deslocamento; so aparece se ha o que rolar (`token ausente: o kit nao tem
  peca de rolagem vertical, assets/ui so tem o trilho horizontal 296x12, scripts/UiHelpers.gd:28`). Alem de mostrar a
  posicao, avisa que a lista rola quando a ultima linha visivel cabe quase inteira (360x800: sobram 2 px).
- **Ordem de foco (cima para baixo):** Voltar, pilula do modo, `Geral`, `Semana`, `Hoje` (os tres saem no Diario e no Zen),
  lista, botao de apelido. `ui_up`/`ui_down` movem entre elas; `ui_left`/`ui_right` ciclam o modo na pilula e andam entre os
  escopos no seletor; `ui_accept` escolhe o escopo, abre o apelido ou aciona o Voltar. Foco inicial: Voltar.
- **Foco visual:** botoes e pilula com a moldura amarela de 2 px (300x56 no 296x52) e o prefixo `"> "` no rotulo
  (`direcao-de-arte.md:397`). Prefixo no escopo: `> Semana` tem 8 caracteres, 80 a 96 px, contra 96 de botao
  (`token ausente: largura de glifo m5x7 em 32 px, secao 1; se medir mais de 80 px, usar largura 100 e folga 6`: 3 x 100 + 2 x 6
  = 312, a moldura de 104 deixa 2 px entre as molduras).
- **Foco da lista:** a lista recebe foco; `ui_up`/`ui_down` rolam 1 linha (34 px); no limite, o foco passa para o vizinho. O
  foco aparece como a barra de rolagem larga (8 px, x 304 a 312) no lugar da de 4 px
  (`token ausente: moldura de foco retangular para a lista; o kit so tem a pilula 300x56, scripts/UiHelpers.gd:35`).
- **Glifos:** `#`, `+` e `.` sao usados nos numeros e no marcador. A cobertura confirmada da fonte lista `+` e `.` mas nao
  `#` (`direcao-de-arte.md:380`); `token ausente: glifo "#" na m5x7, conferir na implementacao com FontFile.get_string_size
  (direcao-de-arte.md:381); se faltar, usar "No" no lugar do "#" nos tres textos de posicao`.

### 4.5 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao; lista em 360x640 com rodape, jogador na posicao `#137`.

```
+------------------------------------------+ y=0
| [ Voltar ]     R a n k i n g             |  16..76   (titulo 64)
|                                          |
| (<)  [    > Classico     ]  (>)          |  88..140  modo (foco)
|                                          |
| [ Geral ] [ Semana ] [ Hoje ]            |  152..204 escopo
|              ==                          |  208..216 marca do escolhido
|                                          |
| #1    Fulano            2.480            |  228..512 lista rolavel
| #2    Jogador           2.310            |  (8 linhas + 12 px)
| #3    Ana               2.100            |
| ...                                    | |  barra de rolagem
| #9    Beto              1.610            |
| #10   Duda              1.480            |
|                                          |
| + #137 Voce             1.240            |  524..558 rodape fixo
|                                          |
| [ Definir apelido ]                      |  570..622
+------------------------------------------+ y=640
```

Dentro do top, a linha do jogador na lista fica assim, com faixa de fundo atras:

```
| +  #7   Voce                980          |
```

## 5. Estados da tela de ranking

Alvo: o HEAD nao tem a tela, logo nao tem estes estados. Todos reusam a geometria e os nomes da secao 4.2 (Voltar,
Titulo, Seta de modo, Pilula do modo, Escopo `Geral`/`Semana`/`Hoje`, Lista, Rodape do jogador, Botao de apelido): o
que muda entre estados e so o conteudo da **Lista** (24, 228, 312, 284 com rodape; 330 sem) e a linha do **Rodape do
jogador** (24, 524, 312, 34).

### 5.1 Regras comuns

- **Voltar nunca bloqueia:** o Voltar (e a acao `pause`, secao 4.1) fica habilitado em todos os estados, com ou sem
  rede, durante pedido em andamento ou depois de falha. Toque nele cancela o pedido em voo (se houver) e volta a tela de
  origem (mapeamento na secao 9). Nenhum estado exige resposta do servidor para sair.
- **Seletores de modo e de escopo ficam ativos** em todos os estados, salvo o escopo no Diario e no Zen (secao 4.1). Trocar
  modo ou escopo descarta o estado atual e cai em `Carregando` (5.2), exceto ao trocar para o Zen (5.6), que nao faz
  pedido. Pedido novo cancela o anterior: vale a ultima escolha, e resposta atrasada de uma escolha antiga e ignorada.
- **Botao de apelido** (secao 4.1) fica visivel e habilitado em todos os estados; a ausencia de rede so se manifesta no
  dialogo (secao 6).
- **Mensagens de estado:** texto `COR_TEXTO` com contorno (`scripts/UiHelpers.gd:10-11`), fonte 32
  (`scripts/UiHelpers.gd:76`), centrado em 312 px, linhas de 34 px (`scripts/MenuLayout.gd:14`). Limite de 26 caracteres
  por linha (312 px / 12 px no pior caso da estimativa de glifo, secao 1); toda linha literal abaixo cabe nisso.
  Sem cor nova nem peca de arte nova: a distincao entre estados e o texto e a posicao, nunca a cor
  (`direcao-de-arte.md:228-245`).
- **Rodape do jogador:** nos estados 5.2 a 5.6 nao ha linha de jogador (a lista ocupa `330`, ver 4.3). Em 5.7 o
  retangulo do rodape leva o aviso de "sem posicao". O pedido da lista traz tambem a posicao do jogador, entao nenhum
  estado mostra a lista de um modo com a posicao de outro.
- **Posicao dos blocos de mensagem** (classe topo a partir do topo da Lista, y absoluto em 360x640; fixos tambem em
  360x800+, porque a Lista so cresce para baixo): linha 1 em `+12` (y 240), linha 2 em `+46` (y 274), botao em `+104`
  (y 332, `x = origem_x(296) = 32`, 296x52, termina em 384). Tudo termina em `+156` e a Lista tem `L_sem = U - 310`
  (secao 4.3), entao cabe com folga em `U >= 466`; em 360x640 sobram 174 px.
- **Foco apos mudar de estado:** foco inicial da tela continua no Voltar (secao 4.4). Se o botao focado some (por
  exemplo `Tentar de novo` apertado), o foco vai para a pilula do modo.

### 5.2 Carregando

Quando: ao entrar na tela, ao trocar de modo/escopo e ao apertar `Tentar de novo`, ate o servidor responder.

```
|  [ Voltar ]      R a n k i n g           |
|  (<)  [    > Classico     ]  (>)         |
|  [ Geral ] [ Semana ] [ Hoje ]           |
|                                          |
|              Carregando...               |  +12
|                                          |
|  [ Definir apelido ]                     |
```

- **Texto literal:** `Carregando...`. Os pontos ciclam `Carregando`, `Carregando.`, `Carregando..`, `Carregando...` para mostrar
  que a tela esta viva, sem peca nova (`token ausente: intervalo do ciclo dos pontos, scripts/UiHelpers.gd nao define
  animacao de texto; fixar na feature de implementacao`).
- **Acao disponivel:** nenhuma de lista (nao ha linhas nem rolagem). Voltar, seletores e apelido seguem ativos (5.1).
- **Fim da espera:** resposta com dados vai para 5.5 (vazio) ou para a lista normal; falha de rede para 5.3; falha do
  servidor para 5.4. Nenhum estado fica carregando para sempre: `token ausente: prazo maximo do pedido; proposta de 10 s
  como ponto de partida, a medir e fechar na feature de implementacao`. Passado o prazo, vale 5.3.
- **Navegacao durante o carregamento:** Voltar cancela o pedido e sai; trocar seletor reinicia o pedido (5.1). Nao ha
  segundo toque a ignorar: nenhum botao da area de estado existe aqui.

### 5.3 Offline

Quando: o aparelho nao alcanca o servidor (sem rede ou prazo do pedido estourado).

```
|              Sem conexao                 |  +12
|          Confira sua internet.           |  +46
|                                          |
|          [ Tentar de novo ]              |  +104
```

- **Texto literal:** `Sem conexao` (linha 1), `Confira sua internet.` (linha 2). Botao padrao 296x52
  (`scripts/UiHelpers.gd:26`) com rotulo `Tentar de novo`.
- **Acao:** `Tentar de novo` volta a 5.2 para o mesmo modo e escopo. Entra na ordem de foco depois do escopo e antes do
  botao de apelido (a lista nao e focavel neste estado); `ui_accept` aciona.
- **Seletores:** ativos; trocar modo ou escopo tambem tenta de novo, com o modo ou escopo novo.
- **Voltar:** habilitado (5.1). O estado nao grava nada no aparelho nem apaga cache.

### 5.4 Erro de servidor

Quando: a rede chegou ao servidor, mas a resposta veio como falha ou em formato que a tela nao entende. Diferenca para o
offline: aqui "a internet esta boa"; o texto nao manda o jogador mexer na conexao.

```
|           Servidor com problema          |  +12
|           Tente em instantes.            |  +46
|                                          |
|          [ Tentar de novo ]              |  +104
```

- **Texto literal:** `Servidor com problema` (linha 1), `Tente em instantes.` (linha 2). Mesmo botao e mesmas regras
  de foco, seletores e Voltar de 5.3.
- **Acao:** `Tentar de novo` volta a 5.2. Nao ha contagem regressiva nem repeticao automatica (sem timer escondido).
- Codigo de erro nao aparece na tela: so a mensagem acima (`token ausente: onde registrar o motivo tecnico para o dono;
  fixar na feature de implementacao, via logger do projeto`).

### 5.5 Vazio (sem scores no escopo)

Quando: o pedido deu certo e a lista veio sem nenhuma linha para o modo e escopo escolhidos (comum em `Hoje` e `Semana` no
inicio do periodo).

```
|            Ninguem pontuou ainda         |  +12
|              Seja o primeiro!            |  +46
```

- **Texto literal:** `Ninguem pontuou ainda` (linha 1), `Seja o primeiro!` (linha 2). Igual para `Geral`, `Semana` e `Hoje`.
- **Acao:** nenhum botao de estado. Seletores e Voltar ativos; o jogador volta ao menu para jogar (a tela nao inicia partida).
- Sem lista, sem barra de rolagem e sem rodape: nao ha posicao a mostrar (o aviso de 5.7 nao aparece aqui, porque a
  mensagem de vazio ja diz que ninguem pontuou).

### 5.6 Zen sem ranking

Quando: o modo do seletor e Zen. O Zen nao tem derrota nem recorde (`scripts/GameModes.gd:63-70`) e nao tem placar no
servidor, entao a tela nao faz pedido. O botao do menu fica visivel no Zen e a tela abre neste estado (Decisao 2).

```
|  (<)  [      > Zen        ]  (>)         |  modo ativo
|  [ Geral ] [ Semana ] [ Hoje ]           |  tres disabled, sem marca
|                                          |
|           Zen nao tem ranking            |  +12
|         Sem recorde, sem pressa.         |  +46
```

- **Texto literal:** `Zen nao tem ranking` (linha 1), `Sem recorde, sem pressa.` (linha 2).
- **Escopo:** `Geral`, `Semana` e `Hoje` com a pele `disabled`, sem marca, fora da ordem de foco (secao 4.1).
- **Acao:** trocar de modo na pilula ou nas setas sai do estado e cai em 5.2 para o modo novo. Voltar ativo.
- **Entrada pelo menu com o seletor em Zen:** abre direto neste estado, sem tela de carregamento e sem pedido.

### 5.7 Jogador sem posicao (nunca enviou)

Quando: a lista tem linhas (nao e 5.5), mas o servidor nao tem pontuacao do jogador neste modo e escopo. Como a politica
de envio e por recorde do periodo (Decisao 4), isso vale tambem para quem jogou, mas nao bateu o melhor do periodo, e para
`Hoje` antes da 1a partida do dia.

```
| #19   Duda              1.480            |
| #20   Caio              1.410            |
|                                          |
|   Sem posicao ainda                      |  524..558 aviso (sem faixa, sem "+")
|                                          |
| [ Definir apelido ]                      |
```

- **Texto literal:** `Sem posicao ainda`, alinhado a esquerda na coluna de posicao (x 16 do conteudo), sem o marcador `+`, sem
  `Voce` e sem a faixa de fundo: aquelas tres pistas pertencem so a linha real do jogador (secao 4.1), entao o aviso nao se
  confunde com uma posicao.
- **Geometria:** o aviso usa o retangulo do Rodape do jogador (24, 524, 312, 34); a lista mantem a altura `L_com` da
  secao 4.3 (8 linhas em 360x640). A regra de 4.1 de que a lista ocupa o espaco do rodape vale quando o jogador esta dentro
  do top; neste estado o retangulo fica reservado ao aviso.
- **Acao:** nenhuma. Seletores, rolagem, apelido e Voltar normais.

### 5.8 Diario: ja enviado hoje

Quando: modo Diario, escopo `Hoje` (unico do modo, secao 4.1) e a tentativa do dia ja foi enviada. O Diario aceita um
envio por dia e dia UTC (`scripts/GameModes.gd:76-84`; o aparelho ja guarda se a tentativa do dia foi gasta e o
resultado dele, `scripts/DesafioDiarioStore.gd:40` e `:58`). A tela mostra o aviso sobre a lista do dia, com a posicao e
o resultado do jogador pelas regras de 4.1.

```
|  [ Geral ] [ Semana ] [ Hoje ]           |  Geral e Semana disabled
|                                          |
|            Ja enviado hoje               |  228..262
|         Proximo envio: amanha            |  262..296
|                                          |
| #1    Fulano            2.480            |  308.. lista
| ...                                      |
| + #12 Voce              1.240            |  resultado e posicao do dia
```

- **Texto literal:** `Ja enviado hoje` (linha 1), `Proximo envio: amanha` (linha 2), centrados.
- **Resultado e posicao do dia:** vem da linha do jogador (destacada no top ou no rodape fixo, secao 4.1), por exemplo
  `+ #12 Voce 1.240`; a faixa de aviso nao repete o numero.
- **Geometria:** faixa de aviso (24, 228, 312, 68), 12 px de folga, Lista em (24, 308, 312, L - 80). Linhas inteiras
  visiveis = `floor((L - 80) / 34)`: 360x640 com rodape 6 (204 px exatos) e sem rodape 7 (250 px); 360x800 com rodape 10
  e sem rodape 12. O rodape (24, 524, 312, 34) nao muda.
- **Acao:** nenhuma. A faixa nao e botao. Seletores: modo ativo; escopo desabilitado com `Hoje` escolhido (4.1).
- **Quando aparece:** so com a lista carregada (5.2 passou). Em 5.3, 5.4 ou 5.2 a faixa fica oculta e manda o estado
  de rede (a faixa depende de dado local, mas a tela nao divide o espaco com a mensagem de rede).
- **Posicao nao achada:** se o servidor nao devolve o jogador, a faixa fica no lugar e o rodape mostra 5.7.
- Risco: o dia e UTC e vira as 21:00 em Brasilia, entao `amanha` pode chegar antes da meia-noite local
  (`token ausente: texto do proximo envio em hora local; dono decide no QA final do epic`).

### 5.9 Apelido ainda `Jogador`

Quando: nenhum apelido definido (Decisao 3); vale com a lista normal, em qualquer estado de 5.2 a 5.8 em que o botao de
apelido esta visivel. Nao e estado exclusivo: soma-se aos outros.

```
| [ Definir apelido ]                      |  rotulo do botao sem apelido
```

- **Texto literal:** rotulo `Definir apelido` no botao de 296x52 (secao 4.1). Linhas de outros jogadores sem apelido
  continuam como `Jogador` (Decisao 3); a linha do proprio jogador mostra `Voce`.
- **Ao entrar:** fora do Zen (secao 6.1), a tela abre o dialogo de apelido (secao 6) sobre o estado em andamento, sem esperar o carregamento. Cancelar
  fecha o dialogo e deixa a tela neste estado, sem nova pergunta na mesma visita (`proposta`: perguntar de novo na proxima
  entrada ate o jogador definir ou o dono decidir outra frequencia).
- **Acao:** toque no botao (ou `ui_accept` com foco nele) abre o dialogo. Com apelido definido o rotulo vira `Apelido: <nome>`
  (4.1).

### 5.10 Ordem de precedencia

1 estado de lista por vez, avaliado nesta ordem; 5.9 soma-se a qualquer um:

| Ordem | Condicao | Estado |
| --- | --- | --- |
| 1 | modo do seletor e Zen | 5.6 |
| 2 | pedido em andamento | 5.2 |
| 3 | sem rede ou prazo estourado | 5.3 |
| 4 | resposta de falha ou ilegivel | 5.4 |
| 5 | lista sem linhas | 5.5 |
| 6 | lista com linhas | lista normal (secao 4); soma 5.8 no Diario ja enviado e 5.7 se o jogador nao esta nela |

## 6. Dialogo de apelido

Alvo: o HEAD nao tem este dialogo. Dialogo modal que pede o apelido de 3 a 24 caracteres (Decisao 3). O servidor recusa
palavrao e, sem apelido, grava `Jogador`. Segue o padrao de overlay modal do `PauseOverlay`: fundo translucido, painel do
kit, todo toque consumido, toque no fundo nao fecha, botao aciona ao soltar com o dedo dentro do retangulo e `pause`
(Esc) age como Cancelar (`scenes/PauseOverlay.gd:9`, `:283-295`).

### 6.1 Quando abre e o que Cancelar faz

- **Ao entrar na tela de ranking sem apelido definido** (Decisao 3): abre sobre o estado em andamento (secao 5.9), sem esperar
  o carregamento. Nunca abre na primeira partida nem na derrota. `proposta`: no modo Zen (secao 5.6) a tela nao abre o
  dialogo sozinha, porque ali nao ha ranking para mostrar o apelido; o botao de apelido segue disponivel.
- **Botao de apelido da tela de ranking** (secao 4.1): abre a qualquer momento, sem e com apelido.
- **Linha de apelido nas opcoes** (secao 8): abre por cima da tela de Opcoes. Como a Opcoes abre na pausa, o dialogo tambem
  roda com a arvore pausada, como o `PauseOverlay` (`scenes/PauseOverlay.gd:9`).
- **Cancelar** (e `pause`/Esc): fecha o dialogo sem gravar nada, em qualquer estado, inclusive durante `Verificando...` (o
  pedido em voo e cancelado; resposta atrasada e ignorada, como na secao 5.1). A tela de ranking continua visivel e usavel,
  com o apelido que ja existia (`Jogador` se nunca definiu). Quando abriu por entrada sem apelido, o dialogo pergunta de novo
  na proxima entrada no ranking, ate o jogador definir (`proposta`; frequencia diferente e decisao do dono). Nunca ha
  pergunta repetida na mesma visita. Nenhum estado desabilita o Cancelar.
- **Editando:** com apelido definido, o campo ja vem com o apelido atual.

### 6.2 Retangulos em 360x640

Fundo `COR_FUNDO_OVERLAY` (`scripts/UiHelpers.gd:19`), cobrindo (0, 0, 360, altura visivel) por cima da tela de ranking, cujo
fundo e `COR_FUNDO_TELA` (`scripts/UiHelpers.gd:22`). Painel 9-slice do kit (`scripts/UiHelpers.gd:125-126`) por
`rect_painel` (`scripts/UiHelpers.gd:130-132`) sobre o conteudo `Rect2(32, y0, 296, 314)`, com `x = origem_x(296) = 32`
(`scripts/MenuLayout.gd:45-49`): painel de 344x348, x de 8 a 352, margens 24/16/18 (`scripts/UiHelpers.gd:39-41`). Sem
teclado, classe centro (secao 2): `y0 = s_top + floor((U - 314) / 2)`; em 360x640 com safe cheia, `y0 = 163`. Folga entre
blocos de 12 px (`scripts/MenuLayout.gd:29`).

| Elemento | Retangulo (x, y, w, h) | Classe e conta | Origem |
| --- | --- | --- | --- |
| Fundo | (0, 0, 360, altura visivel) | tela inteira | `scripts/UiHelpers.gd:19`; `scenes/PauseOverlay.gd:157-158` |
| Painel | (8, 147, 344, 348) | `rect_painel` de (32, 163, 296, 314): 163 - 16 = 147; 163 + 314 + 18 = 495 | `scripts/UiHelpers.gd:130-132` |
| Titulo `Seu apelido` | (32, 163, 296, 60) | offset 0; fonte 64, 11 caracteres = 220 a 264 px | `scripts/UiHelpers.gd:74`; `scenes/PauseOverlay.gd:29` |
| Dica `3 a 24 caracteres` | (32, 235, 220, 34) | offset 72; fonte 32, 17 caracteres = 204 px | `scripts/UiHelpers.gd:76`; `scripts/MenuLayout.gd:14` |
| Contador `12/24` | (264, 235, 64, 34) | offset 72; alinhado a direita; 5 caracteres = 60 px | `scripts/UiHelpers.gd:76` |
| Campo de texto | (32, 281, 296, 52) | offset 118; pilula normal do kit; foco: moldura 300x56 | `scripts/UiHelpers.gd:26`, `:35` |
| Mensagem de estado | (32, 345, 296, 68) | offset 182; ate 2 linhas de 34, ate 24 caracteres cada (296 / 12) | `scripts/MenuLayout.gd:14` |
| Salvar | (32, 425, 144, 52) | offset 262 | `token ausente: pilula de 144x52; o kit so tem 296x52, scripts/UiHelpers.gd:26; a textura 9-slice com margens 32/32/26/26 aceita 144 de largura, scripts/UiHelpers.gd:114` |
| Cancelar | (184, 425, 144, 52) | offset 262; 32 + 144 + 8 = 184; termina em 328 | mesma pilula de 144x52 |

Sobreposicao, pelo y: titulo 163-223, dica e contador 235-269, campo 281-333, mensagem 345-413, botoes 425-477, tudo com 12 px
entre blocos e dentro do conteudo (163 a 477), painel 147-495. No x: dica 32-252 e contador 264-328 (12 px entre eles);
Salvar 32-176 e Cancelar 184-328 (8 px entre eles; as molduras de foco de 2 px por lado deixam 4 px livres). A moldura de
foco do campo (279 a 335) cabe nas folgas de 12 px. Nenhum retangulo se sobrepoe. O dialogo cabe com folga: o painel termina
em 495, 145 px acima do fim.

- **Alvo de toque:** os dois botoes tem 144x52 e o campo 296x52, todos acima de 48x48 (`direcao-de-arte.md:387`).
- **Contador:** `<n>/<24>`, `n` = caracteres digitados, contado sem espacos nas pontas (`proposta`). o glifo "/" esta na cobertura da m5x7
  (`direcao-de-arte.md:380`); a largura do contador segue a estimativa de glifo da secao 1.
- **Texto longo no campo:** o miolo da pilula tem 232 px (296 menos 32 de cada lado), cerca de 19 caracteres no pior caso da
  estimativa de glifo (secao 1). Os 24 caracteres nao cabem de uma vez: o campo rola na horizontal e mantem o cursor visivel;
  o contador mostra o total (`token ausente: largura de glifo m5x7, secao 1; quem mede e a feature de implementacao`).
- **Caracteres aceitos:** `token ausente: conjunto de caracteres que o servidor aceita; so se sabe que o apelido tem de 3 a
  24 e que palavrao e recusado. Conferir no contrato do servidor antes de filtrar no cliente`.
- **Camada:** acima da tela que abriu o dialogo (`token ausente: camada do dialogo; o PauseOverlay usa 10, scenes/PauseOverlay.gd:40;
  fixar na feature de implementacao`).

### 6.3 Teclado virtual

No celular, tocar no campo abre o teclado do aparelho, que cobre a parte de baixo da tela. No desktop nao ha teclado virtual.
O dialogo centralizado (painel 147-495) fica sob um teclado de 300 px (a partir do y 340), entao nao cabe. Com o teclado
aberto o dialogo muda de disposicao:

- **Some o titulo** (o campo e a dica ja dizem o que fazer) e o bloco sobe, classe topo (secao 2):
  `y0 = s_top + 24`, conteudo de 242 px (dica 0 a 34, campo 46 a 98, mensagem 110 a 178, botoes 190 a 242), painel
  `rect_painel` de 276 px de altura que comeca em `s_top + 8`.
- **Conta em 360x640, safe cheia (`s_top = 0`):**

| Elemento | Retangulo (x, y, w, h) |
| --- | --- |
| Painel | (8, 8, 344, 276) |
| Dica | (32, 24, 220, 34) |
| Contador | (264, 24, 64, 34) |
| Campo | (32, 70, 296, 52) |
| Mensagem | (32, 134, 296, 68) |
| Salvar | (32, 214, 144, 52) |
| Cancelar | (184, 214, 144, 52) |

  Folgas de 12 px (24 + 34 + 12 = 70; 70 + 52 + 12 = 134; 134 + 68 + 12 = 214); painel termina em 8 + 276 = 284. Cabe sobre
  um teclado de altura `K` quando `s_top + 284 <= 640 - K`, ou seja `K <= 356 - s_top`: com `K` estimado em 300 px, vale com
  `s_top` ate 56. Em 360x800 e acima o bloco e o mesmo (ancorado no topo) e sobra mais espaco.
- **Risco (feature de implementacao):** `token ausente: altura real do teclado virtual e o evento de abertura e fechamento
  (conferir DisplayServer na versao do projeto); K = 300 e estimativa, nao medida`. `token ausente: comportamento do teclado na
  versao web aberta no celular (itch.io); conferir se o campo recebe o teclado do aparelho`. O dialogo nao abre o teclado
  sozinho: o campo recebe o foco, mas o teclado abre no toque, e a disposicao troca quando ele abre ou fecha.
- **[MANUAL]** legibilidade e toque do campo no aparelho (tamanho dos 296x52, 19 caracteres visiveis, cursor, teclado cobrindo
  ou nao): so o dono julga, no QA final do epic.

### 6.4 Estados

Cancelar fica habilitado em todos os estados. A mensagem usa fonte 32 com contorno, centralizada em 296 px, e nunca depende de
cor (`direcao-de-arte.md:228-245`): o estado e dito por texto e pela pele `disabled` do botao. Ordem de precedencia:
validando, sucesso, recusado (ate o texto mudar), offline e erro de servidor (ate a proxima tentativa), igual ao atual,
depois o estado pelo tamanho do texto.

| Estado | Quando | Mensagem literal | Salvar | Campo |
| --- | --- | --- | --- | --- |
| Vazio | nenhum caractere | `Digite seu apelido.` | `disabled` | editavel |
| Curto | 1 ou 2 caracteres | `Minimo de 3 caracteres.` | `disabled` | editavel |
| Valido | 3 a 23 caracteres | nenhuma | normal | editavel |
| No limite | 24 caracteres; texto colado maior e cortado nos 24 | `Maximo de 24 caracteres.` | normal | editavel, nao aceita o 25o |
| Igual ao atual | so ao editar, texto igual ao apelido salvo | `Esse ja e seu apelido.` | `disabled` | editavel |
| Validando | depois de Salvar, ate a resposta | `Verificando...` | `disabled` | `disabled` |
| Recusado | o servidor recusou (palavrao) | `Apelido nao permitido.` e `Escolha outro.` | `disabled` ate o texto mudar | editavel, foco volta ao campo, texto mantido |
| Offline | sem rede ou prazo do pedido estourado | `Sem conexao.` e `Conecte e salve de novo.` | normal | editavel, texto mantido |
| Erro de servidor | resposta de falha ou ilegivel | `Servidor com problema` e `Tente em instantes.` | normal | editavel, texto mantido |
| Sucesso | o servidor aceitou | `Apelido salvo!` | trocado por `OK` (296x52, mesmo y dos botoes) | `disabled`, mostra o apelido salvo |

- **Validando:** os pontos ciclam como em `Carregando...` (secao 5.2). Prazo maximo do pedido: o mesmo da secao 5.2 (`token
  ausente: prazo, proposta de 10 s a fechar na feature de implementacao`); passado o prazo vale Offline. O foco passa para
  Cancelar, que cancela o pedido.
- **Recusado:** a mensagem some quando o texto muda, e o estado volta a ser o do tamanho do texto. Salvar fica `disabled` ate la
  para nao repetir o mesmo pedido recusado.
- **Offline (decisao: pede conexao, nao salva para depois).** O dialogo mantem o texto e deixa tentar de novo; nada e gravado
  no aparelho. Justificativa: so o servidor sabe se o apelido passa no filtro de palavrao; um apelido guardado e enviado
  depois pode ser recusado quando o jogador ja saiu da tela, sem como avisar, e criaria uma fila escondida. Pedir conexao na
  hora e simples, previsivel e coerente com a Decisao 6 (sem rede, avisa e nao muda nada). O custo e pequeno: sem
  apelido continua `Jogador` (Decisao 3).
- **Sucesso:** sem timer escondido. `OK`, `ui_accept` e `pause` fecham; o botao de apelido da tela passa a `Apelido: <nome>`
  (secao 4.1) e a linha do proprio jogador continua `Voce`. A lista nao recarrega por causa do apelido.
- **Resposta atrasada:** se o jogador cancelou e a resposta chega depois, e ignorada; o apelido que vale e o que o servidor
  devolver na proxima carga da lista.

### 6.5 Foco e entrada

- **Ordem de foco (cima para baixo):** campo, Salvar, Cancelar. `ui_down` e `ui_up` movem entre elas, em ciclo, e botao
  `disabled` sai da ordem (como o escopo na secao 4.1); `ui_left` e `ui_right` andam entre Salvar e Cancelar. Foco inicial: o
  campo. Em Sucesso a ordem e so `OK`.
- **Foco visual:** moldura amarela de 2 px (`direcao-de-arte.md:397`) no botao ou campo focado e prefixo `"> "` no rotulo dos
  botoes, como o `PauseOverlay` (`scenes/PauseOverlay.gd:336`). `"> Cancelar"` tem 10 caracteres, 100 a 120 px, contra 144 de
  botao (`token ausente: largura de glifo m5x7, secao 1; se medir mais de 130 px, tirar o prefixo e ficar so com a moldura`).
- **Teclas:** `ui_accept` no campo (Enter, ou o `OK` do teclado virtual) aciona Salvar quando habilitado; nos botoes aciona o
  proprio botao. Esc (`pause`) = Cancelar. Cuidado: o `PauseOverlay` documenta a tecla P como a acao `pause`
  (`scenes/PauseOverlay.gd:9`); com o foco no campo, a letra P deve entrar no texto e nao cancelar (`token ausente:
  mapeamento da acao pause no project.godot, nao lido; conferir na implementacao e, se P estiver mapeada, ignorar a acao
  pause quando o foco estiver no campo, so o Esc cancela`).
- **Toque:** toque no campo foca e abre o teclado; toque no fundo fora do painel nao fecha o dialogo (`scenes/PauseOverlay.gd:9`);
  botao aciona ao soltar com o dedo dentro do retangulo (`scenes/PauseOverlay.gd:283-295`).

### 6.6 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao. Sem teclado, em 360x640, estado Valido com o foco no campo:

```
+------------------------------------------+ y=0
| (tela de ranking, escurecida)            |
|  +------------------------------------+  | 147
|  |          S e u  a p e l i d o      |  |  163..223
|  |                                    |  |
|  |  3 a 24 caracteres           6/24  |  |  235..269
|  |  [> Fulano                       ] |  |  281..333 campo (foco)
|  |                                    |  |  345..413 mensagem (vazia)
|  |                                    |  |
|  |  [   Salvar   ]  [   Cancelar   ]  |  |  425..477
|  +------------------------------------+  | 495
+------------------------------------------+ y=640
```

Com o teclado virtual aberto (titulo some, bloco no topo), estado Recusado:

```
+------------------------------------------+ y=0
|  +------------------------------------+  | 8
|  |  3 a 24 caracteres           7/24  |  |  24..58
|  |  [> Xxxxxxx                      ] |  |  70..122
|  |       Apelido nao permitido.       |  |  134..168
|  |         Escolha outro.             |  |  168..202
|  |  [ Salvar (off) ] [  Cancelar  ]   |  |  214..266
|  +------------------------------------+  | 284
|                                          |
|        (teclado virtual, y >= 340)       |
+------------------------------------------+
```

## 7. Resumo do ranking na derrota

Alvo: o HEAD nao tem este overlay (Decisao 7). Hoje a derrota termina assim: `Stage._encerrar_partida` chama
`Player.lose_game` (`scenes/Player.gd:290-295`, so toca a animacao `lose`), publica `lost` e toca `lose_animation`
(`scenes/Stage.gd:944-959`); ao fim dela `Stage._on_animation_end` recarrega a cena e o jogador cai no menu com o card
Last/Best (`scenes/Stage.gd:984-985`). Nenhum botao, texto de ranking nem espera de toque existe nesse trecho.

### 7.1 Onde entra no fluxo e o que muda

- **Entrada (alvo):** o overlay abre quando a animacao de derrota termina, no ponto em que `_on_animation_end` hoje
  recarrega a cena. A recarga automatica deixa de existir: a Stage so recarrega quando o jogador toca em `Jogar de novo`
  ou `Menu`. O estado publicado segue `lost` enquanto o overlay esta aberto.
- **Quando aparece:** em todo encerramento por `_encerrar_partida` (queda sem Segunda chance e fim por regra, como o
  tempo zerado do Contra o tempo), nos modos Classico, Puro, Tempo e Diario.
- **Zen: sem overlay.** O Zen nao tem derrota: ao cair, a regra reposiciona o gecko (`scenes/Stage.gd:852-853`,
  `scripts/GameModes.gd:63-70`) e a partida so acaba pela pausa (`Sair`, sem recorde e sem ranking). Nao ha resumo, nem
  overlay, nem caminho novo no Zen; a tela de ranking no Zen e o estado 5.6.
- **Fluxo de derrota muda:** hoje a recarga e automatica, no alvo ela espera o toque. Os roteiros de derrota do
  `game-smoke` (`test/smoke/*.smoke.json` que esperam `lost` e a volta ao menu: fluxo, Contra o tempo) e os testes GUT
  que contam com a recarga automatica precisam ser ajustados na implementacao: depois de `lost`, o roteiro toca `Menu`
  (ou `Jogar de novo`) antes de esperar o menu. O seam de teste `recarregar_cena` da Stage (`scenes/Stage.gd:708-715`) segue
  valendo para os dois botoes.
- **O envio nao pertence ao overlay.** O pedido de envio vive fora da Stage (a Stage e recarregada); o overlay so observa
  o estado e fecha sem cancelar nada. Sair pelo `Menu`, por `Jogar de novo` ou por `Ver ranking` nunca perde o envio em voo
  (`token ausente: dono do envio e da fila, a fixar na feature de envio; o overlay depende de um servico que sobreviva a
  recarga da cena`).

### 7.2 Regras do overlay

- **A rede nunca bloqueia (Decisao 7):** `Jogar de novo`, `Ver ranking` e `Menu` ficam habilitados em todos os estados de
  rede (enviando, fila, descartado, sem conexao, erro de servidor). Nenhum botao espera o envio e nao existe timeout
  escondido: o overlay fica aberto ate o toque do jogador, sem fechar sozinho.
- **Padrao de overlay do kit** (como o `PauseOverlay`, `scenes/PauseOverlay.gd:9-10`): fundo `COR_FUNDO_OVERLAY`
  (`scripts/UiHelpers.gd:19`), painel 9-slice do kit por `rect_painel` (`scripts/UiHelpers.gd:125-132`), todo toque
  consumido, toque no fundo nao fecha, botao aciona ao soltar com o dedo dentro do retangulo. A acao `pause` (Esc) aciona
  `Menu`.
- **Saidas:** `Jogar de novo` recarrega a Stage no mesmo modo e inicia a partida (proposta: o mesmo caminho do `Reiniciar` da
  pausa, `scenes/PauseOverlay.gd:19-21`); `Menu` recarrega a Stage e cai no menu, como a derrota de hoje; `Ver ranking` abre a
  tela de ranking (secao 4) no modo da partida, escopo `Hoje`, e o retorno dela e o menu (secao 9).
- **Diario:** a tentativa do dia ja foi gasta e o Play do menu vira `Ja jogado hoje` (`direcao-de-arte.md:398`; pausa sem
  `Reiniciar`), entao `Jogar de novo` nao existe: o botao fica oculto e nao ocupa lugar, foco nem toque (a regra do
  `PauseOverlay` para botao oculto). Sobram `Ver ranking` e `Menu`.
- **Escopo `Hoje` do atalho:** toda partida enviada bate o melhor de hoje, da semana ou geral (Decisao 4), e o melhor de hoje
  nunca passa do melhor geral; entao a pontuacao enviada sempre esta no ranking de `Hoje`. E o unico escopo do Diario
  (Decisao 2) e o que o aviso `Ja enviado hoje` da secao 5.8 ja usa.
- **Fonte e cor:** fonte 32 no texto, 64 no titulo (`scripts/UiHelpers.gd:74-76`); nenhuma cor nova, o estado e dito por
  texto (`direcao-de-arte.md:228-245`). Linha do resumo com no maximo 24 caracteres (296 px / 12 px do pior caso da
  estimativa de glifo, secao 1).

### 7.3 Retangulos em 360x640

Conteudo de 296 de largura, `x = origem_x(296) = 32` (`scripts/MenuLayout.gd:45-49`), centrado na altura: classe centro
(secao 2), `y0 = s_top + floor((U - h) / 2)`, com `h` = altura do conteudo. Folga de 12 px entre blocos
(`scripts/MenuLayout.gd:29`). Painel de 344x(h + 34), x de 8 a 352 (margens `scripts/UiHelpers.gd:39-41`). Com os tres
botoes `h = 398`; no Diario (sem `Jogar de novo`) `h = 314`. Safe area cheia (`s_top = 0`, `U = 640`):

| Elemento | Retangulo completo (x, y, w, h) | Retangulo no Diario | Conta |
| --- | --- | --- | --- |
| Painel | (8, 105, 344, 432) | (8, 147, 344, 348) | `rect_painel`; 121 - 16 = 105 e 121 + 398 + 18 = 537; 163 - 16 = 147 e 163 + 314 + 18 = 495 |
| Titulo `Fim de jogo` | (32, 121, 296, 60) | (32, 163, 296, 60) | offset 0; fonte 64, 11 caracteres = 220 a 264 px |
| Pontos `Pontos: 1.240` | (32, 193, 296, 34) | (32, 235, 296, 34) | offset 72 |
| Resumo (2 linhas de 34) | (32, 239, 296, 68) | (32, 281, 296, 68) | offset 118 |
| `Jogar de novo` (CTA) | (32, 319, 296, 72) | oculto | offset 198; `scripts/UiHelpers.gd:27` |
| `Ver ranking` | (32, 403, 296, 52) | (32, 361, 296, 52) | offset 282 e 198; `scripts/UiHelpers.gd:26` |
| `Menu` | (32, 467, 296, 52) | (32, 425, 296, 52) | offset 346 e 262 |

Sobreposicao, pelo y (completo): titulo 121-181, pontos 193-227, resumo 239-307, `Jogar de novo` 319-391, `Ver ranking`
403-455, `Menu` 467-519, painel 105-537, com 12 px entre blocos e dentro do conteudo. No Diario: 163-223, 235-269,
281-349, 361-413, 425-477, painel 147-495. A moldura de foco de 2 px por lado (`scripts/UiHelpers.gd:35`) cabe nas folgas de
12 px. Todos os botoes passam de 48x48 (`direcao-de-arte.md:387`). O estado do envio troca so o texto do resumo: nenhum
retangulo muda de lugar quando o envio termina.

Em 360x800 (`U = 800`) o bloco e o mesmo, ancorado no centro: completo `y0 = 201` (painel 185-617), Diario `y0 = 243`
(painel 227-575). Cabe em qualquer safe area com `U >= 432` (completo) ou `U >= 348` (Diario); o aparelho de 360x640 com
safe cheia sobra 208 px (completo). Sem teclado nem rolagem.

### 7.4 Estados do resumo

O resumo ocupa 2 linhas de 34 px, centradas em 296 px. Estados, na ordem de precedencia (um por vez); o texto troca no mesmo
lugar quando o envio avanca (enviando -> enviado/fila/descartado). Os textos e a decisao de envio seguem a Decisao 4 e os
rotulos da secao 5.

| Estado | Quando | Linha 1 | Linha 2 |
| --- | --- | --- | --- |
| Enviando | pontuacao enviada ao servidor, sem resposta | `Enviando...` | `Pode jogar de novo.` |
| Enviado | servidor aceitou e devolveu a posicao | `#12 hoje` | `Recorde enviado!` |
| Na fila | sem rede ou prazo estourado, envio guardado | `Sem conexao` | `Envio ao reconectar.` |
| Descartado | servidor recusou ou a fila desistiu | `Nao enviado` | `Pontos salvos so aqui.` |
| Sem recorde | nao bateu o melhor de hoje, da semana nem geral (Decisao 4) | `Nao foi recorde hoje` | `Nada a enviar.` |
| Diario ja enviado | a tentativa do dia ja tem envio (Decisao 4) | `Ja enviado hoje` | `Proximo envio: amanha` |

- **Enviando:** os pontos ciclam como em `Carregando...` (secao 5.2). Prazo do pedido: o da secao 5.2 (`token ausente: prazo
  maximo, proposta de 10 s a fechar na feature de envio`); passado o prazo vale `Na fila`, nunca um estado preso.
- **Enviado:** `#12` e a posicao devolvida para `Hoje` no modo da partida, com `#` e `.` como na secao 4.1
  (`token ausente: glifo "#" na m5x7, secao 4.4; se faltar, usar "No 12 hoje"`). No Diario a linha 1 e `#12 hoje` e a linha 2
  `Diario enviado!`.
- **Na fila:** so existe se a feature de envio guardar a pontuacao para depois (`token ausente: existencia e regra da fila de
  envio, a fixar na feature de envio`); sem fila, o offline cai em `Descartado`. A pontuacao nunca e perdida do recorde
  local (Decisao 6).
- **Sem recorde:** vale nos modos com recorde; no Diario nao ocorre (a primeira partida do dia sempre envia).
- **Diario ja enviado:** mesmo texto da secao 5.8; o Diario so ve este estado quando o envio do dia ja foi feito. Hoje o
  aparelho guarda so a tentativa do dia ja gasta e o resultado (`scripts/DesafioDiarioStore.gd:40`, `:58`), nao a marca de
  envio ao servidor: `token ausente: marca "envio do dia feito", a criar na feature de envio`. A tentativa unica por dia torna
  o estado raro.
- **Nenhum estado oferece acao de lista ou repeticao no resumo:** o jogador sai por `Ver ranking`, `Menu` ou `Jogar de novo`.

### 7.5 Foco e entrada

- **Ordem de foco (cima para baixo):** `Jogar de novo` (oculto no Diario), `Ver ranking`, `Menu`; `ui_up`/`ui_down` movem em
  ciclo e `ui_accept` aciona. Foco inicial: o primeiro botao visivel. Foco visual: moldura amarela de 2 px e prefixo `"> "`
  no rotulo (`direcao-de-arte.md:397`; `"> Jogar de novo"` tem 15 caracteres, 150 a 180 px, cabe nos 232 px de miolo).
- **Teclas e toque:** `pause` (Esc) = `Menu`; toque no fundo nao fecha; botao aciona ao soltar com o dedo dentro do
  retangulo, como na secao 6.5.
- **Camada:** acima do jogo (`token ausente: camada do overlay; o PauseOverlay usa 10, scenes/PauseOverlay.gd:40; fixar na
  feature de implementacao`).

### 7.6 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao; 360x640, modo Classico, estado Enviado, foco no primeiro botao.

```
+------------------------------------------+ y=0
| (jogo escurecido)                        |
|  +------------------------------------+  | 105
|  |        F i m  d e  j o g o         |  |  121..181
|  |          Pontos: 1.240             |  |  193..227
|  |             #12 hoje               |  |  239..273
|  |          Recorde enviado!          |  |  273..307
|  |  [> Jogar de novo            ]     |  |  319..391 (CTA)
|  |  [   Ver ranking             ]     |  |  403..455
|  |  [   Menu                    ]     |  |  467..519
|  +------------------------------------+  | 537
+------------------------------------------+ y=640
```

No Diario o bloco perde `Jogar de novo` e sobe para 147..495, como o dialogo da secao 6.

## 8. Bloco de privacidade nas opcoes

Alvo: o HEAD nao tem este bloco. A tela de Opcoes de hoje (`scenes/OptionsScreen.gd`) tem titulo, tres sliders (Music, SFX e
Sensibilidade, esta so no modo Flick) e tres botoes (Toque, Ver tutorial e Voltar), sem nada de conta, apelido ou ranking.
O bloco novo reune tres coisas: a linha de apelido (entrada do dialogo da secao 6), o link da politica de privacidade e o
apagar dados do ranking (Decisao 6).

### 8.1 Onde mora: subtela, nao mais linhas nas Opcoes

Medida do HEAD, com as constantes de `scenes/OptionsScreen.gd`: slider = 32 + 2 + 48 = 82 px (`:36-42`), botao = 56 px
(`:47`), titulo 60 px (`:35`), folgas acima de cada item 16, 8, 8, 16, 8, 8 (`:30`), painel com 16 px de topo e 18 de base
(`scripts/UiHelpers.gd:40-41`).

| Modo de toque | Bloco hoje | Painel hoje | Com 3 linhas novas (apelido, politica, apagar: +64 cada) | Painel com as 3 |
| --- | --- | --- | --- | --- |
| Joy invisivel (B) | 448 | 482 | 640 | 674 |
| Flick (A), com Sensibilidade | 538 | 572 | 730 | 764 |

Tres linhas novas estouram os 640 px nos dois modos (e a tela de Opcoes nao rola). Entao as Opcoes ganham **um unico botao**
`Privacidade` e as tres linhas vivem numa subtela propria (8.3), com o mesmo visual das Opcoes. Com o botao novo (+64: folga 8 +
botao 56) em 360x640 com safe area cheia (`s_top = 0`, `U = 640`):

| Modo | Bloco | Painel (bloco + 34) | Topo do bloco (`floor((640 - bloco) / 2)`) | Folga que sobra em `U = 640` |
| --- | --- | --- | --- | --- |
| Joy invisivel (B) | 512 | 546 | 64 | 94 |
| Flick (A) | 602 | 636 | 19 | 4 |

- **Novo item:** `Privacidade` entra entre `Ver tutorial` e `Voltar` (a ordem de foco passa a Music, SFX, Sensibilidade,
  Toque, Ver tutorial, Privacidade, Voltar). Botao padrao das Opcoes, 224x56 em x 68 (`scenes/OptionsScreen.gd:44-47`), folga
  de 8 acima. Rotulo `Privacidade` (11 caracteres; com o prefixo `"> "` de foco, 13 caracteres, na faixa dos 14 de
  `> Ver tutorial` que ja existe). Foco visual e toque como os outros botoes da tela (aciona ao soltar dentro do retangulo).
- **Retangulos em 360x640, safe cheia, modo B:** titulo 64-124; Music 140-222; SFX 230-312; Toque 328-384; Ver tutorial
  392-448; `Privacidade` (68, 456, 224, 56) 456-512; Voltar 520-576; painel de 48 a 594 (64 - 16 e 576 + 18).
- **Retangulos modo A (Sensibilidade visivel):** titulo 19-79; Music 95-177; SFX 185-267; Sensibilidade 275-357; Toque
  373-429; Ver tutorial 437-493; `Privacidade` (68, 501, 224, 56) 501-557; Voltar 565-621; painel de 3 a 639.
- **Risco no modo A:** o painel fica com 636 px e a folga de 4 px so cobre safe area com `s_top + s_bottom` ate 4. Com recorte
  maior o bloco nao cabe. Sequencia de reducao, cada passo medido e aplicado so se o painel ainda nao couber em `U`:
  1) as cinco folgas de 8 viram 4 (-20: bloco 582, painel 616, cabe com `U >= 616`); 2) as folgas de 16 acima de Music e
  de Toque viram 8 (-16: bloco 566, painel 600, `U >= 600`). Abaixo disso o dono decide no QA final do epic
  (`token ausente: safe area real dos aparelhos alvo, nao medida`).

### 8.2 Tokens e regras da subtela

- **Fundo e painel:** `COR_FUNDO_TELA` (`scripts/UiHelpers.gd:22`) e painel 9-slice (`scripts/UiHelpers.gd:125-132`) por
  `rect_painel`, como as Opcoes. Conteudo de 296 de largura em `x = origem_x(296) = 32` (`scripts/MenuLayout.gd:45-49`),
  centrado na altura (classe centro, secao 2), folga de 12 px (`scripts/MenuLayout.gd:29`). Botoes padrao 296x52
  (`scripts/UiHelpers.gd:26`): o miolo de 232 px comporta 19 caracteres no pior caso da estimativa de glifo (secao 1).
- **Fonte:** titulo 64, texto e botoes 32 (`scripts/UiHelpers.gd:74-76`). Nenhuma cor nova, nenhuma peca de arte nova; estado
  dito por texto e pela pele `disabled` do botao (`direcao-de-arte.md:228-245`). Texto sem acento.
- **Camada:** acima das Opcoes, que usam 11 (`scenes/OptionsScreen.gd:26`) (`token ausente: camada da subtela e dos
  dialogos; proposta 12 e 13, fixar na feature de implementacao`). A subtela e os dialogos rodam com a arvore pausada, como as
  Opcoes (`process_mode = ALWAYS`, `scenes/OptionsScreen.gd:92`). Todo toque e consumido e o fundo nao fecha nada.
- **Teclas:** `pause` (Esc) = Voltar na subtela e = Cancelar nos dialogos; `ui_up`/`ui_down` movem o foco em ciclo e
  `ui_accept` aciona. Botao `disabled` sai da ordem de foco.

### 8.3 Subtela Privacidade

Titulo `Privacidade` (fonte 64, 11 caracteres = 220 a 264 px, cabe nos 296). Seis blocos, 12 px entre eles; conteudo de 396 px,
`y0 = floor((640 - 396) / 2) = 122`, painel de 106 a 536 (122 - 16 e 518 + 18):

| Elemento | Retangulo (x, y, w, h) | Texto |
| --- | --- | --- |
| Titulo | (32, 122, 296, 60) | `Privacidade` |
| Apelido | (32, 194, 296, 52) | `Definir apelido` ou `Apelido: <nome>` |
| Ver politica | (32, 258, 296, 52) | `Ver politica` |
| Aviso | (32, 322, 296, 68) | `So dados do ranking.` e `Seu recorde fica aqui.` |
| Apagar | (32, 402, 296, 52) | `Apagar meus dados` |
| Voltar | (32, 466, 296, 52) | `Voltar` |

Conta: 122 + 60 + 12 = 194; 194 + 52 + 12 = 258; 258 + 52 + 12 = 322; 322 + 68 + 12 = 402; 402 + 52 + 12 = 466; 466 + 52 = 518.
Os retangulos nao se sobrepoem e a moldura de foco (2 px por lado, `scripts/UiHelpers.gd:35`) cabe nas folgas de 12 px. Cabe em
qualquer safe area com `U >= 430`. Ordem de foco: Apelido, Ver politica, Apagar meus dados, Voltar; foco inicial: Apelido.
`Apagar meus dados` com prefixo tem 19 caracteres, 228 px no pior caso, dentro dos 232 do miolo; `Apelido: <nome>` segue a
regra de corte da secao 4.1 (nome acima de 10 caracteres vira os 7 primeiros e `...`).

- **Apelido:** toque abre o dialogo da secao 6 por cima da subtela (o dialogo ja preve a entrada "linha de apelido nas
  opcoes", secao 6.1). Com sucesso, o rotulo passa a `Apelido: <nome>`. Sem rede o dialogo mostra o offline da 6.4: nada e gravado
  no aparelho.
- **Ver politica:** abre o link no navegador do aparelho com `OS.shell_open` (alvo da implementacao; o HEAD nao chama
  `shell_open`). O jogo continua aberto por baixo e nada e gravado. A URL depende do ambiente:

| Ambiente | URL da politica |
| --- | --- |
| dev | `https://chumgames-dev.web.app/privacidade` |
| prod | definida quando o prod existir (`token ausente: URL de prod, pagina ainda nao publicada; nao inventar`) |

  Sem URL configurada para o ambiente do build, o botao fica com a pele `disabled` e fora da ordem de foco (nao abre nada).
  Sem rede, quem avisa e o navegador; o jogo nao verifica conexao nem bloqueia (`token ausente: onde a URL por ambiente
  mora no projeto, fixar na feature de implementacao`). Na versao web (itch.io) a abertura pode cair em aba nova ou ser
  bloqueada pelo navegador (`token ausente: comportamento de OS.shell_open no export web, conferir na implementacao`).
- **Aviso:** texto fixo de 2 linhas, sem acao, que diz o que o botao de baixo faz e o que ele nao faz (Decisao 6).
- **Apagar meus dados:** abre o dialogo de 2 passos (8.4).
- **Voltar:** volta as Opcoes. Nunca fica `disabled`, nem com dialogo em andamento (o dialogo cobre a tela e o `pause` o
  cancela primeiro).

### 8.4 Dialogo de apagar, em 2 passos

Segue o padrao de overlay modal da secao 6: fundo `COR_FUNDO_OVERLAY` (`scripts/UiHelpers.gd:19`) por cima da subtela, painel
do kit, toque no fundo nao fecha, botao aciona ao soltar dentro do retangulo. Sem teclado e sem campo. Conteudo de 196 px
(texto 68, botao 52, botao 52, 12 de folga), `y0 = floor((640 - 196) / 2) = 222`, painel (8, 206, 344, 230):

| Elemento | Retangulo (x, y, w, h) |
| --- | --- |
| Painel | (8, 206, 344, 230) |
| Texto (2 linhas de 34, ate 24 caracteres cada) | (32, 222, 296, 68) |
| Botao primario | (32, 302, 296, 52) |
| Cancelar | (32, 366, 296, 52) |

Conta: 222 + 68 + 12 = 302; 302 + 52 + 12 = 366; 366 + 52 = 418; painel termina em 418 + 18 = 436. A ordem de foco e primario,
Cancelar, mas o **foco inicial e sempre o Cancelar** (o destrutivo nunca nasce focado). Esc (`pause`) = Cancelar em todos os
passos e estados.

| Passo | Linha 1 | Linha 2 | Botao primario | Cancelar |
| --- | --- | --- | --- | --- |
| 1 (pergunta) | `Apagar dados do ranking?` | `Seu recorde local fica.` | `Continuar` | `Cancelar` |
| 2 (confirmacao) | `Isso nao tem volta.` | `Seu recorde local fica.` | `Apagar mesmo` | `Cancelar` |

- `Continuar` leva ao passo 2 no mesmo lugar (so o texto e o rotulo trocam; nenhum retangulo muda). O passo 2 nunca abre
  sozinho: so por toque em `Continuar` ou `ui_accept` nele. Nao ha timer escondido em nenhum passo.
- Os dois passos dizem que o recorde local fica: o que sai e so o dado do ranking, e o recorde de cada modo fica em
  `user://best_score_<id>.cfg` (Classico em `user://best_score.cfg`; `scripts/BestScoreStore.gd:9`, `:28`), que nenhum passo toca.
- O que o apagar leva embora, no servidor e no aparelho (apelido, fila de envio e marcas de "ja enviado"), e a lista exata de
  chaves locais ficam para a feature de envio (`token ausente: lista das chaves locais de ranking; so se sabe que
  best_score_*.cfg fica, e as opcoes de audio e toque em user://options.cfg, scripts/OptionsStore.gd:10, nao sao dado de ranking`).

### 8.5 Estados do apagar

Depois de `Apagar mesmo` o pedido vai ao servidor e **so um sucesso dele apaga o que e local** (Decisao 6): sem resposta
positiva, nenhum arquivo do aparelho muda. A mensagem usa fonte 32 com contorno, centrada em 296 px, e nunca depende de cor.

| Estado | Linha 1 | Linha 2 | Botao primario | Cancelar |
| --- | --- | --- | --- | --- |
| Apagando | `Apagando...` | `Aguarde.` | `Apagar mesmo`, `disabled` | habilitado |
| Sucesso | `Dados apagados.` | `Seu recorde local fica.` | `OK` | oculto |
| Sem conexao | `Sem conexao` | `Nada foi apagado.` | `Tentar de novo` | habilitado |
| Erro de servidor | `Servidor com problema` | `Nada foi apagado.` | `Tentar de novo` | habilitado |

- **Apagando:** os pontos ciclam como em `Carregando...` (secao 5.2) e valem o mesmo prazo do pedido (`token ausente: prazo,
  proposta de 10 s a fechar na feature de implementacao`); passado o prazo vale `Sem conexao`. O foco fica no Cancelar.
  Cancelar fecha o dialogo sem desfazer o pedido em voo (`proposta`: se a resposta de sucesso chegar depois, a limpeza local
  roda e a subtela volta a mostrar `Definir apelido`; resposta atrasada de falha nao muda nada). `token ausente: contrato do
  servidor para apagar os dados do jogador, a fixar na feature de envio`.
- **Sucesso:** o botao `OK` (296x52, no lugar do primario) e o `ui_accept`/`pause` fecham; o rotulo de Apelido volta a
  `Definir apelido` e a lista do ranking recarrega na proxima visita. O recorde local continua o mesmo.
- **Sem conexao e Erro de servidor:** nada local muda. `Tentar de novo` repete o pedido sem repetir a confirmacao (o jogador ja
  confirmou os dois passos) e volta a `Apagando`; Cancelar fecha. Os dois textos dizem `Nada foi apagado.` para o jogador saber
  que o aparelho esta como estava. A linha 1 dos textos de rede e de servidor e igual a das secoes 5.3 e 5.4; a linha 2 e `Nada foi apagado.`.
- **Offline desde o inicio:** sem rede o passo 1 e o 2 abrem normalmente; o aviso aparece depois de `Apagar mesmo`, nunca antes
  (a tela nao sonda a rede por conta propria).

### 8.6 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao; 360x640, Opcoes no modo B, depois a subtela e o passo 2 do dialogo.

```
Opcoes (modo B)                         Privacidade
+--------------------------+            +--------------------------+
|         Opcoes           | 64..124    |       Privacidade        | 122..182
|  Music  ======o          |            |  [ Definir apelido ]     | 194..246
|  SFX    ====o            |            |  [ Ver politica     ]    | 258..310
|  [ Toque: Joy invisivel ]| 328..384   |   So dados do ranking.   | 322..390
|  [ Ver tutorial         ]| 392..448   |   Seu recorde fica aqui. |
|  [ Privacidade          ]| 456..512   |  [ Apagar meus dados ]   | 402..454
|  [ Voltar               ]| 520..576   |  [ Voltar            ]   | 466..518
+--------------------------+            +--------------------------+

Dialogo, passo 2 (foco no Cancelar)
+--------------------------+
|   Isso nao tem volta.    | 222..290
|  Seu recorde local fica. |
|  [ Apagar mesmo      ]   | 302..354
|  [> Cancelar         ]   | 366..418
+--------------------------+
```

## 9. Mapeamento de navegacao

Alvo: o HEAD so tem o slot reservado do ranking no menu (`scripts/MenuLayout.gd:91-93`, `slot_ranking`, 296x52, y relativo
ao Play = 148, sem node). Em 360x640 com safe cheia o Play fica em y 272 (`scripts/MenuLayout.gd:41`), entao o botao ocupa
(32, 420, 296, 52). Nenhuma outra posicao do menu muda: o slot ja esta entre `Opcoes` e o slot de remover anuncios. A ordem
de foco do menu passa a `Modo`, `Play`, `Opcoes`, `Ranking` (cima para baixo).

```
Menu --Ranking--------------> Ranking --apelido--> Dialogo de apelido
 |  ^                            |  ^                    |
 |  +------ Voltar --------------+  +---- Cancelar/OK ---+
 |
 +--Play--> Partida --derrota--> Overlay de derrota
 |                                 |- Jogar de novo --> Partida nova
 |                                 |- Ver ranking ----> Ranking (Voltar: Menu)
 |                                 '- Menu ------------> Menu
 |
 +--Opcoes--> Opcoes --Privacidade--> Privacidade --Apelido---------> Dialogo de apelido
 (ou Pausa)    |  ^                      |  |  '--Apagar meus dados--> Dialogo de apagar (2 passos)
               |  '------- Voltar -------'  '--Ver politica---------> navegador do aparelho
               '-- Voltar --> origem das Opcoes (menu ou pausa)
```

Vale a tabela, nao o desenho.

| Origem | Gatilho | Destino | Estado inicial | Retorno |
| --- | --- | --- | --- | --- |
| Menu | botao `Ranking` (slot do menu) | Tela de ranking (secao 4) | modo selecionado no menu, escopo `Geral`; no Zen abre em `Zen sem ranking` (5.6), sem pedido e sem abrir o dialogo de apelido (6.1); fora do Zen, sem apelido, abre o dialogo da secao 6 (5.9) | `Voltar` ou `pause` (Esc): menu, com o mesmo modo selecionado |
| Overlay de derrota (secao 7) | `Ver ranking` | Tela de ranking | modo da partida, escopo `Hoje`; Diario: `Hoje` desabilitado e escolhido | `Voltar` ou `pause`: menu (a Stage ja foi recarregada para abrir o ranking) |
| Overlay de derrota | `Jogar de novo` | Partida nova no mesmo modo | partida em andamento; oculto no Diario | n/a (pausa e derrota como hoje) |
| Overlay de derrota | `Menu` ou `pause` | Menu | menu com o card Last/Best | n/a |
| Tela de ranking | botao de apelido | Dialogo de apelido (secao 6) | campo vazio ou com o apelido atual | `Cancelar`, `OK` ou `pause`: tela de ranking, no mesmo estado |
| Menu ou pausa | botao `Opcoes` | Opcoes | como hoje, com o botao novo `Privacidade` (8.1) | `Voltar`: tela de origem |
| Opcoes | botao `Privacidade` | Subtela Privacidade (8.3) | foco em `Apelido` | `Voltar` ou `pause`: Opcoes |
| Privacidade | `Apelido` | Dialogo de apelido | igual ao da tela de ranking | `Cancelar`, `OK` ou `pause`: Privacidade |
| Privacidade | `Ver politica` | navegador do aparelho (`OS.shell_open`) | o jogo segue aberto por baixo | o jogador volta ao jogo: Privacidade |
| Privacidade | `Apagar meus dados` | Dialogo de apagar, passo 1 (8.4) | foco em `Cancelar` | `Cancelar`, `OK` ou `pause`: Privacidade |

- **Retorno do ranking vindo da derrota:** o ranking nao tem como saber de onde veio para voltar a um overlay que nao existe
  mais (a Stage e recarregada quando o overlay fecha). Por isso os dois caminhos voltam ao menu, e o `Voltar` nunca espera
  rede (secao 5.1).
- **Modo do seletor:** o seletor de modo da tela de ranking e local da tela. Trocar de modo ali nao muda o modo escolhido no
  menu (`proposta`; manter o modo do menu evita que ver outro ranking troque a partida seguinte sem o jogador perceber).
- **Zen:** o botao do menu fica visivel e habilitado no Zen (Decisao 2); o overlay de derrota nao existe no Zen (secao 7.1).
- **Opcoes na pausa:** `Privacidade` e seus dialogos rodam com a arvore pausada, como as Opcoes (secao 8.2); sair delas
  devolve a pausa como esta hoje.

## 10. Impacto nas features seguintes

O que cada implementacao herda deste handoff, por tema. Nenhum tema aqui mexe em decisao: onde falta valor, vale o
`token ausente` da secao citada, que a implementacao mede ou fixa.

- **Integracao e envio.** A politica de envio e por recorde do periodo (Decisao 4) e e pre-condicao desta feature: envia a
  partida que bate o melhor local de hoje, da semana ou geral do modo, e no Diario a primeira partida do dia. Isso exige
  guardar no aparelho, por modo, o melhor de hoje e o melhor da semana alem do recorde geral que o `BestScoreStore` ja guarda;
  o formato e a virada de dia e de semana (dia UTC, secao 5.8) sao da implementacao. O envio vive num servico que sobrevive a
  recarga da cena (secao 7.1). `token ausente` a fixar aqui: dono do envio e da fila, existencia e regra da fila de envio
  (7.4), prazo maximo do pedido (5.2), contrato do servidor para apagar dados (8.5), motivo tecnico no logger (5.4),
  conjunto de caracteres aceito no apelido (6.2). Limite de taxa e plausibilidade da pontuacao sao do servidor; o cliente
  nunca reenvia a mesma partida.
- **Apelido.** Dialogo da secao 6 (retangulos, estados, teclado virtual, foco) e linha `Definir apelido`/`Apelido: <nome>`
  em dois lugares (tela de ranking e Privacidade). Offline pede conexao e nao guarda para depois (6.4). `token ausente` a
  medir: pilula de 144x52 (6.2), altura real do teclado e comportamento na versao web (6.3), mapeamento da
  acao `pause` com o foco no campo (6.5), camada do dialogo (6.2). A validacao do cliente e so UX: o servidor e a fonte de
  verdade e deve normalizar Unicode e recusar caractere de controle e de direcao de texto (bidi).
- **Tela de ranking.** Secoes 4 e 5: seletores de modo e escopo, lista rolavel do top 20, rodape fixo, os estados de
  conteudo (5.2 a 5.9) e botao do menu no slot reservado (secao 9). `token ausente` a medir: largura de glifo m5x7 em 32 e 64 px (1),
  glifo `#` (4.4), limiar de arrasto e inercia, barra de rolagem vertical e moldura de foco da lista (4.4), estado `focus` do
  botao circular, pilula de 96x52 do Voltar, intervalo do ciclo dos pontos e prazo do pedido (5.2), texto do proximo envio em
  hora local (5.8), altura da linha, largura da coluna de posicao e cor de destaque do jogador (1).
- **Derrota.** Overlay da secao 7: o fluxo de derrota deixa de recarregar a cena sozinho e passa a esperar o toque em
  `Jogar de novo`, `Ver ranking` ou `Menu`. Os roteiros de derrota do `game-smoke` e os testes GUT que contam com a recarga
  automatica mudam na mesma feature (secao 7.1). A rede nunca bloqueia (Decisao 7). `token ausente` a fixar: camada do overlay
  (7.5), glifo `#` no resumo (7.4), existencia da fila (7.4).
- **Privacidade.** Botao `Privacidade` nas Opcoes (a ordem de foco ganha um item e o bloco cresce 64 px, 8.1), subtela e
  dialogo de apagar em 2 passos (8.3 a 8.5). O apagar leva so os dados do ranking e o recorde local fica (Decisao 6). `token
  ausente` a fixar: URL da politica de prod e onde a URL por ambiente mora, comportamento de `OS.shell_open` no export web
  (8.3), lista das chaves locais de ranking (8.4), safe area real dos aparelhos alvo para o modo Flick (8.1), camadas da
  subtela e dos dialogos (8.2). O pedido de apagar e autenticado pela sessao do jogador e idempotente (repetir apos erro nao
  falha); a URL da politica e constante `https://` embutida no build por ambiente, nunca lida de arquivo editavel pelo jogador.
- **QA.** Revisao final do epic com o dono no aparelho: legibilidade das linhas e do apelido, toque no campo e no teclado
  virtual (6.3), rolagem da lista, texto do proximo envio em hora local (5.8), frequencia da pergunta de apelido (5.9, 6.1) e
  o modo Flick nas Opcoes em safe area com recorte (8.1). Cada `token ausente` acima que a implementacao nao fechar chega aqui
  como pendencia explicita.
