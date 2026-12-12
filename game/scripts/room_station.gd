extends "res://scripts/interactable.gd"

## Interactive workstation / terminal / research desk placed inside building interiors.

@export var station_id := "design_station"

const STATION_DEFS := {
	"design_station": {
		"title": "UI Design Workstation",
		"game_id": "pattern",
		"difficulty": 1,
		"stat": "communication",
		"task_id": "task_apex_prototype",
		"step_id": "clara_design",
		"xp": 18,
	},
	"circuit_bench": {
		"title": "Circuit Routing Workbench",
		"game_id": "circuit",
		"difficulty": 1,
		"stat": "technical_skill",
		"task_id": "task_apex_prototype",
		"step_id": "devon_logic",
		"xp": 18,
	},
	"sliding_terminal": {
		"title": "Executive Systems Terminal",
		"game_id": "sliding",
		"difficulty": 2,
		"stat": "business_skill",
		"task_id": "task_executive_pitch",
		"step_id": "logic_matrix",
		"xp": 24,
	},
	"market_terminal": {
		"title": "Horizon Trading Terminal",
		"open_market": true,
	},
	"portfolio_terminal": {
		"title": "Company Research Terminal",
		"open_market": true,
	},
	"pattern_practice": {
		"title": "Lookbook Pattern Lab",
		"game_id": "pattern",
		"difficulty": 2,
		"stat": "communication",
		"xp": 16,
	},
	"circuit_practice": {
		"title": "Hardware Circuit Bench",
		"game_id": "circuit",
		"difficulty": 2,
		"stat": "technical_skill",
		"xp": 18,
	},
	"reaction_practice": {
		"title": "Speed QA Terminal",
		"game_id": "reaction",
		"difficulty": 2,
		"stat": "confidence",
		"xp": 16,
	},
}

func _ready() -> void:
	badge_visible_distance = 5.8
	_sync_station_meta()
	super._ready()
	_refresh_badge()
	_tint_badge()

func configure(s_id: String) -> void:
	station_id = s_id
	_sync_station_meta()
	_refresh_badge()
	_tint_badge()
	if player_inside and main:
		main.set_prompt(prompt)

func _sync_station_meta() -> void:
	var cfg: Dictionary = STATION_DEFS.get(station_id, {})
	prompt = "Press E to use %s" % str(cfg.get("title", "Station"))

func _refresh_badge() -> void:
	if not label3d:
		return
	var cfg: Dictionary = STATION_DEFS.get(station_id, {})
	var title := str(cfg.get("title", "Workstation"))
	var tid := str(cfg.get("task_id", ""))
	var sid := str(cfg.get("step_id", ""))
	if tid != "" and TaskManager.is_step_ready(tid, sid):
		label3d.text = "%s [!]" % title
	else:
		label3d.text = title

func _do_interact() -> void:
	var cfg: Dictionary = STATION_DEFS.get(station_id, {})
	if bool(cfg.get("open_market", false)):
		if main and main.has_method("open_stock_exchange"):
			main.open_stock_exchange()
		return
	var game_id := str(cfg.get("game_id", "pattern"))
	var diff := int(cfg.get("difficulty", 1))
	var stat_key := str(cfg.get("stat", "technical_skill"))
	var tid := str(cfg.get("task_id", ""))
	var sid := str(cfg.get("step_id", ""))
	var xp := int(cfg.get("xp", 15))
	main.run_challenge_minigame({
		"game_id": game_id,
		"difficulty": diff,
		"on_complete": func(score: int, accuracy: float):
			if score > 0:
				GameState.add_xp(xp)
				if tid != "" and TaskManager.is_step_ready(tid, sid):
					GameState.add_stat(stat_key, 1)
					TaskManager.advance_step(tid, int(round(accuracy * 25.0)))
					spawn_popup("+%d XP · Mission Step!" % xp, Color(0.55, 0.96, 0.65))
				else:
					var cash := 15 + int(round(accuracy * 20.0))
					GameState.add_money(cash)
					if accuracy >= 0.8:
						GameState.add_stat(stat_key, 1)
					spawn_popup("+$%d · +%d XP" % [cash, xp], Color(0.55, 0.92, 1.0))
			else:
				GameState.add_xp(5)
				spawn_popup("+5 XP", Color(1.0, 0.85, 0.45))
			_refresh_badge()
			_tint_badge()
	})
