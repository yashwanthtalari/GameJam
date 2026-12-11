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
			label3d.text = "Prototype Desk [✓]"
		elif GameState.flags.helped_npc:
			label3d.text = "Prototype Desk [!]"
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
			"pages": ["Before building a real product kit, talk to Sam outside. Real problems make better prototypes!"]
		})
		return
	if not GameState.flags.built_prototype:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shop Page Kit",
			"pages": [
				{
					"text": "Inspired by Sam's shop issue, you have a clear idea for a reusable 'Local Shop Page' starter kit. Build it now?",
					"choices": [
						{"label": "Build the Shop Page kit (-20 Energy | +2 Tech, +1 Biz, +1 Disc)", "id": "build"},
						{"label": "Save energy first", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "build" and GameState.spend_energy(20):
					GameState.set_flag("built_prototype", true)
					GameState.add_stat("technical_skill", 2)
					GameState.add_stat("business_skill", 1)
					GameState.add_stat("discipline", 1)
					AudioManager.play("skill_up")
					GameState.notify("Prototype Kit Ready!", "skill")
					GameState.set_objective("Show your Shop Page prototype to Maya at the Coworking lounge.")
		})
	else:
		main.start_dialogue({
			"speaker": "Coworking Prototype Desk",
			"role": "Shop Page Kit",
			"pages": ["Your 'Shop Page' prototype is ready to demo! Go talk to Maya nearby."]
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
				GameState.set_l2_flag("daily_gig_done", true)
				GameState.add_money(pay_a)
				GameState.add_stat("technical_skill", 1)
				GameState.add_reputation(1)
			elif cid == "gig_b":
				if not GameState.spend_energy(35):
					return
				GameState.set_l2_flag("daily_gig_done", true)
				GameState.add_money(pay_b)
				GameState.add_stat("business_skill", 1)
				GameState.add_stat("communication", 1)
				GameState.add_reputation(1)
	})
