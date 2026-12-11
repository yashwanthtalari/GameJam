extends Node3D

## Root coordinator: swaps Level 1 / Level 2 scenes, routes dialogue & HUD, handles pause/journal shortcuts.

@onready var hud: Control = $UI/HUD
@onready var level_container: Node3D = $LevelContainer
@onready var player: CharacterBody3D = $Player

var nearby_interactable: Node = null
var _active_level_node: Node = null

func _ready() -> void:
	add_to_group("main_controller")
	hud.start_level_requested.connect(_on_start_level_requested)
	hud.restart_level_requested.connect(_on_restart_level_requested)
	_load_level(1, false)
	hud.show_start_screen()

func _on_start_level_requested(level_num: int) -> void:
	if level_num == 1:
		GameState.reset_for_level1()
		_load_level(1, false)
	else:
		var from_sandbox: bool = not bool(GameState.flags.level_complete)
		GameState.prepare_level2(from_sandbox)
		_load_level(2, false)

func _on_restart_level_requested() -> void:
	if GameState.current_level == 1:
		GameState.reset_for_level1()
		_load_level(1, false)
	else:
		GameState.prepare_level2(true)
		_load_level(2, false)

func _load_level(level_num: int, keep_ui_block: bool) -> void:
	nearby_interactable = null
	set_prompt("")
	if _active_level_node:
		_active_level_node.queue_free()
		_active_level_node = null

	var scene_path := "res://scenes/Level1.tscn" if level_num == 1 else "res://scenes/Level2.tscn"
	var packed: PackedScene = load(scene_path)
	if packed:
		_active_level_node = packed.instantiate()
		level_container.add_child(_active_level_node)

	# Place player safely inside their Apartment / Loft
	if level_num == 1:
		player.global_position = Vector3(-12.5, 1.0, 9.2)
	else:
		player.global_position = Vector3(-14.5, 1.0, 9.2)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	GameState.ui_blocking = keep_ui_block

func _unhandled_input(event: InputEvent) -> void:
	if hud.dialogue_box.is_open() or hud.is_start_visible():
		return
	if event.is_action_pressed("ui_cancel"):
		hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("journal"):
		hud.toggle_journal()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") and nearby_interactable and not GameState.ui_blocking:
		if nearby_interactable.has_method("interact"):
			nearby_interactable.interact()
			get_viewport().set_input_as_handled()

func set_prompt(text: String) -> void:
	if hud:
		hud.set_prompt(text)

func start_dialogue(config: Dictionary) -> void:
	if hud and hud.dialogue_box:
		hud.dialogue_box.open_dialogue(config)

func show_ending(level_num: int = 1) -> void:
	if hud:
		hud.show_ending(level_num)
