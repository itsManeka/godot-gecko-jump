extends GutTest

# f750 T1: kit de interface (esteira) e Jersey 15 copiados sem edicao para o jogo.
# Os hashes abaixo saem de `sha256sum` sobre esteira-sprites/jogos/gecko-jump/export/ui/ (o teste nao le a esteira).

const PASTA_KIT := "res://assets/ui/kit/"
const JERSEY_TTF := "res://fonts/Jersey15-Regular.ttf"
const JERSEY_IMPORT := "res://fonts/Jersey15-Regular.ttf.import"
const JERSEY_OFL := "res://fonts/Jersey15-OFL.txt"
const ORIG_TROFEU := "res://assets/src/_orig/icone-trofeu.png"
const PECAS: Array[String] = ["aba", "botao", "botao_hud", "campo", "cheio", "cta", "linha", "placa", "tecla", "trilho"]
const ESTADOS: Array[String] = ["normal", "apertado", "desligado", "foco"]
const SHA_OFL := "436d5836064cec796c7ddde6fb4faeabdb6f2f17443a24a30d0c38b75d13f922"

const SHA_KIT := {
	"aba-apertado.png": "08f4ae6429c783c9f7bbac9e9e7aba6fe6622c52781ea81fcc0b11570261a168",
	"aba-desligado.png": "eb1d3552fdd3ff0925554fdd2c815eec2955e8364ff3a9b2771aafb0415ef04a",
	"aba-foco.png": "96ccb34fb3024c77dc00c150c0bf0b66d6ca4ae21acd30d5b8c520c68b503d4b",
	"aba-normal.png": "2af63d5648d9fdbca63f79a3f10570ab35ee25ac98f1af8edc48f7ba7de93520",
	"botao-apertado.png": "08f4ae6429c783c9f7bbac9e9e7aba6fe6622c52781ea81fcc0b11570261a168",
	"botao-desligado.png": "eb1d3552fdd3ff0925554fdd2c815eec2955e8364ff3a9b2771aafb0415ef04a",
	"botao-foco.png": "37184c114baf7499cd3f3cec71eaf5908dee9b9df7a854c90e8d7f8801698f40",
	"botao-normal.png": "2af63d5648d9fdbca63f79a3f10570ab35ee25ac98f1af8edc48f7ba7de93520",
	"botao_hud-apertado.png": "89f0f848a3c9f22aaec6060fda478078f3836452be26ddf2f24cfbaaa95e5463",
	"botao_hud-desligado.png": "eb1d3552fdd3ff0925554fdd2c815eec2955e8364ff3a9b2771aafb0415ef04a",
	"botao_hud-foco.png": "b4813d0dbd94f6efa4529c51250588d7f2b07bc5e1ec0e63f9036c4bb190547f",
	"botao_hud-normal.png": "a207ba110be6f82b4712915d6224c50f10dece4960bb301fb541867f40c99d1c",
	"campo-apertado.png": "a981f1f9a31976563f9053d058abb6366a491f9b048c87868e22fdccd4eacd4b",
	"campo-desligado.png": "d54d6173553dd72639108bbeb9dd4079979d87771c547d824ef33f6e3d1152aa",
	"campo-foco.png": "af3a131d6652851a6c572f755e57099c0405114c06124d16fb5dee3c782b4a95",
	"campo-normal.png": "92dd6983f20c7963632ed1d3898f15e6cf0468e0e73338a6b38ab57eeec52eac",
	"cheio-apertado.png": "74624c940a3a1ffe3367cb0f866d21ab5584465d3b559e55bef304bdacc3746c",
	"cheio-desligado.png": "74624c940a3a1ffe3367cb0f866d21ab5584465d3b559e55bef304bdacc3746c",
	"cheio-foco.png": "74624c940a3a1ffe3367cb0f866d21ab5584465d3b559e55bef304bdacc3746c",
	"cheio-normal.png": "74624c940a3a1ffe3367cb0f866d21ab5584465d3b559e55bef304bdacc3746c",
	"cta-apertado.png": "11609297db4358e47d020ac3f4d410a6038ccb1afc2f58468d3ec3370e0c31ce",
	"cta-desligado.png": "be12fea580703434703d13173d1ee4023c1c96d954869ccb2ae024d0e44e2e77",
	"cta-foco.png": "d0e7d246ebbbb22c496f146b90a27be00c46386338631630b603c5c8d0634919",
	"cta-normal.png": "737c498008d1ecc8798230dcfc5569f9a3d2062b57cfaee32e538b78e3379a5f",
	"icone-aponta.png": "c52c8ab05eb5f07e18cad281a6d40cf5dd7071590ad90b90c2674cc40181160b",
	"icone-calendario.png": "3d80cce6c61e85b63953a37256495d9b8ee98ab1b322ab828ed3080553a17b02",
	"icone-casa.png": "a4a5ee351e5291dd0b0785f9404591181ce59e76aa668f564ab0ed8322311fa8",
	"icone-check.png": "1fa26386c15c755bec02a13a5415196bebc9c77dab71eb2a231ac935951cd3e5",
	"icone-dedo-1.png": "55b9031a64964659803d97f4a365119822aa0228e5753edf9fc085d23d788683",
	"icone-dedo.png": "59d6fdcdd938f3b94f20c3efc71c5bf472737962cc50377833ccc39b7ee9f5c6",
	"icone-engrenagem.png": "b85b25081ed463fe45c4de9e8345d4a4e8703c0328352ff8a268ed6e9f6f468c",
	"icone-fechar.png": "f2669df377e5bac7e7f7791ea6974f9a45e09a5437608af9f8586410cb1899d4",
	"icone-lua.png": "6dbab11ec95fdf6e268e3a86b9ce9c569f069e4d40a93fbab5e74ee0f1dc5aab",
	"icone-marca-1.png": "d5fafe646ef88338cee093bb3aebd244205fb7e37e032b93767f25a56b638dfe",
	"icone-marca.png": "27aafe7888f5681de6324786b210b5e3e5fa731c3d8dbb59166c8e649d09bc62",
	"icone-pausa.png": "6078d81ef9d5cddc95d67ff5bbbc87278e2f2cf35ce7577d2d8d872039324968",
	"icone-puxador.png": "e0b1b347fd9bf7952b26d9a128c1e6e95a82e3d15f7b409e6803b97a60bf9ac9",
	"icone-recorde-1.png": "32d3d2b54f3779dcb07b0922a71f2aa75a4db47f735bfa10283ba7a8090faf87",
	"icone-recorde-2.png": "57b521709c1d9b70357391a89297924c6b947fe3b6cab52dbd466daa1ca81e8c",
	"icone-recorde-3.png": "921942e3eaea5da179f8715605aeab90b6c12279c51515107721844d35dcfd9f",
	"icone-recorde-4.png": "3e569609695128c144f05fef0b5a09c4e51d66e4d93fe81728fa878620746666",
	"icone-recorde-5.png": "d05113067ded081716b62b73100f0220f3082a80f9ae51ba47f4f12265b6d7fc",
	"icone-recorde.png": "708da9e0858154f16ed215a7f5328f1086e8507465b78a5d6d6772b420bf8890",
	"icone-reiniciar.png": "aa39f05391ddceade68e46bfd7f3ee1409129951cd2f372212dfc5da73e4136c",
	"icone-relogio-1.png": "badc1f329930b8379815590a1c6f99e827cce36842e431a7cdb1ae4e38ecd2a9",
	"icone-relogio-2.png": "5f7dc36da93cc59afb99eef61583a243a0767d8199fab5ab192db76c8f4c4534",
	"icone-relogio-3.png": "cceec00aa3535ee9e88ecbb514c31286c0cb3fa717a09407668eece06eef5c8b",
	"icone-relogio-4.png": "dbfa9ceff1efe32a560e9cda8b3054bf5dc83eddad996a0c4185b82410198dc3",
	"icone-relogio-5.png": "326415fb2e19d674bdb804cb35b99cc8e9acc42aa773dc2d3599860fddfc5afc",
	"icone-relogio-6.png": "5a84795ff52f3fe08fe2d45bc4a8e238859d67e90c57033deb123ba2dee003a0",
	"icone-relogio-7.png": "c5a1c796d447b88fb7cae9cb3262f7a68a2e83265635aab285d487b12b453e0d",
	"icone-relogio.png": "77c5f7c4461c8414fbf6055ed7c8550a3dea859fc0ecac2233147602888421b4",
	"icone-seta_dir.png": "5b6e21ad2ba6ba071b055089a3c88796e6abdee6d18030e33666cd184796f8dd",
	"icone-seta_esq.png": "4a2478fc33ebb9bb901495fb1e8e5e78cc3c83ad924556e5197a941205b082d0",
	"icone-som-1.png": "e5c35d503b3e1ca4133da80e42c5363a75404059a9d39f54904cee44bbe45654",
	"icone-som.png": "ca4fb65371b28bad5573d8dc83d2c1f1ece45f6ec660d116cb29571ec8bcc702",
	"icone-trofeu.png": "d569abd650a945a2ec7bbcadf542ca0afcb6d37f767771a424d5f0532845010e",
	"linha-apertado.png": "67e8ef952349d576bfeb45138a7917e4c23cfa6a264533317ae62d1e79fa85d0",
	"linha-desligado.png": "67e8ef952349d576bfeb45138a7917e4c23cfa6a264533317ae62d1e79fa85d0",
	"linha-foco.png": "17da73c1df39cc7d2b0fd9a42406e642931d86aff2d27f0573d89b45ddf4dfdc",
	"linha-normal.png": "67e8ef952349d576bfeb45138a7917e4c23cfa6a264533317ae62d1e79fa85d0",
	"placa-apertado.png": "033adda644523af3b160a365c98de28a54c4d539ab455100a231b04d443e02e3",
	"placa-desligado.png": "033adda644523af3b160a365c98de28a54c4d539ab455100a231b04d443e02e3",
	"placa-foco.png": "033adda644523af3b160a365c98de28a54c4d539ab455100a231b04d443e02e3",
	"placa-normal.png": "033adda644523af3b160a365c98de28a54c4d539ab455100a231b04d443e02e3",
	"tecla-apertado.png": "1a8f7ae5ec61721c6dc63f734cbba30d0c4e178fce86012a75860ffa061b438d",
	"tecla-desligado.png": "9dd1d27fe251f9de731f456e97f34503a7bf4f2395fc64774a4f65834715f51e",
	"tecla-foco.png": "0ad38515be147d685c3e88d593bf61e57aa8f83a66eaa3ea0014f9a096414c01",
	"tecla-normal.png": "bb01f755eca4049a911304cc09c1cecd57cb0e0007838ebcc458d0478443dacc",
	"trilho-apertado.png": "b75a152c2d759522299353cbe8a799d35fc7b7ce8acfc447cfb9204c7a0398b6",
	"trilho-desligado.png": "b75a152c2d759522299353cbe8a799d35fc7b7ce8acfc447cfb9204c7a0398b6",
	"trilho-foco.png": "b75a152c2d759522299353cbe8a799d35fc7b7ce8acfc447cfb9204c7a0398b6",
	"trilho-normal.png": "b75a152c2d759522299353cbe8a799d35fc7b7ce8acfc447cfb9204c7a0398b6",
	"ui.json": "1f83779c91fc26c9b1e9272f359d285c5a855f3cc73900ed278e7ee1501db84d",
}
const SHA_JERSEY_TTF := "dbe00479d62bb3b9fcf0d28f88a021ffc4bd7b01d6ad5c6f74b5fa371bb210ed"


func _pngs_do_kit() -> PackedStringArray:
	var saida := PackedStringArray()
	for nome in DirAccess.get_files_at(PASTA_KIT):
		if nome.get_extension() == "png":
			saida.append(nome)
	return saida


func test_c1500_import_da_jersey_pixel_perfeita_chave_a_chave() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(JERSEY_IMPORT), OK, "carrega o .import da Jersey 15")
	assert_eq(int(cfg.get_value("params", "antialiasing")), 0, "antialiasing = 0")
	assert_eq(int(cfg.get_value("params", "hinting")), 0, "hinting = 0")
	assert_eq(int(cfg.get_value("params", "subpixel_positioning")), 0, "subpixel_positioning = 0")
	assert_almost_eq(float(cfg.get_value("params", "oversampling")), 1.0, 0.0001, "oversampling = 1.0")
	assert_false(bool(cfg.get_value("params", "generate_mipmaps")), "generate_mipmaps = false")


func test_c1501_todo_png_do_kit_tem_import_sem_compressao_e_sem_mipmaps() -> void:
	var pngs := _pngs_do_kit()
	assert_eq(pngs.size(), 73, "40 pecas + 33 icones em assets/ui/kit/")
	for nome in pngs:
		var texto := FileAccess.get_file_as_string(PASTA_KIT + nome + ".import")
		assert_true(texto.contains("compress/mode=0\n"), "%s: compress/mode=0" % nome)
		assert_true(texto.contains("mipmaps/generate=false\n"), "%s: mipmaps/generate=false" % nome)


func test_c1502_hash_de_pecas_icones_ui_json_e_ttf_igual_ao_export() -> void:
	assert_eq(SHA_KIT.size(), 74, "tabela: 40 pecas + 33 icones + ui.json")
	for nome in SHA_KIT:
		assert_eq(FileAccess.get_sha256(PASTA_KIT + nome), SHA_KIT[nome], "%s difere do export da esteira" % nome)
	assert_eq(FileAccess.get_sha256(JERSEY_TTF), SHA_JERSEY_TTF, "Jersey15-Regular.ttf difere do export")
	assert_eq(FileAccess.get_sha256(JERSEY_OFL), SHA_OFL, "Jersey15-OFL.txt difere do export")


func test_c1503_ui_json_parseia_com_10_pecas_e_40_png_de_peca() -> void:
	var texto := FileAccess.get_file_as_string(PASTA_KIT + "ui.json")
	assert_ne(texto, "", "FileAccess le ui.json")
	var dados: Variant = JSON.parse_string(texto)
	assert_true(dados is Dictionary, "ui.json parseia como objeto")
	var pecas: Dictionary = (dados as Dictionary).get("pecas", {})
	assert_eq(pecas.size(), 10, "10 pecas no ui.json")
	var achados := 0
	for peca in pecas:
		assert_true(PECAS.has(peca), "peca inesperada: %s" % peca)
		for estado in ESTADOS:
			if FileAccess.file_exists("%s%s-%s.png" % [PASTA_KIT, peca, estado]):
				achados += 1
	assert_eq(achados, 40, "10 pecas x 4 estados = 40 PNG")


# C2008 [mutacao]: `ui.json` tem a peca `tecla` com os 4 estados do kit; os nos `tecla` do roteiro de teclado tem alvo >= 48
func test_c2008_ui_json_tem_tecla_com_os_estados_do_kit_e_alvo_minimo_48() -> void:
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(PASTA_KIT + "ui.json"))
	assert_true(dados is Dictionary, "ui.json parseia como objeto")
	var pecas: Dictionary = (dados as Dictionary).get("pecas", {})
	assert_true(pecas.has("tecla"), "ui.json tem a peca tecla")
	var estados: Array = (pecas.get("tecla", {}) as Dictionary).get("estados", [])
	assert_eq(estados.size(), ESTADOS.size(), "tecla tem os 4 estados do kit")
	for estado in ESTADOS:
		assert_true(estados.has(estado), "tecla tem o estado %s" % estado)
		assert_true(FileAccess.file_exists("%stecla-%s.png" % [PASTA_KIT, estado]), "tecla-%s.png existe" % estado)
	var roteiro: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/tutorial/primeira_partida_teclado.json"))
	var contadas := 0
	for passo in (roteiro as Dictionary).get("passos", []):
		for no in (passo as Dictionary).get("nos", []):
			if (no as Dictionary).get("peca", "") == "tecla":
				contadas += 1
				assert_gte(minf(float(no["w"]), float(no["h"])), 48.0, "alvo da tecla %s no passo %s >= 48" % [str(no.get("id", "")), str(passo["id"])])
	assert_gt(contadas, 0, "o roteiro de teclado usa nos tecla")


func test_c1505_original_do_icone_trofeu_24x24_preservado_em_orig() -> void:
	var imagem := Image.load_from_file(ProjectSettings.globalize_path(ORIG_TROFEU))
	assert_not_null(imagem, "icone-trofeu.png antigo existe em assets/src/_orig/")
	if imagem != null:
		assert_eq(imagem.get_size(), Vector2i(24, 24), "o original colide por nome com o novo 24x23")
