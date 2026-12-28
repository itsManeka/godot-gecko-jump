# Medicao de FPS do cenario

Alvo: 60 fps no PC (janela nativa 360x640). Este arquivo registra o instrumento e a medicao "antes" (cenario antigo,
antes da troca de arte); a medicao "depois" entra aqui com o mesmo comando.

## Instrumento

Flag de debug `--fps[=<segundos>]` (so nativo debug; release e web ignoram). A Stage cria um `FpsColetor`, inicia a
partida e soma o delta de cada `_process` por `<segundos>` (padrao 10, maximo 120; os 10 primeiros quadros sao
descartados como aquecimento). No fim imprime 1 linha no stdout e encerra o jogo:

```
FPS_MEDICAO fps_medio=<n> pior_ms=<ms> pior_fps=<n> quadros=<n>
```

- `fps_medio` = quadros / tempo total (media pelo tempo, nao media de FPS); `pior_ms` = maior tempo de quadro.
- Sem quadro valido: `FPS_MEDICAO erro=sem quadros` (nunca divide por zero).
- Agregador puro: `scripts/FpsMedicao.gd` (teste: `test/test_fps_medicao.gd`); coletor: `scripts/FpsColetor.gd`.

Comando (godot = `tools.godot` do eco; `<repo>` = pasta do projeto):

```
<godot> --path <repo> [--disable-vsync] -- --fps=10 --semderrota=1 --tutorial=visto --progresso=<0..1>
```

`--semderrota=1` evita a derrota durante os 10 s; `--progresso` adianta a curva da dificuldade (bioma pelo estagio).

## Maquina

AMD Ryzen 7 4800H, NVIDIA GeForce GTX 1650 (Vulkan 1.4, Forward+), Windows 11, Godot 4.7.2, janela nativa 360x640.
Rodada na sessao do Claude Code (sem interacao), com a maquina em uso normal (CPU ~56%).

## Medicao "antes" (cenario antigo, commit 3319e84 + instrumento)

Com vsync ligado (padrao do projeto), esta sessao mede ~7,5 fps em todos os pontos (pior quadro ~146 ms), identico em
5 rodadas e independente do bioma: o presente do swapchain fica preso a ~133 ms nesta sessao (janela sem apresentacao
real). Nao e custo do cenario e nao serve de linha de base. Linha de base valida = vsync desligado (`--disable-vsync`),
que mede o custo de CPU+GPU sem o teto do monitor:

| `--progresso` | fps medio | pior quadro (ms) | quadros em 10 s |
| ------------- | --------- | ---------------- | --------------- |
| 0             | 1049,68   | 3,34             | 10497           |
| 0,34          | 1010,02   | 2,05             | 10101           |
| 0,7           | 1028,08   | 1,91             | 10281           |
| 1,0           | 928,39    | 2,09             | 9284            |

Leitura: o cenario antigo custa ~1 ms por quadro neste PC (folga de ~15x sobre os 16,6 ms do alvo de 60 fps); o pior
quadro fica em 2-3 ms. O mapeamento exato `--progresso` -> bioma segue a curva de dificuldade (`curva_dificuldade.tres`)
e nao foi conferido por bioma nesta medicao. Variacao entre rodadas de ~10%; vale para comparar o "depois" com o mesmo
comando e a mesma maquina.

Pendente fora desta medicao: aparelho real (Android de entrada) e export web.

## Medicao "depois" (cenario novo, commit 5af6f82)

Mesmo comando e mesma maquina da medicao "antes" (`--disable-vsync`, nativo debug, janela 360x640, 10 s, `--semderrota=1
--tutorial=visto`). Cada ponto numa rodada separada, sem paralelo.

| `--progresso` | fps medio | pior quadro (ms) | quadros em 10 s |
| ------------- | --------- | ---------------- | --------------- |
| 0             | 1341,81   | 3,18             | 13419           |
| 0,34          | 1466,76   | 3,65             | 14668           |
| 0,7           | 1554,42   | 2,99             | 15546           |
| 1,0           | 1594,50   | 3,59             | 15946           |

Leitura: o custo medio por quadro fica em ~0,63-0,75 ms (antes: ~0,95-1,08 ms), com folga de ~22-27x sobre os 16,6 ms do
alvo de 60 fps. O pior quadro fica em 3,0-3,7 ms (antes: 1,9-3,3 ms), ainda ~4,5x abaixo do alvo. O ganho de ~30% no fps
passa da variacao de ~10% declarada acima, mas as duas medicoes sao de sessoes diferentes (a "antes" com CPU ~56% de uso
normal); esta medicao nao isola a troca de arte, entao o numero serve como prova de que o cenario novo cabe no alvo, nao
como ganho atribuido a ele.

Export web e aparelho: ver "Versao 1.0.1" no fim do arquivo (o instrumento nativo nao roda no export web).

## Aparelho (celular do dono, export web pelo tunel de playtest, 2026-12-04)

Nao medido: o navegador do celular nao mostrou contador de FPS. Avaliacao so perceptiva do dono: o jogo roda
normalmente, transicao de cenario fluida. Os numeros do APK estao em "Versao 1.0.1"; o navegador do celular segue sem medida.

## Itens e efeitos (f748): referencia 2f4a19f x atual (HEAD ab4cef3), 2026-12-06

Mesma maquina, nativo debug, `--disable-vsync`, janela 360x640, `--fps=10 --semderrota=1 --tutorial=visto --seed=11`.
Diferente das medicoes acima, o gecko joga: um autoload do `game-bot` (injetado numa copia, nunca no repo; `boot_ms` 300) faz 11 ciclos de seta para o lado + pulo (0,9 s cada) e espera 2,5 s no fim para a janela de 10 s fechar. Conferido
por captura (rodada a parte): o gecko segue vivo e pontuando em ~2,7, 5,4 e 8,1 s (pontos 2, 5, 8). Pouso, pulo e
corrida (`walk`) disparam os efeitos novos na atual; a referencia roda o mesmo roteiro sem eles. Copias por `git archive`
(ref = 2f4a19f, atual = HEAD), `--import` antes, ordem alternada ref/atual, 3 rodadas por ponto. A copia atual tem
`print` de diagnostico so na derrota e na coleta (sem custo por quadro). O roteiro nao coleta item nem perde a
partida: quebra, respingo (cujo disparo saiu depois), recorde e brilho ficam fora do numero. `--progresso=1` nao mede: a partida acaba antes dos
10 s e o coletor nao imprime a linha (ambas as versoes); por isso 0 e 0,34.

| `--progresso` | versao | fps medio (rod. 1 / 2 / 3) | pior quadro ms (rod. 1 / 2 / 3) |
| ------------- | ------ | -------------------------- | ------------------------------- |
| 0             | ref    | 1087,65 / 1009,59 / 854,85 | 3,80 / 3,59 / 2,34              |
| 0             | atual  | 926,89 / 747,46 / 835,97   | 5,82 / 4,56 / 4,04              |
| 0,34          | ref    | 675,25 / 735,26 / 507,67   | 5,07 / 4,89 / 6,90              |
| 0,34          | atual  | 669,08 / 625,07 / 650,85   | 4,00 / 14,36 / 15,00            |

Medias: `--progresso=0` ref 984,0 x atual 836,8 (-15%); `--progresso=0,34` ref 639,4 x atual 648,3 (+1%). Uma serie
anterior (roteiro com 4,5 s ociosos antes dos ciclos, `--progresso` 0 e 1, 2 rodadas) deu -5% e -8% nas medias. A
variacao entre rodadas da mesma versao (ate 35%) e maior que a diferenca entre as versoes na maioria dos pontos, mas
em `--progresso=0` a atual fica abaixo nas 3 rodadas, e o pior quadro da atual chegou a 14-15 ms em 2 das 3 rodadas de
0,34 (ref: no maximo 6,9 ms nessa serie; 20,85 ms numa rodada da serie anterior). Leitura: o custo medio por quadro
fica em 1,0-1,6 ms nas duas versoes (folga de ~10x sobre os 16,6 ms do alvo de 60 fps), sem queda abaixo de 60 fps em
nenhum quadro medido; a atual tende a ser um pouco mais cara em `--progresso=0` (-15% no fps medio) e tem picos de
quadro mais frequentes em 0,34. Criterio de aceite "nao pior que a referencia": nao provado no sentido estrito (ruido
alto, 3 rodadas); julgamento fica com a revisao do orchestrator. Limites do efeito: 12 one-shots vivos e 4 poeiras.
Aparelho real e export web: secao seguinte.

## Versao 1.0.1: Galaxy S23 e pagina do itch.io, 2026-12-28

Alvo no aparelho e na web: 55 fps ou mais. Galaxy S23 (Android 17), tela a 60 Hz e economia de energia ligada.

| Onde | Como | fps medio | pior quadro |
| ---- | ---- | --------- | ----------- |
| S23, APK debug, cenario 1 com a partida andando | instrumento do jogo, 31 s | 60,00 | 18,47 ms |
| S23, APK debug, cenario 2 (3 rodadas de 31 s) | instrumento do jogo | 59,91 a 60,02 | 28,57 ms |
| S23, APK debug, cenario 3 | instrumento do jogo, 31 s | 59,96 | 26,42 ms |
| S23, APK debug, cenario 4 | instrumento do jogo, 31 s | 59,94 | 30,72 ms |
| S23, APK release, dono jogando | quadros contados pelo Android | mediana 59,8, 0 perdidos | - |
| PC, pagina publicada no itch.io, Chrome sem janela, GPU AMD Radeon integrada | `requestAnimationFrame` no quadro do jogo, 12 s de partida | 110,8 | 146,5 ms (3 quadros acima de 33 ms) |

Limites: nos cenarios 2 a 4 ninguem jogava, e a partida acabou durante a medicao; o numero mostra o custo do cenario, nao
o de uma partida. A partida do dono foi ate 7 pontos, ainda no cenario 1. Sem medida: Android de entrada e navegador do
celular.
