# 0018 — Carregador de folha e JSON da esteira de sprites

- **Status:** proposto
- **Data:** 2026-12-03
- **Decisores:** itsManeka + Claude

## Contexto

A arte final do jogo passa a vir da esteira de sprites (`esteira-sprites/jogos/gecko-jump/export/`, ver
[ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)). Cada asset animado sai como um par
`<asset>.png` + `<asset>.json`, em vez dos PNGs parados e das folhas por cor de hoje. O mapa asset a asset esta em
[`planejamento-design/mapa-arte-esteira.md`](../planejamento-design/mapa-arte-esteira.md).

No HEAD o gecko monta o `SpriteFrames` por cor em `ressources/gecko_<cor>.tres` (`scenes/Player.gd:169-175`). As plataformas
([ADR 0016](0016-visual-da-plataforma-ninepatch.md)), os power-ups, os efeitos e as particulas do fundo sao texturas
paradas. Nada no jogo le o JSON da esteira.

Formato do JSON, lido em `export/gecko/gecko.json` (formato Aseprite, exportado pelo `spritekiln`):

- Chaves de topo: `frames`, `meta`, `spritekiln`.
- `frames`: um objeto por quadro, nomeado `<tag>_<n>` (ex.: `idle_e_0`). Cada quadro traz `frame` (`x`, `y`, `w`, `h`),
  `rotated`, `trimmed`, `spriteSourceSize`, `sourceSize` e `duration` (ms; 140 em `idle_e_0`).
- `meta`: `app`, `version`, `image` (`gecko.png`), `format`, `size` (`512x576`), `scale` e `frameTags`.
- `meta.frameTags`: lista de clipes, cada um com `name`, `from`, `to` e `direction` (`forward`).

O `gecko.json` tem 48 quadros de `64x64` e 9 clipes, todos com sufixo de direcao `_e`: `idle_e` (0-7), `walk_e` (8-15),
`jump_e` (16-19), `rise_e` (20-21), `fall_e` (22-23), `land_e` (24-27), `powerup_e` (28-35), `hurt_e` (36-39) e `lose_e`
(40-47). Nao ha clipe `color_change`. As plataformas usam o mesmo formato em quadro de `128` com 6 clipes sufixados `_s`
(`idle_s`, `land_s`, `crack_s`, `break_s`, `change_out_s`, `change_in_s`); as particulas do fundo, folhas de `16 px` com 8
quadros e clipe `loop_s`; efeitos e itens, clipes `play_s`, `idle_s`, `spawn_s`, `collect_s` e `warn_s`.

Quatro consumidores diferentes (personagem, plataformas, itens/efeitos e particulas) precisam do mesmo trabalho: ler o JSON,
cortar a folha em quadros e entregar clipes por nome com a duracao do JSON. Sem um ponto unico, cada um reimplementa o
parse e a convencao de sufixo.

## Decisao

- **Um carregador generico, sem cena.** Um script `RefCounted` com funcoes estaticas (padrao dos scripts "sem cena" do
  repo), nome generico (nao "gecko"), que recebe o caminho do JSON e da folha e devolve um `SpriteFrames` pronto para
  `AnimatedSprite2D`. Testavel por GUT, sem instanciar cena.
- **Entrada: o formato Aseprite de `export/*/*.json`.** Os campos lidos sao `frames[<nome>].frame`, `frames[<nome>].duration`,
  `meta.image`, `meta.size` e `meta.frameTags` (`name`, `from`, `to`, `direction`). Os demais campos (`spritekiln`,
  `spriteSourceSize`, `sourceSize`, `rotated`, `trimmed`) nao entram na leitura.
- **Clipes por nome, duracoes do JSON.** Cada `frameTag` vira uma animacao com o nome da tag; cada quadro leva a `duration`
  do JSON, nunca um FPS global. O quadro e cortado por `AtlasTexture` a partir de `frame`.
- **Funcao pura de parse separada da carga.** Interpretar o dicionario (tags, quadros, duracoes) e uma funcao pura sobre
  `Dictionary`; so a leitura do arquivo e da textura fica fina e isolada, como em `ModoTutorialVisto.read_raw`. O GUT cobre
  o parse com dicionarios de fixture, sem depender do export.
- **O PNG entra sem edicao.** O carregador nao corrige a arte: ajuste e spec na esteira e novo export (regra do mapa).
- **Reusado pelos quatro consumidores.** Personagem (M-PER-02), plataformas (M-PLA-01, M-PLA-04 a M-PLA-07), itens e efeitos
  (M-ITE-01 a M-ITE-03, M-EFE-01 a M-EFE-05) e particulas do fundo (M-CEN-05). Cada feature dona decide o que faz com
  os clipes; o carregador so os entrega.

### Em aberto

- **Sufixo de direcao (`_e`, `_s`).** O carregador entrega o nome da tag como esta, ou normaliza (`idle_e` -> `idle`) e
  guarda a direcao a parte. Dono: feature do personagem (o `Player.gd` chama `run`, `jump`, `fall` hoje; o mapa M-PER-03
  registra o renomeio `run` -> `walk`).
- **Troca de cor do gecko.** Shader de paleta (3 tons por cor, `jogo.variantes` de `tela.yaml`) ou recolor na carga, com o
  carregador devolvendo uma folha por cor. Dono: feature do personagem. O carregador nao presume nenhuma das duas.
- **Cache.** Se a folha e o `SpriteFrames` sao compartilhados entre instancias (plataformas sao muitas) ou carregados por
  instancia. Dono: feature das plataformas.
- **Cenas de clipe sem equivalente.** O que o pouso com troca de cor toca, ja que `color_change` nao existe no
  `gecko.json` (mapa, "Lacunas"). Dono: feature do personagem.
- **Caminho dos PNG/JSON dentro do projeto.** Onde o export copiado mora em `res://` e como o `.import` trata a folha
  (filtro Nearest, [ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)). Dono: feature do personagem, a
  primeira a consumir o carregador.

## Consequencias

- **Positivas:** um parse so, testado uma vez; as quatro features de arte dependem de uma interface unica; a duracao de
  cada quadro vem da arte, nao do codigo; novo asset animado entra sem script novo.
- **Negativas / trade-offs:** a feature do personagem passa a depender do carregador antes de trocar a arte; o formato do
  `spritekiln` pode mudar de versao (o JSON atual declara `version` `0.4.0`) e o carregador precisa falhar com mensagem
  clara quando faltar campo.
- **Riscos aceitos:** o carregador le so o subconjunto de campos listado; campo novo do export e ignorado ate alguem precisar.

## Alternativas consideradas

- **Importador do Godot para Aseprite (plugin de `.json`):** nao escolhida. Acrescenta dependencia de addon e nao tem o
  sufixo de direcao nem as duracoes por quadro sob controle do jogo; o formato aqui e simples o bastante para ler direto.
- **`SpriteFrames` montados a mao em `.tres` por asset (como `ressources/gecko_<cor>.tres`):** nao escolhida. Repete a
  conversao a cada export novo e deixa a arte e o `.tres` divergirem.
- **Um carregador por consumidor:** nao escolhida. Repete o parse e a convencao de tags em quatro lugares.
- **FPS global nos clipes:** nao escolhida. Os JSON trazem `duration` por quadro (140 ms no idle do gecko, 60 ms nos efeitos).
