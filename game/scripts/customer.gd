extends "res://scripts/npc_character.gd"

## Level 1 First Customer: Cafe Owner at the Corner Cafe.

func _ready() -> void:
	model_file = "Chef_Female.glb"
	npc_display_name = "Cafe Owner"
	prompt = "Press E to talk to Cafe Owner"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	if GameState.flags.first_customer:
		label3d.text = "Cafe Owner [✓ Paid]"
	elif GameState.flags.got_intro:
		label3d.text = "Cafe Owner [!]"
	else:
		label3d.text = "Cafe Owner"

func _do_interact() -> void:
	if not GameState.flags.got_intro:
		main.start_dialogue({
			"speaker": "Cafe Owner",
			"role": "Corner Cafe",
			"pages": ["Busy morning rush! Do we know each other? Talk to Maya at the Coworking Space if you're looking to collaborate."]
		})
		return

	if not GameState.flags.first_customer:
		var can_upsell: bool = int(GameState.stats.business_skill) >= 2 or int(GameState.stats.communication) >= 3
		main.start_dialogue({
			"speaker": "Cafe Owner",
			"role": "Corner Cafe",
			"trust_text": "Referred by Maya",
			"pages": [
				"Oh, you're the builder Maya sent over! She says you helped Sam's shop too.",
				{
					"text": "I really just need a clean one-page site for our daily specials and hours. What are we talking?",
					"choices": [
						{"label": "Keep it simple: $50 flat, delivered today (-15 Energy | +$50, +2 Biz, +2 Conf)", "id": "deal_50"},
						{"label": "Offer specials + photo gallery + QR menu for $75 (-20 Energy | +$75, +3 Biz, +2 Conf)" if can_upsell else "Offer $75 bundle (Requires Biz >= 2 or Comm >= 3)", "id": "deal_75", "disabled": not can_upsell},
						{"label": "Think about it first", "id": "cancel"}
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "cancel":
					return
				var energy_cost := 20 if cid == "deal_75" else 15
				if not GameState.spend_energy(energy_cost):
					return
				var payout := 75 if cid == "deal_75" else 50
				GameState.set_flag("first_customer", true)
				GameState.add_money(payout)
				GameState.add_stat("business_skill", 3 if cid == "deal_75" else 2)
				GameState.add_stat("confidence", 2)
				GameState.add_stat("communication", 1)
				GameState.add_reputation(2)
				play_emote("Victory")
				spawn_popup("+$%d! +2 Rep" % payout, Color(0.98, 0.83, 0.44))
				GameState.set_objective("Return to your Apartment Doorway mat to reflect on your breakthrough (E).")
		})
	else:
		main.start_dialogue({
			"speaker": "Cafe Owner",
			"role": "Corner Cafe",
			"pages": ["Customers are already scanning the QR menu! Head back to your Apartment Doorway to wrap up Level 1."]
		})
