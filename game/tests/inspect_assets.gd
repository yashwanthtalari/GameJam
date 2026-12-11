extends SceneTree

## Dev tool: prints the node tree, world-space AABB and materials of GLB models
## so level code can be laid out against real dimensions.
## Headless:  godot --headless --path . -s tests/inspect_assets.gd [subdir/name.glb ...]

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var files: Array = args
	if files.is_empty():
		for dir in ["interiors", "furniture", "props"]:
			for f in DirAccess.get_files_at("res://assets/models/" + dir):
				if f.ends_with(".glb"):
					files.append(dir + "/" + f)
	for rel in files:
		var path: String = "res://assets/models/" + rel
		if not ResourceLoader.exists(path):
			print("MISSING ", rel)
			continue
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		root.add_child(inst)
		var aabb := _world_aabb(inst)
		print("%s | size=%s | min=%s" % [rel, _v(aabb.size), _v(aabb.position)])
		_dump(inst, 1)
		inst.free()
	quit(0)

func _v(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]

func _world_aabb(node: Node) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh:
			var mi := n as MeshInstance3D
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			if first:
				out = ab
				first = false
			else:
				out = out.merge(ab)
		for c in n.get_children():
			stack.append(c)
	return out

func _dump(node: Node, depth: int) -> void:
	if node is MeshInstance3D and node.mesh:
		var mi := node as MeshInstance3D
		var names: Array[String] = []
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var desc := "NULL"
			if m is BaseMaterial3D:
				var bm := m as BaseMaterial3D
				desc = "%s(%s)" % [bm.resource_name, bm.albedo_color.to_html()]
			elif m != null:
				desc = m.resource_name + "(" + m.get_class() + ")"
			names.append(desc)
		print("  %s%s [%s] %s" % ["  ".repeat(depth), mi.name, _v(mi.mesh.get_aabb().size), ", ".join(names)])
	for c in node.get_children():
		_dump(c, depth + 1)
