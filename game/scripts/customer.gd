extends "res://scripts/interactable.gd"

func _ready() -> void:
	prompt = "Press E to pitch your service"
	super._ready()

func _do_interact() -> void:
	if not GameState.flags.got_intro:
		main.set_prompt("Owner: 'Do we know each other? Maybe get an intro first.'")
		return
	if not GameState.flags.first_customer:
		GameState.flags.first_customer = true
		GameState.money += 50
		GameState.add_stat("business_skill", 2)
		GameState.add_stat("confidence", 2)
		GameState.add_stat("communication", 1)
		GameState.objective = "Return to Sam. Your network is waiting."
		label3d.text = "First customer! +$50"
		main.set_prompt("Owner: 'Deal! $50 for a simple shop page.' Return to Sam.")
	else:
		main.set_prompt("Owner: 'Looking forward to the page!'")
