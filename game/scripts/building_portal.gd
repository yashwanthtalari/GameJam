extends "res://scripts/interactable.gd"

## Exterior building entrance interactable that opens the Building Access & Floor Navigation menu.

const BuildingRegistry := preload("res://scripts/building_registry.gd")

@export var building_id := "apex_tower"

func _ready() -> void:
	badge_visible_distance = 7.2
	_sync_labels()
	super._ready()

func configure(b_id: String) -> void:
	building_id = b_id
	_sync_labels()
	_refresh_badge()
	_tint_badge()
	if player_inside and main:
		main.set_prompt(prompt)

func _sync_labels() -> void:
	var b := BuildingRegistry.get_building(building_id)
	prompt = "Press E to enter %s" % str(b.get("name", "Building"))

func _refresh_badge() -> void:
	if not label3d:
		return
	var b := BuildingRegistry.get_building(building_id)
	var b_name := str(b.get("name", "Building"))
	var chk := GameState.meets_requirements(b.get("req", {}))
	if bool(chk["ok"]):
		label3d.text = "%s [Enter]" % b_name
	else:
		label3d.text = "%s [Locked]" % b_name

func _do_interact() -> void:
	var b := BuildingRegistry.get_building(building_id)
	if b.is_empty():
		return
	var chk := GameState.meets_requirements(b.get("req", {}))
	if not bool(chk["ok"]):
		AudioManager.play("error")
		main.start_dialogue({
			"speaker": str(b["name"]),
			"role": "Building Access Locked",
			"pages": [
				"%s is currently restricted.\n\n[color=#ffd166]%s[/color]\n\nComplete tasks, gain XP, or build Reputation in the neighborhood & downtown to unlock access!" % [str(b["name"]), str(chk["reason"])]
			]
		})
		return
	if main and main.has_method("open_building_menu"):
		main.open_building_menu(building_id)
