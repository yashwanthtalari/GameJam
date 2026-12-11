extends ColorRect

## Fast 3-round tactile timing minigame for coding/building/fixing tasks.
## Rewards accurate hits with bonus cash, stats, and reputation.

signal minigame_finished(perfect_hits: int, total_score: int)

const UiTheme := preload("res://scripts/ui_theme.gd")

var _active := false
var _round := 0
var _max_rounds := 3
var _cursor := 0.0
var _dir := 1.0
var _speed := 1.35
var _target_center := 0.5
var _target_half := 0.11
var _perfect_hits := 0
var _total_score := 0
var _on_complete: Callable = Callable()
var _resolving_round := false
var _force_interactive := false

var _title_lbl: Label
var _subtitle_lbl: Label
var _round_lbl: Label
var _feedback_lbl: Label
var _track_panel: Control
var _good_zone: ColorRect
var _perfect_zone: ColorRect
var _cursor_rect: ColorRect
var _pips_box: HBoxContainer
var _action_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.09, 0.62)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 270)
	var style := UiTheme.card_style(Color(0.08, 0.1, 0.16, 0.98), Color(0.98, 0.82, 0.42, 0.9), 16, 28, 22)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var top_row := HBoxContainer.new()
	v.add_child(top_row)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_lbl)

	_round_lbl = Label.new()
	_round_lbl.add_theme_font_size_override("font_size", 15)
	_round_lbl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	top_row.add_child(_round_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.add_theme_font_size_override("font_size", 14)
	_subtitle_lbl.add_theme_color_override("font_color", Color(0.82, 0.87, 0.95))
	v.add_child(_subtitle_lbl)

	_pips_box = HBoxContainer.new()
	_pips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips_box.add_theme_constant_override("separation", 10)
	v.add_child(_pips_box)

	# Timing track
	_track_panel = Control.new()
	_track_panel.custom_minimum_size = Vector2(480, 44)
	v.add_child(_track_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.14, 0.17, 0.25, 1.0)
	_track_panel.add_child(bg)

	_good_zone = ColorRect.new()
	_good_zone.color = Color(0.85, 0.65, 0.22, 0.45)
	_track_panel.add_child(_good_zone)

	_perfect_zone = ColorRect.new()
	_perfect_zone.color = Color(0.28, 0.88, 0.56, 0.88)
	_track_panel.add_child(_perfect_zone)

	_cursor_rect = ColorRect.new()
	_cursor_rect.color = Color(1.0, 0.97, 0.86, 1.0)
	_cursor_rect.size = Vector2(8, 44)
	_track_panel.add_child(_cursor_rect)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.add_theme_font_size_override("font_size", 16)
	_feedback_lbl.text = "Press SPACE or click SHIP! inside the green zone"
	v.add_child(_feedback_lbl)

	_action_btn = Button.new()
	_action_btn.text = "ALIGN & SHIP! [Space]"
	_action_btn.custom_minimum_size = Vector2(220, 42)
	_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action_btn.pressed.connect(hit)
	v.add_child(_action_btn)

func is_active() -> bool:
	return _active

func start_minigame(config: Dictionary) -> void:
	_on_complete = config.get("on_complete", Callable())
	if not _force_interactive and DisplayServer.get_name().to_lower().contains("headless"):
		if _on_complete.is_valid():
			_on_complete.call(2, 2)
		return

	_title_lbl.text = str(config.get("title", "CRAFT & SHIP"))
	_subtitle_lbl.text = str(config.get("subtitle", "Hit the green sweet spot 3 times for a Flawless Bonus!"))
	_max_rounds = int(config.get("rounds", 3))
	_round = 1
	_perfect_hits = 0
	_total_score = 0
	_resolving_round = false
	_active = true
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("open")
	_rebuild_pips([])
	_setup_round()
	_action_btn.grab_focus()

func _rebuild_pips(results: Array) -> void:
	for c in _pips_box.get_children():
		c.queue_free()
	for i in range(_max_rounds):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(36, 8)
		if i < results.size():
			var res: int = results[i]
			pip.color = Color(0.32, 0.9, 0.56) if res == 2 else (Color(0.96, 0.76, 0.3) if res == 1 else Color(0.92, 0.36, 0.36))
		else:
			pip.color = Color(0.24, 0.28, 0.38)
		_pips_box.add_child(pip)

var _round_results: Array = []

func _setup_round() -> void:
	if _round == 1:
		_round_results.clear()
	_round_lbl.text = "Step %d / %d" % [_round, _max_rounds]
	_cursor = 0.05 if (_round % 2 == 1) else 0.95
	_dir = 1.0 if (_round % 2 == 1) else -1.0
	_speed = 1.15 + float(_round - 1) * 0.25
	_target_center = randf_range(0.32, 0.68)
	_target_half = maxf(0.085, 0.12 - float(_round - 1) * 0.012)
	_feedback_lbl.add_theme_color_override("font_color", Color(0.86, 0.9, 0.97))
	_feedback_lbl.text = "Press SPACE or click ALIGN & SHIP! inside the green zone"
	_action_btn.disabled = false
	call_deferred("_layout_zones")

func _layout_zones() -> void:
	var w := _track_panel.size.x
	if w <= 10.0:
		w = 480.0
	var h := _track_panel.size.y
	if h <= 10.0:
		h = 44.0
	var good_half := _target_half * 1.9
	var gx := clampf((_target_center - good_half) * w, 0.0, w)
	var gw := clampf((_target_center + good_half) * w - gx, 10.0, w - gx)
	_good_zone.position = Vector2(gx, 2.0)
	_good_zone.size = Vector2(gw, h - 4.0)

	var px := clampf((_target_center - _target_half) * w, 0.0, w)
	var pw := clampf((_target_center + _target_half) * w - px, 10.0, w - px)
	_perfect_zone.position = Vector2(px, 0.0)
	_perfect_zone.size = Vector2(pw, h)
	_update_cursor_visual()

func _update_cursor_visual() -> void:
	var w := _track_panel.size.x
	if w <= 10.0:
		w = 480.0
	_cursor_rect.position.x = clampf(_cursor * w - 4.0, 0.0, w - 8.0)

func _process(delta: float) -> void:
	if not _active or _resolving_round:
		return
	_cursor += _dir * _speed * delta
	if _cursor >= 1.0:
		_cursor = 1.0
		_dir = -1.0
	elif _cursor <= 0.0:
		_cursor = 0.0
		_dir = 1.0
	_update_cursor_visual()

func hit() -> void:
	if not _active or _resolving_round:
		return
	_resolving_round = true
	_action_btn.disabled = true
	var dist := absf(_cursor - _target_center)
	if dist <= _target_half:
		_perfect_hits += 1
		_total_score += 2
		_round_results.append(2)
		_feedback_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.68))
		_feedback_lbl.text = "PERFECT! Clean alignment!"
		AudioManager.play("skill_up", -4.0, 1.0 + float(_round) * 0.08)
	elif dist <= _target_half * 1.9:
		_total_score += 1
		_round_results.append(1)
		_feedback_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
		_feedback_lbl.text = "GOOD! Solid pass."
		AudioManager.play("select")
	else:
		_round_results.append(0)
		_feedback_lbl.add_theme_color_override("font_color", Color(0.96, 0.48, 0.48))
		_feedback_lbl.text = "A bit off-center — pushed through anyway!"
		AudioManager.play("error")

	_rebuild_pips(_round_results)

	if _round < _max_rounds:
		get_tree().create_timer(0.42).timeout.connect(func():
			if not _active:
				return
			_round += 1
			_resolving_round = false
			_setup_round()
		)
	else:
		get_tree().create_timer(0.55).timeout.connect(_finish_minigame)

func _finish_minigame() -> void:
	if not _active:
		return
	_active = false
	visible = false
	GameState.ui_blocking = false
	var cb := _on_complete
	var p_hits := _perfect_hits
	var score := _total_score
	minigame_finished.emit(p_hits, score)
	if cb.is_valid():
		cb.call(p_hits, score)

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE):
		hit()
		get_viewport().set_input_as_handled()
