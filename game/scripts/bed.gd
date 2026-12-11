extends "res://scripts/interactable.gd"

## Bed interactable: rest to advance to the next day and restore full Energy.

func _ready() -> void:
	prompt = "Press E to rest in Bed (Next Day)"
	super._ready()

func _refresh_badge() -> void:
	if label3d:
		label3d.text = "Bed (Sleep -> Day %d)" % (GameState.day + 1)
		label3d.position.y = 1.2

func _do_interact() -> void:
	main.start_dialogue({
		"speaker": "Your Bed",
		"role": "End of Day %d" % GameState.day,
		"pages": [
			{
				"text": "Energy: %d/%d.\nSleep until tomorrow morning to restore 100 Energy, refresh daily freelance gigs, and gain +1 Health?" % [GameState.energy, GameState.max_energy],
				"choices": [
					{"label": "Sleep until Day %d (Restore 100 Energy)" % (GameState.day + 1), "id": "sleep"},
					{"label": "Stay awake", "id": "stay"}
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "sleep":
				GameState.advance_day()
	})
