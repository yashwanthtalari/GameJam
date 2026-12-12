extends "res://scripts/npc_character.gd"

## Level 2 Finale NPC: Priya, Studio Lead at the Downtown Tech Hub.

func _ready() -> void:
	model_file = "Casual2_Female.glb"
	npc_display_name = "Priya"
	prompt = "Press E to talk to Priya (Tech Hub)"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.level2_flags.landed_retainer:
		label3d.text = "Priya [✓ Partner]"
	elif GameState.reputation >= 5 and GameState.level2_flags.helped_alex:
		label3d.text = "Priya [! Ready]"
	else:
		label3d.text = "Priya (Tech Hub)"

func _do_interact() -> void:
	if GameState.level2_flags.landed_retainer:
		main.start_dialogue({
			"speaker": "Priya",
			"role": "Tech Hub Studio Lead",
			"pages": ["Welcome aboard! Head back to your Loft Doorway mat whenever you're ready to wrap up Level 2."]
		})
		return

	var has_rep: bool = GameState.reputation >= 5
	var has_alex: bool = bool(GameState.level2_flags.helped_alex)
	if not has_rep or not has_alex:
		var needs: Array[String] = []
		if not has_alex:
			needs.append("upgrade Alex's Boutique")
		if not has_rep:
			needs.append("reach Reputation 5+ (currently %d/5 — help Leo, Alex, or complete a Gig)" % GameState.reputation)
		main.start_dialogue({
			"speaker": "Priya",
			"role": "Tech Hub Studio Lead",
			"pages": [
				"I run our product studio here at the Tech Hub. We're looking for a dependable partner for a $250 monthly retainer.",
				"Before I sign off, I want proof both in craft and community trust. Still needed: " + " and ".join(needs) + "."
			]
		})
		return

	var track := str(GameState.level2_flags.specialty_track)
	var mentor_bonus := 50 if GameState.level2_flags.mentored_leo else 0
	var total_pay := 250 + mentor_bonus
	main.start_dialogue({
		"speaker": "Priya",
		"role": "Tech Hub Studio Lead",
		"trust_text": "Reputation: %d" % GameState.reputation,
		"pages": [
			"Alex raved about your Boutique overhaul" + ("—and Leo told me how patiently you mentored him at Coworking!" if GameState.level2_flags.mentored_leo else ".") + " Your %s work is exactly what our studio needs." % (track if track != "" else "product"),
			{
				"text": "Ready to sign the $%d Studio Retainer and step into your next chapter?" % total_pay,
				"choices": [
					{"label": "Accept the $%d Studio Retainer (-25 Energy | +$%d, +3 Rep, +2 Biz)" % [total_pay, total_pay], "id": "sign"},
					{"label": "Finish a few more things first", "id": "wait"}
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "sign" and GameState.spend_energy(25):
				GameState.set_l2_flag("pitched_priya", true)
				GameState.set_l2_flag("landed_retainer", true)
				GameState.add_money(total_pay)
				GameState.add_stat("business_skill", 2)
				GameState.add_stat("confidence", 2)
				GameState.add_reputation(3)
				play_emote("Victory")
				spawn_popup("+$%d Retainer!" % total_pay, Color(0.98, 0.83, 0.44))
				GameState.set_objective("Return to your Loft Doorway mat to celebrate Level 2 (E)!")
	})
