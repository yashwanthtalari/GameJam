extends SceneTree

## Automated end-to-end verification of ONE MORE DAY (Level 1 + Level 2 + 3D assets + Dialogue choices + Sleep/Energy).

var failures := 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _init() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var GameState: Node = root.get_node("GameState")
	var main_packed: PackedScene = load("res://scenes/Main.tscn")
	var main: Node3D = main_packed.instantiate()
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

	var sam: Node = l1.get_node("Sam")
	_assert(sam.get_node_or_null("CharacterModel") != null, "Sam 3D character loaded")

	# 1. Laptop -> pick 'web'
	l1.get_node("Laptop").interact()
	await process_frame
	_assert(main.hud.dialogue_box.is_open(), "Laptop opens dialogue box")
	main.hud.dialogue_box._select_choice("web")
	await process_frame
	_assert(GameState.flags.learned_skill == true, "Laptop sets learned_skill")
	_assert(GameState.energy == 85, "Laptop spent 15 energy (85 left)")

	# 2. PracticeDesk -> pick 'bakery'
	l1.get_node("PracticeDesk").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("bakery")
	await process_frame
	_assert(GameState.flags.did_practice_task == true, "PracticeDesk sets did_practice_task")
	_assert(GameState.stats.confidence == 3, "Confidence increased to 3")

	# 3. Sam -> ask first -> help_bonus
	sam.interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed() # advance page 1 -> page 2
	await process_frame
	main.hud.dialogue_box._select_choice("ask")
	await process_frame
	main.hud.dialogue_box._select_choice("help_bonus")
	await process_frame
	_assert(GameState.flags.helped_npc == true, "Sam sets helped_npc")
	_assert(GameState.get_memory("sam", "trust", 0) == 3, "Sam trust = 3 after asking first")

	# 4. Bed -> sleep to Day 2 & restore energy
	l1.get_node("Bed").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("sleep")
	await process_frame
	_assert(GameState.day == 2 and GameState.energy == 100, "Bed advances to Day 2 and restores 100 energy")

	# 5. PrototypeDesk -> build
	l1.get_node("PrototypeDesk").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("build")
	await process_frame
	_assert(GameState.flags.built_prototype == true, "PrototypeDesk sets built_prototype")

	# 6. Maya -> pitch_friendly
	l1.get_node("Maya").interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed()
	await process_frame
	main.hud.dialogue_box._select_choice("pitch_friendly")
	await process_frame
	_assert(GameState.flags.got_intro == true, "Maya gives intro")

	# 7. Customer -> deal_75 (since Comm >= 3!)
	l1.get_node("Customer").interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed()
	await process_frame
	main.hud.dialogue_box._select_choice("deal_75")
	await process_frame
	_assert(GameState.flags.first_customer == true and GameState.money == 75, "Customer deal_75 pays $75")

	# 8. Barista -> buy espresso (-$15, +35 energy)
	l1.get_node("Barista").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("buy")
	await process_frame
	_assert(GameState.money == 60 and GameState.energy == 95, "Barista espresso costs $15 and restores +35 energy")

	# 9. EndingTrigger -> Level 1 Ending
	l1.get_node("EndingTrigger").interact()
	await process_frame
	_assert(GameState.flags.level_complete == true and main.hud.ending_panel.visible, "Level 1 Ending panel shown")

	# 10. Transition to Level 2
	main.hud.ending_panel.visible = false
	GameState.ui_blocking = false
	main._on_start_level_requested(2)
	await process_frame
	await process_frame
	var l2: Node = main._active_level_node
	_assert(GameState.current_level == 2, "Switched to Level 2")
	for n in ["Laptop", "Bed", "EndingTrigger", "Alex", "Sam", "PrototypeDesk", "Maya", "Leo", "Priya", "Barista"]:
		_assert(l2.get_node_or_null(n) != null, "Level 2 has node: " + n)

	# 11. Loft Laptop -> UX Design
	l2.get_node("Laptop").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("UX Design")
	await process_frame
	_assert(GameState.level2_flags.learned_specialty == true, "Level 2 specialty learned")

	# 12. Alex -> specialty
	l2.get_node("Alex").interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed()
	await process_frame
	main.hud.dialogue_box._select_choice("specialty")
	await process_frame
	_assert(GameState.level2_flags.helped_alex == true, "Helped Alex in Level 2")

	# 13. Leo -> mentor
	l2.get_node("Leo").interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed()
	await process_frame
	main.hud.dialogue_box._select_choice("mentor")
	await process_frame
	_assert(GameState.level2_flags.mentored_leo == true, "Mentored Leo in Level 2")

	# 14. PrototypeDesk (Gig Board) -> gig_a
	l2.get_node("PrototypeDesk").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("gig_a")
	await process_frame
	_assert(GameState.level2_flags.daily_gig_done == true, "Completed daily freelance gig")

	# 15. Sleep to restore energy before Priya
	l2.get_node("Bed").interact()
	await process_frame
	main.hud.dialogue_box._select_choice("sleep")
	await process_frame
	_assert(GameState.energy == 100, "Level 2 sleep restored energy")

	# 16. Priya -> sign retainer
	l2.get_node("Priya").interact()
	await process_frame
	main.hud.dialogue_box._on_next_pressed()
	await process_frame
	main.hud.dialogue_box._select_choice("sign")
	await process_frame
	_assert(GameState.level2_flags.landed_retainer == true, "Landed Priya Studio Retainer")

	# 17. Level 2 Ending
	l2.get_node("EndingTrigger").interact()
	await process_frame
	_assert(GameState.level2_flags.level2_complete == true and main.hud.ending_panel.visible, "Level 2 Ending panel shown")

	print("SUMMARY: failures=", failures, " money=$", GameState.money, " rep=", GameState.reputation, " day=", GameState.day)
	for child in main.hud.toast_box.get_children():
		child.free()
	main.free()
	await process_frame
	quit(1 if failures > 0 else 0)
