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
# Quick celebration emotes (thanks moments, minigame wins) win over locomotion for
# a short window, then control returns to Idle/Walk/Run automatically.
var _emote_token := 0
var _emote_until_msec := 0

@onready var cam_pivot: Node3D = $CamPivot
@onready var spring_arm: SpringArm3D = $CamPivot/SpringArm3D
@onready var camera: Camera3D = $CamPivot/SpringArm3D/Camera3D

var room_camera_locked := false
var panorama_mode := false
## Mobile touch input (touch_controls.gd): joystick vector + sprint toggle.
## Zero/empty on desktop — keyboard path is completely untouched.
var mobile_move_vec := Vector2.ZERO
var mobile_sprint := false
var _default_spring_length := 5.4
var _outdoor_zoom := 5.4
var _target_spring_length := 5.4
var _target_fov := 65.0
var _default_cam_local_pos := Vector3.ZERO
var _default_cam_local_rot := Vector3.ZERO
var _default_pivot_pos := Vector3(0.0, 0.72, 0.0)
var _default_pivot_rot := Vector3(deg_to_rad(-22), 0.0, 0.0)

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# The camera boom must ignore the player's own capsule, or it retracts into the character's head.
	spring_arm.add_excluded_object(get_rid())
	_default_spring_length = spring_arm.spring_length
	_outdoor_zoom = spring_arm.spring_length
	_target_spring_length = spring_arm.spring_length
	_default_cam_local_pos = camera.position if camera.position.length() > 0.1 else Vector3(0.0, 0.0, _default_spring_length)
	_default_cam_local_rot = camera.rotation
	_default_pivot_pos = cam_pivot.position
	_default_pivot_rot = cam_pivot.rotation
	_target_fov = camera.fov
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
	apply_outfit(GameState.current_level == 2)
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
	# During an emote window, locomotion must not stomp the celebration animation.
	if Time.get_ticks_msec() < _emote_until_msec and anim_name != _emote_anim:
		return
	if _anim_player.has_animation(anim_name):
		var anim := _anim_player.get_animation(anim_name)
		if anim and loop:
			anim.loop_mode = Animation.LOOP_LINEAR
		_anim_player.play(anim_name, 0.16)
		_current_anim = anim_name

var _emote_anim := ""

## Plays a quick one-shot celebration emote ("Victory", "Wave", "Jump", "PickUp"...).
## Returns to Idle after ~1.3 s or when a newer emote replaces it. Safe during dialogue
## and minigames (emotes are intentionally visible through the ui_blocking idle lock).
## Outfit progression: Level 1 = casual neighbourhood look; Level 2 = sharper
## downtown smart-casual (brighter shirt tint, same skin/hair). Character
## customization overrides ride on top (GameState appearance), story tint last.
func apply_outfit(downtown: bool) -> void:
	if not _visual_root:
		return
	var model_path := "res://assets/models/characters/Casual_Male.glb"
	var tint := Color(0.72, 0.82, 1.18) if downtown else Color.WHITE
	var look: Dictionary = GameState.get_appearance() if GameState else {}
	if look.is_empty():
		CharacterColors.apply(_visual_root, model_path.get_file(), tint)
	else:
		CharacterColors.apply_custom(_visual_root, model_path.get_file(), look, tint)

## Re-apply the saved customized look immediately (customize screen live refresh).
func refresh_appearance() -> void:
	apply_outfit(GameState.current_level == 2)

func play_emote(anim_name: String) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	_emote_token += 1
	var my_token := _emote_token
	_emote_anim = anim_name
	_emote_until_msec = Time.get_ticks_msec() + 1350
	var anim := _anim_player.get_animation(anim_name)
	if anim:
		anim.loop_mode = Animation.LOOP_NONE
	_current_anim = anim_name
	_anim_player.play(anim_name, 0.12)
	get_tree().create_timer(1.4).timeout.connect(func():
		if my_token == _emote_token and is_instance_valid(_anim_player):
			_emote_until_msec = 0
			_emote_anim = ""
			_current_anim = ""
			_play_anim("Idle", true)
	)

## Shared look delta used by BOTH the captured mouse and the touch drag-look.
## Small hop for the mobile chevron button.
func try_jump() -> void:
	if is_on_floor() and not GameState.ui_blocking and not panorama_mode:
		velocity.y = 4.4
		AudioManager.play("tick", -10.0, 1.4)

func apply_look_delta(rel: Vector2) -> void:
	if room_camera_locked:
		return
	var sens: float = GameState.mouse_sensitivity * 0.9
	rotate_y(-rel.x * sens)
	cam_pivot.rotate_x(-rel.y * sens)
	var min_pitch := deg_to_rad(-55) if panorama_mode else deg_to_rad(-45)
	var max_pitch := deg_to_rad(38) if panorama_mode else deg_to_rad(15)
	cam_pivot.rotation.x = clamp(cam_pivot.rotation.x, min_pitch, max_pitch)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.ui_blocking:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif not room_camera_locked and not panorama_mode and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_outdoor_zoom = clampf(_outdoor_zoom - 0.45, 3.8, 7.8)
			_target_spring_length = _outdoor_zoom
		elif not room_camera_locked and not panorama_mode and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_outdoor_zoom = clampf(_outdoor_zoom + 0.45, 3.8, 7.8)
			_target_spring_length = _outdoor_zoom
	elif event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (panorama_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))):
		if room_camera_locked:
			return
		var sens: float = GameState.mouse_sensitivity
		rotate_y(-event.relative.x * sens)
		cam_pivot.rotate_x(-event.relative.y * sens)
		var min_pitch := deg_to_rad(-55) if panorama_mode else deg_to_rad(-45)
		var max_pitch := deg_to_rad(38) if panorama_mode else deg_to_rad(15)
		cam_pivot.rotation.x = clamp(cam_pivot.rotation.x, min_pitch, max_pitch)

func set_panorama_mode(active: bool) -> void:
	panorama_mode = active
	if active:
		room_camera_locked = false
		_target_spring_length = 0.25
		_target_fov = 78.0
		cam_pivot.position = _default_pivot_pos + Vector3(0.0, 0.55, 0.0)
		cam_pivot.rotation = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
		if _visual_root:
			_visual_root.visible = false
	else:
		_target_spring_length = _outdoor_zoom
		_target_fov = 65.0
		cam_pivot.position = _default_pivot_pos
		cam_pivot.rotation.x = clamp(_default_pivot_rot.x, deg_to_rad(-45), deg_to_rad(15))
		cam_pivot.rotation.y = _default_pivot_rot.y
		if _visual_root:
			_visual_root.visible = true

func set_room_camera(active: bool) -> void:
	if active and panorama_mode:
		set_panorama_mode(false)
	room_camera_locked = active
	if active:
		# Top-tilt fixed view for interior rooms.
		_target_spring_length = 6.0
		_target_fov = 65.0
		cam_pivot.position = _default_pivot_pos
		cam_pivot.rotation = Vector3(deg_to_rad(-55), 0.0, 0.0)
		camera.rotation = Vector3.ZERO
		if camera.position.z < 0.01:
			camera.position = Vector3(0.0, 0.0, spring_arm.spring_length)
	else:
		_target_spring_length = _outdoor_zoom
		_target_fov = 65.0
		cam_pivot.position = _default_pivot_pos
		cam_pivot.rotation.x = clamp(_default_pivot_rot.x, deg_to_rad(-45), deg_to_rad(15))
		cam_pivot.rotation.y = _default_pivot_rot.y
		if camera.position.z < 0.01:
			camera.position = _default_cam_local_pos
		camera.rotation = _default_cam_local_rot

func _process(delta: float) -> void:
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_spring_length, minf(1.0, delta * 10.0))
	camera.fov = lerpf(camera.fov, _target_fov, minf(1.0, delta * 8.0))

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

	if GameState.ui_blocking or panorama_mode:
		velocity.x = move_toward(velocity.x, 0, run_speed)
		velocity.z = move_toward(velocity.z, 0, run_speed)
		if panorama_mode and not GameState.ui_blocking:
			var yaw_turn: float = Input.get_axis("move_right", "move_left")
			var pitch_turn: float = Input.get_axis("move_back", "move_forward")
			if absf(yaw_turn) > 0.01:
				rotate_y(yaw_turn * delta * 1.65)
			if absf(pitch_turn) > 0.01:
				cam_pivot.rotation.x = clampf(cam_pivot.rotation.x + pitch_turn * delta * 1.15, deg_to_rad(-55), deg_to_rad(38))
		move_and_slide()
		_play_anim("Idle", true)
		return

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if mobile_move_vec.length() > 0.01:
		# Joystick wins while held (touch devices have no WASD); magnitude = push depth.
		input_dir = mobile_move_vec.limit_length(1.0)
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var sprinting := (Input.is_action_pressed("sprint") or mobile_sprint) and direction.length() > 0.1
	var target_speed := run_speed if sprinting else walk_speed
	# Subtle speed FOV kick (outdoor free-cam only; room/panorama modes keep their FOV).
	if not room_camera_locked and not panorama_mode:
		_target_fov = 71.0 if sprinting else 65.0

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
