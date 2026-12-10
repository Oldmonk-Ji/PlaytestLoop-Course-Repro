extends Node2D

const SHOP_BG = preload("res://assets/authored/shop_interior.svg")
const ADVENTURER = preload("res://assets/authored/adventurer.svg")
const THIEF = preload("res://assets/authored/thief.svg")
const DUNGEON_BG = preload("res://assets/authored/dungeon_corridor.svg")
const COIN_PURSE = preload("res://assets/authored/coin_purse.svg")

const GOLD_TARGET = 500
const START_GOLD = 60
const MAX_DAYS = 8

enum Phase { TITLE, SHOP, DUNGEON, UPGRADE, RESULT }

var phase = Phase.TITLE
var day = 1
var gold = START_GOLD
var total_profit = 0
var thieves_caught = 0
var thieves_escaped = 0
var items_sold = 0
var rng = RandomNumberGenerator.new()
var t = 0.0
var font = null

# Shop state
var stock = []
var shelves = []
var customers = []
var selected_item = -1
var price_slider = 0.5
var dragging_slider = false
var shop_timer = 0.0
var shop_spawn_timer = 0.0
var shop_message = ""
var shop_message_timer = 0.0
var upgrades = {"display": 0, "security": 0, "space": 0}
var upgrade_cards = []

# Dungeon state
var player_pos = Vector2(200, 560)
var player_vel = Vector2.ZERO
var player_hp = 5
var player_max_hp = 5
var dungeon_loot = []
var dungeon_enemies = []
var dungeon_attack_timer = 0.0
var dungeon_attack_flash = 0.0
var dungeon_timer = 0.0
var dungeon_done = false
var dungeon_msg = ""
var dungeon_msg_timer = 0.0
var keys_down = {}

# Result
var result_win = false
var result_reason = ""

# Buttons
var btn_start = Rect2(490, 440, 300, 70)
var btn_continue = Rect2(490, 600, 300, 70)
var btn_attack = Rect2(1080, 600, 160, 80)

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_init_stock()
	_init_shelves()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "title_flow":
		phase = Phase.TITLE
	elif scenario == "shop_day":
		phase = Phase.SHOP
		_start_shop_day()
	elif scenario == "dungeon":
		phase = Phase.DUNGEON
		_start_dungeon()
	elif scenario == "upgrade":
		phase = Phase.UPGRADE
		_build_upgrade_cards()
	elif scenario == "result":
		phase = Phase.RESULT
		result_win = true
		result_reason = "You reached the gold target!"
	elif scenario == "near_victory":
		gold = 480
		day = 6
		phase = Phase.SHOP
		_start_shop_day()
	else:
		phase = Phase.TITLE

func _init_stock():
	stock = [
		{"name": "Iron Sword", "base": 30, "type": "weapon", "icon": "sword"},
		{"name": "Health Potion", "base": 15, "type": "potion", "icon": "potion"},
		{"name": "Leather Armor", "base": 25, "type": "armor", "icon": "armor"},
		{"name": "Dagger", "base": 20, "type": "weapon", "icon": "dagger"},
		{"name": "Mana Potion", "base": 18, "type": "potion", "icon": "potion"},
	]

func _init_shelves():
	shelves = []
	for i in range(3):
		shelves.append({"item": null, "price": 0, "rect": Rect2(120 + i * 360, 200, 300, 200)})

func _start_shop_day():
	customers = []
	shop_timer = 0.0
	shop_spawn_timer = 0.0
	shop_message = "Day %d - Set prices and serve customers!" % day
	shop_message_timer = 3.0
	selected_item = -1
	price_slider = 0.5
	# Place starter items on shelves
	for i in range(min(3, stock.size())):
		if shelves[i]["item"] == null:
			shelves[i]["item"] = stock[i]
			shelves[i]["price"] = int(stock[i]["base"] * 1.2)

func _start_dungeon():
	player_pos = Vector2(200, 560)
	player_vel = Vector2.ZERO
	player_hp = player_max_hp
	dungeon_loot = []
	dungeon_enemies = []
	dungeon_timer = 0.0
	dungeon_done = false
	dungeon_msg = "Explore the dungeon! Move with arrows, attack with SPACE."
	dungeon_msg_timer = 3.0
	# Spawn loot
	for i in range(4):
		dungeon_loot.append({
			"pos": Vector2(400 + i * 200, 560),
			"collected": false,
			"item": stock[rng.randi() % stock.size()] if stock.size() > 0 else {"name": "Gold", "base": 10, "type": "gold", "icon": "gold"}
		})
	# Spawn enemies
	for i in range(2 + day / 2):
		dungeon_enemies.append({
			"pos": Vector2(600 + i * 250, 560),
			"hp": 2,
			"alive": true,
			"flash": 0.0
		})

func _build_upgrade_cards():
	upgrade_cards = [
		{"id": "display", "name": "Display Case", "desc": "Customers pay 15% more", "cost": 80, "icon": "display"},
		{"id": "security", "name": "Security Ward", "desc": "Thieves are slower", "cost": 100, "icon": "security"},
		{"id": "space", "name": "Larger Floor", "desc": "+1 shelf slot", "cost": 120, "icon": "space"},
	]

func _process(delta):
	t += delta
	if shop_message_timer > 0:
		shop_message_timer -= delta
	if dungeon_msg_timer > 0:
		dungeon_msg_timer -= delta
	if dungeon_attack_flash > 0:
		dungeon_attack_flash -= delta
	if phase == Phase.SHOP:
		_update_shop(delta)
	elif phase == Phase.DUNGEON:
		_update_dungeon(delta)
	queue_redraw()

func _update_shop(delta):
	shop_timer += delta
	shop_spawn_timer -= delta
	if shop_spawn_timer <= 0 and customers.size() < 4 and shop_timer < 25.0:
		shop_spawn_timer = 3.0 + rng.randf() * 2.0
		_spawn_customer()
	for c in customers:
		c["timer"] += delta
		if c["state"] == "browsing":
			if c["timer"] > 2.0:
				_try_purchase(c)
		elif c["state"] == "leaving":
			c["pos"] += c["vel"] * delta
			if c["pos"].x > 1300 or c["pos"].x < -100:
				c["done"] = true
		elif c["state"] == "stealing":
			c["pos"] += c["vel"] * delta
			if c["pos"].x > 1300:
				c["done"] = true
				thieves_escaped += 1
				shop_message = "A thief escaped with your goods!"
				shop_message_timer = 2.5
	customers = customers.filter(func(c): return not c.get("done", false))
	if shop_timer > 25.0 and customers.size() == 0:
		_end_shop_day()

func _spawn_customer():
	var is_thief = rng.randf() < 0.25 + day * 0.03
	var budget = 40 + rng.randi() % 80 + day * 10
	var pref = ["weapon", "potion", "armor"][rng.randi() % 3]
	customers.append({
		"pos": Vector2(-80, 480 + rng.randi() % 60),
		"vel": Vector2(120, 0),
		"state": "browsing",
		"timer": 0.0,
		"is_thief": is_thief,
		"budget": budget,
		"pref": pref,
		"target_shelf": rng.randi() % 3,
		"done": false,
		"carried": null,
		"flash": 0.0
	})

func _try_purchase(c):
	var shelf_idx = c["target_shelf"]
	if shelf_idx >= shelves.size() or shelves[shelf_idx]["item"] == null:
		c["state"] = "leaving"
		c["vel"] = Vector2(-150, 0)
		return
	var item = shelves[shelf_idx]["item"]
	var price = shelves[shelf_idx]["price"]
	if c["is_thief"]:
		c["state"] = "stealing"
		c["carried"] = item
		c["vel"] = Vector2(280, 0)
		shelves[shelf_idx]["item"] = null
		shop_message = "THIEF! Click them to tackle!"
		shop_message_timer = 2.5
		return
	if price <= c["budget"] and (item["type"] == c["pref"] or rng.randf() < 0.5):
		gold += price
		total_profit += price - item["base"]
		items_sold += 1
		shelves[shelf_idx]["item"] = null
		c["state"] = "leaving"
		c["vel"] = Vector2(-150, 0)
		shop_message = "Sold %s for %d gold!" % [item["name"], price]
		shop_message_timer = 2.0
	else:
		c["state"] = "leaving"
		c["vel"] = Vector2(-150, 0)
		shop_message = "Customer scoffed at the price!"
		shop_message_timer = 2.0

func _end_shop_day():
	if gold >= GOLD_TARGET:
		phase = Phase.RESULT
		result_win = true
		result_reason = "You reached the gold target!"
		return
	if day >= MAX_DAYS:
		phase = Phase.RESULT
		result_win = false
		result_reason = "The season ended. Final gold: %d" % gold
		return
	phase = Phase.UPGRADE
	_build_upgrade_cards()

func _update_dungeon(delta):
	dungeon_timer += delta
	var move = Vector2.ZERO
	if keys_down.get(KEY_LEFT, false) or keys_down.get(KEY_A, false):
		move.x -= 1
	if keys_down.get(KEY_RIGHT, false) or keys_down.get(KEY_D, false):
		move.x += 1
	if keys_down.get(KEY_UP, false) or keys_down.get(KEY_W, false):
		move.y -= 1
	if keys_down.get(KEY_DOWN, false) or keys_down.get(KEY_S, false):
		move.y += 1
	if move.length() > 0:
		move = move.normalized()
	player_vel = move * 300.0
	player_pos += player_vel * delta
	player_pos.x = clamp(player_pos.x, 100, 1180)
	player_pos.y = clamp(player_pos.y, 200, 600)
	# Collect loot
	for l in dungeon_loot:
		if not l["collected"] and player_pos.distance_to(l["pos"]) < 50:
			l["collected"] = true
			stock.append(l["item"])
			dungeon_msg = "Picked up %s!" % l["item"]["name"]
			dungeon_msg_timer = 1.5
	# Enemy AI
	for e in dungeon_enemies:
		if not e["alive"]:
			continue
		if e["flash"] > 0:
			e["flash"] -= delta
		var dir = (player_pos - e["pos"])
		if dir.length() > 40:
			dir = dir.normalized()
			e["pos"] += dir * 80.0 * delta
		if e["pos"].distance_to(player_pos) < 50 and dungeon_attack_timer <= 0:
			player_hp -= 1
			dungeon_attack_timer = 1.0
			dungeon_msg = "Ouch! -1 HP"
			dungeon_msg_timer = 1.0
	if dungeon_attack_timer > 0:
		dungeon_attack_timer -= delta
	if player_hp <= 0:
		dungeon_done = true
		dungeon_msg = "You were defeated! Returning to shop..."
		dungeon_msg_timer = 2.0
		phase = Phase.SHOP
		day += 1
		_start_shop_day()
		return
	# Check all loot collected or enemies dead
	var all_loot = true
	for l in dungeon_loot:
		if not l["collected"]:
			all_loot = false
	var all_enemies = true
	for e in dungeon_enemies:
		if e["alive"]:
			all_enemies = false
	if all_loot and all_enemies and not dungeon_done:
		dungeon_done = true
		dungeon_msg = "Dungeon cleared! Returning to shop..."
		dungeon_msg_timer = 2.0
		phase = Phase.SHOP
		day += 1
		_start_shop_day()

func _attack():
	if phase != Phase.DUNGEON:
		return
	dungeon_attack_flash = 0.2
	for e in dungeon_enemies:
		if e["alive"] and e["pos"].distance_to(player_pos) < 120:
			e["hp"] -= 1
			e["flash"] = 0.3
			if e["hp"] <= 0:
				e["alive"] = false
				gold += 15
				dungeon_msg = "Enemy defeated! +15 gold"
				dungeon_msg_timer = 1.5

func _input(event):
	if event is InputEventKey:
		if event.keycode == KEY_SPACE and event.pressed and not event.echo:
			if phase == Phase.TITLE:
				phase = Phase.SHOP
				_start_shop_day()
			elif phase == Phase.DUNGEON:
				_attack()
			elif phase == Phase.UPGRADE:
				_confirm_upgrade()
			elif phase == Phase.RESULT:
				_reset_game()
		if event.keycode == KEY_ENTER and event.pressed and not event.echo:
			if phase == Phase.TITLE:
				phase = Phase.SHOP
				_start_shop_day()
			elif phase == Phase.UPGRADE:
				_confirm_upgrade()
			elif phase == Phase.RESULT:
				_reset_game()
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
			keys_down[event.keycode] = event.pressed
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_click(event.position)
			else:
				dragging_slider = false
	if event is InputEventMouseMotion:
		if dragging_slider and phase == Phase.SHOP:
			price_slider = clamp((event.position.x - 400) / 480.0, 0.0, 1.0)
			if selected_item >= 0 and selected_item < shelves.size() and shelves[selected_item]["item"] != null:
				shelves[selected_item]["price"] = int(shelves[selected_item]["item"]["base"] * (0.5 + price_slider * 2.0))

func _handle_click(pos):
	if phase == Phase.TITLE:
		if btn_start.has_point(pos):
			phase = Phase.SHOP
			_start_shop_day()
	elif phase == Phase.SHOP:
		# Check thief clicks
		for c in customers:
			if c["state"] == "stealing" and c["pos"].distance_to(pos) < 60:
				c["done"] = true
				thieves_caught += 1
				gold += 20
				shop_message = "Caught the thief! +20 gold"
				shop_message_timer = 2.0
				return
		# Check shelf clicks
		for i in range(shelves.size()):
			if shelves[i]["rect"].has_point(pos) and shelves[i]["item"] != null:
				selected_item = i
				price_slider = clamp((shelves[i]["price"] / shelves[i]["item"]["base"] - 0.5) / 2.0, 0.0, 1.0)
				return
		# Check slider
		if Rect2(400, 560, 480, 30).has_point(pos):
			dragging_slider = true
			price_slider = clamp((pos.x - 400) / 480.0, 0.0, 1.0)
			if selected_item >= 0 and selected_item < shelves.size() and shelves[selected_item]["item"] != null:
				shelves[selected_item]["price"] = int(shelves[selected_item]["item"]["base"] * (0.5 + price_slider * 2.0))
		# Check continue button
		if btn_continue.has_point(pos):
			_end_shop_day()
	elif phase == Phase.DUNGEON:
		if btn_attack.has_point(pos):
			_attack()
	elif phase == Phase.UPGRADE:
		for i in range(upgrade_cards.size()):
			var card_rect = Rect2(200 + i * 320, 250, 280, 300)
			if card_rect.has_point(pos):
				_buy_upgrade(upgrade_cards[i])
		if btn_continue.has_point(pos):
			_confirm_upgrade()
	elif phase == Phase.RESULT:
		if btn_continue.has_point(pos):
			_reset_game()

func _buy_upgrade(card):
	if gold >= card["cost"]:
		gold -= card["cost"]
		upgrades[card["id"]] += 1
		shop_message = "Upgraded %s!" % card["name"]
		shop_message_timer = 2.0
		_build_upgrade_cards()

func _confirm_upgrade():
	day += 1
	phase = Phase.SHOP
	_start_shop_day()

func _reset_game():
	day = 1
	gold = START_GOLD
	total_profit = 0
	thieves_caught = 0
	thieves_escaped = 0
	items_sold = 0
	upgrades = {"display": 0, "security": 0, "space": 0}
	_init_stock()
	_init_shelves()
	phase = Phase.TITLE

func _draw():
	if phase == Phase.TITLE:
		_draw_title()
	elif phase == Phase.SHOP:
		_draw_shop()
	elif phase == Phase.DUNGEON:
		_draw_dungeon()
	elif phase == Phase.UPGRADE:
		_draw_upgrade()
	elif phase == Phase.RESULT:
		_draw_result()

func _draw_title():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.4))
	# Title panel
	draw_rect(Rect2(340, 120, 600, 200), Color(0.1, 0.07, 0.04, 0.9))
	draw_rect(Rect2(340, 120, 600, 200), Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(640, 200), "DUNGEON SHOP", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 260), "Price wisely. Guard fiercely.", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.8, 0.75, 0.65))
	# Start button
	draw_rect(btn_start, Color(0.55, 0.35, 0.15))
	draw_rect(btn_start, Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(640, 485), "OPEN SHOP", HORIZONTAL_ALIGNMENT_CENTER, 300, 36, Color(1, 0.95, 0.8))
	# Coin purse
	draw_texture_rect(COIN_PURSE, Rect2(560, 540, 160, 160), false)
	draw_string(font, Vector2(640, 700), "Press SPACE or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.8, 0.75, 0.65))

func _draw_shop():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	# HUD
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.1, 0.07, 0.04, 0.9))
	draw_rect(Rect2(0, 60, 1280, 4), Color(0.79, 0.64, 0.29))
	draw_string(font, Vector2(30, 42), "Day %d / %d" % [day, MAX_DAYS], HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(400, 42), "Gold: %d / %d" % [gold, GOLD_TARGET], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(900, 42), "Thieves caught: %d" % thieves_caught, HORIZONTAL_ALIGNMENT_LEFT, 350, 28, Color(0.95, 0.85, 0.55))
	# Shelves
	for i in range(shelves.size()):
		var s = shelves[i]
		var r = s["rect"]
		draw_rect(r, Color(0.15, 0.1, 0.06, 0.8))
		draw_rect(r, Color(0.79, 0.64, 0.29), false, 3)
		if s["item"] != null:
			var item = s["item"]
			_draw_item_icon(item, r.position + Vector2(150, 80), 60)
			draw_string(font, r.position + Vector2(150, 160), item["name"], HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(0.95, 0.85, 0.55))
			draw_string(font, r.position + Vector2(150, 190), "%d gold" % s["price"], HORIZONTAL_ALIGNMENT_CENTER, 300, 22, Color(0.9, 0.75, 0.4))
			if i == selected_item:
				draw_rect(r, Color(1, 0.9, 0.5), false, 4)
		else:
			draw_string(font, r.position + Vector2(150, 100), "Empty", HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(0.5, 0.45, 0.4))
	# Price slider
	if selected_item >= 0 and selected_item < shelves.size() and shelves[selected_item]["item"] != null:
		draw_rect(Rect2(380, 540, 520, 70), Color(0.1, 0.07, 0.04, 0.9))
		draw_rect(Rect2(380, 540, 520, 70), Color(0.79, 0.64, 0.29), false, 3)
		draw_string(font, Vector2(640, 565), "Set Price: %d gold" % shelves[selected_item]["price"], HORIZONTAL_ALIGNMENT_CENTER, 520, 24, Color(0.95, 0.85, 0.55))
		draw_rect(Rect2(400, 580, 480, 20), Color(0.2, 0.15, 0.1))
		draw_rect(Rect2(400, 580, 480 * price_slider, 20), Color(0.79, 0.64, 0.29))
		draw_circle(Vector2(400 + 480 * price_slider, 590), 14, Color(1, 0.9, 0.5))
	# Customers
	for c in customers:
		var tex = THIEF if c["is_thief"] else ADVENTURER
		var cpos = c["pos"]
		draw_texture_rect(tex, Rect2(cpos.x - 50, cpos.y - 130, 100, 130), false)
		if c["state"] == "browsing":
			draw_string(font, cpos + Vector2(0, -140), "Budget: %d" % c["budget"], HORIZONTAL_ALIGNMENT_CENTER, 100, 20, Color(0.9, 0.85, 0.6))
		elif c["state"] == "stealing":
			draw_string(font, cpos + Vector2(0, -140), "THIEF!", HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(1, 0.3, 0.3))
	# Message
	if shop_message_timer > 0:
		draw_rect(Rect2(340, 640, 600, 50), Color(0.1, 0.07, 0.04, 0.9))
		draw_rect(Rect2(340, 640, 600, 50), Color(0.79, 0.64, 0.29), false, 3)
		draw_string(font, Vector2(640, 672), shop_message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.95, 0.85, 0.55))
	# Continue button
	draw_rect(btn_continue, Color(0.55, 0.35, 0.15))
	draw_rect(btn_continue, Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(640, 645), "END DAY", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 0.95, 0.8))

func _draw_item_icon(item, pos, size):
	var col = Color(0.8, 0.8, 0.8)
	if item["type"] == "weapon":
		col = Color(0.7, 0.75, 0.85)
	elif item["type"] == "potion":
		col = Color(0.8, 0.3, 0.3)
	elif item["type"] == "armor":
		col = Color(0.5, 0.6, 0.4)
	draw_circle(pos, size * 0.5, col)
	draw_circle(pos, size * 0.35, col.lightened(0.3))

func _draw_dungeon():
	draw_texture_rect(DUNGEON_BG, Rect2(0, 0, 1280, 720), false)
	# HUD
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.1, 0.07, 0.04, 0.9))
	draw_rect(Rect2(0, 60, 1280, 4), Color(0.79, 0.64, 0.29))
	draw_string(font, Vector2(30, 42), "Dungeon - Day %d" % day, HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(500, 42), "HP: %d / %d" % [player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.9, 0.4, 0.4))
	draw_string(font, Vector2(900, 42), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.95, 0.85, 0.55))
	# Loot
	for l in dungeon_loot:
		if not l["collected"]:
			draw_circle(l["pos"], 20, Color(0.9, 0.75, 0.3))
			draw_circle(l["pos"], 12, Color(1, 0.9, 0.5))
	# Enemies
	for e in dungeon_enemies:
		if e["alive"]:
			var col = Color(0.8, 0.2, 0.2) if e["flash"] <= 0 else Color(1, 0.8, 0.8)
			draw_circle(e["pos"], 30, col)
			draw_circle(e["pos"] + Vector2(-10, -8), 6, Color(1, 1, 0.3))
			draw_circle(e["pos"] + Vector2(10, -8), 6, Color(1, 1, 0.3))
	# Player
	draw_circle(player_pos, 28, Color(0.3, 0.5, 0.8))
	draw_circle(player_pos + Vector2(-8, -8), 5, Color(1, 1, 1))
	draw_circle(player_pos + Vector2(8, -8), 5, Color(1, 1, 1))
	if dungeon_attack_flash > 0:
		draw_circle(player_pos, 80, Color(1, 0.9, 0.5, 0.4))
	# Attack button
	draw_rect(btn_attack, Color(0.55, 0.2, 0.15))
	draw_rect(btn_attack, Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(1160, 650), "ATTACK", HORIZONTAL_ALIGNMENT_CENTER, 160, 28, Color(1, 0.95, 0.8))
	# Message
	if dungeon_msg_timer > 0:
		draw_rect(Rect2(340, 640, 600, 50), Color(0.1, 0.07, 0.04, 0.9))
		draw_rect(Rect2(340, 640, 600, 50), Color(0.79, 0.64, 0.29), false, 3)
		draw_string(font, Vector2(640, 672), dungeon_msg, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.95, 0.85, 0.55))

func _draw_upgrade():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.1, 0.07, 0.04, 0.9))
	draw_rect(Rect2(0, 60, 1280, 4), Color(0.79, 0.64, 0.29))
	draw_string(font, Vector2(640, 42), "Shop Upgrades - Gold: %d" % gold, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 140), "Choose an upgrade for your shop", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.95, 0.85, 0.55))
	for i in range(upgrade_cards.size()):
		var card = upgrade_cards[i]
		var r = Rect2(200 + i * 320, 250, 280, 300)
		var can_afford = gold >= card["cost"]
		draw_rect(r, Color(0.15, 0.1, 0.06, 0.9))
		draw_rect(r, Color(0.79, 0.64, 0.29) if can_afford else Color(0.4, 0.35, 0.3), false, 4)
		draw_string(font, r.position + Vector2(140, 60), card["name"], HORIZONTAL_ALIGNMENT_CENTER, 280, 28, Color(0.95, 0.85, 0.55))
		draw_string(font, r.position + Vector2(140, 120), card["desc"], HORIZONTAL_ALIGNMENT_CENTER, 280, 22, Color(0.8, 0.75, 0.65))
		draw_string(font, r.position + Vector2(140, 200), "%d gold" % card["cost"], HORIZONTAL_ALIGNMENT_CENTER, 280, 26, Color(0.9, 0.75, 0.4) if can_afford else Color(0.5, 0.45, 0.4))
		draw_string(font, r.position + Vector2(140, 260), "Owned: %d" % upgrades[card["id"]], HORIZONTAL_ALIGNMENT_CENTER, 280, 22, Color(0.7, 0.65, 0.55))
	draw_rect(btn_continue, Color(0.55, 0.35, 0.15))
	draw_rect(btn_continue, Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(640, 645), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 0.95, 0.8))

func _draw_result():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(340, 100, 600, 500), Color(0.1, 0.07, 0.04, 0.95))
	draw_rect(Rect2(340, 100, 600, 500), Color(0.79, 0.64, 0.29), false, 5)
	var title = "VICTORY!" if result_win else "BANKRUPT"
	var title_col = Color(0.95, 0.85, 0.4) if result_win else Color(0.9, 0.4, 0.4)
	draw_string(font, Vector2(640, 180), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 56, title_col)
	draw_string(font, Vector2(640, 240), result_reason, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.8, 0.75, 0.65))
	draw_string(font, Vector2(640, 320), "Days Survived: %d" % day, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 370), "Total Profit: %d gold" % total_profit, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 420), "Items Sold: %d" % items_sold, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 470), "Thieves Caught: %d" % thieves_caught, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 520), "Thieves Escaped: %d" % thieves_escaped, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.95, 0.85, 0.55))
	draw_texture_rect(COIN_PURSE, Rect2(560, 540, 160, 160), false)
	draw_rect(btn_continue, Color(0.55, 0.35, 0.15))
	draw_rect(btn_continue, Color(0.79, 0.64, 0.29), false, 4)
	draw_string(font, Vector2(640, 645), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 0.95, 0.8))