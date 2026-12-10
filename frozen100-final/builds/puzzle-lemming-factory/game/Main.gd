extends Node2D

const HatchTex = preload("res://assets/authored/hatch.svg")
const ExitTex = preload("res://assets/authored/exit.svg")
const WorkerTex = preload("res://assets/authored/worker.svg")
const SawTex = preload("res://assets/authored/saw.svg")
const LavaTex = preload("res://assets/authored/lava.svg")

const CELL = 40
const GRID_W = 32
const GRID_H = 18
const FIELD_X = 0
const FIELD_Y = 0

const JOBS = ["dig", "build", "block", "climb", "float", "bomb"]
const JOB_LABELS = {"dig": "Digger", "build": "Builder", "block": "Blocker", "climb": "Climber", "float": "Floater", "bomb": "Bomber"}
const JOB_KEYS = {"dig": "1", "build": "2", "block": "3", "climb": "4", "float": "5", "bomb": "6"}

var state = "title"
var level_index = 0
var levels = []
var grid = []
var workers = []
var particles = []
var selected_job = "dig"
var job_counts = {}
var spawn_timer = 0.0
var spawn_interval = 1.2
var release_rate = 1.0
var paused = false
var saved = 0
var lost = 0
var spawned = 0
var total_workers = 20
var quota = 10
var time_elapsed = 0.0
var level_done = false
var level_won = false
var result_timer = 0.0
var title_t = 0.0
var hover_cell = Vector2i(-1, -1)
var message = ""
var message_timer = 0.0
var font = null

func _ready():
	font = ThemeDB.fallback_font
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "level1":
		_start_level(0)
	elif scenario == "level2":
		_start_level(1)
	elif scenario == "level3":
		_start_level(2)
	elif scenario == "level4":
		_start_level(3)
	elif scenario == "level5":
		_start_level(4)
	else:
		state = "title"

func _build_levels():
	levels = [
		{
			"name": "Intake Hall",
			"quota": 8,
			"total": 12,
			"jobs": {"dig": 2, "build": 1, "block": 1, "climb": 0, "float": 0, "bomb": 0},
			"terrain": [
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................",
				"................................"
			],
			"blocks": [
				[0, 12, 14, 1],
				[14, 12, 18, 1],
				[18, 12, 32, 1],
				[0, 13, 32, 5]
			],
			"hatch": [2, 11],
			"exit": [28, 11],
			"hazards": []
		},
		{
			"name": "Gap Bridge",
			"quota": 8,
			"total": 14,
			"jobs": {"dig": 1, "build": 3, "block": 1, "climb": 0, "float": 0, "bomb": 0},
			"terrain": [],
			"blocks": [
				[0, 12, 12, 1],
				[20, 12, 32, 1],
				[0, 13, 32, 5]
			],
			"hatch": [2, 11],
			"exit": [28, 11],
			"hazards": []
		},
		{
			"name": "Saw Alley",
			"quota": 8,
			"total": 14,
			"jobs": {"dig": 1, "build": 2, "block": 2, "climb": 0, "float": 0, "bomb": 0},
			"terrain": [],
			"blocks": [
				[0, 12, 32, 1],
				[0, 13, 32, 5]
			],
			"hatch": [2, 11],
			"exit": [28, 11],
			"hazards": [[10, 11, "saw"], [16, 11, "saw"], [22, 11, "saw"]]
		},
		{
			"name": "Lava Vault",
			"quota": 8,
			"total": 16,
			"jobs": {"dig": 1, "build": 2, "block": 2, "climb": 1, "float": 1, "bomb": 0},
			"terrain": [],
			"blocks": [
				[0, 12, 8, 1],
				[12, 12, 20, 1],
				[24, 12, 32, 1],
				[0, 13, 32, 5]
			],
			"hatch": [2, 11],
			"exit": [28, 11],
			"hazards": [[9, 11, "lava"], [21, 11, "lava"]]
		},
		{
			"name": "The Long Haul",
			"quota": 10,
			"total": 20,
			"jobs": {"dig": 2, "build": 3, "block": 2, "climb": 1, "float": 1, "bomb": 1},
			"terrain": [],
			"blocks": [
				[0, 12, 6, 1],
				[10, 12, 14, 1],
				[18, 12, 22, 1],
				[26, 12, 32, 1],
				[0, 13, 32, 5]
			],
			"hatch": [2, 11],
			"exit": [28, 11],
			"hazards": [[7, 11, "saw"], [15, 11, "lava"], [23, 11, "saw"]]
		}
	]

func _start_level(idx):
	level_index = idx
	var lv = levels[idx]
	quota = lv["quota"]
	total_workers = lv["total"]
	job_counts = {}
	for j in JOBS:
		job_counts[j] = lv["jobs"].get(j, 0)
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append(0)
		grid.append(row)
	for b in lv["blocks"]:
		for y in range(b[1], b[3]):
			for x in range(b[0], b[2]):
				if y >= 0 and y < GRID_H and x >= 0 and x < GRID_W:
					grid[y][x] = 1
	workers = []
	particles = []
	saved = 0
	lost = 0
	spawned = 0
	spawn_timer = 0.0
	time_elapsed = 0.0
	level_done = false
	level_won = false
	result_timer = 0.0
	selected_job = "dig"
	state = "play"
	message = "Level " + str(idx + 1) + ": " + lv["name"]
	message_timer = 2.5

func _process(delta):
	title_t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "title":
		return
	if state == "result":
		result_timer += delta
		return
	if paused or level_done:
		if level_done:
			result_timer += delta
			if result_timer > 1.5:
				state = "result"
		return
	time_elapsed += delta
	spawn_timer -= delta
	if spawn_timer <= 0 and spawned < total_workers:
		spawn_timer = spawn_interval / release_rate
		_spawn_worker()
	for w in workers:
		_update_worker(w, delta)
	workers = workers.filter(func(w): return w["alive"])
	_update_particles(delta)
	if spawned >= total_workers and workers.size() == 0 and not level_done:
		_finish_level()
	if saved >= quota and not level_done:
		_finish_level()

func _finish_level():
	level_done = true
	level_won = saved >= quota
	result_timer = 0.0

func _spawn_worker():
	var lv = levels[level_index]
	var hx = lv["hatch"][0]
	var hy = lv["hatch"][1]
	var w = {
		"x": float(hx * CELL + CELL / 2),
		"y": float(hy * CELL + CELL / 2),
		"dir": 1,
		"job": "",
		"alive": true,
		"falling": false,
		"fall_vy": 0.0,
		"dig_timer": 0.0,
		"build_timer": 0.0,
		"bomb_timer": 0.0,
		"anim": 0.0,
		"id": spawned
	}
	workers.append(w)
	spawned += 1

func _cell_at(px, py):
	var cx = int(px / CELL)
	var cy = int(py / CELL)
	if cx < 0 or cx >= GRID_W or cy < 0 or cy >= GRID_H:
		return 1
	return grid[cy][cx]

func _solid_at(px, py):
	return _cell_at(px, py) == 1

func _update_worker(w, delta):
	if not w["alive"]:
		return
	w["anim"] += delta
	var speed = 70.0
	if w["job"] == "block":
		return
	if w["job"] == "build":
		w["build_timer"] += delta
		if w["build_timer"] > 0.35:
			w["build_timer"] = 0.0
			var bx = int(w["x"] / CELL) + w["dir"]
			var by = int(w["y"] / CELL) + 1
			if bx >= 0 and bx < GRID_W and by >= 0 and by < GRID_H:
				if grid[by][bx] == 0:
					grid[by][bx] = 1
					_spawn_particles(bx * CELL + CELL / 2, by * CELL + CELL / 2, Color(0.9, 0.7, 0.3))
	if w["job"] == "dig":
		w["dig_timer"] += delta
		if w["dig_timer"] > 0.4:
			w["dig_timer"] = 0.0
			var dx = int(w["x"] / CELL)
			var dy = int(w["y"] / CELL) + 1
			if dy >= 0 and dy < GRID_H and dx >= 0 and dx < GRID_W:
				if grid[dy][dx] == 1:
					grid[dy][dx] = 0
					_spawn_particles(dx * CELL + CELL / 2, dy * CELL + CELL / 2, Color(0.6, 0.5, 0.3))
	if w["job"] == "bomb":
		w["bomb_timer"] += delta
		if w["bomb_timer"] > 2.0:
			_explode(w)
			return
	if w["falling"]:
		w["fall_vy"] += 600.0 * delta
		w["y"] += w["fall_vy"] * delta
		var below = _solid_at(w["x"], w["y"] + CELL / 2)
		if below:
			w["falling"] = false
			w["fall_vy"] = 0.0
			w["y"] = float(int(w["y"] / CELL) * CELL + CELL / 2)
		if w["y"] > GRID_H * CELL + 100:
			_kill_worker(w)
		return
	var nx = w["x"] + w["dir"] * speed * delta
	var foot_y = w["y"] + CELL / 2 - 2
	if _solid_at(nx + w["dir"] * (CELL / 2 - 4), w["y"]):
		if w["job"] == "climb":
			w["y"] -= speed * delta
			if not _solid_at(nx + w["dir"] * (CELL / 2 - 4), w["y"]):
				w["x"] = nx
			return
		w["dir"] = -w["dir"]
		return
	if not _solid_at(w["x"], foot_y + 4):
		w["falling"] = true
		w["fall_vy"] = 0.0
		return
	w["x"] = nx
	if w["x"] < 0 or w["x"] > GRID_W * CELL:
		_kill_worker(w)
		return
	_check_hazards(w)
	_check_exit(w)

func _check_hazards(w):
	var lv = levels[level_index]
	for h in lv["hazards"]:
		var hx = h[0] * CELL + CELL / 2
		var hy = h[1] * CELL + CELL / 2
		if abs(w["x"] - hx) < CELL * 0.6 and abs(w["y"] - hy) < CELL * 0.6:
			_kill_worker(w)
			return

func _check_exit(w):
	var lv = levels[level_index]
	var ex = lv["exit"][0] * CELL + CELL / 2
	var ey = lv["exit"][1] * CELL + CELL / 2
	if abs(w["x"] - ex) < CELL * 0.7 and abs(w["y"] - ey) < CELL * 0.7:
		w["alive"] = false
		saved += 1
		_spawn_particles(ex, ey, Color(0.4, 1.0, 0.6))

func _kill_worker(w):
	w["alive"] = false
	lost += 1
	_spawn_particles(w["x"], w["y"], Color(1.0, 0.3, 0.2))

func _explode(w):
	var cx = int(w["x"] / CELL)
	var cy = int(w["y"] / CELL)
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var gx = cx + dx
			var gy = cy + dy
			if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
				if abs(dx) + abs(dy) <= 2:
					grid[gy][gx] = 0
	_spawn_particles(w["x"], w["y"], Color(1.0, 0.6, 0.2))
	w["alive"] = false
	lost += 1

func _spawn_particles(x, y, col):
	for i in range(8):
		var a = randf() * TAU
		var s = randf() * 120 + 40
		particles.append({"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s - 40, "life": 0.6, "col": col})

func _update_particles(delta):
	for p in particles:
		p["x"] += p["vx"] * delta
		p["y"] += p["vy"] * delta
		p["vy"] += 300 * delta
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)

func _input(event):
	if state == "title":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_start_level(0)
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			_start_level(0)
		return
	if state == "result":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if level_won and level_index + 1 < levels.size():
				_start_level(level_index + 1)
			else:
				state = "title"
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			if level_won and level_index + 1 < levels.size():
				_start_level(level_index + 1)
			else:
				state = "title"
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE:
			paused = not paused
		elif event.keycode == KEY_ESCAPE:
			state = "title"
		elif event.keycode == KEY_UP:
			release_rate = min(3.0, release_rate + 0.25)
		elif event.keycode == KEY_DOWN:
			release_rate = max(0.25, release_rate - 0.25)
		else:
			for j in JOBS:
				if event.keycode == _job_keycode(j):
					selected_job = j
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mx = event.position.x
		var my = event.position.y
		if my > 620:
			_handle_toolbar_click(mx, my)
		else:
			_handle_field_click(mx, my)
	if event is InputEventMouseMotion:
		hover_cell = Vector2i(int(event.position.x / CELL), int(event.position.y / CELL))

func _job_keycode(job):
	match job:
		"dig":
			return KEY_1
		"build":
			return KEY_2
		"block":
			return KEY_3
		"climb":
			return KEY_4
		"float":
			return KEY_5
		"bomb":
			return KEY_6
	return KEY_NONE

func _handle_toolbar_click(mx, my):
	var slot_w = 1280.0 / 6.0
	var idx = int(mx / slot_w)
	if idx >= 0 and idx < JOBS.size():
		selected_job = JOBS[idx]

func _handle_field_click(mx, my):
	if job_counts.get(selected_job, 0) <= 0:
		message = "No " + JOB_LABELS[selected_job] + " jobs left!"
		message_timer = 1.5
		return
	for w in workers:
		if not w["alive"]:
			continue
		if abs(w["x"] - mx) < CELL * 0.8 and abs(w["y"] - my) < CELL * 0.8:
			if w["job"] == selected_job:
				return
			w["job"] = selected_job
			job_counts[selected_job] -= 1
			_spawn_particles(w["x"], w["y"], Color(0.5, 0.8, 1.0))
			message = JOB_LABELS[selected_job] + " assigned!"
			message_timer = 1.0
			return
	message = "Click on a worker to assign a job"
	message_timer = 1.0

func _draw():
	if state == "title":
		_draw_title()
	elif state == "result":
		_draw_result()
	else:
		_draw_play()

func _draw_title():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.1, 0.14))
	for i in range(20):
		var x = fmod(i * 80 + title_t * 40, 1400) - 60
		var y = 560 + sin(i * 0.7 + title_t) * 20
		draw_texture_rect(WorkerTex, Rect2(x, y, 48, 48), false, Color(1, 1, 1, 0.3))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.06, 0.09, 0.5))
	draw_texture_rect(HatchTex, Rect2(560, 120, 160, 160), false)
	draw_string(font, Vector2(0, 360), "LEMMING FACTORY", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color(1.0, 0.85, 0.4))
	draw_string(font, Vector2(0, 420), "Guide the workers. Save the quota.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.7, 0.8, 0.9))
	var pulse = 0.7 + 0.3 * sin(title_t * 3)
	draw_rect(Rect2(490, 470, 300, 70), Color(0.2, 0.5, 0.3, pulse))
	draw_rect(Rect2(490, 470, 300, 70), Color(0.4, 0.9, 0.5), false, 3)
	draw_string(font, Vector2(0, 515), "CLICK TO START", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(1, 1, 1))
	draw_string(font, Vector2(0, 620), "Assign jobs: 1-6  |  Pause: SPACE  |  Release rate: UP/DOWN", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.6, 0.7, 0.8))

func _draw_result():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.1, 0.14))
	draw_texture_rect(ExitTex, Rect2(560, 80, 160, 160), false)
	var title = "LEVEL COMPLETE!" if level_won else "LEVEL FAILED"
	var col = Color(0.4, 1.0, 0.5) if level_won else Color(1.0, 0.4, 0.3)
	draw_string(font, Vector2(0, 300), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, col)
	draw_string(font, Vector2(0, 370), "Saved: " + str(saved) + " / " + str(quota) + " required", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(0.9, 0.9, 0.9))
	draw_string(font, Vector2(0, 420), "Lost: " + str(lost) + "  |  Total: " + str(spawned), HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.7, 0.7, 0.7))
	var pct = 0
	if spawned > 0:
		pct = int(100.0 * saved / spawned)
	draw_string(font, Vector2(0, 470), "Save rate: " + str(pct) + "%", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.8, 0.85, 0.9))
	var btn_text = "NEXT LEVEL" if (level_won and level_index + 1 < levels.size()) else "BACK TO TITLE"
	draw_rect(Rect2(490, 520, 300, 70), Color(0.2, 0.4, 0.6))
	draw_rect(Rect2(490, 520, 300, 70), Color(0.5, 0.8, 1.0), false, 3)
	draw_string(font, Vector2(0, 565), btn_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 30, Color(1, 1, 1))

func _draw_play():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.12, 0.16))
	_draw_terrain()
	_draw_hazards()
	_draw_hatch_exit()
	_draw_workers()
	_draw_particles()
	_draw_hud()
	if paused:
		draw_rect(Rect2(0, 0, 1280, 620), Color(0, 0, 0, 0.5))
		draw_string(font, Vector2(0, 320), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(1, 1, 1))
	if message_timer > 0:
		draw_rect(Rect2(340, 60, 600, 50), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(0, 95), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(1.0, 0.9, 0.5))

func _draw_terrain():
	for y in range(GRID_H):
		for x in range(GRID_W):
			if grid[y][x] == 1:
				var r = Rect2(x * CELL, y * CELL, CELL, CELL)
				draw_rect(r, Color(0.35, 0.28, 0.2))
				draw_rect(r, Color(0.45, 0.36, 0.26), false, 2)
				draw_rect(Rect2(x * CELL + 4, y * CELL + 4, CELL - 8, 6), Color(0.5, 0.4, 0.3))

func _draw_hazards():
	var lv = levels[level_index]
	for h in lv["hazards"]:
		var px = h[0] * CELL
		var py = h[1] * CELL
		if h[2] == "saw":
			draw_texture_rect(SawTex, Rect2(px, py, CELL, CELL), false)
		elif h[2] == "lava":
			draw_texture_rect(LavaTex, Rect2(px, py, CELL, CELL), false)

func _draw_hatch_exit():
	var lv = levels[level_index]
	var hx = lv["hatch"][0] * CELL
	var hy = lv["hatch"][1] * CELL
	draw_texture_rect(HatchTex, Rect2(hx, hy, CELL, CELL), false)
	var ex = lv["exit"][0] * CELL
	var ey = lv["exit"][1] * CELL
	draw_texture_rect(ExitTex, Rect2(ex, ey, CELL, CELL), false)

func _draw_workers():
	for w in workers:
		if not w["alive"]:
			continue
		var bob = sin(w["anim"] * 8) * 2
		var col = Color(1, 1, 1)
		if w["job"] == "dig":
			col = Color(1.0, 0.8, 0.4)
		elif w["job"] == "build":
			col = Color(0.6, 0.9, 1.0)
		elif w["job"] == "block":
			col = Color(1.0, 0.5, 0.5)
		elif w["job"] == "climb":
			col = Color(0.7, 1.0, 0.6)
		elif w["job"] == "float":
			col = Color(0.9, 0.7, 1.0)
		elif w["job"] == "bomb":
			col = Color(1.0, 0.4, 0.2)
		draw_texture_rect(WorkerTex, Rect2(w["x"] - 16, w["y"] - 16 + bob, 32, 32), false, col)
		if w["job"] != "":
			draw_circle(Vector2(w["x"], w["y"] - 22 + bob), 5, col)

func _draw_particles():
	for p in particles:
		var a = clamp(p["life"] / 0.6, 0, 1)
		var c = p["col"]
		c.a = a
		draw_circle(Vector2(p["x"], p["y"]), 4, c)

func _draw_hud():
	draw_rect(Rect2(0, 620, 1280, 100), Color(0.06, 0.08, 0.11))
	draw_rect(Rect2(0, 620, 1280, 4), Color(0.3, 0.5, 0.7))
	draw_string(font, Vector2(20, 650), "Saved: " + str(saved) + "/" + str(quota), HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(0.4, 1.0, 0.5))
	draw_string(font, Vector2(20, 680), "Lost: " + str(lost), HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(1.0, 0.5, 0.4))
	draw_string(font, Vector2(20, 710), "Out: " + str(spawned) + "/" + str(total_workers), HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.7, 0.8, 0.9))
	draw_string(font, Vector2(340, 650), "Rate: " + str(snapped(release_rate, 0.25)) + "x", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.8, 0.8, 0.9))
	draw_string(font, Vector2(340, 680), "Level " + str(level_index + 1) + ": " + levels[level_index]["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.8, 0.8, 0.9))
	var slot_w = 1280.0 / 6.0
	for i in range(JOBS.size()):
		var j = JOBS[i]
		var x = i * slot_w
		var sel = (j == selected_job)
		var bg = Color(0.2, 0.35, 0.5) if sel else Color(0.12, 0.16, 0.22)
		draw_rect(Rect2(x + 4, 626, slot_w - 8, 88), bg)
		if sel:
			draw_rect(Rect2(x + 4, 626, slot_w - 8, 88), Color(0.5, 0.8, 1.0), false, 3)
		var cnt = job_counts.get(j, 0)
		var col = Color(1, 1, 1) if cnt > 0 else Color(0.4, 0.4, 0.4)
		draw_string(font, Vector2(x, 660), JOB_KEYS[j] + " " + JOB_LABELS[j], HORIZONTAL_ALIGNMENT_CENTER, slot_w, 20, col)
		draw_string(font, Vector2(x, 695), "x" + str(cnt), HORIZONTAL_ALIGNMENT_CENTER, slot_w, 24, col)