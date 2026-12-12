extends "res://scripts/npc_character.gd"

## Data-driven interior NPC connecting building rooms, TaskManager mission chains, MinigameHub, and Stock Exchange advisory.

const BuildingRegistry := preload("res://scripts/building_registry.gd")

@export var npc_id := ""
@export var npc_role := "Specialist"
@export var assigned_building := ""
@export var assigned_floor := ""
@export var assigned_room := ""

func _ready() -> void:
	_apply_profile()
	super._ready()
	_refresh_badge()
	_tint_badge()

func configure(n_id: String) -> void:
	npc_id = n_id
	_apply_profile()
	if _visual and is_instance_valid(_visual):
		_visual.queue_free()
		_visual = null
		_anim_player = null
	_load_npc_model()
	_refresh_badge()
	_tint_badge()
	if player_inside and main:
		main.set_prompt(prompt)

func _apply_profile() -> void:
	var profile: Dictionary = BuildingRegistry.get_npc(npc_id)
	if not profile.is_empty():
		npc_display_name = str(profile.get("name", npc_display_name))
		npc_role = str(profile.get("role", npc_role))
		model_file = str(profile.get("model", model_file))
		assigned_building = str(profile.get("building", assigned_building))
		assigned_floor = str(profile.get("floor", assigned_floor))
		assigned_room = str(profile.get("room", assigned_room))
	prompt = "Press E to talk to %s" % npc_display_name

func _refresh_badge() -> void:
	if not label3d:
		return
	var marker := ""
	if _has_active_objective():
		marker = " [!]"
	elif _has_completed_chain():
		marker = " [✓]"
	label3d.text = "%s · %s%s" % [npc_display_name, npc_role, marker]

func _has_active_objective() -> bool:
	for tid in TaskManager.TASKS.keys():
		if not TaskManager.is_task_unlocked(tid):
			continue
		var st := TaskManager.get_status(tid)
		if st == "available":
			var steps: Array = TaskManager.TASKS[tid].get("steps", [])
			if not steps.is_empty() and str(steps[0].get("npc", "")) == npc_id:
				return true
		elif st == "active":
			var step := TaskManager.get_current_step(tid)
			if str(step.get("npc", "")) == npc_id:
				return true
	return false

func _has_completed_chain() -> bool:
	for tid in TaskManager.TASKS.keys():
		if TaskManager.get_status(tid) == "completed":
			for s in TaskManager.TASKS[tid].get("steps", []):
				if str(s.get("npc", "")) == npc_id:
					return true
	return false

func _do_interact() -> void:
	match npc_id:
		"elena":
			_talk_elena()
		"marcus":
			_talk_marcus()
		"clara":
			_talk_clara()
		"devon":
			_talk_devon()
		"victor":
			_talk_victor()
		"nadia":
			_talk_nadia()
		"arthur":
			_talk_arthur()
		_:
			main.start_dialogue({
				"speaker": npc_display_name,
				"role": "%s · %s" % [npc_role, assigned_room],
				"pages": ["Welcome to %s!" % assigned_room],
			})

# ---------------------------------------------------------------- Apex Tower

func _talk_elena() -> void:
	var floor3_chk := GameState.meets_requirements(BuildingRegistry.get_floor("apex_tower", "floor_3").get("req", {}))
	var f3_status: String = "[color=#72e098]Unlocked[/color]" if bool(floor3_chk["ok"]) else "[color=#ffd166]Locked (%s)[/color]" % str(floor3_chk["reason"])
	main.start_dialogue({
		"speaker": "Elena",
		"role": "Lobby Concierge · Apex Tower Floor 1",
		"pages": [
			"Welcome to Apex Tower! Use the elevator behind you to visit any unlocked floor.",
			{
				"text": "• Floor 2 (Product & Dev Studio): Marcus, Clara & Devon coordinate prototype sprints.\n• Floor 3 (Executive Venture Suite): %s\n• Rooftop Terrace: Open for skyline inspiration!" % f3_status,
				"choices": [
					{"id": "team", "label": "Ask about Product & Dev Team (Floor 2)"},
					{"id": "elev", "label": "Open Elevator Directory"},
					{"id": "close", "label": "Just exploring"},
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "team":
				GameState.add_xp(10)
				main.start_dialogue({
					"speaker": "Elena",
					"role": "Lobby Concierge",
					"pages": ["Take the elevator to Floor 2 and speak with Marcus first. He leads our multi-department prototype launches!"]
				})
			elif cid == "elev":
				main.open_building_menu("apex_tower")
	})

func _talk_marcus() -> void:
	var st := TaskManager.get_status("task_apex_prototype")
	var step := TaskManager.get_current_step("task_apex_prototype")
	var step_id := str(step.get("id", ""))
	if st == "available":
		main.start_dialogue({
			"speaker": "Marcus",
			"role": "Product Manager · Apex Tower Floor 2",
			"pages": [
				"We heard good things about your work downtown. Ready for a real cross-team build?",
				{
					"text": "Here is our launch pipeline:\n1. Align UI systems with Clara (Designer)\n2. Wire logic & circuits with Devon (Developer)\n3. Bring the completed build back to me for the Live Client Demo!",
					"choices": [
						{"id": "accept", "label": "Accept Assignment: Cross-Team Prototype"},
						{"id": "later", "label": "Maybe later"},
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "accept":
					TaskManager.start_task("task_apex_prototype")
					GameState.add_xp(15)
					play_emote("Victory")
					spawn_popup("Mission Started!", Color(0.55, 0.92, 1.0))
					main.start_dialogue({
						"speaker": "Marcus",
						"role": "Product Manager",
						"pages": ["Great! Head over to Clara right here on Floor 2 to tackle the UI Pattern Sprint first."]
					})
		})
	elif st == "active" and step_id == "present_marcus":
		main.start_dialogue({
			"speaker": "Marcus",
			"role": "Product Manager · Apex Tower Floor 2",
			"pages": [{
				"text": "Clara's patterns and Devon's circuit logic look sharp! Let's run the final Sliding Logic Prototype Matrix together before we sign off.",
				"choices": [
					{"id": "demo", "label": "Launch Prototype Presentation (Sliding Puzzle)"},
					{"id": "wait", "label": "Need a moment"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "demo":
					_run_step_minigame("task_apex_prototype", "present_marcus", "sliding", 2, "technical_skill", 25)
		})
	elif st == "active":
		main.start_dialogue({
			"speaker": "Marcus",
			"role": "Product Manager · Apex Tower Floor 2",
			"pages": ["Current milestone: [color=#ffd166]%s[/color]\nCoordinate with Clara and Devon on Floor 2, then bring it back to me!" % str(step.get("desc", ""))]
		})
	else:
		main.start_dialogue({
			"speaker": "Marcus",
			"role": "Product Manager · Apex Tower Floor 2",
			"pages": [{
				"text": "That Apex prototype launch put us on the map — Horizon Stock Exchange and Floor 3 Executive Venture leaders are paying attention now!",
				"choices": [
					{"id": "sprint", "label": "Run Bonus Logic Sprint (Minigame)"},
					{"id": "close", "label": "Catch up later"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "sprint":
					_run_practice_minigame("sliding", 2, "technical_skill", 20)
		})

func _talk_clara() -> void:
	if TaskManager.is_step_ready("task_apex_prototype", "clara_design"):
		main.start_dialogue({
			"speaker": "Clara",
			"role": "UI/UX Designer · Apex Tower Floor 2",
			"pages": [{
				"text": "Marcus sent you over? I've laid out the interface token sequence, but we need an exact pattern match before handing it to Devon.",
				"choices": [
					{"id": "start", "label": "Start Design Pattern Challenge"},
					{"id": "wait", "label": "Hold on"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "start":
					_run_step_minigame("task_apex_prototype", "clara_design", "pattern", 1, "communication", 15)
		})
	else:
		main.start_dialogue({
			"speaker": "Clara",
			"role": "UI/UX Designer · Apex Tower Floor 2",
			"pages": [{
				"text": "Good visual hierarchy turns complex tools into effortless habits. Want to warm up on a quick Design Pattern drill?",
				"choices": [
					{"id": "drill", "label": "Practice Pattern Recognition"},
					{"id": "close", "label": "Not right now"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "drill":
					_run_practice_minigame("pattern", 2, "communication", 15)
		})

func _talk_devon() -> void:
	if TaskManager.is_step_ready("task_apex_prototype", "devon_logic"):
		main.start_dialogue({
			"speaker": "Devon",
			"role": "Lead Developer · Apex Tower Floor 2",
			"pages": [{
				"text": "Clara's spec is locked in! Help me bridge the data bus on this circuit puzzle from IN to OUT so the prototype compiles cleanly.",
				"choices": [
					{"id": "start", "label": "Wire Circuit Connection Puzzle"},
					{"id": "wait", "label": "Back in a second"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "start":
					_run_step_minigame("task_apex_prototype", "devon_logic", "circuit", 1, "technical_skill", 15)
		})
	else:
		main.start_dialogue({
			"speaker": "Devon",
			"role": "Lead Developer · Apex Tower Floor 2",
			"pages": [{
				"text": "Clean data routing is everything in real-time apps. Want to test your logic on a Circuit Connection drill?",
				"choices": [
					{"id": "drill", "label": "Practice Circuit Connection"},
					{"id": "close", "label": "Catch you later"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "drill":
					_run_practice_minigame("circuit", 2, "technical_skill", 18)
		})

func _talk_victor() -> void:
	var st := TaskManager.get_status("task_executive_pitch")
	var step := TaskManager.get_current_step("task_executive_pitch")
	var step_id := str(step.get("id", ""))
	if st == "available":
		main.start_dialogue({
			"speaker": "Victor",
			"role": "Managing Director · Apex Executive Suite",
			"pages": [
				"Welcome to Floor 3. Only founders who prove consistent skill, capital, and reputation earn a seat in this boardroom.",
				{
					"text": "I'm evaluating two final tests for an Entrepreneurial Retainer Expansion: a Systems Matrix Audit and a Live Executive Q&A.",
					"choices": [
						{"id": "accept", "label": "Accept Executive Venture Evaluation"},
						{"id": "later", "label": "Prepare first"},
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "accept":
					TaskManager.start_task("task_executive_pitch")
					GameState.add_xp(20)
					play_emote("Victory")
					_talk_victor()
		})
	elif st == "active" and step_id == "logic_matrix":
		main.start_dialogue({
			"speaker": "Victor",
			"role": "Managing Director · Apex Executive Suite",
			"pages": [{
				"text": "Step 1 of our executive review: organize the Systems Matrix under pressure.",
				"choices": [
					{"id": "matrix", "label": "Solve Executive Matrix (Sliding Puzzle)"},
					{"id": "wait", "label": "Not yet"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "matrix":
					_run_step_minigame("task_executive_pitch", "logic_matrix", "sliding", 2, "business_skill", 30)
		})
	elif st == "active" and step_id == "reaction_audit":
		main.start_dialogue({
			"speaker": "Victor",
			"role": "Managing Director · Apex Executive Suite",
			"pages": [{
				"text": "Impressive systems discipline! Now handle rapid-fire investor objections in the Live Pitch Reaction check.",
				"choices": [
					{"id": "pitch", "label": "Start Live Investor Reaction Check"},
					{"id": "wait", "label": "Pause a moment"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "pitch":
					_run_step_minigame("task_executive_pitch", "reaction_audit", "reaction", 2, "confidence", 45)
		})
	else:
		main.start_dialogue({
			"speaker": "Victor",
			"role": "Managing Director · Apex Executive Suite",
			"pages": [{
				"text": "You've proven yourself an Entrepreneurial Stage leader across the entire city.",
				"choices": [
					{"id": "drill", "label": "Replay Reaction Speed Audit"},
					{"id": "done", "label": "Done"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "drill":
					_run_practice_minigame("reaction", 3, "confidence", 25)
		})

# ---------------------------------------------------------------- Horizon Stock Exchange

func _talk_nadia() -> void:
	main.start_dialogue({
		"speaker": "Nadia",
		"role": "Market Specialist · Horizon Stock Exchange",
		"pages": [
			"Welcome to Horizon Stock Exchange! Everything here runs on simulated seeded companies so you can learn investing mechanics risk-free.",
			{
				"text": "Tips for steady growth: check sector trends, run Research Audits to unlock deeper company insight, and diversify instead of putting all your cash in one ticker.",
				"choices": [
					{"id": "market", "label": "Open Simulated Stock Market Dashboard"},
					{"id": "learn", "label": "Ask about Diversification & P&L"},
					{"id": "close", "label": "Browse the Trading Floor"},
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "market":
				main.open_stock_exchange()
			elif cid == "learn":
				GameState.add_xp(10)
				GameState.add_stat("business_skill", 1)
				spawn_popup("+1 Biz +10 XP", Color(0.55, 0.92, 1.0))
				main.start_dialogue({
					"speaker": "Nadia",
					"role": "Market Specialist",
					"pages": ["Unrealized P&L compares current market value against your average buy price. Advance market ticks or run research assignments to spot momentum shifts!"]
				})
	})

func _talk_arthur() -> void:
	var st := TaskManager.get_status("task_market_research")
	var step := TaskManager.get_current_step("task_market_research")
	var step_id := str(step.get("id", ""))
	if st == "available":
		main.start_dialogue({
			"speaker": "Arthur",
			"role": "Financial Advisor · Horizon Stock Exchange",
			"pages": [
				"Good timing! Before trading capital blindly, disciplined investors audit company memory sheets and fundamentals first.",
				{
					"text": "Ready to complete a guided Financial Research & Portfolio Exercise?",
					"choices": [
						{"id": "accept", "label": "Start Market Research Assignment"},
						{"id": "later", "label": "Explore first"},
					]
				}
			],
			"on_choice": func(cid: String):
				if cid == "accept":
					TaskManager.start_task("task_market_research")
					GameState.add_xp(15)
					play_emote("Victory")
					_talk_arthur()
		})
	elif st == "active" and step_id == "audit_memory":
		main.start_dialogue({
			"speaker": "Arthur",
			"role": "Financial Advisor",
			"pages": [{
				"text": "First exercise: pass our Earnings & Ticker Memory Audit to sharpen pattern recall across sectors.",
				"choices": [
					{"id": "audit", "label": "Start Ticker Memory Audit"},
					{"id": "later", "label": "Later"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "audit":
					_run_step_minigame("task_market_research", "audit_memory", "memory", 2, "business_skill", 20)
		})
	elif st == "active" and step_id == "trade_sim":
		if not GameState.portfolio.is_empty():
			TaskManager.advance_step("task_market_research")
			_talk_arthur()
			return
		main.start_dialogue({
			"speaker": "Arthur",
			"role": "Financial Advisor",
			"pages": [{
				"text": "Audit complete! Now use any Trading Terminal on this floor to Research a company and Buy or Sell simulated shares.",
				"choices": [
					{"id": "open", "label": "Open Stock Exchange Terminal"},
					{"id": "later", "label": "Will do"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "open":
					main.open_stock_exchange()
		})
	elif st == "active" and step_id == "report_arthur":
		TaskManager.advance_step("task_market_research", 30)
		play_emote("Victory")
		spawn_popup("Advisor Certified! +$150", Color(0.55, 0.96, 0.65))
		main.start_dialogue({
			"speaker": "Arthur",
			"role": "Financial Advisor",
			"pages": [
				"Excellent work! You combined research, risk awareness, and portfolio execution cleanly. Your Business & XP just surged — Apex Tower Floor 3 leaders take notice of numbers like these!"
			]
		})
	else:
		main.start_dialogue({
			"speaker": "Arthur",
			"role": "Financial Advisor",
			"pages": [{
				"text": "Keep tracking company cycles and your portfolio P&L as your ventures expand!",
				"choices": [
					{"id": "open", "label": "Open Stock Exchange Dashboard"},
					{"id": "drill", "label": "Practice Ticker Memory Drill"},
					{"id": "close", "label": "Goodbye"},
				]
			}],
			"on_choice": func(cid: String):
				if cid == "open":
					main.open_stock_exchange()
				elif cid == "drill":
					_run_practice_minigame("memory", 2, "business_skill", 18)
		})

# ---------------------------------------------------------------- Shared Minigame Hooks

func _run_step_minigame(task_id: String, _step_id: String, game_id: String, difficulty: int, stat_key: String, xp_reward: int) -> void:
	main.run_challenge_minigame({
		"game_id": game_id,
		"difficulty": difficulty,
		"on_complete": func(score: int, accuracy: float):
			if score > 0:
				var bonus := int(round(accuracy * 35.0))
				GameState.add_stat(stat_key, 1)
				GameState.add_xp(xp_reward)
				TaskManager.advance_step(task_id, bonus)
				play_emote("Victory")
				spawn_popup("+%d XP · Step Complete!" % xp_reward, Color(0.55, 0.96, 0.65))
			else:
				GameState.add_xp(5)
				spawn_popup("Keep practicing (+5 XP)", Color(1.0, 0.85, 0.45))
			_refresh_badge()
			_tint_badge()
	})

func _run_practice_minigame(game_id: String, difficulty: int, stat_key: String, xp_reward: int) -> void:
	main.run_challenge_minigame({
		"game_id": game_id,
		"difficulty": difficulty,
		"on_complete": func(score: int, accuracy: float):
			if score > 0:
				GameState.add_xp(xp_reward)
				if accuracy >= 0.75:
					GameState.add_stat(stat_key, 1)
				var cash := 20 + int(round(accuracy * 25.0))
				GameState.add_money(cash)
				play_emote("Victory")
				spawn_popup("+$%d · +%d XP" % [cash, xp_reward], Color(0.55, 0.96, 0.65))
			else:
				GameState.add_xp(5)
				spawn_popup("+5 XP", Color(1.0, 0.85, 0.45))
	})
