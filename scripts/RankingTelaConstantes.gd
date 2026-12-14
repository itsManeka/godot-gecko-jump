class_name RankingTelaConstantes
extends RefCounted
## Constantes da tela de ranking, sem cena. Os valores de texto e de largura saem da medicao com FontFile.get_string_size
## sobre res://fonts/Jersey15-Regular.ttf (test/test_ranking_medicao_glifo.gd); os de geometria vem do handoff de
## ranking (secoes 4.1, 4.3 e 4.4).
## Medidas na Jersey 15 (px, 27 px / 54 px): `#` 17/34, `W` e `m` 17/34, `i` 5/10, `...` 15/30; `> Semana` 96/192;
## `#1000` 57/114; `Carregando...` 131/262; `Servidor com problema` 231/462; `Proximo envio: 23:59` 202/404;
## `Sem recorde, sem pressa.` 261/522 (maior literal, 24 caracteres); `Ultima pontuacao: 9999` 232; 7 `W` + `...` = 134,
## 8 `W` + `...` = 151, 11 `W` = 187 (apelido de 11 caracteres com glifo largo estoura 140; 7 `W` + `...` cabe).

## Prefixo da posicao (`#137`). A Jersey tem o `#` (has_char true, 17 px em 27 px); sem ele seria "No".
const PREFIXO_POSICAO: String = "#"

## Escopo `Geral|Semana|Hoje`: `> Semana` mede 96 px em 27 px (medido), acima de 80 px: vale a contingencia 4.4, 100 px por
## botao e folga 6 (3 x 100 + 2 x 6 = 312). Sem a contingencia seriam 96 e 12.
const LARGURA_ESCOPO: float = 100.0
const FOLGA_ESCOPO: float = 6.0

## Arrasto vertical na lista sem inercia: limiar em px a partir do qual o arrasto comeca a rolar (proposta 16 px, handoff 4.4).
const LIMIAR_ARRASTO_VERTICAL: float = 16.0

## Intervalo do ciclo dos pontos de `Carregando...` e `Validando...` (proposta 400 ms, handoff 5.2).
const INTERVALO_PONTOS_MS: int = 400

## Linha da lista (handoff 4.1): 312 de largura, colunas em x relativo ao conteudo.
const LARGURA_LINHA: float = 312.0
const COLUNA_MARCADOR_X: float = 0.0
const COLUNA_MARCADOR_W: float = 12.0
const COLUNA_POSICAO_X: float = 16.0
const COLUNA_POSICAO_W: float = 60.0
const COLUNA_APELIDO_X: float = 76.0
const COLUNA_APELIDO_W: float = 140.0
const COLUNA_PONTOS_X: float = 220.0
const COLUNA_PONTOS_W: float = 84.0
const CALHA_X: float = 304.0
const CALHA_W: float = 8.0

## Linha do layout da esteira (`ranking.yaml`, f752 T5): painel `linha` de 344x44 em x=8 com passo 48 (4 px de vao). Colunas em
## x RELATIVO ao inicio da linha (yaml absoluto - 8): posicao x=24 (32 de largura), nome x=64 (160), pontos x=224 (112, alinha dir).
const AREA_X: float = 8.0
const AREA_LARGURA: float = 344.0
const LINHA_POSICAO_X: float = 16.0
const LINHA_POSICAO_W: float = 32.0
const LINHA_NOME_X: float = 56.0
const LINHA_NOME_W: float = 160.0
const LINHA_PONTOS_X: float = 216.0
const LINHA_PONTOS_W: float = 112.0

## Barra de rolagem da lista: 4 px sem foco, 8 px com foco (handoff 4.4).
const BARRA_SEM_FOCO: float = 4.0
const BARRA_COM_FOCO: float = 8.0
