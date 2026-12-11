extends "res://scripts/npc_character.gd"

## Sam (Neighbor in Level 1, supporter visiting Downtown in Level 2).

func _ready() -> void:
	model_file = "Casual2_Male.glb"
	npc_display_name = "Sam"
	prompt = "Press E to talk to Sam"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		if GameState.flags.helped_npc:
			label3d.text = "Sam [✓]"
		elif GameState.flags.did_practice_task:
			label3d.text = "Sam [!]"
		else:
			label3d.text = "Sam (Neighbor)"
	else:
		label3d.text = "Sam (Old Neighbor)"

func _do_interact() -> void:
	if GameState.current_level == 2:
		var helped := GameState.remembers("sam", "helped")
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighborhood Shop Owner",
			"trust_text": "Trust: %d/3" % int(GameState.get_memory("sam", "trust", 0)),
			"pages": [
				"Look at you working Downtown! " + (
					"That mobile fix you did for my shop brought in 12 new regulars this week. Priya at the Tech Hub even asked me about reliable builders—I dropped your name!"
					if helped else
					"Glad you made it downtown. Remember to slow down and genuinely help folks around here—people notice."
				)
			]
		})
		return

	if not GameState.flags.did_practice_task:
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor",
			"pages": [
				"Hey! Good morning. You look like you're still getting your bearings—try building a quick practice page at your desk first, then come chat!"
			]
		})
		return

	if not GameState.flags.helped_npc:
		GameState.set_flag("met_helper_npc", true)
		GameState.remember("sam", "met", true)
		var trust := int(GameState.get_memory("sam", "trust", 0))
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor & Small Shop Owner",
			"trust_text": "Trust: %d/3" % trust,
			"pages": [
				"Hey! I'm glad I caught you. My small neighborhood shop's online order form is completely broken on phones—people keep bouncing.",
				{
					"text": "I can't afford an agency yet, honestly. Think you could take a look?",
					"choices": [
						{"label": "Ask what his customers complain about first (+1 Biz)", "id": "ask"},
						{"label": "Fix his mobile layout right now (-20 Energy | +2 Comm, +1 Conf, +2 Trust)", "id": "help"},
						{"label": "I'm too busy right now", "id": "skip"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "ask":
					GameState.add_stat("business_skill", 1)
					GameState.remember("sam", "asked_details", true)
					AudioManager.play("trust")
					GameState.notify("+1 Business Skill (listened first!)", "skill")
					main.start_dialogue({
						"speaker": "Sam",
						"role": "Neighbor",
						"trust_text": "Trust: 1/3",
						"pages": [
							{
								"text": "Mostly they just want to see today's hours and a big 'Call / Reserve' button without zooming in! Ready to patch it?",
								"choices": [
									{"label": "Fix it cleanly now (-20 Energy | +2 Comm, +1 Conf, +3 Trust, +2 Rep)", "id": "help_bonus"},
									{"label": "Maybe later", "id": "later"}
								]
							}
						],
						"on_choice": func(sub_id: String):
							if sub_id == "help_bonus":
								_complete_sam_help(3)
					})
				elif cid == "help":
					_complete_sam_help(2)
				elif cid == "skip":
					GameState.set_objective("Revisit Sam or explore Coworking across the street.")
		})
	else:
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor",
			"trust_text": "Trust: %d/3" % int(GameState.get_memory("sam", "trust", 2)),
			"pages": [
				"Maya at the Coworking Space is expecting you!" if GameState.flags.built_prototype else "Head over to the Coworking Prototype Desk and turn what we learned into a reusable 'Shop Page' kit. I'll put in a good word with Maya!"
			]
		})

func _complete_sam_help(trust_level: int) -> void:
	if not GameState.spend_energy(20):
		return
	GameState.set_flag("helped_npc", true)
	GameState.add_stat("communication", 2)
	GameState.add_stat("confidence", 1)
	GameState.add_reputation(trust_level)
	GameState.remember("sam", "helped", true)
	GameState.remember("sam", "trust", trust_level)
	play_emote("Victory")
	AudioManager.play("trust")
	GameState.notify("Sam trusts you! (+%d Rep)" % trust_level, "skill")
	GameState.set_objective("Go to the Coworking Space Prototype Desk and build your Shop Page kit.")
