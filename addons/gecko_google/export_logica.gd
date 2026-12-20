extends RefCounted

# Regras do export do login Google nativo, sem depender do editor: o EditorExportPlugin so e instanciavel pelo editor
# (nao no GUT headless), entao tudo que o teste precisa provar mora aqui e export_plugin.gd apenas delega.

const AAR_CAMINHO := "res://addons/gecko_google/bin/gecko-google.aar"
const PLATAFORMA_ANDROID := "Android"
# Versoes exatas, as mesmas de android/plugin-google/build.gradle (estaveis no Google Maven).
const DEPENDENCIAS: Array[String] = [
	"androidx.credentials:credentials:1.6.0",
	"androidx.credentials:credentials-play-services-auth:1.6.0",
	"com.google.android.libraries.identity.googleid:googleid:1.2.1",
]

# Injetaveis em teste: quem reporta o erro e quem diz se o AAR existe.
var reportar_erro: Callable = Callable(self, "_push_erro")
var aar_existe: Callable = Callable(self, "_aar_existe_no_disco")


func suporta_plataforma(nome_os: String) -> bool:
	return nome_os == PLATAFORMA_ANDROID


func dependencias_android(nome_os: String) -> PackedStringArray:
	if not suporta_plataforma(nome_os):
		return PackedStringArray()
	return PackedStringArray(DEPENDENCIAS)


# Caminho do AAR a incluir; AAR ausente no export Android e erro (nao silencio): sem ele o app nao tem o plugin.
func bibliotecas_android(nome_os: String) -> PackedStringArray:
	if not suporta_plataforma(nome_os):
		return PackedStringArray()
	if not bool(aar_existe.call(AAR_CAMINHO)):
		reportar_erro.call(
			"GeckoGoogle: AAR ausente (%s). Gere com `gradlew copiarAar` em android/plugin-google/ (README)." % AAR_CAMINHO
		)
	return PackedStringArray([AAR_CAMINHO])


func _push_erro(mensagem: String) -> void:
	push_error(mensagem)


func _aar_existe_no_disco(caminho: String) -> bool:
	return FileAccess.file_exists(caminho)
