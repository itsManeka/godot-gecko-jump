extends GutTest

# ContaErros: texto proprio e destino por error_code. Cenarios C2101-C2109.

const Erros := preload("res://scripts/ContaErros.gd")

const CRU := "MENSAGEM-CRUA-NAO-EXIBIR"
const EMAIL := "ana@exemplo.com"
const SENHA := "senha-secreta-123"

const TODOS: Array[String] = [
	"ACCOUNT_REQUIRED", "EMAIL_NOT_VERIFIED", "NICKNAME_REQUIRED", "EMAIL_EXISTS", "INVALID_LOGIN_CREDENTIALS",
	"WEAK_PASSWORD", "INVALID_EMAIL", "TOO_MANY_ATTEMPTS", "USER_DISABLED", "SESSION_EXPIRED", "SESSION_NOT_SAVED",
	"ACCOUNT_EXISTS", "GOOGLE_ALREADY_LINKED", "GOOGLE_EXCHANGE_FAILED", "LOGIN_CODE_EXPIRED", "LOGIN_CODE_INVALID",
	"LOGIN_IN_PROGRESS", "RATE_LIMITED", "CANCELLED", "OFFLINE", "TIMEOUT", "NOT_CONFIGURED", "GOOGLE_NATIVE_UNAVAILABLE",
]


func _proprio(codigo: String) -> String:
	var t: String = Erros.texto(codigo)
	assert_false(t.is_empty(), "%s: texto nao vazio" % codigo)
	assert_ne(t, Erros.MSG_GENERICA, "%s: texto proprio, nao o generico" % codigo)
	assert_false(t.contains(CRU), "%s: nunca o message cru" % codigo)
	return t


func test_c2101_account_required_leva_a_conta_com_texto_proprio() -> void:
	assert_eq(Erros.destino("ACCOUNT_REQUIRED"), Erros.Destino.CONTA, "destino Conta")
	_proprio("ACCOUNT_REQUIRED")


func test_c2102_email_not_verified_leva_a_verificar_email() -> void:
	assert_eq(Erros.destino("EMAIL_NOT_VERIFIED"), Erros.Destino.VERIFICAR_EMAIL, "destino Verificar e-mail")
	_proprio("EMAIL_NOT_VERIFIED")


func test_c2103_nickname_required_leva_ao_apelido() -> void:
	assert_eq(Erros.destino("NICKNAME_REQUIRED"), Erros.Destino.APELIDO, "destino Apelido")
	_proprio("NICKNAME_REQUIRED")


func test_c2104_email_exists_tem_texto_proprio() -> void:
	_proprio("EMAIL_EXISTS")


func test_c2104_invalid_login_credentials_tem_texto_proprio() -> void:
	_proprio("INVALID_LOGIN_CREDENTIALS")


func test_c2104_weak_password_tem_texto_proprio() -> void:
	_proprio("WEAK_PASSWORD")


func test_c2104_invalid_email_tem_texto_proprio() -> void:
	_proprio("INVALID_EMAIL")


func test_c2104_too_many_attempts_tem_texto_proprio() -> void:
	_proprio("TOO_MANY_ATTEMPTS")


func test_c2104_user_disabled_tem_texto_proprio() -> void:
	_proprio("USER_DISABLED")


func test_c2104_session_expired_tem_texto_proprio() -> void:
	_proprio("SESSION_EXPIRED")


func test_c2104_session_not_saved_tem_texto_proprio() -> void:
	_proprio("SESSION_NOT_SAVED")


func test_c2104_codigos_de_email_com_acao_diferente_tem_texto_distinto() -> void:
	var codigos: Array[String] = ["EMAIL_EXISTS", "INVALID_LOGIN_CREDENTIALS", "WEAK_PASSWORD", "INVALID_EMAIL", "TOO_MANY_ATTEMPTS", "USER_DISABLED", "SESSION_EXPIRED", "SESSION_NOT_SAVED"]
	var vistos := {}
	for c in codigos:
		var t: String = Erros.texto(c)
		assert_false(vistos.has(t), "%s: texto distinto dos demais" % c)
		vistos[t] = c


func test_c2105_account_exists_manda_entrar_por_senha() -> void:
	var t := _proprio("ACCOUNT_EXISTS")
	assert_true(t.to_lower().contains("senha"), "manda entrar por senha: " + t)


func test_c2105_google_exchange_failed_manda_tentar_de_novo_com_codigo_novo() -> void:
	var t := _proprio("GOOGLE_EXCHANGE_FAILED")
	assert_true(t.to_lower().contains("de novo"), "manda tentar de novo: " + t)
	assert_true(t.to_lower().contains("código novo"), "com código novo: " + t)


func test_c2106_google_already_linked_tem_texto_proprio() -> void:
	_proprio("GOOGLE_ALREADY_LINKED")


func test_c2106_login_code_expired_tem_texto_proprio() -> void:
	_proprio("LOGIN_CODE_EXPIRED")


func test_c2106_login_code_invalid_tem_texto_proprio() -> void:
	_proprio("LOGIN_CODE_INVALID")


func test_c2106_login_in_progress_tem_texto_proprio() -> void:
	_proprio("LOGIN_IN_PROGRESS")


func test_c2106_rate_limited_tem_texto_proprio() -> void:
	_proprio("RATE_LIMITED")


func test_c2106_cancelled_tem_texto_proprio() -> void:
	_proprio("CANCELLED")


func test_f848_google_nativo_indisponivel_tem_aviso_curto_com_acento() -> void:
	assert_eq(_proprio("GOOGLE_NATIVE_UNAVAILABLE"), "O Google não abriu aqui.", "texto do mockup google_falha")
	assert_eq(Erros.destino("GOOGLE_NATIVE_UNAVAILABLE"), Erros.Destino.NENHUM, "sem destino de conta")


func test_c2107_rede_e_desligado_tem_texto_proprio_e_nenhum_destino() -> void:
	for c in ["OFFLINE", "TIMEOUT", "NOT_CONFIGURED"]:
		_proprio(c)
		assert_eq(Erros.destino(c), Erros.Destino.NENHUM, "%s: sem destino de conta" % c)


func test_c2108_codigo_desconhecido_e_vazio_dao_texto_generico_nunca_o_message_cru() -> void:
	for c in ["CODIGO_INEDITO", "", "HTTP_500"]:
		var t: String = Erros.texto(c)
		assert_eq(t, Erros.MSG_GENERICA, "'%s': texto generico" % c)
		assert_false(t.is_empty(), "'%s': nunca vazio" % c)
		assert_false(t.contains(CRU), "'%s': message cru jamais retornado" % c)
		assert_eq(Erros.destino(c), Erros.Destino.NENHUM, "'%s': sem destino" % c)


func test_c2109_blocked_by_vazio_nao_produz_destino_e_texto_nao_vaza_email_nem_senha() -> void:
	assert_eq(Erros.destino(""), Erros.Destino.NENHUM, "blocked_by vazio: nem Conta")
	assert_ne(Erros.destino(""), Erros.Destino.CONTA, "blocked_by vazio nunca e Conta")
	for c in TODOS + ["", EMAIL, SENHA, "CODIGO_INEDITO"]:
		var t: String = Erros.texto(c)
		assert_false(t.contains(EMAIL), "'%s': sem e-mail no texto" % c)
		assert_false(t.contains(SENHA), "'%s': sem senha no texto" % c)
		assert_false(t.contains("@"), "'%s': sem arroba no texto" % c)
