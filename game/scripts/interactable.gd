extends Node3D

## Base interactable supporting proximity prompt, Label3D badge, and main dialogue routing.

@onready var label3d: Label3D = $Label3D
@onready var area: Area3D = $Area3D
@export var prompt := "Press E"
@export var badge_text := ""
var player_inside := false
var main: Node3D

func _ready() -> void:
	main = get_tree().get_first_node_in_group("main_controller")
	if not main:
		main = get_tree().current_scene
	if area:
		area.body_entered.connect(_on_body_entered)
		area.body_exited.connect(_on_body_exited)
	if label3d:
		label3d.text = badge_text if badge_text != "" else prompt
	GameState.state_changed.connect(_on_state_changed)
	_refresh_badge()
	_tint_badge()

func _on_state_changed() -> void:
	_refresh_badge()
	_tint_badge()

func _refresh_badge() -> void:
	pass

func _tint_badge() -> void:
	if not label3d:
		return
	var txt := label3d.text
	if txt.contains("[!]") or txt.contains("[! "):
		label3d.modulate = Color(1.0, 0.88, 0.42)
	elif txt.contains("[✓]") or txt.contains("[✓"):
		label3d.modulate = Color(0.62, 0.96, 0.72)
	else:
		label3d.modulate = Color(0.95, 0.96, 0.99)

func _on_body_entered(body: Node) -> void:
	if body.name == "Player":
		player_inside = true
		if main:
			main.nearby_interactable = self
			main.set_prompt(prompt)

func _on_body_exited(body: Node) -> void:
	if body.name == "Player":
		player_inside = false
		if main and main.nearby_interactable == self:
			main.nearby_interactable = null
			main.set_prompt("")

func interact() -> void:
	AudioManager.play("click", -8.0)
	_do_interact()

func _do_interact() -> void:
	pass
