# Fonte pixel: tamanho nativo e escala de UI

Fonte: `fonts/m5x7.ttf` (CC0 1.0, ver `fonts/LICENSES.md`). Constantes: `UiHelpers.FONTE_NATIVO`, `UiHelpers.TAMANHOS_UI`
e os papeis `UiHelpers.TAMANHO_TITULO`, `TAMANHO_BOTAO` e `TAMANHO_TEXTO`.

## Tamanho nativo e escala

- Tamanho nativo: **16 px por em** (`UiHelpers.FONTE_NATIVO = 16`), o tamanho recomendado pela pagina da fonte, que lista 16, 32 e 48.
- Todo tamanho de UI e multiplo inteiro do nativo, para que cada pixel da fonte caia em um numero inteiro de pixels de tela:
  `UiHelpers.TAMANHOS_UI = [32, 64]`.

| Papel | Constante | Tamanho | Multiplo do nativo |
|---|---|---:|---:|
| Titulo e placar | `TAMANHO_TITULO` | 64 | 4x |
| Botao (CTA `Play`) | `TAMANHO_BOTAO` | 64 | 4x |
| Texto | `TAMANHO_TEXTO` | 32 | 2x |

## Import

`fonts/m5x7.ttf.import` usa `hinting = 0`, `subpixel_positioning = 0`, `oversampling = 1.0` e `antialiasing = 0`
(`generate_mipmaps = false`). `test/test_ui_tamanhos.gd` confere esses parametros.

## Prova

- Cobertura de glifos: `test/test_ui_glifos.gd` confirma, via `FontFile.has_char`, que todo caractere dos literais de
  UI de `scenes/` e `scripts/` e os acentos do portugues existem na fonte.
- Largura: `test/test_ui_glifos.gd` mede com `FontFile.get_string_size` o texto mais largo do placar
  (`Ultima pontuacao: 9999`, em 32 px) e confirma que ele cabe nos 312 px do placar. As larguras dos demais textos
  de tela sao provadas pelos testes de `get_string_size` das proprias telas.
