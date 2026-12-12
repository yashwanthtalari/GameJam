extends Control

## Compact HUD, Start Screen, Continue Save, Settings, Credits, Journal, Pause Menu, Compass, WorkMinigame, Toast Feed, DialogueBox, and Ending Panels.

signal start_level_requested(level_num: int)
signal continue_saved_requested
signal restart_level_requested
## Emitted by the Level 1 start button: main loads Level 1, then plays the voiced intro cinematic.
signal play_intro_requested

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
var onboarding_panel: PanelContainer
var toast_box: VBoxContainer
var dialogue_box: PanelContainer
var work_minigame: ColorRect
var minigame_hub: ColorRect
var among_us_task: ColorRect
var building_menu: ColorRect
var stock_exchange_ui: ColorRect
var trek_minigame: ColorRect
var customize_overlay: ColorRect

# Live minimap (bottom-right) + full map overlay (M key) + journal growth visuals.
var minimap: Control
var level_card: ColorRect
var _level_card_title: Label
var _level_card_sub: Label
var logo_card: ColorRect
var _logo_card_tex: TextureRect
var map_overlay: ColorRect
var map_canvas: Control
var _growth_bars: Dictionary = {}
var _growth_level_lbl: Label
var _growth_trust_box: VBoxContainer

var start_overlay: ColorRect
var continue_btn: Button
var pause_overlay: ColorRect
var bug_overlay: ColorRect
var _bug_text: TextEdit
var _bug_name: LineEdit
var _bug_status: Label
var settings_overlay: ColorRect
var credits_overlay: ColorRect
var journal_overlay: ColorRect
var journal_body: RichTextLabel
var ending_panel: PanelContainer
var ending_title: Label
var ending_text: RichTextLabel
var ending_next_btn: Button
var mute_btn: Button

# Cinematic narration subtitle bar (bottom-center, letterboxed film captions).
var narration_panel: PanelContainer
var _narration_label: Label
var cinematic_hide_hud := false

# Cinematic letterbox bars + full-screen fade for the intro film.
var _letterbox_top: ColorRect
var _letterbox_bottom: ColorRect
var _fade_rect: ColorRect

var _settings_return_to := "pause"
var _fullscreen_btn: Button
var _onboarding_timer := 0.0
var _onboarding_faded := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.build()
	_build_hud()
	GameState.state_changed.connect(_refresh)
	GameState.toast_requested.connect(_spawn_toast)
	_refresh()

func _make_panel_style(bg: Color, border: Color, radius: int = 10, pad_x: int = 12, pad_y: int = 7) -> StyleBoxFlat:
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
	# Compact Top Bar (~45% smaller footprint)
	top_margin = MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.offset_bottom = 76
	top_margin.add_theme_constant_override("margin_left", 14)
	top_margin.add_theme_constant_override("margin_right", 14)
	top_margin.add_theme_constant_override("margin_top", 10)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_margin)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_child(top_row)

	# Left compact pill: Day, Money, Rep, Energy, Objective
	var left_card := PanelContainer.new()
	left_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.84), Color(0.28, 0.45, 0.68, 0.55), 10, 12, 6))
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_stretch_ratio = 2.2
	top_row.add_child(left_card)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 4)
	left_card.add_child(left_v)

	var day_energy_row := HBoxContainer.new()
	day_energy_row.add_theme_constant_override("separation", 10)
	left_v.add_child(day_energy_row)

	day_level_label = Label.new()
	day_level_label.add_theme_font_size_override("font_size", 13)
	day_level_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	day_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	day_energy_row.add_child(day_level_label)

	energy_bar = ProgressBar.new()
	energy_bar.custom_minimum_size = Vector2(96, 12)
	energy_bar.max_value = 100
	energy_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.14, 0.17, 0.24, 0.95)
	bar_bg.set_corner_radius_all(5)
	energy_bar.add_theme_stylebox_override("background", bar_bg)
	energy_fill_style = StyleBoxFlat.new()
	energy_fill_style.bg_color = Color(0.32, 0.86, 0.54)
	energy_fill_style.set_corner_radius_all(5)
	energy_bar.add_theme_stylebox_override("fill", energy_fill_style)
	energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	day_energy_row.add_child(energy_bar)

	energy_label = Label.new()
	energy_label.add_theme_font_size_override("font_size", 12)
	energy_label.add_theme_color_override("font_color", Color(0.7, 0.95, 0.78))
	day_energy_row.add_child(energy_label)

	objective_label = Label.new()
	objective_label.add_theme_font_size_override("font_size", 14)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1.0))
	left_v.add_child(objective_label)

	# Right compact utility pill (detailed stats live in [J] Journal)
	var right_card := PanelContainer.new()
	right_card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.13, 0.84), Color(0.28, 0.45, 0.68, 0.55), 10, 12, 6))
	right_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	top_row.add_child(right_card)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 2)
	right_card.add_child(right_v)

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 13)
	stats_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	right_v.add_child(stats_label)

	var shortcuts_lbl := Label.new()
	shortcuts_lbl.text = "[J] Journal · [Esc] Menu"
	shortcuts_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shortcuts_lbl.add_theme_font_size_override("font_size", 11)
	shortcuts_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
	right_v.add_child(shortcuts_lbl)

	# Top-center Objective Compass Pill
	compass_panel = PanelContainer.new()
	compass_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass_panel.offset_left = -150
	compass_panel.offset_top = 80
	compass_panel.offset_right = 150
	compass_panel.offset_bottom = 108
	compass_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.1, 0.15, 0.8), Color(0.98, 0.82, 0.42, 0.55), 14, 12, 4))
	compass_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass_panel.visible = false
	add_child(compass_panel)

	compass_label = Label.new()
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_size_override("font_size", 12)
	compass_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.58))
	compass_panel.add_child(compass_label)

	# Subtle bottom-left onboarding hint (fades out after 10s of active play)
	onboarding_panel = PanelContainer.new()
	onboarding_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	onboarding_panel.offset_left = 14
	onboarding_panel.offset_top = -48
	onboarding_panel.offset_right = 410
	onboarding_panel.offset_bottom = -14
	onboarding_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.75), Color(0.35, 0.5, 0.7, 0.45), 10, 12, 5))
	onboarding_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(onboarding_panel)

	var ob_lbl := Label.new()
	ob_lbl.text = "WASD Move · Shift Sprint · Click Look · E Interact · Q Door"
	ob_lbl.add_theme_font_size_override("font_size", 12)
	ob_lbl.add_theme_color_override("font_color", Color(0.82, 0.87, 0.94))
	onboarding_panel.add_child(ob_lbl)

	# Toast feed (top right below compact bar)
	toast_box = VBoxContainer.new()
	toast_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_box.offset_left = -336
	toast_box.offset_top = 80
	toast_box.offset_right = -14
	toast_box.offset_bottom = 260
	toast_box.add_theme_constant_override("separation", 5)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)

	# Bottom interaction prompt
	prompt_panel = PanelContainer.new()
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -280
	prompt_panel.offset_top = -62
	prompt_panel.offset_right = 280
	prompt_panel.offset_bottom = -20
	prompt_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.9), Color(0.95, 0.78, 0.35, 0.8), 16, 16, 6))
	prompt_panel.visible = false
	add_child(prompt_panel)

	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 14)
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

	# Tactile Work Minigame Overlay
	var mg_script := load("res://scripts/work_minigame.gd")
	work_minigame = ColorRect.new()
	work_minigame.set_script(mg_script)
	add_child(work_minigame)

	# Modular Multi-Challenge Minigame Hub
	var hub_script := load("res://scripts/minigame_hub.gd")
	minigame_hub = ColorRect.new()
	minigame_hub.set_script(hub_script)
	add_child(minigame_hub)

	# Among Us-style Choice Micro-Task Overlay
	var au_script := load("res://scripts/among_us_tasks.gd")
	among_us_task = ColorRect.new()
	among_us_task.set_script(au_script)
	add_child(among_us_task)

	# Functional Building & Floor Navigation UI
	var bmenu_script := load("res://scripts/building_menu.gd")
	building_menu = ColorRect.new()
	building_menu.set_script(bmenu_script)
	building_menu.floor_selected.connect(func(b_id: String, f_id: String):
		var mc := get_tree().get_first_node_in_group("main_controller")
		if mc and mc.has_method("enter_building_floor"):
			mc.enter_building_floor(b_id, f_id)
	)
	building_menu.exit_to_street_requested.connect(func(b_id: String):
		var mc := get_tree().get_first_node_in_group("main_controller")
		if mc and mc.has_method("exit_building_to_street"):
			mc.exit_building_to_street(b_id)
	)
	add_child(building_menu)

	# Simulated Horizon Stock Exchange Dashboard
	var se_script := load("res://scripts/stock_exchange_ui.gd")
	stock_exchange_ui = ColorRect.new()
	stock_exchange_ui.set_script(se_script)
	add_child(stock_exchange_ui)

	# Mountain Trekking — pixelated 2D hanging-climb minigame
	var trek_script := load("res://scripts/trek_minigame.gd")
	trek_minigame = ColorRect.new()
	trek_minigame.set_script(trek_script)
	trek_minigame.trek_finished.connect(func(reached: bool, pct: float):
		var mc2 := get_tree().get_first_node_in_group("main_controller")
		if mc2 and mc2.has_method("_on_trek_finished"):
			mc2._on_trek_finished(reached, pct)
	)
	add_child(trek_minigame)

	# Character customization (live 3D preview turntable)
	var cust_script := load("res://scripts/customize_overlay.gd")
	customize_overlay = ColorRect.new()
	customize_overlay.set_script(cust_script)
	customize_overlay.closed.connect(_on_customize_closed)
	add_child(customize_overlay)

	_build_minimap()
	_build_map_overlay()
	_build_level_card()
	_build_logo_card()

	_build_narration_panel()
	_build_cinematic_frame()
	_build_start_overlay()
	_build_pause_overlay()
	_build_settings_overlay()
	_build_bug_overlay()
	_build_credits_overlay()
	_build_journal_overlay()
	_build_ending_panel()

## Bottom-center narration subtitle bar for the intro cinematic. Text is also spoken
## aloud via AudioManager.speak_line("Narrator", ...) by main.gd.
func _build_narration_panel() -> void:
	narration_panel = PanelContainer.new()
	narration_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	narration_panel.offset_left = -460
	narration_panel.offset_top = -132
	narration_panel.offset_right = 460
	narration_panel.offset_bottom = -72
	narration_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.04, 0.07, 0.88), Color(0.98, 0.82, 0.42, 0.45), 10, 18, 8))
	narration_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	narration_panel.visible = false
	add_child(narration_panel)

	_narration_label = Label.new()
	_narration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration_label.add_theme_font_size_override("font_size", 16)
	_narration_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	narration_panel.add_child(_narration_label)

func show_narration(text: String) -> void:
	if _narration_label:
		_narration_label.text = text
	if narration_panel:
		narration_panel.visible = true

func hide_narration() -> void:
	if narration_panel:
		narration_panel.visible = false

func is_narration_visible() -> bool:
	return narration_panel != null and narration_panel.visible

## Letterbox bars + fade overlay, created once and animated by the intro film.
func _build_cinematic_frame() -> void:
	_letterbox_top = ColorRect.new()
	_letterbox_top.color = Color(0, 0, 0, 1)
	_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_letterbox_top.offset_bottom = 0
	_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_top)

	_letterbox_bottom = ColorRect.new()
	_letterbox_bottom.color = Color(0, 0, 0, 1)
	_letterbox_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_letterbox_bottom.offset_top = 0
	_letterbox_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_letterbox_bottom)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 1)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.modulate.a = 0.0
	add_child(_fade_rect)

## Animates the letterbox bars in (film start) or out (film end). Bar height ~9% of screen.
func set_letterbox(on: bool) -> void:
	if not _letterbox_top or not _letterbox_bottom:
		return
	var bar := DisplayServer.window_get_size().y * 0.09 if on else 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_letterbox_top, "offset_bottom", bar, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_letterbox_bottom, "offset_top", -bar, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Fades the whole screen to/from black (film open/close, shot transitions).
func fade_screen(to_black: bool, dur: float = 0.7) -> void:
	if not _fade_rect:
		return
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", 1.0 if to_black else 0.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## During the intro film the gameplay HUD hides itself (top bar, toasts, compass);
## the narration subtitle bar stays up. main.gd toggles this around the cinematic.
func set_cinematic_hud_hidden(hidden: bool) -> void:
	cinematic_hide_hud = hidden
	if hidden:
		if top_margin:
			top_margin.visible = false
		if toast_box:
			toast_box.visible = false
		if compass_panel:
			compass_panel.visible = false
		if onboarding_panel:
			onboarding_panel.visible = false

# ---------------------------------------------------------------------- maps
# One shared renderer draws both the live minimap and the full map overlay:
# parchment district, roads, POI dots with labels (full map), NPC dots, the
# pulsing objective star with a navigation line, and the player arrow.

const MAP_POIS_L1 := [
	["Apartment", Vector3(-12.4, 0, 8.8)],
	["Sam's Shop", Vector3(-6.0, 0, -7.0)],
	["Coworking", Vector3(14.8, 0, 11.0)],
	["Corner Café", Vector3(24.0, 0, -6.0)],
	["Park & Trailhead", Vector3(25.0, 0, 19.5)],
]
const MAP_POIS_L2 := [
	["Loft (Home)", Vector3(-14.4, 0, 8.8)],
	["Apex Tower", Vector3(1.2, 0, -6.0)],
	["Stock Exchange", Vector3(13.5, 0, -6.0)],
	["Alex's Boutique", Vector3(-10.5, 0, -5.8)],
	["Tech Hub", Vector3(22.6, 0, 6.2)],
	["Coworking Hub", Vector3(12.6, 0, 6.8)],
]
const MAP_NPC_NAMES := ["Sam", "Maya", "Alex", "Leo", "Priya", "Customer", "Barista"]

var _minimap_timer := 0.0

func _build_minimap() -> void:
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	minimap.offset_left = -196
	minimap.offset_top = -152
	minimap.offset_right = -16
	minimap.offset_bottom = -16
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(func(): _draw_map_into(minimap, minimap.get_rect(), false))
	add_child(minimap)

func _build_map_overlay() -> void:
	map_overlay = ColorRect.new()
	map_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	map_overlay.visible = false
	add_child(map_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 600)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.1, 0.15, 0.98), Color(0.95, 0.78, 0.35, 0.8), 14, 24, 18))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "TOWN MAP — [M] to close"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	v.add_child(hdr)

	map_canvas = Control.new()
	map_canvas.custom_minimum_size = Vector2(760, 470)
	map_canvas.draw.connect(func(): _draw_map_into(map_canvas, map_canvas.get_rect(), true))
	v.add_child(map_canvas)

	var legend := Label.new()
	legend.text = "◆ Objective   ● People   ▲ You   Gold line = your partly-guided route. Press M again to close."
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.add_theme_font_size_override("font_size", 13)
	legend.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
	v.add_child(legend)

# ------------------------------------------------------------- brand cards
# Level-transition intertitle + intro logo moment. Both are pure visuals:
# mouse_filter IGNORE, never set ui_blocking, auto-fade — so tests and
# gameplay logic are never gated behind them.

func _brand_texture_rect(path: String, min_size: Vector2) -> TextureRect:
	var tex := load(path) as Texture2D
	var tr := TextureRect.new()
	if tex:
		tr.texture = tex
	tr.custom_minimum_size = min_size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return tr

func _build_level_card() -> void:
	level_card = ColorRect.new()
	level_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	level_card.color = Color(0.03, 0.05, 0.1, 0.92)
	level_card.visible = false
	level_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(level_card)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_card.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(v)
	v.add_child(_brand_texture_rect("res://assets/title_art.png", Vector2(560, 315)))
	_level_card_title = Label.new()
	_level_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_card_title.add_theme_font_size_override("font_size", 34)
	_level_card_title.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	v.add_child(_level_card_title)
	_level_card_sub = Label.new()
	_level_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_card_sub.add_theme_font_size_override("font_size", 17)
	_level_card_sub.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	v.add_child(_level_card_sub)

func show_level_card(level_num: int) -> void:
	if level_card == null:
		return
	if level_num == 2:
		_level_card_title.text = "LEVEL 2 — GROWING MOMENTUM"
		_level_card_sub.text = "Downtown. New streets, new stakes.\nA sharper look for the climb ahead."
	else:
		_level_card_title.text = "LEVEL 1 — THE FIRST BREAKTHROUGH"
		_level_card_sub.text = "One small skill. One more day."
	level_card.visible = true
	level_card.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(level_card, "modulate:a", 1.0, 0.45)
	tw.tween_interval(1.7)
	tw.tween_property(level_card, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): level_card.visible = false)

func _build_logo_card() -> void:
	logo_card = ColorRect.new()
	logo_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo_card.color = Color(0.02, 0.03, 0.06, 1.0)
	logo_card.visible = false
	logo_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo_card)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo_card.add_child(center)
	_logo_card_tex = _brand_texture_rect("res://assets/title_art.png", Vector2(560, 315))
	center.add_child(_logo_card_tex)

func show_logo_card(duration: float = 2.3) -> void:
	if logo_card == null:
		return
	logo_card.visible = true
	logo_card.modulate.a = 0.0
	_logo_card_tex.scale = Vector2(0.92, 0.92)
	_logo_card_tex.pivot_offset = Vector2(280, 157)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(logo_card, "modulate:a", 1.0, 0.5)
	tw.tween_property(_logo_card_tex, "scale", Vector2.ONE, duration * 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(maxf(0.2, duration - 1.1))
	tw.tween_property(logo_card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(func(): logo_card.visible = false)

func toggle_map() -> void:
	if start_overlay.visible or dialogue_box.is_open() or pause_overlay.visible or ending_panel.visible or settings_overlay.visible or credits_overlay.visible or work_minigame.is_active() or (minigame_hub and minigame_hub.is_active()) or (among_us_task and among_us_task.is_active()) or (trek_minigame and trek_minigame.is_active()) or (building_menu and building_menu.visible) or (stock_exchange_ui and stock_exchange_ui.visible) or journal_overlay.visible:
		return
	map_overlay.visible = not map_overlay.visible
	GameState.ui_blocking = map_overlay.visible
	if map_overlay.visible:
		prompt_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		AudioManager.play("open")
		map_canvas.queue_redraw()
	else:
		AudioManager.play("close")

func is_map_visible() -> bool:
	return map_overlay != null and map_overlay.visible

func _map_bounds() -> Rect2:
	if GameState.current_level == 2:
		return Rect2(-38.0, -29.0, 76.0, 58.0)  # x0, z0, w, d (z0 = north edge)
	return Rect2(-33.0, -26.0, 66.0, 52.0)

func _map_to_screen(rect: Rect2, world: Vector3, bounds: Rect2) -> Vector2:
	var nx := (world.x - bounds.position.x) / bounds.size.x
	var nz := (world.z - bounds.position.y) / bounds.size.y  # 0 at north edge
	# North (-z) is up on the map.
	return Vector2(rect.position.x + nx * rect.size.x, rect.position.y + nz * rect.size.y)

func _draw_map_into(canvas: Control, rect: Rect2, big: bool) -> void:
	var main := get_tree().get_first_node_in_group("main_controller") as Node3D
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not player:
		return
	var bounds := _map_bounds()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	var pad := 4.0
	var plot := Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad * 2.0, pad * 2.0))

	# Parchment + district tint bands.
	canvas.draw_rect(rect, Color(0.11, 0.13, 0.18, 0.92))
	canvas.draw_rect(plot, Color(0.16, 0.22, 0.16, 1.0))
	canvas.draw_rect(plot, Color(0.95, 0.78, 0.35, 0.5), false, 1.5)

	# Roads: EW avenue (z=0) + NS street (x≈6 L1 / x≈6 L2) — drawn as pale bands.
	var road_col := Color(0.62, 0.6, 0.55, 0.85)
	for wz in [0.0]:
		var a := _map_to_screen(plot, Vector3(bounds.position.x, 0, wz), bounds)
		var b := _map_to_screen(plot, Vector3(bounds.position.x + bounds.size.x, 0, wz), bounds)
		canvas.draw_line(a + Vector2(0, -3), b + Vector2(0, -3), road_col, 5.0)
		canvas.draw_line(a + Vector2(0, 3), b + Vector2(0, 3), road_col, 5.0)
	for wx in [6.0]:
		var a2 := _map_to_screen(plot, Vector3(wx, 0, bounds.position.y), bounds)
		var b2 := _map_to_screen(plot, Vector3(wx, 0, bounds.position.y + bounds.size.y), bounds)
		canvas.draw_line(a2 + Vector2(-3, 0), b2 + Vector2(-3, 0), road_col, 5.0)
		canvas.draw_line(a2 + Vector2(3, 0), b2 + Vector2(3, 0), road_col, 5.0)

	# POIs (labels drawn directly — no child nodes to leak on redraw).
	var pois: Array = MAP_POIS_L2 if GameState.current_level == 2 else MAP_POIS_L1
	var font: Font = ThemeDB.fallback_font
	for poi in pois:
		var p: Vector3 = poi[1]
		var sp := _map_to_screen(plot, p, bounds)
		if big:
			canvas.draw_circle(sp, 5.0, Color(0.55, 0.8, 1.0))
			canvas.draw_string(font, sp + Vector2(8, 4), str(poi[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.9, 0.98))
		else:
			canvas.draw_circle(sp, 2.6, Color(0.55, 0.8, 1.0))

	# NPC dots (live positions).
	var level_node: Node = main.get("_active_level_node") if main else null
	if level_node:
		for nm in MAP_NPC_NAMES:
			var n := level_node.get_node_or_null(nm) as Node3D
			if n and n.visible:
				var sp2 := _map_to_screen(plot, n.global_position, bounds)
				canvas.draw_circle(sp2, 3.2 if big else 2.2, Color(0.98, 0.62, 0.78))

	# Objective: pulsing star + navigation line from the player.
	var psp := _map_to_screen(plot, player.global_position, bounds)
	if main and main.has_method("get_objective_target"):
		var info: Dictionary = main.get_objective_target()
		if not info.is_empty():
			var op: Vector3 = info["pos"]
			var osp := _map_to_screen(plot, op, bounds)
			# Dashed guide line player -> objective.
			var seg := osp - psp
			var seg_len := seg.length()
			if seg_len > 4.0:
				var dirv := seg / seg_len
				var t := 0.0
				while t < seg_len:
					canvas.draw_line(psp + dirv * t, psp + dirv * minf(t + 7.0, seg_len), Color(0.98, 0.82, 0.42, 0.85), 2.0)
					t += 13.0
			var r := (7.0 if big else 4.5) + pulse * 3.0
			canvas.draw_arc(osp, r, 0, TAU, 24, Color(0.98, 0.82, 0.42, 0.55 + pulse * 0.4), 2.0)
			canvas.draw_circle(osp, 3.4 if big else 2.4, Color(0.98, 0.82, 0.42))
			if big:
				canvas.draw_string(font, osp + Vector2(9, -8), "→ " + str(info.get("name", "Objective")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.98, 0.85, 0.5))

	# Player arrow (facing).
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	var fdir := Vector2(fwd.x, -fwd.z).normalized() if fwd.length() > 0.01 else Vector2(0, -1)
	var side := Vector2(-fdir.y, fdir.x)
	var sz := 8.0 if big else 5.5
	var tip := psp + fdir * sz * 1.5
	var left := psp - fdir * sz + side * sz * 0.8
	var right := psp - fdir * sz - side * sz * 0.8
	canvas.draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(1, 1, 1))
	canvas.draw_circle(psp, 2.0, Color(0.2, 0.2, 0.25))

	# North marker.
	canvas.draw_string(font, plot.position + Vector2(plot.size.x - 16.0, 16.0), "N▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.92, 0.95))

## Opens the character customizer from title or pause; returns cleanly on close.
func open_customize(return_to: String = "pause") -> void:
	if customize_overlay == null or customize_overlay.visible:
		return
	if return_to == "pause":
		pause_overlay.visible = false
	elif return_to == "start":
		start_overlay.visible = false
	customize_overlay.open_customize(return_to)

func _on_customize_closed(return_to: String) -> void:
	if return_to == "pause":
		pause_overlay.visible = true
		GameState.ui_blocking = true
	elif return_to == "start":
		start_overlay.visible = true
		GameState.ui_blocking = true
		_refresh()
	else:
		GameState.ui_blocking = false

func _is_any_modal_open() -> bool:
	var minigame_open: bool = false
	if work_minigame and work_minigame.is_active():
		minigame_open = true
	if minigame_hub and minigame_hub.is_active():
		minigame_open = true
	if among_us_task and among_us_task.is_active():
		minigame_open = true
	var building_open: bool = building_menu != null and building_menu.visible
	var exchange_open: bool = stock_exchange_ui != null and stock_exchange_ui.visible
	var trek_open: bool = trek_minigame != null and trek_minigame.is_active()
	var map_open: bool = map_overlay != null and map_overlay.visible
	var customize_open: bool = customize_overlay != null and customize_overlay.visible
	var bug_open: bool = bug_overlay != null and bug_overlay.visible
	if cinematic_hide_hud:
		return true
	return (
		start_overlay.visible
		or pause_overlay.visible
		or journal_overlay.visible
		or settings_overlay.visible
		or credits_overlay.visible
		or ending_panel.visible
		or minigame_open
		or building_open
		or exchange_open
		or trek_open
		or map_open
		or customize_open
		or bug_open
	)

func _process(delta: float) -> void:
	var modal := _is_any_modal_open()
	var dlg: bool = dialogue_box != null and dialogue_box.is_open()
	if modal or dlg:
		prompt_panel.visible = false
	if top_margin:
		top_margin.visible = not modal
	if toast_box:
		toast_box.visible = not modal
	if onboarding_panel:
		if modal or dlg:
			onboarding_panel.visible = false
		elif not _onboarding_faded:
			onboarding_panel.visible = true
			_onboarding_timer += delta
			if _onboarding_timer >= 10.0:
				_onboarding_faded = true
				var tw := create_tween()
				tw.tween_property(onboarding_panel, "modulate:a", 0.0, 0.8)
				tw.tween_callback(func():
					if is_instance_valid(onboarding_panel):
						onboarding_panel.visible = false
				)
	_update_compass()
	# Minimap + full map live redraw (throttled to ~9 fps; pulse stays smooth enough).
	_minimap_timer -= delta
	if minimap and minimap.visible:
		if _minimap_timer <= 0.0:
			_minimap_timer = 0.11
			minimap.queue_redraw()
	if map_overlay and map_overlay.visible and map_canvas:
		map_canvas.queue_redraw()
	if minimap:
		minimap.visible = not modal and GameState.current_building == ""

func _update_compass() -> void:
	if not compass_panel:
		return
	if _is_any_modal_open() or dialogue_box.is_open():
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
	start_overlay.color = Color(0.04, 0.06, 0.1, 1.0)
	add_child(start_overlay)

	# Full-bleed key art: the sunrise logo art IS the start screen.
	var art_tex := load("res://assets/title_art.png") as Texture2D
	if art_tex:
		var art := TextureRect.new()
		art.texture = art_tex
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		start_overlay.add_child(art)
		# Gentle bottom dim so the control cluster reads cleanly over the art.
		var dim := ColorRect.new()
		dim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		dim.offset_top = -340
		dim.color = Color(0.03, 0.05, 0.1, 0.45)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		start_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -460  # button cluster low-center, over the skyline base
	center.offset_bottom = -18
	start_overlay.add_child(center)

	# Translucent control cluster — all buttons live here, over the art.
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.07, 0.12, 0.62), Color(0.98, 0.82, 0.42, 0.55), 16, 30, 20))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	# (Subtitle removed for a clean full-art title — the art carries the pitch.)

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
	btn1.text = "▶  PLAY — Level 1: The First Breakthrough"
	btn1.custom_minimum_size = Vector2(0, 50)
	btn1.add_theme_font_size_override("font_size", 17)
	var play_style := StyleBoxFlat.new()
	play_style.bg_color = Color(0.85, 0.62, 0.16)
	play_style.set_corner_radius_all(10)
	play_style.border_color = Color(1.0, 0.85, 0.4)
	play_style.set_border_width_all(2)
	btn1.add_theme_stylebox_override("normal", play_style)
	var play_hover := play_style.duplicate() as StyleBoxFlat
	play_hover.bg_color = Color(0.95, 0.7, 0.2)
	btn1.add_theme_stylebox_override("hover", play_hover)
	btn1.add_theme_stylebox_override("pressed", play_hover)
	btn1.add_theme_color_override("font_color", Color(0.1, 0.08, 0.03))
	btn1.pressed.connect(func():
		AudioManager.play("select")
		_set_gameplay_hud_visible(true)
		start_overlay.visible = false
		GameState.ui_blocking = false
		GameState.start_run()
		# Real button starts go through the voiced intro cinematic; programmatic
		# start_level_requested(1) calls (tests/dev) skip straight into gameplay.
		play_intro_requested.emit()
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
	mode_btn.visible = false  # hidden from the clean title; logic/tests keep the node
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

	var customize_btn := Button.new()
	customize_btn.text = "Customize"
	customize_btn.custom_minimum_size = Vector2(140, 36)
	customize_btn.pressed.connect(func(): open_customize("start"))
	util_row.add_child(customize_btn)

	var credits_btn := Button.new()
	credits_btn.text = "Credits"
	credits_btn.custom_minimum_size = Vector2(140, 36)
	credits_btn.pressed.connect(func():
		AudioManager.play("open")
		start_overlay.visible = false
		credits_overlay.visible = true
	)
	util_row.add_child(credits_btn)

	# (Version footer + controls line removed — clean title per design.)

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
	card.custom_minimum_size = Vector2(420, 360)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.45, 0.65, 0.9, 0.75), 14, 24, 22))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	v.add_child(_brand_texture_rect("res://assets/title_art.png", Vector2(210, 118)))

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	v.add_child(lbl)

	var resume_btn := Button.new()
	resume_btn.text = "Resume"
	resume_btn.pressed.connect(toggle_pause)
	v.add_child(resume_btn)

	var customize_btn := Button.new()
	customize_btn.text = "Customize Character"
	customize_btn.pressed.connect(func(): open_customize("pause"))
	v.add_child(customize_btn)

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

	var ctrl_ref := Label.new()
	ctrl_ref.text = "Controls: WASD Move · Shift Sprint · E Interact · Q Door · J Journal"
	ctrl_ref.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_ref.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl_ref.add_theme_font_size_override("font_size", 12)
	ctrl_ref.add_theme_color_override("font_color", Color(0.64, 0.71, 0.82))
	v.add_child(ctrl_ref)

	var bug_btn := Button.new()
	bug_btn.name = "ReportBugButton"
	bug_btn.text = "🐞 Report a Bug"
	bug_btn.pressed.connect(func():
		AudioManager.play("open")
		pause_overlay.visible = false
		open_bug_report()
	)
	v.add_child(bug_btn)

## --- Report Bug: sends the player's text to the dev's inbox ------------------
## Opens the device mail app pre-filled via mailto: (works on PC + phone, no
## account/server needed). Also copies the report to the clipboard and saves a
## local copy (user://bug_reports.log) so nothing is ever lost offline.
const BUG_MAIL := "yashwanthtalari310@gmail.com"

func _build_bug_overlay() -> void:
	bug_overlay = ColorRect.new()
	bug_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	bug_overlay.color = Color(0.03, 0.05, 0.08, 0.85)
	bug_overlay.visible = false
	add_child(bug_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bug_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 430)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.98, 0.82, 0.42, 0.8), 14, 26, 22))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := Label.new()
	hdr.text = "🐞 REPORT A BUG"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	v.add_child(hdr)

	var hint := Label.new()
	hint.text = "Describe what happened. Pressing Send opens your mail app addressed to the developer — just hit send there. Your game details are attached automatically."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	v.add_child(hint)

	_bug_name = LineEdit.new()
	_bug_name.placeholder_text = "Your name (optional)"
	v.add_child(_bug_name)

	_bug_text = TextEdit.new()
	_bug_text.placeholder_text = "What went wrong? Where were you? What did you tap?"
	_bug_text.custom_minimum_size = Vector2(0, 150)
	v.add_child(_bug_text)

	_bug_status = Label.new()
	_bug_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bug_status.add_theme_font_size_override("font_size", 13)
	_bug_status.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6))
	v.add_child(_bug_status)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)

	var send_btn := Button.new()
	send_btn.name = "BugSendButton"
	send_btn.text = "Send Report ✉"
	send_btn.custom_minimum_size = Vector2(180, 42)
	send_btn.pressed.connect(_send_bug_report)
	row.add_child(send_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(120, 42)
	cancel_btn.pressed.connect(func():
		AudioManager.play("close")
		close_bug_report()
	)
	row.add_child(cancel_btn)

func open_bug_report() -> void:
	if bug_overlay == null:
		_build_bug_overlay()
	bug_overlay.visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_bug_status.text = ""

func close_bug_report() -> void:
	if bug_overlay == null:
		return
	bug_overlay.visible = false
	pause_overlay.visible = true
	GameState.ui_blocking = true

func _bug_report_body() -> String:
	var who := _bug_name.text.strip_edges() if _bug_name else ""
	var what := _bug_text.text.strip_edges() if _bug_text else ""
	var body := ""
	if who != "":
		body += "From: %s\n\n" % who
	body += "%s\n\n" % (what if what != "" else "(no description written)")
	body += "— auto-attached game context —\n"
	body += "Game: ONE MORE DAY v1.0\n"
	body += "Level: %d · Stage: %d · Day: %d\n" % [GameState.current_level, GameState.current_stage, GameState.day]
	body += "Money: $%d · Reputation: %d · XP: %d (Lv %d)\n" % [GameState.money, GameState.reputation, GameState.xp, GameState.player_level]
	body += "Location: %s\n" % GameState.get_location_name()
	body += "Platform: %s\n" % ("mobile" if OS.has_feature("mobile") else "desktop")
	return body

func _send_bug_report() -> void:
	var what := _bug_text.text.strip_edges() if _bug_text else ""
	if what == "":
		_bug_status.text = "Please describe the bug first, then hit Send."
		_bug_status.modulate = Color(1.0, 0.6, 0.5)
		return
	var subject := "ONE MORE DAY bug report (Lv%d Day%d)" % [GameState.current_level, GameState.day]
	var body := _bug_report_body()
	# 1) Open the user's mail app, pre-addressed (the "send to my mail" path).
	var mailto := "mailto:%s?subject=%s&body=%s" % [BUG_MAIL, subject.uri_encode(), body.uri_encode()]
	var opened := OS.shell_open(mailto)
	# 2) Clipboard + local log fallback so the text is never lost.
	DisplayServer.clipboard_set(body)
	var f := FileAccess.open("user://bug_reports.log", FileAccess.READ_WRITE)
	if f:
		f.seek_end()
		f.store_line("=== %s ===" % Time.get_datetime_string_from_system())
		f.store_line(body)
		f.close()
	AudioManager.play("select")
	_bug_status.modulate = Color(0.55, 0.9, 0.6)
	_bug_status.text = "Thanks! Your mail app should be open — press Send there. (Report also copied + saved on this device.)" if opened else "Report saved on this device + copied to clipboard — email it to %s anytime." % BUG_MAIL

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

	v.add_child(_brand_texture_rect("res://assets/title_art.png", Vector2(420, 236)))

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
		+ "• Characters & Interiors: Quaternius\n"
		+ "• Buildings, Roads, Cars, Nature, Food & Furniture: Kenney\n"
		+ "• UI SFX: Kenney Interface Sounds & UI Audio\n\n"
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

	# Visual growth strip: level badge + animated stat bars + trust stars.
	# (The text journal below stays for detail — growth reads at a glance up here.)
	var growth_panel := PanelContainer.new()
	growth_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.08, 0.12, 0.95), Color(0.4, 0.62, 0.85, 0.5), 10, 14, 10))
	v.add_child(growth_panel)
	var growth_row := HBoxContainer.new()
	growth_row.add_theme_constant_override("separation", 18)
	growth_panel.add_child(growth_row)

	_growth_level_lbl = Label.new()
	_growth_level_lbl.add_theme_font_size_override("font_size", 20)
	_growth_level_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	_growth_level_lbl.text = "Lv 1"
	_growth_level_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	growth_row.add_child(_growth_level_lbl)

	var bars_v := VBoxContainer.new()
	bars_v.add_theme_constant_override("separation", 3)
	growth_row.add_child(bars_v)
	var growth_defs: Array = [
		["technical_skill", "Tech", Color(0.45, 0.78, 1.0)],
		["business_skill", "Biz", Color(0.55, 0.95, 0.68)],
		["communication", "Comm", Color(0.98, 0.82, 0.42)],
		["confidence", "Conf", Color(0.85, 0.65, 1.0)],
		["discipline", "Disc", Color(0.45, 0.95, 0.85)],
		["health", "Health", Color(0.96, 0.48, 0.48)],
	]
	for gd in growth_defs:
		var brow := HBoxContainer.new()
		brow.add_theme_constant_override("separation", 8)
		bars_v.add_child(brow)
		var gnm := Label.new()
		gnm.text = str(gd[1])
		gnm.custom_minimum_size = Vector2(52, 0)
		gnm.add_theme_font_size_override("font_size", 12)
		brow.add_child(gnm)
		var gbar := ProgressBar.new()
		gbar.custom_minimum_size = Vector2(150, 12)
		gbar.max_value = 20.0
		gbar.value = 0.0
		gbar.show_percentage = false
		var gbg := StyleBoxFlat.new()
		gbg.bg_color = Color(0.12, 0.15, 0.22, 0.95)
		gbg.set_corner_radius_all(5)
		gbar.add_theme_stylebox_override("background", gbg)
		var gfill := StyleBoxFlat.new()
		gfill.bg_color = gd[2]
		gfill.set_corner_radius_all(5)
		gbar.add_theme_stylebox_override("fill", gfill)
		brow.add_child(gbar)
		_growth_bars[str(gd[0])] = gbar

	_growth_trust_box = VBoxContainer.new()
	_growth_trust_box.add_theme_constant_override("separation", 2)
	growth_row.add_child(_growth_trust_box)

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
	if not vis:
		if compass_panel:
			compass_panel.visible = false
		if onboarding_panel:
			onboarding_panel.visible = false

func show_start_screen() -> void:
	_set_gameplay_hud_visible(false)
	start_overlay.visible = true
	ending_panel.visible = false
	journal_overlay.visible = false
	settings_overlay.visible = false
	credits_overlay.visible = false
	prompt_panel.visible = false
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
	_onboarding_timer = 0.0
	_onboarding_faded = false
	if onboarding_panel:
		onboarding_panel.modulate.a = 1.0
		onboarding_panel.visible = true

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
	if start_overlay.visible or dialogue_box.is_open() or ending_panel.visible or credits_overlay.visible or work_minigame.is_active() or (minigame_hub and minigame_hub.is_active()) or (among_us_task and among_us_task.is_active()):
		return
	if building_menu and building_menu.visible:
		building_menu.close()
		return
	if stock_exchange_ui and stock_exchange_ui.visible:
		stock_exchange_ui.close()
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
		prompt_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		AudioManager.play("open")
	else:
		AudioManager.play("close")

func toggle_journal() -> void:
	if start_overlay.visible or dialogue_box.is_open() or pause_overlay.visible or ending_panel.visible or settings_overlay.visible or credits_overlay.visible or work_minigame.is_active() or (minigame_hub and minigame_hub.is_active()) or (among_us_task and among_us_task.is_active()) or (building_menu and building_menu.visible) or (stock_exchange_ui and stock_exchange_ui.visible):
		return
	journal_overlay.visible = not journal_overlay.visible
	GameState.ui_blocking = journal_overlay.visible
	if journal_overlay.visible:
		prompt_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		AudioManager.play("open")
		_populate_journal()
	else:
		AudioManager.play("close")

## Syncs the visual growth strip: level badge, animated stat bars (tweened so growth
## feels earned), and per-NPC trust stars. Called every time the journal opens.
func _refresh_growth_visuals() -> void:
	if _growth_level_lbl:
		_growth_level_lbl.text = "Lv %d" % GameState.player_level
	for sk in _growth_bars.keys():
		var bar := _growth_bars[sk] as ProgressBar
		if bar:
			var target := float(int(GameState.stats.get(sk, 0)))
			var tw := create_tween()
			tw.tween_property(bar, "value", target, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _growth_trust_box:
		for c in _growth_trust_box.get_children():
			c.queue_free()
		var people := [["Sam", "sam"], ["Maya", "maya"], ["Alex", "alex"], ["Leo", "leo"], ["Priya", "priya"]]
		for entry in people:
			var tval := clampi(int(GameState.get_memory(str(entry[1]), "trust", 0)), 0, 3)
			var stars := "★★★".substr(0, tval) + "☆☆☆".substr(0, 3 - tval)
			var row := Label.new()
			row.text = "%s  %s  %d/3" % [str(entry[0]), stars, tval]
			row.add_theme_font_size_override("font_size", 13)
			row.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42) if tval >= 2 else Color(0.75, 0.78, 0.85))
			_growth_trust_box.add_child(row)

func _populate_journal() -> void:
	_refresh_growth_visuals()
	var s_stats: Dictionary = GameState.stats
	var done: Callable = func(b: bool) -> String: return "[color=#7ef29a][x][/color]" if b else "[color=#9aa5b8][ ][/color]"
	var txt: String = "[b]Day %d  |  %s  |  Level %d (XP %d/%d)[/b]  |  Money: [color=#ffd166]$%d[/color]  |  Rep: [color=#7ec8ff]%d[/color]\n" % [GameState.day, GameState.get_stage_name(), GameState.player_level, GameState.xp, GameState.xp_for_next_level(), GameState.money, GameState.reputation]
	txt += "Energy: %d/%d  |  Tech:%d  Biz:%d  Comm:%d  Conf:%d  Disc:%d  Hlth:%d\n\n" % [GameState.energy, GameState.max_energy, s_stats.technical_skill, s_stats.business_skill, s_stats.communication, s_stats.confidence, s_stats.discipline, s_stats.health]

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
		txt += "%s Land Priya retainer\n" % done.call(bool(f2.get("landed_retainer", false)))
		txt += "%s Visit Apex Tower Rooftop Panorama\n\n" % done.call(bool(f2.get("rooftop_panorama", false)))

	var trek_summits := int(GameState.get_memory("trek", "summits", 0))
	txt += "[b]Mountain Trekking[/b]\n"
	txt += "%s Reach the summit & plant your flag (Summits: %d)\n\n" % [done.call(trek_summits > 0), trek_summits]

	txt += "[b]City & Enterprise Missions[/b]\n"
	for tid in ["task_apex_prototype", "task_market_research", "task_executive_pitch"]:
		var td: Dictionary = TaskManager.TASKS[tid]
		var tst := TaskManager.get_status(tid)
		var st_col := "#7ef29a" if tst == "completed" else ("#ffd166" if tst == "active" else "#9aa5b8")
		var step_d := TaskManager.get_current_step(tid)
		var note := "Completed" if tst == "completed" else ("Current: " + str(step_d.get("desc", "")) if tst == "active" else ("Locked" if not TaskManager.is_task_unlocked(tid) else "Available"))
		txt += "  [color=%s]%s[/color] — %s\n" % [st_col, str(td["title"]), note]
	var port := MarketSim.get_portfolio_summary()
	txt += "\n[b]Horizon Stock Portfolio:[/b] Equity $%d  |  P&L %s$%d\n\n" % [int(port["total_value"]), "+" if int(port["unrealized_pnl"]) >= 0 else "", int(port["unrealized_pnl"])]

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
	var loc: String = GameState.get_location_name()
	if GameState.is_speedrun():
		var time_txt := GameState.format_time(GameState.run_elapsed)
		var pb_txt := GameState.format_time(GameState.personal_best)
		day_level_label.text = "DAY %d · Lv.%d · %s · $%d · %s (PB %s)" % [GameState.day, GameState.player_level, loc, GameState.money, time_txt, pb_txt]
	else:
		day_level_label.text = "DAY %d · Lv.%d (XP %d/%d) · %s · $%d" % [GameState.day, GameState.player_level, GameState.xp, GameState.xp_for_next_level(), loc, GameState.money]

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

	var tracker := TaskManager.get_tracker_line()
	if tracker != "":
		objective_label.text = "Mission: " + tracker
	else:
		objective_label.text = "Objective: " + GameState.objective

	var s_stats: Dictionary = GameState.stats
	stats_label.text = "Stg.%d · Rep:%d · Tech:%d · Biz:%d · Comm:%d" % [
		GameState.current_stage, GameState.reputation, s_stats.technical_skill, s_stats.business_skill, s_stats.communication
	]

func set_prompt(text: String) -> void:
	if text.strip_edges() == "" or _is_any_modal_open() or (dialogue_box and dialogue_box.is_open()):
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
	p.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.1, 0.15, 0.92), border, 8, 10, 5))
	var lbl := Label.new()
	lbl.text = message
	lbl.custom_minimum_size = Vector2(296, 0)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 12)
	p.add_child(lbl)
	toast_box.add_child(p)
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(p.queue_free)

func hide_ending() -> void:
	ending_panel.visible = false
	GameState.ui_blocking = false

func show_ending(level_num: int) -> void:
	GameState.ui_blocking = true
	prompt_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("level_complete")
	ending_panel.visible = true
	if level_num == 1:
		ending_title.text = "THE FIRST BREAKTHROUGH"
		ending_next_btn.visible = true
		ending_next_btn.text = "Continue to Level 2: Growing Momentum"
		var helped: bool = GameState.remembers("sam", "helped")
		var intro: bool = bool(GameState.flags.got_intro)
		var speedrun_block := ""
		if GameState.is_speedrun():
			var rank := GameState.run_rank if GameState.run_rank != "" else GameState.calculate_rank(GameState.run_elapsed)
			var pb := GameState.format_time(GameState.personal_best)
			var run_t := GameState.format_time(GameState.last_run_time if GameState.last_run_time >= 0 else GameState.run_elapsed)
			var splits_txt := ""
			for k in GameState.run_splits.keys():
				splits_txt += "  - %s: %s\n" % [str(k), GameState.format_time(float(GameState.run_splits[k]))]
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
