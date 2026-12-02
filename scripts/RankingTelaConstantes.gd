class_name RankingTelaConstantes
extends RefCounted
## Constantes da tela de ranking, sem cena. Os valores de texto e de largura saem da medicao com FontFile.get_string_size
## sobre res://fonts/m5x7.ttf (test/test_ranking_medicao_glifo.gd); os de geometria vem do handoff de ranking (secoes
## 4.1, 4.3 e 4.4).
## Medidas (px, 32 px / 64 px): `#` 12/24, `+` 12/24, `.` 4/8, `:` 4/8; digitos, maiusculas e minusculas comuns 12/24,
## `M` `W` `m` `w` 16/32; `> Semana` 94/188; `#1000` 60/120; `Carregando...` 128/256; `Servidor com problema` 236/472;
## `Proximo envio: 23:59` 210/420; `Sem recorde, sem pressa.` 268/536 (maior literal, 24 caracteres); 8 `W` 128, 9 `W` 144,
## 11 `W` 176 (apelido de 11 caracteres com glifo largo estoura 140; 8 `W` + `...` = 140 exato).

## Prefixo da posicao (`#137`). A m5x7 tem o `#` (has_char true, 12 px em 32 px); sem ele seria "No".
const PREFIXO_POSICAO: String = "#"

## Escopo `Geral|Semana|Hoje`: `> Semana` mede 94 px em 32 px (medido), acima de 80 px: vale a contingencia 4.4, 100 px por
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

## Barra de rolagem da lista: 4 px sem foco, 8 px com foco (handoff 4.4).
const BARRA_SEM_FOCO: float = 4.0
const BARRA_COM_FOCO: float = 8.0
