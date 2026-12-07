class_name TutorialEventos
extends RefCounted

# f753 T4: barramento unico dos eventos de jogo do tutorial (ui.yaml `tutorial.eventos`, ADR 0019). Quem observa o jogo
# (Player, Platform, Stage) chama `emitir`; o runner (T6) escuta `evento`. Sem cena, sem estado e sem acesso a Global.
# Fontes que recebem o barramento por injecao tratam null como "nao emite" (cena isolada, aula desligada).

signal evento(nome: StringName)


func emitir(nome: StringName) -> void:
	evento.emit(nome)
