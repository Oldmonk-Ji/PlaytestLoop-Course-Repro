extends Node2D

const SUNFLOWER = preload("res://assets/authored/sunflower_hero.svg")
const GNAWER = preload("res://assets/authored/gnawer_creature.svg")
const GATE = preload("res://assets/authored/garden_gate.svg")
const SUNTOKEN = preload("res://assets/authored/sun_token.svg")
const PEASHOOTER = preload("res://assets/authored/peashooter_plant.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const GRID_COLS = 9
const GRID_ROWS = 5
const CELL_W = 96.0
const CELL_H = 92.0
const GRID_X = 300.0
const GRID_Y = 150.0

const PLANT_DEFS = {
	"sunflower": {"name": "Sunflower", "cost": 50, "hp": 60, "kind": "sun", "cooldown": 6.0, "color": Color(1.0, 0.85, 0.25)},
	"peashooter": {"name": "Peashooter", "cost": 100, "hp": 80, "kind": "shoot", "cooldown": 1.4, "color": Color(0.45, 0.85, 0.35)},
	"wallnut": {"name": "Wallnut", "cost": 50, "hp": 400, "kind": "wall", "cooldown": 0.0, "color": Color(0.75, 0.55, 0.3)},
	"frost": {"name": "Frostbud", "cost": 175, "hp": 70, "kind": "frost", "cooldown": 1.8, "color": Color(0.55, 0.8, 1.0)},
}

const CREATURE_DEFS = {
	"gnawer": {"name": "Gnawer", "hp": 100, "speed": 22.0, "color": Color(0.55, 0.4, 0.25), "armor": 0.0},
	"runner": {"name": "Runner", "hp": 70, "speed": 46.0, "color": Color(0.85, 0.5, 0.3), "armor": 0.0},
	"armored": {"name": "Armored", "hp": 220, "speed": 16.0, "color": Color(0.4, 0.45, 0.55), "armor": 0.5},
}

const LEVELS = [
	{"id": 1, "name": "Morning Lawn", "waves": [["gnawer", "gnawer", "gnawer"], ["gnawer", "runner", "gnawer", "gnawer"]], "night": false, "unlock": "peashooter"},
	{"id": 2, "name": "Sunlit Path", "waves": [["gnawer", "runner", "gnawer"], ["runner", "runner", "gnawer", "gnawer"], ["gnawer", "armored", "gnawer"]], "night": false, "unlock": "wallnut"},
	{"id": 3, "name": "Dusk Garden", "waves": [["runner", "gnawer", "armored"], ["armored", "runner", "runner", "gnawer"], ["armored", "armored", "runner"]], "night": true, "unlock": "frost"},
]

var state = "title"
var t = 0.0
var font = null

var unlocked = ["sunflower"]
var level_stars = {1: 0, 2: 0, 3: 0}
var selected_level = 1
var loadout = ["sunflower"]
var map_hover = -1

var sun = 50
var sun_timer = 0.0
var sun_tokens = []
var plants = []
var creatures = []
var projectiles = []
var particles = []
var selected_plant = "sunflower"
var wave_index = 0
var wave_timer = 0.0
var spawn_queue = []
var spawn_timer = 0.0
var level_time = 0.0
var result_win = false
var result_stars = 0
var result_timer = 0.0
var hover_cell = Vector2i(-1, -1)
var drag_plant = ""
var drag_pos = Vector2.ZERO
var dragging = false
var message = ""
var message_timer = 0.0
var rng = RandomNumberGenerator.new()

var toolbar_rects = []
var map_nodes = []

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_build_map_nodes()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		_apply_scenario(scenario)

func _build_map_nodes():
	map_nodes = []
	var pts = [Vector2(220, 520), Vector2(520, 400), Vector2(820, 480), Vector2(1080, 320)]
	for i in range(LEVELS.size()):
		map_nodes.append({"pos": pts[i], "level": LEVELS[i]["id"]})

func _apply_scenario(s):
	if s == "level1":
		unlocked = ["sunflower", "peashooter"]
		loadout = ["sunflower", "peashooter"]
		_start_level(1)
	elif s == "level2":
		unlocked = ["sunflower", "peashooter", "wallnut"]
		loadout = ["sunflower", "peashooter", "wallnut"]
		_start_level(2)
	elif s == "level3":
		unlocked = ["sunflower", "peashooter", "wallnut", "frost"]
		loadout = ["sunflower", "peashooter", "wallnut", "frost"]
		_start_level(3)
	elif s == "map":
		unlocked = ["sunflower", "peashooter", "wallnut"]
		level_stars = {1: 3, 2: 2, 3: 0}
		state = "map"
	elif s == "victory":
		unlocked = ["sunflower", "peashooter", "wallnut"]
		loadout = ["sunflower", "peashooter", "wallnut"]
		_start_level(1)
		_force_victory()
	elif s == "defeat":
		unlocked = ["sunflower", "peashooter"]
		loadout = ["sunflower", "peashooter"]
		_start_level(1)
		_force_defeat()

func _force_victory():
	creatures.clear()
	spawn_queue.clear()
	wave_index = LEVELS[selected_level - 1]["waves"].size()
	_end_level(true)

func _force_defeat():
	creatures.clear()
	spawn_queue.clear()
	_end_level(false)

func _start_level(lv):
	selected_level = lv
	state = "play"
	sun = 75
	sun_timer = 4.0
	sun_tokens.clear()
	plants.clear()
	creatures.clear()
	projectiles.clear()
	particles.clear()
	wave_index = 0
	wave_timer = 3.0
	spawn_queue.clear()
	spawn_timer = 0.0
	level_time = 0.0
	selected_plant = loadout[0] if loadout.size() > 0 else "sunflower"
	message = "Level %d: %s" % [lv, LEVELS[lv - 1]["name"]]
	message_timer = 2.5

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "play":
		_update_play(delta)
	elif state == "result":
		result_timer += delta
	queue_redraw()

func _update_play(delta):
	level_time += delta
	var night = LEVELS[selected_level - 1]["night"]
	sun_timer -= delta
	if sun_timer <= 0:
		sun_timer = 9.0 if night else 6.0
		_spawn_sun_token()
	for tok in sun_tokens:
		tok["life"] -= delta
		tok["y"] += 30.0 * delta
		if tok["life"] <= 0:
			tok["dead"] = true
	sun_tokens = sun_tokens.filter(func(x): return not x.get("dead", false))
	# waves
	if wave_index < LEVELS[selected_level - 1]["waves"].size():
		wave_timer -= delta
		if wave_timer <= 0 and spawn_queue.is_empty():
			spawn_queue = LEVELS[selected_level - 1]["waves"][wave_index].duplicate()
			spawn_timer = 0.0
			wave_index += 1
			wave_timer = 12.0
	if not spawn_queue.is_empty():
		spawn_timer -= delta
		if spawn_timer <= 0:
			spawn_timer = 1.6
			var kind = spawn_queue.pop_front()
			_spawn_creature(kind)
	# plants
	for p in plants:
		p["cd"] -= delta
		if p["cd"] <= 0:
			var def = PLANT_DEFS[p["type"]]
			if def["kind"] == "sun":
				p["cd"] = def["cooldown"]
				_spawn_sun_token_at(p["pos"])
			elif def["kind"] == "shoot" or def["kind"] == "frost":
				var target = _find_target(p["row"], p["pos"].x)
				if target != null:
					p["cd"] = def["cooldown"]
					projectiles.append({"pos": p["pos"] + Vector2(30, -10), "row": p["row"], "dmg": 25.0 if def["kind"] == "shoot" else 15.0, "frost": def["kind"] == "frost", "speed": 380.0})
				else:
					p["cd"] = 0.2
	# projectiles
	for pr in projectiles:
		pr["pos"].x += pr["speed"] * delta
		if pr["pos"].x > VIEW_W:
			pr["dead"] = true
			continue
		for c in creatures:
			if c["row"] == pr["row"] and abs(c["pos"].x - pr["pos"].x) < 30:
				var dmg = pr["dmg"] * (1.0 - CREATURE_DEFS[c["type"]]["armor"])
				c["hp"] -= dmg
				if pr["frost"]:
					c["slow"] = 2.0
				pr["dead"] = true
				_spawn_hit_particles(pr["pos"], Color(1, 0.9, 0.4) if not pr["frost"] else Color(0.6, 0.85, 1))
				break
	projectiles = projectiles.filter(func(x): return not x.get("dead", false))
	# creatures
	for c in creatures:
		var spd = CREATURE_DEFS[c["type"]]["speed"]
		if c["slow"] > 0:
			c["slow"] -= delta
			spd *= 0.5
		# check plant collision
		var blocked = false
		for p in plants:
			if p["row"] == c["row"] and abs(p["pos"].x - c["pos"].x) < 40:
				blocked = true
				p["hp"] -= 30.0 * delta
				if p["hp"] <= 0:
					p["dead"] = true
					_spawn_hit_particles(p["pos"], Color(0.4, 0.8, 0.3))
				break
		if not blocked:
			c["pos"].x -= spd * delta
		if c["pos"].x < GRID_X - 40:
			_end_level(false)
			return
		if c["hp"] <= 0:
			c["dead"] = true
			_spawn_hit_particles(c["pos"], Color(0.7, 0.5, 0.3))
	plants = plants.filter(func(x): return not x.get("dead", false))
	creatures = creatures.filter(func(x): return not x.get("dead", false))
	# particles
	for pt in particles:
		pt["life"] -= delta
		pt["pos"] += pt["vel"] * delta
		pt["vel"].y += 200.0 * delta
	particles = particles.filter(func(x): return x["life"] > 0)
	# win check
	if wave_index >= LEVELS[selected_level - 1]["waves"].size() and spawn_queue.is_empty() and creatures.is_empty() and level_time > 5.0:
		_end_level(true)

func _find_target(row, from_x):
	var best = null
	for c in creatures:
		if c["row"] == row and c["pos"].x > from_x:
			if best == null or c["pos"].x < best["pos"].x:
				best = c
	return best

func _spawn_sun_token():
	var x = rng.randf_range(GRID_X + 40, GRID_X + GRID_COLS * CELL_W - 40)
	var y = rng.randf_range(GRID_Y + 40, GRID_Y + GRID_ROWS * CELL_H - 40)
	sun_tokens.append({"pos": Vector2(x, y), "y": y, "life": 8.0, "value": 25})

func _spawn_sun_token_at(pos):
	sun_tokens.append({"pos": pos + Vector2(rng.randf_range(-20, 20), 20), "y": pos.y + 20, "life": 8.0, "value": 25})

func _spawn_creature(kind):
	var row = rng.randi_range(0, GRID_ROWS - 1)
	var def = CREATURE_DEFS[kind]
	creatures.append({"type": kind, "row": row, "pos": Vector2(VIEW_W + 40, GRID_Y + row * CELL_H + CELL_H * 0.5), "hp": def["hp"], "max_hp": def["hp"], "slow": 0.0})

func _spawn_hit_particles(pos, col):
	for i in range(6):
		particles.append({"pos": pos, "vel": Vector2(rng.randf_range(-80, 80), rng.randf_range(-120, -20)), "life": 0.5, "color": col})

func _end_level(win):
	state = "result"
	result_win = win
	result_timer = 0.0
	if win:
		var stars = 3
		if level_time > 60:
			stars = 2
		if level_time > 100:
			stars = 1
		result_stars = stars
		level_stars[selected_level] = max(level_stars.get(selected_level, 0), stars)
		var lv = LEVELS[selected_level - 1]
		if lv["unlock"] != "" and not unlocked.has(lv["unlock"]):
			unlocked.append(lv["unlock"])
	else:
		result_stars = 0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "play":
				state = "map"
			elif state == "result":
				state = "map"
			elif state == "loadout":
				state = "map"
			elif state == "map":
				state = "title"
		elif event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if state == "title":
				state = "map"
			elif state == "result":
				state = "map"
		elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
			if state == "play":
				var idx = event.keycode - KEY_1
				if idx < loadout.size():
					selected_plant = loadout[idx]
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_press(event.position)
			else:
				_handle_release(event.position)
	if event is InputEventMouseMotion:
		_handle_motion(event.position)

func _handle_press(pos):
	if state == "title":
		state = "map"
	elif state == "map":
		for node in map_nodes:
			if pos.distance_to(node["pos"]) < 50:
				selected_level = node["level"]
				state = "loadout"
				return
	elif state == "loadout":
		# toggle loadout
		var y = 260
		for i in range(unlocked.size()):
			var r = Rect2(200, y + i * 70, 400, 60)
			if r.has_point(pos):
				var p = unlocked[i]
				if loadout.has(p):
					if loadout.size() > 1:
						loadout.erase(p)
				else:
					if loadout.size() < 4:
						loadout.append(p)
				return
		if Rect2(540, 600, 200, 60).has_point(pos):
			_start_level(selected_level)
			return
		if Rect2(200, 600, 200, 60).has_point(pos):
			state = "map"
			return
	elif state == "play":
		# sun tokens
		for tok in sun_tokens:
			if pos.distance_to(tok["pos"]) < 40:
				sun += tok["value"]
				tok["dead"] = true
				_spawn_hit_particles(tok["pos"], Color(1, 0.9, 0.3))
				return
		# toolbar
		for i in range(toolbar_rects.size()):
			if toolbar_rects[i].has_point(pos):
				selected_plant = loadout[i]
				return
		# grid
		var cell = _pos_to_cell(pos)
		if cell.x >= 0:
			_try_place(cell)
	elif state == "result":
		if Rect2(540, 600, 200, 60).has_point(pos):
			state = "map"

func _handle_release(pos):
	pass

func _handle_motion(pos):
	if state == "play":
		hover_cell = _pos_to_cell(pos)

func _pos_to_cell(pos):
	var cx = int((pos.x - GRID_X) / CELL_W)
	var cy = int((pos.y - GRID_Y) / CELL_H)
	if cx >= 0 and cx < GRID_COLS and cy >= 0 and cy < GRID_ROWS:
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)

func _try_place(cell):
	for p in plants:
		if p["cell"] == cell:
			return
	var def = PLANT_DEFS[selected_plant]
	if sun < def["cost"]:
		message = "Not enough sun!"
		message_timer = 1.5
		return
	sun -= def["cost"]
	var pos = Vector2(GRID_X + cell.x * CELL_W + CELL_W * 0.5, GRID_Y + cell.y * CELL_H + CELL_H * 0.5)
	plants.append({"type": selected_plant, "cell": cell, "row": cell.y, "pos": pos, "hp": def["hp"], "max_hp": def["hp"], "cd": 0.5})
	_spawn_hit_particles(pos, Color(0.5, 0.9, 0.4))

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	if state == "title":
		_draw_title()
	elif state == "map":
		_draw_map()
	elif state == "loadout":
		_draw_loadout()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()

func _draw_title():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.55, 0.78, 0.95))
	# sky gradient bands
	for i in range(8):
		var c = Color(0.55, 0.78, 0.95).lerp(Color(0.95, 0.85, 0.6), i / 8.0)
		draw_rect(Rect2(0, i * 90, VIEW_W, 90), c)
	# sun
	draw_circle(Vector2(1050, 140), 70, Color(1, 0.9, 0.4))
	draw_circle(Vector2(1050, 140), 50, Color(1, 0.95, 0.6))
	# hills
	draw_colored_polygon(PackedVector2Array([Vector2(0, 500), Vector2(300, 420), Vector2(600, 480), Vector2(900, 400), Vector2(1280, 470), Vector2(1280, 720), Vector2(0, 720)]), Color(0.4, 0.7, 0.35))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 580), Vector2(400, 520), Vector2(800, 570), Vector2(1280, 530), Vector2(1280, 720), Vector2(0, 720)]), Color(0.3, 0.6, 0.28))
	# gate illustration
	draw_texture_rect(GATE, Rect2(540, 200, 200, 225), false)
	# sunflower hero
	draw_texture_rect(SUNFLOWER, Rect2(180, 340, 200, 200), false)
	draw_texture_rect(PEASHOOTER, Rect2(900, 360, 160, 176), false)
	# title panel
	draw_rect(Rect2(340, 60, 600, 130), Color(0.15, 0.35, 0.15, 0.85))
	draw_rect(Rect2(340, 60, 600, 130), Color(0.9, 0.75, 0.3), false, 4)
	draw_string(font, Vector2(400, 130), "PLANT DEFENSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.95, 0.7))
	draw_string(font, Vector2(430, 172), "Sunfall Meadow", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.85, 1, 0.7))
	# start button
	var pulse = 0.5 + 0.5 * sin(t * 3.0)
	draw_rect(Rect2(490, 560, 300, 70), Color(0.2, 0.5, 0.2))
	draw_rect(Rect2(490, 560, 300, 70), Color(1, 0.9, 0.4).lerp(Color(1, 1, 1), pulse * 0.3), false, 4)
	draw_string(font, Vector2(560, 605), "CLICK TO START", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 0.85))
	draw_string(font, Vector2(440, 690), "Defend the garden. Collect the sun.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 1, 0.85))

func _draw_map():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.35, 0.55, 0.3))
	# path
	var path_pts = PackedVector2Array()
	for n in map_nodes:
		path_pts.append(n["pos"])
	draw_polyline(path_pts, Color(0.75, 0.65, 0.4), 24)
	draw_polyline(path_pts, Color(0.9, 0.8, 0.55), 12)
	# header
	draw_rect(Rect2(0, 0, VIEW_W, 90), Color(0.15, 0.3, 0.15))
	draw_string(font, Vector2(40, 60), "ADVENTURE MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.95, 0.7))
	draw_string(font, Vector2(1000, 60), "Sun: %d" % sun, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.4))
	# nodes
	for n in map_nodes:
		var lv = LEVELS[n["level"] - 1]
		var stars = level_stars.get(n["level"], 0)
		var col = Color(0.9, 0.75, 0.3) if stars > 0 else Color(0.6, 0.6, 0.6)
		draw_circle(n["pos"], 46, Color(0.2, 0.15, 0.1))
		draw_circle(n["pos"], 40, col)
		draw_string(font, n["pos"] + Vector2(-10, 10), str(n["level"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.15, 0.1, 0.05))
		draw_string(font, n["pos"] + Vector2(-70, 80), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 0.9))
		for s in range(3):
			var sc = Color(1, 0.9, 0.3) if s < stars else Color(0.3, 0.3, 0.3)
			draw_circle(n["pos"] + Vector2(-24 + s * 24, 60), 8, sc)
	# gate at end
	draw_texture_rect(GATE, Rect2(1080, 100, 120, 135), false)
	draw_string(font, Vector2(40, 690), "Click a level to begin. ESC to return.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 1, 0.85))

func _draw_loadout():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.2, 0.35, 0.2))
	draw_rect(Rect2(0, 0, VIEW_W, 90), Color(0.15, 0.3, 0.15))
	var lv = LEVELS[selected_level - 1]
	draw_string(font, Vector2(40, 60), "LOADOUT: %s" % lv["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 0.95, 0.7))
	draw_string(font, Vector2(40, 140), "Choose your defenders (click to toggle):", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 1, 0.85))
	var y = 260
	for i in range(unlocked.size()):
		var p = unlocked[i]
		var def = PLANT_DEFS[p]
		var r = Rect2(200, y + i * 70, 400, 60)
		var sel = loadout.has(p)
		draw_rect(r, Color(0.3, 0.5, 0.3) if sel else Color(0.2, 0.3, 0.2))
		draw_rect(r, Color(1, 0.9, 0.4) if sel else Color(0.5, 0.6, 0.5), false, 3)
		draw_string(font, r.position + Vector2(20, 40), "%s  (%d sun)" % [def["name"], def["cost"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 0.9))
		if sel:
			draw_string(font, r.position + Vector2(340, 40), "OK", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.5, 1, 0.5))
	# creature preview
	draw_string(font, Vector2(700, 260), "Upcoming threats:", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.7))
	var seen = {}
	var cy = 300
	for wave in lv["waves"]:
		for c in wave:
			if not seen.has(c):
				seen[c] = true
				draw_texture_rect(GNAWER, Rect2(700, cy, 60, 60), false)
				draw_string(font, Vector2(770, cy + 40), CREATURE_DEFS[c]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 0.9))
				cy += 70
	if lv["night"]:
		draw_string(font, Vector2(700, cy + 20), "NIGHT: sun production reduced", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.8, 1))
	# buttons
	draw_rect(Rect2(200, 600, 200, 60), Color(0.4, 0.3, 0.2))
	draw_string(font, Vector2(240, 640), "BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 0.9))
	draw_rect(Rect2(540, 600, 200, 60), Color(0.2, 0.55, 0.2))
	draw_string(font, Vector2(580, 640), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 0.9))

func _draw_play():
	# lawn
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.25, 0.4, 0.2))
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var col = Color(0.42, 0.62, 0.32) if (r + c) % 2 == 0 else Color(0.36, 0.55, 0.28)
			draw_rect(Rect2(GRID_X + c * CELL_W, GRID_Y + r * CELL_H, CELL_W, CELL_H), col)
	# hover
	if hover_cell.x >= 0:
		draw_rect(Rect2(GRID_X + hover_cell.x * CELL_W, GRID_Y + hover_cell.y * CELL_H, CELL_W, CELL_H), Color(1, 1, 0.5, 0.3))
	# gate on left
	draw_texture_rect(GATE, Rect2(GRID_X - 130, GRID_Y, 120, 135), false)
	# plants
	for p in plants:
		var def = PLANT_DEFS[p["type"]]
		var sz = 70.0
		var r = Rect2(p["pos"].x - sz * 0.5, p["pos"].y - sz * 0.5, sz, sz)
		if p["type"] == "sunflower":
			draw_texture_rect(SUNFLOWER, r, false)
		elif p["type"] == "peashooter":
			draw_texture_rect(PEASHOOTER, r, false)
		else:
			draw_circle(p["pos"], 32, def["color"])
			draw_circle(p["pos"], 32, Color(0, 0, 0, 0.3), false, 3)
		# hp bar
		var hp_ratio = p["hp"] / p["max_hp"]
		if hp_ratio < 1.0:
			draw_rect(Rect2(p["pos"].x - 30, p["pos"].y + 34, 60, 6), Color(0.2, 0.1, 0.1))
			draw_rect(Rect2(p["pos"].x - 30, p["pos"].y + 34, 60 * hp_ratio, 6), Color(0.4, 0.9, 0.3))
	# creatures
	for c in creatures:
		var sz = 60.0
		var r = Rect2(c["pos"].x - sz * 0.5, c["pos"].y - sz * 0.5, sz, sz)
		draw_texture_rect(GNAWER, r, false)
		if c["type"] == "armored":
			draw_rect(r, Color(0.5, 0.6, 0.8, 0.4))
		if c["slow"] > 0:
			draw_circle(c["pos"], 34, Color(0.5, 0.8, 1, 0.3))
		var hp_ratio = c["hp"] / c["max_hp"]
		draw_rect(Rect2(c["pos"].x - 28, c["pos"].y - 40, 56, 6), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(c["pos"].x - 28, c["pos"].y - 40, 56 * hp_ratio, 6), Color(0.9, 0.3, 0.3))
	# projectiles
	for pr in projectiles:
		var col = Color(0.6, 0.85, 1) if pr["frost"] else Color(0.5, 0.9, 0.3)
		draw_circle(pr["pos"], 10, col)
		draw_circle(pr["pos"], 6, Color(1, 1, 1, 0.7))
	# particles
	for pt in particles:
		var a = pt["life"] / 0.5
		draw_circle(pt["pos"], 6, Color(pt["color"].r, pt["color"].g, pt["color"].b, a))
	# sun tokens
	for tok in sun_tokens:
		var pulse = 1.0 + 0.15 * sin(t * 6.0 + tok["pos"].x)
		var sz = 50.0 * pulse
		draw_texture_rect(SUNTOKEN, Rect2(tok["pos"].x - sz * 0.5, tok["pos"].y - sz * 0.5, sz, sz), false)
	# HUD top bar
	draw_rect(Rect2(0, 0, VIEW_W, 130), Color(0.12, 0.22, 0.12))
	draw_rect(Rect2(0, 128, VIEW_W, 4), Color(0.9, 0.75, 0.3))
	draw_texture_rect(SUNTOKEN, Rect2(20, 20, 60, 60), false)
	draw_string(font, Vector2(90, 70), "%d" % sun, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.95, 0.5))
	# toolbar
	toolbar_rects = []
	var tx = 220
	for i in range(loadout.size()):
		var p = loadout[i]
		var def = PLANT_DEFS[p]
		var r = Rect2(tx + i * 130, 20, 120, 100)
		toolbar_rects.append(r)
		var sel = selected_plant == p
		draw_rect(r, Color(0.25, 0.4, 0.25) if sel else Color(0.18, 0.28, 0.18))
		draw_rect(r, Color(1, 0.9, 0.4) if sel else Color(0.4, 0.5, 0.4), false, 3)
		if p == "sunflower":
			draw_texture_rect(SUNFLOWER, Rect2(r.position.x + 30, r.position.y + 5, 60, 60), false)
		elif p == "peashooter":
			draw_texture_rect(PEASHOOTER, Rect2(r.position.x + 30, r.position.y + 5, 60, 60), false)
		else:
			draw_circle(r.position + Vector2(60, 35), 26, def["color"])
		draw_string(font, r.position + Vector2(10, 88), "%d" % def["cost"], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.9, 0.4))
		draw_string(font, r.position + Vector2(50, 88), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.7, 0.8, 0.7))
	# wave info
	draw_string(font, Vector2(900, 50), "Wave %d/%d" % [min(wave_index, LEVELS[selected_level - 1]["waves"].size()), LEVELS[selected_level - 1]["waves"].size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(900, 90), "Time: %d" % int(level_time), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.9, 0.8))
	# message
	if message_timer > 0:
		draw_rect(Rect2(400, 640, 480, 50), Color(0.1, 0.2, 0.1, 0.9))
		draw_string(font, Vector2(420, 675), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 0.8))

func _draw_result():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.15, 0.25, 0.15))
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.1, 0.2, 0.1, 0.5))
	draw_rect(Rect2(340, 120, 600, 480), Color(0.2, 0.35, 0.2))
	draw_rect(Rect2(340, 120, 600, 480), Color(0.9, 0.75, 0.3), false, 5)
	if result_win:
		draw_texture_rect(SUNFLOWER, Rect2(560, 150, 160, 160), false)
		draw_string(font, Vector2(440, 360), "VICTORY!", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.95, 0.5))
		for s in range(3):
			var sc = Color(1, 0.9, 0.3) if s < result_stars else Color(0.3, 0.3, 0.3)
			draw_circle(Vector2(540 + s * 100, 420), 30, sc)
		draw_string(font, Vector2(440, 500), "Time: %ds" % int(level_time), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 1, 0.85))
	else:
		draw_texture_rect(GNAWER, Rect2(560, 150, 160, 160), false)
		draw_string(font, Vector2(440, 360), "DEFEAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.5, 0.4))
		draw_string(font, Vector2(440, 440), "The creatures broke through!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.8, 0.7))
	draw_rect(Rect2(540, 540, 200, 60), Color(0.2, 0.55, 0.2))
	draw_string(font, Vector2(580, 580), "CONTINUE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 0.9))