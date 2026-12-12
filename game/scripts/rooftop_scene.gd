extends "res://scripts/level_base.gd"

## Apex Tower Rooftop Terrace (single accessible rooftop in the game).
## Sits at Y = 26.0 surrounded by a full 360-degree downtown skyscraper skyline and drifting clouds.

const ROOF_Y := 26.0
const DECK_HALF := 9.0

var _clouds: Array[MeshInstance3D] = []
var _cloud_speeds: Array[float] = []

func _ready() -> void:
	_build_rooftop_deck()
	_build_safety_railings()
	_build_elevator_penthouse()
	_build_terrace_lounge_and_props()
	_build_panoramic_overlook()
	_build_surrounding_skyline()
	_build_sky_clouds()

func _build_rooftop_deck() -> void:
	# Main concrete roof slab (collision_layer = 1 so SpringArm3D and Player both ground cleanly)
	var deck := spawn_prop_box(Vector3(0.0, ROOF_Y - 0.6, 0.0), Vector3(18.0, 1.2, 18.0), Color(0.54, 0.56, 0.60), Vector3.ZERO, 0.88)
	deck.name = "RoofDeck"
	add_box_collider(AABB(Vector3(-DECK_HALF, ROOF_Y - 1.2, -DECK_HALF), Vector3(18.0, 1.2, 18.0)), 1)

	# Warm cedar terrace inlay on the south-west lounge & overlook zone
	spawn_prop_box(Vector3(0.5, ROOF_Y + 0.02, 2.2), Vector3(13.0, 0.05, 10.5), Color(0.46, 0.31, 0.20), Vector3.ZERO, 0.78)
	# Glowing recessed perimeter strips along walkway
	spawn_prop_box(Vector3(0.0, ROOF_Y + 0.03, 7.6), Vector3(16.2, 0.04, 0.14), Color(1.0, 0.86, 0.56), Vector3.ZERO, 0.3, 0.85)
	spawn_prop_box(Vector3(7.6, ROOF_Y + 0.03, 0.0), Vector3(0.14, 0.04, 15.2), Color(0.65, 0.88, 1.0), Vector3.ZERO, 0.3, 0.6)

func _build_safety_railings() -> void:
	var rail_col := Color(0.18, 0.21, 0.25)
	var glass_col := Color(0.58, 0.76, 0.88)
	var e := DECK_HALF - 0.2
	# Curb bases around perimeter
	spawn_prop_box(Vector3(0.0, ROOF_Y + 0.12, -e), Vector3(17.8, 0.24, 0.28), Color(0.32, 0.34, 0.38))
	spawn_prop_box(Vector3(0.0, ROOF_Y + 0.12, e), Vector3(17.8, 0.24, 0.28), Color(0.32, 0.34, 0.38))
	spawn_prop_box(Vector3(-e, ROOF_Y + 0.12, 0.0), Vector3(0.28, 0.24, 17.8), Color(0.32, 0.34, 0.38))
	spawn_prop_box(Vector3(e, ROOF_Y + 0.12, 0.0), Vector3(0.28, 0.24, 17.8), Color(0.32, 0.34, 0.38))

	# Handrails + glass balustrade + collision boundaries (INTERIOR_LAYER keeps camera boom smooth)
	for side in [-1.0, 1.0]:
		# North/South rails
		spawn_prop_box(Vector3(0.0, ROOF_Y + 1.18, side * e), Vector3(17.6, 0.08, 0.10), rail_col, Vector3.ZERO, 0.35)
		spawn_prop_box(Vector3(0.0, ROOF_Y + 0.68, side * e), Vector3(17.4, 0.78, 0.04), glass_col, Vector3.ZERO, 0.15)
		add_box_collider(AABB(Vector3(-DECK_HALF, ROOF_Y, side * e - 0.18), Vector3(18.0, 2.2, 0.36)), INTERIOR_LAYER)
		# East/West rails
		spawn_prop_box(Vector3(side * e, ROOF_Y + 1.18, 0.0), Vector3(0.10, 0.08, 17.6), rail_col, Vector3.ZERO, 0.35)
		spawn_prop_box(Vector3(side * e, ROOF_Y + 0.68, 0.0), Vector3(0.04, 0.78, 17.4), glass_col, Vector3.ZERO, 0.15)
		add_box_collider(AABB(Vector3(side * e - 0.18, ROOF_Y, -DECK_HALF), Vector3(0.36, 2.2, 18.0)), INTERIOR_LAYER)

		# Corner and mid posts
		for p in [-8.8, -4.4, 0.0, 4.4, 8.8]:
			spawn_prop_box(Vector3(p, ROOF_Y + 0.62, side * e), Vector3(0.11, 1.22, 0.11), rail_col, Vector3.ZERO, 0.4)
			spawn_prop_box(Vector3(side * e, ROOF_Y + 0.62, p), Vector3(0.11, 1.22, 0.11), rail_col, Vector3.ZERO, 0.4)

func _build_elevator_penthouse() -> void:
	# Architectural rooftop stairwell & elevator core on North-West side
	var px := -5.8
	var pz := -5.6
	spawn_prop_box(Vector3(px, ROOF_Y + 1.9, pz), Vector3(4.6, 3.8, 4.2), Color(0.24, 0.27, 0.32), Vector3.ZERO, 0.65)
	spawn_prop_box(Vector3(px, ROOF_Y + 3.9, pz), Vector3(5.0, 0.25, 4.6), Color(0.16, 0.18, 0.22), Vector3.ZERO, 0.5)
	add_box_collider(AABB(Vector3(px - 2.35, ROOF_Y, pz - 2.15), Vector3(4.7, 4.0, 4.3)), 1)

	# Glowing elevator door on south face
	spawn_prop_box(Vector3(px, ROOF_Y + 1.25, pz + 2.12), Vector3(1.5, 2.5, 0.08), Color(0.72, 0.80, 0.88), Vector3.ZERO, 0.28)
	spawn_prop_box(Vector3(px + 0.95, ROOF_Y + 1.35, pz + 2.15), Vector3(0.14, 0.32, 0.06), Color(0.45, 0.95, 0.68), Vector3.ZERO, 0.2, 1.4)
	spawn_sign("ELEVATOR / FLOORS", Vector3(px, ROOF_Y + 3.05, pz + 2.18), 0.0, Color(0.85, 0.95, 1.0))

	var elev := spawn_interactable("res://scripts/elevator_door.gd", "ElevatorDoor", Vector3(px, ROOF_Y + 0.8, pz + 3.1), Vector3(2.8, 2.4, 2.4), 1.9)
	elev.call("configure", "apex_tower", "Rooftop Elevator")

func _build_terrace_lounge_and_props() -> void:
	# Pergola frame on West side
	var gx := -5.2
	var gz := 2.4
	for cx in [gx - 2.2, gx + 2.2]:
		for cz in [gz - 2.4, gz + 2.4]:
			spawn_prop_box(Vector3(cx, ROOF_Y + 1.45, cz), Vector3(0.16, 2.9, 0.16), Color(0.28, 0.20, 0.14))
	for bi in 6:
		var bz := gz - 2.3 + float(bi) * 0.92
		spawn_prop_box(Vector3(gx, ROOF_Y + 2.9, bz), Vector3(4.8, 0.10, 0.14), Color(0.36, 0.25, 0.16))
	# Warm overhead lights under pergola
	for lx in [gx - 1.2, gx + 1.2]:
		spawn_prop_cylinder(Vector3(lx, ROOF_Y + 2.74, gz), 0.12, 0.12, Color(1.0, 0.92, 0.68), 0.2, 10, Vector3.ZERO, 2.2)
		var lgt := OmniLight3D.new()
		lgt.position = Vector3(lx, ROOF_Y + 2.55, gz)
		lgt.light_color = Color(1.0, 0.86, 0.64)
		lgt.light_energy = 1.6
		lgt.omni_range = 8.5
		add_child(lgt)

	# Furniture lounge under pergola
	place("furniture/loungeSofa.glb", Vector3(gx, ROOF_Y, gz - 1.2), 0.0, FURNITURE_SCALE, true)
	place("furniture/tableCoffeeGlassSquare.glb", Vector3(gx, ROOF_Y, gz + 0.35), 0.0, FURNITURE_SCALE, true)
	place("furniture/loungeDesignChair.glb", Vector3(gx + 1.7, ROOF_Y, gz + 0.8), -125.0, FURNITURE_SCALE, true)
	place("furniture/tableRound.glb", Vector3(3.8, ROOF_Y, -3.5), 0.0, FURNITURE_SCALE, true)
	place("furniture/chairModernCushion.glb", Vector3(2.9, ROOF_Y, -3.5), 90.0, FURNITURE_SCALE, true)
	place("furniture/chairModernCushion.glb", Vector3(4.7, ROOF_Y, -3.5), -90.0, FURNITURE_SCALE, true)
	place("buildings/detail-parasol-a.glb", Vector3(3.8, ROOF_Y, -3.5), 0.0, 2.4, false)

	# Rooftop planters & shrubs
	for p in [Vector3(-8.0, ROOF_Y, 7.6), Vector3(-2.6, ROOF_Y, 7.8), Vector3(7.6, ROOF_Y, 7.6), Vector3(7.6, ROOF_Y, -1.5)]:
		spawn_prop_box(p + Vector3(0, 0.28, 0), Vector3(0.95, 0.56, 0.95), Color(0.32, 0.34, 0.37))
		place("urban/tree-shrub.glb", p + Vector3(0, 0.52, 0), 0.0, 1.9, false)

	# Mechanical HVAC units on NE service corner
	spawn_prop_box(Vector3(5.6, ROOF_Y + 0.65, -6.4), Vector3(2.2, 1.3, 1.6), Color(0.42, 0.45, 0.49), Vector3.ZERO, 0.55)
	spawn_prop_cylinder(Vector3(5.2, ROOF_Y + 1.32, -6.4), 0.42, 0.14, Color(0.20, 0.22, 0.26), 0.4, 12)
	spawn_prop_cylinder(Vector3(6.1, ROOF_Y + 1.32, -6.4), 0.42, 0.14, Color(0.20, 0.22, 0.26), 0.4, 12)
	add_box_collider(AABB(Vector3(4.4, ROOF_Y, -7.2), Vector3(2.4, 1.4, 1.6)), 1)

	# Bench facing east view
	place("urban/detail-bench.glb", Vector3(6.8, ROOF_Y, 3.2), -90.0, 2.1, true)

func _build_panoramic_overlook() -> void:
	# Panoramic platform along the south skyline railing
	var ox := 1.8
	var oz := 7.0
	spawn_prop_box(Vector3(ox, ROOF_Y + 0.10, oz), Vector3(3.6, 0.20, 2.2), Color(0.34, 0.23, 0.15), Vector3.ZERO, 0.72)
	# Stylized brass viewing binocular / telescope stand near south railing
	spawn_prop_cylinder(Vector3(ox, ROOF_Y + 0.72, oz + 1.15), 0.07, 1.18, Color(0.24, 0.26, 0.30), 0.35, 10)
	spawn_prop_box(Vector3(ox, ROOF_Y + 1.32, oz + 1.24), Vector3(0.22, 0.14, 0.46), Color(0.84, 0.68, 0.30), Vector3(-12.0, 0.0, 0.0), 0.25)
	spawn_sign("SKYLINE OVERLOOK", Vector3(ox + 2.45, ROOF_Y + 0.95, oz - 0.4), 160.0, Color(1.0, 0.90, 0.56))

	spawn_interactable("res://scripts/panorama_point.gd", "PanoramaPoint", Vector3(ox, ROOF_Y + 0.85, oz), Vector3(3.2, 2.2, 2.4), 2.1)

func _build_surrounding_skyline() -> void:
	# Distant downtown ground silhouette so looking straight down sees urban depth
	spawn_prop_box(Vector3(0.0, -0.5, 0.0), Vector3(220.0, 1.0, 220.0), Color(0.18, 0.20, 0.24), Vector3.ZERO, 0.95)
	var models := [
		"buildings/building-skyscraper-a.glb",
		"buildings/building-skyscraper-b.glb",
		"buildings/building-skyscraper-c.glb",
		"buildings/building-skyscraper-d.glb",
		"buildings/building-skyscraper-e.glb",
		"buildings/building-m.glb",
		"buildings/building-j.glb",
	]
	# Deterministic 360-degree tower ring surrounding Apex Tower rooftop
	for i in 18:
		var ang := float(i) * (TAU / 18.0) + 0.18
		var dist := 28.0 + float((i * 11) % 34)
		var sx := cos(ang) * dist
		var sz := sin(ang) * dist
		var m_path: String = models[i % models.size()]
		var scl := 4.8 + float((i * 7) % 5) * 0.85
		var inst := place(m_path, Vector3(sx, 0.0, sz), rad_to_deg(-ang), scl, false)
		if inst:
			# Subtle rooftop aviation beacons on taller towers
			if i % 3 == 0:
				spawn_prop_cylinder(Vector3(sx, scl * 5.2, sz), 0.32, 0.32, Color(1.0, 0.36, 0.28), 0.2, 8, Vector3.ZERO, 2.2)

func _build_sky_clouds() -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.98, 0.96, 0.94, 0.88)
	cloud_mat.roughness = 1.0
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 12:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(10.0 + float(i % 4) * 4.0, 1.6 + float(i % 2) * 0.8, 5.5 + float(i % 3) * 2.5)
		m.mesh = box
		m.material_override = cloud_mat
		var ang := float(i) * (TAU / 12.0)
		m.position = Vector3(cos(ang) * (46.0 + float(i % 3) * 14.0), 58.0 + float(i % 4) * 3.5, sin(ang) * (46.0 + float(i % 3) * 14.0))
		add_child(m)
		_clouds.append(m)
		_cloud_speeds.append(0.55 + float(i % 3) * 0.25)

func _process(delta: float) -> void:
	for i in _clouds.size():
		var c := _clouds[i]
		if is_instance_valid(c):
			c.position.x += _cloud_speeds[i] * delta
			if c.position.x > 85.0:
				c.position.x = -85.0
