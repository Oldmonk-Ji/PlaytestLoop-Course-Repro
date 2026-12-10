extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_FIELD = preload("res://assets/authored/asteroid_field.svg")
const SVG_LANDER = preload("res://assets/authored/lander.svg")
const SVG_ICONS = preload("res://assets/authored/module_icons.svg")
const SVG_COLONIST = preload("res://assets/authored/colonist.svg")
const SVG_METEOR = preload("res://assets/authored/meteor.svg")

const GRID_COLS = 8
const GRID_ROWS = 5
const CELL = 96
const GRID_ORIGIN = Vector2(160, 200)

const MODULE_DEFS = {
	"habitat": {"name": "Habitat", "cost": 30, "pop": 3, "oxy": -1, "food": -1, "power": -1, "color": Color(0.5, 0.83, 1.0)},
	"farm": {"name": "Farm", "cost": 25, "pop": 0, "oxy": 0, "food": 4, "power": -1, "color": Color(0.62, 1.0, 0.54)},
	"solar": {"name": "Solar Array", "cost": 20, "pop": 0, "oxy": 0, "food": 0, "power": 5, "color": Color(1.0, 0.88, 0.54)},
	"oxygen": {"name": "O2 Recycler", "cost": 35, "pop": 0, "oxy": 4, "food": 0, "power": -2, "color": Color(0.72, 0.94, 1.0)},
	"greenhouse": {"name": "Greenhouse", "cost": 50, "pop": 0, "oxy": 1, "food": 7, "power": -2, "color": Color(0.4, 0.95, 0.6), "locked": true},
	"reactor": {"name": "Fusion Reactor", "cost": 60, "pop": 0, "oxy": 0, "food": 0, "power": 12, "color": Color(1.0, 0.6, 0.9), "locked": true},
	"shield": {"name": "Shield Gen", "cost": 55, "pop": 0, "oxy": 0, "food": 0, "power": -3, "color": Color(0.7, 0.7, 1.0), "locked": true},
	"drill": {"name": "Deep Drill", "cost": 45, "pop": 0, "oxy": 0, "food": 0, "power": -2, "color": Color(0.9, 0.7, 0.5), "locked": true},
}

const BUILD_ORDER = ["habitat", "farm", "solar", "oxygen", "greenhouse", "reactor", "shield", "drill"]

var state = "title"
var scenario = ""
var rng = RandomNumberGenerator.new()
var time = 0.0
var day = 1
var day_timer = 0.0
var materials = 80
var oxygen = 20.0
var food = 20.0
var power = 20.0
var population = 3
var max_pop = 3
var morale = 70.0
var research = 0
var research_progress = 0.0
var colony_rating = 0
var selected_build = "habitat"
var grid = []
var colonists = []
var meteors = []
var particles = []
var message = ""
var message_timer = 0.0
var game_over = false
var win = false
var hover_cell = Vector2i(-1, -1)
var buttons = []
var build_buttons = []
var lander_pos = Vector2(640, 470)
var shake = 0.0
var flash = 0.0
var meteor_timer = 12.0
var total_built = 0
var total_meteors = 0
var font = null

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_init_grid()
	if scenario == "colony":
		_start_colony()
	elif scenario == "crisis":
		_start_colony()
		meteor_timer = 2.0
		materials = 120
	elif scenario == "victory":
		_start_colony()
		population = 12
		max_pop = 12
		materials = 200
		research = 4
		day = 20
		state = "result"
		win = true
	else:
		state = "title"

func _init_grid():
	grid = []
	for y in range(GRID_ROWS):
		var row = []
		for x in range(GRID_COLS):
			row.append("")
		grid.append(row)

func _start_colony():
	state = "play"
	grid[2][3] = "lander"
	grid[2][4] = "habitat"
	grid[1][3] = "solar"
	grid[3][3] = "farm"
	grid[2][2] = "oxygen"
	population = 3
	max_pop = 3
	materials = 80
	oxygen = 20.0
	food = 20.0
	power = 20.0
	day = 1
	day_timer = 0.0
	_spawn_colonists()
	message = "Colony established. Build modules to survive."
	message_timer = 4.0

func _spawn_colonists():
	colonists = []
	for i in range(population):
		var c = {
			"pos": lander_pos + Vector2(rng.randf_range(-40, 40), rng.randf_range(-20, 20)),
			"target": lander_pos,
			"job": ["miner", "farmer", "engineer"][i % 3],
			"morale": 70.0,
			"phase": rng.randf() * TAU,
		}
		colonists.append(c)

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
	if shake > 0:
		shake = max(0, shake - delta * 3)
	if flash > 0:
		flash = max(0, flash - delta * 2)
	if state == "play" and not game_over:
		_update_play(delta)
	_update_particles(delta)
	queue_redraw()

func _update_play(delta):
	day_timer += delta
	if day_timer >= 8.0:
		day_timer = 0
		day += 1
		_tick_day()
	meteor_timer -= delta
	if meteor_timer <= 0:
		meteor_timer = rng.randf_range(10, 18)
		_spawn_meteor()
	for c in colonists:
		var to_t = c.target - c.pos
		if to_t.length() > 4:
			c.pos += to_t.normalized() * 60 * delta
		else:
			if rng.randf() < 0.01:
				c.target = lander_pos + Vector2(rng.randf_range(-120, 120), rng.randf_range(-60, 60))
		c.phase += delta * 3
	for m in meteors:
		m.pos += m.vel * delta
		m.life -= delta
		if m.life <= 0 and not m.hit:
			m.hit = true
			_meteor_impact(m.pos)
	meteors = meteors.filter(func(m): return m.life > 0 or not m.hit)
	research_progress += delta * 0.5
	if research_progress >= 10.0:
		research_progress = 0
		research += 1
		message = "Research complete! New module unlocked."
		message_timer = 3.0
		_unlock_next()

func _unlock_next():
	for k in BUILD_ORDER:
		if MODULE_DEFS[k].get("locked", false):
			MODULE_DEFS[k]["locked"] = false
			return

func _tick_day():
	var oxy_rate = 0.0
	var food_rate = 0.0
	var power_rate = 0.0
	var pop_cap = 0
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			var m = grid[y][x]
			if m != "" and m != "lander":
				var d = MODULE_DEFS[m]
				oxy_rate += d.oxy
				food_rate += d.food
				power_rate += d.power
				pop_cap += d.pop
	max_pop = 3 + pop_cap
	oxygen += oxy_rate - population * 0.5
	food += food_rate - population * 0.5
	power += power_rate - population * 0.3
	oxygen = clamp(oxygen, 0, 100)
	food = clamp(food, 0, 100)
	power = clamp(power, 0, 100)
	materials += 5 + population * 2
	if oxygen <= 0 or food <= 0 or power <= 0:
		population -= 1
		morale -= 10
		shake = 1.0
		flash = 1.0
		message = "CRITICAL: Resource depleted! A colonist has died."
		message_timer = 4.0
		if population <= 0:
			_end_game(false)
	if population < max_pop and materials >= 20 and oxygen > 10 and food > 10:
		population += 1
		materials -= 20
		_spawn_colonists()
		message = "New colonist arrived!"
		message_timer = 2.0
	if population >= 12:
		_end_game(true)
	colony_rating = int(population * 10 + day * 2 + research * 5 + morale * 0.5)

func _end_game(w):
	game_over = true
	win = w
	state = "result"

func _spawn_meteor():
	var target = Vector2(rng.randf_range(GRID_ORIGIN.x, GRID_ORIGIN.x + GRID_COLS * CELL), rng.randf_range(GRID_ORIGIN.y, GRID_ORIGIN.y + GRID_ROWS * CELL))
	var start = target + Vector2(rng.randf_range(-400, 400), -500)
	meteors.append({"pos": start, "vel": (target - start).normalized() * 400, "life": 1.5, "hit": false, "target": target})
	total_meteors += 1

func _meteor_impact(pos):
	shake = 1.0
	flash = 0.8
	for i in range(12):
		particles.append({"pos": pos, "vel": Vector2(rng.randf_range(-200, 200), rng.randf_range(-200, 200)), "life": 0.8, "color": Color(1, 0.6, 0.2)})
	var cell = _world_to_cell(pos)
	if cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS:
		var m = grid[cell.y][cell.x]
		if m != "" and m != "lander":
			grid[cell.y][cell.x] = ""
			message = "Meteor destroyed a %s!" % MODULE_DEFS[m].name
			message_timer = 3.0
			morale -= 5

func _update_particles(delta):
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.95
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _world_to_cell(pos):
	var local = pos - GRID_ORIGIN
	return Vector2i(int(local.x / CELL), int(local.y / CELL))

func _cell_to_world(cell):
	return GRID_ORIGIN + Vector2(cell.x * CELL + CELL * 0.5, cell.y * CELL + CELL * 0.5)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "play":
				state = "title"
			elif state == "result":
				state = "title"
		elif event.keycode == KEY_SPACE:
			if state == "title":
				_start_colony()
			elif state == "result":
				state = "title"
		elif event.keycode >= KEY_1 and event.keycode <= KEY_8:
			var idx = event.keycode - KEY_1
			if idx < BUILD_ORDER.size():
				selected_build = BUILD_ORDER[idx]
	if event is InputEventMouseMotion:
		hover_cell = _world_to_cell(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_click(pos):
	if state == "title":
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_colony()
		return
	if state == "result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "title"
		return
	if state == "play":
		for b in build_buttons:
			if b.rect.has_point(pos):
				selected_build = b.id
				return
		var cell = _world_to_cell(pos)
		if cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS:
			_try_build(cell)

func _try_build(cell):
	if grid[cell.y][cell.x] != "":
		message = "Cell occupied."
		message_timer = 1.5
		return
	var d = MODULE_DEFS[selected_build]
	if d.get("locked", false):
		message = "Module locked. Research more."
		message_timer = 2.0
		return
	if materials < d.cost:
		message = "Not enough materials (%d needed)." % d.cost
		message_timer = 2.0
		return
	materials -= d.cost
	grid[cell.y][cell.x] = selected_build
	total_built += 1
	message = "Built %s!" % d.name
	message_timer = 2.0
	for i in range(8):
		particles.append({"pos": _cell_to_world(cell), "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-100, 100)), "life": 0.6, "color": d.color})

func _draw():
	var offset = Vector2.ZERO
	if shake > 0:
		offset = Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6)) * shake
	draw_set_transform(offset)
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()
	draw_set_transform(Vector2.ZERO)
	if flash > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1, 0.4, 0.2, flash * 0.3))

func _draw_title():
	draw_texture_rect(SVG_FIELD, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_title(self, time)
	var f = font
	draw_string(f, Vector2(0, 200), "SPACE COLONY", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, Color(1, 0.9, 0.6))
	draw_string(f, Vector2(0, 260), "LAST LIGHT", HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, Color(0.7, 0.9, 1.0))
	draw_string(f, Vector2(0, 340), "Build. Survive. Thrive on the void.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.8, 0.85, 0.95))
	draw_texture_rect(SVG_LANDER, Rect2(560, 360, 160, 160), false)
	RenderKit.draw_button(self, Rect2(490, 440, 300, 70), true)
	draw_string(f, Vector2(490, 485), "START COLONY", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, Color(0.1, 0.15, 0.2))
	draw_string(f, Vector2(0, 620), "SPACE to start  |  ESC to quit", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.6, 0.7, 0.8))

func _draw_play():
	draw_texture_rect(SVG_FIELD, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_facility(self, time, true)
	RenderKit.draw_grid_panel(self, GRID_ORIGIN, CELL, GRID_COLS, GRID_ROWS)
	_draw_grid()
	_draw_lander()
	_draw_colonists()
	_draw_meteors()
	_draw_particles()
	_draw_hud()
	_draw_build_bar()
	if message_timer > 0:
		_draw_message()

func _draw_grid():
	for y in range(GRID_ROWS):
		for x in range(GRID_COLS):
			var m = grid[y][x]
			var center = _cell_to_world(Vector2i(x, y))
			if m == "":
				if hover_cell == Vector2i(x, y) and state == "play":
					draw_rect(Rect2(GRID_ORIGIN + Vector2(x * CELL + 4, y * CELL + 4), Vector2(CELL - 8, CELL - 8)), Color(0.5, 0.8, 1.0, 0.15))
			elif m == "lander":
				pass
			else:
				_draw_module(center, m)

func _draw_module(center, kind):
	var d = MODULE_DEFS[kind]
	var r = Rect2(center - Vector2(38, 38), Vector2(76, 76))
	draw_rect(r, d.color.darkened(0.3))
	draw_rect(r.grow(-4), d.color)
	draw_rect(r, Color(0.1, 0.15, 0.2), false, 3)
	var f = font
	var label = d.name.substr(0, 3).to_upper()
	draw_string(f, center + Vector2(-30, 8), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 20, Color(0.1, 0.15, 0.2))
	if kind == "habitat":
		draw_circle(center + Vector2(0, -10), 12, Color(0.9, 0.95, 1.0))
	elif kind == "farm":
		draw_circle(center + Vector2(0, -8), 10, Color(1, 0.9, 0.4))
	elif kind == "solar":
		draw_rect(Rect2(center + Vector2(-16, -18), Vector2(32, 24)), Color(0.2, 0.3, 0.5))
	elif kind == "oxygen":
		draw_circle(center + Vector2(0, -8), 12, Color(0.8, 0.95, 1.0), false, 3)

func _draw_lander():
	draw_texture_rect(SVG_LANDER, Rect2(lander_pos - Vector2(60, 60), Vector2(120, 120)), false)

func _draw_colonists():
	for c in colonists:
		var bob = sin(c.phase) * 3
		draw_texture_rect(SVG_COLONIST, Rect2(c.pos + Vector2(-20, -30 + bob), Vector2(40, 54)), false)
		var f = font
		draw_string(f, c.pos + Vector2(-30, 40), c.job.substr(0, 3).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(0.8, 0.9, 1.0))

func _draw_meteors():
	for m in meteors:
		var s = 60
		draw_texture_rect(SVG_METEOR, Rect2(m.pos - Vector2(s/2, s/2), Vector2(s, s)), false)

func _draw_particles():
	for p in particles:
		var a = clamp(p.life / 0.8, 0, 1)
		draw_circle(p.pos, 6 * a, Color(p.color.r, p.color.g, p.color.b, a))

func _draw_hud():
	RenderKit.draw_top_bar(self)
	var f = font
	draw_string(f, Vector2(30, 44), "DAY %d" % day, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(1, 0.9, 0.6))
	draw_string(f, Vector2(200, 44), "POP %d/%d" % [population, max_pop], HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(0.7, 0.9, 1.0))
	draw_string(f, Vector2(400, 44), "MAT %d" % materials, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(0.9, 0.8, 0.6))
	draw_string(f, Vector2(600, 44), "RES %d" % research, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(0.8, 0.7, 1.0))
	draw_string(f, Vector2(800, 44), "RATING %d" % colony_rating, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color(1, 0.8, 0.5))
	RenderKit.draw_meter(self, Rect2(30, 70, 240, 24), oxygen / 100.0, oxygen < 20)
	draw_string(f, Vector2(40, 88), "O2 %d" % int(oxygen), HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.1, 0.15, 0.2))
	RenderKit.draw_meter(self, Rect2(290, 70, 240, 24), food / 100.0, food < 20)
	draw_string(f, Vector2(300, 88), "FOOD %d" % int(food), HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.1, 0.15, 0.2))
	RenderKit.draw_meter(self, Rect2(550, 70, 240, 24), power / 100.0, power < 20)
	draw_string(f, Vector2(560, 88), "POWER %d" % int(power), HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.1, 0.15, 0.2))
	RenderKit.draw_meter(self, Rect2(810, 70, 240, 24), morale / 100.0, morale < 30)
	draw_string(f, Vector2(820, 88), "MORALE %d" % int(morale), HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.1, 0.15, 0.2))

func _draw_build_bar():
	build_buttons = []
	var f = font
	var start_x = 160
	var y = 640
	for i in range(BUILD_ORDER.size()):
		var k = BUILD_ORDER[i]
		var d = MODULE_DEFS[k]
		var x = start_x + i * 120
		var r = Rect2(x, y, 110, 60)
		build_buttons.append({"rect": r, "id": k})
		var active = selected_build == k and not d.get("locked", false)
		RenderKit.draw_button(self, r, active)
		var col = Color(0.1, 0.15, 0.2) if not d.get("locked", false) else Color(0.4, 0.4, 0.4)
		draw_string(f, Vector2(x, y + 24), d.name.substr(0, 8), HORIZONTAL_ALIGNMENT_CENTER, 110, 16, col)
		draw_string(f, Vector2(x, y + 46), "%d mat" % d.cost, HORIZONTAL_ALIGNMENT_CENTER, 110, 16, col)
		if d.get("locked", false):
			draw_rect(r, Color(0, 0, 0, 0.4))
			draw_string(f, Vector2(x, y + 36), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, 110, 18, Color(1, 0.5, 0.4))

func _draw_message():
	var f = font
	var w = 600
	var x = 640 - w / 2
	RenderKit.draw_panel(self, Rect2(x, 130, w, 50))
	draw_string(f, Vector2(x, 162), message, HORIZONTAL_ALIGNMENT_CENTER, w, 22, Color(1, 0.95, 0.8))

func _draw_result():
	RenderKit.draw_result_backdrop(self, time)
	var f = font
	var title = "COLONY THRIVING" if win else "COLONY LOST"
	var col = Color(0.6, 1.0, 0.6) if win else Color(1.0, 0.5, 0.4)
	draw_string(f, Vector2(0, 160), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, col)
	RenderKit.draw_panel(self, Rect2(340, 220, 600, 300))
	draw_string(f, Vector2(360, 270), "Days Survived: %d" % day, HORIZONTAL_ALIGNMENT_LEFT, 560, 28, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(360, 320), "Final Population: %d" % population, HORIZONTAL_ALIGNMENT_LEFT, 560, 28, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(360, 370), "Modules Built: %d" % total_built, HORIZONTAL_ALIGNMENT_LEFT, 560, 28, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(360, 420), "Meteors Survived: %d" % total_meteors, HORIZONTAL_ALIGNMENT_LEFT, 560, 28, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(360, 470), "Colony Rating: %d" % colony_rating, HORIZONTAL_ALIGNMENT_LEFT, 560, 28, Color(1, 0.85, 0.5))
	RenderKit.draw_button(self, Rect2(490, 560, 300, 70), true)
	draw_string(f, Vector2(490, 605), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(0.1, 0.15, 0.2))