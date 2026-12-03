class_name FpsMedicao
extends RefCounted

## Agregador puro da medicao de FPS (flag de debug `--fps=<segundos>`, so nativo debug). Recebe os tempos de quadro
## em milissegundos e devolve o resumo; nao le o ambiente nem a arvore de cena.
##
## `agregar` devolve um Dictionary:
## - `ok` (bool): false quando nao ha quadro valido (lista vazia ou so valores <= 0); nunca divide por zero.
## - `erro` (String): motivo quando `ok` e false; "" quando ok.
## - `quadros` (int): quantos quadros entraram (valores <= 0 sao descartados).
## - `fps_medio` (float): quadros / soma dos tempos (em s), isto e, a media pelo tempo total, nao a media dos FPS.
## - `pior_ms` (float): o maior tempo de quadro; um quadro lento nao some na media.
## - `pior_fps` (float): 1000 / pior_ms.
##
## `decide_duracao` e puro: valor bruto de `--fps=` -> segundos (0.0 = desligado). Release nunca mede.
## `read_raw` e a unica leitura do ambiente: so nativo debug le `OS.get_cmdline_user_args()`.

const DURACAO_PADRAO_S: float = 10.0
const DURACAO_MAXIMA_S: float = 120.0
const PADRAO_VALIDO: String = "^[0-9]+(\\.[0-9]+)?$"
const PREFIXO_LINHA: String = "FPS_MEDICAO"

static var _regex: RegEx = null


static func agregar(tempos_ms: PackedFloat64Array) -> Dictionary:
	var soma_ms: float = 0.0
	var pior_ms: float = 0.0
	var quadros: int = 0
	for t in tempos_ms:
		if t <= 0.0:
			continue
		soma_ms += t
		quadros += 1
		if t > pior_ms:
			pior_ms = t
	if quadros == 0:
		return {"ok": false, "erro": "sem quadros", "quadros": 0, "fps_medio": 0.0, "pior_ms": 0.0, "pior_fps": 0.0}
	return {
		"ok": true,
		"erro": "",
		"quadros": quadros,
		"fps_medio": float(quadros) * 1000.0 / soma_ms,
		"pior_ms": pior_ms,
		"pior_fps": 1000.0 / pior_ms,
	}


## Linha parseavel de 1 linha: `FPS_MEDICAO fps_medio=59.98 pior_ms=50.00 pior_fps=20.00 quadros=600`
## (ou `FPS_MEDICAO erro=sem quadros`). Duas casas decimais.
static func linha(resumo: Dictionary) -> String:
	if not bool(resumo.get("ok", false)):
		return "%s erro=%s" % [PREFIXO_LINHA, str(resumo.get("erro", "desconhecido"))]
	return (
		"%s fps_medio=%.2f pior_ms=%.2f pior_fps=%.2f quadros=%d"
		% [
			PREFIXO_LINHA,
			float(resumo["fps_medio"]),
			float(resumo["pior_ms"]),
			float(resumo["pior_fps"]),
			int(resumo["quadros"]),
		]
	)


## `--fps` sem valor = 10 s; `--fps=N` decimal simples, 0 < N <= 120; qualquer outra coisa (ou release) = 0.0.
static func decide_duracao(raw: Variant, is_debug: bool) -> float:
	if not is_debug or not (raw is String):
		return 0.0
	var texto: String = raw
	if texto == "":
		return DURACAO_PADRAO_S
	if _regex == null:
		_regex = RegEx.create_from_string(PADRAO_VALIDO)
	if _regex.search(texto) == null:
		return 0.0
	var valor: float = texto.to_float()
	if valor <= 0.0 or valor > DURACAO_MAXIMA_S:
		return 0.0
	return valor


static func read_raw() -> Variant:
	if not OS.is_debug_build() or OS.has_feature("web"):
		return null
	return DebugArgs.fonte(false, true, OS.get_cmdline_user_args(), "fps")
