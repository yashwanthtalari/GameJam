extends "res://scripts/interactable.gd"

## Base class for animated 3D NPCs with Quaternius character meshes, facing, clean emote return to Idle, and 3D popups.

const CharacterColors := preload("res://scripts/character_colors.gd")

@export var model_file := "Casual2_Male.glb"
@export var npc_display_name := "NPC"
@export var default_anim := "Idle"

var _anim_player: AnimationPlayer = null
var _visual: Node3D = null
var _emote_token := 0

func _ready() -> void:
	badge_visible_distance = 6.8
	super._ready()
	_load_npc_model()

func _load_npc_model() -> void:
	var path := "res://assets/models/characters/" + model_file
	if not ResourceLoader.exists(path):
		return
	var packed: PackedScene = load(path)
	var inst := packed.instantiate()
	inst.name = "CharacterModel"
	inst.scale = Vector3(0.52, 0.52, 0.52)
	add_child(inst)
	CharacterColors.apply(inst, model_file)
	_visual = inst
	_anim_player = _find_anim_player(inst)
	if _anim_player:
		_anim_player.animation_finished.connect(_on_anim_finished)
		_play_default_idle()

func _play_default_idle() -> void:
	if not is_instance_valid(_anim_player) or not _anim_player.has_animation(default_anim):
		return
	var idle := _anim_player.get_animation(default_anim)
	if idle:
		idle.loop_mode = Animation.LOOP_LINEAR
	_anim_player.play(default_anim, 0.2)

func _on_anim_finished(anim_name: StringName) -> void:
	if String(anim_name) != default_anim:
		_play_default_idle()

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var found := _find_anim_player(c)
		if found:
			return found
	return null

func interact() -> void:
	_face_player()
	super.interact()

func _face_player() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if not player and main:
		player = main.get_node_or_null("Player")
	if player and _visual:
		var delta_vec: Vector3 = player.global_position - global_position
		delta_vec.y = 0
		if delta_vec.length() > 0.05:
			var yaw := atan2(delta_vec.x, delta_vec.z)
			_visual.global_rotation.y = yaw

func play_emote(anim_name: String) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	_emote_token += 1
	var my_token := _emote_token
	var anim := _anim_player.get_animation(anim_name)
	if anim:
		anim.loop_mode = Animation.LOOP_NONE
	_anim_player.play(anim_name, 0.12)
	get_tree().create_timer(1.35).timeout.connect(func():
		if my_token == _emote_token and is_instance_valid(_anim_player):
			_play_default_idle()
	)
