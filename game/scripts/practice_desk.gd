extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to practice: build a tiny page"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.learned_skill:
		main.set_prompt("Learn a small skill on the laptop first.")
		return
	if not GameState.flags.did_practice_task:
		GameState.flags.did_practice_task = true
		GameState.add_stat("technical_skill", 1)
		GameState.add_stat("confidence", 2)
		GameState.add_stat("discipline", 1)
		GameState.objective = "Go outside and talk to Sam (the neighbor)."
		label3d.text = "Practice done: confidence up!"
		main.set_prompt("You shipped a tiny page. You feel more confident. Go outside.")
	else:
		main.set_prompt("You've already practiced. Go meet someone outside.")
