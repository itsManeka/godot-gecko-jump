# 0019 — Runner de tutorial guiado por dados e eventos

- **Status:** aceito; dicas dentro da partida (`tipo` `dica`, flags por mecanica, eventos `*_a_vista` e `perto_da_borda`) superadas por [0021](0021-dicas-viram-passos-da-aula.md)
- **Data:** 2026-12-03
- **Decisores:** itsManeka + Claude

> **Nota (2026-12-08):** a parte de dicas em partida deste ADR foi superada pelo [0021](0021-dicas-viram-passos-da-aula.md):
> power-up, racha e borda viram passos da aula `primeira_partida`, e nao ha mais dica dentro da partida. O texto abaixo
> e o historico da decisao; o que vale hoje esta no 0021. Sobre a aula, o runner puro, os eventos e a regra do Zen
> continuam validos. O cartao `TutorialCard` e o `TouchHint` (citados no Contexto) saem do codigo: a aula de 8 passos
> (`TutorialAula`, ADR 0021) e o unico tutorial.

## Contexto

Hoje o tutorial e o cartao `TutorialCard` ("Como jogar", sobre a partida ja correndo) mais o `TouchHint` (dica das zonas),
sem nenhum dado externo (`scenes/TutorialCard.gd:56-68`, `scenes/TouchHint.gd`). A esteira de sprites passa a entregar o
tutorial como dado em `esteira-sprites/jogos/gecko-jump/export/tutorial/`, com quatro JSONs:

- `primeira_partida.json` (`tipo` `guiado`, `controle` `toque_b`): 5 passos, `andar` (`aula_comeca` -> `andou`), `pular`
  (`passo_anterior` -> `pulou`), `cor` (`passo_anterior` -> `pousou_na_cor`, alvo `certa`), `troca` (`passo_anterior` ->
  `pousou_na_cor`, alvo `nova`) e `subir` (`passo_anterior` -> `pontuou_3`, alvos `a`, `c`, `e`).
- `dica_power_up.json` (`tipo` `dica`): `power_up_a_vista` -> `pegou_power_up`, alvo `pocao`.
- `dica_racha.json` (`tipo` `dica`): `racha_a_vista` -> `saiu_da_que_racha`, alvos `racha` e `proxima`.
- `dica_borda.json` (`tipo` `dica`): `perto_da_borda` -> `cruzou_a_borda`, alvo `volta`.

Campos de cada JSON: `nome`, `tipo`, `controle`, `tela` (`largura`, `altura`) e `passos`; cada passo tem `id`, `ensina`,
`quando`, `conclui`, `texto`, `alvo`, `alvos`, `nos` (pecas e textos), `gestos` (`gesto`, `em`, `base`) e `palco`
(plataformas e gecko da cena de prova da esteira).

O bloco `tutorial` de `esteira-sprites/jogos/gecko-jump/ui.yaml` define os eventos que o codigo do jogo dispara
(`acao: false` = quem faz nao e o jogador): `aula_comeca`, `passo_anterior`, `andou`, `pulou`, `pousou_na_cor`,
`pontuou_3`, `power_up_a_vista`, `pegou_power_up`, `racha_a_vista`, `saiu_da_que_racha`, `muda_cor_a_vista`,
`pisca_a_vista`, `perto_da_borda` e `cruzou_a_borda`. O mesmo bloco traz as mecanicas, as zonas do toque B (esquerda
`[0,64,180,576]`, direita `[180,64,180,576]`) e os gestos `toque`, `arrasta` e `arrasta_esq` como dados (ms, quadro, deslocamento).

No HEAD nenhum desses eventos e emitido e nao existe o runner. Ficam, e continuam validos: a flag `tutorial/visto`
(`scripts/TutorialFlag.gd:9-25`) e o seam `?tutorial=visto` dos smokes (`scripts/ModoTutorialVisto.gd:12-29`).
O mapa (linhas `M-TUT-01` a `M-TUT-07`) esta em
[`planejamento-design/mapa-arte-esteira.md`](../planejamento-design/mapa-arte-esteira.md).

## Decisao

- **Runner puro, sem cena.** Um script `RefCounted` (padrao dos scripts "sem cena" do repo) recebe o dicionario do JSON e a
  sequencia de eventos e responde qual passo esta ativo e quando conclui. A apresentacao (texto, seta, dedo, veu) e uma
  camada separada que le o estado do runner; o runner nao conhece `Control` nem `Node`. Testavel por GUT com dicionarios
  de fixture.
- **Passo = `quando` + `conclui`.** O passo ativa quando o evento de `quando` chega e conclui quando chega o de `conclui`;
  `passo_anterior` e o evento sintetico que o proprio runner emite ao concluir um passo. `tipo` `guiado` encadeia os
  passos em ordem; `tipo` `dica` tem um passo e dispara no primeiro encontro da mecanica.
- **Eventos nascem no jogo.** `Player`, `Platform` e `Stage` emitem os eventos de `ui.yaml` `tutorial.eventos`; o runner
  so os consome. Os nomes sao os do `ui.yaml`, sem renomeio.
- **A aula reusa a regra do Zen.** O mundo fica parado e cair reposiciona o gecko, sem derrota e sem recorde: e o que
  `ZenRule` ja faz (`scripts/ZenRule.gd:7-12` `ao_cair` devolve `false` e `reposiciona_ao_cair` devolve `true`,
  `:15-16` `fator_scroll_forcado` devolve `0.0`, `:19-24` sem recorde; registro em `scripts/GameModes.gd:64-73`). A aula nao
  cria regra nova de queda.
- **Flags por mecanica.** A aula mantem a flag `tutorial/visto` atual; cada dica leva a sua flag propria para disparar so
  no primeiro encontro. Guardadas em `user://` como a flag atual, nunca em `res://`.
- **O seam `?tutorial=visto` continua.** Todo smoke, menos `tutorial.smoke.json`, pula a aula e as dicas por ele; o estado do
  runner mapeia para o campo `tutorial` (aberto/fechado) da ponte dos smokes.
- **Reabertura pelo "Ver tutorial" das opcoes continua** (`scenes/Stage.gd:997-1001`), agora rodando a aula.

### Como ficou no codigo

- **Barramento.** `scripts/TutorialEventos.gd` (`RefCounted`, `signal evento(nome)` e `emitir(nome)`). A Stage o cria e
  o injeta no `Player` (`player.tutorial_eventos`; null = nao emite).
- **Onde cada evento nasce.** No `Player`: `andou` (a cada `LIMIAR_ANDOU_PX` = 24 px acumulados por comando do jogador),
  `pulou`, `pousou_na_cor`, `pegou_power_up`, `perto_da_borda` (centro a menos de `MARGEM_PERTO_BORDA_PX` = 48 px de uma
  lateral), `cruzou_a_borda` e `saiu_da_que_racha`. Na Stage: `aula_comeca`, `pontuou_3` (3o pouso seguido com a tela
  descendo; a queda zera a sequencia) e os quatro `*_a_vista` (topo da plataforma com y >= 0 na area de jogo; so a 1a
  plataforma de cada tipo por partida).
- **Leitura dos JSON.** `scripts/TutorialDados.gd` le `res://assets/tutorial/<nome>.json` (copia sem edicao de
  `export/tutorial/`) com parse proprio e valida o minimo: `nome`, `tipo` (`guiado` ou `dica`) e `passos`, cada passo com
  `id`, `quando` e `conclui` em texto. O nome aceita so `a-z`, `0-9` e `_`. Arquivo ausente ou invalido devolve erro com
  mensagem; a Stage avisa e segue sem aquele roteiro.
- **Flags.** Uma por mecanica, chave `tutorial/dica_<mecanica>` ao lado de `tutorial/visto`; so `racha`, `power_up` e
  `borda` tem roteiro. `tutorial/visto` gravado pula a aula, mas cada dica ainda dispara no 1o encontro.
- **Aula.** Abre so em Classico e Puro (no Zen o mundo ja e parado; Tempo e Diario tem relogio e tentativa). Usa a regra
  do Zen ate o passo `subir` ativar; dali em diante vale a regra do modo (tela desce, cair e derrota), e `pontuou_3`
  conclui a aula e grava `tutorial/visto`. "Ver tutorial" nas opcoes abre a aula na proxima partida mesmo com a flag gravada.
- **Dica durante a aula.** Fica suprimida, sem gastar a flag; ao concluir a aula a trava dos `*_a_vista` e liberada e a
  dica dispara no proximo encontro da mesma partida.
- **Seam `?tutorial=visto`.** Liga `Global.tutorial_forcado_visto`, flag propria do seam, que desliga aula e dicas.
  `TutorialFlag.marcar()` liga so o espelho em memoria (`Global.tutorial_visto_espelho`, que segura o cartao); escrita em
  disco que falha nao desliga as dicas.
- **Ponte dos smokes.** Ainda espelha o `TutorialCard`, que segue por cima da aula; o runner fica exposto so por
  `tutorial_runner_ativo()` na Stage. Dica concluida so grava a flag com a chave `dicas_gravam_flag` da Stage (desligada:
  sem apresentacao a dica gastaria a flag sem o jogador ver).

### Em aberto

- **Apresentacao** (texto, seta, dedo, veu), saida do `TutorialCard` e do `TouchHint`, mapeamento do runner para
  `tutorial` aberto/fechado na ponte dos smokes e a chave `dicas_gravam_flag` ligada (com o reset do espelho por mecanica,
  hoje `static` em `TutorialFlag`). Dono: `E9 tutorial apresentacao`.
- **Dicas `muda_cor` e `pisca`.** Existem a mecanica e o evento no `ui.yaml`, mas nao ha JSON no export. Dono:
  `E9 tutorial apresentacao` (pedir o roteiro na esteira).
- **Roteiro de teclado (fechado em 2026-12-09).** `primeira_partida_teclado` tem os mesmos 10 passos da aula de toque, com
  nos `tecla` (peca do kit) e copia em `assets/tutorial/`. Sem touchscreen a aula abre esse roteiro (ver o adendo do
  [0021](0021-dicas-viram-passos-da-aula.md)).

## Consequencias

- **Positivas:** o roteiro vive na esteira e muda sem tocar o runner; a regra de queda da aula e a do Zen, ja testada; o
  runner puro tem teste GUT sem cena; os smokes seguem pulando o tutorial pelo mesmo seam.
- **Negativas / trade-offs:** o jogo passa a emitir 14 eventos novos, espalhados por `Player`, `Platform` e `Stage`, e cada
  um precisa de teste; o cartao `TutorialCard` e o `TouchHint` saem, e os smokes e testes que clicam neles quebram e sao
  refeitos pela feature `E9 tutorial apresentacao` (mapa, `M-TUT-01` e `M-TUT-02`).
- **Riscos aceitos:** o `ui.yaml` e os JSON mudam na esteira sem o jogo saber; o runner precisa ignorar evento desconhecido
  e falhar com mensagem clara quando faltar campo.

## Alternativas consideradas

- **Manter o `TutorialCard` com texto fixo no codigo:** nao escolhida. O roteiro e a apresentacao (gestos, alvos, zonas)
  ja existem como dado na esteira; manter o cartao duplicaria o conteudo.
- **Runner dentro da cena `Stage`:** nao escolhida. Misturaria a logica de passos com o fluxo da partida e impediria teste GUT sem cena.
- **Regra de queda propria para a aula:** nao escolhida. O Zen ja entrega mundo parado, queda que reposiciona e sem derrota.
- **Uma flag unica para aula e dicas:** nao escolhida. A dica de uma mecanica nova precisa aparecer mesmo com a aula ja vista.

## Adendo (2026-12-10, #67): `subir` conclui na linha de cima e a seta segue `alvos`

- **Conclusao do `subir`:** deixa de ser `pontuou_3` (3 pousos quaisquer) e passa a `pousou_na_cor` no pouso em qualquer
  plataforma da linha de cima do palco (a de menor topo: `e` ou `f`). Os pousos em `a`, `b`, `c` e `d` nao emitem o
  evento no passo. O `pontuou_3` continua emitido pelo jogo, mas nao conclui mais este passo; ao concluir, a aula segue
  gravando `tutorial/visto` como antes. A regra de queda segue a do Zen ate a conclusao (a queda reposiciona).
- **Seta (`aponta`):** o campo `alvos` do passo deixa de ser ignorado. No `racha` a seta comeca no 1o alvo e, ao pousar
  no alvo atual (ou adiante), vai para o seguinte; depois de uma queda ela aponta o alvo seguinte ao da plataforma onde o
  gecko foi reposto, ou o 1o quando essa plataforma nao e alvo. No `subir` a seta segue a cor do gecko: na montagem aponta
  a plataforma da linha 1 com a cor dele e, a cada pouso (e depois de cada queda, a partir da plataforma de reposicao;
  na base, a linha 1), a plataforma da linha imediatamente acima da pousada cuja cor e a do gecko depois do sorteio. Se
  nenhuma da linha acima tem a cor (camaleao), vale o alvo de `alvos` daquela linha (`a`, `c`, `e`): `alvos` e o
  fallback por linha, nao a rota fixa. Passo com um alvo so nao muda.
- **Mecanismo:** o `Player` ganha uma lista de plataformas em que o pouso emite `pousou_na_cor` (vazia = todas), armada
  pela Stage ao montar o passo; sem evento novo, o `ui.yaml` nao muda. Os dois roteiros (toque e teclado) trocam so o
  `conclui`.
- **Item do passo `power_up`:** a seta fica acima do icone do item, medido no jogo, e nao no `y` do descritor da esteira.
  Desde a issue #68 o icone se apoia na superficie da plataforma (ADR 0020), e a frase do passo tem 2 linhas ("Pouse na" /
  "plataforma", `tutorial.limites.linhas: 2` no `ui.yaml`). Quando o `check` aparece a seta some (`aponta` escondido em
  `mostrar_check`) e volta no passo seguinte.
