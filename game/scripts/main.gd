extends Node3D

@onready var objective_label: Label = $UI/HUD/Objective
@onready var prompt_label: Label = $UI/HUD/Prompt
@onready var stats_label: Label = $UI/HUD/Stats
@onready var ending_panel: Panel = $UI/HUD/EndingPanel
@onready var ending_text: RichTextLabel = $UI/HUD/EndingPanel/VBox/EndingText
var nearby_interactable: Node = null

func _ready() -> void:
	ending_panel.visible = false
	_update_hud()
	set_prompt("WASD move | Mouse look (click to capture) | E interact | Esc release mouse")

func _process(_delta: float) -> void:
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and nearby_interactable and not GameState.flags.level_complete:
		if nearby_interactable.has_method("interact"):
			nearby_interactable.interact()

func _update_hud() -> void:
	objective_label.text = "Objective: " + GameState.objective
	var s = GameState.stats
	stats_label.text = "Tech:%d  Biz:%d  Comm:%d  Conf:%d  Disc:%d  Money:$%d" % [s.technical_skill, s.business_skill, s.communication, s.confidence, s.discipline, GameState.money]

func set_prompt(text: String) -> void:
	prompt_label.text = text

func show_ending() -> void:
	ending_panel.visible = true
	var helped = GameState.remembers("sam", "helped")
	var intro = GameState.flags.got_intro
	ending_text.text = "[b]THE FIRST BREAKTHROUGH[/b]\n\nYou started with one small skill.\nYou practiced, gained confidence, and stepped outside.\n\n" + ("You helped Sam. Because of that, Sam vouched for you.\n" if helped else "You rushed ahead without building trust.\n") + ("Maya introduced you to a real customer because your network trusted you.\n" if intro else "") + "\nYou delivered your first paid project: $%d earned.\n\n[b]Lesson:[/b] A small beginning + real help + trust = opportunity.\nYour network became your helping hand.\n\n(Playable vertical slice complete)" % GameState.money
	set_prompt("Level complete. You can close the window or keep exploring.")
