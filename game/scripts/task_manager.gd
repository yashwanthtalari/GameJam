extends Node

## Reusable data-driven multi-step NPC task manager connecting interior rooms, minigames, MarketSim, and XP rewards.

signal task_updated(task_id: String)

const TASKS := {
	"task_apex_prototype": {
		"id": "task_apex_prototype",
		"title": "Enterprise Prototype Demo",
		"assigned_npc": "Marcus",
		"location": "Apex Tower · Floor 2",
		"prereq": {"min_level": 1},
		"steps": [
			{"id": "talk_marcus", "npc": "marcus", "type": "talk", "desc": "Speak with Marcus (Manager, Apex Tower F2)"},
			{"id": "clara_design", "npc": "clara", "type": "minigame", "minigame": "pattern", "desc": "Meet Clara (Designer, F2) & complete Pattern Design Challenge"},
			{"id": "devon_logic", "npc": "devon", "type": "minigame", "minigame": "circuit", "desc": "Visit Devon (Developer, F2) & complete Circuit Logic Challenge"},
			{"id": "present_marcus", "npc": "marcus", "type": "minigame", "minigame": "alignment", "desc": "Return to Marcus (F2) & present the prototype"},
		],
		"rewards": {
			"xp": 120, "money": 180, "reputation": 3,
			"stats": {"technical_skill": 2, "communication": 2, "confidence": 1, "discipline": 1}
		},
	},
	"task_market_research": {
		"id": "task_market_research",
		"title": "Exchange Analyst Brief",
		"assigned_npc": "Arthur",
		"location": "Horizon Stock Exchange · Floor 1",
		"prereq": {"any_stage3": true},
		"steps": [
			{"id": "talk_arthur", "npc": "arthur", "type": "talk", "desc": "Speak with Arthur (Financial Advisor, Stock Exchange)"},
			{"id": "audit_memory", "npc": "market_terminal", "type": "minigame", "minigame": "memory", "desc": "Complete Market Pattern Audit & research 2 companies"},
			{"id": "trade_sim", "npc": "portfolio_terminal", "type": "trade", "desc": "Buy or sell at least 1 simulated share on Portfolio Dashboard"},
			{"id": "report_arthur", "npc": "arthur", "type": "talk", "desc": "Report your investment analysis back to Arthur"},
		],
		"rewards": {
			"xp": 110, "money": 120, "reputation": 2,
			"stats": {"business_skill": 2, "discipline": 1}
		},
	},
	"task_executive_pitch": {
		"id": "task_executive_pitch",
		"title": "Venture Expansion Contract",
		"assigned_npc": "Victor",
		"location": "Apex Tower · Floor 3",
		"prereq": {"min_level": 3, "min_rep": 12, "min_money": 350},
		"steps": [
			{"id": "talk_victor", "npc": "victor", "type": "talk", "desc": "Meet Victor (Venture Lead, Apex Tower F3)"},
			{"id": "logic_matrix", "npc": "victor_bench", "type": "minigame", "minigame": "sliding", "desc": "Solve the Systems Sliding Logic Matrix at Victor's Terminal"},
			{"id": "reaction_audit", "npc": "victor", "type": "minigame", "minigame": "reaction", "desc": "Pass Victor's Live Q&A Reaction Challenge"},
		],
		"rewards": {
			"xp": 220, "money": 400, "reputation": 5,
			"stats": {"business_skill": 3, "confidence": 2, "communication": 2}
		},
	},
}

func get_task_def(task_id: String) -> Dictionary:
	return TASKS.get(task_id, {})

func is_task_unlocked(task_id: String) -> bool:
	var def := get_task_def(task_id)
	if def.is_empty():
		return false
	return bool(GameState.meets_requirements(def.get("prereq", {}))["ok"])

func get_status(task_id: String) -> String:
	var st: Dictionary = GameState.tasks_state.get(task_id, {})
	return str(st.get("status", "available"))

func get_step_index(task_id: String) -> int:
	var st: Dictionary = GameState.tasks_state.get(task_id, {})
	return int(st.get("step", 0))

func get_current_step(task_id: String) -> Dictionary:
	var def := get_task_def(task_id)
	if def.is_empty():
		return {}
	var steps: Array = def["steps"]
	var idx := get_step_index(task_id)
	if idx < 0 or idx >= steps.size():
		return {}
	return steps[idx]

func is_step_ready(task_id: String, step_id: String) -> bool:
	if get_status(task_id) != "active":
		return false
	var step := get_current_step(task_id)
	return str(step.get("id", "")) == step_id

func start_task(task_id: String) -> bool:
	var def := get_task_def(task_id)
	if def.is_empty():
		return false
	if get_status(task_id) != "available":
		return false
	var check := GameState.meets_requirements(def.get("prereq", {}))
	if not bool(check["ok"]):
		GameState.notify(str(check["reason"]), "warn")
		return false
	# Start at step 1 when step 0 is the initial talk that grants the quest
	GameState.tasks_state[task_id] = {"status": "active", "step": 1}
	AudioManager.play("objective")
	var next_step := get_current_step(task_id)
	if not next_step.is_empty():
		GameState.set_objective(str(next_step["desc"]))
	GameState.notify("Mission Started: %s" % str(def["title"]), "info")
	GameState.save_progress()
	task_updated.emit(task_id)
	return true

func advance_step(task_id: String, bonus_cash: int = 0) -> bool:
	var def := get_task_def(task_id)
	if def.is_empty() or get_status(task_id) != "active":
		return false
	var steps: Array = def["steps"]
	var cur := get_step_index(task_id)
	var next_idx := cur + 1
	if next_idx >= steps.size():
		_complete_task(task_id, bonus_cash)
		return true
	GameState.tasks_state[task_id] = {"status": "active", "step": next_idx}
	var step_info: Dictionary = steps[next_idx]
	GameState.set_objective(str(step_info["desc"]))
	AudioManager.play("objective")
	GameState.notify("Step Complete! Next: %s" % str(step_info["desc"]), "info")
	GameState.save_progress()
	task_updated.emit(task_id)
	return true

func _complete_task(task_id: String, bonus_cash: int = 0) -> void:
	var def := get_task_def(task_id)
	var steps: Array = def["steps"]
	GameState.tasks_state[task_id] = {"status": "completed", "step": steps.size()}
	var rew: Dictionary = def.get("rewards", {})
	var cash := int(rew.get("money", 0)) + bonus_cash
	if cash > 0:
		GameState.add_money(cash)
	if rew.has("stats"):
		var st: Dictionary = rew["stats"]
		for sk in st.keys():
			GameState.add_stat(str(sk), int(st[sk]))
	if int(rew.get("reputation", 0)) > 0:
		GameState.add_reputation(int(rew["reputation"]))
	if int(rew.get("xp", 0)) > 0:
		GameState.add_xp(int(rew["xp"]))
	AudioManager.play("level_complete")
	GameState.notify("Mission Complete: %s! (+$%d, +%d XP)" % [str(def["title"]), cash, int(rew.get("xp", 0))], "skill")
	GameState.save_progress()
	task_updated.emit(task_id)

func get_tracker_line() -> String:
	for tid in TASKS.keys():
		if get_status(tid) == "active":
			var def := get_task_def(tid)
			var step := get_current_step(tid)
			if not step.is_empty():
				return "%s (%d/%d): %s" % [str(def["title"]), get_step_index(tid) + 1, (def["steps"] as Array).size(), str(step["desc"])]
	return ""
