# 0021 — Dicas de primeiro encontro viram passos da aula

- **Status:** aceito; supera em parte o [0019](0019-runner-de-tutorial.md) (dicas dentro da partida)
- **Data:** 2026-12-08
- **Decisores:** itsManeka + Claude

## Contexto

O [0019](0019-runner-de-tutorial.md) previa, alem da aula inicial, uma dica por mecanica disparada no primeiro encontro
dentro da partida: `power_up` (`pocao`), `racha` e `borda`. Cada dica tinha roteiro proprio (`tipo` `dica`), flag propria
em `user://` (`tutorial/dica_<mecanica>`) e eventos de "a vista" emitidos pela Stage.

Na pratica, a dica dentro da partida atrapalha. O jogo acelera, e a racha so aparece na dificuldade 3, quando o jogador
ja esta sob pressao. Ensinar uma mecanica no meio da partida rouba a atencao do jogo em vez de apresenta-la.

## Decisao

- **As tres dicas saem da partida e viram passos da aula `primeira_partida`.** A ordem dos 8 passos e
  `andar, pular, borda, cor, troca, power_up, racha, subir`. `borda` entra apos `pular`; `power_up` e `racha` entram apos
  `troca`; `subir` continua o ultimo e solta o jogo real.
- **Nenhuma dica dentro da partida.** Saem o runner e a apresentacao de dica, a varredura `*_a_vista`, o evento
  `perto_da_borda`, a API de flag por mecanica do `TutorialFlag`, o tipo `dica` do `TutorialDados`, os roteiros
  `dica_*.json` e os smokes `dica-*`. O `ui.yaml` da esteira mantem a definicao dos eventos como contrato, mas o jogo
  deixa de emitir os que nenhum passo consome.
- **Eventos que continuam emitidos pelo jogo:** `andou`, `pulou`, `pousou_na_cor`, `pontuou_3`, `pegou_power_up`,
  `saiu_da_que_racha` e `cruzou_a_borda`. Cada um conclui um passo da aula.
- **Palco por passo.** Cada passo guiado monta um palco proprio, a partir do `palco` do roteiro: plataformas, o gecko e,
  quando o passo pede, o item de power-up e a plataforma que racha. O mundo real fica suspenso enquanto a aula roda, e
  a regra de queda e a do Zen (sem derrota e sem recorde).
- **Flag unica.** So `tutorial/visto` sobrevive. A aula grava `visto` ao concluir ou pular; a partida seguinte nao reabre.
- **Fora desta decisao (original):** as dicas "muda de cor" e "pisca" e o roteiro de teclado (`primeira_partida_teclado`).
  Entrariam como passos da aula, nunca como dica em partida. Os tres ja entraram: ver o adendo de 2026-12-09 abaixo.

## Consequencias

- **Positivas:** a partida nao para nem ensina no meio do jogo; uma so flag e um so roteiro para o primeiro contato;
  a infra de dica (runner de dica, flags por mecanica, eventos de "a vista") sai do codigo; o runner continua puro e
  testavel sem cena.
- **Negativas / trade-offs:** a aula fica mais longa (8 passos em vez de 5) e o jogador novo passa por todas as mecanicas
  antes de jogar de verdade; o palco por passo e codigo novo na Stage, isolado do gerador.
- **Riscos aceitos:** quem nao concluiu a aula (ou pulou) nao volta a ver as mecanicas dentro do jogo. A reabertura pelo
  "Ver tutorial" nas opcoes cobre esse caso.

## Alternativas consideradas

- **Manter as dicas em partida com a flag por mecanica (0019):** nao escolhida. Ensina no pior momento, com o jogo
  acelerando, e a racha so aparece na dificuldade 3.
- **Dica em partida so nas primeiras partidas, sem aula:** nao escolhida. Mantem a interrupcao, so que mais cedo, e
  duplica o mecanismo de flag.
- **Aula com as 5 etapas originais e dicas so na reabertura:** nao escolhida. Divide o ensino em dois lugares e deixa a
  reabertura como unico caminho para as mecanicas novas.

## Adendo (2026-12-08): lista atual de passos

A aula `primeira_partida` tem 10 passos, nesta ordem: `andar, pular, borda, cor, troca, power_up, racha, muda_cor,
pisca, subir`. `subir` continua o ultimo e solta o jogo real. A lista de 8 passos do corpo acima e o estado da
decisao original e nao vale mais.

- **`muda_cor`** (frase "Espere a cor"): a plataforma-alvo cicla da cor da sua familia para a cor do gecko e fica nela.
  Conclui ao pousar nela ja na cor do gecko. Pousar de volta na plataforma de partida nao conclui.
- **`pisca`** (frase "Pule ao voltar"): a plataforma-alvo pisca (some e volta) em fase fixa. Conclui ao pousar nela
  visivel. Pousar de volta na plataforma de partida nao conclui.

Os dois concluem pelo evento `pousou_na_cor` no pouso na plataforma-alvo, sem evento novo. Queda reposiciona o gecko
sobre plataforma solida e visivel do palco; a plataforma oculta pelo pisca nunca e alvo da reposicao. Cor e fase sao
fixas na aula: sem sorteio e sem consumir a RNG global. Nenhum dos dois e dica dentro da partida.

## Adendo (2026-12-09): aula por teclado

- **Roteiro de teclado** `primeira_partida_teclado`: os mesmos 10 passos, na mesma ordem e com a mesma sequencia de
  eventos da aula de toque; a diferenca esta nos nos, que mostram as teclas (setas e `ESPAÇO`, peca `tecla` do kit) no
  lugar dos gestos de toque. O `Pular` continua sendo o botao do HUD.
- **Escolha do roteiro:** com touchscreen disponivel (ou toque detectado na sessao) a aula e a de toque; sem touchscreen
  a aula e a de teclado. Quem nao tem touchscreen nao ve a aula de toque.
- **"Ver tutorial" muda de contrato:** sem touchscreen, o "Ver tutorial" das opcoes abre a aula de teclado, mesmo com
  `tutorial/visto` gravado; com touchscreen continua abrindo a de toque.
- **Gravacao:** concluir ou pular a aula de teclado grava `tutorial/visto`, como a de toque.
- **Fora desta decisao:** a tecla apertada nao acende com o input real do jogador; as teclas ficam no estado `normal`.

## Adendo (2026-12-10, #67): `racha` conclui ao pousar na `proxima`

- **Conclusao do `racha`:** deixa de ser `saiu_da_que_racha` e passa a `pousou_na_cor` no pouso na `proxima` (ultimo
  alvo do passo), como `muda_cor` e `pisca` (adendo de 2026-12-08), sem evento novo. Pousar na racha ou sair dela nao
  conclui; `saiu_da_que_racha` continua emitido pelo jogo.
- **Seta:** a seta fica na racha e, depois do pouso nela, passa para a `proxima` (`alvos`: `racha` -> `proxima`).
- **Queda depois da quebra:** se a racha quebrou (ou comecou a quebrar) e o gecko cai, a base pode nao alcancar a
  `proxima`; o palco do passo remonta (racha inteira de novo, gecko na base, seta na racha). Queda com a racha ainda
  inteira reposiciona como antes.
