# Ranking online

## Contexto

O Epic 5 do Gecko Jump liga o jogo ao ChumGames, o backend de ranking compartilhado da Chumpress (Firebase), pelo addon
oficial `addons/chumgames/` (vendorizado, nao editar). O ranking e por modo: Classico, Puro, Contra o tempo e Desafio
diario enviam pontuacao; o Zen nao tem ranking. Aqui estao as regras de negocio e as armadilhas dos scripts do ranking.

O `.claude/CLAUDE.md` do repo diz quem e cada script, o [ADR 0017](../docs/adr/0017-ranking-online-politica-de-envio-e-ambientes.md)
tem as decisoes (quem envia, ambientes, apagar dados, apelido) e o `README.md` mostra o resultado ao jogador. Este
documento nao repete o ADR: cobre como as pecas se encaixam e o que a automacao prova ou nao prova.

## Regras

### Servico e config por ambiente

- `scripts/RankingService.gd` e o autoload do ranking (depois de `Global` e de `ChumGames` na ordem dos autoloads). E
  fino: decide se liga, configura o autoload `ChumGames` do addon e expoe o envio, a consulta de posicao, o apagar dados
  e o apelido. `_ready` nunca espera rede e nunca da `push_error`.
- Desligado, toda chamada devolve `NOT_CONFIGURED` (ou `DESLIGADO`/0) sem tocar addon, disco ou rede.
- `scripts/RankingConfigJogo.gd` le `ranking_local.cfg` (raiz do projeto, fora do git; modelo em
  `ranking_local.cfg.example`) e monta a config do addon. Ambientes: `dev` (so o host `chumgames-dev.web.app`, `https`,
  sem userinfo, porta ausente ou 443), `emulador` (so em build debug) e `prod` (so o host `chumgames-prod.web.app`, com as
  mesmas regras de URL). Sem arquivo, arquivo malformado ou ambiente desconhecido: ranking desligado, sem erro. Arquivo
  ausente e o caso normal de quem clona o repo.
- O `ranking_local.cfg` de `prod` e gerado por `.github/scripts/gerar-ranking-cfg.mjs`: no CI so em tag `v*`, com a chave de
  um secret do Environment `prod`; localmente, a partir de variavel de ambiente ou arquivo fora do git. Em pull request e na
  `main` o export sai sem o arquivo. O secret e `GECKO_FIREBASE_API_KEY`, no Environment `prod` restrito a tags `v*`.
- O gerador nunca ecoa a chave (nem em erro), recusa sobrescrever um `ranking_local.cfg` existente sem `--force`, recusa
  `--out`/`--root` fora da raiz do projeto tambem pelo caminho real (symlink ou junction que aponta para fora) e recusa
  `--key-file` maior que 1 KiB ou que nao seja arquivo regular, sem le-lo.
- A chave web do Firebase vai em claro no `.pck` publicado: e publica por desenho. Isso vale tambem para o export de tag, que
  leva a chave de prod em claro. A protecao real e a restricao da chave no console do Firebase (a chave dev so aceita as APIs
  de autenticacao anonima; a chave nativa de prod, so `identitytoolkit` e `securetoken`) e a validacao do servidor.

### Desligamento sob automacao

- `scripts/RankingDesligamento.gd` e um decisor puro, executado antes de ler o arquivo de config. Sinais, na ordem:
  suite GUT, display `headless`, variavel `GAME_BOT_SPEC` (`game-bot`) e navegador automatizado (`navigator.webdriver`).
  O primeiro que casar desliga o servico e vira o `motivo_desligado`.
- Consequencia direta: **o smoke do export web nao exercita rede nem CORS.** Os roteiros `ranking`, `privacidade`,
  `derrota-ranking` e `derrota-ver-ranking` (em `test/smoke/`) provam que a tela de ranking, a subtela de Privacidade e o
  overlay de derrota abrem, mostram o estado "sem conexao"/oculto e nunca travam botao com o ranking indisponivel. O
  caminho de rede real (envio, fila, posicao, apagar, apelido) so roda com o jogo fora de automacao: Godot em janela ou
  export web aberto num navegador comum, com `ranking_local.cfg` dev.

### Quem envia e quando

- `scripts/PoliticaEnvioRanking.gd` e uma funcao pura (`decide`): `zen`, `teste`, modo desconhecido, partida de debug e
  pontuacao 0 nunca enviam. Classico, Puro e Contra o tempo enviam quando a partida bate (estritamente) o melhor geral, o
  da semana UTC ou o do dia UTC. O Diario envia so a 1a partida do dia UTC.
- `scripts/RecordePeriodoStore.gd` guarda por modo o melhor do dia e o da semana (`user://recorde_periodo.cfg`). Periodo
  novo zera so o periodo vencido. A decisao usa os valores anteriores a partida: a Stage le antes de gravar o recorde.
- `scripts/EnvioDiarioStore.gd` guarda o dia UTC do ultimo envio aceito do Diario (`user://ranking_envio_diario.cfg`),
  lido do disco a cada consulta. Envio aceito = enviado ou enfileirado; descartado ou com erro libera outra tentativa.
- O envio e fire-and-forget: `enviar_partida_sem_esperar` adia a chamada para o fim do frame e devolve um id que o sinal
  `envio_da_partida_concluido` repete. Sem rede, o addon enfileira (1 item por modo, o de maior pontuacao) e reenvia na
  proxima partida ou ao ligar o servico. Os stores gravam por tmp+rename e tratam arquivo ausente ou corrompido como vazio.

### Tela de ranking

- `scripts/RankingTelaDados.gd` e o modelo puro: classifica o resultado de `get_leaderboard`/`get_my_rank` em estado
  (carregando, offline, erro, vazio, Zen, lista), linhas, posicao do jogador (no top, fora do top, sem posicao) e aviso do
  Diario (sem posicao, ja enviado hoje). Precedencia: Zen, carregando, offline, erro, vazio, lista. Apelido com mais de 11
  caracteres vira os 4 primeiros + `...` + os 4 ultimos (corte pelo meio, para o fim do apelido continuar visivel). Numero vindo do JSON e float: todo numero passa por `int()`.
- A cena `scenes/RankingTela.gd` so aplica o que sai do modelo; `scenes/RankingLista.gd` e a lista rolavel (linhas, rodape,
  arrasto, barra), filha da tela, criada por codigo. `scenes/RankingBotao.gd` e o botao do menu, no slot reservado abaixo
  de Opcoes. A tela so abre com o jogo nao iniciado.

### Derrota

- `scenes/DerrotaOverlay.gd` abre no fim da animacao de queda, com a pontuacao, duas linhas do resumo do envio e os
  botoes Jogar de novo (nao existe no Diario), Ver ranking e Menu. Nao pausa a arvore (pausar pararia os timers do envio).
  No Zen nao ha overlay.
- `scripts/RankingResumoDerrota.gd` e o modelo puro do resumo: estados oculto, enviando, enviado, na fila, descartado,
  sem recorde, Diario ja enviado e precisa de conta, com linhas de no maximo 24 caracteres. Servico desligado ou partida que a politica nao
  descreve = oculto. O prazo de 10 s do "Enviando..." e so de apresentacao: passado, cai em "Na fila" sem cancelar o
  envio. A rede nunca bloqueia um botao.

### Privacidade e apagar dados

- `scenes/PrivacidadeScreen.gd` (subtela das Opcoes) e `scenes/ApagarDadosDialogo.gd` (confirmacao em 2 passos) usam
  `RankingService.apagar_meus_dados()`: `DELETE` do usuario no servidor e, so com `deleted:true`, limpeza local por
  `scripts/RankingDadosLocais.gd` (recorde de periodo, "Diario ja enviado" e apelido local, com os `.tmp`). Falha de
  qualquer tipo deixa tudo como estava, e repetir e seguro. So caminho em `user://` sem segmento `..` e apagado.
- `scripts/RankingPrivacidade.gd` devolve a URL da politica por ambiente (constante no script, nunca de arquivo
  editavel). `dev` e `emulador` apontam para a politica de dev; sem ranking ligado nao ha URL e `Ver politica` e
  `Apagar meus dados` ficam desabilitados.
- Sem o `ranking_local.cfg` (clone, PR, CI comum) o ranking fica desligado e a subtela de Privacidade mostra so o Voltar
  ativo. Com o `ranking_local.cfg` de `prod` (build de publicacao), o servico liga e a subtela habilita `Ver politica` e
  `Apagar meus dados`.

### Conta

- O envio exige conta real. O servidor recusa sessao anonima (`403 ACCOUNT_REQUIRED`), e-mail nao verificado (`403
  EMAIL_NOT_VERIFIED`) e conta sem apelido (`409 NICKNAME_REQUIRED`). O addon retem o envio com `blocked_by`, e o
  `RankingService` emite `envio_bloqueado(codigo)` so nesse caso (QUEUED com `blocked_by`), depois dos sinais que ja existiam.
- Na derrota, o recorde retido aparece como "precisa de conta" (`RankingResumoDerrota`, estado `PRECISA_CONTA`), com a
  acao da tela certa pelo codigo do bloqueio. Jogar de novo e Menu seguem acionaveis. A lista do ranking abre sem conta e
  mostra um convite no rodape quando nao ha conta real.
- `scenes/ContaTela.gd` tem os passos (menu Conta, Entrar, Criar conta, Recuperar senha, Google e Verificar e-mail) sobre a
  maquina pura `scripts/ContaFluxo.gd`. Erros passam por `scripts/ContaErros.gd`, que devolve texto do jogo e nunca o
  `message` do addon. Os predicados de visibilidade das acoes ficam em `scripts/ContaAcoes.gd`.
- Login Google no Android: com o plugin e o `google_web_client_id`, `entrar_com_google` abre o seletor de contas do sistema
  e o addon troca o ID token (`sign_in_with_google_token`). Web, desktop e build sem plugin ou client ID usam o codigo.
  - Desfechos do seletor (`RankingService._falha_google_nativa`): `cancelled` volta ao menu Conta sem aviso; `network`
    vira `OFFLINE` ("Sem conexão"), sem oferecer o navegador, que tambem precisa de rede; `no_credential`, `unsupported` e
    `unknown` mostram o aviso e o botao "Entrar pelo navegador". O navegador nunca abre sozinho depois de uma falha.
  - "Entrando..." cobre do toque ate a troca do token. O nativo nao tem codigo nem prazo de 5 minutos.
- No Android o addon abre o navegador sozinho no login por codigo: a tela vai direto a placa de espera, com o codigo e
  "Copiar link", sem "Abrir página". Web e desktop mantem o botao, porque o navegador pode bloquear a abertura.
- Volta do navegador no login por codigo: ao recuperar o foco com o codigo ja entregue, a tela pede a consulta imediata
  (`conferir_login_google`) e segura o "Entrando..." ate concluir ou por 10 s; depois volta ao codigo e a espera continua.
  O foco chega por `APPLICATION_FOCUS_IN` ou `WM_WINDOW_FOCUS_IN`: o runtime web so notifica pela janela
  ([`musica.md`](musica.md)).
- Login Google por codigo: o jogo mostra o codigo de 15 caracteres exatamente como o addon entrega, para o jogador conferir
  com a pagina. O segredo do login nunca chega ao jogo. O codigo vale 5 minutos e o cancelamento volta ao menu Conta.
- Ao entrar em conta existente (`uid` diferente do anonimo), o `RankingService` reenvia o melhor recorde local de cada modo
  com recorde maior que zero (Classico, Puro e Contra o tempo). Criar conta e o primeiro login Google preservam o `uid`
  e nao reenviam. O Diario e o Zen ficam de fora.
- `?conta=anonima|real|sem-apelido|nao-verificada` (`scripts/ModoContaFalso.gd`) escolhe o estado do backend falso. So vale
  em build de debug e junto de `?ranking=falso`.
- Decisoes e motivos: [ADR 0023](../docs/adr/0023-conta-no-ranking-online.md) e, para o login Google no Android,
  [ADR 0024](../docs/adr/0024-login-google-nativo-no-android.md).

### O que o servidor valida (backend dev e prod)

- Plausibilidade rejeitada pelo servidor com `422 IMPLAUSIBLE_SCORE` e `params.reason`: pontuacao acima do teto do modo
  (`SCORE_TOO_HIGH`), pontos por segundo acima do limite (`RATE_TOO_HIGH`), duracao acima do teto (`DURATION_TOO_LONG`) e
  Diario sem seed (`SEED_REQUIRED`).
- Piso de duracao (seed `gecko-jump` no ChumGames): `minDurationMs` de 1000 ms nos 4 modos (Classico, Puro, Contra o tempo
  e Desafio diario), vigente em prod apos o registro do jogo. Partida mais curta e rejeitada com `422 IMPLAUSIBLE_SCORE` e
  `params.reason: DURATION_TOO_SHORT`; a menor partida enviavel medida e 1800 ms. Um 422 consome a cota por minuto do
  usuario, mas nao grava nada.
- CORS do dev: aceita `https://chumgames-dev.web.app` e `http://localhost`/`http://127.0.0.1` em qualquer porta (so
  projeto `-dev`). CORS de prod: aceita `https://html-classic.itch.zone` (iframe do itch.io) e `https://chumgames-prod.web.app`,
  e rejeita `localhost`. Origem nao listada recebe a resposta sem `Access-Control-Allow-Origin` e o navegador bloqueia.
- A chave web dev esta restrita por API (Identity Toolkit e Secure Token), sem restricao por referrer: o mesmo `.pck` roda
  no navegador e no nativo, e o nativo nao envia referrer.
- A chave nativa de prod (addon Godot) tambem nao tem referrer e so aceita Identity Toolkit e Secure Token. A chave web de
  prod e restrita por referrer a `chumgames-prod.web.app` e `firebaseapp.com`, entao nao serve ao jogo no itch.io.

## Integracao

- A **Stage** e dona da partida: le os melhores de periodo antes de gravar o recorde, chama `PoliticaEnvioRanking.decide`,
  dispara `enviar_partida_sem_esperar`, mostra o overlay de derrota e descarta o cache de periodo no sinal `dados_apagados`.
- Sinais do servico: `envio_concluido` (por modo), `envio_da_partida_concluido` (por id de partida), `posicao_obtida`,
  `dados_apagados` e `apelido_alterado`.
- `Ver ranking` na derrota passa por uma flag de `Global` consumida pela Stage nova, que recarrega e abre a tela de ranking
  do dia.

### QA contra o backend dev

1. Nas camadas automaticas: `node .verify.mjs <wave>` (GUT, com cliente do addon duplo) e os roteiros de smoke acima
   provam logica, UI e ausencia de travamento. Nada disso toca a rede.
2. Contra o backend dev, sem o jogo: chamadas diretas a API do ChumGames cobrem as rejeicoes de plausibilidade, o CORS e o
   `DELETE` do usuario de teste. O usuario anonimo criado e apagado no fim.
3. Com o jogo, a mao: copie `ranking_local.cfg.example` para `ranking_local.cfg`, ambiente `dev`, e jogue no Godot em
   janela e no export web servido por `localhost` (dois perfis = duas contas reais, de e-mail confirmado: sessao anonima nao
   envia). Confira recorde nas duas posicoes, convite sem conta, verificacao de e-mail, reenvio do recorde ao entrar, apelido, fila offline (cortar a rede, perder, reabrir o Ranking, religar), Diario "ja enviado hoje" e
   Privacidade com `Ver politica` e apagar em 2 passos.
4. No celular: o CORS dev so aceita `localhost`/`127.0.0.1`, e o IP da rede local nao e origem permitida. Com o aparelho
   Android no cabo, `adb reverse tcp:8060 tcp:8060` e abra `http://localhost:8060` no navegador do celular. Sem cabo, a
   origem do IP entra no CORS dev so durante o teste (deploy do dev) e sai logo depois.

## Gotchas

- Smoke verde nao prova rede, CORS nem envio. Quem precisa disso roda o jogo fora de automacao.
- A lista publica tem cache de ate 30 s (navegador 15 s, CDN 30 s): logo depois de um score proprio aceito, so o pedido
  `fresh` mostra o score novo. O `RankingService` pede fresco nessa janela (ADR 0023); quem pedir a lista por fora dele
  ve a copia antiga.
- Para ver a lista mudar com o score no backend falso, use `?lista=dinamica` junto de `?ranking=falso`; sem ele a lista
  do falso e fixa (contrato dos smokes).
- Sob webdriver o servico se desliga antes de ler o arquivo: nao adianta colocar `ranking_local.cfg` no export web do
  smoke para tentar exercitar o ranking.
- O `ranking_local.cfg` nunca entra no git (o repo e publico e o arquivo leva a chave); nao cole a chave em issue, log ou
  doc.
- O Godot nao deixa chamar corrotina sem `await` quando ela suspende: o envio sem esperar passa por `call_deferred`.
- O recorde enfileirado de um dia pode cair no periodo do dia do reenvio, porque o servidor usa a hora do envio (o
  `flush_queue` do addon reenvia o item sem a hora da partida).
- Enfileirado que o servidor descarta depois, no reenvio, deixa o dia do Diario marcado: o Diario daquele dia fica sem
  envio. O `RankingService` marca o dia ja no QUEUED, porque o addon reenvia (testes
  `test_offline_enfileira_um_item_por_modo_e_reenvia_quando_a_rede_volta` e
  `test_envio_negado_emite_dropped_nao_marca_o_diario_e_a_partida_encerra` em `test/test_ranking_integracao.gd`).
- Testes que mexem nos stores usam `isolar_caminho_padrao` (o GUT redireciona o caminho para um arquivo de teste); sem
  isso grava no `user://` de quem joga.
