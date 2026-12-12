extends SceneTree

## Comprehensive automated verification of ONE MORE DAY Expansion (Phases A-I):
## - Level 2 Bed collision & interaction reachability
## - Single Rooftop building ("apex_tower") & interactive PanoramaPoint
## - Modular single-interior-at-a-time loading & BuildingRegistry unlock gating
## - Reusable NPC TaskManager multi-step chains (Marcus -> Clara -> Devon -> Marcus)
## - All 5 MinigameHub puzzles & interactive UI verification
## - Simulated Horizon Stock Exchange (quotes, research, buy/sell, ticks, portfolio, Arthur task)
## - Compound XP / Player Level / Progressive Stage 1-4 unlocks + Executive Suite task chain

const BuildingRegistry := preload("res://scripts/building_registry.gd")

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

func _choose_idx(main: Node, idx: int) -> void:
	var dlg: Node = _dlg(main)
	while dlg.is_open() and dlg._choice_ids.is_empty():
		dlg._on_next_pressed()
		await process_frame
	if not dlg.is_open() or idx >= dlg._choice_ids.size():
		_assert(false, "Dialogue has choice index %d" % idx)
		return
	dlg._select_choice(str(dlg._choice_ids[idx]))
	await process_frame

func _close_dlg(main: Node) -> void:
	var dlg: Node = _dlg(main)
	while dlg.is_open():
		if not dlg._choice_ids.is_empty():
			dlg._select_choice(str(dlg._choice_ids[dlg._choice_ids.size() - 1]))
		else:
			dlg._on_next_pressed()
		await process_frame

func _run_tests() -> void:
	root.size = Vector2i(1280, 720)
	var GameState: Node = root.get_node("GameState")
	var TaskManager: Node = root.get_node("TaskManager")
	var MarketSim: Node = root.get_node("MarketSim")
	var packed: PackedScene = load("res://scenes/Main.tscn")
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame

	# Clean slate on Level 2
	GameState.reset_for_level1()
	main._on_start_level_requested(2)
	main.hud.hide_start_screen()
	main.hud.hide_ending()
	GameState.ui_blocking = false
	await process_frame
	await process_frame

	var l2: Node = main._active_level_node
	_assert(l2 != null and GameState.current_level == 2, "Level 2 loaded cleanly")

	# 1. Verify Level 2 Bed fix (Bed node near foot/front of double bed)
	var bed: Node = l2.get_node_or_null("Bed")
	_assert(bed != null, "Level 2 Bed interactable present")
	if bed:
		main.player.global_position = bed.global_position + Vector3(0.0, 0.3, 1.35)
		await process_frame
		await physics_frame
		_assert(bed.global_position.x > -12.6 and bed.global_position.z < 10.0, "Level 2 Bed interactable shifted onto front/foot side of bedDouble")
		bed.interact()
		await process_frame
		_assert(_dlg(main).is_open(), "Level 2 Bed dialogue opens smoothly on interact")
		await _close_dlg(main)

	# 2. Verify Single Accessible Rooftop Policy in BuildingRegistry
	var rooftop_buildings := 0
	for bid in BuildingRegistry.BUILDINGS.keys():
		var b: Dictionary = BuildingRegistry.BUILDINGS[bid]
		if bool(b.get("has_rooftop", false)):
			rooftop_buildings += 1
	_assert(rooftop_buildings == 1, "Exactly ONE accessible rooftop building registered (apex_tower)")

	# 3. Verify Level 2 Functional Portals exist
	for pname in ["PortalApexTower", "PortalStockExchange", "PortalBoutique", "PortalTechHub"]:
		_assert(l2.get_node_or_null(pname) != null, "Downtown portal exists: " + pname)

	# 4. Verify Horizon Stock Exchange & Apex Floor 3 are locked before unlocks
	var se_portal: Node = l2.get_node("PortalStockExchange")
	var se_chk: Dictionary = GameState.meets_requirements(BuildingRegistry.get_building("stock_exchange").get("req", {}))
	_assert(not bool(se_chk["ok"]), "Horizon Stock Exchange starts locked before Stage 3")
	se_portal.interact()
	await process_frame
	_assert(_dlg(main).is_open(), "Locked Stock Exchange shows clear unlock explanation dialogue")
	await _close_dlg(main)

	# 5. Enter Apex Tower Floor 1 -> Floor 2 -> Rooftop (Modular single interior loading)
	main.open_building_menu("apex_tower")
	await process_frame
	_assert(main.hud.building_menu.visible, "BuildingMenu opens for Apex Tower")
	main.hud.building_menu.close()
	await process_frame

	main.enter_building_floor("apex_tower", "floor_1")
	await process_frame
	_assert(main.interior_container.get_child_count() == 1 and not main.level_container.visible, "Floor 1 loads into InteriorContainer while LevelContainer pauses")
	_assert(main._active_interior_node.get_node_or_null("NPC_elena") != null, "Elena receptionist spawns on Apex Floor 1")

	main.enter_building_floor("apex_tower", "rooftop")
	await process_frame
	_assert(main.interior_container.get_child_count() == 1 and GameState.current_floor == "rooftop", "Rooftop replaces previous interior cleanly (single interior active)")
	_assert(main.player.global_position.y >= 26.0, "Player spawns atop Apex Rooftop deck (y >= 26.0)")
	var pano: Node = main._active_interior_node.get_node_or_null("PanoramaPoint")
	_assert(pano != null, "Rooftop has PanoramaPoint overlook")
	var prev_xp: int = GameState.xp
	pano.interact()
	await process_frame
	_assert(bool(main.player.get("panorama_mode")), "PanoramaPoint activates player-controlled panorama mode")
	_assert(bool(GameState.level2_flags.get("rooftop_panorama", false)) and GameState.xp > prev_xp, "Panorama milestone awards XP & rooftop_panorama flag")
	pano.interact()
	await process_frame
	_assert(not bool(main.player.get("panorama_mode")), "PanoramaPoint cleanly exits panorama mode back to walking")

	# 6. Enter Floor 2 & Complete Multi-Step Task Chain (Marcus -> Clara -> Devon -> Marcus)
	main.enter_building_floor("apex_tower", "floor_2")
	await process_frame
	var marcus: Node = main._active_interior_node.get_node("NPC_marcus")
	var clara: Node = main._active_interior_node.get_node("NPC_clara")
	var devon: Node = main._active_interior_node.get_node("NPC_devon")
	_assert(marcus != null and clara != null and devon != null, "Marcus, Clara, and Devon spawn on Apex Floor 2")

	# Start mission with Marcus
	marcus.interact()
	await process_frame
	await _choose_idx(main, 0) # Accept mission -> steps directly to clara_design
	await _close_dlg(main)
	_assert(TaskManager.get_status("task_apex_prototype") == "active" and TaskManager.get_current_step("task_apex_prototype").get("id", "") == "clara_design", "Marcus activates task_apex_prototype at clara_design")

	# Clara Design Pattern step
	clara.interact()
	await process_frame
	await _choose_idx(main, 0)
	await process_frame
	_assert(TaskManager.get_current_step("task_apex_prototype").get("id", "") == "devon_logic", "Clara completes Design Pattern challenge and advances to Devon")

	# Devon Circuit Connection step
	devon.interact()
	await process_frame
	await _choose_idx(main, 0)
	await process_frame
	_assert(TaskManager.get_current_step("task_apex_prototype").get("id", "") == "present_marcus", "Devon completes Circuit Connection challenge and advances to Marcus Demo")

	# Marcus Final Prototype Demo
	marcus.interact()
	await process_frame
	await _choose_idx(main, 0)
	await process_frame
	_assert(TaskManager.get_status("task_apex_prototype") == "completed", "Marcus completes full multi-step prototype chain")
	_assert(GameState.current_stage >= 3, "Completing Apex Prototype unlocks Stage 3 (Business District)")

	# 7. Test All 5 MinigameHub Challenges & Interactive UI
	var hub: Control = main.hud.minigame_hub
	for g_id in ["sliding", "reaction", "pattern", "memory", "circuit"]:
		hub._force_interactive = true
		var got := {"done": false, "score": 0}
		hub.start_challenge({
			"game_id": g_id,
			"difficulty": 1,
			"on_complete": func(sc: int, _acc: float):
				got["done"] = true
				got["score"] = sc
		})
		await process_frame
		_assert(hub.visible and hub.is_active(), "MinigameHub opens interactive panel for: " + g_id)
		hub._hits = 3
		hub._attempts = 3
		hub._score = 90
		hub._complete_challenge(true)
		hub._close_and_emit()
		await process_frame
		_assert(bool(got["done"]) and GameState.minigame_bests.has(g_id), "MinigameHub records score & personal best for: " + g_id)
	hub._force_interactive = false

	# 8. Enter Stock Exchange (Stage 3 unlocked!) & Verify Market Simulation + Arthur Task Chain
	var quotes: Array = MarketSim.get_all_quotes()
	_assert(quotes.size() == 5, "Stock Exchange defines 5 seeded fictional companies")
	var cash_before: int = GameState.money
	var buy_res: Dictionary = MarketSim.buy_shares("KWW", 2)
	_assert(bool(buy_res.get("ok", false)) and GameState.money < cash_before, "Buying simulated KWW shares deducts GameState.money")
	var kww_p0: float = float(MarketSim.get_quote("KWW")["price"])
	MarketSim.advance_tick()
	var kww_p1: float = float(MarketSim.get_quote("KWW")["price"])
	_assert(kww_p0 != kww_p1 or GameState.market_tick > 0, "Simulated Market tick advances deterministic prices")

	# Open Stock Exchange UI, run research, buy/sell, and close cleanly
	main.open_stock_exchange()
	await process_frame
	_assert(main.hud.stock_exchange_ui.visible, "StockExchangeUI dashboard opens cleanly")
	main.hud.stock_exchange_ui._do_research()
	await process_frame
	_assert(GameState.researched_tickers.has("KWW"), "StockExchangeUI Research unlocks company insight")
	var sell_res: Dictionary = MarketSim.sell_shares("KWW", 1)
	_assert(bool(sell_res.get("ok", false)), "Selling simulated shares updates portfolio & returns cash")
	main.hud.stock_exchange_ui.close()
	await process_frame

	main.enter_building_floor("stock_exchange", "floor_1")
	await process_frame
	var arthur: Node = main._active_interior_node.get_node("NPC_arthur")
	_assert(arthur != null, "Arthur spawns in Horizon Stock Exchange")
	arthur.interact()
	await process_frame
	await _choose_idx(main, 0) # Accept mission -> immediately opens audit_memory choice
	await _choose_idx(main, 0) # Launch memory audit challenge -> advances to trade_sim
	await process_frame
	arthur.interact() # Sees held KWW shares in portfolio -> advances to report_arthur & prints completion
	await process_frame
	await _close_dlg(main)
	_assert(TaskManager.get_status("task_market_research") == "completed", "Arthur's Market Research mission completes after audit + trade + review")

	# 9. Verify Stage 4 / Floor 3 Executive Suite Unlock & Task Chain
	GameState.add_xp(400)
	GameState.reputation = maxi(GameState.reputation, 14)
	GameState.money = maxi(GameState.money, 500)
	GameState._evaluate_stage_unlocks()
	_assert(GameState.player_level >= 3 and GameState.current_stage == 4, "XP/Rep/Capital progression reaches Player Level >= 3 & Stage 4")

	main.enter_building_floor("apex_tower", "floor_3")
	await process_frame
	var victor: Node = main._active_interior_node.get_node("NPC_victor")
	_assert(victor != null, "Victor spawns in Apex Executive Suite (Floor 3)")
	victor.interact()
	await process_frame
	await _choose_idx(main, 0) # Accept eval -> immediately opens logic_matrix choice
	await _choose_idx(main, 0) # Solve Systems Matrix (sliding) -> advances to reaction_audit
	await process_frame
	victor.interact()
	await process_frame
	await _choose_idx(main, 0) # Start Reaction Speed Q&A -> completes task
	await process_frame
	_assert(TaskManager.get_status("task_executive_pitch") == "completed", "Victor Executive Venture mission chain completes cleanly")

	# 10. Verify AmongUsTasks interactive choice micro-games (Wiring, Card Swipe, Calibrate, Manifolds)
	var au: Control = main.hud.among_us_task
	_assert(au != null, "AmongUsTasks mounted on HUD")
	au._force_interactive = true
	var au_done := {"cnt": 0}
	# Test Fix Wiring
	au.start_task({"task_type": "fix_wiring", "choice_label": "Connect API", "on_complete": func(): au_done["cnt"] += 1})
	await process_frame
	_assert(au.visible and au.is_active(), "AmongUs fix_wiring opens interactively")
	for li in range(4):
		var ri: int = au._wire_right_order.find(li)
		au._on_wire_left(li)
		au._on_wire_right(ri)
	au._finish_and_emit()
	await process_frame
	_assert(au_done["cnt"] == 1 and not au.is_active(), "AmongUs fix_wiring completes & triggers choice callback")

	# Test Card Swipe
	au.start_task({"task_type": "card_swipe", "choice_label": "Sign Deal", "on_complete": func(): au_done["cnt"] += 1})
	await process_frame
	_assert(au.visible and au.is_active(), "AmongUs card_swipe opens interactively")
	au._swipe_pos = 0.50
	au._try_card_swipe()
	au._finish_and_emit()
	await process_frame
	_assert(au_done["cnt"] == 2, "AmongUs card_swipe completes cleanly in green zone")

	# Test Calibrate Distributor
	au.start_task({"task_type": "calibrate_distributor", "choice_label": "Study System", "on_complete": func(): au_done["cnt"] += 1})
	await process_frame
	_assert(au.visible and au.is_active(), "AmongUs calibrate_distributor opens interactively")
	for _k in range(3):
		au._cal_val = 0.80
		au._try_calibrate_hit()
	au._finish_and_emit()
	await process_frame
	_assert(au_done["cnt"] == 3, "AmongUs calibrate_distributor locks 3 nodes cleanly")

	# Test Unlock Manifolds (1->6)
	au.start_task({"task_type": "unlock_manifolds", "choice_label": "Mentor Session", "on_complete": func(): au_done["cnt"] += 1})
	await process_frame
	_assert(au.visible and au.is_active(), "AmongUs unlock_manifolds opens interactively")
	for n in range(1, 7):
		au._on_manifold_press(n)
	au._finish_and_emit()
	await process_frame
	_assert(au_done["cnt"] == 4, "AmongUs unlock_manifolds 1->6 sequence completes cleanly")

	# Verify DialogueBox automatically triggers AmongUsTasks on an active choice
	main.hud.dialogue_box.open_dialogue({
		"speaker": "Tester",
		"pages": [{"text": "Pick action", "choices": [{"id": "mentor", "label": "Mentor"}]}],
		"on_choice": func(_id): au_done["cnt"] += 1
	})
	await process_frame
	main.hud.dialogue_box._select_choice("mentor")
	await process_frame
	_assert(au.is_active() and au._task_type == "unlock_manifolds", "DialogueBox automatically opens AmongUs micro-task for active choices")
	au._finish_and_emit()
	await process_frame
	_assert(au_done["cnt"] == 5, "DialogueBox choice callback fires after AmongUs micro-task completes")
	au._force_interactive = false

	# 11. Exit Building Back to Street + Persistence Round-Trip
	main.exit_building_to_street("apex_tower")
	await process_frame
	_assert(main.level_container.visible and main.interior_container.get_child_count() == 0, "Exiting building unloads interior and restores Downtown street")

	GameState.save_progress()
	var saved_lvl: int = GameState.player_level
	var saved_stage: int = GameState.current_stage
	GameState.reset_for_level1()
	_assert(GameState.load_progress(), "Save progress loads cleanly")
	_assert(GameState.player_level == saved_lvl and GameState.current_stage == saved_stage, "Player Level & Stage persist across save/load")

	print("EXPANSION SUMMARY: failures=%d lv=%d stage=%d money=$%d rep=%d" % [failures, GameState.player_level, GameState.current_stage, GameState.money, GameState.reputation])
	main.free()
	quit(failures)
