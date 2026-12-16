# 0017 — Ranking online: politica de envio e ambientes

- **Status:** aceito; superado em parte por [0023](0023-conta-no-ranking-online.md)
- **Data:** 2026-12-01
- **Decisores:** dono do projeto

> **Nota (2026-12-16):** a parte de envio anonimo deste ADR foi superada pelo [0023](0023-conta-no-ranking-online.md):
> (1) o envio deixa de ser anonimo e exige conta real com e-mail verificado e apelido; (2) no mapa de erros do apelido,
> `NICKNAME_TAKEN` deixa de cair em `ERRO_SERVIDOR` e vira `EM_USO`; (3) o fim da partida ganha o estado "precisa de conta"
> no resumo da derrota e o convite para entrar no ranking. Quem envia, fire-and-forget, ambiente, apagar os dados,
> privacidade e o restante do apelido seguem valendo.

## Contexto

O Gecko Jump passa a enviar pontuacoes ao ChumGames (backend de ranking compartilhado da Chumpress), pelo addon
oficial `addons/chumgames/` (vendorizado, nao editar). O repo e publico: a chave web do Firebase nao pode ir ao git.
Testes, bots e smokes nao podem criar usuarios anonimos nem gravar score no ambiente de desenvolvimento do backend.
A derrota e a recarga da cena nunca podem esperar a rede.

## Decisao

- **Quem envia:** Classico, Puro, Contra o tempo e Desafio diario. Zen, o modo de teste e qualquer partida com flag de
  debug (`Global.partida_de_debug()`) nunca enviam. Pontuacao 0 nunca envia.
- **Classico, Puro e Contra o tempo:** a partida envia quando bate o melhor geral do modo, o melhor da semana UTC ou o
  melhor do dia UTC (comparacao estrita; empate nao envia). Os melhores de periodo ficam em `user://`
  (`RecordePeriodoStore`); a decisao usa os valores anteriores a partida, lidos antes de gravar o recorde.
- **Desafio diario:** so a 1a partida do dia UTC envia, com a seed do dia da Stage. O dia so conta como enviado com
  envio aceito (enviado ou enfileirado); descartado pelo servidor libera outra tentativa. Enfileirado que o servidor
  descarta depois, no reenvio, deixa o dia marcado: o Diario daquele dia fica sem envio.
- **Fire-and-forget:** o envio e adiado para o fim do frame e nunca recebe `await` da Stage. Sem rede o addon enfileira
  (1 item por modo, o de maior pontuacao) e reenvia na proxima partida ou no proximo `flush_queue`.
- **Ambiente por arquivo local:** `ranking_local.cfg` na raiz do projeto (ignorado pelo git; so o
  `ranking_local.cfg.example` e versionado) escolhe `dev` ou `emulador` (so em build debug). Sem arquivo, arquivo
  invalido, `prod` ou ambiente desconhecido: ranking desligado, sem erro. Em `dev` a URL so vale com host exatamente
  `chumgames-dev.web.app`, `https`, sem userinfo e porta ausente ou 443: um valor trocado no arquivo ou no secret nao
  desvia a chave e o token anonimo para outro host. O build de publicacao gera esse arquivo a
  partir de um secret/variable do repo antes do `--export-release`. A chave web do Firebase vai em claro no `.pck`
  publicado: e publica por desenho, nao e segredo. A protecao real sao as restricoes da chave no console do Firebase
  (referrer e APIs) e a plausibilidade validada pelo servidor; o git so a mantem fora do repo publico.
- **Fim da partida:** a derrota abre o overlay de fim de jogo com o resumo do estado do envio e nunca espera a rede: os
  botoes seguem acionaveis com o envio pendente, desligado ou sem conexao. Depois da derrota, a Stage so recarrega por
  uma saida do overlay (Jogar de novo, Ver ranking ou Menu); nao ha recarga automatica. O overlay so abre no fim da
  animacao de queda e nao pausa a arvore (pausar pararia os timers do envio): o mundo congela pelo gate de iniciado.
  Com ranking desligado ou modo que nao envia, o resumo fica oculto. A posicao `#N hoje` vem de uma segunda leitura em
  segundo plano depois do envio aceito; falha ou demora deixa a linha sem numero e nunca segura botao. O prazo de 10 s
  do `Enviando...` e so de apresentacao: passado, o resumo cai em `Na fila`, sem cancelar o envio, e um sinal tardio
  ainda atualiza o texto. O resumo so aceita o sinal do envio da propria partida (o servico numera cada envio e o
  devolve no sinal): o envio de uma fila antiga do mesmo modo que termina durante esta derrota nao fecha o resumo.
  `Ver ranking` passa pela flag de `Global` consumida pela Stage nova.
- **Desligamento automatico:** execucao sob GUT, headless, `game-bot` (variavel `GAME_BOT_SPEC`) ou navegador
  automatizado (`navigator.webdriver`) desliga o servico antes de ler o arquivo de config.

- **Apagar meus dados (Opcoes > Privacidade):** `RankingService.apagar_meus_dados()` chama `DELETE /v1/me` pelo addon e
  so limpa o local depois de `deleted:true`. Resultado `APAGADO` remove, alem da sessao e da fila (o addon apaga), o
  recorde de periodo (`user://recorde_periodo.cfg`) e o "Diario ja enviado" (`user://ranking_envio_diario.cfg`), com os
  `.tmp` de cada. Ficam o recorde geral (`best_score*.cfg`), as opcoes e o desafio diario, que sao regra de jogo e nao
  dado do ranking. Qualquer falha (offline, timeout, erro de servidor, resposta sem `deleted:true`) deixa tudo como
  estava e nao emite sinal; repetir a chamada e seguro. Um envio de partida em voo durante o apagar pode cair na
  conta nova (anonima e vazia) criada depois: aceito, nao vaza dado. Com o ranking desligado o pedido nao sai do jogo. A Stage
  descarta o cache de periodo no sinal `dados_apagados`, senao o proximo envio regravaria o que foi apagado. A lista de
  arquivos locais inclui o apelido local e e extensivel (`RankingDadosLocais.acrescentar_caminho`). So
  caminho em `user://` sem segmento `..` e apagado (`RankingDadosLocais.caminho_permitido`), na entrada da lista e no
  momento da remocao; o resto e ignorado.
- **Politica de privacidade:** URL constante por ambiente em `RankingPrivacidade.gd` (`dev` e `emulador` apontam para a
  politica de dev; `prod`, desligado ou desconhecido nao tem URL e o botao fica desabilitado). Abre pelo `OS.shell_open`
  atras de um Callable injetavel; a URL nunca vem de arquivo editavel.
- **Apelido (Opcoes > Privacidade):** `RankingService.definir_apelido(nome)` envia `PUT /v1/me/nickname` pelo addon com o
  texto normalizado no cliente (espacos colapsados e trim; NFC e remocao de invisiveis so no servidor). O cliente nao filtra caracteres nem palavroes: quem
  decide e o servidor, que normaliza de novo. So o apelido **devolvido pelo servidor** entra no cache local
  (`user://ranking_apelido.cfg`, `RankingApelidoStore`) e no sinal `apelido_alterado(nome)`; falha deixa cache e sinal
  como estavam, sem `push_error`. O rotulo da Privacidade le so o cache, sem rede. `RankingService.carregar_apelido()`
  (`GET /v1/me`) sincroniza o cache por pedido explicito: `nickname` null limpa, texto grava. O "apagar meus dados" com
  sucesso limpa o cache (entra na lista de `RankingDadosLocais`) e emite `apelido_alterado("")`; resposta de
  `definir_apelido`/`carregar_apelido` que chega depois desse apagar e descartada (`ERRO_SERVIDOR`, sem gravar nem
  emitir), e o proximo `carregar_apelido()` reconcilia com o servidor.
- **Mapa de erros do apelido** (`RankingApelido.classificar`): ok -> `SALVO`; `PROFANE_NICKNAME` -> `RECUSADO`;
  `INVALID_NICKNAME` -> `INVALIDO`; `OFFLINE`, `TIMEOUT` e `CANCELLED` -> `SEM_CONEXAO`; `NOT_CONFIGURED` -> `DESLIGADO`;
  qualquer outro codigo (`HTTP_<n>`, `INVALID_RESPONSE`, desconhecido) -> `ERRO_SERVIDOR`. Ranking desligado desabilita
  a linha de apelido da Privacidade, entao o dialogo nunca abre sem servico.
- **Dialogo de apelido (`ApelidoDialogo`):** `CanvasLayer` na camada 14 (acima do Apagar dados, 13), com `process_mode`
  `ALWAYS`. API publica para reuso: `abrir(apelido_atual)`, `fechar()`, `esta_aberto()`, `aplicar_layout(visible_size,
  safe)` e o sinal `fechado(salvo, apelido)`; o servico e injetavel (`servico`). Quem o usa faz `add_child` depois da
  propria tela e mantem a tela numa camada abaixo de 14. Entrada: o `_input` nao consome toque dentro do retangulo do
  campo (o `LineEdit` precisa do foco para abrir o teclado do sistema); com o campo focado so Esc cancela, a tecla P
  (acao `pause`) e o Espaco entram no texto, e Enter salva. Com teclado virtual aberto (seam `teclado_aberto`, padrao
  `DisplayServer.virtual_keyboard_get_height() > 0`) o layout passa ao compacto, sem titulo, sem perder texto nem foco.

## Consequencias

- **Positivas:** partida e recarga identicas com ou sem rede; nenhum segredo no git; suites e smokes nunca tocam o
  backend; a regra de envio e uma funcao pura testavel.
- **Negativas / trade-offs:** o recorde enfileirado de um dia pode cair no periodo do dia do reenvio, pois o servidor
  usa a hora do envio; o envio real ao backend de desenvolvimento so e conferido a mao, em jogo com janela.
- **Riscos aceitos:** `prod` fica desligado ate existir ambiente de producao no jogo.
  - **Nota (2026-12-16):** risco superado. O ambiente `prod` existe (host `chumgames-prod.web.app`) e liga o ranking no
    build publicado, com o `ranking_local.cfg` gerado pelo CI em tag. A decisao de ambiente por arquivo acima segue valendo.

## Alternativas consideradas

- **Enviar toda partida:** gasta cota e enche o ranking de pontuacoes que nao sao recorde.
- **Chave no codigo ou no `project.godot`:** o repo e publico.
- **Esperar a resposta antes da recarga:** a derrota passaria a depender da rede.
