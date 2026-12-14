class_name UiKit
extends RefCounted
## Kit de interface como dado (f750 T2): le `assets/ui/kit/ui.json` (export da esteira, sem edicao) e expoe
## `StyleBoxTexture` por peca/estado, estilos de texto, icones e o bloco `movimento`. Nenhum numero do JSON e copiado
## para constante: margens, folga, escala e nativo da fonte vem sempre do arquivo.
## Falha alto: `carregar` devolve um kit com `ok == false` e `erro` explicito (arquivo ausente, JSON invalido ou chave
## obrigatoria faltando), sem imprimir nada (o teste de falha nao gera `ERROR:`); `padrao()` imprime `push_error` com
## esse `erro`. Nunca um kit com default silencioso. Kit com `ok == false` devolve null nos acessores.

const CAMINHO_PADRAO: String = "res://assets/ui/kit/ui.json"
const PASTA_FONTES: String = "res://fonts/"
## Estados validos de toda peca; qualquer outro nome cai em `normal`.
const ESTADOS: Array[String] = ["normal", "apertado", "desligado", "foco"]
const MARGENS: Array[String] = ["esquerda", "direita", "cima", "baixo"]
const CHAVES_TOPO: Array[String] = ["pecas", "estilos", "fontes", "movimento", "icones"]
const CHAVES_PECA: Array[String] = ["largura", "altura", "folga", "rotulo_desce", "rotulo_sobe", "margens", "estados", "estilo"]
const CHAVES_ESTILO: Array[String] = ["fonte", "escala", "cor"]
const CHAVES_FONTE: Array[String] = ["arquivo", "nativo"]
const CHAVES_ICONE: Array[String] = ["largura", "altura", "quadros"]
## `outline_size` do Godot por px de `contorno` por lado do JSON (o stroker do FreeType usa 1/4 do valor).
const OUTLINE_POR_PX: int = 4

static var _padrao: UiKit = null

var ok: bool = false
var erro: String = ""
var _dados: Dictionary = {}
var _pasta: String = ""


## Kit do jogo (`CAMINHO_PADRAO`), carregado 1 vez. Falha fica em `ok`/`erro`; quem usa confere.
static func padrao() -> UiKit:
	if _padrao == null:
		_padrao = carregar(CAMINHO_PADRAO)
		if not _padrao.ok:
			push_error("UiKit: kit embarcado invalido: %s" % _padrao.erro)
	return _padrao


## Le e valida o JSON em `caminho_json`; as texturas (PNG) ficam na mesma pasta (ou em `pasta_texturas`) e sao
## carregadas sob demanda.
static func carregar(caminho_json: String, pasta_texturas: String = "") -> UiKit:
	var kit := UiKit.new()
	if not FileAccess.file_exists(caminho_json):
		kit.erro = "ui.json nao encontrado: %s" % caminho_json
		return kit
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(caminho_json)) != OK:
		kit.erro = "ui.json invalido em %s (linha %d)" % [caminho_json, json.get_error_line()]
		return kit
	if not (json.data is Dictionary):
		kit.erro = "ui.json de %s nao e um objeto" % caminho_json
		return kit
	var dados := json.data as Dictionary
	var problema := _validar(dados)
	if problema != "":
		kit.erro = problema
		return kit
	kit._dados = dados
	kit._pasta = (pasta_texturas if pasta_texturas != "" else caminho_json.get_base_dir() + "/")
	kit.ok = true
	return kit


## Mensagem do primeiro problema do dicionario, ou "" se esta completo.
static func _validar(dados: Dictionary) -> String:
	var faltou := _faltando(dados, CHAVES_TOPO, "ui.json")
	if faltou != "":
		return faltou
	var fontes := dados["fontes"] as Dictionary if dados["fontes"] is Dictionary else {}
	var estilos := dados["estilos"] as Dictionary if dados["estilos"] is Dictionary else {}
	var pecas := dados["pecas"] as Dictionary if dados["pecas"] is Dictionary else {}
	var icones := dados["icones"] as Dictionary if dados["icones"] is Dictionary else {}
	if pecas.is_empty() or estilos.is_empty() or fontes.is_empty():
		return "ui.json com 'pecas', 'estilos' ou 'fontes' vazio"
	for nome: String in fontes:
		faltou = _faltando(fontes[nome], CHAVES_FONTE, "fontes.%s" % nome)
		if faltou != "":
			return faltou
	for nome: String in estilos:
		faltou = _faltando(estilos[nome], CHAVES_ESTILO, "estilos.%s" % nome)
		if faltou != "":
			return faltou
		if not fontes.has((estilos[nome] as Dictionary)["fonte"]):
			return "estilos.%s cita fonte inexistente '%s'" % [nome, (estilos[nome] as Dictionary)["fonte"]]
	for nome: String in pecas:
		faltou = _faltando(pecas[nome], CHAVES_PECA, "pecas.%s" % nome)
		if faltou != "":
			return faltou
		var peca := pecas[nome] as Dictionary
		faltou = _faltando(peca["margens"], MARGENS, "pecas.%s.margens" % nome)
		if faltou != "":
			return faltou
		if not estilos.has(peca["estilo"]):
			return "pecas.%s cita estilo inexistente '%s'" % [nome, peca["estilo"]]
	for nome: String in icones:
		faltou = _faltando(icones[nome], CHAVES_ICONE, "icones.%s" % nome)
		if faltou != "":
			return faltou
	return _validar_movimento(dados["movimento"])


## Chaves do bloco `movimento` que o `UiMovimento` le (bloco -> chaves).
const CHAVES_MOVIMENTO: Dictionary = {
	"aperta": ["segura_ms"],
	"solta": ["ms", "passa"],
	"entra_tela": ["ms", "px"],
	"sai_tela": ["ms"],
	"pop": ["ms", "px"],
	"recorde": ["pisca_ms", "vezes"],
}


## Mensagem do primeiro problema do bloco `movimento`, ou "". `pop.px` e a lista de passos do pop: Array nao vazio
## de numeros (o `UiMovimento.pop` divide `pop.ms` pelo numero de passos).
static func _validar_movimento(mov: Variant) -> String:
	if not (mov is Dictionary):
		return "movimento ausente ou nao e um objeto"
	for bloco: String in CHAVES_MOVIMENTO:
		var chaves: Array[String] = []
		chaves.assign(CHAVES_MOVIMENTO[bloco])
		var faltou := _faltando((mov as Dictionary).get(bloco), chaves, "movimento.%s" % bloco)
		if faltou != "":
			return faltou
	var pop_px: Variant = ((mov as Dictionary)["pop"] as Dictionary)["px"]
	if not (pop_px is Array):
		return "movimento.pop.px nao e uma lista"
	if (pop_px as Array).is_empty():
		return "movimento.pop.px vazio (precisa de ao menos 1 passo)"
	for passo: Variant in (pop_px as Array):
		if not (passo is float or passo is int):
			return "movimento.pop.px com passo que nao e numero"
	return ""


static func _faltando(valor: Variant, chaves: Array[String], onde: String) -> String:
	if not (valor is Dictionary):
		return "%s ausente ou nao e um objeto" % onde
	for chave in chaves:
		if not (valor as Dictionary).has(chave):
			return "%s sem a chave obrigatoria '%s'" % [onde, chave]
	return ""


## Estado fora de `ESTADOS` vira `normal`.
static func estado_valido(estado: String) -> String:
	return estado if ESTADOS.has(estado) else "normal"


func tem_peca(peca: String) -> bool:
	return ok and (_dados["pecas"] as Dictionary).has(peca)


## Nomes das pecas do kit, na ordem do JSON.
func pecas() -> Array[String]:
	var nomes: Array[String] = []
	if ok:
		for nome: String in (_dados["pecas"] as Dictionary):
			nomes.append(nome)
	return nomes


func _peca(peca: String) -> Dictionary:
	return (_dados["pecas"] as Dictionary)[peca] as Dictionary


## Margens (esquerda, direita, cima, baixo) da peca, como no JSON (sem a folga do foco).
func margens(peca: String) -> Dictionary:
	if not tem_peca(peca):
		return {}
	return (_peca(peca)["margens"] as Dictionary).duplicate()


## Tamanho canonico da peca (largura x altura do JSON), sem a folga do foco.
func tamanho(peca: String) -> Vector2i:
	if not tem_peca(peca):
		return Vector2i.ZERO
	return Vector2i(int(_peca(peca)["largura"]), int(_peca(peca)["altura"]))


## Folga (px) que o PNG de cada estado tem alem da peca, em cada lado (o `foco` pinta o anel nela).
func folga(peca: String) -> int:
	return int(_peca(peca)["folga"]) if tem_peca(peca) else 0


## Quantos px o rotulo desce com a peca apertada.
func rotulo_desce(peca: String) -> int:
	return int(_peca(peca)["rotulo_desce"]) if tem_peca(peca) else 0


## Quantos px o rotulo sobe na peca em repouso.
func rotulo_sobe(peca: String) -> int:
	return int(_peca(peca)["rotulo_sobe"]) if tem_peca(peca) else 0


## Nome do estilo de texto da peca (`rotulo`, `rotulo_cta`, `texto`, `placa`).
func estilo_da_peca(peca: String) -> String:
	return String(_peca(peca)["estilo"]) if tem_peca(peca) else ""


func textura_peca(peca: String, estado: String = "normal") -> Texture2D:
	if not tem_peca(peca):
		return null
	return load("%s%s-%s.png" % [_pasta, peca, estado_valido(estado)]) as Texture2D


## 9-slice da peca no estado (estado ruim = `normal`). Margens = as do JSON. Medido nos PNG: todo estado de peca com
## `folga` tem o PNG da peca com `folga` px a mais em cada lado (botao = 46x50 = 40x44 + 2 x 3; o foco pinta o anel
## nessa borda, os outros estados a deixam transparente). Por isso o estilo desenha `folga` px alem do controle
## (`expand_margin`, o corpo cai sobre o retangulo do controle). As margens do JSON ja estao em coordenadas do PNG
## (botao 17 = placa 14 + folga 3; campo 17+17 > altura 32 do corpo, cabe nos 38 do PNG), entao vao ao 9-slice sem
## somar a folga. Peca sem folga: sem expand. Peca desconhecida = null.
func estilo_peca(peca: String, estado: String = "normal") -> StyleBoxTexture:
	if not tem_peca(peca):
		return null
	var e := estado_valido(estado)
	var textura := textura_peca(peca, e)
	if textura == null:
		return null
	var m := _peca(peca)["margens"] as Dictionary
	var extra := folga(peca)
	var s := StyleBoxTexture.new()
	s.texture = textura
	s.texture_margin_left = float(m["esquerda"])
	s.texture_margin_right = float(m["direita"])
	s.texture_margin_top = float(m["cima"])
	s.texture_margin_bottom = float(m["baixo"])
	if extra > 0:
		s.set_expand_margin_all(float(extra))
	return s


func tem_estilo_texto(nome: String) -> bool:
	return ok and (_dados["estilos"] as Dictionary).has(nome)


func _estilo_texto(nome: String) -> Dictionary:
	return (_dados["estilos"] as Dictionary)[nome] as Dictionary


## Tamanho de fonte do estilo: `escala` x `fonte.nativo`, sempre multiplo inteiro do nativo.
func tamanho_fonte(nome: String) -> int:
	if not tem_estilo_texto(nome):
		return 0
	var estilo := _estilo_texto(nome)
	var fonte := (_dados["fontes"] as Dictionary)[estilo["fonte"]] as Dictionary
	return int(estilo["escala"]) * int(fonte["nativo"])


func fonte(nome: String) -> Font:
	if not tem_estilo_texto(nome):
		return null
	var estilo := _estilo_texto(nome)
	var arquivo := String(((_dados["fontes"] as Dictionary)[estilo["fonte"]] as Dictionary)["arquivo"])
	return load(PASTA_FONTES + arquivo) as Font


## Cor do rotulo desligado (so os estilos de botao a tem); estilo sem a chave = null.
func cor_desligado(nome: String) -> Variant:
	if not tem_estilo_texto(nome) or not _estilo_texto(nome).has("cor_desligado"):
		return null
	return Color.html(String(_estilo_texto(nome)["cor_desligado"]))


## `alinha` do estilo (`esq`), ou "" quando ausente.
func alinha(nome: String) -> String:
	return String(_estilo_texto(nome).get("alinha", "")) if tem_estilo_texto(nome) else ""


## LabelSettings do estilo. `contorno` vira outline com `cor_contorno`; `sombra` vira deslocamento de sombra para
## baixo (sem blur: `shadow_size` 0) na mesma `cor_contorno`. `contorno` do JSON e a espessura em px POR LADO (como o
## storyboard da esteira); o `outline_size` do Godot desenha 1/4 dele (stroker do FreeType, medido no TextServer), entao
## o valor vai multiplicado por `OUTLINE_POR_PX`.
func label_settings(nome: String) -> LabelSettings:
	if not tem_estilo_texto(nome):
		return null
	var estilo := _estilo_texto(nome)
	var ls := LabelSettings.new()
	ls.font = fonte(nome)
	ls.font_size = tamanho_fonte(nome)
	ls.font_color = Color.html(String(estilo["cor"]))
	var cor_contorno := Color.html(String(estilo.get("cor_contorno", "#000000")))
	ls.outline_size = int(estilo.get("contorno", 0)) * OUTLINE_POR_PX
	ls.outline_color = cor_contorno
	var sombra := int(estilo.get("sombra", 0))
	if sombra > 0:
		ls.shadow_color = cor_contorno
		ls.shadow_size = 0
		ls.shadow_offset = Vector2(0, sombra)
	return ls


## Bloco `movimento` cru (floats do JSON; quem usa converte com int()).
func movimento() -> Dictionary:
	return (_dados["movimento"] as Dictionary).duplicate(true) if ok else {}


func tem_icone(nome: String) -> bool:
	return ok and (_dados["icones"] as Dictionary).has(nome)


## Dados do icone: {largura, altura, quadros}; icone desconhecido = {}.
func icone(nome: String) -> Dictionary:
	if not tem_icone(nome):
		return {}
	var d := (_dados["icones"] as Dictionary)[nome] as Dictionary
	return {"largura": int(d["largura"]), "altura": int(d["altura"]), "quadros": int(d["quadros"])}


## Texturas do icone: `icone-<nome>.png` e, com mais de 1 quadro, `icone-<nome>-1.png`, `-2`, ...
func icone_texturas(nome: String) -> Array[Texture2D]:
	var saida: Array[Texture2D] = []
	if not tem_icone(nome):
		return saida
	var quadros := int(icone(nome)["quadros"])
	for i in quadros:
		var arquivo := "%sicone-%s%s.png" % [_pasta, nome, "" if i == 0 else "-%d" % i]
		var textura := load(arquivo) as Texture2D
		if textura != null:
			saida.append(textura)
	return saida
