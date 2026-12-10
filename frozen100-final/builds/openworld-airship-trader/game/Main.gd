extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SKY_TEX = preload("res://assets/authored/sky_backdrop.svg")
const SHIP_TEX = preload("res://assets/authored/airship.svg")
const ISLAND_TEX = preload("res://assets/authored/island.svg")
const PIRATE_TEX = preload("res://assets/authored/pirate_ship.svg")
const CRATE_TEX = preload("res://assets/authored/crate.svg")

const WORLD_W = 3200.0
const WORLD_H = 2000.0
const VIEW_W = 1280.0
const VIEW_H = 720.0

const GOODS = ["Silk", "Spice", "Ore", "Grain", "Gems"]
const GOOD_BASE = {"Silk": 40, "Spice": 30, "Ore": 20, "Grain": 12, "Gems": 90}

var state = "title"
var t = 0.0
var rng = RandomNumberGenerator.new()
var scenario = ""

var ship_pos = Vector2(1600, 1000)
var ship_vel = Vector2.ZERO
var ship_angle = 0.0
var fuel = 100.0
var max_fuel = 100.0
var hull = 100.0
var max_hull = 100.0
var gold = 500
var cargo = {}
var cargo_cap = 10
var engine_lvl = 1
var fuel_eff_lvl = 1
var hull_lvl = 1
var cannon_lvl = 1

var islands = []
var crates = []
var pirates = []
var bullets = []
var particles = []
var clouds = []

var docked_island = -1
var near_island = -1
var trade_msg = ""
var trade_msg_t = 0.0
var selected_good = 0
var selected_upgrade = 0
var pirate_toll = 0
var pirate_offer_t = 0.0
var game_over_reason = ""
var total_profit = 0
var visited = {}

var keys = {}

func _ready():
	rng.seed = 12345
	scenario = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scenario="):
			scenario = a.substr(11)
		elif a == "--scenario":
			pass
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_build_world()
	if scenario == "pirate":
		state = "play"
		ship_pos = Vector2(1600, 1000)
		_spawn_pirate(Vector2(1900, 1000))
		fuel = 80.0
	elif scenario == "upgrade":
		state = "play"
		ship_pos = Vector2(1600, 1000)
		gold = 3000
		docked_island = 0
		state = "trade"
	elif scenario == "trade":
		state = "play"
		ship_pos = Vector2(1600, 1000)
		gold = 2000
		docked_island = 1
		state = "trade"
	elif scenario == "title_flow":
		state = "title"

func _build_world():
	islands.clear()
	var defs = [
		{"pos": Vector2(500, 500), "name": "Aurora Reach", "color": Color(0.4, 0.7, 0.9), "prod": "Silk", "dem": "Ore"},
		{"pos": Vector2(2400, 400), "name": "Emberfall", "color": Color(0.9, 0.5, 0.3), "prod": "Ore", "dem": "Spice"},
		{"pos": Vector2(800, 1500), "name": "Verdant Isle", "color": Color(0.4, 0.8, 0.4), "prod": "Grain", "dem": "Gems"},
		{"pos": Vector2(2600, 1500), "name": "Coral Spire", "color": Color(0.9, 0.4, 0.6), "prod": "Spice", "dem": "Silk"},
		{"pos": Vector2(1600, 900), "name": "Highmarket", "color": Color(0.8, 0.7, 0.3), "prod": "Gems", "dem": "Grain"},
	]
	for d in defs:
		var isl = d.duplicate()
		isl["prices"] = {}
		for g in GOODS:
			var base = GOOD_BASE[g]
			var mult = 1.0
			if g == isl["prod"]:
				mult = 0.55
			elif g == isl["dem"]:
				mult = 1.7
			isl["prices"][g] = int(base * mult)
		isl["stock"] = {}
		for g in GOODS:
			isl["stock"][g] = 20
		islands.append(isl)
	crates.clear()
	for i in range(8):
		crates.append({"pos": Vector2(rng.randf_range(200, WORLD_W - 200), rng.randf_range(200, WORLD_H - 200)), "taken": false})
	clouds.clear()
	for i in range(20):
		clouds.append({"pos": Vector2(rng.randf_range(0, WORLD_W), rng.randf_range(0, WORLD_H)), "scale": rng.randf_range(0.6, 1.6), "speed": rng.randf_range(8, 25)})

func _input(event):
	if event is InputEventKey:
		if event.pressed:
			keys[event.keycode] = true
			if event.keycode == KEY_ESCAPE:
				if state == "trade":
					state = "play"
					docked_island = -1
				elif state == "play":
					state = "title"
			if event.keycode == KEY_E and state == "play" and near_island >= 0:
				state = "trade"
				docked_island = near_island
				selected_good = 0
				selected_upgrade = 0
			if event.keycode == KEY_SPACE and state == "play":
				_fire_cannon()
			if state == "trade":
				if event.keycode == KEY_UP:
					selected_good = max(0, selected_good - 1)
				elif event.keycode == KEY_DOWN:
					selected_good = min(GOODS.size() - 1, selected_good + 1)
				elif event.keycode == KEY_ENTER:
					_buy_good(GOODS[selected_good])
				elif event.keycode == KEY_BACKSPACE:
					_sell_good(GOODS[selected_good])
				elif event.keycode == KEY_TAB:
					state = "upgrade"
			if state == "upgrade":
				if event.keycode == KEY_UP:
					selected_upgrade = max(0, selected_upgrade - 1)
				elif event.keycode == KEY_DOWN:
					selected_upgrade = min(3, selected_upgrade + 1)
				elif event.keycode == KEY_ENTER:
					_buy_upgrade(selected_upgrade)
				elif event.keycode == KEY_TAB or event.keycode == KEY_ESCAPE:
					state = "trade"
			if state == "title" and event.keycode == KEY_ENTER:
				_start_game()
			if state == "gameover" and event.keycode == KEY_ENTER:
				_start_game()
		else:
			keys[event.keycode] = false
	elif event is InputEventMouseButton and event.pressed:
		if state == "title":
			if Rect2(490, 430, 300, 70).has_point(event.position):
				_start_game()
		elif state == "trade":
			_handle_trade_click(event.position)
		elif state == "upgrade":
			_handle_upgrade_click(event.position)
		elif state == "gameover":
			if Rect2(490, 500, 300, 70).has_point(event.position):
				_start_game()

func _start_game():
	state = "play"
	ship_pos = Vector2(1600, 1000)
	ship_vel = Vector2.ZERO
	fuel = 100.0
	hull = 100.0
	gold = 500
	cargo = {}
	cargo_cap = 10
	engine_lvl = 1
	fuel_eff_lvl = 1
	hull_lvl = 1
	cannon_lvl = 1
	pirates.clear()
	bullets.clear()
	particles.clear()
	total_profit = 0
	visited = {}
	_build_world()

func _handle_trade_click(pos):
	if Rect2(60, 560, 200, 60).has_point(pos):
		state = "play"
		docked_island = -1
		return
	if Rect2(280, 560, 200, 60).has_point(pos):
		state = "upgrade"
		return
	for i in range(GOODS.size()):
		var r = Rect2(80, 180 + i * 60, 500, 50)
		if r.has_point(pos):
			selected_good = i
			return
	if Rect2(620, 180, 120, 50).has_point(pos):
		_buy_good(GOODS[selected_good])
	if Rect2(760, 180, 120, 50).has_point(pos):
		_sell_good(GOODS[selected_good])

func _handle_upgrade_click(pos):
	if Rect2(60, 560, 200, 60).has_point(pos):
		state = "trade"
		return
	for i in range(4):
		var r = Rect2(80, 160 + i * 100, 500, 80)
		if r.has_point(pos):
			selected_upgrade = i
			_buy_upgrade(i)
			return

func _buy_good(g):
	var isl = islands[docked_island]
	var price = isl["prices"][g]
	var total = _cargo_count()
	if total >= cargo_cap:
		_show_msg("Cargo hold full!")
		return
	if gold < price:
		_show_msg("Not enough gold!")
		return
	if isl["stock"][g] <= 0:
		_show_msg("Out of stock!")
		return
	gold -= price
	cargo[g] = cargo.get(g, 0) + 1
	isl["stock"][g] -= 1
	isl["prices"][g] = int(isl["prices"][g] * 1.05)
	_show_msg("Bought %s for %d" % [g, price])

func _sell_good(g):
	if cargo.get(g, 0) <= 0:
		_show_msg("No %s to sell!" % g)
		return
	var isl = islands[docked_island]
	var price = isl["prices"][g]
	gold += price
	cargo[g] -= 1
	if cargo[g] <= 0:
		cargo.erase(g)
	isl["stock"][g] += 1
	isl["prices"][g] = int(isl["prices"][g] * 0.97)
	total_profit += price
	_show_msg("Sold %s for %d" % [g, price])

func _buy_upgrade(idx):
	var costs = [300, 400, 350, 500]
	var names = ["Engine", "Fuel Tank", "Hull Armor", "Cannon"]
	var lvls = [engine_lvl, fuel_eff_lvl, hull_lvl, cannon_lvl]
	if lvls[idx] >= 5:
		_show_msg("Max level!")
		return
	var cost = costs[idx] * lvls[idx]
	if gold < cost:
		_show_msg("Need %d gold!" % cost)
		return
	gold -= cost
	if idx == 0:
		engine_lvl += 1
	elif idx == 1:
		fuel_eff_lvl += 1
		max_fuel += 20
		fuel = max_fuel
	elif idx == 2:
		hull_lvl += 1
		max_hull += 20
		hull = max_hull
	elif idx == 3:
		cannon_lvl += 1
	_show_msg("Upgraded %s!" % names[idx])

func _show_msg(m):
	trade_msg = m
	trade_msg_t = 2.0

func _cargo_count():
	var n = 0
	for g in cargo:
		n += cargo[g]
	return n

func _fire_cannon():
	if state != "play":
		return
	var dir = Vector2.RIGHT.rotated(ship_angle)
	var b = {"pos": ship_pos + dir * 40, "vel": dir * 600, "life": 1.5}
	bullets.append(b)

func _spawn_pirate(pos):
	pirates.append({"pos": pos, "vel": Vector2.ZERO, "hp": 3, "fire_t": 1.5, "toll": rng.randi_range(50, 150)})

func _process(delta):
	t += delta
	if trade_msg_t > 0:
		trade_msg_t -= delta
	if state == "play":
		_update_play(delta)
	elif state == "title":
		pass

func _update_play(delta):
	var accel = 200.0 + engine_lvl * 60.0
	var max_speed = 250.0 + engine_lvl * 50.0
	var input = Vector2.ZERO
	if keys.get(KEY_A, false) or keys.get(KEY_LEFT, false):
		input.x -= 1
	if keys.get(KEY_D, false) or keys.get(KEY_RIGHT, false):
		input.x += 1
	if keys.get(KEY_W, false) or keys.get(KEY_UP, false):
		input.y -= 1
	if keys.get(KEY_S, false) or keys.get(KEY_DOWN, false):
		input.y += 1
	if input.length() > 0:
		input = input.normalized()
		ship_vel += input * accel * delta
		ship_angle = lerp_angle(ship_angle, input.angle(), delta * 5.0)
		var eff = 1.0 / (1.0 + (fuel_eff_lvl - 1) * 0.25)
		fuel -= delta * 2.0 * eff
		if fuel < 0:
			fuel = 0
	ship_vel = ship_vel.lerp(Vector2.ZERO, delta * 0.8)
	if ship_vel.length() > max_speed:
		ship_vel = ship_vel.normalized() * max_speed
	ship_pos += ship_vel * delta
	ship_pos.x = clamp(ship_pos.x, 100, WORLD_W - 100)
	ship_pos.y = clamp(ship_pos.y, 100, WORLD_H - 100)
	if fuel <= 0:
		ship_vel *= 0.95
	# near island
	near_island = -1
	for i in range(islands.size()):
		if ship_pos.distance_to(islands[i]["pos"]) < 140:
			near_island = i
			break
	# crates
	for c in crates:
		if not c["taken"] and ship_pos.distance_to(c["pos"]) < 50:
			c["taken"] = true
			fuel = min(max_fuel, fuel + 25)
			_show_msg("+25 Fuel!")
			for k in range(8):
				particles.append({"pos": c["pos"], "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100)), "life": 0.6, "color": Color(0.4, 0.9, 0.4)})
	# pirates
	for p in pirates:
		var to_ship = ship_pos - p["pos"]
		var dist = to_ship.length()
		if dist > 0:
			p["vel"] = p["vel"].lerp(to_ship.normalized() * 180, delta * 2.0)
		p["pos"] += p["vel"] * delta
		p["fire_t"] -= delta
		if p["fire_t"] <= 0 and dist < 500:
			p["fire_t"] = 1.8
			var dir = to_ship.normalized()
			bullets.append({"pos": p["pos"], "vel": dir * 400, "life": 2.0, "enemy": true})
		if dist < 60:
			hull -= delta * 15
			if hull <= 0:
				_game_over("Your ship was destroyed by pirates!")
	# bullets
	for b in bullets:
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
		if b.get("enemy", false):
			if b["pos"].distance_to(ship_pos) < 30:
				hull -= 8
				b["life"] = 0
				for k in range(6):
					particles.append({"pos": b["pos"], "vel": Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80)), "life": 0.4, "color": Color(1, 0.5, 0.2)})
				if hull <= 0:
					_game_over("Your ship was destroyed by pirates!")
		else:
			for p in pirates:
				if b["pos"].distance_to(p["pos"]) < 40:
					p["hp"] -= 1
					b["life"] = 0
					for k in range(6):
						particles.append({"pos": b["pos"], "vel": Vector2(rng.randf_range(-80, 80), rng.randf_range(-80, 80)), "life": 0.4, "color": Color(1, 0.8, 0.2)})
					if p["hp"] <= 0:
						gold += 100
						_show_msg("Pirate defeated! +100 gold")
						for k in range(12):
							particles.append({"pos": p["pos"], "vel": Vector2(rng.randf_range(-150, 150), rng.randf_range(-150, 150)), "life": 0.8, "color": Color(1, 0.6, 0.2)})
	bullets = bullets.filter(func(b): return b["life"] > 0)
	pirates = pirates.filter(func(p): return p["hp"] > 0)
	# particles
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.95
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)
	# random pirate spawn
	if pirates.size() < 2 and rng.randf() < delta * 0.02:
		var ang = rng.randf() * TAU
		var spawn = ship_pos + Vector2.RIGHT.rotated(ang) * 600
		spawn.x = clamp(spawn.x, 100, WORLD_W - 100)
		spawn.y = clamp(spawn.y, 100, WORLD_H - 100)
		_spawn_pirate(spawn)
	# clouds drift
	for c in clouds:
		c["pos"].x += c["speed"] * delta
		if c["pos"].x > WORLD_W + 200:
			c["pos"].x = -200
	# price drift
	for isl in islands:
		for g in GOODS:
			if rng.randf() < delta * 0.1:
				var base = GOOD_BASE[g]
				var mult = 1.0
				if g == isl["prod"]:
					mult = 0.55
				elif g == isl["dem"]:
					mult = 1.7
				isl["prices"][g] = int(base * mult * rng.randf_range(0.85, 1.15))

func _game_over(reason):
	state = "gameover"
	game_over_reason = reason

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "trade":
		_draw_play(font)
		_draw_trade(font)
	elif state == "upgrade":
		_draw_play(font)
		_draw_upgrade(font)
	elif state == "gameover":
		_draw_gameover(font)

func _draw_title(font):
	RenderKit.draw_title(self, t)
	draw_texture_rect(SKY_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# drifting clouds
	for i in range(6):
		var cx = fmod(t * 20 + i * 250, VIEW_W + 300) - 150
		var cy = 100 + i * 90
		draw_circle(Vector2(cx, cy), 40 + i * 5, Color(1, 1, 1, 0.15))
		draw_circle(Vector2(cx + 30, cy - 10), 30 + i * 4, Color(1, 1, 1, 0.12))
	# distant islands
	draw_texture_rect(ISLAND_TEX, Rect2(100, 380, 200, 160), false, Color(1, 1, 1, 0.5))
	draw_texture_rect(ISLAND_TEX, Rect2(950, 350, 180, 150), false, Color(1, 1, 1, 0.4))
	# ship
	var bob = sin(t * 1.5) * 8
	draw_texture_rect(SHIP_TEX, Rect2(540, 280 + bob, 200, 140), false)
	# title panel
	RenderKit.draw_panel(self, Rect2(340, 60, 600, 160))
	draw_string(font, Vector2(400, 130), "SKYWARD LEDGER", HORIZONTAL_ALIGNMENT_CENTER, 480, 52, Color(1, 0.9, 0.6))
	draw_string(font, Vector2(400, 180), "An Open-Sky Trading Adventure", HORIZONTAL_ALIGNMENT_CENTER, 480, 24, Color(0.9, 0.85, 0.7))
	# play button
	var btn = Rect2(490, 430, 300, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(font, Vector2(490, 478), "SET SAIL", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 1, 1))
	draw_string(font, Vector2(340, 560), "WASD / Arrows to fly  •  E to dock  •  SPACE to fire", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.9, 0.9, 0.8))
	draw_string(font, Vector2(340, 600), "Buy low, sell high. Upgrade your ship. Beware pirates.", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.8, 0.85, 0.9))

func _draw_play(font):
	RenderKit.draw_map(self, t)
	var cam = ship_pos - Vector2(VIEW_W / 2, VIEW_H / 2)
	cam.x = clamp(cam.x, 0, WORLD_W - VIEW_W)
	cam.y = clamp(cam.y, 0, WORLD_H - VIEW_H)
	# clouds
	for c in clouds:
		var sp = c["pos"] - cam
		if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
			continue
		var s = c["scale"]
		draw_circle(sp, 30 * s, Color(1, 1, 1, 0.25))
		draw_circle(sp + Vector2(25 * s, -8 * s), 22 * s, Color(1, 1, 1, 0.2))
		draw_circle(sp + Vector2(-25 * s, -5 * s), 20 * s, Color(1, 1, 1, 0.2))
	# islands
	for i in range(islands.size()):
		var isl = islands[i]
		var sp = isl["pos"] - cam
		if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
			continue
		var tint = isl["color"]
		draw_texture_rect(ISLAND_TEX, Rect2(sp.x - 120, sp.y - 100, 240, 200), false, tint)
		draw_string(font, Vector2(sp.x - 100, sp.y + 120), isl["name"], HORIZONTAL_ALIGNMENT_CENTER, 200, 22, Color(1, 1, 1))
		if i == near_island:
			draw_arc(sp, 140, 0, TAU, 32, Color(1, 0.9, 0.4, 0.6 + sin(t * 4) * 0.3), 4)
	# crates
	for c in crates:
		if c["taken"]:
			continue
		var sp = c["pos"] - cam
		if sp.x < -100 or sp.x > VIEW_W + 100 or sp.y < -100 or sp.y > VIEW_H + 100:
			continue
		var bob = sin(t * 2 + c["pos"].x) * 5
		draw_texture_rect(CRATE_TEX, Rect2(sp.x - 30, sp.y - 30 + bob, 60, 60), false)
	# pirates
	for p in pirates:
		var sp = p["pos"] - cam
		if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
			continue
		draw_texture_rect(PIRATE_TEX, Rect2(sp.x - 60, sp.y - 40, 120, 80), false)
		# hp bar
		draw_rect(Rect2(sp.x - 40, sp.y - 55, 80, 8), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(sp.x - 40, sp.y - 55, 80 * (p["hp"] / 3.0), 8), Color(0.9, 0.2, 0.2))
	# bullets
	for b in bullets:
		var sp = b["pos"] - cam
		var col = Color(1, 0.4, 0.2) if b.get("enemy", false) else Color(1, 0.9, 0.3)
		draw_circle(sp, 8, col)
		draw_circle(sp, 4, Color(1, 1, 1))
	# particles
	for p in particles:
		var sp = p["pos"] - cam
		var a = clamp(p["life"] / 0.6, 0, 1)
		draw_circle(sp, 6 * a, Color(p["color"].r, p["color"].g, p["color"].b, a))
	# ship
	var ssp = ship_pos - cam
	draw_set_transform(ssp, ship_angle, Vector2.ONE)
	draw_texture_rect(SHIP_TEX, Rect2(-100, -70, 200, 140), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# engine flame
	if ship_vel.length() > 20:
		var back = Vector2.LEFT.rotated(ship_angle)
		for k in range(3):
			var fp = ssp + back * (60 + k * 15)
			draw_circle(fp, 12 - k * 3, Color(1, 0.6, 0.2, 0.7 - k * 0.2))
	# HUD
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(30, 45), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 300, 26, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(30, 80), "Cargo: %d/%d" % [_cargo_count(), cargo_cap], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.9, 0.9, 0.9))
	RenderKit.draw_meter(self, Rect2(400, 20, 200, 24), fuel / max_fuel, fuel < 25)
	draw_string(font, Vector2(400, 70), "Fuel", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.9, 0.9, 0.9))
	RenderKit.draw_meter(self, Rect2(650, 20, 200, 24), hull / max_hull, hull < 30)
	draw_string(font, Vector2(650, 70), "Hull", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.9, 0.9, 0.9))
	# dock prompt
	if near_island >= 0 and state == "play":
		var isl = islands[near_island]
		RenderKit.draw_panel(self, Rect2(440, 600, 400, 80))
		draw_string(font, Vector2(440, 640), "Press E to dock at %s" % isl["name"], HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 0.9, 0.6))
	# pirate warning
	if pirates.size() > 0:
		var pulse = 0.5 + sin(t * 6) * 0.5
		draw_string(font, Vector2(440, 130), "⚠ PIRATES!", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(1, 0.3, 0.2, pulse))
	# message
	if trade_msg_t > 0:
		RenderKit.draw_panel(self, Rect2(440, 500, 400, 60))
		draw_string(font, Vector2(440, 538), trade_msg, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 1, 0.8))
	# controls hint
	draw_string(font, Vector2(30, 700), "WASD: Fly  •  E: Dock  •  SPACE: Fire  •  ESC: Menu", HORIZONTAL_ALIGNMENT_LEFT, 600, 20, Color(0.8, 0.85, 0.9, 0.7))

func _draw_trade(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.5))
	var isl = islands[docked_island]
	RenderKit.draw_panel(self, Rect2(40, 40, 1200, 640))
	draw_string(font, Vector2(60, 100), isl["name"], HORIZONTAL_ALIGNMENT_LEFT, 600, 40, Color(1, 0.9, 0.6))
	draw_string(font, Vector2(60, 140), "Produces: %s  •  Demands: %s" % [isl["prod"], isl["dem"]], HORIZONTAL_ALIGNMENT_LEFT, 600, 22, Color(0.8, 0.85, 0.9))
	draw_string(font, Vector2(900, 100), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(900, 140), "Cargo: %d/%d" % [_cargo_count(), cargo_cap], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.9, 0.9, 0.9))
	# goods list
	for i in range(GOODS.size()):
		var g = GOODS[i]
		var y = 180 + i * 60
		var sel = i == selected_good
		if sel:
			draw_rect(Rect2(70, y - 5, 520, 55), Color(0.3, 0.4, 0.6, 0.5))
		draw_string(font, Vector2(90, y + 30), g, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, Color(1, 1, 1))
		draw_string(font, Vector2(300, y + 30), "%d g" % isl["prices"][g], HORIZONTAL_ALIGNMENT_LEFT, 100, 26, Color(1, 0.9, 0.5))
		draw_string(font, Vector2(420, y + 30), "x%d" % cargo.get(g, 0), HORIZONTAL_ALIGNMENT_LEFT, 100, 26, Color(0.7, 0.9, 0.7))
	# buy/sell buttons
	RenderKit.draw_button(self, Rect2(620, 180, 120, 50), true)
	draw_string(font, Vector2(620, 215), "BUY", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1))
	RenderKit.draw_button(self, Rect2(760, 180, 120, 50), true)
	draw_string(font, Vector2(760, 215), "SELL", HORIZONTAL_ALIGNMENT_CENTER, 120, 24, Color(1, 1, 1))
	draw_string(font, Vector2(620, 270), "ENTER: Buy  •  BACKSPACE: Sell", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(0.8, 0.85, 0.9))
	# cargo summary
	draw_string(font, Vector2(620, 320), "Your Cargo:", HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(1, 0.9, 0.6))
	var cy = 360
	for g in cargo:
		if cargo[g] > 0:
			draw_string(font, Vector2(640, cy), "%s x%d" % [g, cargo[g]], HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.9, 0.9, 0.9))
			cy += 30
	# buttons
	RenderKit.draw_button(self, Rect2(60, 560, 200, 60), true)
	draw_string(font, Vector2(60, 598), "DEPART", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(1, 1, 1))
	RenderKit.draw_button(self, Rect2(280, 560, 200, 60), true)
	draw_string(font, Vector2(280, 598), "UPGRADES", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(1, 1, 1))
	if trade_msg_t > 0:
		draw_string(font, Vector2(620, 560), trade_msg, HORIZONTAL_ALIGNMENT_LEFT, 500, 24, Color(1, 1, 0.7))

func _draw_upgrade(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.5))
	RenderKit.draw_panel(self, Rect2(40, 40, 1200, 640))
	draw_string(font, Vector2(60, 100), "SHIP UPGRADES", HORIZONTAL_ALIGNMENT_LEFT, 600, 40, Color(1, 0.9, 0.6))
	draw_string(font, Vector2(900, 100), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 0.9, 0.5))
	var names = ["Engine", "Fuel Tank", "Hull Armor", "Cannon"]
	var descs = ["+Speed & acceleration", "+Max fuel capacity", "+Max hull integrity", "+Cannon damage"]
	var lvls = [engine_lvl, fuel_eff_lvl, hull_lvl, cannon_lvl]
	var costs = [300, 400, 350, 500]
	var icons = ["boat", "crate", "buoy", "boat"]
	for i in range(4):
		var y = 160 + i * 100
		var sel = i == selected_upgrade
		var r = Rect2(80, y, 500, 80)
		RenderKit.draw_upgrade_card(self, r, icons[i], sel)
		draw_string(font, Vector2(100, y + 35), names[i], HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 1, 1))
		draw_string(font, Vector2(100, y + 65), descs[i], HORIZONTAL_ALIGNMENT_LEFT, 300, 20, Color(0.8, 0.85, 0.9))
		draw_string(font, Vector2(400, y + 35), "Lv %d/5" % lvls[i], HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.7, 0.9, 0.7))
		if lvls[i] < 5:
			draw_string(font, Vector2(400, y + 65), "%d g" % (costs[i] * lvls[i]), HORIZONTAL_ALIGNMENT_LEFT, 150, 22, Color(1, 0.9, 0.5))
		else:
			draw_string(font, Vector2(400, y + 65), "MAX", HORIZONTAL_ALIGNMENT_LEFT, 150, 22, Color(0.5, 1, 0.5))
	RenderKit.draw_button(self, Rect2(60, 560, 200, 60), true)
	draw_string(font, Vector2(60, 598), "BACK", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(1, 1, 1))
	draw_string(font, Vector2(620, 200), "UP / DOWN: Select", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.85, 0.9))
	draw_string(font, Vector2(620, 240), "ENTER: Purchase", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.85, 0.9))
	draw_string(font, Vector2(620, 280), "TAB / ESC: Back", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.85, 0.9))
	if trade_msg_t > 0:
		draw_string(font, Vector2(620, 400), trade_msg, HORIZONTAL_ALIGNMENT_LEFT, 500, 24, Color(1, 1, 0.7))

func _draw_gameover(font):
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_panel(self, Rect2(340, 200, 600, 320))
	draw_string(font, Vector2(340, 280), "VOYAGE ENDED", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color(1, 0.5, 0.4))
	draw_string(font, Vector2(340, 340), game_over_reason, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.9, 0.9, 0.9))
	draw_string(font, Vector2(340, 390), "Total Profit: %d gold" % total_profit, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(1, 0.9, 0.5))
	RenderKit.draw_button(self, Rect2(490, 500, 300, 70), true)
	draw_string(font, Vector2(490, 548), "SAIL AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, Color(1, 1, 1))