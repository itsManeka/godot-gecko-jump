# ChumGames para Godot 4.7.2

Addon oficial do ChumGames para Godot 4.7.2 (GDScript). Oferece sessao anonima, conta por e-mail e login Google (por
codigo, no navegador, ou com um ID token que o jogo ja obteve), com a sessao guardada cifrada no dispositivo e renovada sozinha quando expira; envio de pontuacoes com fila
offline; rankings, posicao propria, apelido e exclusao de dados (LGPD).

## Instalacao

1. Copie a pasta `addons/chumgames/` inteira para a pasta `addons/` do seu projeto Godot. Mantenha os arquivos `.uid`
   junto dos scripts.
2. Abra o projeto e ative o plugin em **Projeto > Configuracoes do Projeto > Plugins**.
3. Requisito: Godot 4.7.2. O addon usa GDScript 2.0 tipado.

## Configuracao

Toda a comunicacao com o servidor sai de um `ChumGamesConfig`. Para trocar de ambiente, troque a configuracao; o
restante do codigo permanece igual.

- **Emulador local:** `ChumGamesConfig.for_emulator()` aponta para o Auth Emulator na porta 9139, para a API local e
  para a pagina de login local (`http://127.0.0.1:5030`).
- **Desenvolvimento:** `ChumGamesConfig.for_dev(api_base_url, firebase_api_key, game_id, web_base_url = "")` usa o Auth
  real do Google com a API do ambiente de dev.
- **Producao:** `ChumGamesConfig.for_prod(api_base_url, firebase_api_key, game_id, web_base_url = "")` usa o Auth real
  do Google com a API de producao.

```gdscript
var config: ChumGamesConfig = ChumGamesConfig.for_dev(
	"https://api.exemplo.dev", "SUA_API_KEY_WEB", "meu-jogo"
)
var erro: String = config.validate()
if not erro.is_empty():
	push_warning(erro)
```

`web_base_url` e a base da pagina de login (`/entrar`) e so o login Google a usa. Em `for_dev` e `for_prod`, quando
vazia, ela e derivada de `api_base_url` sem o sufixo `/api`. Uma config que so usa ranking passa na validacao sem ela;
o login Google exige a base valida e devolve `NOT_CONFIGURED` sem ela.

`validate()` devolve vazio quando a configuracao esta completa; senao informa o nome do campo que falta ou e invalido.
As URLs exigem `https://`; `http://` so e aceito para `localhost` e `127.0.0.1` (emulador). Uma URL com usuario
embutido (`http://localhost@outro-host`) e recusada. O timeout das requisicoes fica em `timeout_seconds` (padrao
10 segundos).

`ChumGamesAuth` confere a configuracao antes de cada requisicao: com a configuracao invalida, ele nao envia nada,
devolve vazio e emite `auth_failed` com a mensagem de `validate()`.

A chave `firebase_api_key` e a chave publica de API Web do projeto Firebase. Ela nao e segredo, mas nao deve ser
trocada por credenciais de administrador.

## Orientacao ao integrador (conta opcional)

- O jogo roda offline e sem conta. Nenhum metodo de conta e pre-requisito para jogar ou enfileirar pontuacao.
- Login nunca e a primeira tela. Ofereca entrada de conta tambem num menu (opcoes ou perfil), para o jogador que quer
  entrar por iniciativa propria.
- Peca a conta no ponto de necessidade. Quando `submit_score` devolve `QUEUED` com `error_code` `ACCOUNT_REQUIRED`,
  `EMAIL_NOT_VERIFIED` ou `NICKNAME_REQUIRED`, mostre a tela certa (entrar, verificar o e-mail ou escolher o apelido).
  Os envios seguintes, enquanto o retido estiver na frente da fila, voltam so com `QUEUED`.
- Abrir o ranking publico (`get_leaderboard`) nao pede conta. A posicao propria (`get_my_rank`) aceita sessao anonima.
- E-mail nao verificado e apelido pendente barram so o envio ao ranking. O resto do jogo nao muda, e o envio fica
  guardado ate a pendencia ser resolvida.

## Sessao

`ChumGamesAuth` cria uma conta anonima na primeira execucao e mantem a sessao entre execucoes.

```gdscript
var http: ChumGamesHttp = ChumGamesHttp.new()
add_child(http)
var auth: ChumGamesAuth = ChumGamesAuth.new(config, http)
auth.signed_in.connect(func(uid: String) -> void: print("Conectado: ", uid))
auth.auth_failed.connect(func(motivo: String) -> void: print("Sem sessao: ", motivo))

var id_token: String = await auth.ensure_session()
```

- `ensure_session()` devolve um token valido. Carrega a sessao salva, cria uma conta anonima se nao houver sessao e
  renova o token quando faltam menos de 60 segundos para ele expirar.
- `handle_unauthorized()` renova a sessao uma vez. Chame quando o servidor responder `401` a uma requisicao sua. Nao o
  chame depois de a conta ter trocado: sem sessao real, ele cria uma conta anonima nova.
- `clear_session()` encerra a sessao local e apaga os dados salvos (sessao, temporario e chave).
- `uid`, `id_token`, `expires_at` e `is_authenticated` informam o estado atual.
- `account_epoch` e o contador de trocas de conta, so de leitura (ver a secao seguinte).

### Troca de conta durante uma requisicao

Troca de conta e um login ou cadastro gravado (mesmo com o mesmo `uid`), um `sign_out`, uma exclusao de dados, ou uma
conta real substituida por anonima. `account_epoch` conta essas trocas: avanca em cada login ou cadastro gravado,
em `clear_session()` (sempre) e quando uma conta real vira anonima. Renovar o token nao avanca, e uma anonima recusada
que ganha outra anonima tambem nao. Compare o valor antes e depois de um `await` para saber se a conta trocou.

As chamadas autenticadas do cliente conferem a conta antes de enviar, antes de renovar e antes de repetir:

- Troca antes do primeiro envio: a requisicao nao sai. O resultado e `SESSION_CHANGED` com `status` `0`. Um envio de
  pontuacao continua na fila.
- Troca depois de um `401`: a requisicao nao e repetida e volta o proprio `401`. Um envio de pontuacao continua na fila.
- Novo login na mesma conta com uma requisicao em voo tambem conta como troca: ela nao se repete, e o ponto fica na
  fila para o proximo envio.
- Conta real recusada na renovacao antes do primeiro envio: a chamada devolve `SESSION_CHANGED`, e `submit_score`
  devolve `QUEUED` com `error_code` `OFFLINE`. Nos dois casos o aviso para pedir novo login e o sinal
  `auth_failed("SESSION_EXPIRED")`.
- Sessao anonima recusada ganha outra anonima, e a requisicao se repete com ela, inclusive o envio da fila.

### Armazenamento cifrado

A sessao fica no arquivo `user://chumgames_auth.cfg`, cifrada com AES-256-CBC e autenticada com HMAC-SHA256. A chave
e aleatoria, gerada na primeira gravacao, e fica no arquivo `user://chumgames_auth.cfg.key`, ao lado da sessao. A
gravacao e feita em um arquivo temporario e so depois substitui a sessao anterior.

- **Nivel de protecao:** a cifra protege contra leitura casual do arquivo, copia da sessao, backup e log. Ela **nao**
  protege contra quem le a pasta `user://` inteira do mesmo aparelho, porque a chave fica ao lado do arquivo.
- **Arquivo ilegivel:** arquivo truncado, vazio, com a chave ausente ou trocada e tratado como ausencia de sessao,
  com aviso (`push_warning`) e sem erro no log.
- **Formato antigo:** uma sessao gravada sem cifra e lida uma vez, regravada cifrada e o arquivo antigo e apagado.
  Qualquer arquivo sem o cabecalho do formato cifrado e tratado como formato antigo, e a remocao do texto plano nao e
  apagamento seguro: restos dele podem ficar no disco.

### Sem conexao

Quando o dispositivo esta offline ou a requisicao expira, `ensure_session()` devolve vazio e emite `auth_failed`.
A sessao salva nao e apagada por essa falha, e o jogo nao bloqueia. Trate esse caso como modo offline. Os avisos saem
como aviso do Godot, nao como erro.

## Conta por e-mail

A conta por e-mail e opcional e fica no `ChumGamesAuth`. O `ChumGamesClient` e a fachada `ChumGames` repassam os
mesmos metodos. Todo metodo devolve um `ChumGamesAuth.AccountResult` com `ok` e `error_code`, e nunca lanca.

```gdscript
var resultado: ChumGamesAuth.AccountResult = await client.sign_up_email("ana@exemplo.com", senha)
if resultado.ok:
	print("conta criada")
else:
	print("falhou: ", resultado.error_code)
```

- `sign_up_email(email, password)`: com uma sessao anonima ativa, converte essa conta (o cadastro leva o token da
  sessao atual); sem sessao, cria a conta do zero. A conversao mantem o `uid`: o ranking e os envios da sessao anonima
  passam a ser da conta de e-mail. A sessao troca so no sucesso. E-mail ja cadastrado devolve `EMAIL_EXISTS`, e a
  sessao anterior nao muda.
- `sign_in_email(email, password)`: entra em conta existente. Senha errada ou e-mail inexistente devolvem
  `INVALID_LOGIN_CREDENTIALS`.
- `sign_out()`: limpa a sessao local e a memoria. O proximo `ensure_session()` cria uma sessao anonima. A fila local
  nao e apagada. Na fachada `ChumGames`, o metodo devolve `AccountResult`.
- `send_verification_email()`: pede o e-mail de verificacao da conta da sessao atual.
- `refresh_account_state()`: confere com o servidor se o e-mail ja foi verificado. Quando foi, renova o token (o claim
  `email_verified` so muda no renovo), emite `account_changed` e retoma os envios retidos por `EMAIL_NOT_VERIFIED`.
- `send_password_reset(email)`: pede o e-mail de redefinicao de senha. Para e-mail inexistente a resposta e a mesma de
  um e-mail cadastrado, para nao revelar contas. O addon so dispara o e-mail; a troca de senha e feita no navegador,
  fora do jogo.
- Os links dos e-mails de verificacao e de redefinicao de senha abrem a pagina padrao do Firebase Authentication do
  projeto (`<projeto>.firebaseapp.com`), nao uma tela do jogo nem do site.
- `account()` (cliente ou fachada) devolve um dicionario sem token: `uid`, `email`, `provider`, `email_verified`,
  `is_real_account` e `is_authenticated`. Ele le a sessao salva no aparelho (sem rede), entao reflete a conta ja na
  abertura do jogo, mesmo offline.
- Se a sessao nova nao puder ser gravada em `user://` (disco cheio, permissao), o metodo devolve `SESSION_NOT_SAVED` e
  a sessao anterior fica como estava. Como o servidor ja aceitou o login ou o cadastro, o jogador precisa entrar de
  novo depois de liberar espaco. Na renovacao do token, o token atual ainda valido continua em uso.

Sinais: `signed_in(uid)` quando uma sessao de conta e aberta, `auth_failed(reason)` nas falhas e `account_changed`
quando o estado da conta muda (entrar, criar, sair ou e-mail verificado).

Se o servidor rejeita a sessao de uma conta real (por exemplo, a conta foi removida ou a renovacao foi recusada), o
addon **nao** vira sessao anonima em silencio: limpa a sessao e emite `auth_failed("SESSION_EXPIRED")`, para o jogo
pedir um novo login. Uma sessao anonima rejeitada e recriada como anonima, e a requisicao se repete com ela.

E-mail e senha nunca entram em log, em `message` ou no arquivo de sessao.

## Login Google por codigo

O login Google acontece numa pagina do ChumGames (`/entrar`), aberta pelo jogo, e o resultado volta ao jogo por um
codigo de uso unico. Isso evita o popup do Google dentro do navegador do jogo, que nem sempre abre.

```gdscript
func _ao_receber_codigo(codigo: String, url: String) -> void:
	mostrar_codigo(codigo, ChumGamesGoogleLogin.INSTRUCTION_TEXT)

client.google_code_ready.connect(_ao_receber_codigo)
var resultado: ChumGamesAuth.AccountResult = await client.start_google_login()
```

- `start_google_login()` pede o codigo, abre a pagina e espera o resgate. O sinal `google_code_ready(display_code, url)`
  chega antes do fim, com o codigo para mostrar ao jogador. `cancel_google_login()` interrompe a espera e devolve
  `CANCELLED` na hora; uma consulta que ja estava em andamento termina sozinha e a resposta dela e ignorada.
- **Aviso obrigatorio para o jogo:** exiba o codigo no mesmo formato em que ele chega, `ABCDEFG-HJKMNPQ` (sete
  caracteres, hifen, sete caracteres), e peca ao jogador que confira se o codigo da pagina e igual a esse. Sem essa
  conferencia, quem abre um link forcado para o jogador nao e percebido. `ChumGamesGoogleLogin.INSTRUCTION_TEXT` traz o
  texto pronto. Nao mostre o `secret`: o addon nao o expoe.
- **Bloqueador de popup na web:** `OS.shell_open` chamado depois de `await` pode ser bloqueado pelo navegador. Se isso
  acontecer, mostre ao jogador o `url` recebido em `google_code_ready` como alternativa: ele abre o link manualmente.
  O `url` carrega so o codigo.
- **Prazo:** o codigo vale 5 minutos para a pagina e, depois de concluido o login, mais 2 minutos para o resgate. O
  addon consulta o resgate a cada 3 segundos e desiste ao fim do prazo, ou depois de 150 consultas (protege contra
  relogio do aparelho atrasado), com `LOGIN_CODE_EXPIRED`.
- **Volta do navegador:** chame `check_google_login_now()` quando o jogo recuperar o foco. Ele consulta o resgate na hora,
  sem esperar os 3 segundos, e nao duplica consulta: se uma ja esta em voo, aproveita a resposta dela. Entre
  `google_check_started` e `google_check_finished` (sempre em par) mostre um aviso de "entrando"; quando o login foi
  concluido na pagina, o segundo sinal so chega depois da troca do token. Uma consulta que volta pendente tambem emite
  `google_check_finished`, e a espera normal continua. Sem login por codigo esperando, a chamada nao faz nada.
- **Um login por vez:** um login Google (por codigo ou por token) com outro em andamento devolve `LOGIN_IN_PROGRESS`.
- **Conflitos de conta:** se o e-mail do Google ja tem conta por senha, o addon devolve `ACCOUNT_EXISTS`; o jogador
  entra por senha, o addon nao resolve sozinho. Se o Google ja esta vinculado a outra conta, o addon entra nela (o
  `uid` muda); se nao conseguir, devolve `GOOGLE_ALREADY_LINKED`.
- **Falha:** em toda falha a sessao anterior fica como estava. O ID token do Google e de uso unico: uma falha
  transitoria na troca devolve `GOOGLE_EXCHANGE_FAILED`, e o jogo deve iniciar um novo login, sem reaproveitar o codigo.
  Sem rede para abrir a sessao anonima, o login devolve `OFFLINE`; outra falha ao abri-la devolve `NO_SESSION`.

### Login Google com ID token pronto

Quando o jogo tem um seletor de contas proprio (ex.: Credential Manager no Android), entregue o ID token ao addon. Nao ha
codigo, pagina nem navegador, e `web_base_url` nao e exigida.

```gdscript
var resultado: ChumGamesAuth.AccountResult = await client.sign_in_with_google_token(id_token, nonce)
```

- **`id_token`:** emitido para o client ID **web** do provedor Google do projeto Firebase (no Android, o `serverClientId`).
- **`nonce`:** o mesmo valor usado para pedir o token, em claro (sem hash). Gere um novo, aleatorio, a cada tentativa.
- Token ou nonce vazio devolve `VALIDATION_ERROR` sem requisicao. Os conflitos de conta, a trava de um login por vez e
  `cancel_google_login()` valem como no login por codigo; `google_code_ready` e os sinais de consulta nao sao emitidos.
- O addon nunca registra o token nem o nonce em log ou em `message`. Faca o mesmo no jogo.

Os codigos de erro estao na secao "Codigos de erro" abaixo.

## Envio de pontuacoes

`ChumGamesClient` precisa de um `ChumGamesHttp`, de um `ChumGamesAuth` e de um `ChumGamesQueue`. Sem a fachada
autoload `ChumGames`, monte-os direto:

```gdscript
var http: ChumGamesHttp = ChumGamesHttp.new()
add_child(http)
var auth: ChumGamesAuth = ChumGamesAuth.new(config, http)
var client: ChumGamesClient = ChumGamesClient.new(config, auth, ChumGamesQueue.new(), http)

var result: ChumGamesClient.Result = await client.submit_score("classic", 1200, 60000)
if result.state == ChumGamesClient.SubmitState.QUEUED:
	if not result.blocked_by.is_empty():
		abrir_tela_de_conta(result.blocked_by)
	else:
		print("guardada para enviar depois")
```

- `submit_score(mode_id, score, duration_ms, seed = null, expires_at = 0)` nunca bloqueia o jogo por falta de rede.
  `seed` aceita `null`, `int` ou `String`. `expires_at` e a validade do envio (ver "Validade do envio").
- O `state` do resultado e `SENT`, `QUEUED`, `DROPPED` ou `ERROR`. `DROPPED` traz o motivo em `error_code`.
- `QUEUED` traz em `error_code` a resposta que deixou o envio na fila: `OFFLINE`, `TIMEOUT`, `RATE_LIMITED`, `HTTP_<status>`
  ou um codigo de conta (`ACCOUNT_REQUIRED`, `EMAIL_NOT_VERIFIED`, `NICKNAME_REQUIRED`). Se o flush parou num envio
  anterior da fila, o envio novo nao chega a ser tentado e o `error_code` e o literal `QUEUED`.
- `blocked_by` (so em `QUEUED`) traz o codigo de conta que reteve a fila, seja do proprio envio ou de um anterior; vem
  vazio quando a fila parou por rede ou limite. Use-o para escolher a tela de conta.
- A fila fica em `user://chumgames_queue.json`, no formato versao 4. Ela guarda um envio por conta, jogo e modo (sem
  validade, o de maior score), no maximo 50 itens. Envio feito antes do primeiro login vai com a conta da sessao que o enviar; envio
  de outra conta anonima (de uma sessao anterior) nunca sai com a conta atual e e descartado com `SESSION_CHANGED`.
  Ja um envio em voo de conta anonima recusada sai pela anonima nova que a substituiu. Se a sessao mudar entre um
  envio sem conta e o envio real, o score vai para a conta nova. Ao autenticar, e a cada envio, a fila e enviada em
  ordem.
- **Envio retido por conta:** `403 ACCOUNT_REQUIRED`, `403 EMAIL_NOT_VERIFIED` e `409 NICKNAME_REQUIRED` nao descartam o
  envio: ele fica na fila e a fila para ali, sem gastar tentativas. O envio sai sozinho quando o jogador entra
  (`signed_in`), quando `refresh_account_state()` confirma o e-mail verificado e quando `set_nickname()` tem sucesso.
- **Conta real de outra sessao:** um envio de conta real com `uid` diferente do atual fica na fila e e pulado, sem
  travar os demais, ate a conta voltar. Ele ocupa vaga no limite de 50 e, ao estourar, sai como o mais antigo. Um
  envio de conta anonima anterior e descartado com `SESSION_CHANGED`.
- **Formato v4:** o campo `expires_at` guarda a validade; o campo `real` marca os envios de conta real. Arquivos das
  versoes 1, 2 e 3 sao lidos sem perda, como envios sem validade (e os das versoes 1 e 2, sem `real`, como de conta
  anonima). Os itens retidos sobrevivem a reinicio do jogo.
- Sinais do Client (e da fachada `ChumGames`): `score_submitted(result)`, `score_flushed(game_id, mode_id, score)` quando
  um envio da fila e aceito, e `score_dropped(game_id, mode_id, error_code)` quando um envio e descartado.
  O envio da fila disparado ao autenticar (inclusive o de itens de sessoes anteriores) nao tem valor de retorno: o
  resultado chega so pelos sinais `score_flushed` e `score_dropped`.

Respostas `400`, `403`, `404`, `409`, `413` e `422` descartam o envio, exceto os `403` e `409` de conta listados acima,
que ficam retidos. `401` renova a sessao e tenta de novo uma vez, salvo se a conta trocou durante a requisicao (entao o `401` volta e o envio fica na fila). `429`, `408`, `5xx`, offline e timeout mantem o envio
na fila. Detalhes no repositorio do ChumGames, em `architecture/addon-godot.md`.

### Validade do envio

Alguns envios so valem ate uma hora certa, como o do desafio diario. Passe essa hora em `expires_at`, em segundos Unix
UTC. Para o diario, use a meia-noite UTC que encerra o dia em que a partida comecou.

```gdscript
var fim_do_dia: int = (int(inicio_unix) / 86400 + 1) * 86400
var result: ChumGamesClient.Result = await client.submit_score("diario", 900, 120000, seed, fim_do_dia)
```

- `0` ou menos significa sem validade (o padrao). O campo nao vai para o servidor.
- O envio vence quando a hora atual chega a `expires_at`; no segundo anterior ele ainda sai.
- Envio vencido nao e enviado, mesmo sem rede ou sessao: sai da fila com
  `score_dropped(game_id, mode_id, "EXPIRED")`. Um `submit_score` cujo envio vence (antes ou durante a espera) devolve
  `DROPPED` com `error_code` `EXPIRED`. Se o pedido ja estava a caminho quando venceu, vale a resposta do servidor:
  aceito, recusado ou invalido (`ERROR`); sem resposta definitiva, `EXPIRED`.
- Envio retido por conta que vence e descartado e deixa de segurar os que estao atras dele.
- Substituicao na mesma conta, jogo e modo: o envio vencido sai; entre validades diferentes fica a maior (o dia mais
  novo), com qualquer pontuacao, e um envio com validade ganha de um sem; com validades iguais fica a maior pontuacao
  (empate mantem o que ja estava).
- **Limite conhecido:** a conferencia usa o relogio passado em `p_clock` (de `ChumGames.configure` ou
  `ChumGamesAuth.new`; o padrao e o relogio do aparelho). Com o relogio atrasado, um envio do dia anterior ainda pode
  sair, e a validade e conferida no envio, nao na chegada ao servidor. Para evitar isso, injete um relogio corrigido
  pela hora do servidor.

## Ranking, apelido e dados

```gdscript
var board: ChumGamesClient.Result = await client.get_leaderboard("classic", "all", 10)
var mine: ChumGamesClient.Result = await client.get_my_rank("classic", "all")
var perfil: ChumGamesClient.Result = await client.get_profile()
var apelido: ChumGamesClient.Result = await client.set_nickname("Ana")
var apagado: ChumGamesClient.Result = await client.delete_my_data()
```

- `get_leaderboard(mode_id, scope = "all", limit = 20, fresh = false)`: `scope` e `all`, `daily` ou `weekly`;
  `limit` de 1 a 50. `fresh = true` pede a lista sem cache: use so na recarga logo depois do proprio envio
  (`submit_score`); o resto do ranking aproveita o cache de 15 s/30 s. Os itens ficam em `board.data["items"]`, cada
  um com `rank`, `nickname`, `score` e `updatedAt`. O ranking e publico.
- `get_my_rank(mode_id, scope = "all")`: `data` igual a `null` quando o jogador ainda nao tem ranking.
- `set_nickname(nickname)` e `get_profile()`: apelido de 3 a 24 caracteres, sem palavroes, unico na plataforma (sem
  diferenciar caixa nem acento). Definir o apelido exige conta real; sessao anonima recebe `ACCOUNT_REQUIRED`.
- `delete_my_data()`: apaga os dados no servidor (ranking, submissoes, perfil e reserva do apelido) e, so depois da
  confirmacao, limpa a sessao, a chave da sessao e a fila locais. Sem troca de conta durante o pedido, limpa tudo.
  Com troca (login, cadastro, `sign_out()` ou conta real trocada por anonima), o servidor apagou a conta do ultimo
  envio do pedido: saem da fila so os envios dessa conta e os sem dono, e a sessao so e limpa se ainda for dela.
  Em falha de rede, nada local e apagado. O pedido vale para a sessao aberta na hora da chamada: sem sessao (por
  exemplo, a da conta real venceu), ele cria uma anonima, apaga so os dados dela e devolve `ok`. Antes de chamar,
  confira em `account()` se `is_real_account` e `uid` sao os da conta que o jogador confirmou.

## Codigos de erro

`error_code` do `Result` e dos metodos de conta. Codigos do servidor seguem a tabela de `architecture/api-ranking.md`
no repositorio do ChumGames.

- **Locais (requisicao nem sai do dispositivo):** `INVALID_CONFIG`, `INVALID_MODE`, `INVALID_SCOPE`, `INVALID_LIMIT`,
  `INVALID_ENTRY` (seed acima de 256 unidades UTF-16, ou `game_id`/`mode_id` acima de 64, contados como no servidor),
  `NOT_CONFIGURED` (fachada ou config sem `web_base_url` para o login Google).
- **Transporte e fila:** `OFFLINE`, `TIMEOUT`, `CANCELLED`, `INVALID_RESPONSE`, `SESSION_CHANGED` (envio da fila feito
  por outra conta, descartado; ou chamada autenticada que nao saiu porque a conta trocou), `EXPIRED` (validade do envio vencida, descartado), `QUEUED` e `HTTP_<status>`.
- **Conta por e-mail:** `EMAIL_EXISTS`, `INVALID_LOGIN_CREDENTIALS`, `WEAK_PASSWORD`, `INVALID_EMAIL`,
  `TOO_MANY_ATTEMPTS`, `USER_DISABLED`, `SESSION_EXPIRED`, `SESSION_NOT_SAVED`, `SESSION_CHANGED` (a conta saiu
  enquanto a operacao esperava a sessao), `NO_SESSION`, `UNKNOWN`.
- **Login Google:** `ACCOUNT_EXISTS`, `GOOGLE_ALREADY_LINKED`, `GOOGLE_EXCHANGE_FAILED`, `LOGIN_CODE_EXPIRED`,
  `LOGIN_CODE_INVALID`, `LOGIN_IN_PROGRESS`, `RATE_LIMITED`, `VALIDATION_ERROR`, `CANCELLED`.
- **Do servidor para conta:** `ACCOUNT_REQUIRED`, `EMAIL_NOT_VERIFIED`, `NICKNAME_REQUIRED`.

`message` e texto de apoio para log, nao contrato. Nunca traz e-mail, senha nem segredo.

## Transporte HTTP

`ChumGamesHttp` e o unico ponto de rede do addon. Ele devolve um `ChumGamesHttpResponse` com `ok`, `status`, `json` e
um erro classificado (`OFFLINE`, `TIMEOUT`, `CANCELLED` ou `HTTP`). Chame `cancel()` para abortar todas as requisicoes
pendentes; elas retornam `CANCELLED` e nenhum no fica para tras.

Para testes, substitua o transporte por um duplo que herde de `ChumGamesHttp`. Assim o `ChumGamesAuth` funciona sem rede
real.

## Regras do addon

- Nao use `randomize`, `randi`, `randf` (nem as variantes `_range`) nem `Thread` no codigo do addon.
- Nao use GDExtension.
- Todas as declaracoes e retornos de funcao sao tipados.
