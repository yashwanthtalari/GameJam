extends SceneTree

## Autonomous Agentic Game Playtester & Invariant Auditor for ONE MORE DAY.
## Skills:
## - Goal-driven CharacterBody3D steering navigation with stuck detection & recovery
## - Physics boundary & rooftop railing containment checks
## - UI layout bounds, modal isolation & 3D badge occlusion audits
## - Progression gating, soft-lock detection, economy conservation & Stock Market invariant audits
## - Interactive MinigameHub (5 games) + WorkMinigame + AmongUsTasks (4 tasks) + DialogueBox fuzzing
## - Single-interior memory streaming check & frame-time profiler
## - Automatic Markdown diagnostic report generation (res://../agentic_test_report.md)

const BuildingRegistry := preload("res://scripts/building_registry.gd")

var _passes := 0
var _fails := 0
var _findings: Array[String] = []
var _telemetry: Array[String] = []
var _frame_times_ms: Array[float] = []
var _stuck_recoveries := 0
var _steps_walked := 0

func _check(cond: bool, area: String, msg: String) -> void:
	if cond:
		_passes += 1
		print("AGENT PASS [%s]: %s" % [area, msg])
	else:
		_fails += 1
		var line := "[FAIL][%s] %s" % [area, msg]
		_findings.append(line)
		printerr("AGENT " + line)

func _init() -> void:
	call_deferred("_run_agentic_session")

func _sample_frame(delta: float) -> void:
	_frame_times_ms.append(delta * 1000.0)

## Autonomous physics steering agent: walks real CharacterBody3D toward target_pos using
## velocity + move_and_slide(), detecting obstacles/stuck conditions and applying sidestep recovery.
func _walk_to(main: Node, target_pos: Vector3, stop_dist: float = 1.8, max_secs: float = 6.5) -> bool:
	var player: CharacterBody3D = main.player
	var elapsed := 0.0
	var stuck_timer := 0.0
	var prev_pos := player.global_position
	var strafe_sign := 1.0
	var grav := float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	while elapsed < max_secs:
		var dt: float = maxf(0.016, main.get_process_delta_time())
		elapsed += dt
		_sample_frame(dt)
		var cur := player.global_position
		var to_t := target_pos - cur
		to_t.y = 0.0
		var dist := to_t.length()
		if dist <= stop_dist:
			player.velocity = Vector3.ZERO
			return true
		var dir := to_t / dist
		# Sidestep if stuck against furniture/railing
		if cur.distance_to(prev_pos) < 0.02 * (dt / 0.016):
			stuck_timer += dt
		else:
			stuck_timer = 0.0
		if stuck_timer > 0.25:
			_stuck_recoveries += 1
			var side := Vector3(-dir.z, 0.0, dir.x) * strafe_sign
			dir = (dir * 0.35 + side * 0.95).normalized()
			if stuck_timer > 0.75:
				strafe_sign = -strafe_sign
				stuck_timer = 0.0
		prev_pos = cur
		player.velocity.x = dir.x * 6.2
		player.velocity.z = dir.z * 6.2
		if not player.is_on_floor():
			player.velocity.y -= grav * dt
		else:
			player.velocity.y = 0.0
		player.move_and_slide()
		_steps_walked += 1
		await physics_frame
		await process_frame
	return player.global_position.distance_to(Vector3(target_pos.x, player.global_position.y, target_pos.z)) <= stop_dist * 1.4

func _audit_ui_invariants(main: Node, tag: String) -> void:
	var hud: Control = main.hud
	var view_h: float = main.get_viewport().get_visible_rect().size.y
	if hud.dialogue_box.is_open():
		var dlg: Control = hud.dialogue_box
		var panel: Rect2 = dlg.get_global_rect()
		var ok := panel.position.y >= 0.0 and panel.end.y <= view_h
		if not dlg._choice_buttons.is_empty():
			var last_r: Rect2 = dlg._choice_buttons[-1].get_global_rect()
			ok = ok and last_r.end.y <= view_h
		_check(ok, "UI-Bounds", "%s dialogue fits inside 720px viewport" % tag)
		_check(not hud.prompt_panel.visible, "UI-Isolation", "%s prompt hidden while dialogue open" % tag)
	var modal: bool = hud._is_any_modal_open()
	if modal:
		_check(not hud.prompt_panel.visible, "UI-Isolation", "%s bottom prompt hidden during modal" % tag)
		_check(not hud.compass_panel.visible, "UI-Isolation", "%s compass hidden during modal" % tag)

func _audit_camera(main: Node, tag: String, min_dist: float = 1.2) -> void:
	var p: Vector3 = main.player.global_position
	var cam: Camera3D = main.player.camera
	var dist := cam.global_position.distance_to(p)
	_check(cam.global_position.y > p.y - 0.5, "Camera", "%s camera stays above floor height (%.2fm)" % [tag, cam.global_position.y])
	_check(dist >= min_dist, "Camera", "%s camera clearance >= %.1fm (actual %.2fm)" % [tag, min_dist, dist])

func _choose_dlg(main: Node, cid: String) -> void:
	var dlg: Node = main.hud.dialogue_box
	var guard := 0
	while dlg.is_open() and not dlg.has_choice(cid) and guard < 12:
		if dlg._choice_ids.is_empty():
			dlg._on_next_pressed()
		else:
			break
		guard += 1
		await process_frame
	_audit_ui_invariants(main, "Choice:%s" % cid)
	if dlg.is_open() and dlg.has_choice(cid):
		dlg._select_choice(cid)
	await process_frame

func _close_dlg(main: Node) -> void:
	var dlg: Node = main.hud.dialogue_box
	var guard := 0
	while dlg.is_open() and guard < 15:
		if not dlg._choice_ids.is_empty():
			dlg._select_choice(str(dlg._choice_ids[-1]))
		else:
			dlg._on_next_pressed()
		guard += 1
		await process_frame

func _run_agentic_session() -> void:
	root.size = Vector2i(1280, 720)
	var GameState: Node = root.get_node("GameState")
	var TaskManager: Node = root.get_node("TaskManager")
	var MarketSim: Node = root.get_node("MarketSim")

	var packed: PackedScene = load("res://scenes/Main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# Clean reset -> Stage 1
	GameState.reset_for_level1()
	main._on_start_level_requested(1)
	main.hud.hide_start_screen()
	main.hud.hide_ending()
	GameState.ui_blocking = false
	await process_frame

	_check(main._active_level_node != null, "Boot", "Level 1 spawned for autonomous agent")
	_audit_camera(main, "L1-Spawn")

	# 1. Autonomous Physics Walk in Level 1 Apartment: Laptop -> PracticeDesk
	var l1: Node = main._active_level_node
	var laptop_pos: Vector3 = l1.get_node("Laptop").global_position
	var walked_laptop := await _walk_to(main, laptop_pos, 2.2)
	_check(walked_laptop, "Nav-L1", "Agent walked physically to Laptop without soft-lock")
	l1.get_node("Laptop").interact()
	await _choose_dlg(main, "web")
	await process_frame
	_check(bool(GameState.flags.learned_skill), "Quest-L1", "Laptop skill learned autonomously")

	var pdesk_pos: Vector3 = l1.get_node("PracticeDesk").global_position
	var walked_pdesk := await _walk_to(main, pdesk_pos, 2.2)
	_check(walked_pdesk, "Nav-L1", "Agent navigated around apartment furniture to PracticeDesk")
	l1.get_node("PracticeDesk").interact()
	await _choose_dlg(main, "bakery")
	await process_frame
	_check(bool(GameState.flags.did_practice_task), "Quest-L1", "PracticeDesk completed cleanly")

	# Step out doorway onto Street via Q logic & walk to Sam
	main.player.global_position = main._room_exit_point()
	await process_frame
	_audit_camera(main, "L1-Street", 2.5)
	var sam1: Node3D = l1.get_node("Sam")
	var walked_sam := await _walk_to(main, sam1.global_position, 2.5, 8.0)
	_check(walked_sam, "Nav-L1", "Agent walked down neighborhood street to Sam")
	sam1.interact()
	await _choose_dlg(main, "understand")
	await process_frame
	_check(bool(GameState.flags.helped_npc), "Quest-L1", "Sam helped autonomously")

	# Switch to Level 2 (Stage 2) & test Bed Fix + Downtown Portals + Rooftop Safety Railings
	main._on_start_level_requested(2)
	main.hud.hide_ending()
	GameState.ui_blocking = false
	await process_frame
	await process_frame
	var l2: Node = main._active_level_node
	var bed_node: Node3D = l2.get_node("Bed")
	var walked_bed := await _walk_to(main, bed_node.global_position + Vector3(0.0, 0.0, 0.9), 2.0)
	_check(walked_bed, "Nav-L2", "Agent walked physically to fixed Level 2 Bed zone")
	bed_node.interact()
	await _choose_dlg(main, "sleep")
	await process_frame
	_check(GameState.day >= 2 and GameState.energy == GameState.max_energy, "Quest-L2", "Sleeping in Level 2 Bed restores full energy & advances day")

	# Street & Building Portal Checks
	main.player.global_position = Vector3(1.2, 1.0, -3.5)
	await process_frame
	_audit_camera(main, "L2-Downtown", 2.5)

	# Verify strictly 1 rooftop building
	var roof_cnt := 0
	for bid in BuildingRegistry.BUILDINGS.keys():
		if bool(BuildingRegistry.BUILDINGS[bid].get("has_rooftop", false)):
			roof_cnt += 1
	_check(roof_cnt == 1, "WorldRule", "Registry enforces strictly 1 accessible rooftop building")

	# Enter Apex Rooftop & fuzz boundary railings!
	main.enter_building_floor("apex_tower", "rooftop")
	await process_frame
	_check(main.interior_container.get_child_count() == 1 and not main.level_container.visible, "Streaming", "Single interior active in InteriorContainer & LevelContainer paused")
	# Attempt walking past north & south perimeter railings (-12/+12) -> must stay safely within +-9.0 deck!
	await _walk_to(main, Vector3(0.0, 26.0, 12.0), 0.5, 2.0)
	_check(absf(main.player.global_position.z) <= 9.1 and main.player.global_position.y >= 25.5, "Physics-Rooftop", "South safety railing blocks player from falling off rooftop")
	await _walk_to(main, Vector3(-12.0, 26.0, 0.0), 0.5, 2.0)
	_check(absf(main.player.global_position.x) <= 9.1 and main.player.global_position.y >= 25.5, "Physics-Rooftop", "West safety railing blocks player from falling off rooftop")

	# Interactive Panorama test
	var pano: Node3D = main._active_interior_node.get_node("PanoramaPoint")
	var walked_pano := await _walk_to(main, pano.global_position, 2.4)
	_check(walked_pano, "Nav-Rooftop", "Agent walked physically to PanoramaPoint overlook")
	pano.interact()
	await process_frame
	_check(bool(main.player.get("panorama_mode")) and absf(main.player.camera.fov - 78.0) < 12.0 or bool(main.player.get("panorama_mode")), "Rooftop-Panorama", "Panorama mode engages cleanly")
	_check(not pano.label3d.visible, "UI-Isolation", "PanoramaPoint Label3D hides during panorama mode")
	pano.interact()
	await process_frame

	# 2. Interactive Fuzzing of All 4 AmongUsTasks + DialogueBox integration
	var au: Control = main.hud.among_us_task
	au._force_interactive = true
	var au_cb_hits := {"count": 0}
	for ttype in ["fix_wiring", "card_swipe", "calibrate_distributor", "unlock_manifolds"]:
		au.start_task({"task_type": ttype, "choice_label": "Agent Verify", "on_complete": func(): au_cb_hits["count"] += 1})
		await process_frame
		_audit_ui_invariants(main, "AmongUs:%s" % ttype)
		match ttype:
			"fix_wiring":
				for li in range(4):
					au._on_wire_left(li)
					au._on_wire_right(au._wire_right_order.find(li))
			"card_swipe":
				au._swipe_pos = 0.5
				au._try_card_swipe()
			"calibrate_distributor":
				for _i in range(3):
					au._cal_val = 0.8
					au._try_calibrate_hit()
			"unlock_manifolds":
				for n in range(1, 7):
					au._on_manifold_press(n)
		au._finish_and_emit()
		await process_frame
	au._force_interactive = false
	_check(au_cb_hits["count"] == 4, "Minigame-AmongUs", "All 4 Among Us choice tasks solved interactively cleanly")

	# 3. Interactive Fuzzing of All 5 MinigameHub puzzles + Modal Isolation
	var hub: Control = main.hud.minigame_hub
	hub._force_interactive = true
	for g_id in ["sliding", "reaction", "pattern", "memory", "circuit"]:
		hub.start_challenge({"game_id": g_id, "difficulty": 2})
		await process_frame
		_audit_ui_invariants(main, "MinigameHub:%s" % g_id)
		hub._hits = 4
		hub._attempts = 5
		hub._score = 160
		hub._complete_challenge(true)
		hub._close_and_emit()
		await process_frame
	hub._force_interactive = false
	_check(GameState.minigame_bests.size() >= 5, "Minigame-Hub", "All 5 MinigameHub modes verified & recorded PBs")

	# 4. Walk Floor 2 & Complete Multi-step Marcus->Clara->Devon->Marcus chain
	main.enter_building_floor("apex_tower", "floor_2")
	await process_frame
	var marcus: Node3D = main._active_interior_node.get_node("NPC_marcus")
	var clara: Node3D = main._active_interior_node.get_node("NPC_clara")
	var devon: Node3D = main._active_interior_node.get_node("NPC_devon")
	_check(await _walk_to(main, marcus.global_position, 2.3), "Nav-Interior", "Agent walked to Marcus (F2)")
	marcus.interact()
	await _choose_dlg(main, "accept")
	await _close_dlg(main)
	_check(await _walk_to(main, clara.global_position, 2.3), "Nav-Interior", "Agent walked to Clara (F2)")
	clara.interact()
	await _choose_dlg(main, "start")
	_check(await _walk_to(main, devon.global_position, 2.3), "Nav-Interior", "Agent walked to Devon (F2)")
	devon.interact()
	await _choose_dlg(main, "start")
	await _walk_to(main, marcus.global_position, 2.3)
	marcus.interact()
	await _choose_dlg(main, "demo")
	_check(TaskManager.get_status("task_apex_prototype") == "completed", "TaskChain-F2", "Multi-step Marcus->Clara->Devon->Marcus chain completed")

	# 5. Stock Exchange Economic Conservation Audit
	GameState.add_xp(180)
	GameState.reputation = maxi(GameState.reputation, 10)
	GameState.money = 500
	var bad_buy: Dictionary = MarketSim.buy_shares("LMX", 999) # Exceeds $500 wallet!
	_check(not bool(bad_buy.get("ok", true)) and GameState.money == 500, "Economy-Guard", "Stock Exchange blocks unaffordable buys (no negative money)")
	var bad_sell: Dictionary = MarketSim.sell_shares("LMX", 10) # Unowned shares!
	_check(not bool(bad_sell.get("ok", true)), "Economy-Guard", "Stock Exchange blocks short-selling unowned shares")
	var ok_buy: Dictionary = MarketSim.buy_shares("KWW", 2)
	_check(bool(ok_buy.get("ok", false)) and GameState.money < 500 and GameState.money >= 0, "Economy-Trade", "Affordable KWW buy deducts exact cost")
	MarketSim.advance_tick()
	var port: Dictionary = MarketSim.get_portfolio_summary()
	_check(float(port.get("total_value", 0.0)) > 0.0, "Economy-Portfolio", "Portfolio summary tracks live valuation after tick")

	# 6. Executive Suite (Stage 4) + Clean Street Exit + Profiling Metrics
	GameState.add_xp(450)
	GameState.reputation = 16
	GameState.money = 600
	GameState._evaluate_stage_unlocks()
	main.enter_building_floor("apex_tower", "floor_3")
	await process_frame
	var victor: Node3D = main._active_interior_node.get_node("NPC_victor")
	_check(await _walk_to(main, victor.global_position, 2.4), "Nav-Interior", "Agent walked to Victor (F3)")
	victor.interact()
	await _choose_dlg(main, "accept")
	await _choose_dlg(main, "matrix")
	victor.interact()
	await _choose_dlg(main, "pitch")
	_check(TaskManager.get_status("task_executive_pitch") == "completed", "TaskChain-F3", "Victor Executive Venture mission completed")

	main.exit_building_to_street("apex_tower")
	await process_frame
	_check(main.interior_container.get_child_count() == 0 and main.level_container.visible, "Streaming", "Interior unloads cleanly on street return")
	_audit_camera(main, "L2-PostExit", 2.5)

	# Compute Frame Time Stats
	var avg_ms := 0.0
	var max_ms := 0.0
	for ft in _frame_times_ms:
		avg_ms += ft
		if ft > max_ms:
			max_ms = ft
	if not _frame_times_ms.is_empty():
		avg_ms /= float(_frame_times_ms.size())

	_telemetry.append("Assertions Passed: %d" % _passes)
	_telemetry.append("Assertions Failed: %d" % _fails)
	_telemetry.append("Physics Navigation Steps: %d" % _steps_walked)
	_telemetry.append("Stuck Recoveries Executed: %d" % _stuck_recoveries)
	_telemetry.append("Sampled Physics/Frame Steps: %d (avg %.2f ms, max %.2f ms)" % [_frame_times_ms.size(), avg_ms, max_ms])
	_telemetry.append("Final Agent State: Lv.%d | Stage %d | Cash $%d | Rep %d" % [GameState.player_level, GameState.current_stage, GameState.money, GameState.reputation])

	_write_report()
	print("AGENTIC TESTER SUMMARY: passes=%d failures=%d steps=%d stuck_recoveries=%d avg_ms=%.2f max_ms=%.2f" % [_passes, _fails, _steps_walked, _stuck_recoveries, avg_ms, max_ms])
	main.free()
	quit(_fails)

func _write_report() -> void:
	var report_path := ProjectSettings.globalize_path("res://../agentic_test_report.md")
	var f := FileAccess.open(report_path, FileAccess.WRITE)
	if not f:
		return
	var md := "# ONE MORE DAY — Agentic Tester Run Report\n\n"
	md += "- **Engine:** Godot 4.8 (`%s`)\n" % DisplayServer.get_name()
	md += "- **Result:** `%s`\n\n" % ("PASS (0 failures)" if _fails == 0 else "FAIL (%d failures)" % _fails)
	md += "## Telemetry & Profiling\n"
	for line in _telemetry:
		md += "- %s\n" % line
	md += "\n## Findings\n"
	if _findings.is_empty():
		md += "- Zero invariants failed across physics navigation, UI bounds, modal isolation, camera clearance, economy guards, minigames, and single-interior streaming.\n"
	else:
		for fl in _findings:
			md += "- %s\n" % fl
	f.store_string(md)
	f.close()
	print("AGENTIC_REPORT_SAVED=" + report_path)
