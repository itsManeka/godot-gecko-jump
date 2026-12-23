# Gecko Jump

Plataforma vertical infinita, so retrato (tambem no desktop/itch.io): resolucao logica 360x640 (ADR 0015). O gecko so pisa nas plataformas da cor dele (4 cores); a cada
pouso troca de cor e ganha 1 ponto. Prototipo da game jam #1JAM Chroma rumo a versao final (web/itch.io + Android).

## Contexto obrigatorio

Antes de tocar codigo: [`docs/planejamento-implementacao.md`](../docs/planejamento-implementacao.md) (roadmap, epic atual, regras de trabalho) e [`docs/adr/`](../docs/adr/README.md). Backlog e bugs conhecidos: issues do GitHub. Todo problema encontrado vira issue (sintoma, causa, criterio de aceite).

## Stack

- **Godot 4.7.2** (`config_version=5`, `CharacterBody2D`). GDScript 4 (`@onready`, `@export`, tipagem). Autoloads `Global` (`scripts/Global.gd`), `UiSfx` (`scripts/UiSfx.gd`, sons de UI; regras em `architecture/efeitos-sonoros.md`) e `MusicManager` (`scripts/MusicManager.gd`, musica em loop; regras em `architecture/musica.md`), `ChumGames` (addon `addons/chumgames/`, cliente do ranking online) e `RankingService` (`scripts/RankingService.gd`, envio da partida ao ranking; ambiente pelo `ranking_local.cfg` fora do git, modelo em `ranking_local.cfg.example`; sem ele, ou sob suite/bot/smoke, fica desligado; ADRs 0017 e 0023). Addon GUT v9.7.1 vendorizado em `addons/gut/` (plugin habilitado no `project.godot`).
- Executavel fora do PATH: `workspace-config.json` → `ecosystems.game-gecko.tools` (dev-workspace) ou env `GODOT_PATH`.
- CI: `.github/workflows/ci.yml` (jobs `verify`, `export-web` e agregador `CI`); Godot 4.7.2 vem da action `.github/actions/setup-godot` (trocar versao = atualizar la `GODOT_VERSION` e as duas somas SHA-512; o resto deriva delas).

## Comandos

| Acao                                                 | Comando                                                                                                                                                                                                                                                                                |
| ---------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Importar                                             | `<godot> --headless --path . --import`                                                                                                                                                                                                                                                 |
| Rodar sem janela                                     | `<godot> --headless --path . --quit-after <frames>`                                                                                                                                                                                                                                    |
| Jogar (janela)                                       | `<godot> --path .`                                                                                                                                                                                                                                                                     |
| Oraculo completo (import, compile, GUT, run de 10 s) | `node .verify.mjs <wave>`                                                                                                                                                                                                                                                              |
| So os testes GUT                                     | `<godot> --headless --fixed-fps 600 --path . -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit` (`--fixed-fps 600` como no `.verify.mjs`; le o `.gutconfig.json`, cujo `pre_run_script` isola o recorde real; outro `-gconfig` sem ele grava no `user://best_score.cfg` de quem joga) |
| GUT da duracao minima (`test/duracao`, fora do comando acima) | `<godot> --headless --fixed-fps 60 --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/duracao -gexit` (o `.verify.mjs` roda em 3 processos, um por sufixo `_g1`/`_g2`/`_g3` do nome do teste; teste sem sufixo reprova) |
| Export web                                           | `<godot> --headless --path . --export-release "Web" export/web/index.html` (sem threads; depois do export rode `node .export-web-post.mjs export/web`, ver `architecture/export-web.md`; servir `export/web/` por servidor estatico, nao `file://`)                                                                                                                                    |
| Export Android (APK release)                         | `<godot> --headless --path . --export-release "Android" export/android/gecko-jump.apk` (keystore por env `GODOT_ANDROID_KEYSTORE_RELEASE_*`; guarda, AAB e checagem em README "Build Android"; limite de tempo, Godot fica pendurado apos o export) |

## Estrutura

Quem e cada arquivo de `scenes/` e `scripts/`: [`architecture/estrutura-do-codigo.md`](../architecture/estrutura-do-codigo.md).

```
scenes/    cenas e seus scripts de tela (Stage, Player, Platform, telas e overlays); mapa em `architecture/estrutura-do-codigo.md`
scripts/   logica sem cena (regras, estado, stores, modos, power-ups, toque, ranking) e os seams `Modo*.gd` (so debug); cada arquivo em `architecture/estrutura-do-codigo.md`
test/      testes GUT (`test_*.gd`, `extends GutTest`), sem skip
test/smoke/ roteiros do game-smoke (export web), um por mecanica/tela/modo; o nome diz o que prova e o roteiro e a fonte (camadas do oraculo: docs/adr/0006).
           Mudou input, fluxo de inicio/derrota ou tempos? ajuste-os. Parametros `?x=` de URL so valem no debug (`Modo*.gd` em `scripts/`).
           Todos usam `?tutorial=visto`, menos `tutorial.smoke.json` (1a partida com `user://` limpo, aula de toque via `?dica=1`), `tutorial-teclado.smoke.json` (1a partida com `user://` limpo, sem `?dica=1`: o navegador do smoke nao tem touchscreen, abre a aula de teclado e joga por setas/Espaco) e `tutorial-reabertura.smoke.json` (pede a reabertura pelo "Ver tutorial"; o seam venceria esse pedido); `?semderrota=1` onde a derrota nao e o assunto (queda pela borda segue); `?idleparado=1` onde o roteiro exige `"still": true` (congela so o `idle` das plataformas e dos itens); esperar `playing` antes de cada rajada; a derrota nao recarrega sozinha: esperar `lost` e tocar `KeyP` (Menu) ou um botao do overlay de derrota.
           Inicio de partida a partir do menu nos roteiros = `click` no centro do botao Play (rect de `MenuLayout`), nunca `down Space` segurado (o Space ainda pressionado pula no 1o pouso); `gecko.smoke.json` e o unico roteiro que cobre o inicio por teclado; roteiro com click novo entra no registro de alvos dos testes GUT que leem `test/smoke/`.
addons/    GUT v9.7.1 e chumgames (vendorizados; nao editar)
assets/    gecko/ (folha e JSON da esteira, verde = cor base; rampas das 4 cores em `GeckoVariantes`, recolor na carga), fontes em `assets/src/` (`.gdignore`; `_orig/` so historico), plataformas `plataforma-<cor>.png` (ADR 0016), fonts/, sounds/
export/    saida de build (ignorada; so o .gdignore e versionado, para o Godot nao importar o build)
ressources/ curva_dificuldade.tres (ADR 0007), power_ups.tres e tempo.tres (ADR 0014): valores editados no inspector
```

## Convencoes

- Stack doc do workspace: `.claude/dev-stacks/godot.md` (convencoes GDScript 4, armadilhas de export).
- Cena e script com o mesmo nome em PascalCase; funcoes/variaveis em `snake_case`; constantes em `UPPER_CASE`.
- Comunicacao entre cenas por sinais; estado global so no autoload.
- Recorde e configuracoes em `user://`, nunca em `res://`.
- Paleta: `#f6db61`, `#79cf5a`, `#166bd4`, `#ec4848` (`scripts/Enums.gd`).
- Assets: copiar o original para `assets/src/_orig/` antes de substituir.

## Git

Trunk: branch a partir de `main`, PR para `main`, merge pelo dono. Commits pequenos (conventional commits).

## Indice

(sem indice). Agentes e memorias sao globais do workspace.
