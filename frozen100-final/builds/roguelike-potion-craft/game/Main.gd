extends Node2D

const CAULDRON = preload("res://assets/authored/cauldron.svg")
const BOTTLE = preload("res://assets/authored/bottle.svg")
const HERB = preload("res://assets/authored/herb.svg")
const SCROLL = preload("res://assets/authored/scroll.svg")

const W = 1280
const H = 720

# Palette
const C_BG = Color("#0d1a14")
const C_BG2 = Color("#132a1f")
const C_PANEL = Color("#1c3a2a")
const C_PANEL_L = Color("#2a5240")
const C_GOLD = Color("#e8c46a")
const C_GOLD_D = Color("#a8842e")
const C_TEXT = Color("#f4ecd8")
const C_DIM = Color("#8fa89a")
const C_GREEN = Color("#7dffb0")
const C_RED = Color("#e05a4a")
const C_BLUE = Color("#6ab8e8")
const C_PURPLE = Color("#b07de8")
const C_ORANGE = Color("#e89a4a")

enum PotionType { HEALING, FIRE, INVIS, STRENGTH, NONE }

const POTION_NAMES = ["Healing", "Fire Resist", "Invisibility", "Strength"]
const POTION_COLORS = [Color("#7dffb0"), Color("#e89a4a"), Color("#b07de8"), Color("#e05a4a")]

# Ingredient nodes on alchemy map
class Ingredient:
	var pos: Vector2
	var name: String
	var props: Array
	var discovered: bool = false
	var is_recipe: bool = false
	var recipe_type: int = -1

var ingredients: Array = []
var cursor_pos: Vector2
var cursor_start: Vector2
var brew_path: Array = []
var brewing: bool = false
var current_brew_props: Array = []
var current_brew_type: int = -1

# Game state
var state: String = "title"  # title, shop, brew, result
var day: int = 1
var max_days: int = 5
var gold: int = 0
var reputation: int = 5
var max_reputation: int = 10
var recipes_discovered: Array = []
var orders: Array = []
var selected_order: int = 0
var message: String = ""
var message_timer: float = 0.0
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var seed_val: int = 12345

# Map reveal
var reveal_radius: float = 260.0
var map_center: Vector2 = Vector2(640, 400)

# Brew cursor
var cursor_speed: float = 220.0
var cursor_vel: Vector2 = Vector2.ZERO

# UI rects
var btn_start: Rect2 = Rect2(490, 520, 300, 70)
var btn_brew: Rect2 = Rect2(980, 600, 260, 70)
var btn_bottle: Rect2 = Rect2(980, 600, 260, 70)
var btn_continue: Rect2 = Rect2(490, 560, 300, 70)
var btn_restart: Rect2 = Rect2(490, 560, 300, 70)

var font: Font

func _ready() -> void:
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "brew":
		seed_val = 777
		start_run()
		state = "brew"
		selected_order = 0
		begin_brew()
	elif scenario == "result":
		seed_val = 999
		start_run()
		day = max_days
		gold = 340
		reputation = 8
		recipes_discovered = [0, 1, 2]
		state = "result"
	elif scenario == "shop":
		seed_val = 555
		start_run()
		state = "shop"
	else:
		state = "title"

func start_run() -> void:
	rng.seed = seed_val
	day = 1
	gold = 0
	reputation = 5
	recipes_discovered = []
	generate_map()
	generate_orders()

func generate_map() -> void:
	ingredients.clear()
	var names = ["Ember Root", "Frost Bloom", "Shadow Fern", "Iron Moss", "Sunpetal", "Moon Dew", "Ash Cap", "Thorn Vine", "Glow Lichen", "Bitter Bark"]
	var prop_sets = [
		[PotionType.HEALING], [PotionType.FIRE], [PotionType.INVIS], [PotionType.STRENGTH],
		[PotionType.HEALING, PotionType.FIRE], [PotionType.INVIS, PotionType.HEALING],
		[PotionType.FIRE, PotionType.STRENGTH], [PotionType.INVIS, PotionType.STRENGTH],
		[PotionType.HEALING, PotionType.INVIS], [PotionType.FIRE, PotionType.HEALING]
	]
	var count = 10
	for i in range(count):
		var ing = Ingredient.new()
		var angle = (float(i) / count) * TAU + rng.randf_range(-0.2, 0.2)
		var dist = rng.randf_range(140, 240)
		ing.pos = map_center + Vector2(cos(angle), sin(angle)) * dist
		ing.name = names[i]
		ing.props = prop_sets[i]
		ing.discovered = false
		ingredients.append(ing)
	# Recipe nodes
	var recipe_types = [PotionType.HEALING, PotionType.FIRE, PotionType.INVIS, PotionType.STRENGTH]
	for i in range(4):
		var ing = Ingredient.new()
		var angle = (float(i) / 4) * TAU + 0.4
		var dist = rng.randf_range(280, 320)
		ing.pos = map_center + Vector2(cos(angle), sin(angle)) * dist
		ing.name = POTION_NAMES[i] + " Recipe"
		ing.props = [recipe_types[i]]
		ing.is_recipe = true
		ing.recipe_type = recipe_types[i]
		ing.discovered = false
		ingredients.append(ing)

func generate_orders() -> void:
	orders.clear()
	var num = 3
	for i in range(num):
		var o = {}
		o["type"] = rng.randi_range(0, 3)
		o["gold"] = 40 + day * 15 + rng.randi_range(0, 20)
		o["rep"] = 1
		o["done"] = false
		orders.append(o)

func begin_brew() -> void:
	brewing = true
	cursor_pos = map_center
	cursor_start = map_center
	brew_path = [map_center]
	current_brew_props = []
	current_brew_type = -1

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "brew" and brewing:
		var move = Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			move.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			move.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			move.y -= 1
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			move.y += 1
		if move.length() > 0:
			move = move.normalized()
			cursor_pos += move * cursor_speed * delta
			cursor_pos.x = clamp(cursor_pos.x, 60, W - 60)
			cursor_pos.y = clamp(cursor_pos.y, 120, H - 60)
			brew_path.append(cursor_pos)
			if brew_path.size() > 400:
				brew_path.pop_front()
			check_ingredient_pass()
	queue_redraw()

func check_ingredient_pass() -> void:
	for ing in ingredients:
		if cursor_pos.distance_to(ing.pos) < 34:
			if not ing.discovered:
				ing.discovered = true
				message = "Discovered: " + ing.name
				message_timer = 2.0
			for p in ing.props:
				if not current_brew_props.has(p):
					current_brew_props.append(p)
			if ing.is_recipe:
				current_brew_type = ing.recipe_type

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_key(kc: int) -> void:
	if state == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			start_run()
			state = "shop"
	elif state == "shop":
		if kc == KEY_1 or kc == KEY_2 or kc == KEY_3:
			selected_order = kc - KEY_1
			if selected_order < orders.size() and not orders[selected_order]["done"]:
				state = "brew"
				begin_brew()
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			if orders.size() > 0 and not orders[selected_order]["done"]:
				state = "brew"
				begin_brew()
	elif state == "brew":
		if kc == KEY_SPACE:
			bottle_potion()
		elif kc == KEY_ESCAPE:
			state = "shop"
			brewing = false
	elif state == "result":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			start_run()
			state = "shop"

func handle_click(pos: Vector2) -> void:
	if state == "title":
		if btn_start.has_point(pos):
			start_run()
			state = "shop"
	elif state == "shop":
		for i in range(orders.size()):
			var r = Rect2(80, 200 + i * 150, 500, 130)
			if r.has_point(pos) and not orders[i]["done"]:
				selected_order = i
				state = "brew"
				begin_brew()
				return
		if btn_brew.has_point(pos):
			if orders.size() > 0 and not orders[selected_order]["done"]:
				state = "brew"
				begin_brew()
	elif state == "brew":
		if btn_bottle.has_point(pos):
			bottle_potion()
	elif state == "result":
		if btn_restart.has_point(pos):
			start_run()
			state = "shop"

func bottle_potion() -> void:
	if current_brew_type < 0:
		message = "No recipe reached! Steer to a recipe zone."
		message_timer = 2.5
		return
	var order = orders[selected_order]
	if order["type"] == current_brew_type:
		order["done"] = true
		gold += order["gold"]
		reputation = min(reputation + order["rep"], max_reputation)
		if not recipes_discovered.has(current_brew_type):
			recipes_discovered.append(current_brew_type)
		message = "Order fulfilled! +%d gold" % order["gold"]
		message_timer = 2.5
	else:
		reputation -= 1
		message = "Wrong potion! -1 reputation"
		message_timer = 2.5
	brewing = false
	# Check day advance
	var all_done = true
	for o in orders:
		if not o["done"]:
			all_done = false
	if all_done:
		advance_day()
	else:
		state = "shop"

func advance_day() -> void:
	day += 1
	if day > max_days:
		state = "result"
		return
	if reputation <= 0:
		state = "result"
		return
	generate_orders()
	state = "shop"
	message = "Day %d begins!" % day
	message_timer = 2.0

func _draw() -> void:
	if state == "title":
		draw_title()
	elif state == "shop":
		draw_shop()
	elif state == "brew":
		draw_brew()
	elif state == "result":
		draw_result()

func draw_bg() -> void:
	draw_rect(Rect2(0, 0, W, H), C_BG)
	# subtle vignette rings
	for i in range(6):
		var r = 200 + i * 120
		draw_arc(Vector2(W / 2, H / 2), r, 0, TAU, 64, Color(0.1, 0.25, 0.18, 0.15), 40)

func draw_panel(rect: Rect2, fill: Color = C_PANEL) -> void:
	draw_rect(rect, fill)
	draw_rect(rect, C_GOLD_D, false, 3)
	draw_rect(Rect2(rect.position + Vector2(4, 4), rect.size - Vector2(8, 8)), C_PANEL_L, false, 1)

func draw_button(rect: Rect2, label: String, active: bool = true) -> void:
	var fill = C_GOLD_D if active else Color("#3a3a3a")
	draw_rect(rect, fill)
	draw_rect(rect, C_GOLD if active else C_DIM, false, 3)
	var fs = 28
	var tw = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, rect.position + Vector2((rect.size.x - tw) / 2, rect.size.y / 2 + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_TEXT)

func draw_title() -> void:
	draw_bg()
	# Cauldron illustration
	var cw = 320
	draw_texture_rect(CAULDRON, Rect2(W / 2 - cw / 2, 120, cw, cw), false)
	# Bottles flanking
	draw_texture_rect(BOTTLE, Rect2(180, 200, 140, 224), false)
	draw_texture_rect(BOTTLE, Rect2(W - 320, 200, 140, 224), false)
	# Title text
	var title = "POTION CRAFT"
	var fs = 72
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((W - tw) / 2, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_GOLD)
	var sub = "Ember & Essence"
	var fs2 = 32
	var tw2 = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x
	draw_string(font, Vector2((W - tw2) / 2, 145), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, C_GREEN)
	draw_button(btn_start, "BEGIN BREWING", true)
	var hint = "Press ENTER or click to start"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((W - hw) / 2, 640), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_DIM)

func draw_shop() -> void:
	draw_bg()
	# Top bar
	draw_rect(Rect2(0, 0, W, 80), C_PANEL)
	draw_rect(Rect2(0, 78, W, 3), C_GOLD_D)
	draw_string(font, Vector2(30, 52), "Day %d / %d" % [day, max_days], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, C_GOLD)
	draw_string(font, Vector2(300, 52), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	draw_string(font, Vector2(560, 52), "Reputation:", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	for i in range(max_reputation):
		var col = C_GREEN if i < reputation else Color("#2a3a30")
		draw_circle(Vector2(760 + i * 34, 42), 12, col)
	# Scroll illustration
	draw_texture_rect(SCROLL, Rect2(900, 100, 320, 200), false)
	draw_string(font, Vector2(920, 340), "Customer Orders", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C_GOLD)
	# Orders
	for i in range(orders.size()):
		var o = orders[i]
		var r = Rect2(80, 200 + i * 150, 500, 130)
		var sel = (i == selected_order)
		draw_panel(r, C_PANEL_L if sel else C_PANEL)
		if sel:
			draw_rect(r, C_GOLD, false, 4)
		var ptype = o["type"]
		var pcol = POTION_COLORS[ptype]
		draw_circle(r.position + Vector2(60, 65), 40, pcol)
		draw_circle(r.position + Vector2(60, 65), 30, Color(1, 1, 1, 0.3))
		draw_string(font, r.position + Vector2(120, 50), POTION_NAMES[ptype] + " Potion", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, C_TEXT)
		draw_string(font, r.position + Vector2(120, 90), "Reward: %d gold" % o["gold"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD)
		if o["done"]:
			draw_string(font, r.position + Vector2(120, 120), "FULFILLED", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GREEN)
		else:
			draw_string(font, r.position + Vector2(120, 120), "Press %d to brew" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_DIM)
	# Herb illustration
	draw_texture_rect(HERB, Rect2(1050, 400, 180, 180), false)
	draw_string(font, Vector2(80, 680), "Press 1-3 to select an order and brew", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_DIM)
	if message_timer > 0:
		draw_string(font, Vector2(80, 160), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C_GOLD)

func draw_brew() -> void:
	draw_bg()
	# Top bar
	draw_rect(Rect2(0, 0, W, 80), C_PANEL)
	draw_rect(Rect2(0, 78, W, 3), C_GOLD_D)
	var o = orders[selected_order]
	draw_string(font, Vector2(30, 52), "Brewing: %s Potion" % POTION_NAMES[o["type"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, C_GOLD)
	draw_string(font, Vector2(600, 52), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C_TEXT)
	# Map area
	var map_rect = Rect2(40, 100, 900, 580)
	draw_panel(map_rect, C_BG2)
	# Draw connections
	for ing in ingredients:
		if ing.discovered:
			draw_line(map_center, ing.pos, Color(0.3, 0.6, 0.4, 0.4), 3)
	# Draw ingredients
	for ing in ingredients:
		var col = C_DIM
		if ing.is_recipe:
			col = POTION_COLORS[ing.recipe_type]
		elif ing.props.size() > 0:
			col = POTION_COLORS[ing.props[0]]
		if ing.discovered:
			draw_circle(ing.pos, 30, col)
			draw_circle(ing.pos, 22, Color(1, 1, 1, 0.3))
			draw_string(font, ing.pos + Vector2(-60, 50), ing.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, C_TEXT)
		else:
			draw_circle(ing.pos, 22, Color(0.2, 0.3, 0.25))
			draw_circle(ing.pos, 14, Color(0.3, 0.4, 0.35))
	# Center
	draw_circle(map_center, 20, C_GOLD)
	draw_circle(map_center, 12, C_TEXT)
	# Brew path
	if brew_path.size() > 1:
		for i in range(brew_path.size() - 1):
			draw_line(brew_path[i], brew_path[i + 1], Color(0.5, 1, 0.7, 0.6), 4)
	# Cursor
	draw_circle(cursor_pos, 16, C_GREEN)
	draw_circle(cursor_pos, 8, C_TEXT)
	# Current brew info
	var info_rect = Rect2(960, 100, 300, 480)
	draw_panel(info_rect)
	draw_string(font, Vector2(980, 140), "Current Brew", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, C_GOLD)
	var y = 190
	if current_brew_props.size() == 0:
		draw_string(font, Vector2(980, y), "No properties yet", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_DIM)
	else:
		for p in current_brew_props:
			draw_circle(Vector2(1000, y - 8), 12, POTION_COLORS[p])
			draw_string(font, Vector2(1020, y), POTION_NAMES[p], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_TEXT)
			y += 40
	if current_brew_type >= 0:
		draw_string(font, Vector2(980, y + 20), "Recipe: " + POTION_NAMES[current_brew_type], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GREEN)
	draw_button(btn_bottle, "BOTTLE (SPACE)", current_brew_type >= 0)
	draw_string(font, Vector2(980, 560), "Arrows/WASD to steer", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_DIM)
	draw_string(font, Vector2(980, 590), "ESC to cancel", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_DIM)
	if message_timer > 0:
		draw_string(font, Vector2(60, 130), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, C_GOLD)

func draw_result() -> void:
	draw_bg()
	draw_texture_rect(CAULDRON, Rect2(W / 2 - 160, 80, 320, 320), false)
	var title = "RUN COMPLETE"
	var fs = 64
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((W - tw) / 2, 100), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_GOLD)
	var panel = Rect2(340, 420, 600, 200)
	draw_panel(panel)
	draw_string(font, Vector2(380, 470), "Days Survived: %d" % min(day, max_days), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	draw_string(font, Vector2(380, 510), "Gold Earned: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	draw_string(font, Vector2(380, 550), "Recipes Discovered: %d / 4" % recipes_discovered.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	draw_string(font, Vector2(380, 590), "Final Reputation: %d" % reputation, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, C_TEXT)
	draw_button(btn_restart, "PLAY AGAIN", true)
