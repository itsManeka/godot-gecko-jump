extends GutTest

# f725 T5: guarda do preset Android (export_presets.cfg) e do .gitignore. Build/config e comportamento deterministico
# (ADR 0006): o teste le o texto dos arquivos versionados e nunca grava neles. Cada regra e uma funcao que devolve as
# violacoes; o teste da regra confere o arquivo real (sem violacao) e um texto de fixture com defeito (com violacao),
# entao uma regra que passa vazia ou deixa de olhar um preset reprova.

const PRESETS_ANDROID: Array[String] = ["Android", "Android AAB"]
const FORMATO_APK := 0
const FORMATO_AAB := 1
const PERMISSOES_ESPERADAS: Array[String] = ["permissions/internet"]
const CAMPOS_KEYSTORE: Array[String] = [
	"keystore/debug",
	"keystore/debug_user",
	"keystore/debug_password",
	"keystore/release",
	"keystore/release_user",
	"keystore/release_password",
]
const SENHA_DE_MENTIRA := "senha-de-mentira"


func _texto_real(caminho: String) -> String:
	var texto := FileAccess.get_file_as_string(caminho)
	assert_false(texto.is_empty(), "%s lido" % caminho)
	return texto


func _carregar(texto: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	assert_eq(cfg.parse(texto), OK, "o texto do cfg parseia")
	return cfg


# Secao `preset.N` cujo `name` e o pedido; vazio se o preset nao existe.
func _secao_do_preset(cfg: ConfigFile, nome_preset: String) -> String:
	for secao: String in cfg.get_sections():
		if secao.ends_with(".options"):
			continue
		if str(cfg.get_value(secao, "name", "")) == nome_preset:
			return secao
	return ""


func _padroes(valor: Variant) -> PackedStringArray:
	var padroes := PackedStringArray()
	for padrao: String in str(valor).split(","):
		var limpo := padrao.strip_edges()
		if not limpo.is_empty():
			padroes.append(limpo)
	return padroes


# Fixture: um preset Android valido; `opcoes` e `filtros` sobrescrevem o que o caso quer estragar.
func _texto_preset(nome_preset: String, include: String, exclude: String, opcoes: String) -> String:
	return (
		'[preset.1]\n\nname="%s"\nplatform="Android"\ninclude_filter="%s"\nexclude_filter="%s"\n\n'
		% [nome_preset, include, exclude]
		+ "[preset.1.options]\n\n"
		+ opcoes
	)


func _opcoes_validas(formato: int) -> String:
	return (
		"gradle_build/use_gradle_build=true\ngradle_build/export_format=%d\npermissions/internet=true\n" % formato
		+ 'keystore/debug=""\nkeystore/debug_user=""\nkeystore/debug_password=""\n'
		+ 'keystore/release=""\nkeystore/release_user=""\nkeystore/release_password=""\n'
	)


# Fixture com os dois presets Android; `exclude`/`opcoes_apk` estragam so o que o caso quer.
func _texto_dois_presets(exclude: String, opcoes_apk: String, opcoes_aab: String) -> String:
	var aab := _texto_preset("Android AAB", "ranking_local.cfg", exclude, opcoes_aab).replace("preset.1", "preset.2")
	return _texto_preset("Android", "ranking_local.cfg", exclude, opcoes_apk) + "\n" + aab


func _tem_violacao_com(achados: Array[String], trecho: String) -> bool:
	for achado: String in achados:
		if achado.contains(trecho):
			return true
	return false


func _violacoes_keystore(texto: String, nome_preset: String) -> Array[String]:
	var achados: Array[String] = []
	var cfg := _carregar(texto)
	var secao := _secao_do_preset(cfg, nome_preset)
	if secao.is_empty():
		achados.append("preset '%s' ausente" % nome_preset)
		return achados
	for campo: String in CAMPOS_KEYSTORE:
		if not str(cfg.get_value(secao + ".options", campo, "")).is_empty():
			achados.append("%s: %s preenchido" % [nome_preset, campo])
	return achados


func _violacoes_include(texto: String, nome_preset: String) -> Array[String]:
	var achados: Array[String] = []
	var cfg := _carregar(texto)
	var secao := _secao_do_preset(cfg, nome_preset)
	if secao.is_empty():
		achados.append("preset '%s' ausente" % nome_preset)
		return achados
	if not _padroes(cfg.get_value(secao, "include_filter", "")).has("ranking_local.cfg"):
		achados.append("%s: include_filter sem ranking_local.cfg" % nome_preset)
	return achados


func _violacoes_exclude(texto: String) -> Array[String]:
	var achados: Array[String] = []
	var cfg := _carregar(texto)
	for nome_preset: String in PRESETS_ANDROID:
		var secao := _secao_do_preset(cfg, nome_preset)
		if secao.is_empty():
			achados.append("preset '%s' ausente" % nome_preset)
			continue
		var excluidos := _padroes(cfg.get_value(secao, "exclude_filter", ""))
		for obrigatorio: String in ["test/*", "addons/gut/*"]:
			if not excluidos.has(obrigatorio):
				achados.append("%s: exclude_filter sem %s" % [nome_preset, obrigatorio])
	return achados


func _violacoes_permissoes(texto: String) -> Array[String]:
	var achados: Array[String] = []
	var cfg := _carregar(texto)
	for nome_preset: String in PRESETS_ANDROID:
		var secao := _secao_do_preset(cfg, nome_preset)
		if secao.is_empty():
			achados.append("preset '%s' ausente" % nome_preset)
			continue
		var marcadas: Array[String] = []
		for chave: String in cfg.get_section_keys(secao + ".options"):
			var valor: Variant = cfg.get_value(secao + ".options", chave)
			if chave.begins_with("permissions/") and typeof(valor) == TYPE_BOOL and valor:
				marcadas.append(chave)
		for chave: String in marcadas:
			if not PERMISSOES_ESPERADAS.has(chave):
				achados.append("%s: permissao inesperada %s" % [nome_preset, chave])
		for esperada: String in PERMISSOES_ESPERADAS:
			if not marcadas.has(esperada):
				achados.append("%s: permissao esperada %s desligada" % [nome_preset, esperada])
		if _tem_permissao_custom(cfg.get_value(secao + ".options", "permissions/custom_permissions", "")):
			achados.append("%s: custom_permissions preenchido" % nome_preset)
	return achados


# `custom_permissions` vem como String no 4.x atual; aceita tambem lista, caso o formato mude.
func _tem_permissao_custom(valor: Variant) -> bool:
	if valor is String:
		return not (valor as String).strip_edges().is_empty()
	if valor is PackedStringArray or valor is Array:
		return valor.size() > 0
	return false


func _violacoes_gradle(texto: String) -> Array[String]:
	var achados: Array[String] = []
	var cfg := _carregar(texto)
	var formatos := {"Android": FORMATO_APK, "Android AAB": FORMATO_AAB}
	for nome_preset: String in PRESETS_ANDROID:
		var secao := _secao_do_preset(cfg, nome_preset)
		if secao.is_empty():
			achados.append("preset '%s' ausente" % nome_preset)
			continue
		var opcoes := secao + ".options"
		if cfg.get_value(opcoes, "gradle_build/use_gradle_build", false) != true:
			achados.append("%s: Gradle build desligado" % nome_preset)
		if cfg.get_value(opcoes, "gradle_build/export_format", -1) != formatos[nome_preset]:
			achados.append("%s: export_format diferente de %d" % [nome_preset, formatos[nome_preset]])
	return achados


func _faltando_no_gitignore(texto: String, obrigatorios: Array[String]) -> Array[String]:
	var linhas := PackedStringArray()
	for linha: String in texto.split("\n"):
		linhas.append(linha.strip_edges())
	var faltando: Array[String] = []
	for padrao: String in obrigatorios:
		if not linhas.has(padrao):
			faltando.append(padrao)
	return faltando


func _gitignore_real() -> String:
	return _texto_real("res://.gitignore")


func _presets_reais() -> String:
	return _texto_real("res://export_presets.cfg")


func _assert_sem_violacao(achados: Array[String], contexto: String) -> void:
	assert_eq(achados.size(), 0, "%s: %s" % [contexto, ", ".join(achados)])


func test_fixture_valida_nao_tem_violacao_em_nenhuma_regra() -> void:
	var texto := _texto_dois_presets("test/*, addons/gut/*", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	for nome_preset: String in PRESETS_ANDROID:
		_assert_sem_violacao(_violacoes_keystore(texto, nome_preset), "keystore " + nome_preset)
		_assert_sem_violacao(_violacoes_include(texto, nome_preset), "include " + nome_preset)
	_assert_sem_violacao(_violacoes_exclude(texto), "exclude")
	_assert_sem_violacao(_violacoes_permissoes(texto), "permissoes")
	_assert_sem_violacao(_violacoes_gradle(texto), "gradle")


# C2189
func test_preset_android_sem_keystore_preenchida() -> void:
	_assert_sem_violacao(_violacoes_keystore(_presets_reais(), "Android"), "preset Android do repo")
	var mentira := _texto_preset("Android", "", "", _opcoes_validas(FORMATO_APK) + 'keystore/release_password="%s"\n' % SENHA_DE_MENTIRA)
	assert_gt(_violacoes_keystore(mentira, "Android").size(), 0, "senha preenchida no preset Android deve reprovar")
	for campo: String in ["keystore/release_user", "keystore/release"]:
		var outro := _texto_preset("Android", "", "", _opcoes_validas(FORMATO_APK) + '%s="x"\n' % campo)
		assert_gt(_violacoes_keystore(outro, "Android").size(), 0, "%s preenchido deve reprovar" % campo)


# C2190
func test_preset_android_aab_sem_keystore_preenchida() -> void:
	_assert_sem_violacao(_violacoes_keystore(_presets_reais(), "Android AAB"), "preset Android AAB do repo")
	var mentira := _texto_preset("Android AAB", "", "", _opcoes_validas(FORMATO_AAB) + 'keystore/release_password="%s"\n' % SENHA_DE_MENTIRA)
	assert_gt(_violacoes_keystore(mentira, "Android AAB").size(), 0, "senha preenchida no preset Android AAB deve reprovar")


# C2191
func test_preset_ausente_reprova_em_vez_de_passar_vazio() -> void:
	for nome_preset: String in PRESETS_ANDROID:
		assert_gt(_violacoes_keystore("[preset.0]\n\nname=\"Web\"\n", nome_preset).size(), 0, "'%s' ausente deve reprovar" % nome_preset)
		assert_gt(_violacoes_include("", nome_preset).size(), 0, "'%s' ausente reprova tambem o include" % nome_preset)
		assert_eq(_secao_do_preset(_carregar(_presets_reais()), nome_preset).is_empty(), false, "'%s' existe no repo" % nome_preset)


# C2192
func test_include_filter_do_preset_android_tem_ranking_local() -> void:
	_assert_sem_violacao(_violacoes_include(_presets_reais(), "Android"), "preset Android do repo")
	var sem := _texto_preset("Android", "outro.cfg", "", _opcoes_validas(FORMATO_APK))
	assert_gt(_violacoes_include(sem, "Android").size(), 0, "include_filter sem ranking_local.cfg deve reprovar")


# C2193
func test_include_filter_do_preset_android_aab_tem_ranking_local() -> void:
	_assert_sem_violacao(_violacoes_include(_presets_reais(), "Android AAB"), "preset Android AAB do repo")
	var sem := _texto_preset("Android AAB", "", "", _opcoes_validas(FORMATO_AAB))
	assert_gt(_violacoes_include(sem, "Android AAB").size(), 0, "include_filter sem ranking_local.cfg deve reprovar")


# C2194
func test_exclude_filter_dos_presets_android_exclui_test_e_gut() -> void:
	_assert_sem_violacao(_violacoes_exclude(_presets_reais()), "presets do repo")
	var ok := _texto_dois_presets("test/*, addons/gut/*", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	_assert_sem_violacao(_violacoes_exclude(ok), "fixture valida")
	var sem_test := _texto_dois_presets("addons/gut/*", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	assert_true(_tem_violacao_com(_violacoes_exclude(sem_test), "sem test/*"), "exclude sem test/* deve reprovar")
	var sem_gut := _texto_dois_presets("test/*", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	assert_true(_tem_violacao_com(_violacoes_exclude(sem_gut), "sem addons/gut/*"), "exclude sem addons/gut/* deve reprovar")


# C2195
func test_gitignore_tem_keystore() -> void:
	assert_eq(_faltando_no_gitignore(_gitignore_real(), ["*.keystore"]).size(), 0, ".gitignore do repo ignora *.keystore")
	assert_gt(_faltando_no_gitignore("*.jks\n*.apk\n*.aab\n", ["*.keystore"]).size(), 0, "sem *.keystore deve reprovar")


# C2196
func test_gitignore_tem_jks() -> void:
	assert_eq(_faltando_no_gitignore(_gitignore_real(), ["*.jks"]).size(), 0, ".gitignore do repo ignora *.jks")
	assert_gt(_faltando_no_gitignore("*.keystore\n*.apk\n*.aab\n", ["*.jks"]).size(), 0, "sem *.jks deve reprovar")


# C2197
func test_gitignore_tem_apk_e_aab() -> void:
	assert_eq(_faltando_no_gitignore(_gitignore_real(), ["*.apk", "*.aab"]).size(), 0, ".gitignore do repo ignora *.apk e *.aab")
	assert_gt(_faltando_no_gitignore("*.keystore\n*.jks\n*.aab\n", ["*.apk", "*.aab"]).size(), 0, "sem *.apk deve reprovar")
	assert_gt(_faltando_no_gitignore("*.keystore\n*.jks\n*.apk\n", ["*.apk", "*.aab"]).size(), 0, "sem *.aab deve reprovar")


# C2198
func test_permissoes_android_so_internet() -> void:
	_assert_sem_violacao(_violacoes_permissoes(_presets_reais()), "presets do repo")
	var ok := _texto_dois_presets("", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	_assert_sem_violacao(_violacoes_permissoes(ok), "fixture valida")
	var camera := _texto_dois_presets("", _opcoes_validas(FORMATO_APK) + "permissions/camera=true\n", _opcoes_validas(FORMATO_AAB))
	assert_true(_tem_violacao_com(_violacoes_permissoes(camera), "permissao inesperada permissions/camera"), "camera=true deve reprovar")
	var sem_internet := _opcoes_validas(FORMATO_AAB).replace("permissions/internet=true", "permissions/internet=false")
	var desligada := _texto_dois_presets("", _opcoes_validas(FORMATO_APK), sem_internet)
	assert_true(_tem_violacao_com(_violacoes_permissoes(desligada), "desligada"), "internet desligada deve reprovar")
	for nome_preset: String in PRESETS_ANDROID:
		var custom := 'permissions/custom_permissions="com.exemplo.MENTIRA"\n'
		var apk := _opcoes_validas(FORMATO_APK) + (custom if nome_preset == "Android" else "")
		var aab := _opcoes_validas(FORMATO_AAB) + (custom if nome_preset == "Android AAB" else "")
		var com_custom := _texto_dois_presets("", apk, aab)
		assert_true(
			_tem_violacao_com(_violacoes_permissoes(com_custom), "%s: custom_permissions" % nome_preset),
			"custom_permissions preenchido no preset %s deve reprovar" % nome_preset
		)


# C2199
func test_gradle_ligado_e_formato_de_cada_preset_android() -> void:
	_assert_sem_violacao(_violacoes_gradle(_presets_reais()), "presets do repo")
	var ok := _texto_dois_presets("", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_AAB))
	_assert_sem_violacao(_violacoes_gradle(ok), "fixture valida")
	var desligado := _opcoes_validas(FORMATO_APK).replace("use_gradle_build=true", "use_gradle_build=false")
	var sem_gradle := _texto_dois_presets("", desligado, _opcoes_validas(FORMATO_AAB))
	assert_true(_tem_violacao_com(_violacoes_gradle(sem_gradle), "Gradle build desligado"), "Gradle desligado deve reprovar")
	var formato_errado := _texto_dois_presets("", _opcoes_validas(FORMATO_APK), _opcoes_validas(FORMATO_APK))
	assert_true(_tem_violacao_com(_violacoes_gradle(formato_errado), "Android AAB: export_format"), "AAB com formato APK deve reprovar")
	var cfg := _carregar(_presets_reais())
	var secao_aab := _secao_do_preset(cfg, "Android AAB")
	assert_eq(cfg.get_value(secao_aab + ".options", "gradle_build/export_format"), FORMATO_AAB, "Android AAB exporta AAB")
