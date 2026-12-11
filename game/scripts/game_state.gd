extends Node



## Global game state for ONE MORE DAY (Levels 1 & 2, multi-day cycle, NPC memory, and progression).



signal state_changed

signal toast_requested(message: String, kind: String)

signal level_requested(level_num: int)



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

var day := 1

var energy := 100

var max_energy := 100

var current_level := 1

var ui_blocking := false

# Speedrun / Time Trial
var run_active := false
var run_elapsed := 0.0
var run_finished := false
var run_rank := ""
var run_splits: Dictionary = {} # label -> seconds
var personal_best := -1.0
var best_splits: Dictionary = {}
var last_run_time := -1.0

const SPEEDRUN_RANKS := {
	"S": 600.0,  # < 10 min
	"A": 780.0,  # 10-13 min
	"B": 1020.0, # 13-17 min
}
const SAVE_PATH := "user://save_data.cfg"

func _ready_save() -> void:
	load_save()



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

}



var completed_jobs: Array[String] = []

var npc_memory := {}



func add_stat(stat_name: String, amount: int) -> void:

	if stats.has(stat_name):

		stats[stat_name] = max(0, stats[stat_name] + amount)

		state_changed.emit()



func add_money(amount: int) -> void:

	money = max(0, money + amount)

	if amount > 0:

		AudioManager.play("money")

		toast_requested.emit("+$%d earned" % amount, "money")

	state_changed.emit()



func add_reputation(amount: int) -> void:

	reputation = max(0, reputation + amount)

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

	energy = max_energy

	level2_flags["daily_gig_done"] = false

	level2_flags["bought_coffee_today"] = false

	add_stat("health", 1)

	AudioManager.play("sleep")

	toast_requested.emit("Day %d begins — Energy fully restored!" % day, "info")

	state_changed.emit()



func get_location_name() -> String:
	if current_level == 1:
		return "Level 1 - Neighborhood"
	return "Level 2 - Downtown"

func set_objective(new_obj: String) -> void:
	if objective != new_obj:
		objective = new_obj
		state_changed.emit()

func start_run() -> void:
	run_active = true
	run_elapsed = 0.0
	run_finished = false
	run_rank = ""
	run_splits = {}
	last_run_time = -1.0

func stop_run_if_active() -> void:
	if not run_active or run_finished:
		return
	run_active = false
	run_finished = true
	last_run_time = run_elapsed
	record_split("Finish")
	run_rank = calculate_rank(run_elapsed)
	if personal_best < 0.0 or run_elapsed < personal_best:
		personal_best = run_elapsed
		best_splits = run_splits.duplicate(true)
		save_save()
	else:
		save_save()

func tick_run(delta: float) -> void:
	if run_active and not run_finished and not ui_blocking:
		run_elapsed += delta

func record_split(label: String) -> void:
	if not run_active:
		return
	if run_splits.has(label):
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

func save_save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("speedrun", "personal_best", personal_best)
	cfg.set_value("speedrun", "best_splits", best_splits)
	cfg.save(SAVE_PATH)

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	personal_best = float(cfg.get_value("speedrun", "personal_best", -1.0))
	var bs = cfg.get_value("speedrun", "best_splits", {})
	if typeof(bs) == TYPE_DICTIONARY:
		best_splits = bs



func set_flag(flag_name: String, value: bool) -> void:

	if flags.has(flag_name):
		flags[flag_name] = value
		# speedrun splits
		if value and run_active:
			match flag_name:
				"learned_skill":
					record_split("Learned skill")
				"did_practice_task":
					record_split("Practice done")
				"helped_npc":
					record_split("Helped Sam")
				"met_maya":
					record_split("Met Maya")
				"built_prototype":
					record_split("Prototype built")
				"demoed_product":
					record_split("Demoed to Sam")
				"first_customer":
					record_split("First customer")
					stop_run_if_active()
		state_changed.emit()



func set_l2_flag(flag_name: String, value) -> void:

	if level2_flags.has(flag_name):

		level2_flags[flag_name] = value

		state_changed.emit()



func remember(npc_id: String, key: String, value) -> void:

	if not npc_memory.has(npc_id):

		npc_memory[npc_id] = {}

	npc_memory[npc_id][key] = value

	state_changed.emit()



func remembers(npc_id: String, key: String) -> bool:

	return npc_memory.has(npc_id) and npc_memory[npc_id].has(key)



func get_memory(npc_id: String, key: String, default_val = null):

	if npc_memory.has(npc_id) and npc_memory[npc_id].has(key):

		return npc_memory[npc_id][key]

	return default_val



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

	day = 1

	energy = 100

	current_level = 1

	objective = "Wake up in your apartment. Check your laptop to learn a small web skill."

	for k in flags:

		flags[k] = false

	for k in level2_flags:

		if k == "specialty_track":

			level2_flags[k] = ""

		else:

			level2_flags[k] = false

	completed_jobs.clear()

	npc_memory.clear()

	state_changed.emit()



func prepare_level2(from_sandbox: bool = false) -> void:

	current_level = 2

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

		day = 2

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

	else:

		day += 1

	energy = max_energy

	for k in level2_flags:

		if k == "specialty_track":

			level2_flags[k] = ""

		else:

			level2_flags[k] = false

	objective = "Welcome to Downtown! Upgrade your skill on your loft laptop or visit Alex's Boutique."

	state_changed.emit()

