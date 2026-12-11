extends "res://scripts/level_base.gd"

## Level 1: The First Breakthrough (Apartment -> Street & Sam -> Coworking & Maya -> Corner Cafe & Ending).

func _ready() -> void:
	spawn_ground(Vector2(66, 52), Color(0.29, 0.48, 0.31))
	_build_roads_and_neighborhood()
	_build_apartment()
	_build_coworking()
	_build_cafe()
	_spawn_interactables_and_npcs()

func _build_roads_and_neighborhood() -> void:
	# Main east-west street at z = 0, and north-south avenue at x = 8
	for x in range(-24, 30, 6):
		var road_model := "roads/road-crossroad.glb" if x == 6 else ("roads/road-crossing.glb" if x == -6 else "roads/road-straight.glb")
		spawn_glb(road_model, Vector3(x, 0.01, 0), Vector3(0, 90, 0), Vector3(6, 1, 6))
	for z in [-12, -6, 6, 12]:
		spawn_glb("roads/road-straight.glb", Vector3(6, 0.01, z), Vector3.ZERO, Vector3(6, 1, 6))

	# Streetlights & trees
	for lx in [-15, -3, 15]:
		spawn_glb("roads/light-curved.glb", Vector3(lx, 0, -3.4), Vector3(0, 180, 0), Vector3(4.5, 4.5, 4.5))
	var tree_positions := [
		Vector3(-14, 0, -7), Vector3(-2, 0, -7), Vector3(13, 0, -7),
		Vector3(-19, 0, 13), Vector3(-1, 0, 12), Vector3(18, 0, 13),
		Vector3(24, 0, -6), Vector3(-22, 0, -6)
	]
	for i in range(tree_positions.size()):
		var tmodel := "buildings/tree-large.glb" if i % 2 == 0 else "buildings/tree-small.glb"
		spawn_glb(tmodel, tree_positions[i], Vector3(0, i * 45, 0), Vector3(4.5, 4.5, 4.5))

	# Suburban houses along the street
	spawn_glb("buildings/building-type-e.glb", Vector3(-6, 0, -9.5), Vector3.ZERO, Vector3(5.2, 5.2, 5.2), Vector3(5.6, 4.5, 5.0), Vector3(0, 2.2, 0))
	spawn_glb("buildings/building-type-a.glb", Vector3(-15, 0, -9.5), Vector3.ZERO, Vector3(5.2, 5.2, 5.2), Vector3(5.6, 4.5, 5.0), Vector3(0, 2.2, 0))
	spawn_glb("buildings/building-type-c.glb", Vector3(16, 0, -9.5), Vector3.ZERO, Vector3(5.2, 5.2, 5.2), Vector3(5.6, 4.5, 5.0), Vector3(0, 2.2, 0))
	spawn_glb("buildings/fence.glb", Vector3(-9.5, 0, -6.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_glb("buildings/fence.glb", Vector3(-2.5, 0, -6.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))

func _build_apartment() -> void:
	# Walkable open apartment at (-16, 0, 6) -> 3x3 tiles (7.2m x 7.2m)
	var origin := Vector3(-16, 0, 6)
	build_open_room(origin, 3, 3, 2.4)
	spawn_zone_sign("YOUR APARTMENT", Vector3(-12.4, 3.7, 7.2), Color(0.65, 0.88, 1.0))

	# Rug, Bed, Laptop Desk, Practice Desk, Bookcase, Plant, Lamp
	spawn_glb("interiors/rugRectangle.glb", Vector3(-14.2, 0.06, 8.6), Vector3.ZERO, Vector3(2.2, 1.5, 2.2))
	spawn_glb("furniture/bedSingle.glb", Vector3(-15.5, 0.25, 10.6), Vector3(0, 90, 0), Vector3(1.8, 1.8, 1.8), Vector3(2.0, 1.0, 2.6), Vector3(1.2, 0.5, -1.0))
	spawn_glb("furniture/desk.glb", Vector3(-15.3, 0.06, 5.8), Vector3.ZERO, Vector3(2.1, 2.1, 2.1), Vector3(1.6, 1.0, 1.2), Vector3(0.8, 0.5, -0.5))
	spawn_glb("furniture/chairDesk.glb", Vector3(-14.6, 0.06, 6.6), Vector3(0, 180, 0), Vector3(2.0, 2.0, 2.0))
	spawn_glb("props/laptop.glb", Vector3(-14.8, 0.86, 5.5), Vector3.ZERO, Vector3(0.75, 0.75, 0.75))

	spawn_glb("furniture/desk.glb", Vector3(-11.8, 0.06, 5.8), Vector3.ZERO, Vector3(2.1, 2.1, 2.1), Vector3(1.6, 1.0, 1.2), Vector3(0.8, 0.5, -0.5))
	spawn_glb("props/computerScreen.glb", Vector3(-11.3, 0.86, 5.4), Vector3.ZERO, Vector3(1.5, 1.5, 1.5))
	spawn_glb("props/computerKeyboard.glb", Vector3(-11.3, 0.86, 5.75), Vector3.ZERO, Vector3(1.5, 1.5, 1.5))

	spawn_glb("furniture/bookcaseOpen.glb", Vector3(-15.6, 0.06, 7.6), Vector3(0, 90, 0), Vector3(2.0, 2.0, 2.0))
	spawn_glb("props/pottedPlant.glb", Vector3(-9.4, 0.06, 4.4), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("interiors/rugDoormat.glb", Vector3(-9.3, 0.07, 9.8), Vector3(0, 90, 0), Vector3(2.0, 1.5, 2.0))

func _build_coworking() -> void:
	# Walkable Coworking patio + building backdrop around (12, 0, 8)
	var origin := Vector3(10, 0, 6)
	for ix in range(4):
		for iz in range(3):
			spawn_glb("interiors/floorFull.glb", origin + Vector3(ix * 2.4, 0.02, iz * 2.4), Vector3.ZERO, Vector3(2.4, 1.0, 2.4))
	spawn_glb("buildings/building-c.glb", Vector3(14.5, 0, 14.5), Vector3(0, 180, 0), Vector3(5.5, 5.5, 5.5), Vector3(5.5, 6.0, 5.5), Vector3(0, 3.0, 0))
	spawn_glb("buildings/detail-overhang-wide.glb", Vector3(14.5, 2.5, 11.4), Vector3(0, 180, 0), Vector3(5.5, 5.5, 5.5))
	spawn_zone_sign("COWORKING SPACE", Vector3(14.5, 3.8, 7.2), Color(0.55, 0.95, 0.78))

	spawn_glb("furniture/deskCorner.glb", Vector3(11.4, 0.06, 7.2), Vector3.ZERO, Vector3(2.1, 2.1, 2.1), Vector3(1.8, 1.0, 1.5), Vector3(0.7, 0.5, -0.7))
	spawn_glb("props/computerScreen.glb", Vector3(12.0, 0.86, 6.7), Vector3.ZERO, Vector3(1.5, 1.5, 1.5))
	spawn_glb("furniture/loungeSofa.glb", Vector3(16.0, 0.06, 8.2), Vector3(0, -90, 0), Vector3(2.0, 2.0, 2.0))
	spawn_glb("props/pottedPlant.glb", Vector3(18.0, 0.06, 6.0), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))

func _build_cafe() -> void:
	# Corner Cafe patio around (16, 0, -5)
	for ix in range(3):
		for iz in range(2):
			spawn_glb("interiors/floorFull.glb", Vector3(19 + ix * 2.4, 0.02, -6 + iz * 2.4), Vector3.ZERO, Vector3(2.4, 1.0, 2.4))
	spawn_glb("buildings/building-b.glb", Vector3(24, 0, -10.5), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 6.0, 5.5), Vector3(0, 3.0, 0))
	spawn_glb("buildings/detail-awning-wide.glb", Vector3(24, 2.3, -7.2), Vector3.ZERO, Vector3(5.5, 5.5, 5.5))
	spawn_glb("buildings/detail-parasol-a.glb", Vector3(20.5, 0.06, -5.2), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_zone_sign("CORNER CAFE", Vector3(22.5, 3.8, -6.5), Color(0.98, 0.78, 0.44))

	spawn_glb("interiors/kitchenBar.glb", Vector3(22.5, 0.06, -6.2), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("props/kitchenCoffeeMachine.glb", Vector3(23.1, 0.9, -6.5), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("furniture/tableRound.glb", Vector3(19.8, 0.56, -4.6), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("furniture/chair.glb", Vector3(19.2, 0.06, -5.0), Vector3(0, 45, 0), Vector3(2.0, 2.0, 2.0))

func _spawn_interactables_and_npcs() -> void:
	spawn_interactable("res://scripts/laptop.gd", "Laptop", Vector3(-14.5, 0.9, 5.8))
	spawn_interactable("res://scripts/practice_desk.gd", "PracticeDesk", Vector3(-11.0, 0.9, 5.8))
	spawn_interactable("res://scripts/bed.gd", "Bed", Vector3(-14.2, 0.7, 9.6))
	spawn_interactable("res://scripts/ending_trigger.gd", "EndingTrigger", Vector3(-8.8, 0.6, 9.4))

	spawn_interactable("res://scripts/npc_sam.gd", "Sam", Vector3(-6.0, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_zone_sign("SAM'S SHOP", Vector3(-6.0, 3.5, -6.8), Color(0.98, 0.86, 0.55))

	spawn_interactable("res://scripts/prototype_desk.gd", "PrototypeDesk", Vector3(12.2, 0.9, 6.8))
	spawn_interactable("res://scripts/npc_maya.gd", "Maya", Vector3(15.6, 0.0, 6.2), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/customer.gd", "Customer", Vector3(20.6, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/cafe_barista.gd", "Barista", Vector3(23.5, 0.0, -5.2), Vector3(2.2, 2.2, 2.2), 2.1)
