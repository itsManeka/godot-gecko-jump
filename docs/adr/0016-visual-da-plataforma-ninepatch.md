# 0016 — Visual da plataforma em NinePatchRect, com cor por textura e canais visuais por dono

- **Status:** aceito; revisado em 2026-12-05 (E9)
- **Data:** 2026-11-27
- **Decisores:** itsManeka + Claude

## Contexto

A ilhota de plataforma era um `Sprite2D` `64x16` com `scale 2x`, tingido pela cor da variante via `modulate` e recortado
com `region_rect` nas larguras estreitas ([ADR 0009](0009-modificadores-de-plataforma.md)). Isso tinha tres problemas:

- A cor dependia de tingimento chapado, o que contraria a acessibilidade sem cor (`#41`, [ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)).
- O recorte decepava as pontas da ilhota nas larguras `88` a `120`.
- Cicladora ([ADR 0010](0010-plataformas-cicladoras.md)), piscante ([ADR 0012](0012-plataformas-que-piscam.md)) e tremor
  do desmoronamento disputavam o mesmo `modulate` e a mesma posicao do sprite.

A arte de 2026-11-27 era uma peca `96x40` por cor, com pontas de `20 px` e miolo repetivel. Desde a revisao de 2026-12-03
a arte vem de folhas animadas da esteira de sprites (ver a secao de revisao abaixo).

Restricoes que moldam a decisao:

- `Control` nao tem offset nem escala de centro como `Sprite2D`: `position` e o canto superior esquerdo e o tamanho vem de `size`.
- Escala fracionaria nao e aceita no pixel art ([ADR 0009](0009-modificadores-de-plataforma.md), [ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)).
- Alfa e tremor precisam de um no `Node2D` proprio, para nao tocar a textura nem o corpo fisico.

## Decisao

- **Contrato visual.** `Platform` tem um no `Visual` (`Node2D`, sem `scale`). Dentro dele ficam tres `TextureRect`
  (`PontaEsq`, `Miolo` e `PontaDir`), montados por codigo em `scenes/Platform.gd`. Cada um recorta, por `AtlasTexture`,
  o quadro corrente (`128 x 128`) da folha da familia da cor. A ponta esquerda usa as colunas `0` a `36` do quadro (`16 px`
  de folga mais a ponta de `20 px`); a direita usa as colunas `92` a `128` (ponta de `20 px` mais `16 px` de folga). A folga
  passa para fora da borda do corpo e e usada pelo clipe `break`.
- **Miolo.** O `Miolo` (`Control` com `clip_contents`) repete 1:1 as colunas `36` a `92` do quadro, `56 px` por repeticao,
  a partir da esquerda; a ultima repeticao e cortada na direita. A largura do miolo e a da plataforma menos `40 px`. Pela conta
  `x % 56` a partir da esquerda:
  - `120`: miolo `80` = 1 tile inteiro + 24 colunas do seguinte, cortado;
  - `112`: miolo `72` = 1 tile + 16 colunas;
  - `100`: miolo `60` = 1 tile + 4 colunas;
  - `88`: miolo `48` = o unico tile sai cortado (48 de 56 colunas).

  A juncao cortada na ponta direita e a repeticao visivel sao aceitas.
- **Mouse e foco.** Todo `Control` na subarvore da plataforma usa `mouse_filter = MOUSE_FILTER_IGNORE` e
  `focus_mode = FOCUS_NONE`, para o jogo de toque nao capturar entrada.
- **Largura.** `set_largura(w)` duplica o `RectangleShape2D` por instancia ([ADR 0009](0009-modificadores-de-plataforma.md)),
  guarda a largura e recalcula as tres fatias. `Platform.scale` e `Visual.scale` ficam `Vector2.ONE`. O `AreaCheck` nao muda.
- **Cor = familia da folha.** `scripts/PlatformVisuais.gd` mapeia `Enums.COLOR` para a familia da esteira: verde = `grama`,
  amarelo = `mel`, azul = `gelo`, vermelho = `cogumelo`; cor fora do enum cai em `mel`. Cada familia e
  `assets/plataformas/<familia>/<familia>.{png,json}`, carregada pelo `SheetLoader` com cache por familia (um carregamento
  por familia). Falha de carga vira `push_error` e `null`, nunca um `SpriteFrames` vazio. A cor e a textura da folha, nunca `modulate`.
- **Clipes da folha.** `idle` (loop; repouso e aviso), `land` (uma vez, no pouso), `crack` (3 quadros, parados; o estagio da
  rachadura escolhe o quadro), `break` (uma vez, no colapso), `change_out` e `change_in` (troca de cor).
- **Troca real de cor.** `change_out` na familia antiga, depois o quadro neutro e `change_in` na familia nova, e por fim `idle`.
  O quadro neutro nao e clipe da folha: segura por `NEUTRO_S` (`0,04 s`) o ultimo quadro do `change_out`, a silhueta igual
  nas quatro familias. Sem o clipe na folha, a textura da cor nova entra direto.
- **Troca em plataforma rachando.** Plataforma em `crack` que troca de cor (ou ja desmoronada) vai direto ao `crack` da
  familia nova, sem `change_out` nem `change_in`. Durante `break` a troca nao interrompe o clipe. Pouso durante uma troca nao
  inicia o `land`.
- **Aviso da cicladora.** No aviso, a textura alterna o quadro do `idle` entre a cor atual e `proxima_cor()` a
  `AVISO_FASES_POR_S`, sem clipe. Os clipes `change_out` e `change_in` rodam so na troca real (`_aplicar_cor`).
- **Estagio da rachadura.** Estagio 1 ao iniciar o atraso (se o atraso passa de `AVISO_TREMOR_S = 0,3 s`), estagio 2 em
  `<= 0,3 s` e estagio 3 em `<= 0,1 s`. Cada estagio e o quadro `estagio - 1` do clipe `crack` do proprio corpo, e o jogo o
  segura. Durante `land` e `change_in` o estagio so e guardado e aplicado ao fim desses clipes.
- **Colapso.** Ao fim do atraso a colisao e desligada, o `break` toca uma vez e o no so sai da arvore ao fim desse clipe.
  O sinal `colapsou` e emitido ao iniciar o `break`, exceto em modo sem derrota. Sem folha ou sem o clipe `break`, o no sai na hora.
- **Canais visuais, um dono cada:**
  - familia e quadro: cor da variante (`_aplicar_cor`) e alternancia do aviso da cicladora;
  - `Visual.modulate.a`: pulso do aviso da cicladora (`1.0` e `AVISO_ALFA_BAIXO = 0.55`); fora do aviso, `Visual.modulate` volta a branco;
  - `Platform.modulate.a` (no raiz): flicker do piscante ([ADR 0012](0012-plataformas-que-piscam.md));
  - `Visual.position.x`: tremor do desmoronamento (`TREMOR_AMPLITUDE = 2.0`);
  - clipe `crack`: estagio da rachadura, independente de cor.

  Nenhum canal e escrito por outro.
- **Desmoronada fora das candidatas de cor.** Plataforma desmoronada ainda na arvore (em `break`) nao conta como candidata
  de cor: `ReachableColors` descarta a entrada em `_cor_na_janela`, usada por `coletar_cores_linha_acima` e
  `alvos_da_linha_acima`.
- **Topo visual.** Duas linhas por familia, medidas no quadro `128` do `idle`, cada uma com um papel:
  - `PlatformVisuais.TOPO_DESENHO` e o bbox do desenho, enfeites inclusos (gotas de mel, cristais, chapeu do cogumelo):
    grama `33`, mel `32`, gelo `34`, cogumelo `29`. Serve so ao `topo_visual()` e ao icone de power-up;
    `icone_power_up` nao usa mais esse topo: fica apoiado na superficie do miolo (`linha_superficie_pes()`, ver ADR 0020). `topo_visual()` nao vale mais `-16`:
    varia por familia.
  - `PlatformVisuais.SUPERFICIE_MIOLO` e a 1a linha opaca nas colunas do miolo (`36` a `91`; a borda `92` ja e da ponta), sem os enfeites que passam do
    plano onde o gecko pisa: grama `39`, mel `39`, gelo `39`, cogumelo `40`. A `Platform` ancora as fatias por ela:
    `y_fatia = round(topo_colisao + FOLGA_PES_GECKO - SUPERFICIE_MIOLO[cor])`, onde `topo_colisao` vem do shape do corpo
    (`shape.position.y - size.y / 2`). A colisao nao muda; so o desenho desce ou sobe para os pes do gecko.
    Como `y_fatia` e inteiro, a superficie pode ficar ate `0.5` px fora do alvo (o teste aceita essa tolerancia).
  - `PlatformVisuais.FOLGA_PES_GECKO = 2.604` px e a distancia da base cheia do pe do sprite do gecko (maior linha com
    10 px opacos ou mais, sem contar dedos soltos) abaixo da base do shape do Player (`30 - 27,396`). E a unica constante
    que move as quatro familias ao mesmo tempo, e o teste a remede no PNG do gecko por essa base cheia.
  - Com o gecko no chao, so o `AnimatedSprite2D` se desloca (menos de 1 px, colisao e y de pouso intactos) para a base
    cheia cair na linha inteira da superficie da fatia (`Platform.linha_superficie_pes()`): os dois ficam na mesma
    fracao de y e o arredondamento da tela, com a camera rolando, nao os separa.
- **Export novo da esteira.** Trocar a arte de uma familia exige conferir `TOPO_DESENHO` e `SUPERFICIE_MIOLO` dela: o
  teste le o quadro `0` do `idle` de cada PNG e acusa offset diferente do valor guardado (o GUT acusa offset diferente
  do medido no PNG). Se a superficie da familia nova mudar, a ancora das fatias muda junto: nao ha ajuste manual por
  familia no codigo. Se o gecko mudar de base, `FOLGA_PES_GECKO` e remedido no PNG do gecko.
- **Notifier.** O `VisibleOnScreenNotifier2D` da cena tem `scale.y` ajustado para cobrir o quadro de `128` (o desenho se
  move dentro dele). Shape e `AreaCheck` ficam intactos. Esta e a excecao ao "notifier intacto" da
  [ADR 0009](0009-modificadores-de-plataforma.md): o retangulo antigo, de `40 px` de altura, deixava parte do visual fora
  da cobertura vertical.
- **Faixa arco-iris no aviso (fora de escopo).** O aviso da cicladora nao ganha faixa arco-iris. A textura inteira ja e
  um sinal sem matiz (cada cor tem padrao proprio), e a faixa exigiria arte e codigo adicionais.

## Revisao (2026-12-03, E9): arte da esteira de sprites

A arte das plataformas vem da esteira de sprites (`esteira-sprites/jogos/gecko-jump/export/`, ver
[ADR 0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md)). A folha animada depende do carregador de folha do
[ADR 0018](0018-carregador-de-folha-e-json.md). O mapa asset a asset esta em
[`planejamento-design/mapa-arte-esteira.md`](../planejamento-design/mapa-arte-esteira.md).

**Mantido do registro de 2026-11-27:**

- Pontas de `20 px` e miolo repetivel de `56 px`, com a conta `x % 56` a partir da esquerda. Na esteira sao as medidas
  `k_ponta = 20` e `k_miolo = 56` da base `ilhota`; a peca canonica tem `20 + 56 + 20 = 96`.
- Largura continua do jogo (`120` a `88`). A esteira entrega uma familia por cor, e o jogo monta as fatias na largura pedida.
- `Platform.scale` e `Visual.scale` em `Vector2.ONE`; sem escala fracionaria.
- Canais visuais com um dono cada (tremor, alfa do piscante, alfa do aviso), `mouse_filter` e `focus_mode` da subarvore.
- Faixa arco-iris no aviso segue fora de escopo; a acessibilidade sem cor (`#41`) segue na arte de cada familia.

**Substituido pela esteira:** o `NinePatchRect` com `TILE`, o no `OverlayRachadura`, os `PNG` de rachadura, o burst de
pedacos (`PlatformPedacos`, `PlatformVisuais.PEDACOS`, `plataforma-pedacos.png`) e a troca instantanea de textura. O que
faz o codigo hoje esta descrito na secao Decisao.

**Ponto aberto herdado da esteira:** a rachadura fica fina a `1x`. A correcao e um ajuste de spec na esteira e um novo
export, nunca edicao do PNG.

## Consequencias

- **Positivas:** a cor deixa de depender de tingimento, entao a leitura sem cor (`#41`) fica na arte e nao no codigo. Cada
  canal visual tem um dono e e testado no mesmo frame. As pontas de `20 px` preservam a curva da ilhota em todas as larguras.
  O desenho de cada familia (rachadura e quebra incluidas) vem de um unico export, sem overlay nem burst por codigo.
- **Negativas / trade-offs:** o miolo repetido corta a juncao da ponta direita, e no `88` o unico tile sai cortado. A
  arte final do acabamento manual pode suavizar a juncao sem mudar o contrato. Trocar a arte de uma familia exige conferir
  o `TOPO_DESENHO` e a `SUPERFICIE_MIOLO` dela.
- **Riscos aceitos:**
  - O aviso da cicladora alterna a textura inteira a `6 Hz` (`AVISO_FASES_POR_S = 12`), mais contrastante que o pulso de
    alfa anterior. O conforto visual e avaliado jogando.
  - A rampa da peca vermelha pode mudar quando o acabamento do dono for aplicado; o contrato de topo e de tamanho nao muda.
  - A rachadura do estagio `1x` pode ficar fina; a correcao e um novo export da esteira.

## Alternativas consideradas

- **`Sprite2D` com `region_rect` e `scale`:** rejeitada. Decepava as pontas nas larguras estreitas e escalava o pixel art.
- **Tres `Sprite2D` (ponta esquerda, miolo, ponta direita):** rejeitada. Mais nos e sem o TILE nativo do `NinePatchRect`.
- **`NinePatchRect` sobre `AtlasTexture` do quadro inteiro:** rejeitada na revisao de 2026-12-03. O recorte de `96` esconde
  a folga de `16 px` e o clipe `break` sairia cortado. As fatias por codigo reproduzem a quebra em `88` a `120` sem costura.
- **Overlay de rachadura em no separado:** rejeitada. O estagio vira quadro do clipe `crack` do proprio corpo.
- **Burst de pedacos por codigo:** rejeitada. O `break` da propria folha substitui o burst; sem burst a classe nao tinha papel.
- **Clipes de animacao durante o aviso da cicladora:** rejeitada. Seis quadros de cerca de `83 ms` por fase custam leitura
  sem ganho sobre a alternancia do quadro do `idle`; os clipes ficam so para a troca real.
- **Manter o tingimento por `modulate` e trocar so a textura:** rejeitada. A cor seria aplicada duas vezes e o alfa do aviso
  disputaria o mesmo canal.
- **Alfa do aviso em um `Control`:** rejeitada. O `Control` herda o `modulate` e o alfa do aviso precisa ficar em um `Node2D`.
- **Faixa arco-iris no aviso da cicladora:** rejeitada nesta entrega, pelo custo de arte e codigo extra frente a textura
  que ja e um sinal sem matiz.
- **Escalar o notifier pela largura:** rejeitada. So a altura precisa cobrir o visual; a largura do notifier continua fixa.
