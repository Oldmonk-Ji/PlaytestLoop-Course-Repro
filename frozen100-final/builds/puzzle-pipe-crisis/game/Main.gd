extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const TITLE_PLANT = preload("res://assets/authored/title_plant.svg")
const PIPE_ICON = preload("res://assets/authored/pipe_icon.svg")
const GAUGE = preload("res://assets/authored/gauge.svg")

const GRID_W = 7
const GRID_H = 5
const CELL = 96
const GRID_ORIGIN = Vector2(300, 200)

const FLUID_COLORS = {
	"red": Color("#ff5a4a"),
	"blue": Color("#4aa8ff"),
	"green": Color("#5ad46a"),
	"none": Color("#8a97a3"),
}

# Pipe kinds: "straight", "corner", "cross", "tank", "acid"
# Each pipe has connections as bitmask: N=1, E=2, S=4, W=8
const KIND_MASKS = {
	"straight": [1 | 4, 2 | 8],
	"corner": [1 | 2, 2 | 4, 4 | 8, 8 | 1],
	"cross": [1 | 2 | 4 | 8],
	"tank": [1 | 4, 2 | 8],
	"acid": [1 | 4, 2 | 8],
}

var state = "title"  # title, play, flowing, result
var level_index = 0
var levels = []
var grid = []
var queue = []
var queue_index = 0
var selected_queue = 0
var timer = 0.0
var max_timer = 0.0
var flowing = false
var flow_time = 0.0
var result_win = false
var result_time = 0.0
var result_rating = ""
var t = 0.0
var hover_cell = Vector2i(-1, -1)
var message = ""
var message_timer = 0.0
var flow_paths = []
var flow_progress = 0.0
var scenario = ""

func _ready():
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_build_levels()
	if scenario != "":
		_start_scenario(scenario)
	else:
		state = "title"

func _build_levels():
	levels = []
	# Level 1: simple straight
	levels.append({
		"name": "Intake Bay",
		"timer": 30.0,
		"sources": [{"pos": Vector2i(0, 2), "fluid": "red"}],
		"drains": [{"pos": Vector2i(6, 2), "fluid": "red"}],
		"obstacles": [],
		"queue": ["straight", "straight", "straight", "straight", "straight", "straight"],
		"preplaced": [],
	})
	# Level 2: corner needed
	levels.append({
		"name": "Coolant Loop",
		"timer": 35.0,
		"sources": [{"pos": Vector2i(0, 0), "fluid": "blue"}],
		"drains": [{"pos": Vector2i(6, 4), "fluid": "blue"}],
		"obstacles": [Vector2i(3, 2)],
		"queue": ["corner", "corner", "straight", "corner", "straight", "corner", "straight", "corner"],
		"preplaced": [],
	})
	# Level 3: two sources
	levels.append({
		"name": "Twin Feed",
		"timer": 40.0,
		"sources": [{"pos": Vector2i(0, 1), "fluid": "red"}, {"pos": Vector2i(0, 3), "fluid": "blue"}],
		"drains": [{"pos": Vector2i(6, 1), "fluid": "red"}, {"pos": Vector2i(6, 3), "fluid": "blue"}],
		"obstacles": [Vector2i(3, 2)],
		"queue": ["straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight"],
		"preplaced": [],
	})
	# Level 4: acid
	levels.append({
		"name": "Acid Line",
		"timer": 40.0,
		"sources": [{"pos": Vector2i(0, 2), "fluid": "green"}],
		"drains": [{"pos": Vector2i(6, 2), "fluid": "green"}],
		"obstacles": [Vector2i(2, 1), Vector2i(4, 3)],
		"queue": ["acid", "acid", "acid", "acid", "acid", "acid", "acid", "acid"],
		"preplaced": [],
	})
	# Level 5: cross junction
	levels.append({
		"name": "Crossroads",
		"timer": 45.0,
		"sources": [{"pos": Vector2i(0, 2), "fluid": "red"}, {"pos": Vector2i(3, 0), "fluid": "blue"}],
		"drains": [{"pos": Vector2i(6, 2), "fluid": "red"}, {"pos": Vector2i(3, 4), "fluid": "blue"}],
		"obstacles": [],
		"queue": ["straight", "straight", "cross", "straight", "straight", "straight", "straight", "straight", "straight", "straight"],
		"preplaced": [],
	})

func _start_scenario(id):
	if id == "level1":
		level_index = 0
	elif id == "level2":
		level_index = 1
	elif id == "level3":
		level_index = 2
	elif id == "level4":
		level_index = 3
	elif id == "level5":
		level_index = 4
	else:
		level_index = 0
	_start_level()

func _start_level():
	var lv = levels[level_index]
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append({"kind": "", "rot": 0, "fluid": "none", "lit": false})
		grid.append(row)
	for p in lv["preplaced"]:
		grid[p["y"]][p["x"]]["kind"] = p["kind"]
		grid[p["y"]][p["x"]]["rot"] = p.get("rot", 0)
	queue = lv["queue"].duplicate()
	queue_index = 0
	selected_queue = 0
	max_timer = lv["timer"]
	timer = max_timer
	flowing = false
	flow_time = 0.0
	flow_paths = []
	flow_progress = 0.0
	state = "play"
	message = ""
	message_timer = 0.0

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "play" and not flowing:
		timer -= delta
		if timer <= 0:
			timer = 0
			_start_flow()
	elif state == "flowing":
		flow_time += delta
		flow_progress = min(1.0, flow_time / 2.5)
		if flow_time >= 3.0:
			_resolve_flow()

func _start_flow():
	flowing = true
	state = "flowing"
	flow_time = 0.0
	flow_progress = 0.0
	_compute_flow()

func _compute_flow():
	flow_paths = []
	var lv = levels[level_index]
	for src in lv["sources"]:
		var path = _trace_path(src["pos"], src["fluid"])
		flow_paths.append({"path": path, "fluid": src["fluid"], "ok": path.size() > 0})

func _trace_path(start, fluid):
	var visited = {}
	var path = []
	var cur = start
	var dir = -1
	var steps = 0
	while steps < 40:
		steps += 1
		var key = "%d,%d" % [cur.x, cur.y]
		if visited.has(key):
			break
		visited[key] = true
		path.append(cur)
		var cell = grid[cur.y][cur.x]
		var mask = 0
		if cell["kind"] != "":
			var masks = KIND_MASKS.get(cell["kind"], [0])
			mask = masks[cell["rot"] % masks.size()]
		# find exit direction
		var next_dir = -1
		var dirs = [1, 2, 4, 8]
		for d in dirs:
			if d == dir:
				continue
			if mask & d:
				next_dir = d
				break
		if next_dir == -1:
			break
		var delta = _dir_delta(next_dir)
		var nxt = cur + delta
		if nxt.x < 0 or nxt.x >= GRID_W or nxt.y < 0 or nxt.y >= GRID_H:
			break
		# check drain
		for dr in levels[level_index]["drains"]:
			if dr["pos"] == nxt and dr["fluid"] == fluid:
				path.append(nxt)
				return path
		cur = nxt
		dir = _opposite(next_dir)
	return []

func _dir_delta(d):
	if d == 1: return Vector2i(0, -1)
	if d == 2: return Vector2i(1, 0)
	if d == 4: return Vector2i(0, 1)
	if d == 8: return Vector2i(-1, 0)
	return Vector2i(0, 0)

func _opposite(d):
	if d == 1: return 4
	if d == 4: return 1
	if d == 2: return 8
	if d == 8: return 2
	return 0

func _resolve_flow():
	var all_ok = true
	for fp in flow_paths:
		if not fp["ok"]:
			all_ok = false
	result_win = all_ok
	result_time = max_timer - timer
	if result_win:
		result_rating = "S" if result_time < max_timer * 0.4 else ("A" if result_time < max_timer * 0.7 else "B")
	else:
		result_rating = "F"
	state = "result"
	flowing = false

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)
	elif event is InputEventMouseMotion:
		hover_cell = _cell_at(event.position)

func _handle_key(kc):
	if state == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			level_index = 0
			_start_level()
	elif state == "play":
		if kc >= KEY_1 and kc <= KEY_9:
			var idx = kc - KEY_1
			if idx < queue.size() - queue_index:
				selected_queue = idx
		elif kc == KEY_SPACE:
			_start_flow()
		elif kc == KEY_R:
			if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
				var cell = grid[hover_cell.y][hover_cell.x]
				if cell["kind"] != "":
					var masks = KIND_MASKS.get(cell["kind"], [0])
					cell["rot"] = (cell["rot"] + 1) % masks.size()
		elif kc == KEY_ESCAPE:
			state = "title"
	elif state == "result":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			if result_win:
				level_index += 1
				if level_index >= levels.size():
					level_index = 0
			_start_level()
		elif kc == KEY_ESCAPE:
			state = "title"

func _handle_click(pos):
	if state == "title":
		level_index = 0
		_start_level()
	elif state == "play":
		var c = _cell_at(pos)
		if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
			var cell = grid[c.y][c.x]
			if cell["kind"] != "":
				var masks = KIND_MASKS.get(cell["kind"], [0])
				cell["rot"] = (cell["rot"] + 1) % masks.size()
			else:
				if queue_index < queue.size():
					var kind = queue[queue_index]
					cell["kind"] = kind
					cell["rot"] = 0
					queue_index += 1
					selected_queue = 0
		# queue click
		for i in range(min(6, queue.size() - queue_index)):
			var r = Rect2(300 + i * 110, 620, 100, 80)
			if r.has_point(pos):
				selected_queue = i
	elif state == "result":
		if result_win:
			level_index += 1
			if level_index >= levels.size():
				level_index = 0
		_start_level()

func _cell_at(pos):
	var local = pos - GRID_ORIGIN
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx >= 0 and cx < GRID_W and cy >= 0 and cy < GRID_H:
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play" or state == "flowing":
		_draw_play(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	RenderKit.draw_facility(self, t, false)
	draw_texture_rect(TITLE_PLANT, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.35))
	RenderKit.draw_title(self, t)
	draw_texture_rect(PIPE_ICON, Rect2(560, 180, 160, 160), false)
	draw_string(font, Vector2(0, 420), "PIPE CRISIS", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color("#ffd27a"))
	draw_string(font, Vector2(0, 480), "Route the fluids. Beat the pressure.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color("#c8d4e0"))
	RenderKit.draw_button(self, Rect2(490, 540, 300, 70), true)
	draw_string(font, Vector2(490, 585), "PRESS ENTER", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color("#1a2430"))
	draw_texture_rect(GAUGE, Rect2(1080, 40, 140, 140), false)

func _draw_play(font):
	RenderKit.draw_facility(self, t, false)
	RenderKit.draw_grid_panel(self, GRID_ORIGIN, CELL, GRID_W, GRID_H)
	var lv = levels[level_index]
	# obstacles
	for ob in lv["obstacles"]:
		var c = GRID_ORIGIN + Vector2(ob.x * CELL + CELL * 0.5, ob.y * CELL + CELL * 0.5)
		RenderKit.draw_obstacle(self, c, CELL, t)
	# sources
	for src in lv["sources"]:
		var c = GRID_ORIGIN + Vector2(src["pos"].x * CELL + CELL * 0.5, src["pos"].y * CELL + CELL * 0.5)
		RenderKit.draw_source(self, c, CELL, src["fluid"], t)
	# drains
	for dr in lv["drains"]:
		var c = GRID_ORIGIN + Vector2(dr["pos"].x * CELL + CELL * 0.5, dr["pos"].y * CELL + CELL * 0.5)
		RenderKit.draw_drain(self, c, CELL, dr["fluid"], t)
	# pipes
	for y in range(GRID_H):
		for x in range(GRID_W):
			var cell = grid[y][x]
			if cell["kind"] != "":
				var c = GRID_ORIGIN + Vector2(x * CELL + CELL * 0.5, y * CELL + CELL * 0.5)
				var lit = false
				if state == "flowing":
					for fp in flow_paths:
						if fp["ok"] and Vector2i(x, y) in fp["path"]:
							lit = true
				RenderKit.draw_pipe(self, c, CELL, cell["kind"], cell["rot"], cell["fluid"], lit, t)
	# hover highlight
	if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
		var c = GRID_ORIGIN + Vector2(hover_cell.x * CELL, hover_cell.y * CELL)
		draw_rect(Rect2(c, Vector2(CELL, CELL)), Color(1, 1, 1, 0.15), false, 3)
	# queue
	draw_string(font, Vector2(300, 610), "PIPE QUEUE", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color("#c8d4e0"))
	for i in range(min(6, queue.size() - queue_index)):
		var r = Rect2(300 + i * 110, 620, 100, 80)
		RenderKit.draw_queue_item(self, r, queue[queue_index + i], i == selected_queue, t)
		draw_string(font, Vector2(r.position.x + 8, r.position.y + 22), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, 40, 20, Color("#ffd27a"))
	# HUD
	RenderKit.draw_hud(self, level_index + 1, queue_index, timer, max_timer, state == "flowing")
	draw_string(font, Vector2(40, 60), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 32, Color("#ffd27a"))
	draw_string(font, Vector2(40, 100), "Level %d / %d" % [level_index + 1, levels.size()], HORIZONTAL_ALIGNMENT_LEFT, 400, 24, Color("#c8d4e0"))
	# timer bar
	var bar = Rect2(40, 120, 240, 24)
	draw_rect(bar, Color("#2a333c"))
	var ratio = timer / max_timer if max_timer > 0 else 0
	var col = Color("#5ad46a") if ratio > 0.5 else (Color("#ffb04a") if ratio > 0.25 else Color("#ff5a4a"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), col)
	draw_rect(bar, Color("#8a97a3"), false, 2)
	draw_string(font, Vector2(40, 180), "%.1fs" % timer, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color("#e8eef4"))
	# instructions
	draw_string(font, Vector2(40, 660), "Click cell to place | R rotate | SPACE flow | 1-6 select", HORIZONTAL_ALIGNMENT_LEFT, 900, 20, Color("#8a97a3"))
	if message_timer > 0:
		draw_string(font, Vector2(0, 400), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color("#ffd27a"))

func _draw_result(font):
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_modal(self, Rect2(340, 160, 600, 400))
	var title = "SYSTEM STABLE" if result_win else "PRESSURE OVERFLOW"
	var col = Color("#5ad46a") if result_win else Color("#ff5a4a")
	draw_string(font, Vector2(340, 240), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 44, col)
	draw_string(font, Vector2(340, 310), "Time: %.1fs" % result_time, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#e8eef4"))
	draw_string(font, Vector2(340, 360), "Rating: %s" % result_rating, HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color("#ffd27a"))
	RenderKit.draw_button(self, Rect2(490, 440, 300, 70), true)
	draw_string(font, Vector2(490, 485), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, Color("#1a2430"))
	draw_texture_rect(GAUGE, Rect2(560, 520, 160, 160), false)