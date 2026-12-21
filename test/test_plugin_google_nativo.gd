extends GutTest

# f848 T1: plugin Android do login Google nativo. O Credential Manager real so roda em aparelho (T4/T12); aqui ficam as
# garantias de build e de privacidade que o repo consegue provar sem aparelho: (a) a fonte Kotlin nao registra token,
# nonce, e-mail nem mensagem de excecao; (b) o export injeta o AAR e as bibliotecas e so age no Android; (c) AAR ausente
# no export Android e erro, nunca silencio. O arquivo real nunca e alterado: a fixture "ruim" e copia.

const Logica := preload("res://addons/gecko_google/export_logica.gd")
const RAIZ_KOTLIN := "res://android/plugin-google/src/main/kotlin"
const BUILD_GRADLE := "res://android/plugin-google/build.gradle"
const MANIFESTO := "res://android/plugin-google/src/main/AndroidManifest.xml"
# Qualquer chamada de log/saida na fonte do plugin: o token e o nonce passam por ela, entao nenhuma e permitida.
const PADROES_PROIBIDOS: Array[String] = [
	"Log.",
	"println",
	"printStackTrace",
	"System.out",
	"System.err",
	".message",
	".localizedMessage",
	"stackTraceToString",
]

# Unico log permitido (f848 T9 corr1): so o tipo da excecao e o codigo mapeado, nunca mensagem, token, nonce ou e-mail.
const LOG_PERMITIDO := 'Log.w(TAG, "falha do Credential Manager: tipo=${e::class.java.simpleName} codigo=$codigo")'
const GECKO_GOOGLE_KT := "res://android/plugin-google/src/main/kotlin/com/chumgames/geckojump/google/GeckoGoogle.kt"

var _reportados: Array[String] = []


func before_each() -> void:
	_reportados.clear()


func _arquivos_kotlin(dir_path: String = RAIZ_KOTLIN) -> Array[String]:
	var achados: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return achados
	for sub: String in dir.get_directories():
		achados.append_array(_arquivos_kotlin(dir_path.path_join(sub)))
	for arquivo: String in dir.get_files():
		if arquivo.ends_with(".kt"):
			achados.append(dir_path.path_join(arquivo))
	return achados


# Linhas (sem comentario) que contem algum padrao proibido; formato "<n>: <linha>".
func _linhas_proibidas(texto: String) -> Array[String]:
	var achados: Array[String] = []
	var numero := 0
	for linha: String in texto.split("\n"):
		numero += 1
		var codigo := linha.strip_edges()
		if codigo.begins_with("//") or codigo.begins_with("*") or codigo.begins_with("/*"):
			continue
		if codigo == LOG_PERMITIDO:
			continue
		for padrao: String in PADROES_PROIBIDOS:
			if codigo.contains(padrao):
				achados.append("%d: %s" % [numero, codigo])
				break
	return achados


func _logica() -> RefCounted:
	var logica: RefCounted = Logica.new()
	logica.reportar_erro = func(mensagem: String) -> void: _reportados.append(mensagem)
	return logica


# C2200
func test_fonte_kotlin_sem_log_de_token_nonce_email_ou_mensagem_de_excecao() -> void:
	var arquivos := _arquivos_kotlin()
	assert_gt(arquivos.size(), 0, "a fonte Kotlin do plugin existe (varredura nao pode passar vazia)")
	for caminho: String in arquivos:
		var texto := FileAccess.get_file_as_string(caminho)
		assert_false(texto.is_empty(), "%s lido" % caminho)
		var achados := _linhas_proibidas(texto)
		assert_eq(achados.size(), 0, "%s com log/saida proibida: %s" % [caminho, ", ".join(achados)])
	# Prova de que a varredura nao e vacua: copia do texto real com linhas ruins injetadas.
	var base := FileAccess.get_file_as_string(arquivos[0])
	for ruim: String in [
		"Log.d(TAG, token)",
		"println(nonce)",
		"e.printStackTrace()",
		"emitSignal(SINAL_FALHA, e.message)",
		'Log.e(TAG, "falha", e)',
	]:
		assert_gt(_linhas_proibidas(base + "\n    " + ruim + "\n").size(), 0, "'%s' injetada deve reprovar" % ruim)
	assert_eq(_linhas_proibidas(base + "\n    // Log.d usaria o token\n").size(), 0, "comentario nao conta")


# C2223
func test_c2223_cancelamento_sem_rede_validada_vira_network_e_o_log_so_leva_o_tipo() -> void:
	var texto := FileAccess.get_file_as_string(GECKO_GOOGLE_KT)
	assert_false(texto.is_empty(), "C2223: GeckoGoogle.kt lido")
	assert_true(texto.contains("ConnectivityManager"), "C2223: consulta o ConnectivityManager")
	assert_true(texto.contains("NET_CAPABILITY_VALIDATED"), "C2223: exige a capacidade VALIDATED")
	assert_true(texto.contains("getNetworkCapabilities(ativa)"), "C2223: capacidades da rede ativa")
	assert_true(
		_rede_checada_antes_do_mapeamento(texto),
		"C2223: qualquer GetCredentialException sem rede validada vira network, checado antes do mapeamento por tipo"
	)
	assert_true(
		texto.contains("is GetCredentialCancellationException -> CODIGO_CANCELLED"),
		"C2223: com rede, o cancelamento segue cancelled"
	)
	assert_true(texto.contains("is NoCredentialException -> CODIGO_NO_CREDENTIAL"), "C2223: com rede, no_credential por tipo")
	assert_true(texto.contains("else -> CODIGO_UNKNOWN"), "C2223: com rede, o resto segue unknown")
	# Falha ao consultar nao vira network: o catch devolve false.
	var consulta := texto.substr(texto.find("private fun semRedeValidada"))
	assert_true(consulta.contains("} catch (e: Exception) {\n        false"), "C2223: falha ao consultar nao vira network")
	# O unico Log do arquivo e o do onError, com o tipo e o codigo; nada de message/errorMessage/token/nonce/e-mail.
	var logs: Array[String] = []
	for linha: String in texto.split("\n"):
		var codigo := linha.strip_edges()
		if codigo.begins_with("//") or codigo.begins_with("*") or codigo.begins_with("/*"):
			continue
		if codigo.contains("Log.") and not codigo.begins_with("import"):
			logs.append(codigo)
	assert_eq(logs.size(), 1, "C2223: um unico Log (o do onError)")
	assert_eq(logs[0], LOG_PERMITIDO, "C2223: o Log.w leva so o tipo da excecao e o codigo")
	for proibido: String in ["message", "errorMessage", "localizedMessage", "idToken", "nonce", "email"]:
		assert_false(LOG_PERMITIDO.contains(proibido), "C2223: o Log.w nao cita %s" % proibido)
	var manifesto := FileAccess.get_file_as_string(MANIFESTO)
	assert_true(
		manifesto.contains('<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />'),
		"C2223: o manifesto declara ACCESS_NETWORK_STATE"
	)


# Verdadeiro so se o `codigoDe` checa a rede validada antes do `when` por tipo (cobre todos os tipos de excecao).
func _rede_checada_antes_do_mapeamento(texto: String) -> bool:
	var ini := texto.find("private fun codigoDe")
	var fim := texto.find("private fun semRedeValidada")
	if ini < 0 or fim < ini:
		return false
	var corpo := texto.substr(ini, fim - ini)
	var checagem := corpo.find("if (semRedeValidada()) return CODIGO_NETWORK")
	var mapeamento := corpo.find("when (e)")
	if checagem < 0 or mapeamento < 0 or checagem > mapeamento:
		return false
	# A checagem so dentro do ramo do cancelamento nao cobre os demais tipos.
	return not corpo.contains("GetCredentialCancellationException -> if (semRedeValidada())")


# C2223 (borda: a varredura reprova a checagem de rede so no ramo do cancelamento, formato anterior a correcao 2)
func test_c2223_varredura_reprova_checagem_de_rede_so_no_ramo_do_cancelamento() -> void:
	var texto := FileAccess.get_file_as_string(GECKO_GOOGLE_KT)
	assert_true(_rede_checada_antes_do_mapeamento(texto), "C2223: o .kt real passa na varredura")
	var antigo := (
		"private fun codigoDe(e: GetCredentialException): String = when (e) {\n"
		+ "    is GetCredentialCancellationException -> if (semRedeValidada()) CODIGO_NETWORK else CODIGO_CANCELLED\n"
		+ "    else -> CODIGO_UNKNOWN\n}\n\nprivate fun semRedeValidada(): Boolean = false\n"
	)
	assert_false(_rede_checada_antes_do_mapeamento(antigo), "C2223: checagem so no ramo do cancelamento reprova")
	var depois := (
		"private fun codigoDe(e: X): String {\n    return when (e) {\n        else -> CODIGO_UNKNOWN\n    }\n"
		+ "    if (semRedeValidada()) return CODIGO_NETWORK\n}\nprivate fun semRedeValidada() = false\n"
	)
	assert_false(_rede_checada_antes_do_mapeamento(depois), "C2223: checagem depois do when reprova")
	assert_false(_rede_checada_antes_do_mapeamento(""), "C2223: texto vazio reprova")


# C2201
func test_dependencias_aar_e_plataforma_do_export_plugin() -> void:
	var logica := _logica()
	var dependencias: PackedStringArray = logica.dependencias_android("Android")
	for trecho: String in [
		"androidx.credentials:credentials:",
		"credentials-play-services-auth",
		"com.google.android.libraries.identity.googleid:googleid:",
	]:
		var achou := false
		for dependencia: String in dependencias:
			achou = achou or dependencia.contains(trecho)
		assert_true(achou, "dependencia com '%s'" % trecho)
	for dependencia: String in dependencias:
		assert_false(dependencia.contains("+"), "versao exata, sem '+': %s" % dependencia)
		assert_eq(dependencia.count(":"), 2, "coordenada grupo:artefato:versao: %s" % dependencia)
	var libraries: PackedStringArray = logica.bibliotecas_android("Android")
	assert_eq(libraries.size(), 1, "uma biblioteca local: o AAR do plugin")
	assert_true(libraries.has("res://addons/gecko_google/bin/gecko-google.aar"), "caminho do AAR do plugin")
	assert_true(logica.suporta_plataforma("Android"), "Android e suportado")
	for outro: String in ["Web", "Windows", "Linux", "macOS", "iOS", ""]:
		assert_false(logica.suporta_plataforma(outro), "'%s' nao e suportado" % outro)
		assert_eq(logica.dependencias_android(outro).size(), 0, "%s: sem dependencias" % outro)
		assert_eq(logica.bibliotecas_android(outro).size(), 0, "%s: sem biblioteca" % outro)


# C2201 (o EditorExportPlugin so delega; fonte do build e manifesto alinhados as dependencias)
func test_build_gradle_manifesto_e_ponte_alinhados_ao_export_plugin() -> void:
	var ponte := FileAccess.get_file_as_string("res://addons/gecko_google/export_plugin.gd")
	for delegacao: String in [
		"_logica.suporta_plataforma(platform.get_os_name())",
		"_logica.bibliotecas_android(platform.get_os_name())",
		"_logica.dependencias_android(platform.get_os_name())",
	]:
		assert_true(ponte.contains(delegacao), "export_plugin.gd delega: %s" % delegacao)
	var build := FileAccess.get_file_as_string(BUILD_GRADLE)
	assert_false(build.is_empty(), "build.gradle do plugin lido")
	for dependencia: String in Logica.DEPENDENCIAS:
		var partes := dependencia.split(":")
		if partes[1] == "credentials-play-services-auth":
			continue
		var chave := "credentials" if partes[0] == "androidx.credentials" else "googleId"
		var re := RegEx.create_from_string("%s\\s*:\\s*'%s'" % [chave, partes[2].replace(".", "\\.")])
		assert_not_null(re.search(build), "build.gradle fixa %s em %s" % [chave, partes[2]])
	var manifesto := FileAccess.get_file_as_string(MANIFESTO)
	assert_true(manifesto.contains("org.godotengine.plugin.v2.GeckoGoogle"), "meta-data de plugin v2")
	assert_true(manifesto.contains("com.chumgames.geckojump.google.GeckoGoogle"), "classe do plugin no manifesto")


# C2202
func test_aar_ausente_no_android_reporta_erro_e_fora_do_android_nao() -> void:
	var logica := _logica()
	logica.aar_existe = func(_caminho: String) -> bool: return false
	logica.bibliotecas_android("Android")
	assert_eq(_reportados.size(), 1, "AAR ausente no export Android: 1 erro")
	assert_true(_reportados[0].contains("AAR ausente"), "mensagem diz o que faltou")
	_reportados.clear()
	var fora: PackedStringArray = logica.bibliotecas_android("Web")
	assert_eq(_reportados.size(), 0, "AAR ausente fora do Android: nenhum erro")
	assert_eq(fora.size(), 0, "fora do Android: nenhuma biblioteca")
	logica.aar_existe = func(_caminho: String) -> bool: return true
	logica.bibliotecas_android("Android")
	assert_eq(_reportados.size(), 0, "AAR presente no Android: nenhum erro")
