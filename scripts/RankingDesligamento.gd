class_name RankingDesligamento
extends RefCounted

# f670 T5: decisor puro de desligamento automatico do ranking. Execucao automatizada (GUT, headless, bot nativo,
# smoke Playwright) nunca cria usuario anonimo nem grava score no chumgames-dev. Roda ANTES de ler o arquivo de config.
# `motivo(sinais)` devolve "" quando nenhum sinal de automacao existe (servico pode ligar) ou o nome do 1o sinal.
# `coletar()` le os sinais reais do processo; o teste passa o dicionario direto.

const MOTIVO_GUT := "gut"
const MOTIVO_HEADLESS := "headless"
const MOTIVO_BOT := "game_bot_spec"
const MOTIVO_WEBDRIVER := "webdriver"


static func motivo(sinais: Dictionary) -> String:
	if bool(sinais.get("gut", false)):
		return MOTIVO_GUT
	if str(sinais.get("display", "")) == "headless":
		return MOTIVO_HEADLESS
	if not str(sinais.get("game_bot_spec", "")).is_empty():
		return MOTIVO_BOT
	if bool(sinais.get("webdriver", false)):
		return MOTIVO_WEBDRIVER
	return ""


static func coletar() -> Dictionary:
	return {
		"gut": _sob_gut(),
		"display": DisplayServer.get_name(),
		"game_bot_spec": OS.get_environment("GAME_BOT_SPEC"),
		"webdriver": _webdriver(),
	}


# GUT roda por `-s addons/gut/gut_cmdln.gd` (script do main loop e argumento de linha de comando) ou pelo painel.
# Substring basta: build de jogador nunca roda com `addons/gut` na linha de comando, e a CLI do GUT ja e headless
# (sinal `display` acima); este check cobre o painel do editor, com janela.
static func _sob_gut() -> bool:
	for arg: String in OS.get_cmdline_args():
		if arg.contains("addons/gut") or arg.contains("gut_cmdln"):
			return true
	var loop := Engine.get_main_loop()
	if loop != null:
		var gd := loop.get_script() as Script
		if gd != null and gd.resource_path.contains("addons/gut"):
			return true
	return false


# Smoke Playwright (game-smoke.mjs) nao tem sinal proprio: `navigator.webdriver` e true no Chromium automatizado.
static func _webdriver() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("!!navigator.webdriver", true))
