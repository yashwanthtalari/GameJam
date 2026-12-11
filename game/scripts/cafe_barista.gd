extends "res://scripts/npc_character.gd"

## Cafe Barista: lets the player spend $15 once per day for an espresso (+35 Energy).

func _ready() -> void:
	model_file = "Casual3_Female.glb"
	npc_display_name = "Barista"
	prompt = "Press E to talk to Barista"
	super._ready()

func _refresh_badge() -> void:
	if label3d:
		label3d.text = "Barista (Espresso $15)"

func _do_interact() -> void:
	var already_bought: bool = bool(GameState.level2_flags.bought_coffee_today)
	if already_bought:
		main.start_dialogue({
			"speaker": "Cafe Barista",
			"role": "Corner Espresso Bar",
			"pages": ["That's your daily espresso limit—don't over-caffeinate! Rest in bed to reset tomorrow."]
		})
		return

	main.start_dialogue({
		"speaker": "Cafe Barista",
		"role": "Corner Espresso Bar",
		"pages": [
			{
				"text": "Need a boost between meetings? Fresh double espresso is $15 and restores +35 Energy.",
				"choices": [
					{"label": "Buy Espresso (-$15 | +35 Energy)", "id": "buy", "disabled": GameState.money < 15},
					{"label": "Just browsing", "id": "pass"}
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "buy" and GameState.money >= 15:
				GameState.money -= 15
				GameState.set_l2_flag("bought_coffee_today", true)
				GameState.restore_energy(35)
				play_emote("PickUp")
				AudioManager.play("skill_up")
				GameState.notify("Espresso! +35 Energy", "info")
	})
