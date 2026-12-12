extends "res://scripts/interactable.gd"

## Rooftop panoramic overlook station allowing player-controlled 360 skyline viewing.

func _ready() -> void:
	badge_visible_distance = 7.5
	prompt = "Press E to enter Panoramic Overlook"
	super._ready()

func _refresh_badge() -> void:
	if not label3d:
		return
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node and bool(player_node.get("panorama_mode")):
		label3d.visible = false
		prompt = "Panoramic Mode: Move Mouse / WASD · Press E or Esc to exit"
	elif GameState.level2_flags.get("rooftop_panorama", false):
		label3d.visible = true
		label3d.text = "Skyline Overlook [✓]"
		prompt = "Press E to enter Panoramic Overlook"
	else:
		label3d.visible = true
		label3d.text = "Skyline Overlook [!]"
		prompt = "Press E to enter Panoramic Overlook"

func _update_badge_visibility() -> void:
	var player_node := get_tree().get_first_node_in_group("player")
	if player_node and bool(player_node.get("panorama_mode")):
		if label3d:
			label3d.visible = false
		return
	super._update_badge_visibility()

func _do_interact() -> void:
	if main and main.has_method("toggle_rooftop_panorama"):
		main.toggle_rooftop_panorama(self)
	_refresh_badge()
	_tint_badge()
