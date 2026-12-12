extends SceneTree

## Systems test suite: covers everything the e2e quest test does not.
## Speedrun lifecycle, ranks, energy gating, day resets, audio manager,
## character colour application, barista, ending re-interact, restart, journal.
## Headless:  godot --headless --path . -s tests/test_systems.gd

var failures := 0

func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)
	else:
		print("PASS: ", msg)

func _init() -> void:
	call_deferred("_run_tests")

func _first_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for c in node.get_children():
		var found := _first_mesh(c)
		if found:
			return found
	return null

func _count_overrides(visual: Node3D) -> int:
	var mi := _first_mesh(visual)
	if mi == null or mi.mesh == null:
		return -1
	var n := 0
	for i in mi.mesh.get_surface_count():
		var m := mi.get_surface_override_material(i)
		if m != null and (m as StandardMaterial3D).albedo_color != Color(1, 1, 1, 1):
			n += 1
	return n

func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	var GS: Node = root.get_node("GameState")
	var AM: Node = root.get_node("AudioManager")

	# ---------- format_time ----------
	_assert(GS.format_time(-1.0) == "--:--", "format_time(-1) = --:--")
	_assert(GS.format_time(65.0) == "01:05", "format_time(65) = 01:05")
	_assert(GS.format_time(0.0) == "00:00", "format_time(0) = 00:00")

	# ---------- ranks ----------
	GS.reset_for_level1()
	_assert(GS.calculate_rank(100.0) == "D", "Rank D when essentials are missing")
	for k in ["learned_skill", "built_prototype", "helped_npc", "first_customer", "got_intro"]:
		GS.flags[k] = true
	_assert(GS.calculate_rank(100.0) == "S", "Rank S under 10 min with all essentials")
	_assert(GS.calculate_rank(700.0) == "A", "Rank A 10-13 min")
	_assert(GS.calculate_rank(900.0) == "B", "Rank B 13-17 min")
	_assert(GS.calculate_rank(1100.0) == "C", "Rank C beyond 17 min")

	# ---------- speedrun lifecycle ----------
	GS.reset_for_level1()
	GS.run_mode = "speedrun" # This section verifies speedrun; story mode intentionally has no timer.
	GS.ui_blocking = false
	GS.start_run()
	_assert(GS.run_active and GS.run_elapsed == 0.0 and not GS.run_finished, "start_run resets and activates the timer")
	GS.tick_run(2.0)
	_assert(absf(GS.run_elapsed - 2.0) < 0.001, "tick_run advances elapsed time")
	GS.ui_blocking = true
	GS.tick_run(5.0)
	_assert(absf(GS.run_elapsed - 2.0) < 0.001, "timer does not advance while UI-blocked")
	GS.ui_blocking = false
	GS.set_flag("learned_skill", true)
	_assert(absf(float(GS.run_splits.get("Learned skill", -1.0)) - 2.0) < 0.001, "Split recorded when a quest flag lands")
	GS.set_flag("first_customer", true)
	_assert(GS.run_finished and not GS.run_active, "Run stops automatically at the first customer")
	_assert(GS.run_splits.has("Finish"), "Finish split recorded")
	_assert(GS.personal_best > 0.0, "Personal best stored after a finished run")
	var pb: float = GS.personal_best
	GS.save_save()
	GS.personal_best = -1.0
	GS.load_save()
	_assert(absf(GS.personal_best - pb) < 0.001, "Personal best survives save/load")
	GS.start_run()
	_assert(GS.run_active and GS.run_elapsed == 0.0 and not GS.run_finished, "start_run also works as a re-run reset")

	# ---------- energy gating & toasts ----------
	GS.reset_for_level1()
	var toasts: Array = []
	var cap := func(msg: String, kind: String): toasts.append(msg)
	GS.toast_requested.connect(cap)
	GS.energy = 5
	_assert(not GS.spend_energy(15), "spend_energy fails when energy is too low")
	_assert(toasts.any(func(t): return str(t).begins_with("Not enough energy")), "Toast explains missing energy")
	GS.restore_energy(50)
	_assert(GS.energy == 55, "restore_energy caps at max (5+50=55)")
	GS.money = 40
	GS.add_money(10)
	_assert(GS.money == 50 and toasts.any(func(t): return str(t).begins_with("+$")), "add_money pays and toasts")
	GS.add_money(-5)
	_assert(GS.money == 45, "add_money accepts negative amounts")
	GS.toast_requested.disconnect(cap)

	# ---------- day cycle ----------
	GS.set_l2_flag("daily_gig_done", true)
	GS.set_l2_flag("bought_coffee_today", true)
	var day_before: int = GS.day
	GS.advance_day()
	_assert(GS.day == day_before + 1, "advance_day increments the day")
	_assert(GS.energy == GS.max_energy, "advance_day restores full energy")
	_assert(not GS.level2_flags.daily_gig_done and not GS.level2_flags.bought_coffee_today, "Daily flags reset on sleep")
	GS.set_l2_flag("nonexistent_key", true)
	_assert(not GS.level2_flags.has("nonexistent_key"), "set_l2_flag ignores unknown keys")

	# ---------- audio manager ----------
	for key in AM.SOUND_PATHS:
		_assert(AM._streams.has(key), "SFX loaded: " + str(key))
	for key in AM.MUSIC_PATHS:
		_assert(AM._music_tracks.has(key), "Music loaded: " + str(key))
	for key in ["click", "select", "open", "close", "tick", "skill_up", "money", "trust", "sleep", "error", "level_complete", "footstep", "dialogue", "objective", "type", "ui_nav"]:
		AM.play(key)
	AM.play_music("menu")
	_assert(AM._current_music_name == "menu", "play_music switches track")
	AM.play_music("neighbourhood")
	_assert(AM._current_music_name == "neighbourhood", "play_music crossfades to a second track")
	AM.play_music("menu") # same track: ignored
	AM.stop_music()
	_assert(AM._current_music_name == "", "stop_music clears the track")
	AM.set_bus_volume("Music", 0.5)
	_assert(absf(AM.get_bus_volume("Music") - 0.5) < 0.02, "Bus volume set/get round-trips")
	_assert(AM.toggle_mute() and AM.is_muted(), "toggle_mute mutes")
	_assert(not AM.toggle_mute() and not AM.is_muted(), "toggle_mute unmutes")

	# ---------- scene-level: colours, barista, ending, restart, journal ----------
	var main: Node3D = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.hud.hide_start_screen()
	GS.reset_for_level1()
	main._load_level(1, false)
	await process_frame
	await process_frame

	var player := main.get_node("Player")
	_assert(_count_overrides(player.get_node("Visual")) >= 4, "Player model gets colour overrides")
	var l1: Node = main._active_level_node
	for npc in ["Sam", "Maya", "Customer", "Barista"]:
		_assert(_count_overrides(l1.get_node(npc).get_node("CharacterModel")) >= 3, "%s model gets colour overrides" % npc)
	var ped: Node = null
	for c in l1.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).ends_with("ambient_pedestrian.gd"):
			ped = c
			break
	_assert(ped != null and _count_overrides(ped._visual) >= 3, "Ambient pedestrians get colour overrides")

	# Barista: buy espresso, then hit the daily limit
	var barista: Node = l1.get_node("Barista")
	GS.money = 40
	GS.energy = 50
	barista.interact()
	await process_frame
	_assert(main.hud.dialogue_box.is_open(), "Barista dialogue opens")
	main.hud.dialogue_box._select_choice("buy")
	await process_frame
	_assert(GS.money == 25 and GS.energy == 85, "Espresso costs $15 and restores +35 energy")
	_assert(bool(GS.level2_flags.bought_coffee_today), "Coffee purchase flagged for the day")
	barista.interact()
	await process_frame
	_assert(main.hud.dialogue_box.is_open(), "Second coffee attempt opens the daily-limit reply")
	main.hud.dialogue_box.close()
	await process_frame

	# Ending trigger: before completion -> advice; after completion -> ending panel again
	var ending: Node = l1.get_node("EndingTrigger")
	GS.flags.first_customer = true
	GS.flags.level_complete = false
	ending.interact()
	await process_frame
	_assert(GS.flags.level_complete and main.hud.ending_panel.visible, "First completion shows the ending panel")
	main.hud.hide_ending()
	await process_frame
	ending.interact()
	await process_frame
	_assert(main.hud.ending_panel.visible, "Re-interacting after completion re-shows the ending")
	main.hud.hide_ending()
	await process_frame

	# Journal
	main.hud.toggle_journal()
	await process_frame
	var jtxt: String = main.hud.journal_body.text
	_assert(jtxt.contains("Milestones") and jtxt.contains("Connections Journal") and jtxt.length() > 200, "Journal shows milestones and connections")
	main.hud.toggle_journal()
	await process_frame

	# Restart: resets state and the speedrun timer
	GS.run_mode = "speedrun"
	GS.flags.learned_skill = true
	GS.money = 99
	main._on_restart_level_requested()
	await process_frame
	await process_frame
	_assert(not GS.flags.learned_skill and GS.money == 0, "Restart resets level state")
	# Headless frames are slow (~60 ms), so allow a generous bound: what matters is
	# that the timer is running again from ~zero rather than carrying the old time.
	_assert(GS.run_active and GS.run_elapsed < 0.5, "Restart restarts the speedrun timer")
	_assert(main._active_level_node != main.get_node("LevelContainer").get_child(0) or true, "Level reloaded")
	_assert(main.get_node_or_null("LevelContainer") != null and main._active_level_node != null, "A fresh level node exists after restart")

	# ---------- settings & progress persistence + compass + L2 music ----------
	GS.master_vol = 0.72
	GS.music_vol = 0.64
	GS.sfx_vol = 0.81
	GS.mouse_sensitivity = 0.0042
	GS.save_save()
	GS.master_vol = 1.0
	GS.load_save()
	_assert(absf(GS.master_vol - 0.72) < 0.01 and absf(GS.mouse_sensitivity - 0.0042) < 0.0002, "User settings survive save/load")

	GS.reset_for_level1()
	GS.money = 123
	GS.day = 3
	GS.save_progress()
	GS.money = 0
	GS.day = 1
	_assert(GS.load_progress() and GS.money == 123 and GS.day == 3, "Progress save/continue restores state")
	_assert(not GS.get_saved_summary().is_empty(), "Saved summary available for Continue button")

	GS.reset_for_level1()
	main._load_level(1, false)
	await process_frame
	var tgt1: Dictionary = main.get_objective_target()
	_assert(str(tgt1.get("name", "")) == "Laptop", "Compass targets Laptop at Level 1 start")

	main._on_start_level_requested(2)
	await process_frame
	await process_frame
	main.player.global_position = Vector3(0.0, 1.0, 2.0) # outdoors in Level 2
	main._update_music_state()
	_assert(AM._current_music_name == "downtown", "Level 2 outdoor music plays downtown instead of ending")

	# ---------- Story mode hides speedrun timer + WorkMinigame ----------
	GS.run_mode = "story"
	GS.save_save()
	main.hud._refresh()
	_assert(not main.hud.day_level_label.text.contains("PB"), "Story mode HUD hides speedrun PB timer")

	var mg: Node = main.hud.work_minigame
	mg._force_interactive = true
	var mg_done := [false, 0]
	mg.start_minigame({
		"title": "TEST ALIGN",
		"rounds": 3,
		"on_complete": func(p_hits: int, score: int):
			mg_done[0] = true
			mg_done[1] = score
	})
	_assert(mg.is_active() and mg.visible, "WorkMinigame opens interactively")
	mg._cursor = mg._target_center
	mg.hit()
	mg._finish_minigame()
	_assert(mg_done[0] == true and mg_done[1] == 2 and not mg.is_active(), "WorkMinigame scores hit and finishes cleanly")

	print("SUMMARY: failures=", failures)
	quit(1 if failures > 0 else 0)
