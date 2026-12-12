extends "res://scripts/level_base.gd"

## Level 1: The First Breakthrough (Apartment -> Street & Sam -> Coworking & Maya -> Corner Cafe & Ending).

const S := FURNITURE_SCALE

# Apartment rectangle (3 x 3 tiles); the front door is in the back wall's middle tile.
const A_X0 := -16.0
const A_Z0 := 5.2
const A_TILE := 2.4

func _ready() -> void:
	spawn_ground(Vector2(66, 52), Color(0.33, 0.52, 0.3))

	_build_streets()
	_build_neighbourhood()
	_build_apartment()
	_build_coworking()
	_build_cafe()
	_build_park()
	_build_street_life_and_foliage()
	build_map_perimeter(33.0, 26.0, false)
	_spawn_interactables_and_npcs()
	_spawn_ambient_pedestrians()


# ------------------------------------------------------------------ shared street dressing

## Kenney houses face +Z; north-of-street houses keep rot 0, south-of-street use 180.
func _house(model: String, x: float, z: float, rot_y: float = 0.0, scl: float = 5.2) -> void:
	place("buildings/" + model + ".glb", Vector3(x, 0.0, z), rot_y, scl, true, {}, {}, Vector3.ZERO, false)


func _streetlight(x: float, z: float, rot_y: float, model: String = "light-curved") -> void:
	place("roads/" + model + ".glb", Vector3(x, 0.0, z), rot_y, 6.5, false, {}, {}, Vector3.ZERO, false)
	# Solid pole shaft so the player and pedestrians collide instead of phasing through.
	add_collider(Vector3(x, 1.8, z), Vector3(0.35, 3.6, 0.35), 1)


func _tree(x: float, z: float, large: bool = true, scl: float = 6.0) -> void:
	place("buildings/tree-%s.glb" % ("large" if large else "small"), Vector3(x, 0.0, z), float((int(absf(x * 3.0 + z)) % 8) * 45), scl, false, {}, {}, Vector3.ZERO, false)
	add_collider(Vector3(x, 1.2, z), Vector3(0.4, 2.4, 0.4), 1)


func _planter(x: float, z: float, rot_y: float = 0.0) -> void:
	place("buildings/planter.glb", Vector3(x, 0.0, z), rot_y, 4.0, true, {}, {}, Vector3.ZERO, false)


func _bench(x: float, z: float, rot_y: float, cushioned: bool = true) -> void:
	place("furniture/%s.glb" % ("benchCushion" if cushioned else "bench"), Vector3(x, 0.02, z), rot_y, 3.0, true, {}, {"carpet": Color(0.9, 0.55, 0.35)}, Vector3.ZERO, false)


func _front_path(x: float, z: float, rot_y: float = 0.0) -> void:
	place("buildings/path-stones-long.glb", Vector3(x, 0.02, z), rot_y, 6.0, false, {}, {}, Vector3.ZERO, false)


func _fence(x: float, z: float, rot_y: float = 0.0) -> void:
	place("buildings/fence-low.glb", Vector3(x, 0.0, z), rot_y, 5.2, false, {}, {}, Vector3.ZERO, false)


func _bin(x: float, z: float) -> void:
	place("props/trashcan.glb", Vector3(x, 0.0, z), 0.0, 3.0, false, {}, {}, Vector3.ZERO, false)


func _patio_floor(x0: float, z0: float, cols: int, rows: int, tint: Color) -> void:
	for ix in cols:
		for iz in rows:
			place("interiors/floorFull.glb", Vector3(x0 + ix * 2.4, 0.03, z0 + iz * 2.4), 0.0, 0.0, false, {"wood": tint}, {}, Vector3(2.4, 2.4, 2.4))


# ------------------------------------------------------------------ streets

func _build_streets() -> void:
	# Main east-west street along z = 0, north-south avenue along x = 6 (6 m tiles).
	for x in range(-30, 36, 6):
		var model := "road-crossroad" if x == 6 else ("road-crossing" if x == -6 else "road-straight")
		spawn_road(model, Vector3(x, 0.0, 0.0), 90.0)
	for z in [-24, -18, -12, -6, 6, 12, 18]:
		spawn_road("road-straight", Vector3(6.0, 0.0, z))

	# Paved sidewalks connecting apartment, Sam's shop, coworking, and cafe
	spawn_sidewalk(Vector3(-12.0, 0.0, -4.0), Vector2(32.0, 2.1), Color(0.75, 0.74, 0.71))
	spawn_sidewalk(Vector3(21.0, 0.0, -4.0), Vector2(22.0, 2.1), Color(0.75, 0.74, 0.71))
	spawn_sidewalk(Vector3(-12.0, 0.0, 4.0), Vector2(32.0, 2.1), Color(0.75, 0.74, 0.71))
	spawn_sidewalk(Vector3(21.0, 0.0, 4.0), Vector2(22.0, 2.1), Color(0.75, 0.74, 0.71))
	spawn_sidewalk(Vector3(10.0, 0.0, 12.0), Vector2(2.0, 14.0), Color(0.75, 0.74, 0.71))
	spawn_sidewalk(Vector3(10.0, 0.0, -14.0), Vector2(2.0, 18.0), Color(0.75, 0.74, 0.71))

	place("roads/road-sign-stop.glb", Vector3(2.7, 0.0, 3.5), 180.0, 5.0, false, {}, {}, Vector3.ZERO, false)
	place("roads/road-sign-street.glb", Vector3(-2.7, 0.0, -3.5), 0.0, 5.0, false, {}, {}, Vector3.ZERO, false)

	# Street lights on both pavements of the main street and along the avenue.
	for x in [-27.0, -15.0, -3.0, 15.0, 27.0]:
		_streetlight(x, -3.7, 180.0)
		_streetlight(x - 6.0, 3.7, 0.0)
	for z in [-9.0, -21.0, 9.0, 15.0]:
		_streetlight(2.3, z, 90.0)
		_streetlight(9.7, z + 3.0, -90.0)

	# Sidewalk trees and planters
	for p in [Vector2(-21.0, -4.4), Vector2(-10.5, -4.4), Vector2(10.6, -4.4), Vector2(20.2, -4.4), Vector2(-17.6, 4.3), Vector2(1.6, 4.3), Vector2(20.6, 4.3), Vector2(30.6, 4.3)]:
		_tree(p.x, p.y)
	for p in [Vector2(-24.0, -4.3), Vector2(17.6, -4.3), Vector2(-4.6, 4.3), Vector2(12.4, 4.3), Vector2(27.6, 4.3)]:
		_tree(p.x, p.y, false)
	for p in [Vector2(-19.5, 4.2), Vector2(0.0, -4.2), Vector2(12.2, -4.2), Vector2(-12.4, 4.4)]:
		_planter(p.x, p.y, 0.0 if p.y > 0.0 else 180.0)
	_bin(-4.2, 4.2)
	_bin(19.2, -4.3)


# ------------------------------------------------------------------ houses

func _build_neighbourhood() -> void:
	# North side of the main street (fronts face the street, +Z)
	_house("building-type-d", -25.0, -9.9)
	_house("building-type-a", -16.6, -9.9)
	_house("building-type-e", -7.0, -9.9) # Sam's shop
	_house("building-type-c", 15.2, -9.9)
	for x in [-25.0, -16.6, -7.0, 15.2]:
		_front_path(x, -5.1)
	_fence(-22.0, -6.6)
	_fence(-11.6, -6.6)
	_fence(19.2, -6.6)

	# South side of the main street (rotated to face the street)
	_house("building-type-g", -21.4, 10.2, 180.0)
	_house("building-type-i", -0.8, 10.2, 180.0)
	_front_path(-0.8, 4.9, 180.0)
	_front_path(-21.4, 4.9, 180.0)
	_fence(-25.6, 6.7)
	_fence(2.0, 6.7)

	# Avenue east side, further north: keeps the street feeling continuous
	_house("building-type-g", 12.2, -16.6, -90.0)
	_house("building-type-d", 12.6, -23.2, -90.0)

	spawn_sign("SAM'S SHOP", Vector3(-7.0, 3.1, -7.1), 0.0, Color(0.98, 0.86, 0.55))


# ------------------------------------------------------------------ apartment (modest, sunny)

func _build_apartment() -> void:
	var x0 := A_X0
	var z0 := A_Z0
	var x1 := x0 + 3.0 * A_TILE
	var z1 := z0 + 3.0 * A_TILE

	build_room(x0, z0, 3, 3, A_TILE, 1, {"wall": Color(0.95, 0.91, 0.84), "trim": Color(0.5, 0.34, 0.22)})
	build_wood_floor(x0, z0, x1 - x0, z1 - z0, Color(0.8, 0.56, 0.35))

	# Doorway blocker: keep room bounded; use Q to exit/enter.
	add_collider(Vector3(x0 + 1.5 * A_TILE, 1.5, z0 - 0.06), Vector3(0.49 * A_TILE, 3.0, 0.24), 1)

	var wood := {"wood": Color(0.56, 0.37, 0.24)}
	var dark_wood := Color(0.45, 0.29, 0.18)
	var desk_y := 0.05 + 0.38 * S

	# --- Laptop corner: desk along the west wall + desk under the window on the back wall
	place("furniture/desk.glb", Vector3(x0 + 0.03, 0.05, z0 + 0.25), -90.0, S, true, wood)
	place("furniture/desk.glb", Vector3(x0 + 2.55, 0.05, z0 + 0.03), 180.0, S, true, wood)
	place("furniture/chairDesk.glb", Vector3(x0 + 0.95, 0.05, z0 + 1.25), 90.0, S, false, {"carpet": Color(0.95, 0.72, 0.3), "metalMedium": Color(0.2, 0.2, 0.22)})
	place("props/laptop.glb", Vector3(x0 + 0.3, desk_y, z0 + 0.75), -90.0, 0.75, false, {"metalDark": Color(0.12, 0.13, 0.16)})
	add_monitor(Vector3(x0 + 2.0, desk_y, z0 + 0.2), 180.0)
	place("props/computerKeyboard.glb", Vector3(x0 + 1.85, desk_y, z0 + 0.5), 180.0, 1.5)
	place("props/computerMouse.glb", Vector3(x0 + 2.3, desk_y, z0 + 0.55), 180.0, 1.4)
	place("props/books.glb", Vector3(x0 + 1.25, desk_y, z0 + 0.3), 180.0, 1.5, false, {"carpetDarker": Color(0.3, 0.5, 0.7)})
	place("props/plantSmall1.glb", Vector3(x0 + 0.25, desk_y, z0 + 1.45), 0.0, 1.5)
	add_lamp(Vector3(x0 + 0.28, desk_y, z0 + 1.72), false, Color(1.0, 0.85, 0.6), 0.9)
	place("props/trashcan.glb", Vector3(x0 + 1.2, 0.05, z0 + 1.95), 0.0, 2.4)

	# --- Practice desk under the right-hand window
	place("furniture/desk.glb", Vector3(x1 - 0.5, 0.05, z0 + 0.03), 180.0, S, true, wood)
	place("furniture/chairDesk.glb", Vector3(x1 - 1.35, 0.05, z0 + 0.95), 180.0, S, false, {"carpet": Color(0.4, 0.7, 0.75), "metalMedium": Color(0.2, 0.2, 0.22)})
	add_monitor(Vector3(x1 - 1.27, desk_y, z0 + 0.2), 180.0)
	place("props/computerKeyboard.glb", Vector3(x1 - 1.4, desk_y, z0 + 0.5), 180.0, 1.5)
	place("props/plantSmall2.glb", Vector3(x1 - 2.05, desk_y, z0 + 0.3), 0.0, 1.5)
	place("props/radio.glb", Vector3(x1 - 0.75, desk_y, z0 + 0.28), 180.0, 1.5)
	place("props/coatRackStanding.glb", Vector3(x1 - 2.35, 0.05, z0 + 0.55), 0.0, 2.2, false, {"wood": dark_wood})

	# --- Kitchenette along the west wall
	var kx := x0 + 0.03
	for i in 3:
		place("interiors/kitchenBar.glb", Vector3(kx, 0.05, z0 + 2.35 + float(i) * 0.9), -90.0, S, false, {"metal": Color(0.86, 0.86, 0.84), "woodDark": Color(0.62, 0.44, 0.3)}, {}, Vector3.ZERO)
	place("interiors/kitchenBarEnd.glb", Vector3(kx, 0.05, z0 + 5.05), -90.0, S)
	add_collider(Vector3(kx + 0.25, 0.45, z0 + 3.85), Vector3(0.6, 0.9, 3.7), INTERIOR_LAYER)
	var top := 0.05 + 0.42 * S
	place("props/books.glb", Vector3(kx + 0.18, top, z0 + 2.75), -90.0, 1.4)
	place("props/plantSmall1.glb", Vector3(kx + 0.14, top, z0 + 3.45), 0.0, 1.6)

	# --- Bed in the south-west corner, pillow toward the open side
	var bed := place("furniture/bedSingle.glb", Vector3(x0 + 0.05, 0.05, z1 - 0.15), 0.0, S, true, {"wood": dark_wood, "carpet": Color(0.36, 0.66, 0.7), "carpetWhite": Color(0.97, 0.96, 0.92)})
	bed.name = "BedModel"
	# Side table EAST of the bed (the west-wall spot was inside the kitchen run).
	place("furniture/sideTable.glb", Vector3(x0 + 2.2, 0.05, z1 - 2.08), -90.0, 2.0, true, wood)
	add_lamp(Vector3(x0 + 2.4, 0.05 + 0.76, z1 - 1.6), false, Color(1.0, 0.82, 0.55), 1.2)
	place("props/books.glb", Vector3(x0 + 2.35, 0.05 + 0.76, z1 - 1.85), 0.0, 1.2)

	# --- Soft corner: rug, armchair, moving boxes, floor lamp
	place("interiors/rugRectangle.glb", Vector3(x0 + 2.6, 0.06, z0 + 4.3), 90.0, 1.9, false, {"carpet": Color(0.93, 0.78, 0.5), "carpetDarker": Color(0.8, 0.6, 0.38)})
	place("furniture/loungeChair.glb", Vector3(x1 - 1.45, 0.05, z1 - 1.15), 215.0, S, true, {"wood": dark_wood, "carpet": Color(0.88, 0.55, 0.55)})
	place("furniture/tableCoffee.glb", Vector3(x1 - 2.75, 0.05, z1 - 1.5), 0.0, S, true, wood)
	place("props/books.glb", Vector3(x1 - 2.95, 0.05 + 0.48, z1 - 1.55), 20.0, 1.2)
	place("props/cardboardBoxClosed.glb", Vector3(x1 - 3.95, 0.05, z1 - 0.75), 15.0, S, true, {"woodDark": Color(0.5, 0.32, 0.2)})
	place("props/cardboardBoxClosed.glb", Vector3(x1 - 3.9, 0.05 + 0.59, z1 - 0.8), -25.0, S)
	add_lamp(Vector3(x1 - 0.55, 0.05, z1 - 1.95), true, Color(1.0, 0.8, 0.55), 1.0)

	# --- Bookcases on the east wall
	place("interiors/BookCaseBooks.glb", Vector3(x1 - 0.52, 0.05, z0 + 4.75), -90.0, 1.15, true, {"Wood.005": Color(0.56, 0.37, 0.24), "DarkWood.003": dark_wood, "Sofa": Color(0.72, 0.25, 0.25), "Cover2": Color(0.24, 0.48, 0.72), "Cover3": Color(0.84, 0.64, 0.24), "Cover4": Color(0.28, 0.58, 0.42), "Pages": Color(0.95, 0.92, 0.84)})
	place("furniture/bookcaseClosed.glb", Vector3(x1 - 0.35, 0.05, z0 + 3.8), 90.0, 2.2, true, wood)
	place("props/plantSmall2.glb", Vector3(x1 - 0.4, 0.05 + 1.94, z0 + 3.8), 0.0, 1.8)
	add_food("mug", Vector3(kx + 0.14, top, z0 + 4.05), 35.0, 0.8)
	add_food("plate", Vector3(kx + 0.16, top, z0 + 4.55), 0.0, 0.75)
	add_food("croissant", Vector3(kx + 0.16, top + 0.03, z0 + 4.55), 25.0, 0.55)
	add_food("cup-coffee", Vector3(x1 - 2.65, 0.05 + 0.48, z1 - 1.45), -30.0, 0.85)

	# --- Plants everywhere (the reference rooms are full of greenery)
	add_plant(Vector3(x1 - 0.55, 0.05, z1 - 0.6), 2.9, Color(0.9, 0.9, 0.86))
	add_plant(Vector3(x1 - 0.5, 0.05, z0 + 2.2), 2.4, Color(0.8, 0.45, 0.32))
	add_plant(Vector3(x0 + 0.6, 0.05, z0 + 6.3), 2.5, Color(0.9, 0.9, 0.86))
	add_plant(Vector3(x1 - 1.9, 0.05, z1 - 0.5), 2.0, Color(0.8, 0.45, 0.32))

	# --- Wall decor
	add_wall_shelf(Vector3(x0 + 2.0, 1.95, z0 + 0.02), 0.0, 1.5, dark_wood, 3)
	add_wall_shelf(Vector3(x0 + 2.0, 2.5, z0 + 0.02), 0.0, 1.1, dark_wood, 2)
	add_wall_shelf(Vector3(x1 - 1.27, 2.0, z0 + 0.02), 0.0, 1.4, dark_wood, 3)
	add_frame(Vector3(x0 + 0.13, 2.05, z0 + 3.6), 90.0, Vector2(0.75, 0.95), [Color(0.95, 0.63, 0.3), Color(0.3, 0.62, 0.7), Color(0.93, 0.86, 0.7)])
	add_frame(Vector3(x0 + 0.13, 1.95, z0 + 1.75), 90.0, Vector2(0.55, 0.7), [Color(0.36, 0.62, 0.45), Color(0.95, 0.8, 0.45)])
	add_frame(Vector3(x1 - 0.65, 2.45, z0 + 4.3), -90.0, Vector2(0.7, 0.9), [Color(0.9, 0.45, 0.4), Color(0.95, 0.8, 0.5), Color(0.4, 0.6, 0.7)])
	var curtain := Color(0.96, 0.6, 0.32)
	add_curtains(Vector3(x0 + 1.2, 1.45, z0 + 0.12), 0.0, curtain)
	add_curtains(Vector3(x1 - 1.2, 1.45, z0 + 0.12), 0.0, curtain)
	add_curtains(Vector3(x0 + 0.12, 1.45, z1 - 1.2), 90.0, curtain, 2.1, 1.4)
	add_curtains(Vector3(x1 - 0.45, 1.45, z1 - 1.2), -90.0, curtain, 2.1, 1.4)

	place("interiors/rugDoormat.glb", Vector3(x0 + 3.6 - 0.56, 0.06, z0 + 0.72), 0.0, 2.6, false, {"wood": Color(0.55, 0.42, 0.3)})

	# --- Reactive story board: goal whiteboard + certificate + summit photo
	var sb := Node3D.new()
	sb.name = "StoryBoard"
	sb.set_script(load("res://scripts/story_board.gd"))
	sb.position = Vector3(x0 + 0.1, 1.95, z0 + 1.15)
	sb.rotation_degrees = Vector3(0, 90, 0)
	add_child(sb)

	# --- Exercise corner by the bed: rolled mat + dumbbells (self-improvement arc)
	spawn_prop_cylinder(Vector3(x0 + 1.7, 0.1, z1 - 1.7), 0.09, 1.5, Color(0.35, 0.62, 0.85), 0.9, 12)
	spawn_prop_box(Vector3(x0 + 1.7, 0.06, z1 - 0.85), Vector3(0.55, 0.1, 0.16), Color(0.22, 0.22, 0.25), Vector3(0, 20, 0), 0.6)
	spawn_prop_box(Vector3(x0 + 1.7, 0.06, z1 - 0.6), Vector3(0.55, 0.1, 0.16), Color(0.22, 0.22, 0.25), Vector3(0, -12, 0), 0.6)
	spawn_sign("HOME", Vector3(x1 - 2.45, 2.5, z0 + 0.07), 0.0, Color(0.65, 0.88, 1.0))

	# Room fill light so the interior reads warm even when the sun is behind the back wall
	spawn_warm_light(Vector3(x0 + 3.6, 2.7, z0 + 4.2), 0.55, 9.5, Color(1.0, 0.9, 0.76), true)

	# --- Front yard: path to the street, fence, planter, tree
	_front_path(x0 + 3.6, z0 - 1.25)
	_fence(x0 + 1.3, z0 - 0.6)
	_fence(x0 + 5.9, z0 - 0.6)
	_planter(x0 + 3.6, z0 - 0.35)
	add_collider(Vector3(x0 + 1.3, 0.45, z0 - 0.6), Vector3(6.6, 0.9, 0.3), 1)
	add_collider(Vector3(x0 + 5.9, 0.45, z0 - 0.6), Vector3(2.6, 0.9, 0.3), 1)


# ------------------------------------------------------------------ coworking patio

func _build_coworking() -> void:
	var wood := {"wood": Color(0.6, 0.42, 0.28)}
	_patio_floor(10.0, 8.4, 4, 2, Color(0.86, 0.78, 0.64))
	place("buildings/building-c.glb", Vector3(14.8, 0.0, 14.4), 180.0, 5.5, true, {}, {}, Vector3.ZERO, false)
	place("buildings/detail-overhang-wide.glb", Vector3(14.8, 2.5, 11.35), 180.0, 5.5)
	spawn_sign("COWORKING SPACE", Vector3(14.8, 3.5, 11.3), 180.0, Color(0.55, 0.95, 0.78))

	place("furniture/deskCorner.glb", Vector3(11.0, 0.05, 8.2), -90.0, S, true, wood)
	add_monitor(Vector3(11.45, 0.85, 9.25), -90.0)
	add_monitor(Vector3(11.45, 0.85, 8.25), -60.0)
	place("props/computerKeyboard.glb", Vector3(11.7, 0.85, 8.75), -90.0, 1.5)
	place("furniture/chairDesk.glb", Vector3(12.0, 0.05, 8.75), 90.0, S)
	place("props/laptop.glb", Vector3(11.75, 0.85, 10.2), -115.0, 0.75)
	place("props/books.glb", Vector3(11.3, 0.85, 10.5), 0.0, 1.4)
	add_lamp(Vector3(11.35, 0.85, 10.75), false, Color(1.0, 0.85, 0.6), 0.8)

	place("furniture/loungeSofa.glb", Vector3(17.6, 0.06, 9.0), -90.0, 2.2, true, {"wood": Color(0.45, 0.3, 0.2), "carpet": Color(0.4, 0.62, 0.55)})
	place("furniture/tableCoffee.glb", Vector3(16.2, 0.06, 8.6), -90.0, S, true, wood)
	place("interiors/rugRound.glb", Vector3(16.3, 0.07, 8.7), 0.0, 2.6, false, {"carpet": Color(0.9, 0.82, 0.66), "carpetDarker": Color(0.78, 0.68, 0.52)})
	place("furniture/bookcaseOpen.glb", Vector3(15.4, 0.05, 11.35), 180.0, 2.2, true, wood)
	place("furniture/bookcaseOpen.glb", Vector3(16.3, 0.05, 11.35), 180.0, 2.2, true, wood)
	add_plant(Vector3(19.2, 0.05, 11.0), 2.8, Color(0.5,0.5,0.5))
	add_plant(Vector3(13.6, 0.05, 11.0), 2.4, Color(0.8, 0.45, 0.32))
	place("furniture/tableRound.glb", Vector3(18.2, 0.55, 7.4), 0.0, 2.0, true, wood)
	place("furniture/chair.glb", Vector3(17.5, 0.05, 7.9), 135.0, 2.2)
	place("furniture/chair.glb", Vector3(18.9, 0.05, 7.9), -135.0, 2.2)
	spawn_prop_cylinder(Vector3(18.2, 0.96, 7.4), 0.05, 0.12, Color(0.95, 0.93, 0.88))
	spawn_warm_light(Vector3(14.8, 2.4, 10.6), 0.7, 8.0, Color(1.0, 0.92, 0.8))


# ------------------------------------------------------------------ corner cafe

func _build_cafe() -> void:
	var wood := {"wood": Color(0.62, 0.44, 0.3)}
	_patio_floor(18.6, -3.6, 3, 2, Color(0.9, 0.82, 0.68))
	place("buildings/building-b.glb", Vector3(24.0, 0.0, -8.6), 0.0, 5.5, true, {}, {}, Vector3.ZERO, false)
	place("buildings/detail-awning-wide.glb", Vector3(24.0, 2.3, -5.95), 0.0, 5.5, false, {"colormap": Color(0.96, 0.62, 0.4)})
	spawn_sign("CORNER CAFE", Vector3(24.0, 3.3, -5.85), 0.0, Color(0.98, 0.78, 0.44))

	for i in 3:
		place("interiors/kitchenBar.glb", Vector3(21.8 + float(i) * 0.9, 0.05, -5.2), 180.0, S, false, {"metal": Color(0.9, 0.9, 0.88), "woodDark": Color(0.5, 0.33, 0.22)})
	place("interiors/kitchenBarEnd.glb", Vector3(24.5, 0.05, -5.2), 180.0, S)
	add_collider(Vector3(23.15, 0.45, -4.98), Vector3(2.8, 0.9, 0.46), 1)
	place("props/kitchenCoffeeMachine.glb", Vector3(24.05, 0.93, -4.85), 180.0, 2.0)
	place("props/books.glb", Vector3(22.0, 0.93, -4.95), 180.0, 1.2)

	place("buildings/detail-parasol-a.glb", Vector3(20.0, 0.06, -2.6), 0.0, 4.5, false, {"colormap": Color(0.97, 0.7, 0.45)})
	place("furniture/tableRound.glb", Vector3(20.0, 0.55, -2.6), 0.0, 2.0, true, wood)
	place("furniture/chair.glb", Vector3(19.3, 0.05, -2.1), 45.0, 2.2)
	place("furniture/chair.glb", Vector3(20.7, 0.05, -2.1), -45.0, 2.2)
	add_food("cup-saucer", Vector3(20.0, 0.91, -2.6), 20.0, 0.85)
	add_food("croissant", Vector3(20.22, 0.91, -2.48), -15.0, 0.5)
	add_food("cake", Vector3(22.65, 0.93, -4.92), 0.0, 0.42)
	add_food("cup-coffee", Vector3(23.5, 0.93, -4.92), 180.0, 0.85)
	place("furniture/tableRound.glb", Vector3(25.0, 0.55, -2.7), 0.0, 2.0, true, wood)
	add_food("donut-sprinkles", Vector3(25.0, 0.91, -2.7), 0.0, 0.55)
	place("furniture/stoolBar.glb", Vector3(24.4, 0.05, -2.2), 30.0, 2.2)
	place("furniture/stoolBar.glb", Vector3(25.6, 0.05, -2.2), -30.0, 2.2)
	_bench(19.6, -1.5, 180.0)
	add_plant(Vector3(18.9, 0.05, -4.9), 2.6, Color(0.8, 0.45, 0.32))
	add_plant(Vector3(25.9, 0.05, -4.9), 2.6, Color(0.8, 0.45, 0.32))
	spawn_warm_light(Vector3(23.2, 2.3, -4.6), 0.7, 7.0, Color(1.0, 0.9, 0.75))


# ------------------------------------------------------------------ small park (community corner)

func _build_park() -> void:
	for p in [Vector2(21.5, 17.0), Vector2(29.5, 17.5), Vector2(22.0, 23.0), Vector2(29.0, 23.5), Vector2(25.5, 15.6), Vector2(25.5, 24.5)]:
		_tree(p.x, p.y, true, 6.5)
	place("buildings/path-stones-long.glb", Vector3(25.5, 0.02, 20.0), 0.0, 8.0)
	place("buildings/path-stones-long.glb", Vector3(22.5, 0.02, 20.0), 90.0, 8.0)
	place("buildings/path-stones-long.glb", Vector3(28.5, 0.02, 20.0), 90.0, 8.0)
	_bench(23.6, 20.0, 90.0)
	_bench(27.4, 20.0, -90.0)
	_planter(25.5, 20.0)
	# The Rune Stone: glowing granite monument behind the fountain (park backdrop).
	var rune := spawn_interactable("res://scripts/rune_stone.gd", "RuneStone", Vector3(23.8, 0.05, 24.4), Vector3(3.0, 2.4, 3.0), 3.1)
	rune.rotation_degrees = Vector3(0, 180, 0)
	spawn_prop_box(Vector3(23.8, 0.03, 23.4), Vector3(2.2, 0.06, 0.9), Color(0.55, 0.52, 0.48), Vector3.ZERO, 0.95)
	# Mountain Trekking trailhead signpost at the north path junction.
	spawn_interactable("res://scripts/mountain_station.gd", "Trailhead", Vector3(24.2, 0.55, 18.2), Vector3(2.2, 2.0, 2.2), 1.8)
	spawn_sign("TRAILHEAD", Vector3(24.2, 2.3, 18.2), -30.0, Color(0.98, 0.85, 0.5))
	spawn_prop_cylinder(Vector3(25.5, 0.12, 22.6), 1.2, 0.24, Color(0.5, 0.75, 0.85), 0.2, 20)
	spawn_prop_cylinder(Vector3(25.5, 0.16, 22.6), 0.95, 0.1, Color(0.62, 0.85, 0.95), 0.05, 20)


func _build_street_life_and_foliage() -> void:
	# Parked vehicles along curbs & driveways (outside pedestrian lanes)
	add_vehicle("sedan", Vector3(-16.6, 0.0, -5.2), 15.0)
	add_vehicle("delivery", Vector3(-10.8, 0.0, -2.05), 90.0)
	add_vehicle("hatchback-sports", Vector3(13.4, 0.0, 2.05), -90.0)
	add_vehicle("van", Vector3(27.2, 0.0, -2.05), 90.0)

	# Awning & bench outside Sam's shop
	place("urban/detail-awning-wide.glb", Vector3(-7.0, 2.15, -7.2), 0.0, 3.2)
	place("urban/detail-bench.glb", Vector3(-3.0, 0.02, -4.3), 0.0, 2.8, true)

	# Lush nature-kit trees, shrubs, flowers, and rocks around yards & park
	add_nature("tree_detailed", Vector3(-28.0, 0.0, -6.5), 25.0, 3.3, true)
	add_nature("tree_oak", Vector3(-19.5, 0.0, -14.5), 60.0, 3.6, true)
	add_nature("tree_detailed_fall", Vector3(19.5, 0.0, -14.5), 110.0, 3.4, true)
	add_nature("tree_detailed", Vector3(20.5, 0.0, 14.5), 15.0, 3.5, true)
	add_nature("tree_oak", Vector3(29.8, 0.0, 14.5), 80.0, 3.4, true)
	for bp in [Vector2(-19.5, 6.2), Vector2(-4.5, -5.8), Vector2(-9.5, -5.8), Vector2(18.5, 11.8), Vector2(22.2, 16.2), Vector2(28.8, 16.2), Vector2(22.4, 23.8), Vector2(28.4, 23.8)]:
		add_nature("plant_bushDetailed", Vector3(bp.x, 0.0, bp.y), float(int(absf(bp.x * 13.0)) % 360), 2.1)
	for fp in [Vector2(-10.4, 5.2), Vector2(-14.4, 5.2), Vector2(-5.4, -5.6), Vector2(-8.6, -5.6), Vector2(24.0, 19.6), Vector2(26.8, 20.4)]:
		add_nature("flower_redA", Vector3(fp.x, 0.0, fp.y), 0.0, 2.0)
		add_nature("flower_yellowB", Vector3(fp.x + 0.45, 0.0, fp.y + 0.2), 45.0, 2.0)
	add_nature("rock_smallA", Vector3(23.5, 0.0, 22.8), 10.0, 2.2)
	add_nature("rock_smallB", Vector3(27.3, 0.0, 22.7), 65.0, 2.0)


# ------------------------------------------------------------------ npcs & interactables

func _spawn_interactables_and_npcs() -> void:
	var x0 := A_X0
	var z0 := A_Z0
	var x1 := x0 + 3.0 * A_TILE
	var z1 := z0 + 3.0 * A_TILE

	spawn_interactable("res://scripts/laptop.gd", "Laptop", Vector3(x0 + 1.75, 0.9, z0 + 1.25))
	spawn_interactable("res://scripts/practice_desk.gd", "PracticeDesk", Vector3(x1 - 1.2, 0.9, z0 + 1.3))
	spawn_interactable("res://scripts/bed.gd", "Bed", Vector3(x0 + 1.6, 0.7, z1 - 1.0), Vector3(2.4, 2.0, 2.4), 1.3)
	spawn_interactable("res://scripts/ending_trigger.gd", "EndingTrigger", Vector3(x0 + 3.6, 0.6, z0 + 0.45))

	spawn_interactable("res://scripts/npc_sam.gd", "Sam", Vector3(-6.0, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/prototype_desk.gd", "PrototypeDesk", Vector3(12.75, 0.9, 8.75))
	spawn_interactable("res://scripts/npc_maya.gd", "Maya", Vector3(15.6, 0.0, 6.2), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/customer.gd", "Customer", Vector3(20.6, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/cafe_barista.gd", "Barista", Vector3(23.4, 0.0, -5.6), Vector3(2.6, 2.2, 2.6), 2.1)


func _spawn_ambient_pedestrians() -> void:
	var ped_script = load("res://scripts/ambient_pedestrian.gd")
	# Routes stay on pavements and open ground so nobody walks through furniture.
	var defs: Array = [
		{"model":"Casual3_Male.glb", "pts":[Vector3(-10,0,2.4), Vector3(2,0,2.4)], "tint":Color(0.9, 1.0, 0.9)},
		{"model":"Casual2_Female.glb", "pts":[Vector3(9.8,0,-14), Vector3(9.8,0,-4)], "tint":Color(1.0, 0.9, 0.85)},
		{"model":"Casual_Bald.glb", "pts":[Vector3(-20,0,-2.4), Vector3(-4,0,-2.4)], "tint":Color(0.85, 0.9, 1.0)},
		{"model":"Casual2_Male.glb", "pts":[Vector3(20.5,0,-2.4), Vector3(30,0,-2.4)], "tint":Color(1.0, 0.95, 0.8)},
		{"model":"Casual3_Female.glb", "pts":[Vector3(-6.8,0,6.8), Vector3(-6.8,0,13.8), Vector3(-4.9,0,13.8), Vector3(-4.9,0,6.8)], "tint":Color(0.95, 0.85, 1.0)},
		{"model":"Casual_Female.glb", "pts":[Vector3(21.5,0,19.0), Vector3(30.0,0,19.0)], "tint":Color(0.9, 1.0, 0.95)},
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
