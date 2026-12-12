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
var _good_zone: Control
var _perfect_zone: Control
var _target_icon: TextureRect
var _cursor_rect: Control
var _pips_box: HBoxContainer
var _action_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.09, 0.74)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 310)
	var style := UiTheme.card_style(Color(0.07, 0.09, 0.15, 0.98), Color(0.98, 0.82, 0.42, 0.92), 18, 28, 22)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	v.add_child(top_row)

	var hdr_icon := UiTheme.make_icon("icons/wrench.png", 28, Color(0.98, 0.83, 0.44))
	top_row.add_child(hdr_icon)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_lbl)

	var step_pill := PanelContainer.new()
	step_pill.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 8, Color(0.45, 0.82, 1.0, 0.9), 12, 4))
	top_row.add_child(step_pill)
	_round_lbl = Label.new()
	_round_lbl.add_theme_font_size_override("font_size", 14)
	_round_lbl.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	step_pill.add_child(_round_lbl)

	var div := TextureRect.new()
	div.texture = UiTheme.tex("panels/divider.png")
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_SCALE
	div.custom_minimum_size = Vector2(0, 6)
	div.modulate = Color(0.98, 0.82, 0.42, 0.55)
	v.add_child(div)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.add_theme_font_size_override("font_size", 14)
	_subtitle_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	v.add_child(_subtitle_lbl)

	_pips_box = HBoxContainer.new()
	_pips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_pips_box.add_theme_constant_override("separation", 12)
	v.add_child(_pips_box)

	# Timing track styled with Kenney Sci-Fi bars + target marker
	_track_panel = PanelContainer.new()
	_track_panel.custom_minimum_size = Vector2(512, 52)
	_track_panel.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 8, Color(0.32, 0.46, 0.68, 0.95), 6, 6))
	v.add_child(_track_panel)

	var inner_track := Control.new()
	inner_track.name = "InnerTrack"
	inner_track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_track_panel.add_child(inner_track)

	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.texture = UiTheme.tex("panels/bar_shadow_mid.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.modulate = Color(0.22, 0.28, 0.40, 0.95)
	inner_track.add_child(bg)

	var gz := TextureRect.new()
	gz.texture = UiTheme.tex("panels/bar_yellow_mid.png")
	gz.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gz.stretch_mode = TextureRect.STRETCH_SCALE
	gz.modulate = Color(1.0, 0.9, 0.5, 0.72)
	_good_zone = gz
	inner_track.add_child(_good_zone)

	var pz := TextureRect.new()
	pz.texture = UiTheme.tex("panels/bar_green_mid.png")
	pz.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pz.stretch_mode = TextureRect.STRETCH_SCALE
	pz.modulate = Color(0.55, 1.0, 0.72, 0.98)
	_perfect_zone = pz
	inner_track.add_child(_perfect_zone)

	_target_icon = UiTheme.make_icon("icons/card_target.png", 24, Color(1.0, 1.0, 1.0, 0.92))
	inner_track.add_child(_target_icon)

	var cur := TextureRect.new()
	cur.texture = UiTheme.tex("panels/btn_square_yellow.png")
	cur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cur.stretch_mode = TextureRect.STRETCH_SCALE
	cur.size = Vector2(14, 44)
	_cursor_rect = cur
	inner_track.add_child(_cursor_rect)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_lbl.add_theme_font_size_override("font_size", 16)
	_feedback_lbl.text = "Press SPACE or click ALIGN & SHIP! inside the green sweet spot"
	v.add_child(_feedback_lbl)

	_action_btn = Button.new()
	_action_btn.text = "ALIGN & SHIP!  [Space]"
	_action_btn.icon = UiTheme.tex("icons/fastForward.png")
	_action_btn.expand_icon = true
	_action_btn.custom_minimum_size = Vector2(250, 46)
	_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_btn_asset(_action_btn, "panels/btn_green_gloss.png", "panels/btn_green_gloss.png", 14, Color.WHITE, 18, 8)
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
	# Character digs in — a quick focus emote as the work begins.
	GameState.request_player_emote("PickUp")
	AudioManager.play("open")
	_rebuild_pips([])
	_setup_round()
	_action_btn.grab_focus()

func _rebuild_pips(results: Array) -> void:
	for c in _pips_box.get_children():
		c.queue_free()
	for i in range(_max_rounds):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(42, 34)
		if i < results.size():
			var res: int = results[i]
			if res == 2:
				slot.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_green.png", 10, Color.WHITE, 4, 4))
				slot.add_child(UiTheme.make_icon("icons/star.png", 20, Color(1.0, 0.96, 0.72)))
			elif res == 1:
				slot.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_yellow.png", 10, Color.WHITE, 4, 4))
				slot.add_child(UiTheme.make_icon("icons/checkmark.png", 20, Color.WHITE))
			else:
				slot.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_red.png", 10, Color.WHITE, 4, 4))
				slot.add_child(UiTheme.make_icon("icons/cross.png", 18, Color.WHITE))
		else:
			slot.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/btn_square_grey.png", 10, Color(0.45, 0.52, 0.65, 0.85), 4, 4))
			slot.add_child(UiTheme.make_icon("icons/hexagon.png", 18, Color(0.65, 0.72, 0.82)))
		_pips_box.add_child(slot)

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
	var holder := _track_panel.get_node_or_null("InnerTrack") as Control
	var w := holder.size.x if holder and holder.size.x > 10.0 else 500.0
	var h := holder.size.y if holder and holder.size.y > 10.0 else 40.0
	var good_half := _target_half * 1.9
	var gx := clampf((_target_center - good_half) * w, 0.0, w)
	var gw := clampf((_target_center + good_half) * w - gx, 14.0, w - gx)
	_good_zone.position = Vector2(gx, 4.0)
	_good_zone.size = Vector2(gw, h - 8.0)

	var px := clampf((_target_center - _target_half) * w, 0.0, w)
	var pw := clampf((_target_center + _target_half) * w - px, 12.0, w - px)
	_perfect_zone.position = Vector2(px, 2.0)
	_perfect_zone.size = Vector2(pw, h - 4.0)
	if _target_icon:
		_target_icon.position = Vector2(px + pw * 0.5 - 12.0, h * 0.5 - 12.0)
	_update_cursor_visual()

func _update_cursor_visual() -> void:
	var holder := _track_panel.get_node_or_null("InnerTrack") as Control
	var w := holder.size.x if holder and holder.size.x > 10.0 else 500.0
	var h := holder.size.y if holder and holder.size.y > 10.0 else 40.0
	_cursor_rect.size = Vector2(14.0, h + 4.0)
	_cursor_rect.position = Vector2(clampf(_cursor * w - 7.0, 0.0, w - 14.0), -2.0)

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
		GameState.request_player_emote("Jump")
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
		GameState.request_player_emote("Punch")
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
	# Celebrate (or grumble) the moment the result lands.
	GameState.request_player_emote("Victory" if _total_score > 0 else "Punch")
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
