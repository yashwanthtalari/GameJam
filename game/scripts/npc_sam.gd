extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to talk to Sam (neighbor)"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.did_practice_task:
		main.set_prompt("Sam: 'Hey! You look busy. Catch you later.' (build confidence first)")
		return
	if not GameState.flags.met_helper_npc:
		GameState.flags.met_helper_npc = true
		GameState.add_stat("communication", 1)
		GameState.remember("sam", "met", true)
		main.set_prompt("Sam: 'I'm struggling to get my small shop online.' (Press E again to help)")
		GameState.objective = "Help Sam with a small problem."
		return
	if not GameState.flags.helped_npc:
		GameState.flags.helped_npc = true
		GameState.add_stat("communication", 2)
		GameState.add_stat("confidence", 1)
		GameState.remember("sam", "helped", true)
		GameState.remember("sam", "trust", 2)
		GameState.objective = "Build a simple prototype at the coworking desk."
		label3d.text = "Sam trusts you now"
		main.set_prompt("You helped Sam. Sam: 'You're legit. I know people at the coworking space.'")
	else:
		if GameState.flags.got_intro:
			main.set_prompt("Sam: 'Maya at coworking is expecting you. Go show her!'")
		else:
			main.set_prompt("Sam: 'Build that prototype. I'll connect you with Maya.'")
