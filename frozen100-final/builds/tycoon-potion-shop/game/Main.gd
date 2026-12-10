extends Node2D

const FONT_SIZE = 24
const TITLE_FONT_SIZE = 56
const HUD_FONT_SIZE = 26

const SHOP_BG = preload("res://assets/authored/shop_backdrop.svg")
const KNIGHT = preload("res://assets/authored/customer_knight.svg")
const MERCHANT = preload("res://assets/authored/customer_merchant.svg")
const CHILD = preload("res://assets/authored/customer_child.svg")
const POTION_ICONS = preload("res://assets/authored/potion_icons.svg")

const INGREDIENTS = ["Moonpetal", "Emberroot", "Frostcap", "Sunleaf", "Shadowmoss", "Crystal Dust"]
const INGREDIENT_COLORS = [Color(0.6, 0.85, 1.0), Color(1.0, 0.55, 0.3), Color(0.7, 0.9, 1.0), Color(1.0, 0.9, 0.4), Color(0.5, 0.4, 0.7), Color(0.9, 0.8, 1.0)]

const RECIPES = [
	{"name": "Healing Draught", "type": "healing", "ingredients": ["Moonpetal", "Sunleaf"], "base_price": 20, "color": Color(1.0, 0.5, 0.5)},
	{"name": "Cure Elixir", "type": "curing", "ingredients": ["Frostcap", "Moonpetal"], "base_price": 25, "color": Color(0.5, 1.0, 0.7)},
	{"name": "Strength Brew", "type": "buffing", "ingredients": ["Emberroot", "Sunleaf"], "base_price": 30, "color": Color(0.8, 0.5, 1.0)},
	{"name": "Antidote", "type": "curing", "ingredients": ["Shadowmoss", "Frostcap"], "base_price": 22, "color": Color(0.5, 1.0, 0.7)},
	{"name": "Vigor Tonic", "type": "buffing", "ingredients": ["Crystal Dust", "Emberroot"], "base_price": 35, "color": Color(0.8, 0.5, 1.0)},
]

const CUSTOMER_TYPES = [
	{"name": "Knight", "need": "healing", "symptom": "Coughing", "tex": KNIGHT},
	{"name": "Merchant", "need": "curing", "symptom": "Cursed", "tex": MERCHANT},
	{"name": "Child", "need": "curing", "symptom": "Poisoned", "tex": CHILD},
	{"name": "Knight", "need": "buffing", "symptom": "Weakened", "tex": KNIGHT},
	{"name": "Merchant", "need": "healing", "symptom": "Wounded", "tex": MERCHANT},
]

var state = "title"
var gold = 100
var reputation = 50
var day = 1
var week = 1
var phase = "morning"
var phase_timer = 0.0
var phase_duration = 8.0

var inventory = {}
var shelf = {}
var prices = {}
var discovered = [0, 1]
var selected_ingredients = []
var cauldron_result = ""
var cauldron_quality = 0
var cauldron_timer = 0.0
var brewing = false

var customers = []
var customer_spawn_timer = 0.0
var customer_spawn_interval = 3.0
var customer_id_counter = 0

var message = ""
var message_timer = 0.0
var total_sold = 0
var total_gold_earned = 0
var happy_customers = 0
var unhappy_customers = 0
var week_gold_start = 100

var buttons = []
var hover_button = -1
var time = 0.0
var rng = RandomNumberGenerator.new()

var font = null

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	for ing in INGREDIENTS:
		inventory[ing] = 5
	for i in range(RECIPES.size()):
		shelf[i] = 0
		prices[i] = RECIPES[i]["base_price"]
	week_gold_start = gold
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a == "--scenario":
			pass
		if a.begins_with("scenario="):
			var sc = a.split("=")[1]
			load_scenario(sc)
		elif a == "shop":
			load_scenario("shop")
		elif a == "result":
			load_scenario("result")
		elif a == "brew":
			load_scenario("brew")

func load_scenario(sc):
	if sc == "shop":
		state = "shop"
		phase = "afternoon"
		gold = 150
		reputation = 60
		shelf[0] = 3
		shelf[1] = 2
		spawn_customer()
	elif sc == "result":
		state = "result"
		gold = 320
		reputation = 72
		total_sold = 18
		total_gold_earned = 220
		happy_customers = 14
		unhappy_customers = 4
		week = 2
	elif sc == "brew":
		state = "shop"
		phase = "morning"
		gold = 120
		reputation = 55

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)
	elif event is InputEventMouseMotion:
		update_hover(event.position)

func handle_key(keycode):
	if state == "title":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			start_game()
	elif state == "shop":
		if keycode == KEY_1:
			select_ingredient(0)
		elif keycode == KEY_2:
			select_ingredient(1)
		elif keycode == KEY_3:
			select_ingredient(2)
		elif keycode == KEY_4:
			select_ingredient(3)
		elif keycode == KEY_5:
			select_ingredient(4)
		elif keycode == KEY_6:
			select_ingredient(5)
		elif keycode == KEY_SPACE:
			brew_potion()
		elif keycode == KEY_ENTER:
			advance_phase()
		elif keycode == KEY_ESCAPE:
			state = "title"
	elif state == "result":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			next_week()

func handle_click(pos):
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			start_game()
	elif state == "shop":
		handle_shop_click(pos)
	elif state == "result":
		if Rect2(490, 600, 300, 70).has_point(pos):
			next_week()

func handle_shop_click(pos):
	for i in range(INGREDIENTS.size()):
		var r = Rect2(40 + i * 90, 560, 80, 80)
		if r.has_point(pos):
			select_ingredient(i)
			return
	if Rect2(640, 560, 200, 80).has_point(pos):
		brew_potion()
		return
	if Rect2(880, 560, 200, 80).has_point(pos):
		advance_phase()
		return
	for i in range(RECIPES.size()):
		var r = Rect2(40 + i * 240, 380, 220, 60)
		if r.has_point(pos):
			if shelf[i] > 0:
				sell_potion(i)
			return
	for c in customers:
		if c["rect"].has_point(pos):
			serve_customer(c)
			return

func update_hover(pos):
	hover_button = -1
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			hover_button = 0
	elif state == "shop":
		for i in range(INGREDIENTS.size()):
			if Rect2(40 + i * 90, 560, 80, 80).has_point(pos):
				hover_button = 100 + i
		if Rect2(640, 560, 200, 80).has_point(pos):
			hover_button = 1
		if Rect2(880, 560, 200, 80).has_point(pos):
			hover_button = 2
	elif state == "result":
		if Rect2(490, 600, 300, 70).has_point(pos):
			hover_button = 0

func start_game():
	state = "shop"
	phase = "morning"
	phase_timer = 0.0
	message = "Welcome to the Gilded Cauldron!"
	message_timer = 3.0

func select_ingredient(idx):
	if idx < 0 or idx >= INGREDIENTS.size():
		return
	var ing = INGREDIENTS[idx]
	if inventory[ing] <= 0:
		message = "No " + ing + " left!"
		message_timer = 2.0
		return
	if selected_ingredients.size() >= 2:
		selected_ingredients.clear()
	selected_ingredients.append(ing)
	message = "Added " + ing
	message_timer = 1.5

func brew_potion():
	if selected_ingredients.size() < 2:
		message = "Select 2 ingredients first!"
		message_timer = 2.0
		return
	if brewing:
		return
	var found = -1
	for i in range(RECIPES.size()):
		var rec = RECIPES[i]
		var ings = rec["ingredients"]
		if selected_ingredients.size() == 2 and ings.size() == 2:
			if (selected_ingredients[0] == ings[0] and selected_ingredients[1] == ings[1]) or (selected_ingredients[0] == ings[1] and selected_ingredients[1] == ings[0]):
				found = i
				break
	if found >= 0:
		for ing in selected_ingredients:
			inventory[ing] -= 1
		brewing = true
		cauldron_timer = 1.5
		cauldron_result = RECIPES[found]["name"]
		cauldron_quality = 1 + rng.randi() % 3
		if not found in discovered:
			discovered.append(found)
			message = "New recipe discovered: " + RECIPES[found]["name"] + "!"
		else:
			message = "Brewing " + RECIPES[found]["name"] + "..."
		message_timer = 2.0
		selected_ingredients.clear()
	else:
		message = "That combination fizzles..."
		message_timer = 2.0
		selected_ingredients.clear()

func finish_brew():
	brewing = false
	for i in range(RECIPES.size()):
		if RECIPES[i]["name"] == cauldron_result:
			shelf[i] += 1
			break
	message = cauldron_result + " added to shelf!"
	message_timer = 2.0

func sell_potion(idx):
	if shelf[idx] <= 0:
		return
	shelf[idx] -= 1
	var price = prices[idx]
	gold += price
	total_gold_earned += price
	total_sold += 1
	message = "Sold " + RECIPES[idx]["name"] + " for " + str(price) + "g"
	message_timer = 2.0

func serve_customer(c):
	if c["served"]:
		return
	var need = c["need"]
	var best = -1
	for i in range(RECIPES.size()):
		if RECIPES[i]["type"] == need and shelf[i] > 0:
			best = i
			break
	if best >= 0:
		shelf[best] -= 1
		var price = prices[best]
		gold += price
		total_gold_earned += price
		total_sold += 1
		happy_customers += 1
		reputation = min(100, reputation + 2)
		c["served"] = true
		c["happy"] = true
		message = c["name"] + " is happy! +" + str(price) + "g"
		message_timer = 2.0
	else:
		unhappy_customers += 1
		reputation = max(0, reputation - 3)
		c["served"] = true
		c["happy"] = false
		message = c["name"] + " left unhappy - no " + need + " potion!"
		message_timer = 2.5

func spawn_customer():
	if customers.size() >= 3:
		return
	var ct = CUSTOMER_TYPES[rng.randi() % CUSTOMER_TYPES.size()]
	var c = {
		"name": ct["name"],
		"need": ct["need"],
		"symptom": ct["symptom"],
		"tex": ct["tex"],
		"served": false,
		"happy": false,
		"rect": Rect2(0, 0, 0, 0),
		"id": customer_id_counter,
		"x": 0.0,
		"target_x": 0.0,
	}
	customer_id_counter += 1
	customers.append(c)

func advance_phase():
	if phase == "morning":
		phase = "afternoon"
		message = "Afternoon: customers arrive!"
		message_timer = 2.0
	elif phase == "afternoon":
		phase = "evening"
		message = "Evening: restock time"
		message_timer = 2.0
	else:
		end_day()

func end_day():
	day += 1
	phase = "morning"
	phase_timer = 0.0
	customers.clear()
	if day > 7:
		state = "result"
		week += 1
		day = 1
		week_gold_start = gold
	else:
		message = "Day " + str(day) + " begins!"
		message_timer = 2.0

func next_week():
	state = "shop"
	phase = "morning"
	day = 1
	week_gold_start = gold
	message = "Week " + str(week) + " begins!"
	message_timer = 2.0

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if brewing:
		cauldron_timer -= delta
		if cauldron_timer <= 0:
			finish_brew()
	if state == "shop":
		phase_timer += delta
		if phase == "afternoon":
			customer_spawn_timer -= delta
			if customer_spawn_timer <= 0:
				spawn_customer()
				customer_spawn_timer = customer_spawn_interval
		for c in customers:
			if c["served"]:
				c["x"] = lerp(c["x"], 1400.0, delta * 2.0)
			else:
				c["target_x"] = 200.0 + customers.find(c) * 180.0
				c["x"] = lerp(c["x"], c["target_x"], delta * 3.0)
		customers = customers.filter(func(c): return c["x"] < 1350.0)
	queue_redraw()

func _draw():
	if state == "title":
		draw_title()
	elif state == "shop":
		draw_shop()
	elif state == "result":
		draw_result()

func draw_title():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.05, 0.15, 0.55))
	var f = font
	draw_string(f, Vector2(640, 200), "POTION SHOP", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_FONT_SIZE, Color(1.0, 0.85, 0.5))
	draw_string(f, Vector2(640, 260), "The Gilded Cauldron", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.8, 0.9, 1.0))
	draw_texture_rect(POTION_ICONS, Rect2(460, 300, 360, 120), false)
	var btn_col = Color(0.5, 0.3, 0.7) if hover_button != 0 else Color(0.65, 0.4, 0.85)
	draw_rect(Rect2(490, 480, 300, 70), btn_col)
	draw_rect(Rect2(490, 480, 300, 70), Color(1.0, 0.85, 0.5), false, 3.0)
	draw_string(f, Vector2(640, 525), "OPEN SHOP", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, Color(1, 1, 1))
	draw_string(f, Vector2(640, 620), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.7, 0.7, 0.8))

func draw_shop():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.05, 0.15, 0.35))
	draw_hud()
	draw_customers()
	draw_shelf()
	draw_cauldron()
	draw_ingredients()
	draw_buttons()
	draw_message()

func draw_hud():
	var f = font
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.15, 0.1, 0.2, 0.9))
	draw_rect(Rect2(0, 58, 1280, 4), Color(0.5, 0.3, 0.7))
	draw_string(f, Vector2(20, 40), "Gold: " + str(gold), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_FONT_SIZE, Color(1.0, 0.85, 0.5))
	draw_string(f, Vector2(240, 40), "Rep: " + str(reputation), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_FONT_SIZE, Color(0.6, 0.9, 1.0))
	draw_string(f, Vector2(440, 40), "Day " + str(day) + " / Week " + str(week), HORIZONTAL_ALIGNMENT_LEFT, 300, HUD_FONT_SIZE, Color(0.9, 0.9, 0.9))
	var phase_col = Color(1.0, 0.9, 0.5) if phase == "morning" else (Color(1.0, 0.6, 0.4) if phase == "afternoon" else Color(0.6, 0.5, 0.9))
	draw_string(f, Vector2(900, 40), phase.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 200, HUD_FONT_SIZE, phase_col)
	draw_string(f, Vector2(1100, 40), "Sold: " + str(total_sold), HORIZONTAL_ALIGNMENT_LEFT, 160, HUD_FONT_SIZE, Color(0.8, 0.8, 0.8))

func draw_customers():
	var f = font
	for c in customers:
		var x = c["x"]
		var y = 200.0
		if c["served"]:
			draw_texture_rect(c["tex"], Rect2(x - 55, y, 110, 150), false, Color(1, 1, 1, 0.4))
		else:
			draw_texture_rect(c["tex"], Rect2(x - 55, y, 110, 150), false)
			draw_string(f, Vector2(x, y - 10), c["symptom"], HORIZONTAL_ALIGNMENT_CENTER, 110, 20, Color(1.0, 0.5, 0.5))
			draw_string(f, Vector2(x, y + 170), c["name"], HORIZONTAL_ALIGNMENT_CENTER, 110, 20, Color(0.9, 0.9, 0.9))
			c["rect"] = Rect2(x - 55, y, 110, 150)

func draw_shelf():
	var f = font
	draw_rect(Rect2(20, 360, 1240, 100), Color(0.15, 0.1, 0.2, 0.85))
	draw_rect(Rect2(20, 360, 1240, 100), Color(0.5, 0.3, 0.7), false, 3.0)
	draw_string(f, Vector2(30, 385), "SHELF", HORIZONTAL_ALIGNMENT_LEFT, 100, 20, Color(0.7, 0.6, 0.9))
	for i in range(RECIPES.size()):
		var x = 40 + i * 240
		var rec = RECIPES[i]
		var known = i in discovered
		var col = rec["color"] if known else Color(0.3, 0.3, 0.3)
		draw_rect(Rect2(x, 395, 220, 55), Color(0.2, 0.15, 0.25))
		draw_rect(Rect2(x, 395, 220, 55), col, false, 2.0)
		if known:
			draw_string(f, Vector2(x + 10, 420), rec["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 18, col)
			draw_string(f, Vector2(x + 10, 442), "x" + str(shelf[i]) + "  " + str(prices[i]) + "g", HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.9, 0.9, 0.9))
		else:
			draw_string(f, Vector2(x + 10, 425), "???", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.5, 0.5, 0.5))

func draw_cauldron():
	var f = font
	draw_rect(Rect2(440, 470, 400, 80), Color(0.15, 0.1, 0.2, 0.85))
	draw_rect(Rect2(440, 470, 400, 80), Color(0.5, 0.3, 0.7), false, 3.0)
	if brewing:
		draw_string(f, Vector2(640, 505), "Brewing... " + cauldron_result, HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(0.6, 1.0, 0.8))
		var prog = 1.0 - cauldron_timer / 1.5
		draw_rect(Rect2(460, 520, 360 * prog, 15), Color(0.5, 1.0, 0.7))
	else:
		var sel_text = "Cauldron: "
		if selected_ingredients.size() == 0:
			sel_text += "empty"
		else:
			sel_text += " + ".join(selected_ingredients)
		draw_string(f, Vector2(640, 505), sel_text, HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(0.8, 0.8, 0.9))
		draw_string(f, Vector2(640, 535), "Select 2 ingredients, then BREW", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(0.6, 0.6, 0.7))

func draw_ingredients():
	var f = font
	draw_string(f, Vector2(40, 555), "INGREDIENTS (1-6):", HORIZONTAL_ALIGNMENT_LEFT, 300, 18, Color(0.7, 0.6, 0.9))
	for i in range(INGREDIENTS.size()):
		var x = 40 + i * 90
		var ing = INGREDIENTS[i]
		var count = inventory[ing]
		var col = INGREDIENT_COLORS[i]
		var hovered = hover_button == 100 + i
		draw_rect(Rect2(x, 560, 80, 80), Color(0.2, 0.15, 0.25) if not hovered else Color(0.3, 0.2, 0.4))
		draw_rect(Rect2(x, 560, 80, 80), col, false, 2.0)
		draw_circle(Vector2(x + 40, 585), 15, col)
		draw_string(f, Vector2(x + 40, 620), str(count), HORIZONTAL_ALIGNMENT_CENTER, 80, 20, Color(1, 1, 1))
		draw_string(f, Vector2(x + 40, 638), ing.substr(0, 6), HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color(0.8, 0.8, 0.8))

func draw_buttons():
	var f = font
	var brew_col = Color(0.3, 0.6, 0.4) if hover_button != 1 else Color(0.4, 0.8, 0.5)
	draw_rect(Rect2(640, 560, 200, 80), brew_col)
	draw_rect(Rect2(640, 560, 200, 80), Color(0.6, 1.0, 0.7), false, 3.0)
	draw_string(f, Vector2(740, 608), "BREW", HORIZONTAL_ALIGNMENT_CENTER, 200, 28, Color(1, 1, 1))
	var adv_col = Color(0.5, 0.3, 0.7) if hover_button != 2 else Color(0.65, 0.4, 0.85)
	draw_rect(Rect2(880, 560, 200, 80), adv_col)
	draw_rect(Rect2(880, 560, 200, 80), Color(1.0, 0.85, 0.5), false, 3.0)
	draw_string(f, Vector2(980, 608), "NEXT PHASE", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(1, 1, 1))

func draw_message():
	if message_timer > 0:
		var f = font
		var alpha = min(1.0, message_timer)
		draw_rect(Rect2(340, 660, 600, 45), Color(0.1, 0.05, 0.15, 0.9 * alpha))
		draw_rect(Rect2(340, 660, 600, 45), Color(1.0, 0.85, 0.5, alpha), false, 2.0)
		draw_string(f, Vector2(640, 690), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(1, 1, 1, alpha))

func draw_result():
	draw_texture_rect(SHOP_BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.05, 0.15, 0.7))
	var f = font
	draw_string(f, Vector2(640, 100), "WEEK " + str(week - 1) + " COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color(1.0, 0.85, 0.5))
	draw_rect(Rect2(240, 140, 800, 420), Color(0.15, 0.1, 0.2, 0.95))
	draw_rect(Rect2(240, 140, 800, 420), Color(0.5, 0.3, 0.7), false, 4.0)
	var stats = [
		["Gold Earned", str(total_gold_earned) + "g"],
		["Potions Sold", str(total_sold)],
		["Happy Customers", str(happy_customers)],
		["Unhappy Customers", str(unhappy_customers)],
		["Reputation", str(reputation)],
		["Current Gold", str(gold) + "g"],
	]
	for i in range(stats.size()):
		var y = 200 + i * 55
		draw_string(f, Vector2(300, y), stats[i][0], HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(0.8, 0.8, 0.9))
		draw_string(f, Vector2(900, y), stats[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 200, 26, Color(1.0, 0.85, 0.5))
	var btn_col = Color(0.5, 0.3, 0.7) if hover_button != 0 else Color(0.65, 0.4, 0.85)
	draw_rect(Rect2(490, 600, 300, 70), btn_col)
	draw_rect(Rect2(490, 600, 300, 70), Color(1.0, 0.85, 0.5), false, 3.0)
	draw_string(f, Vector2(640, 645), "NEXT WEEK", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, Color(1, 1, 1))