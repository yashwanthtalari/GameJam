extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to talk to Maya (community lead)"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.built_prototype:
		main.set_prompt("Maya: 'Cool energy. Come back when you have something to show.'")
		return
	if not GameState.flags.demoed_product:
		GameState.flags.demoed_product = true
		GameState.add_stat("communication", 1)
		GameState.add_stat("business_skill", 1)
		GameState.remember("maya", "saw_demo", true)
		main.set_prompt("Maya: 'Nice! Sam told me you helped them.' (Press E)")
		return
	# intro depends on Sam relationship
	if not GameState.flags.got_intro:
		if GameState.remembers("sam", "helped") and GameState.npc_memory["sam"].get("trust", 0) >= 2:
			GameState.flags.got_intro = true
			GameState.add_stat("business_skill", 1)
			GameState.remember("maya", "intro_given", true)
			GameState.objective = "Meet the first customer at the cafe table (E)."
			label3d.text = "Maya connected you"
			main.set_prompt("Maya: 'Because Sam vouched for you, I'll intro you to a cafe owner who needs a page.'")
		else:
			main.set_prompt("Maya: 'I only refer people my network trusts. Help others first.'")
		return
	main.set_prompt("Maya: 'Go talk to the cafe owner - they're ready to pay for a simple page.'")
