# 0020 — Itens animados e efeitos one-shot da esteira

- **Status:** proposto
- **Data:** 2026-12-06
- **Decisores:** itsManeka + Claude

## Contexto

Os 3 power-ups eram icones estaticos (PNG) com flutuacao por codigo. A esteira de sprites entregou os itens animados
(pocao, relogio, coracao) e 5 efeitos one-shot (poeira, salto, brilho, respingo, recorde), sem consumidor no jogo.
Os efeitos disparam em eventos (pouso, pulo, corrida, colapso, queda, pega, derrota) e precisam caber no orcamento de
FPS do jogo, que roda em instancia unica da Stage e com plataformas que nascem e morrem o tempo todo.

## Decisao

- Um componente generico, `EfeitoOneShot` (Sprite2D sem cena), toca o clipe `play` de `assets/efeitos/<nome>/` uma vez
  e se libera ao fim. Quem decide quando e onde disparar e o gatilho (Player, Platform, Stage); o efeito nao conhece
  gecko, pouso nem Stage.
- Os efeitos do mundo entram no no `Efeitos` da Stage, nunca como filhos do Player ou da Platform (instancia unica e
  liberacao da plataforma no colapso).
- O container tem teto de efeitos vivos (`LIMITE_VIVOS`); o disparo acima do teto e descartado, nunca vira um no a mais.
- O `recorde` vive numa `CanvasLayer` propria da Stage, acima do overlay de derrota, para ficar sobre o veu e a placa.
  E decidido ao encerrar a partida, com o melhor lido antes de gravar, e disparado so ao abrir a placa da derrota.
- O icone de power-up segue o ciclo spawn, idle e collect. A coleta devolve o tipo na hora e o clipe e so visual.
- A flutuacao por codigo do icone sai: o `idle` do item de 8 quadros ja move o item.
- O clipe `warn` dos itens e carregado e fica sem gatilho, porque nada no jogo expira o item na plataforma.

## Consequencias

- **Positivas:** um so componente para todo efeito de uma passada; teto de vivos e contagem testaveis; a regra de
  "efeito fora do Player e da Platform" fica em um lugar so.
- **Negativas / trade-offs:** o `recorde` e a excecao da regra do `Efeitos`, por causa da camada acima do overlay de
  derrota; e a Stage ganha mais um no de camada.
- **Riscos aceitos:** a medicao de FPS foi feita so no nativo debug com roteiro de jogo automatizado; aparelho real e
  export web seguem sem medicao.

## Alternativas consideradas

- **Efeito como filho do Player ou da Platform:** quebra com a instancia unica do Player e com a liberacao da
  plataforma no colapso.
- **`recorde` ao vivo, quando a pontuacao passa o melhor:** exige placa de recorde em jogo, que nao existe.
- **`recorde` no `Efeitos` da Stage:** ficava atras do veu e da placa da derrota.
- **Mexer no `DerrotaOverlay` para receber o efeito:** fora do escopo desta mudanca.
