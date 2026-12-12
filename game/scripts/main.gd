extends Node3D

## Root coordinator: swaps Level 1 / Level 2 scenes, routes dialogue & HUD, handles pause/journal/doorway shortcuts and music.

const BuildingRegistry := preload("res://scripts/building_registry.gd")

@onready var hud: Control = $UI/HUD
@onready var level_container: Node3D = $LevelContainer
@onready var interior_container: Node3D = $InteriorContainer
@onready var player: CharacterBody3D = $Player
@onready var sun: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment

var nearby_interactable: Node = null
var _active_level_node: Node = null
var _active_interior_node: Node = null
var _day_time := 0.22 # 0..1 (warm golden morning -> afternoon -> evening)
var _time_speed := 0.015 # gentle golden sun arc
var _door_prompt_active := false

func _ready() -> void:
	add_to_group("main_controller")
	hud.start_level_requested.connect(_on_start_level_requested)
	hud.restart_level_requested.connect(_on_restart_level_requested)
	if hud.has_signal("continue_saved_requested"):
		hud.continue_saved_requested.connect(_on_continue_saved_requested)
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

func _on_continue_saved_requested() -> void:
	if GameState.load_progress():
		_load_level(GameState.current_level, false)
		GameState.notify("Welcome back! Day %d · %s" % [GameState.day, GameState.get_location_name()], "info")

func _on_restart_level_requested() -> void:
	if GameState.current_level == 1:
		GameState.reset_for_level1()
		_load_level(1, false)
	else:
		GameState.prepare_level2(true)
		_load_level(2, false)
	GameState.start_run()

func _release_mesh_materials(root: Node) -> void:
	# Godot can process a queued level replacement before render-side material
	# references are cleared. Clear instance overrides first to avoid null
	# material reads when the old level is released.
	if root is MeshInstance3D:
		var mesh_instance := root as MeshInstance3D
		for i in mesh_instance.get_surface_override_material_count():
			mesh_instance.set_surface_override_material(i, null)
		mesh_instance.material_override = null
		mesh_instance.material_overlay = null
	for child in root.get_children():
		_release_mesh_materials(child)

func _unload_interior() -> void:
	nearby_interactable = null
	set_prompt("")
	if player and player.has_method("set_panorama_mode") and bool(player.get("panorama_mode")):
		player.set_panorama_mode(false)
	if _active_interior_node:
		_active_interior_node.visible = false
		_active_interior_node.queue_free()
		_active_interior_node = null
	if interior_container:
		for c in interior_container.get_children():
			c.queue_free()
	GameState.current_building = ""
	GameState.current_floor = ""
	if level_container:
		level_container.visible = true
		level_container.process_mode = Node.PROCESS_MODE_INHERIT

func _load_level(level_num: int, keep_ui_block: bool) -> void:
	_unload_interior()
	nearby_interactable = null
	set_prompt("")
	if _active_level_node:
		_release_mesh_materials(_active_level_node)
		_active_level_node.queue_free()
		_active_level_node = null

	var scene_path := "res://scenes/Level1.tscn" if level_num == 1 else "res://scenes/Level2.tscn"
	var packed: PackedScene = load(scene_path)
	if packed:
		_active_level_node = packed.instantiate()
		level_container.add_child(_active_level_node)

	if level_num == 1:
		player.global_position = Vector3(-12.3, 1.0, 9.4)
	else:
		player.global_position = Vector3(-14.3, 1.0, 9.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	GameState.ui_blocking = keep_ui_block

func open_building_menu(building_id: String) -> void:
	if hud and hud.building_menu:
		set_prompt("")
		hud.building_menu.open_for_building(building_id)

func enter_building_floor(building_id: String, floor_id: String) -> void:
	var b := BuildingRegistry.get_building(building_id)
	var fl := BuildingRegistry.get_floor(building_id, floor_id)
	if b.is_empty() or fl.is_empty():
		return
	var b_chk := GameState.meets_requirements(b.get("req", {}))
	var f_chk := GameState.meets_requirements(fl.get("req", {}))
	if not bool(b_chk["ok"]) or not bool(f_chk["ok"]):
		AudioManager.play("error")
		GameState.notify("Locked: %s" % (str(b_chk["reason"]) if not bool(b_chk["ok"]) else str(f_chk["reason"])), "warn")
		return

	_unload_interior()
	if level_container:
		level_container.visible = false
		level_container.process_mode = Node.PROCESS_MODE_DISABLED

	var is_rooftop := bool(fl.get("is_rooftop", false))
	var scene_path := "res://scenes/Rooftop.tscn" if is_rooftop else "res://scenes/InteriorFloor.tscn"
	var packed: PackedScene = load(scene_path)
	if packed and interior_container:
		var inst := packed.instantiate()
		if not is_rooftop and inst.has_method("setup"):
			inst.setup(building_id, floor_id)
		interior_container.add_child(inst)
		_active_interior_node = inst

	GameState.current_building = building_id
	GameState.current_floor = floor_id
	if player:
		if player.has_method("set_room_camera"):
			player.set_room_camera(false)
		if player.has_method("set_panorama_mode"):
			player.set_panorama_mode(false)
		if is_rooftop:
			player.global_position = Vector3(-5.8, 27.0, -1.5)
			player.rotation = Vector3(0.0, PI, 0.0)
			AudioManager.play_ambience("rooftop", -15.0)
		else:
			player.global_position = Vector3(0.0, 1.0, 3.6)
			player.rotation = Vector3.ZERO
			AudioManager.play_ambience("downtown" if building_id == "stock_exchange" else "apartment", -18.0)
		player.velocity = Vector3.ZERO
	GameState.state_changed.emit()
	GameState.notify("Entered %s · %s" % [str(b["name"]), str(fl["label"])], "info")

func exit_building_to_street(building_id: String = "") -> void:
	var bid := building_id if building_id != "" else GameState.current_building
	var b := BuildingRegistry.get_building(bid)
	var exit_pos: Vector3 = b.get("exit_pos", Vector3(-1.5, 1.0, -3.2))
	_unload_interior()
	if player:
		player.global_position = exit_pos
		player.velocity = Vector3.ZERO
		player.rotation = Vector3.ZERO
		if player.has_method("set_room_camera"):
			player.set_room_camera(false)
	AudioManager.play_ambience("downtown" if GameState.current_level == 2 else "neighbourhood", -18.0)
	GameState.state_changed.emit()

func open_stock_exchange() -> void:
	if hud and hud.stock_exchange_ui:
		set_prompt("")
		hud.stock_exchange_ui.open_dashboard()

func run_challenge_minigame(config: Dictionary) -> void:
	if hud and hud.minigame_hub:
		set_prompt("")
		hud.minigame_hub.start_challenge(config)

func toggle_rooftop_panorama(point_node: Node = null) -> void:
	if not player or not player.has_method("set_panorama_mode"):
		return
	var next_mode: bool = not bool(player.get("panorama_mode"))
	player.set_panorama_mode(next_mode)
	if next_mode:
		AudioManager.play("open", -8.0)
		player.global_position = Vector3(1.8, 27.0, 6.9)
		player.rotation = Vector3(0.0, PI, 0.0)
		if not GameState.level2_flags.get("rooftop_panorama", false):
			GameState.set_l2_flag("rooftop_panorama", true)
			GameState.add_stat("confidence", 1)
			GameState.add_stat("discipline", 1)
			GameState.add_xp(25)
			AudioManager.play("trust", -6.0)
			if point_node and point_node.has_method("spawn_popup"):
				point_node.spawn_popup("+25 XP · +1 Conf · Skyline Milestone!", Color(1.0, 0.88, 0.42))
		GameState.notify("Panoramic Overlook: Move mouse or WASD to admire the city skyline. Press E or Esc to walk again.", "info")
	else:
		AudioManager.play("close", -10.0)
		player.global_position = Vector3(1.8, 27.0, 5.4)

func _is_player_in_room() -> bool:
	if GameState.current_building != "":
		return false
	if not player:
		return false
	var p := player.global_position
	if GameState.current_level == 1:
		return p.x >= -16.2 and p.x <= -8.6 and p.z >= 5.0 and p.z <= 12.6
	return p.x >= -18.2 and p.x <= -10.6 and p.z >= 5.0 and p.z <= 12.6

func _room_exit_point() -> Vector3:
	if GameState.current_level == 1:
		return Vector3(-12.4, 1.0, 4.0)
	return Vector3(-14.4, 1.0, 4.0)

func _room_entry_point() -> Vector3:
	if GameState.current_level == 1:
		return Vector3(-12.4, 1.0, 6.2)
	return Vector3(-14.4, 1.0, 6.2)

func _unhandled_input(event: InputEvent) -> void:
	if hud.dialogue_box.is_open() or hud.is_start_visible() or (hud.work_minigame and hud.work_minigame.is_active()) or (hud.minigame_hub and hud.minigame_hub.is_active()) or (hud.among_us_task and hud.among_us_task.is_active()):
		return
	if player and bool(player.get("panorama_mode")) and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("exit_room")):
		toggle_rooftop_panorama(nearby_interactable)
		if nearby_interactable and nearby_interactable.has_method("_refresh_badge"):
			nearby_interactable._refresh_badge()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("journal"):
		hud.toggle_journal()
		get_viewport().set_input_as_handled()
		return
	if GameState.current_building == "" and event.is_action_pressed("exit_room") and not GameState.ui_blocking:
		if _is_player_in_room():
			player.global_position = _room_exit_point()
			player.velocity = Vector3.ZERO
			if player.has_method("set_room_camera"):
				player.set_room_camera(false)
			AudioManager.play("open", -10.0)
			set_prompt("")
			get_viewport().set_input_as_handled()
			return
		elif player and player.global_position.z < 5.5 and player.global_position.z > 2.2:
			var ep := _room_entry_point()
			if absf(player.global_position.x - ep.x) < 2.2:
				player.global_position = ep
				player.velocity = Vector3.ZERO
				if player.has_method("set_room_camera"):
					player.set_room_camera(true)
				AudioManager.play("open", -10.0)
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
		hud.set_prompt("")
		hud.dialogue_box.open_dialogue(config)

func run_work_minigame(config: Dictionary) -> void:
	if hud and hud.work_minigame:
		hud.set_prompt("")
		hud.work_minigame.start_minigame(config)

func show_ending(level_num: int = 1) -> void:
	if hud:
		hud.show_ending(level_num)

func get_objective_target() -> Dictionary:
	if GameState.current_building != "" or not _active_level_node:
		return {}
	var target_name := ""
	var display_name := ""
	if GameState.current_level == 1:
		var f := GameState.flags
		if not f.learned_skill:
			target_name = "Laptop"; display_name = "Laptop"
		elif not f.did_practice_task:
			target_name = "PracticeDesk"; display_name = "Practice Desk"
		elif not f.helped_npc:
			target_name = "Sam"; display_name = "Sam"
		elif not f.met_maya:
			target_name = "Maya"; display_name = "Maya (Coworking)"
		elif not f.built_prototype:
			target_name = "PrototypeDesk"; display_name = "Prototype Desk"
		elif not f.demoed_product:
			target_name = "Sam"; display_name = "Sam"
		elif not f.first_customer:
			target_name = "Customer"; display_name = "Cafe Owner"
		elif not f.level_complete:
			target_name = "EndingTrigger"; display_name = "Apartment Door"
	else:
		var f2 := GameState.level2_flags
		if not f2.learned_specialty:
			target_name = "Laptop"; display_name = "Loft Laptop"
		elif not f2.helped_alex:
			target_name = "Alex"; display_name = "Alex's Boutique"
		elif not f2.mentored_leo:
			target_name = "Leo"; display_name = "Leo (Coworking)"
		elif not f2.landed_retainer:
			target_name = "Priya"; display_name = "Priya (Tech Hub)"
		elif not f2.level2_complete:
			target_name = "EndingTrigger"; display_name = "Loft Door"
	if target_name == "":
		return {}
	var node := _active_level_node.get_node_or_null(target_name)
	if node is Node3D:
		return {"name": display_name, "pos": (node as Node3D).global_position}
	return {}

func _process(delta: float) -> void:
	_day_time = fmod(_day_time + delta * _time_speed, 1.0)
	_apply_time_of_day()
	GameState.tick_run(delta)
	_update_music_state()
	if player and player.has_method("set_room_camera"):
		var in_room := _is_player_in_room()
		if in_room != player.room_camera_locked:
			player.set_room_camera(in_room)
	if GameState.current_building == "" and hud and not GameState.ui_blocking and nearby_interactable == null and player:
		var want_door_prompt := ""
		if not _is_player_in_room() and player.global_position.z < 5.5 and player.global_position.z > 2.2:
			var ep := _room_entry_point()
			if absf(player.global_position.x - ep.x) < 2.2:
				want_door_prompt = "Press Q to enter your room"
		elif _is_player_in_room() and player.global_position.z < 6.4:
			want_door_prompt = "Press Q to step outside to the street"
		if want_door_prompt != "":
			_door_prompt_active = true
			set_prompt(want_door_prompt)
		elif _door_prompt_active:
			_door_prompt_active = false
			set_prompt("")

func _update_music_state() -> void:
	if hud and hud.is_start_visible():
		AudioManager.play_music("menu")
		return
	if hud and hud.dialogue_box and hud.dialogue_box.is_open():
		AudioManager.play_music("dialogue")
		return
	if GameState.current_building != "":
		if GameState.current_floor == "rooftop":
			AudioManager.play_music("prototype")
		elif GameState.current_building == "stock_exchange":
			AudioManager.play_music("learning")
		else:
			AudioManager.play_music("apartment")
		return
	if GameState.current_level == 2:
		if GameState.level2_flags.level2_complete:
			AudioManager.play_music("ending")
		elif GameState.level2_flags.landed_retainer:
			AudioManager.play_music("victory")
		elif _is_player_in_room():
			AudioManager.play_music("apartment")
		else:
			AudioManager.play_music("downtown")
		return
	if GameState.flags.level_complete:
		AudioManager.play_music("ending")
	elif GameState.flags.first_customer:
		AudioManager.play_music("victory")
	elif GameState.flags.built_prototype:
		AudioManager.play_music("prototype")
	elif player and player.global_position.z < 3.5:
		AudioManager.play_music("neighbourhood")
	elif GameState.flags.learned_skill and not GameState.flags.did_practice_task:
		AudioManager.play_music("learning")
	else:
		AudioManager.play_music("apartment")

func _apply_time_of_day() -> void:
	var angle: float = lerp(-15.0, -165.0, _day_time)
	var height: float = sin(_day_time * PI)
	sun.rotation_degrees = Vector3(angle, -30.0 + sin(_day_time * TAU) * 18.0, 0.0)
	sun.light_energy = lerp(0.22, 1.15, clampf(height, 0.0, 1.0))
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
			env.fog_light_color = sky_mat.sky_horizon_color.lerp(Color(1.0, 0.88, 0.72), 0.28)
		env.ambient_light_energy = lerp(0.32, 0.74, clampf(height + 0.1, 0.0, 1.0))

func _run_auto_test() -> void:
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
	await _capture_test_shot(shot_dir, "00")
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
