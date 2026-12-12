extends ColorRect

## Character customization: live 3D turntable preview (own SubViewport) + swatch
## rows for Skin / Hair / Shirt / Pants, one-click presets and Randomize.
## Every pick saves instantly to GameState appearance (persists in npc_memory,
## survives resets) and repaints both the preview and the real player character.

signal closed(return_to: String)

const CharacterColors := preload("res://scripts/character_colors.gd")

const SLOT_DATA := {
	"Skin": ["#f2cfa8", "#e2a878", "#c98a5a", "#a56a3f", "#7a4e34", "#5a3823"],
	"Hair": ["#3a2a16", "#171310", "#6b4f22", "#9c6b3f", "#b5542c", "#8a8a8a", "#274268"],
	"Shirt": ["#2b4a7a", "#e74c3c", "#f5c33b", "#3aa655", "#7d4fa6", "#e8e8e8", "#222222", "#2fb3a3", "#e67e9a", "#5a3d2b"],
	"Pants": ["#23283a", "#3d3d3d", "#5a4a38", "#1d3a5f", "#6b7f5e", "#8a2f37", "#d8cfc0", "#14141c"],
}
const PRESETS := {
	"Neighborhood": {"Skin": "#e2a878", "Hair": "#3a2a16", "Shirt": "#2b4a7a", "Pants": "#23283a"},
	"Downtown Sharp": {"Skin": "#e2a878", "Hair": "#171310", "Shirt": "#7d8aa5", "Pants": "#14141c"},
	"Sunset Pop": {"Skin": "#c98a5a", "Hair": "#b5542c", "Shirt": "#e74c3c", "Pants": "#f5c33b"},
	"Forest Calm": {"Skin": "#a56a3f", "Hair": "#3a2a16", "Shirt": "#3aa655", "Pants": "#5a4a38"},
	"Mono Ink": {"Skin": "#f2cfa8", "Hair": "#171310", "Shirt": "#222222", "Pants": "#222222"},
}

var _preview_root: Node3D
var _preview_char: Node3D
var _slot := "Shirt"
var _slot_buttons := {}  # slot -> {hex: Button}
var _return_to := "pause"

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.08, 0.82)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 520)
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.08, 0.1, 0.16, 0.98)
	pstyle.border_color = Color(0.98, 0.82, 0.42, 0.8)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(14)
	pstyle.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", pstyle)
	center.add_child(card)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	card.add_child(h)

	# ---- Left: live 3D turntable preview -----------------------------------
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	h.add_child(left)
	var vp := SubViewportContainer.new()
	vp.custom_minimum_size = Vector2(300, 380)
	vp.stretch = true
	left.add_child(vp)
	var sub := SubViewport.new()
	sub.size = Vector2i(300, 380)
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(sub)
	_build_preview(sub)
	var spin_lbl := Label.new()
	spin_lbl.text = "Live preview — your look, updated instantly"
	spin_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spin_lbl.add_theme_font_size_override("font_size", 12)
	spin_lbl.add_theme_color_override("font_color", Color(0.64, 0.71, 0.82))
	left.add_child(spin_lbl)

	# ---- Right: controls ----------------------------------------------------
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)

	var hdr := Label.new()
	hdr.text = "CUSTOMIZE YOUR CHARACTER"
	hdr.add_theme_font_size_override("font_size", 21)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	right.add_child(hdr)

	for slot in ["Skin", "Hair", "Shirt", "Pants"]:
		var row_lbl := Label.new()
		row_lbl.text = slot.to_upper()
		row_lbl.add_theme_font_size_override("font_size", 13)
		row_lbl.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
		right.add_child(row_lbl)
		var grid := GridContainer.new()
		grid.columns = 10
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		right.add_child(grid)
		_slot_buttons[slot] = {}
		for hex in SLOT_DATA[slot]:
			var b := _make_swatch(slot, str(hex))
			grid.add_child(b)
			_slot_buttons[slot][str(hex)] = b

	var preset_lbl := Label.new()
	preset_lbl.text = "ONE-CLICK LOOKS"
	preset_lbl.add_theme_font_size_override("font_size", 13)
	preset_lbl.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	right.add_child(preset_lbl)
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	right.add_child(preset_row)
	for pname in PRESETS.keys():
		var pb := Button.new()
		pb.text = str(pname)
		pb.pressed.connect(func(): _apply_preset(str(pname)))
		preset_row.add_child(pb)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	right.add_child(btn_row)
	var rnd := Button.new()
	rnd.text = "🎲 Randomize"
	rnd.custom_minimum_size = Vector2(150, 40)
	rnd.pressed.connect(_randomize)
	btn_row.add_child(rnd)
	var done := Button.new()
	done.text = "Done ✓"
	done.custom_minimum_size = Vector2(150, 40)
	done.pressed.connect(close_customize)
	btn_row.add_child(done)

	_refresh_highlights()

func _make_swatch(slot: String, hex: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(30, 30)
	b.tooltip_text = "%s %s" % [slot, hex]
	var st := StyleBoxFlat.new()
	st.bg_color = Color(hex)
	st.set_corner_radius_all(8)
	st.border_color = Color(0, 0, 0, 0.35)
	st.set_border_width_all(1)
	b.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.border_color = Color(1, 1, 1, 0.8)
	hov.set_border_width_all(2)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.pressed.connect(func():
		AudioManager.play("tick")
		GameState.set_appearance(slot, hex)
		_refresh_highlights()
		_repaint_preview()
		_repaint_player()
	)
	return b

func _build_preview(sub: SubViewport) -> void:
	_preview_root = Node3D.new()
	sub.add_child(_preview_root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.1, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = env
	_preview_root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = false
	_preview_root.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12, 150, 0)
	rim.light_energy = 0.7
	rim.light_color = Color(0.7, 0.82, 1.0)
	rim.shadow_enabled = false
	_preview_root.add_child(rim)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.75, 3.1)
	cam.fov = 42.0
	cam.current = true
	_preview_root.add_child(cam)
	cam.look_at(Vector3(0, 0.35, 0), Vector3.UP)
	# Ground disc so the character feels staged, not floating in void.
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.85
	cm.height = 0.06
	cm.radial_segments = 36
	disc.mesh = cm
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.16, 0.2, 0.3)
	dm.roughness = 0.9
	disc.material_override = dm
	disc.position = Vector3(0, -0.88, 0)
	_preview_root.add_child(disc)

	var model_path := "res://assets/models/characters/Casual_Male.glb"
	if ResourceLoader.exists(model_path):
		_preview_char = (load(model_path) as PackedScene).instantiate() as Node3D
		_preview_char.scale = Vector3(0.52, 0.52, 0.52)
		_preview_char.position = Vector3(0, -0.85, 0)
		_preview_char.rotation.y = PI
		_preview_root.add_child(_preview_char)
		var ap := _find_anim(_preview_char)
		if ap and ap.has_animation("Idle"):
			ap.play("Idle")
	_repaint_preview()

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var r := _find_anim(c)
		if r:
			return r
	return null

func _repaint_preview() -> void:
	if not _preview_char:
		return
	CharacterColors.apply_custom(_preview_char, "Casual_Male.glb", GameState.get_appearance())

func _repaint_player() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p and p.has_method("refresh_appearance"):
		p.refresh_appearance()

func _refresh_highlights() -> void:
	var look := GameState.get_appearance()
	for slot in _slot_buttons.keys():
		var current := str(look.get(slot, ""))
		for hex in _slot_buttons[slot].keys():
			var b: Button = _slot_buttons[slot][hex]
			var st := b.get_theme_stylebox("normal") as StyleBoxFlat
			if st:
				if str(hex).to_lower() == current.to_lower():
					st.border_color = Color(0.98, 0.82, 0.42)
					st.set_border_width_all(3)
				else:
					st.border_color = Color(0, 0, 0, 0.35)
					st.set_border_width_all(1)

func _apply_preset(pname: String) -> void:
	AudioManager.play("select")
	for slot in PRESETS[pname].keys():
		GameState.set_appearance(str(slot), str(PRESETS[pname][slot]))
	_refresh_highlights()
	_repaint_preview()
	_repaint_player()

func _randomize() -> void:
	AudioManager.play("tick", -4.0, 1.2)
	for slot in SLOT_DATA.keys():
		var cols: Array = SLOT_DATA[slot]
		GameState.set_appearance(str(slot), str(cols[randi() % cols.size()]))
	_refresh_highlights()
	_repaint_preview()
	_repaint_player()

func open_customize(return_to: String = "pause") -> void:
	if visible:
		return
	_return_to = return_to
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("open")
	_refresh_highlights()
	_repaint_preview()

func close_customize() -> void:
	if not visible:
		return
	visible = false
	AudioManager.play("close")
	GameState.save_save()
	_repaint_player()
	closed.emit(_return_to)

func is_customize_visible() -> bool:
	return visible

func _process(delta: float) -> void:
	if visible and _preview_char:
		_preview_char.rotation.y += delta * 0.55  # slow turntable
