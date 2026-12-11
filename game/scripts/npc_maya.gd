extends "res://scripts/npc_character.gd"

## Maya (Community Lead at Coworking Space in Level 1 & Level 2).

func _ready() -> void:
	model_file = "Casual_Female.glb"
	npc_display_name = "Maya"
	prompt = "Press E to talk to Maya"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.current_level == 1:
		if GameState.flags.got_intro:
			label3d.text = "Maya [✓]"
		elif GameState.flags.built_prototype:
			label3d.text = "Maya [!]"
		else:
			label3d.text = "Maya (Community Lead)"
	else:
		label3d.text = "Maya (Coworking Lead)"

func _do_interact() -> void:
	if GameState.current_level == 2:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Downtown Coworking Lead",
			"pages": [
				"Welcome to the Downtown Coworking Hub! Look for Leo nearby—they're trying to ship their first prototype just like you were a few days ago.",
				"Also, once your Reputation hits 5+, Priya over at the Tech Hub takes pitch meetings for real studio retainers."
			]
		})
		return

	if not GameState.flags.built_prototype:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": [
				"Welcome to the Coworking Space! Love the energy, though I only connect builders after they have a working prototype to show. Use the Prototype Desk nearby once you've talked to folks outside."
			]
		})
		return

	if not GameState.flags.got_intro:
		var sam_helped := GameState.remembers("sam", "helped")
		var sam_trust := int(GameState.get_memory("sam", "trust", 0))
		if sam_helped and sam_trust >= 2:
			main.start_dialogue({
				"speaker": "Maya",
				"role": "Community Lead",
				"trust_text": "Referral: Sam (Trusted)",
				"pages": [
					"Oh, nice Shop Page kit! Sam actually texted me earlier saying you rescued his shop's mobile page without charging him a dime.",
					{
						"text": "Because Sam vouched for your character—not just your code—how do you want to frame this for the Cafe Owner next door?",
						"choices": [
							{"label": "Pitch it as a quick, friendly menu & hours page (+1 Biz, +1 Comm)", "id": "pitch_friendly"},
							{"label": "Pitch it as a full digital storefront kit (+2 Biz)", "id": "pitch_bold"}
						]
					}
				],
				"on_choice": func(cid: String):
					GameState.set_flag("demoed_product", true)
					GameState.set_flag("got_intro", true)
					GameState.remember("maya", "saw_demo", true)
					GameState.remember("maya", "intro_given", true)
					GameState.add_reputation(2)
					if cid == "pitch_friendly":
						GameState.add_stat("business_skill", 1)
						GameState.add_stat("communication", 1)
						GameState.remember("maya", "pitch_style", "friendly")
					else:
						GameState.add_stat("business_skill", 2)
						GameState.remember("maya", "pitch_style", "bold")
					play_emote("Victory")
					AudioManager.play("trust")
					GameState.notify("Maya introduced you to the Cafe Owner!", "skill")
					GameState.set_objective("Walk to the Corner Cafe and pitch the Cafe Owner (E).")
			})
		else:
			main.start_dialogue({
				"speaker": "Maya",
				"role": "Community Lead",
				"pages": [
					"Your prototype looks solid, though nobody in our neighborhood knows you yet. Help Sam down the street first—trust opens doors faster than cold pitches!"
				]
			})
	else:
		main.start_dialogue({
			"speaker": "Maya",
			"role": "Community Lead",
			"pages": ["The Cafe Owner is expecting you over at the Corner Cafe! Go make your pitch."]
		})
