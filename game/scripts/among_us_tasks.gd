extends ColorRect

## Fast, tactile Among Us-inspired choice micro-tasks:
## 1. "fix_wiring": Connect 4 colored wires from Left plugs to matching Right sockets.
## 2. "card_swipe": Slide/scan the credential badge smoothly through the green scanner zone.
## 3. "calibrate_distributor": Lock 3 spinning power gauges inside their target sweet spots.
## 4. "unlock_manifolds": Tap scrambled keypad modules 1 through 6 in ascending sequence.

signal micro_task_finished(task_type: String, passed: bool)

const UiTheme := preload("res://scripts/ui_theme.gd")

class WireCanvas extends Control:
	var pairs: Array[Dictionary] = [] # {"y0": float, "y1": float, "col": Color}

	func _draw() -> void:
		for p in pairs:
			var y0: float = float(p["y0"])
			var y1: float = float(p["y1"])
			var col: Color = p["col"]
			var pts := PackedVector2Array([
				Vector2(0.0, y0),
				Vector2(size.x * 0.25, y0),
				Vector2(size.x * 0.75, y1),
				Vector2(size.x, y1),
			])
			draw_polyline(pts, Color(0.04, 0.06, 0.1, 0.9), 11.0, true)
			draw_polyline(pts, col, 6.0, true)
			draw_circle(Vector2(4.0, y0), 5.0, col)
			draw_circle(Vector2(size.x - 4.0, y1), 5.0, col)

var _active := false
var _force_interactive := false
var _task_type := "fix_wiring"
var _choice_label := ""
var _on_complete: Callable = Callable()

var _hdr_icon: TextureRect
var _title_lbl: Label
var _sub_lbl: Label
var _arena: CenterContainer
var _status_lbl: Label

# Fix Wiring state
const WIRE_COLORS := [
	{"name": "Amber", "col": Color(0.98, 0.80, 0.28), "btn": "panels/btn_square_yellow.png"},
	{"name": "Cyan", "col": Color(0.28, 0.82, 1.00), "btn": "panels/btn_square_blue.png"},
	{"name": "Emerald", "col": Color(0.32, 0.92, 0.56), "btn": "panels/btn_square_green.png"},
	{"name": "Crimson", "col": Color(0.96, 0.36, 0.40), "btn": "panels/btn_square_red.png"},
]
var _wire_right_order: Array[int] = [0, 1, 2, 3]
var _wire_selected_left := -1
var _wire_connected: Array[int] = []
var _wire_canvas: WireCanvas
var _wire_left_btns: Array[Button] = []
var _wire_right_btns: Array[Button] = []

# Card Swipe state
var _swipe_pos := 0.0
var _swipe_dir := 1.0
var _swipe_locked := false
var _swipe_card_rect: Control
var _swipe_track_w := 430.0
var _swipe_btn: Button

# Calibrate Distributor state
var _cal_stage := 0
var _cal_val := 0.0
var _cal_dir := 1.0
var _cal_locked := false
var _cal_bars: Array[TextureProgressBar] = []
var _cal_slots: Array[PanelContainer] = []
var _cal_btn: Button

# Unlock Manifolds state
var _man_next := 1
var _man_btns: Dictionary = {} # num -> Button

var _completing := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.08, 0.78)
	visible = false
	_build_shell()

func _build_shell() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 390)
	card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.07, 0.09, 0.15, 0.98), Color(0.45, 0.85, 1.0, 0.9), 18, 26, 20))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	_hdr_icon = UiTheme.make_icon("icons/wrench.png", 28, UiTheme.COL_ACCENT)
	hdr.add_child(_hdr_icon)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	var tag_pill := PanelContainer.new()
	tag_pill.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.11, 0.16, 0.26, 0.95), Color(0.45, 0.82, 1.0, 0.7), 8, 10, 4))
	hdr.add_child(tag_pill)
	var tag_lbl := Label.new()
	tag_lbl.text = "ACTION TASK"
	tag_lbl.add_theme_font_size_override("font_size", 12)
	tag_lbl.add_theme_color_override("font_color", Color(0.68, 0.92, 1.0))
	tag_pill.add_child(tag_lbl)

	var div := TextureRect.new()
	div.texture = UiTheme.tex("panels/divider.png")
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_SCALE
	div.custom_minimum_size = Vector2(0, 6)
	div.modulate = Color(0.45, 0.85, 1.0, 0.45)
	v.add_child(div)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	v.add_child(_sub_lbl)

	_arena = CenterContainer.new()
	_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_arena)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 15)
	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	v.add_child(_status_lbl)

func is_active() -> bool:
	return _active

func start_task(config: Dictionary) -> void:
	_on_complete = config.get("on_complete", Callable())
	_choice_label = str(config.get("choice_label", "Execute Action"))
	_task_type = str(config.get("task_type", ""))
	if _task_type == "":
		var types := ["fix_wiring", "card_swipe", "calibrate_distributor", "unlock_manifolds"]
		_task_type = types[randi() % types.size()]

	if not _force_interactive and DisplayServer.get_name().to_lower().contains("headless"):
		if _on_complete.is_valid():
			_on_complete.call()
		micro_task_finished.emit(_task_type, true)
		return

	_active = true
	_completing = false
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Quick "let's do this" wave as the micro-task pops up.
	GameState.request_player_emote("Wave")
	AudioManager.play("open")
	_clear_arena()

	match _task_type:
		"fix_wiring": _init_wiring()
		"card_swipe": _init_card_swipe()
		"calibrate_distributor": _init_calibrate()
		"unlock_manifolds": _init_manifolds()
		_: _init_wiring()

func _clear_arena() -> void:
	for c in _arena.get_children():
		_arena.remove_child(c)
		c.queue_free()

func _complete_task() -> void:
	if _completing or not _active:
		return
	_completing = true
	# Fist-pump the instant the task clicks into place.
	GameState.request_player_emote("Victory")
	AudioManager.play("skill_up", -4.0, 1.12)
	_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.68))
	_status_lbl.text = "TASK COMPLETED! (+5 XP)"
	GameState.add_xp(5)
	get_tree().create_timer(0.32).timeout.connect(_finish_and_emit)

func _finish_and_emit() -> void:
	if not _active:
		return
	var cb := _on_complete
	var ttype := _task_type
	_active = false
	_completing = false
	visible = false
	GameState.ui_blocking = false
	micro_task_finished.emit(ttype, true)
	if cb.is_valid():
		cb.call()

# ------------------------------------------------------------------ 1. FIX WIRING
func _init_wiring() -> void:
	_hdr_icon.texture = UiTheme.tex("icons/power.png")
	_title_lbl.text = "FIX WIRING"
	_sub_lbl.text = "Action: %s — Match each colored left wire to its right socket." % _choice_label
	_wire_selected_left = -1
	_wire_connected.clear()
	_wire_left_btns.clear()
	_wire_right_btns.clear()

	_wire_right_order = [0, 1, 2, 3]
	_wire_right_order.shuffle()
	if _wire_right_order == [0, 1, 2, 3]:
		_wire_right_order = [2, 0, 3, 1]

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 224)
	box.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.05, 0.07, 0.11, 0.95), Color(0.28, 0.42, 0.62, 0.8), 12, 14, 14))
	_arena.add_child(box)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	box.add_child(h)

	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	h.add_child(left_v)

	_wire_canvas = WireCanvas.new()
	_wire_canvas.custom_minimum_size = Vector2(280, 196)
	_wire_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_wire_canvas)

	var right_v := VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 8)
	h.add_child(right_v)

	for i in range(4):
		var cinfo: Dictionary = WIRE_COLORS[i]
		var lbtn := Button.new()
		lbtn.custom_minimum_size = Vector2(72, 42)
		lbtn.icon = UiTheme.tex("icons/power.png")
		lbtn.expand_icon = true
		UiTheme.style_btn_asset(lbtn, str(cinfo["btn"]), str(cinfo["btn"]), 12, Color.WHITE, 10, 6)
		var li := i
		lbtn.pressed.connect(func(): _on_wire_left(li))
		left_v.add_child(lbtn)
		_wire_left_btns.append(lbtn)

		var r_color_idx: int = _wire_right_order[i]
		var rcinfo: Dictionary = WIRE_COLORS[r_color_idx]
		var rbtn := Button.new()
		rbtn.custom_minimum_size = Vector2(72, 42)
		rbtn.icon = UiTheme.tex("icons/signal3.png")
		rbtn.expand_icon = true
		UiTheme.style_btn_asset(rbtn, str(rcinfo["btn"]), str(rcinfo["btn"]), 12, Color.WHITE, 10, 6)
		var ri := i
		rbtn.pressed.connect(func(): _on_wire_right(ri))
		right_v.add_child(rbtn)
		_wire_right_btns.append(rbtn)

	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_status_lbl.text = "Select a colored plug on the left (0 / 4 connected)"

func _on_wire_left(li: int) -> void:
	if _completing or _wire_connected.has(li):
		return
	_wire_selected_left = li
	AudioManager.play("click")
	_status_lbl.text = "Now click the matching %s socket on the right!" % str(WIRE_COLORS[li]["name"])

func _on_wire_right(ri: int) -> void:
	if _completing or _wire_selected_left < 0:
		return
	var target_color_idx: int = _wire_right_order[ri]
	if target_color_idx == _wire_selected_left:
		_wire_connected.append(_wire_selected_left)
		var y0 := 21.0 + float(_wire_selected_left) * 50.0
		var y1 := 21.0 + float(ri) * 50.0
		_wire_canvas.pairs.append({"y0": y0, "y1": y1, "col": WIRE_COLORS[_wire_selected_left]["col"]})
		_wire_canvas.queue_redraw()
		_wire_left_btns[_wire_selected_left].disabled = true
		_wire_right_btns[ri].disabled = true
		_wire_selected_left = -1
		AudioManager.play("tick")
		_status_lbl.text = "Connected %d / 4 wires!" % _wire_connected.size()
		if _wire_connected.size() >= 4:
			_complete_task()
	else:
		AudioManager.play("error")
		_status_lbl.text = "Wrong socket! Match the %s wire." % str(WIRE_COLORS[_wire_selected_left]["name"])

# ------------------------------------------------------------------ 2. ADMIN CARD SWIPE
func _init_card_swipe() -> void:
	_hdr_icon.texture = UiTheme.tex("icons/crown_a.png")
	_title_lbl.text = "SWIPE AUTHORIZATION BADGE"
	_sub_lbl.text = "Action: %s — Press SPACE or click SWIPE inside the green scanner band." % _choice_label
	_swipe_pos = 0.08
	_swipe_dir = 1.0
	_swipe_locked = false

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_arena.add_child(v)

	var reader := PanelContainer.new()
	reader.custom_minimum_size = Vector2(460, 84)
	reader.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.05, 0.08, 0.13, 0.96), Color(0.35, 0.55, 0.8, 0.85), 12, 14, 14))
	v.add_child(reader)

	var track := Control.new()
	track.name = "SwipeTrack"
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reader.add_child(track)

	var bar_bg := TextureRect.new()
	bar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar_bg.texture = UiTheme.tex("panels/bar_shadow_mid.png")
	bar_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar_bg.stretch_mode = TextureRect.STRETCH_SCALE
	bar_bg.modulate = Color(0.24, 0.30, 0.42, 0.95)
	track.add_child(bar_bg)

	var ok_band := TextureRect.new()
	ok_band.texture = UiTheme.tex("panels/bar_green_mid.png")
	ok_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ok_band.stretch_mode = TextureRect.STRETCH_SCALE
	ok_band.position = Vector2(160, 6)
	ok_band.size = Vector2(115, 44)
	track.add_child(ok_band)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(96, 46)
	badge.size = Vector2(96, 46)
	badge.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_yellow_gloss.png", 12, Color.WHITE, 8, 6))
	var bh := HBoxContainer.new()
	bh.alignment = BoxContainer.ALIGNMENT_CENTER
	bh.add_theme_constant_override("separation", 4)
	badge.add_child(bh)
	bh.add_child(UiTheme.make_icon("icons/crown_a.png", 18, Color.WHITE))
	var blbl := Label.new()
	blbl.text = "ID"
	blbl.add_theme_font_size_override("font_size", 14)
	bh.add_child(blbl)
	_swipe_card_rect = badge
	track.add_child(_swipe_card_rect)

	_swipe_btn = Button.new()
	_swipe_btn.text = "SWIPE & APPROVE  [Space]"
	_swipe_btn.icon = UiTheme.tex("icons/checkmark.png")
	_swipe_btn.expand_icon = true
	_swipe_btn.custom_minimum_size = Vector2(250, 44)
	_swipe_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_btn_asset(_swipe_btn, "panels/btn_green_gloss.png", "panels/btn_green_gloss.png", 14, Color.WHITE, 16, 8)
	_swipe_btn.pressed.connect(_try_card_swipe)
	v.add_child(_swipe_btn)
	_swipe_btn.grab_focus()

	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_status_lbl.text = "Lock the sliding ID badge inside the green scanner window!"

func _try_card_swipe() -> void:
	if _completing or _swipe_locked:
		return
	if _swipe_pos >= 0.34 and _swipe_pos <= 0.68:
		_swipe_locked = true
		_swipe_btn.disabled = true
		_complete_task()
	else:
		AudioManager.play("error")
		_status_lbl.text = "Bad read! Wait until the ID card passes through the green center band."

# ------------------------------------------------------------------ 3. CALIBRATE DISTRIBUTOR
func _init_calibrate() -> void:
	_hdr_icon.texture = UiTheme.tex("icons/gear.png")
	_title_lbl.text = "CALIBRATE DISTRIBUTOR"
	_sub_lbl.text = "Action: %s — Lock all 3 oscillating power gauges in the green band." % _choice_label
	_cal_stage = 0
	_cal_val = 0.2
	_cal_dir = 1.0
	_cal_locked = false
	_cal_bars.clear()
	_cal_slots.clear()

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_arena.add_child(v)

	var colors := ["panels/bar_yellow_mid.png", "panels/bar_blue_mid.png", "panels/bar_green_mid.png"]
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(460, 152)
	box.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.05, 0.08, 0.13, 0.96), Color(0.35, 0.55, 0.8, 0.85), 12, 16, 14))
	v.add_child(box)

	var bars_v := VBoxContainer.new()
	bars_v.add_theme_constant_override("separation", 12)
	box.add_child(bars_v)

	for i in range(3):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		bars_v.add_child(row)

		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(34, 30)
		badge.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_grey.png", 10, Color(0.45, 0.52, 0.65), 4, 4))
		row.add_child(badge)
		_cal_slots.append(badge)

		var bar := TextureProgressBar.new()
		bar.custom_minimum_size = Vector2(380, 26)
		bar.max_value = 100.0
		bar.value = 80.0
		bar.nine_patch_stretch = true
		bar.texture_under = UiTheme.tex("panels/bar_shadow_mid.png")
		bar.texture_progress = UiTheme.tex(colors[i])
		row.add_child(bar)
		_cal_bars.append(bar)

	_cal_btn = Button.new()
	_cal_btn.text = "LOCK NODE  [Space]"
	_cal_btn.icon = UiTheme.tex("icons/power.png")
	_cal_btn.expand_icon = true
	_cal_btn.custom_minimum_size = Vector2(230, 44)
	_cal_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_btn_asset(_cal_btn, "panels/btn_blue_gloss.png", "panels/btn_yellow_gloss.png", 14, Color.WHITE, 16, 8)
	_cal_btn.pressed.connect(_try_calibrate_hit)
	v.add_child(_cal_btn)
	_cal_btn.grab_focus()

	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_status_lbl.text = "Click LOCK NODE when Gauge 1 hits 60%–95%!"

func _try_calibrate_hit() -> void:
	if _completing or _cal_locked:
		return
	if _cal_val >= 0.55 and _cal_val <= 0.98:
		AudioManager.play("tick", -4.0, 1.0 + float(_cal_stage) * 0.12)
		var slot: PanelContainer = _cal_slots[_cal_stage]
		slot.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_green.png", 10, Color.WHITE, 4, 4))
		slot.add_child(UiTheme.make_icon("icons/checkmark.png", 18, Color.WHITE))
		_cal_stage += 1
		if _cal_stage >= 3:
			_cal_locked = true
			_cal_btn.disabled = true
			_complete_task()
		else:
			_cal_val = 0.15
			_cal_dir = 1.0
			_status_lbl.text = "Node %d locked! Calibrate Gauge %d (60%%–95%%)!" % [_cal_stage, _cal_stage + 1]
	else:
		AudioManager.play("error")
		_status_lbl.text = "Missed! Catch Gauge %d while high (60%%–95%%)." % (_cal_stage + 1)

# ------------------------------------------------------------------ 4. UNLOCK MANIFOLDS (1..6)
func _init_manifolds() -> void:
	_hdr_icon.texture = UiTheme.tex("icons/diamond_tile.png")
	_title_lbl.text = "UNLOCK SEQUENCE (1 -> 6)"
	_sub_lbl.text = "Action: %s — Tap modules in order from 1 to 6." % _choice_label
	_man_next = 1
	_man_btns.clear()

	var nums: Array[int] = [1, 2, 3, 4, 5, 6]
	nums.shuffle()

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.05, 0.08, 0.13, 0.96), Color(0.35, 0.55, 0.8, 0.85), 14, 16, 16))
	_arena.add_child(frame)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	frame.add_child(grid)

	for n in nums:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(96, 78)
		btn.add_theme_font_size_override("font_size", 24)
		btn.text = str(n)
		UiTheme.style_btn_asset(btn, "panels/btn_square_blue.png", "panels/btn_square_yellow.png", 14, Color.WHITE, 8, 8)
		var val := n
		btn.pressed.connect(func(): _on_manifold_press(val))
		grid.add_child(btn)
		_man_btns[val] = btn

	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_status_lbl.text = "Next module: 1"

func _on_manifold_press(val: int) -> void:
	if _completing:
		return
	if val == _man_next:
		var b: Button = _man_btns[val]
		b.icon = UiTheme.tex("icons/checkmark.png")
		b.expand_icon = true
		UiTheme.style_btn_asset(b, "panels/btn_square_green.png", "panels/btn_square_green.png", 14, Color.WHITE, 8, 8)
		b.disabled = true
		AudioManager.play("tick", -6.0, 0.92 + float(val) * 0.06)
		_man_next += 1
		if _man_next > 6:
			_complete_task()
		else:
			_status_lbl.text = "Matched! Next module: %d" % _man_next
	else:
		AudioManager.play("error")
		_status_lbl.text = "Out of order! Tap module %d next." % _man_next

# ------------------------------------------------------------------ Frame Update & Input
func _process(delta: float) -> void:
	if not _active or _completing:
		return
	if _task_type == "card_swipe" and not _swipe_locked:
		_swipe_pos += _swipe_dir * delta * 1.12
		if _swipe_pos >= 0.96:
			_swipe_pos = 0.96
			_swipe_dir = -1.0
		elif _swipe_pos <= 0.04:
			_swipe_pos = 0.04
			_swipe_dir = 1.0
		if _swipe_card_rect:
			_swipe_card_rect.position = Vector2(_swipe_pos * (_swipe_track_w - 96.0), 5.0)
	elif _task_type == "calibrate_distributor" and not _cal_locked:
		_cal_val += _cal_dir * delta * (1.2 + float(_cal_stage) * 0.25)
		if _cal_val >= 1.0:
			_cal_val = 1.0
			_cal_dir = -1.0
		elif _cal_val <= 0.05:
			_cal_val = 0.05
			_cal_dir = 1.0
		if _cal_stage < _cal_bars.size():
			_cal_bars[_cal_stage].value = _cal_val * 100.0

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE):
		if _task_type == "card_swipe":
			_try_card_swipe()
			get_viewport().set_input_as_handled()
		elif _task_type == "calibrate_distributor":
			_try_calibrate_hit()
			get_viewport().set_input_as_handled()
