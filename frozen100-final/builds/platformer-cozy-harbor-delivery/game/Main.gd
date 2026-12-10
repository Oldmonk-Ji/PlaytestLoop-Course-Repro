extends Node2D

const RenderKit = preload("res://RenderKit.gd")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const PLAY_TOP = 96.0
const PLAY_BOTTOM = 660.0

const COL_BG = Color(0.09, 0.16, 0.22)
const COL_INK = Color(0.10, 0.09, 0.08)
const COL_CREAM = Color(0.98, 0.93, 0.82)
const COL_GOLD = Color(0.98, 0.78, 0.32)
const COL_RED = Color(0.86, 0.32, 0.28)
const COL_GREEN = Color(0.42, 0.72, 0.48)
const COL_BLUE = Color(0.36, 0.62, 0.82)

var font: Font

# Game state
var state: String = "title"  # title, shift, result, upgrade
var t: float = 0.0
var shift_time: float = 0.0
var shift_length: float = 90.0
var coins: int = 0
var deliveries: int = 0
var missed: int = 0
var reputation: float = 1.0
var shift_number: int = 1

# Boat
var boat_pos: Vector2 = Vector2(640, 380)
var boat_vel: Vector2 = Vector2.ZERO
var boat_angle: float = 0.0
var carried: int = -1  # index of carried order, -1 = empty
var cargo_cap: int = 1
var engine_power: float = 1.0
var hint_level: int = 0

# Orders
var orders: Array = []
var order_spawn_timer: float = 0.0
var next_order_id: int = 0

# Islands (obstacles)
var islands: Array = []

# Pickup crates
var crates: Array = []

# Customers (destinations)
var customers: Array = []

# Buoys (decorative + bounce)
var buoys: Array = []

# Feedback
var feedback_text: String = ""
var feedback_timer: float = 0.0
var feedback_color: Color = COL_GOLD
var particles: Array = []

# Upgrade screen
var upgrade_choice: int = 0
var upgrade_options: Array = []

# Result
var result_rating: String = ""
var result_stars: int = 0

# Input
var keys_down: Dictionary = {}

func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()
	_setup_harbor()
	_check_scenario()

func _check_scenario() -> void:
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc == "shift":
				_start_shift()
			elif sc == "result":
				_start_shift()
				shift_time = shift_length - 2.0
				coins = 42
				deliveries = 5
				missed = 1
				reputation = 0.82
			elif sc == "upgrade":
				_start_shift()
				shift_time = shift_length - 1.0
				coins = 55
				deliveries = 6
				missed = 0
				reputation = 0.95
			elif sc == "title_flow":
				pass

func _setup_harbor() -> void:
	islands = [
		{"pos": Vector2(220, 220), "r": 70.0},
		{"pos": Vector2(1050, 200), "r": 60.0},
		{"pos": Vector2(640, 520), "r": 55.0},
		{"pos": Vector2(380, 560), "r": 50.0},
		{"pos": Vector2(920, 560), "r": 65.0},
	]
	buoys = [
		Vector2(480, 300), Vector2(800, 300),
		Vector2(500, 460), Vector2(780, 460),
		Vector2(640, 200), Vector2(640, 620),
	]
	crates = [
		Vector2(160, 400), Vector2(1120, 400), Vector2(640, 160),
	]
	customers = [
		Vector2(300, 160), Vector2(980, 160), Vector2(640, 620),
		Vector2(160, 560), Vector2(1120, 560),
	]

func _start_shift() -> void:
	state = "shift"
	shift_time = shift_length
	coins = 0
	deliveries = 0
	missed = 0
	reputation = 1.0
	carried = -1
	boat_pos = Vector2(640, 380)
	boat_vel = Vector2.ZERO
	orders.clear()
	order_spawn_timer = 0.0
	next_order_id = 0
	feedback_text = ""
	feedback_timer = 0.0
	particles.clear()
	_spawn_order()
	_spawn_order()

func _spawn_order() -> void:
	if orders.size() >= 4:
		return
	var dest_idx = randi() % customers.size()
	var urgency = randf_range(8.0, 18.0)
	var order = {
		"id": next_order_id,
		"dest": dest_idx,
		"time_left": urgency,
		"max_time": urgency,
		"picked": false,
	}
	next_order_id += 1
	orders.append(order)

func _process(delta: float) -> void:
	t += delta
	if state == "shift":
		_update_shift(delta)
	elif state == "result":
		pass
	elif state == "upgrade":
		pass
	_update_particles(delta)
	if feedback_timer > 0:
		feedback_timer -= delta
	queue_redraw()

func _update_shift(delta: float) -> void:
	shift_time -= delta
	if shift_time <= 0:
		_end_shift()
		return

	# Boat movement
	var accel = Vector2.ZERO
	if keys_down.has(KEY_LEFT) or keys_down.has(KEY_A):
		accel.x -= 1.0
	if keys_down.has(KEY_RIGHT) or keys_down.has(KEY_D):
		accel.x += 1.0
	if keys_down.has(KEY_UP) or keys_down.has(KEY_W):
		accel.y -= 1.0
	if keys_down.has(KEY_DOWN) or keys_down.has(KEY_S):
		accel.y += 1.0
	if accel.length() > 0:
		accel = accel.normalized()
	boat_vel += accel * 900.0 * engine_power * delta
	boat_vel *= 0.92
	var max_speed = 260.0 * engine_power
	if boat_vel.length() > max_speed:
		boat_vel = boat_vel.normalized() * max_speed
	boat_pos += boat_vel * delta
	if boat_vel.length() > 10:
		boat_angle = boat_vel.angle()

	# Bounds
	boat_pos.x = clamp(boat_pos.x, 40, VIEW_W - 40)
	boat_pos.y = clamp(boat_pos.y, PLAY_TOP + 20, PLAY_BOTTOM - 20)

	# Island collision
	for isl in islands:
		var d = boat_pos.distance_to(isl.pos)
		if d < isl.r + 18:
			var push = (boat_pos - isl.pos).normalized()
			boat_pos = isl.pos + push * (isl.r + 18)
			boat_vel = boat_vel.bounce(push) * 0.5

	# Buoy bounce
	for b in buoys:
		var d = boat_pos.distance_to(b)
		if d < 22:
			var push = (boat_pos - b).normalized()
			boat_pos = b + push * 22
			boat_vel = boat_vel.bounce(push) * 0.6

	# Pickup crates
	if carried < 0:
		for i in range(crates.size()):
			if boat_pos.distance_to(crates[i]) < 40:
				_try_pickup()
				break

	# Delivery
	if carried >= 0:
		var order = orders[carried]
		var dest = customers[order.dest]
		if boat_pos.distance_to(dest) < 45:
			_deliver(carried)

	# Order timers
	for i in range(orders.size() - 1, -1, -1):
		var o = orders[i]
		if i == carried:
			continue
		o.time_left -= delta
		if o.time_left <= 0:
			_miss_order(i)

	# Spawn new orders
	order_spawn_timer -= delta
	if order_spawn_timer <= 0:
		order_spawn_timer = randf_range(6.0, 10.0)
		_spawn_order()

func _try_pickup() -> void:
	if orders.size() == 0:
		return
	# Pick the most urgent order
	var best = -1
	var best_time = 999.0
	for i in range(orders.size()):
		if orders[i].time_left < best_time:
			best_time = orders[i].time_left
			best = i
	if best >= 0:
		carried = best
		orders[best].picked = true
		_show_feedback("Picked up parcel!", COL_GOLD)
		_spawn_particles(boat_pos, COL_GOLD, 8)

func _deliver(idx: int) -> void:
	var o = orders[idx]
	var bonus = int(o.time_left / o.max_time * 10.0)
	var earned = 8 + bonus
	coins += earned
	deliveries += 1
	reputation = min(1.0, reputation + 0.05)
	_show_feedback("Delivered! +%d coins" % earned, COL_GREEN)
	_spawn_particles(customers[o.dest], COL_GREEN, 14)
	orders.remove_at(idx)
	carried = -1

func _miss_order(idx: int) -> void:
	missed += 1
	reputation = max(0.0, reputation - 0.12)
	_show_feedback("Order expired!", COL_RED)
	_spawn_particles(customers[orders[idx].dest], COL_RED, 10)
	if idx == carried:
		carried = -1
	orders.remove_at(idx)
	if carried > idx:
		carried -= 1

func _end_shift() -> void:
	state = "result"
	var total = deliveries + missed
	var ratio = float(deliveries) / max(1.0, float(total))
	if ratio >= 0.9:
		result_rating = "Harbor Legend"
		result_stars = 3
	elif ratio >= 0.65:
		result_rating = "Trusty Courier"
		result_stars = 2
	elif ratio >= 0.4:
		result_rating = "Rookie Deckhand"
		result_stars = 1
	else:
		result_rating = "Stormy Day"
		result_stars = 0
	_setup_upgrades()

func _setup_upgrades() -> void:
	upgrade_options = [
		{"name": "Faster Engine", "desc": "Boat speed +15%", "cost": 20, "icon": "boat"},
		{"name": "Bigger Hold", "desc": "Carry 2 parcels", "cost": 30, "icon": "crate"},
		{"name": "Route Hints", "desc": "Show delivery arrows", "cost": 25, "icon": "buoy"},
	]
	upgrade_choice = 0

func _show_feedback(text: String, col: Color) -> void:
	feedback_text = text
	feedback_color = col
	feedback_timer = 1.8

func _spawn_particles(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang = randf() * TAU
		var spd = randf_range(40, 140)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": 0.8,
			"col": col,
		})

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.pos += p.vel * delta
		p.vel *= 0.94
		p.life -= delta
		if p.life <= 0:
			particles.remove_at(i)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed:
			keys_down[k.keycode] = true
			_handle_key_press(k.keycode)
		else:
			keys_down.erase(k.keycode)
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)

func _handle_key_press(key: int) -> void:
	if state == "title":
		if key == KEY_ENTER or key == KEY_SPACE:
			_start_shift()
	elif state == "result":
		if key == KEY_ENTER or key == KEY_SPACE:
			state = "upgrade"
	elif state == "upgrade":
		if key == KEY_1:
			upgrade_choice = 0
		elif key == KEY_2:
			upgrade_choice = 1
		elif key == KEY_3:
			upgrade_choice = 2
		elif key == KEY_LEFT:
			upgrade_choice = max(0, upgrade_choice - 1)
		elif key == KEY_RIGHT:
			upgrade_choice = min(2, upgrade_choice + 1)
		elif key == KEY_ENTER or key == KEY_SPACE:
			_apply_upgrade()

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		_start_shift()
	elif state == "result":
		state = "upgrade"
	elif state == "upgrade":
		for i in range(3):
			var r = _upgrade_rect(i)
			if r.has_point(pos):
				upgrade_choice = i
				_apply_upgrade()
				return

func _apply_upgrade() -> void:
	var opt = upgrade_options[upgrade_choice]
	if coins >= opt.cost:
		coins -= opt.cost
		if upgrade_choice == 0:
			engine_power += 0.15
		elif upgrade_choice == 1:
			cargo_cap = 2
		elif upgrade_choice == 2:
			hint_level += 1
	shift_number += 1
	_start_shift()

func _upgrade_rect(i: int) -> Rect2:
	var w = 320.0
	var gap = 40.0
	var total = w * 3 + gap * 2
	var start_x = (VIEW_W - total) / 2.0
	return Rect2(start_x + i * (w + gap), 260, w, 320)

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "shift":
		_draw_shift()
	elif state == "result":
		_draw_result()
	elif state == "upgrade":
		_draw_upgrade()

func _draw_title() -> void:
	RenderKit.draw_title(self, t)
	# Title text
	var f = font
	draw_string(f, Vector2(0, 200), "COZY HARBOR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_CREAM)
	draw_string(f, Vector2(0, 280), "DELIVERY", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_GOLD)
	draw_string(f, Vector2(0, 360), "A quiet courier's day on the water", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, COL_CREAM)
	# Start button
	var btn = Rect2(VIEW_W / 2 - 160, 440, 320, 70)
	RenderKit.draw_button(self, btn, true)
	draw_string(f, Vector2(btn.position.x, btn.position.y + 46), "PRESS ENTER TO START", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 26, COL_INK)
	draw_string(f, Vector2(0, 620), "Arrow keys / WASD to steer  •  Pick up crates  •  Deliver to customers", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_CREAM)

func _draw_shift() -> void:
	RenderKit.draw_map(self, t)
	# Islands
	for isl in islands:
		draw_circle(isl.pos, isl.r, Color(0.32, 0.42, 0.28))
		draw_circle(isl.pos, isl.r * 0.7, Color(0.42, 0.52, 0.34))
	# Buoys
	for b in buoys:
		RenderKit.draw_buoy(self, b, t)
	# Crates
	for c in crates:
		RenderKit.draw_crate(self, c, t)
	# Customers
	for i in range(customers.size()):
		var has_order = false
		for o in orders:
			if o.dest == i:
				has_order = true
				break
		RenderKit.draw_customer(self, customers[i], has_order, t)
	# Route hints
	if hint_level > 0 and carried >= 0:
		var dest = customers[orders[carried].dest]
		_draw_arrow(boat_pos, dest, COL_GOLD)
	# Boat
	RenderKit.draw_boat(self, boat_pos, boat_angle, t)
	# Carried indicator
	if carried >= 0:
		draw_circle(boat_pos + Vector2(0, -30), 10, COL_GOLD)
	# Particles
	for p in particles:
		var a = p.life / 0.8
		draw_circle(p.pos, 5 * a, Color(p.col.r, p.col.g, p.col.b, a))
	# HUD
	RenderKit.draw_top_bar(self)
	var f = font
	draw_string(f, Vector2(30, 50), "SHIFT %d" % shift_number, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_CREAM)
	draw_string(f, Vector2(30, 82), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_GOLD)
	draw_string(f, Vector2(VIEW_W - 230, 50), "Deliveries: %d" % deliveries, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_CREAM)
	draw_string(f, Vector2(VIEW_W - 230, 82), "Missed: %d" % missed, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_RED)
	# Shift meter
	var meter_rect = Rect2(VIEW_W / 2 - 150, 30, 300, 24)
	RenderKit.draw_meter(self, meter_rect, shift_time / shift_length, shift_time < 15)
	draw_string(f, Vector2(meter_rect.position.x, meter_rect.position.y + 20), "SHIFT TIME", HORIZONTAL_ALIGNMENT_CENTER, meter_rect.size.x, 18, COL_INK)
	# Orders panel
	_draw_orders_panel()
	# Feedback
	if feedback_timer > 0:
		var alpha = min(1.0, feedback_timer * 2.0)
		draw_string(f, Vector2(0, 140), feedback_text, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(feedback_color.r, feedback_color.g, feedback_color.b, alpha))

func _draw_orders_panel() -> void:
	var f = font
	var panel = Rect2(VIEW_W - 300, 110, 280, 200)
	RenderKit.draw_panel(self, panel)
	draw_string(f, Vector2(panel.position.x + 16, panel.position.y + 30), "ORDERS", HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_INK)
	for i in range(orders.size()):
		var o = orders[i]
		var y = panel.position.y + 60 + i * 34
		var col = COL_INK
		if i == carried:
			col = COL_GOLD
		elif o.time_left < 5:
			col = COL_RED
		var dest_name = _dest_name(o.dest)
		draw_string(f, Vector2(panel.position.x + 16, y), "%s  %.0fs" % [dest_name, o.time_left], HORIZONTAL_ALIGNMENT_LEFT, 240, 20, col)

func _dest_name(idx: int) -> String:
	var names = ["North Pier", "East Dock", "South Quay", "West Wharf", "Lighthouse"]
	return names[idx % names.size()]

func _draw_arrow(from: Vector2, to: Vector2, col: Color) -> void:
	var dir = (to - from).normalized()
	var perp = Vector2(-dir.y, dir.x)
	var mid = from + dir * 60
	draw_line(from, mid, col, 4)
	draw_line(mid, mid - dir * 16 + perp * 10, col, 4)
	draw_line(mid, mid - dir * 16 - perp * 10, col, 4)

func _draw_result() -> void:
	RenderKit.draw_result_backdrop(self, t)
	var f = font
	draw_string(f, Vector2(0, 140), "SHIFT COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, COL_CREAM)
	var panel = Rect2(VIEW_W / 2 - 300, 200, 600, 340)
	RenderKit.draw_panel(self, panel)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 60), "Deliveries: %d" % deliveries, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 30, COL_INK)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 110), "Missed: %d" % missed, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 30, COL_INK)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 160), "Coins earned: %d" % coins, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 30, COL_GOLD)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 220), result_rating, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 40, COL_GOLD)
	for i in range(3):
		var bx = VIEW_W / 2 - 60 + i * 60
		RenderKit.draw_badge(self, Vector2(bx, panel.position.y + 280), 22, "star" if i < result_stars else "empty")
	draw_string(f, Vector2(0, 620), "Press ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, COL_CREAM)

func _draw_upgrade() -> void:
	RenderKit.draw_result_backdrop(self, t)
	var f = font
	draw_string(f, Vector2(0, 120), "UPGRADE YOUR BOAT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_CREAM)
	draw_string(f, Vector2(0, 170), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_GOLD)
	for i in range(3):
		var r = _upgrade_rect(i)
		var opt = upgrade_options[i]
		var active = coins >= opt.cost
		RenderKit.draw_upgrade_card(self, r, opt.icon, active)
		draw_string(f, Vector2(r.position.x, r.position.y + 60), opt.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, COL_INK)
		draw_string(f, Vector2(r.position.x, r.position.y + 100), opt.desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, COL_INK)
		draw_string(f, Vector2(r.position.x, r.position.y + 280), "%d coins" % opt.cost, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, COL_GOLD if active else COL_RED)
		if i == upgrade_choice:
			draw_rect(r.grow(6), COL_GOLD, false, 4)
	draw_string(f, Vector2(0, 640), "Press 1/2/3 or click to buy  •  ENTER to confirm", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_CREAM)