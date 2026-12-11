extends Node

# Global game state for ONE MORE DAY vertical slice
var stats := {
	"technical_skill": 0,
	"business_skill": 0,
	"communication": 0,
	"confidence": 0,
	"discipline": 0,
	"health": 10,
}
var money := 0
var day := 1
var objective := "Wake up. Check your laptop to learn a small skill."
var flags := {
	"learned_skill": false,
	"did_practice_task": false,
	"met_helper_npc": false,
	"helped_npc": false,
	"built_prototype": false,
	"demoed_product": false,
	"got_intro": false,
	"first_customer": false,
	"level_complete": false,
}
var npc_memory := {}

func add_stat(stat_name: String, amount: int) -> void:
	if stats.has(stat_name):
		stats[stat_name] = max(0, stats[stat_name] + amount)

func remember(npc_id: String, key: String, value) -> void:
	if not npc_memory.has(npc_id):
		npc_memory[npc_id] = {}
	npc_memory[npc_id][key] = value

func remembers(npc_id: String, key: String) -> bool:
	return npc_memory.has(npc_id) and npc_memory[npc_id].has(key)
