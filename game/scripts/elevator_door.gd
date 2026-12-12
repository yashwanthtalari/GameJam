extends "res://scripts/interactable.gd"

## Interior elevator / building exit interactable opening the floor navigation menu.

@export var building_id := "apex_tower"
@export var door_title := "Elevator & Building Access"

func _ready() -> void:
	badge_visible_distance = 6.2
	prompt = "Press E for Elevator / Exit"
	super._ready()

func configure(b_id: String, title_txt: String) -> void:
	building_id = b_id
	door_title = title_txt
	_refresh_badge()
	_tint_badge()

func _refresh_badge() -> void:
	if label3d:
		label3d.text = "%s [E]" % door_title

func _do_interact() -> void:
	if main and main.has_method("open_building_menu"):
		main.open_building_menu(building_id)
