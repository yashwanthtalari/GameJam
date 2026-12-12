extends SceneTree

## Character customization validation (WINDOWED — needs the 3D preview to render).
## Opens the customizer from the title screen, applies a preset + a swatch,
## verifies GameState appearance persistence through save/load and reset,
## captures the title + customize screens, and closes back to title.
## Run:  godot --path game -s res://tests/test_customize.gd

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
	var GS: Node = root.get_node("GameState")
	var main: Node3D = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _settle(10)

	# Title screen visible with the fixed logo.
	await _shot("01_title")
	_check(main.hud.start_overlay.visible, "Title screen shows at boot")

	# Open customizer from title.
	main.hud.open_customize("start")
	await _settle(30)
	var ov: Node = main.hud.customize_overlay
	_check(ov != null and ov.visible, "Customize overlay opens from title")
	_check(not main.hud.start_overlay.visible, "Title hides behind customizer")
	await _shot("30_customize")

	# Apply a preset, then a single swatch change.
	ov._apply_preset("Sunset Pop")
	await _settle(6)
	var look: Dictionary = GS.get_appearance()
	_check(str(look.get("Shirt", "")) == "#e74c3c", "Preset applied (Shirt=%s)" % str(look.get("Shirt")))
	GS.set_appearance("Hair", "#274268")
	_check(str(GS.get_appearance().get("Hair")) == "#274268", "Swatch change saved")

	# Persistence: save + load keeps the look; reset keeps identity too.
	GS.save_progress()
	var saved_shirt := str(GS.get_appearance().get("Shirt"))
	GS.load_progress()
	_check(str(GS.get_appearance().get("Shirt")) == saved_shirt, "Appearance persists through save/load")
	GS.reset_for_level1()
	_check(str(GS.get_appearance().get("Shirt")) == saved_shirt, "Appearance survives new-run reset")

	# Randomize changes at least one slot.
	var before := str(GS.get_appearance().get("Shirt"))
	for i in 6:
		ov._randomize()
		if str(GS.get_appearance().get("Shirt")) != before:
			break
	_check(str(GS.get_appearance().get("Shirt")) != before, "Randomize changes the look")

	# Close returns to title, input released appropriately.
	ov.close_customize()
	await _settle(8)
	_check(not ov.visible, "Customizer closes")
	_check(main.hud.start_overlay.visible, "Returns to title screen")

	# Restore default look so the shipped save isn't garish for the next player.
	for slot in ["Skin", "Hair", "Shirt", "Pants"]:
		GS.set_appearance(slot, str(GS.DEFAULT_APPEARANCE[slot]))
	GS.save_save()

	print("CUSTOMIZE SUMMARY: failures=%d" % failures)
	main.free()
	await _settle()
	quit(1 if failures > 0 else 0)
