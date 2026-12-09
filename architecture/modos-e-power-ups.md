# Modos de jogo e power-ups

## Contexto

O Epic 4 (Conteudo) do Gecko Jump transformou duas ideias em subsistemas de verdade: **modos de jogo** (seletor,
regra por modo, recorde por modo) e **power-ups** (sorteio, efeito, duracao, HUD). Antes disso o jogo so tinha o
Classico e um pulo de uma cor.

Este documento tem as regras de negócio e as armadilhas. O `.claude/CLAUDE.md` do repo diz quem é cada script, o
[ADR 0014](../docs/adr/0014-power-ups-e-modos-de-jogo.md) tem os critérios de aceite de cada power-up e o `README.md`
mostra o resultado ao jogador.

## Regras

### Modos de jogo

- Todo modo tem id estavel, rotulo, descricao e uma regra (`GameModeRule`). O registro `GameModes` e a unica fonte da
  ordem do seletor: Classico, Puro, Tempo, Zen, Diario. O modo de teste entra por ultimo e so em build debug.
- O Classico e o padrao de toda resolucao: id vindo de opcao salva que seja invalido, vazio ou desconhecido volta para
  o Classico — nunca um modo que o build nao expoe.
- A regra decide, sem estado proprio (uma instancia por modo, reusada em todas as partidas): fim de partida, power-ups
  habilitados, recorde, reposicionamento ao cair, scroll forcado, relogio e seed do dia.
- Gravam recorde: Classico, Puro e Contra o tempo. Zen nao grava (o menu mostra so os pontos da partida, sem Best).
  O Desafio diario tambem nao grava no `best_score_*`: o resultado do dia vive no `DesafioDiarioStore`.
- Pausa (regra por modo): `permite_sair_pela_pausa()` e `permite_reiniciar_pela_pausa()` decidem se os botoes
  **Sair** e **Reiniciar** aparecem e agem. Ambos sao true em todo modo, exceto o Desafio diario, onde
  `permite_reiniciar_pela_pausa()` e false (a tentativa ja foi gasta no Play). `grava_recorde()` decide o que a saida
  grava: Classico, Puro, Contra o tempo e modo de teste gravam Last/Best com os pontos atuais (nunca negativo), sem
  som de derrota; Zen e Desafio diario nao gravam. Sair no Desafio diario volta ao menu com o dia em 0, sem gravar.
  Reiniciar recarrega a partida no mesmo modo, sem passar pelo menu e sem gastar nova tentativa.
- Recorde por modo em `user://best_score_<id>.cfg`; o Classico continua no `user://best_score.cfg` (compatibilidade).
- **Desafio diario**: uma tentativa por dia UTC; a semente da partida e o dia, entao a fase e a mesma para todo mundo.
  Registro em `user://desafio_diario.cfg` com dia, tentativa gasta e resultado; a virada do dia zera a tentativa sem
  apagar o arquivo.
- **Contra o tempo**: 60 s (duracao em `ressources/tempo.tres`, fallback de 60 quando ausente ou invalido). O relogio
  vive na Stage e a partida acaba quando ele zera.
- **Zen**: o mundo para (fator de scroll forcado 0), cair reposiciona o gecko na ultima plataforma pisada, nao ha
  power-ups e nao ha Best. Sair e Reiniciar na pausa nao gravam nada.
- **Puro**: o Classico sem power-ups.

### Power-ups

- Contrato `PowerUp` com hooks de padrao neutro (`ignora_cor()`, `fator_scroll()`), agregado no `PowerUpState`
  (ativo/carga).
- O sorteio (`PowerUpDraw`) usa raridade e pesos por estagio da curva, com **rng dedicado**: o sorteio do power-up
  nunca desloca o layout da fase.
- A regra de cor do Camaleao e reavaliada **na ativacao e na expiracao**, mesmo com o gecko caindo no meio; a
  plataforma sob o gecko fica travada.
- O Desacelera multiplica o scroll por 0,5; a previsao de cor usa o scroll efetivo. Duracao e fator ficam em
  `ressources/power_ups.tres`, com o fallback do ADR quando o arquivo esta ausente ou invalido.
- A Segunda chance e carga unica (no maximo 1), sem tempo: ao cruzar a linha de derrota a partida segue, a carga vai
  a 0 e o gecko reaparece na plataforma visivel mais proxima da cor dele; sem nenhuma daquela cor, na mais proxima de
  qualquer cor, assumindo a cor dela. O reaparecimento nao conta como pouso (sem ponto, sem sorteio de cor).
- Icone monocromatico (branco/preto) na plataforma e no HUD, pela fonte unica `PowerUpDesenho` — a cor nunca e a
  unica pista.
- Puro, Zen e Desafio diario nao tem power-ups.

### Efeito visual do power-up ativo

- O efeito deriva do estado (`cor_livre()` = pocao/Camaleao, `fator_scroll() < 1` = relogio/Desacelera), nunca do nome
  do power-up. So um temporizado fica ativo por vez, entao os dois efeitos nunca coexistem.
- **Pocao**: o gecko cicla pelas 4 cores de jogo, uma a cada 0,15 s, com brilhos (o efeito `brilho` da esteira, o mesmo
  da pega do item; nao ha particula de estrela propria) em volta dele em cadencia e posicoes fixas, sem rng. O ciclo e
  **so visual**: troca os frames exibidos e nunca toca `Player.color` nem `Global.cor_gecko`; a colisao continua lendo
  a cor real. No ultimo 1,0 s o ciclo para na cor real, como aviso de fim.
- **Relogio**: o fundo e a nuvem da base ganham uma tinta fria (cor da paleta, multiplicada nos sprites) com fade de
  0,3 s na entrada e na saida, e as particulas do fundo derivam mais devagar, pelo mesmo fator do scroll. O gecko e as
  plataformas nao mudam.
- O efeito so vive com a partida iniciada, o gecko vivo e o mundo real correndo: a aula congela o efeito; derrota,
  reinicio e volta ao menu limpam tudo (cor real, sem brilho novo, sem tinta). Na derrota o clipe `lose` toca na cor real.

## Integracao

- A **Stage** e dona da partida: relogio, consumo da Segunda chance, aplicacao do fator de scroll e o hook de queda.
- Seams de debug, validos so em build debug (o release ignora): `?seed=`, `?powerup=`, `?tempo=`, `?dia=`,
  `?modos=teste`.
- O `window.__GAME_STATE__` publica `modo`, `powerup.ativo|restante|carga|efeito` e o relogio para os roteiros de
  smoke. `powerup.efeito` e o efeito visual de fato na tela (`pocao`, `relogio` ou vazio fora da partida viva).
- Recorde e opcoes vivem em `user://`, nunca em `res://`.

## Gotchas

- `GameModes.de_id()` nunca devolve um modo que o build nao expoe: opcao salva com id desconhecido cai no Classico.
- Os rngs de layout, de cor movel e de power-up sao separados: mexer no sorteio de power-up nao muda a fase (e
  vice-versa).
- Sem `power_ups.tres` (ou com valor invalido) o jogo usa o fallback do ADR — nunca quebrar o export.
- O ciclo de cor da pocao passa pelo override visual do Player (`definir_cor_visual`/`limpar_cor_visual`). Usar
  `set_color` ou `Global.player_color_changed` para o ciclo mudaria a regra de colisao no meio do efeito.
- Os brilhos da pocao ficam fora do teto de efeitos vivos do `Efeitos` (teto proprio): nunca tiram a vaga da poeira ou
  do brilho do pouso.
- O modo de teste so existe em debug; em release o seletor mostra cinco modos.
- O Desafio diario usa o dia UTC como semente: a fase muda com a virada do dia UTC.
- A ilustracao do seletor (128x128) e achada pelo **id** do modo em `assets/modos/<id>.png`, nunca pelo rotulo:
  renomear um id quebra a imagem (e o recorde). Modo sem arquivo (o de teste) mostra o slot neutro do painel, sem erro.
- As ilustracoes sao composicao de sprites ja aprovados do jogo (gecko, plataforma, icones de power-up e do kit, glifos
  da m5x7), geradas por um script deterministico por modo em `assets/src/modos/`. Mudou um sprite base? Rode o script
  de novo; nao edite o PNG a mao. A seta e a linha da dica de toque seguem o mesmo padrao em `assets/src/touchhint/`.
- A descricao do modo reserva sempre a altura de 4 linhas da fonte real (o OK nao anda de um modo para outro) e nao
  usa corte de texto. Copy nova que passe de 4 linhas em 360 px some alem da 4a linha e reprova o teste de layout do
  seletor: encurte o texto em vez de subir o teto.
