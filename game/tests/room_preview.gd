extends SceneTree

## Dev tool: renders fixed review shots of a level (room diorama, top-down, street, player view)
## so layout changes can be checked without playing. Needs a real window:
##   godot --path . -s tests/room_preview.gd -- [1|2] [shot names...]
## Output: _testshots/preview/  (git-ignored)

const OUT_DIR := "res://_testshots/preview"

var main: Node3D
var cam: Camera3D

func _init() -> void:
	call_deferred("_run")

func _shot(label: String, from: Vector3, to: Vector3, fov: float = 45.0) -> void:
	if cam == null:
		cam = Camera3D.new()
		root.add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.fov = fov
	cam.current = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, label]))
	print("SHOT ", label)

func _player_view(label: String, pos: Vector3, yaw_deg: float) -> void:
	var p: CharacterBody3D = main.get_node("Player")
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.rotation = Vector3(0.0, deg_to_rad(yaw_deg), 0.0)
	main.get_node("Player/CamPivot/SpringArm3D/Camera3D").current = true
	for i in 40:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT_DIR, label]))
	var spring: SpringArm3D = main.get_node("Player/CamPivot/SpringArm3D")
	print("SHOT ", label, " spring=", spring.get_hit_length())

func _run() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var level := 2 if "2" in args else 1
	var only: Array = args.filter(func(a): return not (a == "1" or a == "2"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.hud.hide_start_screen()
	main.hud.visible = false
	root.get_node("GameState").reset_for_level1()
	main._load_level(level, false)
	for i in 10:
		await process_frame

	var x0 := -16.0 if level == 1 else -18.0
	var z0 := 5.2
	var cx := x0 + 3.6
	var cz := z0 + 3.6
	var want := func(n: String) -> bool: return only.is_empty() or n in only

	if want.call("room"):
		await _shot("l%d_room_diorama" % level, Vector3(cx + 7.5, 7.5, cz + 8.5), Vector3(cx - 0.3, 0.6, cz - 0.6), 38.0)
	if want.call("front"):
		await _shot("l%d_room_front" % level, Vector3(cx, 3.2, cz + 9.5), Vector3(cx, 1.0, cz - 1.0), 50.0)
	if want.call("top"):
		await _shot("l%d_room_top" % level, Vector3(cx, 16.0, cz + 0.01), Vector3(cx, 0.0, cz), 40.0)
	if want.call("spawn"):
		await _player_view("l%d_spawn" % level, Vector3(cx + 0.1, 1.0, cz + 0.6), 0.0)
	if want.call("street"):
		await _shot("l%d_street" % level, Vector3(-14.0, 9.0, 16.0), Vector3(4.0, 0.0, -2.0), 50.0)
	if want.call("cowork"):
		await _shot("l%d_cowork" % level, Vector3(8.5, 6.0, 15.5), Vector3(13.0, 0.8, 8.0), 50.0)
	if want.call("cafe"):
		await _shot("l%d_cafe" % level, Vector3(17.0, 5.0, 2.5), Vector3(22.0, 0.8, -4.5), 50.0)
	if want.call("wide"):
		await _shot("l%d_wide" % level, Vector3(-30.0, 24.0, 34.0), Vector3(4.0, 0.0, 0.0), 50.0)
	print("PREVIEW_DONE")
	main.free()
	await process_frame
	quit(0)
