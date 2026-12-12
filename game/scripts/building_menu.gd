extends ColorRect

## Floor & Elevator Navigation UI for functional buildings (and the single Rooftop building).

signal floor_selected(building_id: String, floor_id: String)
signal exit_to_street_requested(building_id: String)

const BuildingRegistry := preload("res://scripts/building_registry.gd")
const UiTheme := preload("res://scripts/ui_theme.gd")

var _building_id := ""
var _title_lbl: Label
var _sub_lbl: Label
var _floors_box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.09, 0.78)
	visible = false
	_build_ui()

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 380)
	card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.08, 0.1, 0.16, 0.98), Color(0.98, 0.82, 0.42, 0.88), 16, 26, 22))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	v.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 14)
	_sub_lbl.add_theme_color_override("font_color", Color(0.76, 0.82, 0.92))
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sub_lbl)

	_floors_box = VBoxContainer.new()
	_floors_box.add_theme_constant_override("separation", 8)
	_floors_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_floors_box)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 10)
	v.add_child(footer)

	if true:
		var street_btn := Button.new()
		street_btn.name = "StreetBtn"
		street_btn.text = "Step Out to Street"
		street_btn.pressed.connect(func():
			AudioManager.play("close")
			var bid := _building_id
			close()
			if GameState.current_building != "":
				exit_to_street_requested.emit(bid)
		)
		footer.add_child(street_btn)

		var close_btn := Button.new()
		close_btn.text = "Close [Esc]"
		close_btn.pressed.connect(func():
			AudioManager.play("close")
			close()
		)
		footer.add_child(close_btn)

func open_for_building(building_id: String) -> void:
	var b := BuildingRegistry.get_building(building_id)
	if b.is_empty():
		return
	_building_id = building_id
	_title_lbl.text = str(b["name"])
	_sub_lbl.text = str(b.get("subtitle", "")) + "  ·  Select a floor or elevator destination:"
	for c in _floors_box.get_children():
		c.queue_free()

	for f in b.get("floors", []):
		var fid := str(f["id"])
		var chk := GameState.meets_requirements(f.get("req", {}))
		var is_here := (GameState.current_building == building_id and GameState.current_floor == fid)
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 42)
		if bool(chk["ok"]):
			btn.text = str(f["label"]) + ("  (Current)" if is_here else "")
			btn.disabled = is_here
		else:
			btn.text = "%s  [LOCKED — %s]" % [str(f["label"]), str(chk["reason"])]
			btn.disabled = true
		btn.pressed.connect(func():
			AudioManager.play("select")
			close()
			floor_selected.emit(building_id, fid)
		)
		_floors_box.add_child(btn)

	var street_btn := find_child("StreetBtn", true, false) as Button
	if street_btn:
		street_btn.visible = GameState.current_building != ""

	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("open")

func close() -> void:
	visible = false
	GameState.ui_blocking = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		AudioManager.play("close")
		close()
		get_viewport().set_input_as_handled()
