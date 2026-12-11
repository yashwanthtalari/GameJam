extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to build your prototype"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.helped_npc:
		main.set_prompt("You need real-world context first. Talk to people outside.")
		return
	if not GameState.flags.built_prototype:
		GameState.flags.built_prototype = true
		GameState.add_stat("technical_skill", 2)
		GameState.add_stat("business_skill", 1)
		GameState.add_stat("discipline", 1)
		GameState.objective = "Show your prototype to Maya at the cafe."
		label3d.text = "Prototype built"
		main.set_prompt("Prototype ready: a simple 'Shop Page' kit. Go show Maya at the cafe.")
	else:
		main.set_prompt("Prototype is ready. Show it to Maya at the cafe.")
