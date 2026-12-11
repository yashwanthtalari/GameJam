extends Node3D



## Root coordinator: swaps Level 1 / Level 2 scenes, routes dialogue & HUD, handles pause/journal shortcuts.



@onready var hud: Control = $UI/HUD

@onready var level_container: Node3D = $LevelContainer

@onready var player: CharacterBody3D = $Player

@onready var sun: DirectionalLight3D = $DirectionalLight3D

@onready var world_env: WorldEnvironment = $WorldEnvironment



var nearby_interactable: Node = null

var _active_level_node: Node = null

var _day_time := 0.28 # 0..1 (morning->night loop)

var _time_speed := 0.03 # visible day-cycle movement so sun direction changes naturally



func _ready() -> void:

	add_to_group("main_controller")

	hud.start_level_requested.connect(_on_start_level_requested)

	hud.restart_level_requested.connect(_on_restart_level_requested)

	_load_level(1, false)

	_apply_time_of_day()

	var _is_auto_test: bool = ("--auto-test" in OS.get_cmdline_user_args()) or ("--auto-test" in OS.get_cmdline_args()) or FileAccess.file_exists("res://_auto_test.flag")
	if _is_auto_test:

		_run_auto_test()

	else:

		hud.show_start_screen()



func _on_start_level_requested(level_num: int) -> void:

	if level_num == 1:

		GameState.reset_for_level1()

		_load_level(1, false)

	else:

		var from_sandbox: bool = not bool(GameState.flags.level_complete)

		GameState.prepare_level2(from_sandbox)

		_load_level(2, false)



func _on_restart_level_requested() -> void:

	if GameState.current_level == 1:

		GameState.reset_for_level1()

		_load_level(1, false)

	else:

		GameState.prepare_level2(true)

		_load_level(2, false)



func _load_level(level_num: int, keep_ui_block: bool) -> void:

	nearby_interactable = null

	set_prompt("")

	if _active_level_node:

		_active_level_node.queue_free()

		_active_level_node = null



	var scene_path := "res://scenes/Level1.tscn" if level_num == 1 else "res://scenes/Level2.tscn"

	var packed: PackedScene = load(scene_path)

	if packed:

		_active_level_node = packed.instantiate()

		level_container.add_child(_active_level_node)



	# Place player safely inside their Apartment / Loft

	if level_num == 1:

		player.global_position = Vector3(-12.5, 1.0, 9.2)

	else:

		player.global_position = Vector3(-14.5, 1.0, 9.2)

	player.velocity = Vector3.ZERO

	player.rotation = Vector3.ZERO

	GameState.ui_blocking = keep_ui_block



func _unhandled_input(event: InputEvent) -> void:

	if hud.dialogue_box.is_open() or hud.is_start_visible():

		return

	if event.is_action_pressed("ui_cancel"):

		hud.toggle_pause()

		get_viewport().set_input_as_handled()

		return

	if event.is_action_pressed("journal"):

		hud.toggle_journal()

		get_viewport().set_input_as_handled()

		return

	if event.is_action_pressed("interact") and nearby_interactable and not GameState.ui_blocking:

		if nearby_interactable.has_method("interact"):

			nearby_interactable.interact()

			get_viewport().set_input_as_handled()



func set_prompt(text: String) -> void:

	if hud:

		hud.set_prompt(text)



func start_dialogue(config: Dictionary) -> void:

	if hud and hud.dialogue_box:

		hud.dialogue_box.open_dialogue(config)



func show_ending(level_num: int = 1) -> void:

	if hud:

		hud.show_ending(level_num)



func _process(delta: float) -> void:
	# Gentle sun arc so the world feels alive (morning -> afternoon -> evening).
	_day_time = fmod(_day_time + delta * _time_speed, 1.0)
	_apply_time_of_day()
	GameState.tick_run(delta)
	_update_music_state()

func _update_music_state() -> void:
	if hud and hud.is_start_visible():
		AudioManager.play_music("menu")
		return
	if GameState.flags.level_complete:
		AudioManager.play_music("ending")
		return
	if hud and hud.dialogue_box and hud.dialogue_box.is_open():
		AudioManager.play_music("dialogue")
		return
	if GameState.flags.first_customer:
		AudioManager.play_music("victory")
		return
	if GameState.flags.built_prototype:
		AudioManager.play_music("prototype")
		return
	if player and player.global_position.z < 3.5:
		AudioManager.play_music("neighbourhood")
		return
	if GameState.flags.learned_skill and not GameState.flags.did_practice_task:
		AudioManager.play_music("learning")
		return
	AudioManager.play_music("apartment")



func _apply_time_of_day() -> void:

	var angle: float = lerp(-15.0, -165.0, _day_time)

	var height: float = sin(_day_time * PI) # 0 horizon .. 1 noon

	sun.rotation_degrees = Vector3(angle, -30.0 + sin(_day_time * TAU) * 18.0, 0.0)

	sun.light_energy = lerp(0.20, 1.15, clampf(height, 0.0, 1.0))

	sun.light_color = Color.from_hsv(lerp(0.07, 0.11, height), lerp(0.30, 0.08, height), 1.0)

	var env := world_env.environment

	if env:

		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial

		if sky_mat:

			var top_day := Color(0.28, 0.52, 0.82)

			var top_night := Color(0.05, 0.08, 0.16)

			var hor_day := Color(0.75, 0.85, 0.94)

			var hor_night := Color(0.14, 0.16, 0.24)

			var k: float = clampf(height + 0.15, 0.0, 1.0)

			sky_mat.sky_top_color = top_night.lerp(top_day, k)

			sky_mat.sky_horizon_color = hor_night.lerp(hor_day, clampf(height + 0.1, 0.0, 1.0))

			sky_mat.ground_horizon_color = Color(0.22, 0.24, 0.28).lerp(Color(0.55, 0.62, 0.58), clampf(height + 0.1, 0.0, 1.0))

		env.ambient_light_energy = lerp(0.28, 0.72, clampf(height + 0.1, 0.0, 1.0))



func _run_auto_test() -> void:

	# Automated smoke test: start level 1, simulate movement, capture screenshots every 2s for 10s.

	GameState.reset_for_level1()

	_load_level(1, false)

	hud.hide_start_screen()

	hud.hide_ending()

	GameState.ui_blocking = false

	set_prompt("AUTO TEST: simulating movement (WASD) and checking scene...")

	var shot_dir: String = "user://screenshots"

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(shot_dir))

	await get_tree().process_frame

	await get_tree().process_frame

	# capture t=0

	await _capture_test_shot(shot_dir, "00")

	# simulate movement over 10 seconds, snapshot every 2s

	var steps: Array = [

		{"t":2.0, "move":Vector2(0,-1), "look":0.0, "name":"02"},

		{"t":2.0, "move":Vector2(-1,-0.5), "look":0.4, "name":"04"},

		{"t":2.0, "move":Vector2(1,0), "look":-0.6, "name":"06"},

		{"t":2.0, "move":Vector2(0,1), "look":0.2, "name":"08"},

		{"t":2.0, "move":Vector2(0,-1), "look":0.0, "name":"10"},

	]

	for step in steps:

		await _simulate_move_for(float(step["t"]), Vector2(step["move"]), float(step["look"]))

		await _capture_test_shot(shot_dir, str(step["name"]))

	print("AUTO_TEST_DONE")

	print("SCREENSHOT_DIR=" + ProjectSettings.globalize_path(shot_dir))

	get_tree().quit()



func _simulate_move_for(duration: float, move_vec: Vector2, look_yaw: float) -> void:

	var elapsed: float = 0.0

	while elapsed < duration:

		var delta: float = get_process_delta_time()

		elapsed += delta

		# drive player directly (simulates WASD working)

		if player and not GameState.ui_blocking:

			var dir: Vector3 = (player.transform.basis * Vector3(move_vec.x, 0, move_vec.y)).normalized()

			player.velocity.x = dir.x * 4.8

			player.velocity.z = dir.z * 4.8

			if not player.is_on_floor():

				player.velocity.y -= float(ProjectSettings.get_setting("physics/3d/default_gravity")) * delta

			else:

				player.velocity.y = 0.0

			player.rotate_y(look_yaw * delta * 0.5)

			player.move_and_slide()

		await get_tree().process_frame



func _capture_test_shot(dir_path: String, label: String) -> void:

	await RenderingServer.frame_post_draw

	var img: Image = get_viewport().get_texture().get_image()

	var path: String = dir_path + "/shot_" + label + "s.png"

	img.save_png(ProjectSettings.globalize_path(path))

	print("SHOT_SAVED=" + ProjectSettings.globalize_path(path))

