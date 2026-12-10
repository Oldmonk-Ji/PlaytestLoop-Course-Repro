extends Node2D

const QUEEN_SVG = preload("res://assets/authored/queen_chamber.svg")
const WORKER_SVG = preload("res://assets/authored/worker_ant.svg")
const BERRY_SVG = preload("res://assets/authored/food_berry.svg")
const BEETLE_SVG = preload("res://assets/authored/beetle_invader.svg")
const BG_SVG = preload("res://assets/authored/colony_cross_section.svg")

const SURFACE_Y = 240.0
const GRID_W = 16
const GRID_H = 10
const CELL = 64.0
const GRID_ORIGIN = Vector2(160, 260)

const COL_BG = Color("#1a0f08")
const COL_SOIL = Color("#5a3418")
const COL_SOIL_DARK = Color("#3a2010")
const COL_TUNNEL = Color("#2a1608")
const COL_TUNNEL_LIT = Color("#4a2a12")
const COL_AMBER = Color("#ffb84a")
const COL_AMBER_DARK = Color("#c98a4b")
const COL_CREAM = Color("#ffe9a8")
const COL_GREEN = Color("#6fae5a")
const COL_RED = Color("#e05050")
const COL_PURPLE = Color("#8a4aa0")
const COL_BLUE = Color("#5aa0d0")
const COL_PANEL = Color("#2a1608")
const COL_PANEL_LIGHT = Color("#4a2a12")

enum Role { IDLE, DIGGER, FORAGER, NURSE, SOLDIER }
enum ChamberRole { NONE, NURSERY, STORE, BARRACKS }
enum Phase { TITLE, PLAY, RESULT }

var phase: int = Phase.TITLE
var font: Font

# Grid: 0 = solid soil, 1 = tunnel, 2 = chamber
var grid: Array = []
var chamber_roles: Array = []
var chamber_rects: Array = []

# Ants
var ants: Array = []
var next_ant_id: int = 0

# Food
var food_stock: float = 20.0
var surface_food: Array = []
var food_spawn_timer: float = 0.0

# Queen
var queen_hp: float = 100.0
var queen_max_hp: float = 100.0
var eggs: Array = []
var egg_timer: float = 0.0

# Day / season
var day: int = 1
var day_timer: float = 0.0
var day_length: float = 20.0
var season: int = 0  # 0 summer, 1 autumn, 2 winter, 3 spring
var season_names: Array = ["Summer", "Autumn", "Winter", "Spring"]

# Threats
var invaders: Array = []
var invader_timer: float = 0.0
var flood_timer: float = 0.0

# UI
var selected_tool: int = 0  # 0 dig, 1 chamber, 2 assign
var selected_chamber_role: int = ChamberRole.NURSERY
var hover_cell: Vector2i = Vector2i(-1, -1)
var message: String = ""
var message_timer: float = 0.0
var time: float = 0.0
var game_over: bool = false
var result_win: bool = false
var result_reason: String = ""
var total_food_gathered: float = 0.0
var total_ants_born: int = 0
var total_invaders_killed: int = 0
var days_survived: int = 0
var milestone_day: int = 15

# Buttons
var btn_new_colony: Rect2 = Rect2(490, 460, 300, 64)
var btn_tool_dig: Rect2 = Rect2(20, 620, 130, 56)
var btn_tool_chamber: Rect2 = Rect2(160, 620, 130, 56)
var btn_tool_assign: Rect2 = Rect2(300, 620, 130, 56)
var btn_role_nursery: Rect2 = Rect2(20, 560, 130, 48)
var btn_role_store: Rect2 = Rect2(160, 560, 130, 48)
var btn_role_barracks: Rect2 = Rect2(300, 560, 130, 48)
var btn_restart: Rect2 = Rect2(490, 560, 300, 64)

var drag_ant_id: int = -1
var drag_pos: Vector2 = Vector2.ZERO
var dragging: bool = false

func _ready() -> void:
	font = ThemeDB.fallback_font
	randomize()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		seed(12345)
		start_game()
		if scenario == "mid_game":
			setup_mid_game()
		elif scenario == "invasion":
			setup_invasion()
		elif scenario == "result":
			setup_result()
	else:
		seed(12345)

func setup_mid_game() -> void:
	day = 6
	food_stock = 45.0
	# dig some tunnels
	for x in range(4, 12):
		grid[5][x] = 1
	for y in range(3, 8):
		grid[y][7] = 1
	# add ants
	for i in range(6):
		spawn_ant(Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32), Role.DIGGER if i < 3 else Role.FORAGER)
	for i in range(3):
		spawn_ant(Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32), Role.NURSE)
	# surface food
	for i in range(4):
		spawn_surface_food()

func setup_invasion() -> void:
	setup_mid_game()
	day = 8
	invader_timer = 0.5
	spawn_invader()

func setup_result() -> void:
	setup_mid_game()
	day = 15
	days_survived = 15
	game_over = true
	result_win = true
	result_reason = "The colony survived the winter and thrives."
	phase = Phase.RESULT

func start_game() -> void:
	phase = Phase.PLAY
	grid.clear()
	chamber_roles.clear()
	chamber_rects.clear()
	for y in range(GRID_H):
		var row = []
		var role_row = []
		for x in range(GRID_W):
			row.append(0)
			role_row.append(ChamberRole.NONE)
		grid.append(row)
		chamber_roles.append(role_row)
	# starting chamber around queen
	for y in range(4, 7):
		for x in range(6, 10):
			grid[y][x] = 2
	chamber_rects.append(Rect2i(6, 4, 4, 3))
	chamber_roles[5][7] = ChamberRole.NURSERY
	ants.clear()
	next_ant_id = 0
	food_stock = 20.0
	surface_food.clear()
	invaders.clear()
	eggs.clear()
	queen_hp = 100.0
	day = 1
	day_timer = 0.0
	season = 0
	invader_timer = 15.0
	flood_timer = 30.0
	food_spawn_timer = 0.0
	game_over = false
	result_win = false
	result_reason = ""
	total_food_gathered = 0.0
	total_ants_born = 0
	total_invaders_killed = 0
	days_survived = 0
	message = "Direct your workers. Dig tunnels, gather food, grow the colony."
	message_timer = 4.0
	# starting ants
	for i in range(3):
		spawn_ant(Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32), Role.DIGGER)
	for i in range(2):
		spawn_ant(Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32), Role.FORAGER)
	for i in range(2):
		spawn_surface_food()

func spawn_ant(pos: Vector2, role: int) -> void:
	var a = {
		"id": next_ant_id,
		"pos": pos,
		"target": pos,
		"role": role,
		"carrying": 0.0,
		"state": "idle",
		"timer": 0.0,
		"wander": Vector2.ZERO,
	}
	next_ant_id += 1
	ants.append(a)

func spawn_surface_food() -> void:
	var x = randf_range(80, 1200)
	surface_food.append({"pos": Vector2(x, SURFACE_Y - 20), "amount": 10.0, "bob": randf() * TAU})

func spawn_invader() -> void:
	var side = randi() % 2
	var x = 40.0 if side == 0 else 1240.0
	invaders.append({
		"pos": Vector2(x, SURFACE_Y - 30),
		"hp": 30.0,
		"target": Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32),
		"timer": 0.0,
	})

func _process(delta: float) -> void:
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if phase == Phase.PLAY and not game_over:
		update_game(delta)
	queue_redraw()

func update_game(delta: float) -> void:
	# Day cycle
	day_timer += delta
	if day_timer >= day_length:
		day_timer = 0.0
		day += 1
		days_survived = day
		season = int((day - 1) / 5) % 4
		# food consumption
		var consumption = ants.size() * 0.5
		food_stock -= consumption
		if food_stock < 0:
			food_stock = 0
			queen_hp -= 8
			message = "Starvation! The queen weakens."
			message_timer = 3.0
		if day >= milestone_day:
			end_game(true, "The colony survived %d days and thrives!" % day)
		if queen_hp <= 0:
			end_game(false, "The queen has perished. The colony falls.")
	# Food spawn
	food_spawn_timer += delta
	var spawn_rate = 3.0 if season == 0 else (5.0 if season == 1 else (10.0 if season == 2 else 4.0))
	if food_spawn_timer >= spawn_rate and surface_food.size() < 8:
		food_spawn_timer = 0.0
		spawn_surface_food()
	# Egg production
	egg_timer += delta
	var nursery_count = count_chambers(ChamberRole.NURSERY)
	var egg_rate = 8.0 / (1.0 + nursery_count * 0.5)
	if egg_timer >= egg_rate and food_stock >= 5:
		egg_timer = 0.0
		eggs.append({"timer": 0.0, "pos": Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32)})
		food_stock -= 3
	# Hatch eggs
	for i in range(eggs.size() - 1, -1, -1):
		eggs[i].timer += delta
		if eggs[i].timer >= 6.0:
			spawn_ant(eggs[i].pos, Role.IDLE)
			total_ants_born += 1
			eggs.remove_at(i)
	# Invaders
	invader_timer -= delta
	if invader_timer <= 0 and invaders.size() < 3:
		invader_timer = 20.0 if season == 0 else 12.0
		spawn_invader()
		message = "Invaders approach the surface!"
		message_timer = 3.0
	# Flood
	flood_timer -= delta
	if flood_timer <= 0:
		flood_timer = 40.0
		do_flood()
	# Update ants
	for a in ants:
		update_ant(a, delta)
	# Update invaders
	for i in range(invaders.size() - 1, -1, -1):
		var inv = invaders[i]
		var dir = (inv.target - inv.pos).normalized()
		inv.pos += dir * 60.0 * delta
		# soldiers attack
		for a in ants:
			if a.role == Role.SOLDIER and a.pos.distance_to(inv.pos) < 40:
				inv.hp -= 20.0 * delta
		if inv.hp <= 0:
			invaders.remove_at(i)
			total_invaders_killed += 1
			message = "Invader slain!"
			message_timer = 2.0
		elif inv.pos.distance_to(inv.target) < 20:
			queen_hp -= 15
			invaders.remove_at(i)
			message = "The queen is wounded!"
			message_timer = 3.0
	# Update surface food bob
	for f in surface_food:
		f.bob += delta * 2.0

func do_flood() -> void:
	# flood shallow tunnels (y < 5)
	var flooded = 0
	for y in range(0, 5):
		for x in range(GRID_W):
			if grid[y][x] == 1:
				grid[y][x] = 0
				flooded += 1
	if flooded > 0:
		message = "Rain floods shallow tunnels! Dig deeper."
		message_timer = 3.0

func count_chambers(role: int) -> int:
	var c = 0
	for y in range(GRID_H):
		for x in range(GRID_W):
			if grid[y][x] == 2 and chamber_roles[y][x] == role:
				c += 1
	return c

func update_ant(a: Dictionary, delta: float) -> void:
	a.timer += delta
	match a.role:
		Role.DIGGER:
			if a.state == "idle":
				# find adjacent soil
				var cell = world_to_cell(a.pos)
				var dirs = [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]
				for d in dirs:
					var nc = cell + d
					if nc.x >= 0 and nc.x < GRID_W and nc.y >= 0 and nc.y < GRID_H:
						if grid[nc.y][nc.x] == 0:
							grid[nc.y][nc.x] = 1
							a.state = "digging"
							a.timer = 0.0
							break
			elif a.state == "digging" and a.timer > 1.5:
				a.state = "idle"
		Role.FORAGER:
			if a.carrying > 0:
				# return to queen
				var target = Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32)
				var dir = (target - a.pos).normalized()
				a.pos += dir * 80.0 * delta
				if a.pos.distance_to(target) < 20:
					food_stock += a.carrying
					total_food_gathered += a.carrying
					a.carrying = 0.0
			else:
				# find surface food
				var best = -1
				var best_d = 9999.0
				for i in range(surface_food.size()):
					var d = a.pos.distance_to(surface_food[i].pos)
					if d < best_d:
						best_d = d
						best = i
				if best >= 0:
					var target = surface_food[best].pos
					var dir = (target - a.pos).normalized()
					a.pos += dir * 80.0 * delta
					if a.pos.distance_to(target) < 20:
						a.carrying = surface_food[best].amount
						surface_food.remove_at(best)
				else:
					# wander on surface
					if a.timer > 2.0:
						a.timer = 0.0
						a.wander = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
					a.pos += a.wander * 40.0 * delta
					a.pos.y = clamp(a.pos.y, SURFACE_Y - 40, SURFACE_Y - 10)
					a.pos.x = clamp(a.pos.x, 40, 1240)
		Role.NURSE:
			# stay near nursery
			var target = Vector2(GRID_ORIGIN.x + 7 * CELL + 32, GRID_ORIGIN.y + 5 * CELL + 32)
			if a.pos.distance_to(target) > 60:
				var dir = (target - a.pos).normalized()
				a.pos += dir * 60.0 * delta
		Role.SOLDIER:
			# patrol near entrance
			var target = Vector2(GRID_ORIGIN.x + 7 * CELL + 32, SURFACE_Y - 20)
			if invaders.size() > 0:
				target = invaders[0].pos
			var dir = (target - a.pos).normalized()
			if a.pos.distance_to(target) > 30:
				a.pos += dir * 70.0 * delta
		Role.IDLE:
			# wander in chamber
			if a.timer > 2.0:
				a.timer = 0.0
				a.wander = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
			a.pos += a.wander * 20.0 * delta
			a.pos.x = clamp(a.pos.x, GRID_ORIGIN.x + 6 * CELL, GRID_ORIGIN.x + 10 * CELL)
			a.pos.y = clamp(a.pos.y, GRID_ORIGIN.y + 4 * CELL, GRID_ORIGIN.y + 7 * CELL)

func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(int((p.x - GRID_ORIGIN.x) / CELL), int((p.y - GRID_ORIGIN.y) / CELL))

func cell_to_world(c: Vector2i) -> Vector2:
	return Vector2(GRID_ORIGIN.x + c.x * CELL + CELL * 0.5, GRID_ORIGIN.y + c.y * CELL + CELL * 0.5)

func end_game(win: bool, reason: String) -> void:
	game_over = true
	result_win = win
	result_reason = reason
	phase = Phase.RESULT

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if phase == Phase.PLAY:
				phase = Phase.TITLE
			elif phase == Phase.RESULT:
				phase = Phase.TITLE
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if phase == Phase.TITLE:
				start_game()
			elif phase == Phase.RESULT:
				phase = Phase.TITLE
		elif event.keycode == KEY_1:
			selected_tool = 0
		elif event.keycode == KEY_2:
			selected_tool = 1
		elif event.keycode == KEY_3:
			selected_tool = 2
		elif event.keycode == KEY_Q:
			selected_chamber_role = ChamberRole.NURSERY
		elif event.keycode == KEY_W:
			selected_chamber_role = ChamberRole.STORE
		elif event.keycode == KEY_E:
			selected_chamber_role = ChamberRole.BARRACKS
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				handle_mouse_down(event.position)
			else:
				handle_mouse_up(event.position)
	if event is InputEventMouseMotion:
		hover_cell = world_to_cell(event.position)
		if dragging:
			drag_pos = event.position

func handle_mouse_down(pos: Vector2) -> void:
	if phase == Phase.TITLE:
		if btn_new_colony.has_point(pos):
			start_game()
		return
	if phase == Phase.RESULT:
		if btn_restart.has_point(pos):
			phase = Phase.TITLE
		return
	if phase == Phase.PLAY:
		if btn_tool_dig.has_point(pos):
			selected_tool = 0
			return
		if btn_tool_chamber.has_point(pos):
			selected_tool = 1
			return
		if btn_tool_assign.has_point(pos):
			selected_tool = 2
			return
		if btn_role_nursery.has_point(pos):
			selected_chamber_role = ChamberRole.NURSERY
			return
		if btn_role_store.has_point(pos):
			selected_chamber_role = ChamberRole.STORE
			return
		if btn_role_barracks.has_point(pos):
			selected_chamber_role = ChamberRole.BARRACKS
			return
		# check ant click for drag
		for a in ants:
			if a.pos.distance_to(pos) < 24:
				dragging = true
				drag_ant_id = a.id
				drag_pos = pos
				return
		# grid interaction
		var cell = world_to_cell(pos)
		if cell.x >= 0 and cell.x < GRID_W and cell.y >= 0 and cell.y < GRID_H:
			if selected_tool == 0:
				if grid[cell.y][cell.x] == 0:
					grid[cell.y][cell.x] = 1
			elif selected_tool == 1:
				if grid[cell.y][cell.x] == 1:
					grid[cell.y][cell.x] = 2
					chamber_roles[cell.y][cell.x] = selected_chamber_role
					message = "Chamber designated: %s" % chamber_role_name(selected_chamber_role)
					message_timer = 2.0

func handle_mouse_up(pos: Vector2) -> void:
	if dragging:
		dragging = false
		# assign ant to role based on drop location
		var cell = world_to_cell(pos)
		for a in ants:
			if a.id == drag_ant_id:
				if pos.y < SURFACE_Y:
					a.role = Role.FORAGER
					message = "Worker assigned to forage."
				elif cell.x >= 0 and cell.x < GRID_W and cell.y >= 0 and cell.y < GRID_H:
					if grid[cell.y][cell.x] == 2:
						var cr = chamber_roles[cell.y][cell.x]
						if cr == ChamberRole.NURSERY:
							a.role = Role.NURSE
							message = "Worker assigned to nurse."
						elif cr == ChamberRole.BARRACKS:
							a.role = Role.SOLDIER
							message = "Worker assigned to soldier."
						else:
							a.role = Role.DIGGER
							message = "Worker assigned to dig."
					else:
						a.role = Role.DIGGER
						message = "Worker assigned to dig."
				else:
					a.role = Role.DIGGER
					message = "Worker assigned to dig."
				message_timer = 2.0
				break
		drag_ant_id = -1

func chamber_role_name(r: int) -> String:
	match r:
		ChamberRole.NURSERY: return "Nursery"
		ChamberRole.STORE: return "Food Store"
		ChamberRole.BARRACKS: return "Barracks"
	return "Empty"

func _draw() -> void:
	if phase == Phase.TITLE:
		draw_title()
	elif phase == Phase.PLAY:
		draw_play()
	elif phase == Phase.RESULT:
		draw_result()

func draw_title() -> void:
	draw_texture_rect(BG_SVG, Rect2(0, 0, 1280, 720), false)
	# dark overlay
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.0, 0.55))
	# title panel
	var panel = Rect2(340, 120, 600, 320)
	draw_rect(panel, COL_PANEL)
	draw_rect(panel, COL_AMBER_DARK, false, 4)
	draw_rect(Rect2(panel.position + Vector2(8, 8), panel.size - Vector2(16, 16)), COL_PANEL_LIGHT, false, 2)
	# queen illustration
	draw_texture_rect(QUEEN_SVG, Rect2(540, 140, 200, 145), false)
	draw_string(font, Vector2(400, 320), "ANT COLONY", HORIZONTAL_ALIGNMENT_CENTER, 520, 56, COL_AMBER)
	draw_string(font, Vector2(400, 360), "The Hollow Crown", HORIZONTAL_ALIGNMENT_CENTER, 520, 28, COL_CREAM)
	draw_string(font, Vector2(400, 400), "Command the colony. Survive 15 days.", HORIZONTAL_ALIGNMENT_CENTER, 520, 22, COL_CREAM)
	# button
	draw_rect(btn_new_colony, COL_AMBER_DARK)
	draw_rect(btn_new_colony, COL_AMBER, false, 3)
	draw_string(font, Vector2(btn_new_colony.position.x, btn_new_colony.position.y + 42), "START NEW COLONY", HORIZONTAL_ALIGNMENT_CENTER, btn_new_colony.size.x, 28, COL_PANEL)
	# worker illustration
	draw_texture_rect(WORKER_SVG, Rect2(200, 500, 120, 80), false)
	draw_texture_rect(BERRY_SVG, Rect2(960, 500, 80, 80), false)
	draw_texture_rect(BEETLE_SVG, Rect2(1000, 380, 140, 100), false)
	draw_string(font, Vector2(0, 700), "ENTER to start  |  Dig, forage, defend", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, COL_CREAM)

func draw_play() -> void:
	draw_texture_rect(BG_SVG, Rect2(0, 0, 1280, 720), false)
	# draw grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var r = Rect2(GRID_ORIGIN.x + x * CELL, GRID_ORIGIN.y + y * CELL, CELL, CELL)
			var v = grid[y][x]
			if v == 0:
				draw_rect(r, COL_SOIL)
				draw_rect(r, COL_SOIL_DARK, false, 1)
			elif v == 1:
				draw_rect(r, COL_TUNNEL)
				draw_rect(r, COL_TUNNEL_LIT, false, 2)
			elif v == 2:
				draw_rect(r, COL_TUNNEL)
				var cr = chamber_roles[y][x]
				var tint = COL_AMBER
				if cr == ChamberRole.NURSERY: tint = COL_GREEN
				elif cr == ChamberRole.STORE: tint = COL_AMBER
				elif cr == ChamberRole.BARRACKS: tint = COL_RED
				draw_rect(r.grow(-4), tint.darkened(0.5))
				draw_rect(r.grow(-4), tint, false, 2)
	# hover highlight
	if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
		var hr = Rect2(GRID_ORIGIN.x + hover_cell.x * CELL, GRID_ORIGIN.y + hover_cell.y * CELL, CELL, CELL)
		draw_rect(hr, COL_AMBER, false, 3)
	# queen chamber illustration
	draw_texture_rect(QUEEN_SVG, Rect2(GRID_ORIGIN.x + 6 * CELL, GRID_ORIGIN.y + 4 * CELL, 4 * CELL, 3 * CELL), false)
	# surface food
	for f in surface_food:
		var bob = sin(f.bob) * 4
		draw_texture_rect(BERRY_SVG, Rect2(f.pos.x - 20, f.pos.y - 20 + bob, 40, 40), false)
	# eggs
	for e in eggs:
		draw_circle(e.pos, 6, COL_CREAM)
		draw_circle(e.pos, 6, COL_AMBER, false, 2)
	# ants
	for a in ants:
		var col = COL_CREAM
		if a.role == Role.DIGGER: col = COL_AMBER
		elif a.role == Role.FORAGER: col = COL_GREEN
		elif a.role == Role.NURSE: col = COL_BLUE
		elif a.role == Role.SOLDIER: col = COL_RED
		draw_texture_rect(WORKER_SVG, Rect2(a.pos.x - 18, a.pos.y - 12, 36, 24), false, col)
		if a.carrying > 0:
			draw_circle(a.pos + Vector2(0, -14), 5, COL_GREEN)
	# invaders
	for inv in invaders:
		draw_texture_rect(BEETLE_SVG, Rect2(inv.pos.x - 30, inv.pos.y - 22, 60, 44), false)
		# hp bar
		draw_rect(Rect2(inv.pos.x - 25, inv.pos.y - 32, 50, 6), COL_RED)
		draw_rect(Rect2(inv.pos.x - 25, inv.pos.y - 32, 50 * (inv.hp / 30.0), 6), COL_GREEN)
	# drag line
	if dragging:
		for a in ants:
			if a.id == drag_ant_id:
				draw_line(a.pos, drag_pos, COL_AMBER, 3)
	# HUD top bar
	draw_rect(Rect2(0, 0, 1280, 60), COL_PANEL)
	draw_rect(Rect2(0, 58, 1280, 4), COL_AMBER_DARK)
	draw_string(font, Vector2(20, 40), "Day %d" % day, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_AMBER)
	draw_string(font, Vector2(200, 40), season_names[season], HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_CREAM)
	draw_string(font, Vector2(400, 40), "Food: %d" % int(food_stock), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_GREEN)
	draw_string(font, Vector2(600, 40), "Ants: %d" % ants.size(), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_CREAM)
	draw_string(font, Vector2(800, 40), "Queen: %d%%" % int(queen_hp), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_RED if queen_hp < 50 else COL_CREAM)
	# day progress
	var day_ratio = day_timer / day_length
	draw_rect(Rect2(1000, 20, 260, 20), COL_PANEL_LIGHT)
	draw_rect(Rect2(1000, 20, 260 * day_ratio, 20), COL_AMBER)
	# message
	if message_timer > 0:
		draw_rect(Rect2(340, 70, 600, 40), Color(0.1, 0.05, 0.0, 0.85))
		draw_rect(Rect2(340, 70, 600, 40), COL_AMBER_DARK, false, 2)
		draw_string(font, Vector2(340, 98), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_CREAM)
	# bottom toolbar
	draw_rect(Rect2(0, 540, 1280, 180), COL_PANEL)
	draw_rect(Rect2(0, 540, 1280, 4), COL_AMBER_DARK)
	# tool buttons
	draw_tool_button(btn_tool_dig, "1: Dig", selected_tool == 0)
	draw_tool_button(btn_tool_chamber, "2: Chamber", selected_tool == 1)
	draw_tool_button(btn_tool_assign, "3: Assign", selected_tool == 2)
	# chamber role buttons
	draw_string(font, Vector2(20, 552), "Chamber Role:", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, COL_CREAM)
	draw_role_button(btn_role_nursery, "Q: Nursery", ChamberRole.NURSERY, COL_GREEN)
	draw_role_button(btn_role_store, "W: Store", ChamberRole.STORE, COL_AMBER)
	draw_role_button(btn_role_barracks, "E: Barracks", ChamberRole.BARRACKS, COL_RED)
	# legend
	draw_string(font, Vector2(480, 580), "Drag ants to assign roles:", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, COL_CREAM)
	draw_string(font, Vector2(480, 610), "Surface = Forage  |  Nursery = Nurse", HORIZONTAL_ALIGNMENT_LEFT, 400, 18, COL_CREAM)
	draw_string(font, Vector2(480, 635), "Barracks = Soldier  |  Tunnel = Dig", HORIZONTAL_ALIGNMENT_LEFT, 400, 18, COL_CREAM)
	# stats
	draw_string(font, Vector2(900, 580), "Gathered: %d" % int(total_food_gathered), HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_GREEN)
	draw_string(font, Vector2(900, 610), "Born: %d" % total_ants_born, HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_CREAM)
	draw_string(font, Vector2(900, 640), "Slain: %d" % total_invaders_killed, HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_RED)
	draw_string(font, Vector2(900, 670), "Goal: Day %d" % milestone_day, HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_AMBER)

func draw_tool_button(r: Rect2, label: String, active: bool) -> void:
	draw_rect(r, COL_AMBER_DARK if active else COL_PANEL_LIGHT)
	draw_rect(r, COL_AMBER if active else COL_AMBER_DARK, false, 3)
	draw_string(font, Vector2(r.position.x, r.position.y + 38), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, COL_PANEL if active else COL_CREAM)

func draw_role_button(r: Rect2, label: String, role: int, col: Color) -> void:
	var active = selected_chamber_role == role
	draw_rect(r, col.darkened(0.5) if active else COL_PANEL_LIGHT)
	draw_rect(r, col if active else col.darkened(0.3), false, 3)
	draw_string(font, Vector2(r.position.x, r.position.y + 32), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, COL_PANEL if active else COL_CREAM)

func draw_result() -> void:
	draw_texture_rect(BG_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.02, 0.0, 0.7))
	var panel = Rect2(340, 100, 600, 480)
	draw_rect(panel, COL_PANEL)
	draw_rect(panel, COL_AMBER_DARK, false, 4)
	draw_rect(Rect2(panel.position + Vector2(8, 8), panel.size - Vector2(16, 16)), COL_PANEL_LIGHT, false, 2)
	draw_texture_rect(QUEEN_SVG, Rect2(540, 120, 200, 145), false)
	var title = "COLONY THRIVES" if result_win else "COLONY FALLS"
	var title_col = COL_GREEN if result_win else COL_RED
	draw_string(font, Vector2(340, 300), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 48, title_col)
	draw_string(font, Vector2(340, 340), result_reason, HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_CREAM)
	draw_string(font, Vector2(340, 390), "Days Survived: %d" % days_survived, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_AMBER)
	draw_string(font, Vector2(340, 425), "Ants Born: %d" % total_ants_born, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_CREAM)
	draw_string(font, Vector2(340, 460), "Food Gathered: %d" % int(total_food_gathered), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_GREEN)
	draw_string(font, Vector2(340, 495), "Invaders Slain: %d" % total_invaders_killed, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, COL_RED)
	draw_rect(btn_restart, COL_AMBER_DARK)
	draw_rect(btn_restart, COL_AMBER, false, 3)
	draw_string(font, Vector2(btn_restart.position.x, btn_restart.position.y + 42), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, btn_restart.size.x, 28, COL_PANEL)
	draw_texture_rect(WORKER_SVG, Rect2(200, 500, 120, 80), false)
	draw_texture_rect(BEETLE_SVG, Rect2(1000, 500, 140, 100), false)