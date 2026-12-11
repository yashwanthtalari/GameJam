extends "res://scripts/interactable.gd"

## Reflection mat at the apartment doorway to complete Level 1 or Level 2.

func _ready() -> void:
	prompt = "Press E to reflect on your day"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		label3d.text = "Reflection Mat [!]" if (GameState.flags.first_customer and not GameState.flags.level_complete) else "Apartment Door"
	else:
		label3d.text = "Loft Reflection [!]" if (GameState.level2_flags.landed_retainer and not GameState.level2_flags.level2_complete) else "Loft Door"

func _do_interact() -> void:
	if GameState.current_level == 1:
		if GameState.flags.first_customer and not GameState.flags.level_complete:
			GameState.set_flag("level_complete", true)
			GameState.set_objective("Level 1 complete! Ready for Downtown (Level 2).")
			main.show_ending(1)
		elif GameState.flags.level_complete:
			main.show_ending(1) # Already finished: re-open the ending panel, not the "keep going" line.
		else:
			main.start_dialogue({
				"speaker": "Apartment Doorway",
				"role": "Daily Reflection",
				"pages": ["You haven't had your first customer breakthrough yet. Keep following your objective!"]
			})
	else:
		if GameState.level2_flags.landed_retainer and not GameState.level2_flags.level2_complete:
			GameState.set_l2_flag("level2_complete", true)
			GameState.set_objective("Level 2 complete! You built a thriving network.")
			main.show_ending(2)
		elif GameState.level2_flags.level2_complete:
			main.show_ending(2)
		else:
			main.start_dialogue({
				"speaker": "Loft Doorway",
				"role": "Downtown Reflection",
				"pages": ["Finish landing the Tech Hub retainer with Priya before wrapping up Level 2!"]
			})
