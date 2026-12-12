extends CharacterBody3D

## Ambient street pedestrian: a real physics body that walks waypoints with
## collision sliding, so nobody phases through lamp posts, cars, or benches.
## Stuck detection sidesteps around dead-end obstacles. No interaction blocking.

const CharacterColors := preload("res://scripts/character_colors.gd")

@export var model_file: String = "Casual3_Male.glb"
@export var walk_speed: float = 1.2
@export var waypoints: Array[Vector3] = []
@export var tint: Color = Color(1, 1, 1, 1)

var _index := 0
var _wait := 0.0
var _anim: AnimationPlayer
var _visual: Node3D
var _stuck_timer := 0.0
var _last_pos := Vector3.ZERO
var _sidestep := 0.0
var _sidestep_dir := 1.0

func _ready() -> void:
	# Solid body: capsule on layers 1+2 (street furniture lives on layer 2), so the
	# pedestrian collides with lamps/cars/houses exactly like the player does.
	collision_layer = 4
	collision_mask = 3
	floor_snap_length = 0.35
	var shape_node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.7
	shape_node.shape = capsule
	shape_node.position.y = 0.85
	add_child(shape_node)
	_setup_model()
	if waypoints.is_empty():
		waypoints = [global_position, global_position + Vector3(2, 0, 0)]
	_last_pos = global_position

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
	# Gravity keeps feet planted on the pavement even over curb-height changes.
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.5

	if _wait > 0.0:
		_wait -= delta
		velocity.x = move_toward(velocity.x, 0.0, walk_speed * 3.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, walk_speed * 3.0 * delta)
		move_and_slide()
		_play("Idle")
		return

	var target: Vector3 = waypoints[_index]
	var to := target - global_position
	to.y = 0
	var dist := to.length()
	if dist < 0.4:
		_index = (_index + 1) % waypoints.size()
		_wait = randf_range(0.6, 2.0)
		return

	var dir := to / dist

	# Stuck detection: if we're barely moving despite trying, a pole/car is in the
	# way head-on. Sidestep perpendicular to our heading for a short burst, then
	# resume — move_and_slide handles the sliding around the obstacle meanwhile.
	if _sidestep > 0.0:
		_sidestep -= delta
		var perp := Vector3(-dir.z, 0, dir.x) * _sidestep_dir
		dir = (dir * 0.55 + perp * 0.85).normalized()
	else:
		_stuck_timer += delta
		if _stuck_timer > 0.6:
			_stuck_timer = 0.0
			var moved := global_position.distance_to(_last_pos)
			if moved < 0.12:
				_sidestep = 0.8
				_sidestep_dir = -_sidestep_dir
				# Skip this waypoint if a solid object sits right on it.
				if _blocked_point(target):
					_index = (_index + 1) % waypoints.size()
			_last_pos = global_position

	var target_vel := dir * walk_speed
	velocity.x = move_toward(velocity.x, target_vel.x, walk_speed * 6.0 * delta)
	velocity.z = move_toward(velocity.z, target_vel.z, walk_speed * 6.0 * delta)
	move_and_slide()

	# Face movement direction (root yaw, matching the original visual setup).
	if velocity.length() > 0.15:
		var hd := Vector3(velocity.x, 0, velocity.z)
		var yaw := atan2(-hd.x, -hd.z)
		rotation.y = lerp_angle(rotation.y, yaw, min(1.0, 6.0 * delta))
		_play("Walk")
	else:
		_play("Idle")

## True if a solid body sits within 0.5 m of the point (can't be reached/walked to).
func _blocked_point(p: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, 1.0, p.z))
	query.collision_mask = 3
	query.exclude = [get_rid()]
	return not space.intersect_shape(query, 4).is_empty()
