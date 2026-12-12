extends "res://scripts/interactable.gd"

## Coworking Prototype Desk (Level 1) & Daily Freelance Gig Terminal (Level 2).

func _ready() -> void:
	prompt = "Press E to use Work Desk"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		if GameState.flags.built_prototype:
			label3d.text = "Prototype Desk (done)"
		elif GameState.flags.met_maya:
			label3d.text = "Prototype Desk [!]"
		elif GameState.flags.helped_npc:
			label3d.text = "Prototype Desk (see Maya)"
		else:
			label3d.text = "Prototype Desk"
	else:
		label3d.text = "Gig Board [✓ Today]" if GameState.level2_flags.daily_gig_done else "Gig Board [!]"

func _do_interact() -> void:
	if GameState.current_level == 1:
		_interact_level1()
	else:
		_interact_level2()

func _interact_level1() -> void:
	if not GameState.flags.helped_npc:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shared Workspace",
			"pages": ["The desk is available, but first talk to people outside and understand a real problem. Start with Sam near the shop street."]
		})
		return
	if not GameState.flags.met_maya:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shared Workspace",
			"pages": [
				"You've got a real problem to solve. Good.",
				"Check in with Maya at the coworking lounge before using this desk - she helps connect people to the right opportunities."
			]
		})
		GameState.set_objective("Meet Maya at the Coworking lounge (she can unlock the next step).")
		return
	if not GameState.flags.built_prototype:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shop Page Kit",
			"pages": [
				{
					"text": "Maya gave you the green light. Based on Sam's broken mobile order form, build a small reusable 'Shop Page' kit?",
					"choices": [
						{"label": "Build the Shop Page kit (-20 Energy | +2 Tech, +1 Biz, +1 Disc)", "id": "build"},
						{"label": "Not yet", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "build" and GameState.spend_energy(20):
					main.run_work_minigame({
						"title": "CRAFT SHOP PAGE KIT",
						"subtitle": "Ship a clean reusable prototype (+1 extra Biz on 3/3)!",
						"on_complete": func(perfect_hits: int, _score: int):
							GameState.set_flag("built_prototype", true)
							GameState.add_stat("technical_skill", 2)
							GameState.add_stat("business_skill", 1)
							GameState.add_stat("discipline", 1)
							if perfect_hits >= 3:
								GameState.add_stat("business_skill", 1)
							AudioManager.play("skill_up")
							spawn_popup("Prototype Ready!", Color(0.45, 0.95, 0.68))
							GameState.notify("Prototype built. Show it to Sam.", "skill")
							GameState.set_objective("Show your Shop Page prototype to Sam (demonstrate how it helps).")
					})
		})
	else:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shop Page Kit",
			"pages": ["Your 'Shop Page' prototype is ready. Go show Sam what you built, then follow the opportunity it creates."]
		})

func _interact_level2() -> void:
	if GameState.level2_flags.daily_gig_done:
		main.start_dialogue({
			"speaker": "Coworking Gig Board",
			"role": "Daily Freelance",
			"pages": ["You already completed today's freelance board gig. Sleep in your loft bed to refresh tomorrow's gigs!"]
		})
		return

	var bonus: int = int(GameState.stats.technical_skill) * 4 + int(GameState.stats.business_skill) * 3
	var pay_a := 40 + bonus
	var pay_b := 55 + bonus
	main.start_dialogue({
		"speaker": "Coworking Gig Board",
		"role": "Day %d Contracts" % GameState.day,
		"pages": [
			{
				"text": "Fresh local gigs are posted for Day %d. Your current skills boost payouts!" % GameState.day,
				"choices": [
					{"label": "Fix a cafe's mobile menu (-25 Energy | +$%d, +1 Tech, +1 Rep)" % pay_a, "id": "gig_a"},
					{"label": "Launch an event microsite (-35 Energy | +$%d, +1 Biz, +1 Comm, +1 Rep)" % pay_b, "id": "gig_b"},
					{"label": "Pass for now", "id": "cancel"}
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "gig_a":
				if not GameState.spend_energy(25):
					return
				main.run_work_minigame({
					"title": "FREELANCE MOBILE MENU",
					"subtitle": "Hit 3/3 green beats for a +$20 client tip!",
					"on_complete": func(perfect_hits: int, _score: int):
						var tip := 20 if perfect_hits >= 3 else (10 if perfect_hits >= 2 else 0)
						GameState.set_l2_flag("daily_gig_done", true)
						GameState.add_money(pay_a + tip)
						GameState.add_stat("technical_skill", 1)
						GameState.add_reputation(1)
						spawn_popup("+$%d!" % (pay_a + tip), Color(0.98, 0.83, 0.44))
				})
			elif cid == "gig_b":
				if not GameState.spend_energy(35):
					return
				main.run_work_minigame({
					"title": "EVENT MICROSITE LAUNCH",
					"subtitle": "Hit 3/3 green beats for a +$25 client tip!",
					"on_complete": func(perfect_hits: int, _score: int):
						var tip := 25 if perfect_hits >= 3 else (10 if perfect_hits >= 2 else 0)
						GameState.set_l2_flag("daily_gig_done", true)
						GameState.add_money(pay_b + tip)
						GameState.add_stat("business_skill", 1)
						GameState.add_stat("communication", 1)
						GameState.add_reputation(1)
						spawn_popup("+$%d!" % (pay_b + tip), Color(0.98, 0.83, 0.44))
				})
	})
