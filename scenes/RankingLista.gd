class_name RankingLista
extends Control

# Lista rolavel da tela de ranking (handoff 4.1, 4.3, 5.7, 5.8), extraida de `RankingTela`: dona do estado de rolagem
# (area, deslocamento, arrasto), dos nos (raiz/recorte/conteudo/barra), das linhas e do rodape fixo. Montada por codigo
# (sem `.tscn`), filha da `RankingTela`. Nao conhece o estado da tela: a `RankingTela` decide area, rodape e textos e os
# passa a `montar`. Nao consome entrada (`mouse_filter` ignora): a tela encaminha arrasto e rolagem.

const LINHA_ALTURA: float = 34.0
const TAMANHO_TEXTO: int = UiHelpers.TAMANHO_TEXTO
const CONTORNO_TEXTO: int = 2

# `true` com a lista focada na tela: a barra de rolagem fica mais larga (8 px; 4 px sem foco).
var com_foco: bool = false

var _area: Rect2 = Rect2()
var _total: float = 0.0
var _deslocamento: float = 0.0
var _tem_rodape: bool = false
var _arrasto: Dictionary = {}
var _raiz_lista: Control = null
var _conteudo: Control = null
var _barra: ColorRect = null
var _raiz_rodape: Control = null
var _linhas_ui: Array[Dictionary] = []
var _rodape_ui: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


# Monta a area rolavel (`area`), o destaque do jogador e o rodape. `linhas` = [{"textos": Array[String] (marcador,
# posicao, apelido, pontos), "voce": bool}]; `rodape_textos` = 4 textos (linha destacada) ou 1 (aviso `Sem posicao`);
# so usado com `tem_rodape`, no retangulo `rect_rodape`.
func montar(
	area: Rect2, linhas: Array[Dictionary], tem_rodape: bool, rect_rodape: Rect2, rodape_textos: Array[String]
) -> void:
	limpar()
	_area = area
	_tem_rodape = tem_rodape
	_total = float(linhas.size()) * LINHA_ALTURA
	_deslocamento = 0.0
	_raiz_lista = Control.new()
	_raiz_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.position = _area.position
	_raiz_lista.size = _area.size
	var recorte := Control.new()
	recorte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	recorte.clip_contents = true
	recorte.size = _area.size
	_raiz_lista.add_child(recorte)
	_conteudo = Control.new()
	_conteudo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_conteudo.size = Vector2(_area.size.x, _total)
	recorte.add_child(_conteudo)
	for i in linhas.size():
		var linha: Dictionary = linhas[i]
		var textos: Array[String] = []
		textos.assign(linha["textos"])
		_linhas_ui.append(_criar_linha(_conteudo, float(i) * LINHA_ALTURA, textos, bool(linha["voce"])))
	_barra = ColorRect.new()
	_barra.color = UiHelpers.COR_TEXTO
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_lista.add_child(_barra)
	add_child(_raiz_lista)
	if _tem_rodape:
		_montar_rodape(rect_rodape, rodape_textos)
	atualizar_barra()


# Remove o que `montar` criou (ao sair do estado LISTA ou antes de refazer).
func limpar() -> void:
	for no: Control in [_raiz_lista, _raiz_rodape]:
		if no != null and is_instance_valid(no):
			if no.get_parent() == self:
				remove_child(no)
			no.queue_free()
	_raiz_lista = null
	_raiz_rodape = null
	_conteudo = null
	_barra = null
	_linhas_ui.clear()
	_rodape_ui = {}
	_arrasto.clear()
	_area = Rect2()
	_total = 0.0
	_deslocamento = 0.0
	_tem_rodape = false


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


# Rola `passo` linhas (34 px); true se rolou, false sem lista ou no limite.
func rolar(passo: int) -> bool:
	if _raiz_lista == null:
		return false
	var antes := _deslocamento
	definir_deslocamento(_deslocamento + float(passo) * LINHA_ALTURA)
	return not is_equal_approx(antes, _deslocamento)


func rect_area() -> Rect2:
	return _area


func rodape_visivel() -> bool:
	return _tem_rodape


func total_linhas() -> int:
	return _linhas_ui.size()


# Linhas inteiras visiveis na area rolavel (`floor(L / 34)`, no maximo as linhas existentes).
func linhas_inteiras_visiveis() -> int:
	return mini(_linhas_ui.size(), floori(_area.size.y / LINHA_ALTURA))


func deslocamento() -> float:
	return _deslocamento


# Deslocamento maximo da lista: `max(0, linhas * 34 - L)`.
func deslocamento_maximo() -> float:
	return maxf(0.0, _total - _area.size.y)


func definir_deslocamento(valor: float) -> void:
	_deslocamento = clampf(valor, 0.0, deslocamento_maximo())
	if _conteudo != null:
		_conteudo.position = Vector2(0.0, -_deslocamento)
	atualizar_barra()


# Barra de rolagem (4 px; 8 px com a lista focada); zero se nao ha o que rolar.
func rect_barra() -> Rect2:
	var maximo := deslocamento_maximo()
	if _raiz_lista == null or maximo <= 0.0:
		return Rect2()
	var largura := RankingTelaConstantes.BARRA_COM_FOCO if com_foco else RankingTelaConstantes.BARRA_SEM_FOCO
	var altura := minf(_area.size.y, maxf(LINHA_ALTURA, _area.size.y * _area.size.y / _total))
	var y := _area.position.y + (_area.size.y - altura) * _deslocamento / maximo
	return Rect2(_area.position.x + _area.size.x - largura, y, largura, altura)


func atualizar_barra() -> void:
	if _barra == null:
		return
	var r := rect_barra()
	_barra.visible = r.size.x > 0.0
	_barra.position = r.position - _area.position
	_barra.size = r.size


# Textos da linha `indice` da lista: [marcador, posicao, apelido, pontos].
func textos_linha(indice: int) -> Array[String]:
	return _textos_de(_linhas_ui[indice])


# Linhas da lista com a faixa de destaque do jogador.
func faixas_na_lista() -> int:
	var n := 0
	for linha: Dictionary in _linhas_ui:
		if linha["faixa"] != null:
			n += 1
	return n


# Textos do rodape: [marcador, posicao, apelido, pontos], ou `Sem posicao ainda`; vazio sem rodape.
func textos_rodape() -> Array[String]:
	if _rodape_ui.is_empty():
		return []
	return _textos_de(_rodape_ui)


# Retangulo global do no do rodape (zero sem rodape): prova que rolar a lista nao o move.
func rect_rodape_no() -> Rect2:
	if _raiz_rodape == null:
		return Rect2()
	return _raiz_rodape.get_global_rect()


func rodape_tem_faixa() -> bool:
	return not _rodape_ui.is_empty() and _rodape_ui["faixa"] != null


# Rodape fixo (fora da area rolavel): `+ #137 Voce 1.240` (4 textos) ou o aviso `Sem posicao ainda` (1 texto, 5.7).
func _montar_rodape(rect_rodape: Rect2, textos: Array[String]) -> void:
	_raiz_rodape = Control.new()
	_raiz_rodape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz_rodape.position = rect_rodape.position
	_raiz_rodape.size = rect_rodape.size
	add_child(_raiz_rodape)
	if textos.size() >= 4:
		_rodape_ui = _criar_linha(_raiz_rodape, 0.0, textos, true)
		return
	var aviso := _novo_texto(
		_raiz_rodape,
		textos[0],
		RankingTelaConstantes.COLUNA_POSICAO_X,
		0.0,
		rect_rodape.size.x - RankingTelaConstantes.COLUNA_POSICAO_X,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	var rotulos: Array[Label] = [aviso]
	_rodape_ui = {"faixa": null, "textos": rotulos}


# Uma linha de 312x34 nas colunas do handoff 4.1; `textos` = [marcador, posicao, apelido, pontos]. Devolve os nos.
func _criar_linha(pai: Control, y: float, textos: Array[String], destaque: bool) -> Dictionary:
	var faixa: ColorRect = null
	if destaque:
		faixa = ColorRect.new()
		faixa.color = UiHelpers.COR_FUNDO_OVERLAY
		faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
		faixa.position = Vector2(0.0, y)
		faixa.size = Vector2(RankingTelaConstantes.LARGURA_LINHA, LINHA_ALTURA)
		pai.add_child(faixa)
	var apelido := RankingTelaDados.formatar_apelido_px(
		textos[2], UiHelpers.FONTE, TAMANHO_TEXTO, RankingTelaConstantes.COLUNA_APELIDO_W
	)
	var rotulos: Array[Label] = [
		_novo_texto(
			pai,
			textos[0],
			RankingTelaConstantes.COLUNA_MARCADOR_X,
			y,
			RankingTelaConstantes.COLUNA_MARCADOR_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			textos[1],
			RankingTelaConstantes.COLUNA_POSICAO_X,
			y,
			RankingTelaConstantes.COLUNA_POSICAO_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			apelido,
			RankingTelaConstantes.COLUNA_APELIDO_X,
			y,
			RankingTelaConstantes.COLUNA_APELIDO_W,
			HORIZONTAL_ALIGNMENT_LEFT
		),
		_novo_texto(
			pai,
			textos[3],
			RankingTelaConstantes.COLUNA_PONTOS_X,
			y,
			RankingTelaConstantes.COLUNA_PONTOS_W,
			HORIZONTAL_ALIGNMENT_RIGHT
		),
	]
	return {"faixa": faixa, "textos": rotulos}


func _novo_texto(pai: Control, texto: String, x: float, y: float, largura: float, alinhamento: HorizontalAlignment) -> Label:
	var rotulo := UiHelpers.novo_label(texto, TAMANHO_TEXTO, CONTORNO_TEXTO, alinhamento)
	rotulo.position = Vector2(x, y)
	rotulo.size = Vector2(largura, LINHA_ALTURA)
	rotulo.clip_text = true
	pai.add_child(rotulo)
	return rotulo


func _textos_de(linha: Dictionary) -> Array[String]:
	var saida: Array[String] = []
	for rotulo: Label in linha["textos"]:
		saida.append(rotulo.text)
	return saida
