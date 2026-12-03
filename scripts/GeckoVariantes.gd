class_name GeckoVariantes
extends RefCounted
## Dado das 4 cores do gecko (`Enums.COLOR`): so as rampas; carga, recolor e cache vivem em `GeckoFrames`.
## Tons de corpo (sombra, base, luz) copiados de `jogo.variantes` do `tela.yaml` da esteira (linhas 34-38); linha, brilho
## e barriga ficam como na folha (so os 3 tons de corpo mudam). A folha vem na `jogo.variante_base` (verde).

## Cor em que a folha foi exportada (`jogo.variante_base`) e fallback de cor desconhecida.
const COR_BASE := Enums.COLOR.VERDE
const VARIANTES := {
	Enums.COLOR.VERDE: ["#4aae5f", "#7fdb5a", "#b2ee62"],
	Enums.COLOR.AMARELO: ["#f5be3c", "#fce65e", "#fffa92"],
	Enums.COLOR.AZUL: ["#5c5fc8", "#5991ff", "#61aff9"],
	Enums.COLOR.VERMELHO: ["#cd294c", "#ff443e", "#ff7a62"],
}

## Os 3 tons de corpo (sombra, base, luz) da cor; cor fora do enum devolve os da cor base, com aviso.
static func tons(cor: int) -> Array[Color]:
	var cor_valida := cor
	if not VARIANTES.has(cor):
		push_warning("GeckoVariantes: cor %d fora de Enums.COLOR; usando a cor base" % cor)
		cor_valida = COR_BASE
	var saida: Array[Color] = []
	for hex: String in VARIANTES[cor_valida]:
		saida.append(Color.html(hex))
	return saida

