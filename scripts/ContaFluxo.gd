class_name ContaFluxo
extends RefCounted

# Fluxo e validação dos formulários de conta (sem cena, sem rede). A tela dá os eventos (escolher, enviar, resultado do
# serviço, relógio) e lê passo/estado/erro. Nunca guarda e-mail nem senha: só diz quais campos passaram na validação
# local. O servidor decide o resto (WEAK_PASSWORD, INVALID_LOGIN_CREDENTIALS...). O `secret` do login Google nunca entra
# aqui: o fluxo só conhece o código exibido.

enum Passo { CONTA, ENTRAR, CRIAR, RECUPERAR, GOOGLE, VERIFICAR_EMAIL, APELIDO, CONCLUIDO }
enum Estado { OCIOSO, ENVIANDO, ERRO, SUCESSO, AGUARDANDO }

const SENHA_MIN := 6
const GOOGLE_PRAZO_MS := 300000
const CODIGO_TAMANHO := 15
const CODIGO_HIFEN := 7
const CODIGOS_CONTA_EXISTE: Array[String] = ["ACCOUNT_EXISTS", "EMAIL_EXISTS"]

var passo: int = Passo.CONTA
var estado: int = Estado.OCIOSO
var error_code: String = ""
var dica_senha: bool = false
var campos: Dictionary = {}
var google_codigo: String = ""
# f848: login Google nativo (folha do Android): passo GOOGLE em "Entrando" desde o toque, sem codigo e sem o prazo de 5 min.
var via_nativo: bool = false
# f848: o nativo nao abriu (sem credencial/suporte): o passo Conta mostra o aviso e oferece "Entrar pelo navegador".
var reserva_google: bool = false

var _relogio: Callable
var _google_inicio_ms: int = 0


func _init(relogio: Callable = Callable()) -> void:
	_relogio = relogio


# Só formato: um "@" com algo dos dois lados e sem espaço. Quem aceita o e-mail é o servidor.
static func email_valido(email: String) -> bool:
	if email.is_empty() or email.contains(" "):
		return false
	var partes := email.split("@")
	return partes.size() == 2 and not partes[0].is_empty() and not partes[1].is_empty()


# Só o tamanho mínimo que o servidor aceita; a regra de força é do servidor (WEAK_PASSWORD).
static func senha_valida(senha: String) -> bool:
	return senha.length() >= SENHA_MIN


# O código do Google é exibido exatamente como o addon entrega: nunca reformatado.
static func codigo_exibicao(codigo: String) -> String:
	return codigo


func voltar_a_conta() -> void:
	passo = Passo.CONTA
	estado = Estado.OCIOSO
	error_code = ""
	dica_senha = false
	campos = {}
	google_codigo = ""
	via_nativo = false
	reserva_google = false


# Da entrada de conta para Entrar, Criar ou Recuperar; qualquer outro destino é recusado.
func escolher(destino: int) -> bool:
	if passo != Passo.CONTA:
		return false
	if destino != Passo.ENTRAR and destino != Passo.CRIAR and destino != Passo.RECUPERAR:
		return false
	passo = destino
	estado = Estado.OCIOSO
	error_code = ""
	return true


# Valida local e, passando, vai a ENVIANDO. Recusa deixa o estado em ERRO com o código do servidor equivalente.
func iniciar_envio(email: String, senha: String = "") -> bool:
	var precisa_senha := passo != Passo.RECUPERAR
	campos = {
		"email_ok": email_valido(email),
		"senha_ok": senha_valida(senha) or not precisa_senha,
	}
	error_code = ""
	if not bool(campos["email_ok"]):
		estado = Estado.ERRO
		error_code = "INVALID_EMAIL"
		return false
	if not bool(campos["senha_ok"]):
		estado = Estado.ERRO
		error_code = "WEAK_PASSWORD"
		return false
	estado = Estado.ENVIANDO
	return true


func iniciar_google(codigo: String) -> void:
	passo = Passo.GOOGLE
	estado = Estado.AGUARDANDO
	error_code = ""
	google_codigo = codigo_exibicao(codigo)
	via_nativo = false
	reserva_google = false
	_google_inicio_ms = _agora_ms()


# Login Google nativo: o mesmo passo GOOGLE aguardando, mas sem código nem prazo (a folha do sistema cuida do tempo).
func iniciar_google_nativo() -> void:
	iniciar_google("")
	via_nativo = true


# O nativo não abriu (indisponível/sem credencial): volta ao passo Conta com o aviso e a reserva por navegador oferecida.
func falha_google_com_reserva(codigo_erro: String) -> void:
	voltar_a_conta()
	estado = Estado.ERRO
	error_code = codigo_erro
	reserva_google = true


# Chamada a cada quadro/poll da tela: vence o prazo do código e vira LOGIN_CODE_EXPIRED (nunca no nativo).
func verificar_prazo() -> void:
	if passo != Passo.GOOGLE or estado != Estado.AGUARDANDO or via_nativo:
		return
	if _agora_ms() - _google_inicio_ms >= GOOGLE_PRAZO_MS:
		estado = Estado.ERRO
		error_code = "LOGIN_CODE_EXPIRED"


func segundos_restantes() -> int:
	if passo != Passo.GOOGLE or estado != Estado.AGUARDANDO or via_nativo:
		return 0
	var restante := GOOGLE_PRAZO_MS - (_agora_ms() - _google_inicio_ms)
	return maxi(0, ceili(restante / 1000.0))


# Resultado do serviço para o passo atual.
func resultado(
	ok: bool, codigo_erro: String = "", email_verificado: bool = true, tem_apelido: bool = true
) -> void:
	if not ok:
		estado = Estado.ERRO
		error_code = codigo_erro
		if codigo_erro in CODIGOS_CONTA_EXISTE and (passo == Passo.CRIAR or passo == Passo.GOOGLE):
			passo = Passo.ENTRAR
			dica_senha = true
		return
	error_code = ""
	if passo == Passo.RECUPERAR:
		estado = Estado.SUCESSO
		return
	if passo == Passo.CONTA or passo == Passo.CONCLUIDO:
		return
	if not email_verificado:
		passo = Passo.VERIFICAR_EMAIL
	elif not tem_apelido:
		passo = Passo.APELIDO
	else:
		passo = Passo.CONCLUIDO
	estado = Estado.SUCESSO if passo == Passo.CONCLUIDO else Estado.OCIOSO


func para_dict() -> Dictionary:
	return {
		"passo": passo,
		"estado": estado,
		"error_code": error_code,
		"dica_senha": dica_senha,
		"campos": campos,
		"google_codigo": google_codigo,
		"via_nativo": via_nativo,
		"reserva_google": reserva_google,
	}


func _to_string() -> String:
	return "ContaFluxo(%s)" % JSON.stringify(para_dict())


func _agora_ms() -> int:
	if _relogio.is_valid():
		return int(_relogio.call())
	return Time.get_ticks_msec()
