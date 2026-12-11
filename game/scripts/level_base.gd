extends Node3D

## Shared helper base for constructing walkable 3D levels from Kenney GLBs with collisions and zone labels.

func spawn_glb(rel_path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, add_collider_size: Vector3 = Vector3.ZERO, collider_offset: Vector3 = Vector3.ZERO) -> Node3D:
	var full_path := "res://assets/models/" + rel_path
	if not ResourceLoader.exists(full_path):
		push_warning("Missing model: " + full_path)
		return null
	var packed: PackedScene = load(full_path)
	var inst: Node3D = packed.instantiate()
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	add_child(inst)

	if add_collider_size != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.position = pos + collider_offset
		body.rotation_degrees = rot_deg
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = add_collider_size
		shape_node.shape = box
		body.add_child(shape_node)
		add_child(body)
	return inst

func spawn_ground(size_xz: Vector2, color: Color = Color(0.24, 0.38, 0.24)) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.position = Vector3(0, -0.5, 0)
	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(size_xz.x, 1.0, size_xz.y)
	col.shape = bshape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(size_xz.x, 1.0, size_xz.y)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	mesh_inst.mesh = bmesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)
	add_child(body)

func spawn_zone_sign(text: String, pos: Vector3, tint: Color = Color(1.0, 0.92, 0.65)) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.modulate = tint
	add_child(lbl)

func spawn_interactable(script_path: String, node_name: String, pos: Vector3, box_size: Vector3 = Vector3(2.2, 2.0, 2.2), label_height: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.set_script(load(script_path))

	var lbl := Label3D.new()
	lbl.name = "Label3D"
	lbl.position = Vector3(0, label_height, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.outline_size = 8
	lbl.modulate = Color(0.95, 0.97, 1.0)
	root.add_child(lbl)

	var area := Area3D.new()
	area.name = "Area3D"
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	area.add_child(col)
	root.add_child(area)

	add_child(root)
	return root

func spawn_prop_box(pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, roughness: float = 0.85) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot_deg
	add_child(mesh_inst)
	return mesh_inst

func spawn_prop_cylinder(pos: Vector3, radius: float, height: float, color: Color, roughness: float = 0.8) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 10
	mesh_inst.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	add_child(mesh_inst)
	return mesh_inst

func spawn_warm_light(pos: Vector3, energy: float = 0.8, range_val: float = 8.0, color: Color = Color(1.0, 0.88, 0.72)) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_val
	light.shadow_enabled = true
	add_child(light)
	return light

func build_open_room(origin: Vector3, cols: int, rows: int, tile_size: float = 2.4) -> void:
	for ix in range(cols):
		for iz in range(rows):
			spawn_glb("interiors/floorFull.glb", origin + Vector3(ix * tile_size, 0.01, iz * tile_size), Vector3.ZERO, Vector3(tile_size, 1.0, tile_size))
	# Back wall (north, z = origin.z - tile_size)
	for ix in range(cols):
		var wall_model := "interiors/wallWindow.glb" if ix % 2 == 1 else "interiors/wall.glb"
		spawn_glb(wall_model, origin + Vector3(ix * tile_size, 0.0, -tile_size), Vector3.ZERO, Vector3(tile_size, 2.4, 2.4), Vector3(tile_size, 3.0, 0.2), Vector3(tile_size * 0.5, 1.5, 0))
	# Left wall (west, x = origin.x)
	for iz in range(rows):
		spawn_glb("interiors/wall.glb", origin + Vector3(0.0, 0.0, iz * tile_size), Vector3(0, -90, 0), Vector3(tile_size, 2.4, 2.4), Vector3(0.2, 3.0, tile_size), Vector3(0, 1.5, -tile_size * 0.5))
	# Right wall (east, x = origin.x + cols * tile_size) with open doorway on front-most segment
	for iz in range(rows):
		var right_model := "interiors/wallDoorwayWide.glb" if iz == rows - 1 else "interiors/wallWindow.glb"
		var col_sz := Vector3.ZERO if iz == rows - 1 else Vector3(0.2, 3.0, tile_size)
		spawn_glb(right_model, origin + Vector3(cols * tile_size, 0.0, iz * tile_size), Vector3(0, -90, 0), Vector3(tile_size, 2.4, 2.4), col_sz, Vector3(0, 1.5, -tile_size * 0.5))
