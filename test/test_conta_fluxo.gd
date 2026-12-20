extends GutTest

const SENHA_FIXTURE := "S3nh4-Un1ca!"
const EMAIL_FIXTURE := "gecko@exemplo.com"

var _t: Array = [0]


func _novo() -> ContaFluxo:
	_t[0] = 0
	return ContaFluxo.new(func() -> int: return int(_t[0]))


func test_c2131_email_vazio_sem_arroba_e_com_espaco_recusados() -> void:
	assert_false(ContaFluxo.email_valido(""), "vazio recusado")
	assert_false(ContaFluxo.email_valido("semarroba"), "sem @ recusado")
	assert_false(ContaFluxo.email_valido("a b@c.co"), "espaco no meio recusado")
	assert_false(ContaFluxo.email_valido(" a@c.co"), "espaco no inicio recusado")
	assert_false(ContaFluxo.email_valido("a@"), "sem dominio recusado")
	assert_false(ContaFluxo.email_valido("@c.co"), "sem usuario recusado")
	assert_false(ContaFluxo.email_valido("a@@c.co"), "dois @ recusado")
	assert_true(ContaFluxo.email_valido("a@b.co"), "e-mail valido aceito")


func test_c2132_senha_vazia_recusada_e_minimo_aceito() -> void:
	assert_false(ContaFluxo.senha_valida(""), "senha vazia recusada")
	assert_false(ContaFluxo.senha_valida("12345"), "5 caracteres recusada")
	assert_true(ContaFluxo.senha_valida("123456"), "6 caracteres aceita")
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	assert_false(f.iniciar_envio(EMAIL_FIXTURE, ""), "envio sem senha recusado")
	assert_eq(f.estado, ContaFluxo.Estado.ERRO, "estado ERRO sem senha")
	assert_eq(f.error_code, "WEAK_PASSWORD", "codigo de senha fraca")
	assert_true(f.iniciar_envio(EMAIL_FIXTURE, "123456"), "senha minima segue para o servidor")
	assert_eq(f.estado, ContaFluxo.Estado.ENVIANDO, "estado ENVIANDO")


func test_envio_com_email_invalido_recusa_local() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	assert_false(f.iniciar_envio("semarroba", SENHA_FIXTURE), "e-mail invalido recusado")
	assert_eq(f.error_code, "INVALID_EMAIL", "codigo de e-mail invalido")
	assert_eq(f.estado, ContaFluxo.Estado.ERRO, "estado ERRO")


func test_recuperar_exige_so_email() -> void:
	var f := _novo()
	assert_true(f.escolher(ContaFluxo.Passo.RECUPERAR), "abre Recuperar")
	assert_true(f.iniciar_envio(EMAIL_FIXTURE), "so o e-mail basta")
	f.resultado(true)
	assert_eq(f.estado, ContaFluxo.Estado.SUCESSO, "sucesso em Recuperar")
	assert_eq(f.passo, ContaFluxo.Passo.RECUPERAR, "fica em Recuperar")


func test_escolher_so_aceita_entrar_criar_recuperar() -> void:
	var f := _novo()
	assert_false(f.escolher(ContaFluxo.Passo.APELIDO), "apelido nao e escolha da entrada")
	assert_eq(f.passo, ContaFluxo.Passo.CONTA, "continua na entrada")
	assert_true(f.escolher(ContaFluxo.Passo.CRIAR), "criar aceito")
	assert_false(f.escolher(ContaFluxo.Passo.ENTRAR), "ja saiu da entrada")
	f.voltar_a_conta()
	assert_eq(f.passo, ContaFluxo.Passo.CONTA, "voltar leva a entrada")


func test_c2133_account_exists_leva_a_entrar_com_dica_de_senha() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.CRIAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	f.resultado(false, "ACCOUNT_EXISTS")
	assert_eq(f.passo, ContaFluxo.Passo.ENTRAR, "ACCOUNT_EXISTS leva ao passo Entrar")
	assert_true(f.dica_senha, "dica de senha ligada")
	assert_eq(f.error_code, "ACCOUNT_EXISTS", "texto do erro serve de dica")


func test_erro_comum_fica_no_passo() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	f.resultado(false, "INVALID_LOGIN_CREDENTIALS")
	assert_eq(f.passo, ContaFluxo.Passo.ENTRAR, "erro comum nao troca de passo")
	assert_eq(f.estado, ContaFluxo.Estado.ERRO, "estado ERRO")
	assert_false(f.dica_senha, "sem dica de senha")


func test_c2177_criar_sem_email_verificado_leva_a_verificar_email() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.CRIAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	f.resultado(true, "", false, false)
	assert_eq(f.passo, ContaFluxo.Passo.VERIFICAR_EMAIL, "criar sem e-mail verificado leva a Verificar e-mail")
	f.resultado(true, "", true, false)
	assert_eq(f.passo, ContaFluxo.Passo.APELIDO, "verificado e sem apelido leva a Apelido")
	f.resultado(true)
	assert_eq(f.passo, ContaFluxo.Passo.CONCLUIDO, "apelido feito conclui")
	assert_eq(f.estado, ContaFluxo.Estado.SUCESSO, "estado SUCESSO ao concluir")


func test_c2178_entrar_sem_apelido_leva_a_apelido() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	f.resultado(true, "", true, false)
	assert_eq(f.passo, ContaFluxo.Passo.APELIDO, "entrar sem apelido leva ao passo Apelido")


func test_entrar_completo_conclui() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	f.resultado(true, "", true, true)
	assert_eq(f.passo, ContaFluxo.Passo.CONCLUIDO, "conta completa conclui")


func test_c2134_codigo_google_exibido_identico_ao_recebido() -> void:
	var valido := "ABCDEFG-HJKMNPQ"
	assert_eq(ContaFluxo.codigo_exibicao(valido), valido, "codigo valido exibido identico")
	var caixa_baixa := "abcdefg-hjkmnpq"
	assert_eq(ContaFluxo.codigo_exibicao(caixa_baixa), caixa_baixa, "sem mudar a caixa")
	var curto := "ABCDEF-HJKMNPQ"
	var longo := "ABCDEFGH-HJKMNPQ"
	var hifen_fora := "ABCDEF-GHJKMNPQ"
	for outro: String in [curto, longo, hifen_fora]:
		assert_eq(ContaFluxo.codigo_exibicao(outro), outro, "fora do formato exibido como veio: %s" % outro)
	var f := _novo()
	f.iniciar_google(valido)
	assert_eq(f.google_codigo, valido, "fluxo guarda o codigo como veio")


func test_c2135_prazo_do_google_vence_aos_5_minutos() -> void:
	var f := _novo()
	f.iniciar_google("ABCDEFG-HJKMNPQ")
	assert_eq(f.estado, ContaFluxo.Estado.AGUARDANDO, "aguardando ao iniciar")
	assert_eq(f.segundos_restantes(), 300, "5 min restantes no inicio")
	_t[0] = 299000
	f.verificar_prazo()
	assert_eq(f.estado, ContaFluxo.Estado.AGUARDANDO, "1 s antes continua aguardando")
	assert_eq(f.segundos_restantes(), 1, "1 s restante")
	_t[0] = 300000
	f.verificar_prazo()
	assert_eq(f.estado, ContaFluxo.Estado.ERRO, "aos 5 min vence")
	assert_eq(f.error_code, "LOGIN_CODE_EXPIRED", "codigo de prazo vencido")
	assert_eq(f.segundos_restantes(), 0, "nada restante")


func test_prazo_fora_do_google_nao_faz_nada() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	_t[0] = 400000
	f.verificar_prazo()
	assert_eq(f.estado, ContaFluxo.Estado.OCIOSO, "prazo so vale no passo Google")


func test_f848_google_nativo_aguarda_sem_codigo_e_sem_prazo() -> void:
	var f := _novo()
	f.iniciar_google_nativo()
	assert_eq(f.passo, ContaFluxo.Passo.GOOGLE, "nativo usa o passo Google")
	assert_eq(f.estado, ContaFluxo.Estado.AGUARDANDO, "aguardando o resultado da folha")
	assert_true(f.via_nativo, "marcado como nativo")
	assert_eq(f.google_codigo, "", "sem codigo no nativo")
	_t[0] = ContaFluxo.GOOGLE_PRAZO_MS * 3
	f.verificar_prazo()
	assert_eq(f.estado, ContaFluxo.Estado.AGUARDANDO, "o prazo de 5 min do codigo nao vale no nativo")
	assert_eq(f.segundos_restantes(), 0, "sem contagem de prazo")
	f.iniciar_google("ABCDEFG-HJKMNPQ")
	assert_false(f.via_nativo, "a reserva por codigo nao e nativa")


func test_f848_falha_nativa_com_reserva_volta_a_conta_com_o_codigo_e_voltar_a_conta_limpa() -> void:
	var f := _novo()
	f.iniciar_google_nativo()
	f.falha_google_com_reserva("GOOGLE_NATIVE_UNAVAILABLE")
	assert_eq(f.passo, ContaFluxo.Passo.CONTA, "volta ao passo Conta")
	assert_eq(f.estado, ContaFluxo.Estado.ERRO, "com o aviso")
	assert_eq(f.error_code, "GOOGLE_NATIVE_UNAVAILABLE", "codigo da falha")
	assert_true(f.reserva_google, "reserva oferecida")
	assert_false(f.via_nativo, "o nativo acabou")
	f.voltar_a_conta()
	assert_false(f.reserva_google, "voltar_a_conta limpa a reserva")
	assert_eq(f.error_code, "", "e o erro")


func test_google_com_sucesso_e_sem_apelido_leva_a_apelido() -> void:
	var f := _novo()
	f.iniciar_google("ABCDEFG-HJKMNPQ")
	f.resultado(true, "", true, false)
	assert_eq(f.passo, ContaFluxo.Passo.APELIDO, "Google sem apelido leva a Apelido")


func test_c2136_senha_nunca_aparece_no_estado_do_fluxo() -> void:
	var f := _novo()
	f.escolher(ContaFluxo.Passo.ENTRAR)
	f.iniciar_envio(EMAIL_FIXTURE, SENHA_FIXTURE)
	assert_false(str(f).contains(SENHA_FIXTURE), "str() sem a senha")
	assert_false(JSON.stringify(f.para_dict()).contains(SENHA_FIXTURE), "dict serializado sem a senha")
	assert_false(str(f).contains(EMAIL_FIXTURE), "str() sem o e-mail")
	f.resultado(false, "INVALID_LOGIN_CREDENTIALS")
	assert_false(str(f).contains(SENHA_FIXTURE), "str() sem a senha apos erro")
