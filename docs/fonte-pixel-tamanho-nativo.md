# Fonte pixel: tamanho nativo e escala de UI

Fonte: `fonts/Jersey15-Regular.ttf` (SIL OFL 1.1, ver `fonts/LICENSES.md` e `fonts/Jersey15-OFL.txt`). Copia sem edicao
do export da esteira de sprites. Constantes: `UiHelpers.FONTE_NATIVO`, `UiHelpers.TAMANHOS_UI` e os papeis
`UiHelpers.TAMANHO_TITULO`, `TAMANHO_BOTAO` e `TAMANHO_TEXTO`. O tamanho nativo e a escala vem do `ui.json` do kit
(`assets/ui/kit/ui.json`, bloco `fontes.pixel`), que e a fonte de verdade.

## Tamanho nativo e escala

- Tamanho nativo: **27 px por em** (`UiHelpers.FONTE_NATIVO = 27`), o tamanho em que a Jersey 15 foi desenhada.
- Todo tamanho de UI e multiplo inteiro do nativo, para que cada pixel da fonte caia em um numero inteiro de pixels de
  tela: `UiHelpers.TAMANHOS_UI = [27, 54, 81]` (1x texto, 2x titulo e CTA, 3x `numero_placa`).

| Papel | Constante | Tamanho | Multiplo do nativo |
|---|---|---:|---:|
| Titulo e placar | `TAMANHO_TITULO` | 54 | 2x |
| Botao (CTA `Play`) | `TAMANHO_BOTAO` | 54 | 2x |
| Texto | `TAMANHO_TEXTO` | 27 | 1x |

`numero_placa` usa 81 (3x) e e a unica escala desse tamanho. Os valores das constantes e os estilos de texto do
`ui.json` (`escala` x `fonte.nativo`) sao conferidos por `test/test_ui_tamanhos.gd`.

## Import

`fonts/Jersey15-Regular.ttf.import` usa `hinting = 0`, `subpixel_positioning = 0`, `oversampling = 1.0` e
`antialiasing = 0` (`generate_mipmaps = false`). `test/test_ui_kit_importado.gd` confere esses parametros.

## Prova

- Cobertura de glifos: `test/test_ui_glifos.gd` confirma, via `FontFile.has_char`, que todo caractere dos literais de
  UI de `scenes/` e `scripts/` e os acentos do portugues existem na fonte.
- Largura: `test/test_ui_glifos.gd` mede com `FontFile.get_string_size` o texto mais largo do placar
  (`Última pontuação: 9999`) e confirma que ele cabe nos 312 px do placar. As larguras dos demais textos de
  tela sao provadas pelos testes de `get_string_size` das proprias telas.
