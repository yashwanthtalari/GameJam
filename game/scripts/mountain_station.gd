extends "res://scripts/interactable.gd"

## Park Trailhead signpost: the entry point to Mountain Trekking, a pixelated 2D
## hanging-climb minigame (trek_minigame.gd). Choosing "Let's go trekking!" opens
## the climb; the summit rewards are granted by main.gd on trek_finished.

func _ready() -> void:
	prompt = "Press E — Go Trekking"
	badge_visible_distance = 6.5
	super._ready()
	_build_signpost()
	_refresh_badge()

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m

func _build_signpost() -> void:
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.16, 1.7, 0.16)
	post.mesh = pm
	post.material_override = _mat(Color(0.42, 0.3, 0.18))
	post.position = Vector3(0, 0.85, 0)
	add_child(post)
	for i in 2:
		var plank := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.15, 0.26, 0.05)
		plank.mesh = bm
		plank.material_override = _mat(Color(0.55, 0.4, 0.24) if i == 0 else Color(0.62, 0.46, 0.28))
		plank.position = Vector3(0.18 if i == 0 else -0.14, 1.45 - float(i) * 0.34, 0.03)
		plank.rotation.y = deg_to_rad(-18.0 if i == 0 else 24.0)
		add_child(plank)

func _refresh_badge() -> void:
	if not label3d:
		return
	var summits := int(GameState.get_memory("trek", "summits", 0))
	label3d.text = "Trailhead [!] Summits: %d" % summits if summits > 0 else "Trailhead — Go Trekking [!]"

func _do_interact() -> void:
	var summits := int(GameState.get_memory("trek", "summits", 0))
	var heads_up := "See that cliff past the park? Handholds all the way up, and the wind gets serious near the top. Swing, grip, breathe — that's the whole sport."
	if summits > 0:
		heads_up = "You've planted your flag on that summit %d time%s. The cliff remembers. So will your forearms." % [summits, "s" if summits > 1 else ""]
	main.start_dialogue({
		"speaker": "Trailhead",
		"role": "Mountain Trekking",
		"pages": [
			heads_up,
			{
				"text": "Climb to the summit flag? (Costs 20 Energy. Reaching the top grows Confidence, Health and Discipline.)",
				"choices": [
					{"label": "Let's go trekking!", "id": "trek"},
					{"label": "Another day", "id": "later"},
				]
			}
		],
		"on_choice": func(cid: String):
			if cid == "trek":
				if not GameState.spend_energy(20):
					AudioManager.play("error")
					GameState.notify("Too tired to climb — rest first (Bed / café).", "warn")
					return
				var mc := get_tree().get_first_node_in_group("main_controller")
				var hud: Node = mc.get("hud") if mc else null
				if hud and hud.get("trek_minigame"):
					hud.trek_minigame.start_trek()
	})
