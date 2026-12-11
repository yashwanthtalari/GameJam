extends SceneTree

## Automated end-to-end verification of ONE MORE DAY.
## Covers the Level 1 quest line in its intended order, dialogue gating, the
## alternate "decline then return" route, and the Level 2 loop.
## Headless:  godot --headless --path . -s tests/test_e2e.gd

var failures := 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _init() -> void:
	call_deferred("_run_tests")

func _dlg(main: Node) -> Node:
	return main.hud.dialogue_box

func _next(main: Node) -> void:
	_dlg(main)._on_next_pressed()
	await process_frame

## Selects a choice and fails loudly if the current dialogue page does not offer it,
## so a renamed or removed choice id can never silently skip a quest step again.
func _choose(main: Node, id: String) -> void:
	var dlg: Node = _dlg(main)
	# Choices may sit on a later page: step through text pages until one offers choices.
	while dlg.is_open() and not dlg.has_choice(id) and dlg._choice_buttons.is_empty():
		dlg._on_next_pressed()
		await process_frame
	if not (dlg.is_open() and dlg.has_choice(id)):
		var where := "speaker '%s'" % dlg._speaker_label.text if dlg.is_open() else "dialogue is closed"
		_assert(false, "Dialogue offers choice '%s' (%s)" % [id, where])
		return
	dlg._select_choice(id)
	await process_frame

func _talk(level: Node, node_name: String) -> Node:
	var node: Node = level.get_node(node_name)
	node.interact()
	await process_frame
	return node

## Fails when a choice button would be drawn outside the window.
func _assert_choices_on_screen(main: Node, msg: String) -> void:
	var view_h: float = main.get_viewport().get_visible_rect().size.y
	var dlg: Node = _dlg(main)
	var panel: Rect2 = dlg.get_global_rect()
	var last_btn: Rect2 = dlg._choice_buttons[-1].get_global_rect() if not dlg._choice_buttons.is_empty() else Rect2()
	var ok: bool = panel.position.y >= 0.0 and panel.end.y <= view_h and not dlg._choice_buttons.is_empty() and last_btn.end.y <= view_h
	_assert(ok, "%s (%d choices, panel bottom %.0f of %.0f)" % [msg, dlg._choice_buttons.size(), maxf(panel.end.y, last_btn.end.y), view_h])

func _run_tests() -> void:
	# Headless windows have no real size; lay out the UI at the game's design resolution
	# so "fits on screen" checks are meaningful.
	root.size = Vector2i(
		int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	var GameState: Node = root.get_node("GameState")
	var main: Node3D = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	# Start Level 1 cleanly via HUD signal
	main.hud.start_overlay.visible = false
	GameState.ui_blocking = false
	main._on_start_level_requested(1)
	await process_frame
	await process_frame

	var player := main.get_node("Player")
	_assert(player.get_node_or_null("Visual") != null, "Player 3D Quaternius model loaded")
	_assert(player._anim_player != null and player._anim_player.has_animation("Idle") and player._anim_player.has_animation("Walk") and player._anim_player.has_animation("Run"), "Player animations Idle/Walk/Run loaded")
	_assert(main._active_level_node != null, "Level 1 loaded")

	main.hud.toggle_journal()
	_assert(main.hud.journal_overlay.visible, "Journal overlay opens")
	main.hud.toggle_journal()
	_assert(not main.hud.journal_overlay.visible, "Journal overlay closes")

	main.hud.toggle_pause()
	_assert(main.hud.pause_overlay.visible, "Pause overlay opens")
	main.hud.toggle_pause()
	_assert(not main.hud.pause_overlay.visible, "Pause overlay closes")

	var l1: Node = main._active_level_node
	for n in ["Laptop", "PracticeDesk", "Bed", "EndingTrigger", "Sam", "PrototypeDesk", "Maya", "Customer", "Barista"]:
		_assert(l1.get_node_or_null(n) != null, "Level 1 has node: " + n)
	for n in ["Sam", "Maya", "Customer", "Barista"]:
		_assert(l1.get_node(n).get_node_or_null("CharacterModel") != null, "%s 3D character loaded" % n)

	# --- Gating: nothing can be done out of order ---
	await _talk(l1, "PracticeDesk")
	_assert(not GameState.flags.did_practice_task, "Practice Desk is locked before learning a skill")
	await _talk(l1, "Maya")
	_assert(not GameState.flags.met_maya, "Maya does not connect before Sam is helped")
	await _talk(l1, "PrototypeDesk")
	_assert(not GameState.flags.built_prototype, "Prototype Desk is locked before Maya unlocks it")
	await _talk(l1, "Customer")
	_assert(not GameState.flags.first_customer, "Cafe Owner does not deal before the introduction")

	# Camera boom must stay extended once the player is standing on the ground.
	for i in 60:
		await physics_frame
	var spring: SpringArm3D = player.get_node("CamPivot/SpringArm3D")
	_assert(player.is_on_floor() and spring.get_hit_length() > 4.0, "Camera stays behind the player while grounded (%.2f m)" % spring.get_hit_length())

	# 1. Laptop -> pick 'web'
	await _talk(l1, "Laptop")
	await _choose(main, "web")
	_assert(GameState.flags.learned_skill == true, "Laptop sets learned_skill")
	_assert(GameState.energy == 85, "Laptop spent 15 energy (85 left)")

	# 2. PracticeDesk -> pick 'bakery'
	await _talk(l1, "PracticeDesk")
	await _choose(main, "bakery")
	_assert(GameState.flags.did_practice_task == true, "PracticeDesk sets did_practice_task")
	_assert(GameState.stats.confidence == 3, "Confidence increased to 3")

	# 3. Sam -> ask questions and help
	await _talk(l1, "Sam")
	await _next(main)
	await _next(main)
	_assert_choices_on_screen(main, "Sam's 3-choice dialogue fits on screen")
	await _choose(main, "understand")
	await _next(main)
	await _next(main)
	_assert(GameState.flags.helped_npc == true, "Sam sets helped_npc")
	_assert(GameState.get_memory("sam", "trust", 0) == 3, "Sam trust = 3 after asking first")

	# 4. Maya -> unlocks the prototype desk
	await _talk(l1, "Maya")
	await _next(main)
	await _next(main)
	_assert(GameState.flags.met_maya == true, "Maya met after helping Sam")

	# 5. PrototypeDesk -> build
	await _talk(l1, "PrototypeDesk")
	await _choose(main, "build")
	_assert(GameState.flags.built_prototype == true, "PrototypeDesk sets built_prototype")

	# 6. Sam -> demonstrate the prototype (earns the introduction)
	await _talk(l1, "Sam")
	await _next(main)
	await _choose(main, "demo")
	_assert(GameState.flags.demoed_product == true and GameState.flags.got_intro == true, "Demoing to Sam unlocks the opportunity")
	_assert(GameState.get_memory("sam", "trust", 0) == 3, "Sam trust stays capped at 3")

	# 7. Customer -> deal_75 (Comm >= 3 after listening + demo)
	await _talk(l1, "Customer")
	await _next(main)
	await _choose(main, "deal_75")
	_assert(GameState.flags.first_customer == true and GameState.money == 75, "Customer deal_75 pays $75")

	# 8. EndingTrigger -> Level 1 Ending
	await _talk(l1, "EndingTrigger")
	_assert(GameState.flags.level_complete == true and main.hud.ending_panel.visible, "Level 1 Ending panel shown")
	_assert(not main.hud.ending_text.text.contains("No"), "Ending text reports every milestone as reached")

	# --- Alternate route: decline Sam, then come back and fix it ---
	main.hud.ending_panel.visible = false
	GameState.ui_blocking = false
	GameState.reset_for_level1()
	GameState.flags.learned_skill = true
	GameState.flags.did_practice_task = true
	main._load_level(1, false)
	await process_frame
	await process_frame
	l1 = main._active_level_node
	await _talk(l1, "Sam")
	await _next(main)
	await _next(main)
	await _choose(main, "decline")
	_assert(GameState.flags.helped_npc == false and GameState.get_memory("sam", "declined_once", false) == true, "Declining Sam is remembered and builds no trust")
	await _talk(l1, "Sam")
	await _next(main)
	await _next(main)
	await _choose(main, "build_offer")
	_assert(GameState.flags.helped_npc == true and GameState.get_memory("sam", "trust", 0) == 2, "Sam can still be helped after declining")

	# 9. Transition to Level 2 (sandbox entry, as the title-screen button does)
	main._on_start_level_requested(2)
	await process_frame
	await process_frame
	var l2: Node = main._active_level_node
	_assert(GameState.current_level == 2, "Switched to Level 2")
	for n in ["Laptop", "Bed", "EndingTrigger", "Alex", "Sam", "PrototypeDesk", "Maya", "Leo", "Priya", "Barista"]:
		_assert(l2.get_node_or_null(n) != null, "Level 2 has node: " + n)

	# 10. Loft Laptop -> UX Design (4-choice dialogue: every option must stay on screen)
	await _talk(l2, "Laptop")
	_assert_choices_on_screen(main, "4-choice dialogue fits on screen")
	await _choose(main, "UX Design")
	_assert(GameState.level2_flags.learned_specialty == true, "Level 2 specialty learned")

	# 11. Alex -> specialty
	await _talk(l2, "Alex")
	await _next(main)
	await _choose(main, "specialty")
	_assert(GameState.level2_flags.helped_alex == true, "Helped Alex in Level 2")

	# 12. Sam visiting downtown
	await _talk(l2, "Sam")
	_assert(_dlg(main).is_open(), "Level 2 Sam dialogue opens")
	await _dlg(main).close()

	# 13. Leo -> mentor
	await _talk(l2, "Leo")
	await _next(main)
	await _choose(main, "mentor")
	_assert(GameState.level2_flags.mentored_leo == true, "Mentored Leo in Level 2")

	# 14. PrototypeDesk (Gig Board) -> gig_a
	await _talk(l2, "PrototypeDesk")
	await _choose(main, "gig_a")
	_assert(GameState.level2_flags.daily_gig_done == true, "Completed daily freelance gig")

	# 15. Sleep to restore energy before Priya
	await _talk(l2, "Bed")
	await _choose(main, "sleep")
	_assert(GameState.energy == 100, "Level 2 sleep restored energy")

	# 16. Priya -> sign retainer
	await _talk(l2, "Priya")
	await _next(main)
	await _choose(main, "sign")
	_assert(GameState.level2_flags.landed_retainer == true, "Landed Priya Studio Retainer")

	# 17. Level 2 Ending
	await _talk(l2, "EndingTrigger")
	_assert(GameState.level2_flags.level2_complete == true and main.hud.ending_panel.visible, "Level 2 Ending panel shown")

	print("SUMMARY: failures=", failures, " money=$", GameState.money, " rep=", GameState.reputation, " day=", GameState.day)
	for child in main.hud.toast_box.get_children():
		child.free()
	main.free()
	await process_frame
	quit(1 if failures > 0 else 0)
