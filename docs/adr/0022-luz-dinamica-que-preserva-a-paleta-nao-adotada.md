# 0022 — Luz dinamica que preserva a paleta: nao adotada

- **Status:** aceito; reabre so com um efeito de luz definido pelo dono
- **Data:** 2026-12-10
- **Decisores:** itsManeka + Claude

## Contexto

O jogo tem 4 cores de plataforma e 4 rampas de corpo do gecko (ADR [0015](0015-direcao-de-arte-fonte-comercial-e-audio-dinamico.md) e [0016](0016-visual-da-plataforma-ninepatch.md)). Uma luz 2D (`Light2D`) soma cor fora
desse conjunto, e a pergunta foi se existe uma forma de ter luz dinamica sem sair da paleta. O spike mediu duas
abordagens num lab isolado (pasta removida deste repo):

- **A:** `WorldEnvironment` com `adjustment_color_correction` (LUT nativa do `Environment`), com filtro linear.
- **B:** shader de tela numa `CanvasLayer` abaixo da UI, com LUT 3D em OKLab gerada da paleta, dither ordenado, zona
  morta e peso de croma.
- **B-off:** a mesma cena de B com o shader inteiro desligado (luz sem correcao). O previsto era desligar o shader
  durante a tinta fria do relogio e o crossfade de bioma; por isso a medicao cobriu B ligado e B-off nesses dois estados.

A medicao usou capturas 360x640 em partida (sem menu), 90 ticks de fisica, em `gl_compatibility` nativo e no export
web. O oraculo tem quatro partes:

- **O1:** % de pixels opacos fora da paleta. Limite <= 0,5 %, fora da UI/HUD e das regioes de tinta/fade.
- **O2:** % de pixels da zona morta (a mais de 110 px de qualquer luz) identicos ao `baseline`. Limite >= 99,5 %.
  Exclui UI/HUD.
- **O3:** delta E OKLab medio contra a captura `luz`. Limite <= 0,08, fora de UI/HUD e tinta/fade.
- **Custo:** tempo de quadro no export web. B <= +2 ms na mediana e <= +4 ms no p95, sobre `luz`, a 360x640.

Os limiares de O1, O2, O3 e custo foram fixados antes de medir. A v1 do `criterios.json` (medicao com o menu e
ambiente escuro) reprovou ate o `baseline`, porque a UI fica acima do shader e o ambiente escuro escurecia a zona
morta. Por isso a v2 excluiu UI/HUD das metricas e trocou o ambiente por um neutro (luz so soma), com os mesmos
limiares. A mudanca ficou registrada no proprio `criterios.json` (campo `mudancas`).

## Decisao

**Nao adotar** a luz dinamica com correcao de paleta. O jogo nao ganha `Light2D`, shader nem LUT. Nada da luz permanece
no repo: o lab, o preset de export do lab, a chave de cena do lab e os testes GUT dele foram removidos.

O motivo do dono ao ver o painel de tinta e crossfade: a tecnica preserva a paleta (medido), mas nao ha caso de uso de
luz no Gecko, e o visual do lab foi reprovado. O gecko estoura para quase branco sob a luz, e o fundo pontilha com B
ligado.

Reabrir so com um efeito de luz definido pelo dono (intencao de arte, onde e quando a luz aparece).

## Numeros da medicao (v2, nativo gl_compatibility, GTX 1650)

O1 em % fora da paleta; O2 em % identico ao `baseline` na zona morta; O3 em delta E contra `luz`.

| Cena | Variante | O1 | O2 | O3 |
|---|---|---|---|---|
| estatica | baseline | 0,000 | - | - |
| estatica | luz | 5,611 FAIL | 99,996 | ref |
| estatica | A | 5,611 FAIL | 99,996 | 0,0000 |
| estatica | B | 0,000 | 100,000 | 0,0024 |
| tinta | luz | 29,649 FAIL | 99,995 | ref |
| tinta | B | 0,000 | 17,566 FAIL | 0,0120 |
| tinta | B-off | 29,649 FAIL | 99,995 | 0,0000 |
| crossfade | luz | 33,052 FAIL | 99,996 | ref |
| crossfade | B | 0,000 | 16,474 FAIL | 0,0140 |
| crossfade | B-off | 33,052 FAIL | 99,996 | 0,0000 |
| pocao | luz | 5,742 FAIL | 99,996 | ref |
| pocao | B | 0,000 | 100,000 | 0,0024 |

Export web (Chromium headless, GL por software; O1 do `baseline` = 0,000 em estatica, 0,000 em tinta, 0,000 em
crossfade e 0,041 em pocao):

| Cena | Variante | O1 | O2 | O3 |
|---|---|---|---|---|
| estatica | luz | 5,613 FAIL | 99,998 | ref |
| estatica | A | 5,613 FAIL | 99,564 | 0,0002 |
| estatica | B | 0,000 | 99,592 | 0,0026 |
| tinta | luz | 29,758 FAIL | 99,550 | ref |
| tinta | A | 29,646 FAIL | 99,976 | 0,0025 |
| tinta | B | 0,000 | 17,566 FAIL | 0,0121 |
| tinta | B-off | 29,646 FAIL | 99,976 | 0,0025 |
| crossfade | luz | 33,096 FAIL | 99,590 | ref |
| crossfade | A | 33,096 FAIL | 99,590 | 0,0000 |
| crossfade | B | 0,000 | 16,466 FAIL | 0,0140 |
| crossfade | B-off | 33,096 FAIL | 99,590 | 0,0000 |
| pocao | luz | 5,745 FAIL | 99,579 | ref |
| pocao | A | 5,745 FAIL | 99,998 | 0,0002 |
| pocao | B | 0,000 | 100,000 | 0,0026 |

Criterios e metricas (v2, `criterios.json` versao 2): O1 e O2 excluem UI/HUD (mascara do diff com as CanvasLayers de
UI escondidas); O1 e O3 excluem tambem a regiao de tinta/fade em b/c. O piso de quantizacao da luz para O3 e 0,002288
(2 x piso = 0,004576, registrado; o limite 0,08 foi mantido). Na v1 (menu e ambiente escuro) o O1 reprovava ate o
`baseline` (34,58 % na estatica) e o O2 reprovava todas as variantes com luz (38,3 %): por isso a mudanca para a v2.

Leitura:

- **B** passa O1 em todas as cenas (0,000 %), nativo e web. Devolve a paleta ao que a luz tirou.
- **B** passa O2 em estatica e pocao. Reprova em tinta (17,6 %) e crossfade (16,5 %): ali o shader encaixa na paleta o
  fundo tingido ou em fade, e sem essa regiao o O2 fica em 100 % (nativo) e 99,95 % (web).
- **Sem o shader** (B-off, em tinta e crossfade), O2 passa mas O1 reprova (29,6 % e 33,1 %): plataformas e gecko
  iluminados ficam fora da paleta. Nao ha como passar O1 e O2 juntos nesses dois estados com o shader ligado ou
  desligado por inteiro.
- **O3** passa em todas as linhas (B <= 0,0140; A = `luz` byte a byte no nativo). Fica baixo porque a luz toca
  poucos pixels; onde ela toca, o delta E de B contra `luz` e 0,033-0,036.
- **A** (LUT nativa) e identica a `luz` no nativo (100 %, O3 = 0). No web, A fica em 99,56 a 100,00 % no O2 (estatica
  99,564; tinta 99,976; crossfade 99,590; pocao 99,998), diferenca atribuida a filtragem do Web. Nao devolve a paleta
  (O1 reprova como `luz`).
- **Web e nativo** batem no O1 do `baseline` e de B. O2 do web varia entre execucoes (ate 0,4 ponto), sem passar o
  limite nas cenas que nao reprovam por desenho.

## Custo nao medido

O criterio de custo (tempo de quadro no export web) nao foi medido: a medicao foi interrompida pela decisao do dono.
Nenhum numero de custo deste ADR vale como referencia.

## Consequencias

- **Positivas:** o jogo fica como estava, sem custo de shader nem `Light2D` no export. A conclusao sobre a paleta (B
  devolve a paleta, A nao) fica registrada para reabrir a discussao quando houver efeito de luz definido.
- **Negativas / trade-offs:** o jogo nao ganha luz dinamica por enquanto.
- **Riscos aceitos:** a medicao usou Chromium headless com GL por software no web. A diferenca para GPU real nao foi
  medida (o custo nao foi medido).

## Alternativas consideradas

- **Adotar B:** nao escolhida. O dono reprovou o visual (gecko estourado, fundo pontilhado com B ligado) e nao ha caso
  de uso de luz definido.
- **Adotar A (LUT nativa do `Environment`):** nao escolhida. Reprova O1 como `luz`: nao devolve a paleta.
- **Luz sem correcao (`luz`):** nao escolhida. Tira 5 a 33 % dos pixels da paleta, conforme a cena.
