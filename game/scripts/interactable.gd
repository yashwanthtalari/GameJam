extends Node3D

@onready var label3d: Label3D = $Label3D
@onready var area: Area3D = $Area3D
@export var prompt := "Press E"
@export var objective_text := ""
var player_inside := false
var main: Node3D

func _ready() -> void:
	main = get_tree().current_scene
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	label3d.text = prompt

func _on_body_entered(body: Node) -> void:
	if body.name == "Player":
		player_inside = true
		main.nearby_interactable = self
		main.set_prompt(prompt)

func _on_body_exited(body: Node) -> void:
	if body.name == "Player":
		player_inside = false
		if main.nearby_interactable == self:
			main.nearby_interactable = null
			main.set_prompt("")

func interact() -> void:
	_do_interact()

func _do_interact() -> void:
	pass
