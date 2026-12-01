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

a preencher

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
