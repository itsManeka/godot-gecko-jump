class_name SheetLoader
extends RefCounted
## Carregador generico de folha + JSON da esteira de sprites (ADR 0018), sem cena.
## Cada `meta.frameTags` vira uma animacao do `SpriteFrames`; cada quadro e um `AtlasTexture` cortado de
## `frames[<n>].frame`; a duracao vem do JSON (nunca de FPS global).
## Resultado de `parse`/`carregar`: {"ok": bool, "erro": String, "frames": SpriteFrames, "direcoes": Dictionary}.
## `direcoes` mapeia o nome normalizado do clipe (`idle`) para a direcao do sufixo (`e`; "" sem sufixo).
## Em falha `ok` e false, `erro` explica e `frames` e null (nunca um SpriteFrames parcial).

## Velocidade (fps) de toda animacao: com 1000 fps, `frame_duration` do Godot vale exatamente os ms do JSON.
const VELOCIDADE_BASE := 1000.0
const DIRECOES: Array[String] = ["e", "s", "w", "n"]


## `idle_e` -> {"nome": "idle", "direcao": "e"}; tag sem sufixo de direcao fica igual (direcao "").
static func normalizar_nome(tag: String) -> Dictionary:
	for direcao: String in DIRECOES:
		var sufixo := "_" + direcao
		if tag.length() > sufixo.length() and tag.ends_with(sufixo):
			return {"nome": tag.trim_suffix(sufixo), "direcao": direcao}
	return {"nome": tag, "direcao": ""}


## Le o JSON e a folha do disco e delega a `parse`. Falha de arquivo vira erro controlado.
static func carregar(caminho_json: String, caminho_png: String) -> Dictionary:
	if not FileAccess.file_exists(caminho_json):
		return _erro("JSON nao encontrado: %s" % caminho_json)
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(caminho_json)) != OK:
		return _erro("JSON invalido em %s (linha %d)" % [caminho_json, json.get_error_line()])
	if not (json.data is Dictionary):
		return _erro("JSON de %s nao e um objeto" % caminho_json)
	if not ResourceLoader.exists(caminho_png):
		return _erro("folha nao encontrada: %s" % caminho_png)
	var textura := load(caminho_png) as Texture2D
	if textura == null:
		return _erro("folha nao e uma textura: %s" % caminho_png)
	return parse(json.data as Dictionary, textura)


## Parse puro do dicionario do JSON. A textura so e guardada nos `AtlasTexture` (pode ser null em teste).
static func parse(dados: Dictionary, textura: Texture2D) -> Dictionary:
	var meta: Variant = dados.get("meta")
	if not (meta is Dictionary):
		return _erro("JSON sem 'meta'")
	var tags: Variant = (meta as Dictionary).get("frameTags")
	if not (tags is Array) or (tags as Array).is_empty():
		return _erro("JSON sem 'meta.frameTags'")
	var quadros: Variant = dados.get("frames")
	if not (quadros is Dictionary):
		return _erro("JSON sem 'frames'")
	var nomes_quadros: Array = (quadros as Dictionary).keys()

	var sprite_frames := SpriteFrames.new()
	sprite_frames.remove_animation(&"default")
	var direcoes: Dictionary = {}
	for tag: Variant in (tags as Array):
		if not (tag is Dictionary):
			return _erro("frameTag que nao e objeto")
		var nome_tag: Variant = (tag as Dictionary).get("name")
		var de: Variant = (tag as Dictionary).get("from")
		var ate: Variant = (tag as Dictionary).get("to")
		if not (nome_tag is String) or (nome_tag as String).is_empty():
			return _erro("frameTag sem 'name'")
		if not (de is float or de is int) or not (ate is float or ate is int):
			return _erro("frameTag '%s' sem 'from'/'to' numericos" % nome_tag)
		var inicio := int(de)
		var fim := int(ate)
		if inicio < 0 or fim < inicio or fim >= nomes_quadros.size():
			return _erro(
				"frameTag '%s' com faixa invalida %d-%d (JSON tem %d quadros)" % [nome_tag, inicio, fim, nomes_quadros.size()]
			)
		var normalizado := normalizar_nome(nome_tag as String)
		var clipe := StringName(normalizado["nome"] as String)
		if sprite_frames.has_animation(clipe):
			return _erro("clipe duplicado depois de normalizar: '%s'" % clipe)
		sprite_frames.add_animation(clipe)
		sprite_frames.set_animation_speed(clipe, VELOCIDADE_BASE)
		sprite_frames.set_animation_loop(clipe, _loop_de(dados, String(clipe)))
		direcoes[String(clipe)] = normalizado["direcao"]
		for indice in range(inicio, fim + 1):
			var nome_quadro: String = nomes_quadros[indice]
			var quadro: Variant = (quadros as Dictionary)[nome_quadro]
			if not (quadro is Dictionary):
				return _erro("quadro '%s' ausente ou invalido em 'frames'" % nome_quadro)
			var recorte: Variant = (quadro as Dictionary).get("frame")
			var duracao: Variant = (quadro as Dictionary).get("duration")
			if not (recorte is Dictionary):
				return _erro("quadro '%s' sem 'frame'" % nome_quadro)
			for chave: String in ["x", "y", "w", "h"]:
				if not ((recorte as Dictionary).get(chave) is float or (recorte as Dictionary).get(chave) is int):
					return _erro("quadro '%s' sem '%s' em 'frame'" % [nome_quadro, chave])
			if not (duracao is float or duracao is int):
				return _erro("quadro '%s' sem 'duration'" % nome_quadro)
			var atlas := AtlasTexture.new()
			atlas.atlas = textura
			var r := recorte as Dictionary
			atlas.region = Rect2(float(r["x"]), float(r["y"]), float(r["w"]), float(r["h"]))
			sprite_frames.add_frame(clipe, atlas, float(duracao))
	return {"ok": true, "erro": "", "frames": sprite_frames, "direcoes": direcoes}


## Loop do clipe em `spritekiln.animations.<clipe>.loop` (nome normalizado); ausente = true.
static func _loop_de(dados: Dictionary, clipe: String) -> bool:
	var extra: Variant = dados.get("spritekiln")
	if not (extra is Dictionary):
		return true
	var animacoes: Variant = (extra as Dictionary).get("animations")
	if not (animacoes is Dictionary):
		return true
	var animacao: Variant = (animacoes as Dictionary).get(clipe)
	if not (animacao is Dictionary):
		return true
	return bool((animacao as Dictionary).get("loop", true))


static func _erro(mensagem: String) -> Dictionary:
	return {"ok": false, "erro": mensagem, "frames": null, "direcoes": {}}
