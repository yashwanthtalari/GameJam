extends SceneTree

## Rune Stone validation (WINDOWED): stone exists in the park, face texture is
## loaded + emissive, kneel ritual pays out once per day, second kneel is lore-only.
## Run:  godot --path game -s res://tests/test_rune.gd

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
	await _settle(8)
	main.hud.hide_start_screen()
	GS.reset_for_level1()
	main._load_level(1, false)
	await _settle(10)

	var stone: Node = main._active_level_node.get_node_or_null("RuneStone")
	_check(stone != null, "Rune Stone stands in the park")
	if stone:
		_check(stone.has_method("_kneel_today"), "Stone ritual logic present")
		_check(stone._face_mat != null and stone._face_mat.emission_enabled, "Stone face is emissive (glowing engraving)")
		_check(stone._glow_light != null, "Rim/glow light built")
		# Face-on hero framing like the reference shot.
		var player: CharacterBody3D = main.get_node("Player")
		player.global_position = Vector3(24.6, 1.0, 19.4)
		player.velocity = Vector3.ZERO
		player.rotation = Vector3(0, atan2(-(23.8 - 24.6), -(24.4 - 19.4)), 0)
		await _settle(30)
		await _shot("31_rune_stone")

		# First kneel: rewards land.
		var xp_before := int(GS.xp)
		stone.interact()
		await _settle(12)
		_check(int(GS.xp) > xp_before, "Kneeling grants XP (%d -> %d)" % [xp_before, int(GS.xp)])
		_check(stone._kneel_today(), "Daily kneel recorded")
		await _shot("31b_rune_kneel")
		if main.hud.dialogue_box.is_open():
			main.hud.dialogue_box.close()
			await _settle(3)

		# Second kneel same day: no double payout.
		var xp2 := int(GS.xp)
		stone.interact()
		await _settle(10)
		_check(int(GS.xp) == xp2, "Second kneel same day pays nothing")
		if main.hud.dialogue_box.is_open():
			main.hud.dialogue_box.close()

	print("RUNE SUMMARY: failures=%d" % failures)
	main.free()
	await _settle()
	quit(1 if failures > 0 else 0)
