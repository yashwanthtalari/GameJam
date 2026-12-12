extends Node3D

## Shared helper base for constructing walkable 3D levels from Kenney GLBs with collisions and zone labels.

## Collision layer for interior walls and furniture: the player collides with it, the camera boom does not,
## so diorama-style rooms stay fully visible from outside instead of the camera snapping in on every wall.
const INTERIOR_LAYER := 2

## Kenney furniture/interior kit units -> metres (desk top lands at ~0.8 m, like the player capsule expects).
const FURNITURE_SCALE := 2.1

static var _wood_floor_texture: ImageTexture
static var _screen_texture: ImageTexture
static var _grass_textures: Dictionary = {}
static var _paving_textures: Dictionary = {}


# ---------------------------------------------------------------- models

## Spawns a Kenney GLB facing -Z (rotate with rot_y), optionally tinting named materials,
## adding glowing materials, and fitting a box collider to the model's real bounds.
## `stretch` overrides uniform scaling (used for 1-unit wall pieces scaled to a room tile).
func place(rel_path: String, pos: Vector3, rot_y: float = 0.0, scl: float = FURNITURE_SCALE, collide := false, tint: Dictionary = {}, glow: Dictionary = {}, stretch: Vector3 = Vector3.ZERO, interior := true) -> Node3D:
	var full_path := "res://assets/models/" + rel_path
	if not ResourceLoader.exists(full_path):
		push_warning("Missing model: " + full_path)
		return null
	var inst: Node3D = (load(full_path) as PackedScene).instantiate()
	inst.position = pos
	inst.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	inst.scale = Vector3.ONE * scl if stretch == Vector3.ZERO else stretch
	add_child(inst)
	if not tint.is_empty() or not glow.is_empty():
		tint_model(inst, tint, glow)
	if collide:
		add_box_collider(world_aabb(inst), INTERIOR_LAYER if interior else 1)
	return inst


## Re-colours / lights up surfaces by Kenney material name (wood, carpet, _defaultMat, lamp, ...).
## Each instance gets its own material copies, so other rooms keep their palette.
func tint_model(node: Node, tint: Dictionary, glow: Dictionary = {}, glow_energy: float = 1.6) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(i)
			if src == null:
				continue # surfaces without a material keep the mesh default
			if not (src is BaseMaterial3D):
				continue
			var key := src.resource_name
			if not (tint.has(key) or glow.has(key)):
				continue
			var mat: BaseMaterial3D = src.duplicate()
			if tint.has(key):
				mat.albedo_color = tint[key]
			if glow.has(key):
				mat.emission_enabled = true
				mat.emission = glow[key]
				mat.emission_energy_multiplier = glow_energy
			mi.set_surface_override_material(i, mat)
	for c in node.get_children():
		tint_model(c, tint, glow, glow_energy)


## Merged bounds of every mesh under node, in this level's local space (node must be inside the tree).
func world_aabb(node: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var ab: AABB = (n as Node3D).global_transform * (n as MeshInstance3D).mesh.get_aabb()
			if first:
				out = ab
				first = false
			else:
				out = out.merge(ab)
		for c in n.get_children():
			stack.append(c)
	return global_transform.affine_inverse() * out


func add_box_collider(aabb: AABB, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = aabb.get_center()
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size
	shape_node.shape = box
	body.add_child(shape_node)
	add_child(body)
	return body


## Simple hand-sized collider for things built from primitives.
func add_collider(center: Vector3, size: Vector3, layer: int = 1, rot_y: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = center
	body.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	add_child(body)


# ---------------------------------------------------------------- ground / roads

func spawn_ground(size_xz: Vector2, color: Color = Color(0.24, 0.38, 0.24)) -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.position = Vector3(0, -0.5, 0)
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(size_xz.x, 1.0, size_xz.y)
	col.shape = bshape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(size_xz.x, 1.0, size_xz.y)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ground_texture(color)
	mat.uv1_scale = Vector3(size_xz.x / 6.0, size_xz.y / 6.0, 1.0)
	mat.roughness = 0.94
	mesh_inst.mesh = bmesh
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)
	add_child(body)

## Snaps a placed Node3D vertically so its lowest mesh vertex sits cleanly on target_y.
func snap_to_y(node: Node3D, target_y: float = 0.0) -> void:
	var ab := world_aabb(node)
	node.position.y += target_y - ab.position.y

## Spawns a vehicle GLB snapped cleanly to ground level with a box collider.
func add_vehicle(model: String, pos: Vector3, rot_y: float = 0.0, scl: float = 1.28) -> Node3D:
	var inst := place("vehicles/" + model + ".glb", pos, rot_y, scl, false, {}, {}, Vector3.ZERO, false)
	if inst:
		snap_to_y(inst, pos.y)
		add_box_collider(world_aabb(inst), 1)
	return inst

## Spawns a nature GLB (tree, bush, flower, rock) snapped cleanly to ground level.
func add_nature(model: String, pos: Vector3, rot_y: float = 0.0, scl: float = 2.0, collide: bool = false) -> Node3D:
	var inst := place("nature/" + model + ".glb", pos, rot_y, scl, false, {}, {}, Vector3.ZERO, false)
	if inst:
		snap_to_y(inst, pos.y)
		if collide:
			add_collider(Vector3(pos.x, pos.y + 1.2, pos.z), Vector3(0.45, 2.4, 0.45), 1)
	return inst

## Spawns a food/drink prop snapped cleanly onto a table or counter surface.
func add_food(model: String, pos: Vector3, rot_y: float = 0.0, scl: float = 0.7) -> Node3D:
	var inst := place("food/" + model + ".glb", pos, rot_y, scl, false)
	if inst:
		snap_to_y(inst, pos.y)
	return inst

## Spawns a paved sidewalk strip with textured concrete finish.
func spawn_sidewalk(center: Vector3, size_xz: Vector2, color: Color = Color(0.7, 0.71, 0.73)) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size_xz.x, 0.04, size_xz.y)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = paving_texture(color)
	mat.uv1_scale = Vector3(size_xz.x / 2.5, size_xz.y / 2.5, 1.0)
	mat.roughness = 0.88
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = Vector3(center.x, 0.02, center.z)
	add_child(mesh_inst)

## Surrounds the playable ground with an extended horizon apron, treeline, distant buildings, and invisible bounds.
func build_map_perimeter(half_w: float, half_d: float, is_downtown: bool = false) -> void:
	# Extended horizon plane so camera never sees a floating island cutoff
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(half_w * 4.5, half_d * 4.5)
	apron.mesh = pm
	apron.material_override = flat_material(Color(0.22, 0.25, 0.27) if is_downtown else Color(0.24, 0.38, 0.24), 0.98)
	apron.position = Vector3(0.0, -0.04, 0.0)
	add_child(apron)

	# Soft invisible play-area bounds
	add_collider(Vector3(0.0, 2.0, -half_d - 0.5), Vector3(half_w * 2.0 + 2.0, 4.0, 1.0), 1)
	add_collider(Vector3(0.0, 2.0, half_d + 0.5), Vector3(half_w * 2.0 + 2.0, 4.0, 1.0), 1)
	add_collider(Vector3(-half_w - 0.5, 2.0, 0.0), Vector3(1.0, 4.0, half_d * 2.0 + 2.0), 1)
	add_collider(Vector3(half_w + 0.5, 2.0, 0.0), Vector3(1.0, 4.0, half_d * 2.0 + 2.0), 1)

	var tree_models: Array[String] = ["tree_detailed", "tree_oak", "tree_detailed_fall"]
	var low_bldgs: Array[String] = ["low-detail-building-a", "low-detail-building-b", "low-detail-building-c", "low-detail-building-e", "low-detail-building-g", "low-detail-building-j", "low-detail-building-wide-a"]
	var idx := 0
	var x := -half_w + 1.0
	while x <= half_w - 1.0:
		if absf(x - 6.0) > 4.0: # keep north-south road end open visually
			add_nature(tree_models[idx % tree_models.size()], Vector3(x, 0.0, -half_d - 1.5), float((idx * 47) % 360), 3.6 + float(idx % 3) * 0.4)
			add_nature(tree_models[(idx + 1) % tree_models.size()], Vector3(x, 0.0, half_d + 1.5), float((idx * 61) % 360), 3.6 + float((idx + 1) % 3) * 0.4)
		if is_downtown or (idx % 2 == 0):
			var b_n: String = low_bldgs[idx % low_bldgs.size()]
			place("buildings/" + b_n + ".glb", Vector3(x, 0.0, -half_d - 6.5), 0.0, 6.2 if is_downtown else 4.8, false, {}, {}, Vector3.ZERO, false)
			var b_s: String = low_bldgs[(idx + 3) % low_bldgs.size()]
			place("buildings/" + b_s + ".glb", Vector3(x, 0.0, half_d + 7.5), 180.0, 5.8 if is_downtown else 4.6, false, {}, {}, Vector3.ZERO, false)
		idx += 1
		x += 6.5

	var z := -half_d + 3.0
	while z <= half_d - 3.0:
		if absf(z) > 4.2: # keep east-west street ends open visually
			add_nature(tree_models[idx % tree_models.size()], Vector3(-half_w - 1.5, 0.0, z), float((idx * 53) % 360), 3.6 + float(idx % 2) * 0.5)
			add_nature(tree_models[(idx + 2) % tree_models.size()], Vector3(half_w + 1.5, 0.0, z), float((idx * 37) % 360), 3.6 + float(idx % 2) * 0.5)
			if is_downtown or (idx % 2 == 1):
				var b_w: String = low_bldgs[(idx + 1) % low_bldgs.size()]
				place("buildings/" + b_w + ".glb", Vector3(-half_w - 7.0, 0.0, z), 90.0, 5.8 if is_downtown else 4.6, false, {}, {}, Vector3.ZERO, false)
				var b_e: String = low_bldgs[(idx + 4) % low_bldgs.size()]
				place("buildings/" + b_e + ".glb", Vector3(half_w + 7.0, 0.0, z), -90.0, 5.8 if is_downtown else 4.6, false, {}, {}, Vector3.ZERO, false)
		idx += 1
		z += 6.5


## Road tile (6 m squares) centred on pos.
func spawn_road(model: String, pos: Vector3, rot_y: float = 0.0) -> Node3D:
	return place("roads/" + model + ".glb", Vector3(pos.x, 0.01, pos.z), rot_y, 0.0, false, {}, {}, Vector3(6, 6, 6), false)


# ---------------------------------------------------------------- signs

## Zone sign on a dark plate. Faces +Z before rot_y.
func spawn_sign(text: String, pos: Vector3, rot_y: float, tint: Color = Color(1.0, 0.92, 0.65)) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	add_child(root)

	var plate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(text.length() * 0.19 + 0.5, 0.56, 0.08)
	plate.mesh = box
	plate.material_override = flat_material(Color(0.15, 0.13, 0.11), 0.6)
	root.add_child(plate)

	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 56
	lbl.pixel_size = 0.0033
	lbl.outline_size = 0
	lbl.modulate = tint
	lbl.position = Vector3(0.0, 0.0, 0.05)
	root.add_child(lbl)


## Kept for callers that only know a position: sign facing south (+Z).
func spawn_zone_sign(text: String, pos: Vector3, tint: Color = Color(1.0, 0.92, 0.65)) -> void:
	spawn_sign(text, pos, 0.0, tint)


# ---------------------------------------------------------------- interactables

func spawn_interactable(script_path: String, node_name: String, pos: Vector3, box_size: Vector3 = Vector3(2.2, 2.0, 2.2), label_height: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.set_script(load(script_path))

	var lbl := Label3D.new()
	lbl.name = "Label3D"
	lbl.position = Vector3(0, label_height, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.pixel_size = 0.004
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.05, 0.07, 0.1, 0.95)
	lbl.outline_render_priority = 1
	lbl.modulate = Color(0.98, 0.96, 0.9)
	lbl.no_depth_test = true
	lbl.render_priority = 2
	root.add_child(lbl)

	var area := Area3D.new()
	area.name = "Area3D"
	area.collision_layer = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	area.add_child(col)
	root.add_child(area)

	add_child(root)
	return root


# ---------------------------------------------------------------- primitives

func spawn_prop_box(pos: Vector3, size: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, roughness: float = 0.85, emissive: float = 0.0) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = flat_material(color, roughness, emissive)
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot_deg
	add_child(mesh_inst)
	return mesh_inst


func spawn_prop_cylinder(pos: Vector3, radius: float, height: float, color: Color, roughness: float = 0.8, segments: int = 10, rot_deg: Vector3 = Vector3.ZERO, emissive: float = 0.0) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = segments
	mesh_inst.mesh = cyl
	mesh_inst.material_override = flat_material(color, roughness, emissive)
	mesh_inst.position = pos
	mesh_inst.rotation_degrees = rot_deg
	add_child(mesh_inst)
	return mesh_inst


func flat_material(color: Color, roughness: float = 0.85, emissive: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if emissive > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emissive
	return mat


func spawn_warm_light(pos: Vector3, energy: float = 0.8, range_val: float = 8.0, color: Color = Color(1.0, 0.88, 0.72), shadows: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = range_val
	light.shadow_enabled = shadows
	add_child(light)
	return light


# ---------------------------------------------------------------- textures

static func ground_texture(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _grass_textures.has(key):
		return _grass_textures[key]
	# 512² painterly grass: soft large-scale patches + fine blade speckle + sparse
	# dirt flecks. Tileable by construction (all features are periodic/wrapped).
	var size := 512
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42019
	var dirt := base.darkened(0.35).lerp(Color(0.45, 0.38, 0.28, 1.0), 0.4)
	for y in size:
		for x in size:
			var patch := sin(x * 0.045 + sin(y * 0.03) * 2.0) * cos(y * 0.04 + sin(x * 0.025) * 1.7)
			var blade := rng.randf_range(-0.055, 0.055)
			var fleck := rng.randf() < 0.004
			var r := base.r + patch * 0.03 + blade
			var g := base.g + patch * 0.045 + blade * 1.15
			var b := base.b + patch * 0.02 + blade * 0.8
			if fleck:
				var dc := dirt.lerp(base, rng.randf_range(0.25, 0.6))
				r = dc.r
				g = dc.g
				b = dc.b
			img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_grass_textures[key] = tex
	return tex

static func paving_texture(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _paving_textures.has(key):
		return _paving_textures[key]
	# 512² concrete pavers: beveled tile edges (light top-left / dark bottom-right),
	# recessed grout seams, per-tile tint variation, and fine aggregate speckle.
	var size := 512
	var tile := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88421
	# Stable per-tile tint so slabs differ subtly like real paving.
	var tile_tints: Dictionary = {}
	for ty in size / tile:
		for tx in size / tile:
			tile_tints[Vector2i(tx, ty)] = rng.randf_range(0.92, 1.06)
	for y in size:
		for x in size:
			var lx := x % tile
			var ly := y % tile
			var edge := 3
			var shade := float(tile_tints.get(Vector2i(x / tile, y / tile), 1.0))
			# Soft inner shadow near seams + bevel highlight just inside the edge.
			if lx < edge or ly < edge or lx >= tile - edge or ly >= tile - edge:
				shade *= 0.72
			elif lx == edge or ly == edge:
				shade *= 1.12
			elif lx == tile - edge - 1 or ly == tile - edge - 1:
				shade *= 0.9
			shade += rng.randf_range(-0.025, 0.025)
			img.set_pixel(x, y, Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0)))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_paving_textures[key] = tex
	return tex

## Warm plank floor texture, tinted per room. Cached after first use.
static func wood_floor_texture(base: Color) -> ImageTexture:
	if _wood_floor_texture != null:
		return _wood_floor_texture
	# 512² planks: long grain streaks, per-plank tone shifts, staggered butt joints,
	# dark seams, and a few soft knots — painterly but still clean/cartoonish.
	var size := 512
	var plank_h := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260411
	var rows := size / plank_h
	var row_shade: Array[float] = []
	var seam_x: Array[int] = []
	for r in rows:
		row_shade.append(rng.randf_range(-0.08, 0.08))
		seam_x.append(int((r % 2) * 128 + rng.randf_range(-40.0, 40.0)))
	# Knot centers (kept inside planks, sparse so floors read clean, not busy).
	var knots: Array[Vector2] = []
	for k in 7:
		knots.append(Vector2(rng.randf_range(30.0, size - 30.0), rng.randf_range(18.0, size - 18.0)))
	for y in size:
		var row := y / plank_h
		var ly := y % plank_h
		for x in size:
			var shade: float = 1.0 + row_shade[row]
			# Long grain: slow wave along x, finer ripple across y.
			shade += sin(x * 0.045 + row * 7.0 + sin(y * 0.22) * 0.9) * 0.045
			shade += sin(y * 0.9 + row * 3.1) * 0.02
			# Butt joints + plank seams darken.
			var joint := seam_x[row] % size
			var jdx := mini(absi(x - joint), size - absi(x - joint))
			if ly < 3 or ly >= plank_h - 2 or jdx < 2:
				shade *= 0.62
			elif ly == 3:
				shade *= 1.08
			# Knots: concentric soft rings.
			for kp in knots:
				var kd := Vector2(x, y).distance_to(kp)
				if kd < 14.0:
					shade *= 0.82 + kd * 0.012
			img.set_pixel(x, y, Color(clampf(base.r * shade, 0.0, 1.0), clampf(base.g * shade, 0.0, 1.0), clampf(base.b * shade, 0.0, 1.0)))
	img.generate_mipmaps()
	_wood_floor_texture = ImageTexture.create_from_image(img)
	return _wood_floor_texture


## "Space wallpaper" shown on monitors, like a developer's desktop.
static func screen_texture() -> ImageTexture:
	if _screen_texture != null:
		return _screen_texture
	var w := 160
	var h := 90
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for y in h:
		for x in w:
			var t := float(y) / float(h)
			var c := Color(0.05, 0.11, 0.3).lerp(Color(0.16, 0.52, 0.86), t)
			var nebula := sin(x * 0.07 + 1.3) * cos(y * 0.09 - 0.4)
			if nebula > 0.55:
				c = c.lerp(Color(0.95, 0.45, 0.75), (nebula - 0.55) * 0.5)
			if Vector2(x - 118, y - 56).length() < 17.0:
				var d := Vector2(x - 118, y - 56).length() / 17.0
				c = Color(1.0, 0.62, 0.38).lerp(Color(0.75, 0.25, 0.45), d)
			img.set_pixel(x, y, c)
	for i in 110:
		var b := rng.randf_range(0.5, 1.0)
		img.set_pixel(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1), Color(b, b, b * 0.9))
	img.generate_mipmaps()
	_screen_texture = ImageTexture.create_from_image(img)
	return _screen_texture


# ---------------------------------------------------------------- rooms

## Three-walled diorama room. (x0, z0) is the inside corner of the back (north) wall;
## the room extends +x and +z and is open on the south side so the camera can look in.
## door_col is the back-wall tile holding the front door, or -1 for none.
func build_room(x0: float, z0: float, cols: int, rows: int, tile: float = 2.4, door_col: int = -1, palette: Dictionary = {}) -> void:
	var h := 1.29 * tile
	var wall_tint := {
		"_defaultMat": palette.get("wall", Color(0.93, 0.89, 0.82)),
		"wood": palette.get("trim", Color(0.42, 0.28, 0.19)),
		"metalDark": Color(0.35, 0.36, 0.4),
	}
	var x1 := x0 + cols * tile
	var stretch := Vector3(tile, tile, tile)

	# Back (north) wall
	for ix in cols:
		var model := "interiors/wallDoorwayWide.glb" if ix == door_col else ("interiors/wallWindow.glb" if ix % 2 == 1 else "interiors/wall.glb")
		place(model, Vector3(x0 + ix * tile, 0.0, z0), 0.0, 0.0, false, wall_tint, {}, stretch)
		var cx := x0 + (ix + 0.5) * tile
		if ix == door_col:
			# Doorway opening is 0.49 units wide; block only the wall either side of it.
			var side := (tile - 0.49 * tile) * 0.5
			add_collider(Vector3(cx - tile * 0.5 + side * 0.5, h * 0.5, z0 - 0.06), Vector3(side, h, 0.24), INTERIOR_LAYER)
			add_collider(Vector3(cx + tile * 0.5 - side * 0.5, h * 0.5, z0 - 0.06), Vector3(side, h, 0.24), INTERIOR_LAYER)
		else:
			add_collider(Vector3(cx, h * 0.5, z0 - 0.06), Vector3(tile, h, 0.24), INTERIOR_LAYER)

	# West wall (window frames face into the room)
	for iz in rows:
		var model := "interiors/wallWindow.glb" if iz == rows - 1 else "interiors/wall.glb"
		place(model, Vector3(x0 + 0.12, 0.0, z0 + (iz + 1) * tile), 90.0, 0.0, false, wall_tint, {}, stretch)
		add_collider(Vector3(x0 + 0.06, h * 0.5, z0 + (iz + 0.5) * tile), Vector3(0.24, h, tile), INTERIOR_LAYER)

	# East wall
	for iz in rows:
		var model := "interiors/wallWindow.glb" if iz == rows - 1 else "interiors/wall.glb"
		place(model, Vector3(x1 - 0.12, 0.0, z0 + iz * tile), -90.0, 0.0, false, wall_tint, {}, stretch)
		add_collider(Vector3(x1 - 0.06, h * 0.5, z0 + (iz + 0.5) * tile), Vector3(0.24, h, tile), INTERIOR_LAYER)


## Wood-plank floor covering the room rectangle (x0..x0+w, z0..z0+d).
func build_wood_floor(x0: float, z0: float, w: float, d: float, base: Color) -> void:
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(w, d)
	mesh_inst.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = wood_floor_texture(base)
	mat.uv1_scale = Vector3(w / 2.4, d / 2.4, 1.0)
	mat.roughness = 0.72
	mesh_inst.material_override = mat
	mesh_inst.position = Vector3(x0 + w * 0.5, 0.035, z0 + d * 0.5)
	add_child(mesh_inst)
	# Skirt board along the open south edge so the floor reads as a slab, not a decal.
	spawn_prop_box(Vector3(x0 + w * 0.5, 0.02, z0 + d + 0.07), Vector3(w + 0.3, 0.09, 0.14), base.darkened(0.5))


# ---------------------------------------------------------------- room decor

## Table or floor lamp with a warm omni light.
func add_lamp(pos: Vector3, floor_lamp: bool = false, color: Color = Color(1.0, 0.8, 0.55), energy: float = 1.1, scl: float = FURNITURE_SCALE) -> Node3D:
	var model := "props/lampRoundFloor.glb" if floor_lamp else "props/lampRoundTable.glb"
	var lamp := place(model, pos, 0.0, scl, false, {"metal": Color(0.3, 0.27, 0.24)}, {"lamp": color}, Vector3(2.2, 2.2, 2.2))
	var shade_y := (0.74 if floor_lamp else 0.25) * scl
	spawn_warm_light(pos + Vector3(0.0, shade_y, -0.08), energy, 5.5 if floor_lamp else 4.0, Color(1.0, 0.82, 0.6))
	return lamp


## Glowing desktop monitor with a wallpaper screen. Faces -Z before rot_y; pos is the model origin
## (centre of its footprint on the desk surface).
func add_monitor(pos: Vector3, rot_y: float = 0.0, scl: float = FURNITURE_SCALE) -> void:
	var m := place("props/computerScreen.glb", pos, rot_y, scl, false, {"metal": Color(0.16, 0.17, 0.2), "metalDark": Color(0.1, 0.1, 0.12)})
	var quad := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.31 * scl, 0.175 * scl)
	quad.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = screen_texture()
	quad.material_override = mat
	quad.position = Vector3(0.195 * scl, 0.165 * scl, -0.104 * scl)
	quad.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	m.add_child(quad)


## Floating wall shelf with books and a little plant. Runs along local X with its back at local z = 0,
## extending toward -Z; the wall's room-side normal is +Z before rot_y.
func add_wall_shelf(pos: Vector3, rot_y: float, width: float, wood: Color, shelf_items: int = 3) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	add_child(root)
	var shelf := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.05, 0.24)
	shelf.mesh = box
	shelf.material_override = flat_material(wood, 0.7)
	root.add_child(shelf)
	for i in shelf_items:
		var t := (float(i) + 0.5) / float(shelf_items)
		var p := Vector3(-width * 0.5 + t * width, 0.03, -0.12)
		var item: Node3D
		if i % 2 == 0:
			item = (load("res://assets/models/props/books.glb") as PackedScene).instantiate() as Node3D
			item.rotation_degrees = Vector3(0.0, 180.0 + (i * 17) % 25 - 12.0, 0.0)
			item.scale = Vector3.ONE * 1.5
		else:
			item = (load("res://assets/models/props/plantSmall%d.glb" % ((i % 4) / 2 + 1)) as PackedScene).instantiate() as Node3D
			item.scale = Vector3.ONE * 1.7
		item.position = p
		root.add_child(item)


## Framed picture. Faces +Z before rot_y; place it just off the wall surface.
func add_frame(pos: Vector3, rot_y: float, size: Vector2, art: Array[Color], frame_color: Color = Color(0.3, 0.2, 0.13)) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	add_child(root)
	var frame := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(size.x + 0.1, size.y + 0.1, 0.05)
	frame.mesh = fb
	frame.material_override = flat_material(frame_color, 0.6)
	root.add_child(frame)
	var paper := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(size.x, size.y, 0.03)
	paper.mesh = pb
	paper.material_override = flat_material(Color(0.97, 0.95, 0.9), 0.9)
	paper.position = Vector3(0.0, 0.0, 0.025)
	root.add_child(paper)
	# A few bold colour blocks: reads as a small abstract print.
	var n := art.size()
	for i in n:
		var bw := size.x / float(n) * 0.8
		var bh := size.y * (0.45 + 0.2 * float((i * 7) % 3))
		var block := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(bw, bh, 0.02)
		block.mesh = bb
		block.material_override = flat_material(art[i], 0.9)
		block.position = Vector3(-size.x * 0.5 + size.x / float(n) * (float(i) + 0.5), -size.y * 0.5 + bh * 0.5 + 0.04, 0.045)
		block.rotation_degrees = Vector3(0.0, 0.0, -4.0 + float((i * 5) % 9))
		root.add_child(block)


## Curtain rod + two cloth panels. pos is the window centre; the wall's room-side normal is +Z before rot_y.
func add_curtains(pos: Vector3, rot_y: float, color: Color, height: float = 2.1, width: float = 1.6) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	add_child(root)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = color
	cloth.roughness = 1.0
	for side in [-1.0, 1.0]:
		var panel := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.28, height, 0.08)
		panel.mesh = pb
		panel.material_override = cloth
		panel.position = Vector3(side * width * 0.5, 0.0, 0.13)
		root.add_child(panel)
	var rod := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.018
	cyl.height = width + 0.4
	rod.mesh = cyl
	rod.material_override = flat_material(Color(0.25, 0.18, 0.12), 0.4)
	rod.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	rod.position = Vector3(0.0, height * 0.5 + 0.06, 0.13)
	root.add_child(rod)


## Honeycomb feature wall of hex tiles. pos is the centre on a wall whose room-side normal is +Z before rot_y.
func add_hex_wall(pos: Vector3, rot_y: float, cols: int, rows: int, colors: Array[Color], radius: float = 0.17) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	add_child(root)
	var mats: Array[StandardMaterial3D] = []
	for c in colors:
		mats.append(flat_material(c, 0.55))
	var step_x := radius * 1.74
	var step_y := radius * 1.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.93
	mesh.bottom_radius = radius * 0.93
	mesh.height = 0.035
	mesh.radial_segments = 6
	for r in rows:
		for c in cols:
			var hex := MeshInstance3D.new()
			hex.mesh = mesh
			hex.material_override = mats[(r * 7 + c * 3 + (c * r) % 5) % mats.size()]
			var fade: float = 1.0 - absf(float(r) - float(rows - 1) * 0.5) / float(rows) * 0.9
			hex.scale = Vector3.ONE * (0.55 + 0.45 * fade)
			hex.position = Vector3((float(c) - float(cols - 1) * 0.5) * step_x + (step_x * 0.5 if r % 2 == 1 else 0.0), (float(r) - float(rows - 1) * 0.5) * step_y, 0.02)
			hex.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			root.add_child(hex)


## Potted plant with a pot colour of its own.
func add_plant(pos: Vector3, scl: float = 2.6, pot: Color = Color(0.78, 0.42, 0.3)) -> Node3D:
	return place("props/pottedPlant.glb", pos, float((int(absf(pos.x * 7.0 + pos.z * 13.0)) % 8) * 45), scl, false, {"wood": pot, "woodDark": pot.darkened(0.75)})
