class_name RankingApelido
extends RefCounted

# Regras puras do apelido do ranking online (sem cena, sem I/O). O servidor e a fonte de verdade dos caracteres aceitos;
# o cliente so valida o tamanho do texto normalizado (strip + colapso de espacos, como o servidor).

enum Estado { VAZIO, CURTO, VALIDO, NO_LIMITE, IGUAL_AO_ATUAL, LONGO }
enum ResultadoApelido { SALVO, RECUSADO, INVALIDO, SEM_CONEXAO, ERRO_SERVIDOR, DESLIGADO, EM_USO }

const MIN := 3
const MAX := 24

const MSG_VAZIO := "Digite seu apelido."
const MSG_CURTO := "Minimo de 3 caracteres."
const MSG_LIMITE := "Maximo de 24 caracteres."
const MSG_IGUAL := "Esse ja e seu apelido."
const MSG_EM_USO := "Esse apelido já está em uso."

const CODIGOS_SEM_CONEXAO: Array[String] = ["OFFLINE", "TIMEOUT", "CANCELLED"]


static var _espacos: RegEx = _compilar_espacos()


static func _compilar_espacos() -> RegEx:
	var rx := RegEx.new()
	rx.compile("\\s+")
	return rx


static func normalizar(texto: String) -> String:
	return _espacos.sub(texto, " ", true).strip_edges()


static func tamanho(texto: String) -> int:
	return normalizar(texto).length()


static func estado_local(texto: String, atual: String) -> int:
	var n := tamanho(texto)
	if n == 0:
		return Estado.VAZIO
	var atual_norm := normalizar(atual)
	if not atual_norm.is_empty() and normalizar(texto) == atual_norm:
		return Estado.IGUAL_AO_ATUAL
	if n < MIN:
		return Estado.CURTO
	if n == MAX:
		return Estado.NO_LIMITE
	if n > MAX:
		return Estado.LONGO
	return Estado.VALIDO


static func texto_estado(estado: int) -> String:
	match estado:
		Estado.VAZIO:
			return MSG_VAZIO
		Estado.CURTO:
			return MSG_CURTO
		Estado.NO_LIMITE, Estado.LONGO:
			return MSG_LIMITE
		Estado.IGUAL_AO_ATUAL:
			return MSG_IGUAL
	return ""


static func contador(texto: String) -> String:
	return "%d/%d" % [tamanho(texto), MAX]


static func classificar(error_code: String) -> int:
	if error_code == "PROFANE_NICKNAME":
		return ResultadoApelido.RECUSADO
	if error_code == "INVALID_NICKNAME":
		return ResultadoApelido.INVALIDO
	if error_code == "NICKNAME_TAKEN":
		return ResultadoApelido.EM_USO
	if CODIGOS_SEM_CONEXAO.has(error_code):
		return ResultadoApelido.SEM_CONEXAO
	if error_code == "NOT_CONFIGURED":
		return ResultadoApelido.DESLIGADO
	return ResultadoApelido.ERRO_SERVIDOR
