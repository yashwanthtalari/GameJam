extends "res://scripts/interactable.gd"

# This script is attached to a trigger near the apartment door for the ending
func _ready() -> void:
	prompt = "Press E to reflect / finish the level"
	super._ready()

func _do_interact() -> void:
	if GameState.flags.first_customer and not GameState.flags.level_complete:
		GameState.flags.level_complete = true
		GameState.objective = "Level complete!"
		main.show_ending()
	else:
		main.set_prompt("Finish your first breakthrough first.")
