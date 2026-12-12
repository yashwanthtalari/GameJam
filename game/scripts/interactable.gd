extends Node3D

## Base interactable supporting proximity prompt, distance-gated Label3D badge, 3D reward popups, and dialogue routing.

@onready var label3d: Label3D = $Label3D
@onready var area: Area3D = $Area3D
@export var prompt := "Press E"
@export var badge_text := ""
@export var badge_visible_distance := 5.6

var player_inside := false
var main: Node3D
var _player_ref: Node3D = null

func _ready() -> void:
	main = get_tree().get_first_node_in_group("main_controller")
	if not main:
		main = get_tree().current_scene
	_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if area:
		area.body_entered.connect(_on_body_entered)
		area.body_exited.connect(_on_body_exited)
	if label3d:
		label3d.text = badge_text if badge_text != "" else prompt
	GameState.state_changed.connect(_on_state_changed)
	_refresh_badge()
	_tint_badge()
	_update_badge_visibility()

func _process(_delta: float) -> void:
	_update_badge_visibility()

func _update_badge_visibility() -> void:
	if not label3d:
		return
	if GameState.ui_blocking:
		label3d.visible = false
		return
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	if not _player_ref:
		label3d.visible = false
		return
	var dist_sq := global_position.distance_squared_to(_player_ref.global_position)
	label3d.visible = player_inside or dist_sq <= (badge_visible_distance * badge_visible_distance)

func _on_state_changed() -> void:
	_refresh_badge()
	_tint_badge()

func _refresh_badge() -> void:
	pass

func _tint_badge() -> void:
	if not label3d:
		return
	var txt := label3d.text
	if txt.contains("[!]") or txt.contains("[! "):
		label3d.modulate = Color(1.0, 0.88, 0.42)
	elif txt.contains("[✓]") or txt.contains("[✓"):
		label3d.modulate = Color(0.62, 0.96, 0.72)
	else:
		label3d.modulate = Color(0.95, 0.96, 0.99)

func _on_body_entered(body: Node) -> void:
	if body.name == "Player":
		player_inside = true
		if main:
			main.nearby_interactable = self
			main.set_prompt(prompt)

func _on_body_exited(body: Node) -> void:
	if body.name == "Player":
		player_inside = false
		if main and main.nearby_interactable == self:
			main.nearby_interactable = null
			main.set_prompt("")

func interact() -> void:
	AudioManager.play("click", -8.0)
	_do_interact()

func _do_interact() -> void:
	pass

static var _heart_tex: ImageTexture = null

## Procedural pink heart sprite (implicit-curve SDF), cached once. No font glyph risk.
static func heart_texture() -> ImageTexture:
	if _heart_tex != null:
		return _heart_tex
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var px := (float(x) / size - 0.5) * 2.0
			var py := (0.5 - float(y) / size) * 2.0
			# Classic heart implicit curve: (x² + y² − 1)³ − x²y³ < 0 is inside.
			var v := pow(px * px + py * py - 1.0, 3.0) - px * px * py * py * py
			var a := clampf(-v * 5.0 + 0.55, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.45, 0.62, a))
	_heart_tex = ImageTexture.create_from_image(img)
	return _heart_tex

## Quick joyful heart burst above this interactable — the "thank you!" moment when
## the player changes someone's life. Six billboards drift up, spin, and fade in ~1.1 s.
func spawn_hearts(count: int = 6) -> void:
	var tex := heart_texture()
	for i in count:
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spr.pixel_size = 0.006
		spr.render_priority = 4
		spr.no_depth_test = true
		spr.modulate = Color(1.0, 0.55, 0.7, 1.0)
		var ang := TAU * float(i) / float(maxi(count, 1)) + randf_range(-0.3, 0.3)
		spr.position = Vector3(cos(ang) * 0.25, 1.9 + randf_range(0.0, 0.25), sin(ang) * 0.25)
		add_child(spr)
		var tw := spr.create_tween()
		tw.set_parallel(true)
		tw.tween_property(spr, "position:y", spr.position.y + randf_range(0.85, 1.25), 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "position:x", spr.position.x + cos(ang) * randf_range(0.25, 0.5), 1.1)
		tw.tween_property(spr, "position:z", spr.position.z + sin(ang) * randf_range(0.25, 0.5), 1.1)
		var sc := randf_range(0.55, 0.95)
		tw.tween_property(spr, "scale", Vector3(sc, sc, sc), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(spr, "modulate:a", 0.0, 0.55).set_delay(0.55)
		tw.set_parallel(false)
		tw.tween_callback(spr.queue_free)

func spawn_popup(text: String, tint: Color = Color(1.0, 0.88, 0.42)) -> void:
	var pop := Label3D.new()
	pop.text = text
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = 38
	pop.pixel_size = 0.0045
	pop.outline_size = 8
	pop.outline_modulate = Color(0.05, 0.07, 0.1, 0.95)
	pop.outline_render_priority = 1
	pop.render_priority = 3
	pop.no_depth_test = true
	pop.modulate = tint
	pop.position = Vector3(0.0, 2.0, 0.0)
	add_child(pop)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "position:y", 3.1, 1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 1.15).set_delay(0.25)
	tw.set_parallel(false)
	tw.tween_callback(pop.queue_free)
