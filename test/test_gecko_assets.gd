extends GutTest

# A folha e o JSON do gecko sao copias byte a byte do export da esteira (ADR 0015: ajuste = spec + novo export).
# Os hashes sao fixos no teste porque a esteira nao esta no CI.
const PNG_PATH := "res://assets/gecko/gecko.png"
const JSON_PATH := "res://assets/gecko/gecko.json"
const SHA256_PNG := "493424bb47b1d9aacfa9a2211d0d658f1f7a023f03fbaeeb6e95187526df5c7b"
const SHA256_JSON := "425f73fdbaecbd21569f031bfe97de02f175ac47363633b5cf610a7d2955f2e7"


func _sha256_de(caminho: String) -> String:
	var bytes := FileAccess.get_file_as_bytes(caminho)
	var contexto := HashingContext.new()
	contexto.start(HashingContext.HASH_SHA256)
	contexto.update(bytes)
	return contexto.finish().hex_encode()


func test_png_e_json_sao_byte_a_byte_o_export_da_esteira() -> void:
	assert_eq(_sha256_de(PNG_PATH), SHA256_PNG, "sha256 do gecko.png")
	assert_eq(_sha256_de(JSON_PATH), SHA256_JSON, "sha256 do gecko.json")


func test_folha_mede_512_por_576_e_json_tem_9_clipes() -> void:
	var textura := load(PNG_PATH) as Texture2D
	assert_not_null(textura, "gecko.png carrega como Texture2D (import feito)")
	assert_eq(textura.get_size(), Vector2(512, 576), "folha do gecko mede 512x576")
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	assert_true(dados is Dictionary, "gecko.json e um objeto JSON")
	var meta: Dictionary = (dados as Dictionary).get("meta", {})
	var tags: Array = meta.get("frameTags", [])
	assert_eq(tags.size(), 9, "meta.frameTags tem os 9 clipes")
