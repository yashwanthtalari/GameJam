extends "res://scripts/npc_character.gd"

## Level 2 NPC: Leo, a stressed rookie creator at Coworking whom you can mentor.

func _ready() -> void:
	model_file = "Casual_Bald.glb"
	npc_display_name = "Leo"
	prompt = "Press E to talk to Leo (Rookie)"
	super._ready()

func _refresh_badge() -> void:
	if label3d:
		label3d.text = "Leo [✓ Mentored]" if GameState.level2_flags.mentored_leo else "Leo [!]"

func _do_interact() -> void:
	if not GameState.level2_flags.mentored_leo:
		main.start_dialogue({
			"speaker": "Leo",
			"role": "First-Time Builder",
			"pages": [
				"Ugh, I've been staring at this broken CSS layout for three hours. Maybe I'm just not cut out for building things...",
				{
					"text": "You actually look like you know what you're doing. Do you have ten minutes?",
					"choices": [
						{"label": "Sit down and pair-program with Leo (-20 Energy | +2 Comm, +2 Conf, +3 Rep)", "id": "mentor"},
						{"label": "Share quick encouragement (+1 Comm)", "id": "cheer"},
						{"label": "Head back to your own work", "id": "skip"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "mentor":
					if not GameState.spend_energy(20):
						return
					GameState.set_l2_flag("mentored_leo", true)
					GameState.add_stat("communication", 2)
					GameState.add_stat("confidence", 2)
					GameState.add_reputation(3)
					GameState.remember("leo", "mentored", true)
					play_emote("Victory")
					spawn_popup("+3 Rep! +2 Conf", Color(0.55, 0.95, 0.72))
					AudioManager.play("trust")
					GameState.notify("You mentored Leo! (+3 Reputation)", "skill")
				elif cid == "cheer":
					GameState.add_stat("communication", 1)
					GameState.notify("Encouraged Leo (+1 Comm)", "info")
		})
	else:
		main.start_dialogue({
			"speaker": "Leo",
			"role": "First-Time Builder",
			"pages": ["Thanks again for walking me through responsive grids—I just pitched my first neighbor today! Funny how one helpful conversation changes everything."]
		})
