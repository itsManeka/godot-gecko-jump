class_name ContaErros
extends RefCounted

# Texto e destino de tela para cada error_code de conta/ranking (sem cena, sem I/O). O texto é do jogo: o `message` do
# addon é texto de apoio, não contrato, e nunca é exibido. Nenhum texto recebe e-mail, senha ou dado do jogador.

enum Destino { NENHUM, CONTA, VERIFICAR_EMAIL, APELIDO }

const MSG_GENERICA := "Algo deu errado. Tente de novo."

const TEXTOS := {
	"ACCOUNT_REQUIRED": "Entre ou crie uma conta para jogar no ranking.",
	"EMAIL_NOT_VERIFIED": "Confirme seu e-mail para entrar no ranking.",
	"NICKNAME_REQUIRED": "Escolha um apelido para o ranking.",
	"EMAIL_EXISTS": "Esse e-mail já tem conta. Entre com ele.",
	"INVALID_LOGIN_CREDENTIALS": "E-mail ou senha incorretos.",
	"WEAK_PASSWORD": "Senha fraca. Use 6 caracteres ou mais.",
	"INVALID_EMAIL": "E-mail inválido. Confira e tente de novo.",
	"TOO_MANY_ATTEMPTS": "Muitas tentativas. Espere um pouco.",
	"USER_DISABLED": "Essa conta foi desativada.",
	"SESSION_EXPIRED": "Sua sessão expirou. Entre de novo.",
	"SESSION_NOT_SAVED": "Não deu para guardar seu login neste aparelho.",
	"ACCOUNT_EXISTS": "Essa conta já existe por senha. Entre com e-mail e senha.",
	"GOOGLE_ALREADY_LINKED": "Esse Google já está ligado a outra conta.",
	"GOOGLE_EXCHANGE_FAILED": "O login com Google falhou. Tente de novo com um código novo.",
	"LOGIN_CODE_EXPIRED": "O código do Google expirou.",
	"LOGIN_CODE_INVALID": "Código do Google inválido.",
	"LOGIN_IN_PROGRESS": "Já existe um login em andamento.",
	"RATE_LIMITED": "Calma! Espere um pouco e tente de novo.",
	"CANCELLED": "Login cancelado.",
	"GOOGLE_NATIVE_UNAVAILABLE": "O Google não abriu aqui.",
	"OFFLINE": "Sem conexão. Confira a internet.",
	"TIMEOUT": "A conexão demorou demais. Tente de novo.",
	"NOT_CONFIGURED": "O ranking online está desligado.",
}

const DESTINOS := {
	"ACCOUNT_REQUIRED": Destino.CONTA,
	"EMAIL_NOT_VERIFIED": Destino.VERIFICAR_EMAIL,
	"NICKNAME_REQUIRED": Destino.APELIDO,
}


static func texto(error_code: String) -> String:
	return String(TEXTOS.get(error_code, MSG_GENERICA))


# Tela para onde o erro (ou o `blocked_by` do envio) leva; código vazio ou sem tela = NENHUM.
static func destino(error_code: String) -> int:
	return int(DESTINOS.get(error_code, Destino.NENHUM))
