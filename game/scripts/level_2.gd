extends "res://scripts/level_base.gd"

## Level 2: Growing Momentum (Downtown Loft, Boutique Shop, Coworking Hub, Tech Hub Studio, Corner Cafe).

func _ready() -> void:
	spawn_ground(Vector2(76, 58), Color(0.24, 0.27, 0.31))
	_build_downtown_streets()
	_build_loft()
	_build_boutique()
	_build_coworking_hub()
	_build_tech_hub()
	_build_downtown_cafe()
	_spawn_interactables_and_npcs()

func _build_downtown_streets() -> void:
	for x in range(-24, 36, 6):
		var m := "roads/road-intersection.glb" if x == 6 else ("roads/road-crossing.glb" if x == -6 or x == 18 else "roads/road-straight.glb")
		spawn_glb(m, Vector3(x, 0.01, 0), Vector3(0, 90, 0), Vector3(6, 1, 6))
	for z in [-18, -12, -6, 6, 12, 18]:
		spawn_glb("roads/road-straight.glb", Vector3(6, 0.01, z), Vector3.ZERO, Vector3(6, 1, 6))

	spawn_glb("roads/traffic-light.glb", Vector3(2.5, 0, -3.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_glb("roads/light-square-double.glb", Vector3(-10, 0, -3.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_glb("roads/light-square-double.glb", Vector3(16, 0, -3.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))

	# Downtown skyline backdrop
	spawn_glb("buildings/building-skyscraper-a.glb", Vector3(-2, 0, -16), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 10.0, 5.5), Vector3(0, 5.0, 0))
	spawn_glb("buildings/building-skyscraper-b.glb", Vector3(14, 0, -16), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 10.0, 5.5), Vector3(0, 5.0, 0))
	spawn_glb("buildings/building-h.glb", Vector3(-18, 0, -12), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 7.0, 5.5), Vector3(0, 3.5, 0))
	spawn_glb("buildings/tree-small.glb", Vector3(-2, 0, 5.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_glb("buildings/tree-large.glb", Vector3(1, 0, -6.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))

func _build_loft() -> void:
	var origin := Vector3(-18, 0, 6)
	build_open_room(origin, 3, 3, 2.4)
	spawn_zone_sign("YOUR DOWNTOWN LOFT", Vector3(-14.4, 3.8, 7.2), Color(0.65, 0.88, 1.0))
	spawn_glb("interiors/rugRound.glb", Vector3(-15.0, 0.06, 8.8), Vector3.ZERO, Vector3(2.4, 1.5, 2.4))
	spawn_glb("furniture/bedDouble.glb", Vector3(-17.4, 0.25, 10.6), Vector3(0, 90, 0), Vector3(1.7, 1.7, 1.7), Vector3(2.4, 1.0, 2.6), Vector3(1.2, 0.5, -1.0))
	spawn_glb("furniture/deskCorner.glb", Vector3(-17.2, 0.06, 5.8), Vector3.ZERO, Vector3(2.1, 2.1, 2.1), Vector3(1.8, 1.0, 1.5), Vector3(0.7, 0.5, -0.6))
	spawn_glb("props/laptop.glb", Vector3(-16.6, 0.86, 5.4), Vector3.ZERO, Vector3(0.75, 0.75, 0.75))
	spawn_glb("props/televisionModern.glb", Vector3(-13.2, 0.06, 5.2), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("interiors/rugDoormat.glb", Vector3(-11.3, 0.07, 9.8), Vector3(0, 90, 0), Vector3(2.0, 1.5, 2.0))

func _build_boutique() -> void:
	spawn_glb("buildings/building-f.glb", Vector3(-9, 0, -10), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 6.5, 5.5), Vector3(0, 3.2, 0))
	spawn_glb("buildings/detail-awning.glb", Vector3(-9, 2.3, -6.6), Vector3.ZERO, Vector3(5.5, 5.5, 5.5))
	spawn_zone_sign("ALEX'S BOUTIQUE", Vector3(-9, 3.8, -5.2), Color(0.98, 0.72, 0.88))

func _build_coworking_hub() -> void:
	var origin := Vector3(11, 0, 6)
	for ix in range(4):
		for iz in range(3):
			spawn_glb("interiors/floorFull.glb", origin + Vector3(ix * 2.4, 0.02, iz * 2.4), Vector3.ZERO, Vector3(2.4, 1.0, 2.4))
	spawn_glb("buildings/building-d.glb", Vector3(15.5, 0, 14.5), Vector3(0, 180, 0), Vector3(5.5, 5.5, 5.5), Vector3(5.5, 6.5, 5.5), Vector3(0, 3.2, 0))
	spawn_zone_sign("COWORKING HUB & GIG BOARD", Vector3(15.5, 3.9, 7.2), Color(0.55, 0.95, 0.78))
	spawn_glb("furniture/desk.glb", Vector3(12.2, 0.06, 6.6), Vector3.ZERO, Vector3(2.1, 2.1, 2.1), Vector3(1.6, 1.0, 1.2), Vector3(0.8, 0.5, -0.5))
	spawn_glb("props/computerScreen.glb", Vector3(12.8, 0.86, 6.2), Vector3.ZERO, Vector3(1.5, 1.5, 1.5))
	spawn_glb("furniture/loungeSofa.glb", Vector3(17.0, 0.06, 8.2), Vector3(0, -90, 0), Vector3(2.0, 2.0, 2.0))

func _build_tech_hub() -> void:
	spawn_glb("buildings/building-k.glb", Vector3(26, 0, 10), Vector3(0, -90, 0), Vector3(5.5, 5.5, 5.5), Vector3(5.5, 7.0, 5.5), Vector3(0, 3.5, 0))
	spawn_glb("buildings/detail-overhang-wide.glb", Vector3(22.6, 2.5, 10), Vector3(0, -90, 0), Vector3(5.5, 5.5, 5.5))
	spawn_zone_sign("TECH HUB STUDIO", Vector3(22.2, 3.9, 10), Color(0.62, 0.86, 1.0))

func _build_downtown_cafe() -> void:
	for ix in range(3):
		for iz in range(2):
			spawn_glb("interiors/floorFull.glb", Vector3(18 + ix * 2.4, 0.02, -7 + iz * 2.4), Vector3.ZERO, Vector3(2.4, 1.0, 2.4))
	spawn_glb("buildings/building-b.glb", Vector3(23, 0, -11.5), Vector3.ZERO, Vector3(5.5, 5.5, 5.5), Vector3(5.5, 6.0, 5.5), Vector3(0, 3.0, 0))
	spawn_glb("buildings/detail-parasol-b.glb", Vector3(19.5, 0.06, -5.5), Vector3.ZERO, Vector3(4.5, 4.5, 4.5))
	spawn_zone_sign("DOWNTOWN ESPRESSO BAR", Vector3(21.5, 3.8, -7.2), Color(0.98, 0.78, 0.44))
	spawn_glb("interiors/kitchenBar.glb", Vector3(21.5, 0.06, -7.0), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))
	spawn_glb("props/kitchenCoffeeMachine.glb", Vector3(22.1, 0.9, -7.3), Vector3.ZERO, Vector3(2.0, 2.0, 2.0))

func _spawn_interactables_and_npcs() -> void:
	spawn_interactable("res://scripts/laptop.gd", "Laptop", Vector3(-16.5, 0.9, 5.8))
	spawn_interactable("res://scripts/bed.gd", "Bed", Vector3(-16.0, 0.7, 9.6))
	spawn_interactable("res://scripts/ending_trigger.gd", "EndingTrigger", Vector3(-10.8, 0.6, 9.4))

	spawn_interactable("res://scripts/npc_alex.gd", "Alex", Vector3(-9.0, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/npc_sam.gd", "Sam", Vector3(-1.5, 0.0, -5.0), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/prototype_desk.gd", "PrototypeDesk", Vector3(13.0, 0.9, 6.4))
	spawn_interactable("res://scripts/npc_maya.gd", "Maya", Vector3(15.8, 0.0, 6.0), Vector3(2.4, 2.2, 2.4), 2.1)
	spawn_interactable("res://scripts/npc_leo.gd", "Leo", Vector3(18.2, 0.0, 7.6), Vector3(2.4, 2.2, 2.4), 2.1)

	spawn_interactable("res://scripts/npc_priya.gd", "Priya", Vector3(21.6, 0.0, 10.0), Vector3(2.6, 2.2, 2.6), 2.1)
	spawn_interactable("res://scripts/cafe_barista.gd", "Barista", Vector3(22.5, 0.0, -5.6), Vector3(2.2, 2.2, 2.2), 2.1)
