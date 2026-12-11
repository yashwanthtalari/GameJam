extends Control



## Full HUD, Start Screen, Journal, Pause Menu, Toast Notifications, DialogueBox host, and Level Ending Panels.



signal start_level_requested(level_num: int)

signal restart_level_requested



var objective_label: Label

var day_level_label: Label

var energy_bar: ProgressBar

var energy_label: Label

var stats_label: Label

var prompt_panel: PanelContainer

var prompt_label: Label

var toast_box: VBoxContainer

var dialogue_box: PanelContainer



var start_overlay: ColorRect

var pause_overlay: ColorRect

var journal_overlay: ColorRect

var journal_body: RichTextLabel

var ending_panel: PanelContainer

var ending_title: Label

var ending_text: RichTextLabel

var ending_next_btn: Button

var mute_btn: Button



func _ready() -> void:

	set_anchors_preset(Control.PRESET_FULL_RECT)

	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_hud()

	GameState.state_changed.connect(_refresh)

	GameState.toast_requested.connect(_spawn_toast)

	_refresh()



func _make_panel_style(bg: Color, border: Color, radius: int = 10, pad_x: int = 14, pad_y: int = 10) -> StyleBoxFlat:

	var s := StyleBoxFlat.new()

	s.bg_color = bg

	s.border_color = border

	s.set_border_width_all(1)

	s.set_corner_radius_all(radius)

	s.content_margin_left = pad_x

	s.content_margin_right = pad_x

	s.content_margin_top = pad_y

	s.content_margin_bottom = pad_y

	return s



func _build_hud() -> void:

	# Top bar container

	var top_margin := MarginContainer.new()

	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)

	top_margin.offset_bottom = 115

	top_margin.add_theme_constant_override("margin_left", 18)

	top_margin.add_theme_constant_override("margin_right", 18)

	top_margin.add_theme_constant_override("margin_top", 14)

	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(top_margin)



	var top_row := HBoxContainer.new()

	top_row.add_theme_constant_override("separation", 14)

	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	top_margin.add_child(top_row)



	# Left card: Day, Energy, Objective

	var left_card := PanelContainer.new()

	left_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.86), Color(0.28, 0.45, 0.68, 0.6)))

	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	top_row.add_child(left_card)



	var left_v := VBoxContainer.new()

	left_v.add_theme_constant_override("separation", 6)

	left_card.add_child(left_v)



	var day_energy_row := HBoxContainer.new()

	day_energy_row.add_theme_constant_override("separation", 14)

	left_v.add_child(day_energy_row)



	day_level_label = Label.new()

	day_level_label.add_theme_font_size_override("font_size", 15)

	day_level_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))

	day_energy_row.add_child(day_level_label)



	energy_bar = ProgressBar.new()

	energy_bar.custom_minimum_size = Vector2(140, 18)

	energy_bar.max_value = 100

	energy_bar.show_percentage = false

	day_energy_row.add_child(energy_bar)



	energy_label = Label.new()

	energy_label.add_theme_font_size_override("font_size", 13)

	energy_label.add_theme_color_override("font_color", Color(0.7, 0.95, 0.78))

	day_energy_row.add_child(energy_label)



	objective_label = Label.new()

	objective_label.add_theme_font_size_override("font_size", 16)

	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	objective_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))

	left_v.add_child(objective_label)



	# Right card: Stats & Money + Quick buttons hint

	var right_card := PanelContainer.new()

	right_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.86), Color(0.28, 0.45, 0.68, 0.6)))

	top_row.add_child(right_card)



	var right_v := VBoxContainer.new()

	right_v.add_theme_constant_override("separation", 4)

	right_card.add_child(right_v)



	stats_label = Label.new()

	stats_label.add_theme_font_size_override("font_size", 15)

	stats_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))

	right_v.add_child(stats_label)



	var controls_hint := Label.new()

	controls_hint.text = "WASD Move · Shift Sprint · E Interact · J Journal · Esc Pause"

	controls_hint.add_theme_font_size_override("font_size", 12)

	controls_hint.add_theme_color_override("font_color", Color(0.65, 0.71, 0.8))

	right_v.add_child(controls_hint)



	# Toast feed (top right below stats)

	toast_box = VBoxContainer.new()

	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)

	toast_box.offset_left = -380

	toast_box.offset_top = 112

	toast_box.offset_right = -18

	toast_box.offset_bottom = 320

	toast_box.add_theme_constant_override("separation", 6)

	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(toast_box)



	# Bottom interaction prompt

	prompt_panel = PanelContainer.new()

	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)

	prompt_panel.offset_left = -310

	prompt_panel.offset_top = -68

	prompt_panel.offset_right = 310

	prompt_panel.offset_bottom = -22

	prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.88), Color(0.95, 0.78, 0.35, 0.75), 18, 18, 8))

	prompt_panel.visible = false

	add_child(prompt_panel)



	prompt_label = Label.new()

	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	prompt_label.add_theme_font_size_override("font_size", 15)

	prompt_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))

	prompt_panel.add_child(prompt_label)



	# Dialogue Box (bottom center)

	var dlg_script := load("res://scripts/dialogue_box.gd")

	dialogue_box = PanelContainer.new()

	dialogue_box.set_script(dlg_script)

	dialogue_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)

	dialogue_box.offset_left = -390

	dialogue_box.offset_top = -270

	dialogue_box.offset_right = 390

	dialogue_box.offset_bottom = -24

	add_child(dialogue_box)



	_build_start_overlay()

	_build_pause_overlay()

	_build_journal_overlay()

	_build_ending_panel()



func _build_start_overlay() -> void:

	start_overlay = ColorRect.new()

	start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)

	start_overlay.color = Color(0.04, 0.06, 0.1, 0.84)

	add_child(start_overlay)



	var center := CenterContainer.new()

	center.set_anchors_preset(Control.PRESET_FULL_RECT)

	start_overlay.add_child(center)



	var card := PanelContainer.new()

	card.custom_minimum_size = Vector2(540, 360)

	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.38, 0.72, 0.98, 0.85), 16, 32, 28))

	center.add_child(card)



	var v := VBoxContainer.new()

	v.add_theme_constant_override("separation", 14)

	card.add_child(v)



	var title := Label.new()

	title.text = "ONE MORE DAY"

	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override("font_size", 36)

	title.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))

	v.add_child(title)



	var sub := Label.new()

	sub.text = "Start with one small skill. Help someone genuinely.\nTurn trust into your first breakthrough — and keep growing."

	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	sub.add_theme_font_size_override("font_size", 15)

	sub.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))

	v.add_child(sub)



	var btn1 := Button.new()

	btn1.text = "Start Level 1: The First Breakthrough"

	btn1.custom_minimum_size = Vector2(0, 44)

	btn1.pressed.connect(func():

		AudioManager.play("select")

		start_overlay.visible = false

		GameState.ui_blocking = false

		start_level_requested.emit(1)

	)

	v.add_child(btn1)



	var btn2 := Button.new()

	btn2.text = "Play Level 2: Growing Momentum (Downtown)"

	btn2.custom_minimum_size = Vector2(0, 42)

	btn2.pressed.connect(func():

		AudioManager.play("select")

		start_overlay.visible = false

		GameState.ui_blocking = false

		start_level_requested.emit(2)

	)

	v.add_child(btn2)



	var controls := Label.new()

	controls.text = "Controls: Click screen to look around · WASD Move · Shift Sprint · E Interact · J Journal · Esc Menu"

	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	controls.add_theme_font_size_override("font_size", 13)

	controls.add_theme_color_override("font_color", Color(0.64, 0.71, 0.82))

	v.add_child(controls)



func _build_pause_overlay() -> void:

	pause_overlay = ColorRect.new()

	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)

	pause_overlay.color = Color(0.03, 0.05, 0.08, 0.72)

	pause_overlay.visible = false

	add_child(pause_overlay)



	var center := CenterContainer.new()

	center.set_anchors_preset(Control.PRESET_FULL_RECT)

	pause_overlay.add_child(center)



	var card := PanelContainer.new()

	card.custom_minimum_size = Vector2(380, 290)

	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.45, 0.65, 0.9, 0.75), 14, 24, 22))

	center.add_child(card)



	var v := VBoxContainer.new()

	v.add_theme_constant_override("separation", 10)

	card.add_child(v)



	var lbl := Label.new()

	lbl.text = "PAUSED"

	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	lbl.add_theme_font_size_override("font_size", 24)

	v.add_child(lbl)



	var resume_btn := Button.new()

	resume_btn.text = "Resume"

	resume_btn.pressed.connect(toggle_pause)

	v.add_child(resume_btn)



	mute_btn = Button.new()

	mute_btn.text = "Audio: ON"

	mute_btn.pressed.connect(func():

		var is_muted := AudioManager.toggle_mute()

		mute_btn.text = "Audio: OFF" if is_muted else "Audio: ON"

		AudioManager.play("click")

	)

	v.add_child(mute_btn)



	var restart_btn := Button.new()

	restart_btn.text = "Restart Current Level"

	restart_btn.pressed.connect(func():

		AudioManager.play("select")

		pause_overlay.visible = false

		GameState.ui_blocking = false

		restart_level_requested.emit()

	)

	v.add_child(restart_btn)



	var switch_btn := Button.new()

	switch_btn.text = "Back to Title Screen"

	switch_btn.pressed.connect(func():

		AudioManager.play("click")

		pause_overlay.visible = false

		show_start_screen()

	)

	v.add_child(switch_btn)



func _build_journal_overlay() -> void:

	journal_overlay = ColorRect.new()

	journal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)

	journal_overlay.color = Color(0.03, 0.05, 0.08, 0.72)

	journal_overlay.visible = false

	add_child(journal_overlay)



	var center := CenterContainer.new()

	center.set_anchors_preset(Control.PRESET_FULL_RECT)

	journal_overlay.add_child(center)



	var card := PanelContainer.new()

	card.custom_minimum_size = Vector2(620, 420)

	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.1, 0.15, 0.97), Color(0.95, 0.78, 0.35, 0.75), 14, 24, 20))

	center.add_child(card)



	var v := VBoxContainer.new()

	v.add_theme_constant_override("separation", 12)

	card.add_child(v)



	var hdr := Label.new()

	hdr.text = "PROGRESS JOURNAL & NETWORK"

	hdr.add_theme_font_size_override("font_size", 22)

	hdr.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))

	v.add_child(hdr)



	journal_body = RichTextLabel.new()

	journal_body.bbcode_enabled = true

	journal_body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	v.add_child(journal_body)



	var close_btn := Button.new()

	close_btn.text = "Close [J / Esc]"

	close_btn.pressed.connect(toggle_journal)

	v.add_child(close_btn)



func _build_ending_panel() -> void:

	ending_panel = PanelContainer.new()

	ending_panel.set_anchors_preset(Control.PRESET_CENTER)

	ending_panel.offset_left = -330

	ending_panel.offset_top = -220

	ending_panel.offset_right = 330

	ending_panel.offset_bottom = 220

	ending_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.14, 0.97), Color(0.98, 0.82, 0.42, 0.9), 16, 28, 24))

	ending_panel.visible = false

	add_child(ending_panel)



	var v := VBoxContainer.new()

	v.add_theme_constant_override("separation", 12)

	ending_panel.add_child(v)



	ending_title = Label.new()

	ending_title.text = "THE FIRST BREAKTHROUGH"

	ending_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	ending_title.add_theme_font_size_override("font_size", 26)

	ending_title.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))

	v.add_child(ending_title)



	ending_text = RichTextLabel.new()

	ending_text.bbcode_enabled = true

	ending_text.size_flags_vertical = Control.SIZE_EXPAND_FILL

	v.add_child(ending_text)



	var btn_row := HBoxContainer.new()

	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER

	btn_row.add_theme_constant_override("separation", 12)

	v.add_child(btn_row)



	ending_next_btn = Button.new()

	ending_next_btn.text = "Continue to Level 2: Growing Momentum"

	ending_next_btn.pressed.connect(func():

		AudioManager.play("select")

		ending_panel.visible = false

		GameState.ui_blocking = false

		start_level_requested.emit(2)

	)

	btn_row.add_child(ending_next_btn)



	var explore_btn := Button.new()

	explore_btn.text = "Keep Exploring"

	explore_btn.pressed.connect(func():

		AudioManager.play("click")

		ending_panel.visible = false

		GameState.ui_blocking = false

	)

	btn_row.add_child(explore_btn)



func show_start_screen() -> void:

	start_overlay.visible = true

	ending_panel.visible = false

	journal_overlay.visible = false

	GameState.ui_blocking = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE



func hide_start_screen() -> void:
	start_overlay.visible = false
	GameState.ui_blocking = false

func is_start_visible() -> bool:

	return start_overlay.visible



func toggle_pause() -> void:

	if start_overlay.visible or dialogue_box.is_open() or ending_panel.visible:

		return

	if journal_overlay.visible:

		toggle_journal()

		return

	pause_overlay.visible = not pause_overlay.visible

	GameState.ui_blocking = pause_overlay.visible

	if pause_overlay.visible:

		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

		AudioManager.play("open")

	else:

		AudioManager.play("close")



func toggle_journal() -> void:

	if start_overlay.visible or dialogue_box.is_open() or pause_overlay.visible or ending_panel.visible:

		return

	journal_overlay.visible = not journal_overlay.visible

	GameState.ui_blocking = journal_overlay.visible

	if journal_overlay.visible:

		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

		AudioManager.play("open")

		_populate_journal()

	else:

		AudioManager.play("close")



func _populate_journal() -> void:
	var s_stats: Dictionary = GameState.stats
	var done: Callable = func(b: bool) -> String: return "[color=#7ef29a][x][/color]" if b else "[color=#9aa5b8][ ][/color]"
	var txt: String = "[b]Day %d  |  Level %d[/b]  |  Money: [color=#ffd166]$%d[/color]  |  Reputation: [color=#7ec8ff]%d[/color]\n" % [GameState.day, GameState.current_level, GameState.money, GameState.reputation]
	txt += "Energy: %d/%d  |  Tech:%d  Biz:%d  Comm:%d  Conf:%d  Disc:%d\n\n" % [GameState.energy, GameState.max_energy, s_stats.technical_skill, s_stats.business_skill, s_stats.communication, s_stats.confidence, s_stats.discipline]

	if GameState.current_level == 1:
		var f := GameState.flags
		txt += "[b]Level 1 Milestones[/b]\n"
		txt += "%s Learn a small web skill\n" % done.call(bool(f.get("learned_skill", false)))
		txt += "%s Practice a tiny real page\n" % done.call(bool(f.get("did_practice_task", false)))
		txt += "%s Meet Sam and understand his problem\n" % done.call(bool(f.get("met_helper_npc", false)))
		txt += "%s Help Sam with the broken mobile order form\n" % done.call(bool(f.get("helped_npc", false)))
		txt += "%s Meet Maya (community connection)\n" % done.call(bool(f.get("met_maya", false)))
		txt += "%s Build a Shop Page prototype\n" % done.call(bool(f.get("built_prototype", false)))
		txt += "%s Demonstrate prototype to Sam / unlock opportunity\n" % done.call(bool(f.get("demoed_product", false)))
		txt += "%s Land first paid project\n" % done.call(bool(f.get("first_customer", false)))
		txt += "%s Reflect at apartment doorway\n\n" % done.call(bool(f.get("level_complete", false)))
	else:
		var f2 := GameState.level2_flags
		txt += "[b]Level 2 Milestones[/b]\n"
		txt += "%s Choose specialization (%s)\n" % [done.call(bool(f2.get("learned_specialty", false))), str(f2.get("specialty_track", "None"))]
		txt += "%s Help Alex's boutique\n" % done.call(bool(f2.get("helped_alex", false)))
		txt += "%s Mentor Leo\n" % done.call(bool(f2.get("mentored_leo", false)))
		txt += "%s Land Priya retainer\n\n" % done.call(bool(f2.get("landed_retainer", false)))

	# Connections / NPC memory (P4)
	txt += "[b]Connections Journal[/b]\n"
	var any_conn: bool = false
	for npc_name: String in GameState.npc_memory.keys():
		any_conn = true
		var mem: Dictionary = GameState.npc_memory[npc_name]
		var trust_n: int = int(mem.get("trust", 0))
		txt += "[color=#b9d7ff]%s[/color]  Trust: %d/3\n" % [npc_name.capitalize(), trust_n]
		var actions: Array[String] = []
		if bool(mem.get("met", false)):
			actions.append("met")
		if bool(mem.get("helped", false)):
			actions.append("helped")
		if bool(mem.get("asked_details", false)) or bool(mem.get("felt_heard", false)):
			actions.append("listened")
		if bool(mem.get("prototype_demoed", false)):
			actions.append("prototype demoed")
		if bool(mem.get("saw_demo", false)):
			actions.append("saw demo")
		if bool(mem.get("intro_given", false)):
			actions.append("introduction given")
		if bool(mem.get("hired", false)) or bool(mem.get("paid", false)):
			actions.append("paid opportunity")
		if actions.size() > 0:
			txt += "  Actions: %s\n" % ", ".join(actions)
		else:
			txt += "  Actions: -\n"
	# Opportunity summary
	var opps: Array[String] = []
	if GameState.flags.get("got_intro", false): opps.append("Introduction/opportunity unlocked")
	if GameState.flags.get("first_customer", false): opps.append("First paid client")
	if GameState.flags.get("met_maya", false): opps.append("Maya connection")
	if not any_conn:
		txt += "[color=#9aa5b8]No connections yet. Talk to people outside.[/color]\n"
	if opps.size() > 0:
		txt += "  [color=#ffd166]Opportunities:[/color] %s\n" % ", ".join(opps)

	txt += "\n[i]Tip: Sleep to restore energy. Real help builds trust and opens doors.[/i]"
	journal_body.text = txt

func _refresh() -> void:
	var loc: String = str(GameState.get_location_name())
	var time_txt := GameState.format_time(GameState.run_elapsed)
	var pb_txt := GameState.format_time(GameState.personal_best)
	day_level_label.text = "DAY %d  |  %s  |  $%d  |  Time %s  PB %s" % [GameState.day, loc, GameState.money, time_txt, pb_txt]

	energy_bar.max_value = GameState.max_energy
	energy_bar.value = GameState.energy
	energy_label.text = "Energy %d/%d" % [GameState.energy, GameState.max_energy]

	objective_label.text = "Objective: " + GameState.objective

	var s_stats: Dictionary = GameState.stats
	stats_label.text = "Tech:%d Biz:%d Comm:%d Conf:%d Disc:%d Rep:%d  (J: journal)" % [
		s_stats.technical_skill, s_stats.business_skill, s_stats.communication, s_stats.confidence, s_stats.discipline, GameState.reputation
	]



func set_prompt(text: String) -> void:

	if text.strip_edges() == "":

		prompt_panel.visible = false

	else:

		prompt_label.text = text

		prompt_panel.visible = true



func _spawn_toast(message: String, kind: String = "info") -> void:

	var p := PanelContainer.new()

	var border := Color(0.45, 0.78, 1.0, 0.8)

	if kind == "money":

		border = Color(0.98, 0.82, 0.35, 0.9)

	elif kind == "warn":

		border = Color(0.98, 0.45, 0.45, 0.9)

	elif kind == "skill":

		border = Color(0.45, 0.95, 0.68, 0.9)

	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.1, 0.15, 0.92), border, 8, 12, 6))

	var lbl := Label.new()

	lbl.text = message

	lbl.add_theme_font_size_override("font_size", 14)

	p.add_child(lbl)

	toast_box.add_child(p)

	var tw := create_tween()

	tw.tween_interval(2.6)

	tw.tween_property(p, "modulate:a", 0.0, 0.45)

	tw.tween_callback(p.queue_free)



func hide_ending() -> void:
	ending_panel.visible = false
	GameState.ui_blocking = false

func show_ending(level_num: int) -> void:

	GameState.ui_blocking = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	AudioManager.play("level_complete")

	ending_panel.visible = true

	if level_num == 1:

		ending_title.text = "THE FIRST BREAKTHROUGH"

		ending_next_btn.visible = true

		ending_next_btn.text = "Continue to Level 2: Growing Momentum"

		var helped: bool = GameState.remembers("sam", "helped")

		var intro: bool = bool(GameState.flags.got_intro)
		var rank := GameState.run_rank if GameState.run_rank != "" else GameState.calculate_rank(GameState.run_elapsed)
		var pb := GameState.format_time(GameState.personal_best)
		var run_t := GameState.format_time(GameState.last_run_time if GameState.last_run_time >= 0 else GameState.run_elapsed)
		var splits_txt := ""
		for k in GameState.run_splits.keys():
			splits_txt += "  - %s: %s\n" % [str(k), GameState.format_time(float(GameState.run_splits[k]))]
		if splits_txt == "":
			splits_txt = "  - (no splits recorded)\n"

		ending_text.text = (
			"[b]Level 1 Complete (Day %d)[/b]\n\n" % GameState.day
			+ "You started with one small skill in your apartment.\nYou practiced, stepped outside, and helped a real person.\n\n"
			+ ("You helped Sam with his broken mobile order form.\n" if helped else "You missed the chance to build trust with Sam.\n")
			+ ("Because trust was real, Sam's network opened a real opportunity.\n" if intro else "")
			+ ("Prototype built: [color=#7ef29a]Yes[/color]\n" if GameState.flags.built_prototype else "Prototype built: [color=#ffb0b0]No[/color]\n")
			+ ("First paid customer: [color=#7ef29a]Yes[/color]\n" if GameState.flags.first_customer else "First paid customer: [color=#ffb0b0]No[/color]\n")
			+ "\nWallet: [color=#ffd166]$%d[/color]  |  Reputation: %d\n" % [GameState.money, GameState.reputation]
			+ "Time: [color=#7ec8ff]%s[/color]  |  Rank: [color=#ffd166]%s[/color]  |  Personal Best: %s\n\n" % [run_t, rank, pb]
			+ "[b]Split Times[/b]\n%s\n" % splits_txt
			+ "[b]Lesson:[/b] A small beginning + real help + trust = opportunity."
		)

	else:

		ending_title.text = "A HELPING HAND"

		ending_next_btn.visible = false

		var track := str(GameState.level2_flags.specialty_track)

		ending_text.text = (

			"[b]Level 2 Complete (Day %d)[/b]\n\n" % GameState.day

			+ "From a single web page in a quiet apartment to a trusted name Downtown.\n\n"

			+ "Specialization: [color=#7ec8ff]%s[/color]\n" % (track if track != "" else "Generalist")

			+ ("You mentored Leo at the coworking space — passing forward the exact help Sam and Maya gave you.\n" if GameState.level2_flags.mentored_leo else "")

			+ "You earned Priya's Tech Hub retainer and built a lasting reputation!\n\n"

			+ "Final Wallet: [color=#ffd166]$%d[/color]  |  Reputation: %d\n\n" % [GameState.money, GameState.reputation]

			+ "[b]Thank you for playing ONE MORE DAY![/b]"

		)

