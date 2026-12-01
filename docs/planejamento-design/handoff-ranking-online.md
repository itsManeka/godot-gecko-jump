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
  pistas, ex. `+ #137 Voce 1.240`, fora da area rolavel (nao rola com a lista). Dentro do top ou sem posicao, a linha nao existe
  e a lista ocupa o espaco dela. O texto de "sem posicao" e da secao 5.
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
| 360x1034 | 1034 | 1000 | 678 | 19 (e 32 px) | 724 | 21 (sem rolagem) |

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
| [ Apelido: Jogador ]                     |  570..622
+------------------------------------------+ y=640
```

Dentro do top, a linha do jogador na lista fica assim, com faixa de fundo atras:

```
| +  #7   Voce                980          |
```

## 5. Estados da tela de ranking

a preencher

## 6. Dialogo de apelido

a preencher

## 7. Resumo do ranking na derrota

a preencher

## 8. Bloco de privacidade nas opcoes

a preencher

## 9. Mapeamento de navegacao

a preencher

## 10. Impacto nas features seguintes

a preencher
