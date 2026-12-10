extends Node2D

const W = 1280
const H = 720
const FONT_SIZE = 24
const TITLE_SIZE = 64

var font: Font
var t: float = 0.0
var state: String = "title"
var scenario: String = ""
var rng: RandomNumberGenerator

var coins: int = 0
var shift: int = 1
var orders_completed: int = 0
var orders_failed: int = 0
var tips: int = 0
var stars: int = 0
var shift_time: float = 0.0
var shift_duration: float = 60.0
var shift_active: bool = false

var orders: Array = []
var stations: Array = []
var selected_station: int = -1
var held_ingredient: String = ""
var mouse_pos: Vector2 = Vector2.ZERO
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO

var upgrades: Dictionary = {}
var unlocked_recipes: Array = ["salad"]

var recipes: Dictionary = {
	"salad": {"name": "Salad", "steps": ["chop", "plate"], "reward": 10, "time": 20.0},
	"burger": {"name": "Burger", "steps": ["chop", "grill", "plate"], "reward": 20, "time": 25.0},
	"fries": {"name": "Fries", "steps": ["chop", "fry", "plate"], "reward": 15, "time": 22.0},
	"soup": {"name": "Soup", "steps": ["chop", "boil", "plate"], "reward": 18, "time": 24.0},
	"pizza": {"name": "Pizza", "steps": ["chop", "bake", "plate"], "reward": 25, "time": 28.0},
}

var station_defs: Array = [
	{"name": "Chop", "type": "chop", "pos": Vector2(200, 400), "color": Color(0.4, 0.7, 0.4)},
	{"name": "Grill", "type": "grill", "pos": Vector2(480, 400), "color": Color(0.8, 0.4, 0.3)},
	{"name": "Fryer", "type": "fry", "pos": Vector2(760, 400), "color": Color(0.9, 0.7, 0.3)},
	{"name": "Oven", "type": "bake", "pos": Vector2(1040, 400), "color": Color(0.7, 0.5, 0.8)},
	{"name": "Plate", "type": "plate", "pos": Vector2(640, 580), "color": Color(0.5, 0.6, 0.8)},
]

var storefront_tex: Texture2D
var chef_tex: Texture2D
var station_tex: Texture2D
var ticket_tex: Texture2D

var shop_items: Array = [
	{"name": "Faster Stove", "desc": "Cook 20% faster", "cost": 50, "id": "stove"},
	{"name": "Bigger Fryer", "desc": "Fry 2 at once", "cost": 60, "id": "fryer"},
	{"name": "New Recipe: Burger", "desc": "Unlock burger", "cost": 80, "id": "burger"},
	{"name": "New Recipe: Fries", "desc": "Unlock fries", "cost": 70, "id": "fries"},
	{"name": "New Recipe: Soup", "desc": "Unlock soup", "cost": 90, "id": "soup"},
	{"name": "New Recipe: Pizza", "desc": "Unlock pizza", "cost": 120, "id": "pizza"},
]

var buttons: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng = RandomNumberGenerator.new()
	rng.seed = 12345
	storefront_tex = preload("res://assets/authored/storefront.svg")
	chef_tex = preload("res://assets/authored/chef.svg")
	station_tex = preload("res://assets/authored/station.svg")
	ticket_tex = preload("res://assets/authored/order_ticket.svg")
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "shift":
		start_shift()
	elif scenario == "shop":
		state = "shop"
		coins = 200
		orders_completed = 3
		shift = 2
	elif scenario == "result":
		state = "result"
		orders_completed = 5
		orders_failed = 1
		tips = 35
		coins = 85
		stars = 3
	queue_redraw()

func start_shift() -> void:
	state = "play"
	shift_active = true
	shift_time = 0.0
	orders.clear()
	orders_completed = 0
	orders_failed = 0
	tips = 0
	stations.clear()
	for sd in station_defs:
		stations.append({"def": sd, "busy": false, "progress": 0.0, "item": "", "step": ""})
	spawn_order()
	spawn_order()
	queue_redraw()

func spawn_order() -> void:
	if orders.size() >= 4:
		return
	var pool = unlocked_recipes.duplicate()
	var rname = pool[rng.randi() % pool.size()]
	var rec = recipes[rname]
	var order = {
		"recipe": rname,
		"name": rec["name"],
		"steps": rec["steps"].duplicate(),
		"current_step": 0,
		"time_left": rec["time"],
		"max_time": rec["time"],
		"reward": rec["reward"],
		"done": false,
		"failed": false,
	}
	orders.append(order)

func _process(delta: float) -> void:
	t += delta
	if state == "play" and shift_active:
		shift_time += delta
		for o in orders:
			if not o["done"] and not o["failed"]:
				o["time_left"] -= delta
				if o["time_left"] <= 0:
					o["failed"] = true
					orders_failed += 1
		for s in stations:
			if s["busy"]:
				s["progress"] += delta
				if s["progress"] >= 2.0:
					s["busy"] = false
					s["progress"] = 0.0
		if shift_time >= shift_duration:
			end_shift()
		if orders.size() < 3 and rng.randf() < 0.01:
			spawn_order()
	queue_redraw()

func end_shift() -> void:
	shift_active = false
	state = "result"
	stars = 1
	if orders_completed >= 3:
		stars = 2
	if orders_completed >= 5:
		stars = 3
	if orders_failed > 2:
		stars = max(1, stars - 1)
	coins += tips + orders_completed * 10

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		if dragging:
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				mouse_pos = event.position
				handle_click(event.position)
			else:
				if dragging:
					handle_drop(event.position)
					dragging = false
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			handle_key(event.keycode)

func handle_key(key: int) -> void:
	if key == KEY_ESCAPE:
		if state == "play":
			end_shift()
		elif state == "shop" or state == "result":
			state = "title"
		queue_redraw()
	elif key == KEY_SPACE:
		if state == "title":
			start_shift()
		elif state == "result":
			state = "shop"
		elif state == "shop":
			start_shift()
		queue_redraw()

func handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			start_shift()
		queue_redraw()
	elif state == "play":
		for i in range(stations.size()):
			var s = stations[i]
			var r = Rect2(s["def"]["pos"].x - 100, s["def"]["pos"].y - 80, 200, 160)
			if r.has_point(pos):
				interact_station(i)
				return
		# check orders for serving
		for o in orders:
			if o["done"] and not o["failed"]:
				pass
		queue_redraw()
	elif state == "result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "shop"
		queue_redraw()
	elif state == "shop":
		for i in range(shop_items.size()):
			var item = shop_items[i]
			var col = i % 3
			var row = i / 3
			var r = Rect2(200 + col * 300, 200 + row * 180, 260, 150)
			if r.has_point(pos):
				buy_item(item)
				return
		if Rect2(490, 620, 300, 70).has_point(pos):
			start_shift()
		queue_redraw()

func buy_item(item: Dictionary) -> void:
	if coins >= item["cost"] and not upgrades.has(item["id"]):
		coins -= item["cost"]
		upgrades[item["id"]] = true
		if item["id"] in recipes:
			if not item["id"] in unlocked_recipes:
				unlocked_recipes.append(item["id"])
		queue_redraw()

func interact_station(idx: int) -> void:
	var s = stations[idx]
	var stype = s["def"]["type"]
	if s["busy"]:
		return
	# find matching order step
	for o in orders:
		if o["done"] or o["failed"]:
			continue
		if o["current_step"] >= o["steps"].size():
			continue
		var step = o["steps"][o["current_step"]]
		if step == stype:
			s["busy"] = true
			s["progress"] = 0.0
			s["item"] = o["name"]
			s["step"] = step
			o["current_step"] += 1
			if o["current_step"] >= o["steps"].size():
				o["done"] = true
				orders_completed += 1
				var bonus = int(o["time_left"] / o["max_time"] * 10)
				tips += bonus
				coins += o["reward"] + bonus
			return

func handle_drop(pos: Vector2) -> void:
	pass

func _draw() -> void:
	if state == "title":
		draw_title()
	elif state == "play":
		draw_play()
	elif state == "result":
		draw_result()
	elif state == "shop":
		draw_shop()

func draw_title() -> void:
	draw_texture_rect(storefront_tex, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.3))
	draw_string(font, Vector2(W/2 - 200, 180), "KITCHEN RUSH", HORIZONTAL_ALIGNMENT_CENTER, 400, TITLE_SIZE, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(W/2 - 200, 240), "A Cooking Simulation", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 0.8, 0.6))
	draw_texture_rect(chef_tex, Rect2(W/2 - 100, 280, 200, 240), false)
	var btn = Rect2(490, 480, 300, 70)
	draw_rect(btn, Color(0.9, 0.3, 0.2))
	draw_rect(btn, Color(1, 0.5, 0.3), false, 4)
	draw_string(font, Vector2(490, 525), "START SHIFT", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color.WHITE)
	draw_string(font, Vector2(W/2 - 200, 620), "Click or press SPACE", HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(0.9, 0.9, 0.9))

func draw_play() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.15, 0.12, 0.18))
	# floor
	draw_rect(Rect2(0, 300, W, H - 300), Color(0.25, 0.2, 0.22))
	for i in range(0, W, 80):
		draw_line(Vector2(i, 300), Vector2(i, H), Color(0.3, 0.25, 0.27), 2)
	# top bar
	draw_rect(Rect2(0, 0, W, 100), Color(0.1, 0.08, 0.12))
	draw_string(font, Vector2(20, 40), "SHIFT %d" % shift, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(20, 75), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(1, 0.8, 0.3))
	var time_left = max(0, shift_duration - shift_time)
	draw_string(font, Vector2(W/2 - 100, 50), "Time: %d" % int(time_left), HORIZONTAL_ALIGNMENT_CENTER, 200, 32, Color(1, 0.5, 0.3))
	draw_string(font, Vector2(W - 250, 40), "Done: %d" % orders_completed, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.5, 1, 0.5))
	draw_string(font, Vector2(W - 250, 75), "Failed: %d" % orders_failed, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(1, 0.5, 0.5))
	# orders
	for i in range(orders.size()):
		var o = orders[i]
		var ox = 20 + i * 300
		var oy = 110
		draw_texture_rect(ticket_tex, Rect2(ox, oy, 280, 160), false)
		draw_string(font, Vector2(ox + 20, oy + 55), o["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.2, 0.1, 0.1))
		var step_text = ""
		for j in range(o["steps"].size()):
			if j < o["current_step"]:
				step_text += "[x] "
			elif j == o["current_step"]:
				step_text += ">" + o["steps"][j] + " "
			else:
				step_text += o["steps"][j] + " "
		draw_string(font, Vector2(ox + 20, oy + 85), step_text, HORIZONTAL_ALIGNMENT_LEFT, 240, 16, Color(0.3, 0.2, 0.2))
		var ratio = o["time_left"] / o["max_time"]
		draw_rect(Rect2(ox + 20, oy + 100, 240, 12), Color(0.3, 0.2, 0.2))
		var bar_col = Color(0.3, 0.9, 0.3) if ratio > 0.5 else (Color(0.9, 0.8, 0.2) if ratio > 0.25 else Color(0.9, 0.2, 0.2))
		draw_rect(Rect2(ox + 20, oy + 100, 240 * ratio, 12), bar_col)
		if o["done"]:
			draw_string(font, Vector2(ox + 20, oy + 140), "DONE!", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.2, 0.8, 0.2))
		elif o["failed"]:
			draw_string(font, Vector2(ox + 20, oy + 140), "FAILED", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.9, 0.2, 0.2))
	# stations
	for i in range(stations.size()):
		var s = stations[i]
		var p = s["def"]["pos"]
		var r = Rect2(p.x - 100, p.y - 80, 200, 160)
		draw_texture_rect(station_tex, r, false)
		draw_string(font, Vector2(p.x - 80, p.y - 50), s["def"]["name"], HORIZONTAL_ALIGNMENT_LEFT, 160, 22, Color(1, 1, 1))
		if s["busy"]:
			var pr = s["progress"] / 2.0
			draw_rect(Rect2(p.x - 80, p.y + 40, 160, 16), Color(0.2, 0.2, 0.2))
			draw_rect(Rect2(p.x - 80, p.y + 40, 160 * pr, 16), Color(1, 0.7, 0.2))
	# chef
	draw_texture_rect(chef_tex, Rect2(560, 620, 80, 96), false)

func draw_result() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.1, 0.08, 0.15))
	draw_rect(Rect2(240, 100, 800, 500), Color(0.2, 0.15, 0.25))
	draw_rect(Rect2(240, 100, 800, 500), Color(0.9, 0.7, 0.3), false, 4)
	draw_string(font, Vector2(240, 180), "SHIFT COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 800, 48, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(340, 260), "Orders Completed: %d" % orders_completed, HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color(0.5, 1, 0.5))
	draw_string(font, Vector2(340, 310), "Orders Failed: %d" % orders_failed, HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color(1, 0.5, 0.5))
	draw_string(font, Vector2(340, 360), "Tips Earned: %d" % tips, HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(340, 410), "Total Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color(1, 0.8, 0.3))
	for i in range(3):
		var col = Color(1, 0.9, 0.3) if i < stars else Color(0.3, 0.3, 0.3)
		draw_circle(Vector2(540 + i * 100, 480), 30, col)
	var btn = Rect2(490, 560, 300, 70)
	draw_rect(btn, Color(0.3, 0.6, 0.9))
	draw_rect(btn, Color(0.5, 0.8, 1), false, 4)
	draw_string(font, Vector2(490, 605), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color.WHITE)

func draw_shop() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.1, 0.15))
	draw_string(font, Vector2(0, 80), "UPGRADE SHOP", HORIZONTAL_ALIGNMENT_CENTER, W, 48, Color(1, 0.9, 0.5))
	draw_string(font, Vector2(20, 40), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 0.8, 0.3))
	for i in range(shop_items.size()):
		var item = shop_items[i]
		var col = i % 3
		var row = i / 3
		var r = Rect2(200 + col * 300, 200 + row * 180, 260, 150)
		var owned = upgrades.has(item["id"])
		draw_rect(r, Color(0.25, 0.2, 0.3) if not owned else Color(0.2, 0.3, 0.2))
		draw_rect(r, Color(0.9, 0.7, 0.3) if not owned else Color(0.5, 0.9, 0.5), false, 3)
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 40), item["name"], HORIZONTAL_ALIGNMENT_LEFT, 230, 22, Color.WHITE)
		draw_string(font, Vector2(r.position.x + 15, r.position.y + 75), item["desc"], HORIZONTAL_ALIGNMENT_LEFT, 230, 18, Color(0.8, 0.8, 0.8))
		if owned:
			draw_string(font, Vector2(r.position.x + 15, r.position.y + 120), "OWNED", HORIZONTAL_ALIGNMENT_LEFT, 230, 22, Color(0.5, 1, 0.5))
		else:
			draw_string(font, Vector2(r.position.x + 15, r.position.y + 120), "%d coins" % item["cost"], HORIZONTAL_ALIGNMENT_LEFT, 230, 22, Color(1, 0.9, 0.3))
	var btn = Rect2(490, 620, 300, 70)
	draw_rect(btn, Color(0.3, 0.7, 0.3))
	draw_rect(btn, Color(0.5, 1, 0.5), false, 4)
	draw_string(font, Vector2(490, 665), "START NEXT SHIFT", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color.WHITE)