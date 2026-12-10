extends Node2D

const BG = preload("res://assets/authored/garden_bg.svg")
const PLANTS = preload("res://assets/authored/plant_sprites.svg")
const CREATURES = preload("res://assets/authored/creatures.svg")
const UI_FRAME = preload("res://assets/authored/ui_frame.svg")

const GRID_W = 5
const GRID_H = 3
const CELL = 150
const GRID_ORIGIN = Vector2(280, 300)

const PLANT_TYPES = ["Tomato", "Wildflower", "Herb", "Berry"]
const PLANT_COLORS = [Color("#e85a3a"), Color("#f0c040"), Color("#5aa85a"), Color("#8a5ac0")]
const PLANT_COST = [2, 1, 1, 3]
const PLANT_WATER = [2, 1, 1, 2]

const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_TINT = [Color("#bfe3c9"), Color("#f6e7b8"), Color("#e8b878"), Color("#c8d8e8")]

var state = "title"
var turn = 1
var max_turns = 12
var water = 8
var max_water = 8
var seeds = 6
var biodiversity = 0
var target_biodiversity = 18
var selected_tool = 0
var selected_cell = -1
var grid = []
var weather = "Calm"
var season_idx = 0
var message = ""
var message_timer = 0.0
var time = 0.0
var rng = RandomNumberGenerator.new()
var hover_cell = -1
var result_win = false
var result_reason = ""
var pollinator_trail = []
var pest_cells = []
var anim_scale = {}

func _ready():
	rng.seed = 12345
	_init_grid()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			_load_scenario(args[i + 1])

func _init_grid():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append({"plant": -1, "growth": 0, "water": 3, "pest": false})
		grid.append(row)

func _load_scenario(id):
	if id == "garden":
		state = "play"
		water = 8
		seeds = 6
		turn = 1
		message = "Restore the garden. Plant, water, and grow biodiversity."
	elif id == "near_victory":
		state = "play"
		water = 6
		seeds = 4
		turn = 9
		biodiversity = 15
		grid[0][0] = {"plant": 0, "growth": 3, "water": 2, "pest": false}
		grid[0][1] = {"plant": 1, "growth": 3, "water": 2, "pest": false}
		grid[1][0] = {"plant": 2, "growth": 3, "water": 2, "pest": false}
		grid[1][1] = {"plant": 3, "growth": 2, "water": 2, "pest": false}
		grid[2][2] = {"plant": 1, "growth": 3, "water": 2, "pest": false}
		message = "One more bloom to reach the festival!"

func _process(delta):
	time += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	for k in anim_scale.keys():
		anim_scale[k] = max(1.0, anim_scale[k] - delta * 3.0)
	queue_redraw()

func _input(event):
	if state == "title":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			state = "play"
			message = "Click a plot, then choose a seed (1-4) or water (W)."
			message_timer = 4.0
		return
	if state == "result":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_reset_game()
		return
	if state == "play":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(event.position)
		elif event is InputEventKey and event.pressed and not event.echo:
			_handle_key(event)

func _handle_click(pos):
	var cell = _cell_at(pos)
	if cell.x >= 0:
		selected_cell = cell.y * GRID_W + cell.x
		return
	if pos.y > 620:
		if pos.x < 200:
			selected_tool = 0
		elif pos.x < 340:
			selected_tool = 1
		elif pos.x < 480:
			selected_tool = 2
		elif pos.x < 620:
			selected_tool = 3
		elif pos.x < 760:
			selected_tool = 4
		elif pos.x < 900:
			selected_tool = 5
		elif pos.x > 1000:
			_end_turn()

func _handle_key(event):
	var k = event.keycode
	if k >= KEY_1 and k <= KEY_4:
		selected_tool = k - KEY_1
	elif k == KEY_W:
		selected_tool = 4
	elif k == KEY_SPACE:
		_end_turn()
	elif k == KEY_ESCAPE:
		state = "title"

func _cell_at(pos):
	var local = pos - GRID_ORIGIN
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx >= GRID_W or cy >= GRID_H:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)

func _end_turn():
	if turn >= max_turns:
		_finish()
		return
	turn += 1
	season_idx = int((turn - 1) / 3) % 4
	_roll_weather()
	_grow_plants()
	_spawn_pests()
	_update_biodiversity()
	water = min(max_water, water + 2)
	seeds = min(8, seeds + 1)
	if biodiversity >= target_biodiversity:
		_finish()
		return
	if turn >= max_turns:
		_finish()

func _roll_weather():
	var r = rng.randi() % 100
	if season_idx == 0:
		weather = "Rainy" if r < 40 else "Calm"
	elif season_idx == 1:
		weather = "Drought" if r < 35 else "Calm"
	elif season_idx == 2:
		weather = "Windy" if r < 40 else "Calm"
	else:
		weather = "Frost" if r < 50 else "Calm"
	if weather == "Rainy":
		for y in range(GRID_H):
			for x in range(GRID_W):
				grid[y][x]["water"] = min(5, grid[y][x]["water"] + 1)
	elif weather == "Drought":
		for y in range(GRID_H):
			for x in range(GRID_W):
				grid[y][x]["water"] = max(0, grid[y][x]["water"] - 1)
	elif weather == "Frost":
		for y in range(GRID_H):
			for x in range(GRID_W):
				if grid[y][x]["plant"] >= 0 and grid[y][x]["growth"] < 2:
					grid[y][x]["plant"] = -1
					grid[y][x]["growth"] = 0

func _grow_plants():
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = grid[y][x]
			if c["plant"] >= 0 and c["water"] > 0:
				c["growth"] = min(3, c["growth"] + 1)
				c["water"] -= 1
				anim_scale[str(y * GRID_W + x)] = 1.4

func _spawn_pests():
	pest_cells = []
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = grid[y][x]
			if c["plant"] >= 0 and c["growth"] >= 2:
				var neighbors = 0
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nx = x + dx
						var ny = y + dy
						if nx >= 0 and nx < GRID_W and ny >= 0 and ny < GRID_H:
							if grid[ny][nx]["plant"] == c["plant"]:
								neighbors += 1
				if neighbors >= 2 and rng.randi() % 100 < 30:
					c["pest"] = true
					pest_cells.append(Vector2i(x, y))
				elif neighbors == 0:
					c["pest"] = false

func _update_biodiversity():
	var score = 0
	var types = {}
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = grid[y][x]
			if c["plant"] >= 0:
				score += c["growth"]
				types[c["plant"]] = true
				if c["pest"]:
					score -= 1
	score += types.size() * 2
	biodiversity = max(0, score)

func _finish():
	state = "result"
	result_win = biodiversity >= target_biodiversity
	if result_win:
		result_reason = "The garden blooms! Biodiversity %d reached." % biodiversity
	else:
		result_reason = "The garden needs more care. Biodiversity %d of %d." % [biodiversity, target_biodiversity]

func _reset_game():
	state = "title"
	turn = 1
	water = 8
	seeds = 6
	biodiversity = 0
	season_idx = 0
	selected_cell = -1
	selected_tool = 0
	message = ""
	_init_grid()
	pest_cells = []

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.15, 0.1, 0.35))
	draw_texture_rect(UI_FRAME, Rect2(340, 180, 600, 320), false)
	draw_string(font, Vector2(400, 260), "Garden Ecosystem Keeper", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("#3a2a1a"))
	draw_string(font, Vector2(400, 310), "Tend a living web of plants, pollinators, and pests.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#5a4a3a"))
	draw_string(font, Vector2(400, 350), "Plant seeds, water beds, and reach biodiversity goals.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#5a4a3a"))
	draw_texture_rect(PLANTS, Rect2(400, 380, 480, 120), false)
	draw_texture_rect(CREATURES, Rect2(400, 500, 480, 120), false)
	var pulse = 0.5 + 0.5 * sin(time * 3.0)
	draw_rect(Rect2(500, 560, 280, 60), Color(0.3, 0.5, 0.3, 0.6 + pulse * 0.3))
	draw_string(font, Vector2(560, 600), "Click to Begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)

func _draw_play(font):
	draw_texture_rect(BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), SEASON_TINT[season_idx] * Color(1, 1, 1, 0.15))
	_draw_hud(font)
	_draw_grid(font)
	_draw_toolbar(font)
	if message != "":
		draw_rect(Rect2(280, 660, 720, 40), Color(0.1, 0.1, 0.1, 0.7))
		draw_string(font, Vector2(300, 688), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)

func _draw_hud(font):
	draw_texture_rect(UI_FRAME, Rect2(20, 20, 1240, 100), false)
	draw_string(font, Vector2(50, 60), "Turn %d / %d" % [turn, max_turns], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#3a2a1a"))
	draw_string(font, Vector2(50, 95), "Season: %s" % SEASONS[season_idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#5a4a3a"))
	draw_string(font, Vector2(300, 60), "Weather: %s" % weather, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#3a2a1a"))
	draw_string(font, Vector2(300, 95), "Water: %d / %d" % [water, max_water], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#3a6a9a"))
	draw_string(font, Vector2(560, 60), "Seeds: %d" % seeds, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("#3a2a1a"))
	draw_string(font, Vector2(560, 95), "Biodiversity: %d / %d" % [biodiversity, target_biodiversity], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#3a7a3a"))
	var bar_w = 300
	var ratio = clamp(float(biodiversity) / float(target_biodiversity), 0.0, 1.0)
	draw_rect(Rect2(800, 50, bar_w, 30), Color(0.2, 0.2, 0.2, 0.5))
	draw_rect(Rect2(800, 50, bar_w * ratio, 30), Color("#5aa85a"))
	draw_rect(Rect2(800, 50, bar_w, 30), Color("#3a2a1a"), false, 3)
	draw_string(font, Vector2(800, 100), "Goal: %d" % target_biodiversity, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#3a2a1a"))

func _draw_grid(font):
	for y in range(GRID_H):
		for x in range(GRID_W):
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			var c = grid[y][x]
			var idx = y * GRID_W + x
			var is_sel = idx == selected_cell
			var is_hover = idx == hover_cell
			var soil_col = Color("#6a4a2a") if not is_sel else Color("#8a6a3a")
			draw_rect(Rect2(pos.x + 4, pos.y + 4, CELL - 8, CELL - 8), soil_col)
			draw_rect(Rect2(pos.x + 4, pos.y + 4, CELL - 8, CELL - 8), Color("#3a2a1a"), false, 3)
			if c["plant"] >= 0:
				var scale = anim_scale.get(str(idx), 1.0)
				var sprite_rect = Rect2(pos.x + 20, pos.y + 20, CELL - 40, CELL - 40)
				var src_rect = Rect2(c["plant"] * 128, 0, 128, 128)
				draw_texture_rect_region(PLANTS, sprite_rect, src_rect)
				if c["growth"] >= 3:
					draw_circle(pos + Vector2(CELL - 20, 20), 10, Color("#ffd76a"))
				if c["pest"]:
					draw_texture_rect_region(CREATURES, Rect2(pos.x + CELL - 50, pos.y + CELL - 50, 40, 40), Rect2(128, 0, 128, 128))
			var water_ratio = float(c["water"]) / 5.0
			draw_rect(Rect2(pos.x + 10, pos.y + CELL - 20, (CELL - 20) * water_ratio, 10), Color("#4a8ac0"))
			draw_rect(Rect2(pos.x + 10, pos.y + CELL - 20, CELL - 20, 10), Color("#2a3a4a"), false, 2)
			if is_sel:
				draw_rect(Rect2(pos.x + 2, pos.y + 2, CELL - 4, CELL - 4), Color("#ffe27a"), false, 4)

func _draw_toolbar(font):
	var tools = ["Tomato", "Wildflower", "Herb", "Berry", "Water", "End Turn"]
	var colors = [Color("#e85a3a"), Color("#f0c040"), Color("#5aa85a"), Color("#8a5ac0"), Color("#4a8ac0"), Color("#8a6a3a")]
	for i in range(6):
		var x = 40 + i * 140
		var y = 620
		var active = i == selected_tool
		draw_rect(Rect2(x, y, 130, 70), colors[i] if active else colors[i] * Color(0.7, 0.7, 0.7, 1))
		draw_rect(Rect2(x, y, 130, 70), Color("#3a2a1a"), false, 3)
		draw_string(font, Vector2(x + 10, y + 30), tools[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
		if i < 4:
			draw_string(font, Vector2(x + 10, y + 55), "Cost: %d" % PLANT_COST[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		elif i == 4:
			draw_string(font, Vector2(x + 10, y + 55), "1 water", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		else:
			draw_string(font, Vector2(x + 10, y + 55), "SPACE", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _draw_result(font):
	draw_texture_rect(BG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.1, 0.1, 0.5))
	draw_texture_rect(UI_FRAME, Rect2(340, 160, 600, 400), false)
	var title = "Garden Restored!" if result_win else "Garden Needs Care"
	var col = Color("#3a7a3a") if result_win else Color("#8a3a3a")
	draw_string(font, Vector2(400, 240), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, col)
	draw_string(font, Vector2(400, 300), result_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#3a2a1a"))
	draw_string(font, Vector2(400, 350), "Final Biodiversity: %d" % biodiversity, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#3a2a1a"))
	draw_string(font, Vector2(400, 400), "Turns: %d" % turn, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#3a2a1a"))
	draw_texture_rect(PLANTS, Rect2(400, 430, 480, 100), false)
	draw_rect(Rect2(500, 500, 280, 50), Color(0.3, 0.5, 0.3, 0.8))
	draw_string(font, Vector2(560, 535), "Click to Play Again", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
