extends Control

## Full HUD, Start Screen, Continue Save, Settings, Credits, Journal, Pause Menu, Compass, Toast Notifications, DialogueBox host, and Level Ending Panels.

signal start_level_requested(level_num: int)
signal continue_saved_requested
signal restart_level_requested

const UiTheme := preload("res://scripts/ui_theme.gd")

var top_margin: MarginContainer
var objective_label: Label
var day_level_label: Label
var energy_bar: ProgressBar
var energy_fill_style: StyleBoxFlat
var energy_label: Label
var stats_label: Label
var compass_panel: PanelContainer
var compass_label: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_box: VBoxContainer
var dialogue_box: PanelContainer

var start_overlay: ColorRect
var continue_btn: Button
var pause_overlay: ColorRect
var settings_overlay: ColorRect
var credits_overlay: ColorRect
var journal_overlay: ColorRect
var journal_body: RichTextLabel
var ending_panel: PanelContainer
var ending_title: Label
var ending_text: RichTextLabel
var ending_next_btn: Button
var mute_btn: Button

var _settings_return_to := "pause" # "start" or "pause"
var _fullscreen_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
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
	top_margin = MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_bottom = 108
	top_margin.add_theme_constant_override("margin_left", 16)
	top_margin.add_theme_constant_override("margin_right", 16)
	top_margin.add_theme_constant_override("margin_top", 12)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_margin)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# Left card: Day, Energy, Objective
	var left_card := PanelContainer.new()
	left_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.88), Color(0.28, 0.45, 0.68, 0.65)))
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_stretch_ratio = 1.65
	top_row.add_child(left_card)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 6)
	left_card.add_child(left_v)

	var day_energy_row := HBoxContainer.new()
	day_energy_row.add_theme_constant_override("separation", 12)
	left_v.add_child(day_energy_row)

	day_level_label = Label.new()
	day_level_label.add_theme_font_size_override("font_size", 14)
	day_level_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	day_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	day_energy_row.add_child(day_level_label)

	energy_bar = ProgressBar.new()
	energy_bar.custom_minimum_size = Vector2(126, 16)
	energy_bar.max_value = 100
	energy_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.17, 0.24, 0.95)
	bar_bg.set_corner_radius_all(6)
	energy_bar.add_theme_stylebox_override("background", bar_bg)
	energy_fill_style = StyleBoxFlat.new()
	energy_fill_style.bg_color = Color(0.32, 0.86, 0.54)
	energy_fill_style.set_corner_radius_all(6)
	energy_bar.add_theme_stylebox_override("fill", energy_fill_style)
	energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	day_energy_row.add_child(energy_bar)

	energy_label = Label.new()
	energy_label.add_theme_font_size_override("font_size", 13)
	energy_label.add_theme_color_override("font_color", Color(0.7, 0.95, 0.78))
	day_energy_row.add_child(energy_label)

	objective_label = Label.new()
	objective_label.add_theme_font_size_override("font_size", 15)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	left_v.add_child(objective_label)

	# Right card: Stats & compact Controls Hint (bounded width so it never clips)
	var right_card := PanelContainer.new()
	right_card.custom_minimum_size = Vector2(430, 0)
	right_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.88), Color(0.28, 0.45, 0.68, 0.65)))
	top_row.add_child(right_card)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 4)
	right_card.add_child(right_v)

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 14)
	stats_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	right_v.add_child(stats_label)

	var controls_hint := Label.new()
	controls_hint.text = "WASD Move · Shift Sprint · E Act · Q Door · J Journal · Esc Pause"
	controls_hint.add_theme_font_size_override("font_size", 11)
	controls_hint.add_theme_color_override("font_color", Color(0.65, 0.71, 0.8))
	right_v.add_child(controls_hint)

	# Top-center Objective Compass Pill
	compass_panel = PanelContainer.new()
	compass_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass_panel.offset_left = -165
	compass_panel.offset_top = 114
	compass_panel.offset_right = 165
	compass_panel.offset_bottom = 146
	compass_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.1, 0.15, 0.82), Color(0.98, 0.82, 0.42, 0.55), 14, 14, 5))
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.visible = false
	add_child(compass_panel)

	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_size_override("font_size", 13)
	compass_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	compass_panel.add_child(compass_label)

	# Toast feed (top right below stats, fixed width with word wrap)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.offset_left = -356
	toast_box.offset_top = 110
	toast_box.offset_right = -16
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
	prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.9), Color(0.95, 0.78, 0.35, 0.8), 18, 18, 8))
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
	_build_settings_overlay()
	_build_credits_overlay()
	_build_journal_overlay()
	_build_ending_panel()

func _process(_delta: float) -> void:
	_update_compass()

func _update_compass() -> void:
	if not compass_panel:
		return
	if start_overlay.visible or pause_overlay.visible or journal_overlay.visible or settings_overlay.visible or credits_overlay.visible or ending_panel.visible or dialogue_box.is_open():
		compass_panel.visible = false
		return
	var main := get_tree().get_first_node_in_group("main_controller")
	if not main or not main.has_method("get_objective_target"):
		compass_panel.visible = false
		return
	var info: Dictionary = main.get_objective_target()
	if info.is_empty():
		compass_panel.visible = false
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		compass_panel.visible = false
		return
	var target_pos: Vector3 = info["pos"]
	var delta_vec := target_pos - player.global_position
	delta_vec.y = 0.0
	var dist := delta_vec.length()
	if dist < 2.2:
		compass_panel.visible = false
		return
	var cam := get_viewport().get_camera_3d()
	var fwd := -cam.global_transform.basis.z if cam else -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var dir := delta_vec / dist
	var dot_f := fwd.dot(dir)
	var dot_r := right.dot(dir)
	var arrow := "▲"
	if dot_f < -0.45:
		arrow = "▼"
	elif dot_r > 0.35:
		arrow = "▶"
	elif dot_r < -0.35:
		arrow = "◀"
	compass_label.text = "%s  Next: %s  (%dm)" % [arrow, str(info["name"]), int(round(dist))]
	compass_panel.visible = true

func _build_start_overlay() -> void:
	start_overlay = ColorRect.new()
	start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.color = Color(0.04, 0.06, 0.1, 0.78)
	add_child(start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 410)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.98, 0.82, 0.42, 0.82), 16, 32, 26))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var title := Label.new()
	title.text = "ONE MORE DAY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	v.add_child(title)

	var sub := Label.new()
	sub.text = "Start with one small skill. Help someone genuinely.\nTurn trust into your first breakthrough — and keep growing."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	v.add_child(sub)

	continue_btn = Button.new()
	continue_btn.custom_minimum_size = Vector2(0, 42)
	continue_btn.visible = false
	continue_btn.pressed.connect(func():
		AudioManager.play("select")
		_set_gameplay_hud_visible(true)
		start_overlay.visible = false
		GameState.ui_blocking = false
		continue_saved_requested.emit()
	)
	v.add_child(continue_btn)

	var btn1 := Button.new()
	btn1.text = "Start Level 1: The First Breakthrough"
	btn1.custom_minimum_size = Vector2(0, 44)
	btn1.pressed.connect(func():
		AudioManager.play("select")
		_set_gameplay_hud_visible(true)
		start_overlay.visible = false
		GameState.ui_blocking = false
		GameState.start_run()
		start_level_requested.emit(1)
	)
	v.add_child(btn1)

	var btn2 := Button.new()
	btn2.text = "Play Level 2: Growing Momentum (Downtown)"
	btn2.custom_minimum_size = Vector2(0, 42)
	btn2.pressed.connect(func():
		AudioManager.play("select")
		_set_gameplay_hud_visible(true)
		start_overlay.visible = false
		GameState.ui_blocking = false
		GameState.start_run()
		start_level_requested.emit(2)
	)
	v.add_child(btn2)

	var mode_btn := Button.new()
	mode_btn.name = "ModeButton"
	mode_btn.custom_minimum_size = Vector2(0, 38)
	mode_btn.pressed.connect(func():
		AudioManager.play("tick")
		GameState.run_mode = "speedrun" if GameState.run_mode != "speedrun" else "story"
		GameState.save_save()
		mode_btn.text = _mode_button_text()
		_refresh()
	)
	v.add_child(mode_btn)

	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 10)
	v.add_child(util_row)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(140, 36)
	settings_btn.pressed.connect(func():
		AudioManager.play("open")
		_settings_return_to = "start"
		start_overlay.visible = false
		settings_overlay.visible = true
	)
	util_row.add_child(settings_btn)

	var credits_btn := Button.new()
	credits_btn.text = "Credits"
	credits_btn.custom_minimum_size = Vector2(140, 36)
	credits_btn.pressed.connect(func():
		AudioManager.play("open")
		start_overlay.visible = false
		credits_overlay.visible = true
	)
	util_row.add_child(credits_btn)

	var controls := Label.new()
	controls.text = "Click screen to look · WASD Move · Shift Sprint · E Interact · Q Door · J Journal · Esc Pause"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_theme_font_size_override("font_size", 12)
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
	card.custom_minimum_size = Vector2(400, 340)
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

	var settings_btn := Button.new()
	settings_btn.text = "Settings (Audio / Display)"
	settings_btn.pressed.connect(func():
		AudioManager.play("open")
		_settings_return_to = "pause"
		pause_overlay.visible = false
		settings_overlay.visible = true
	)
	v.add_child(settings_btn)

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
		GameState.save_progress()
		pause_overlay.visible = false
		show_start_screen()
	)
	v.add_child(switch_btn)

func _build_settings_overlay() -> void:
	settings_overlay = ColorRect.new()
	settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	settings_overlay.visible = false
	add_child(settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 380)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.98, 0.82, 0.42, 0.75), 14, 26, 22))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	v.add_child(hdr)

	_add_slider_row(v, "Master Volume", GameState.master_vol, 0.05, 1.0, func(val: float):
		GameState.master_vol = val
		AudioManager.set_bus_volume("Master", val)
	)
	_add_slider_row(v, "Music Volume", GameState.music_vol, 0.01, 1.0, func(val: float):
		GameState.music_vol = val
		AudioManager.set_bus_volume("Music", val)
	)
	_add_slider_row(v, "SFX Volume", GameState.sfx_vol, 0.01, 1.0, func(val: float):
		GameState.sfx_vol = val
		AudioManager.set_bus_volume("SFX", val)
	)
	_add_slider_row(v, "Look Sensitivity", GameState.mouse_sensitivity * 1000.0, 1.0, 6.0, func(val: float):
		GameState.mouse_sensitivity = val / 1000.0
	)

	_fullscreen_btn = Button.new()
	_fullscreen_btn.text = "Display: Fullscreen" if GameState.fullscreen else "Display: Windowed"
	_fullscreen_btn.pressed.connect(func():
		AudioManager.play("click")
		GameState.fullscreen = not GameState.fullscreen
		GameState.apply_audio_and_display_settings()
		_fullscreen_btn.text = "Display: Fullscreen" if GameState.fullscreen else "Display: Windowed"
	)
	v.add_child(_fullscreen_btn)

	var back_btn := Button.new()
	back_btn.text = "Save & Back"
	back_btn.pressed.connect(func():
		AudioManager.play("select")
		GameState.save_save()
		settings_overlay.visible = false
		if _settings_return_to == "start":
			start_overlay.visible = true
		else:
			pause_overlay.visible = true
	)
	v.add_child(back_btn)

func _add_slider_row(parent: VBoxContainer, label_text: String, initial: float, min_v: float, max_v: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(150, 0)
	row.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = (max_v - min_v) / 40.0
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float): on_change.call(v))
	row.add_child(slider)

func _build_credits_overlay() -> void:
	credits_overlay = ColorRect.new()
	credits_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	credits_overlay.visible = false
	add_child(credits_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 380)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.98, 0.82, 0.42, 0.75), 14, 26, 22))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "CREDITS & LICENSES"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	v.add_child(hdr)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.text = (
		"[b]ONE MORE DAY[/b] (v1.0.0)\n"
		+ "A cozy 3D narrative game about small skills, real help, and trust.\n\n"
		+ "[b]3D & Audio Assets (CC0 Public Domain)[/b]\n"
		+ "• Characters: Quaternius — Ultimate Animated Character Pack\n"
		+ "• Buildings, Roads & Furniture: Kenney — City Kit (Suburban, Commercial, Roads) & Furniture Kit\n"
		+ "• UI SFX: Kenney — Interface Sounds & UI Audio\n\n"
		+ "[b]Built with Godot Engine 4[/b]"
	)
	v.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "Back to Title"
	close_btn.pressed.connect(func():
		AudioManager.play("close")
		credits_overlay.visible = false
		start_overlay.visible = true
	)
	v.add_child(close_btn)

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
	card.custom_minimum_size = Vector2(660, 460)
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
	ending_panel.offset_left = -350
	ending_panel.offset_top = -240
	ending_panel.offset_right = 350
	ending_panel.offset_bottom = 240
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

func _set_gameplay_hud_visible(vis: bool) -> void:
	if top_margin:
		top_margin.visible = vis
	if toast_box:
		toast_box.visible = vis
	if not vis and compass_panel:
		compass_panel.visible = false

func show_start_screen() -> void:
	_set_gameplay_hud_visible(false)
	start_overlay.visible = true
	ending_panel.visible = false
	journal_overlay.visible = false
	settings_overlay.visible = false
	credits_overlay.visible = false
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if continue_btn:
		var summary := GameState.get_saved_summary()
		if summary.is_empty():
			continue_btn.visible = false
		else:
			continue_btn.visible = true
			continue_btn.text = "Continue Journey (Day %d · Level %d · $%d)" % [int(summary["day"]), int(summary["level"]), int(summary["money"])]
	_refresh_mode_buttons()

func hide_start_screen() -> void:
	_set_gameplay_hud_visible(true)
	start_overlay.visible = false
	GameState.ui_blocking = false

func is_start_visible() -> bool:
	return start_overlay.visible

func _mode_button_text() -> String:
	if GameState.run_mode == "speedrun":
		return "Mode: SPEEDRUN (timer + splits + rank)  [click for Story]"
	return "Mode: STORY  [click for Speedrun]"

func _refresh_mode_buttons() -> void:
	var mode_btn := start_overlay.find_child("ModeButton", true, false)
	if mode_btn is Button:
		(mode_btn as Button).text = _mode_button_text()

func toggle_pause() -> void:
	if start_overlay.visible or dialogue_box.is_open() or ending_panel.visible or credits_overlay.visible:
		return
	if settings_overlay.visible:
		settings_overlay.visible = false
		pause_overlay.visible = true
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
	if start_overlay.visible or dialogue_box.is_open() or pause_overlay.visible or ending_panel.visible or settings_overlay.visible or credits_overlay.visible:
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

	txt += "[b]Connections Journal[/b]\n"
	var any_conn := false
	for npc_name: String in GameState.npc_memory.keys():
		any_conn = true
		var mem: Dictionary = GameState.npc_memory[npc_name]
		var trust_n: int = int(mem.get("trust", 0))
		txt += "[color=#b9d7ff]%s[/color]  Trust: %d/3\n" % [npc_name.capitalize(), trust_n]
		var actions: Array[String] = []
		if bool(mem.get("met", false)): actions.append("met")
		if bool(mem.get("helped", false)): actions.append("helped")
		if bool(mem.get("asked_details", false)) or bool(mem.get("felt_heard", false)): actions.append("listened")
		if bool(mem.get("prototype_demoed", false)): actions.append("prototype demoed")
		if bool(mem.get("saw_demo", false)): actions.append("saw demo")
		if bool(mem.get("intro_given", false)): actions.append("introduction given")
		if bool(mem.get("mentored", false)): actions.append("mentored")
		if bool(mem.get("hired", false)) or bool(mem.get("paid", false)): actions.append("paid opportunity")
		txt += "  Actions: %s\n" % (", ".join(actions) if actions.size() > 0 else "-")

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
	if GameState.run_mode == "speedrun":
		var time_txt := GameState.format_time(GameState.run_elapsed)
		var pb_txt := GameState.format_time(GameState.personal_best)
		day_level_label.text = "DAY %d · %s · $%d · %s  PB %s" % [GameState.day, loc, GameState.money, time_txt, pb_txt]
	else:
		day_level_label.text = "DAY %d · %s · Wallet $%d" % [GameState.day, loc, GameState.money]

	energy_bar.max_value = GameState.max_energy
	energy_bar.value = GameState.energy
	energy_label.text = "%d/%d" % [GameState.energy, GameState.max_energy]
	if energy_fill_style:
		if GameState.energy <= 20:
			energy_fill_style.bg_color = Color(0.95, 0.36, 0.36)
		elif GameState.energy <= 45:
			energy_fill_style.bg_color = Color(0.96, 0.74, 0.32)
		else:
			energy_fill_style.bg_color = Color(0.32, 0.86, 0.54)

	objective_label.text = "Objective: " + GameState.objective

	var s_stats: Dictionary = GameState.stats
	stats_label.text = "Tech:%d  Biz:%d  Comm:%d  Conf:%d  Disc:%d  Rep:%d" % [
		s_stats.technical_skill, s_stats.business_skill, s_stats.communication, s_stats.confidence, s_stats.discipline, GameState.reputation
	]

func set_prompt(text: String) -> void:
	if text.strip_edges() == "":
		prompt_panel.visible = false
	else:
		prompt_label.text = text
		prompt_panel.visible = true

func _spawn_toast(message: String, kind: String = "info") -> void:
	while toast_box.get_child_count() >= 3:
		var oldest := toast_box.get_child(0)
		toast_box.remove_child(oldest)
		oldest.queue_free()

	var p := PanelContainer.new()
	var border := Color(0.45, 0.78, 1.0, 0.85)
	if kind == "money":
		border = Color(0.98, 0.82, 0.35, 0.92)
	elif kind == "warn":
		border = Color(0.98, 0.45, 0.45, 0.92)
	elif kind == "skill" or kind == "trust":
		border = Color(0.45, 0.95, 0.68, 0.92)
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.1, 0.15, 0.92), border, 8, 12, 6))
	var lbl := Label.new()
	lbl.text = message
	lbl.custom_minimum_size = Vector2(310, 0)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 13)
	p.add_child(lbl)
	toast_box.add_child(p)
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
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
		var speedrun_block := ""
		if GameState.is_speedrun() or not GameState.run_splits.is_empty():
			speedrun_block = "Time: [color=#7ec8ff]%s[/color]  |  Rank: [color=#ffd166]%s[/color]  |  Personal Best: %s\n\n[b]Split Times[/b]\n%s\n" % [run_t, rank, pb, splits_txt]
		else:
			speedrun_block = "\n"

		ending_text.text = (
			"[b]Level 1 Complete (Day %d)[/b]\n\n" % GameState.day
			+ "You started with one small skill in your apartment.\nYou practiced, stepped outside, and helped a real person.\n\n"
			+ ("You helped Sam with his broken mobile order form.\n" if helped else "You missed the chance to build trust with Sam.\n")
			+ ("Because trust was real, Sam's network opened a real opportunity.\n" if intro else "")
			+ ("Prototype built: [color=#7ef29a]Yes[/color]\n" if GameState.flags.built_prototype else "Prototype built: [color=#ffb0b0]No[/color]\n")
			+ ("First paid customer: [color=#7ef29a]Yes[/color]\n" if GameState.flags.first_customer else "First paid customer: [color=#ffb0b0]No[/color]\n")
			+ "\nWallet: [color=#ffd166]$%d[/color]  |  Reputation: %d\n" % [GameState.money, GameState.reputation]
			+ speedrun_block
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
