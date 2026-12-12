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
var _btn_jump: Button
var _btn_grip: Button
var _joy_home := Vector2(120, 0)  # idle base anchor (bottom-left), resolved on ready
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

	# Joystick visuals: an idle base rests bottom-left (as in the reference);
	# touching anywhere in the left zone re-anchors it under the thumb.
	_joy_base = _make_circle(130.0, Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.32))
	_root.add_child(_joy_base)
	_joy_knob = _make_circle(58.0, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.7))
	_root.add_child(_joy_knob)
	_place_joy_home()

	# Top-right corner cluster (pause / journal / map) — small, out of the thumb path.
	var top_cluster := HBoxContainer.new()
	top_cluster.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_cluster.offset_left = -210
	top_cluster.offset_top = 12
	top_cluster.offset_right = -12
	top_cluster.offset_bottom = 64
	top_cluster.add_theme_constant_override("separation", 8)
	top_cluster.alignment = BoxContainer.ALIGNMENT_END
	top_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(top_cluster)
	_btn_pause = _mk_btn("≡", 46.0)
	_btn_pause.tooltip_text = "Pause"
	_btn_pause.pressed.connect(func():
		if _main:
			_main.hud.toggle_pause()
	)
	top_cluster.add_child(_btn_pause)
	_btn_journal = _mk_btn("J", 46.0)
	_btn_journal.tooltip_text = "Journal"
	_btn_journal.pressed.connect(func():
		if _main:
			_main.hud.toggle_journal()
	)
	top_cluster.add_child(_btn_journal)
	_btn_map = _mk_btn("M", 46.0)
	_btn_map.tooltip_text = "Map"
	_btn_map.pressed.connect(func():
		if _main:
			_main.hud.toggle_map()
	)
	top_cluster.add_child(_btn_map)

	# Right thumb pair (reference layout): big E interact + ^ jump chevron.
	var pair := HBoxContainer.new()
	pair.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	pair.offset_left = -188
	pair.offset_top = 40
	pair.offset_right = -16
	pair.offset_bottom = 140
	pair.add_theme_constant_override("separation", 12)
	pair.alignment = BoxContainer.ALIGNMENT_END
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(pair)
	_btn_e = _mk_btn("E", 92.0)
	_btn_e.tooltip_text = "Interact / Talk"
	_btn_e.pressed.connect(func(): _press_action("interact"))
	pair.add_child(_btn_e)
	_btn_jump = _mk_btn("⌃", 92.0)
	_btn_jump.tooltip_text = "Jump"
	_btn_jump.pressed.connect(func():
		if _player and _player.has_method("try_jump"):
			_player.try_jump()
	)
	pair.add_child(_btn_jump)

	# Secondary row under the pair: Q (door) + RUN toggle — smaller, subtle.
	var row_low := HBoxContainer.new()
	row_low.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	row_low.offset_left = -188
	row_low.offset_top = -86
	row_low.offset_right = -16
	row_low.offset_bottom = -16
	row_low.add_theme_constant_override("separation", 10)
	row_low.alignment = BoxContainer.ALIGNMENT_END
	row_low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row_low)
	_btn_q = _mk_btn("Q", 62.0)
	_btn_q.tooltip_text = "Door / Elevator"
	_btn_q.pressed.connect(func(): _press_action("exit_room"))
	row_low.add_child(_btn_q)
	_btn_run = _mk_btn("RUN", 62.0)
	_btn_run.tooltip_text = "Sprint toggle"
	_btn_run.toggle_mode = true
	_btn_run.toggled.connect(func(on: bool):
		if _player:
			_player.set("mobile_sprint", on)
	)
	row_low.add_child(_btn_run)

	# Trek GRIP button (visible only while the pixel climb is active).
	_btn_grip = _mk_btn("GRIP ✋", 92.0)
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

func _mk_btn(text: String, s: float = 62.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(s, s)
	b.add_theme_font_size_override("font_size", int(clampf(s * 0.34, 14.0, 30.0)))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.06, 0.09, 0.42)
	st.border_color = Color(1, 1, 1, 0.38)
	st.set_border_width_all(2)
	st.set_corner_radius_all(int(s * 0.5))  # fully round (reference style)
	st.shadow_color = Color(0, 0, 0, 0.3)
	b.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.98, 0.82, 0.42, 0.85)
	hov.border_color = Color(1, 1, 1, 0.85)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.1))
	return b

func _place_joy_home() -> void:
	# Idle base bottom-left (reference): 120px in, 130px up from the corner.
	var vp := get_viewport().get_visible_rect().size
	_joy_home = Vector2(118.0, vp.y - 148.0)
	_joy_base.global_position = _joy_home - _joy_base.size * 0.5
	_joy_knob.global_position = _joy_home - _joy_knob.size * 0.5
	_joy_base.visible = true
	_joy_knob.visible = true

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
		_place_joy_home()  # visuals glide home and rest there (reference look)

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
