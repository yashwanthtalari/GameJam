extends CharacterBody3D

## Third-person player controller with Quaternius animated character, SpringArm camera, and sprint support.

const CharacterColors := preload("res://scripts/character_colors.gd")

@export var walk_speed := 4.8
@export var run_speed := 7.6
@export var mouse_sensitivity := 0.0028

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim_player: AnimationPlayer = null
var _visual_root: Node3D = null
var _current_anim := ""
var _step_timer := 0.0

@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D

var room_camera_locked := false
var _default_spring_length := 5.4
var _outdoor_zoom := 5.4
var _target_spring_length := 5.4
var _default_cam_local_pos := Vector3.ZERO
var _default_cam_local_rot := Vector3.ZERO
var _default_pivot_rot := Vector3(deg_to_rad(-22), 0.0, 0.0)

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The camera boom must ignore the player's own capsule, or it retracts into the character's head.
	spring_arm.add_excluded_object(get_rid())
	_default_spring_length = spring_arm.spring_length
	_outdoor_zoom = spring_arm.spring_length
	_target_spring_length = spring_arm.spring_length
	_default_cam_local_pos = camera.position
	_default_cam_local_rot = camera.rotation
	_default_pivot_rot = cam_pivot.rotation
	_setup_character_mesh()

func _setup_character_mesh() -> void:
	var model_path := "res://assets/models/characters/Casual_Male.glb"
	if not ResourceLoader.exists(model_path):
		return
	var placeholder := get_node_or_null("MeshInstance3D")
	if placeholder:
		placeholder.queue_free()
	var packed: PackedScene = load(model_path)
	var inst := packed.instantiate()
	inst.name = "Visual"
	inst.scale = Vector3(0.52, 0.52, 0.52)
	inst.position = Vector3(0, -0.85, 0)
	inst.rotation.y = PI
	add_child(inst)
	CharacterColors.apply(inst, model_path.get_file())
	_visual_root = inst
	_anim_player = _find_animation_player(inst)
	if _anim_player:
		_play_anim("Idle", true)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found:
			return found
	return null

func _play_anim(anim_name: String, loop: bool = true) -> void:
	if not _anim_player or _current_anim == anim_name:
		return
	if _anim_player.has_animation(anim_name):
		var anim := _anim_player.get_animation(anim_name)
		if anim and loop:
			anim.loop_mode = Animation.LOOP_LINEAR
		_anim_player.play(anim_name, 0.16)
		_current_anim = anim_name

func _unhandled_input(event: InputEvent) -> void:
	if GameState.ui_blocking:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif not room_camera_locked and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_outdoor_zoom = clampf(_outdoor_zoom - 0.45, 3.8, 7.8)
			_target_spring_length = _outdoor_zoom
		elif not room_camera_locked and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_outdoor_zoom = clampf(_outdoor_zoom + 0.45, 3.8, 7.8)
			_target_spring_length = _outdoor_zoom
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if room_camera_locked:
			return
		var sens: float = GameState.mouse_sensitivity
		rotate_y(-event.relative.x * sens)
		cam_pivot.rotate_x(-event.relative.y * sens)
		cam_pivot.rotation.x = clamp(cam_pivot.rotation.x, deg_to_rad(-45), deg_to_rad(15))

func set_room_camera(active: bool) -> void:
	room_camera_locked = active
	if active:
		# Top-tilt fixed view for interior rooms.
		_target_spring_length = 6.0
		cam_pivot.rotation = Vector3(deg_to_rad(-55), 0.0, 0.0)
		camera.rotation = Vector3.ZERO
		camera.position = Vector3.ZERO
	else:
		_target_spring_length = _outdoor_zoom
		cam_pivot.rotation.x = clamp(_default_pivot_rot.x, deg_to_rad(-45), deg_to_rad(15))
		cam_pivot.rotation.y = _default_pivot_rot.y
		camera.position = _default_cam_local_pos
		camera.rotation = _default_cam_local_rot

func _process(delta: float) -> void:
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_spring_length, minf(1.0, delta * 10.0))

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if GameState.ui_blocking:
		velocity.x = move_toward(velocity.x, 0, run_speed)
		velocity.z = move_toward(velocity.z, 0, run_speed)
		move_and_slide()
		_play_anim("Idle", true)
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var sprinting := Input.is_action_pressed("sprint") and direction.length() > 0.1
	var target_speed := run_speed if sprinting else walk_speed

	if direction.length() > 0.05:
		velocity.x = direction.x * target_speed
		velocity.z = direction.z * target_speed
		if _visual_root:
			var local_dir := Vector3(input_dir.x, 0, input_dir.y).normalized()
			var target_yaw := atan2(local_dir.x, local_dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, min(1.0, delta * 12.0))
		_play_anim("Run" if sprinting else "Walk", true)
		if is_on_floor():
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = 0.24 if sprinting else 0.34
				AudioManager.play("footstep", -16.0, randf_range(0.85, 1.1))
	else:
		velocity.x = move_toward(velocity.x, 0, run_speed)
		velocity.z = move_toward(velocity.z, 0, run_speed)
		_play_anim("Idle", true)
		_step_timer = 0.05

	move_and_slide()
