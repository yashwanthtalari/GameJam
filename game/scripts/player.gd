extends CharacterBody3D

## Third-person player controller with Quaternius animated character, SpringArm camera, and sprint support.

@export var walk_speed := 4.8
@export var run_speed := 7.6
@export var mouse_sensitivity := 0.0028

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim_player: AnimationPlayer = null
var _visual_root: Node3D = null
var _current_anim := ""
var _step_timer := 0.0

@onready var cam_pivot: Node3D = $CamPivot
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		cam_pivot.rotate_x(-event.relative.y * mouse_sensitivity)
		cam_pivot.rotation.x = clamp(cam_pivot.rotation.x, deg_to_rad(-42), deg_to_rad(28))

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
	else:
		velocity.x = move_toward(velocity.x, 0, run_speed)
		velocity.z = move_toward(velocity.z, 0, run_speed)
		_play_anim("Idle", true)

	move_and_slide()
