# 0018 — Carregador de folha e JSON da esteira de sprites

- **Status:** aceito
- **Data:** 2026-12-03
- **Decisores:** itsManeka + Claude

## Contexto

A arte final do jogo passa a vir da esteira de sprites (`esteira-sprites/jogos/gecko-jump/export/`, ver
[ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)). Cada asset animado sai como um par
`<asset>.png` + `<asset>.json`, em vez dos PNGs parados e das folhas por cor de antes. O mapa asset a asset esta em
[`planejamento-design/mapa-arte-esteira.md`](../planejamento-design/mapa-arte-esteira.md).

Antes deste ADR o gecko montava o `SpriteFrames` por cor em `.tres` (`ressources/gecko_<cor>.tres`). As plataformas
([ADR 0016](0016-visual-da-plataforma-ninepatch.md)), os power-ups, os efeitos e as particulas do fundo eram texturas
paradas, e nada no jogo lia o JSON da esteira.

Formato do JSON, lido em `export/gecko/gecko.json` (formato Aseprite, exportado pelo `spritekiln`):

- Chaves de topo: `frames`, `meta`, `spritekiln`.
- `frames`: um objeto por quadro, nomeado `<tag>_<n>` (ex.: `idle_e_0`). Cada quadro traz `frame` (`x`, `y`, `w`, `h`),
  `rotated`, `trimmed`, `spriteSourceSize`, `sourceSize` e `duration` (ms; 140 em `idle_e_0`).
- `meta`: `app`, `version`, `image` (`gecko.png`), `format`, `size` (`512x576`), `scale` e `frameTags`.
- `meta.frameTags`: lista de clipes, cada um com `name`, `from`, `to` e `direction` (`forward`).
- `spritekiln.animations.<clipe>`: `loop` (bool) e `directions.e.durations`. O `loop` nao esta em `frameTags`, so aqui.
  `spritekiln.animations.<clipe>.events` (ex.: `step_l`, `takeoff`) existe, mas nao tem consumidor no jogo.

O `gecko.json` tem 48 quadros de `64x64` e 9 clipes, todos com sufixo de direcao `_e`: `idle_e` (0-7), `walk_e` (8-15),
`jump_e` (16-19), `rise_e` (20-21), `fall_e` (22-23), `land_e` (24-27), `powerup_e` (28-35), `hurt_e` (36-39) e `lose_e`
(40-47). Nao ha clipe `color_change`. As plataformas usam o mesmo formato em quadro de `128` com clipes sufixados `_s`;
as particulas do fundo, folhas de `16 px` com clipe `loop_s`; efeitos e itens, clipes `play_s`, `idle_s`, `spawn_s`,
`collect_s` e `warn_s`.

Quatro consumidores diferentes (personagem, plataformas, itens/efeitos e particulas) precisam do mesmo trabalho: ler o
JSON, cortar a folha em quadros e entregar clipes por nome com a duracao do JSON. Sem um ponto unico, cada um
reimplementaria o parse e a convencao de sufixo.

## Decisao

- **Um carregador generico, sem cena.** `scripts/SheetLoader.gd` (`class_name SheetLoader`, `RefCounted`, funcoes
  estaticas). Nome generico, sem nada de gecko. `carregar(caminho_json, caminho_png)` le o arquivo e a textura e delega a
  `parse(dados, textura)`, que e funcao pura sobre `Dictionary` e monta o `SpriteFrames`. Testavel por GUT sem cena.
- **Retorno com erro controlado.** `{"ok", "erro", "frames", "direcoes"}`. Em falha, `ok` e `false`, `erro` diz o campo
  ou arquivo faltante e `frames` e `null`; nunca um `SpriteFrames` parcial.
- **Entrada: o formato Aseprite de `export/*/*.json`.** Lidos: `frames[<nome>].frame` e `.duration`, `meta.frameTags`
  (`name`, `from`, `to`) e `spritekiln.animations.<clipe>.loop`. Ignorados: `events`, `spriteSourceSize`,
  `sourceSize`, `rotated`, `trimmed` e `meta.image`/`meta.size` (o caminho da folha vem do chamador).
- **Sufixo de direcao normalizado.** `normalizar_nome("idle_e")` devolve `idle` e guarda `e` em `direcoes`. Os
  consumidores usam o nome sem sufixo (`idle`, `walk`, `jump`); a direcao fica disponivel para quem precisar.
- **Clipes por nome, duracoes do JSON.** Cada `frameTag` vira uma animacao; cada quadro leva a `duration` do JSON
  (velocidade fixa de 1000 fps, para o `frame_duration` do Godot valer em ms). O quadro e um `AtlasTexture` cortado a
  partir de `frame`.
- **Loop segue o JSON.** `loop` vem de `spritekiln.animations.<clipe>.loop`; clipe sem a chave e tratado como `true`.
  Assim `jump`, `land`, `powerup`, `hurt` e `lose` nao repetem, e `idle`, `walk`, `rise` e `fall` repetem.
- **O PNG entra sem edicao.** O carregador nao corrige a arte: ajuste e spec na esteira e novo export (regra do mapa).
- **Caminho no projeto.** A folha e o JSON moram em `res://assets/<nome>/` (`assets/gecko/` para o personagem), copiados
  byte a byte do export. O filtro e o default do projeto (Nearest, `default_texture_filter`), sem flag por arquivo.
- **Troca de cor por codigo, nao por shader.** O carregador devolve uma folha por cor: a folha da cor base e recolorida
  na carga, trocando os 3 tons de corpo (sombra, base, luz) das rampas `jogo.variantes` do `tela.yaml` da esteira. Linha,
  brilho e barriga ficam como na folha. A montagem e o cache por cor ficam em `scripts/GeckoFrames.gd` (dono: personagem),
  com o recolor generico em `scripts/PaletaRecolor.gd`.
- **Cache.** O carregador das plataformas, quando existir, decide se a folha e o `SpriteFrames` sao compartilhados entre
  instancias. `SheetLoader` em si nao guarda estado.
- **Reusado pelos quatro consumidores.** Personagem (M-PER-02), plataformas (M-PLA-01, M-PLA-04 a M-PLA-07), itens e efeitos
  (M-ITE-01 a M-ITE-03, M-EFE-01 a M-EFE-05) e particulas do fundo (M-CEN-05). Cada feature dona decide o que faz com os
  clipes; o carregador so os entrega.
- **Pouso com troca de cor.** O `gecko.json` nao tem `color_change`. O pouso toca o clipe `land` (4 quadros, sem loop) e
  volta ao `idle` ao terminar; `walk`, `jump` e `fall` interrompem, `idle` espera o fim. A fisica do pouso nao depende da
  animacao.

## Consequencias

- **Positivas:** um parse so, testado uma vez; os quatro consumidores dependem de uma interface unica; a duracao e o loop
  de cada quadro vem da arte, nao do codigo; novo asset animado entra sem script novo.
- **Negativas / trade-offs:** o carregador depende do formato do `spritekiln`, que pode mudar de versao (o JSON atual
  declara `version` `0.4.0`); por isso ele falha com mensagem clara quando falta campo, em vez de tentar adivinhar.
- **Riscos aceitos:** o carregador le so o subconjunto de campos listado; campo novo do export e ignorado ate alguem precisar.
  O recolor na carga custa uma conversao por cor no primeiro uso; o tempo e medido no portao visual.

## Alternativas consideradas

- **Importador do Godot para Aseprite (plugin de `.json`):** nao escolhida. Acrescenta dependencia de addon e nao tem o
  sufixo de direcao nem as duracoes por quadro sob controle do jogo; o formato aqui e simples o bastante para ler direto.
- **`SpriteFrames` montados a mao em `.tres` por asset:** nao escolhida. Repete a conversao a cada export novo e deixa a
  arte e o `.tres` divergirem.
- **Um carregador por consumidor:** nao escolhida. Repete o parse e a convencao de tags em quatro lugares.
- **FPS global nos clipes:** nao escolhida. Os JSON trazem `duration` por quadro (140 ms no idle do gecko, 60 ms nos efeitos).
- **Shader de paleta para a troca de cor:** nao escolhida. Recolor na carga usa o mesmo modelo de `SpriteFrames` por cor
  de antes, sem custo por quadro, e e testavel por pixel em GUT; o shader exigiria teste de render e validacao do export
  web (GL Compatibility).
