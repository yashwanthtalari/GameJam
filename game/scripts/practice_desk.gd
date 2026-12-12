extends "res://scripts/interactable.gd"

## Practice Desk: build a tiny page in Level 1 to gain confidence & discipline.

func _ready() -> void:
	prompt = "Press E to use Practice Desk"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.flags.did_practice_task:
		label3d.text = "Practice Desk [✓]"
	elif GameState.flags.learned_skill:
		label3d.text = "Practice Desk [!]"
	else:
		label3d.text = "Practice Desk"

func _do_interact() -> void:
	if not GameState.flags.learned_skill:
		main.start_dialogue({
			"speaker": "Practice Desk",
			"role": "Apartment Workspace",
			"pages": ["You sit down, then realize you haven't picked up a starter skill yet. Check your Laptop first!"]
		})
		return

	if not GameState.flags.did_practice_task:
		main.start_dialogue({
			"speaker": "Practice Desk",
			"role": "First Mini-Project",
			"pages": [
				"Your notes are messy, but they're yours. This is the awkward part - actually making something.",
				{
					"text": "Pick a tiny practice project. It doesn't have to be impressive. It just has to be real.",
					"choices": [
						{"label": "Make a simple bakery flyer page (-15 Energy | +1 Tech, +2 Conf, +1 Disc)", "id": "bakery"},
						{"label": "Make a personal 'I'm available' card (-15 Energy | +1 Tech, +2 Conf, +1 Disc)", "id": "portfolio"},
						{"label": "Not right now", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "cancel":
					return
				if not GameState.spend_energy(15):
					return
				main.run_work_minigame({
					"title": "BUILD TINY PAGE",
					"subtitle": "Align layout blocks cleanly for +1 extra Confidence!",
					"on_complete": func(perfect_hits: int, _score: int):
						GameState.set_flag("did_practice_task", true)
						GameState.add_stat("technical_skill", 1)
						GameState.add_stat("confidence", 2)
						GameState.add_stat("discipline", 1)
						var bonus := 1 if perfect_hits >= 3 else 0
						if bonus > 0:
							GameState.add_stat("confidence", bonus)
						AudioManager.play("skill_up")
						spawn_popup("+%d Conf!" % (2 + bonus), Color(0.55, 0.88, 1.0))
						GameState.notify("Tiny page shipped! +%d Confidence" % (2 + bonus), "skill")
						GameState.set_objective("Step outside onto the street and talk to Sam (your neighbor).")
				})
		})
	else:
		main.start_dialogue({
			"speaker": "Practice Desk",
			"role": "Apartment Workspace",
			"pages": ["Your first demo page looks crisp. Step outside and talk to real people in the neighborhood!"]
		})
