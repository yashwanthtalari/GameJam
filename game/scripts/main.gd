extends Node3D

## Root coordinator: swaps Level 1 / Level 2 scenes, routes dialogue & HUD, handles pause/journal/doorway shortcuts and music.

const BuildingRegistry := preload("res://scripts/building_registry.gd")

@onready var hud: Control = $UI/HUD
@onready var level_container: Node3D = $LevelContainer
@onready var interior_container: Node3D = $InteriorContainer
@onready var player: CharacterBody3D = $Player
@onready var sun: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var cinematic_cam: Camera3D = $CinematicCam

var nearby_interactable: Node = null
var _active_level_node: Node = null
var _active_interior_node: Node = null
var _day_time := 0.22 # 0..1 (warm golden morning -> afternoon -> evening)
var _time_speed := 0.0045 # gentle golden sun arc (~3.7 min per full day — calm, never rushed)
var _door_prompt_active := false

# Intro cinematic: camera shots + voiced narration of the whole story premise.
var _cinematic_active := false
var _cinematic_token := 0
var _cinematic_tween: Tween = null

## Each shot: camera drifts from "from" to "to" while aimed at "look", with one
## narrated line spoken aloud and shown as a subtitle for the shot's duration.
const INTRO_SHOTS := [
	{
		"from": Vector3(-30, 16, 20), "to": Vector3(-19, 12, 12), "look": Vector3(-4, 0, 0),
		"fov": 58.0, "dur": 4.2,
		"text": "In this town, the rule is simple: everything costs a favor.",
	},
	{
		"from": Vector3(-6, 3.2, -3), "to": Vector3(-10, 2.4, 1.5), "look": Vector3(-12.4, 1.2, 8),
		"fov": 55.0, "dur": 4.2,
		"text": "But someone has to be first. Someone who helps without asking for anything back.",
	},
	{
		"from": Vector3(-12.2, 2.6, 15.5), "to": Vector3(-13.2, 1.9, 13.0), "look": Vector3(-14.3, 0.9, 6.4),
		"fov": 52.0, "dur": 4.4,
		"text": "It starts in a small apartment, with a laptop, a blank page, and one small skill.",
	},
	{
		"from": Vector3(-0.5, 2.6, -0.5), "to": Vector3(-4, 2.1, -3.8), "look": Vector3(-6.5, 1.2, -7),
		"fov": 54.0, "dur": 4.4,
		"text": "Down the street, Sam's order form is broken. And trust is built one honest repair at a time.",
	},
	{
		"from": Vector3(9, 3.4, 3.5), "to": Vector3(12.5, 2.7, 6.5), "look": Vector3(15, 1.2, 10),
		"fov": 55.0, "dur": 4.4,
		"text": "At the coworking space, an idea becomes a prototype. And a prototype becomes an opportunity.",
	},
	{
		"from": Vector3(16.5, 2.8, -0.5), "to": Vector3(20, 2.2, -3), "look": Vector3(23.5, 1.2, -6),
		"fov": 54.0, "dur": 4.4,
		"text": "And at the corner café, a small skill turns into a first paying customer.",
	},
	{
		"from": Vector3(27, 9, 13), "to": Vector3(10, 17, 24), "look": Vector3(0, 0, 2),
		"fov": 60.0, "dur": 4.8,
		"text": "One small act at a time. This is how a town remembers what kindness is worth. One more day.",
	},
]

func _ready() -> void:
	add_to_group("main_controller")
	# Touch controls (mobile skill): self-hides on desktop, shows on touch devices.
	var tc_script := load("res://scripts/touch_controls.gd")
	if tc_script:
		var tc := CanvasLayer.new()
		tc.set_script(tc_script)
		add_child(tc)
	hud.start_level_requested.connect(_on_start_level_requested)
	GameState.trust_gained.connect(_on_trust_gained)
	GameState.player_emote_requested.connect(_on_player_emote_requested)
	hud.play_intro_requested.connect(_on_play_intro_requested)
	hud.restart_level_requested.connect(_on_restart_level_requested)
	if hud.has_signal("continue_saved_requested"):
		hud.continue_saved_requested.connect(_on_continue_saved_requested)
	_build_coin_trail()
	_load_level(1, false)
	_apply_time_of_day()
	var _is_auto_test: bool = ("--auto-test" in OS.get_cmdline_user_args()) or ("--auto-test" in OS.get_cmdline_args()) or FileAccess.file_exists("res://_auto_test.flag")
	if _is_auto_test:
		_run_auto_test()
	else:
		hud.show_start_screen()

## The "thank you!" moment: whenever an NPC's trust rises, that NPC waves with a
## heart burst and a thanks popup while the player celebrates — change someone's
## life should FEEL like something. Quick (~1.3 s) and purely additive.
func _on_trust_gained(npc_id: String, _old_val: int, new_val: int) -> void:
	if player and player.has_method("play_emote"):
		player.play_emote("Victory")
	var npc := _find_npc_node(npc_id)
	if npc:
		if npc.has_method("play_emote"):
			npc.play_emote("Wave")
		if npc.has_method("spawn_hearts"):
			npc.spawn_hearts(6)
		if npc.has_method("spawn_popup"):
			npc.spawn_popup("Thank you!  +%d Trust" % new_val, Color(1.0, 0.62, 0.78))
	AudioManager.play("trust", -8.0)

## Minigames and events ask for player emotes through GameState (single choke point).
func _on_player_emote_requested(anim_name: String) -> void:
	if player and player.has_method("play_emote"):
		player.play_emote(anim_name)

## Finds the live story-NPC node for an npc_memory id ("sam" -> node "Sam", etc.)
## in whichever level/interior is currently streamed.
func _find_npc_node(npc_id: String) -> Node:
	for root_node in [_active_level_node, _active_interior_node]:
		if root_node:
			var found := _find_node_named(root_node, npc_id.to_lower())
			if found:
				return found
	return null

func _find_node_named(node: Node, wanted_lower: String) -> Node:
	if node.name.to_lower() == wanted_lower:
		return node
	for c in node.get_children():
		var f := _find_node_named(c, wanted_lower)
		if f:
			return f
	return null

## Title-screen Level 1 button: load the level, then play the voiced intro film.
func _on_play_intro_requested() -> void:
	GameState.reset_for_level1()
	_load_level(1, false)
	play_intro_cinematic()

func _on_start_level_requested(level_num: int) -> void:
	if level_num == 1:
		GameState.reset_for_level1()
		_load_level(1, false)
	else:
		var from_sandbox: bool = not bool(GameState.flags.level_complete)
		GameState.prepare_level2(from_sandbox)
		_load_level(2, false)
	_apply_level_branding(level_num)

func _on_continue_saved_requested() -> void:
	if GameState.load_progress():
		_load_level(GameState.current_level, false)
		_apply_level_branding(GameState.current_level)
		GameState.notify("Welcome back! Day %d · %s" % [GameState.day, GameState.get_location_name()], "info")

func _on_restart_level_requested() -> void:
	if GameState.current_level == 1:
		GameState.reset_for_level1()
		_load_level(1, false)
	else:
		GameState.prepare_level2(true)
		_load_level(2, false)
	_apply_level_branding(GameState.current_level)
	GameState.start_run()

## Branded level transitions: intertitle card + player outfit for the new chapter.
## Visual-only (no ui_blocking) so tests/logic never wait on the card.
func _apply_level_branding(level_num: int) -> void:
	if player and player.has_method("apply_outfit"):
		player.apply_outfit(level_num == 2)
	if hud and hud.has_method("show_level_card"):
		hud.show_level_card(level_num)
	if level_num == 2:
		GameState.notify("Downtown look: sharper shirt for the big city.", "info")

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

## Mountain Trekking completion (pixel 2D hanging climb, hud.trek_minigame).
## Summit = achievement + character growth. Partial climb = small growth too:
## the mountain rewards showing up. All juice reuses the celebrate pipeline.
func _on_trek_finished(reached_top: bool, altitude_pct: float) -> void:
	var summits := int(GameState.get_memory("trek", "summits", 0))
	if reached_top:
		var first := summits == 0
		GameState.remember("trek", "summits", summits + 1)
		GameState.add_xp(60 if first else 35)
		GameState.add_stat("confidence", 2 if first else 1)
		GameState.add_stat("health", 1)
		GameState.add_stat("discipline", 1)
		GameState.restore_energy(15)
		if player and player.has_method("play_emote"):
			player.play_emote("Victory")
		if first:
			GameState.notify("ACHIEVEMENT: Summit Achiever — you planted your flag at the top!", "trust")
		else:
			GameState.notify("Summit #%d! The wind still argues. You win anyway." % (summits + 1), "trust")
	else:
		# Partial climb still counts: effort is growth too.
		var xp_gain := int(round(altitude_pct * 30.0))
		if xp_gain > 0:
			GameState.add_xp(xp_gain)
		if altitude_pct >= 0.5:
			GameState.add_stat("discipline", 1)
		GameState.notify("Descended at %d%% altitude. The mountain will keep. (+%d XP)" % [int(altitude_pct * 100.0), xp_gain], "info")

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

## Plays the whole-story intro: a sequence of cinematic camera shots, each with one
## line of narration spoken aloud (voice) and captioned as a subtitle. Skippable with
## E / Space / Enter / Esc / click. Hands control back to the player camera at the end.
func play_intro_cinematic() -> void:
	if _cinematic_active or not cinematic_cam:
		return
	if GameState.current_level != 1:
		return
	_cinematic_active = true
	_cinematic_token += 1
	var token := _cinematic_token
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if hud.has_method("set_cinematic_hud_hidden"):
		hud.set_cinematic_hud_hidden(true)
	if player and player.has_node("CamPivot/SpringArm3D/Camera3D"):
		(player.get_node("CamPivot/SpringArm3D/Camera3D") as Camera3D).current = false
	cinematic_cam.current = true
	AudioManager.play_music("menu")
	AudioManager.play_ambience("neighbourhood", -20.0)
	# Film framing: fade up from black through the letterbox bars.
	if hud.has_method("fade_screen"):
		hud.fade_screen(true, 0.05)
		hud.set_letterbox(true)
		hud.fade_screen(false, 1.1)
	# Brand sting: the sunrise logo holds the screen as the story begins
	# ("one more day" is spoken over it by the first narration line).
	if hud.has_method("show_logo_card"):
		hud.show_logo_card(2.3)
		AudioManager.prewarm_line("Narrator", str(INTRO_SHOTS[0]["text"]) if not INTRO_SHOTS.is_empty() else "")
		var logo_wait := 0.0
		while logo_wait < 2.3:
			if token != _cinematic_token or not _cinematic_active:
				return
			await get_tree().process_frame
			logo_wait += get_process_delta_time()
	_play_intro_shots(token)

func _play_intro_shots(token: int) -> void:
	# Pre-synthesize the first narration line off-thread so the voice starts with the shot.
	if not INTRO_SHOTS.is_empty():
		AudioManager.prewarm_line("Narrator", str(INTRO_SHOTS[0]["text"]))
	for shot_idx in range(INTRO_SHOTS.size()):
		var shot: Dictionary = INTRO_SHOTS[shot_idx]
		# Warm the NEXT line's audio while this shot plays (threaded synth, no freezes).
		if shot_idx + 1 < INTRO_SHOTS.size():
			AudioManager.prewarm_line("Narrator", str(INTRO_SHOTS[shot_idx + 1]["text"]))
		if token != _cinematic_token or not _cinematic_active:
			return
		var from_pos: Vector3 = shot["from"]
		var to_pos: Vector3 = shot["to"]
		var look_pos: Vector3 = shot["look"]
		var min_dur: float = float(shot["dur"])
		cinematic_cam.global_position = from_pos
		cinematic_cam.look_at(look_pos, Vector3.UP)
		cinematic_cam.fov = float(shot["fov"]) + 4.0
		if hud.has_method("show_narration"):
			hud.show_narration(str(shot["text"]))
		AudioManager.speak_line("Narrator", str(shot["text"]))
		# The VOICE drives the timing: hold the shot until the line has actually
		# finished (polled), with the estimated duration as the camera-move length
		# and a short breathing tail. The game never runs ahead of the narration.
		var voice_len := AudioManager.voice_duration_for("Narrator", str(shot["text"]))
		var hold := maxf(min_dur, voice_len + 0.9)
		if _cinematic_tween and _cinematic_tween.is_valid():
			_cinematic_tween.kill()
		_cinematic_tween = create_tween()
		_cinematic_tween.set_parallel(true)
		_cinematic_tween.tween_property(cinematic_cam, "global_position", to_pos, hold).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_cinematic_tween.tween_property(cinematic_cam, "fov", float(shot["fov"]), hold).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var elapsed := 0.0
		while elapsed < hold:
			if token != _cinematic_token or not _cinematic_active:
				return
			await get_tree().process_frame
			elapsed += get_process_delta_time()
		# Safety net: if synthesis took long and the voice is STILL playing, wait for
		# it to finish (capped) so a line is never cut off mid-sentence.
		var extra := 0.0
		while AudioManager.is_speaking() and extra < 6.0:
			if token != _cinematic_token or not _cinematic_active:
				return
			await get_tree().process_frame
			extra += get_process_delta_time()
	if token == _cinematic_token and _cinematic_active:
		# Story told — close on the sunrise artwork before handing over control.
		_end_intro_cinematic(true)

func skip_intro_cinematic() -> void:
	if not _cinematic_active:
		return
	_cinematic_token += 1
	_end_intro_cinematic(false)

func _end_intro_cinematic(show_end_card: bool = false) -> void:
	# (show_end_card: true only on a full playthrough — skips go straight in.)
	if not _cinematic_active:
		return
	_cinematic_active = false
	if _cinematic_tween and _cinematic_tween.is_valid():
		_cinematic_tween.kill()
	_cinematic_tween = null
	AudioManager.stop_speaking()
	# Close the film: fade to black, hold the sunrise artwork ("the story ends,
	# the day begins"), retract the letterbox, then hand over control.
	if hud.has_method("fade_screen"):
		hud.fade_screen(true, 0.8)
		await get_tree().create_timer(0.85).timeout
	if show_end_card and hud.has_method("show_logo_card"):
		hud.show_logo_card(1.9)
		await get_tree().create_timer(1.95).timeout
	if cinematic_cam:
		cinematic_cam.current = false
	if player and player.has_node("CamPivot/SpringArm3D/Camera3D"):
		(player.get_node("CamPivot/SpringArm3D/Camera3D") as Camera3D).current = true
	if hud.has_method("hide_narration"):
		hud.hide_narration()
	if hud.has_method("set_letterbox"):
		hud.set_letterbox(false)
	if hud.has_method("set_cinematic_hud_hidden"):
		hud.set_cinematic_hud_hidden(false)
	if hud.has_method("fade_screen"):
		hud.fade_screen(false, 0.7)
	GameState.ui_blocking = false
	GameState.notify("Tip: follow the golden compass — the Laptop in your apartment is first (E).", "info")

func is_cinematic_active() -> bool:
	return _cinematic_active

func _unhandled_input(event: InputEvent) -> void:
	if _cinematic_active:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed):
			skip_intro_cinematic()
			get_viewport().set_input_as_handled()
		return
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
	if event.is_action_pressed("map"):
		hud.toggle_map()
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

# --- Coin breadcrumb trail (Fall-Guys pop guidance toward the objective) -----
# A pool of spinning gold coins floats along the route from the player to the
# current objective (Sam, Maya, the café...). Purely decorative guidance — never
# collectible, so the economy and every test invariant stay untouched.
var _coin_pool: Array[MeshInstance3D] = []
var _coin_root: Node3D = null
var _coin_time := 0.0
const COIN_MAX := 22
const COIN_SPACING := 2.4
const COIN_MAX_DIST := 34.0

func _build_coin_trail() -> void:
	_coin_root = Node3D.new()
	_coin_root.name = "CoinTrail"
	add_child(_coin_root)
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.26
	coin_mesh.bottom_radius = 0.26
	coin_mesh.height = 0.07
	coin_mesh.radial_segments = 18
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.8, 0.25)
	gold.metallic = 0.85
	gold.roughness = 0.25
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.72, 0.2)
	gold.emission_energy_multiplier = 0.7
	for i in COIN_MAX:
		var c := MeshInstance3D.new()
		c.mesh = coin_mesh
		c.material_override = gold
		c.visible = false
		_coin_root.add_child(c)
		_coin_pool.append(c)

func _update_coin_trail(delta: float) -> void:
	_coin_time += delta
	var show := false
	var origin := Vector3.ZERO
	var target := Vector3.ZERO
	if player and GameState.current_building == "" and not GameState.ui_blocking and _is_player_outdoor():
		var info := get_objective_target()
		if not info.is_empty():
			origin = player.global_position
			target = info["pos"]
			var dist := Vector2(target.x - origin.x, target.z - origin.z).length()
			show = dist > 3.0
	if not show:
		for c in _coin_pool:
			c.visible = false
		return
	# Street route (no through-house shortcuts): player -> EW avenue (z=0) ->
	# across to the target's street -> target. Coins walk this polyline.
	var route: Array[Vector2] = [
		Vector2(origin.x, origin.z),
		Vector2(origin.x, 0.0),
		Vector2(target.x, 0.0),
		Vector2(target.x, target.z),
	]
	# Drop degenerate legs (already on the avenue / aligned street).
	var pts: Array[Vector2] = []
	for rp in route:
		if pts.is_empty() or pts[pts.size() - 1].distance_to(rp) > 0.5:
			pts.append(rp)
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	if total < 3.0:
		for c in _coin_pool:
			c.visible = false
		return
	var count := mini(COIN_MAX, int(minf(total, COIN_MAX_DIST) / COIN_SPACING))
	for i in _coin_pool.size():
		var c := _coin_pool[i]
		if i >= count:
			c.visible = false
			continue
		c.visible = true
		var along := float(i + 1) * COIN_SPACING
		var p2 := _point_along_polyline(pts, along)
		var p := Vector3(p2.x, 1.15 + sin(_coin_time * 3.0 + float(i) * 0.7) * 0.09, p2.y)
		# Smooth-follow so trail reshapes glide instead of popping when turning.
		if c.global_position.distance_squared_to(p) > 900.0:
			c.global_position = p
		else:
			c.global_position = c.global_position.lerp(p, minf(1.0, delta * 6.0))
		# Face-on spin, the classic coin shimmer.
		c.rotation_degrees = Vector3(90.0, rad_to_deg(_coin_time * 2.2 + float(i) * 0.4), 0.0)
		var s := 1.0 + sin(_coin_time * 3.0 + float(i) * 0.7) * 0.08
		c.scale = Vector3(s, s, s)

## Point at `dist` metres along a 2D polyline (xz kept in Vector2.x/.y).
func _point_along_polyline(pts: Array, dist: float) -> Vector2:
	var acc := 0.0
	for i in range(pts.size() - 1):
		var seg_len: float = pts[i].distance_to(pts[i + 1])
		if acc + seg_len >= dist:
			var t := 0.0 if seg_len < 0.001 else (dist - acc) / seg_len
			return (pts[i] as Vector2).lerp(pts[i + 1], t)
		acc += seg_len
	return pts[pts.size() - 1]

func _is_player_outdoor() -> bool:
	# On the street (not inside the apartment/loft rooms) when the player camera is free.
	return player != null and not bool(player.get("room_camera_locked"))

func _process(delta: float) -> void:
	_update_coin_trail(delta)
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
	# Mobile brightness normalization: the Compatibility renderer + candy grade
	# (exposure 1.06 / saturation 1.26 tuned for desktop Forward+) renders blown
	# out on phones. Pull exposure/saturation/sun down to a normal, calm grade.
	var is_mobile: bool = OS.has_feature("mobile")
	sun.light_energy = lerp(0.38, 1.15, clampf(height, 0.0, 1.0)) * (0.82 if is_mobile else 1.0)
	sun.light_color = Color.from_hsv(lerp(0.07, 0.11, height), lerp(0.30, 0.08, height), 1.0)
	var env := world_env.environment
	if env:
		var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
		if sky_mat:
			var top_day := Color(0.2, 0.55, 0.98)
			var top_night := Color(0.05, 0.08, 0.16)
			var hor_day := Color(0.72, 0.88, 0.99)
			var hor_night := Color(0.14, 0.16, 0.24)
			var k: float = clampf(height + 0.15, 0.0, 1.0)
			sky_mat.sky_top_color = top_night.lerp(top_day, k)
			sky_mat.sky_horizon_color = hor_night.lerp(hor_day, clampf(height + 0.1, 0.0, 1.0))
			sky_mat.ground_horizon_color = Color(0.22, 0.24, 0.28).lerp(Color(0.55, 0.62, 0.58), clampf(height + 0.1, 0.0, 1.0))
			env.fog_light_color = sky_mat.sky_horizon_color.lerp(Color(1.0, 0.88, 0.72), 0.28)
		env.ambient_light_energy = lerp(0.46, 0.74, clampf(height + 0.1, 0.0, 1.0)) * (0.85 if is_mobile else 1.0)
		if is_mobile:
			env.tonemap_exposure = 0.9
			env.adjustment_enabled = true
			env.adjustment_saturation = 1.08
			env.adjustment_contrast = 1.02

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
