class_name ContaPassoLogado
extends RefCounted

# Desenho do passo Conta com conta real (sem cena, sem rede): e-mail da conta, aviso de e-mail nao verificado, Reenviar
# verificacao, Sair, Excluir conta (site) e Voltar. Medidas de `esteira-sprites/jogos/gecko-jump/telas/conta_logada.yaml` (e-mail
# verificado) e `conta_logada_nao_verificada.yaml`, em px logicos (y relativo ao topo da placa). A `ContaTela` desenha o que
# esta definicao manda e liga cada `id` de botao a uma acao dela.

const ID_REENVIAR: String = "reenviar"
const ID_SAIR: String = "sair"
const ID_EXCLUIR: String = "excluir"
const ID_VOLTAR: String = "voltar"

const TEXTO_TITULO: String = "Conta"
const TEXTO_REENVIAR: String = "Reenviar verificação"
const TEXTO_SAIR: String = "Sair"
const TEXTO_EXCLUIR: String = "Excluir conta (site)"
const TEXTO_VOLTAR: String = "Voltar"
const TEXTO_NAO_VERIFICADO: String = "E-mail não verificado"
const TEXTO_REENVIADO: String = "E-mail reenviado"

const CONTEUDO_LARGURA: float = 288.0
const TITULO_ALTURA: float = 56.0
const EMAIL_Y: float = 76.0
const EMAIL_ALTURA: float = 44.0
const ESTADO_Y: float = 124.0
const BOTAO_ALTURA: float = 52.0
# Vao de 32 px entre Sair e Excluir, e entre Excluir e Voltar (o yaml: 52 do botao + 32 = 84 de passo).
const PASSO_COM_VAO: float = 84.0
const ALTURA_VERIFICADO: float = 376.0
const ALTURA_NAO_VERIFICADO: float = 472.0
const RETICENCIAS: String = "..."


# `com_reenviar`: e-mail da conta nao verificado (`ContaAcoes.reenviar_verificacao_visivel`); `com_excluir`: o link de exclusao
# existe (URL nao vazia e segura). Chaves: `altura`, `titulo`, `titulo_h`, `aviso`/`aviso_h` (o e-mail), `estado` (so com
# Reenviar) e `botoes` (`id`, `texto`, `y`).
static func definicao(com_reenviar: bool, com_excluir: bool) -> Dictionary:
	var botoes: Array = []
	var y := 136.0
	var d: Dictionary = {"titulo": TEXTO_TITULO, "titulo_h": TITULO_ALTURA, "aviso": EMAIL_Y, "aviso_h": EMAIL_ALTURA}
	if com_reenviar:
		d["estado"] = ESTADO_Y
		botoes.append(_botao(ID_REENVIAR, TEXTO_REENVIAR, 160.0))
		y = 220.0
	botoes.append(_botao(ID_SAIR, TEXTO_SAIR, y))
	y += PASSO_COM_VAO
	if com_excluir:
		botoes.append(_botao(ID_EXCLUIR, TEXTO_EXCLUIR, y))
		y += PASSO_COM_VAO
	botoes.append(_botao(ID_VOLTAR, TEXTO_VOLTAR, y))
	d["botoes"] = botoes
	var altura := ALTURA_NAO_VERIFICADO if com_reenviar else ALTURA_VERIFICADO
	d["altura"] = altura if com_excluir else altura - PASSO_COM_VAO
	return d


static func _botao(id: String, texto: String, y: float) -> Dictionary:
	return {"id": id, "texto": texto, "y": y}


# E-mail em ate 2 linhas na coluna util: inteiro se couber; senao quebrado depois do "@"; linha que ainda nao couber e cortada
# pelo meio com "...". `medir`: `func(texto: String) -> float` (largura em px na fonte da tela).
static func texto_email(email: String, medir: Callable) -> String:
	if email.is_empty() or float(medir.call(email)) <= CONTEUDO_LARGURA:
		return email
	var linhas: Array[String] = []
	var arroba := email.find("@")
	if arroba == -1 or arroba == email.length() - 1:
		linhas.append(email)
	else:
		linhas.append(email.substr(0, arroba + 1))
		linhas.append(email.substr(arroba + 1))
	for i in linhas.size():
		linhas[i] = cortar_no_meio(linhas[i], medir)
	return "\n".join(PackedStringArray(linhas))


# Maior inicio + "..." + fim que cabe na coluna util; o texto que ja cabe volta intacto.
static func cortar_no_meio(texto: String, medir: Callable) -> String:
	if float(medir.call(texto)) <= CONTEUDO_LARGURA:
		return texto
	var n := texto.length()
	var k := floori(float(n) / 2.0)
	while k > 1:
		var candidato := texto.substr(0, k) + RETICENCIAS + texto.substr(n - k)
		if float(medir.call(candidato)) <= CONTEUDO_LARGURA:
			return candidato
		k -= 1
	return texto.substr(0, 1) + RETICENCIAS + texto.substr(n - 1)
