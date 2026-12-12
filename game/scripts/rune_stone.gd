extends "res://scripts/interactable.gd"

## The Rune Stone: a weathered granite obelisk in the park whose engraved face
## glows with the game's name. Kneeling before it is a small daily ritual —
## a breath, a reminder, +XP and restored energy (once per day). Built entirely
## in code: beveled stone slabs, textured glowing face, rim light, dust motes.

var _face_mat: StandardMaterial3D
var _time := 0.0
var _glow_light: OmniLight3D

func _ready() -> void:
	prompt = "Press E — Kneel at the Rune Stone"
	badge_text = "Rune Stone — ONE MORE DAY"
	badge_visible_distance = 7.0
	super._ready()
	_build_stone()

func _mat(c: Color, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _slab(parent: Node, size: Vector3, pos: Vector3, col: Color, ry: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _mat(col)
	mi.position = pos
	mi.rotation.y = deg_to_rad(ry)
	parent.add_child(mi)
	return mi

func _build_stone() -> void:
	var granite := Color(0.32, 0.33, 0.37)
	var granite_dark := Color(0.24, 0.25, 0.29)

	# Stone collar: two stacked base slabs (the kneeling step).
	_slab(self, Vector3(3.4, 0.22, 2.6), Vector3(0, 0.16, 0.3), granite_dark)
	_slab(self, Vector3(2.9, 0.22, 2.1), Vector3(0, 0.36, 0.25), granite)

	# Main obelisk body: three stacked slabs, slight batter (leans back a touch
	# like the reference), chunky bevel steps.
	_slab(self, Vector3(2.15, 1.5, 0.85), Vector3(0, 1.22, 0), granite)
	_slab(self, Vector3(1.95, 1.2, 0.78), Vector3(0, 2.55, -0.04), granite.lightened(0.04))
	_slab(self, Vector3(1.75, 0.95, 0.7), Vector3(0, 3.6, -0.08), granite.lightened(0.08))
	# Crown cap slab.
	_slab(self, Vector3(1.9, 0.22, 0.82), Vector3(0, 4.18, -0.1), granite_dark)

	# Corner chips: small angled blocks at the base corners (weathered look).
	for sx in [-1.0, 1.0]:
		_slab(self, Vector3(0.5, 0.45, 0.5), Vector3(sx * 1.25, 0.62, 0.42), granite_dark, sx * 24.0)
		_slab(self, Vector3(0.34, 0.3, 0.34), Vector3(sx * 1.05, 0.55, 0.62), granite, sx * -16.0)

	# The engraved glowing face (front, +Z). Albedo granite + emission map so
	# only the glyphs glow; emission energy breathes in _process.
	_face_mat = StandardMaterial3D.new()
	var albedo := load("res://assets/rune_face.png") as Texture2D
	var glow := load("res://assets/rune_face_glow.png") as Texture2D
	if albedo:
		_face_mat.albedo_texture = albedo
	else:
		_face_mat.albedo_color = granite
	if glow:
		_face_mat.emission_enabled = true
		_face_mat.emission_texture = glow
		_face_mat.emission = Color(1.0, 0.78, 0.3)
		_face_mat.emission_energy_multiplier = 1.6
	_face_mat.roughness = 0.92
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.8, 2.6)
	face.mesh = qm
	face.material_override = _face_mat
	face.position = Vector3(0, 2.35, 0.47)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)

	# Rim/glow light washing the stone's front (the reference's cool rim).
	_glow_light = OmniLight3D.new()
	_glow_light.position = Vector3(0, 2.4, 1.7)
	_glow_light.light_color = Color(1.0, 0.82, 0.45)
	_glow_light.light_energy = 1.1
	_glow_light.omni_range = 5.5
	_glow_light.omni_attenuation = 1.1
	_glow_light.shadow_enabled = false
	add_child(_glow_light)

	# Drifting dust motes in the light (CPUParticles, cheap + soft).
	var motes := CPUParticles3D.new()
	motes.amount = 42
	motes.lifetime = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(1.6, 1.8, 0.9)
	motes.direction = Vector3(0.15, 1.0, 0.1)
	motes.initial_velocity_min = 0.05
	motes.initial_velocity_max = 0.22
	motes.gravity = Vector3.ZERO
	motes.scale_amount_min = 0.012
	motes.scale_amount_max = 0.03
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(1.0, 0.88, 0.6, 0.85)
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.5
	mote_mesh.height = 1.0
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	mote_mesh.material = mote_mat
	motes.mesh = mote_mesh
	motes.position = Vector3(0, 2.2, 0.9)
	add_child(motes)

	# Solid collision matching the stone body (interaction via Area3D from base).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.3, 4.4, 1.1)
	shape.shape = box
	shape.position = Vector3(0, 2.2, 0)
	body.add_child(shape)
	add_child(body)

func _process(delta: float) -> void:
	_time += delta
	# The engraving breathes: slow golden pulse, never strobing.
	var pulse := 0.5 + 0.5 * sin(_time * 1.4)
	if _face_mat:
		_face_mat.emission_energy_multiplier = 1.35 + pulse * 0.55
	if _glow_light:
		_glow_light.light_energy = 0.95 + pulse * 0.3

func _kneel_today() -> bool:
	return int(GameState.get_memory("rune_stone", "last_day", -1)) == int(GameState.day)

func _do_interact() -> void:
	if _kneel_today():
		main.start_dialogue({
			"speaker": "Rune Stone",
			"role": "Park Monument",
			"pages": [
				"ONE MORE DAY — the words hum softly in the granite. You've already taken today's breath. The stone keeps the rest for tomorrow."
			]
		})
		return
	GameState.remember("rune_stone", "last_day", int(GameState.day))
	GameState.request_player_emote("Wave")
	spawn_hearts(5)
	spawn_popup("ONE MORE DAY", Color(0.98, 0.83, 0.44))
	GameState.add_xp(15)
	GameState.restore_energy(20)
	AudioManager.play("trust")
	main.start_dialogue({
		"speaker": "Rune Stone",
		"role": "Park Monument",
		"pages": [
			"You kneel in the cool grass. Wind moves through the park. Somewhere below the stone's glow, your heartbeat settles.",
			"ONE MORE DAY. You say it back — quietly, like a promise — and stand up taller. (+15 XP, +20 Energy)"
		]
	})
	_refresh_badge()
