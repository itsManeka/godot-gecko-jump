# 🦎 Gecko Jump

<div align="center">

![Godot Engine](https://img.shields.io/badge/Godot-4.7-blue?logo=godot-engine&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-PC-orange.svg)

_Um jogo de plataforma colorido e dinâmico desenvolvido em Godot Engine!_

[🎮 Como Jogar](#-como-jogar) • [📱 Download](#-download) • [🛠️ Tecnologias](#️-tecnologias-utilizadas) • [🌍 English](#-english-version)

</div>

## 📖 Descrição

**Gecko Jump** é um jogo de plataforma onde você controla um camaleão confuso que muda de cor!

### 🎯 Objetivo

- **Pular apenas nas plataformas da mesma cor** que o Gecko — cada cor tem também um padrão próprio (mel e flores,
  grama, gelo e cristais, cobertura e cogumelos), para dar para jogar sem depender só da cor
- **Ganhar pontos** a cada plataforma nova que tocar
- **Mudar de cor automaticamente** após cada pulo bem-sucedido — a cor nova sempre existe numa plataforma da linha de cima
- **Sobreviver** o máximo de tempo possível descendo pelas plataformas
- **Aguentar a dificuldade**: a dificuldade sobe aos poucos, com os pontos ou o tempo de partida (o que andar mais
  rápido), até o teto aos 150 pontos ou 225 segundos. As novidades entram aos poucos, todas antes dos 50 pontos:
  linhas em velocidades diferentes (8), plataformas que desmoronam pouco depois do pouso, tremendo e rachando antes de
  cair em pedaços (16), plataformas que oscilam para os lados (24), plataformas que trocam de cor sozinhas, piscando na
  próxima cor logo antes da troca, com a cor parada enquanto o gecko está em cima (32), vai-e-vem (40) e plataformas
  que somem e voltam (48); as plataformas também ficam mais estreitas
- **Ver o cenário mudar**: o fundo em parallax passa de floresta e cachoeira para céu azul e nuvens (52,5 pontos), pôr
  do sol (105) e noite estrelada com aurora (150), num esmaecimento; no Zen o cenário é sorteado e fica o mesmo a
  partida inteira
- **Bater o recorde**: a maior pontuação fica salva e continua lá quando você abre o jogo de novo

## 🎮 Controles

| Ação                    | Teclas                           | Toque                                     |
| ----------------------- | -------------------------------- | ----------------------------------------- |
| **Pular**               | `Espaço`, `W` ou `↑`             | Depende do modo de toque (abaixo)         |
| **Mover para Esquerda** | `A` ou `←`                       | Depende do modo de toque (abaixo)         |
| **Mover para Direita**  | `D` ou `→`                       | Depende do modo de toque (abaixo)         |
| **Pausar / Continuar**  | `Esc` ou `P` (start no controle) | Botão de pausa no canto superior esquerdo |

O toque tem dois modos, escolhidos em **Opções → Toque** (o padrão é Joy invisível):

- **Flick — arrastar + flick (um polegar):** arraste para um lado para andar; um movimento rápido para cima pula, reto
  com o dedo parado ou na diagonal com o dedo deslocado. Arrastar o dedo para cima sem parar dá um pulo só; para pular
  de novo, pare o dedo ou desça um pouco antes do próximo flick.
- **Joy invisível — dois polegares:** a metade esquerda dirige pelo arraste; a metade direita pula ao tocar.

A partida também pausa sozinha quando a janela ou a aba perde o foco, ou quando o app vai para segundo plano. Para
voltar, use **Continuar**, `Esc` ou `P`. No desktop, o botão de pausa e o menu de pausa também aceitam clique do mouse.

Na pausa há **Continuar**, **Reiniciar**, **Opções** e **Sair**. **Reiniciar** começa uma partida nova no mesmo modo, sem
passar pelo menu. **Sair** volta ao menu. Nos modos Clássico, Puro e Contra o tempo, sair ou reiniciar grava o recorde
com os pontos da partida, sem som de derrota; no Zen não grava nada. No Desafio diário não há **Reiniciar** (a tentativa
já foi gasta no **Jogar**), e **Sair** volta ao menu sem gravar: o resultado do dia fica em 0.

Ao perder, aparece o **Fim de jogo**, com a pontuação, duas linhas sobre o envio ao ranking e três botões: **Jogar de novo** (não aparece no Desafio diário), **Ver ranking** (abre o ranking do dia) e **Menu**. A rede nunca segura os botões: se o envio demorar ou não houver conexão, o jogo segue normalmente. No Zen não há essa tela, porque a queda só devolve o gecko a uma plataforma.

**Opções** (botão no menu inicial, entre **Jogar** e **Ranking**, ou no menu de pausa): volume da música e dos efeitos sonoros, de
0 (mudo) a 100%, por arrasto ou com `←`/`→`, e o modo de toque (Flick ou Joy invisível). Com o modo Flick ativo aparece também a
**Sensibilidade** do arraste e do flick (de 0,5x a 2x; maior = gesto menor basta). Volumes, modo e sensibilidade
ficam salvos e continuam valendo quando você abre o jogo de novo.
No menu, `↓` leva o foco até **Opções** e `Enter` abre a tela.

Na primeira partida, uma aula de 10 passos ensina o jogo: andar, pular, borda, cor, troca, power-up, plataforma que racha,
plataforma que muda de cor, plataforma que pisca e subir. O mundo fica parado e não há derrota (cair só devolve o gecko a
uma plataforma); no último passo a tela volta a descer e três pousos seguidos concluem a aula, que também pode ser
encerrada em **Pular**. Sem touchscreen, a aula ensina com as teclas (setas e `Espaço`). Para vê-la de novo, use
**Opções > Ver tutorial**.

No menu inicial, o botão **Modo: <nome>** (logo acima do **Jogar**) abre a tela de modos. Cada modo tem uma ilustração
própria e a descrição inteira. Arraste para os lados ou use as setas para trocar o modo; **OK** confirma e a próxima partida usa o modo escolhido. Com o teclado, `↑` leva o foco ao botão, `Enter` abre a tela, `←`/`→` trocam o modo e `Enter`, `Esc` ou `P` confirmam. Hoje dá para jogar o **Clássico**, o **Puro**, o **Contra o tempo**, o **Zen** e o **Desafio diário**.

O botão **Ranking** (abaixo de **Opções** no menu inicial) abre a tela de ranking: as setas trocam o modo e as abas
**Geral**, **Semana** e **Hoje** trocam o período (o Desafio diário mostra só **Hoje**; o Zen não tem ranking). A lista
mostra o top 20 com a sua linha destacada como **Você** e, se você estiver fora do top, a sua posição no rodapé. Sem rede, a
tela avisa e oferece **Tentar de novo**; no Desafio diário já enviado, o rodapé mostra quanto falta para o próximo envio. Quando
o rodapé mostra o apelido, tocá-lo troca o nome que aparece no ranking (o apelido também se troca em **Opções > Privacidade**).
Com o teclado, `↓` a partir de **Opções** leva ao **Ranking**; o **X** no canto, `Esc` ou `P` fecham a tela.
Apelidos longos aparecem cortados no meio (começo, `...` e final), para distinguir nomes parecidos.

A **conta** é opcional: jogar, guardar o recorde e ver o ranking não pedem conta, mas para a pontuação ir ao ranking é
preciso entrar com e-mail e senha ou com o Google, com o e-mail confirmado e um apelido. Sem conta, o **Fim de jogo** avisa
que a pontuação não foi ao ranking e oferece **Entrar ou criar conta**, o rodapé do ranking mostra **Entrar para aparecer**
e **Opções > Privacidade** tem a linha **Conta**. Nenhum desses convites bloqueia o jogo, e **Voltar** sempre segue sem
conta. A tela **Conta** oferece **Entrar com e-mail**, **Criar conta** (com recuperação de senha e confirmação do e-mail) e
**Entrar com Google**: no Android, a lista de contas do Google abre por cima do jogo; se ela não abrir, **Entrar pelo
navegador** segue pelo código. No navegador e no computador, o jogo mostra um código e abre a página do login, e você confere
se ela mostra o mesmo código. Ao
entrar numa conta que já existe, o seu melhor recorde de cada modo (menos Desafio diário e Zen) é enviado a ela. Com a
conta aberta, a tela mostra **Excluir conta (site)**.

## ⚡ Modos e Power-ups

### Modos de jogo

| Modo               | Como se joga                                                                                                                                                                                                                |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Clássico**       | A partida de sempre: pule, suba o máximo que puder e não caia.                                                                                                                                                              |
| **Puro**           | O Clássico sem power-ups: só você, o pulo e a cor.                                                                                                                                                                          |
| **Contra o tempo** | Pontue o máximo antes do relógio zerar (60 s).                                                                                                                                                                              |
| **Zen**            | Sem pressa e sem derrota: a tela não sobe sozinha e, se você cair, o gecko volta para a última plataforma em que pisou. Sem power-ups e sem recorde; o menu mostra só os pontos da partida atual, sem **Melhor pontuação**. |
| **Desafio diário** | Uma tentativa por dia, com a fase sorteada pela data; o resultado vale só para hoje. Sem power-ups e sem **Reiniciar** na pausa.                                                                                            |

Cada modo guarda o seu próprio recorde (o melhor pouso), menos o Zen, que não grava recorde, e o Desafio diário, que
guarda só o resultado do dia.

### Power-ups

De vez em quando, uma plataforma elegível traz um power-up (ícone em branco e preto, no topo da plataforma). Enquanto
ele está ativo, o HUD mostra o ícone e uma barra com o tempo que resta:

| Power-up           | Efeito                                                                                                                                                                                |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Camaleão**       | Por 5 s, o gecko pousa em plataformas de qualquer cor. Enquanto dura, ele pisca pelas quatro cores com brilhos em volta; no último segundo volta à cor real, avisando que vai acabar. |
| **Desacelera**     | Por 5 s, a tela sobe (e a dificuldade avança) pela metade da velocidade. Enquanto dura, o céu e as nuvens ficam num tom frio e as partículas do fundo caem mais devagar.              |
| **Segunda chance** | Uma carga única: se o gecko cair, ele volta em vez de acabar a partida.                                                                                                               |

No **Puro**, no **Zen** e no **Desafio diário** não há power-ups.

## 🚀 Como Jogar

1. Pressione qualquer tecla de pulo (ou toque na tela) para começar
2. Use as setas ou WASD para mover o Gecko; ao sair por uma lateral da tela, ele reaparece pela outra
3. Pule apenas em plataformas da mesma cor que o Gecko
4. Evite cair ou tocar plataformas de cores diferentes
5. Quanto mais você pontua e mais tempo sobrevive, mais rápido a tela sobe e as plataformas andam; cada partida recomeça no ritmo inicial
6. Tente alcançar a maior pontuação possível!

## 📱 Download

> 🎮 **Versão web 1.0.1 publicada no itch.io** - a versão Android está testada em aparelho e ainda não foi publicada na Play Store.

Para jogar no navegador, abra a [página do jogo no itch.io](https://itsmaneka.itch.io/gecko-jump). Uma tag `vX.Y.Z` publica o build nessa página.

Para jogar pelo repositório:

1. Clone este repositório
2. Abra o projeto no Godot Engine 4.7.2
3. Execute a cena principal `scenes/Stage.tscn`

Para gerar a versão web (sem threads):

1. Instale os export templates do Godot 4.7.2 (`Web`, sem threads)
2. Na raiz do projeto, rode o export substituindo `<godot>` pelo executável do Godot 4.7.2:
   ```
   <godot> --headless --path . --export-release "Web" export/web/index.html
   ```
   Depois do export, rode o script que corrige o áudio do `index.js` gerado (detalhes em [`architecture/export-web.md`](architecture/export-web.md)); sem ele, o navegador pode registrar um erro de áudio quando a memória cresce:
   ```
   node .export-web-post.mjs export/web
   ```
3. Sirva a pasta `export/web/` por um servidor estático local, por exemplo `npx serve export/web`. Não abra o `index.html` direto pelo navegador (`file://`): o carregamento do `.wasm`/`.pck` falha.

## 🛠️ Tecnologias Utilizadas

- **Engine:** Godot Engine 4.7.2
- **Linguagem:** GDScript
- **Resolução:** retrato, 360 px de largura e altura que acompanha a tela do aparelho (mínimo 640), com escala inteira para manter o pixel quadrado; em janela mais larga (desktop, navegador), a área de jogo fica centralizada com barras laterais
- **Áudio:** efeitos sonoros retrô no bus `SFX` (pulo, derrota, pouso que pontua, subida de estágio, plataforma que racha e cai, power-ups e cliques e foco de menu), todos autorais e reproduzíveis (`sounds/*.sfx.json`), com licença em `sounds/LICENSES.md`

## 📁 Estrutura do Projeto

```
godot-gecko-jump/
├── assets/           # Sprites e recursos visuais
├── scenes/          # Cenas do Godot (.tscn) e scripts (.gd)
├── scripts/         # Scripts globais e classes de logica (Global.gd, Enums.gd, ScoreKeeper.gd, BestScoreStore.gd, PlatformTypePicker.gd)
├── test/            # Testes automatizados (GUT)
├── addons/          # Addon GUT v9.7.1 (framework de testes; idêntico à tag v9.7.1, commit aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605)
├── sounds/          # Efeitos sonoros
├── fonts/           # Fontes personalizadas
└── project.godot    # Arquivo de projeto do Godot
```

## 📱 Compatibilidade

A tela é pensada para celular (retrato, 360 px de largura) e o jogo aceita toque (dois modos), além de teclado.

**Requisitos:**

- Godot Engine 4.7.2
- Sistema operacional: Windows, Linux, macOS

## 🔧 Desenvolvimento e CI

Pull requests para `main` e pushes em `main` que mudem arquivos fora de Markdown e de `docs/` rodam o workflow
[`CI`](.github/workflows/ci.yml), com tres jobs:

- **verify**: roda o oraculo `node .verify.mjs ci` (import, compilacao dos scripts, testes GUT e execucao de 10 s) com o Godot 4.7.2.
- **export-web**: so comeca com o `verify` verde. Exporta o preset `Web` (sem threads) para `export/web/` e confere que `index.html`, um `.wasm` e um `.pck` existem e nao estao vazios. Em tag `v*` o job tambem publica o build no itch.io; o passo a passo esta em [`wiki/publicacao-itch.md`](wiki/publicacao-itch.md).
- **CI**: agregador; falha se qualquer um dos dois jobs anteriores falhar.

### Limpeza de branch apos o merge

O workflow [`Delete Merged Branch`](.github/workflows/delete-merged-branch.yml) apaga o branch de um PR mergeado quando todos
os commits dele ja estao na base (merge commit). Com squash ou rebase o branch fica, e o resumo do run diz o motivo.
Branch de fork, `main` e branch usado por outro PR aberto nunca sao apagados.

### Baixar o build web de um PR

Na pagina do PR, abra o run do `CI` e baixe o artefato `export-web` na secao _Artifacts_ (guardado por 7 dias).
Descompacte e sirva a pasta por um servidor estatico, como na secao Download.

### Rodar o oraculo localmente

Aponte a variavel `GODOT_PATH` para o executavel do Godot 4.7.2 e rode na raiz do projeto:

```
GODOT_PATH=/caminho/para/Godot_v4.7.2-stable_linux.x86_64 node .verify.mjs ci
```

No Windows, defina `GODOT_PATH` com o caminho do executavel antes de rodar o mesmo comando.

### Lote de medicao do bot

Um bot joga a partida real no modo Classico (perfis `perfeito`, `dono` e `casual`) para medir quais estagios e mecanicas
os jogadores alcancam com uma curva de dificuldade. Fica fora da suite de testes e roda em fatias de sementes; cada fatia
e um processo Godot (`GODOT_PATH`), e `juntar` gera o `medicao.json` com o resultado por curva e perfil:

```
node test/medicao/rodar-lote.mjs fatia --perfil dono --de 1 --ate 40
node test/medicao/rodar-lote.mjs juntar
```

A saida fica em `export/medicao/` (`--pasta` muda o destino), `--curva res://<arquivo>.tres` mede outra curva e
`--atraso`/`--erro`/`--forma` trocam, na calibracao, o tempo de reacao (ticks), o erro de mira (px) e a variacao entre
partidas do perfil (cada partida multiplica atraso e erro por um fator sorteado pela semente; o desvio fica em
`parametros.forma_desvio` e o fator de cada partida em `forma`).

### Ranking online

O jogo envia pontuacoes ao ranking online (ChumGames) nos modos Classico, Puro, Contra o tempo e Desafio diario; o Zen
e partidas com parametro de debug nunca enviam. Sem rede, a pontuacao fica numa fila local e e reenviada na proxima
partida; a derrota e a recarga nunca esperam a rede. O envio exige conta real com e-mail verificado e apelido; sem isso o
servidor bloqueia e o jogo convida a entrar, sem travar. Decisao completa em [`docs/adr/0017`](docs/adr/0017-ranking-online-politica-de-envio-e-ambientes.md)
e [`docs/adr/0023`](docs/adr/0023-conta-no-ranking-online.md).

O ranking so liga com um arquivo local `ranking_local.cfg` na raiz do projeto (fora do git: o repositorio e publico e o
arquivo leva a chave web do Firebase). Copie `ranking_local.cfg.example` para `ranking_local.cfg`, escolha o
`ambiente` (`dev`, ou `emulador` so em build de debug; `prod` e o do build publicado, gerado pelo script `.github/scripts/gerar-ranking-cfg.mjs`, nao se preenche a mao) e preencha `api_base_url` (em `dev`, so
`https://chumgames-dev.web.app`) e `firebase_api_key`. Sem o arquivo, ou
com ele invalido, o ranking fica desligado e o jogo funciona normalmente. Testes, `game-bot` e smokes desligam o
ranking sozinhos. As regras e armadilhas do ranking estao em [`architecture/ranking-online.md`](architecture/ranking-online.md).

Os roteiros `ranking`, `privacidade`, `derrota-ranking` e `derrota-ver-ranking` (em `test/smoke/`) provam que a tela de
ranking, a subtela de Privacidade e o overlay de derrota abrem e nao travam com o ranking indisponivel. Os roteiros
`apelido`, `apagar-dados` e `ranking-foco` ligam o ranking so em build debug com `?ranking=falso` (nativo: `-- --ranking=falso`),
que troca o backend por um falso em memoria, sem rede; em release o parametro e ignorado. Junto dele, `?conta=` (`anonima`,
`real`, `sem-apelido` ou `nao-verificada`) escolhe o estado da conta simulada; os roteiros `conta-entrada`, `conta-google`
e `derrota-convite-sem-conta` usam os dois. Nenhum smoke exercita rede nem CORS. Para conferir o ranking de verdade, rode contra o backend de
desenvolvimento, fora de automacao: com `ranking_local.cfg` em `dev`, jogue no Godot (janela) e no export web servido por
`localhost`, entre com uma conta de e-mail confirmado (ou pelo Google), bata recordes nos modos Classico e Puro e confira a tela de
ranking, o apelido, o convite sem conta, a verificacao de e-mail, a fila offline (cortar a rede, perder uma partida, religar), o Diario ja enviado e, na Privacidade,
**Ver politica** e **Apagar meus dados**. O backend de desenvolvimento aceita as origens `https://chumgames-dev.web.app` e
`localhost`; o backend de producao aceita a origem do itch.io e o proprio host de prod, sem `localhost`.

Para publicar com ranking, o workflow `CI` gera o `ranking_local.cfg` de `prod` antes do `--export-release`, so em tag
`v*`, com a chave de um secret do Environment `prod`. Em pull request e na `main` o export sai sem o arquivo, com o ranking desligado.

Uma tag `vX.Y.Z-rc.N` publica o build na pagina de teste do itch.io e uma tag `vX.Y.Z` na pagina do jogo. Outro formato de tag nao publica. Os secrets, as variaveis e o painel do itch.io estao em [`wiki/publicacao-itch.md`](wiki/publicacao-itch.md).

### Jogar no celular fora de casa

Para testar o export web no celular sem deploy, suba-o por um túnel HTTPS temporário. Passo a passo em
[`wiki/playtest-remoto-por-tunel.md`](wiki/playtest-remoto-por-tunel.md).

### Build Android (APK e AAB)

Pré-requisitos, na máquina de build (fora do repo):

- JDK 21 (Liberica testado com o Gradle do Godot 4.7.2).
- Android SDK com build-tools 36.1.0, NDK 29.0.14206865, CMake 3.22.1 e platform android-36. Caminhos em `editor_settings-4.7.tres` (`export/android/java_sdk_path` e `export/android/android_sdk_path`).
- Export templates do Godot 4.7.2 instalados.
- Plugin do login Google compilado (o AAR é ignorado pelo git; sem ele o export Android falha com erro): `cd android/plugin-google` e `JAVA_HOME=<jdk> ANDROID_HOME=<sdk> ./gradlew --no-daemon copiarAar`. Recompile quando a fonte do plugin mudar. Detalhes em [`android/plugin-google/README.md`](android/plugin-google/README.md).

Login Google nativo (opcional no build; sem isto o jogo usa o login pelo navegador):

- `google_web_client_id` no `ranking_local.cfg`: o client ID **web** do provedor Google do projeto Firebase do ambiente. O de produção entra pela variável `GECKO_GOOGLE_WEB_CLIENT_ID` do `gerar-ranking-cfg.mjs`.
- O projeto Firebase precisa do app Android `com.chumgames.geckojump` com o SHA-1 da keystore que assina: o de debug está registrado no `chumgames-dev` e o de release no `chumgames-prod`. Uma build assinada por outra chave (ex.: a do Play App Signing) exige registrar o SHA-1 dela.

Keystores (nunca no git, nunca no `export_presets.cfg`):

- Debug: `%APPDATA%/Godot/keystores/debug.keystore`, alias `androiddebugkey`, senha padrão do Godot.
- Release: keystore numa pasta fora de qualquer repositório (ex.: `D:/android/keys/gecko-jump/`), alias `geckojump`.
- Os campos `keystore/*` dos presets ficam vazios. As credenciais entram por variáveis de ambiente, só no processo do build: `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` e `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` (e as `GODOT_ANDROID_KEYSTORE_DEBUG_*` para o debug). A senha do keystore e a da chave devem ser iguais. Nunca escreva a senha em arquivo do repo, em log ou em comando colado no chat.
- Impressões digitais (públicas, para conferir o certificado):

| Keystore | SHA-1                                                         | SHA-256                                                                                           |
| -------- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| Debug    | `40:84:65:62:7A:F6:D4:E0:7B:8F:0F:22:3E:50:12:0C:31:D5:9A:CE` | `76:BC:F1:C8:3F:3B:38:67:58:BD:0C:8E:FF:37:87:19:AA:94:86:94:50:DC:46:02:7B:7E:53:E6:13:85:46:1D` |
| Release  | `41:93:55:59:6A:5A:B4:3A:22:21:9E:AA:99:0B:4E:86:CD:19:A0:AD` | `FB:AB:FA:B1:38:EB:53:4F:2D:35:27:31:82:88:B0:28:24:F9:28:FC:21:F2:48:49:72:20:B0:D6:25:97:3A:47` |

Gerar. Rode um comando por vez. O Godot pode ficar pendurado depois de concluir o export: use limite de tempo e confira o resultado pelo arquivo e pela linha `[ DONE ] export` no log. O `--install-android-build-template` vai só no primeiro export (ele recria `android/build/`):

```
timeout 900 <godot> --headless --path . --install-android-build-template --export-release "Android" export/android/gecko-jump.apk
timeout 900 <godot> --headless --path . --export-release "Android AAB" export/android/gecko-jump.aab
timeout 900 <godot> --headless --path . --export-debug "Android" export/android/gecko-jump-debug.apk
```

Conferir (exit 0 sozinho não basta):

```
apksigner verify --print-certs export/android/gecko-jump.apk
jarsigner -verify export/android/gecko-jump.aab
aapt dump badging export/android/gecko-jump.apk
aapt dump permissions export/android/gecko-jump.apk
```

- `apksigner`: o SHA-256 do certificado tem de ser o de **release** da tabela. O Godot assina com o esquema v2; `apksigner verify` mostra qual esquema verificou.
- `aapt dump badging`: package `com.chumgames.geckojump`, versionCode 2, versionName 1.0.1, minSdkVersion 29, targetSdkVersion 36, orientação retrato.
- `aapt dump permissions`: `INTERNET`; `ACCESS_NETWORK_STATE`, do plugin do login Google; `USE_BIOMETRIC` e `USE_FINGERPRINT`, da biblioteca do Google; e `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`, própria do app. Qualquer outra é inesperada.

Guarda da keystore de release:

- Nunca no git: o `.gitignore` ignora `*.keystore`, `*.jks` e `*.p12`, e `git ls-files` não pode listar keystore, `.apk` ou `.aab`.
- A pasta da keystore não pode estar sob nenhum repositório git (`git -C <pasta> rev-parse` deve falhar).
- Backup obrigatório em pelo menos 2 locais fora da máquina e do git, com a senha e o alias guardados separados do arquivo.
- Perda da keystore de release = não há como publicar atualização do mesmo app. Vale para o AAB da Play Store também.
- Não assine release com a keystore de debug: confira o SHA-256 acima.
- `android/build/` é ignorado pelo git. Se sumir, recrie com `--install-android-build-template`.
- O APK e o AAB gerados localmente embarcam o `ranking_local.cfg` local (dev): não distribua. O build de produção sai com o `ranking_local.cfg` de produção.

Estado: APK 1.0.1 conferido num Galaxy S23. O de debug passou no login Google (lista de contas, cancelar, sem internet e reserva pelo navegador) contra o ambiente de desenvolvimento. O de release passou em produção: toque nos dois modos, recorde salvo depois de forçar a parada, login, ranking e volta do segundo plano. Falta a publicação na Play Store (E8).

### Registro local de partidas

Cada partida encerrada (queda, fim do Contra o tempo, Sair ou Reiniciar pela pausa) é guardada no aparelho, só em build de **debug** (o jogo publicado não grava), em `user://registro_partidas.json` (no Android, `files/registro_partidas.json` do app): data e hora (UTC), pontos, duração, modo, semente, estágio alcançado e o que o disparou, mecânicas que apareceram, versão da curva de dificuldade e motivo do encerramento. Ficam as 100 partidas mais recentes. Cada registro também sai como uma linha de log com o prefixo `GECKO_PARTIDA ` (logcat no Android). Partidas com tutorial ou com parâmetros de debug ficam de fora. Nada é enviado à rede.

Para ler o registro no aparelho, use o APK de **debug** (ser uma build de debug não deixa as partidas de fora). Gere-o como em "Build Android" e, com o cabo e a depuração USB ligada:

```
adb install -r export/android/gecko-jump-debug.apk
adb exec-out run-as com.chumgames.geckojump cat files/registro_partidas.json
```

Se o aparelho tiver o APK de release, a instalação falha por causa da assinatura: é preciso desinstalar o app antes, o que **apaga os dados locais** (recordes e registro).

### Smoke do build web

O roteiro `test/smoke/gecko.smoke.json` joga o export web num navegador headless (iniciar, pular, morrer, reiniciar,
pular) e acusa erro de pagina, recurso faltando e tela congelada. Rode-o sobre a pasta do export (`export/web/`) com o
`game-smoke.mjs` do dev-workspace: `node <dev-workspace>/.claude/scripts/game-smoke.mjs export/web --spec=test/smoke/gecko.smoke.json --out=<pasta dos prints>`.

Os roteiros conferem o estado da partida, nao so a tela. Isso so funciona no export web de **debug**; o build de
release (o publicado) ignora os parametros abaixo e nao publica nada. No Godot nativo de **debug**, os mesmos parametros valem como argumentos de usuario depois de `--` (ex.: `godot --path . -- --seed=42 --semderrota=1`); `--nome` sem valor equivale a `?nome` (nao liga o modo: so o valor exato de cada parametro liga), e o build de release ignora:

- `?seed=<numero>` no `path` do roteiro fixa o sorteio de cores e plataformas. Todo roteiro leva uma seed.
- `?semderrota=1` liga o modo sem derrota (plataformas na cor inicial e paradas, sem desmoronar; a largura do estagio
  vale; a queda pela borda ainda encerra a partida), usado pelos roteiros `retrato-pontua-1080x2772.smoke.json` (conferir que o gecko pontua),
  `estagio.smoke.json` (conferir que a dificuldade sobe), pelos roteiros longos (`gecko` e os `retrato-*` de cada
  tamanho) e pelos de gesto (`toque`, `toque-modo-{a,b}`, `pausa-foco`), para o gecko nao morrer por cor errada entre
  os pulos (#39). `semderrota` nao para a rolagem nem impede a derrota por sair pela base.
- `?semrolagem=1` para a rolagem da curva de dificuldade (o mundo ainda sobe quando o gecko passa do limite da camera, e
  cair pela base ainda encerra a partida), usado pelos roteiros `toque`, `toque-modo-b`, `retrato-1080x2772` e
  `estagio-aviso-lenta*`, para o gecko parado nao descer ate a derrota enquanto o runner tira os prints.
- `?idleparado=1` congela so o clipe `idle` das plataformas e dos itens no quadro 0 (pouso, rachadura, quebra, troca de
  cor, surgimento e coleta do item seguem animando), para os roteiros com `"still": true` nao verem as pontas dos
  pingentes nem os itens animando atras do menu ou do overlay.
- `toque.smoke.json` joga a partida so por toque (`tap` no Play, `tap` e `hold` na metade direita, cada um conferido
  por `player.y`); `pausa-foco.smoke.json` esconde a aba (`hidden`) e tira o foco da janela (`blur`), confere com
  rajadas `"still": true` que o jogo pausa e continua pausado com o foco de volta, e so retoma com Continuar.
- `?progresso=<0 a 1>` comeca a partida no ponto da curva de dificuldade indicado (valor invalido vale 0), usado pelos
  roteiros `estagio.smoke.json` e `estagio-alto.smoke.json` (teto da curva, plataformas estreitas e que trocam de cor; o
  roteiro tira um print antes e outro depois de uma troca e aceita o fim da partida por queda, que o modo sem derrota
  nao impede quando a plataforma troca para outra cor).
- `?moldura=fixa` deixa acesa a moldura de aviso de subida de estagio (sem o pulso, que acaba antes do print), usado
  pelo roteiro `estagio-aviso-fixa.smoke.json`; `estagio-aviso.smoke.json` joga sem ele e confere que o aviso acende e apaga.
- `?moldura=lenta` toca o aviso em camera lenta e segura o 1o pico aceso ate a tecla `L`, para o print pegar o pulso real;
  usado pelos roteiros `estagio-aviso-lenta*`.
- `?dica=1` trata a sessão como aparelho de toque, então a 1ª partida abre a aula de toque (e não a de teclado) sem
  touchscreen, usado pelo roteiro `tutorial.smoke.json`.
- `?toque=a|b` força o modo de toque da sessão (sem gravar a escolha; ignorado em release), usado pelos roteiros
  `toque-modo-{a,b}.smoke.json`, que jogam toque de verdade com os passos `tap`, `hold`, `drag` (arraste) e
  `touches` (vários dedos) e conferem a direção pelo `player.x`/`player.y` (no modo B, o lado vem do `player.dx`).
- `?tutorial=visto` marca o tutorial da primeira partida como já visto (sem gravar nada), para a aula não cobrir a tela.
  Todo roteiro leva o parâmetro, menos os de tutorial (`tutorial.smoke.json`, `tutorial-teclado.smoke.json` e
  `tutorial-reabertura.smoke.json`), que jogam a aula de verdade.
- `?modos=teste` inclui o modo de teste no seletor de modo (so no build de debug; no nativo, `-- --modos=teste`), usado pelo roteiro `modos.smoke.json`.
- O jogo publica `window.__GAME_STATE__` com `score`, `best`, `state` (`menu`, `playing` ou `lost`), `modo` (id do modo: `classico`, ou `teste` so com o parametro acima; publicado em `menu` e em `playing`), `player.alive`,
  `player.x`/`player.y` (posição do gecko em px lógicos, inteiros, só durante a partida), `player.pulos` (inteiro, pulos dados na partida), `player.dx` (inteiro com sinal, deslocamento horizontal acumulado na partida, sem o salto da volta pela borda nem o do reaparecimento) e
  `dificuldade.estagio` (inteiro, indice do estagio da curva, de 0 a 9; 0 no inicio da partida e republicado quando muda).
  O passo `expect` do roteiro le esses campos, por exemplo `{"expect": {"state": "playing"}, "timeout_ms": 3000}`.
  O roteiro `estagio.smoke.json` prova que o estagio sobe de 6 para 7 ou mais (2o cenario) durante a partida.

Os roteiros longos nao exigem pontuacao: conferem `playing` depois do Play e que a partida deixou de estar em
`playing` depois da queda pela borda. Antes de cada rajada de pulo, o roteiro tambem espera `playing`, para que uma
derrota anterior apareca como falha de estado e nao como tela congelada. Pontuacao so e conferida no roteiro
`retrato-pontua-1080x2772`.
Pela mesma razao, uma rajada `"moving": true` que o runner reprova por tela congelada (com `freeze_shots` prints ou
mais, 4 por padrao) tem de terminar ate 1500 ms depois do Play (`wait` + `(shots-1)*every`): o overlay de derrota (tela
parada) so abre ~2,3 s depois do Play, e tela parada dentro da rajada vira `canvas congelado`. O teste
`test/test_smoke_roteiros.gd` confere esse orcamento.

### Versao do Godot no CI

O Godot oficial, na versao fixada em `GODOT_VERSION`, e baixado do release `<versao>-stable` do repositorio
`godotengine/godot` pela action local `.github/actions/setup-godot/action.yml`. O arquivo baixado e conferido por
soma SHA-512 fixada no proprio arquivo antes do uso, e o binario e os export templates web ficam em cache (a chave
muda com a versao e a soma). A soma do binario e conferida em todo run, inclusive quando ele vem do cache; a dos
templates, so no download, pois o cache deles so e gravado depois dessa conferencia. O cache de um PR so serve ao proprio PR: o
primeiro run de cada PR baixa o Godot, e depois do CI verde na `main` o cache dela passa a servir os PRs.
Em tag `v*` o cache nao e usado: o binario e os templates sao baixados e conferidos em toda publicacao.
As actions externas sao fixadas por SHA de commit e atualizadas mensalmente pelo Dependabot.

Para trocar a versao do Godot, atualize em `.github/actions/setup-godot/action.yml` a variavel `GODOT_VERSION` e
as duas somas SHA-512 (conferidas no `SHA512-SUMS.txt` do release); nomes de arquivo, URL, diretorios e chaves de
cache derivam delas.

Origem e decisoes do CI: issue [#28](https://github.com/itsManeka/godot-gecko-jump/issues/28).

## 🗺️ Roadmap

O jogo está sendo levado da versão da game jam para uma versão final para celular (Android) e web (itch.io).
Plano e fases: [`docs/planejamento-implementacao.md`](docs/planejamento-implementacao.md). Decisões:
[`docs/adr/`](docs/adr/README.md). Bugs e próximos passos: [issues](https://github.com/itsManeka/godot-gecko-jump/issues).

## 🤝 Contribuindo

1. Faça um fork do projeto
2. Crie uma branch para sua feature (`git checkout -b feature/AmazingFeature`)
3. Commit suas mudanças (`git commit -m 'Add some AmazingFeature'`)
4. Push para a branch (`git push origin feature/AmazingFeature`)
5. Abra um Pull Request

## 🏆 Créditos

Jogo desenvolvido para a **[#1JAM Chroma](https://itch.io/jam/1jam-chroma)** - uma game jam focada em mecânicas baseadas em cores.

### 🎵 Música, fontes e sons

- **Música:** Juhani Junkala, pack [Chiptune Adventures](https://opengameart.org/content/4-chiptunes-adventure), licença
  [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (domínio público, sem atribuição obrigatória). Uma faixa
  por bioma; detalhes em [`sounds/LICENSES.md`](sounds/LICENSES.md).
- **Fonte pixel:** Jersey 15, do The Soft Type Project, disponível em
  [github.com/scfried/soft-type-jersey](https://github.com/scfried/soft-type-jersey), licença SIL OFL 1.1 (texto em
  [`fonts/Jersey15-OFL.txt`](fonts/Jersey15-OFL.txt)). Detalhes em [`fonts/LICENSES.md`](fonts/LICENSES.md).
- **Efeitos sonoros:** autorais, feitos para o jogo; licença em [`sounds/LICENSES.md`](sounds/LICENSES.md).

### 👨‍💻 Autor

**Emanuel Ozorio**

- GitHub: [@itsManeka](https://github.com/itsManeka)
- Email: [emanuel.ozoriodias@gmail.com](mailto:emanuel.ozoriodias@gmail.com)

---

## 🌍 English Version

**Gecko Jump** is a colorful and dynamic platform game developed in Godot Engine!

### 📖 Description

**Gecko Jump** is a platform game where you control a confused chameleon that changes colors!

#### 🎯 Objective

- **Jump only on platforms of the same color** as the Gecko
- **Earn points** for each new platform you touch
- **Change color automatically** after each successful jump — the new color is always on a platform in the row above
- **Survive** as long as possible while descending through the platforms
- **Handle the difficulty**: it rises little by little with your score or the time played (whichever runs faster), up
  to the cap at 150 points or 225 seconds. New things come in a few at a time, all before 50 points: lines moving at
  different speeds (8), platforms that crumble shortly after you land, shaking and cracking before they fall (16),
  platforms that sway sideways (24), platforms that change color on their own, flashing the next color right before the
  change, with the color held while the gecko stands on one (32), back-and-forth movement (40) and platforms that vanish
  and come back (48); platforms also get narrower
- **Watch the scenery change**: the parallax background goes from forest and waterfall to blue sky and clouds (52.5
  points), sunset (105) and starry night with aurora (150), fading from one to the next; in Zen the scenery is drawn at
  random and stays for the whole run
- **Beat your best score**: it is saved and still there the next time you open the game

### 🎮 Controls

| Action             | Keys                              | Touch                               |
| ------------------ | --------------------------------- | ----------------------------------- |
| **Jump**           | `Space`, `W` or `↑`               | Depends on the touch mode (below)   |
| **Move Left**      | `A` or `←`                        | Depends on the touch mode (below)   |
| **Move Right**     | `D` or `→`                        | Depends on the touch mode (below)   |
| **Pause / Resume** | `Esc` or `P` (start on a gamepad) | Pause button in the top-left corner |

Touch has two modes, chosen in **Opcoes → Toque** (the default is Joy invisível):

- **Flick — drag + flick (one thumb):** drag to one side to walk; a quick upward swipe jumps, straight with the finger
  still or diagonally with the finger shifted. Dragging the finger up without stopping gives a single jump; to jump
  again, stop the finger or move it down a little before the next flick.
- **Joy invisível — two thumbs:** the left half steers by dragging; the right half jumps on touch.

The match also pauses on its own when the window or tab loses focus, or when the app goes to the background. To resume,
use **Continuar**, `Esc` or `P`. On desktop, the pause button and the pause menu also accept mouse clicks.

The pause screen has **Continuar**, **Reiniciar**, **Opcoes** and **Sair**. **Reiniciar** starts a new match in the same mode,
without going through the menu. **Sair** goes back to the menu. In Classico, Puro and Contra o tempo, leaving or restarting
records the score of the match, with no defeat sound; in Zen it records nothing. In the Desafio diario there is no
**Reiniciar** (the attempt is already spent on **Jogar**), and **Sair** goes back to the menu without recording: the day's result stays at 0.

When you lose, the **Fim de jogo** screen appears, with the score, two lines about the submission to the ranking and three buttons: **Jogar de novo** (not shown in the Desafio diario), **Ver ranking** (opens the day's ranking) and **Menu**. The network never holds the buttons: if the submission is slow or there is no connection, the game goes on. In Zen there is no such screen, because a fall only brings the gecko back to a platform.

**Options** (button on the start menu, between **Jogar** and **Ranking**, or in the pause menu): music and sound effects volume,
from 0 (muted) to 100%, by dragging or with `←`/`→`, and the touch mode (Flick or Joy invisível). With mode Flick active, a drag and flick
**Sensibilidade** (sensitivity) setting also shows up (0.5x to 2x; higher = a smaller gesture is enough). Volumes,
mode and sensitivity are saved and still apply the next time you open the game.
On the menu, `↓` moves the focus to **Opcoes** and `Enter` opens the screen.

In the first match, a 10-step lesson teaches the game: walk, jump, edge, color, change, power-up, cracking platform,
color-changing platform, flashing platform and climb. The world stays still and there is no defeat (falling only puts the
gecko back on a platform); on the last step the screen goes down again and three landings in a row finish the lesson,
which can also be ended with **Pular**. Without a touchscreen, the lesson teaches with the keys (arrows and `Space`). To
see it again, use **Opcoes > Ver tutorial**.

On the start menu, the **Modo: <name>** button (just above **Jogar**) opens the modes screen. Each mode has its own
illustration and its full description. Drag sideways or use the arrows to change the mode; **OK** confirms and the next match uses the chosen mode. With the keyboard, `↑` moves the focus to the button, `Enter` opens the screen, `←`/`→` change the mode and `Enter`, `Esc` or `P` confirm. Today you can play **Classico**, **Puro**, **Contra o tempo**, **Zen** and **Desafio diario**.

### ⚡ Modes and Power-ups

#### Game modes

| Mode               | How it plays                                                                                                                                                                                                                                       |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Classico**       | The usual run: jump, climb as high as you can and do not fall.                                                                                                                                                                                     |
| **Puro**           | Classico without power-ups: just you, the jump and the color.                                                                                                                                                                                      |
| **Contra o tempo** | Score as much as you can before the clock runs out (60 s).                                                                                                                                                                                         |
| **Zen**            | No rush and no defeat: the screen does not climb on its own and, if you fall, the gecko comes back to the last platform it stepped on. No power-ups and no best score; the menu shows only the points of the current run, no **Melhor pontuação**. |
| **Desafio diario** | One attempt per day, on the stage drawn from the date; the result only counts for today. No power-ups and no **Reiniciar** in the pause.                                                                                                           |

Each mode keeps its own best score (your best landing), except Zen, which does not keep one, and Desafio diario,
which only keeps the result of the day.

#### Power-ups

Every now and then an eligible platform carries a power-up (a white and black icon, on top of the platform). While it is
active, the HUD shows the icon and a bar with the time left:

| Power-up           | Effect                                                                                                                                                                                                                         |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Camaleao**       | For 5 s the gecko lands on platforms of any color. While it lasts, the gecko flashes through the four colors with sparkles around it; in the last second it goes back to its real color, as a warning that it is about to end. |
| **Desacelera**     | For 5 s the screen (and the difficulty) climbs at half speed. While it lasts, the sky and the clouds take a cold tint and the background particles fall more slowly.                                                           |
| **Segunda chance** | A single charge: if the gecko falls, it comes back instead of ending the run.                                                                                                                                                  |

**Puro**, **Zen** and **Desafio diario** have no power-ups.

The **Ranking** button (below **Opcoes** on the start menu) opens the ranking screen: the arrows change the mode and the
**Geral**, **Semana** and **Hoje** tabs change the period (Desafio diario shows only **Hoje**; Zen has no ranking). The
list shows the top 20 with your row highlighted as **Você** and, if you are outside the top, your position in the footer. With
no connection the screen says so and offers **Tentar de novo**; in an already submitted Desafio diario the footer shows how
long until the next submission. When the footer shows your nickname, tapping it changes the name shown in the ranking (the
nickname can also be changed in **Opcoes > Privacidade**). With the keyboard, `↓` from **Opcoes** leads to **Ranking**; the
**X** in the corner, `Esc` or `P` close the screen. Long nicknames are cut in the middle (start, `...` and end), so
similar names can be told apart.

An **account** is optional: playing, keeping your best score and viewing the ranking need no account, but for a score to
reach the ranking you must sign in with e-mail and password or with Google, with a confirmed e-mail and a nickname. Without
an account, **Fim de jogo** says the score did not reach the ranking and offers **Entrar ou criar conta**, the ranking
footer shows **Entrar para aparecer** and **Opcoes > Privacidade** has a **Conta** row. None of these invitations blocks
the game, and **Voltar** always goes on without an account. The **Conta** screen offers **Entrar com e-mail**, **Criar
conta** (with password recovery and e-mail confirmation) and **Entrar com Google**: on Android, the Google account list opens
on top of the game; if it does not open, **Entrar pelo navegador** goes on with the code. In the browser and on the computer,
the game shows a code and opens the sign-in page, and you check that the page shows the same code. When you sign in to an existing account, your best score
in each mode (except Desafio diario and Zen) is sent to it. With the account open, the screen shows **Excluir conta
(site)**.

### 🚀 How to Play

1. Press any jump key (or tap the screen) to start
2. Use arrows or WASD to move the Gecko; leaving through one side of the screen brings it back on the other
3. Jump only on platforms of the same color as the Gecko
4. Avoid falling or touching platforms of different colors
5. The more you score and the longer you survive, the faster the screen climbs and the platforms move; every run starts over at the initial pace
6. Try to achieve the highest score possible!

### 📱 Download

> 🎮 **Web version 1.0.1 published on itch.io** - the Android version is tested on a device and not on the Play Store yet.

To play in the browser, open the [game page on itch.io](https://itsmaneka.itch.io/gecko-jump). A `vX.Y.Z` tag publishes the build on that page.

To play from the repository:

1. Clone this repository
2. Open the project in Godot Engine 4.7.2
3. Run the main scene `scenes/Stage.tscn`

To build the web version (no threads):

1. Install the Godot 4.7.2 export templates (`Web`, no threads)
2. From the project root, run the export replacing `<godot>` with the Godot 4.7.2 executable:
   ```
   <godot> --headless --path . --export-release "Web" export/web/index.html
   ```
   Then run the script that fixes the audio in the generated `index.js` (details in [`architecture/export-web.md`](architecture/export-web.md)); without it, the browser can log an audio error when the memory grows:
   ```
   node .export-web-post.mjs export/web
   ```
3. Serve the `export/web/` folder with a local static server, for example `npx serve export/web`. Do not open `index.html` directly in the browser (`file://`): loading the `.wasm`/`.pck` fails.

### Android build (APK and AAB)

Prerequisites, on the build machine (outside the repo):

- JDK 21 (Liberica, tested with the Godot 4.7.2 Gradle build).
- Android SDK with build-tools 36.1.0, NDK 29.0.14206865, CMake 3.22.1 and platform android-36. Paths in `editor_settings-4.7.tres` (`export/android/java_sdk_path` and `export/android/android_sdk_path`).
- Godot 4.7.2 export templates installed.
- Google sign-in plugin built (the AAR is git-ignored; without it the Android export fails with an error): `cd android/plugin-google` and `JAVA_HOME=<jdk> ANDROID_HOME=<sdk> ./gradlew --no-daemon copiarAar`. Rebuild it when the plugin source changes. Details in [`android/plugin-google/README.md`](android/plugin-google/README.md).

Native Google sign-in (optional in the build; without it the game uses the browser sign-in):

- `google_web_client_id` in `ranking_local.cfg`: the **web** client ID of the Google provider in the environment's Firebase project. The production one comes from the `GECKO_GOOGLE_WEB_CLIENT_ID` variable of `gerar-ranking-cfg.mjs`.
- The Firebase project needs the Android app `com.chumgames.geckojump` with the SHA-1 of the signing keystore: the debug one is registered in `chumgames-dev` and the release one in `chumgames-prod`. A build signed with another key (e.g. Play App Signing) requires registering its SHA-1.

Keystores (never in git, never in `export_presets.cfg`):

- Debug: `%APPDATA%/Godot/keystores/debug.keystore`, alias `androiddebugkey`, Godot's default password.
- Release: keystore in a folder outside any repository (e.g. `D:/android/keys/gecko-jump/`), alias `geckojump`.
- The `keystore/*` fields of the presets stay empty. Credentials come from environment variables, only in the build process: `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` (and `GODOT_ANDROID_KEYSTORE_DEBUG_*` for debug). The keystore password and the key password must be the same. Never write the password into a repo file, a log, or a command pasted in chat.
- Fingerprints (public, to check the certificate):

| Keystore | SHA-1                                                         | SHA-256                                                                                           |
| -------- | ------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| Debug    | `40:84:65:62:7A:F6:D4:E0:7B:8F:0F:22:3E:50:12:0C:31:D5:9A:CE` | `76:BC:F1:C8:3F:3B:38:67:58:BD:0C:8E:FF:37:87:19:AA:94:86:94:50:DC:46:02:7B:7E:53:E6:13:85:46:1D` |
| Release  | `41:93:55:59:6A:5A:B4:3A:22:21:9E:AA:99:0B:4E:86:CD:19:A0:AD` | `FB:AB:FA:B1:38:EB:53:4F:2D:35:27:31:82:88:B0:28:24:F9:28:FC:21:F2:48:49:72:20:B0:D6:25:97:3A:47` |

Build. Run one command at a time. Godot may hang after finishing the export: use a time limit and check the result by the file and by the `[ DONE ] export` line in the log. `--install-android-build-template` goes only in the first export (it recreates `android/build/`):

```
timeout 900 <godot> --headless --path . --install-android-build-template --export-release "Android" export/android/gecko-jump.apk
timeout 900 <godot> --headless --path . --export-release "Android AAB" export/android/gecko-jump.aab
timeout 900 <godot> --headless --path . --export-debug "Android" export/android/gecko-jump-debug.apk
```

Check (exit 0 alone is not enough):

```
apksigner verify --print-certs export/android/gecko-jump.apk
jarsigner -verify export/android/gecko-jump.aab
aapt dump badging export/android/gecko-jump.apk
aapt dump permissions export/android/gecko-jump.apk
```

- `apksigner`: the certificate SHA-256 must be the **release** one from the table. Godot signs with scheme v2; `apksigner verify` shows which scheme it verified.
- `aapt dump badging`: package `com.chumgames.geckojump`, versionCode 2, versionName 1.0.1, minSdkVersion 29, targetSdkVersion 36, portrait orientation.
- `aapt dump permissions`: `INTERNET`; `ACCESS_NETWORK_STATE`, from the Google sign-in plugin; `USE_BIOMETRIC` and `USE_FINGERPRINT`, from the Google library; and `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`, the app's own. Any other is unexpected.

Release keystore safekeeping:

- Never in git: `.gitignore` ignores `*.keystore`, `*.jks` and `*.p12`, and `git ls-files` must not list any keystore, `.apk` or `.aab`.
- The keystore folder must not sit under any git repository (`git -C <folder> rev-parse` must fail).
- Mandatory backup in at least 2 places outside the machine and git, with the password and the alias stored apart from the file.
- Losing the release keystore = no way to publish an update of the same app. This also applies to the Play Store AAB.
- Do not sign a release with the debug keystore: check the SHA-256 above.
- `android/build/` is git-ignored. If it disappears, recreate it with `--install-android-build-template`.
- The APK and AAB built locally embed the local (dev) `ranking_local.cfg`: do not distribute them. The production build ships with the production `ranking_local.cfg`.

Status: APK 1.0.1 checked on a Galaxy S23. The debug build passed Google sign-in (account list, cancel, offline and browser fallback) against the development environment. The release build passed in production: touch in both modes, best score kept after a force stop, sign-in, ranking and return from the background. Publishing on the Play Store is still to do (E8).

### Local match log

Every finished match (fall, end of Time Attack, Quit or Restart from the pause menu) is stored on the device, in **debug** builds only (the published game does not write it), in `user://registro_partidas.json` (on Android, the app's `files/registro_partidas.json`): date and time (UTC), score, duration, mode, seed, stage reached and what triggered it, mechanics that showed up, difficulty curve version and how the match ended. The 100 most recent matches are kept. Each record also goes out as a log line with the `GECKO_PARTIDA ` prefix (logcat on Android). Matches with the tutorial or with debug parameters are left out. Nothing is sent over the network.

To read the log on a device, use the **debug** APK (being a debug build does not leave matches out). Build it as in "Android build" and, with the cable plugged in and USB debugging on:

```
adb install -r export/android/gecko-jump-debug.apk
adb exec-out run-as com.chumgames.geckojump cat files/registro_partidas.json
```

If the device has the release APK, the install fails because of the signature: the app has to be uninstalled first, which **erases local data** (best scores and the log).

### Bot measurement batch

A bot plays the real match in Classic mode (profiles `perfeito`, `dono` and `casual`) to measure which stages and mechanics
players reach with a given difficulty curve. It lives outside the test suite and runs in slices of seeds; each slice is one
Godot process (`GODOT_PATH`), and `juntar` builds `medicao.json` with the result per curve and profile:

```
node test/medicao/rodar-lote.mjs fatia --perfil dono --de 1 --ate 40
node test/medicao/rodar-lote.mjs juntar
```

Output goes to `export/medicao/` (`--pasta` changes it), `--curva res://<file>.tres` measures another curve, and
`--atraso`/`--erro`/`--forma` change, for calibration, the reaction time (ticks), the aiming error (px) and the
match-to-match variation of the profile.

### Web build smoke

The `test/smoke/gecko.smoke.json` script plays the web export in a headless browser (start, jump, die, restart,
jump) and reports page errors, missing resources and a frozen screen. Run it against the export folder (`export/web/`)
with the dev-workspace `game-smoke.mjs`: `node <dev-workspace>/.claude/scripts/game-smoke.mjs export/web --spec=test/smoke/gecko.smoke.json --out=<screenshots folder>`.

The scripts check the match state, not only the screen. This only works on the **debug** web export; the release
build (the published one) ignores the parameters below and publishes nothing. On the native Godot **debug** build, the same parameters work as user arguments after `--` (e.g. `godot --path . -- --seed=42 --semderrota=1`); `--name` without a value is the same as `?name` (it does not turn the mode on: only each parameter's exact value does), and the release build ignores them:

- `?seed=<number>` in the script `path` fixes the color and platform draw. Every script carries a seed.
- `?semderrota=1` turns on the no-defeat mode (platforms in the initial color and standing still; falling off the
  edge still ends the match), used by the `retrato-pontua-1080x2772.smoke.json` script (to check that the gecko
  scores), the `estagio.smoke.json` script (to check that the difficulty rises) and the long scripts (`gecko` and the
  `retrato-*` of each size), so the gecko does not die by a wrong color between jumps (#39).
- `?semrolagem=1` stops the difficulty curve scroll (the world still moves up when the gecko passes the camera limit, and
  falling off the bottom still ends the match), used by the `toque`, `toque-modo-b`, `retrato-1080x2772` and
  `estagio-aviso-lenta*` scripts, so a standing gecko does not drift into defeat while the runner takes shots.
- `?idleparado=1` freezes only the `idle` clip of platforms and items on frame 0 (landing, cracking, breaking, color
  change, item spawn and item pickup keep animating), so the scripts with `"still": true` do not see the icicle tips or
  the items animating behind the menu or the overlay.
- `?progresso=<0 to 1>` starts the match at that point of the difficulty curve (an invalid value means 0), used by the
  `estagio.smoke.json` and `estagio-alto.smoke.json` scripts (top of the curve, narrow platforms that change color; the script
  takes one shot before and one after a change and accepts the match ending by a fall, which the no-defeat mode does
  not prevent when a platform switches to another color).
- `?moldura=fixa` keeps the stage-up warning frame lit (no pulse, which ends before the shot), used by the
  `estagio-aviso-fixa.smoke.json` script; `estagio-aviso.smoke.json` plays without it and checks that the warning turns on and off.
- `?moldura=lenta` plays the warning in slow motion and holds the first peak until the `L` key, so the shot catches the
  real pulse; used by the `estagio-aviso-lenta*` scripts.
- `?dica=1` treats the session as a touch device, so the first match opens the touch lesson (not the keyboard one)
  without a touchscreen, used by the `tutorial.smoke.json` script.
- `?toque=a|b` forces the session's touch mode (without saving the choice; ignored in release), used by the
  `toque-modo-{a,b}.smoke.json` scripts, which play real touch with the `tap`, `hold`, `drag` and `touches`
  (several fingers) steps and check the direction through `player.x`/`player.y` (in mode B, the side comes from `player.dx`).
- `?tutorial=visto` marks the first-match tutorial as already seen (without saving anything), so the lesson does not
  cover the screen. Every script carries it, except the tutorial scripts (`tutorial.smoke.json`, `tutorial-teclado.smoke.json`
  and `tutorial-reabertura.smoke.json`), which play the lesson for real.
- `?modos=teste` adds the test mode to the mode selector (debug build only; on native, `-- --modos=teste`), used by the `modos.smoke.json` script.
- The game publishes `window.__GAME_STATE__` with `score`, `best`, `state` (`menu`, `playing` or `lost`), `modo` (the mode id: `classico`, or `teste` only with the parameter above; published in `menu` and `playing`),
  `player.alive`, `player.x`/`player.y` (the gecko's position in logical px, integers, only during the match), `player.pulos` (an integer, jumps made in the match), `player.dx` (a signed integer, the horizontal distance accumulated in the match, without the jump from wrapping at the edge or from respawning) and
  `dificuldade.estagio` (an integer, the curve stage index from 0 to 9; 0 at the start of the match and republished when it changes).
  The script `expect` step reads those fields, for example `{"expect": {"state": "playing"}, "timeout_ms": 3000}`.
  The `estagio.smoke.json` script checks that the stage rises from 6 to 7 or more (2nd scenery) during the match.

The long scripts do not require a score: they check `playing` after Play and that the match left `playing` after
the fall off the edge. Before each jump burst, the long scripts also wait for `playing`, so an earlier defeat shows up
as a state failure and not as a frozen screen. Scoring is only checked in the `retrato-pontua-1080x2772` script.
For the same reason, a `"moving": true` burst that the runner fails as a frozen screen (`freeze_shots` screenshots or
more, 4 by default) must end within 1500 ms of Play (`wait` + `(shots-1)*every`): the defeat overlay (a still screen) only
opens ~2.3 s after Play, and a still screen inside the burst becomes `canvas congelado`. The
`test/test_smoke_roteiros.gd` test checks this budget.

### Online ranking

The game submits scores to the online ranking (ChumGames) in Classico, Puro, Contra o tempo and Desafio diario; Zen and
matches with a debug parameter never submit. With no connection the score waits in a local queue and is resent on the next
match; the defeat screen and the reload never wait for the network. Submitting requires a real account with a verified
e-mail and a nickname; otherwise the server blocks it and the game invites you to sign in, without freezing. Full decision in
[`docs/adr/0017`](docs/adr/0017-ranking-online-politica-de-envio-e-ambientes.md) and
[`docs/adr/0023`](docs/adr/0023-conta-no-ranking-online.md); rules and pitfalls in
[`architecture/ranking-online.md`](architecture/ranking-online.md).

The ranking only turns on with a local `ranking_local.cfg` file in the project root (outside git: the repository is public
and the file carries the Firebase web key). Copy `ranking_local.cfg.example` to `ranking_local.cfg`, pick the `ambiente`
(`dev`, or `emulador` in debug builds only; `prod` is the publishing build's, generated by `.github/scripts/gerar-ranking-cfg.mjs`, and is not filled in by hand) and fill in `api_base_url` (in `dev`, only `https://chumgames-dev.web.app`) and
`firebase_api_key`. Without the file, or with an invalid one, the ranking stays off and the game works normally. Tests,
`game-bot` and smokes turn the ranking off on their own. The publishing workflow generates the `prod` file in the CI only on a `v*` tag, from a secret of the `prod` Environment; pull requests and `main` export without it. A `vX.Y.Z-rc.N` tag publishes the web build to the itch.io test page, and a `vX.Y.Z` tag to the game page; the steps are in [`wiki/publicacao-itch.md`](wiki/publicacao-itch.md).

The `ranking`, `privacidade`, `derrota-ranking` and `derrota-ver-ranking` smoke scripts (in `test/smoke/`) prove that the
ranking screen, the Privacy subscreen and the defeat overlay open and do not freeze with the ranking unavailable. Since the
smoke runs with the ranking off, it does **not** exercise the network or CORS. The `apelido`, `apagar-dados` and
`ranking-foco` scripts turn the ranking on only in a debug build with `?ranking=falso` (native: `-- --ranking=falso`), which
swaps the backend for an in-memory fake, with no network; release builds ignore the parameter. Alongside it, `?conta=`
(`anonima`, `real`, `sem-apelido` or `nao-verificada`) picks the simulated account state; the `conta-entrada`,
`conta-google` and `derrota-convite-sem-conta` scripts use both. To check the real ranking, run against the
development backend, outside automation: with `ranking_local.cfg` on `dev`, play in Godot (window) and in the web export
served on `localhost`, sign in with an account with a confirmed e-mail (or with Google), set records in Classico and Puro and check
the ranking screen, the nickname, the no-account invitation, e-mail verification, the offline queue (cut the network, lose a match, reconnect), Desafio diario already
submitted and, in Privacy, **Ver politica** and **Apagar meus dados**. The development backend accepts the origins
`https://chumgames-dev.web.app` and `localhost`; the production backend accepts the itch.io origin and the prod host itself, without `localhost`.

### 📱 Compatibility

The screen is designed for phones (portrait, 360 px wide) and the game accepts touch (two modes) as well as a keyboard.

**Requirements:**

- Godot Engine 4.7.2
- Operating System: Windows, Linux, macOS
