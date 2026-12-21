# 0024 — Login Google nativo no Android

- **Status:** aceito; complementa [0023](0023-conta-no-ranking-online.md)
- **Data:** 2026-12-20
- **Decisores:** dono do projeto

## Contexto

O login Google por codigo (ADR [0023](0023-conta-no-ranking-online.md)) funciona no APK pelo navegador externo, medido em
aparelho, mas tira o jogador do jogo: ele precisa voltar por conta propria e a pagina nao mostrava que o login estava em
andamento. O dono reprovou a experiencia no celular. O Google proibe o login em WebView embutida.

## Decisao

- **Seletor de contas do sistema como caminho principal no Android** (Credential Manager), aberto pelo toque em "Entrar com
  Google". O ID token vai direto ao addon do ChumGames, que o troca por sessao preservando a sessao anonima.
- **Plugin proprio em Kotlin** (`android/plugin-google/`), so com a chamada ao seletor. O nonce nasce no jogo, vai em claro
  ao Google e ao Identity Toolkit, e um novo e gerado por tentativa. Token, nonce e e-mail nunca vao a log.
- **O AAR nao e versionado:** e compilado da fonte, e o export Android sem ele falha com erro.
- **Navegador como reserva, por escolha do jogador:** quando o seletor nao abre (sem conta no aparelho, sem suporte, erro
  desconhecido), a tela avisa e oferece "Entrar pelo navegador". Ela nunca abre o navegador sozinha depois da falha.
- **Cancelar o seletor volta ao menu Conta sem aviso. Sem rede, a tela mostra "Sem conexão" e nao oferece a reserva**, que
  tambem precisa de rede. O plugin confere a rede antes do tipo do erro: offline, o sistema devolve o mesmo tipo do cancelamento.
- **Web e desktop seguem pelo codigo.** Build Android sem plugin ou sem `google_web_client_id` tambem.
- **A chave nativa do Firebase continua sem restricao por app Android:** a mesma chave atende o jogo na web, ela so aceita as
  APIs de autenticacao, e os cabecalhos que a restricao confere podem ser forjados.

## Consequencias

- **Positivas:** login em um toque, por cima do jogo; o fluxo por codigo nao mudou de contrato; nenhum binario de terceiro.
- **Negativas / trade-offs:** o build Android passa a exigir compilar o plugin; cada chave de assinatura precisa do SHA-1
  registrado no projeto Firebase; o app ganha permissoes (`ACCESS_NETWORK_STATE`, `USE_BIOMETRIC`, `USE_FINGERPRINT`).
- **Riscos aceitos:** o login real so e conferido a mao, em aparelho. Aparelho sem conta Google nao foi testado (segue a
  reserva). Se o sistema encerrar o jogo durante o login pelo navegador, o login recomeca.

## Alternativas consideradas

- **So o navegador externo:** sem codigo novo; nao escolhida pela experiencia reprovada em aparelho.
- **Custom Tab:** abre por cima do jogo, mas mantem a pagina e o codigo; nao escolhida.
- **Plugins de terceiros:** os avaliados nao devolvem o nonce e registram o e-mail no logcat, ou trazem binario
  pre-compilado; nao escolhidos.
- **Restringir a chave nativa ou criar uma so para o Android:** protecao fraca pelo motivo acima; nao escolhida.
