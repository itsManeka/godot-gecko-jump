# Publicar a versão web no itch.io

## Pré-requisitos

- Acesso de administração ao repositório `itsManeka/godot-gecko-jump` e ao Environment `prod`.
- Conta no itch.io dona da página do jogo, `itsmaneka/gecko-jump`.
- A página de teste, `itsmaneka/gecko-jump-rc`, hoje não existe: o projeto com esse nome foi renomeado e virou a página do jogo. Antes de empurrar uma tag `-rc`, crie um projeto novo com o endereço `gecko-jump-rc` (tipo HTML, visibilidade Draft). Sem ele, o envio da tag `-rc` falha e nada é publicado.
- Uma chave de API do butler criada em `https://itch.io/user/settings/api-keys`. Ela serve só para a CI: não reutilize a chave de outro uso.
- A chave **nativa** (Native key) de produção do Firebase (projeto `chumgames-prod`), que entra no build de tag. Não use a chave web (Browser key): ela só aceita as páginas do próprio ChumGames e o login do jogo no itch.io seria recusado. As duas estão descritas em `wiki/firebase-setup.md`, seção 9, no repositório do ChumGames.

## Passos

1. No GitHub, abra **Settings > Environments > prod**. Em **Deployment branches and tags**, deixe só o padrão de tag `v*`. O Environment não aceita nenhuma outra ref. Em **Required reviewers**, deixe o dono do repositório e **Prevent self-review** desmarcado: cada tag espera a aprovação dele antes do job `export-web`.
2. Grave os dois secrets no Environment `prod` (nunca em secret do repositório):
   - `GECKO_FIREBASE_API_KEY`: a chave nativa de produção do Firebase (ver Pré-requisitos). A CI só confere que há uma chave no build, não qual delas: depois de trocar o secret, teste o login na página.
   - `BUTLER_API_KEY`: a chave do itch.io. Pelo terminal, com o `gh` autenticado:
     ```
     gh secret set BUTLER_API_KEY --env prod -R itsManeka/godot-gecko-jump
     ```
     O `gh` pede o valor na entrada; não o escreva em arquivo, em log nem em comando colado no chat.
3. Grave as duas variáveis no Environment `prod` (não são secretas):
   ```
   gh variable set ITCH_TARGET_RC --env prod --body "itsmaneka/gecko-jump-rc:web" -R itsManeka/godot-gecko-jump
   gh variable set ITCH_TARGET_FINAL --env prod --body "itsmaneka/gecko-jump:web" -R itsManeka/godot-gecko-jump
   ```
4. Use o sufixo da tag para escolher o destino:
   - `vX.Y.Z-rc.N` (por exemplo `v1.0.0-rc.1`) publica na página de teste (`ITCH_TARGET_RC`), como rascunho.
   - `vX.Y.Z` (por exemplo `v1.0.0`) publica na página do jogo (`ITCH_TARGET_FINAL`).
   - Qualquer outro formato falha antes do export. Os dois destinos não podem ser iguais, nem diferindo só na caixa das letras.
5. No painel do itch.io, uma vez por canal novo, depois do primeiro envio: marque **This file will be played in the browser**, escolha o tipo **HTML** e defina o embed em **360 x 640**. Os textos da página estão em `docs/publicacao/pagina-itch.md`.
6. Para publicar, crie a tag no commit que já tem este workflow e empurre **uma tag por vez**:
   ```
   git tag vX.Y.Z-rc.N
   git push origin vX.Y.Z-rc.N
   ```
   O GitHub guarda só um run na fila de cada grupo de concorrência das tags. Se você empurrar uma terceira tag enquanto a segunda ainda espera, a que espera é cancelada. Espere o run terminar antes de empurrar a próxima.
7. Aprove a publicação: abra o run no GitHub e use **Review deployments > prod > Approve and deploy**. Até a aprovação, o job `export-web` fica em espera e nada é publicado.
8. Acompanhe o run com `gh run list -R itsManeka/godot-gecko-jump --limit 3` e depois `gh run watch <run-id> --exit-status`.

## Verificação

- Os três jobs do run ficam verdes: `verify`, `export-web` e o agregador `CI`.
- Alguns minutos depois do run, `butler status <destino>` no seu terminal mostra a versão igual à tag (`--userversion`). O `butler status` do log do passo **Publicar no itch** roda com o build ainda em processamento: ele mostra a versão anterior, ou "No channel" no primeiro envio. Isso não é falha; não empurre a tag de novo.
- Na página de teste (ou na do jogo, no caso de tag final), abra o jogo pelo embed e confira que ele carrega até o menu.

## Troubleshooting

Mensagens do `ci.yml` e do `destino-itch.mjs`, com a causa e a correção:

- `Secret BUTLER_API_KEY ausente ou vazio no Environment prod; a tag nao publica no itch`: o secret não está no Environment `prod`. Grave-o como no passo 2.
- `Secret GECKO_FIREBASE_API_KEY ausente ou vazio no Environment prod`: mesma causa, para a chave do Firebase.
- `destino-itch: ITCH_TAG ausente`: o run não recebeu a tag. Publique sempre empurrando a tag.
- `destino-itch: ITCH_TAG fora do formato vX.Y.Z ou vX.Y.Z-rc.N`: a tag tem outro formato (`v1.0.0rc1`, `v1.0.0-beta`, `v1` e similares são recusados). Apague a tag e crie uma com o formato certo.
- `destino-itch: ITCH_TARGET_RC ausente ou vazia` (ou `ITCH_TARGET_FINAL`): a variável não existe no Environment `prod`. Grave-a como no passo 3.
- `destino-itch: ITCH_TARGET_X fora do formato <usuario>/<jogo>:<canal>`: o valor não tem a forma `itsmaneka/gecko-jump:web` (falta o canal, sobra texto ou há espaço).
- `destino-itch: ITCH_TARGET_RC e ITCH_TARGET_FINAL iguais`: os dois destinos apontam para o mesmo canal. Use canais diferentes.
- `Import ou export Web registrou ERROR no log`: leia o `export.log` no run. O export não sai sem erro no log, mesmo com exit 0.
- `Faltando ou vazio: export/web/index.html` (ou `.wasm`, `.pck`): o export não gerou os arquivos. Veja o log do passo de export.
- `Tag sem ambiente=prod no .pck`, `Tag sem o host de prod no .pck`, `Tag sem a chave no .pck`: o `ranking_local.cfg` de prod não entrou no `.pck`. Confira o secret `GECKO_FIREBASE_API_KEY` e o passo de geração do arquivo. Não publique um build assim.
- `Build fora de tag vazou config de ranking no .pck`: um build de PR ou da `main` carregou config de ranking. Não publique; o `include_filter` do preset precisa ser revisto.
- Falha no `sha256sum -c` do butler: o download não bate com a soma fixada no `ci.yml`. Não troque a soma sem conferir a origem do arquivo.
- Falha de autenticação no `butler push`: a chave do itch.io está revogada ou errada. Crie uma nova no painel e grave-a de novo no secret `BUTLER_API_KEY`.
- Tag empurrada e o run não aparece, ou some da fila: outra tag empurrada depois cancelou esta (ver passo 6). Empurre de novo, uma tag por vez.
- Falha no remendo do áudio (`node .export-web-post.mjs export/web`): veja [`architecture/export-web.md`](../architecture/export-web.md).
