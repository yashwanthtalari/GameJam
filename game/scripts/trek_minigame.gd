extends ColorRect

## Mountain Trekking — a pixelated 2D hanging-climb minigame.
## The climber hangs from handholds on a sheer pixel cliff face: lean with A/D to
## build swing, press W/SPACE (or click/tap) to reach for the next hold above.
## Gusting wind (stronger with altitude) shoves the swing sideways; clouds of
## pixel leaves streak past to show it. Miss a grip and you slide back one hold —
## never a fail state, just lost altitude. Reach the summit flag to win big.
## All rendering is chunky blocky rects on a 6px grid for authentic pixel charm.

signal trek_finished(reached_top: bool, altitude_pct: float)

const PIX := 6.0  # pixel block size
const CLIFF_W := 0.58  # cliff width as fraction of screen
const COURSE_H := 3200.0  # total climb height in world px
const HOLD_REACH := 210.0

var _active := false
var _on_complete: Callable = Callable()
var _force_interactive := false

# Course + climber state
var _holds: Array = []  # Vector2 points (y grows downward from summit at y=0)
var _hang_idx := 0
var _pos := Vector2.ZERO  # hanging hand point (world)
var _vel := Vector2.ZERO
var _angle := 0.0  # swing angle from vertical
var _ang_vel := 0.0
var _grip_anim := 0.0  # >0 while transferring grips
var _grip_from := Vector2.ZERO
var _grip_to := Vector2.ZERO
var _arm_side := 1.0
var _climber_pos := Vector2.ZERO  # body center (below hands)
var _cam_y := 0.0
var _alt_best := 0.0
var _won := false
var _win_timer := 0.0
var _slip_timer := 0.0
var _shake := 0.0  # decaying screen-shake amount on slips/gusts (skill: juice)
var _squash := 0.0  # 1.0 on grip catch -> decays; stretches climber vertically
var _hitstop := 0.0  # brief freeze on summit grip (skill: hit-stop)
var _time := 0.0
var _gust := 0.0
var _gust_peak := 0.0
var _leaves: Array = []  # {pos, vel, spin}
var _confetti: Array = []
var _rng := RandomNumberGenerator.new()

var _title_lbl: Label
var _hint_lbl: Label
var _alt_lbl: Label
var _descend_btn: Button
var _canvas: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.1, 0.13, 0.2, 0.96)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	_canvas = Control.new()
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_scene)
	add_child(_canvas)

	_title_lbl = Label.new()
	_title_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title_lbl.offset_top = 10
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 26)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.83, 0.44))
	add_child(_title_lbl)

	_alt_lbl = Label.new()
	_alt_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_alt_lbl.offset_left = -240
	_alt_lbl.offset_top = 12
	_alt_lbl.offset_right = -16
	_alt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_alt_lbl.add_theme_font_size_override("font_size", 20)
	_alt_lbl.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	add_child(_alt_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_lbl.offset_top = -64
	_hint_lbl.offset_bottom = -34
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.add_theme_font_size_override("font_size", 16)
	_hint_lbl.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95, 0.95))
	add_child(_hint_lbl)

	_descend_btn = Button.new()
	_descend_btn.text = "Descend safely [Esc]"
	_descend_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_descend_btn.offset_left = -190
	_descend_btn.offset_top = -56
	_descend_btn.offset_right = -16
	_descend_btn.offset_bottom = -16
	_descend_btn.pressed.connect(_finish_trek)
	add_child(_descend_btn)

func is_active() -> bool:
	return _active

func start_trek(config: Dictionary = {}) -> void:
	_on_complete = config.get("on_complete", Callable())
	if not _force_interactive and DisplayServer.get_name().to_lower().contains("headless"):
		trek_finished.emit(true, 1.0)
		if _on_complete.is_valid():
			_on_complete.call(true, 1.0)
		return
	_active = true
	_won = false
	_win_timer = 0.0
	_slip_timer = 0.0
	_shake = 0.0
	_squash = 0.0
	_hitstop = 0.0
	_gust = 0.0
	_gust_peak = 0.0
	_alt_best = 0.0
	_generate_course()
	_hang_idx = 0
	_pos = _holds[0]
	_vel = Vector2.ZERO
	_angle = 0.0
	_ang_vel = 0.0
	_arm_side = 1.0
	_cam_y = _pos.y - 260.0
	_leaves.clear()
	_confetti.clear()
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_title_lbl.text = "MOUNTAIN TREKKING"
	_hint_lbl.text = "A/D or ←/→ swing  ·  W / SPACE / Click reach for the next hold  ·  mind the gusts!"
	GameState.request_player_emote("Wave")
	AudioManager.play("open")
	AudioManager.play_ambience("rooftop", -14.0)
	_descend_btn.grab_focus()

func _generate_course() -> void:
	_rng.seed = 90210 + int(GameState.day) * 131
	_holds.clear()
	var cliff_cx := 0.0  # course x is centered; screen mapping centers it
	var y := COURSE_H
	_holds.append(Vector2(cliff_cx, y))
	while y > 140.0:
		y -= _rng.randf_range(95.0, 145.0)
		var spread := 190.0
		var x := cliff_cx + _rng.randf_range(-spread, spread)
		_holds.append(Vector2(x, y))
	# Summit hold at the very top.
	_holds.append(Vector2(cliff_cx, 60.0))
	_holds.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)

func _altitude_pct() -> float:
	var total := COURSE_H - 60.0
	return clampf((COURSE_H - _pos.y) / total, 0.0, 1.0)

func _physics_process(delta: float) -> void:
	if not _active:
		return
	# Hit-stop: freeze the world for a few frames on big moments (skill juice).
	if _hitstop > 0.0:
		_hitstop -= delta
		_canvas.queue_redraw()
		return
	_time += delta
	_shake = maxf(0.0, _shake - delta * 14.0)
	_squash = maxf(0.0, _squash - delta * 5.0)
	var pct := _altitude_pct()
	if pct > _alt_best:
		_alt_best = pct

	# --- Wind: sine-noise gusts that grow with altitude ----------------------
	var gust_wave := sin(_time * 0.9) * 0.6 + sin(_time * 2.3 + 1.3) * 0.4
	_gust = gust_wave * (0.25 + pct * 1.9)
	if absf(gust_wave) > 0.92 and _time - _gust_peak > 3.0:
		_gust_peak = _time
		_shake = maxf(_shake, 2.5 + pct * 2.0)  # gust slams the cliff feel
		AudioManager.play("error", -18.0, 0.7)

	# --- Pendulum swing physics ----------------------------------------------
	# Rope length from hands to body center.
	var rope := 58.0
	if _grip_anim > 0.0:
		_grip_anim = maxf(0.0, _grip_anim - delta * 7.0)
		var t := 1.0 - _grip_anim
		_pos = _grip_from.lerp(_grip_to, t)
		_ang_vel *= 0.6
	else:
		var torque := 0.0
		var lean := Input.get_axis("move_left", "move_right")
		torque += lean * 2.6
		torque += _gust * 0.9
		# Gravity pendulum: angular acceleration pulls angle back to 0.
		_ang_vel += (-9.8 / rope * 14.0 * sin(_angle) + torque * 0.045) * delta * 8.0
		_ang_vel = clampf(_ang_vel, -3.2, 3.2)
		_angle += _ang_vel * delta
		_angle = clampf(_angle, -1.25, 1.25)
		_pos = _holds[_hang_idx] if _hang_idx < _holds.size() else _pos
	# Body hangs below the grip point along the swing angle.
	_climber_pos = _pos + Vector2(sin(_angle), cos(_angle)) * rope
	_climber_pos.y += 6.0

	# --- Camera follows smoothly ----------------------------------------------
	var target_cam := clampf(_climber_pos.y - 300.0, -80.0, COURSE_H - 420.0)
	_cam_y = lerpf(_cam_y, target_cam, minf(1.0, delta * 5.0))

	# --- Leaves blown by wind ---------------------------------------------------
	if _rng.randf() < delta * (6.0 + pct * 22.0):
		_leaves.append({
			"pos": Vector2(_rng.randf_range(-40.0, size.x + 40.0), _cam_y + _rng.randf_range(0.0, size.y)),
			"vel": Vector2(_gust * 140.0 + _rng.randf_range(-30.0, 10.0), _rng.randf_range(20.0, 70.0)),
			"spin": _rng.randf_range(0.0, TAU),
		})
	for leaf in _leaves:
		leaf["pos"] += (leaf["vel"] as Vector2) * delta
		leaf["spin"] = float(leaf["spin"]) + delta * 3.0
	_leaves = _leaves.filter(func(l: Dictionary) -> bool: return (l["pos"] as Vector2).y < _cam_y + size.y + 60.0 and (l["pos"] as Vector2).x > -80.0 and (l["pos"] as Vector2).x < size.x + 80.0)

	# --- Confetti on win ---------------------------------------------------------
	for c in _confetti:
		c["pos"] += (c["vel"] as Vector2) * delta
		c["vel"] = (c["vel"] as Vector2) + Vector2(0, 260.0) * delta
		c["rot"] = float(c["rot"]) + delta * 5.0

	_alt_lbl.text = "ALT %d%%   GUST %s" % [int(pct * 100.0), "!!" if absf(_gust) > 1.4 else ("~" if absf(_gust) > 0.7 else "-")]

	if _won:
		_win_timer -= delta
		if _win_timer <= 0.0:
			_finish_trek()

	_canvas.queue_redraw()

func _try_grip() -> void:
	if not _active or _won or _grip_anim > 0.0:
		return
	# Best hold above within reach, biased to the swing side.
	var best := -1
	var best_score := 1e9
	for i in range(_hang_idx + 1, mini(_hang_idx + 4, _holds.size())):
		var h: Vector2 = _holds[i]
		var d := _pos.distance_to(h)
		if d <= HOLD_REACH:
			var side_bonus := 0.0
			if signf(h.x - _pos.x) == signf(_angle) or absf(_angle) < 0.15:
				side_bonus = -22.0
			var score := d + side_bonus - i * 6.0
			if score < best_score:
				best_score = score
				best = i
	if best >= 0:
		_grip_from = _pos
		_grip_to = _holds[best]
		_hang_idx = best
		_grip_anim = 1.0
		_arm_side = -_arm_side
		_ang_vel *= 0.35
		_squash = 1.0  # grip catch squash (skill juice)
		AudioManager.play("tick", -6.0, randf_range(1.1, 1.3))
		# Summit reached?
		if _holds[best].y <= 90.0 and not _won:
			_won = true
			_win_timer = 1.6
			_hitstop = 0.09  # ~5 freeze frames on the summit catch
			GameState.request_player_emote("Victory")
			AudioManager.play("skill_up")
			_spawn_confetti()
	else:
		# Grip missed: slip back down one hold with a scramble + shake.
		AudioManager.play("error", -8.0, 0.8)
		_slip_timer = 0.25
		_shake = 5.0
		if _hang_idx > 0:
			_hang_idx -= 1
			_pos = _holds[_hang_idx]
			_grip_from = _pos
			_grip_to = _pos
			_grip_anim = 0.4
		_hint_lbl.text = "Slipped! Reach when the swing carries you toward a hold."
		await get_tree().create_timer(1.6).timeout
		if _active and not _won:
			_hint_lbl.text = "A/D or ←/→ swing  ·  W / SPACE / Click reach for the next hold  ·  mind the gusts!"

func _spawn_confetti() -> void:
	var origin := _to_screen(_pos)
	var cols := [Color(0.98, 0.83, 0.44), Color(0.45, 0.95, 0.68), Color(0.55, 0.85, 1.0), Color(1.0, 0.55, 0.7)]
	for i in 42:
		_confetti.append({
			"pos": origin + Vector2(randf_range(-30.0, 30.0), randf_range(-10.0, 10.0)),
			"vel": Vector2(randf_range(-260.0, 260.0), randf_range(-420.0, -140.0)),
			"rot": randf_range(0.0, TAU),
			"col": cols[i % cols.size()],
		})

func _to_screen(world: Vector2) -> Vector2:
	var cx := size.x * 0.5 * (1.0 - CLIFF_W) + size.x * CLIFF_W * 0.5
	return Vector2(cx + world.x, world.y - _cam_y)

func _finish_trek() -> void:
	if not _active:
		return
	_active = false
	visible = false
	process_mode = Node.PROCESS_MODE_INHERIT
	GameState.ui_blocking = false
	AudioManager.play_ambience("neighbourhood", -18.0)
	var reached := _won or _altitude_pct() >= 0.995
	trek_finished.emit(reached, _alt_best)
	if _on_complete.is_valid():
		_on_complete.call(reached, _alt_best)

func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event.is_action_pressed("ui_cancel"):
		_finish_trek()
		get_viewport().set_input_as_handled()
		return
	if _won:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		_try_grip()
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ rendering
func _px(r: Rect2, c: Color) -> void:
	_canvas.draw_rect(r, c)

func _draw_scene() -> void:
	if not _active:
		return
	var w := size.x
	var h := size.y
	# Screen shake (skill juice): decaying pixel offset on slip/gust moments.
	var shx := 0.0
	var shy := 0.0
	if _shake > 0.05:
		shx = snappedf(randf_range(-_shake, _shake), PIX)
		shy = snappedf(randf_range(-_shake, _shake), PIX)
	var cliff_x0 := w * 0.5 * (1.0 - CLIFF_W) + shx
	var cliff_w := w * CLIFF_W
	var cliff_x1 := cliff_x0 + cliff_w

	# Sky: dithered horizontal bands, warmer near the horizon (bottom).
	# Band joins get a 1-px checkerboard dither row (skill rule #2).
	var bands := 14
	var band_h_px := h / float(bands)
	var sky_top := Color(0.36, 0.55, 0.88).lerp(Color(0.78, 0.87, 0.98), clampf(_altitude_pct() + 0.35, 0.0, 1.0))
	for i in bands:
		var t := float(i) / float(bands - 1)
		var col := sky_top.lerp(Color(0.98, 0.84, 0.62), t * 0.45)
		var by := snappedf(t * h, PIX) + shy
		_px(Rect2(shx, by, w, band_h_px + PIX), col)
		if i < bands - 1:
			# Dither row: alternating pixels of this band / next band color.
			var ncol := sky_top.lerp(Color(0.98, 0.84, 0.62), (float(i + 1) / float(bands - 1)) * 0.45)
			var dy := by + band_h_px
			var cell := PIX * 2.0
			var xx := 0.0
			var flip := (i % 2) == 0
			while xx < w:
				_px(Rect2(shx + xx, dy, PIX, PIX), ncol if flip else col)
				flip = not flip
				xx += cell

	# Far ridge silhouette (parallax 0.5x) behind the cliff edges.
	var ridge_col := Color(0.42, 0.5, 0.66, 0.9)
	var ridge_base := snappedf(_cam_y * 0.5, PIX)
	for side in [-1.0, 1.0]:
		var rx := cliff_x0 if side < 0 else cliff_x1
		for rrow in range(9):
			var ry := snappedf(float(rrow) * band_h_px - fmod(ridge_base, band_h_px * 3.0), PIX)
			var inset := snappedf(float(rrow % 3) * 14.0, PIX)
			var rw := snappedf(46.0 - float(rrow % 3) * 8.0, PIX)
			var rrect := Rect2(rx - rw - inset, ry, rw, band_h_px) if side < 0 else Rect2(rx + inset, ry, rw, band_h_px)
			_px(rrect, ridge_col)

	# Pixel clouds drifting with the wind.
	for i in 7:
		var speed := 14.0 + i * 3.0
		var cx := fmod(float(i) * 317.0 + _time * speed * (1.0 + _gust), w + 220.0) - 110.0
		var cy := fmod(float(i) * 149.0 + _cam_y * 0.25, h + 80.0) - 40.0
		_cloud(Vector2(cx, cy))

	# Cliff body: blocky rock face with strata bands + cracks.
	var strata_cols := [Color(0.52, 0.47, 0.42), Color(0.47, 0.42, 0.38), Color(0.56, 0.51, 0.45)]
	var band_h := 46.0
	var first_band := int(floor(_cam_y / band_h))
	for b in range(first_band - 1, first_band + int(h / band_h) + 2):
		var y0 := b * band_h - _cam_y
		var col: Color = strata_cols[abs(b) % strata_cols.size()]
		_px(Rect2(cliff_x0, y0, cliff_w, band_h + 1.0), col)
		# Crack ticks (snapped to the pixel grid — skill rule #1).
		var rng := RandomNumberGenerator.new()
		rng.seed = b * 7919 + 13
		for k in 4:
			var kx := cliff_x0 + snappedf(rng.randf_range(8.0, cliff_w - 18.0), PIX)
			var ky := y0 + snappedf(rng.randf_range(4.0, band_h - 10.0), PIX)
			_px(Rect2(kx, ky, PIX * 2.0, PIX), col.darkened(0.28))
	# Cliff edge highlights (sunlit left edge, shadow right).
	_px(Rect2(cliff_x0, 0, PIX, h), Color(0.68, 0.62, 0.54))
	_px(Rect2(cliff_x1 - PIX, 0, PIX, h), Color(0.36, 0.32, 0.29))

	# Holds: chunky ledges with highlight top (grid-snapped, skill rule #1).
	for i in _holds.size():
		var hp: Vector2 = _holds[i]
		var sp := Vector2(snappedf(_to_screen(hp).x + shx, PIX), snappedf(_to_screen(hp).y + shy, PIX))
		if sp.y < -40.0 or sp.y > h + 40.0:
			continue
		var reached := i <= _hang_idx
		var top_col := Color(0.72, 0.66, 0.55) if reached else Color(0.62, 0.55, 0.45)
		var is_summit := hp.y <= 90.0
		if is_summit:
			continue  # drawn with the flag below
		_px(Rect2(sp.x - 26.0, sp.y - 6.0, 52.0, PIX * 2.0), Color(0.4, 0.36, 0.31))
		_px(Rect2(sp.x - 26.0, sp.y - 6.0, 52.0, PIX), top_col)
		_px(Rect2(sp.x - 26.0 + 8.0, sp.y + 6.0, 12.0, PIX), Color(0.42, 0.38, 0.33))

	# Summit flag + pole.
	var summit_sp := _to_screen(_holds[_holds.size() - 1])
	if summit_sp.y > -160.0 and summit_sp.y < h + 60.0:
		var fx := summit_sp.x
		var fy := summit_sp.y
		_px(Rect2(fx - 3.0, fy - 88.0, PIX, 94.0), Color(0.28, 0.26, 0.24))
		var wave := sin(_time * 6.0) * 3.0
		_px(Rect2(fx + 3.0, fy - 88.0 + wave * 0.3, 52.0, 16.0), Color(0.98, 0.45, 0.35))
		_px(Rect2(fx + 3.0, fy - 88.0 + wave * 0.3 + 16.0, 40.0, 10.0), Color(0.9, 0.38, 0.3))
		_px(Rect2(fx - 20.0, fy - 2.0, 46.0, PIX), Color(0.85, 0.86, 0.88))

	# Wind leaves.
	for leaf in _leaves:
		var p: Vector2 = (leaf["pos"] as Vector2) - Vector2(0, _cam_y)
		var s := sin(float(leaf["spin"]))
		_px(Rect2(p.x, p.y, PIX + s * 3.0, PIX * 0.7), Color(0.55, 0.75, 0.4, 0.9))

	# Droplet sparkle trail while slipping.
	if _slip_timer > 0.0:
		_slip_timer -= get_process_delta_time()

	# The climber (blocky pixel person hanging from the grip point, shake-offset).
	_draw_climber(_to_screen(_climber_pos) + Vector2(shx, shy), _to_screen(_pos) + Vector2(shx, shy))

	# Altitude gauge on the right edge.
	var gauge_x := w - 34.0
	var gauge_h := h * 0.62
	var gauge_y := h * 0.18
	_px(Rect2(gauge_x, gauge_y, 10.0, gauge_h), Color(0.08, 0.1, 0.16, 0.8))
	var fill := _alt_best * gauge_h
	_px(Rect2(gauge_x + 2.0, gauge_y + gauge_h - fill, 6.0, fill), Color(0.45, 0.95, 0.68))
	var cur := gauge_y + gauge_h - _altitude_pct() * gauge_h
	_px(Rect2(gauge_x - 4.0, cur - 3.0, 18.0, PIX), Color(0.98, 0.83, 0.44))
	_px(Rect2(gauge_x + 2.0, gauge_y - 14.0, 6.0, 10.0), Color(0.98, 0.45, 0.35))

	# Confetti.
	for c in _confetti:
		var p2: Vector2 = (c["pos"] as Vector2) - Vector2(0, _cam_y)
		_px(Rect2(p2.x, p2.y, PIX, PIX * 0.7), c["col"])

	# Vignette tint at screen bottom (depth cue) — darker at night altitudes.
	if _altitude_pct() < 0.4:
		_px(Rect2(0, h - 60.0, w, 60.0), Color(0.1, 0.12, 0.1, 0.18))

func _cloud(at: Vector2) -> void:
	var c := Color(1.0, 1.0, 1.0, 0.85)
	var ax := snappedf(at.x, PIX)
	var ay := snappedf(at.y, PIX)
	_px(Rect2(ax, ay, PIX * 11.0, PIX * 3.0), c)
	_px(Rect2(ax + PIX * 2.0, ay - PIX * 2.0, PIX * 6.0, PIX * 2.0), c)
	_px(Rect2(ax + PIX, ay + PIX * 3.0, PIX * 8.0, PIX * 1.5), c.darkened(0.08))

func _draw_climber(body_screen: Vector2, hand_screen: Vector2) -> void:
	var skin := Color(0.96, 0.75, 0.55)
	var shirt := Color(0.16, 0.42, 0.85)
	var pants := Color(0.25, 0.2, 0.18)
	var bx := snappedf(body_screen.x, PIX)
	var by := snappedf(body_screen.y, PIX)
	var hx := snappedf(hand_screen.x, PIX)
	var hy := snappedf(hand_screen.y, PIX)
	# Arms: reaching arm(s) from shoulders to the grip point.
	var shoulder := Vector2(bx, by - 18.0)
	_arm(shoulder, Vector2(hx, hy), shirt)
	var other_hand := Vector2(hx + _arm_side * -16.0, hy + 10.0)
	_arm(shoulder + Vector2(_arm_side * 8.0, 0), other_hand, shirt)
	# Head (squash on grip catch: taller + narrower for a few frames).
	var sq := _squash
	var head_w := 18.0 - sq * 3.0
	var head_h := 18.0 + sq * 5.0
	_px(Rect2(bx - head_w * 0.5, by - 16.0 - head_h, head_w, head_h), skin)
	_px(Rect2(bx - head_w * 0.5, by - 16.0 - head_h, head_w, 7.0), Color(0.35, 0.22, 0.12))  # hair cap
	# Torso + hips (silhouette outline pass darkens edges — skill rule #3).
	_px(Rect2(bx - 12.0, by - 17.0, 24.0, 24.0), shirt.darkened(0.35))
	_px(Rect2(bx - 11.0, by - 16.0, 22.0, 22.0), shirt)
	_px(Rect2(bx - 11.0, by + 6.0, 22.0, 10.0), pants)
	# Legs dangle with the swing.
	var leg_swing := sin(_angle * 1.6) * 8.0 + _ang_vel * 4.0
	_px(Rect2(bx - 10.0 + leg_swing * 0.4, by + 16.0, 8.0, 20.0), pants)
	_px(Rect2(bx + 3.0 - leg_swing * 0.4, by + 16.0, 8.0, 20.0), pants.darkened(0.15))
	# Shoes.
	_px(Rect2(bx - 11.0 + leg_swing * 0.4, by + 34.0, 10.0, PIX), Color(0.85, 0.3, 0.25))
	_px(Rect2(bx + 2.0 - leg_swing * 0.4, by + 34.0, 10.0, PIX), Color(0.85, 0.3, 0.25))

func _arm(from_p: Vector2, to_p: Vector2, col: Color) -> void:
	var steps := 5
	for i in steps:
		var t := float(i) / float(steps - 1)
		var p := from_p.lerp(to_p, t)
		_px(Rect2(snappedf(p.x, PIX) - 3.0, snappedf(p.y, PIX) - 3.0, PIX, PIX), col)
	_px(Rect2(snappedf(to_p.x, PIX) - 4.0, snappedf(to_p.y, PIX) - 4.0, 8.0, 8.0), Color(0.96, 0.75, 0.55))
