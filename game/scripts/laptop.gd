extends "res://scripts/interactable.gd"

## Laptop interactable: Level 1 web basics + Level 2 specialization tracks & daily study.

func _ready() -> void:
	prompt = "Press E to use Laptop"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		label3d.text = "Laptop [✓]" if GameState.flags.learned_skill else "Laptop [!]"
	else:
		label3d.text = "Loft Laptop [✓]" if GameState.level2_flags.learned_specialty else "Loft Laptop [!]"

func _do_interact() -> void:
	if GameState.current_level == 1:
		_interact_level1()
	else:
		_interact_level2()

func _interact_level1() -> void:
	if not GameState.flags.learned_skill:
		main.start_dialogue({
			"speaker": "Your Laptop",
			"role": "Morning Study",
			"pages": [
				{
					"text": "You open a blank tab. Everyone starts somewhere. Which foundational skill do you want to focus on today?",
					"choices": [
						{"label": "Learn Responsive Web Basics (-15 Energy | +2 Tech, +1 Conf)", "id": "web"},
						{"label": "Learn Small-Business Landing Pages (-15 Energy | +1 Tech, +1 Biz, +1 Conf)", "id": "biz"},
						{"label": "Step away for now", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "cancel":
					return
				if not GameState.spend_energy(15):
					return
				main.run_work_minigame({
					"title": "LEARN STARTER SKILL",
					"subtitle": "Align 3 concepts cleanly for a bonus +1 Tech!",
					"on_complete": func(perfect_hits: int, _score: int):
						GameState.set_flag("learned_skill", true)
						if cid == "web":
							GameState.add_stat("technical_skill", 2)
							GameState.add_stat("confidence", 1)
						else:
							GameState.add_stat("technical_skill", 1)
							GameState.add_stat("business_skill", 1)
							GameState.add_stat("confidence", 1)
						var bonus := 1 if perfect_hits >= 3 else 0
						if bonus > 0:
							GameState.add_stat("technical_skill", bonus)
							GameState.notify("Flawless Focus! Bonus +1 Tech", "skill")
						else:
							GameState.notify("Skill unlocked! Head to the Practice Desk.", "skill")
						AudioManager.play("skill_up")
						spawn_popup("+%d Tech!" % (2 + bonus if cid == "web" else 1 + bonus), Color(0.45, 0.95, 0.68))
						GameState.set_objective("Practice building a tiny page at the Practice Desk (E).")
				})
		})
	else:
		main.start_dialogue({
			"speaker": "Your Laptop",
			"role": "Study Terminal",
			"pages": [
				{
					"text": "You've already got the core basics down. Want to squeeze in an extra study drill or save your energy?",
					"choices": [
						{"label": "Quick coding drill (-15 Energy | +1 Tech, +1 Disc)", "id": "drill"},
						{"label": "Close laptop", "id": "close"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "drill" and GameState.spend_energy(15):
					GameState.add_stat("technical_skill", 1)
					GameState.add_stat("discipline", 1)
					AudioManager.play("skill_up")
					GameState.notify("+1 Tech, +1 Discipline", "skill")
		})

func _interact_level2() -> void:
	if not GameState.level2_flags.learned_specialty:
		main.start_dialogue({
			"speaker": "Loft Laptop",
			"role": "Level 2 Specialization",
			"pages": [
				{
					"text": "Welcome to Downtown! Clients here expect sharper focus. Pick a specialization track to define your freelance edge:",
					"choices": [
						{"label": "UX & Product Polish (-20 Energy | +2 Tech, +1 Comm)", "id": "UX Design"},
						{"label": "Growth & Conversion Copy (-20 Energy | +2 Biz, +1 Comm)", "id": "Growth Marketing"},
						{"label": "Full-Stack Store Systems (-20 Energy | +3 Tech)", "id": "Full-Stack Systems"},
						{"label": "Decide later", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "cancel":
					return
				if not GameState.spend_energy(20):
					return
				GameState.level2_flags["learned_specialty"] = true
				GameState.level2_flags["specialty_track"] = cid
				if cid == "UX Design":
					GameState.add_stat("technical_skill", 2)
					GameState.add_stat("communication", 1)
				elif cid == "Growth Marketing":
					GameState.add_stat("business_skill", 2)
					GameState.add_stat("communication", 1)
				else:
					GameState.add_stat("technical_skill", 3)
				GameState.add_reputation(1)
				AudioManager.play("skill_up")
				GameState.notify("Specialized in %s! (+1 Rep)" % cid, "skill")
				GameState.set_objective("Visit Alex's Boutique downtown or mentor Leo at Coworking.")
		})
	else:
		main.start_dialogue({
			"speaker": "Loft Laptop",
			"role": "Specialization: %s" % str(GameState.level2_flags.specialty_track),
			"pages": [
				{
					"text": "Keep sharpening your craft, or head out to meet clients and build reputation.",
					"choices": [
						{"label": "Deep-work study session (-20 Energy | +1 Tech, +1 Biz, +1 Disc)", "id": "study"},
						{"label": "Close laptop", "id": "close"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "study" and GameState.spend_energy(20):
					GameState.add_stat("technical_skill", 1)
					GameState.add_stat("business_skill", 1)
					GameState.add_stat("discipline", 1)
					AudioManager.play("skill_up")
					GameState.notify("+1 Tech, +1 Biz, +1 Discipline", "skill")
		})
