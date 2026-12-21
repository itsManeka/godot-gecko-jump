# Plugin Android GeckoGoogle (login Google nativo)

Plugin v2 do Godot 4.7 em Kotlin que abre o seletor de contas do Google (Credential Manager) por cima do jogo e devolve
um ID token. Codigo so deste repo, sem plugin ou binario de terceiro. A pasta tem `.gdignore`: o Godot nao a importa.

## API (singleton `GeckoGoogle`, so no Android com o plugin)

| Item | Detalhe |
| --- | --- |
| `signIn(webClientId: String, nonce: String)` | abre a folha nativa (`GetSignInWithGoogleOption`, fluxo de botao); `webClientId` e o `serverClientId`; o nonce vai ao Google como recebido, sem hash. Chamada com outra em andamento nao abre segunda folha (falha com `unknown`). |
| sinal `sign_in_success(id_token: String)` | login concluido |
| sinal `sign_in_failed(code: String)` | `cancelled`, `no_credential`, `unsupported`, `network` ou `unknown` |

Uso no GDScript: `Engine.has_singleton("GeckoGoogle")`, `Engine.get_singleton("GeckoGoogle")`, conectar os dois sinais e chamar `signIn`.

O unico log do plugin e um `Log.w` no erro do Credential Manager, so com o tipo da excecao e o codigo mapeado: token, nonce, e-mail e mensagem nunca saem dele (teste `test/test_plugin_google_nativo.gd` varre a fonte). Qualquer `GetCredentialException` sem rede validada (`ConnectivityManager`, `NET_CAPABILITY_VALIDATED`; permissao `ACCESS_NETWORK_STATE`) vira `network`: offline, o Google Play Services falha o reauth e o Credential Manager o entrega com tipos variados, inclusive o do cancelamento.

## Build (reprodutivel a partir da fonte)

Requisitos: JDK 21 (o do editor, `export/android/java_sdk_path`) e o Android SDK (plataforma 36).

```
cd android/plugin-google
JAVA_HOME=<jdk> ANDROID_HOME=<sdk> ./gradlew --no-daemon copiarAar
```

Gera `addons/gecko_google/bin/gecko-google.aar` (ignorado pelo git). Sem o AAR o export Android falha com erro explicito.

## Como entra no APK/AAB

`addons/gecko_google/` (habilitado em `[editor_plugins]` do `project.godot`) registra um `EditorExportPlugin` que, so no
Android, inclui o AAR e as dependencias `androidx.credentials`, `credentials-play-services-auth` e `googleid` (versoes
exatas em `addons/gecko_google/export_logica.gd` e neste `build.gradle`; mantenha as duas listas iguais). `android/build/`
(template regenerado) nunca e editado. As presets excluem `addons/gecko_google/*` do `.pck`.

Versoes: `org.godotengine:godot:4.7.2.stable` (`compileOnly`, igual ao editor), `androidx.credentials` 1.6.0, `googleid` 1.2.1
(estaveis no Google Maven). `googleid` 1.2.1 foi compilada com Kotlin 2.4 e o compilador e o 2.1.21 (o do template do Godot, que le
metadata ate 2.2), por isso o `-Xskip-metadata-version-check`. A flag esconde incompatibilidade: retire-a quando o Kotlin do template
ler a metadata da `googleid`, e ao subir `googleid` ou `credentials` recompile o AAR e teste o login num aparelho.

O `distributionSha256Sum` do wrapper e o publicado em `services.gradle.org/distributions/gradle-<versao>-bin.zip.sha256`: ao trocar a
versao do Gradle, troque os dois.
