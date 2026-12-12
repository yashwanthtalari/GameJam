extends Node

## Deterministic fictional simulated stock market for educational business gameplay.
## Uses seeded RNG so prices and historical trends are reproducible in tests and gameplay.

signal market_updated

const COMPANIES := [
	{
		"ticker": "KWW",
		"name": "Kinetix WebWorks",
		"industry": "Cloud & SaaS",
		"base_price": 42.0,
		"volatility": 0.06,
		"pe_ratio": 22.4,
		"info": "Builds lightweight storefronts and booking tools for neighborhood shops.",
		"insight": "Recurring SaaS contracts give steady growth when small-business adoption rises.",
	},
	{
		"ticker": "VRC",
		"name": "Verde Roasters Co.",
		"industry": "Food & Hospitality",
		"base_price": 24.0,
		"volatility": 0.04,
		"pe_ratio": 16.8,
		"info": "Specialty local coffee chain supplying independent cafes across the city.",
		"insight": "Lower volatility defensive stock; margins improve when downtown foot traffic grows.",
	},
	{
		"ticker": "ACG",
		"name": "Apex Civic Grid",
		"industry": "Clean Infrastructure",
		"base_price": 68.0,
		"volatility": 0.05,
		"pe_ratio": 19.2,
		"info": "Operates solar microgrids and smart streetlights for the Business District.",
		"insight": "Backed by long municipal contracts; steady dividend-style appreciation.",
	},
	{
		"ticker": "LMX",
		"name": "Lumina Microchips",
		"industry": "Hardware & Silicon",
		"base_price": 95.0,
		"volatility": 0.11,
		"pe_ratio": 34.5,
		"info": "Designs low-power edge processors for laptops, POS kiosks, and smart signage.",
		"insight": "High growth potential with wider swings—diversification helps manage risk.",
	},
	{
		"ticker": "HBL",
		"name": "Harbor Logistics",
		"industry": "Urban Delivery",
		"base_price": 31.0,
		"volatility": 0.07,
		"pe_ratio": 14.1,
		"info": "Same-day electric van fleet serving local boutiques and bakeries.",
		"insight": "Value P/E multiple; surges during retail upgrade cycles.",
	},
]

var _quotes: Dictionary = {} # ticker -> dict with price, history, delta_pct

func _ready() -> void:
	recompute_market()
	GameState.state_changed.connect(_on_state_changed)

func _on_state_changed() -> void:
	var expected_len := 10 + GameState.market_tick
	if _quotes.is_empty() or (_quotes["KWW"]["history"] as Array).size() != expected_len:
		recompute_market()

func recompute_market() -> void:
	_quotes.clear()
	var total_steps := 10 + GameState.market_tick
	for idx in range(COMPANIES.size()):
		var c: Dictionary = COMPANIES[idx]
		var ticker: String = c["ticker"]
		var price: float = float(c["base_price"])
		var vol: float = float(c["volatility"])
		var hist: Array[float] = [snappedf(price, 0.01)]
		var rng := RandomNumberGenerator.new()
		for step in range(1, total_steps):
			rng.seed = 20261212 + idx * 1009 + step * 97
			var drift := 0.012 if idx != 3 else 0.018
			var shock := rng.randf_range(-vol, vol) + drift
			price = maxf(6.0, snappedf(price * (1.0 + shock), 0.01))
			hist.append(price)
		var prev_p: float = hist[hist.size() - 2] if hist.size() >= 2 else price
		var delta_pct: float = snappedf(((price - prev_p) / maxf(0.01, prev_p)) * 100.0, 0.01)
		_quotes[ticker] = {
			"ticker": ticker,
			"name": c["name"],
			"industry": c["industry"],
			"price": price,
			"history": hist,
			"delta_pct": delta_pct,
			"pe_ratio": c["pe_ratio"],
			"info": c["info"],
			"insight": c["insight"],
		}
	market_updated.emit()

func advance_tick() -> void:
	GameState.market_tick += 1
	recompute_market()
	GameState.save_progress()

func get_all_quotes() -> Array[Dictionary]:
	if _quotes.is_empty():
		recompute_market()
	var out: Array[Dictionary] = []
	for c in COMPANIES:
		out.append(_quotes[c["ticker"]])
	return out

func get_quote(ticker: String) -> Dictionary:
	if _quotes.is_empty():
		recompute_market()
	return _quotes.get(ticker, {})

func buy_shares(ticker: String, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "Quantity must be positive."}
	var q := get_quote(ticker)
	if q.is_empty():
		return {"ok": false, "msg": "Unknown ticker."}
	var cost := int(round(float(q["price"]) * qty))
	if GameState.money < cost:
		AudioManager.play("error")
		return {"ok": false, "msg": "Need $%d (have $%d)." % [cost, GameState.money]}
	GameState.money -= cost
	var cur: Dictionary = GameState.portfolio.get(ticker, {"shares": 0, "avg_cost": 0.0})
	var old_sh: int = int(cur["shares"])
	var old_avg: float = float(cur["avg_cost"])
	var new_sh := old_sh + qty
	var new_avg := ((old_avg * old_sh) + float(cost)) / float(new_sh)
	GameState.portfolio[ticker] = {"shares": new_sh, "avg_cost": snappedf(new_avg, 0.01)}
	GameState.add_xp(12)
	AudioManager.play("money")
	GameState.state_changed.emit()
	GameState.save_progress()
	return {"ok": true, "msg": "Bought %d %s @ $%.2f ($%d)" % [qty, ticker, float(q["price"]), cost]}

func sell_shares(ticker: String, qty: int) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "Quantity must be positive."}
	var cur: Dictionary = GameState.portfolio.get(ticker, {"shares": 0, "avg_cost": 0.0})
	var held: int = int(cur.get("shares", 0))
	if held < qty:
		AudioManager.play("error")
		return {"ok": false, "msg": "You only hold %d shares of %s." % [held, ticker]}
	var q := get_quote(ticker)
	var price := float(q.get("price", 0.0))
	var proceeds := int(round(price * qty))
	var cost_basis := float(cur["avg_cost"]) * qty
	var profit := proceeds - int(round(cost_basis))
	var rem := held - qty
	if rem == 0:
		GameState.portfolio.erase(ticker)
	else:
		GameState.portfolio[ticker] = {"shares": rem, "avg_cost": cur["avg_cost"]}
	GameState.money += proceeds
	if profit > 0:
		GameState.add_stat("business_skill", 1)
	GameState.add_xp(10)
	AudioManager.play("money")
	GameState.state_changed.emit()
	GameState.save_progress()
	return {"ok": true, "msg": "Sold %d %s for $%d (P&L: %+d)" % [qty, ticker, proceeds, profit]}

func get_portfolio_summary() -> Dictionary:
	var total_val := 0.0
	var total_cost := 0.0
	var holdings: Array[Dictionary] = []
	for ticker in GameState.portfolio.keys():
		var h: Dictionary = GameState.portfolio[ticker]
		var sh: int = int(h.get("shares", 0))
		if sh <= 0:
			continue
		var q := get_quote(ticker)
		var p := float(q.get("price", 0.0))
		var val := p * sh
		var cost := float(h.get("avg_cost", p)) * sh
		total_val += val
		total_cost += cost
		holdings.append({
			"ticker": ticker,
			"shares": sh,
			"avg_cost": float(h.get("avg_cost", p)),
			"price": p,
			"value": val,
			"pnl": val - cost,
		})
	return {
		"total_value": snappedf(total_val, 0.01),
		"total_cost": snappedf(total_cost, 0.01),
		"unrealized_pnl": snappedf(total_val - total_cost, 0.01),
		"holdings": holdings,
	}
