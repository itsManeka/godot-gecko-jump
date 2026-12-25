# Export web: remendo do áudio (`.export-web-post.mjs`)

## Contexto

O export web do Godot 4.7.2 (sem threads) gera um `index.js` cujo áudio passa por `RingBuffer.send` de
`library_godot_audio.js`. Esse método guarda uma view `Float32Array` sobre o heap do wasm, chama `out_callback`
(a mixagem, que entra no wasm) e só depois usa a view. Se o heap crescer dentro dessa chamada, a view fica
destacada e o próximo uso lança `TypeError: Cannot perform Construct on a detached ArrayBuffer`.

O script `.export-web-post.mjs` na raiz do projeto corrige o `index.js` gerado: a view passa de `const` para
`let` e é refeita logo depois da chamada ao `out_callback`. Origem do sintoma: issue #57.

## Regras

- **Causa provada como mecanismo, não como ocorrência.** Num export debug, com crescimento do heap forçado no
  200º callback de áudio, o erro aparece e o script corrige. Não foi observado crescimento natural do heap no
  áudio, e não há como confirmar que a ocorrência da issue #57 foi este caminho (o stack não foi capturado).
- **Assinatura do stack** (para reconhecer a próxima ocorrência; sem depender das colunas do `index.js`):

  ```
  TypeError: Cannot perform Construct on a detached ArrayBuffer
      at Float32Array.subarray
      at send
      at RingBuffer.consumed
      at node.port.onmessage
  ```

- **Contrato do script:** `node .export-web-post.mjs <pasta do export>`, com cwd na raiz do projeto. Exit 0 =
  export pronto (corrigido agora ou já corrigido, sem gravar de novo). Exit diferente de 0 = o export não pode
  ser usado, e o arquivo fica intacto.
- **Alvos:** a declaração `const buffer=GodotRuntime.heapSub(HEAPF32,p_out_buf,p_out_size);const size` e a chamada
  `out_callback(wpos,pending_samples);` têm de casar exatamente uma vez cada. Qualquer outra contagem, ou
  `index.js` ausente, falha nomeando o alvo e não grava nada. Correção parcial (só a reatribuição, com `const`)
  falha também, porque lançaria `TypeError` no jogo.
- **Quando o alvo não casa** (ex.: troca de versão do Godot que mudou o runtime): o script falha e o export
  não é publicado. Não contorne com edição manual parcial. Confira o `library_godot_audio.js` da nova versão, e
  só então ajuste os alvos no script e no teste `.github/scripts/export-web-post.test.mjs`.
- **Relato no Godot:** [godotengine/godot#126799](https://github.com/godotengine/godot/issues/126799).
- **Quando remover:** quando a versão do Godot em uso trouxer a correção. Remova o script, o passo do CI e os
  comandos dos docs juntos (este arquivo, README, `.claude/CLAUDE.md` e a wiki de playtest).
- **Onde o remendo não entra:** export pelo editor do Godot (GUI ou "rodar no navegador") e a opção `--dir` do
  `playtest-remoto`, que serve a pasta como está. Esses caminhos continuam sem o remendo.

## Integração

- **CI** (`.github/workflows/ci.yml`, job `export-web`): roda o script sobre `export/web` depois do export, em PR,
  `main` e tag `v*`. Falha reprova o job e o agregador `CI`.
- **Fluxo de tag `v*`** (job `export-web`, depois do `verify` verde): confere o secret `BUTLER_API_KEY` e o destino
  (`.github/scripts/destino-itch.mjs`, pelo sufixo da tag), gera o `ranking_local.cfg` de prod, exporta, roda o remendo
  deste arquivo, confere os artefatos e o `.pck`, baixa o butler com a soma SHA-256 fixada no workflow, faz o `butler push`
  com `--userversion` igual a tag e termina com `butler status`. Em PR e na `main` rodam só o export, o remendo e as
  conferências: sem Environment, sem chave e sem envio. Passos manuais e erros: [`wiki/publicacao-itch.md`](../wiki/publicacao-itch.md).
- **Workspace** (`game-smoke` do `verify-wave final` e `playtest-remoto up`/`update`): roda o script do projeto,
  se ele existir, logo depois do export. Falha impede o roteiro ou a publicação.
- **Export manual** (a pasta de destino precisa existir antes; o Godot não a cria):

  ```
  <godot> --headless --path . --export-release "Web" export/web/index.html
  node .export-web-post.mjs export/web
  ```

  ```
  <godot> --headless --path . --export-debug "Web" export/web-debug/index.html
  node .export-web-post.mjs export/web-debug
  ```

## Gotchas

- Rode o script sempre depois do export e antes de servir a pasta. Uma pasta exportada de novo sem o script
  volta ao texto original.
- Rodar o script duas vezes é seguro: a segunda execução reconhece o arquivo já corrigido e não altera nada.
