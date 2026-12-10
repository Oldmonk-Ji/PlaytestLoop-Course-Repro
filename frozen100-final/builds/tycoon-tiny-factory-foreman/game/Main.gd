extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const GRID_COLS = 8
const GRID_ROWS = 5
const CELL = 100
const GRID_ORIGIN = Vector2(240, 180)

const COLOR_BG = Color("#1a2530")
const COLOR_PANEL = Color("#2b3a4a")
const COLOR_PANEL_LIGHT = Color("#3a4854")
const COLOR_ACCENT = Color("#e8a33d")
const COLOR_GREEN = Color("#5ac8a0")
const COLOR_RED = Color("#e85a5a")
const COLOR_BLUE = Color("#5a9ae8")
const COLOR_TEXT = Color("#f0e8d8")
const COLOR_DIM = Color("#7a8a98")

const TILE_EMPTY = 0
const TILE_BELT = 1
const TILE_MACHINE = 2
const TILE_SORTER = 3
const TILE_SOURCE = 4
const TILE_BIN = 5

const ITEM_RAW = 0
const ITEM_PART = 1
const ITEM_GOOD = 2

var state = "title"
var grid = []
var items = []
var orders = []
var coins = 0
var fulfilled = 0
var missed = 0
var shift_time = 0.0
var shift_duration = 90.0
var selected_tool = TILE_BELT
var hover_cell = Vector2i(-1, -1)
var belt_speed = 1.0
var storage_cap = 6
var unlocked_machine = false
var message = ""
var message_timer = 0.0
var time_accum = 0.0
var rng = RandomNumberGenerator.new()
var title_pulse = 0.0
var result_win = false
var upgrade_cards = []
var scenario_name = ""

var tex_floor = preload("res://assets/authored/factory_floor.svg")
var tex_machine = preload("res://assets/authored/machine_icons.svg")
var tex_board = preload("res://assets/authored/order_board.svg")
var tex_foreman = preload("res://assets/authored/foreman.svg")

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario_name = args[i + 1]
	_init_grid()
	_init_orders()
	if scenario_name != "":
		_setup_scenario(scenario_name)
	else:
		state = "title"

func _init_grid():
	grid = []
	for y in range(GRID_ROWS):
		var row = []
		for x in range(GRID_COLS):
			row.append(TILE_EMPTY)
		grid.append(row)

func _init_orders():
	orders = []
	orders.append({"name": "Gear Crate", "need": 3, "have": 0, "time": 45.0, "max": 45.0, "reward": 30})
	orders.append({"name": "Bolt Pack", "need": 4, "have": 0, "time": 70.0, "max": 70.0, "reward": 40})
	orders.append({"name": "Widget Box", "need": 5, "have": 0, "time": 95.0, "max": 95.0, "reward": 55})

func _setup_scenario(name):
	state = "play"
	coins = 20
	shift_time = 0.0
	if name == "build_line":
		grid[2][0] = TILE_SOURCE
		grid[2][1] = TILE_BELT
		grid[2][2] = TILE_MACHINE
		grid[2][3] = TILE_BELT
		grid[2][4] = TILE_BIN
		grid[3][0] = TILE_SOURCE
		grid[3][1] = TILE_BELT
		grid[3][2] = TILE_MACHINE
		grid[3][3] = TILE_BELT
		grid[3][4] = TILE_BIN
		coins = 50
	elif name == "upgrade_flow":
		grid[2][0] = TILE_SOURCE
		grid[2][1] = TILE_BELT
		grid[2][2] = TILE_MACHINE
		grid[2][3] = TILE_BELT
		grid[2][4] = TILE_BIN
		coins = 120
		state = "upgrade"
		_build_upgrade_cards()
	elif name == "title_flow":
		state = "title"

func _build_upgrade_cards():
	upgrade_cards = [
		{"name": "Faster Belts", "desc": "Belts move 50% faster", "cost": 40, "key": "speed"},
		{"name": "New Recipe", "desc": "Unlock advanced machine", "cost": 60, "key": "machine"},
		{"name": "Storage+", "desc": "+4 bin capacity", "cost": 50, "key": "storage"},
	]

func _process(delta):
	title_pulse += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "play":
		_update_play(delta)
	queue_redraw()

func _update_play(delta):
	shift_time += delta
	time_accum += delta
	if time_accum >= 0.5:
		time_accum -= 0.5
		_spawn_items()
	_update_items(delta)
	_update_orders(delta)
	if shift_time >= shift_duration:
		_end_shift()

func _spawn_items():
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			if grid[y][x] == TILE_SOURCE:
				var has_item = false
				for it in items:
					if it.cell == Vector2i(x, y):
						has_item = true
						break
				if not has_item:
					items.append({"cell": Vector2i(x, y), "type": ITEM_RAW, "progress": 0.0, "dir": Vector2i(1, 0)})

func _update_items(delta):
	var to_remove = []
	for it in items:
		it.progress += delta * belt_speed
		if it.progress >= 1.0:
			it.progress = 0.0
			var next = it.cell + it.dir
			if next.x < 0 or next.x >= GRID_COLS or next.y < 0 or next.y >= GRID_ROWS:
				to_remove.append(it)
				continue
			var tile = grid[next.y][next.x]
			if tile == TILE_BELT:
				var occupied = false
				for other in items:
					if other != it and other.cell == next:
						occupied = true
						break
				if not occupied:
					it.cell = next
				else:
					it.progress = 0.9
			elif tile == TILE_MACHINE:
				if it.type == ITEM_RAW:
					it.type = ITEM_PART
					it.cell = next
					it.progress = 0.0
				else:
					it.progress = 0.9
			elif tile == TILE_SORTER:
				it.cell = next
				it.dir = Vector2i(0, 1) if it.dir.x != 0 else Vector2i(1, 0)
			elif tile == TILE_BIN:
				if it.type == ITEM_PART or it.type == ITEM_GOOD:
					to_remove.append(it)
					_deliver_item()
				else:
					it.progress = 0.9
			else:
				it.progress = 0.9
	for it in to_remove:
		items.erase(it)

func _deliver_item():
	for o in orders:
		if o.have < o.need:
			o.have += 1
			if o.have >= o.need:
				coins += o.reward
				fulfilled += 1
				message = "Order fulfilled: " + o.name + " +" + str(o.reward) + "c"
				message_timer = 2.5
			return

func _update_orders(delta):
	for o in orders:
		if o.have < o.need:
			o.time -= delta
			if o.time <= 0:
				o.time = 0
				missed += 1
				o.have = o.need
				message = "MISSED: " + o.name
				message_timer = 2.5

func _end_shift():
	state = "result"
	result_win = fulfilled >= 2

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseMotion:
		hover_cell = _screen_to_cell(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(key):
	if state == "title":
		if key == KEY_ENTER or key == KEY_SPACE:
			_start_game()
	elif state == "play":
		if key == KEY_1:
			selected_tool = TILE_BELT
		elif key == KEY_2:
			selected_tool = TILE_MACHINE
		elif key == KEY_3:
			selected_tool = TILE_SORTER
		elif key == KEY_4:
			selected_tool = TILE_EMPTY
		elif key == KEY_U:
			state = "upgrade"
			_build_upgrade_cards()
		elif key == KEY_ESCAPE:
			state = "title"
	elif state == "upgrade":
		if key == KEY_ESCAPE:
			state = "play"
	elif state == "result":
		if key == KEY_ENTER or key == KEY_SPACE:
			_start_game()
		elif key == KEY_ESCAPE:
			state = "title"

func _handle_click(pos):
	if state == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_game()
	elif state == "play":
		var cell = _screen_to_cell(pos)
		if cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS:
			_place_tile(cell)
		elif Rect2(20, 640, 200, 60).has_point(pos):
			state = "upgrade"
			_build_upgrade_cards()
	elif state == "upgrade":
		for i in range(upgrade_cards.size()):
			var r = Rect2(240 + i * 280, 280, 240, 300)
			if r.has_point(pos):
				_buy_upgrade(i)
		if Rect2(540, 620, 200, 60).has_point(pos):
			state = "play"
	elif state == "result":
		if Rect2(490, 500, 300, 70).has_point(pos):
			_start_game()
		elif Rect2(490, 590, 300, 60).has_point(pos):
			state = "title"

func _start_game():
	state = "play"
	_init_grid()
	_init_orders()
	items = []
	coins = 20
	fulfilled = 0
	missed = 0
	shift_time = 0.0
	selected_tool = TILE_BELT
	belt_speed = 1.0
	storage_cap = 6
	unlocked_machine = false
	message = ""
	message_timer = 0.0

func _place_tile(cell):
	var cur = grid[cell.y][cell.x]
	if selected_tool == TILE_EMPTY:
		if cur != TILE_SOURCE and cur != TILE_BIN:
			grid[cell.y][cell.x] = TILE_EMPTY
		return
	if cur == TILE_SOURCE or cur == TILE_BIN:
		return
	if selected_tool == TILE_MACHINE and not unlocked_machine and coins < 10:
		message = "Need 10c for machine"
		message_timer = 2.0
		return
	if selected_tool == TILE_MACHINE and not unlocked_machine:
		coins -= 10
		unlocked_machine = true
	grid[cell.y][cell.x] = selected_tool

func _buy_upgrade(idx):
	if idx < 0 or idx >= upgrade_cards.size():
		return
	var card = upgrade_cards[idx]
	if coins < card.cost:
		message = "Not enough coins!"
		message_timer = 2.0
		return
	coins -= card.cost
	if card.key == "speed":
		belt_speed += 0.5
	elif card.key == "machine":
		unlocked_machine = true
	elif card.key == "storage":
		storage_cap += 4
	message = "Upgraded: " + card.name
	message_timer = 2.5
	state = "play"

func _screen_to_cell(pos):
	var local = pos - GRID_ORIGIN
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx >= 0 and cx < GRID_COLS and cy >= 0 and cy < GRID_ROWS:
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "upgrade":
		_draw_upgrade(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(tex_floor, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.15, 0.2, 0.6))
	var pulse = 1.0 + sin(title_pulse * 2.0) * 0.03
	draw_set_transform(Vector2(640, 200), 0, Vector2(pulse, pulse))
	draw_texture_rect(tex_foreman, Rect2(-100, -120, 200, 240), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_string(font, Vector2(340, 380), "TINY FACTORY", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, COLOR_ACCENT)
	draw_string(font, Vector2(340, 450), "FOREMAN", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, COLOR_TEXT)
	draw_rect(Rect2(490, 440, 300, 70), COLOR_ACCENT)
	draw_rect(Rect2(490, 440, 300, 70), COLOR_TEXT, false, 3)
	draw_string(font, Vector2(490, 488), "START SHIFT", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, COLOR_BG)
	draw_string(font, Vector2(340, 580), "Build belts, machines, and bins to fulfill orders", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COLOR_DIM)
	draw_string(font, Vector2(340, 620), "Press ENTER or click START", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COLOR_DIM)

func _draw_play(font):
	draw_texture_rect(tex_floor, Rect2(0, 0, 1280, 720), false)
	_draw_grid(font)
	_draw_items()
	_draw_hud(font)
	_draw_order_board(font)
	_draw_toolbar(font)
	if message_timer > 0:
		draw_rect(Rect2(340, 100, 600, 50), COLOR_PANEL)
		draw_rect(Rect2(340, 100, 600, 50), COLOR_ACCENT, false, 3)
		draw_string(font, Vector2(340, 135), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, COLOR_TEXT)

func _draw_grid(font):
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			var rect = Rect2(pos, Vector2(CELL, CELL))
			var tile = grid[y][x]
			if tile == TILE_EMPTY:
				draw_rect(rect, Color(0.25, 0.3, 0.35, 0.5))
				draw_rect(rect, Color(0.35, 0.4, 0.45, 0.6), false, 2)
			elif tile == TILE_BELT:
				draw_rect(rect, Color("#4a5a68"))
				draw_rect(rect, Color("#5a6a78"), false, 2)
				for i in range(3):
					var bx = pos.x + 15 + i * 30
					draw_rect(Rect2(bx, pos.y + 40, 20, 20), COLOR_ACCENT)
			elif tile == TILE_MACHINE:
				draw_rect(rect, Color("#3a4854"))
				draw_rect(rect, Color("#5a6a78"), false, 3)
				draw_circle(pos + Vector2(50, 50), 30, COLOR_BLUE)
				draw_circle(pos + Vector2(50, 50), 18, COLOR_ACCENT)
			elif tile == TILE_SORTER:
				draw_rect(rect, Color("#3a4854"))
				draw_rect(rect, Color("#5a6a78"), false, 3)
				draw_line(pos + Vector2(20, 50), pos + Vector2(80, 50), COLOR_GREEN, 6)
				draw_line(pos + Vector2(50, 20), pos + Vector2(50, 80), COLOR_GREEN, 6)
			elif tile == TILE_SOURCE:
				draw_rect(rect, Color("#2a4a3a"))
				draw_rect(rect, COLOR_GREEN, false, 3)
				draw_circle(pos + Vector2(50, 50), 28, COLOR_GREEN)
				draw_circle(pos + Vector2(50, 50), 14, COLOR_BG)
			elif tile == TILE_BIN:
				draw_rect(rect, Color("#4a3a2a"))
				draw_rect(rect, COLOR_ACCENT, false, 3)
				draw_rect(Rect2(pos + Vector2(20, 30), Vector2(60, 50)), COLOR_ACCENT)
				draw_rect(Rect2(pos + Vector2(30, 40), Vector2(40, 30)), COLOR_BG)
			if hover_cell == Vector2i(x, y):
				draw_rect(rect, Color(1, 1, 1, 0.15))
				draw_rect(rect, COLOR_TEXT, false, 3)

func _draw_items():
	for it in items:
		var pos = GRID_ORIGIN + Vector2(it.cell.x * CELL, it.cell.y * CELL)
		var offset = Vector2(it.dir.x, it.dir.y) * it.progress * CELL * 0.5
		var center = pos + Vector2(50, 50) + offset
		var col = COLOR_ACCENT
		if it.type == ITEM_PART:
			col = COLOR_BLUE
		elif it.type == ITEM_GOOD:
			col = COLOR_GREEN
		draw_circle(center, 18, col)
		draw_circle(center, 18, COLOR_BG, false, 3)
		draw_circle(center, 8, COLOR_BG)

func _draw_hud(font):
	draw_rect(Rect2(0, 0, 1280, 90), COLOR_PANEL)
	draw_rect(Rect2(0, 88, 1280, 4), COLOR_ACCENT)
	draw_string(font, Vector2(30, 55), "COINS: " + str(coins), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COLOR_ACCENT)
	draw_string(font, Vector2(350, 55), "FULFILLED: " + str(fulfilled), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COLOR_GREEN)
	draw_string(font, Vector2(650, 55), "MISSED: " + str(missed), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COLOR_RED)
	var time_left = max(0, shift_duration - shift_time)
	draw_string(font, Vector2(950, 55), "SHIFT: " + str(int(time_left)) + "s", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COLOR_TEXT)
	var bar_w = 300.0 * (time_left / shift_duration)
	draw_rect(Rect2(950, 65, 300, 12), COLOR_PANEL_LIGHT)
	draw_rect(Rect2(950, 65, bar_w, 12), COLOR_ACCENT)

func _draw_order_board(font):
	draw_texture_rect(tex_board, Rect2(20, 110, 200, 150), false)
	draw_string(font, Vector2(30, 140), "ORDERS", HORIZONTAL_ALIGNMENT_LEFT, 180, 22, COLOR_BG)
	for i in range(orders.size()):
		var o = orders[i]
		var y = 170 + i * 30
		var col = COLOR_GREEN if o.have >= o.need else COLOR_TEXT
		draw_string(font, Vector2(30, y), o.name + " " + str(o.have) + "/" + str(o.need), HORIZONTAL_ALIGNMENT_LEFT, 180, 18, col)

func _draw_toolbar(font):
	draw_rect(Rect2(0, 640, 1280, 80), COLOR_PANEL)
	draw_rect(Rect2(0, 640, 1280, 4), COLOR_ACCENT)
	var tools = [
		{"key": "1", "name": "Belt", "tile": TILE_BELT},
		{"key": "2", "name": "Machine", "tile": TILE_MACHINE},
		{"key": "3", "name": "Sorter", "tile": TILE_SORTER},
		{"key": "4", "name": "Erase", "tile": TILE_EMPTY},
	]
	for i in range(tools.size()):
		var t = tools[i]
		var x = 30 + i * 160
		var active = selected_tool == t.tile
		var col = COLOR_ACCENT if active else COLOR_PANEL_LIGHT
		draw_rect(Rect2(x, 655, 140, 50), col)
		draw_rect(Rect2(x, 655, 140, 50), COLOR_TEXT if active else COLOR_DIM, false, 2)
		draw_string(font, Vector2(x, 688), t.key + " " + t.name, HORIZONTAL_ALIGNMENT_CENTER, 140, 22, COLOR_BG if active else COLOR_TEXT)
	draw_rect(Rect2(700, 655, 180, 50), COLOR_BLUE)
	draw_string(font, Vector2(700, 688), "U Upgrade", HORIZONTAL_ALIGNMENT_CENTER, 180, 22, COLOR_TEXT)

func _draw_upgrade(font):
	draw_texture_rect(tex_floor, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.15, 0.2, 0.7))
	draw_string(font, Vector2(0, 100), "UPGRADES", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, COLOR_ACCENT)
	draw_string(font, Vector2(0, 160), "Coins: " + str(coins), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COLOR_TEXT)
	for i in range(upgrade_cards.size()):
		var card = upgrade_cards[i]
		var x = 240 + i * 280
		var r = Rect2(x, 280, 240, 300)
		var can_afford = coins >= card.cost
		draw_rect(r, COLOR_PANEL)
		draw_rect(r, COLOR_ACCENT if can_afford else COLOR_DIM, false, 4)
		draw_string(font, Vector2(x, 340), card.name, HORIZONTAL_ALIGNMENT_CENTER, 240, 26, COLOR_TEXT)
		draw_multiline_string(font, Vector2(x + 20, 390), card.desc, HORIZONTAL_ALIGNMENT_CENTER, 200, 20, 3, COLOR_DIM)
		draw_string(font, Vector2(x, 520), str(card.cost) + "c", HORIZONTAL_ALIGNMENT_CENTER, 240, 32, COLOR_ACCENT if can_afford else COLOR_RED)
	draw_rect(Rect2(540, 620, 200, 60), COLOR_GREEN)
	draw_string(font, Vector2(540, 660), "BACK", HORIZONTAL_ALIGNMENT_CENTER, 200, 28, COLOR_BG)
	if message_timer > 0:
		draw_rect(Rect2(340, 200, 600, 50), COLOR_PANEL)
		draw_rect(Rect2(340, 200, 600, 50), COLOR_ACCENT, false, 3)
		draw_string(font, Vector2(340, 235), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, COLOR_TEXT)

func _draw_result(font):
	draw_texture_rect(tex_floor, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.15, 0.2, 0.75))
	var title = "SHIFT COMPLETE" if result_win else "SHIFT OVER"
	var col = COLOR_GREEN if result_win else COLOR_RED
	draw_string(font, Vector2(0, 160), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, col)
	draw_texture_rect(tex_foreman, Rect2(540, 200, 200, 240), false)
	draw_string(font, Vector2(0, 480), "Orders Fulfilled: " + str(fulfilled), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COLOR_GREEN)
	draw_string(font, Vector2(0, 520), "Orders Missed: " + str(missed), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COLOR_RED)
	draw_string(font, Vector2(0, 560), "Coins Earned: " + str(coins), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COLOR_ACCENT)
	draw_rect(Rect2(490, 600, 300, 60), COLOR_ACCENT)
	draw_string(font, Vector2(490, 640), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, COLOR_BG)
	draw_rect(Rect2(490, 670, 300, 40), COLOR_PANEL_LIGHT)
	draw_string(font, Vector2(490, 698), "TITLE (ESC)", HORIZONTAL_ALIGNMENT_CENTER, 300, 22, COLOR_TEXT)