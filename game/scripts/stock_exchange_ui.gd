extends ColorRect

## Interactive Stock Exchange Trading & Educational Portfolio Dashboard.

const UiTheme := preload("res://scripts/ui_theme.gd")

var _selected_ticker := "KWW"
var _list_box: VBoxContainer
var _detail_lbl: RichTextLabel
var _portfolio_lbl: RichTextLabel
var _feedback_lbl: Label
var _chart_ctrl: Control
var _wallet_lbl: Label

class PriceChart extends Control:
	var prices: Array[float] = []
	var accent: Color = Color(0.45, 0.95, 0.68)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.06, 0.08, 0.12, 1.0), true)
		draw_rect(r, Color(0.26, 0.36, 0.5, 0.7), false, 1.0)
		if prices.size() < 2:
			return
		var min_p := prices[0]
		var max_p := prices[0]
		for p in prices:
			min_p = minf(min_p, p)
			max_p = maxf(max_p, p)
		var span := maxf(1.0, max_p - min_p)
		var pad := 10.0
		var w := size.x - pad * 2.0
		var h := size.y - pad * 2.0
		var pts := PackedVector2Array()
		for i in range(prices.size()):
			var x := pad + (float(i) / float(prices.size() - 1)) * w
			var y := pad + h - ((prices[i] - min_p) / span) * h
			pts.append(Vector2(x, y))
		draw_polyline(pts, accent, 2.5, true)
		for pt in pts:
			draw_circle(pt, 3.0, accent)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.04, 0.08, 0.88)
	visible = false
	_build_ui()
	MarketSim.market_updated.connect(_refresh)

func _build_ui() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(920, 560)
	card.add_theme_stylebox_override("panel", UiTheme.card_style(Color(0.07, 0.09, 0.14, 0.98), Color(0.45, 0.82, 0.98, 0.85), 16, 22, 18))
	center.add_child(card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	card.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	root_v.add_child(hdr)
	var title := Label.new()
	title.text = "HORIZON STOCK EXCHANGE · SIMULATED MARKET"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_wallet_lbl = Label.new()
	_wallet_lbl.add_theme_font_size_override("font_size", 16)
	_wallet_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.68))
	hdr.add_child(_wallet_lbl)

	# Columns
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_v.add_child(cols)

	# Left: Company List
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(265, 0)
	cols.add_child(left_panel)
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 6)
	left_panel.add_child(_list_box)

	# Center: Chart + Info + Trade Buttons
	var mid_v := VBoxContainer.new()
	mid_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_v.add_theme_constant_override("separation", 8)
	cols.add_child(mid_v)

	_chart_ctrl = PriceChart.new()
	_chart_ctrl.custom_minimum_size = Vector2(360, 145)
	mid_v.add_child(_chart_ctrl)

	_detail_lbl = RichTextLabel.new()
	_detail_lbl.bbcode_enabled = true
	_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_v.add_child(_detail_lbl)

	var trade_row := HBoxContainer.new()
	trade_row.add_theme_constant_override("separation", 8)
	mid_v.add_child(trade_row)

	var b1 := Button.new(); b1.text = "Buy 1"; b1.pressed.connect(func(): _do_buy(1)); trade_row.add_child(b1)
	var b5 := Button.new(); b5.text = "Buy 5"; b5.pressed.connect(func(): _do_buy(5)); trade_row.add_child(b5)
	var s1 := Button.new(); s1.text = "Sell 1"; s1.pressed.connect(func(): _do_sell(1)); trade_row.add_child(s1)
	var s5 := Button.new(); s5.text = "Sell 5"; s5.pressed.connect(func(): _do_sell(5)); trade_row.add_child(s5)
	var res_btn := Button.new(); res_btn.text = "Research (-10 Energy)"; res_btn.pressed.connect(_do_research); trade_row.add_child(res_btn)

	# Right: Portfolio Dashboard
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(265, 0)
	cols.add_child(right_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_panel.add_child(rv)
	var p_hdr := Label.new()
	p_hdr.text = "PORTFOLIO"
	p_hdr.add_theme_font_size_override("font_size", 16)
	p_hdr.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
	rv.add_child(p_hdr)
	_portfolio_lbl = RichTextLabel.new()
	_portfolio_lbl.bbcode_enabled = true
	_portfolio_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_portfolio_lbl)

	var tick_btn := Button.new()
	tick_btn.text = "Simulate Next Market Session"
	tick_btn.pressed.connect(func():
		AudioManager.play("tick")
		MarketSim.advance_tick()
		_feedback_lbl.text = "Market session advanced (Day tick #%d)." % GameState.market_tick
		_refresh()
	)
	rv.add_child(tick_btn)

	# Footer
	var foot := HBoxContainer.new()
	root_v.add_child(foot)
	_feedback_lbl = Label.new()
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_lbl.add_theme_color_override("font_color", Color(0.84, 0.9, 0.98))
	foot.add_child(_feedback_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close Exchange [Esc]"
	close_btn.pressed.connect(close)
	foot.add_child(close_btn)

func open_dashboard() -> void:
	visible = true
	GameState.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play("open")
	_feedback_lbl.text = "Select a fictional company to study trends and trade responsibly."
	_refresh()

func close() -> void:
	if not visible:
		return
	visible = false
	GameState.ui_blocking = false
	AudioManager.play("close")

func _do_buy(qty: int) -> void:
	var res := MarketSim.buy_shares(_selected_ticker, qty)
	_feedback_lbl.text = str(res["msg"])
	if bool(res["ok"]) and TaskManager.is_step_ready("task_market_research", "trade_sim"):
		TaskManager.advance_step("task_market_research")
	_refresh()

func _do_sell(qty: int) -> void:
	var res := MarketSim.sell_shares(_selected_ticker, qty)
	_feedback_lbl.text = str(res["msg"])
	if bool(res["ok"]) and TaskManager.is_step_ready("task_market_research", "trade_sim"):
		TaskManager.advance_step("task_market_research")
	_refresh()

func _do_research() -> void:
	if GameState.researched_tickers.has(_selected_ticker):
		_feedback_lbl.text = "Already researched %s." % _selected_ticker
		return
	if not GameState.spend_energy(10):
		return
	GameState.researched_tickers.append(_selected_ticker)
	GameState.add_stat("business_skill", 1)
	GameState.add_xp(18)
	AudioManager.play("skill_up")
	_feedback_lbl.text = "Research unlocked for %s (+1 Biz, +18 XP)!" % _selected_ticker
	GameState.save_progress()
	_refresh()

func _refresh() -> void:
	if not _list_box:
		return
	_wallet_lbl.text = "Cash: $%d" % GameState.money
	for c in _list_box.get_children():
		c.queue_free()
	for q in MarketSim.get_all_quotes():
		var t: String = str(q["ticker"])
		var dp: float = float(q["delta_pct"])
		var sign_str := "+" if dp >= 0 else ""
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text = "%s  $%.2f (%s%.1f%%)" % [t, float(q["price"]), sign_str, dp]
		if t == _selected_ticker:
			btn.add_theme_color_override("font_color", UiTheme.COL_ACCENT)
		elif dp >= 0:
			btn.add_theme_color_override("font_color", Color(0.55, 0.94, 0.68))
		else:
			btn.add_theme_color_override("font_color", Color(0.96, 0.56, 0.56))
		btn.pressed.connect(func():
			AudioManager.play("click")
			_selected_ticker = t
			_refresh()
		)
		_list_box.add_child(btn)

	var sel := MarketSim.get_quote(_selected_ticker)
	if not sel.is_empty():
		var hist: Array[float] = []
		for v in sel["history"]:
			hist.append(float(v))
		_chart_ctrl.prices = hist
		_chart_ctrl.accent = Color(0.45, 0.95, 0.68) if float(sel["delta_pct"]) >= 0.0 else Color(0.96, 0.52, 0.52)
		_chart_ctrl.queue_redraw()
		var researched := GameState.researched_tickers.has(_selected_ticker)
		var insight_txt := ("[color=#7ef29a]Analyst Insight:[/color] %s" % str(sel["insight"])) if researched else "[color=#9aa5b8]Analyst Insight: Click Research (-10 Energy) to uncover fundamentals.[/color]"
		_detail_lbl.text = (
			"[b]%s (%s)[/b]  ·  %s\n" % [str(sel["name"]), _selected_ticker, str(sel["industry"])]
			+ "Price: [color=#ffd166]$%.2f[/color]   |   P/E: %.1f   |   Last Move: %+.2f%%\n\n" % [float(sel["price"]), float(sel["pe_ratio"]), float(sel["delta_pct"])]
			+ "%s\n\n%s" % [str(sel["info"]), insight_txt]
		)

	var psum := MarketSim.get_portfolio_summary()
	var ptxt := "Holdings Value: [color=#ffd166]$%.2f[/color]\nCost Basis: $%.2f\nUnrealized P&L: %s$%.2f\n\n" % [
		float(psum["total_value"]), float(psum["total_cost"]),
		"+" if float(psum["unrealized_pnl"]) >= 0 else "",
		float(psum["unrealized_pnl"])
	]
	var holdings: Array = psum["holdings"]
	if holdings.is_empty():
		ptxt += "[color=#9aa5b8]No shares held yet.[/color]"
	else:
		for h in holdings:
			ptxt += "[b]%s[/b] ×%d  @ $%.2f\n  Val $%.2f (%+.2f)\n" % [str(h["ticker"]), int(h["shares"]), float(h["avg_cost"]), float(h["value"]), float(h["pnl"])]
	_portfolio_lbl.text = ptxt

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
