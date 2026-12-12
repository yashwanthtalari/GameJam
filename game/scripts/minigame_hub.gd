extends ColorRect

## Modular Minigame Hub supporting Sliding Puzzle, Reaction Speed, Pattern Recognition, Memory Sequence, and Circuit Connection.
## Styled with CC0 Kenney UI Pack & Game Icons sprites plus custom vector PCB trace overlays.

signal challenge_completed(game_id: String, score: int, accuracy: float)

const UiTheme := preload("res://scripts/ui_theme.gd")

class CircuitTraceOverlay extends Control:
	var ports: Array[int] = []
	var powered := false

	func _draw() -> void:
		var c := size * 0.5
		var wire_col := Color(0.75, 1.0, 0.88) if powered else Color(0.88, 0.93, 1.0, 0.85)
		var rim_col := Color(0.05, 0.25, 0.16, 0.95) if powered else Color(0.08, 0.12, 0.2, 0.95)
		var targets: Array[Vector2] = [
			Vector2(c.x, 4.0),          # 0 Up
			Vector2(size.x - 4.0, c.y), # 1 Right
			Vector2(c.x, size.y - 4.0), # 2 Down
			Vector2(4.0, c.y),          # 3 Left
		]
		for p in ports:
			draw_line(c, targets[p], rim_col, 12.0, true)
		draw_circle(c, 9.0, rim_col)
		for p in ports:
			draw_line(c, targets[p], wire_col, 6.5, true)
			draw_circle(targets[p], 3.5, wire_col)
		draw_circle(c, 6.0, Color(1.0, 0.94, 0.55) if powered else wire_col)

var _active := false
var _force_interactive := false
var _game_id := ""
var _difficulty := 1
var _elapsed := 0.0
var _time_limit := 45.0
var _score := 0
var _attempts := 0
var _hits := 0
var _on_complete: Callable = Callable()
var _showing_result := false

var _card: PanelContainer
var _hdr_icon: TextureRect
var _title_lbl: Label
var _meta_lbl: Label
var _time_bar: TextureProgressBar
var _desc_lbl: Label
var _arena: Control
var _status_lbl: Label
var _finish_btn: Button

# Sliding puzzle state
var _slide_board: Array[int] = [] # 9 cells, 0 = empty
var _slide_moves := 0

# Reaction state
var _react_target := -1
var _react_round := 0
var _react_total := 6
var _react_timer := 0.0

# Pattern state
var _pat_round := 0
var _pat_answer := 0

# Memory state
var _mem_seq: Array[int] = []
var _mem_step := 0
var _mem_showing := false

# Circuit state (each cell: {"type": "I|L|T", "rot": 0..3})
# Directions: 0=Up, 1=Right, 2=Down, 3=Left
var _circ_grid: Array[Dictionary] = []

const GAME_ICONS := {
	"sliding": "icons/diamond_tile.png",
	"reaction": "icons/card_target.png",
	"pattern": "icons/crown_a.png",
	"memory": "icons/flask_full.png",
	"circuit": "icons/power.png",
}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.09, 0.78)
	visible = false
	_build_shell()

func _build_shell() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(610, 470)
	_card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.07, 0.09, 0.15, 0.98), Color(0.45, 0.78, 1.0, 0.9), 18, 28, 22))
	center.add_child(_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	v.add_child(hdr)

	_hdr_icon = UiTheme.make_icon("icons/gamepad.png", 30, UiTheme.COL_ACCENT)
	hdr.add_child(_hdr_icon)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	var timer_pill := PanelContainer.new()
	timer_pill.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 8, Color(0.45, 0.82, 1.0, 0.88), 10, 4))
	hdr.add_child(timer_pill)
	var tp_row := HBoxContainer.new()
	tp_row.add_theme_constant_override("separation", 6)
	timer_pill.add_child(tp_row)
	tp_row.add_child(UiTheme.make_icon("icons/hourglass.png", 16, Color(0.68, 0.9, 1.0)))
	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	_meta_lbl.add_theme_color_override("font_color", Color(0.86, 0.95, 1.0))
	tp_row.add_child(_meta_lbl)

	# Sci-Fi Timer Progress Strip
	_time_bar = TextureProgressBar.new()
	_time_bar.custom_minimum_size = Vector2(0, 10)
	_time_bar.max_value = 100.0
	_time_bar.value = 100.0
	_time_bar.nine_patch_stretch = true
	_time_bar.texture_under = UiTheme.tex("panels/bar_shadow_mid.png")
	_time_bar.texture_progress = UiTheme.tex("panels/bar_blue_mid.png")
	v.add_child(_time_bar)

	var div := TextureRect.new()
	div.texture = UiTheme.tex("panels/divider.png")
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_SCALE
	div.custom_minimum_size = Vector2(0, 6)
	div.modulate = Color(0.45, 0.78, 1.0, 0.45)
	v.add_child(div)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_size_override("font_size", 14)
	_desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	v.add_child(_desc_lbl)

	_arena = CenterContainer.new()
	_arena.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_arena)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 15)
	_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	v.add_child(_status_lbl)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	v.add_child(footer)

	_finish_btn = Button.new()
	_finish_btn.text = "Collect Rewards & Continue"
	_finish_btn.icon = UiTheme.tex("icons/checkmark.png")
	_finish_btn.expand_icon = true
	_finish_btn.custom_minimum_size = Vector2(240, 44)
	_finish_btn.visible = false
	UiTheme.style_btn_asset(_finish_btn, "panels/btn_green_gloss.png", "panels/btn_green_gloss.png", 14, Color.WHITE, 18, 8)
	_finish_btn.pressed.connect(_close_and_emit)
	footer.add_child(_finish_btn)

func is_active() -> bool:
	return _active

func start_challenge(config: Dictionary) -> void:
	_game_id = str(config.get("game_id", "reaction"))
	_difficulty = clampi(int(config.get("difficulty", 1)), 1, 3)
	_on_complete = config.get("on_complete", Callable())
	if not _force_interactive and DisplayServer.get_name().to_lower().contains("headless"):
		var auto_acc := 1.0
		var auto_score := 100 * _difficulty
		GameState.record_minigame_result(_game_id, auto_score, auto_acc)
		if _on_complete.is_valid():
			_on_complete.call(auto_score, auto_acc)
		return

	_active = true
	_showing_result = false
	_elapsed = 0.0
	_score = 0
	_attempts = 0
	_hits = 0
	_finish_btn.visible = false
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Ready stance — a quick hop as the challenge begins (visible behind the panel edges).
	GameState.request_player_emote("Jump")
	AudioManager.play("open")
	_clear_arena()
	if _hdr_icon:
		_hdr_icon.texture = UiTheme.tex(str(GAME_ICONS.get(_game_id, "icons/gamepad.png")))

	match _game_id:
		"sliding": _init_sliding()
		"reaction": _init_reaction()
		"pattern": _init_pattern()
		"memory": _init_memory()
		"circuit": _init_circuit()
		_: _init_reaction()

func _clear_arena() -> void:
	for c in _arena.get_children():
		_arena.remove_child(c)
		c.queue_free()

func _process(delta: float) -> void:
	if not _active or _showing_result:
		return
	_elapsed += delta
	var rem := maxf(0.0, _time_limit - _elapsed)
	_meta_lbl.text = "Diff %d · %.1fs" % [_difficulty, rem]
	if _time_bar and _time_limit > 0.0:
		_time_bar.value = (rem / _time_limit) * 100.0
	if _game_id == "reaction" and _react_target >= 0:
		_react_timer -= delta
		if _react_timer <= 0.0:
			_attempts += 1
			_next_reaction_target()
	if _elapsed >= _time_limit:
		_complete_challenge(false)

# ------------------------------------------------------------------ 1. SLIDING PUZZLE (3x3)
func _init_sliding() -> void:
	_title_lbl.text = "SYSTEMS SLIDING MATRIX"
	_desc_lbl.text = "Slide glowing numbered tiles into order 1-8 (bottom-right socket open)."
	_time_limit = 60.0
	_slide_moves = 0
	_slide_board = [1, 2, 3, 4, 5, 6, 7, 8, 0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 + GameState.day * 17 + _difficulty * 31
	var steps := 10 + _difficulty * 8
	var last_blank := -1
	for _s in range(steps):
		var b := _slide_board.find(0)
		var nbrs := _slide_neighbors(b).filter(func(n): return n != last_blank)
		var pick: int = nbrs[rng.randi_range(0, nbrs.size() - 1)]
		last_blank = b
		_slide_board[b] = _slide_board[pick]
		_slide_board[pick] = 0
	if _is_sliding_solved():
		_slide_swap(7)
	_render_sliding()

func _slide_neighbors(idx: int) -> Array[int]:
	@warning_ignore("integer_division")
	var r: int = idx / 3
	var c: int = idx % 3
	var out: Array[int] = []
	if r > 0: out.append(idx - 3)
	if r < 2: out.append(idx + 3)
	if c > 0: out.append(idx - 1)
	if c < 2: out.append(idx + 1)
	return out

func _slide_swap(idx: int) -> bool:
	var blank := _slide_board.find(0)
	if not _slide_neighbors(blank).has(idx):
		return false
	_slide_board[blank] = _slide_board[idx]
	_slide_board[idx] = 0
	_slide_moves += 1
	_attempts += 1
	_hits += 1
	AudioManager.play("tick")
	if _is_sliding_solved():
		_score = maxi(40, 140 - _slide_moves * 2) * _difficulty
		_render_sliding()
		_complete_challenge(true)
	else:
		_render_sliding()
	return true

func _is_sliding_solved() -> bool:
	return _slide_board == [1, 2, 3, 4, 5, 6, 7, 8, 0]

func _render_sliding() -> void:
	_clear_arena()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 12, Color(0.24, 0.34, 0.50, 0.85), 14, 14))
	_arena.add_child(frame)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	frame.add_child(grid)
	for i in range(9):
		var val: int = _slide_board[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 78)
		btn.add_theme_font_size_override("font_size", 24)
		btn.text = "" if val == 0 else str(val)
		btn.disabled = val == 0
		if val == 0:
			UiTheme.style_btn_asset(btn, "panels/btn_square_grey.png", "panels/btn_square_grey.png", 14, Color(0.25, 0.30, 0.40, 0.55), 8, 8)
		elif val == i + 1:
			UiTheme.style_btn_asset(btn, "panels/btn_square_green.png", "panels/btn_square_green.png", 14, Color.WHITE, 8, 8)
		else:
			UiTheme.style_btn_asset(btn, "panels/btn_square_blue.png", "panels/btn_square_blue.png", 14, Color.WHITE, 8, 8)
		var idx := i
		btn.pressed.connect(func(): _slide_swap(idx))
		grid.add_child(btn)
	_status_lbl.text = "Moves: %d · Green tiles are locked in position" % _slide_moves

# ------------------------------------------------------------------ 2. REACTION SPEED
func _init_reaction() -> void:
	_title_lbl.text = "LIVE Q&A REACTION AUDIT"
	_react_round = 0
	_react_total = 5 + _difficulty
	_desc_lbl.text = "Click the illuminated amber target node before it moves (%d rounds)." % _react_total
	_time_limit = 22.0
	_render_reaction_grid()
	_next_reaction_target()

func _render_reaction_grid() -> void:
	_clear_arena()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 12, Color(0.24, 0.34, 0.50, 0.85), 14, 14))
	_arena.add_child(frame)

	var grid := GridContainer.new()
	grid.name = "ReactGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	frame.add_child(grid)
	for i in range(9):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(86, 78)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		btn.icon = UiTheme.tex("icons/hexagon.png")
		UiTheme.style_btn_asset(btn, "panels/btn_square_grey.png", "panels/btn_square_grey.png", 14, Color(0.45, 0.52, 0.65, 0.85), 16, 16)
		var idx := i
		btn.pressed.connect(func(): _press_reaction(idx))
		grid.add_child(btn)

func _next_reaction_target() -> void:
	if _react_round >= _react_total:
		_score = _hits * 25 * _difficulty
		_complete_challenge(_hits >= 3)
		return
	_react_round += 1
	_react_target = randi_range(0, 8)
	_react_timer = maxf(0.85, 1.65 - float(_difficulty) * 0.22)
	var frame := _arena.get_child(0) if _arena.get_child_count() > 0 else null
	var grid := frame.get_node_or_null("ReactGrid") if frame else null
	if grid:
		for i in range(9):
			var b := grid.get_child(i) as Button
			if i == _react_target:
				b.icon = UiTheme.tex("icons/card_target.png")
				UiTheme.style_btn_asset(b, "panels/btn_square_yellow.png", "panels/btn_square_yellow.png", 14, Color.WHITE, 12, 12)
			else:
				b.icon = UiTheme.tex("icons/hexagon.png")
				UiTheme.style_btn_asset(b, "panels/btn_square_grey.png", "panels/btn_square_grey.png", 14, Color(0.45, 0.52, 0.65, 0.85), 18, 18)
	_status_lbl.text = "Target %d / %d · Hits: %d" % [_react_round, _react_total, _hits]

func _press_reaction(idx: int) -> void:
	if _showing_result:
		return
	_attempts += 1
	if idx == _react_target:
		_hits += 1
		AudioManager.play("skill_up", -6.0, 1.05)
		_next_reaction_target()
	else:
		AudioManager.play("error")

# ------------------------------------------------------------------ 3. PATTERN RECOGNITION
const PATTERNS := [
	{"prompt": "UI Layout Rhythm:  [Card]  [List]  [Card]  [List]  [ ? ]", "opts": ["Card", "Footer", "Modal", "Banner"], "ans": 0},
	{"prompt": "Design Token Scale:  8px  ->  16px  ->  24px  ->  [ ? ]", "opts": ["28px", "32px", "40px", "12px"], "ans": 1},
	{"prompt": "Conversion Funnel:  Visit  ->  Trust  ->  [ ? ]  ->  Retention", "opts": ["Bounce", "Checkout", "Logout", "Wait"], "ans": 1},
	{"prompt": "Market Cycle:  Research  ->  Diversify  ->  Hold  ->  [ ? ]", "opts": ["Panic", "Rebalance", "Ignore", "Guess"], "ans": 1},
]

const OPT_ICONS := ["icons/diamond_tile.png", "icons/star.png", "icons/gear.png", "icons/crown_a.png"]

func _init_pattern() -> void:
	_title_lbl.text = "PATTERN & DESIGN RECOGNITION"
	_desc_lbl.text = "Choose the card that completes each UI system or product sequence."
	_time_limit = 35.0
	_pat_round = 0
	_next_pattern_round()

func _next_pattern_round() -> void:
	if _pat_round >= 3:
		_score = _hits * 40 * _difficulty
		_complete_challenge(_hits >= 2)
		return
	var p: Dictionary = PATTERNS[(_pat_round + _difficulty - 1) % PATTERNS.size()]
	_pat_answer = int(p["ans"])
	_pat_round += 1
	_clear_arena()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_arena.add_child(v)

	var q_card := PanelContainer.new()
	q_card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.09, 0.13, 0.21, 0.96), UiTheme.COL_ACCENT, 12, 18, 12))
	v.add_child(q_card)
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 10)
	q_card.add_child(q_row)
	q_row.add_child(UiTheme.make_icon("icons/crown_a.png", 26, UiTheme.COL_ACCENT))
	var q := Label.new()
	q.text = str(p["prompt"])
	q.add_theme_font_size_override("font_size", 16)
	q.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	q_row.add_child(q)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	var opts: Array = p["opts"]
	for i in range(opts.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(220, 52)
		btn.icon = UiTheme.tex(OPT_ICONS[i % OPT_ICONS.size()])
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "  %d. %s" % [i + 1, str(opts[i])]
		UiTheme.style_btn_asset(btn, "panels/btn_blue_gloss.png", "panels/btn_yellow_gloss.png", 14, Color.WHITE, 14, 8)
		var idx := i
		btn.pressed.connect(func(): _answer_pattern(idx))
		grid.add_child(btn)
	_status_lbl.text = "Pattern %d / 3 · Score: %d" % [_pat_round, _hits * 40 * _difficulty]

func _answer_pattern(idx: int) -> void:
	_attempts += 1
	if idx == _pat_answer:
		_hits += 1
		AudioManager.play("skill_up")
	else:
		AudioManager.play("error")
	_next_pattern_round()

# ------------------------------------------------------------------ 4. MEMORY SEQUENCE
func _init_memory() -> void:
	_title_lbl.text = "MARKET & DATA MEMORY AUDIT"
	_desc_lbl.text = "Memorize the golden signal flashes, then repeat the tiles in exact order."
	_time_limit = 35.0
	var seq_len := 3 + _difficulty
	_mem_seq.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040 + GameState.day * 19 + _difficulty
	for _i in range(seq_len):
		_mem_seq.append(rng.randi_range(0, 5))
	_mem_step = 0
	_render_memory_grid()
	_play_memory_sequence()

func _render_memory_grid() -> void:
	_clear_arena()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 12, Color(0.24, 0.34, 0.50, 0.85), 14, 14))
	_arena.add_child(frame)

	var grid := GridContainer.new()
	grid.name = "MemGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	frame.add_child(grid)
	var labels := ["A1", "B2", "C3", "D4", "E5", "F6"]
	for i in range(6):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(102, 82)
		btn.text = labels[i]
		btn.icon = UiTheme.tex("icons/card_flip.png")
		btn.expand_icon = true
		UiTheme.style_btn_asset(btn, "panels/btn_square_blue.png", "panels/btn_square_blue.png", 14, Color.WHITE, 12, 10)
		var idx := i
		btn.pressed.connect(func(): _press_memory(idx))
		grid.add_child(btn)

func _play_memory_sequence() -> void:
	_mem_showing = true
	_status_lbl.text = "Watch golden signal flashes (%d steps)..." % _mem_seq.size()
	var frame := _arena.get_child(0) if _arena.get_child_count() > 0 else null
	var grid := frame.get_node_or_null("MemGrid") if frame else null
	for step_val in _mem_seq:
		if not _active or not is_instance_valid(grid):
			return
		var b := grid.get_child(step_val) as Button
		b.icon = UiTheme.tex("icons/star.png")
		b.text = ""
		UiTheme.style_btn_asset(b, "panels/btn_square_yellow.png", "panels/btn_square_yellow.png", 14, Color.WHITE, 18, 18)
		AudioManager.play("tick")
		await get_tree().create_timer(0.45).timeout
		if not _active or not is_instance_valid(b):
			return
		b.icon = UiTheme.tex("icons/card_flip.png")
		b.text = ["A1", "B2", "C3", "D4", "E5", "F6"][step_val]
		UiTheme.style_btn_asset(b, "panels/btn_square_blue.png", "panels/btn_square_blue.png", 14, Color.WHITE, 12, 10)
		await get_tree().create_timer(0.16).timeout
	_mem_showing = false
	_status_lbl.text = "Your turn! Repeat %d tiles in order." % _mem_seq.size()

func _press_memory(idx: int) -> void:
	if _mem_showing or _showing_result:
		return
	_attempts += 1
	var frame := _arena.get_child(0) if _arena.get_child_count() > 0 else null
	var grid := frame.get_node_or_null("MemGrid") if frame else null
	if idx == _mem_seq[_mem_step]:
		_hits += 1
		_mem_step += 1
		AudioManager.play("select")
		if grid:
			var b := grid.get_child(idx) as Button
			UiTheme.style_btn_asset(b, "panels/btn_square_green.png", "panels/btn_square_green.png", 14, Color.WHITE, 12, 10)
		_status_lbl.text = "Matched %d / %d" % [_mem_step, _mem_seq.size()]
		if _mem_step >= _mem_seq.size():
			_score = _hits * 30 * _difficulty
			_complete_challenge(true)
	else:
		AudioManager.play("error")
		_status_lbl.text = "Mismatch! Sequence counter reset — keep trying."
		_mem_step = 0
		if grid:
			for i in range(6):
				var b := grid.get_child(i) as Button
				UiTheme.style_btn_asset(b, "panels/btn_square_blue.png", "panels/btn_square_blue.png", 14, Color.WHITE, 12, 10)

# ------------------------------------------------------------------ 5. CIRCUIT CONNECTION (3x3 PCB tile graph)
func _init_circuit() -> void:
	_title_lbl.text = "CIRCUIT & API PIPELINE"
	_desc_lbl.text = "Rotate PCB wire modules to route power from IN (top-left) to OUT (bottom-right)."
	_time_limit = 45.0
	_circ_grid = [
		{"type": "L", "rot": 0}, {"type": "L", "rot": 1}, {"type": "I", "rot": 0},
		{"type": "I", "rot": 0}, {"type": "T", "rot": 2}, {"type": "L", "rot": 0},
		{"type": "L", "rot": 2}, {"type": "I", "rot": 1}, {"type": "L", "rot": 3},
	]
	_render_circuit()

func _tile_ports(tile: Dictionary) -> Array[int]:
	var base: Array[int] = []
	match str(tile["type"]):
		"I": base = [0, 2]
		"L": base = [0, 1]
		"T": base = [0, 1, 2]
	var out: Array[int] = []
	for d in base:
		out.append((d + int(tile["rot"])) % 4)
	return out

func _rotate_circuit_tile(idx: int) -> void:
	if _showing_result:
		return
	_circ_grid[idx]["rot"] = (int(_circ_grid[idx]["rot"]) + 1) % 4
	_attempts += 1
	_hits += 1
	AudioManager.play("tick")
	var powered := _compute_powered_cells()
	_render_circuit(powered)
	if powered.has(8):
		_score = maxi(50, 140 - _attempts * 4) * _difficulty
		_complete_challenge(true)

func _compute_powered_cells() -> Array[int]:
	var powered: Array[int] = []
	var start_ports := _tile_ports(_circ_grid[0])
	if not start_ports.has(3) and not start_ports.has(0):
		return powered
	var queue: Array[int] = [0]
	powered.append(0)
	var dirs: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		var cx: int = cur % 3
		@warning_ignore("integer_division")
		var cy: int = cur / 3
		var ports: Array[int] = _tile_ports(_circ_grid[cur])
		for d in ports:
			var nx: int = cx + dirs[d].x
			var ny: int = cy + dirs[d].y
			if nx < 0 or nx > 2 or ny < 0 or ny > 2:
				continue
			var nidx: int = ny * 3 + nx
			var opp: int = (d + 2) % 4
			if _tile_ports(_circ_grid[nidx]).has(opp) and not powered.has(nidx):
				powered.append(nidx)
				queue.append(nidx)
	return powered

func _render_circuit(powered: Array[int] = []) -> void:
	if powered.is_empty():
		powered = _compute_powered_cells()
	_clear_arena()
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiTheme.tex_box("panels/input_outline.png", 12, Color(0.24, 0.38, 0.56, 0.9), 14, 14))
	_arena.add_child(frame)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	frame.add_child(grid)
	for i in range(9):
		var is_pow: bool = powered.has(i)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(88, 78)
		btn.text = ""
		if is_pow:
			UiTheme.style_btn_asset(btn, "panels/btn_square_green.png", "panels/btn_square_green.png", 14, Color.WHITE, 4, 4)
		else:
			UiTheme.style_btn_asset(btn, "panels/btn_square_blue.png", "panels/btn_square_yellow.png", 14, Color(0.82, 0.88, 0.98), 4, 4)

		var trace := CircuitTraceOverlay.new()
		trace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trace.ports = _tile_ports(_circ_grid[i])
		trace.powered = is_pow
		btn.add_child(trace)

		if i == 0:
			var badge := UiTheme.make_icon("icons/power.png", 18, Color(0.95, 1.0, 0.65))
			badge.position = Vector2(6, 5)
			btn.add_child(badge)
		elif i == 8:
			var badge_out := UiTheme.make_icon("icons/signal3.png", 18, Color(1.0, 0.88, 0.45) if not is_pow else Color(0.85, 1.0, 0.72))
			badge_out.position = Vector2(64, 54)
			btn.add_child(badge_out)

		var idx := i
		btn.pressed.connect(func(): _rotate_circuit_tile(idx))
		grid.add_child(btn)
	_status_lbl.text = "Powered Modules: %d / 9 · Moves: %d" % [powered.size(), _attempts]

# ------------------------------------------------------------------ Completion & Results
func _complete_challenge(won: bool) -> void:
	_showing_result = true
	var acc := clampf(float(_hits) / float(maxi(1, _attempts)), 0.0, 1.0)
	if won and _score <= 0:
		_score = 100 * _difficulty
	var is_pb := GameState.record_minigame_result(_game_id, _score, acc)
	var pb_info: Dictionary = GameState.minigame_bests.get(_game_id, {})
	# Body language for the result: triumph on a win, a frustrated punch on a miss.
	GameState.request_player_emote("Victory" if won else "Punch")
	if won:
		AudioManager.play("skill_up")
	else:
		AudioManager.play("error")
	_clear_arena()

	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(380, 230)
	box.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.08, 0.12, 0.20, 0.96), UiTheme.COL_ACCENT if won else Color(0.9, 0.5, 0.45), 14, 28, 20))
	_arena.add_child(box)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	box.add_child(v)

	var emblem := UiTheme.make_icon("icons/trophy.png" if won else "icons/medal1.png", 52, UiTheme.COL_ACCENT if won else Color(0.75, 0.82, 0.92))
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(emblem)

	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 8)
	v.add_child(stars_row)
	var star_cnt := 3 if (won and acc >= 0.85) else (2 if won else 1)
	for s_i in range(3):
		var tint := Color(1.0, 0.88, 0.35) if s_i < star_cnt else Color(0.28, 0.34, 0.45, 0.65)
		stars_row.add_child(UiTheme.make_icon("icons/star.png", 26, tint))

	var res := Label.new()
	res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res.text = (
		("%s\n" % ("CHALLENGE COMPLETE!" if won else "TIME UP — PARTIAL CREDIT"))
		+ "Score: %d %s\n" % [_score, "(NEW PERSONAL BEST!)" if is_pb else ""]
		+ "Accuracy: %d%%   |   Time: %.1fs\n" % [int(round(acc * 100.0)), _elapsed]
		+ "Personal Best: %d" % int(pb_info.get("score", _score))
	)
	res.add_theme_font_size_override("font_size", 16)
	v.add_child(res)
	_status_lbl.text = "Click below to collect XP, cash, and mission credit"
	_finish_btn.visible = true
	_finish_btn.grab_focus()

func _close_and_emit() -> void:
	var acc := clampf(float(_hits) / float(maxi(1, _attempts)), 0.0, 1.0)
	var s := _score
	var gid := _game_id
	var cb := _on_complete
	_active = false
	_showing_result = false
	visible = false
	GameState.ui_blocking = false
	challenge_completed.emit(gid, s, acc)
	if cb.is_valid():
		cb.call(s, acc)
