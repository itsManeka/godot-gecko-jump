# ChumGames para Godot 4.7.2

Addon oficial do ChumGames para Godot 4.7.2 (GDScript). Oferece autenticacao anonima, com a sessao guardada no
dispositivo e renovada sozinha quando expira; envio de pontuacoes com fila offline; rankings, posicao propria, apelido
e exclusao de dados (LGPD).

## Instalacao

1. Copie a pasta `addons/chumgames/` inteira para a pasta `addons/` do seu projeto Godot. Mantenha os arquivos `.uid`
   junto dos scripts.
2. Abra o projeto e ative o plugin em **Projeto > Configuracoes do Projeto > Plugins**.
3. Requisito: Godot 4.7.2. O addon usa GDScript 2.0 tipado.

## Configuracao

Toda a comunicacao com o servidor sai de um `ChumGamesConfig`. Para trocar de ambiente, troque a configuracao; o
restante do codigo permanece igual.

- **Emulador local:** `ChumGamesConfig.for_emulator()` aponta para o Auth Emulator na porta 9139 e para a API local.
- **Desenvolvimento:** `ChumGamesConfig.for_dev(api_base_url, firebase_api_key, game_id)` usa o Auth real do Google
  com a API do ambiente de dev.
- **Producao:** `ChumGamesConfig.for_prod(api_base_url, firebase_api_key, game_id)` usa o Auth real do Google com a
  API de producao.

```gdscript
var config: ChumGamesConfig = ChumGamesConfig.for_dev(
	"https://api.exemplo.dev", "SUA_API_KEY_WEB", "meu-jogo"
)
var erro: String = config.validate()
if not erro.is_empty():
	push_warning(erro)
```

`validate()` devolve vazio quando a configuracao esta completa; senao informa o nome do campo que falta ou e invalido.
As URLs exigem `https://`; `http://` so e aceito para `localhost` e `127.0.0.1` (emulador). Uma URL com usuario
embutido (`http://localhost@outro-host`) e recusada. O timeout das requisicoes fica em `timeout_seconds` (padrao
10 segundos).

`ChumGamesAuth` confere a configuracao antes de cada requisicao: com a configuracao invalida, ele nao envia nada,
devolve vazio e emite `auth_failed` com a mensagem de `validate()`.

A chave `firebase_api_key` e a chave publica de API Web do projeto Firebase. Ela nao e segredo, mas nao deve ser
trocada por credenciais de administrador.

## Autenticacao anonima

`ChumGamesAuth` cria uma conta anonima na primeira execucao e mantem a sessao entre execucoes.

```gdscript
var http: ChumGamesHttp = ChumGamesHttp.new()
add_child(http)
var auth: ChumGamesAuth = ChumGamesAuth.new(config, http)
auth.signed_in.connect(func(uid: String) -> void: print("Conectado: ", uid))
auth.auth_failed.connect(func(motivo: String) -> void: print("Sem sessao: ", motivo))

var id_token: String = await auth.ensure_session()
```

- `ensure_session()` devolve um token valido. Carrega a sessao salva, cria uma conta se nao houver sessao e renova o
  token quando faltam menos de 60 segundos para ele expirar.
- `handle_unauthorized()` renova a sessao uma vez. Chame quando o servidor responder `401` a uma requisicao sua.
- `clear_session()` encerra a sessao local e apaga os dados salvos.
- `uid`, `id_token`, `expires_at` e `is_authenticated` informam o estado atual.

A sessao fica no arquivo `user://chumgames_auth.cfg`. A gravacao e feita em um arquivo temporario e so depois
substitui a sessao anterior. Um arquivo corrompido e tratado como ausencia de sessao.

### Sem conexao

Quando o dispositivo esta offline ou a requisicao expira, `ensure_session()` devolve vazio e emite `auth_failed`.
A sessao salva continua intacta, e o jogo segue sem bloqueio. Trate esse caso como modo offline. Os avisos saem como
aviso do Godot, nao como erro.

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
	print("sem conexao: pontuacao guardada para enviar depois")
```

- `submit_score(mode_id, score, duration_ms, seed = null)` nunca bloqueia o jogo por falta de rede. `seed` aceita
  `null`, `int` ou `String`.
- O `state` do resultado e `SENT`, `QUEUED`, `DROPPED` ou `ERROR`. `DROPPED` traz o motivo em `error_code`.
- A fila fica em `user://chumgames_queue.json`. Ela guarda um envio por conta, jogo e modo (o de maior score), no
  maximo 50 itens. Envio feito antes do primeiro login vai com a conta da sessao que o enviar; envio de outra conta
  anonima nunca sai com a conta atual e e descartado com `SESSION_CHANGED`. Se a sessao mudar entre um envio sem conta e o
  envio real, o score vai para a conta nova. Ao autenticar, e a cada envio, a fila e enviada em ordem.
- Sinais do Client (e da fachada `ChumGames`): `score_submitted(result)`, `score_flushed(game_id, mode_id, score)` quando
  um envio da fila e aceito, e `score_dropped(game_id, mode_id, error_code)` quando um envio e descartado.
  O envio da fila disparado ao autenticar (inclusive o de itens de sessoes anteriores) nao tem valor de retorno: o
  resultado chega so pelos sinais `score_flushed` e `score_dropped`.

Respostas `400`, `403`, `404`, `409`, `413` e `422` descartam o envio. `401` renova a sessao e tenta de novo uma vez.
`429`, `408`, `5xx`, offline e timeout mantem o envio na fila. Detalhes no repositorio do ChumGames, em
`architecture/addon-godot.md`.

## Ranking, apelido e dados

```gdscript
var board: ChumGamesClient.Result = await client.get_leaderboard("classic", "all", 10)
var mine: ChumGamesClient.Result = await client.get_my_rank("classic", "all")
var perfil: ChumGamesClient.Result = await client.get_profile()
var apelido: ChumGamesClient.Result = await client.set_nickname("Ana")
var apagado: ChumGamesClient.Result = await client.delete_my_data()
```

- `get_leaderboard(mode_id, scope = "all", limit = 20)`: `scope` e `all`, `daily` ou `weekly`; `limit` de 1 a 50. Os
  itens ficam em `board.data["items"]`, cada um com `rank`, `nickname`, `score` e `updatedAt`.
- `get_my_rank(mode_id, scope = "all")`: `data` igual a `null` quando o jogador ainda nao tem ranking.
- `set_nickname(nickname)` e `get_profile()`: apelido de 3 a 24 caracteres, sem palavroes.
- `delete_my_data()`: apaga os dados no servidor e, so depois da confirmacao, limpa a sessao e a fila locais. Em falha
  de rede, nada local e apagado.

Codigos locais de `error_code`: `INVALID_CONFIG`, `INVALID_MODE`, `INVALID_SCOPE`, `INVALID_LIMIT`, `INVALID_ENTRY`
(seed acima de 256 unidades UTF-16, ou `game_id`/`mode_id` acima de 64, contados como no servidor; o envio nao sai do dispositivo),
`INVALID_RESPONSE`, `OFFLINE`, `TIMEOUT`, `CANCELLED`, `NOT_CONFIGURED` (fachada sem config), `SESSION_CHANGED`
(envio da fila feito por outra conta, descartado) e `HTTP_<status>`. Codigos
de erro do servidor seguem a tabela de `architecture/api-ranking.md` no repositorio do ChumGames.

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
