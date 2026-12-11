extends SceneTree

## Dev tool: plays through the game programmatically and saves a screenshot of
## every screen, dialogue and location for visual review.
## Needs a real window (not --headless):  godot --path . -s tests/shot_tour.gd
## Output: _testshots/tour/  (git-ignored)

const OUT_DIR := "res://_testshots/tour"

var main: Node3D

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

func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame

func _shot(label: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, label]))
	var spring: SpringArm3D = main.get_node("Player/CamPivot/SpringArm3D")
	print("SHOT %s | spring=%.2f | ui_blocking=%s | dialogue_open=%s" % [label, spring.get_hit_length(), _gs().ui_blocking, _dlg().is_open()])

## Stands the player at pos, looking at target (the camera follows behind),
## then waits for it to land so the camera boom settles as it does in real play.
func _place(pos: Vector3, target: Vector3) -> void:
	var p: CharacterBody3D = main.get_node("Player")
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var d := target - pos
	p.rotation = Vector3(0.0, atan2(-d.x, -d.z), 0.0)
	for i in 50:
		await physics_frame

func _open(node_name: String) -> void:
	_level().get_node(node_name).interact()
	await _settle()

func _next() -> void:
	_dlg()._on_next_pressed()
	await _settle()

func _choose(id: String) -> void:
	# Choices may sit on a later page: step through text pages until one offers choices.
	while _dlg().is_open() and not _dlg().has_choice(id) and _dlg()._choice_buttons.is_empty():
		_dlg()._on_next_pressed()
		await _settle(1)
	if _dlg().is_open() and _dlg().has_choice(id):
		_dlg()._select_choice(id)
	else:
		print("TOUR WARNING: choice '%s' not offered (dialogue open: %s)" % [id, _dlg().is_open()])
	await _settle()

func _run() -> void:
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _settle()
	await _shot("01_title")
	_hud().hide_start_screen()

	# --- Level 1 ---
	_gs().reset_for_level1()
	main._load_level(1, false)
	await _settle(8)
	await _shot("02_apartment_spawn")
	_place(Vector3(-12.4, 1.0, 12.4), Vector3(-13.0, 0.8, 5.0))
	await _settle(8)
	await _shot("03_apartment_room")

	await _open("Laptop")
	await _shot("04_laptop_choices")
	await _choose("web")
	_place(Vector3(-12.4, 1.0, 12.4), Vector3(-13.0, 0.8, 5.0))
	await _open("PracticeDesk")
	await _shot("05_practice_choices")
	await _choose("bakery")

	_place(Vector3(-3.0, 1.0, -1.5), Vector3(-6.0, 1.0, -6.5))
	await _settle(8)
	await _shot("06_street_sam_shop")
	await _open("Sam")
	await _shot("07_sam_first_page")
	await _next()
	await _next()
	await _shot("08_sam_choices")
	await _choose("understand")
	await _shot("09_sam_helped_reply")
	await _next()
	await _next()
	_place(Vector3(2.0, 1.0, 4.5), Vector3(-8.0, 1.0, -9.0))
	await _settle(8)
	await _shot("10_neighbourhood_wide")

	_place(Vector3(14.6, 1.0, 8.6), Vector3(15.6, 1.0, 6.2))
	await _settle(8)
	await _shot("11_coworking_maya")
	await _open("Maya")
	await _shot("12_maya_reply")
	await _next()
	await _next()
	await _open("PrototypeDesk")
	await _shot("13_prototype_choices")
	await _choose("build")

	_place(Vector3(-3.0, 1.0, -1.5), Vector3(-6.0, 1.0, -6.5))
	await _open("Sam")
	await _next()
	await _shot("14_sam_demo_choices")
	await _choose("demo")

	_place(Vector3(18.6, 1.0, -1.2), Vector3(22.5, 1.0, -7.0))
	await _settle(8)
	await _shot("15_cafe")
	await _open("Customer")
	await _next()
	await _shot("16_customer_choices")
	await _choose("deal_75")

	_hud().toggle_journal()
	await _shot("17_journal")
	_hud().toggle_journal()
	await _open("EndingTrigger")
	await _shot("18_ending")
	_hud().hide_ending()
	_hud().toggle_pause()
	await _shot("19_pause")
	_hud().toggle_pause()

	# --- Level 2 (sandbox entry, as the title-screen button does) ---
	main._on_start_level_requested(2)
	await _settle(8)
	await _shot("20_l2_loft_spawn")
	await _open("Laptop")
	await _shot("20b_l2_laptop_four_choices")
	await _dlg().close()
	_place(Vector3(-14.4, 1.0, 12.4), Vector3(-15.5, 0.8, 5.0))
	await _settle(8)
	await _shot("21_l2_loft_room")
	_place(Vector3(0.0, 1.0, 4.5), Vector3(-9.0, 2.0, -10.0))
	await _settle(8)
	await _shot("22_l2_street")
	await _open("Priya")
	await _next()
	await _shot("23_l2_priya_four_choices")
	await _dlg().close()
	await _open("Sam")
	await _shot("24_l2_sam_dialogue")

	print("TOUR_DONE")
	main.free()
	await _settle()
	quit(0)
