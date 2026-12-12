extends "res://scripts/npc_character.gd"

## Level 2 NPC: Alex, Downtown Boutique Owner needing an online storefront upgrade.

func _ready() -> void:
	model_file = "Casual3_Male.glb"
	npc_display_name = "Alex"
	prompt = "Press E to talk to Alex (Boutique)"
	super._ready()

func _refresh_badge() -> void:
	if label3d:
		label3d.text = "Alex [✓]" if GameState.level2_flags.helped_alex else "Alex [!]"

func _do_interact() -> void:
	if not GameState.level2_flags.learned_specialty:
		main.start_dialogue({
			"speaker": "Alex",
			"role": "Downtown Boutique Owner",
			"pages": ["Hey! My boutique gets tons of foot traffic, but our online catalog feels dated. Pick a specialization on your Loft Laptop first, then come pitch me!"]
		})
		return

	if not GameState.level2_flags.helped_alex:
		var track := str(GameState.level2_flags.specialty_track)
		main.start_dialogue({
			"speaker": "Alex",
			"role": "Downtown Boutique Owner",
			"pages": [
				"Awesome—you specialized in %s! People keep asking if they can browse our jackets online before stopping by." % track,
				{
					"text": "How do you want to tackle the Boutique Upgrade?",
					"choices": [
						{"label": "Apply your %s specialty (-30 Energy | +$95, +2 Biz, +2 Rep)" % track, "id": "specialty"},
						{"label": "Build a fast clean catalog (-20 Energy | +$70, +1 Tech, +1 Rep)", "id": "standard"},
						{"label": "Come back later", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "cancel":
					return
				if cid == "specialty":
					if not GameState.spend_energy(30):
						return
					main.run_work_minigame({
						"title": "BOUTIQUE UPGRADE",
						"subtitle": "Polish Alex's store (+$25 tip & +1 Rep on 3/3)!",
						"on_complete": func(perfect_hits: int, _score: int):
							var bonus := 25 if perfect_hits >= 3 else 0
							GameState.set_l2_flag("helped_alex", true)
							GameState.add_money(95 + bonus)
							GameState.add_stat("business_skill", 2)
							GameState.add_stat("confidence", 1)
							GameState.add_reputation(2 + (1 if perfect_hits >= 3 else 0))
							play_emote("Victory")
							spawn_popup("+$%d! +Rep" % (95 + bonus), Color(0.98, 0.83, 0.44))
							GameState.set_objective("Mentor Leo at Coworking or pitch Priya at the Tech Hub!")
					})
				else:
					if not GameState.spend_energy(20):
						return
					main.run_work_minigame({
						"title": "BOUTIQUE CATALOG",
						"subtitle": "Ship a crisp storefront (+$15 tip on 3/3)!",
						"on_complete": func(perfect_hits: int, _score: int):
							var bonus := 15 if perfect_hits >= 3 else 0
							GameState.set_l2_flag("helped_alex", true)
							GameState.add_money(70 + bonus)
							GameState.add_stat("technical_skill", 1)
							GameState.add_reputation(1)
							play_emote("Victory")
							spawn_popup("+$%d! +1 Rep" % (70 + bonus), Color(0.98, 0.83, 0.44))
							GameState.set_objective("Mentor Leo at Coworking or pitch Priya at the Tech Hub!")
					})
		})
	else:
		main.start_dialogue({
			"speaker": "Alex",
			"role": "Downtown Boutique Owner",
			"pages": ["Online reservations doubled this week! Already told Priya at the Tech Hub you're the real deal."]
		})
