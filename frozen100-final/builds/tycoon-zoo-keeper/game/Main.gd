extends Node2D

const TITLE_ART = preload("res://assets/authored/title_zoo.svg")
const LION_ART = preload("res://assets/authored/animal_lion.svg")
const PENGUIN_ART = preload("res://assets/authored/animal_penguin.svg")
const PARROT_ART = preload("res://assets/authored/animal_parrot.svg")
const VISITOR_ART = preload("res://assets/authored/visitor.svg")
const KEEPER_ART = preload("res://assets/authored/keeper.svg")

const FONT_SIZE = 24
const TITLE_SIZE = 56
const HUD_SIZE = 26

const BIOMES = ["savanna", "arctic", "jungle", "aquatic"]
const BIOME_COLORS = {
	"savanna": Color(0.85, 0.72, 0.35),
	"arctic": Color(0.72, 0.88, 0.96),
	"jungle": Color(0.35, 0.68, 0.32),
	"aquatic": Color(0.32, 0.62, 0.85),
}

const SPECIES = [
	{"id": "lion", "name": "Lion", "biome": "savanna", "cost": 400, "pop": 5, "art": "lion", "endangered": false},
	{"id": "penguin", "name": "Penguin", "biome": "arctic", "cost": 300, "pop": 4, "art": "penguin", "endangered": false},
	{"id": "parrot", "name": "Macaw", "biome": "jungle", "cost": 350, "pop": 4, "art": "parrot", "endangered": true},
	{"id": "otter", "name": "Otter", "biome": "aquatic", "cost": 450, "pop": 5, "art": "lion", "endangered": true},
]

const GRID_W = 10
const GRID_H = 6
const CELL = 96
const GRID_ORIGIN = Vector2(40, 150)

var state = "title"
var money = 2000
var visitors = 0
var welfare = 70
var conservation = 0
var season = 1
var season_timer = 0.0
var season_length = 45.0
var selected_tool = "path"
var selected_biome = "savanna"
var selected_species = 0
var grid = []
var animals = []
var paths = []
var amenities = []
var staff = []
var visitors_list = []
var message = ""
var message_timer = 0.0
var t = 0.0
var rng = RandomNumberGenerator.new()
var hover_cell = Vector2i(-1, -1)
var catalog_open = false
var staff_open = false
var last_income = 0
var last_spend = 0
var breeding_events = 0
var total_visitors = 0
var season_log = []

func _ready():
	rng.seed = 12345
	_init_grid()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			_load_scenario(args[i + 1])
	set_process(true)

func _init_grid():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append({"type": "empty", "biome": "", "animal": null, "quality": 0})
		grid.append(row)

func _load_scenario(id):
	if id == "play":
		state = "play"
		money = 3000
		grid[2][3]["type"] = "enclosure"
		grid[2][3]["biome"] = "savanna"
		grid[2][3]["quality"] = 80
		animals.append({"species": 0, "x": 3, "y": 2, "happiness": 90, "age": 0, "baby": false})
		grid[2][3]["animal"] = animals.size() - 1
		grid[3][5]["type"] = "enclosure"
		grid[3][5]["biome"] = "arctic"
		grid[3][5]["quality"] = 75
		animals.append({"species": 1, "x": 5, "y": 3, "happiness": 85, "age": 0, "baby": false})
		grid[3][5]["animal"] = animals.size() - 1
		paths.append(Vector2i(4, 4))
		paths.append(Vector2i(5, 4))
		paths.append(Vector2i(6, 4))
		staff.append({"type": "keeper", "x": 4, "y": 4})
		for i in range(8):
			visitors_list.append({"x": 0.0, "y": 4.0, "target": rng.randi_range(0, animals.size() - 1), "happiness": 80.0, "timer": 0.0})
	elif id == "result":
		state = "result"
		money = 4500
		visitors = 42
		welfare = 82
		conservation = 35
		season = 2
		breeding_events = 3
		total_visitors = 120
		season_log = ["Lion enclosure built", "Penguin pair bred", "Macaw habitat upgraded"]
	elif id == "catalog":
		state = "play"
		catalog_open = true
		money = 3000

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if state == "play":
		_update_play(delta)

func _update_play(delta):
	season_timer += delta
	if season_timer >= season_length:
		_end_season()
		return
	# Visitors
	for v in visitors_list:
		v["timer"] += delta
		if v["timer"] > 3.0:
			v["timer"] = 0.0
			if animals.size() > 0:
				v["target"] = rng.randi_range(0, animals.size() - 1)
		if animals.size() > 0:
			var a = animals[v["target"]]
			var dx = a["x"] - v["x"]
			var dy = a["y"] - v["y"]
			var dist = sqrt(dx * dx + dy * dy)
			if dist > 0.5:
				v["x"] += dx / dist * delta * 1.5
				v["y"] += dy / dist * delta * 1.5
			else:
				v["happiness"] = min(100.0, v["happiness"] + delta * 2.0)
	# Income
	var income = 0.0
	for v in visitors_list:
		income += v["happiness"] * 0.02 * delta
	money += int(income)
	last_income = int(income)
	# Animal happiness
	for a in animals:
		var sp = SPECIES[a["species"]]
		var cell = grid[a["y"]][a["x"]]
		if cell["biome"] == sp["biome"]:
			a["happiness"] = min(100.0, a["happiness"] + delta * 1.5)
		else:
			a["happiness"] = max(0.0, a["happiness"] - delta * 3.0)
		a["age"] += delta
	# Breeding
	for a in animals:
		if a["happiness"] > 85 and a["age"] > 10 and not a["baby"]:
			for b in animals:
				if b != a and b["species"] == a["species"] and b["happiness"] > 85 and b["age"] > 10 and not b["baby"]:
					if rng.randf() < delta * 0.05:
						_breed(a, b)
						break
	# Welfare
	var total_h = 0.0
	for a in animals:
		total_h += a["happiness"]
	if animals.size() > 0:
		welfare = int(total_h / animals.size())
	# Visitor count
	visitors = visitors_list.size()
	total_visitors += int(visitors * delta * 0.1)

func _breed(a, b):
	var baby = {"species": a["species"], "x": a["x"], "y": a["y"], "happiness": 100.0, "age": 0, "baby": true}
	animals.append(baby)
	breeding_events += 1
	conservation += 5
	_show_message("Baby %s born! +5 conservation" % SPECIES[a["species"]]["name"])

func _end_season():
	state = "result"
	season_log = []
	season_log.append("Season %d complete" % season)
	season_log.append("Money: $%d" % money)
	season_log.append("Welfare: %d%%" % welfare)
	season_log.append("Conservation: %d" % conservation)
	season_log.append("Breedings: %d" % breeding_events)

func _show_message(msg):
	message = msg
	message_timer = 3.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		_handle_click(event.position, event.button_index)
	elif event is InputEventMouseMotion:
		hover_cell = _screen_to_cell(event.position)

func _handle_key(key):
	if state == "title":
		if key == KEY_ENTER or key == KEY_SPACE:
			state = "play"
			_show_message("Welcome to Meadowgate Park!")
	elif state == "result":
		if key == KEY_ENTER or key == KEY_SPACE:
			season += 1
			season_timer = 0.0
			state = "play"
			_show_message("Season %d begins!" % season)
	elif state == "play":
		if key == KEY_1:
			selected_tool = "path"
		elif key == KEY_2:
			selected_tool = "enclosure"
		elif key == KEY_3:
			selected_tool = "amenity"
		elif key == KEY_4:
			selected_tool = "staff"
		elif key == KEY_C:
			catalog_open = not catalog_open
			staff_open = false
		elif key == KEY_B:
			selected_biome = BIOMES[(BIOMES.find(selected_biome) + 1) % BIOMES.size()]
			_show_message("Biome: %s" % selected_biome)
		elif key == KEY_ESCAPE:
			catalog_open = false
			staff_open = false
		elif key == KEY_UP and catalog_open:
			selected_species = max(0, selected_species - 1)
		elif key == KEY_DOWN and catalog_open:
			selected_species = min(SPECIES.size() - 1, selected_species + 1)
		elif key == KEY_ENTER and catalog_open:
			_buy_animal(selected_species)

func _handle_click(pos, button):
	if state == "title":
		state = "play"
		_show_message("Welcome to Meadowgate Park!")
		return
	if state == "result":
		season += 1
		season_timer = 0.0
		state = "play"
		_show_message("Season %d begins!" % season)
		return
	if state != "play":
		return
	# Toolbar buttons
	var toolbar_y = 660
	if pos.y > toolbar_y:
		var idx = int((pos.x - 40) / 140)
		if idx == 0:
			selected_tool = "path"
		elif idx == 1:
			selected_tool = "enclosure"
		elif idx == 2:
			selected_tool = "amenity"
		elif idx == 3:
			selected_tool = "staff"
		elif idx == 4:
			catalog_open = not catalog_open
			staff_open = false
		return
	# Catalog
	if catalog_open:
		if pos.x > 900 and pos.y > 150 and pos.y < 600:
			var idx = int((pos.y - 160) / 100)
			if idx >= 0 and idx < SPECIES.size():
				selected_species = idx
				_buy_animal(idx)
			return
	# Grid
	var cell = _screen_to_cell(pos)
	if cell.x >= 0 and cell.x < GRID_W and cell.y >= 0 and cell.y < GRID_H:
		_place_at(cell)

func _place_at(cell):
	var c = grid[cell.y][cell.x]
	if selected_tool == "path":
		if c["type"] == "empty":
			c["type"] = "path"
			paths.append(cell)
			_show_message("Path built")
	elif selected_tool == "enclosure":
		if c["type"] == "empty":
			if money >= 200:
				money -= 200
				c["type"] = "enclosure"
				c["biome"] = selected_biome
				c["quality"] = 60
				_show_message("%s enclosure built (-$200)" % selected_biome)
			else:
				_show_message("Not enough money!")
	elif selected_tool == "amenity":
		if c["type"] == "empty":
			if money >= 150:
				money -= 150
				c["type"] = "amenity"
				amenities.append(cell)
				_show_message("Food stall built (-$150)")
			else:
				_show_message("Not enough money!")
	elif selected_tool == "staff":
		if money >= 100:
			money -= 100
			staff.append({"type": "keeper", "x": cell.x, "y": cell.y})
			_show_message("Keeper hired (-$100)")
		else:
			_show_message("Not enough money!")

func _buy_animal(idx):
	var sp = SPECIES[idx]
	if money < sp["cost"]:
		_show_message("Not enough money for %s!" % sp["name"])
		return
	# Find matching enclosure
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = grid[y][x]
			if c["type"] == "enclosure" and c["biome"] == sp["biome"] and c["animal"] == null:
				money -= sp["cost"]
				animals.append({"species": idx, "x": x, "y": y, "happiness": 80.0, "age": 0, "baby": false})
				c["animal"] = animals.size() - 1
				_show_message("%s placed in %s enclosure!" % [sp["name"], sp["biome"]])
				catalog_open = false
				return
	_show_message("No empty %s enclosure!" % sp["biome"])

func _screen_to_cell(pos):
	var x = int((pos.x - GRID_ORIGIN.x) / CELL)
	var y = int((pos.y - GRID_ORIGIN.y) / CELL)
	return Vector2i(x, y)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(TITLE_ART, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.15))
	draw_string(font, Vector2(640, 200), "ZOO KEEPER", HORIZONTAL_ALIGNMENT_CENTER, 600, TITLE_SIZE, Color(1, 1, 1))
	draw_string(font, Vector2(640, 260), "Meadowgate Park", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(1, 1, 0.9))
	draw_rect(Rect2(440, 400, 400, 80), Color(0.2, 0.5, 0.2, 0.9))
	draw_rect(Rect2(440, 400, 400, 80), Color(1, 1, 1), false, 4)
	draw_string(font, Vector2(640, 450), "PRESS ENTER TO START", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 1, 1))
	draw_string(font, Vector2(640, 560), "Build enclosures, care for animals, breed endangered species", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color(1, 1, 1, 0.9))

func _draw_play(font):
	# Background
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.55, 0.75, 0.45))
	# Grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = grid[y][x]
			var rect = Rect2(GRID_ORIGIN.x + x * CELL, GRID_ORIGIN.y + y * CELL, CELL - 2, CELL - 2)
			var col = Color(0.62, 0.82, 0.52)
			if c["type"] == "path":
				col = Color(0.78, 0.72, 0.58)
			elif c["type"] == "enclosure":
				col = BIOME_COLORS.get(c["biome"], Color(0.5, 0.7, 0.5))
			elif c["type"] == "amenity":
				col = Color(0.9, 0.6, 0.3)
			draw_rect(rect, col)
			draw_rect(rect, Color(0.3, 0.4, 0.3), false, 2)
			if c["type"] == "enclosure" and c["animal"] != null:
				var a = animals[c["animal"]]
				var sp = SPECIES[a["species"]]
				var art = _get_art(sp["art"])
				var center = rect.position + rect.size * 0.5
				draw_texture_rect(art, Rect2(center.x - 32, center.y - 32, 64, 64), false)
				# Mood indicator
				var mood_col = Color(0.2, 0.8, 0.2) if a["happiness"] > 60 else Color(0.9, 0.7, 0.1) if a["happiness"] > 30 else Color(0.9, 0.2, 0.2)
				draw_circle(center + Vector2(28, -28), 10, mood_col)
				if a["baby"]:
					draw_circle(center + Vector2(-28, -28), 8, Color(1, 0.8, 0.9))
	# Hover
	if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
		var hr = Rect2(GRID_ORIGIN.x + hover_cell.x * CELL, GRID_ORIGIN.y + hover_cell.y * CELL, CELL - 2, CELL - 2)
		draw_rect(hr, Color(1, 1, 1, 0.3))
		draw_rect(hr, Color(1, 1, 1), false, 3)
	# Visitors
	for v in visitors_list:
		var vpos = GRID_ORIGIN + Vector2(v["x"] * CELL + CELL * 0.5, v["y"] * CELL + CELL * 0.5)
		draw_texture_rect(VISITOR_ART, Rect2(vpos.x - 16, vpos.y - 24, 32, 42), false)
	# Staff
	for s in staff:
		var spos = GRID_ORIGIN + Vector2(s["x"] * CELL + CELL * 0.5, s["y"] * CELL + CELL * 0.5)
		draw_texture_rect(KEEPER_ART, Rect2(spos.x - 16, spos.y - 24, 32, 42), false)
	# HUD
	_draw_hud(font)
	# Toolbar
	_draw_toolbar(font)
	# Catalog
	if catalog_open:
		_draw_catalog(font)
	# Message
	if message_timer > 0:
		draw_rect(Rect2(340, 100, 600, 50), Color(0.1, 0.2, 0.1, 0.85))
		draw_rect(Rect2(340, 100, 600, 50), Color(1, 1, 1), false, 2)
		draw_string(font, Vector2(640, 132), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1, 1, 1))

func _draw_hud(font):
	draw_rect(Rect2(0, 0, 1280, 130), Color(0.15, 0.25, 0.15, 0.92))
	draw_rect(Rect2(0, 128, 1280, 4), Color(0.9, 0.8, 0.4))
	draw_string(font, Vector2(30, 40), "MEADOWGATE PARK", HORIZONTAL_ALIGNMENT_LEFT, 400, 30, Color(1, 1, 0.8))
	draw_string(font, Vector2(30, 80), "Season %d" % season, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.9, 0.9, 0.9))
	# Money
	draw_string(font, Vector2(400, 45), "$%d" % money, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, Color(0.5, 1, 0.5))
	draw_string(font, Vector2(400, 80), "Income: +$%d/s" % last_income, HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.7, 0.9, 0.7))
	# Visitors
	draw_string(font, Vector2(620, 45), "Visitors: %d" % visitors, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, Color(0.8, 0.9, 1))
	# Welfare
	draw_string(font, Vector2(620, 80), "Welfare: %d%%" % welfare, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.9, 0.9, 0.7))
	draw_rect(Rect2(620, 90, 160, 12), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(620, 90, 160 * welfare / 100.0, 12), Color(0.3, 0.9, 0.3) if welfare > 60 else Color(0.9, 0.7, 0.2))
	# Conservation
	draw_string(font, Vector2(860, 45), "Conservation: %d" % conservation, HORIZONTAL_ALIGNMENT_LEFT, 250, 24, Color(0.6, 1, 0.8))
	draw_string(font, Vector2(860, 80), "Breedings: %d" % breeding_events, HORIZONTAL_ALIGNMENT_LEFT, 200, 20, Color(0.7, 0.9, 0.8))
	# Season timer
	var ratio = season_timer / season_length
	draw_rect(Rect2(1080, 30, 170, 20), Color(0.3, 0.3, 0.3))
	draw_rect(Rect2(1080, 30, 170 * ratio, 20), Color(0.9, 0.7, 0.2))
	draw_string(font, Vector2(1080, 80), "Season ends in %ds" % int(season_length - season_timer), HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.9, 0.9, 0.9))

func _draw_toolbar(font):
	draw_rect(Rect2(0, 650, 1280, 70), Color(0.15, 0.25, 0.15, 0.95))
	draw_rect(Rect2(0, 650, 1280, 4), Color(0.9, 0.8, 0.4))
	var tools = [["1 Path", "path"], ["2 Enclosure", "enclosure"], ["3 Amenity", "amenity"], ["4 Staff", "staff"], ["C Catalog", "catalog"]]
	for i in range(tools.size()):
		var x = 40 + i * 140
		var active = (selected_tool == tools[i][1]) or (tools[i][1] == "catalog" and catalog_open)
		var col = Color(0.3, 0.5, 0.3) if active else Color(0.2, 0.3, 0.2)
		draw_rect(Rect2(x, 660, 130, 50), col)
		draw_rect(Rect2(x, 660, 130, 50), Color(0.9, 0.8, 0.4) if active else Color(0.5, 0.6, 0.5), false, 2)
		draw_string(font, Vector2(x + 65, 692), tools[i][0], HORIZONTAL_ALIGNMENT_CENTER, 130, 20, Color(1, 1, 1))
	# Biome indicator
	draw_string(font, Vector2(780, 692), "Biome [B]: %s" % selected_biome, HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(1, 1, 0.8))
	draw_rect(Rect2(1060, 665, 40, 40), BIOME_COLORS.get(selected_biome, Color.WHITE))
	draw_rect(Rect2(1060, 665, 40, 40), Color(1, 1, 1), false, 2)

func _draw_catalog(font):
	draw_rect(Rect2(900, 140, 360, 500), Color(0.1, 0.2, 0.1, 0.95))
	draw_rect(Rect2(900, 140, 360, 500), Color(0.9, 0.8, 0.4), false, 3)
	draw_string(font, Vector2(1080, 180), "ANIMAL CATALOG", HORIZONTAL_ALIGNMENT_CENTER, 360, 26, Color(1, 1, 0.8))
	for i in range(SPECIES.size()):
		var sp = SPECIES[i]
		var y = 200 + i * 100
		var sel = (i == selected_species)
		draw_rect(Rect2(910, y, 340, 90), Color(0.2, 0.35, 0.2) if sel else Color(0.15, 0.25, 0.15))
		draw_rect(Rect2(910, y, 340, 90), Color(0.9, 0.8, 0.4) if sel else Color(0.4, 0.5, 0.4), false, 2)
		var art = _get_art(sp["art"])
		draw_texture_rect(art, Rect2(920, y + 10, 70, 70), false)
		draw_string(font, Vector2(1000, y + 30), sp["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(1, 1, 1))
		draw_string(font, Vector2(1000, y + 55), "$%d | %s" % [sp["cost"], sp["biome"]], HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(0.8, 0.9, 0.8))
		if sp["endangered"]:
			draw_string(font, Vector2(1000, y + 78), "ENDANGERED", HORIZONTAL_ALIGNMENT_LEFT, 200, 16, Color(1, 0.6, 0.6))
	draw_string(font, Vector2(1080, 620), "Click to buy | ESC to close", HORIZONTAL_ALIGNMENT_CENTER, 360, 18, Color(0.7, 0.8, 0.7))

func _draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.12, 0.2, 0.12))
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.9, 0.8, 0.4), false, 6)
	draw_string(font, Vector2(640, 100), "SEASON %d REPORT" % season, HORIZONTAL_ALIGNMENT_CENTER, 800, 48, Color(1, 1, 0.8))
	draw_rect(Rect2(240, 140, 800, 400), Color(0.18, 0.3, 0.18))
	draw_rect(Rect2(240, 140, 800, 400), Color(0.9, 0.8, 0.4), false, 3)
	var stats = [
		["Money", "$%d" % money],
		["Visitors", "%d" % visitors],
		["Animal Welfare", "%d%%" % welfare],
		["Conservation Points", "%d" % conservation],
		["Breeding Events", "%d" % breeding_events],
		["Total Visitors", "%d" % total_visitors],
	]
	for i in range(stats.size()):
		var y = 190 + i * 55
		draw_string(font, Vector2(300, y), stats[i][0], HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(0.8, 0.9, 0.8))
		draw_string(font, Vector2(700, y), stats[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 300, 26, Color(1, 1, 0.8))
	draw_rect(Rect2(440, 580, 400, 70), Color(0.2, 0.5, 0.2))
	draw_rect(Rect2(440, 580, 400, 70), Color(1, 1, 1), false, 3)
	draw_string(font, Vector2(640, 625), "PRESS ENTER FOR NEXT SEASON", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 1, 1))

func _get_art(name):
	match name:
		"lion": return LION_ART
		"penguin": return PENGUIN_ART
		"parrot": return PARROT_ART
		_: return LION_ART