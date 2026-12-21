# 0023 — Conta no ranking online: envio exige conta real

- **Status:** aceito; supera em parte [0017](0017-ranking-online-politica-de-envio-e-ambientes.md); login Google no Android em [0024](0024-login-google-nativo-no-android.md)
- **Data:** 2026-12-16
- **Decisores:** dono do projeto

## Contexto

Ate aqui o jogo enviava pontuacoes ao ChumGames com sessao anonima (ADR [0017](0017-ranking-online-politica-de-envio-e-ambientes.md)).
O backend passou a recusar envio sem conta: `403 ACCOUNT_REQUIRED` para sessao anonima, `403 EMAIL_NOT_VERIFIED` para
conta sem e-mail confirmado e `409 NICKNAME_REQUIRED` para conta sem apelido. O addon oficial (`addons/chumgames/`)
traz entrada e criacao de conta por e-mail e senha, recuperacao de senha, verificacao de e-mail e login Google por
codigo. Quando o servidor bloqueia um envio, o addon devolve o motivo em `blocked_by` e retem o envio ate o login.

O jogo precisa decidir como o jogador entra, o que acontece com quem nao tem conta, o que mostrar em cada erro e o que
fazer com o recorde jogado antes de entrar.

## Decisao

- **Politica de envio:** o envio ao ranking exige conta real (e-mail e senha ou Google), e-mail verificado e apelido. O
  jogo nao filtra antes do servidor: o bloqueio chega pelo `blocked_by` do envio e vira o estado "precisa de conta" do
  resumo da derrota, com a acao da tela certa pelo codigo.
- **Jogo sem conta:** jogar, gravar o recorde local (`BestScoreStore`) e ler o ranking nao exigem conta. O recorde local
  e sempre gravado e nunca e alterado por envio. A partida nunca espera o bloqueio. O convite para entrar e nao
  bloqueante: no resumo da derrota ("Entre para ir ao ranking", com a acao), no rodape do ranking quando nao ha conta
  real e na linha Conta da Privacidade (so com o ranking ligado). Nenhum modal.
- **Entrada em conta:** uma unica tela, `ContaTela`, na camada 12 (abaixo do dialogo de apelido), com o menu Conta
  (Entrar com e-mail, Criar conta, Entrar com Google, Voltar) e os passos Entrar, Criar conta, Recuperar senha, Verificar
  e-mail e Google. A maquina de passos e a validacao local ficam em `ContaFluxo` (puro): so formato de e-mail e tamanho
  minimo de senha; a forca da senha e do servidor (`WEAK_PASSWORD`). A senha existe so no campo `secret` e na chamada ao
  servico. E-mail e senha nunca vao a log, sinal ou texto de erro. Voltar ("continuar sem conta") nunca fica
  desabilitado, nem com envio pendente nem com o ranking desligado.
- **Mapa de erros de conta:** `ContaErros` associa cada `error_code` a um texto proprio do jogo e a um destino de tela
  (Conta, Verificar e-mail ou Apelido). O `message` do servidor ou do addon nunca e exibido: e texto de apoio, nao
  contrato. Codigo desconhecido ou vazio cai no texto generico. `NICKNAME_TAKEN` entra no mapa de apelido como `EM_USO`:
  o dialogo de apelido mostra o aviso, fica aberto e mantem o texto digitado. Recuperar senha responde igual para e-mail
  com conta e sem conta.
- **Login Google por codigo:** o addon gera um codigo de 15 caracteres no formato `ABCDEFG-HJKMNPQ` e uma `url`. O jogo
  exibe o codigo exatamente como recebido e pede para conferir se a pagina mostra o mesmo codigo; essa conferencia e a
  defesa contra pagina falsa. A `url` vai num botao de abrir e, se o navegador bloquear a janela, num link copiavel
  (plano B). O segredo do login nunca chega ao jogo. O codigo vale 5 minutos; vencido, o login e cancelado no servico e
  a tela mostra `LOGIN_CODE_EXPIRED`. Cancelar cancela o login no servico e volta ao menu Conta sem erro.
- **Reenvio do melhor recorde local ao entrar em conta existente:** quando `account_changed` traz conta real com `uid`
  diferente do ultimo visto, o `RankingService` reenvia, por `submit_score`, o melhor recorde local de cada modo com
  recorde maior que zero. Modos enviados: Classico, Puro e Contra o tempo. Desafio diario e Zen ficam de fora. Criar
  conta e o primeiro login Google preservam o `uid` anonimo, e o addon envia o retido sozinho, entao nao disparam o
  reenvio. Ha no maximo um reenvio por troca de `uid`; repetir o mesmo `uid` nao reenvia.
  A duracao do reenvio e conservadora, porque o recorde guardado nao tem duracao: `duration_ms` =
  `max(1000, ceil(pontos * 1000 / 6))`, limitado ao teto do modo (65000 ms no Contra o tempo; 3600000 ms nos demais),
  para passar a plausibilidade do servidor. Sem recorde local nada e enviado. Offline, o envio fica na fila do addon. O
  handler nao espera a rede e o recorde local nao muda.
  Sem sessao anonima previa (nenhum `uid` visto, nada retido no addon), criar conta tambem reenvia o recorde local: o
  servidor guarda o maior, entao o reenvio so pode elevar a pontuacao. Conversao com o mesmo `uid` nao reenvia.
  O `duration_ms` sintetico (`ceil(pontos * 1000 / 6)`, piso 1000, teto do modo) existe so para passar a plausibilidade
  do servidor; o score ja era confiado ao cliente, entao isso nao cria risco novo.
- **Build debug e seams:** o build debug aceita os seams `?conta=` e `?ranking=falso`; so o export de release vira
  artefato publico, e nele os seams sao ignorados.
- **Codigos de apelido:** `NICKNAME_TAKEN`, `INVALID_NICKNAME` e `PROFANE_NICKNAME` vem do servidor (chumgames,
  `functions/src/application/errors/AppError.ts`); o addon so os repassa e eles nao constam do README do addon.
- **Seam `?conta=` do backend falso:** `ModoContaFalso` escolhe o estado simulado (`anonima`, `real`, `sem-apelido` ou
  `nao-verificada`). So vale em build de debug e junto de `?ranking=falso`, com valor exato; release e valor fora da lista
  sao ignorados. `?ranking=falso` sem o seam continua aceitando todo envio, como antes, porque os smokes de ranking
  dependem disso. Junto de `?ranking=falso`, `?lista=dinamica` (`ModoListaFalso`, mesmas regras de debug e valor exato)
  faz o falso guardar o maior score aceito e montar a lista e a posicao a partir dele; sem o parametro a lista do falso
  fica estatica, como os smokes esperam.
- **Lista fresca depois do proprio envio:** a lista publica do servidor sai com `Cache-Control: public, max-age=15,
  s-maxage=30`, entao navegador e CDN devolvem a copia guardada por ate 30 s e o score recem-aceito (inclusive o reenvio
  ao entrar em conta) nao aparece. Por 30 s depois de um score proprio aceito, o `RankingService` pede a lista com
  `get_leaderboard(..., fresh = true)` do addon; passada a janela, o pedido normal (com cache) volta a servir.
- **Excluir conta (site):** a tela Conta mostra o link para a pagina de exclusao so com conta real. A URL e o
  `web_base_url` da config ativa mais `/excluir-conta`; o jogo nao fixa dominio. Com o ranking desligado ou sem
  `web_base_url`, o link fica oculto.

## Consequencias

- **Positivas:** o jogo continua jogavel sem conta; o jogador nao perde recorde ao entrar; cada erro de conta tem texto
  proprio e destino claro; o login Google nao expoe segredo e tem defesa contra pagina falsa; o backend falso reproduz as
  regras de conta do servidor sem rede.
- **Negativas / trade-offs:** o reenvio do melhor recorde local faz a conta existente receber a pontuacao de partidas
  jogadas sem ela (o servidor guarda o maior, e isso e aceito por desenho). A duracao do reenvio e uma estimativa
  conservadora, nao o tempo real da partida.
- **Riscos aceitos:** o reenvio depende de o servidor aceitar a duracao estimada. Se recusar, o envio vira descartado no
  addon, sem travar o jogo. O login Google e o e-mail reais so sao conferidos a mao, contra o backend de desenvolvimento.

## Alternativas consideradas

- **Bloquear o jogo ate entrar:** contradiz o jogo sem conta; nao escolhida.
- **Modal de convite ao abrir o ranking:** contraria "continuar sem conta"; nao escolhida, o convite e nao bloqueante.
- **Avisar na tela Entrar que o recorde local nao sera enviado:** perde a pontuacao de quem jogou sem conta; nao
  escolhida, o reenvio cobre o caso.
- **Mostrar o `message` do servidor:** texto cru, nao e contrato e pode expor detalhe interno; nao escolhida.
- **Editar o ADR 0017 em vez de criar o 0023:** apaga o historico da politica anterior; nao escolhida, o 0017 recebe
  nota de superacao parcial.
