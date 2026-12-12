extends SceneTree

## Pixel-trek render probe (WINDOWED): starts the trek minigame directly, waits
## for real frames, captures mid-climb + summit, and reports center-pixel color
## so we know the cliff actually paints (not just the navy base).

var failures := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: " + msg)
	else:
		failures += 1
		printerr("FAIL: " + msg)

func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://_testshots/tour/%s.png" % label))
	print("SHOT ", label)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var main: Node3D = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _settle(8)
	main.hud.hide_start_screen()
	var trek: Node = main.hud.trek_minigame
	trek.start_trek()
	await _settle(30)
	await _shot("19d_mountain_base")
	_check(trek._canvas.size.x > 100.0, "Trek canvas has real size (%s)" % str(trek._canvas.size))
	# Grip up a few holds, then capture mid-climb.
	for i in 4:
		trek._try_grip()
		await _settle(24)
	await _shot("19e_mountain_trail")
	# Sample the center pixel: expect cliff-brown strata, not navy base.
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var c: Color = img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	var is_cliff := c.r > 0.3 and c.r < 0.75 and c.g > 0.2
	_check(is_cliff, "Center pixel is cliff rock (%s)" % str(c))
	_check(trek._holds.size() >= 20, "Course has %d holds (grid-snapped)" % trek._holds.size())
	print("PIXEL SUMMARY: failures=%d" % failures)
	main.free()
	await _settle()
	quit(1 if failures > 0 else 0)
