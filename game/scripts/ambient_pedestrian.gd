extends Node3D

## Lightweight ambient pedestrian: walks between waypoints, idle pauses, no interaction blocking.

const CharacterColors := preload("res://scripts/character_colors.gd")

@export var model_file: String = "Casual3_Male.glb"
@export var walk_speed: float = 1.2
@export var waypoints: Array[Vector3] = []
@export var tint: Color = Color(1,1,1,1)

var _index := 0
var _wait := 0.0
var _anim: AnimationPlayer
var _visual: Node3D

func _ready() -> void:
	_setup_model()
	if waypoints.is_empty():
		waypoints = [global_position, global_position + Vector3(2,0,0)]

func _setup_model() -> void:
	var path := "res://assets/models/characters/" + model_file
	if not ResourceLoader.exists(path):
		return
	var packed: PackedScene = load(path)
	_visual = packed.instantiate()
	_visual.scale = Vector3(0.48, 0.48, 0.48)
	_visual.rotation.y = PI
	add_child(_visual)
	CharacterColors.apply(_visual, model_file, tint)
	_anim = _find_anim(_visual)
	_play("Idle")

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var f := _find_anim(c)
		if f: return f
	return null

func _play(name: String) -> void:
	if not _anim:
		return
	var n := name
	if not _anim.has_animation(n):
		for a in _anim.get_animation_list():
			if String(a).to_lower().contains(name.to_lower()):
				n = a
				break
	if _anim.has_animation(n) and _anim.current_animation != n:
		_anim.play(n)

func _physics_process(delta: float) -> void:
	if waypoints.size() < 2:
		return
	if _wait > 0.0:
		_wait -= delta
		_play("Idle")
		return
	var target: Vector3 = waypoints[_index]
	var to := target - global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.15:
		_index = (_index + 1) % waypoints.size()
		_wait = randf_range(0.6, 2.0)
		return
	var dir := to / dist
	global_position += dir * walk_speed * delta
	# face direction
	var yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, min(1.0, 5.0 * delta))
	_play("Walk")
