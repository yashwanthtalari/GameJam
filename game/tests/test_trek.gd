extends SceneTree

## Mountain Trekking (2D pixel hanging-climb) validation — WINDOWED run.
## Drives the real flow: park Trailhead dialogue -> trek minigame opens ->
## grip physics climbs -> summit rewards + persistence -> descend path.
## Also checks the M-key town map overlay + journal growth visuals open.
## Run:  godot --path game -s res://tests/test_trek.gd

var failures := 0
var main: Node3D

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		printerr("FAIL: " + msg)

func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://_testshots/tour/%s.png" % label))
	print("SHOT ", label)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var GS: Node = root.get_node("GameState")
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _settle(6)
	main.hud.hide_start_screen()
	GS.reset_for_level1()
	main._load_level(1, false)
	await _settle(8)
	var player: CharacterBody3D = main.get_node("Player")

	# --- Coin breadcrumb trail toward Sam ---
	GS.flags["learned_skill"] = true
	GS.flags["did_practice_task"] = true
	player.global_position = Vector3(-12.3, 1.0, 2.0)
	await _settle(40)
	var coins: Array = main.get("_coin_pool")
	var visible_coins := 0
	for c in coins:
		if c.visible:
			visible_coins += 1
	_check(visible_coins >= 4, "Coin trail guides toward Sam (%d coins visible)" % visible_coins)
	await _shot("28_coin_trail")
	GS.flags["learned_skill"] = false
	GS.flags["did_practice_task"] = false

	# --- Full map overlay (M) ---
	main.hud.toggle_map()
	await _settle(6)
	_check(main.hud.is_map_visible(), "Full map overlay opens (M)")
	await _shot("26_town_map")
	main.hud.toggle_map()
	await _settle(3)
	_check(not main.hud.is_map_visible(), "Full map closes")

	# --- Journal growth visuals ---
	main.hud.toggle_journal()
	await _settle(10)
	_check(main.hud.get("_growth_bars").size() == 6, "Journal growth panel has 6 stat bars")
	_check(main.hud._growth_trust_box.get_child_count() >= 5, "Journal trust stars rendered for 5 contacts")
	await _shot("27_growth_panel")
	main.hud.toggle_journal()
	await _settle(3)

	# --- Trailhead -> trek minigame ---
	var th: Node = main._active_level_node.get_node_or_null("Trailhead")
	_check(th != null, "Trailhead signpost exists in Level 1 park")
	GS.energy = 100
	th.interact()
	await _settle(10)
	_check(main.hud.dialogue_box.is_open(), "Trailhead dialogue opens")
	await _shot("19c_trailhead_dialogue")
	var dlg: Node = main.hud.dialogue_box
	while dlg.is_open() and not dlg.has_choice("trek") and dlg._choice_buttons.is_empty():
		dlg._on_next_pressed()
		await _settle(2)
	_check(dlg.has_choice("trek"), "Trailhead offers the trek choice")
	dlg._select_choice("trek")
	await _settle(10)
	var trek: Node = main.hud.trek_minigame
	_check(trek != null and trek.is_active(), "Pixel trek minigame opened")
	_check(trek._holds.size() > 12, "Climb course generated (%d holds)" % trek._holds.size())
	await _shot("19d_mountain_base")

	# Grip-climb a few holds for real (physics + input path), then jump near summit.
	var start_idx: int = trek._hang_idx
	for i in 3:
		trek._try_grip()
		await _settle(20)
	_check(trek._hang_idx > start_idx, "Grip moves climb upward (%d -> %d)" % [start_idx, trek._hang_idx])
	await _shot("19e_mountain_trail")

	# Teleport the climber just under the summit hold and grip to the top.
	trek._hang_idx = trek._holds.size() - 2
	trek._pos = trek._holds[trek._hang_idx]
	trek._angle = 0.0
	trek._ang_vel = 0.0
	await _settle(6)
	trek._try_grip()
	await _settle(14)
	_check(trek._won, "Summit grip triggers the win state")
	await _shot("19g_summit")

	# Win timer finishes the trek -> rewards land via main's handler.
	var conf_before := int(GS.stats.get("confidence", 0))
	trek._win_timer = 0.05
	await _settle(30)
	_check(not trek.is_active(), "Trek overlay closed after summit")
	_check(int(GS.get_memory("trek", "summits", 0)) == 1, "Summit recorded (summits=1)")
	_check(int(GS.stats.get("confidence", 0)) > conf_before, "Summit grew Confidence")
	await _shot("19h_summit_claimed")

	# Persistence through save/load.
	GS.save_progress()
	var saved := int(GS.get_memory("trek", "summits", 0))
	GS.reset_for_level1()
	_check(int(GS.get_memory("trek", "summits", 0)) == 0, "Reset clears trek progress")
	_check(GS.load_progress(), "Save loaded cleanly")
	_check(int(GS.get_memory("trek", "summits", 0)) == saved, "Summit persists through save/load")

	# Descend path: start again and back out with Esc-equivalent finish.
	main._load_level(1, false)
	await _settle(8)
	trek.start_trek()
	await _settle(8)
	_check(trek.is_active(), "Second trek starts")
	trek._finish_trek()
	await _settle(6)
	_check(not trek.is_active(), "Descend closes the trek cleanly")
	_check(not GS.ui_blocking, "Input released after descend")

	print("TREK SUMMARY: failures=%d" % failures)
	main.free()
	await _settle()
	quit(1 if failures > 0 else 0)
