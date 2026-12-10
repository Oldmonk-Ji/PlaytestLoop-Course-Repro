extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const CARAVAN = preload("res://assets/authored/caravan.svg")
const TOWN = preload("res://assets/authored/town.svg")
const COIN = preload("res://assets/authored/coin.svg")
const SCROLL = preload("res://assets/authored/scroll.svg")

const VIEW = Vector2(1280, 720)
const GOAL = 5000

# Palette
const C_PARCH = Color("#f2e2c0")
const C_INK = Color("#2a1a0a")
const C_INK_SOFT = Color("#5a3a1a")
const C_GOLD = Color("#f2c14e")
const C_GOLD_DK = Color("#a87a1a")
const C_RED = Color("#b5482f")
const C_GREEN = Color("#4a8a3a")
const C_BLUE = Color("#3a6a9a")
const C_PANEL = Color("#e8d4a8")
const C_PANEL_DK = Color("#c9b48a")
const C_ROAD = Color("#8a6a3a")
const C_ROAD_DANGER = Color("#8a3a2a")

# Goods
const GOODS = ["Spice", "Silk", "Wool", "Salt", "Glass"]
const GOOD_BASE = {"Spice": 40, "Silk": 90, "Wool": 25, "Salt": 18, "Glass": 60}
const GOOD_COL = {"Spice": Color("#c94a2a"), "Silk": Color("#a04aa0"), "Wool": Color("#e0d0a0"), "Salt": Color("#e8e8f0"), "Glass": Color("#5ac0d0")}

# Towns
var towns = []
var roads = []
var cur_town = 0
var cash = 400
var cargo = {}  # good -> qty
var capacity = 8
var guards = 0
var cold = false
var scouts = false
var day = 1
var state = "title"  # title, market, route, travel, event, result
var result_win = false
var message = ""
var message_t = 0.0
var t = 0.0
var rng = RandomNumberGenerator.new()

# Travel
var travel_from = 0
var travel_to = 0
var travel_road = 0
var travel_progress = 0.0
var travel_duration = 1.0
var travel_events = []
var travel_event_idx = 0
var travel_paused = false
var travel_choice = -1

# UI hitboxes
var hit_buttons = []  # {rect, id, data}
var hover_id = ""

# Market selection
var selected_good = 0
var buy_mode = true

# Route selection
var route_options = []

# Upgrades
var upgrades = [
	{"id": "cart", "name": "Extra Cart", "desc": "+4 cargo capacity", "cost": 600, "bought": false},
	{"id": "guard", "name": "Hire Guard", "desc": "Reduce bandit risk", "cost": 450, "bought": false},
	{"id": "cold", "name": "Cold Storage", "desc": "Trade perishables safely", "cost": 800, "bought": false},
	{"id": "scout", "name": "Scout", "desc": "Reveal road hazards", "cost": 500, "bought": false},
]

func _ready():
	rng.seed = 12345
	_build_world()
	var args = OS.get_cmdline_user_args()
	var scen = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scen = args[i + 1]
	if scen == "midgame":
		_setup_midgame()
	elif scen == "near_victory":
		_setup_near_victory()
	elif scen == "bankrupt":
		_setup_bankrupt()
	else:
		state = "title"
	queue_redraw()

func _build_world():
	towns = [
		{"name": "Ashford", "pos": Vector2(220, 300), "prices": {}},
		{"name": "Rivermouth", "pos": Vector2(560, 200), "prices": {}},
		{"name": "Highpass", "pos": Vector2(560, 480), "prices": {}},
		{"name": "Goldvale", "pos": Vector2(920, 260), "prices": {}},
		{"name": "Saltmarsh", "pos": Vector2(920, 520), "prices": {}},
		{"name": "Duskharbor", "pos": Vector2(1120, 400), "prices": {}},
	]
	roads = [
		{"a": 0, "b": 1, "len": 3, "danger": 0.1, "toll": 20},
		{"a": 0, "b": 2, "len": 4, "danger": 0.35, "toll": 0},
		{"a": 1, "b": 3, "len": 3, "danger": 0.15, "toll": 30},
		{"a": 2, "b": 4, "len": 3, "danger": 0.4, "toll": 0},
		{"a": 3, "b": 5, "len": 2, "danger": 0.2, "toll": 40},
		{"a": 4, "b": 5, "len": 2, "danger": 0.3, "toll": 10},
		{"a": 1, "b": 2, "len": 5, "danger": 0.25, "toll": 0},
		{"a": 3, "b": 4, "len": 4, "danger": 0.2, "toll": 20},
	]
	_refresh_prices()

func _refresh_prices():
	for i in range(towns.size()):
		var p = {}
		for g in GOODS:
			var base = GOOD_BASE[g]
			var mult = 0.6 + rng.randf() * 0.9
			p[g] = int(base * mult)
		towns[i]["prices"] = p

func _setup_midgame():
	state = "market"
	cur_town = 2
	cash = 1200
	capacity = 12
	guards = 1
	cargo = {"Spice": 3, "Silk": 2}
	day = 8
	_refresh_prices()

func _setup_near_victory():
	state = "market"
	cur_town = 3
	cash = 4600
	capacity = 16
	guards = 2
	cold = true
	scouts = true
	cargo = {"Silk": 4, "Glass": 3}
	day = 22
	_refresh_prices()

func _setup_bankrupt():
	state = "result"
	result_win = false
	cash = -200

func _process(delta):
	t += delta
	if message_t > 0:
		message_t -= delta
	if state == "travel" and not travel_paused:
		travel_progress += delta / travel_duration
		if travel_progress >= 1.0:
			travel_progress = 1.0
			_arrive()
		else:
			_check_travel_events()
	queue_redraw()

func _check_travel_events():
	var frac = travel_progress
	for i in range(travel_events.size()):
		var ev = travel_events[i]
		if not ev["done"] and frac >= ev["at"]:
			ev["done"] = true
			_trigger_event(ev)
			return

func _trigger_event(ev):
	travel_paused = true
	travel_choice = -1
	state = "event"
	message = ev["text"]
	message_t = 999

func _arrive():
	state = "market"
	cur_town = travel_to
	day += 1
	_refresh_prices()
	message = "Arrived at " + towns[cur_town]["name"]
	message_t = 2.5

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "result":
				_restart()
			elif state != "title":
				state = "title"
			return
		if state == "title" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			_start_game()
			return
		if state == "result" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			_restart()
			return
		if state == "market":
			if event.keycode == KEY_UP:
				selected_good = max(0, selected_good - 1)
			elif event.keycode == KEY_DOWN:
				selected_good = min(GOODS.size() - 1, selected_good + 1)
			elif event.keycode == KEY_B:
				buy_mode = true
			elif event.keycode == KEY_S:
				buy_mode = false
			elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				_do_trade()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	if event is InputEventMouseMotion:
		_update_hover(event.position)

func _update_hover(pos):
	hover_id = ""
	for b in hit_buttons:
		if b["rect"].has_point(pos):
			hover_id = b["id"]
			break

func _handle_click(pos):
	for b in hit_buttons:
		if b["rect"].has_point(pos):
			_on_button(b["id"], b.get("data", null))
			return

func _on_button(id, data):
	if state == "title":
		if id == "start":
			_start_game()
	elif state == "market":
		if id == "good":
			selected_good = data
		elif id == "buy":
			buy_mode = true
		elif id == "sell":
			buy_mode = false
		elif id == "trade":
			_do_trade()
		elif id == "route":
			_open_route(data)
		elif id == "upgrade":
			_buy_upgrade(data)
	elif state == "route":
		if id == "pick_route":
			_start_travel(data)
		elif id == "cancel_route":
			state = "market"
	elif state == "event":
		if id == "event_choice":
			_resolve_event(data)
	elif state == "result":
		if id == "restart":
			_restart()

func _start_game():
	state = "market"
	cur_town = 0
	cash = 400
	capacity = 8
	guards = 0
	cold = false
	scouts = false
	cargo = {}
	day = 1
	for u in upgrades:
		u["bought"] = false
	_refresh_prices()
	message = "Welcome, Captain. Buy low, sell high."
	message_t = 3.0

func _restart():
	_start_game()

func _do_trade():
	var g = GOODS[selected_good]
	var price = towns[cur_town]["prices"][g]
	if buy_mode:
		if cash >= price and _cargo_total() < capacity:
			cash -= price
			cargo[g] = cargo.get(g, 0) + 1
			message = "Bought 1 " + g + " for " + str(price) + "g"
		else:
			message = "Cannot buy: " + ("no cash" if cash < price else "hold full")
	else:
		if cargo.get(g, 0) > 0:
			cash += price
			cargo[g] -= 1
			if cargo[g] <= 0:
				cargo.erase(g)
			message = "Sold 1 " + g + " for " + str(price) + "g"
		else:
			message = "No " + g + " to sell"
	message_t = 2.0
	_check_end()

func _cargo_total():
	var s = 0
	for k in cargo:
		s += cargo[k]
	return s

func _open_route(dest):
	route_options = []
	for i in range(roads.size()):
		var r = roads[i]
		if r["a"] == cur_town and r["b"] == dest:
			route_options.append({"road": i, "from": cur_town, "to": dest})
		elif r["b"] == cur_town and r["a"] == dest:
			route_options.append({"road": i, "from": cur_town, "to": dest})
	if route_options.size() == 0:
		message = "No direct road to " + towns[dest]["name"]
		message_t = 2.0
		return
	state = "route"

func _start_travel(road_idx):
	var r = roads[road_idx]
	travel_from = cur_town
	travel_to = r["a"] if r["b"] == cur_town else r["b"]
	travel_road = road_idx
	travel_progress = 0.0
	travel_duration = 2.0 + r["len"] * 0.6
	travel_events = []
	travel_paused = false
	# toll
	if r["toll"] > 0:
		travel_events.append({"at": 0.15, "type": "toll", "text": "Toll gate demands " + str(r["toll"]) + "g", "amount": r["toll"], "done": false})
	# danger
	var danger = r["danger"] - guards * 0.1
	if rng.randf() < danger:
		travel_events.append({"at": 0.5, "type": "bandit", "text": "Bandits on the road!", "done": false})
	# random event
	if rng.randf() < 0.4:
		travel_events.append({"at": 0.7, "type": "merchant", "text": "A merchant offers a side deal", "done": false})
	travel_events.sort_custom(func(a, b): return a["at"] < b["at"])
	state = "travel"

func _resolve_event(choice):
	var ev = null
	for e in travel_events:
		if e["done"] and not e.get("resolved", false):
			ev = e
			break
	if ev == null:
		travel_paused = false
		state = "travel"
		return
	ev["resolved"] = true
	if ev["type"] == "toll":
		if choice == 0:
			if cash >= ev["amount"]:
				cash -= ev["amount"]
				message = "Paid toll"
			else:
				message = "Cannot pay toll!"
		else:
			message = "Detoured around toll"
			travel_progress = max(0.0, travel_progress - 0.1)
	elif ev["type"] == "bandit":
		if choice == 0:
			var loss = rng.randi_range(1, 3)
			var lost = 0
			for k in cargo.keys():
				if lost >= loss:
					break
				var take = min(cargo[k], loss - lost)
				cargo[k] -= take
				lost += take
				if cargo[k] <= 0:
					cargo.erase(k)
			message = "Lost " + str(lost) + " cargo to bandits"
		else:
			var cost = 50
			if cash >= cost:
				cash -= cost
				message = "Paid off bandits"
			else:
				message = "Bandits took what they could"
	elif ev["type"] == "merchant":
		if choice == 0:
			cash += 80
			message = "Side deal earned 80g"
		else:
			message = "Declined the deal"
	message_t = 2.5
	travel_paused = false
	state = "travel"

func _buy_upgrade(idx):
	var u = upgrades[idx]
	if u["bought"]:
		return
	if cash < u["cost"]:
		message = "Not enough gold"
		message_t = 2.0
		return
	cash -= u["cost"]
	u["bought"] = true
	if u["id"] == "cart":
		capacity += 4
	elif u["id"] == "guard":
		guards += 1
	elif u["id"] == "cold":
		cold = true
	elif u["id"] == "scout":
		scouts = true
	message = "Purchased " + u["name"]
	message_t = 2.0

func _check_end():
	if cash >= GOAL:
		state = "result"
		result_win = true
	elif cash < -100:
		state = "result"
		result_win = false

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "result":
		_draw_result(font)
	else:
		_draw_game(font)

func _draw_title(font):
	RenderKit.draw_title(self, t)
	hit_buttons = []
	# Title text
	draw_string(font, Vector2(0, 180), "SILK & SILVER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, C_INK)
	draw_string(font, Vector2(0, 240), "A Caravan Ledger", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, C_INK_SOFT)
	# Caravan illustration
	draw_texture_rect(CARAVAN, Rect2(530, 280, 220, 160), false)
	# Start button
	var btn = Rect2(490, 470, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "BEGIN TRADING", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 30, C_INK)
	hit_buttons.append({"rect": btn, "id": "start"})
	# Instructions
	draw_string(font, Vector2(0, 600), "Buy low, sell high. Reach 5000 gold to win.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, C_INK_SOFT)
	draw_string(font, Vector2(0, 640), "Click towns to travel. Click goods to trade.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, C_INK_SOFT)

func _draw_result(font):
	RenderKit.draw_result_backdrop(self, t)
	hit_buttons = []
	var title = "TRADE EMPIRE!" if result_win else "BANKRUPT"
	var col = C_GOLD if result_win else C_RED
	draw_string(font, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 80, col)
	draw_string(font, Vector2(0, 280), "Final gold: " + str(cash), HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, C_INK)
	draw_string(font, Vector2(0, 330), "Days traveled: " + str(day), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, C_INK_SOFT)
	draw_texture_rect(COIN, Rect2(600, 360, 80, 80), false)
	var btn = Rect2(490, 480, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 30, C_INK)
	hit_buttons.append({"rect": btn, "id": "restart"})

func _draw_game(font):
	hit_buttons = []
	# Map background
	RenderKit.draw_map(self, t)
	# Roads
	for i in range(roads.size()):
		var r = roads[i]
		var a = towns[r["a"]]["pos"]
		var b = towns[r["b"]]["pos"]
		var col = C_ROAD_DANGER if r["danger"] > 0.3 else C_ROAD
		draw_line(a, b, col, 8)
		draw_line(a, b, C_INK, 2)
	# Towns
	for i in range(towns.size()):
		var tw = towns[i]
		var pos = tw["pos"]
		var is_cur = i == cur_town
		var sz = 70 if is_cur else 56
		draw_texture_rect(TOWN, Rect2(pos.x - sz/2, pos.y - sz/2, sz, sz), false)
		if is_cur:
			draw_arc(pos, 44, 0, TAU, 32, C_GOLD, 4)
		draw_string(font, Vector2(pos.x - 80, pos.y + sz/2 + 22), tw["name"], HORIZONTAL_ALIGNMENT_CENTER, 160, 20, C_INK)
		if state == "market" and not is_cur:
			var btn = Rect2(pos.x - 40, pos.y + sz/2 + 28, 80, 28)
			RenderKit.draw_button(self, btn, true)
			draw_string(font, Vector2(btn.position.x, btn.position.y + 20), "GO", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 18, C_INK)
			hit_buttons.append({"rect": btn, "id": "route", "data": i})
	# Caravan marker
	if state != "travel":
		var cp = towns[cur_town]["pos"]
		draw_texture_rect(CARAVAN, Rect2(cp.x - 30, cp.y - 90, 60, 44), false)
	# HUD top bar
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(30, 44), "Gold: " + str(cash), HORIZONTAL_ALIGNMENT_LEFT, 300, 26, C_INK)
	draw_string(font, Vector2(340, 44), "Cargo: " + str(_cargo_total()) + "/" + str(capacity), HORIZONTAL_ALIGNMENT_LEFT, 300, 26, C_INK)
	draw_string(font, Vector2(650, 44), "Day: " + str(day), HORIZONTAL_ALIGNMENT_LEFT, 200, 26, C_INK)
	draw_string(font, Vector2(850, 44), "Goal: " + str(GOAL), HORIZONTAL_ALIGNMENT_LEFT, 300, 26, C_INK)
	# Gold progress meter
	RenderKit.draw_meter(self, Rect2(30, 60, 400, 14), clamp(float(cash) / GOAL, 0.0, 1.0), cash < 0)
	# Message
	if message_t > 0:
		var mw = 600
		var mr = Rect2(340, 90, mw, 44)
		RenderKit.draw_panel(self, mr)
		draw_string(font, Vector2(mr.position.x, mr.position.y + 30), message, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 22, C_INK)
	# State-specific UI
	if state == "market":
		_draw_market(font)
	elif state == "route":
		_draw_route(font)
	elif state == "travel":
		_draw_travel(font)
	elif state == "event":
		_draw_event(font)

func _draw_market(font):
	# Left panel: goods
	var lp = Rect2(20, 150, 380, 540)
	RenderKit.draw_panel(self, lp)
	draw_string(font, Vector2(lp.position.x + 20, lp.position.y + 40), "MARKET — " + towns[cur_town]["name"], HORIZONTAL_ALIGNMENT_LEFT, lp.size.x - 40, 24, C_INK)
	draw_string(font, Vector2(lp.position.x + 20, lp.position.y + 70), "Buy / Sell goods", HORIZONTAL_ALIGNMENT_LEFT, lp.size.x - 40, 18, C_INK_SOFT)
	for i in range(GOODS.size()):
		var g = GOODS[i]
		var y = lp.position.y + 90 + i * 62
		var row = Rect2(lp.position.x + 12, y, lp.size.x - 24, 54)
		var sel = i == selected_good
		if sel:
			draw_rect(row, C_GOLD, true)
		else:
			draw_rect(row, C_PANEL_DK, true)
		draw_rect(row, C_INK, false, 2)
		draw_circle(Vector2(row.position.x + 24, row.position.y + 27), 14, GOOD_COL[g])
		draw_string(font, Vector2(row.position.x + 48, row.position.y + 24), g, HORIZONTAL_ALIGNMENT_LEFT, 120, 22, C_INK)
		draw_string(font, Vector2(row.position.x + 48, row.position.y + 46), "Price: " + str(towns[cur_town]["prices"][g]) + "g", HORIZONTAL_ALIGNMENT_LEFT, 160, 18, C_INK_SOFT)
		draw_string(font, Vector2(row.position.x + 220, row.position.y + 34), "x" + str(cargo.get(g, 0)), HORIZONTAL_ALIGNMENT_LEFT, 60, 22, C_INK)
		hit_buttons.append({"rect": row, "id": "good", "data": i})
	# Buy/Sell toggle
	var by = lp.position.y + 90 + GOODS.size() * 62 + 10
	var buy_btn = Rect2(lp.position.x + 12, by, 170, 50)
	var sell_btn = Rect2(lp.position.x + 198, by, 170, 50)
	RenderKit.draw_button(self, buy_btn, buy_mode)
	RenderKit.draw_button(self, sell_btn, not buy_mode)
	draw_string(font, Vector2(buy_btn.position.x, buy_btn.position.y + 34), "BUY", HORIZONTAL_ALIGNMENT_CENTER, buy_btn.size.x, 24, C_INK)
	draw_string(font, Vector2(sell_btn.position.x, sell_btn.position.y + 34), "SELL", HORIZONTAL_ALIGNMENT_CENTER, sell_btn.size.x, 24, C_INK)
	hit_buttons.append({"rect": buy_btn, "id": "buy"})
	hit_buttons.append({"rect": sell_btn, "id": "sell"})
	# Trade button
	var tb = Rect2(lp.position.x + 12, by + 60, lp.size.x - 24, 56)
	RenderKit.draw_button(self, tb, true)
	var gname = GOODS[selected_good]
	var action = "BUY" if buy_mode else "SELL"
	draw_string(font, Vector2(tb.position.x, tb.position.y + 38), action + " 1 " + gname, HORIZONTAL_ALIGNMENT_CENTER, tb.size.x, 26, C_INK)
	hit_buttons.append({"rect": tb, "id": "trade"})
	# Right panel: upgrades
	var rp = Rect2(880, 150, 380, 540)
	RenderKit.draw_panel(self, rp)
	draw_string(font, Vector2(rp.position.x + 20, rp.position.y + 40), "UPGRADES", HORIZONTAL_ALIGNMENT_LEFT, rp.size.x - 40, 24, C_INK)
	for i in range(upgrades.size()):
		var u = upgrades[i]
		var y = rp.position.y + 70 + i * 110
		var card = Rect2(rp.position.x + 12, y, rp.size.x - 24, 100)
		var icon = "boat" if u["id"] == "cart" else ("crate" if u["id"] == "cold" else "buoy")
		RenderKit.draw_upgrade_card(self, card, icon, u["bought"])
		draw_string(font, Vector2(card.position.x + 16, card.position.y + 30), u["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, C_INK)
		draw_string(font, Vector2(card.position.x + 16, card.position.y + 56), u["desc"], HORIZONTAL_ALIGNMENT_LEFT, 240, 18, C_INK_SOFT)
		if u["bought"]:
			draw_string(font, Vector2(card.position.x + 16, card.position.y + 84), "OWNED", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, C_GREEN)
		else:
			draw_string(font, Vector2(card.position.x + 16, card.position.y + 84), str(u["cost"]) + "g", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, C_GOLD_DK)
			hit_buttons.append({"rect": card, "id": "upgrade", "data": i})

func _draw_route(font):
	var panel = Rect2(340, 200, 600, 400)
	RenderKit.draw_panel(self, panel)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 50), "CHOOSE ROUTE", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 32, C_INK)
	for i in range(route_options.size()):
		var opt = route_options[i]
		var r = roads[opt["road"]]
		var y = panel.position.y + 90 + i * 110
		var card = Rect2(panel.position.x + 30, y, panel.size.x - 60, 90)
		RenderKit.draw_card(self, card, false)
		var danger_txt = "Safe" if r["danger"] < 0.2 else ("Risky" if r["danger"] < 0.35 else "Dangerous")
		var danger_col = C_GREEN if r["danger"] < 0.2 else (C_GOLD_DK if r["danger"] < 0.35 else C_RED)
		draw_string(font, Vector2(card.position.x + 20, card.position.y + 32), "Road to " + towns[opt["to"]]["name"], HORIZONTAL_ALIGNMENT_LEFT, 300, 24, C_INK)
		draw_string(font, Vector2(card.position.x + 20, card.position.y + 62), "Length: " + str(r["len"]) + " days  |  Toll: " + str(r["toll"]) + "g", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, C_INK_SOFT)
		draw_string(font, Vector2(card.position.x + 400, card.position.y + 50), danger_txt, HORIZONTAL_ALIGNMENT_LEFT, 150, 24, danger_col)
		hit_buttons.append({"rect": card, "id": "pick_route", "data": opt["road"]})
	var cb = Rect2(panel.position.x + 200, panel.position.y + 340, 200, 50)
	RenderKit.draw_button(self, cb, true)
	draw_string(font, Vector2(cb.position.x, cb.position.y + 34), "CANCEL", HORIZONTAL_ALIGNMENT_CENTER, cb.size.x, 24, C_INK)
	hit_buttons.append({"rect": cb, "id": "cancel_route"})

func _draw_travel(font):
	var panel = Rect2(340, 560, 600, 120)
	RenderKit.draw_panel(self, panel)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 40), "TRAVELING TO " + towns[travel_to]["name"], HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, C_INK)
	var bar = Rect2(panel.position.x + 40, panel.position.y + 60, panel.size.x - 80, 30)
	draw_rect(bar, C_PANEL_DK, true)
	draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x * travel_progress, bar.size.y), C_GOLD, true)
	draw_rect(bar, C_INK, false, 3)
	# Caravan on road
	var a = towns[travel_from]["pos"]
	var b = towns[travel_to]["pos"]
	var cp = a.lerp(b, travel_progress)
	draw_texture_rect(CARAVAN, Rect2(cp.x - 30, cp.y - 60, 60, 44), false)

func _draw_event(font):
	var panel = Rect2(340, 220, 600, 320)
	RenderKit.draw_panel(self, panel)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 50), "ROADSIDE EVENT", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 30, C_INK)
	draw_multiline_string(font, Vector2(panel.position.x + 40, panel.position.y + 110), message, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x - 80, 24, 3, C_INK)
	var ev = null
	for e in travel_events:
		if e["done"] and not e.get("resolved", false):
			ev = e
			break
	if ev != null:
		var opts = []
		if ev["type"] == "toll":
			opts = ["Pay " + str(ev["amount"]) + "g", "Detour (slower)"]
		elif ev["type"] == "bandit":
			opts = ["Fight (lose cargo)", "Pay 50g"]
		elif ev["type"] == "merchant":
			opts = ["Accept (+80g)", "Decline"]
		for i in range(opts.size()):
			var btn = Rect2(panel.position.x + 60, panel.position.y + 180 + i * 70, panel.size.x - 120, 56)
			RenderKit.draw_button(self, btn, true)
			draw_string(font, Vector2(btn.position.x, btn.position.y + 38), opts[i], HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 24, C_INK)
			hit_buttons.append({"rect": btn, "id": "event_choice", "data": i})
