class_name PaletaRecolor
extends RefCounted
## Recolor por mapa de paleta (sem cena, sem dado de jogo): troca os pixels cujo RGB e exatamente um tom `de[i]`
## pelo tom `para[i]`. Alfa nunca muda; pixel transparente (alfa 0) e pixel de tom desconhecido ficam como estao.
## Nada aqui altera a entrada: devolve `Image`/`SpriteFrames` novos.

## So aparece como default de `Dictionary.get` (nunca e gravado): o `has` decide antes.
const DESTINO_AUSENTE := Color(1, 0, 1, 1)


## Copia de `imagem` (RGBA8) com os tons de `de` trocados pelos de `para` (mesmo indice). Tamanhos diferentes: copia sem troca.
static func recolorir_imagem(imagem: Image, de: Array[Color], para: Array[Color]) -> Image:
	var saida := imagem.duplicate() as Image
	if saida.is_compressed():
		saida.decompress()
	saida.convert(Image.FORMAT_RGBA8)
	if de.size() != para.size():
		push_warning("PaletaRecolor: 'de' (%d) e 'para' (%d) com tamanhos diferentes; sem troca" % [de.size(), para.size()])
		return saida
	var mapa := {}
	for i in de.size():
		mapa[_chave(de[i].r8, de[i].g8, de[i].b8)] = para[i]
	var dados := saida.get_data()
	var total := dados.size()
	var i := 0
	while i < total:
		if dados[i + 3] != 0:
			var chave := _chave(dados[i], dados[i + 1], dados[i + 2])
			if mapa.has(chave):
				var destino: Color = mapa.get(chave, DESTINO_AUSENTE)
				dados[i] = destino.r8
				dados[i + 1] = destino.g8
				dados[i + 2] = destino.b8
		i += 4
	saida.set_data(saida.get_width(), saida.get_height(), false, Image.FORMAT_RGBA8, dados)
	return saida


## `SpriteFrames` novo, com as mesmas animacoes/velocidade/loop/duracoes/recortes, mas sobre uma textura recolorida
## (1 `ImageTexture` por folha de origem, compartilhada pelos quadros). `origem` nao e alterado.
static func recolorir_frames(origem: SpriteFrames, de: Array[Color], para: Array[Color]) -> SpriteFrames:
	var novo := SpriteFrames.new()
	novo.remove_animation(&"default")
	var folhas := {}
	for clipe: StringName in origem.get_animation_names():
		novo.add_animation(clipe)
		novo.set_animation_speed(clipe, origem.get_animation_speed(clipe))
		novo.set_animation_loop(clipe, origem.get_animation_loop(clipe))
		for indice in origem.get_frame_count(clipe):
			var textura := origem.get_frame_texture(clipe, indice)
			var duracao := origem.get_frame_duration(clipe, indice)
			var nova: Texture2D = textura
			if textura is AtlasTexture and (textura as AtlasTexture).atlas != null:
				var atlas := textura as AtlasTexture
				if not folhas.has(atlas.atlas):
					folhas[atlas.atlas] = _textura_recolorida(atlas.atlas, de, para)
				var copia := AtlasTexture.new()
				copia.atlas = folhas[atlas.atlas]
				copia.region = atlas.region
				copia.margin = atlas.margin
				copia.filter_clip = atlas.filter_clip
				nova = copia
			elif textura != null:
				nova = _textura_recolorida(textura, de, para)
			novo.add_frame(clipe, nova, duracao)
	return novo


static func _textura_recolorida(textura: Texture2D, de: Array[Color], para: Array[Color]) -> ImageTexture:
	return ImageTexture.create_from_image(recolorir_imagem(textura.get_image(), de, para))


static func _chave(r: int, g: int, b: int) -> int:
	return (r << 16) | (g << 8) | b
