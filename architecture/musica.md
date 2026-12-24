# Musica

## Contexto

A musica de fundo toca em loop, com uma variacao por bioma: `e0` (floresta, tambem no menu), `e1`
(ceu e nuvens), `e2` (por do sol) e `e3` (noite e aurora). As faixas sao do pack "4 Chiptunes (Adventure)", de Juhani
Junkala, em CC0 1.0; a atribuicao e a origem de cada arquivo ficam em `sounds/LICENSES.md`.

A musica vive no autoload `MusicManager` (`scripts/MusicManager.gd`), fora da `Stage`, porque a Stage e destruida a
cada reinicio. Ela tem um unico `AudioStreamPlayer` no bus `Music` (nunca em cena), com um `AudioStreamInteractive` de
4 clipes nomeados `e0`..`e3`. A selecao e a atenuacao sao funcoes puras em `scripts/MusicRules.gd`, sem cena nem
`AudioServer`.

## Regras

- **Bioma para clipe:** a Stage passa o bioma, nao o indice do estagio da curva (a curva tem mais estagios que
  biomas). `MusicRules.clip_para_estagio` limita o valor ao intervalo 0..3: acima de 3 mantem `e3`; abaixo de 0 vale
  `e0`.
- **Troca de faixa:** `definir_estagio(estagio)` ignora o pedido quando o clipe ja e o atual, sem reiniciar a faixa.
  Caso contrario, a troca e imediata: a faixa nova comeca do inicio, com crossfade de 0,35 s. A troca nunca espera
  compasso (NEXT_BEAT/NEXT_BAR), porque as faixas tem duracoes diferentes e o BPM nao foi informado nem medido.
- **Pedido antes de tocar:** com o player parado, `definir_estagio` apenas guarda o clipe inicial, e o primeiro
  `tocar()` comeca nele, sem erro.
- **Pausa (ADR 0008):** `definir_pausado(true)` leva o `volume_db` do player a -12 dB em fade de 0,15 s, e `false`
  volta a 0 dB. O player continua tocando. Pausa nunca altera o bus `Music` nem as opcoes salvas: o slider de volume
  continua dono do bus, pelo caminho `Global.set_volume_music`.
- **Foco do app:** perda de foco (aba oculta, janela sem foco, app em segundo plano) silencia a saida. Ao voltar, o
  nivel e restaurado: 0 dB, ou -12 dB se o jogo ainda estiver pausado.
- **Web:** com `OS.has_feature("web")`, a musica nao toca no `_ready`. O primeiro gesto (toque, clique, tecla ou botao
  de joypad pressionado) inicia a faixa. O gesto e idempotente e nunca e consumido, entao segue para a Stage e a UI.
- **Ciclo da partida:** a Stage chama `definir_estagio` em tres momentos: ao nascer no menu (estagio 0), ao iniciar a
  partida (bioma do `Fundo`, que cobre o progresso inicial e o Zen) e a cada troca de bioma, depois da guarda de
  derrota. Derrota nao troca a faixa: ela segue ate a nova Stage nascer no menu. No Zen o bioma sorteado nao troca
  durante a partida.
- **Backend atual:** `AudioStreamInteractive` com crossfade. No export Web, os roteiros de smoke passaram sem erro de
  pagina ou de script, e a ponte mostrou a troca de estagio e a atenuacao. Nao houve estalo ou trava no console
  capturado, mas o som real nao e ouvido pelo smoke: a validacao de audio e de playtest.
- **Alternativa nao adotada:** `AudioStreamSynchronized` com quatro stems e volume por tween. So faria sentido se o
  Interactive falhasse no Web. Como nao falhou, nao foi implementado.

## Integracao

API publica de `MusicManager`, igual em qualquer backend:

- `definir_estagio(estagio: int)`: troca o clipe, com clamp e idempotencia. Chamada pela Stage (`_ready` no menu, inicio
  da partida e `_on_estagio_mudou`).
- `definir_pausado(pausado: bool)`: atenua ou restaura o `volume_db` do player. Chamada pela Stage em `_pausar` (true),
  `_retomar` (false), `_sair_da_pausa` e `_reiniciar_da_pausa` (false, antes de recarregar a cena).
- `notificar_gesto_usuario()`: primeiro gesto no Web; chamada idempotente.
- `estagio_atual() -> int` e `esta_atenuado() -> bool`: leitura para a ponte de debug (`musica.estagio`,
  `musica.atenuado`) usada pelos smokes.

Testes injetam os streams (`streams_injetados`), desligam o toque automatico (`iniciar_ao_carregar`) e forcam o modo
web (`modo_web`), sem tocar em `user://` nem no `OptionsStore` real.

## Gotchas

- Nao crie player de musica em cena nem na `Stage`: a faixa tocaria mais de uma vez a cada reinicio. O teste de bus
  de SFX (`test_c1002`) cobre so os players de efeito; o teste de musica cobre o player do autoload.
- O `AudioStreamInteractive` converte o crossfade de beats em segundos pelo BPM do clipe. Como o BPM das faixas nao foi
  informado, o autoload usa um BPM nominal de 120 so para essa conversao. Ele nao descreve o ritmo das faixas.
- `_exit_tree` espera 100 ms antes de soltar o stream, mas so se o player ja tocou. Sem essa espera, o encerramento
  imprime `resources still in use`.
- O runtime web so notifica foco pela janela: o autoload escuta tambem `NOTIFICATION_WM_WINDOW_FOCUS_*`, alem de
  `APPLICATION_FOCUS_*`. Sem isso a aba oculta no Web nao silencia.
- O nivel em LUFS e o equilibrio com os SFX nao foram medidos. Essa validacao e de playtest, no desktop e no celular.
- O smoke web prova a ponte `musica.*` apenas em export de debug (o export de release nao publica o estado de
  teste). O console de audio do navegador nao e capturado pelo smoke: ele so reprova erros de pagina e de script.
