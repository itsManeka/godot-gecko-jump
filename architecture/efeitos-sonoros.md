# Efeitos sonoros (SFX)

## Contexto

O jogo tem 13 cues retro, todos no bus `SFX` (o volume vem da tela de Opcoes). Cada `.wav` de `sounds/` nasce de um
sintetizador sfxr e tem um `.sfx.json` par (preset + seed) que o reproduz; a licenca de cada arquivo fica em
`sounds/LICENSES.md`. O inventario e as faixas de duracao estao na direcao de arte (secao 6.2, `docs/planejamento-design/`);
este documento tem as regras de disparo e as armadilhas.

## Regras

### Partida

- **jump / lose**: pulo do gecko (`Player`) e derrota (`Stage._encerrar_partida`). Com `Segunda chance` que resgata, toca
  `second_chance_save` no lugar do `lose`. Sair e Reiniciar da pausa encerram a partida sem `lose`.
- **land_point**: toca no pouso que pontua (0 -> 1, 1 -> 2...), nunca no pouso inicial (-1 -> 0), nem nos
  reaparecimentos da `Segunda chance` e do Zen, nem depois da derrota (regra pura `SfxRegras.pontua_som`). Pouso que
  coleta power-up toca atenuado em -6 dB (a coleta tem prioridade). Cooldown de 40 ms (`SfxRegras.cooldown_livre`):
  pouso suprimido pelo cooldown nao toca e nao muda o volume.
- **stage_up**: na subida de estagio, junto da vinheta; a derrota interrompe o cue.
- **platform_crack / platform_break**: o crack toca 1 vez por plataforma no inicio do desmoronamento (player na propria
  `Platform`, polifonia 2); o break toca no colapso, num player do `Stage`, porque a `Platform` sai da arvore no mesmo
  frame. Os dois ficam mudos com `Global.sem_derrota`, checado na propria `Platform`.
- **powerup_collect**: coleta valida de power-up (nunca o power-up inicial de `?powerup=`). **powerup_expire**: fim de
  Camaleao/Desacelera (sinal `PowerUpState.expirou`), so com a partida em andamento. **second_chance_save**: resgate que
  consumiu carga e achou plataforma.

### Menus (`UiSfx`)

- Autoload com `process_mode = ALWAYS`: toca tambem com o jogo pausado.
- `click()`: acao de botao (Play, Modo, Opcoes, Continuar, Reiniciar, Sair, OK, Pular, pausa) e passo de slider; cooldown de 70 ms
  (arrasto de slider). Botao desabilitado nao toca.
- `back()`: voltar de Opcoes, Modos e da revisao do tutorial; sem cooldown.
- `focus()`: troca real de foco por teclado/joypad (`ui_up`/`ui_down`; `ui_left`/`ui_right` na tela de Modos); cooldown
  de 50 ms. Foco inicial ou programatico, foco que nao muda, tecla repetida (echo), toque e mouse nao tocam.

## Integracao

- Os gatilhos de UI ficam nas funcoes que ja decidem a acao de cada tela (`_acionar`, `_tratar_acao`...), nunca em
  node-path de textura: redesenhar uma tela mantem o tratador e a chamada.
- Testes trocam os players por espioes com `play()` e injetam o relogio (`relogio_ms`, `Callable() -> int`) em `UiSfx` e
  `Stage`; sem relogio injetado vale `Time.get_ticks_msec()`.
- `test/test_sfx_licencas.gd` reprova arquivo de `sounds/` sem `.sfx.json` par, extensao desconhecida ou licenca NC/ND.

## Gotchas

- Teste que chama `Stage.add_point()` varias vezes seguidas precisa avancar o relogio injetado: sem isso o cooldown de
  40 ms suprime os pousos seguintes.
- Som novo em `sounds/` exige o `.sfx.json` par e a linha em `LICENSES.md`, senao a varredura de licencas falha.
