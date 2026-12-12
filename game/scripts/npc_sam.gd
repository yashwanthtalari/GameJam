extends "res://scripts/npc_character.gd"

## Sam (Neighbor / Small Shop Owner, Level 1).
## Progression: broken mobile order form -> help/choices -> trust -> (after prototype) demo -> unlock opportunity.

func _ready() -> void:
	model_file = "Casual2_Male.glb"
	npc_display_name = "Sam"
	prompt = "Press E to talk to Sam"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 2:
		label3d.text = "Sam (neighbor)"
		return
	if GameState.flags.first_customer:
		label3d.text = "Sam (proud neighbor)"
	elif GameState.flags.demoed_product:
		label3d.text = "Sam (connected you)"
	elif GameState.flags.built_prototype:
		label3d.text = "Sam [! show prototype]"
	elif GameState.flags.helped_npc:
		label3d.text = "Sam (helped)"
	elif GameState.flags.did_practice_task:
		label3d.text = "Sam [!]"
	else:
		label3d.text = "Sam (neighbor)"

func _do_interact() -> void:
	if GameState.current_level == 2:
		_do_level2()
		return

	# Must practice first so player has confidence/skill context.
	if not GameState.flags.did_practice_task:
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor / Small Shop Owner",
			"pages": [
				"Hey! You're the neighbor from down the hall, right? I'm Sam.",
				"My shop's mobile order form is acting up... but you look busy. If you get a minute, I'd love a hand."
			]
		})
		GameState.notify("Build confidence first: finish the Practice Desk task.", "info")
		return

	# After prototype is built: demonstrate to Sam (progression step).
	if GameState.flags.built_prototype and not GameState.flags.demoed_product:
		_demo_to_sam()
		return

	# After demo/opportunity unlocked.
	if GameState.flags.demoed_product:
		var trust := int(GameState.get_memory("sam", "trust", 2))
		var msg := ""
		if GameState.flags.first_customer:
			msg = "You actually did it. First paying customer. Go back to your apartment doorway and take a breath - this started with one small skill."
		elif GameState.flags.got_intro:
			msg = "I told the cafe owner you're the real deal. Go talk to them - this is a real chance you earned."
		else:
			msg = "Show me when you're ready. I know you can make this useful."
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor",
			"trust_text": "Trust: %d/3" % trust,
			"pages": [msg]
		})
		return

	# If helped but prototype not built yet.
	if GameState.flags.helped_npc and not GameState.flags.built_prototype:
		var trust := int(GameState.get_memory("sam", "trust", 1))
		var msg := "Thanks again for helping with the order form."
		if not GameState.flags.met_maya:
			msg += " You should talk to Maya at the Coworking Space - she knows people."
		else:
			msg += " Maya unlocked the prototype desk for you. Build that Shop Page kit, then show me."
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Neighbor",
			"trust_text": "Trust: %d/3" % trust,
			"pages": [msg]
		})
		return

	# First real conversation: broken mobile order-form problem with meaningful choices.
	GameState.set_flag("met_helper_npc", true)
	GameState.remember("sam", "met", true)
	var trust0 := int(GameState.get_memory("sam", "trust", 0))
	main.start_dialogue({
		"speaker": "Sam",
		"role": "Neighbor / Small Shop Owner",
		"trust_text": "Trust: %d/3" % trust0,
		"pages": [
			"Hey... you're from down the hall, right? I'm Sam. Sorry, I look stressed.",
			"I run a little corner shop nearby. My mobile order form is broken - customers can't submit orders and the buttons overlap on phones.",
			{
				"text": "Sam looks genuinely stuck. What do you do?",
				"choices": [
					{"label": "Ask questions and help him understand what's broken. (-15 Energy, +2 Comm, +1 Conf)", "id": "understand"},
					{"label": "Offer to build a simple fix for him right now. (-20 Energy, +1 Tech, +1 Biz)", "id": "build_offer"},
					{"label": "Decline politely and move on. (no trust gained)", "id": "decline"}
				]
			}
		],
		"on_choice": func(choice_id: String):
			if choice_id == "understand":
				_help_sam("understand")
			elif choice_id == "build_offer":
				_help_sam("build_offer")
			else:
				GameState.remember("sam", "declined_once", true)
				GameState.remember("sam", "trust", 0)
				AudioManager.play("error")
				GameState.notify("You walked away. No trust was built.", "warn")
				GameState.set_objective("Sam's order form is still broken. You can go back and help (E).")
	})

func _help_sam(mode: String) -> void:
	var energy_cost := 15 if mode == "understand" else 20
	if not GameState.spend_energy(energy_cost):
		return
	main.run_work_minigame({
		"title": "FIX SAM'S MOBILE FORM",
		"subtitle": "Align the buttons cleanly (+1 Tech bonus on 3/3)!",
		"on_complete": func(perfect_hits: int, _score: int):
			GameState.set_flag("helped_npc", true)
			GameState.remember("sam", "helped", true)
			GameState.remember("sam", "help_mode", mode)
			var trust := 2
			if mode == "understand":
				GameState.add_stat("communication", 2)
				GameState.add_stat("confidence", 1)
				GameState.add_stat("business_skill", 1)
				GameState.remember("sam", "felt_heard", true)
				trust = 3
			else:
				GameState.add_stat("technical_skill", 1)
				GameState.add_stat("business_skill", 1)
				GameState.add_stat("communication", 1)
				GameState.remember("sam", "felt_heard", false)
				trust = 2
			if perfect_hits >= 3:
				GameState.add_stat("technical_skill", 1)
			GameState.remember("sam", "trust", trust)
			GameState.add_reputation(1)
			play_emote("Victory")
			spawn_popup("Trust +%d! +1 Rep" % trust, Color(0.98, 0.83, 0.44))
			AudioManager.play("trust")
			if mode == "understand":
				main.start_dialogue({
					"speaker": "Sam",
					"role": "Neighbor / Small Shop Owner",
					"trust_text": "Trust: %d/3" % trust,
					"pages": [
						"You asked the right questions first. Turns out customers just needed a clear menu, hours, and one big 'Order' button.",
						"We fixed the layout together. It feels simple now - and it actually works on my phone.",
						"Honestly... thank you. Go talk to Maya at the Coworking Space. I'll mention your name."
					]
				})
				GameState.notify("You helped Sam by listening first. Trust is high. (+Rep)", "trust")
			else:
				main.start_dialogue({
					"speaker": "Sam",
					"role": "Neighbor / Small Shop Owner",
					"trust_text": "Trust: %d/3" % trust,
					"pages": [
						"You jumped in and rebuilt the form. It's cleaner and the order button works now.",
						"Thanks - that saved me. If you talk to Maya at the Coworking Space, I can vouch for you."
					]
				})
				GameState.notify("You fixed Sam's order form. Trust gained. (+Rep)", "trust")
			GameState.set_objective("Meet Maya at the Coworking Space lounge.")
	})

func _demo_to_sam() -> void:
	var trust := int(GameState.get_memory("sam", "trust", 1))
	main.start_dialogue({
		"speaker": "Sam",
		"role": "Neighbor / Small Shop Owner",
		"trust_text": "Trust: %d/3" % trust,
		"pages": [
			"You're back. And... you actually built something?",
			{
				"text": "Show Sam your Shop Page prototype and explain how it fixes his mobile order-form problem.",
				"choices": [
					{"label": "Walk him through the fix clearly and hand it over. (+1 Comm, +1 Conf, +Rep)", "id": "demo"},
					{"label": "Mention it quickly without explaining. (-1 Comm)", "id": "rush"}
				]
			}
		],
		"on_choice": func(choice_id: String):
			if choice_id == "demo":
				GameState.set_flag("demoed_product", true)
				GameState.set_flag("got_intro", true)
				GameState.add_stat("communication", 1)
				GameState.add_stat("confidence", 1)
				GameState.add_reputation(1)
				GameState.remember("sam", "prototype_demoed", true)
				var t := mini(int(GameState.get_memory("sam", "trust", trust)) + 1, 3)
				GameState.remember("sam", "trust", t)
				AudioManager.play("trust")
				GameState.notify("Sam saw the prototype work. He vouched for you. (+Rep)", "trust")
				GameState.set_objective("Meet the Cafe Owner (a real opportunity unlocked by Sam's trust).")
			else:
				GameState.add_stat("communication", -1)
				AudioManager.play("error")
				GameState.notify("Sam didn't get the value. Explain it clearly.", "warn")
	})

func _do_level2() -> void:
	var trust := int(GameState.get_memory("sam", "trust", 2))
	if GameState.remembers("sam", "met_downtown"):
		main.start_dialogue({
			"speaker": "Sam",
			"role": "Old Neighbor / Downtown Client",
			"trust_text": "Trust: %d/3" % trust,
			"pages": [
				"Look at you in the big city. I still tell people you're the one who actually fixed my shop page.",
				"Keep going. The same habit that helped me is what's opening doors for you now."
			]
		})
		return
	GameState.remember("sam", "met_downtown", true)
	GameState.add_stat("confidence", 1)
	GameState.add_reputation(1)
	main.start_dialogue({
		"speaker": "Sam",
		"role": "Old Neighbor / Downtown Client",
		"trust_text": "Trust: %d/3" % trust,
		"pages": [
			"Hey! I had a delivery downtown and heard you were here.",
			"People trust you because you show up and help. That's your real edge."
		]
	})
