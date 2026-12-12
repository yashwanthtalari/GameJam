extends "res://scripts/level_base.gd"

## Level 2: Growing Momentum (Downtown Loft, Boutique Shop, Coworking Hub, Tech Hub Studio, Corner Cafe).

const S := FURNITURE_SCALE

# Loft rectangle (3 x 3 tiles); the front door is in the back wall's middle tile.
const L_X0 := -18.0
const L_Z0 := 5.2
const L_TILE := 2.4

func _ready() -> void:
	spawn_ground(Vector2(76, 58), Color(0.27, 0.4, 0.27))

	_build_downtown_streets()
	_build_downtown_blocks()
	_build_loft()
	_build_boutique()
	_build_coworking_hub()
	_build_tech_hub()
	_build_downtown_cafe()
	_build_downtown_street_life()
	build_map_perimeter(38.0, 29.0, true)
	_spawn_interactables_and_npcs()
	_spawn_ambient_pedestrians()


# ------------------------------------------------------------------ shared street dressing

## Kenney commercial buildings face +Z.
func _building(model: String, x: float, z: float, rot_y: float = 0.0, scl: float = 5.5) -> void:
	place("buildings/" + model + ".glb", Vector3(x, 0.0, z), rot_y, scl, true, {}, {}, Vector3.ZERO, false)


func _streetlight(x: float, z: float, rot_y: float) -> void:
	place("roads/light-square-double.glb", Vector3(x, 0.0, z), rot_y, 7.0, false, {}, {}, Vector3.ZERO, false)
	# Solid pole shaft so the player and pedestrians collide instead of phasing through.
	add_collider(Vector3(x, 1.8, z), Vector3(0.35, 3.6, 0.35), 1)


func _tree(x: float, z: float, large: bool = true, scl: float = 6.0) -> void:
	place("buildings/tree-%s.glb" % ("large" if large else "small"), Vector3(x, 0.0, z), float((int(absf(x * 3.0 + z)) % 8) * 45), scl, false, {}, {}, Vector3.ZERO, false)
	add_collider(Vector3(x, 1.2, z), Vector3(0.4, 2.4, 0.4), 1)


func _planter(x: float, z: float, rot_y: float = 0.0) -> void:
	place("buildings/planter.glb", Vector3(x, 0.0, z), rot_y, 4.0, true, {}, {}, Vector3.ZERO, false)


func _bench(x: float, z: float, rot_y: float) -> void:
	place("furniture/benchCushion.glb", Vector3(x, 0.02, z), rot_y, 3.0, true, {}, {"carpet": Color(0.4, 0.62, 0.7)}, Vector3.ZERO, false)


func _bin(x: float, z: float) -> void:
	place("props/trashcan.glb", Vector3(x, 0.0, z), 0.0, 3.0, false, {}, {}, Vector3.ZERO, false)


func _front_path(x: float, z: float, rot_y: float = 0.0) -> void:
	place("buildings/path-stones-long.glb", Vector3(x, 0.02, z), rot_y, 6.0, false, {}, {}, Vector3.ZERO, false)


func _patio_floor(x0: float, z0: float, cols: int, rows: int, tint: Color) -> void:
	for ix in cols:
		for iz in rows:
			place("interiors/floorFull.glb", Vector3(x0 + ix * 2.4, 0.03, z0 + iz * 2.4), 0.0, 0.0, false, {"wood": tint}, {}, Vector3(2.4, 2.4, 2.4))


# ------------------------------------------------------------------ streets

func _build_downtown_streets() -> void:
	for x in range(-30, 36, 6):
		var model := "road-intersection" if x == 6 else ("road-crossing" if x == -6 or x == 18 else "road-straight")
		spawn_road(model, Vector3(x, 0.0, 0.0), 90.0)
	for z in [-24, -18, -12, -6, 6, 12]:
		spawn_road("road-straight", Vector3(6.0, 0.0, z))

	# Downtown sidewalks & concrete plaza strips
	spawn_sidewalk(Vector3(-12.0, 0.0, -4.0), Vector2(32.0, 2.3), Color(0.64, 0.66, 0.7))
	spawn_sidewalk(Vector3(21.0, 0.0, -4.0), Vector2(22.0, 2.3), Color(0.64, 0.66, 0.7))
	spawn_sidewalk(Vector3(-12.0, 0.0, 4.0), Vector2(32.0, 2.3), Color(0.64, 0.66, 0.7))
	spawn_sidewalk(Vector3(21.0, 0.0, 4.0), Vector2(22.0, 2.3), Color(0.64, 0.66, 0.7))
	spawn_sidewalk(Vector3(21.5, 0.0, 10.0), Vector2(5.2, 10.0), Color(0.68, 0.7, 0.74))

	place("roads/traffic-light.glb", Vector3(2.6, 0.0, 3.5), 180.0, 6.0, false, {}, {}, Vector3.ZERO, false)
	add_collider(Vector3(2.6, 1.8, 3.5), Vector3(0.4, 3.6, 0.4), 1)
	place("roads/traffic-light.glb", Vector3(9.4, 0.0, -3.5), 0.0, 6.0, false, {}, {}, Vector3.ZERO, false)
	add_collider(Vector3(9.4, 1.8, -3.5), Vector3(0.4, 3.6, 0.4), 1)
	place("roads/traffic-light.glb", Vector3(21.4, 0.0, 3.5), 180.0, 6.0, false, {}, {}, Vector3.ZERO, false)
	add_collider(Vector3(21.4, 1.8, 3.5), Vector3(0.4, 3.6, 0.4), 1)
	place("roads/road-sign-stop.glb", Vector3(-3.4, 0.0, 3.5), 180.0, 5.0, false, {}, {}, Vector3.ZERO, false)

	for x in [-27.0, -15.0, -3.0, 15.0, 27.0]:
		_streetlight(x, -3.7, 180.0)
		_streetlight(x - 6.0, 3.7, 0.0)
	for z in [-9.0, -21.0, 9.0, 15.0]:
		_streetlight(2.3, z, 90.0)
		_streetlight(9.7, z + 3.0, -90.0)

	for p in [Vector2(-22.5, -4.4), Vector2(-6.5, -4.4), Vector2(12.6, -4.4), Vector2(18.6, -4.4), Vector2(-20.0, 4.3), Vector2(-7.0, 4.3), Vector2(1.6, 4.3), Vector2(29.6, 4.3)]:
		_planter(p.x, p.y, 0.0 if p.y > 0.0 else 180.0)
		_tree(p.x, p.y, false, 5.5)
	_bin(-4.6, 4.2)
	_bin(11.0, -4.3)
	_bench(-0.5, 4.2, 180.0)
	_bench(21.0, -4.2, 0.0)
	for p in [Vector2(-16.0, -4.4), Vector2(2.0, 15.3), Vector2(10.6, 15.3)]:
		_tree(p.x, p.y, true, 6.0)


# ------------------------------------------------------------------ blocks

func _build_downtown_blocks() -> void:
	# Skyline behind the north-side shops
	_building("building-skyscraper-c", -26.0, -18.5)
	_building("building-skyscraper-a", -2.0, -18.5)
	_building("building-skyscraper-b", 14.0, -18.5)
	_building("building-skyscraper-d", 26.0, -18.5)
	_building("building-skyscraper-e", 32.0, -6.5, 0.0, 5.0)

	# North side of the main street (fronts face the street)
	_building("building-h", -20.0, -9.6)
	_building("building-f", -12.0, -9.5) # Alex's boutique
	_building("building-skyscraper-a", -1.5, -10.8, 0.0, 5.2) # Apex Tower (single accessible rooftop)
	_building("building-m", 13.5, -10.2, 0.0, 5.0) # Horizon Stock Exchange
	_building("building-g", 15.0, -17.0, -90.0, 5.2)

	spawn_sign("APEX TOWER · ROOFTOP", Vector3(1.2, 3.2, -6.5), 0.0, Color(1.0, 0.90, 0.56))
	spawn_sign("HORIZON STOCK EXCHANGE", Vector3(13.5, 3.2, -6.3), 0.0, Color(0.55, 0.95, 0.72))

	# South side (rotated to face the street)
	_building("building-g", -24.5, 10.0, 180.0)
	_building("building-a", -4.6, 10.0, 180.0)
	_building("building-n", 31.5, 9.5, 180.0)
	_front_path(-4.6, 4.9, 180.0)
	_front_path(-24.5, 4.9, 180.0)


# ------------------------------------------------------------------ loft (upgraded, warm, focused)

func _build_loft() -> void:
	var x0 := L_X0
	var z0 := L_Z0
	var x1 := x0 + 3.0 * L_TILE
	var z1 := z0 + 3.0 * L_TILE

	build_room(x0, z0, 3, 3, L_TILE, 1, {"wall": Color(0.9, 0.85, 0.78), "trim": Color(0.32, 0.21, 0.14)})
	build_wood_floor(x0, z0, x1 - x0, z1 - z0, Color(0.66, 0.45, 0.29))

	# Doorway blocker: keep room bounded; use Q to exit/enter.
	add_collider(Vector3(x0 + 1.5 * L_TILE, 1.5, z0 - 0.06), Vector3(0.49 * L_TILE, 3.0, 0.24), 1)

	var wood := {"wood": Color(0.44, 0.28, 0.18)}
	var dark_wood := Color(0.36, 0.22, 0.14)
	var desk_y := 0.05 + 0.38 * S

	# --- Corner desk with a dual-monitor setup, tucked into the two windows
	place("furniture/deskCorner.glb", Vector3(x0 + 0.03, 0.05, z0 + 0.03), -90.0, S, true, wood)
	place("furniture/chairDesk.glb", Vector3(x0 + 1.05, 0.05, z0 + 1.3), 110.0, S, false, {"carpet": Color(0.25, 0.25, 0.28), "metalMedium": Color(0.2, 0.2, 0.22)})
	add_monitor(Vector3(x0 + 0.5, desk_y, z0 + 1.2), -90.0, 2.3)
	add_monitor(Vector3(x0 + 0.5, desk_y, z0 + 2.0), -70.0, 2.3)
	place("props/computerKeyboard.glb", Vector3(x0 + 0.72, desk_y, z0 + 1.6), -90.0, 1.5)
	place("props/computerMouse.glb", Vector3(x0 + 0.72, desk_y, z0 + 2.1), -90.0, 1.4)
	place("props/laptop.glb", Vector3(x0 + 2.1, desk_y, z0 + 0.28), 180.0, 0.75, false, {"metalDark": Color(0.12, 0.13, 0.16)})
	place("props/books.glb", Vector3(x0 + 1.2, desk_y, z0 + 0.3), 180.0, 1.5, false, {"carpetDarker": Color(0.85, 0.5, 0.3)})
	add_lamp(Vector3(x0 + 2.0, desk_y, z0 + 0.7), false, Color(1.0, 0.78, 0.5), 1.0)
	place("props/plantSmall2.glb", Vector3(x0 + 0.3, desk_y, z0 + 0.75), 0.0, 1.5)
	place("props/trashcan.glb", Vector3(x0 + 0.4, 0.05, z0 + 2.55), 0.0, 2.4)

	# --- Double bed on the right, against a honeycomb feature wall
	place("furniture/bedDouble.glb", Vector3(x1 - 1.35, 0.05, z0 + 5.6), 0.0, S, true, {"wood": dark_wood, "carpet": Color(0.34, 0.64, 0.7), "carpetWhite": Color(0.97, 0.96, 0.92)})
	place("furniture/sideTable.glb", Vector3(x1 - 0.85, 0.05, z0 + 2.6), 90.0, 2.0, true, wood)
	add_lamp(Vector3(x1 - 1.05, 0.05 + 0.76, z0 + 2.1), false, Color(1.0, 0.72, 0.45), 1.3)
	add_hex_wall(Vector3(x1 - 0.65, 1.8, z0 + 4.4), -90.0, 8, 6, [Color(1.0, 0.72, 0.4), Color(0.96, 0.55, 0.4), Color(0.98, 0.9, 0.75), Color(0.4, 0.72, 0.7)], 0.18)
	place("props/televisionModern.glb", Vector3(x1 - 0.75, 1.15, z0 + 1.7), 90.0, S, false, {"metal": Color(0.14, 0.15, 0.18)})

	# --- Storage wall + reading corner
	place("interiors/BookCaseLargeBooks.glb", Vector3(x0 + 0.36, 0.05, z0 + 4.35), -90.0, 1.15, true, {"Wood.007": Color(0.44, 0.28, 0.18), "DarkWood.005": dark_wood, "Sofa.001": Color(0.7, 0.24, 0.26), "Cover2.001": Color(0.25, 0.5, 0.72), "Cover3.001": Color(0.86, 0.65, 0.25), "Cover4.001": Color(0.3, 0.6, 0.44), "Pages.001": Color(0.95, 0.92, 0.84)})
	place("furniture/bookcaseClosed.glb", Vector3(x0 + 0.03, 0.05, z0 + 5.25), -90.0, 2.2, true, wood)
	place("props/plantSmall1.glb", Vector3(x0 + 0.35, 0.05 + 1.94, z0 + 5.5), 0.0, 1.8)
	add_food("mug", Vector3(x0 + 3.9, 0.05 + 0.48, z1 - 1.15), 25.0, 0.85)
	add_food("cup-coffee", Vector3(x0 + 1.7, desk_y, z0 + 0.38), -20.0, 0.78)
	place("interiors/rugRound.glb", Vector3(x0 + 3.9, 0.06, z0 + 4.0), 0.0, 2.8, false, {"carpet": Color(0.9, 0.74, 0.48), "carpetDarker": Color(0.76, 0.58, 0.36)})
	place("furniture/loungeChair.glb", Vector3(x0 + 2.3, 0.05, z1 - 0.75), 25.0, S, true, {"wood": dark_wood, "carpet": Color(0.4, 0.62, 0.6)})
	place("furniture/tableCoffee.glb", Vector3(x0 + 3.8, 0.05, z1 - 1.2), 0.0, S, true, wood)
	place("props/books.glb", Vector3(x0 + 3.6, 0.05 + 0.48, z1 - 1.25), 15.0, 1.2)
	place("props/speaker.glb", Vector3(x1 - 0.95, 0.05, z0 + 0.5), 0.0, S, true, {"wood": dark_wood})
	place("props/speaker.glb", Vector3(x0 + 4.95, 0.05, z0 + 0.5), 0.0, S, true, {"wood": dark_wood})
	add_lamp(Vector3(x1 - 0.9, 0.05, z0 + 6.5), true, Color(1.0, 0.76, 0.5), 1.1)

	# --- Console under the right-hand window, plants
	place("furniture/sideTable.glb", Vector3(x1 - 0.85, 0.05, z0 + 0.05), 180.0, 2.0, true, wood)
	place("props/radio.glb", Vector3(x1 - 1.25, 0.05 + 0.76, z0 + 0.28), 180.0, 1.5)
	place("props/plantSmall1.glb", Vector3(x1 - 1.0, 0.05 + 0.76, z0 + 0.28), 0.0, 1.6)
	add_plant(Vector3(x1 - 0.9, 0.05, z1 - 0.6), 3.0, Color(0.5, 0.5, 0.52))
	add_plant(Vector3(x0 + 0.8, 0.05, z1 - 0.6), 2.6, Color(0.9, 0.9, 0.86))
	add_plant(Vector3(x0 + 5.15, 0.05, z0 + 0.65), 2.2, Color(0.8, 0.45, 0.32))

	# --- Wall decor
	add_wall_shelf(Vector3(x0 + 0.13, 1.95, z0 + 1.7), 90.0, 1.8, dark_wood, 4)
	add_wall_shelf(Vector3(x0 + 0.13, 2.5, z0 + 1.7), 90.0, 1.2, dark_wood, 2)
	add_wall_shelf(Vector3(x0 + 2.1, 2.1, z0 + 0.02), 0.0, 1.3, dark_wood, 2)
	add_frame(Vector3(x0 + 0.13, 2.05, z0 + 4.5), 90.0, Vector2(0.8, 1.0), [Color(0.95, 0.6, 0.3), Color(0.35, 0.6, 0.65), Color(0.95, 0.88, 0.7)])
	add_frame(Vector3(x1 - 0.3, 2.45, z0 + 1.7), -90.0, Vector2(0.6, 0.8), [Color(0.95, 0.8, 0.5), Color(0.9, 0.45, 0.4)])
	var curtain := Color(0.42, 0.68, 0.66)
	add_curtains(Vector3(x0 + 1.2, 1.45, z0 + 0.12), 0.0, curtain)
	add_curtains(Vector3(x1 - 1.2, 1.45, z0 + 0.12), 0.0, curtain)
	add_curtains(Vector3(x0 + 0.12, 1.45, z1 - 1.2), 90.0, curtain, 2.1, 1.4)
	add_curtains(Vector3(x1 - 0.12, 1.45, z1 - 1.2), -90.0, curtain, 2.1, 1.4)

	place("interiors/rugDoormat.glb", Vector3(x0 + 3.6 - 0.56, 0.06, z0 + 0.72), 0.0, 2.6, false, {"wood": Color(0.5, 0.36, 0.26)})
	spawn_sign("HOME", Vector3(x1 - 2.45, 2.5, z0 + 0.07), 0.0, Color(0.65, 0.88, 1.0))

	# Reactive story board on the west wall (between shelves and frame).
	var sb2 := Node3D.new()
	sb2.name = "StoryBoard"
	sb2.set_script(load("res://scripts/story_board.gd"))
	sb2.position = Vector3(x0 + 0.1, 1.95, z0 + 3.1)
	sb2.rotation_degrees = Vector3(0, 90, 0)
	add_child(sb2)

	# Exercise corner by the double bed.
	spawn_prop_cylinder(Vector3(x1 - 2.4, 0.1, z0 + 4.1), 0.09, 1.5, Color(0.85, 0.45, 0.35), 0.9, 12)
	spawn_prop_box(Vector3(x1 - 2.4, 0.06, z0 + 3.3), Vector3(0.55, 0.1, 0.16), Color(0.22, 0.22, 0.25), Vector3(0, 15, 0), 0.6)

	spawn_warm_light(Vector3(x0 + 3.6, 2.7, z0 + 4.2), 0.6, 9.5, Color(1.0, 0.86, 0.7), true)

	_front_path(x0 + 3.6, z0 - 1.25)
	_planter(x0 + 3.6, z0 - 0.35)
	add_collider(Vector3(x0 + 1.6, 0.45, z0 - 0.6), Vector3(2.6, 0.9, 0.3), 1)
	add_collider(Vector3(x0 + 5.6, 0.45, z0 - 0.6), Vector3(2.6, 0.9, 0.3), 1)


# ------------------------------------------------------------------ boutique (exterior)

func _build_boutique() -> void:
	place("buildings/detail-awning.glb", Vector3(-12.0, 2.3, -6.6), 0.0, 5.5, false, {"colormap": Color(0.98, 0.75, 0.85)})
	spawn_sign("ALEX'S BOUTIQUE", Vector3(-12.0, 3.6, -6.55), 0.0, Color(0.98, 0.72, 0.88))
	_front_path(-12.0, -5.1)
	_planter(-14.8, -6.2, 0.0)
	_planter(-9.2, -6.2, 0.0)


# ------------------------------------------------------------------ coworking hub

func _build_coworking_hub() -> void:
	var wood := {"wood": Color(0.5, 0.35, 0.24)}
	_patio_floor(11.0, 8.4, 4, 3, Color(0.82, 0.76, 0.64))
	_building("building-d", 15.5, 14.4, 180.0)
	place("buildings/detail-overhang-wide.glb", Vector3(15.5, 2.5, 11.85), 180.0, 5.5)
	spawn_sign("COWORKING HUB & GIG BOARD", Vector3(15.5, 3.6, 11.8), 180.0, Color(0.55, 0.95, 0.78))

	place("furniture/desk.glb", Vector3(11.4, 0.05, 6.0), -90.0, S, true, wood)
	add_monitor(Vector3(11.8, 0.85, 6.75), -90.0)
	place("props/computerKeyboard.glb", Vector3(11.95, 0.85, 6.75), -90.0, 1.5)
	place("furniture/chairDesk.glb", Vector3(12.15, 0.05, 6.75), 90.0, S)
	add_lamp(Vector3(11.6, 0.85, 7.4), false, Color(1.0, 0.85, 0.6), 0.8)

	place("furniture/table.glb", Vector3(17.4, 0.05, 8.4), 90.0, S, true, wood)
	place("furniture/chair.glb", Vector3(17.0, 0.05, 8.0), 90.0, 2.2)
	place("furniture/chair.glb", Vector3(17.0, 0.05, 8.9), 90.0, 2.2)
	place("furniture/chair.glb", Vector3(17.9, 0.05, 8.4), -90.0, 2.2)
	place("props/laptop.glb", Vector3(17.3, 0.74, 8.0), 90.0, 0.75)
	spawn_prop_cylinder(Vector3(17.6, 0.8, 8.7), 0.05, 0.12, Color(0.95, 0.93, 0.88))

	place("furniture/loungeSofa.glb", Vector3(19.6, 0.06, 6.6), -90.0, 2.2, true, {"wood": Color(0.45, 0.3, 0.2), "carpet": Color(0.4, 0.55, 0.7)})
	place("furniture/tableCoffee.glb", Vector3(18.2, 0.06, 6.6), -90.0, S, true, wood)
	place("furniture/bookcaseOpen.glb", Vector3(14.4, 0.05, 11.8), 180.0, 2.2, true, wood)
	place("furniture/bookcaseOpen.glb", Vector3(15.3, 0.05, 11.8), 180.0, 2.2, true, wood)
	add_plant(Vector3(19.9, 0.05, 11.3), 2.8, Color(0.5, 0.5, 0.52))
	add_plant(Vector3(13.0, 0.05, 11.3), 2.4, Color(0.8, 0.45, 0.32))
	spawn_warm_light(Vector3(15.5, 2.4, 10.6), 0.7, 8.5, Color(1.0, 0.92, 0.8))


# ------------------------------------------------------------------ tech hub (exterior)

func _build_tech_hub() -> void:
	place("buildings/detail-overhang-wide.glb", Vector3(23.3, 2.5, 10.0), -90.0, 5.5)
	spawn_sign("TECH HUB STUDIO", Vector3(23.25, 3.6, 10.0), -90.0, Color(0.62, 0.86, 1.0))
	_front_path(22.3, 10.0, 90.0)
	_planter(22.6, 6.2, 90.0)
	_planter(22.6, 13.8, 90.0)


# ------------------------------------------------------------------ downtown cafe

func _build_downtown_cafe() -> void:
	var wood := {"wood": Color(0.52, 0.36, 0.25)}
	_patio_floor(18.6, -3.6, 3, 2, Color(0.86, 0.8, 0.68))
	_building("building-b", 23.0, -8.6)
	place("buildings/detail-awning-wide.glb", Vector3(23.0, 2.3, -5.95), 0.0, 5.5, false, {"colormap": Color(0.6, 0.78, 0.9)})
	spawn_sign("DOWNTOWN ESPRESSO BAR", Vector3(23.0, 3.3, -5.85), 0.0, Color(0.98, 0.78, 0.44))

	for i in 3:
		place("interiors/kitchenBar.glb", Vector3(20.9 + float(i) * 0.9, 0.05, -5.2), 180.0, S, false, {"metal": Color(0.9, 0.9, 0.88), "woodDark": Color(0.4, 0.27, 0.18)})
	place("interiors/kitchenBarEnd.glb", Vector3(23.6, 0.05, -5.2), 180.0, S)
	add_collider(Vector3(22.25, 0.45, -4.98), Vector3(2.8, 0.9, 0.46), 1)
	place("props/kitchenCoffeeMachine.glb", Vector3(23.15, 0.93, -4.85), 180.0, 2.0)

	place("buildings/detail-parasol-b.glb", Vector3(20.0, 0.06, -2.6), 0.0, 4.5, false, {"colormap": Color(0.7, 0.82, 0.95)})
	place("furniture/tableRound.glb", Vector3(20.0, 0.55, -2.6), 0.0, 2.0, true, wood)
	place("furniture/chair.glb", Vector3(19.3, 0.05, -2.1), 45.0, 2.2)
	place("furniture/chair.glb", Vector3(20.7, 0.05, -2.1), -45.0, 2.2)
	add_food("cup-coffee", Vector3(20.55, 0.74, -3.35), 15.0, 0.85)
	add_food("croissant", Vector3(20.85, 0.74, -3.6), -30.0, 0.5)
	add_food("cake", Vector3(21.75, 0.93, -4.92), 0.0, 0.42)
	add_food("cup-saucer", Vector3(22.65, 0.93, -4.92), 180.0, 0.85)
	place("furniture/stoolBarSquare.glb", Vector3(24.3, 0.05, -2.4), 0.0, 2.6)
	place("furniture/stoolBarSquare.glb", Vector3(25.3, 0.05, -2.4), 0.0, 2.6)
	add_plant(Vector3(18.9, 0.05, -4.9), 2.6, Color(0.5, 0.5, 0.52))
	add_plant(Vector3(25.9, 0.05, -4.9), 2.6, Color(0.5, 0.5, 0.52))
	spawn_warm_light(Vector3(22.1, 2.3, -4.6), 0.7, 7.0, Color(1.0, 0.9, 0.75))


# ------------------------------------------------------------------ npcs & interactables

func _spawn_interactables_and_npcs() -> void:
	var x0 := L_X0
	var z0 := L_Z0
	var x1 := x0 + 3.0 * L_TILE

	spawn_interactable("res://scripts/laptop.gd", "Laptop", Vector3(x0 + 1.3, 0.9, z0 + 2.9), Vector3(2.6, 2.0, 2.0), 1.5)
	spawn_interactable("res://scripts/bed.gd", "Bed", Vector3(x1 - 1.75, 0.7, z0 + 4.45), Vector3(3.4, 2.2, 3.6), 1.3)
	spawn_interactable("res://scripts/ending_trigger.gd", "EndingTrigger", Vector3(x0 + 3.6, 0.6, z0 + 0.45))

	spawn_interactable("res://scripts/npc_alex.gd", "Alex", Vector3(-9.0, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/npc_sam.gd", "Sam", Vector3(-1.5, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/prototype_desk.gd", "PrototypeDesk", Vector3(12.6, 0.9, 6.75))
	spawn_interactable("res://scripts/npc_maya.gd", "Maya", Vector3(15.8, 0.0, 6.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/npc_leo.gd", "Leo", Vector3(18.2, 0.0, 7.6), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/npc_priya.gd", "Priya", Vector3(21.6, 0.0, 10.0), Vector3(2.6, 2.2, 2.6), 2.1)

	spawn_interactable("res://scripts/cafe_barista.gd", "Barista", Vector3(22.5, 0.0, -5.6), Vector3(2.6, 2.2, 2.6), 2.1)

	# Functional Building Entrances (Modular Floor & Single Rooftop Access)
	var p_apex := spawn_interactable("res://scripts/building_portal.gd", "PortalApexTower", Vector3(1.2, 0.7, -5.8), Vector3(2.8, 2.2, 2.4), 1.9)
	p_apex.call("configure", "apex_tower")
	var p_exchange := spawn_interactable("res://scripts/building_portal.gd", "PortalStockExchange", Vector3(13.5, 0.7, -5.8), Vector3(3.0, 2.2, 2.4), 1.9)
	p_exchange.call("configure", "stock_exchange")
	var p_boutique := spawn_interactable("res://scripts/building_portal.gd", "PortalBoutique", Vector3(-12.2, 0.7, -5.8), Vector3(2.6, 2.2, 2.2), 1.9)
	p_boutique.call("configure", "boutique_studio")
	var p_tech := spawn_interactable("res://scripts/building_portal.gd", "PortalTechHub", Vector3(22.6, 0.7, 6.2), Vector3(2.6, 2.2, 2.2), 1.9)
	p_tech.call("configure", "tech_hub_studio")


func _build_downtown_street_life() -> void:
	add_vehicle("taxi", Vector3(-3.5, 0.0, 2.05), -90.0)
	add_vehicle("suv-luxury", Vector3(-16.5, 0.0, -2.05), 90.0)
	add_vehicle("sedan-sports", Vector3(14.5, 0.0, 2.05), -90.0)
	add_vehicle("delivery", Vector3(27.2, 0.0, -2.05), 90.0)

	place("urban/detail-bench.glb", Vector3(20.5, 0.02, 7.6), -90.0, 2.8, true)
	place("urban/detail-bench.glb", Vector3(20.5, 0.02, 12.4), -90.0, 2.8, true)
	add_nature("tree_detailed", Vector3(-26.0, 0.0, 4.8), 20.0, 3.4, true)
	add_nature("tree_oak", Vector3(11.5, 0.0, 15.2), 70.0, 3.5, true)
	for bp in [Vector2(-14.2, -5.8), Vector2(-9.8, -5.8), Vector2(21.6, 5.8), Vector2(21.6, 14.2)]:
		add_nature("plant_bushDetailed", Vector3(bp.x, 0.0, bp.y), 0.0, 2.0)
		add_nature("flower_purpleA", Vector3(bp.x - 0.5, 0.0, bp.y + 0.35), 25.0, 2.0)


func _spawn_ambient_pedestrians() -> void:
	var ped_script = load("res://scripts/ambient_pedestrian.gd")
	var defs: Array = [
		{"model":"Casual3_Male.glb", "pts":[Vector3(-12,0,2.4), Vector3(2,0,2.4)], "tint":Color(0.9, 1.0, 0.9)},
		{"model":"Casual2_Female.glb", "pts":[Vector3(9.8,0,-16), Vector3(9.8,0,-4)], "tint":Color(1.0, 0.9, 0.85)},
		{"model":"Casual_Bald.glb", "pts":[Vector3(-22,0,-2.4), Vector3(-4,0,-2.4)], "tint":Color(0.85, 0.9, 1.0)},
		{"model":"Casual2_Male.glb", "pts":[Vector3(20.5,0,-2.4), Vector3(31,0,-2.4)], "tint":Color(1.0, 0.95, 0.8)},
		{"model":"Casual_Female.glb", "pts":[Vector3(10.6,0,4.4), Vector3(30,0,4.4)], "tint":Color(0.95, 0.85, 1.0)},
		{"model":"Chef_Female.glb", "pts":[Vector3(2.4,0,-14), Vector3(2.4,0,14)], "tint":Color(1.0, 0.95, 0.8)},
	]
	for d in defs:
		var n := CharacterBody3D.new()
		n.set_script(ped_script)
		n.set("model_file", d["model"])
		var pts: Array[Vector3] = []
		for pnt in d["pts"]:
			pts.append(pnt)
		n.set("waypoints", pts)
		n.set("tint", d.get("tint", Color.WHITE))
		add_child(n)
		n.global_position = d["pts"][0]
