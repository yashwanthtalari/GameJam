extends SceneTree

## Dev tool: runs ONE MORE DAY in a real window and captures every UI screen,
## room, building, street, NPC, and dialogue for the PDF visual report.
## Run:  godot --path game -s tests/shot_tour.gd

const OUT_DIR := "res://_testshots/tour"

var main: Node3D
var _overview_cam: Camera3D

func _init() -> void:
	call_deferred("_run")

func _gs() -> Node:
	return root.get_node("GameState")

func _hud() -> Control:
	return main.hud

func _dlg() -> Node:
	return main.hud.dialogue_box

func _level() -> Node:
	return main._active_level_node

func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame

func _shot(label: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, label]))
	print("SHOT ", label)

func _shot_overview(label: String, from: Vector3, to: Vector3, fov: float = 48.0) -> void:
	if _overview_cam == null:
		_overview_cam = Camera3D.new()
		root.add_child(_overview_cam)
	var prev_cam := main.get_node("Player/CamPivot/SpringArm3D/Camera3D") as Camera3D
	_overview_cam.global_position = from
	_overview_cam.look_at(to, Vector3.UP)
	_overview_cam.fov = fov
	_overview_cam.current = true
	await _settle(6)
	await _shot(label)
	if prev_cam:
		prev_cam.current = true
	await _settle(2)

func _place(pos: Vector3, target: Vector3) -> void:
	if _dlg().is_open():
		_dlg().close()
		await _settle(2)
	var p: CharacterBody3D = main.get_node("Player")
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := target - pos
	p.rotation = Vector3(0.0, atan2(-d.x, -d.z), 0.0)
	for i in 45:
		await physics_frame

func _find_named(node_name: String) -> Node:
	var n := _level().get_node_or_null(node_name)
	if n:
		return n
	var interior: Node3D = main.get_node_or_null("InteriorContainer")
	if interior:
		for c in interior.get_children():
			var f := c.get_node_or_null(node_name)
			if f:
				return f
	return null

func _open(node_name: String) -> void:
	_find_named(node_name).interact()
	await _settle(12)
	if _dlg().is_open():
		_dlg().modulate.a = 1.0
		_dlg()._finish_typing()
		await _settle(2)

func _next() -> void:
	_dlg()._on_next_pressed()
	await _settle(12)
	if _dlg().is_open():
		_dlg().modulate.a = 1.0
		_dlg()._finish_typing()
		await _settle(2)

func _finish_minigame_if_open(capture_label: String = "") -> void:
	var mg: Node = _hud().work_minigame
	if mg and mg.is_active():
		await _settle(3)
		if capture_label != "":
			await _shot(capture_label)
		mg._perfect_hits = 3
		mg._total_score = 6
		mg._finish_minigame()
		await _settle(3)

func _choose(id: String, minigame_shot: String = "") -> void:
	while _dlg().is_open() and not _dlg().has_choice(id) and _dlg()._choice_buttons.is_empty():
		_dlg()._on_next_pressed()
		await _settle(1)
	if _dlg().is_open() and _dlg().has_choice(id):
		_dlg()._select_choice(id)
	await _settle(4)
	await _finish_minigame_if_open(minigame_shot)

func _run() -> void:
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_gs().run_mode = "story"
	await _settle(4)

	# 1. Title, Settings, Credits
	await _shot("01_title")
	_hud().start_overlay.visible = false
	_hud().settings_overlay.visible = true
	await _settle(3)
	await _shot("01b_settings")
	_hud().settings_overlay.visible = false
	_hud().credits_overlay.visible = true
	await _settle(3)
	await _shot("01c_credits")
	_hud().credits_overlay.visible = false
	_hud().hide_start_screen()

	# --- Level 1 ---
	_gs().reset_for_level1()
	main._load_level(1, false)
	await _settle(8)
	await _shot("02_apartment_spawn")
	_place(Vector3(-12.4, 1.0, 12.2), Vector3(-13.0, 0.8, 5.0))
	await _settle(6)
	await _shot("03_apartment_room")

	await _shot_overview("01d_l1_overview", Vector3(-26.0, 22.0, 30.0), Vector3(4.0, 0.0, 0.0), 50.0)

	await _open("Laptop")
	await _shot("04_laptop_choices")
	await _choose("web", "04b_work_minigame")
	await _open("PracticeDesk")
	await _shot("05_practice_choices")
	await _choose("bakery")

	_place(Vector3(-3.0, 1.0, -1.5), Vector3(-6.0, 1.0, -6.5))
	await _shot("06_street_sam_shop")
	await _open("Sam")
	await _shot("07_sam_first_page")
	await _next()
	await _next()
	await _shot("08_sam_choices")
	await _choose("understand")
	await _shot("09_sam_helped_reply")
	_dlg().close()
	await _settle(2)

	_place(Vector3(2.0, 1.0, 4.5), Vector3(-8.0, 1.0, -9.0))
	await _shot("10_neighbourhood_wide")

	_place(Vector3(14.6, 1.0, 6.4), Vector3(14.8, 1.0, 11.0))
	await _shot("11_coworking_maya")
	await _open("Maya")
	await _shot("12_maya_reply")
	_dlg().close()
	await _settle(2)
	await _open("PrototypeDesk")
	await _shot("13_prototype_choices")
	await _choose("build")

	_place(Vector3(-3.0, 1.0, -1.5), Vector3(-6.0, 1.0, -6.5))
	await _open("Sam")
	await _next()
	await _shot("14_sam_demo_choices")
	await _choose("demo")

	await _shot_overview("14b_l1_park", Vector3(23.2, 6.4, 13.8), Vector3(25.5, 0.5, 20.6), 46.0)

	# Rune Stone hero shot (reference framing: low, face-on, fountain foreground).
	_place(Vector3(24.6, 1.0, 19.4), Vector3(23.8, 2.2, 24.4))
	await _shot("31_rune_stone")
	await _open("RuneStone")
	await _shot("31b_rune_kneel")
	_dlg().close()
	await _settle(2)

	_place(Vector3(18.6, 1.0, -1.2), Vector3(22.5, 1.0, -7.0))
	await _shot("15_cafe")
	await _open("Barista")
	await _shot("15b_barista_espresso")
	_dlg().close()
	await _settle(2)
	await _open("Customer")
	await _next()
	await _shot("16_customer_choices")
	await _choose("deal_75")

	_hud().toggle_journal()
	await _settle(3)
	await _shot("17_journal")
	_hud().toggle_journal()
	await _open("EndingTrigger")
	await _settle(3)
	await _shot("18_ending")
	_hud().hide_ending()
	_hud().toggle_pause()
	await _settle(3)
	await _shot("19_pause")
	_hud().toggle_pause()

	# --- Full town map (M) + visual growth panel ---
	_hud().toggle_map()
	await _settle(6)
	await _shot("26_town_map")
	_hud().toggle_map()
	await _settle(3)
	_hud().toggle_journal()
	await _settle(10)
	await _shot("27_growth_panel")
	_hud().toggle_journal()
	await _settle(3)

	# --- Mountain Trekking (2D pixel hanging climb) ---
	_place(Vector3(25.5, 1.0, 16.0), Vector3(24.2, 0.8, 18.2))
	await _shot("19b_trailhead")
	await _open("Trailhead")
	await _shot("19c_trailhead_dialogue")
	await _choose("trek")
	await _settle(10)
	await _shot("19d_mountain_base")
	var trek: Node = _hud().trek_minigame
	if trek and trek.is_active():
		for gi in 3:
			trek._try_grip()
			await _settle(18)
		await _shot("19e_mountain_trail")
		trek._hang_idx = trek._holds.size() - 2
		trek._pos = trek._holds[trek._hang_idx]
		trek._try_grip()
		await _settle(14)
		await _shot("19g_summit")
		if trek.is_active():
			trek._finish_trek()
			await _settle(6)
	await _shot("19h_summit_claimed")

	# --- Level 2 ---
	main._on_start_level_requested(2)
	await _settle(20)
	await _shot("29_level2_card")
	# Wait out the branded intertitle (~2.4s) before gameplay shots.
	for i in 170:
		await process_frame
	await _shot("20_l2_loft_spawn")
	await _open("Laptop")
	await _shot("20b_l2_laptop_four_choices")
	await _choose("UX Design")
	_place(Vector3(-14.4, 1.0, 12.2), Vector3(-15.5, 0.8, 5.0))
	await _shot("21_l2_loft_room")

	await _shot_overview("20a_l2_overview", Vector3(-28.0, 24.0, 32.0), Vector3(4.0, 0.0, -1.0), 50.0)

	_place(Vector3(-4.0, 1.0, 4.5), Vector3(-9.0, 1.5, -9.0))
	await _shot("22_l2_street")
	_place(Vector3(-9.0, 1.0, -2.5), Vector3(-12.0, 1.5, -9.5))
	await _open("Alex")
	await _next()
	await _shot("22b_l2_alex_boutique")
	await _choose("specialty")

	_place(Vector3(16.0, 1.0, 5.5), Vector3(18.2, 1.0, 7.6))
	await _open("Leo")
	await _next()
	await _shot("22c_l2_leo_mentor")
	await _choose("mentor")
	_level().get_node("Leo")._play_default_idle()
	await _settle(4)

	_place(Vector3(12.6, 1.0, 5.0), Vector3(13.0, 1.0, 6.75))
	await _open("PrototypeDesk")
	await _shot("22d_l2_gig_board")
	await _choose("gig_a")

	await _open("Bed")
	await _choose("sleep")

	_place(Vector3(19.5, 1.0, 10.0), Vector3(23.0, 1.5, 10.0))
	await _open("Priya")
	await _next()
	await _shot("23_l2_priya_four_choices")
	await _choose("sign")

	await _open("Sam")
	await _shot("24_l2_sam_dialogue")
	_dlg().close()
	await _settle(2)

	await _open("EndingTrigger")
	await _settle(3)
	await _shot("25_l2_ending")

	print("TOUR_DONE")
	main.free()
	await _settle()
	quit(0)
