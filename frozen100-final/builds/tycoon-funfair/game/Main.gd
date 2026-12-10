extends Node2D

const TITLE_BG = preload("res://assets/authored/title_bg.svg")
const RIDE_CAROUSEL = preload("res://assets/authored/ride_carousel.svg")
const RIDE_COASTER = preload("res://assets/authored/ride_coaster.svg")
const STALL_FOOD = preload("res://assets/authored/stall_food.svg")
const GUEST = preload("res://assets/authored/guest.svg")

const GRID_W = 14
const GRID_H = 9
const CELL = 64
const GRID_ORIGIN = Vector2(120, 150)

const TILE_EMPTY = 0
const TILE_PATH = 1
const TILE_RIDE = 2
const TILE_STALL = 3
const TILE_GATE = 4

const TOOL_PATH = 0
const TOOL_RIDE = 1
const TOOL_STALL = 2
const TOOL_UPGRADE = 3

const RIDE_COST = 250
const STALL_COST = 120
const PATH_COST = 10
const UPGRADE_COST = 400

const START_CASH = 800

var state = "title"
var grid = []
var guests = []
var cash = START_CASH
var satisfaction = 70.0
var price = 5
var tool = TOOL_PATH
var selected_cell = Vector2i(-1, -1)
var hover_cell = Vector2i(-1, -1)
var time = 0.0
var spawn_timer = 0.0
var message = ""
var message_timer = 0.0
var total_earned = 0
var total_guests = 0
var rng = RandomNumberGenerator.new()
var font = null
var scenario = ""

var btn_path = Rect2(120, 640, 150, 56)
var btn_ride = Rect2(290, 640, 150, 56)
var btn_stall = Rect2(460, 640, 150, 56)
var btn_upgrade = Rect2(630, 640, 150, 56)
var btn_price_up = Rect2(1000, 200, 60, 50)
var btn_price_down = Rect2(1000, 270, 60, 50)
var btn_start = Rect2(490, 470, 300, 70)

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_init_grid()
	if scenario == "build_ride":
		_setup_build_ride()
		state = "play"
	elif scenario == "mature_park":
		_setup_mature()
		state = "play"
	else:
		state = "title"

func _init_grid():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append(TILE_EMPTY)
		grid.append(row)
	# gate at bottom center
	grid[GRID_H - 1][GRID_W / 2] = TILE_GATE

func _setup_build_ride():
	cash = 1200
	for x in range(4, 9):
		grid[GRID_H - 1][x] = TILE_PATH
	for y in range(GRID_H - 4, GRID_H):
		grid[y][6] = TILE_PATH
	grid[GRID_H - 4][5] = TILE_RIDE
	grid[GRID_H - 4][7] = TILE_STALL
	spawn_timer = 0.0

func _setup_mature():
	cash = 3000
	satisfaction = 82.0
	price = 8
	for x in range(2, 12):
		grid[GRID_H - 1][x] = TILE_PATH
		grid[GRID_H - 3][x] = TILE_PATH
	for y in range(GRID_H - 3, GRID_H):
		grid[y][3] = TILE_PATH
		grid[y][10] = TILE_PATH
	grid[GRID_H - 3][5] = TILE_RIDE
	grid[GRID_H - 3][8] = TILE_RIDE
	grid[GRID_H - 3][6] = TILE_STALL
	grid[GRID_H - 3][9] = TILE_STALL
	grid[GRID_H - 5][5] = TILE_RIDE
	grid[GRID_H - 5][8] = TILE_STALL
	for i in range(8):
		_spawn_guest()

func _spawn_guest():
	var gate_x = GRID_W / 2
	var g = {
		"x": float(gate_x * CELL + CELL / 2),
		"y": float((GRID_H - 1) * CELL + CELL / 2),
		"tx": float(gate_x * CELL + CELL / 2),
		"ty": float((GRID_H - 1) * CELL + CELL / 2),
		"state": "wander",
		"timer": rng.randf_range(2.0, 6.0),
		"spent": 0.0,
		"hue": rng.randf()
	}
	guests.append(g)
	total_guests += 1

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if state != "play":
		return
	# spawn guests based on satisfaction and price
	spawn_timer -= delta
	var spawn_rate = (satisfaction / 100.0) * (12.0 / max(1.0, price * 0.6))
	if spawn_timer <= 0 and guests.size() < 40:
		spawn_timer = max(0.6, 3.0 - spawn_rate * 0.15)
		_spawn_guest()
	# update guests
	for g in guests:
		g.timer -= delta
		var dx = g.tx - g.x
		var dy = g.ty - g.y
		var dist = sqrt(dx * dx + dy * dy)
		if dist > 2:
			g.x += dx / dist * 90.0 * delta
			g.y += dy / dist * 90.0 * delta
		else:
			if g.timer <= 0:
				_pick_guest_target(g)
	# satisfaction drift
	var target_sat = 60.0 + min(30.0, guests.size() * 1.5) - max(0.0, (price - 6) * 4.0)
	satisfaction += (target_sat - satisfaction) * delta * 0.3
	satisfaction = clamp(satisfaction, 0.0, 100.0)
	# income
	if guests.size() > 0:
		var income = guests.size() * price * 0.02 * delta
		cash += income
		total_earned += income

func _pick_guest_target(g):
	var options = []
	for y in range(GRID_H):
		for x in range(GRID_W):
			var t = grid[y][x]
			if t == TILE_RIDE or t == TILE_STALL:
				options.append(Vector2i(x, y))
	if options.size() == 0:
		g.timer = 2.0
		return
	var pick = options[rng.randi() % options.size()]
	g.tx = float(pick.x * CELL + CELL / 2)
	g.ty = float(pick.y * CELL + CELL / 2)
	g.timer = rng.randf_range(3.0, 7.0)
	if grid[pick.y][pick.x] == TILE_RIDE:
		cash += price * 0.5
		total_earned += price * 0.5
		g.spent += price * 0.5
	else:
		cash += price * 0.3
		total_earned += price * 0.3
		g.spent += price * 0.3

func _input(event):
	if state == "title":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if btn_start.has_point(event.position):
				state = "play"
				message = "Welcome to Funfair Tycoon!"
				message_timer = 3.0
		return
	if state == "play":
		if event is InputEventMouseMotion:
			hover_cell = _screen_to_cell(event.position)
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				_handle_click(event.position)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_handle_right_click(event.position)
		if event is InputEventKey and event.pressed and not event.echo:
			_handle_key(event.keycode)

func _handle_key(kc):
	if kc == KEY_1:
		tool = TOOL_PATH
	elif kc == KEY_2:
		tool = TOOL_RIDE
	elif kc == KEY_3:
		tool = TOOL_STALL
	elif kc == KEY_4:
		tool = TOOL_UPGRADE
	elif kc == KEY_UP:
		price = min(20, price + 1)
		message = "Price raised to $%d" % price
		message_timer = 2.0
	elif kc == KEY_DOWN:
		price = max(1, price - 1)
		message = "Price lowered to $%d" % price
		message_timer = 2.0
	elif kc == KEY_SPACE:
		state = "title"

func _handle_click(pos):
	if btn_path.has_point(pos):
		tool = TOOL_PATH
		return
	if btn_ride.has_point(pos):
		tool = TOOL_RIDE
		return
	if btn_stall.has_point(pos):
		tool = TOOL_STALL
		return
	if btn_upgrade.has_point(pos):
		tool = TOOL_UPGRADE
		return
	if btn_price_up.has_point(pos):
		price = min(20, price + 1)
		return
	if btn_price_down.has_point(pos):
		price = max(1, price - 1)
		return
	var cell = _screen_to_cell(pos)
	if cell.x < 0 or cell.y < 0 or cell.x >= GRID_W or cell.y >= GRID_H:
		return
	_place(cell)

func _handle_right_click(pos):
	var cell = _screen_to_cell(pos)
	if cell.x < 0 or cell.y < 0 or cell.x >= GRID_W or cell.y >= GRID_H:
		return
	if grid[cell.y][cell.x] == TILE_RIDE or grid[cell.y][cell.x] == TILE_STALL:
		grid[cell.y][cell.x] = TILE_EMPTY
		message = "Demolished"
		message_timer = 1.5

func _place(cell):
	var t = grid[cell.y][cell.x]
	if tool == TOOL_PATH:
		if t == TILE_EMPTY and cash >= PATH_COST:
			grid[cell.y][cell.x] = TILE_PATH
			cash -= PATH_COST
			message = "Path laid"
			message_timer = 1.0
		elif t == TILE_PATH:
			message = "Already a path"
			message_timer = 1.0
	elif tool == TOOL_RIDE:
		if t == TILE_EMPTY and cash >= RIDE_COST:
			grid[cell.y][cell.x] = TILE_RIDE
			cash -= RIDE_COST
			message = "Ride built!"
			message_timer = 1.5
		elif cash < RIDE_COST:
			message = "Not enough cash"
			message_timer = 1.5
	elif tool == TOOL_STALL:
		if t == TILE_EMPTY and cash >= STALL_COST:
			grid[cell.y][cell.x] = TILE_STALL
			cash -= STALL_COST
			message = "Food stall built!"
			message_timer = 1.5
		elif cash < STALL_COST:
			message = "Not enough cash"
			message_timer = 1.5
	elif tool == TOOL_UPGRADE:
		if t == TILE_RIDE and cash >= UPGRADE_COST:
			cash -= UPGRADE_COST
			satisfaction = min(100.0, satisfaction + 8.0)
			message = "Ride upgraded!"
			message_timer = 1.5
		elif t != TILE_RIDE:
			message = "Select a ride to upgrade"
			message_timer = 1.5

func _screen_to_cell(pos):
	var local = pos - GRID_ORIGIN
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)

func _draw():
	if state == "title":
		_draw_title()
	else:
		_draw_play()

func _draw_title():
	draw_texture_rect(TITLE_BG, Rect2(0, 0, 1280, 720), false)
	# title panel
	var panel = Rect2(340, 120, 600, 200)
	draw_rect(panel, Color(0.15, 0.1, 0.2, 0.85))
	draw_rect(panel, Color(1.0, 0.85, 0.3), false, 4.0)
	draw_string(font, Vector2(400, 200), "FUNFAIR", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(1.0, 0.85, 0.3))
	draw_string(font, Vector2(400, 270), "TYCOON", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color(1.0, 0.55, 0.65))
	draw_string(font, Vector2(400, 310), "Build your dream amusement park", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
	# start button
	draw_rect(btn_start, Color(1.0, 0.55, 0.65))
	draw_rect(btn_start, Color(1.0, 0.85, 0.3), false, 4.0)
	draw_string(font, Vector2(btn_start.position.x + 60, btn_start.position.y + 48), "START PARK", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
	# decorative rides
	draw_texture_rect(RIDE_CAROUSEL, Rect2(80, 380, 160, 160), false)
	draw_texture_rect(RIDE_COASTER, Rect2(1040, 380, 160, 160), false)
	draw_texture_rect(STALL_FOOD, Rect2(560, 560, 120, 120), false)
	draw_string(font, Vector2(400, 680), "Click START PARK to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))

func _draw_play():
	# background
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.55, 0.78, 0.45))
	# top bar
	draw_rect(Rect2(0, 0, 1280, 110), Color(0.15, 0.1, 0.2))
	draw_rect(Rect2(0, 108, 1280, 4), Color(1.0, 0.85, 0.3))
	draw_string(font, Vector2(30, 50), "FUNFAIR TYCOON", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1.0, 0.85, 0.3))
	draw_string(font, Vector2(30, 90), "Cash: $%d" % int(cash), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.5, 1.0, 0.5))
	draw_string(font, Vector2(400, 90), "Guests: %d" % guests.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
	draw_string(font, Vector2(650, 90), "Satisfaction: %d%%" % int(satisfaction), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.85, 0.3))
	# satisfaction bar
	draw_rect(Rect2(650, 50, 300, 20), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(650, 50, 300 * satisfaction / 100.0, 20), Color(0.5, 1.0, 0.5))
	# price panel
	draw_rect(Rect2(980, 130, 280, 220), Color(0.15, 0.1, 0.2, 0.9))
	draw_rect(Rect2(980, 130, 280, 220), Color(1.0, 0.85, 0.3), false, 3.0)
	draw_string(font, Vector2(1000, 170), "Ticket Price", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))
	draw_string(font, Vector2(1000, 240), "$%d" % price, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1.0, 0.85, 0.3))
	draw_rect(btn_price_up, Color(0.5, 1.0, 0.5))
	draw_string(font, Vector2(1018, 235), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0, 0, 0))
	draw_rect(btn_price_down, Color(1.0, 0.55, 0.65))
	draw_string(font, Vector2(1020, 305), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0, 0, 0))
	draw_string(font, Vector2(1000, 340), "UP/DOWN keys", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.8, 0.8))
	# grid
	draw_rect(Rect2(GRID_ORIGIN.x - 4, GRID_ORIGIN.y - 4, GRID_W * CELL + 8, GRID_H * CELL + 8), Color(0.3, 0.5, 0.25))
	for y in range(GRID_H):
		for x in range(GRID_W):
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			var t = grid[y][x]
			var base = Color(0.65, 0.85, 0.55)
			if t == TILE_PATH:
				base = Color(0.85, 0.75, 0.55)
			elif t == TILE_GATE:
				base = Color(0.9, 0.5, 0.6)
			draw_rect(Rect2(pos, Vector2(CELL - 2, CELL - 2)), base)
			if t == TILE_RIDE:
				draw_texture_rect(RIDE_CAROUSEL, Rect2(pos + Vector2(4, 4), Vector2(CELL - 8, CELL - 8)), false)
			elif t == TILE_STALL:
				draw_texture_rect(STALL_FOOD, Rect2(pos + Vector2(4, 4), Vector2(CELL - 8, CELL - 8)), false)
			elif t == TILE_GATE:
				draw_string(font, pos + Vector2(8, 40), "GATE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1))
	# hover highlight
	if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
		var hp = GRID_ORIGIN + Vector2(hover_cell.x * CELL, hover_cell.y * CELL)
		draw_rect(Rect2(hp, Vector2(CELL, CELL)), Color(1, 1, 1, 0.3), false, 3.0)
	# guests
	for g in guests:
		var gp = GRID_ORIGIN + Vector2(g.x, g.y)
		draw_texture_rect(GUEST, Rect2(gp - Vector2(16, 20), Vector2(32, 40)), false)
	# toolbar
	draw_rect(Rect2(0, 620, 1280, 100), Color(0.15, 0.1, 0.2))
	draw_rect(Rect2(0, 618, 1280, 4), Color(1.0, 0.85, 0.3))
	_draw_tool_btn(btn_path, "1: Path $10", tool == TOOL_PATH)
	_draw_tool_btn(btn_ride, "2: Ride $250", tool == TOOL_RIDE)
	_draw_tool_btn(btn_stall, "3: Stall $120", tool == TOOL_STALL)
	_draw_tool_btn(btn_upgrade, "4: Upgrade $400", tool == TOOL_UPGRADE)
	draw_string(font, Vector2(820, 675), "Right-click to demolish", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.8, 0.8, 0.8))
	# message
	if message_timer > 0:
		draw_rect(Rect2(400, 120, 480, 50), Color(0.15, 0.1, 0.2, 0.9))
		draw_rect(Rect2(400, 120, 480, 50), Color(1.0, 0.85, 0.3), false, 2.0)
		draw_string(font, Vector2(420, 155), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1))

func _draw_tool_btn(rect, label, active):
	var col = Color(1.0, 0.85, 0.3) if active else Color(0.3, 0.25, 0.35)
	draw_rect(rect, col)
	draw_rect(rect, Color(1, 1, 1), false, 2.0)
	var tc = Color(0, 0, 0) if active else Color(1, 1, 1)
	draw_string(font, rect.position + Vector2(12, 36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tc)