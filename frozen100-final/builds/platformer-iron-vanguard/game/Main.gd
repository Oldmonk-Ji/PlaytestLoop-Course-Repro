extends Node2D

const TankTex = preload("res://assets/authored/tank.svg")
const CoreTex = preload("res://assets/authored/core.svg")
const EnemyTex = preload("res://assets/authored/enemy.svg")
const CarrierTex = preload("res://assets/authored/carrier.svg")
const BackdropTex = preload("res://assets/authored/backdrop.svg")

const CELL = 64
const GRID_W = 11
const GRID_H = 9
const GRID_OX = 288
const GRID_OY = 96

const COL_BG = Color("#0a0e12")
const COL_PANEL = Color("#141c22")
const COL_PANEL2 = Color("#1e2a30")
const COL_ACCENT = Color("#c8d84a")
const COL_ACCENT2 = Color("#7ff0ff")
const COL_DANGER = Color("#ff5a3a")
const COL_GOLD = Color("#ffd24a")
const COL_TEXT = Color("#d8e0d0")
const COL_DIM = Color("#6a7a70")
const COL_BRICK = Color("#8a4a3a")
const COL_STEEL = Color("#5a6a72")
const COL_MUD = Color("#4a3a22")

enum State { TITLE, MAP, BATTLE, RESULT }

var state = State.TITLE
var t = 0.0
var font = null

var zones = [
	{"name": "RUST GATE", "desc": "First contact. Light armor.", "waves": 3, "unlocked": true},
	{"name": "SLAG YARD", "desc": "Carriers spotted. Salvage rich.", "waves": 4, "unlocked": false},
	{"name": "THE CRUCIBLE", "desc": "Full assault. Hold the line.", "waves": 5, "unlocked": false},
]
var selected_zone = 0
var unlocked_max = 0

var grid = []
var tank_cell = Vector2i(5, 7)
var core_cell = Vector2i(5, 8)
var enemies = []
var shell = null
var shell_cooldown = 0
var lives = 3
var armor = 3
var max_armor = 3
var wave_index = 0
var wave_total = 3
var spawn_queue = []
var spawn_timer = 0
var shots_fired = 0
var shots_hit = 0
var emp_timer = 0
var fortify_timer = 0
var game_over = false
var victory = false
var result_timer = 0
var flash_timer = 0
var flash_color = COL_ACCENT
var particles = []
var message = ""
var message_timer = 0
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_scenario()

func setup_scenario():
	if scenario == "title_flow":
		state = State.TITLE
	elif scenario == "battle":
		start_battle(0)
	elif scenario == "near_victory":
		start_battle(0)
		wave_index = wave_total - 1
		spawn_queue = [{"type": "grunt", "cell": Vector2i(5, 0)}]
		spawn_timer = 0
		enemies = []
		shots_fired = 8
		shots_hit = 7
	elif scenario == "map":
		state = State.MAP
	else:
		state = State.TITLE

func start_battle(zone_idx):
	selected_zone = zone_idx
	state = State.BATTLE
	wave_total = zones[zone_idx]["waves"]
	wave_index = 0
	lives = 3
	armor = 3
	max_armor = 3
	shots_fired = 0
	shots_hit = 0
	game_over = false
	victory = false
	emp_timer = 0
	fortify_timer = 0
	shell = null
	shell_cooldown = 0
	particles = []
	message = ""
	message_timer = 0
	build_grid()
	tank_cell = Vector2i(5, 7)
	core_cell = Vector2i(5, 8)
	start_wave()

func build_grid():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append(0)
		grid.append(row)
	# steel walls
	grid[2][2] = 2
	grid[2][3] = 2
	grid[2][7] = 2
	grid[2][8] = 2
	grid[5][1] = 2
	grid[5][9] = 2
	grid[6][4] = 2
	grid[6][6] = 2
	# brick walls
	grid[3][4] = 1
	grid[3][5] = 1
	grid[3][6] = 1
	grid[4][2] = 1
	grid[4][8] = 1
	grid[6][1] = 1
	grid[6][9] = 1
	grid[7][3] = 1
	grid[7][7] = 1
	# mud
	grid[4][5] = 3
	grid[5][5] = 3
	grid[7][5] = 3
	grid[1][5] = 3

func start_wave():
	spawn_queue = []
	var count = 3 + wave_index * 2
	for i in range(count):
		var type = "grunt"
		if i % 4 == 3:
			type = "carrier"
		elif i % 3 == 2:
			type = "hunter"
		var sx = 1 + (i * 3) % (GRID_W - 2)
		spawn_queue.append({"type": type, "cell": Vector2i(sx, 0)})
	spawn_timer = 30
	message = "WAVE %d / %d" % [wave_index + 1, wave_total]
	message_timer = 90

func _process(delta):
	t += delta
	if flash_timer > 0:
		flash_timer -= delta
	if message_timer > 0:
		message_timer -= delta
	if state == State.BATTLE and not game_over:
		update_battle(delta)
	elif state == State.RESULT:
		result_timer += delta
	update_particles(delta)
	queue_redraw()

func update_battle(delta):
	if shell_cooldown > 0:
		shell_cooldown -= delta
	if emp_timer > 0:
		emp_timer -= delta
	if fortify_timer > 0:
		fortify_timer -= delta
	# spawn
	if spawn_queue.size() > 0:
		spawn_timer -= delta * 30.0
		if spawn_timer <= 0:
			var s = spawn_queue.pop_front()
			var e = {"cell": s["cell"], "type": s["type"], "hp": 1, "move_timer": 0.6, "flash": 0.0}
			if s["type"] == "hunter":
				e["hp"] = 2
			enemies.append(e)
			spawn_timer = 45
	# enemy movement
	if emp_timer <= 0:
		for e in enemies:
			e["move_timer"] -= delta
			if e["move_timer"] <= 0:
				e["move_timer"] = 0.7
				move_enemy(e)
	# shell
	if shell != null:
		shell["progress"] += delta * 6.0
		if shell["progress"] >= 1.0:
			resolve_shell()
	# check wave complete
	if spawn_queue.size() == 0 and enemies.size() == 0 and not game_over:
		wave_index += 1
		if wave_index >= wave_total:
			game_over = true
			victory = true
			state = State.RESULT
			result_timer = 0
			if selected_zone >= unlocked_max:
				unlocked_max = min(selected_zone + 1, zones.size() - 1)
				zones[unlocked_max]["unlocked"] = true
		else:
			start_wave()

func move_enemy(e):
	var ec = e["cell"]
	var target = tank_cell
	if e["type"] == "grunt":
		target = core_cell
	var dx = target.x - ec.x
	var dy = target.y - ec.y
	var nx = ec.x
	var ny = ec.y
	if abs(dx) > abs(dy):
		nx += sign(dx)
	else:
		ny += sign(dy)
	var nc = Vector2i(nx, ny)
	if nc == tank_cell:
		damage_tank()
		return
	if nc == core_cell:
		game_over = true
		victory = false
		state = State.RESULT
		result_timer = 0
		return
	if is_walkable(nc):
		e["cell"] = nc
	elif is_walkable(Vector2i(ec.x, ny)):
		e["cell"] = Vector2i(ec.x, ny)
	elif is_walkable(Vector2i(nx, ec.y)):
		e["cell"] = Vector2i(nx, ec.y)

func is_walkable(c):
	if c.x < 0 or c.x >= GRID_W or c.y < 0 or c.y >= GRID_H:
		return false
	var v = grid[c.y][c.x]
	if v == 2:
		return false
	if v == 1:
		return false
	if c == tank_cell:
		return false
	return true

func damage_tank():
	armor -= 1
	flash_timer = 0.3
	flash_color = COL_DANGER
	if armor <= 0:
		lives -= 1
		armor = max_armor
		if lives <= 0:
			game_over = true
			victory = false
			state = State.RESULT
			result_timer = 0

func fire_shell():
	if shell != null or shell_cooldown > 0:
		return
	shell = {"from": tank_cell, "to": Vector2i(tank_cell.x, tank_cell.y - 1), "progress": 0.0}
	shell_cooldown = 0.4
	shots_fired += 1

func resolve_shell():
	var target = shell["to"]
	shell = null
	# hit enemy at target
	for i in range(enemies.size()):
		if enemies[i]["cell"] == target:
			enemies[i]["hp"] -= 1
			enemies[i]["flash"] = 0.2
			if enemies[i]["hp"] <= 0:
				shots_hit += 1
				spawn_particles(target, COL_DANGER)
				if enemies[i]["type"] == "carrier":
					drop_salvage(target)
				enemies.remove_at(i)
			else:
				shots_hit += 1
			return
	# hit wall
	if target.x >= 0 and target.x < GRID_W and target.y >= 0 and target.y < GRID_H:
		if grid[target.y][target.x] == 1:
			grid[target.y][target.x] = 0
			spawn_particles(target, COL_BRICK)
			return
	spawn_particles(target, COL_DIM)

func drop_salvage(cell):
	var roll = (cell.x + cell.y + wave_index) % 3
	if roll == 0:
		armor = min(armor + 1, max_armor)
		message = "ARMOR REPAIRED"
	elif roll == 1:
		fortify_timer = 8.0
		message = "CORE FORTIFIED"
	else:
		emp_timer = 3.0
		message = "EMP PULSE!"
	message_timer = 90

func spawn_particles(cell, col):
	for i in range(8):
		var a = (i / 8.0) * TAU
		particles.append({"pos": cell_to_pos(cell), "vel": Vector2(cos(a), sin(a)) * 120.0, "life": 0.4, "col": col})

func update_particles(delta):
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)

func cell_to_pos(c):
	return Vector2(GRID_OX + c.x * CELL + CELL / 2.0, GRID_OY + c.y * CELL + CELL / 2.0)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_key(k):
	if state == State.TITLE:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.MAP
	elif state == State.MAP:
		if k == KEY_UP:
			selected_zone = max(0, selected_zone - 1)
		elif k == KEY_DOWN:
			selected_zone = min(zones.size() - 1, selected_zone + 1)
		elif k == KEY_ENTER or k == KEY_SPACE:
			if zones[selected_zone]["unlocked"]:
				start_battle(selected_zone)
		elif k == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.BATTLE:
		if game_over:
			return
		if k == KEY_UP:
			try_move(Vector2i(0, -1))
		elif k == KEY_DOWN:
			try_move(Vector2i(0, 1))
		elif k == KEY_LEFT:
			try_move(Vector2i(-1, 0))
		elif k == KEY_RIGHT:
			try_move(Vector2i(1, 0))
		elif k == KEY_SPACE:
			fire_shell()
		elif k == KEY_ESCAPE:
			state = State.MAP
	elif state == State.RESULT:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.MAP

func try_move(dir):
	var nc = tank_cell + dir
	if nc.x < 0 or nc.x >= GRID_W or nc.y < 0 or nc.y >= GRID_H:
		return
	if nc == core_cell:
		return
	var v = grid[nc.y][nc.x]
	if v == 2 or v == 1:
		return
	for e in enemies:
		if e["cell"] == nc:
			return
	tank_cell = nc
	if v == 3:
		shell_cooldown = max(shell_cooldown, 0.5)

func handle_click(pos):
	if state == State.TITLE:
		state = State.MAP
	elif state == State.MAP:
		for i in range(zones.size()):
			var r = Rect2(340, 200 + i * 130, 600, 110)
			if r.has_point(pos):
				selected_zone = i
				if zones[i]["unlocked"]:
					start_battle(i)
	elif state == State.RESULT:
		state = State.MAP

func _draw():
	var f = font
	draw_texture_rect(BackdropTex, Rect2(0, 0, 1280, 720), false)
	if state == State.TITLE:
		draw_title(f)
	elif state == State.MAP:
		draw_map(f)
	elif state == State.BATTLE:
		draw_battle(f)
	elif state == State.RESULT:
		draw_result(f)

func draw_title(f):
	var pulse = 0.5 + 0.5 * sin(t * 2.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.3))
	draw_string(f, Vector2(0, 240), "IRON VANGUARD", HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, COL_ACCENT)
	draw_string(f, Vector2(0, 300), "HOLD THE LINE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, COL_DIM)
	draw_texture_rect(TankTex, Rect2(560, 340, 160, 160), false)
	draw_texture_rect(CoreTex, Rect2(400, 380, 100, 100), false)
	draw_texture_rect(EnemyTex, Rect2(780, 380, 100, 100), false)
	var a = 0.5 + 0.5 * pulse
	draw_string(f, Vector2(0, 580), "PRESS ENTER TO DEPLOY", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, a))
	draw_string(f, Vector2(0, 660), "ARROWS: MOVE   SPACE: FIRE   ESC: BACK", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, COL_DIM)

func draw_map(f):
	draw_string(f, Vector2(0, 80), "SELECT DEFENSE ZONE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, COL_ACCENT)
	for i in range(zones.size()):
		var z = zones[i]
		var r = Rect2(340, 200 + i * 130, 600, 110)
		var sel = (i == selected_zone)
		var col = COL_PANEL2 if sel else COL_PANEL
		draw_rect(r, col)
		draw_rect(r, COL_ACCENT if sel else COL_DIM, false, 3)
		if not z["unlocked"]:
			draw_rect(r, Color(0, 0, 0, 0.5))
		draw_string(f, Vector2(r.position.x + 24, r.position.y + 44), z["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 32, COL_ACCENT if z["unlocked"] else COL_DIM)
		draw_string(f, Vector2(r.position.x + 24, r.position.y + 82), z["desc"], HORIZONTAL_ALIGNMENT_LEFT, 500, 22, COL_TEXT if z["unlocked"] else COL_DIM)
		draw_string(f, Vector2(r.position.x + 480, r.position.y + 44), "%d WAVES" % z["waves"], HORIZONTAL_ALIGNMENT_LEFT, 120, 24, COL_GOLD)
		if not z["unlocked"]:
			draw_string(f, Vector2(r.position.x + 480, r.position.y + 82), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, 120, 22, COL_DANGER)
	draw_string(f, Vector2(0, 660), "UP/DOWN: SELECT   ENTER: DEPLOY   ESC: TITLE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, COL_DIM)

func draw_battle(f):
	# grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var r = Rect2(GRID_OX + x * CELL, GRID_OY + y * CELL, CELL, CELL)
			var v = grid[y][x]
			if v == 0:
				draw_rect(r, Color(0.12, 0.16, 0.18, 0.8))
				draw_rect(r, Color(0.2, 0.26, 0.28, 0.5), false, 1)
			elif v == 1:
				draw_rect(r, COL_BRICK)
				draw_rect(r.grow(-4), Color(0.6, 0.35, 0.28))
				draw_rect(r, Color(0.3, 0.15, 0.1), false, 2)
			elif v == 2:
				draw_rect(r, COL_STEEL)
				draw_rect(r.grow(-4), Color(0.45, 0.52, 0.56))
				draw_rect(r, Color(0.25, 0.3, 0.33), false, 2)
			elif v == 3:
				draw_rect(r, COL_MUD)
				draw_circle(r.get_center(), 20, Color(0.35, 0.28, 0.15, 0.6))
	# core
	var cp = cell_to_pos(core_cell)
	var core_pulse = 0.8 + 0.2 * sin(t * 4.0)
	draw_circle(cp, 40 * core_pulse, Color(0.5, 0.94, 1.0, 0.15))
	draw_texture_rect(CoreTex, Rect2(cp.x - 32, cp.y - 32, 64, 64), false)
	if fortify_timer > 0:
		draw_arc(cp, 44, 0, TAU, 32, COL_ACCENT2, 4)
	# enemies
	for e in enemies:
		var ep = cell_to_pos(e["cell"])
		var tex = CarrierTex if e["type"] == "carrier" else EnemyTex
		var sz = 56
		if e["flash"] > 0:
			e["flash"] -= 0.016
			draw_circle(ep, 32, Color(1, 1, 1, 0.5))
		draw_texture_rect(tex, Rect2(ep.x - sz/2, ep.y - sz/2, sz, sz), false)
		if e["hp"] > 1:
			draw_rect(Rect2(ep.x - 20, ep.y - 34, 40, 6), COL_DANGER)
	# tank
	var tp = cell_to_pos(tank_cell)
	draw_texture_rect(TankTex, Rect2(tp.x - 32, tp.y - 32, 64, 64), false)
	# shell
	if shell != null:
		var from = cell_to_pos(shell["from"])
		var to = cell_to_pos(shell["to"])
		var sp = from.lerp(to, shell["progress"])
		draw_circle(sp, 10, COL_GOLD)
		draw_circle(sp, 5, Color(1, 1, 1))
	# particles
	for p in particles:
		var a = p["life"] / 0.4
		draw_circle(p["pos"], 6 * a, Color(p["col"].r, p["col"].g, p["col"].b, a))
	# HUD
	draw_rect(Rect2(0, 0, 1280, 80), Color(0.08, 0.11, 0.13, 0.95))
	draw_rect(Rect2(0, 78, 1280, 3), COL_ACCENT)
	draw_string(f, Vector2(24, 50), "IRON VANGUARD", HORIZONTAL_ALIGNMENT_LEFT, 300, 32, COL_ACCENT)
	draw_string(f, Vector2(340, 50), "WAVE %d/%d" % [wave_index + 1, wave_total], HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_TEXT)
	draw_string(f, Vector2(560, 50), "LIVES: %d" % lives, HORIZONTAL_ALIGNMENT_LEFT, 160, 28, COL_DANGER if lives <= 1 else COL_TEXT)
	draw_string(f, Vector2(740, 50), "ARMOR:", HORIZONTAL_ALIGNMENT_LEFT, 100, 28, COL_TEXT)
	for i in range(max_armor):
		var c = COL_ACCENT2 if i < armor else Color(0.2, 0.25, 0.28)
		draw_rect(Rect2(850 + i * 30, 28, 22, 22), c)
	draw_string(f, Vector2(960, 50), "ENEMIES: %d" % (enemies.size() + spawn_queue.size()), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_TEXT)
	if emp_timer > 0:
		draw_string(f, Vector2(24, 110), "EMP ACTIVE", HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_ACCENT2)
	if fortify_timer > 0:
		draw_string(f, Vector2(24, 140), "FORTIFIED", HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_ACCENT)
	if message_timer > 0:
		draw_string(f, Vector2(0, 200), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, COL_GOLD)
	if flash_timer > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, flash_timer * 0.5))
	# side panel
	draw_rect(Rect2(0, 96, 270, 600), Color(0.08, 0.11, 0.13, 0.9))
	draw_rect(Rect2(268, 96, 3, 600), COL_ACCENT)
	draw_string(f, Vector2(20, 140), "TACTICAL", HORIZONTAL_ALIGNMENT_LEFT, 240, 28, COL_ACCENT)
	draw_string(f, Vector2(20, 180), "ARROWS: MOVE", HORIZONTAL_ALIGNMENT_LEFT, 240, 22, COL_TEXT)
	draw_string(f, Vector2(20, 210), "SPACE: FIRE", HORIZONTAL_ALIGNMENT_LEFT, 240, 22, COL_TEXT)
	draw_string(f, Vector2(20, 240), "ESC: RETREAT", HORIZONTAL_ALIGNMENT_LEFT, 240, 22, COL_TEXT)
	draw_string(f, Vector2(20, 300), "ACCURACY", HORIZONTAL_ALIGNMENT_LEFT, 240, 24, COL_DIM)
	var acc = 0
	if shots_fired > 0:
		acc = int(100.0 * shots_hit / shots_fired)
	draw_string(f, Vector2(20, 340), "%d%%" % acc, HORIZONTAL_ALIGNMENT_LEFT, 240, 40, COL_GOLD)
	draw_string(f, Vector2(20, 400), "SHELL: %s" % ("READY" if shell == null and shell_cooldown <= 0 else "RELOADING"), HORIZONTAL_ALIGNMENT_LEFT, 240, 22, COL_ACCENT2 if shell == null and shell_cooldown <= 0 else COL_DANGER)

func draw_result(f):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	var title = "VICTORY" if victory else "DEFEAT"
	var col = COL_ACCENT if victory else COL_DANGER
	draw_string(f, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, col)
	var acc = 0
	if shots_fired > 0:
		acc = int(100.0 * shots_hit / shots_fired)
	draw_string(f, Vector2(0, 300), "ACCURACY: %d%%" % acc, HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, COL_TEXT)
	draw_string(f, Vector2(0, 360), "SHOTS FIRED: %d" % shots_fired, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_DIM)
	draw_string(f, Vector2(0, 400), "SHOTS HIT: %d" % shots_hit, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, COL_DIM)
	if victory:
		draw_texture_rect(CoreTex, Rect2(590, 440, 100, 100), false)
	else:
		draw_texture_rect(EnemyTex, Rect2(590, 440, 100, 100), false)
	draw_string(f, Vector2(0, 620), "PRESS ENTER TO RETURN TO MAP", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, COL_ACCENT)