extends ColorRect

## Modular Minigame Hub supporting Sliding Puzzle, Reaction Speed, Pattern Recognition, Memory Sequence, and Circuit Connection.
## Tracks difficulty, timer, accuracy, score, personal best, and rewards.

signal challenge_completed(game_id: String, score: int, accuracy: float)

const UiTheme := preload("res://scripts/ui_theme.gd")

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
var _title_lbl: Label
var _meta_lbl: Label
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
	_card.custom_minimum_size = Vector2(560, 420)
	_card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.08, 0.1, 0.16, 0.98), Color(0.45, 0.78, 1.0, 0.88), 16, 26, 20))
	center.add_child(_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 14)
	_meta_lbl.add_theme_color_override("font_color", Color(0.65, 0.88, 1.0))
	hdr.add_child(_meta_lbl)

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
	v.add_child(_status_lbl)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 12)
	v.add_child(footer)

	_finish_btn = Button.new()
	_finish_btn.text = "Continue"
	_finish_btn.visible = false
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
	AudioManager.play("open")
	_clear_arena()

	match _game_id:
		"sliding": _init_sliding()
		"reaction": _init_reaction()
		"pattern": _init_pattern()
		"memory": _init_memory()
		"circuit": _init_circuit()
		_: _init_reaction()

func _clear_arena() -> void:
	for c in _arena.get_children():
		c.queue_free()

func _process(delta: float) -> void:
	if not _active or _showing_result:
		return
	_elapsed += delta
	var rem := maxf(0.0, _time_limit - _elapsed)
	_meta_lbl.text = "Diff %d · Time %.1fs" % [_difficulty, rem]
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
	_desc_lbl.text = "Slide numbered tiles into order 1-8 (bottom-right blank)."
	_time_limit = 60.0
	_slide_moves = 0
	_slide_board = [1, 2, 3, 4, 5, 6, 7, 8, 0]
	# Perform guaranteed solvable random/seeded moves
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
	var r := idx / 3
	var c := idx % 3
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
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_arena.add_child(grid)
	for i in range(9):
		var val := _slide_board[i]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(74, 74)
		btn.text = "" if val == 0 else str(val)
		btn.disabled = val == 0
		if val != 0 and val == i + 1:
			btn.add_theme_color_override("font_color", Color(0.45, 0.95, 0.68))
		var idx := i
		btn.pressed.connect(func(): _slide_swap(idx))
		grid.add_child(btn)
	_status_lbl.text = "Moves: %d" % _slide_moves

# ------------------------------------------------------------------ 2. REACTION SPEED
func _init_reaction() -> void:
	_title_lbl.text = "LIVE Q&A REACTION AUDIT"
	_desc_lbl.text = "Click the glowing amber node before it fades (%d rounds)." % _react_total
	_time_limit = 22.0
	_react_round = 0
	_react_total = 5 + _difficulty
	_render_reaction_grid()
	_next_reaction_target()

func _render_reaction_grid() -> void:
	_clear_arena()
	var grid := GridContainer.new()
	grid.name = "ReactGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_arena.add_child(grid)
	for i in range(9):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(78, 72)
		btn.text = "·"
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
	var grid := _arena.get_node_or_null("ReactGrid")
	if grid:
		for i in range(9):
			var b := grid.get_child(i) as Button
			if i == _react_target:
				b.text = "HIT!"
				b.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
			else:
				b.text = "·"
				b.remove_theme_color_override("font_color")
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

func _init_pattern() -> void:
	_title_lbl.text = "PATTERN & DESIGN RECOGNITION"
	_desc_lbl.text = "Select the matching next element in each design or strategy sequence."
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
	var q := Label.new()
	q.text = str(p["prompt"])
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q.add_theme_font_size_override("font_size", 17)
	v.add_child(q)
	var opts: Array = p["opts"]
	for i in range(opts.size()):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 38)
		btn.text = "%d. %s" % [i + 1, str(opts[i])]
		var idx := i
		btn.pressed.connect(func(): _answer_pattern(idx))
		v.add_child(btn)
	_status_lbl.text = "Pattern %d / 3" % _pat_round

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
	_desc_lbl.text = "Watch the sequence flash, then click the same tiles in order."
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
	var grid := GridContainer.new()
	grid.name = "MemGrid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_arena.add_child(grid)
	var labels := ["A1", "B2", "C3", "D4", "E5", "F6"]
	for i in range(6):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92, 74)
		btn.text = labels[i]
		var idx := i
		btn.pressed.connect(func(): _press_memory(idx))
		grid.add_child(btn)

func _play_memory_sequence() -> void:
	_mem_showing = true
	_status_lbl.text = "Watch sequence (%d steps)..." % _mem_seq.size()
	var grid := _arena.get_node_or_null("MemGrid")
	for step_val in _mem_seq:
		if not _active or not is_instance_valid(grid):
			return
		var b := grid.get_child(step_val) as Button
		b.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
		b.text = "★"
		AudioManager.play("tick")
		await get_tree().create_timer(0.45).timeout
		if not _active or not is_instance_valid(b):
			return
		b.remove_theme_color_override("font_color")
		b.text = ["A1", "B2", "C3", "D4", "E5", "F6"][step_val]
		await get_tree().create_timer(0.16).timeout
	_mem_showing = false
	_status_lbl.text = "Your turn! Repeat %d steps." % _mem_seq.size()

func _press_memory(idx: int) -> void:
	if _mem_showing or _showing_result:
		return
	_attempts += 1
	if idx == _mem_seq[_mem_step]:
		_hits += 1
		_mem_step += 1
		AudioManager.play("select")
		_status_lbl.text = "Step %d / %d matched" % [_mem_step, _mem_seq.size()]
		if _mem_step >= _mem_seq.size():
			_score = _hits * 30 * _difficulty
			_complete_challenge(true)
	else:
		AudioManager.play("error")
		_status_lbl.text = "Wrong tile! Restarting sequence..."
		_mem_step = 0

# ------------------------------------------------------------------ 5. CIRCUIT CONNECTION (3x3 rotatable wire graph)
func _init_circuit() -> void:
	_title_lbl.text = "CIRCUIT & API PIPELINE"
	_desc_lbl.text = "Click tiles to rotate wires and connect IN (top-left) to OUT (bottom-right)."
	_time_limit = 45.0
	# Deterministic solvable layout: path (0,0)->(0,1)->(1,1)->(1,2)->(2,2)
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

func _tile_glyph(tile: Dictionary) -> String:
	var ports := _tile_ports(tile)
	if str(tile["type"]) == "I":
		return "┃" if ports.has(0) else "━"
	if str(tile["type"]) == "L":
		if ports.has(0) and ports.has(1): return "┗"
		if ports.has(1) and ports.has(2): return "┏"
		if ports.has(2) and ports.has(3): return "┓"
		return "┛"
	# T
	if not ports.has(3): return "┣"
	if not ports.has(0): return "┳"
	if not ports.has(1): return "┫"
	return "┻"

func _rotate_circuit_tile(idx: int) -> void:
	if _showing_result:
		return
	_circ_grid[idx]["rot"] = (int(_circ_grid[idx]["rot"]) + 1) % 4
	_attempts += 1
	_hits += 1
	AudioManager.play("tick")
	var powered := _compute_powered_cells()
	_render_circuit(powered)
	if powered.has(8): # bottom-right (2,2) powered!
		_score = maxi(50, 140 - _attempts * 4) * _difficulty
		_complete_challenge(true)

func _compute_powered_cells() -> Array[int]:
	# Cell 0 must have Left(3) or Up(0) input open to accept source power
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
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_arena.add_child(grid)
	for i in range(9):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(82, 74)
		btn.add_theme_font_size_override("font_size", 24)
		var tag := "IN " if i == 0 else (" OUT" if i == 8 else "")
		btn.text = tag + _tile_glyph(_circ_grid[i])
		if powered.has(i):
			btn.add_theme_color_override("font_color", Color(0.45, 0.95, 0.68))
		var idx := i
		btn.pressed.connect(func(): _rotate_circuit_tile(idx))
		grid.add_child(btn)
	_status_lbl.text = "Connected nodes: %d / 9 · Moves: %d" % [powered.size(), _attempts]

# ------------------------------------------------------------------ Completion & Results
func _complete_challenge(won: bool) -> void:
	_showing_result = true
	var acc := clampf(float(_hits) / float(maxi(1, _attempts)), 0.0, 1.0)
	if won and _score <= 0:
		_score = 100 * _difficulty
	var is_pb := GameState.record_minigame_result(_game_id, _score, acc)
	var pb_info: Dictionary = GameState.minigame_bests.get(_game_id, {})
	if won:
		AudioManager.play("skill_up")
	else:
		AudioManager.play("error")
	_clear_arena()
	var res := Label.new()
	res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res.text = (
		("%s\n\n" % ("CHALLENGE COMPLETE!" if won else "TIME UP — PARTIAL CREDIT"))
		+ "Score: %d %s\n" % [_score, "(NEW BEST!)" if is_pb else ""]
		+ "Accuracy: %d%%   |   Time: %.1fs\n" % [int(round(acc * 100.0)), _elapsed]
		+ "Personal Best: %d" % int(pb_info.get("score", _score))
	)
	res.add_theme_font_size_override("font_size", 17)
	_arena.add_child(res)
	_status_lbl.text = "Click Continue to collect rewards"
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
