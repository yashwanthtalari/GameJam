extends PanelContainer

## Interactive bottom dialogue box supporting multi-page lines, choice buttons, speaker colors, typewriter reveal, and keyboard shortcuts.

signal dialogue_closed

const UiTheme := preload("res://scripts/ui_theme.gd")

var _pages: Array = []
var _page_index := 0
var _on_choice: Callable = Callable()
var _on_finish: Callable = Callable()
var _is_open := false
var _choice_buttons: Array[Button] = []
var _choice_ids: Array[String] = []
var _choice_labels: Array[String] = []
var _choice_counter := 0

const CANCEL_OR_NAV_CHOICES := ["cancel", "close", "later", "wait", "no", "done", "explore", "decline", "stay", "pass", "skip", "elev", "market", "open", "trek", "descend"]
const SELF_MINIGAME_CHOICES := ["web", "biz", "bakery", "portfolio", "build", "gig_a", "gig_b", "specialty", "standard", "understand", "build_offer", "start", "matrix", "pitch", "audit", "drill", "sprint"]
var _typing := false
var _type_chars := 0.0
var _total_chars := 0

var _speaker_label: Label
var _role_label: Label
var _trust_label: Label
var _body_label: RichTextLabel
var _choices_box: VBoxContainer
var _next_button: Button
var _hint_label: Label
var _panel_style: StyleBoxFlat

const SPEAKER_COLORS := {
	"Sam": Color(0.98, 0.8, 0.42),
	"Maya": Color(0.48, 0.88, 0.96),
	"Cafe Owner": Color(0.98, 0.68, 0.45),
	"Cafe Barista": Color(0.92, 0.68, 0.52),
	"Alex": Color(0.98, 0.65, 0.8),
	"Leo": Color(0.55, 0.95, 0.72),
	"Priya": Color(0.75, 0.72, 1.0),
	"Elena": Color(0.72, 0.90, 1.0),
	"Marcus": Color(0.98, 0.80, 0.42),
	"Clara": Color(0.98, 0.65, 0.85),
	"Devon": Color(0.52, 0.92, 0.98),
	"Victor": Color(0.86, 0.74, 1.0),
	"Nadia": Color(0.48, 0.96, 0.74),
	"Arthur": Color(0.96, 0.82, 0.52),
}

func _ready() -> void:
	visible = false
	_build_ui()

func _build_ui() -> void:
	custom_minimum_size = Vector2(760, 190)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.08, 0.1, 0.14, 0.96)
	_panel_style.border_color = Color(0.38, 0.72, 0.98, 0.85)
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(14)
	_panel_style.content_margin_left = 22
	_panel_style.content_margin_right = 22
	_panel_style.content_margin_top = 16
	_panel_style.content_margin_bottom = 16
	add_theme_stylebox_override("panel", _panel_style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	_speaker_label = Label.new()
	_speaker_label.add_theme_font_size_override("font_size", 21)
	_speaker_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	header.add_child(_speaker_label)

	_role_label = Label.new()
	_role_label.add_theme_font_size_override("font_size", 14)
	_role_label.add_theme_color_override("font_color", Color(0.72, 0.76, 0.84))
	_role_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_role_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	_trust_label = Label.new()
	_trust_label.add_theme_font_size_override("font_size", 13)
	_trust_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	header.add_child(_trust_label)

	_body_label = RichTextLabel.new()
	_body_label.bbcode_enabled = true
	_body_label.fit_content = true
	_body_label.scroll_active = false
	_body_label.custom_minimum_size = Vector2(700, 58)
	_body_label.add_theme_font_size_override("normal_font_size", 17)
	_body_label.add_theme_color_override("default_color", Color(0.94, 0.96, 0.99))
	vbox.add_child(_body_label)

	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_choices_box)

	var footer := HBoxContainer.new()
	vbox.add_child(footer)

	_hint_label = Label.new()
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.62, 0.67, 0.76))
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint_label)

	_next_button = Button.new()
	_next_button.text = "Continue [E]"
	_next_button.custom_minimum_size = Vector2(140, 34)
	_next_button.pressed.connect(_on_next_pressed)
	footer.add_child(_next_button)

func is_open() -> bool:
	return _is_open

func open_dialogue(config: Dictionary) -> void:
	var speaker := str(config.get("speaker", "Someone"))
	_speaker_label.text = speaker
	var accent: Color = SPEAKER_COLORS.get(speaker, Color(0.55, 0.85, 1.0))
	_speaker_label.add_theme_color_override("font_color", accent)
	if _panel_style:
		_panel_style.border_color = Color(accent.r, accent.g, accent.b, 0.82)
	_role_label.text = str(config.get("role", ""))
	_trust_label.text = str(config.get("trust_text", ""))
	_pages = config.get("pages", [])
	_on_choice = config.get("on_choice", Callable())
	_on_finish = config.get("on_finish", Callable())
	_page_index = 0
	if _pages.is_empty():
		return
	_is_open = true
	visible = true
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.14)
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("open")
	_render_page()

func _render_page() -> void:
	for child in _choices_box.get_children():
		child.queue_free()
	_choice_buttons.clear()
	_choice_ids.clear()
	_choice_labels.clear()

	var raw_page = _pages[_page_index]
	var text_str := ""
	var choices: Array = []
	if raw_page is Dictionary:
		text_str = str(raw_page.get("text", ""))
		choices = raw_page.get("choices", [])
	else:
		text_str = str(raw_page)

	_body_label.text = text_str
	_total_chars = _body_label.get_total_character_count()
	# The NPC speaks this page aloud in their own voice (silent no-op in headless tests).
	AudioManager.speak_line(_speaker_label.text, _plain_text(text_str))
	if DisplayServer.get_name().to_lower().contains("headless"):
		_typing = false
		_body_label.visible_characters = -1
	else:
		_typing = true
		_type_chars = 0.0
		_body_label.visible_characters = 0

	if not choices.is_empty():
		_next_button.visible = false
		_hint_label.text = "Choose an option (click or press 1-%d)  |  Esc to close" % choices.size()
		for i in range(choices.size()):
			var c: Dictionary = choices[i]
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = "%d. %s" % [i + 1, str(c.get("label", "Option"))]
			btn.disabled = bool(c.get("disabled", false))
			var btn_style := StyleBoxFlat.new()
			btn_style.bg_color = Color(0.14, 0.2, 0.3, 0.95)
			btn_style.border_color = Color(0.36, 0.65, 0.92, 0.65)
			btn_style.set_border_width_all(1)
			btn_style.set_corner_radius_all(8)
			btn_style.content_margin_left = 14
			btn_style.content_margin_right = 14
			btn_style.content_margin_top = 8
			btn_style.content_margin_bottom = 8
			btn.add_theme_stylebox_override("normal", btn_style)
			var hover_style := btn_style.duplicate()
			hover_style.bg_color = Color(0.2, 0.31, 0.46, 1.0)
			hover_style.border_color = UiTheme.COL_ACCENT
			btn.add_theme_stylebox_override("hover", hover_style)
			var choice_id := str(c.get("id", ""))
			btn.pressed.connect(func(): _select_choice(choice_id))
			_choices_box.add_child(btn)
			_choice_buttons.append(btn)
			_choice_ids.append(choice_id)
			_choice_labels.append(str(c.get("label", choice_id)))
		if not _choice_buttons.is_empty() and not _choice_buttons[0].disabled:
			_choice_buttons[0].grab_focus()
	else:
		_next_button.visible = true
		var is_last := _page_index >= _pages.size() - 1
		_next_button.text = "Done [E]" if is_last else "Next [E]"
		_hint_label.text = "Press E / Space / Enter to continue  |  Esc to close"

func _process(delta: float) -> void:
	if not _is_open or not _typing:
		return
	var prev_int := int(_type_chars)
	_type_chars += delta * 115.0
	var cur_int := int(_type_chars)
	if cur_int >= _total_chars:
		_finish_typing()
	elif cur_int > prev_int:
		_body_label.visible_characters = cur_int
		# Typewriter blips only when no real voice is speaking (avoid talking over TTS).
		if cur_int % 4 == 0 and not AudioManager.has_voice():
			AudioManager.play("type", -20.0, randf_range(0.92, 1.08))

func _finish_typing() -> void:
	_typing = false
	_body_label.visible_characters = -1

func _on_next_pressed() -> void:
	if not _is_open:
		return
	if _page_index < _pages.size() - 1:
		_page_index += 1
		AudioManager.play("tick")
		_render_page()
	else:
		var finish_cb := _on_finish
		close()
		if finish_cb.is_valid():
			finish_cb.call()

## True when the current page offers a choice with this id (used by automated tests).
func has_choice(choice_id: String) -> bool:
	return _choice_ids.has(choice_id)

func _select_choice(choice_id: String) -> void:
	AudioManager.play("select")
	var cb := _on_choice
	var speaker_txt := _speaker_label.text
	var label_txt := choice_id
	var idx := _choice_ids.find(choice_id)
	if idx >= 0 and idx < _choice_labels.size():
		label_txt = _choice_labels[idx]
	close()
	var is_self_mg := SELF_MINIGAME_CHOICES.has(choice_id) or (speaker_txt == "Marcus" and choice_id == "demo")
	var should_skip := CANCEL_OR_NAV_CHOICES.has(choice_id) or is_self_mg
	var parent_hud := get_parent()
	if not should_skip and parent_hud and parent_hud.get("among_us_task") != null:
		var au: Control = parent_hud.get("among_us_task")
		var ttype := _pick_among_us_task(choice_id, speaker_txt)
		au.start_task({
			"task_type": ttype,
			"choice_label": label_txt,
			"on_complete": func():
				if cb.is_valid():
					cb.call(choice_id)
		})
	elif cb.is_valid():
		cb.call(choice_id)

func _pick_among_us_task(choice_id: String, speaker_txt: String) -> String:
	if choice_id in ["buy", "deal_50", "deal_75"] or speaker_txt in ["Priya", "Cafe Owner", "Cafe Barista"]:
		return "card_swipe"
	if choice_id in ["sleep", "study", "UX Design", "Growth & Conversion", "Full-Stack Systems"] or speaker_txt in ["Your Bed", "Nadia"]:
		return "calibrate_distributor"
	if choice_id in ["mentor", "cheer", "rush", "team", "accept"]:
		return "unlock_manifolds"
	if choice_id in ["show", "learn", "demo"]:
		return "fix_wiring"
	_choice_counter += 1
	var cycle := ["fix_wiring", "card_swipe", "calibrate_distributor", "unlock_manifolds"]
	return cycle[_choice_counter % cycle.size()]

## Strips BBCode tags so the spoken line never reads markup like "[color=...]".
func _plain_text(s: String) -> String:
	var out := ""
	var in_tag := false
	for i in s.length():
		var ch := s[i]
		if ch == "[":
			in_tag = true
		elif ch == "]":
			in_tag = false
		elif not in_tag:
			out += ch
	return out

func close() -> void:
	if not _is_open:
		return
	AudioManager.stop_speaking()
	_is_open = false
	_typing = false
	visible = false
	GameState.ui_blocking = false
	dialogue_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		AudioManager.play("close")
		close()
		get_viewport().set_input_as_handled()
		return
	if _choice_buttons.is_empty():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			if _typing:
				_finish_typing()
			else:
				_on_next_pressed()
			get_viewport().set_input_as_handled()
	else:
		if event is InputEventKey and event.pressed and not event.echo:
			var idx := -1
			match event.keycode:
				KEY_1: idx = 0
				KEY_2: idx = 1
				KEY_3: idx = 2
				KEY_4: idx = 3
			if idx >= 0 and idx < _choice_buttons.size() and not _choice_buttons[idx].disabled:
				_choice_buttons[idx].emit_signal("pressed")
				get_viewport().set_input_as_handled()
