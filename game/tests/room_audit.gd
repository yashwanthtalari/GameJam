extends SceneTree

## 3D-world alignment probe (pure geometry, runs headless).
## For every small prop in the L1 apartment + L2 loft, computes its world AABB
## and finds the best supporting surface beneath it (top just below prop bottom,
## footprint containing the prop centre). Reports gap + surface per prop.
## MISALIGNED = floating (>9 cm above) or buried (<-9 cm) or no surface at all
## (props resting on the floor slab are fine — floor is a valid surface).

var failures := 0
var _surfaces: Array = []  # {name, aabb}

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		printerr("FAIL: " + msg)

func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame

func _merged_aabb(root_node: Node) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [root_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				var ga: AABB = mi.global_transform * mi.mesh.get_aabb()
				if first:
					result = ga
					first = false
				else:
					result = result.merge(ga)
		for c in n.get_children():
			stack.append(c)
	return result

## Collect top-level placed subtrees (children of the level's room groups).
func _collect(level: Node, out: Array) -> void:
	# Furniture/props live under named containers; walk 3 levels deep.
	var frontier: Array = [level]
	for depth in 3:
		var next: Array = []
		for n in frontier:
			for c in (n as Node).get_children():
				next.append(c)
				out.append(c)
		frontier = next

func _audit_room(level: Node, room_label: String, prop_hints: Array, room_rect: Rect2) -> void:
	print("--- %s ---" % room_label)
	var nodes: Array = []
	_collect(level, nodes)
	# Surfaces: every subtree whose name hints furniture/structure.
	var surf_hints := ["desk", "sideTable", "kitchenBar", "bookcase", "BookCase", "tableCoffee", "tableRound", "bedSingle", "loungeChair", "WoodFloor", "floor", "Floor"]
	_surfaces.clear()
	for n in nodes:
		if n is Node3D:
			var nm := (n as Node3D).name
			for h in surf_hints:
				if h.to_lower() in nm.to_lower():
					_surfaces.append({"name": nm, "aabb": _merged_aabb(n)})
					break
	# Props: check each placed small prop against best surface beneath it.
	var checked := 0
	for n in nodes:
		if not (n is Node3D):
			continue
		var nm := (n as Node).name
		var hit := false
		for h in prop_hints:
			if h.to_lower() in nm.to_lower():
				hit = true
				break
		if not hit:
			continue
		checked += 1
		var pa := _merged_aabb(n)
		if pa.size == Vector3.ZERO:
			continue
		# Audit scope: furniture-top props only. Floor-standing (bottom ~0) and
		# wall-shelf items (bottom > 1.45) are placed by design; big furniture
		# itself (height > 0.9) is a surface, not a prop.
		if pa.position.y < 0.12 or pa.position.y > 1.45 or pa.size.y > 1.6:
			continue
		var pc := Vector3(pa.position.x + pa.size.x * 0.5, pa.position.y, pa.position.z + pa.size.z * 0.5)
		# Scope: only props inside the home-room rectangle (street/café/coworking
		# props use other surfaces and were false-flagging the room audit).
		if pc.x < room_rect.position.x or pc.x > room_rect.end.x or pc.z < room_rect.position.y or pc.z > room_rect.end.y:
			continue
		var best_name := "NONE"
		var best_gap := 999.0
		var best_abs := 999.0
		for s in _surfaces:
			var sa: AABB = s["aabb"]
			if sa.size == Vector3.ZERO:
				continue
			# Centre must lie over the surface footprint (small props may overhang edges slightly — allow 6 cm).
			if pc.x < sa.position.x - 0.06 or pc.x > sa.end.x + 0.06 or pc.z < sa.position.z - 0.06 or pc.z > sa.end.z + 0.06:
				continue
			var gap: float = pa.position.y - sa.end.y
			if absf(gap) < best_abs:
				best_abs = absf(gap)
				best_gap = gap
				best_name = str(s["name"])
		var ok := best_gap >= -0.09 and best_gap <= 0.09
		print("PROP %-34s bottom=%.2f surface=%s gap=%+.2f %s" % [nm, pa.position.y, best_name, best_gap, "OK" if ok else "MISALIGNED"])
		if not ok:
			failures += 1
	print("%s: %d props audited, best-surface misses=%d" % [room_label, checked, failures])

## Dump merged AABBs of named furniture subtrees (first match each) to see real
## footprints — used to resolve suspected overlaps (bed/kitchen/sideTable corner).
func _dump(level: Node, names: Array) -> void:
	var nodes: Array = []
	_collect(level, nodes)
	for want in names:
		for n in nodes:
			if n is Node3D and str(want).to_lower() in (n as Node).name.to_lower():
				var a := _merged_aabb(n)
				print("FOOTPRINT %-18s pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f)" % [str(want), a.position.x, a.position.y, a.position.z, a.size.x, a.size.y, a.size.z])
				break

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var GS: Node = root.get_node("GameState")
	var main: Node3D = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _settle(8)
	main.hud.hide_start_screen()

	var prop_hints := ["laptop", "computerKeyboard", "computerMouse", "books", "plantSmall", "radio", "lamp", "mug", "plate", "croissant", "cup-coffee", "trashcan", "coatRack"]

	GS.reset_for_level1()
	main._load_level(1, false)
	await _settle(10)
	_dump(main._active_level_node, ["bedSingle", "sideTable", "kitchenBar", "kitchenBarEnd", "desk", "loungeChair", "tableCoffee", "bookcaseClosed", "BookCaseBooks"])
	_audit_room(main._active_level_node, "L1 APARTMENT", prop_hints, Rect2(-16.02, 5.22, 7.2, 7.2))

	main._on_start_level_requested(2)
	await _settle(10)
	_dump(main._active_level_node, ["deskCorner", "sideTable", "tableRound", "bedDouble"])
	_audit_room(main._active_level_node, "L2 LOFT", prop_hints, Rect2(-18.0, 5.2, 7.2, 7.2))

	print("ROOM AUDIT SUMMARY: failures=%d" % failures)
	main.free()
	await _settle()
	quit(1 if failures > 0 else 0)
