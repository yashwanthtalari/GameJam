extends Node

## Global game state for ONE MORE DAY (Stages 1-4, XP/Leveling, Multi-day, NPC memory, Unlocks, Portfolio, Minigame Bests).

signal state_changed
signal toast_requested(message: String, kind: String)
signal level_requested(level_num: int)
signal player_leveled_up(new_level: int)
## Fired when an NPC's trust increases — main.gd turns this into a thank-you celebration.
signal trust_gained(npc_id: String, old_val: int, new_val: int)
## Any system can ask the player character to emote (minigames, events, celebrations).
signal player_emote_requested(anim_name: String)

var stats := {
	"technical_skill": 0,
	"business_skill": 0,
	"communication": 0,
	"confidence": 0,
	"discipline": 0,
	"health": 10,
}
var money := 0
var reputation := 0
var xp := 0
var player_level := 1
var day := 1
var energy := 100
var max_energy := 100
var current_level := 1
var current_stage := 1
var current_building := ""
var current_floor := ""
var ui_blocking := false

var run_mode := "story"
var run_active := false
var run_elapsed := 0.0
var run_finished := false
var run_rank := ""
var run_splits: Dictionary = {}
var personal_best := -1.0
var best_splits: Dictionary = {}
var last_run_time := -1.0

var master_vol := 1.0
var music_vol := 0.85
var sfx_vol := 0.9
var mouse_sensitivity := 0.0028
var fullscreen := false
var has_saved_progress := false

const SPEEDRUN_RANKS := {
	"S": 600.0,
	"A": 780.0,
	"B": 1020.0,
}
const SAVE_PATH := "user://save_data.cfg"

var objective := "Wake up in your apartment. Check your laptop to learn a small web skill."

var flags := {
	"learned_skill": false,
	"did_practice_task": false,
	"met_helper_npc": false,
	"helped_npc": false,
	"met_maya": false,
	"built_prototype": false,
	"demoed_product": false,
	"got_intro": false,
	"first_customer": false,
	"level_complete": false,
}

var level2_flags := {
	"learned_specialty": false,
	"specialty_track": "",
	"daily_gig_done": false,
	"met_alex": false,
	"helped_alex": false,
	"mentored_leo": false,
	"pitched_priya": false,
	"landed_retainer": false,
	"bought_coffee_today": false,
	"level2_complete": false,
	"rooftop_panorama": false,
	"stage3_unlocked": false,
	"stage4_unlocked": false,
}

var completed_jobs: Array[String] = []
var npc_memory := {}
var minigame_bests := {} # game_id -> {"score": int, "best_accuracy": float}
var tasks_state := {} # task_id -> {"status": "available|active|completed", "step": int}
var portfolio := {} # ticker -> {"shares": int, "avg_cost": float}
var researched_tickers: Array[String] = []
var market_tick := 0

func _ready() -> void:
	load_save()
	apply_audio_and_display_settings()

func apply_audio_and_display_settings() -> void:
	AudioManager.set_bus_volume("Master", master_vol)
	AudioManager.set_bus_volume("Music", music_vol)
	AudioManager.set_bus_volume("SFX", sfx_vol)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)

func xp_for_next_level(lvl: int = -1) -> int:
	var target := player_level if lvl < 0 else lvl
	return 100 + (target - 1) * 80

func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	xp += amount
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		player_level += 1
		AudioManager.play("level_complete")
		toast_requested.emit("LEVEL UP! You reached Level %d!" % player_level, "skill")
		player_leveled_up.emit(player_level)
	_evaluate_stage_unlocks()
	state_changed.emit()

func _evaluate_stage_unlocks() -> void:
	if current_level >= 2 and current_stage < 2:
		current_stage = 2
	if (player_level >= 2 or reputation >= 6) and not bool(level2_flags.get("stage3_unlocked", false)):
		level2_flags["stage3_unlocked"] = true
		if current_stage < 3:
			current_stage = 3
		toast_requested.emit("UNLOCKED Stage 3: Business District (Apex Tower F2 & Stock Exchange)!", "trust")
	if (player_level >= 3 and reputation >= 12 and money >= 350) and not bool(level2_flags.get("stage4_unlocked", false)):
		level2_flags["stage4_unlocked"] = true
		if current_stage < 4:
			current_stage = 4
		toast_requested.emit("UNLOCKED Stage 4: Entrepreneurial Expansion (Apex Executive Suite F3)!", "trust")

func get_stage_name() -> String:
	match current_stage:
		1: return "Stage 1: Small Beginnings"
		2: return "Stage 2: Growing Opportunities"
		3: return "Stage 3: Business District"
		_: return "Stage 4: Entrepreneurial Expansion"

func meets_requirements(req: Dictionary) -> Dictionary:
	var reasons: Array[String] = []
	if req.has("min_level") and player_level < int(req["min_level"]):
		reasons.append("Player Level %d (currently %d)" % [int(req["min_level"]), player_level])
	if req.has("min_rep") and reputation < int(req["min_rep"]):
		reasons.append("Reputation %d (currently %d)" % [int(req["min_rep"]), reputation])
	if req.has("min_money") and money < int(req["min_money"]):
		reasons.append("Wallet $%d (currently $%d)" % [int(req["min_money"]), money])
	if req.has("min_stats"):
		var ms: Dictionary = req["min_stats"]
		for sk in ms.keys():
			if int(stats.get(sk, 0)) < int(ms[sk]):
				reasons.append("%s %d (currently %d)" % [str(sk).capitalize(), int(ms[sk]), int(stats.get(sk, 0))])
	if req.has("required_tasks"):
		for tid in req["required_tasks"]:
			var st: Dictionary = tasks_state.get(str(tid), {})
			if str(st.get("status", "")) != "completed":
				reasons.append("Complete task: %s" % str(tid))
	if req.has("any_stage3") and bool(req["any_stage3"]):
		if player_level < 2 and reputation < 6 and not bool(level2_flags.get("stage3_unlocked", false)):
			reasons.append("Reach Level 2 or Reputation 6 (currently Lv.%d, Rep %d)" % [player_level, reputation])
	if reasons.is_empty():
		return {"ok": true, "reason": ""}
	return {"ok": false, "reason": "Requires: " + ", ".join(reasons)}

func add_stat(stat_name: String, amount: int) -> void:
	if stats.has(stat_name):
		stats[stat_name] = max(0, stats[stat_name] + amount)
		if amount > 0:
			add_xp(amount * 15)
		state_changed.emit()

func add_money(amount: int) -> void:
	money = max(0, money + amount)
	if amount > 0:
		AudioManager.play("money")
		toast_requested.emit("+$%d earned" % amount, "money")
	_evaluate_stage_unlocks()
	state_changed.emit()

func add_reputation(amount: int) -> void:
	reputation = max(0, reputation + amount)
	if amount > 0:
		add_xp(amount * 18)
	_evaluate_stage_unlocks()
	state_changed.emit()

func spend_energy(amount: int) -> bool:
	if energy < amount:
		AudioManager.play("error")
		toast_requested.emit("Not enough energy (%d needed). Rest in your bed or grab coffee!" % amount, "warn")
		return false
	energy -= amount
	state_changed.emit()
	return true

func restore_energy(amount: int) -> void:
	energy = min(max_energy, energy + amount)
	state_changed.emit()

func advance_day() -> void:
	day += 1
	market_tick += 1
	energy = max_energy
	level2_flags["daily_gig_done"] = false
	level2_flags["bought_coffee_today"] = false
	add_stat("health", 1)
	AudioManager.play("sleep")
	toast_requested.emit("Day %d begins — Energy restored & market updated!" % day, "info")
	state_changed.emit()
	save_progress()

func get_location_name() -> String:
	if current_building != "":
		if current_floor == "rooftop":
			return "%s - Rooftop" % current_building
		return "%s (%s)" % [current_building, current_floor.capitalize()]
	if current_level == 1:
		return "Level 1 - Neighborhood"
	return "Level 2 - Downtown"

func set_objective(new_obj: String) -> void:
	if objective != new_obj:
		objective = new_obj
		state_changed.emit()

func is_speedrun() -> bool:
	return run_mode == "speedrun"

func start_run() -> void:
	run_active = is_speedrun()
	run_elapsed = 0.0
	run_finished = false
	run_rank = ""
	run_splits = {}
	last_run_time = -1.0

func stop_run_if_active() -> void:
	if not run_active or run_finished:
		return
	last_run_time = run_elapsed
	record_split("Finish")
	run_active = false
	run_finished = true
	run_rank = calculate_rank(run_elapsed)
	if personal_best < 0.0 or run_elapsed < personal_best:
		personal_best = run_elapsed
		best_splits = run_splits.duplicate(true)
	save_save()

func tick_run(delta: float) -> void:
	if run_active and not run_finished and not ui_blocking:
		run_elapsed += delta

func record_split(label: String) -> void:
	if not run_active or run_splits.has(label):
		return
	run_splits[label] = run_elapsed

func calculate_rank(time_sec: float) -> String:
	var essentials_ok := bool(flags.get("learned_skill", false)) and bool(flags.get("built_prototype", false)) and bool(flags.get("helped_npc", false)) and bool(flags.get("first_customer", false)) and bool(flags.get("got_intro", false))
	if not essentials_ok:
		return "D"
	if time_sec <= SPEEDRUN_RANKS["S"]:
		return "S"
	if time_sec <= SPEEDRUN_RANKS["A"]:
		return "A"
	if time_sec <= SPEEDRUN_RANKS["B"]:
		return "B"
	return "C"

func format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--"
	var total := int(floor(seconds))
	@warning_ignore("integer_division")
	var m := total / 60
	var sec := total % 60
	return "%02d:%02d" % [m, sec]

func record_minigame_result(game_id: String, score: int, accuracy: float) -> bool:
	var prev: Dictionary = minigame_bests.get(game_id, {"score": -1, "best_accuracy": 0.0})
	var is_pb := score > int(prev.get("score", -1))
	minigame_bests[game_id] = {
		"score": maxi(score, int(prev.get("score", 0))),
		"best_accuracy": maxf(accuracy, float(prev.get("best_accuracy", 0.0))),
	}
	save_save()
	return is_pb

func save_save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("speedrun", "run_mode", run_mode)
	cfg.set_value("speedrun", "personal_best", personal_best)
	cfg.set_value("speedrun", "best_splits", best_splits)
	cfg.set_value("speedrun", "minigame_bests", minigame_bests)
	cfg.set_value("settings", "master_vol", master_vol)
	cfg.set_value("settings", "music_vol", music_vol)
	cfg.set_value("settings", "sfx_vol", sfx_vol)
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.save(SAVE_PATH)

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "saved", true)
	cfg.set_value("progress", "current_level", current_level)
	cfg.set_value("progress", "current_stage", current_stage)
	cfg.set_value("progress", "day", day)
	cfg.set_value("progress", "market_tick", market_tick)
	cfg.set_value("progress", "energy", energy)
	cfg.set_value("progress", "money", money)
	cfg.set_value("progress", "reputation", reputation)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "player_level", player_level)
	cfg.set_value("progress", "objective", objective)
	cfg.set_value("progress", "stats", stats.duplicate(true))
	cfg.set_value("progress", "flags", flags.duplicate(true))
	cfg.set_value("progress", "level2_flags", level2_flags.duplicate(true))
	cfg.set_value("progress", "npc_memory", npc_memory.duplicate(true))
	cfg.set_value("progress", "tasks_state", tasks_state.duplicate(true))
	cfg.set_value("progress", "portfolio", portfolio.duplicate(true))
	cfg.set_value("progress", "researched_tickers", researched_tickers.duplicate())
	cfg.save(SAVE_PATH)
	has_saved_progress = true

func load_progress() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not bool(cfg.get_value("progress", "saved", false)):
		return false
	current_level = int(cfg.get_value("progress", "current_level", 1))
	current_stage = int(cfg.get_value("progress", "current_stage", current_level))
	day = int(cfg.get_value("progress", "day", 1))
	market_tick = int(cfg.get_value("progress", "market_tick", 0))
	energy = int(cfg.get_value("progress", "energy", 100))
	money = int(cfg.get_value("progress", "money", 0))
	reputation = int(cfg.get_value("progress", "reputation", 0))
	xp = int(cfg.get_value("progress", "xp", 0))
	player_level = int(cfg.get_value("progress", "player_level", 1))
	objective = str(cfg.get_value("progress", "objective", objective))
	var saved_stats = cfg.get_value("progress", "stats", {})
	if typeof(saved_stats) == TYPE_DICTIONARY:
		for k in stats.keys():
			if saved_stats.has(k): stats[k] = int(saved_stats[k])
	var saved_flags = cfg.get_value("progress", "flags", {})
	if typeof(saved_flags) == TYPE_DICTIONARY:
		for k in flags.keys():
			if saved_flags.has(k): flags[k] = bool(saved_flags[k])
	var saved_l2 = cfg.get_value("progress", "level2_flags", {})
	if typeof(saved_l2) == TYPE_DICTIONARY:
		for k in level2_flags.keys():
			if saved_l2.has(k): level2_flags[k] = saved_l2[k]
	var saved_mem = cfg.get_value("progress", "npc_memory", {})
	if typeof(saved_mem) == TYPE_DICTIONARY:
		npc_memory = saved_mem.duplicate(true)
	var saved_tasks = cfg.get_value("progress", "tasks_state", {})
	if typeof(saved_tasks) == TYPE_DICTIONARY:
		tasks_state = saved_tasks.duplicate(true)
	var saved_port = cfg.get_value("progress", "portfolio", {})
	if typeof(saved_port) == TYPE_DICTIONARY:
		portfolio = saved_port.duplicate(true)
	var saved_res = cfg.get_value("progress", "researched_tickers", [])
	researched_tickers.clear()
	if typeof(saved_res) == TYPE_ARRAY:
		for t in saved_res:
			researched_tickers.append(str(t))
	state_changed.emit()
	return true

func get_saved_summary() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not bool(cfg.get_value("progress", "saved", false)):
		return {}
	return {
		"level": int(cfg.get_value("progress", "current_level", 1)),
		"day": int(cfg.get_value("progress", "day", 1)),
		"money": int(cfg.get_value("progress", "money", 0)),
	}

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	run_mode = str(cfg.get_value("speedrun", "run_mode", "story"))
	personal_best = float(cfg.get_value("speedrun", "personal_best", -1.0))
	var bs = cfg.get_value("speedrun", "best_splits", {})
	if typeof(bs) == TYPE_DICTIONARY: best_splits = bs
	var mb = cfg.get_value("speedrun", "minigame_bests", {})
	if typeof(mb) == TYPE_DICTIONARY: minigame_bests = mb
	master_vol = float(cfg.get_value("settings", "master_vol", 1.0))
	music_vol = float(cfg.get_value("settings", "music_vol", 0.85))
	sfx_vol = float(cfg.get_value("settings", "sfx_vol", 0.9))
	mouse_sensitivity = float(cfg.get_value("settings", "mouse_sensitivity", 0.0028))
	fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	has_saved_progress = bool(cfg.get_value("progress", "saved", false))

func set_flag(flag_name: String, value: bool) -> void:
	if flags.has(flag_name):
		flags[flag_name] = value
		if value and run_active:
			match flag_name:
				"learned_skill": record_split("Learned skill")
				"did_practice_task": record_split("Practice done")
				"helped_npc": record_split("Helped Sam")
				"met_maya": record_split("Met Maya")
				"built_prototype": record_split("Prototype built")
				"demoed_product": record_split("Demoed to Sam")
				"first_customer":
					record_split("First customer")
					stop_run_if_active()
		state_changed.emit()
		if value:
			save_progress()

func set_l2_flag(flag_name: String, value) -> void:
	if level2_flags.has(flag_name):
		level2_flags[flag_name] = value
		state_changed.emit()
		save_progress()

func remember(npc_id: String, key: String, value) -> void:
	if not npc_memory.has(npc_id):
		npc_memory[npc_id] = {}
	var old_trust := int(npc_memory[npc_id].get("trust", 0))
	npc_memory[npc_id][key] = value
	state_changed.emit()
	if key == "trust":
		var new_trust := int(value)
		if new_trust > old_trust:
			trust_gained.emit(npc_id, old_trust, new_trust)

## Asks the player character to play a quick emote animation ("Victory", "Wave", ...).
func request_player_emote(anim_name: String) -> void:
	player_emote_requested.emit(anim_name)

func remembers(npc_id: String, key: String) -> bool:
	return npc_memory.has(npc_id) and npc_memory[npc_id].has(key)

func get_memory(npc_id: String, key: String, default_val = null):
	if npc_memory.has(npc_id) and npc_memory[npc_id].has(key):
		return npc_memory[npc_id][key]
	return default_val

## --- Character customization (persisted appearance, hex strings) --------------
const DEFAULT_APPEARANCE := {"Skin": "#e2a878", "Hair": "#3a2a16", "Shirt": "#2b4a7a", "Pants": "#23283a"}

func get_appearance() -> Dictionary:
	return (get_memory("player_appearance", "look", DEFAULT_APPEARANCE) as Dictionary).duplicate()

func set_appearance(slot: String, hex: String) -> void:
	var look := get_appearance()
	look[slot] = hex
	remember("player_appearance", "look", look)

func notify(msg: String, kind: String = "info") -> void:
	toast_requested.emit(msg, kind)

func reset_for_level1() -> void:
	stats = {
		"technical_skill": 0,
		"business_skill": 0,
		"communication": 0,
		"confidence": 0,
		"discipline": 0,
		"health": 10,
	}
	money = 0
	reputation = 0
	xp = 0
	player_level = 1
	day = 1
	market_tick = 0
	energy = 100
	current_level = 1
	current_stage = 1
	current_building = ""
	current_floor = ""
	objective = "Wake up in your apartment. Check your laptop to learn a small web skill."
	for k in flags:
		flags[k] = false
	for k in level2_flags:
		level2_flags[k] = "" if k == "specialty_track" else false
	completed_jobs.clear()
	var kept_appearance: Variant = get_memory("player_appearance", "look", null)
	npc_memory.clear()
	if kept_appearance != null:
		# Identity survives a fresh run: your look is yours from day one again.
		remember("player_appearance", "look", kept_appearance)
	tasks_state.clear()
	portfolio.clear()
	researched_tickers.clear()
	state_changed.emit()

func prepare_level2(from_sandbox: bool = false) -> void:
	current_level = 2
	current_stage = maxi(current_stage, 2)
	current_building = ""
	current_floor = ""
	if from_sandbox:
		stats = {
			"technical_skill": 5,
			"business_skill": 4,
			"communication": 4,
			"confidence": 4,
			"discipline": 2,
			"health": 10,
		}
		money = 50
		reputation = 3
		xp = 40
		player_level = 1
		day = 2
		market_tick = 1
		flags["learned_skill"] = true
		flags["did_practice_task"] = true
		flags["met_helper_npc"] = true
		flags["helped_npc"] = true
		flags["built_prototype"] = true
		flags["demoed_product"] = true
		flags["got_intro"] = true
		flags["first_customer"] = true
		flags["level_complete"] = true
		remember("sam", "met", true)
		remember("sam", "helped", true)
		remember("sam", "trust", 2)
		remember("maya", "intro_given", true)
		tasks_state.clear()
		portfolio.clear()
		researched_tickers.clear()
	else:
		day += 1
		market_tick += 1
	energy = max_energy
	for k in level2_flags:
		if k in ["stage3_unlocked", "stage4_unlocked"]:
			continue
		level2_flags[k] = "" if k == "specialty_track" else false
	_evaluate_stage_unlocks()
	objective = "Welcome to Downtown! Visit your Loft Laptop, Apex Tower (Rooftop & Studio), or Alex's Boutique."
	state_changed.emit()
	save_progress()
