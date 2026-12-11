extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to use laptop: learn a small web skill"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.learned_skill:
		GameState.flags.learned_skill = true
		GameState.add_stat("technical_skill", 2)
		GameState.add_stat("confidence", 1)
		GameState.objective = "Go to the practice desk and build a tiny page (E)."
		label3d.text = "Skill learned: basic web dev (+tech, +confidence)"
		main.set_prompt("Nice. You learned a small skill. Head to the practice desk.")
	else:
		main.set_prompt("You already learned the basics. Apply them at the practice desk.")
