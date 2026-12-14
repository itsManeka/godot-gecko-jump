# Handoff de design: ranking online

> Estado atual: documento de planejamento, sem codigo. Nada deste handoff esta implementado: o HEAD nao tem tela de
> ranking, overlay de derrota nem dialogo de apelido. Onde o texto descreve o alvo, diz "alvo" ou "proposta"; onde
> descreve o repo, a citacao `arquivo:linha` foi lida no HEAD.

Design das telas do ranking online (tela propria, resumo na derrota, dialogo de apelido e bloco de privacidade nas
opcoes), em 360x640 retrato, reusando o kit `assets/ui/` e `scripts/UiHelpers.gd`. Arte provisoria: nenhuma peca nova.
Legibilidade no aparelho e julgada no QA final do epic, nao aqui.

Geometria de cada tela: o yaml da esteira manda (`esteira-sprites/jogos/gecko-jump/telas/<tela>.yaml`). Este doc
nao duplica os numeros; onde cita medida, aponta o yaml ou a constante do codigo.

## 0. Premissas

- **Base:** resolucao logica 360x640, so retrato (`docs/planejamento-design/direcao-de-arte.md:5`;
  `scripts/MenuLayout.gd:3`).
- **Safe area:** toda posicao sai da safe area `safe` recebida pelo layout (`scripts/MenuLayout.gd:4-6`). Nenhum
  elemento usa coordenada fixa de tela.
- **Alvo de toque:** minimo de 48x48 px logicos (`direcao-de-arte.md:401`).
- **Estados de botao:** normal, apertado, desligado e foco (`scripts/UiHelpers.gd:38`, `ESTADOS_BOTAO`;
  `direcao-de-arte.md:399`).
- **Fonte:** Jersey 15 (`scripts/UiHelpers.gd:9`, `FONTE`; tamanho e cor dos estilos vem do `assets/ui/kit/ui.json`,
  lido por `scripts/UiKit.gd`). Tamanhos permitidos so 27, 54 e 81, multiplos inteiros do nativo 27
  (`scripts/UiHelpers.gd:45`, `TAMANHOS_UI`): texto em 27, titulo e botao grande em 54 (`scripts/UiHelpers.gd:47-48`).
  Qualquer outro tamanho esta fora deste handoff.
- **Texto:** literal em portugues sem acento, como os rotulos que ja existem (`"Ja jogado hoje"`,
  `direcao-de-arte.md:90`).
- **Cor:** cor nunca e a unica pista. Toda distincao por cor leva tambem rotulo, forma ou posicao
  (`direcao-de-arte.md:234-246`). Nenhuma cor nova: valor sem origem vira `token ausente: ...`.

## 1. Tokens reutilizados

| Uso | Valor | Origem |
| --- | --- | --- |
| Fonte | `res://fonts/Jersey15-Regular.ttf` | `scripts/UiHelpers.gd:9` |
| Texto (cor) | `#ffffff` | `scripts/UiHelpers.gd:10` |
| Contorno de texto | `#000000` | `scripts/UiHelpers.gd:11` |
| Rotulo de botao | `#fffdf5` (sombra `#3a1f10`, estilo `rotulo` do kit) | `scripts/UiHelpers.gd:256` (`novo_rotulo_botao`) |
| Rotulo de texto sobre a placa | estilo `placa` do kit, sem contorno | `scripts/UiHelpers.gd:277` (`novo_label_placa`) |
| Faixa translucida (nao e veu) | `#000000` a 60% | `UiHelpers.COR_FAIXA` |
| Veu dos overlays modais | `#052018` a 70% | `UiHelpers.COR_VEU` |
| Fundo de tela (pausa e opcoes; a tela de ranking herda como alvo) | `#052018` a 70% | `scripts/UiHelpers.gd:19` |
| Folga entre blocos do menu | 12 px | `scripts/MenuLayout.gd:35` (`FOLGA`) |
| Margem inferior do bloco de base | 8 px | alvo; o codigo nao tem constante de 8 px (base usa `Y_REMOVER`, `scripts/MenuLayout.gd:30`) |
| Moldura de foco do botao | `#f6db61` (amarelo base) e folga do kit | `direcao-de-arte.md:94`; folga em `scripts/UiKit.gd:180` |
| Botao padrao | medida do kit | `scripts/UiHelpers.gd:22` (`BOTAO_TAMANHO`); `scripts/MenuLayout.gd:20` (`RANKING_TAMANHO`); cada tela usa o yaml |
| Botao CTA | medida do kit | `scripts/UiHelpers.gd:23` (`CTA_TAMANHO`) |
| Folga do foco | `folga` da peca `botao` no kit | `scripts/UiKit.gd:180` (`folga`) |
| Icone (mini-icone do trofeu) | `ICONE_TAMANHO` | `scripts/UiHelpers.gd:26`; `assets/ui/kit/ui.json` |
| Botao de pausa | peca circular do kit | `assets/ui/kit/ui.json` (sem constante em `UiHelpers.gd`) |
| Painel: margem horizontal do conteudo | `PAINEL_MARGENS_H` | `scripts/UiHelpers.gd:32` |
| Painel: margem do topo e da base | `PAINEL_TOPO`, `PAINEL_BASE` | `scripts/UiHelpers.gd:33-34` |
| Painel: borda desenhada | `PAINEL_BORDA` | `scripts/UiHelpers.gd:35` |
| Painel 9-slice (margens do `ui.json`) | peca `placa` do kit | `scripts/UiHelpers.gd:88` (`estilo_painel`); `direcao-de-arte.md:401` |
| Retangulo que envolve um bloco de painel | conteudo + margens | `scripts/UiHelpers.gd:249-251` (`rect_painel`) |
| Fonte de texto | 27 | `scripts/UiHelpers.gd:49` (`TAMANHO_TEXTO`) |
| Fonte de titulo e de botao grande | 54 | `scripts/UiHelpers.gd:47-48` (`TAMANHO_TITULO`, `TAMANHO_BOTAO`) |
| Cores das variantes (ancoras de plataforma e gecko) | `#f6db61`, `#79cf5a`, `#5987e9`, `#ec4848` | `direcao-de-arte.md:50-53` |
| Resolucao logica | 360x640 | `scripts/MenuLayout.gd:3`; `direcao-de-arte.md:5` |
| Slot reservado do ranking no menu | medida do `RANKING_TAMANHO` e `Y_RANKING` | `scripts/MenuLayout.gd:20`, `:26` (`Y_RANKING`), `:125-126` (`slot_ranking`) |

### Tokens ausentes

- `token ausente: altura da linha de ranking, valor a fixar na secao 4 (medida do yaml, esteira-sprites/jogos/gecko-jump/telas/ranking.yaml, peca linha)`.
- `token ausente: largura da coluna de posicao, valor a fixar na secao 4 (o texto "#137" precisa caber na linha no estilo de texto do kit)`.
- `token ausente: cor de destaque do jogador (nenhuma cor nova; o destaque usa marcador e rotulo, direcao-de-arte.md:234-246)`.
- `token ausente: largura de glifo da fonte Jersey 15 nos estilos de texto (scripts/UiHelpers.gd:49 e assets/ui/kit/ui.json); medir com FontFile.get_string_size (direcao-de-arte.md:381 e o registro da troca de fonte)`.

## 2. Ancoragem

Simbolos, com `safe` = area segura do layout (`scripts/MenuLayout.gd:44-48`, `play_top`, e `:52-56`, `origem_x`):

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
| topo | `s_top` como base da ancora do logo (`scripts/MenuLayout.gd:70-76`, `logo`) | `y0 = s_top + o`, `o` = offset a partir do topo |
| centro | meio da altura util, como o `play_top` (`scripts/MenuLayout.gd:44`) | `y0 = s_top + floor((U - h) / 2)` |
| base | fim da safe area, como `PLAY_ESPACO_ABAIXO` (`scripts/MenuLayout.gd:40`) | `y0 = safe.end.y - m - h`, `m` = 8 px (alvo, ver secao 1) |

Horizontal, centralizado: `x0 = s_left + floor((W_util - w) / 2)` (`scripts/MenuLayout.gd:52-56`, `origem_x`).

## 3. Decisoes do dono

Fechadas em 2026-12-01. Sao requisito, nao sugestao.

- **Decisao 1 (onde o ranking aparece):** menu e derrota. Um botao no slot reservado do menu (`scripts/MenuLayout.gd:125-126`,
   `slot_ranking`) abre a tela propria. A derrota mostra um resumo (posicao no modo e estado do envio) com atalho para a tela.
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

- **Fundo e painel:** fundo `COR_FUNDO_TELA` (`scripts/UiHelpers.gd:19`) e painel 9-slice do kit
  (`scripts/UiHelpers.gd:88`) que ocupa a safe area inteira: `rect_painel` (`scripts/UiHelpers.gd:249-251`) sobre o
  conteudo, com `x_c = origem_x(...)` (`scripts/MenuLayout.gd:52-56`), `PAINEL_TOPO` e `PAINEL_BASE` (`scripts/UiHelpers.gd:33-34`).
  A largura de conteudo e a das telas Modos e Opcoes; a tela Modos hoje centra o bloco em 360 de largura
  (`LARGURA`, `scenes/ModosScreen.gd:23`) e o layout vem de `esteira-sprites/jogos/gecko-jump/telas/modos.yaml`.
- **Modos do seletor:** a lista do registro sem o modo de teste, na ordem Classico, Puro, Tempo, Zen, Diario
  (`scripts/GameModes.gd:98`, `GameModes.lista(false)`). O rotulo e o `nome` curto de cada modo (`scripts/GameModes.gd:29`,
  `:42`, `:55`, `:68`, `:82`), nunca o rotulo longo "Contra o tempo".
- **Seletor de modo:** setas de 48x48 (peca `botao` do kit com o icone `seta_esq`/`seta_dir`, `scenes/ModosScreen.gd:143-144`;
  medida no yaml `esteira-sprites/jogos/gecko-jump/telas/modos.yaml`) e os rotulos em volta de uma pilula com o nome.
  Toque na seta, na pilula (avanca) ou `ui_left`/`ui_right` com a pilula focada ciclam pelo registro
  (`scripts/GameModes.gd:145`; `scenes/ModosScreen.gd:364-374`). O ciclo e circular. As setas nao tem estado de foco: so a
  pilula entra na ordem de foco (`token ausente: estado foco da seta de 48x48; scripts/UiHelpers.gd:38 (ESTADOS_BOTAO)
  lista normal, apertado, desligado e foco; confirmar no ui.json se a seta tem peca de foco`).
- **Seletor de escopo (Decisao 2):** tres botoes, `Geral`, `Semana` e `Hoje` (`all`, `weekly`, `daily`). O escolhido
  usa a pele `apertado` do botao (`scripts/UiHelpers.gd:38`) e leva a marca abaixo dele (a marca atual do carrossel e o
  quadro 1 do icone `marca` do kit, `scenes/ModosScreen.gd:487`): duas pistas de forma, nenhuma de cor
  (`direcao-de-arte.md:234-246`). Escopo inicial pelo menu: `Geral`. Trocar de modo mantem o ultimo escopo escolhido.
- **Escopo no Diario (Decisao 2):** o seletor **desabilita**, nao some, para a linha nao se mexer. `Hoje` fica escolhido (pele
  `apertado` e marca); `Geral` e `Semana` usam a pele `desligado` (`direcao-de-arte.md:399`). Os tres saem da ordem de foco e
  ignoram toque. Ao voltar para Classico, Puro ou Tempo, o seletor volta ao escopo que estava antes do Diario. No Zen os
  tres ficam `desligado`, sem marca; o resto da tela e a secao 5.
- **Linha da lista:** altura e largura da peca `linha` no `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (medida do
  yaml, nao duplicada aqui), fonte 27 (`scripts/UiHelpers.gd:49`), texto `COR_TEXTO` com contorno (`scripts/UiHelpers.gd:10-11`).
  Linha nao e alvo de toque: o minimo de 48x48 (`direcao-de-arte.md:401`) vale so para botoes. Colunas, em x relativo ao conteudo:

| Coluna | Largura e x | Alinhamento | Texto |
| --- | --- | --- | --- |
| Marcador do jogador | coluna 0 | esquerda | `+` so na linha do jogador; vazio nas demais |
| Posicao | coluna de posicao | esquerda | `#1` a `#20` na lista; `#137`, `#1000` no rodape |
| Apelido | coluna de apelido | esquerda | apelido; vazio no servidor = `Jogador` (Decisao 3); na linha do jogador, `Voce` |
| Pontos | coluna de pontos | direita | pontos com `.` de milhar, ex. `1.240` |
| Calha da barra de rolagem | calha | n/a | barra de rolagem (secao 4.4) |

As colunas e seus x sao medidos no `ranking.yaml` (estilos `placa_esq` e `placa`).

- **Apelido longo:** corte de nome longo pela medida do estilo de texto (`placa_esq`); `token ausente: limite de corte, a
  medir com a fonte Jersey 15 (secao 1)`.
- **Destaque do jogador dentro do top (Decisao 5):** tres pistas que nao dependem de cor: o rotulo `Voce` no lugar do apelido,
  o marcador `+` na coluna 0 e a faixa de fundo da peca `linha` em estado `foco` (`esteira-sprites/jogos/gecko-jump/telas/ranking.yaml`,
  `estado: foco`) com `COR_FAIXA` atras da linha.
  Cor nunca e a unica pista (`direcao-de-arte.md:234-246`). O apelido proprio continua visivel no botao de apelido (4.3).
- **Rodape fixo (Decisao 5):** quando o jogador esta fora do top 20, uma linha extra, mesmas colunas e mesmas tres
  pistas, ex. `+ #137 Voce 1.240`, fora da area rolavel (nao rola com a lista). Dentro do top a linha do jogador e a da
  propria lista e o retangulo do rodape fica livre (a lista ocupa o espaco dele). Sem posicao, o retangulo do rodape leva o
  aviso `Sem posicao ainda` e a lista mantem a altura com rodape (secao 5.7).
- **Botao de apelido (Decisao 3):** botao padrao na base da tela. Sem apelido definido: rotulo
  `Definir apelido`. Com apelido: `Apelido: <nome>`, com nome acima de 10 caracteres cortado nos 7 primeiros e `...`.
  Toque abre o dialogo da secao 6.
- **Voltar:** icone-fechar do `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (medida do yaml), no lugar do botao
  de texto antigo. A acao `pause` tambem aciona o Voltar (como na tela Modos, `scenes/ModosScreen.gd:375`). Nunca fica
  `desligado`, em nenhum estado de rede.

### 4.2 Retangulos em 360x640

Geometria da tela: `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (cabeca, seletor, abas, lista `linha`,
rodape, botao de apelido e icone-fechar). Os retangulos nao sao duplicados aqui.

Formula, com safe area `s_top`, `U` e a ancora de conteudo: a cabeca fica na classe topo (secao 2), o rodape e o botao
de apelido na classe base (secao 2). Folga entre blocos e a do `scripts/MenuLayout.gd:35` (`FOLGA`). Tamanhos de
botao e foco: `scripts/UiHelpers.gd:22` (`BOTAO_TAMANHO`) e `scripts/UiKit.gd:180` (`folga`), sempre que o yaml nao
desenhar a peca.

Sobreposicao e vaos entre blocos: conferidos pelo yaml (`ranking.yaml`), nao aqui.

### 4.3 Area rolavel em 360x640 e 360x800+

A lista e a area `linha` do `ranking.yaml`: altura da peca `linha` e passo entre linhas vem do yaml (nao do handoff).
A lista comeca abaixo da cabeca e termina acima do rodape; a area util e `U` (secao 2). Linhas inteiras visiveis =
altura da area da lista dividida pelo passo do yaml.

- **Top 20:** 20 linhas do passo do yaml. Deslocamento maximo = altura total das 20 linhas menos a area visivel. A ultima
  linha sempre chega ao fim da area, acima do rodape, porque o rodape fica fora do retangulo da lista: rolar nunca corta
  o rodape nem esconde o `#20`. Menos de 20 scores: sem rolagem se couber.
- **Piso:** com `U` menor que 640 (safe area com recorte), a lista encolhe junto com a safe area. Abaixo do piso de
  linhas que cabem com rodape, o rodape deve ser dispensado. Celular em retrato pequeno de 360x640 com safe cheia nao
  chega nesse piso.

### 4.4 Rolagem, foco e teclado

- **Rolagem por toque:** arrasto vertical dentro do retangulo da lista move o conteudo junto com o dedo, sem inercia
  (`token ausente: limiar de arrasto vertical e inercia; o carrossel usa LIMIAR_ARRASTO so no horizontal,
  scenes/ModosScreen.gd:58; quem mede e a feature de implementacao`). Toque curto numa linha nao faz nada.
- **Barra de rolagem:** barra estreita de `COR_TEXTO`, na calha da lista, altura proporcional a area visivel dividida
  pelo total; so aparece se ha o que rolar (`token ausente: o kit nao tem peca de rolagem vertical, assets/ui so tem o
  trilho horizontal, scripts/UiHelpers.gd:24 (TRILHO_TAMANHO)`). Alem de mostrar a posicao, avisa que a lista rola quando
  a ultima linha visivel cabe quase inteira.
- **Ordem de foco (cima para baixo):** Voltar, pilula do modo, `Geral`, `Semana`, `Hoje` (os tres saem no Diario e no Zen),
  lista, botao de apelido. `ui_up`/`ui_down` movem entre elas; `ui_left`/`ui_right` ciclam o modo na pilula e andam entre os
  escopos no seletor; `ui_accept` escolhe o escopo, abre o apelido ou aciona o Voltar. Foco inicial: Voltar.
- **Foco visual:** botoes e pilula com a moldura amarela de foco do kit (folga em `scripts/UiKit.gd:180`) e o prefixo
  `"> "` no rotulo (`direcao-de-arte.md:399`). Prefixo no escopo: `> Semana`; `token ausente: largura do rotulo com prefixo
  na fonte Jersey 15 (secao 1), a medir; se nao couber, usar so a moldura`.
- **Foco da lista:** a lista recebe foco; `ui_up`/`ui_down` rolam 1 linha; no limite, o foco passa para o vizinho. O foco
  aparece como a barra de rolagem larga no lugar da estreita (`token ausente: moldura de foco retangular para a lista; o
  kit so tem a pilula de botao, scripts/UiKit.gd:180`).
- **Glifos:** `#`, `+` e `.` sao usados nos numeros e no marcador. A cobertura do glifo `#` na Jersey 15 e
  `token ausente: conferir na implementacao com FontFile.get_string_size (secao 1); se faltar, usar "No" no lugar do "#"
  nos tres textos de posicao`.

### 4.5 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao; lista em 360x640 com rodape, jogador na posicao `#137`.

```
+------------------------------------------+ y=0
| [ Voltar ]     R a n k i n g             |  titulo
|                                          |
| (<)  [    > Classico     ]  (>)          |  modo (foco)
|                                          |
| [ Geral ] [ Semana ] [ Hoje ]            |  escopo
|              ==                          |  marca do escolhido
|                                          |
| #1    Fulano            2.480            |  lista rolavel
| #2    Jogador           2.310            |
| #3    Ana               2.100            |
| ...                                    | |  barra de rolagem
| #9    Beto              1.610            |
| #10   Duda              1.480            |
|                                          |
| + #137 Voce             1.240            |  rodape fixo
|                                          |
| [ Definir apelido ]                      |  botao de apelido
+------------------------------------------+ y=640
```

Dentro do top, a linha do jogador na lista fica assim, com faixa de fundo atras:

```
| +  #7   Voce                980          |
```

## 5. Estados da tela de ranking

Alvo: o HEAD nao tem a tela, logo nao tem estes estados. Todos reusam a geometria e os nomes da secao 4.2 (Voltar,
Titulo, Seta de modo, Pilula do modo, Escopo `Geral`/`Semana`/`Hoje`, Lista, Rodape do jogador, Botao de apelido): o
que muda entre estados e so o conteudo da **Lista** e a linha do **Rodape do jogador**, ambos com a geometria de
`esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (secao 4.3).

### 5.1 Regras comuns

- **Voltar nunca bloqueia:** o Voltar (e a acao `pause`, secao 4.1) fica habilitado em todos os estados, com ou sem
  rede, durante pedido em andamento ou depois de falha. Toque nele cancela o pedido em voo (se houver) e volta a tela de
  origem (mapeamento na secao 9). Nenhum estado exige resposta do servidor para sair.
- **Seletores de modo e de escopo ficam ativos** em todos os estados, salvo o escopo no Diario e no Zen (secao 4.1). Trocar
  modo ou escopo descarta o estado atual e cai em `Carregando` (5.2), exceto ao trocar para o Zen (5.6), que nao faz
  pedido. Pedido novo cancela o anterior: vale a ultima escolha, e resposta atrasada de uma escolha antiga e ignorada.
- **Botao de apelido** (secao 4.1) fica visivel e habilitado em todos os estados; a ausencia de rede so se manifesta no
  dialogo (secao 6).
- **Mensagens de estado:** texto `COR_TEXTO` com contorno (`scripts/UiHelpers.gd:10-11`), fonte 27
  (`scripts/UiHelpers.gd:49`), centrado na largura da lista. A altura de linha de mensagem e a do estilo de texto do
  `ranking.yaml`. Limite de caracteres por linha: `token ausente: a medir na fonte Jersey 15 (secao 1)`. Sem cor nova nem
  peca de arte nova: a distincao entre estados e o texto e a posicao, nunca a cor (`direcao-de-arte.md:234-246`).
- **Rodape do jogador:** nos estados 5.2 a 5.6 nao ha linha de jogador (a lista ocupa a area toda, ver 4.3). Em 5.7 o
  retangulo do rodape leva o aviso de "sem posicao". O pedido da lista traz tambem a posicao do jogador, entao nenhum
  estado mostra a lista de um modo com a posicao de outro.
- **Posicao dos blocos de mensagem:** os blocos de mensagem (linha 1, linha 2 e botao) ficam numa posicao relativa ao
  topo da Lista, com folga de 12 px entre blocos (`scripts/MenuLayout.gd:35`). A geometria exata nao esta no yaml
  (`token ausente: estados 5.2 a 5.5 nao tem tela no yaml da esteira; medir na feature de implementacao`).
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
  que a tela esta viva, sem peca nova (`token ausente: intervalo do ciclo dos pontos; scripts/UiHelpers.gd nao define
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

- **Texto literal:** `Sem conexao` (linha 1), `Confira sua internet.` (linha 2). Botao padrao (`scripts/UiHelpers.gd:22`)
  com rotulo `Tentar de novo`.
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
|  [ Geral ] [ Semana ] [ Hoje ]           |  tres desligado, sem marca
|                                          |
|           Zen nao tem ranking            |  +12
|         Sem recorde, sem pressa.         |  +46
```

- **Texto literal:** `Zen nao tem ranking` (linha 1), `Sem recorde, sem pressa.` (linha 2).
- **Escopo:** `Geral`, `Semana` e `Hoje` com a pele `desligado`, sem marca, fora da ordem de foco (secao 4.1).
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
|   Sem posicao ainda                      |  aviso (sem faixa, sem "+")
|                                          |
| [ Definir apelido ]                      |
```

- **Texto literal:** `Sem posicao ainda`, alinhado a esquerda na coluna de posicao, sem o marcador `+`, sem
  `Voce` e sem a faixa de fundo: aquelas tres pistas pertencem so a linha real do jogador (secao 4.1), entao o aviso nao se
  confunde com uma posicao.
- **Geometria:** o aviso usa o retangulo do Rodape do jogador de `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml`
  (peca `linha`); a lista mantem a altura da secao 4.3. A regra de 4.1 de que a lista ocupa o espaco do rodape vale
  quando o jogador esta dentro do top; neste estado o retangulo fica reservado ao aviso.
- **Acao:** nenhuma. Seletores, rolagem, apelido e Voltar normais.

### 5.8 Diario: ja enviado hoje

Quando: modo Diario, escopo `Hoje` (unico do modo, secao 4.1) e a tentativa do dia ja foi enviada. O Diario aceita um
envio por dia e dia UTC (`scripts/GameModes.gd:76-84`; o aparelho ja guarda se a tentativa do dia foi gasta e o
resultado dele, `scripts/DesafioDiarioStore.gd:40`). A tela mostra o aviso sobre a lista do dia, com a posicao e
o resultado do jogador pelas regras de 4.1.

```
|  [ Geral ] [ Semana ] [ Hoje ]           |  Geral e Semana desligado
|                                          |
|            Ja enviado hoje               |  faixa de aviso
|         Proximo envio: amanha            |
|                                          |
| #1    Fulano            2.480            |  lista
| ...                                      |
| + #12 Voce              1.240            |  resultado e posicao do dia
```

- **Texto literal:** `Ja enviado hoje` (linha 1), `Proximo envio: amanha` (linha 2), centrados.
- **Resultado e posicao do dia:** vem da linha do jogador (destacada no top ou no rodape fixo, secao 4.1), por exemplo
  `+ #12 Voce 1.240`; a faixa de aviso nao repete o numero.
- **Geometria:** faixa de aviso acima da lista; a lista desce para depois da faixa. A faixa e a area de texto do
  `ranking.yaml` (peca `linha`, passo do yaml). O rodape nao muda.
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

- **Texto literal:** rotulo `Definir apelido` no botao de apelido (secao 4.1). Linhas de outros jogadores sem apelido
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
(Esc) age como Cancelar (`scenes/PauseOverlay.gd:10-11`, `:352-364`).

### 6.1 Quando abre e o que Cancelar faz

- **Ao entrar na tela de ranking sem apelido definido** (Decisao 3): abre sobre o estado em andamento (secao 5.9), sem esperar
  o carregamento. Nunca abre na primeira partida nem na derrota. `proposta`: no modo Zen (secao 5.6) a tela nao abre o
  dialogo sozinha, porque ali nao ha ranking para mostrar o apelido; o botao de apelido segue disponivel.
- **Botao de apelido da tela de ranking** (secao 4.1): abre a qualquer momento, sem e com apelido.
- **Linha de apelido nas opcoes** (secao 8): abre por cima da tela de Opcoes. Como a Opcoes abre na pausa, o dialogo tambem
  roda com a arvore pausada, como o `PauseOverlay` (`scenes/PauseOverlay.gd:88`, `process_mode`).
- **Cancelar** (e `pause`/Esc): fecha o dialogo sem gravar nada, em qualquer estado, inclusive durante `Verificando...` (o
  pedido em voo e cancelado; resposta atrasada e ignorada, como na secao 5.1). A tela de ranking continua visivel e usavel,
  com o apelido que ja existia (`Jogador` se nunca definiu). Quando abriu por entrada sem apelido, o dialogo pergunta de novo
  na proxima entrada no ranking, ate o jogador definir (`proposta`; frequencia diferente e decisao do dono). Nunca ha
  pergunta repetida na mesma visita. Nenhum estado desabilita o Cancelar.
- **Editando:** com apelido definido, o campo ja vem com o apelido atual.

### 6.2 Retangulos em 360x640

Fundo `COR_VEU` (`scripts/UiHelpers.gd:14`), cobrindo a altura visivel por cima da tela de ranking, cujo fundo e
`COR_FUNDO_TELA` (`scripts/UiHelpers.gd:19`). Painel 9-slice do kit (`scripts/UiHelpers.gd:88`) por `rect_painel`
(`scripts/UiHelpers.gd:249-251`) sobre o conteudo, com `x = origem_x(...)` (`scripts/MenuLayout.gd:52-56`). Sem teclado,
classe centro (secao 2). Geometria do dialogo: `esteira-sprites/jogos/gecko-jump/telas/apelido.yaml` (placa, titulo,
dica, campo, mensagem e botoes); o yaml manda, nao ha numero duplicado aqui.

| Elemento | Origem |
| --- | --- |
| Fundo | `UiHelpers.COR_VEU`; `scenes/PauseOverlay.gd:27` (`COR_FUNDO`) |
| Painel | `scripts/UiHelpers.gd:249-251` (`rect_painel`); peca `placa` do `apelido.yaml` |
| Titulo `Seu apelido` | estilo `titulo_placa`; `apelido.yaml` |
| Dica `3 a 24 caracteres` | `apelido.yaml` (texto `placa_esq`) |
| Contador `12/24` | `apelido.yaml`; alinhado a direita |
| Campo de texto | peca `campo` do `apelido.yaml`; `scripts/UiHelpers.gd:93` (`estilo_campo`) |
| Mensagem de estado | `apelido.yaml` (linha de dica) |
| Salvar e Cancelar | `apelido.yaml` (peca `cta` e `botao`); `scripts/UiHelpers.gd:83` e `:78` |

Vaos entre blocos e a moldura de foco (folga do kit, `scripts/UiKit.gd:180`) cabem nas folgas do yaml. Os dois botoes
e o campo ficam acima de 48x48 (`direcao-de-arte.md:401`).

- **Contador:** `<n>/<24>`, `n` = caracteres digitados, contado sem espacos nas pontas (`proposta`). O glifo "/" tem de
  estar na cobertura da Jersey 15 (`token ausente: conferir, secao 1`).
- **Texto longo no campo:** o campo rola na horizontal e mantem o cursor visivel; o contador mostra o total
  (`token ausente: largura de glifo da Jersey 15, secao 1; quem mede e a feature de implementacao`).
- **Caracteres aceitos:** `token ausente: conjunto de caracteres que o servidor aceita; so se sabe que o apelido tem de 3 a
  24 e que palavrao e recusado. Conferir no contrato do servidor antes de filtrar no cliente`.
- **Camada:** acima da tela que abriu o dialogo (`token ausente: camada do dialogo; o PauseOverlay usa 10,
  scenes/PauseOverlay.gd:47 (CAMADA); fixar na feature de implementacao`).

### 6.3 Teclado virtual

No celular, tocar no campo abre o teclado do aparelho, que cobre a parte de baixo da tela. No desktop nao ha teclado virtual.
Com o teclado aberto o dialogo muda de disposicao:

- **Some o titulo** (o campo e a dica ja dizem o que fazer) e o bloco sobe, classe topo (secao 2). A disposicao com
  teclado e a do `apelido.yaml` (`token ausente: variante do yaml para teclado aberto; a feature de implementacao define
  se o yaml ganha estado proprio ou se o codigo reposiciona o bloco`).
- **Altura do teclado:** `token ausente: altura real do teclado virtual e o evento de abertura e fechamento
  (conferir DisplayServer na versao do projeto); a altura K nao esta medida`. `token ausente: comportamento do teclado na
  versao web aberta no celular (itch.io); conferir se o campo recebe o teclado do aparelho`. O dialogo nao abre o teclado
  sozinho: o campo recebe o foco, mas o teclado abre no toque, e a disposicao troca quando ele abre ou fecha.
- **[MANUAL]** legibilidade e toque do campo no aparelho (tamanho do campo, caracteres visiveis, cursor, teclado cobrindo
  ou nao): so o dono julga, no QA final do epic.

### 6.4 Estados

Cancelar fica habilitado em todos os estados. A mensagem usa fonte 27 com contorno, centralizada, e nunca depende de
cor (`direcao-de-arte.md:234-246`): o estado e dito por texto e pela pele `desligado` do botao. Ordem de precedencia:
validando, sucesso, recusado (ate o texto mudar), offline e erro de servidor (ate a proxima tentativa), igual ao atual,
depois o estado pelo tamanho do texto.

| Estado | Quando | Mensagem literal | Salvar | Campo |
| --- | --- | --- | --- | --- |
| Vazio | nenhum caractere | `Digite seu apelido.` | `desligado` | editavel |
| Curto | 1 ou 2 caracteres | `Minimo de 3 caracteres.` | `desligado` | editavel |
| Valido | 3 a 23 caracteres | nenhuma | normal | editavel |
| No limite | 24 caracteres; texto colado maior e cortado nos 24 | `Maximo de 24 caracteres.` | normal | editavel, nao aceita o 25o |
| Igual ao atual | so ao editar, texto igual ao apelido salvo | `Esse ja e seu apelido.` | `desligado` | editavel |
| Validando | depois de Salvar, ate a resposta | `Verificando...` | `desligado` | `desligado` |
| Recusado | o servidor recusou (palavrao) | `Apelido nao permitido.` e `Escolha outro.` | `desligado` ate o texto mudar | editavel, foco volta ao campo, texto mantido |
| Offline | sem rede ou prazo do pedido estourado | `Sem conexao.` e `Conecte e salve de novo.` | normal | editavel, texto mantido |
| Erro de servidor | resposta de falha ou ilegivel | `Servidor com problema` e `Tente em instantes.` | normal | editavel, texto mantido |
| Sucesso | o servidor aceitou | `Apelido salvo!` | trocado por `OK` (mesmo lugar dos botoes) | `desligado`, mostra o apelido salvo |

- **Validando:** os pontos ciclam como em `Carregando...` (secao 5.2). Prazo maximo do pedido: o mesmo da secao 5.2 (`token
  ausente: prazo, proposta de 10 s a fechar na feature de implementacao`); passado o prazo vale Offline. O foco passa para
  Cancelar, que cancela o pedido.
- **Recusado:** a mensagem some quando o texto muda, e o estado volta a ser o do tamanho do texto. Salvar fica `desligado` ate la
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
  `desligado` sai da ordem (como o escopo na secao 4.1); `ui_left` e `ui_right` andam entre Salvar e Cancelar. Foco inicial: o
  campo. Em Sucesso a ordem e so `OK`.
- **Foco visual:** moldura amarela de foco do kit (folga em `scripts/UiKit.gd:180`) no botao ou campo focado e prefixo `"> "`
  no rotulo dos botoes, como o `PauseOverlay` (`scenes/PauseOverlay.gd:406`). A largura do rotulo com prefixo e
  `token ausente: medir na Jersey 15 (secao 1); se nao couber, tirar o prefixo e ficar so com a moldura`.
- **Teclas:** `ui_accept` no campo (Enter, ou o `OK` do teclado virtual) aciona Salvar quando habilitado; nos botoes aciona o
  proprio botao. Esc (`pause`) = Cancelar. Cuidado: o `PauseOverlay` documenta a tecla P como a acao `pause`
  (`scenes/PauseOverlay.gd:11`); com o foco no campo, a letra P deve entrar no texto e nao cancelar (`token ausente:
  mapeamento da acao pause no project.godot, nao lido; conferir na implementacao e, se P estiver mapeada, ignorar a acao
  pause quando o foco estiver no campo, so o Esc cancela`).
- **Toque:** toque no campo foca e abre o teclado; toque no fundo fora do painel nao fecha o dialogo (`scenes/PauseOverlay.gd:10`);
  botao aciona ao soltar com o dedo dentro do retangulo (`scenes/PauseOverlay.gd:352-364`).

### 6.6 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao. Sem teclado, em 360x640, estado Valido com o foco no campo:

```
+------------------------------------------+ y=0
| (tela de ranking, escurecida)            |
|  +------------------------------------+  |
|  |          S e u  a p e l i d o      |  |
|  |                                    |  |
|  |  3 a 24 caracteres           6/24  |  |
|  |  [> Fulano                       ] |  |  campo (foco)
|  |                                    |  |  mensagem (vazia)
|  |                                    |  |
|  |  [   Salvar   ]  [   Cancelar   ]  |  |
|  +------------------------------------+  |
+------------------------------------------+ y=640
```

Com o teclado virtual aberto (titulo some, bloco no topo), estado Recusado:

```
+------------------------------------------+ y=0
|  +------------------------------------+  |
|  |  3 a 24 caracteres           7/24  |  |
|  |  [> Xxxxxxx                      ] |  |
|  |       Apelido nao permitido.       |  |
|  |         Escolha outro.             |  |
|  |  [ Salvar (off) ] [  Cancelar  ]   |  |
|  +------------------------------------+  |
|                                          |
|        (teclado virtual, y >= 340)       |
+------------------------------------------+
```

## 7. Resumo do ranking na derrota

Alvo: o HEAD nao tem este overlay (Decisao 7). Hoje a derrota termina assim: `Stage._encerrar_partida`
(`scenes/Stage.gd:1318`) chama `Player.lose_game` (`scenes/Player.gd:397`, so toca a animacao `lose`), publica `lost` e
toca `lose_animation` (`scenes/Stage.gd:1339`); ao fim dela a derrota nao recarrega a cena sozinha (method track no fim
de `lose_animation`, `_on_animacao_derrota_terminou`, `scenes/Stage.gd:1515`). Nenhum botao, texto de ranking nem espera
de toque existe nesse trecho.

### 7.1 Onde entra no fluxo e o que muda

- **Entrada (alvo):** o overlay abre quando a animacao de derrota termina (`scenes/Stage.gd:1515`, `_abrir_derrota_overlay`
  em `scenes/Stage.gd:1523`). A recarga automatica deixa de existir: a Stage so recarrega quando o jogador toca em
  `Jogar de novo` ou `Menu`. O estado publicado segue `lost` enquanto o overlay esta aberto.
- **Quando aparece:** em todo encerramento por `_encerrar_partida` (queda sem Segunda chance e fim por regra, como o
  tempo zerado do Contra o tempo), nos modos Classico, Puro, Tempo e Diario.
- **Zen: sem overlay.** O Zen nao tem derrota: ao cair, a regra reposiciona o gecko (`scenes/Stage.gd:1197`,
  `scripts/GameModes.gd:63-70`) e a partida so acaba pela pausa (`Sair`, sem recorde e sem ranking). Nao ha resumo, nem
  overlay, nem caminho novo no Zen; a tela de ranking no Zen e o estado 5.6.
- **Fluxo de derrota muda:** hoje a recarga e automatica, no alvo ela espera o toque. Os roteiros de derrota do
  `game-smoke` (`test/smoke/*.smoke.json` que esperam `lost` e a volta ao menu: fluxo, Contra o tempo) e os testes GUT
  que contam com a recarga automatica precisam ser ajustados na implementacao: depois de `lost`, o roteiro toca `Menu`
  (ou `Jogar de novo`) antes de esperar o menu. O seam de teste de recarga da Stage (`recarregar_cena`, Callable em
  `scenes/Stage.gd:69`, usado em `scenes/Stage.gd:960`; o reload real e `_recarregar_cena_real`, `scenes/Stage.gd:1509`)
  segue valendo para os dois botoes.
- **O envio nao pertence ao overlay.** O pedido de envio vive fora da Stage (a Stage e recarregada); o overlay so observa
  o estado e fecha sem cancelar nada. Sair pelo `Menu`, por `Jogar de novo` ou por `Ver ranking` nunca perde o envio em voo
  (`token ausente: dono do envio e da fila, a fixar na feature de envio; o overlay depende de um servico que sobreviva a
  recarga da cena`).

### 7.2 Regras do overlay

- **A rede nunca bloqueia (Decisao 7):** `Jogar de novo`, `Ver ranking` e `Menu` ficam habilitados em todos os estados de
  rede (enviando, fila, descartado, sem conexao, erro de servidor). Nenhum botao espera o envio e nao existe timeout
  escondido: o overlay fica aberto ate o toque do jogador, sem fechar sozinho.
- **Padrao de overlay do kit** (como o `PauseOverlay`, `scenes/PauseOverlay.gd:10-11`): fundo `COR_VEU`
  (`UiHelpers`), painel 9-slice do kit por `rect_painel` (`scripts/UiHelpers.gd:88`, `:249-251`), todo toque
  consumido, toque no fundo nao fecha, botao aciona ao soltar com o dedo dentro do retangulo. A acao `pause` (Esc) aciona
  `Menu`.
- **Saidas:** `Jogar de novo` recarrega a Stage no mesmo modo e inicia a partida (proposta: o mesmo caminho do `Reiniciar` da
  pausa, `scenes/PauseOverlay.gd:21-23`); `Menu` recarrega a Stage e cai no menu, como a derrota de hoje; `Ver ranking` abre a
  tela de ranking (secao 4) no modo da partida, escopo `Hoje`, e o retorno dela e o menu (secao 9).
- **Diario:** a tentativa do dia ja foi gasta e o Play do menu vira `Ja jogado hoje` (`direcao-de-arte.md:90`; pausa sem
  `Reiniciar`), entao `Jogar de novo` nao existe: o botao fica oculto e nao ocupa lugar, foco nem toque (a regra do
  `PauseOverlay` para botao oculto). Sobram `Ver ranking` e `Menu`.
- **Escopo `Hoje` do atalho:** toda partida enviada bate o melhor de hoje, da semana ou geral (Decisao 4), e o melhor de hoje
  nunca passa do melhor geral; entao a pontuacao enviada sempre esta no ranking de `Hoje`. E o unico escopo do Diario
  (Decisao 2) e o que o aviso `Ja enviado hoje` da secao 5.8 ja usa.
- **Fonte e cor:** texto no estilo `placa` e titulo no `titulo_placa` do kit (`scripts/UiHelpers.gd:47-49`); nenhuma cor
  nova, o estado e dito por texto (`direcao-de-arte.md:234-246`). Linha do resumo com corte pela medida do estilo de texto
  (`token ausente: limite de linha, a medir na Jersey 15`).

### 7.3 Retangulos em 360x640

Geometria do overlay: `esteira-sprites/jogos/gecko-jump/telas/derrota.yaml` (placa, titulo `titulo_placa`, rotulo
`Pontos` (`placa_sec`), numero (`numero_placa`), resumo, `Jogar de novo` (`cta`), `Ver ranking` e `Menu` (`botao`),
icones `trofeu`/`casa`). A centralizacao vertical e a classe centro (secao 2); a folga entre blocos e a do
`scripts/MenuLayout.gd:35`. Com os tres botoes e no Diario (sem `Jogar de novo`) o bloco muda de altura: a
disposicao completa e a do yaml, e a do Diario e a mesma sem o `cta` (`token ausente: variante do yaml sem Jogar de novo,
a fixar na feature de implementacao`).

Em 360x640 nao ha numero duplicado aqui: os retangulos sao os do `derrota.yaml`. O estado do envio troca so o texto
do resumo: nenhum retangulo muda de lugar quando o envio termina.

### 7.4 Estados do resumo

O resumo ocupa 2 linhas, centradas. Estados, na ordem de precedencia (um por vez); o texto troca no mesmo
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
  (`token ausente: glifo "#", secao 4.4; se faltar, usar "No 12 hoje"`). No Diario a linha 1 e `#12 hoje` e a linha 2
  `Diario enviado!`.
- **Na fila:** so existe se a feature de envio guardar a pontuacao para depois (`token ausente: existencia e regra da fila de
  envio, a fixar na feature de envio`); sem fila, o offline cai em `Descartado`. A pontuacao nunca e perdida do recorde
  local (Decisao 6).
- **Sem recorde:** vale nos modos com recorde; no Diario nao ocorre (a primeira partida do dia sempre envia).
- **Diario ja enviado:** mesmo texto da secao 5.8; o Diario so ve este estado quando o envio do dia ja foi feito. Hoje o
  aparelho guarda so a tentativa do dia ja gasta e o resultado (`scripts/DesafioDiarioStore.gd:40`), nao a marca de
  envio ao servidor: `token ausente: marca "envio do dia feito", a criar na feature de envio`. A tentativa unica por dia torna
  o estado raro.
- **Nenhum estado oferece acao de lista ou repeticao no resumo:** o jogador sai por `Ver ranking`, `Menu` ou `Jogar de novo`.

### 7.5 Foco e entrada

- **Ordem de foco (cima para baixo):** `Jogar de novo` (oculto no Diario), `Ver ranking`, `Menu`; `ui_up`/`ui_down` movem em
  ciclo e `ui_accept` aciona. Foco inicial: o primeiro botao visivel. Foco visual: moldura amarela de foco do kit e prefixo `"> "`
  no rotulo (`direcao-de-arte.md:399`; a largura do rotulo com prefixo e `token ausente: medir na Jersey 15, secao 1`).
- **Teclas e toque:** `pause` (Esc) = `Menu`; toque no fundo nao fecha; botao aciona ao soltar com o dedo dentro do
  retangulo, como na secao 6.5.
- **Camada:** acima do jogo (`token ausente: camada do overlay; o PauseOverlay usa 10, scenes/PauseOverlay.gd:47 (CAMADA);
  fixar na feature de implementacao`).

### 7.6 Desenho

Vale a tabela, nao o desenho. Escala fora de proporcao; 360x640, modo Classico, estado Enviado, foco no primeiro botao.

```
+------------------------------------------+ y=0
| (jogo escurecido)                        |
|  +------------------------------------+  |
|  |        F i m  d e  j o g o         |  |
|  |          Pontos: 1.240             |  |
|  |             #12 hoje               |  |
|  |          Recorde enviado!          |  |
|  |  [> Jogar de novo            ]     |  |  (CTA)
|  |  [   Ver ranking             ]     |  |
|  |  [   Menu                    ]     |  |
|  +------------------------------------+  |
+------------------------------------------+ y=640
```

No Diario o bloco perde `Jogar de novo` e fica como o dialogo da secao 6.

## 8. Bloco de privacidade nas opcoes

Alvo: o HEAD nao tem este bloco. A tela de Opcoes de hoje (`scenes/OptionsScreen.gd`) tem titulo, tres sliders (Music, SFX e
Sensibilidade, esta so no modo Flick) e tres botoes (Toque, Ver tutorial e Voltar), sem nada de conta, apelido ou ranking.
O bloco novo reune tres coisas: a linha de apelido (entrada do dialogo da secao 6), o link da politica de privacidade e o
apagar dados do ranking (Decisao 6).

### 8.1 Onde mora: subtela, nao mais linhas nas Opcoes

Geometria das Opcoes: `esteira-sprites/jogos/gecko-jump/telas/opcoes.yaml` (sliders `trilho`/`cheio`/`puxador`, placa
e botoes). O HEAD ainda usa constantes de `scenes/OptionsScreen.gd` (`SLIDER_PASSO` em `:45`, `BOTAO_X`/`BOTAO_LARGURA`/
`BOTAO_ALTURA` em `:60-63`, `TITULO_ALTURA` em `:42`, `PLACA_BASE` em `:67`); a medida que vale e a do yaml.

Tres linhas novas nao cabem numa tela so, porque a tela de Opcoes nao rola. Entao as Opcoes ganham **um unico botao**
`Privacidade` e as tres linhas vivem numa subtela propria (8.3), com o mesmo visual das Opcoes. O botao novo entra no
yaml de opcoes (`opcoes.yaml`, botao `Privacidade`, entre `Ver tutorial` e `Voltar`).

- **Novo item:** `Privacidade` entra entre `Ver tutorial` e `Voltar` (a ordem de foco passa a Music, SFX, Sensibilidade,
  Toque, Ver tutorial, Privacidade, Voltar). Medida do botao: `opcoes.yaml` (peca `botao`). Rotulo `Privacidade`; foco
  visual e toque como os outros botoes da tela (aciona ao soltar dentro do retangulo).
- **Retangulos das Opcoes (modo B e modo A):** `esteira-sprites/jogos/gecko-jump/telas/opcoes.yaml`. O bloco centraliza
  na altura util (classe centro, secao 2) e depende do modo de toque (Sensibilidade visivel no modo A).
- **Risco no modo A:** o bloco com Sensibilidade e Toque e o mais alto. Se a safe area real aparar as folgas do yaml,
  reduzir as folgas e a decisao do dono no QA final do epic (`token ausente: safe area real dos aparelhos alvo, nao medida`).

### 8.2 Tokens e regras da subtela

- **Fundo e painel:** `COR_FUNDO_TELA` (`scripts/UiHelpers.gd:19`) e painel 9-slice (`scripts/UiHelpers.gd:88`, `:249-251`) por
  `rect_painel`, como as Opcoes. Conteudo centrado na largura do yaml de privacidade (`esteira-sprites/jogos/gecko-jump/telas/privacidade.yaml`),
  folga de `scripts/MenuLayout.gd:35`. Botoes padrao do kit (`scripts/UiHelpers.gd:22`).
- **Fonte:** titulo 54, texto e botoes 27 (`scripts/UiHelpers.gd:47-49`). Nenhuma cor nova, nenhuma peca de arte nova; estado
  dito por texto e pela pele `desligado` do botao (`direcao-de-arte.md:234-246`). Texto sem acento.
- **Camada:** acima das Opcoes, que usam 11 (`scenes/OptionsScreen.gd:31`, `CAMADA`) (`token ausente: camada da subtela e dos
  dialogos; proposta 12 e 13, fixar na feature de implementacao`). A subtela e os dialogos rodam com a arvore pausada, como as
  Opcoes (`process_mode = ALWAYS`, `scenes/OptionsScreen.gd:114`). Todo toque e consumido e o fundo nao fecha nada.
- **Teclas:** `pause` (Esc) = Voltar na subtela e = Cancelar nos dialogos; `ui_up`/`ui_down` movem o foco em ciclo e
  `ui_accept` aciona. Botao `desligado` sai da ordem de foco.

### 8.3 Subtela Privacidade

Geometria da subtela: `esteira-sprites/jogos/gecko-jump/telas/privacidade.yaml` (titulo `Privacidade`, blocos
`Apelido`, `Ver politica`, aviso, `Apagar meus dados` e `Voltar`). O yaml manda; nao ha numero duplicado aqui.
Ordem de foco: Apelido, Ver politica, Apagar meus dados, Voltar; foco inicial: Apelido.

- **Apelido:** toque abre o dialogo da secao 6 por cima da subtela (o dialogo ja preve a entrada "linha de apelido nas
  opcoes", secao 6.1). Com sucesso, o rotulo passa a `Apelido: <nome>`. Sem rede o dialogo mostra o offline da 6.4: nada e gravado
  no aparelho.
- **Ver politica:** abre o link no navegador do aparelho com `OS.shell_open` (alvo da implementacao; o HEAD nao chama
  `shell_open`). O jogo continua aberto por baixo e nada e gravado. A URL depende do ambiente:

| Ambiente | URL da politica |
| --- | --- |
| dev | `https://chumgames-dev.web.app/privacidade` |
| prod | definida quando o prod existir (`token ausente: URL de prod, pagina ainda nao publicada; nao inventar`) |

  Sem URL configurada para o ambiente do build, o botao fica com a pele `desligado` e fora da ordem de foco (nao abre nada).
  Sem rede, quem avisa e o navegador; o jogo nao verifica conexao nem bloqueia (`token ausente: onde a URL por ambiente
  mora no projeto, fixar na feature de implementacao`). Na versao web (itch.io) a abertura pode cair em aba nova ou ser
  bloqueada pelo navegador (`token ausente: comportamento de OS.shell_open no export web, conferir na implementacao`).
- **Aviso:** texto fixo de 2 linhas, sem acao, que diz o que o botao de baixo faz e o que ele nao faz (Decisao 6).
- **Apagar meus dados:** abre o dialogo de 2 passos (8.4).
- **Voltar:** volta as Opcoes. Nunca fica `desligado`, nem com dialogo em andamento (o dialogo cobre a tela e o `pause` o
  cancela primeiro).

### 8.4 Dialogo de apagar, em 2 passos

Segue o padrao de overlay modal da secao 6: fundo `COR_VEU` por cima da subtela, painel
do kit, toque no fundo nao fecha, botao aciona ao soltar dentro do retangulo. Sem teclado e sem campo. Geometria:
`esteira-sprites/jogos/gecko-jump/telas/apagar_dados.yaml` (placa, texto de 2 linhas, botao primario `botao`, Cancelar `cta`).

Foco inicial: o **Cancelar** (o destrutivo nunca nasce focado). Esc (`pause`) = Cancelar em todos os passos e estados.

| Passo | Linha 1 | Linha 2 | Botao primario | Cancelar |
| --- | --- | --- | --- | --- |
| 1 (pergunta) | `Apagar dados do ranking?` | `Seu recorde local fica.` | `Continuar` | `Cancelar` |
| 2 (confirmacao) | `Isso nao tem volta.` | `Seu recorde local fica.` | `Apagar mesmo` | `Cancelar` |

- `Continuar` leva ao passo 2 no mesmo lugar (so o texto e o rotulo trocam; nenhum retangulo muda). O passo 2 nunca abre
  sozinho: so por toque em `Continuar` ou `ui_accept` nele. Nao ha timer escondido em nenhum passo.
- Os dois passos dizem que o recorde local fica: o que sai e so o dado do ranking, e o recorde de cada modo fica em
  `user://best_score_<id>.cfg` (Classico em `user://best_score.cfg`; `scripts/BestScoreStore.gd:9`), que nenhum passo toca.
- O que o apagar leva embora, no servidor e no aparelho (apelido, fila de envio e marcas de "ja enviado"), e a lista exata de
  chaves locais ficam para a feature de envio (`token ausente: lista das chaves locais de ranking; so se sabe que
  best_score_*.cfg fica, e as opcoes de audio e toque em user://options.cfg, scripts/OptionsStore.gd:10, nao sao dado de ranking`).

### 8.5 Estados do apagar

Depois de `Apagar mesmo` o pedido vai ao servidor e **so um sucesso dele apaga o que e local** (Decisao 6): sem resposta
positiva, nenhum arquivo do aparelho muda. A mensagem usa fonte 27 com contorno, centrada, e nunca depende de cor.

| Estado | Linha 1 | Linha 2 | Botao primario | Cancelar |
| --- | --- | --- | --- | --- |
| Apagando | `Apagando...` | `Aguarde.` | `Apagar mesmo`, `desligado` | habilitado |
| Sucesso | `Dados apagados.` | `Seu recorde local fica.` | `OK` | oculto |
| Sem conexao | `Sem conexao` | `Nada foi apagado.` | `Tentar de novo` | habilitado |
| Erro de servidor | `Servidor com problema` | `Nada foi apagado.` | `Tentar de novo` | habilitado |

- **Apagando:** os pontos ciclam como em `Carregando...` (secao 5.2) e valem o mesmo prazo do pedido (`token ausente: prazo,
  proposta de 10 s a fechar na feature de implementacao`); passado o prazo vale `Sem conexao`. O foco fica no Cancelar.
  Cancelar fecha o dialogo sem desfazer o pedido em voo (`proposta`: se a resposta de sucesso chegar depois, a limpeza local
  roda e a subtela volta a mostrar `Definir apelido`; resposta atrasada de falha nao muda nada). `token ausente: contrato do
  servidor para apagar os dados do jogador, a fixar na feature de envio`.
- **Sucesso:** o botao `OK` (no lugar do primario) e o `ui_accept`/`pause` fecham; o rotulo de Apelido volta a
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
|         Opcoes           |            |       Privacidade        |
|  Music  ======o          |            |  [ Definir apelido ]     |
|  SFX    ====o            |            |  [ Ver politica     ]    |
|  [ Toque: Joy invisivel ]|            |   So dados do ranking.   |
|  [ Ver tutorial         ]|            |   Seu recorde fica aqui. |
|  [ Privacidade          ]|            |  [ Apagar meus dados ]   |
|  [ Voltar               ]|            |  [ Voltar            ]   |
+--------------------------+            +--------------------------+

Dialogo, passo 2 (foco no Cancelar)
+--------------------------+
|   Isso nao tem volta.    |
|  Seu recorde local fica. |
|  [ Apagar mesmo      ]   |
|  [> Cancelar         ]   |
+--------------------------+
```

## 9. Mapeamento de navegacao

Alvo: o HEAD so tem o slot reservado do ranking no menu (`scripts/MenuLayout.gd:125-126`, `slot_ranking`, medida em
`RANKING_TAMANHO`, `scripts/MenuLayout.gd:20`, e `Y_RANKING`, `scripts/MenuLayout.gd:26`, sem node). O Play fica na
posicao de `play_top` (`scripts/MenuLayout.gd:44`). Nenhuma outra posicao do menu muda: o slot ja esta entre `Opcoes` e o
slot de remover anuncios. A ordem de foco do menu passa a `Modo`, `Play`, `Opcoes`, `Ranking` (cima para baixo).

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
  medir: largura do campo e altura real do teclado e comportamento na versao web (6.3), mapeamento da
  acao `pause` com o foco no campo (6.5), camada do dialogo (6.2). A validacao do cliente e so UX: o servidor e a fonte de
  verdade e deve normalizar Unicode e recusar caractere de controle e de direcao de texto (bidi).
- **Tela de ranking.** Secoes 4 e 5: seletores de modo e escopo, lista rolavel do top 20, rodape fixo, os estados de
  conteudo (5.2 a 5.9) e botao do menu no slot reservado (secao 9). `token ausente` a medir: largura de glifo da Jersey 15
  nos estilos de texto (1), glifo `#` (4.4), limiar de arrasto e inercia, barra de rolagem vertical e moldura de foco da
  lista (4.4), estado `foco` do botao circular, intervalo do ciclo dos pontos e prazo do pedido (5.2), texto do proximo
  envio em hora local (5.8), altura da linha, largura da coluna de posicao e cor de destaque do jogador (1).
- **Derrota.** Overlay da secao 7: o fluxo de derrota deixa de recarregar a cena sozinho e passa a esperar o toque em
  `Jogar de novo`, `Ver ranking` ou `Menu`. Os roteiros de derrota do `game-smoke` e os testes GUT que contam com a recarga
  automatica mudam na mesma feature (secao 7.1). A rede nunca bloqueia (Decisao 7). `token ausente` a fixar: camada do overlay
  (7.5), glifo `#` no resumo (7.4), existencia da fila (7.4).
- **Privacidade.** Botao `Privacidade` nas Opcoes (a ordem de foco ganha um item, 8.1), subtela e
  dialogo de apagar em 2 passos (8.3 a 8.5). O apagar leva so os dados do ranking e o recorde local fica (Decisao 6). `token
  ausente` a fixar: URL da politica de prod e onde a URL por ambiente mora, comportamento de `OS.shell_open` no export web
  (8.3), lista das chaves locais de ranking (8.4), safe area real dos aparelhos alvo para o modo Flick (8.1), camadas da
  subtela e dos dialogos (8.2). O pedido de apagar e autenticado pela sessao do jogador e idempotente (repetir apos erro nao
  falha); a URL da politica e constante `https://` embutida no build por ambiente, nunca lida de arquivo editavel pelo jogador.
- **QA.** Revisao final do epic com o dono no aparelho: legibilidade das linhas e do apelido, toque no campo e no teclado
  virtual (6.3), rolagem da lista, texto do proximo envio em hora local (5.8), frequencia da pergunta de apelido (5.9, 6.1) e
  o modo Flick nas Opcoes em safe area com recorte (8.1). Cada `token ausente` acima que a implementacao nao fechar chega aqui
  como pendencia explicita.
