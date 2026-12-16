class_name RankingLista
extends Control

# Lista rolavel da tela de ranking, extraida de `RankingTela`: dona do estado de rolagem (area, deslocamento, arrasto), dos
# nos (raiz/recorte/conteudo/barra) e das linhas. Layout de `esteira-sprites/jogos/gecko-jump/telas/ranking.yaml` (f752 T5):
# cada linha e o painel `linha` do kit de 344x44, com passo 48; a linha do jogador usa o estado `foco` do kit. Montada por
# codigo (sem `.tscn`), filha da `RankingTela`. Nao conhece o estado da tela: a `RankingTela` decide a area e as linhas e as
# passa a `montar`. Nao consome entrada (`mouse_filter` ignora): a tela encaminha arrasto e rolagem.

const LINHA_ALTURA: float = 44.0
const LINHA_PASSO: float = 48.0
const ESTILO_POSICAO: String = "placa_esq"
const ESTILO_NOME: String = "placa_esq"
const ESTILO_PONTOS: String = "placa"

# `true` com a lista focada na tela: a barra de rolagem fica mais larga (8 px; 4 px sem foco).
var com_foco: bool = false

var _area: Rect2 = Rect2()
var _total: float = 0.0
var _margem: float = 0.0
var _deslocamento: float = 0.0
var _arrasto: Dictionary = {}
var _raiz_lista: Control = null
var _conteudo: Control = null
var _barra: ColorRect = null
var _linhas_ui: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


# Monta a area rolavel (`area`) e as linhas. `linhas` = [{"textos": Array[String] (posicao, apelido, pontos), "voce": bool,
# "completo": String (apelido limpo e inteiro; o corte pelo meio parte dele)}];
# a linha com `voce` usa o estado `foco` do `linha`. O recorte e alargado na horizontal pela folga do `linha` no kit (o anel
# do `foco` e pintado nela), sem desenhar linha fora da area na vertical.
func montar(area: Rect2, linhas: Array[Dictionary]) -> void:
	limpar()
	_area = area
	_total = float(linhas.size()) * LINHA_PASSO
	_deslocamento = 0.0
	_margem = float(UiHelpers.kit().folga("linha"))
	_raiz_lista = Control.new()
	_raiz_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.position = _area.position
	_raiz_lista.size = _area.size
	var recorte := Control.new()
	recorte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recorte.clip_contents = true
	recorte.position = Vector2(-_margem, 0.0)
	recorte.size = Vector2(_area.size.x + 2.0 * _margem, _area.size.y)
	_raiz_lista.add_child(recorte)
	_conteudo = Control.new()
	_conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_conteudo.position = Vector2(_margem, 0.0)
	_conteudo.size = Vector2(_area.size.x, _total)
	recorte.add_child(_conteudo)
	for i in linhas.size():
		var linha: Dictionary = linhas[i]
		var textos: Array[String] = []
		textos.assign(linha["textos"])
		_linhas_ui.append(_criar_linha(_conteudo, float(i) * LINHA_PASSO, textos, bool(linha["voce"]), String(linha.get("completo", textos[1]))))
	_barra = ColorRect.new()
	_barra.color = UiHelpers.COR_TEXTO
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.add_child(_barra)
	add_child(_raiz_lista)
	atualizar_barra()


# Remove o que `montar` criou (ao sair do estado LISTA ou antes de refazer).
func limpar() -> void:
	if _raiz_lista != null and is_instance_valid(_raiz_lista):
		if _raiz_lista.get_parent() == self:
			remove_child(_raiz_lista)
		_raiz_lista.queue_free()
	_raiz_lista = null
	_conteudo = null
	_barra = null
	_linhas_ui.clear()
	_arrasto.clear()
	_area = Rect2()
	_total = 0.0
	_deslocamento = 0.0


# Arrasto vertical so comeca dentro da area rolavel com a lista montada.
func iniciar_arrasto(dedo: int, pos: Vector2) -> void:
	if _raiz_lista != null and _area.has_point(pos):
		_arrasto = {"dedo": dedo, "y": pos.y, "desloc": _deslocamento, "ativo": false}


# Abaixo do limiar nao rola; acima o conteudo segue o dedo, sem inercia.
func tratar_arrasto(dedo: int, pos: Vector2) -> void:
	if _arrasto.is_empty() or int(_arrasto["dedo"]) != dedo:
		return
	var dy := pos.y - float(_arrasto["y"])
	if not bool(_arrasto["ativo"]):
		if absf(dy) < RankingTelaConstantes.LIMIAR_ARRASTO_VERTICAL:
			return
		_arrasto["ativo"] = true
	definir_deslocamento(float(_arrasto["desloc"]) - dy)


# Encerra o arrasto do dedo (soltou); outro dedo nao o encerra.
func soltar_arrasto(dedo: int) -> void:
	if not _arrasto.is_empty() and int(_arrasto["dedo"]) == dedo:
		_arrasto.clear()


# Descarta qualquer arrasto (abrir/fechar a tela).
func cancelar_arrasto() -> void:
	_arrasto.clear()


# Rola `passo` linhas (48 px); true se rolou, false sem lista ou no limite.
func rolar(passo: int) -> bool:
	if _raiz_lista == null:
		return false
	var antes := _deslocamento
	definir_deslocamento(_deslocamento + float(passo) * LINHA_PASSO)
	return not is_equal_approx(antes, _deslocamento)


func rect_area() -> Rect2:
	return _area


func total_linhas() -> int:
	return _linhas_ui.size()


# Linhas inteiras visiveis na area rolavel (a linha de 44 px + o vao de 4 px do passo; no maximo as linhas existentes).
func linhas_inteiras_visiveis() -> int:
	return mini(_linhas_ui.size(), floori((_area.size.y + LINHA_PASSO - LINHA_ALTURA) / LINHA_PASSO))


func deslocamento() -> float:
	return _deslocamento


# Deslocamento maximo da lista: `max(0, linhas * 48 - L)`.
func deslocamento_maximo() -> float:
	return maxf(0.0, _total - _area.size.y)


func definir_deslocamento(valor: float) -> void:
	_deslocamento = clampf(valor, 0.0, deslocamento_maximo())
	if _conteudo != null:
		_conteudo.position = Vector2(_margem, -_deslocamento)
	atualizar_barra()


# Barra de rolagem (4 px; 8 px com a lista focada); zero se nao ha o que rolar.
func rect_barra() -> Rect2:
	var maximo := deslocamento_maximo()
	if _raiz_lista == null or maximo <= 0.0:
		return Rect2()
	var largura := RankingTelaConstantes.BARRA_COM_FOCO if com_foco else RankingTelaConstantes.BARRA_SEM_FOCO
	var altura := minf(_area.size.y, maxf(LINHA_PASSO, _area.size.y * _area.size.y / _total))
	var y := _area.position.y + (_area.size.y - altura) * _deslocamento / maximo
	return Rect2(_area.position.x + _area.size.x - largura, y, largura, altura)


func atualizar_barra() -> void:
	if _barra == null:
		return
	var r := rect_barra()
	_barra.visible = r.size.x > 0.0
	_barra.position = r.position - _area.position
	_barra.size = r.size


# Textos da linha `indice` da lista: [posicao, apelido, pontos].
func textos_linha(indice: int) -> Array[String]:
	var saida: Array[String] = []
	for rotulo: Label in _linhas_ui[indice]["textos"]:
		saida.append(rotulo.text)
	return saida


# Estado do `linha` do kit da linha `indice` (`foco` = a linha do jogador, `normal` = as demais).
func estado_linha(indice: int) -> String:
	return String(_linhas_ui[indice]["estado"])


# Quantas linhas estao em estado `foco` (no maximo uma: a do jogador).
func linhas_em_foco() -> int:
	var n := 0
	for linha: Dictionary in _linhas_ui:
		if linha["estado"] == "foco":
			n += 1
	return n


# Painel da linha `indice` (tem o estilo do kit) e os rotulos [posicao, apelido, pontos], para conferir geometria.
func painel_da_linha(indice: int) -> Panel:
	return _linhas_ui[indice]["painel"] as Panel


func rotulos_da_linha(indice: int) -> Array[Label]:
	var saida: Array[Label] = []
	saida.assign(_linhas_ui[indice]["textos"])
	return saida


# Uma linha de 344x44 (painel `linha` do kit) com os 3 textos nas colunas do yaml; `textos` = [posicao, apelido, pontos].
func _criar_linha(pai: Control, y: float, textos: Array[String], destaque: bool, completo: String) -> Dictionary:
	var estado := "foco" if destaque else "normal"
	var painel := Panel.new()
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.focus_mode = Control.FOCUS_NONE
	painel.add_theme_stylebox_override("panel", UiHelpers.estilo_linha(estado))
	painel.position = Vector2(0.0, y)
	painel.size = Vector2(RankingTelaConstantes.AREA_LARGURA, LINHA_ALTURA)
	pai.add_child(painel)
	# A linha do jogador mostra `Você`; as demais cortam o apelido completo (o corte pelo meio parte do nome inteiro,
	# nunca do texto ja cortado).
	var apelido := RankingTelaDados.formatar_apelido_px(
		textos[1] if destaque else completo, UiHelpers.FONTE, UiHelpers.TAMANHO_TEXTO, RankingTelaConstantes.LINHA_NOME_W
	)
	var rotulos: Array[Label] = [
		_novo_texto(
			painel, textos[0], ESTILO_POSICAO, RankingTelaConstantes.LINHA_POSICAO_X, RankingTelaConstantes.LINHA_POSICAO_W, HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			painel, apelido, ESTILO_NOME, RankingTelaConstantes.LINHA_NOME_X, RankingTelaConstantes.LINHA_NOME_W, HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			painel, textos[2], ESTILO_PONTOS, RankingTelaConstantes.LINHA_PONTOS_X, RankingTelaConstantes.LINHA_PONTOS_W, HORIZONTAL_ALIGNMENT_RIGHT
		),
	]
	return {"painel": painel, "estado": estado, "textos": rotulos}


func _novo_texto(pai: Control, texto: String, estilo: String, x: float, largura: float, alinhamento: HorizontalAlignment) -> Label:
	var rotulo := UiHelpers.novo_label_placa(texto, estilo, alinhamento)
	rotulo.position = Vector2(x, 0.0)
	rotulo.size = Vector2(largura, LINHA_ALTURA)
	rotulo.clip_text = true
	pai.add_child(rotulo)
	return rotulo
