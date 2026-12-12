extends CanvasLayer

## On-screen touch controls for mobile (auto-enabled on touch devices):
## - Left thumb: floating virtual joystick -> player.mobile_move_vec
## - Right half drag: camera look (yaw/pitch) without pointer capture
## - Right thumb buttons: E interact · Q door · Shift run-toggle · J journal · M map · ≡ pause
## - Trek minigame: big GRIP button mirrors W/SPACE (buttons auto-show live)
## Hidden automatically while any modal (dialogue/minigames/journal/map/...) is up,
## per the mobile-game-dev skill. Desktop never sees it.
## Force-on for testing: create res://_touch_test.flag (dev only).

var _joy_active_id := -1
var _joy_origin := Vector2.ZERO
var _joy_knob: Control
var _joy_base: Control
var _root: Control
var _btn_e: Button
var _btn_q: Button
var _btn_run: Button
var _btn_journal: Button
var _btn_map: Button
var _btn_pause: Button
var _btn_grip: Button
var _player: Node3D
var _main: Node3D

const JOY_RADIUS := 64.0
const JOY_DEAD := 0.14

func _ready() -> void:
	layer = 64
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Joystick visuals (base ring + knob), positioned on first touch.
	_joy_base = _make_circle(120.0, Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.35))
	_joy_base.visible = false
	_root.add_child(_joy_base)
	_joy_knob = _make_circle(52.0, Color(1, 1, 1, 0.4), Color(1, 1, 1, 0.65))
	_joy_knob.visible = false
	_root.add_child(_joy_knob)

	# Action button cluster (bottom-right, thumb-friendly sizes).
	var cluster := VBoxContainer.new()
	cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cluster.offset_left = -196
	cluster.offset_top = -330
	cluster.offset_right = -16
	cluster.offset_bottom = -16
	cluster.add_theme_constant_override("separation", 8)
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(cluster)

	_btn_pause = _mk_btn("≡")
	_btn_pause.tooltip_text = "Pause"
	_btn_pause.pressed.connect(func():
		if _main:
			_main.hud.toggle_pause()
	)
	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_END
	row1.add_theme_constant_override("separation", 8)
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(_btn_pause)
	_btn_map = _mk_btn("M")
	_btn_map.tooltip_text = "Map"
	_btn_map.pressed.connect(func():
		if _main:
			_main.hud.toggle_map()
	)
	row1.add_child(_btn_map)
	cluster.add_child(row1)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_END
	row2.add_theme_constant_override("separation", 8)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_journal = _mk_btn("J")
	_btn_journal.tooltip_text = "Journal"
	_btn_journal.pressed.connect(func():
		if _main:
			_main.hud.toggle_journal()
	)
	row2.add_child(_btn_journal)
	_btn_run = _mk_btn("RUN")
	_btn_run.tooltip_text = "Sprint toggle"
	_btn_run.toggle_mode = true
	_btn_run.toggled.connect(func(on: bool):
		if _player:
			_player.set("mobile_sprint", on)
	)
	row2.add_child(_btn_run)
	cluster.add_child(row2)

	var row3 := HBoxContainer.new()
	row3.alignment = BoxContainer.ALIGNMENT_END
	row3.add_theme_constant_override("separation", 8)
	row3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_btn_q = _mk_btn("Q")
	_btn_q.tooltip_text = "Door / Elevator"
	_btn_q.pressed.connect(func(): _press_action("exit_room"))
	row3.add_child(_btn_q)
	_btn_e = _mk_btn("E", true)
	_btn_e.tooltip_text = "Interact / Talk"
	_btn_e.pressed.connect(func(): _press_action("interact"))
	row3.add_child(_btn_e)
	cluster.add_child(row3)

	# Trek GRIP button (visible only while the pixel climb is active).
	_btn_grip = _mk_btn("GRIP ✋", true)
	_btn_grip.custom_minimum_size = Vector2(150, 72)
	_btn_grip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_grip.offset_left = -176
	_btn_grip.offset_top = -300
	_btn_grip.offset_right = -16
	_btn_grip.offset_bottom = -228
	_btn_grip.visible = false
	_btn_grip.pressed.connect(func():
		var hud := get_parent()
		if hud and hud.get("trek_minigame") and hud.trek_minigame.is_active():
			hud.trek_minigame._try_grip()
	)
	_root.add_child(_btn_grip)

	visible = _should_enable()

func _should_enable() -> bool:
	if FileAccess.file_exists("res://_touch_test.flag"):
		return true
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func _make_circle(diameter: float, fill: Color, border: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(diameter, diameter)
	c.size = Vector2(diameter, diameter)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_circle(c.size * 0.5, diameter * 0.5 - 2.0, fill)
		c.draw_arc(c.size * 0.5, diameter * 0.5 - 2.0, 0.0, TAU, 40, border, 2.5)
	)
	return c

func _mk_btn(text: String, big: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	var s := 76.0 if big else 60.0
	b.custom_minimum_size = Vector2(s, s)
	b.add_theme_font_size_override("font_size", 20 if big else 17)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.07, 0.09, 0.14, 0.78)
	st.border_color = Color(1, 1, 1, 0.4)
	st.set_border_width_all(2)
	st.set_corner_radius_all(18)
	b.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.98, 0.82, 0.42, 0.85)
	hov.border_color = Color(1, 1, 1, 0.8)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.1))
	return b

func _press_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)
	var rel := InputEventAction.new()
	rel.action = action
	rel.pressed = false
	Input.parse_input_event(rel)

func _ensure_refs() -> void:
	if not _player:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if not _main:
		_main = get_tree().get_first_node_in_group("main_controller") as Node3D

func _process(_delta: float) -> void:
	if not visible:
		return
	_ensure_refs()
	var hud: Node = _main.get("hud") if _main else null
	var modal := false
	var trek_on := false
	if hud:
		modal = bool(hud._is_any_modal_open()) if hud.has_method("_is_any_modal_open") else false
		# Modal hides the cluster, but the trek needs its GRIP button live.
		var trek: Node = hud.get("trek_minigame")
		trek_on = trek != null and trek.is_active()
	_root.visible = not modal or trek_on
	_btn_grip.visible = trek_on
	if modal and not trek_on:
		_set_joy(Vector2.ZERO, false)

func _set_joy(vec: Vector2, active: bool) -> void:
	if _player:
		_player.set("mobile_move_vec", vec)
	if not active:
		_joy_active_id = -1
		_joy_base.visible = false
		_joy_knob.visible = false

func _input(event: InputEvent) -> void:
	if not visible or not _root.visible:
		return
	_ensure_refs()
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var vp_w := get_viewport().get_visible_rect().size.x
		if t.pressed and t.position.x < vp_w * 0.45 and _joy_active_id == -1 and not _any_modal():
			_joy_active_id = t.index
			_joy_origin = t.position
			_joy_base.global_position = _joy_origin - _joy_base.size * 0.5
			_joy_base.visible = true
			_joy_knob.global_position = _joy_origin - _joy_knob.size * 0.5
			_joy_knob.visible = true
			get_viewport().set_input_as_handled()
		elif not t.pressed and t.index == _joy_active_id:
			_set_joy(Vector2.ZERO, false)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_active_id:
			var off := d.position - _joy_origin
			if off.length() > JOY_RADIUS:
				off = off.normalized() * JOY_RADIUS
			_joy_knob.global_position = _joy_origin + off - _joy_knob.size * 0.5
			var vec := off / JOY_RADIUS
			if vec.length() < JOY_DEAD:
				vec = Vector2.ZERO
			_set_joy(vec, true)
			get_viewport().set_input_as_handled()
		elif _player and _player.has_method("apply_look_delta") and not _any_modal():
			# Right-half drag = camera look (skill rule).
			_player.apply_look_delta(d.relative)
			get_viewport().set_input_as_handled()

func _any_modal() -> bool:
	if not _main:
		return false
	var hud: Node = _main.get("hud")
	if hud and hud.has_method("_is_any_modal_open"):
		return bool(hud._is_any_modal_open())
	return false
