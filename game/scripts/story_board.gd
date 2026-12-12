extends Node3D

## Reactive environmental storytelling for the home rooms (3d-world-dev skill):
## a goal whiteboard whose checklist ticks off as story flags complete, a framed
## certificate that appears after the first paying customer, and a summit photo
## that appears after the first Mountain Trekking summit. Listens to
## GameState.state_changed and redraws itself — the room remembers your journey.

var _board_lbl: Label3D
var _cert: Node3D
var _photo: Node3D

func _ready() -> void:
	_build()
	GameState.state_changed.connect(_refresh)
	_refresh()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m

func _box(parent: Node, size: Vector3, pos: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build() -> void:
	# Whiteboard: frame + white face + goal lines (text via Label3D, rotated to face +X east... 
	# the board assembly faces +Z locally; builders rotate the root to the wall).
	_box(self, Vector3(1.7, 1.05, 0.05), Vector3.ZERO, Color(0.35, 0.32, 0.3))
	_box(self, Vector3(1.58, 0.93, 0.06), Vector3(0, 0, 0.005), Color(0.96, 0.97, 0.98))
	_box(self, Vector3(1.7, 0.07, 0.09), Vector3(0, -0.56, 0.02), Color(0.35, 0.32, 0.3))  # marker tray
	_board_lbl = Label3D.new()
	_board_lbl.font_size = 64
	_board_lbl.pixel_size = 0.0022
	_board_lbl.modulate = Color(0.16, 0.2, 0.34)
	_board_lbl.outline_size = 0
	_board_lbl.position = Vector3(-0.68, 0.34, 0.045)
	_board_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_board_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_board_lbl)

	# Certificate (gold frame, appears after first customer) — sibling group offset right.
	_cert = Node3D.new()
	_cert.position = Vector3(1.35, 0.1, 0)
	add_child(_cert)
	_box(_cert, Vector3(0.62, 0.48, 0.04), Vector3.ZERO, Color(0.83, 0.65, 0.25))
	_box(_cert, Vector3(0.52, 0.38, 0.05), Vector3(0, 0, 0.005), Color(0.97, 0.94, 0.85))
	var cert_lbl := Label3D.new()
	cert_lbl.text = "FIRST\nCUSTOMER"
	cert_lbl.font_size = 48
	cert_lbl.pixel_size = 0.002
	cert_lbl.modulate = Color(0.5, 0.38, 0.15)
	cert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cert_lbl.position = Vector3(0, 0.03, 0.04)
	_cert.add_child(cert_lbl)

	# Summit photo (appears after first summit): frame + tiny mountain painting.
	_photo = Node3D.new()
	_photo.position = Vector3(-1.35, 0.12, 0)
	add_child(_photo)
	_box(_photo, Vector3(0.58, 0.44, 0.04), Vector3.ZERO, Color(0.4, 0.28, 0.18))
	_box(_photo, Vector3(0.48, 0.34, 0.05), Vector3(0, 0, 0.005), Color(0.55, 0.72, 0.94))
	# Pixel-peak triangles: three stacked boxes suggesting the mountain + flag.
	_box(_photo, Vector3(0.3, 0.16, 0.055), Vector3(-0.05, -0.06, 0.006), Color(0.45, 0.44, 0.46))
	_box(_photo, Vector3(0.2, 0.2, 0.056), Vector3(-0.05, 0.03, 0.006), Color(0.6, 0.58, 0.6))
	_box(_photo, Vector3(0.1, 0.07, 0.057), Vector3(-0.05, 0.14, 0.006), Color(0.96, 0.97, 0.98))
	_box(_photo, Vector3(0.09, 0.05, 0.058), Vector3(0.0, 0.17, 0.006), Color(0.98, 0.45, 0.35))

func _refresh() -> void:
	if not _board_lbl:
		return
	var lines: Array[String] = []
	if GameState.current_level == 1:
		var f := GameState.flags
		lines = [
			"GOALS",
			"%s Learn a skill" % ("[x]" if f.get("learned_skill", false) else "[ ]"),
			"%s Help Sam" % ("[x]" if f.get("helped_npc", false) else "[ ]"),
			"%s Meet Maya" % ("[x]" if f.get("met_maya", false) else "[ ]"),
			"%s First customer" % ("[x]" if f.get("first_customer", false) else "[ ]"),
		]
		_cert.visible = bool(f.get("first_customer", false))
	else:
		var f2 := GameState.level2_flags
		lines = [
			"GOALS — LV2",
			"%s Specialize" % ("[x]" if f2.get("learned_specialty", false) else "[ ]"),
			"%s Help Alex" % ("[x]" if f2.get("helped_alex", false) else "[ ]"),
			"%s Mentor Leo" % ("[x]" if f2.get("mentored_leo", false) else "[ ]"),
			"%s Retainer" % ("[x]" if f2.get("landed_retainer", false) else "[ ]"),
		]
		_cert.visible = bool(f2.get("landed_retainer", false))
	_board_lbl.text = "\n".join(lines)
	_photo.visible = int(GameState.get_memory("trek", "summits", 0)) > 0
