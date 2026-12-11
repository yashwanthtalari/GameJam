extends "res://scripts/npc_character.gd"

## Maya (Community Lead). Level 1: unlocks prototype step after Sam trust, then points to opportunity.

func _ready() -> void:
	model_file = "Casual_Female.glb"
	npc_display_name = "Maya"
	prompt = "Press E to talk to Maya"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		if GameState.flags.first_customer:
			label3d.text = "Maya (mentor)"
		elif GameState.flags.met_maya:
			label3d.text = "Maya (connected)"
		elif GameState.flags.helped_npc:
			label3d.text = "Maya [!]"
		else:
			label3d.text = "Maya (Community Lead)"
	else:
		label3d.text = "Maya (Coworking Lead)"

func _do_interact() -> void:
	if GameState.current_level == 2:
		_do_level2()
		return

	# Before helping Sam / no real problem context.
	if not GameState.flags.helped_npc:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": [
				"Hey, welcome to the Coworking Space. I like the energy.",
				"But I only connect people to real opportunities when I've seen them help someone for real.",
				"Go talk to people in the neighborhood first. Sam near the shops could use a hand."
			]
		})
		GameState.notify("Maya wants proof of real help before opening doors.", "info")
		return

	# Helped Sam, but hasn't met/unlocked with Maya yet.
	if not GameState.flags.met_maya:
		var trust := int(GameState.get_memory("sam", "trust", 0))
		GameState.set_flag("met_maya", true)
		GameState.remember("maya", "met", true)
		GameState.remember("maya", "saw_sam_trust", trust >= 2)
		AudioManager.play("trust")
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"trust_text": "Sam trust: %d/3" % trust,
			"pages": [
				"Sam mentioned you actually helped with his broken mobile order form. That matters around here.",
				"People don't need big talk - they need someone who shows up.",
				"Use the Prototype Desk here. Build a small Shop Page kit based on what Sam needed. Then go show it to him."
			]
		})
		GameState.set_objective("Build your prototype at the Coworking Prototype Desk.")
		return

	# Met Maya, prototype not built yet.
	if not GameState.flags.built_prototype:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": [
				"The Prototype Desk is ready for you.",
				"Build something small and useful. A real problem you already understand is the best starting point."
			]
		})
		GameState.set_objective("Build your prototype at the Coworking Prototype Desk.")
		return

	# Prototype built, not demoed to Sam yet.
	if not GameState.flags.demoed_product:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": [
				"Nice - you built it. But don't stop at building.",
				"Go show Sam. A prototype only becomes an opportunity when someone real sees the value."
			]
		})
		GameState.set_objective("Show your prototype to Sam (demonstrate it).")
		return

	# Demoed to Sam / opportunity unlocked.
	if not GameState.flags.first_customer:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": [
				"Sam vouched for you. That trust opened a door.",
				"The Cafe Owner nearby needs a simple page. Be clear, be honest, and show what you can do."
			]
		})
		GameState.set_objective("Talk to the Cafe Owner and pitch your service.")
		return

	main.start_dialogue({
		"speaker": "Maya",
		"role": "Community Lead",
		"pages": [
			"You earned this. Small skill, real help, real trust - that's how momentum starts."
		]
	})

func _do_level2() -> void:
	main.start_dialogue({
		"speaker": "Maya",
		"role": "Downtown Coworking Lead",
		"pages": [
			"Welcome to the Downtown Coworking Hub.",
			"Look for Leo nearby - they're trying to ship their first prototype, just like you once were.",
			"Once your Reputation hits 5+, Priya at the Tech Hub takes real pitch meetings."
		]
	})
