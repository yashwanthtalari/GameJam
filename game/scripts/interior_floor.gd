extends "res://scripts/level_base.gd"

## Modular building interior & floor scene instantiated dynamically by MainController.
## Reads building_id & floor_id from BuildingRegistry so only one interior floor is loaded at a time.

const BuildingRegistry := preload("res://scripts/building_registry.gd")

@export var building_id := "apex_tower"
@export var floor_id := "floor_1"

var _built := false

func setup(b_id: String, f_id: String) -> void:
	building_id = b_id
	floor_id = f_id

func _ready() -> void:
	if not _built:
		_built = true
		_build_floor_environment()

func _build_floor_environment() -> void:
	var b := BuildingRegistry.get_building(building_id)
	var fl := BuildingRegistry.get_floor(building_id, floor_id)
	var is_exchange := (building_id == "stock_exchange")
	var is_exec := (floor_id == "floor_3")

	# Floor slab (layer 1 so Player stands solidly while interior walls use INTERIOR_LAYER = 2)
	var floor_col := Color(0.20, 0.25, 0.30) if is_exchange else (Color(0.28, 0.24, 0.21) if is_exec else Color(0.76, 0.72, 0.66))
	spawn_prop_box(Vector3(0.0, -0.25, 0.0), Vector3(17.0, 0.5, 14.0), floor_col, Vector3.ZERO, 0.72)
	add_box_collider(AABB(Vector3(-8.5, -0.5, -7.0), Vector3(17.0, 0.5, 14.0)), 1)

	# Perimeter walls (INTERIOR_LAYER keeps diorama camera clean from above)
	var wall_col := Color(0.25, 0.31, 0.38) if is_exchange else (Color(0.30, 0.28, 0.26) if is_exec else Color(0.86, 0.84, 0.80))
	spawn_prop_box(Vector3(0.0, 1.9, -6.9), Vector3(17.0, 3.8, 0.3), wall_col)
	spawn_prop_box(Vector3(-8.4, 1.9, 0.0), Vector3(0.3, 3.8, 14.0), wall_col)
	spawn_prop_box(Vector3(8.4, 1.9, 0.0), Vector3(0.3, 3.8, 14.0), wall_col)
	add_box_collider(AABB(Vector3(-8.6, 0.0, -7.1), Vector3(17.2, 4.0, 0.4)), INTERIOR_LAYER)
	add_box_collider(AABB(Vector3(-8.6, 0.0, 6.7), Vector3(17.2, 4.0, 0.4)), INTERIOR_LAYER)
	add_box_collider(AABB(Vector3(-8.6, 0.0, -7.0), Vector3(0.4, 4.0, 14.0)), INTERIOR_LAYER)
	add_box_collider(AABB(Vector3(8.2, 0.0, -7.0), Vector3(0.4, 4.0, 14.0)), INTERIOR_LAYER)

	# Warm overhead interior lighting
	for lx in [-4.5, 0.0, 4.5]:
		var lgt := OmniLight3D.new()
		lgt.position = Vector3(lx, 3.4, -0.5)
		lgt.light_color = Color(0.92, 0.96, 1.0) if is_exchange else Color(1.0, 0.94, 0.84)
		lgt.light_energy = 1.45
		lgt.omni_range = 10.5
		add_child(lgt)

	# Room Header Sign
	var title_txt := "%s — %s" % [str(b.get("name", "Building")), str(fl.get("room_name", "Interior"))]
	spawn_sign(title_txt, Vector3(0.0, 3.05, -6.65), 0.0, Color(1.0, 0.92, 0.62))

	# Furniture & Thematic Decor per Building / Floor
	if is_exchange:
		_decorate_stock_exchange()
	elif floor_id == "floor_1" and building_id == "apex_tower":
		_decorate_lobby()
	elif floor_id == "floor_2":
		_decorate_studio()
	elif floor_id == "floor_3":
		_decorate_executive_suite()
	else:
		_decorate_lab()

	# Elevator / Stairwell & Exit Alcove on West Wall (keeps South camera open & unobstructed)
	spawn_prop_box(Vector3(-8.12, 1.25, 2.2), Vector3(0.18, 2.5, 2.2), Color(0.62, 0.72, 0.82), Vector3.ZERO, 0.3)
	spawn_prop_box(Vector3(-8.02, 1.4, 3.55), Vector3(0.12, 0.32, 0.16), Color(0.45, 0.95, 0.68), Vector3.ZERO, 0.2, 1.4)
	spawn_sign("ELEVATOR & EXIT", Vector3(-7.9, 2.75, 2.2), 90.0, Color(0.85, 0.95, 1.0))
	var elev := spawn_interactable("res://scripts/elevator_door.gd", "ElevatorDoor", Vector3(-6.4, 0.8, 2.2), Vector3(2.6, 2.2, 2.6), 1.9)
	elev.call("configure", building_id, "Elevator / Exit")

	# Spawn Assigned NPCs
	var npc_ids: Array = fl.get("npcs", [])
	var npc_spots := [
		Vector3(-4.2, 0.0, -2.2),
		Vector3(0.0, 0.0, -2.6),
		Vector3(4.2, 0.0, -2.2),
	]
	for i in npc_ids.size():
		var nid := str(npc_ids[i])
		var pos: Vector3 = npc_spots[i % npc_spots.size()]
		var n := spawn_interactable("res://scripts/npc_actor.gd", "NPC_" + nid, pos, Vector3(2.4, 2.2, 2.4), 2.15)
		n.call("configure", nid)

	# Spawn Assigned Interactive Stations
	var stations: Array = fl.get("stations", [])
	var st_spots := [
		Vector3(-2.6, 0.0, 1.6),
		Vector3(4.4, 0.0, 1.6),
		Vector3(0.8, 0.0, -0.2),
	]
	for i in stations.size():
		var sid := str(stations[i])
		var pos: Vector3 = st_spots[i % st_spots.size()]
		place("furniture/desk.glb", pos, 0.0, FURNITURE_SCALE, true)
		add_monitor(pos + Vector3(0.0, 0.78, -0.15), 0.0)
		var st := spawn_interactable("res://scripts/room_station.gd", "Station_" + sid, pos + Vector3(0.0, 0.5, 0.4), Vector3(2.4, 2.0, 2.4), 1.9)
		st.call("configure", sid)

func _decorate_lobby() -> void:
	place("furniture/desk.glb", Vector3(-4.2, 0.0, -3.3), 0.0, FURNITURE_SCALE, true)
	add_monitor(Vector3(-4.2, 0.78, -3.45), 0.0)
	place("furniture/loungeSofa.glb", Vector3(4.6, 0.0, -1.5), -90.0, FURNITURE_SCALE, true)
	place("furniture/tableCoffeeGlassSquare.glb", Vector3(3.1, 0.0, -1.5), 0.0, FURNITURE_SCALE, true)
	add_plant(Vector3(-7.0, 0.0, -5.6), 2.1)
	add_plant(Vector3(7.0, 0.0, -5.6), 2.1)

func _decorate_studio() -> void:
	place("furniture/tableRound.glb", Vector3(0.0, 0.0, -4.0), 0.0, FURNITURE_SCALE, true)
	place("furniture/chairModernCushion.glb", Vector3(-1.1, 0.0, -4.0), 90.0, FURNITURE_SCALE, true)
	place("furniture/chairModernCushion.glb", Vector3(1.1, 0.0, -4.0), -90.0, FURNITURE_SCALE, true)
	place("furniture/bookcaseClosedWide.glb", Vector3(-6.2, 0.0, -5.8), 0.0, FURNITURE_SCALE, true)
	place("furniture/bookcaseClosedWide.glb", Vector3(6.2, 0.0, -5.8), 0.0, FURNITURE_SCALE, true)
	add_plant(Vector3(-7.2, 0.0, 4.2), 2.0)

func _decorate_executive_suite() -> void:
	spawn_prop_box(Vector3(0.0, 0.02, -1.5), Vector3(9.5, 0.04, 7.5), Color(0.16, 0.22, 0.34), Vector3.ZERO, 0.9)
	place("furniture/table.glb", Vector3(0.0, 0.0, -3.6), 0.0, 2.3, true)
	place("furniture/chairDesk.glb", Vector3(0.0, 0.0, -4.7), 0.0, FURNITURE_SCALE, true)
	place("furniture/loungeDesignSofa.glb", Vector3(5.6, 0.0, -2.0), -90.0, FURNITURE_SCALE, true)
	add_plant(Vector3(-7.0, 0.0, -5.6), 2.2)
	add_plant(Vector3(7.0, 0.0, -5.6), 2.2)

func _decorate_stock_exchange() -> void:
	# Glowing financial ticker wall on the back wall
	spawn_prop_box(Vector3(0.0, 2.0, -6.68), Vector3(13.6, 1.0, 0.12), Color(0.08, 0.14, 0.20), Vector3.ZERO, 0.3, 0.0)
	spawn_prop_box(Vector3(0.0, 2.0, -6.60), Vector3(12.8, 0.18, 0.04), Color(0.32, 0.94, 0.62), Vector3.ZERO, 0.2, 1.8)
	spawn_prop_box(Vector3(0.0, 1.65, -6.60), Vector3(12.8, 0.14, 0.04), Color(0.98, 0.78, 0.30), Vector3.ZERO, 0.2, 1.5)
	spawn_sign("LIVE TICKER: KWW ▲   VRC ▲   ACG ◆   LMX ▲   HBL ▼", Vector3(0.0, 2.05, -6.50), 0.0, Color(0.45, 0.98, 0.70))
	place("furniture/bookcaseClosedWide.glb", Vector3(-6.4, 0.0, -5.6), 0.0, FURNITURE_SCALE, true)
	place("furniture/bookcaseClosedWide.glb", Vector3(6.4, 0.0, -5.6), 0.0, FURNITURE_SCALE, true)

func _decorate_lab() -> void:
	place("furniture/bookcaseOpen.glb", Vector3(-6.4, 0.0, -5.6), 0.0, FURNITURE_SCALE, true)
	add_plant(Vector3(6.8, 0.0, -5.6), 2.0)
