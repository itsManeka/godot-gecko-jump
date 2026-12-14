extends RefCounted

# Regra unica de "base cheia do pe" do gecko, compartilhada pelos testes que medem o PNG (f756 T2): a base cheia e a maior
# linha do quadro com pelo menos PX_BASE_CHEIA pixels opacos; os dedos soltos abaixo dela tem 4 a 7. Sem class_name de
# proposito (apoio de teste, nunca entra no registro de producao): carregada por preload.

const PX_BASE_CHEIA := 10


# Maior linha do quadro com pelo menos PX_BASE_CHEIA pixels opacos; -1 = nenhuma
static func linha_base_cheia(imagem: Image) -> int:
	for y in range(imagem.get_height() - 1, -1, -1):
		var opacos := 0
		for x in imagem.get_width():
			if imagem.get_pixel(x, y).a > 0.0:
				opacos += 1
		if opacos >= PX_BASE_CHEIA:
			return y
	return -1
