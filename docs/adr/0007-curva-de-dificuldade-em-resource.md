# 0007 — Curva de dificuldade progressiva em Resource `.tres`

- **Status:** aceito
- **Data:** 2026-11-12
- **Decisores:** itsManeka + Claude

## Contexto

A dificuldade era constante: scroll, velocidade das plataformas moveis, K da garantia de cor e proporcao de
plataformas estaticas eram literais espalhados pelos scripts. No QA do E2 o jogo ficou facil demais com a garantia de
cor (#10). Faltava uma forma de a dificuldade subir com a partida, ajustavel sem editar codigo e coberta por teste.

## Decisao

- **Curva em Resource:** `ressources/curva_dificuldade.tres`, um `DifficultyCurve` com um array de `DifficultyStage`.
  Esse arquivo e a fonte unica dos valores: o inspector edita, e os testes carregam o mesmo `.tres` de producao.
- **Estagios com interpolacao:** entre dois estagios, scroll, velocidade e proporcao de estaticas interpolam de forma
  continua. K e inteiro: piso (`floor`) do valor interpolado, com piso no K do estagio 0.
- **Progresso:** `max(pontos / N_pontos, segundos / N_segundos)`, saturado em 1. Os dois N ficam no proprio `.tres`.
  Em 1 a curva fica no teto (plato): na curva de producao, `pontos_plato = 150` e `segundos_plato = 225`, ou seja, o
  teto chega em 150 pontos ou 225 s (3 min 45 s), o que vier primeiro.
- **Estado por partida:** `DifficultyState`, criado pelo `Stage` (nao e autoload). Zera ao recarregar a cena e so
  acumula tempo com a partida em andamento. Entrega um snapshot imutavel; consumidor sem estado injetado usa o estagio 0.
- **Injecao:** o `Stage` cria o estado; o `ScrollLevel` recebe o snapshot e repassa a cada linha. Scroll e lido a cada
  frame; velocidade e K sao lidos quando a plataforma nasce, para a linha manter a velocidade ate sair da tela.
- **Mecanicas:** cada estagio tem `mecanicas: Array[StringName]`, que liga mecanicas de forma discreta na fronteira do
  estagio. As plataformas menores e que caem estao no [ADR 0009](0009-modificadores-de-plataforma.md). A que muda de
  cor ([ADR 0010](0010-plataformas-cicladoras.md)) usa `proporcao_cicladoras` e `periodo_ciclo`, campos por estagio que
  interpolam como a largura. As mecanicas de movimento (oscilacao e velocidade por linha) estao no
  [ADR 0011](0011-movimento-de-plataformas.md). As proximas mecanicas ganham ADR proprio quando forem implementadas.
- Os numeros ficam no `.tres`, nao neste ADR: vale para os parametros da curva; a tabela da revisao de 2026-12-24 e
  evidencia da decisao, nao parametro.

## Consequencias

- **Positivas:** ajustar a dificuldade e editar o `.tres`, sem tocar codigo. Teste e jogo leem o mesmo arquivo, entao
  nao divergem. A alcancabilidade da garantia de cor e testada em cada estagio e no teto.
- **Negativas / trade-offs:** o `.tres` e mais um recurso que pode quebrar no import ou no export; o valor de cada
  parametro nao aparece lendo o script.
- **Riscos aceitos:** o teto pode ficar injusto. A calibracao final depende do playtest do dono no QA do epic.

## Alternativas consideradas

- **Curva em `const` GDScript (plano B):** mesma logica e mesma interface de avaliacao, sem Resource. Fica como saida
  se o `.tres` atrapalhar o GUT ou o export web: a curva vira `const` no `DifficultyCurve.gd` e o `.tres` e removido.
- **Contrato `PlatformModifier` por estagio:** cobriria as mecanicas futuras agora, mas sem caso real o contrato seria
  chute. Foi desenhado na primeira mecanica real ([ADR 0009](0009-modificadores-de-plataforma.md)).
- **Autoload guardando o estado:** sobrevive ao reload da cena e exige zerar a mao a cada partida. Rejeitado: o estado
  pertence a partida, nao ao jogo.

## Revisao de 2026-12-24: alcance das mecanicas medido (#69)

**Problema.** Na curva anterior (`atual-1`, 4 estagios, teto em 120 pontos ou 180 s) as mecanicas finais (plataforma que
muda de cor, vai-e-vem e pisca) estreavam no ultimo estagio, em 120 pontos. A pergunta era quantas partidas chegam la.

**Como foi medido.**
- Registro local de partidas no aparelho (arquivo que o jogo grava so em build debug, a cada partida encerrada; lido por `adb`): 12 partidas do dono em Classico na curva
  `atual-1`: mediana 7 pontos, melhor 103; 2 das 12 chegaram ao estagio 1, 1 ao estagio 2, nenhuma viu cicladora,
  vai-e-vem ou pisca; 7 das 12 acabaram antes dos 10 pontos.
- Ranking online de desenvolvimento (lido em 2026-12-23; o de producao estava vazio): 29 envios de 5 contas, maximo 96
  pontos, mediana 12, nenhum envio com 120 pontos ou 180 s. Limite: o ranking so recebe partida que bate recorde, entao
  a mediana dele fica acima da mediana real e ele nao da a fracao de partidas que chega a um corte.
- Bot que joga a partida real em Classico com power-ups, por teclado, em tres perfis: `perfeito` (sem atraso nem erro,
  N = 30 sementes), `dono` (atraso de 10 ticks, erro de mira de 10,5 px, variacao entre partidas 0,3; calibrado nos
  numeros reais do dono; N = 200) e `casual` (12 ticks, 14 px, 0,4; N = 200). Mesmas sementes em todas as curvas; teto de
  240 s simulados por partida (nenhuma partida foi cortada). Comando do lote (uma fatia de sementes por processo, depois
  juntar):
  ```
  node test/medicao/rodar-lote.mjs fatia --perfil dono --de 1 --ate 40
  node test/medicao/rodar-lote.mjs juntar
  ```
  `--curva res://<arquivo>.tres` mede outra curva; as candidatas e a curva anterior ficam em `test/medicao/curvas/`.

**Curvas comparadas.**
- `atual-1`: a curva anterior (4 estagios, teto 120 pontos / 180 s). Guardada em `test/medicao/curvas/atual-1.tres`.
- `a-escada-1`: 10 estagios, uma novidade por estagio, mesmo teto (120 / 180) e a mesma intensidade da curva anterior em cada ponto.
- `b-curta-1`: copia da anterior com o teto encurtado para 70 pontos / 105 s (controle).
- `c-escada-suave-1`: 10 estagios, uma novidade por estagio, teto esticado para 150 pontos / 225 s (a intensidade sobe mais devagar).
- Em A e C cada mecanica estreia em dose pequena e sobe em rampa ate o valor da curva anterior.

**Tabela.** Celula de mecanica: taxa de partidas que viram a estreia (mediana de pontos / segundos ate ela).

### Perfil casual (N=200)

| | atual-1 | a-escada-1 | b-curta-1 | c-escada-suave-1 |
|---|---|---|---|---|
| pontos: mediana | 6 | 6 | 6 | 6 |
| pontos: p75 / p90 | 15 / 39 | 15 / 35 | 14 / 35 | 18 / 41 |
| pontos: melhor | 115 | 112 | 80 | 110 |
| duracao mediana (s) | 7.8 | 7.8 | 7.2 | 7.9 |
| cortadas no teto | 0 | 0 | 0 | 0 |
| plataformas_menores | 9.0% (42 pt / 30 s) | 36% (10 pt / 8 s) | 16% (25 pt / 19 s) | 43% (8 pt / 7 s) |
| speed_por_linha | 9.0% (44 pt / 31 s) | 35% (11 pt / 9 s) | 15% (26 pt / 20 s) | 42% (8 pt / 7 s) |
| plataformas_que_caem | 3.0% (84.5 pt / 60 s) | 20% (21 pt / 16 s) | 3.5% (50 pt / 36 s) | 25% (17.5 pt / 13 s) |
| movimento_seno | 3.0% (84 pt / 60 s) | 16% (31 pt / 23 s) | 3.0% (50 pt / 36 s) | 19% (26 pt / 19 s) |
| plataformas_que_mudam_de_cor | 0% | 9.5% (41 pt / 30 s) | 1.0% (71.5 pt / 51 s) | 15% (35 pt / 26 s) |
| movimento_vai_e_vem | 0% | 6.0% (55 pt / 39 s) | 1.0% (70 pt / 50 s) | 9.0% (42.5 pt / 31 s) |
| plataformas_que_piscam | 0% | 5.0% (62 pt / 45 s) | 1.0% (70 pt / 51 s) | 5.5% (52 pt / 37 s) |
| estagios: taxa de chegada | 1:9.0% 2:3.5% 3:0% | 1:38% 2:21% 3:17% 4:9.5% 5:9.0% 6:7.5% 7:5.0% 8:2.0% 9:0% | 1:16% 2:3.5% 3:1.0% | 1:46% 2:27% 3:20% 4:16% 5:12% 6:6.0% 7:5.0% 8:1.0% 9:0% |

### Perfil dono (N=200)

| | atual-1 | a-escada-1 | b-curta-1 | c-escada-suave-1 |
|---|---|---|---|---|
| pontos: mediana | 9 | 9 | 9 | 9 |
| pontos: p75 / p90 | 25 / 52 | 29 / 55 | 26 / 37 | 28 / 57 |
| pontos: melhor | 115 | 97 | 87 | 113 |
| duracao mediana (s) | 10.0 | 10.0 | 9.2 | 9.9 |
| cortadas no teto | 0 | 0 | 0 | 0 |
| plataformas_menores | 13% (42 pt / 31 s) | 47% (11 pt / 8 s) | 27% (25 pt / 19 s) | 52% (8 pt / 7 s) |
| speed_por_linha | 13% (42 pt / 31 s) | 45% (11 pt / 9 s) | 26% (25 pt / 19 s) | 50% (9 pt / 7 s) |
| plataformas_que_caem | 2.5% (85 pt / 64 s) | 32% (21 pt / 16 s) | 4.5% (49 pt / 36 s) | 37% (17 pt / 13 s) |
| movimento_seno | 2.5% (85 pt / 64 s) | 22% (31 pt / 24 s) | 4.0% (49.5 pt / 37 s) | 28% (26 pt / 19 s) |
| plataformas_que_mudam_de_cor | 0% | 15% (42 pt / 31 s) | 1.0% (70.5 pt / 52 s) | 21% (35 pt / 26 s) |
| movimento_vai_e_vem | 0% | 12% (54 pt / 39 s) | 1.0% (70.5 pt / 52 s) | 14% (45 pt / 32 s) |
| plataformas_que_piscam | 0% | 6.5% (61 pt / 45 s) | 1.0% (70.5 pt / 52 s) | 12% (52 pt / 37 s) |
| estagios: taxa de chegada | 1:13% 2:2.5% 3:0% | 1:49% 2:32% 3:25% 4:16% 5:15% 6:14% 7:7.0% 8:1.0% 9:0% | 1:27% 2:4.5% 3:1.0% | 1:56% 2:40% 3:31% 4:22% 5:18% 6:13% 7:11% 8:1.5% 9:0% |

### Perfil perfeito (N=30)

| | atual-1 | a-escada-1 | b-curta-1 | c-escada-suave-1 |
|---|---|---|---|---|
| pontos: mediana | 114.5 | 117 | 82 | 110.5 |
| pontos: p75 / p90 | 143 / 173 | 132 / 138 | 105 / 118 | 148 / 163 |
| pontos: melhor | 226 | 170 | 185 | 221 |
| duracao mediana (s) | 78.1 | 77.9 | 57.3 | 75.0 |
| cortadas no teto | 0 | 0 | 0 | 0 |
| plataformas_menores | 100% (42 pt / 26 s) | 100% (10 pt / 7 s) | 100% (25 pt / 16 s) | 100% (8 pt / 5 s) |
| speed_por_linha | 100% (42 pt / 26 s) | 100% (10 pt / 7 s) | 100% (25 pt / 16 s) | 100% (8 pt / 6 s) |
| plataformas_que_caem | 87% (84 pt / 54 s) | 100% (20 pt / 13 s) | 83% (49 pt / 32 s) | 100% (16 pt / 10 s) |
| movimento_seno | 83% (84 pt / 54 s) | 100% (31 pt / 19 s) | 83% (49 pt / 32 s) | 100% (25 pt / 16 s) |
| plataformas_que_mudam_de_cor | 43% (120 pt / 76 s) | 100% (41.5 pt / 26 s) | 60% (71 pt / 47 s) | 100% (34 pt / 21 s) |
| movimento_vai_e_vem | 47% (120 pt / 77 s) | 97% (54 pt / 35 s) | 60% (70.5 pt / 47 s) | 100% (44 pt / 28 s) |
| plataformas_que_piscam | 47% (121.5 pt / 78 s) | 93% (63.5 pt / 40 s) | 60% (71.5 pt / 48 s) | 100% (51 pt / 32 s) |
| estagios: taxa de chegada | 1:100% 2:87% 3:47% | 1:100% 2:100% 3:100% 4:100% 5:100% 6:97% 7:93% 8:90% 9:40% | 1:100% 2:83% 3:60% | 1:100% 2:100% 3:100% 4:100% 5:100% 6:100% 7:100% 8:67% 9:23% |

**Qual limiar disparou.** O progresso e `max(pontos / N_pontos, segundos / N_segundos)`. Em todas as curvas e perfis a
troca de estagio veio por pontos em quase todas as travessias. Por tempo, so no comeco das curvas em escada: A, 6
travessias do `casual` e 2 do `dono`, todas no estagio 1; C, 3 do `casual` (estagio 1) e 3 do `dono` (2 no estagio 1, 1
no estagio 2). Na `atual-1`, na `b-curta-1` e no perfil `perfeito`, nenhuma por tempo. Nas 12 partidas do dono no
aparelho na `atual-1`, todas as trocas foram por pontos; nas 12 na `c-escada-suave-1`, 20 das 22 (as 2 por tempo foram
no comeco: estagio 1 aos 12 s com 7 pontos e estagio 2 aos 24 s com 15 pontos, na mesma partida). Ou seja: o limiar de
tempo quase nao atua; quem decide e a pontuacao.

**Analise de design (resumo).**
- Na curva anterior a maior parte do conteudo ficava atras de uma parede: o perfil `dono` so via cicladora, vai-e-vem e
  pisca em 0% das 200 partidas, e mesmo plataformas que caem e oscilacao em 2,5%.
- A mediana de pontos nao muda entre as curvas (6 no `casual`, 9 no `dono`): metade das partidas acaba antes de qualquer
  novidade pesar. O que muda e o que as partidas mais longas encontram.
- `a-escada-1` mostra as mecanicas cedo, mas empilha novidade sobre a intensidade antiga e tira teto do jogador bom
  (melhor do `dono` cai de 115 para 97; p90 do `perfeito` de 173 para 138).
- `b-curta-1` dificulta para todos sem trazer variedade (melhor do `casual` cai de 115 para 80; mediana do `perfeito` de 114,5 para 82).
- `c-escada-suave-1` mostra as mecanicas cedo (no `dono`: cicladora em 21% das partidas, vai-e-vem em 14%, pisca em 12%)
  sem tirar o teto (melhor do `dono` 113, p90 57 contra 52; p90 do `perfeito` 163).

**Decisao.** O dono escolheu a `c-escada-suave-1`, que passou a ser a curva de producao (`ressources/curva_dificuldade.tres`,
identificador `c-escada-suave-1`). Foi adotada como experimento: o criterio final e o dono jogar no aparelho; se a
dificuldade ficar pior, a decisao passa a ser voltar a `atual-1`, que continua guardada. Com mais de 4 estagios, o
campo `bioma` de cada estagio diz qual cenario, musica e aviso de subida valem; o aviso so toca quando o bioma muda (na
curva nova, em 52,5, 105 e 150 pontos), nao a cada novidade.

**Resultado no aparelho (2026-12-24).** O dono jogou 12 partidas em Classico com a `c-escada-suave-1` (registro local
lido por `adb`): mediana 17,5 pontos, melhor 54. 7 das 12 viram ao menos uma novidade (plataformas menores e velocidade
por linha), as mesmas 7 viram plataformas que caem, 3 a oscilacao, 2 a plataforma que muda de cor e 1 o vai-e-vem e a pisca (aos
43 e 49 pontos). Nas 12 partidas anteriores, na `atual-1`, a mediana foi 7 e nenhuma viu as tres ultimas. Veredito do
dono: "ficou bem divertido". A `c-escada-suave-1` fica como curva de producao. Ressalvas: foram 12 partidas rapidas, em
uma sessao so, e as tres mecanicas finais apareceram em poucas delas (a plataforma que muda de cor apareceu
em 2 partidas; o registro nao diz em que linha, e a linha movel com plataformas que mudam de cor nao foi avaliada).

**Limites da medicao.**
- Um jogador so: o dado humano e do dono (12 partidas no aparelho) e de um ranking de desenvolvimento com 5 contas.
- O ranking so guarda recordes, o que puxa a mediana dele para cima.
- O bot joga por teclado; o dono joga por toque.
- O perfil `perfeito` nao e perfeito: morre com mediana de 114,5 pontos na curva anterior (limite do bot, nao do jogo).
- A cauda do perfil `dono` e aproximada: a mediana dele (9) fica entre as do dono (7 no aparelho, 12 no ranking, que so
  tem recordes), mas o melhor resultado em blocos de 29 partidas so caiu na faixa observada (70 a 96) em 3 de 6 blocos.
- O bot ja conhece as mecanicas: subestima o custo de uma novidade para uma pessoa. E nao mede diversao.
- As partidas que acabam antes dos 8 pontos quase nao veem novidade em nenhuma curva (na `atual-1`, 7 das 12 do dono
  acabaram antes dos 10 pontos).
- O registro local so guarda partida encerrada (queda, regra ou saida pela pausa): partida interrompida por fechar o app
  ou recarregar a pagina nao entra.
- Teto do lote: 240 s por partida e N = 30 no `perfeito`; so o modo Classico foi medido (os outros modos usam a mesma curva).
