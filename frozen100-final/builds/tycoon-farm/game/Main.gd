extends Node2D

const Farmhouse = preload("res://assets/authored/farmhouse.svg")
const SeedBag = preload("res://assets/authored/seedbag.svg")
const Coin = preload("res://assets/authored/coin.svg")
const WaterWell = preload("res://assets/authored/waterwell.svg")
const MarketStall = preload("res://assets/authored/marketstall.svg")

const GRID_W = 6
const GRID_H = 4
const TILE = 96
const GRID_ORIGIN = Vector2(300, 250)

const CROPS = [
	{"name": "Turnip", "cost": 4, "sell": 10, "days": 2, "color": Color("#e8f0c0")},
	{"name": "Carrot", "cost": 8, "sell": 22, "days": 3, "color": Color("#f2a04a")},
	{"name": "Pumpkin", "cost": 16, "sell": 48, "days": 4, "color": Color("#e07a2a")},
]

const MAX_STAMINA = 12

enum Mode { TITLE, PLAY, SLEEP, RESULT }

var mode: int = Mode.TITLE
var day: int = 1
var gold: int = 20
var stamina: int = MAX_STAMINA
var selected_seed: int = 0
var tool: String = "till"
var tiles: Array = []
var message: String = ""
var message_timer: float = 0.0
var t: float = 0.0
var hover_tile: Vector2i = Vector2i(-1, -1)
var sleep_anim: float = 0.0
var total_earned: int = 0
var harvest_count: int = 0
var result_lines: Array = []

func _ready() -> void:
	randomize()
	_init_tiles()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "day":
		mode = Mode.PLAY
	elif scenario == "mature":
		mode = Mode.PLAY
		_setup_mature()
	elif scenario == "title_flow":
		mode = Mode.TITLE
	else:
		mode = Mode.TITLE

func _init_tiles() -> void:
	tiles.clear()
	for y in range(GRID_H):
		for x in range(GRID_W):
			tiles.append({
				"state": "grass",
				"crop": -1,
				"growth": 0,
				"watered": false,
			})

func _setup_mature() -> void:
	gold = 60
	day = 4
	for i in range(tiles.size()):
		if i % 3 == 0:
			tiles[i]["state"] = "tilled"
			tiles[i]["crop"] = 0
			tiles[i]["growth"] = 2
			tiles[i]["watered"] = true
		elif i % 3 == 1:
			tiles[i]["state"] = "tilled"
			tiles[i]["crop"] = 1
			tiles[i]["growth"] = 3
			tiles[i]["watered"] = true

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0.0:
		message_timer -= delta
	if mode == Mode.SLEEP:
		sleep_anim += delta
		if sleep_anim > 1.6:
			_finish_sleep()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if mode == Mode.TITLE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				mode = Mode.PLAY
				message = "Welcome to Harvest Hollow!"
				message_timer = 2.5
		elif mode == Mode.PLAY:
			if kc == KEY_1:
				selected_seed = 0
			elif kc == KEY_2:
				selected_seed = 1
			elif kc == KEY_3:
				selected_seed = 2
			elif kc == KEY_Q:
				tool = "till"
			elif kc == KEY_W:
				tool = "water"
			elif kc == KEY_E:
				tool = "plant"
			elif kc == KEY_R:
				tool = "harvest"
			elif kc == KEY_S:
				_go_sleep()
			elif kc == KEY_ESCAPE:
				mode = Mode.TITLE
		elif mode == Mode.RESULT:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				mode = Mode.TITLE
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _update_hover(pos: Vector2) -> void:
	var local = pos - GRID_ORIGIN
	var gx = int(floor(local.x / TILE))
	var gy = int(floor(local.y / TILE))
	if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
		hover_tile = Vector2i(gx, gy)
	else:
		hover_tile = Vector2i(-1, -1)

func _handle_click(pos: Vector2) -> void:
	if mode == Mode.TITLE:
		if Rect2(490, 420, 300, 70).has_point(pos):
			mode = Mode.PLAY
			message = "Welcome to Harvest Hollow!"
			message_timer = 2.5
		return
	if mode == Mode.RESULT:
		if Rect2(490, 500, 300, 70).has_point(pos):
			mode = Mode.TITLE
		return
	if mode != Mode.PLAY:
		return
	# Tool buttons
	if Rect2(40, 560, 110, 60).has_point(pos):
		tool = "till"
		return
	if Rect2(160, 560, 110, 60).has_point(pos):
		tool = "water"
		return
	if Rect2(280, 560, 110, 60).has_point(pos):
		tool = "plant"
		return
	if Rect2(400, 560, 110, 60).has_point(pos):
		tool = "harvest"
		return
	# Seed buttons
	if Rect2(40, 640, 110, 60).has_point(pos):
		selected_seed = 0
		return
	if Rect2(160, 640, 110, 60).has_point(pos):
		selected_seed = 1
		return
	if Rect2(280, 640, 110, 60).has_point(pos):
		selected_seed = 2
		return
	# Sleep button
	if Rect2(1080, 620, 170, 70).has_point(pos):
		_go_sleep()
		return
	# Grid
	var local = pos - GRID_ORIGIN
	var gx = int(floor(local.x / TILE))
	var gy = int(floor(local.y / TILE))
	if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
		_act_on_tile(gx + gy * GRID_W)

func _act_on_tile(idx: int) -> void:
	if stamina <= 0:
		message = "Too tired. Sleep to restore energy."
		message_timer = 2.0
		return
	var tile = tiles[idx]
	if tool == "till":
		if tile["state"] == "grass":
			tile["state"] = "tilled"
			stamina -= 1
			message = "Tilled the soil."
			message_timer = 1.2
		else:
			message = "Already tilled."
			message_timer = 1.0
	elif tool == "water":
		if tile["state"] == "tilled" and tile["crop"] >= 0:
			if not tile["watered"]:
				tile["watered"] = true
				stamina -= 1
				message = "Watered the crop."
				message_timer = 1.2
			else:
				message = "Already watered today."
				message_timer = 1.0
		else:
			message = "Nothing to water here."
			message_timer = 1.0
	elif tool == "plant":
		if tile["state"] == "tilled" and tile["crop"] < 0:
			var crop = CROPS[selected_seed]
			if gold >= crop["cost"]:
				gold -= crop["cost"]
				tile["crop"] = selected_seed
				tile["growth"] = 0
				tile["watered"] = false
				stamina -= 1
				message = "Planted %s." % crop["name"]
				message_timer = 1.2
			else:
				message = "Not enough gold for seeds."
				message_timer = 1.5
		else:
			message = "Need tilled empty soil."
			message_timer = 1.0
	elif tool == "harvest":
		if tile["crop"] >= 0 and tile["growth"] >= CROPS[tile["crop"]]["days"]:
			var crop = CROPS[tile["crop"]]
			gold += crop["sell"]
			total_earned += crop["sell"]
			harvest_count += 1
			tile["crop"] = -1
			tile["growth"] = 0
			tile["watered"] = false
			stamina -= 1
			message = "Harvested %s! +%d gold" % [crop["name"], crop["sell"]]
			message_timer = 1.5
		else:
			message = "Not ready to harvest."
			message_timer = 1.0

func _go_sleep() -> void:
	if mode != Mode.PLAY:
		return
	mode = Mode.SLEEP
	sleep_anim = 0.0

func _finish_sleep() -> void:
	day += 1
	stamina = MAX_STAMINA
	for i in range(tiles.size()):
		var tile = tiles[i]
		if tile["crop"] >= 0:
			if tile["watered"]:
				tile["growth"] += 1
			tile["watered"] = false
	mode = Mode.PLAY
	message = "Day %d begins. Crops grew overnight!" % day
	message_timer = 2.5

func _draw() -> void:
	var font = ThemeDB.fallback_font
	if mode == Mode.TITLE:
		_draw_title(font)
	elif mode == Mode.PLAY:
		_draw_play(font)
	elif mode == Mode.SLEEP:
		_draw_sleep(font)
	elif mode == Mode.RESULT:
		_draw_result(font)

func _draw_title(font: Font) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#2a3a1e"))
	draw_rect(Rect2(0, 0, 1280, 360), Color("#3a4a2a"))
	draw_texture_rect(Farmhouse, Rect2(80, 60, 400, 300), false)
	draw_texture_rect(MarketStall, Rect2(820, 80, 380, 290), false)
	draw_texture_rect(WaterWell, Rect2(560, 120, 200, 200), false)
	draw_rect(Rect2(0, 360, 1280, 360), Color("#4a5a2a"))
	draw_rect(Rect2(0, 360, 1280, 8), Color("#6fa544"))
	draw_string(font, Vector2(340, 460), "HARVEST HOLLOW", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, Color("#ffe9b8"))
	draw_string(font, Vector2(340, 510), "A cozy village farm tycoon", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#c9e0a0"))
	var btn = Rect2(490, 420, 300, 70)
	draw_rect(btn, Color("#8a6a3a"))
	draw_rect(btn, Color("#c9a35e"), false, 4)
	draw_string(font, Vector2(490, 468), "START FARMING", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color("#fff3c4"))
	draw_string(font, Vector2(340, 620), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color("#a0b880"))

func _draw_play(font: Font) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#3a4a2a"))
	# Sky band
	draw_rect(Rect2(0, 0, 1280, 200), Color("#7fb8d8"))
	draw_circle(Vector2(1100, 80), 50, Color("#fff3c4"))
	draw_circle(Vector2(1100, 80), 36, Color("#ffe27a"))
	# Ground
	draw_rect(Rect2(0, 200, 1280, 520), Color("#6fa544"))
	# Decorations
	draw_texture_rect(Farmhouse, Rect2(20, 40, 240, 180), false)
	draw_texture_rect(MarketStall, Rect2(1000, 40, 260, 200), false)
	draw_texture_rect(WaterWell, Rect2(20, 380, 160, 160), false)
	# Grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var idx = x + y * GRID_W
			var tile = tiles[idx]
			var pos = GRID_ORIGIN + Vector2(x * TILE, y * TILE)
			var rect = Rect2(pos, Vector2(TILE - 4, TILE - 4))
			var base = Color("#8a6a3a") if tile["state"] == "tilled" else Color("#7fb84a")
			draw_rect(rect, base)
			draw_rect(rect, Color("#5a4a2a"), false, 3)
			if tile["state"] == "tilled":
				for i in range(3):
					draw_line(pos + Vector2(10, 20 + i * 24), pos + Vector2(TILE - 14, 20 + i * 24), Color("#6e4a24"), 3)
			if tile["crop"] >= 0:
				var crop = CROPS[tile["crop"]]
				var growth = tile["growth"]
				var max_g = crop["days"]
				var ratio = float(growth) / float(max_g)
				var cx = pos.x + TILE / 2
				var cy = pos.y + TILE / 2
				var size = 12 + ratio * 26
				draw_circle(Vector2(cx, cy), size, crop["color"])
				draw_circle(Vector2(cx, cy), size * 0.6, crop["color"].lightened(0.3))
				if growth >= max_g:
					draw_circle(Vector2(cx, cy - size - 6), 8, Color("#ffe27a"))
			if tile["watered"]:
				draw_rect(rect, Color(0.3, 0.6, 1.0, 0.25))
			if hover_tile.x == x and hover_tile.y == y:
				draw_rect(rect, Color("#fff3c4"), false, 4)
	# HUD top bar
	draw_rect(Rect2(0, 0, 1280, 40), Color("#2a3a1e"))
	draw_string(font, Vector2(20, 30), "Day %d" % day, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, Color("#ffe9b8"))
	draw_texture_rect(Coin, Rect2(280, 4, 32, 32), false)
	draw_string(font, Vector2(320, 30), "%d gold" % gold, HORIZONTAL_ALIGNMENT_LEFT, 200, 26, Color("#ffe9b8"))
	draw_string(font, Vector2(520, 30), "Stamina", HORIZONTAL_ALIGNMENT_LEFT, 120, 24, Color("#c9e0a0"))
	for i in range(MAX_STAMINA):
		var c = Color("#8fbf5a") if i < stamina else Color("#4a5a2a")
		draw_rect(Rect2(640 + i * 22, 10, 18, 20), c)
	draw_string(font, Vector2(920, 30), "Harvested: %d" % harvest_count, HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color("#c9e0a0"))
	# Tool buttons
	var tools = [["till", "Till (Q)"], ["water", "Water (W)"], ["plant", "Plant (E)"], ["harvest", "Harvest (R)"]]
	for i in range(tools.size()):
		var r = Rect2(40 + i * 120, 560, 110, 60)
		var active = tool == tools[i][0]
		draw_rect(r, Color("#8a6a3a") if active else Color("#5a4a2a"))
		draw_rect(r, Color("#ffe9b8") if active else Color("#8a6a3a"), false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 38), tools[i][1], HORIZONTAL_ALIGNMENT_CENTER, 110, 20, Color("#fff3c4"))
	# Seed buttons
	for i in range(CROPS.size()):
		var r = Rect2(40 + i * 120, 640, 110, 60)
		var active = selected_seed == i
		draw_rect(r, Color("#8a6a3a") if active else Color("#5a4a2a"))
		draw_rect(r, Color("#ffe9b8") if active else Color("#8a6a3a"), false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 26), "%d: %s" % [i + 1, CROPS[i]["name"]], HORIZONTAL_ALIGNMENT_CENTER, 110, 18, Color("#fff3c4"))
		draw_string(font, Vector2(r.position.x, r.position.y + 50), "%dg" % CROPS[i]["cost"], HORIZONTAL_ALIGNMENT_CENTER, 110, 18, Color("#ffe27a"))
	# Sleep button
	var sr = Rect2(1080, 620, 170, 70)
	draw_rect(sr, Color("#3a5a8a"))
	draw_rect(sr, Color("#7fb8d8"), false, 4)
	draw_string(font, Vector2(1080, 665), "SLEEP (S)", HORIZONTAL_ALIGNMENT_CENTER, 170, 28, Color("#fff3c4"))
	# Message
	if message_timer > 0.0:
		draw_rect(Rect2(340, 180, 600, 50), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(340, 214), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color("#fff3c4"))

func _draw_sleep(font: Font) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a1a2e"))
	var alpha = clamp(sleep_anim / 1.6, 0.0, 1.0)
	draw_circle(Vector2(640, 300), 80, Color(1, 1, 0.8, alpha * 0.3))
	draw_string(font, Vector2(340, 320), "Sleeping...", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color("#ffe9b8"))
	draw_string(font, Vector2(340, 380), "Day %d complete" % day, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#c9e0a0"))

func _draw_result(font: Font) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#2a3a1e"))
	draw_texture_rect(Farmhouse, Rect2(40, 40, 320, 240), false)
	draw_texture_rect(MarketStall, Rect2(920, 40, 320, 240), false)
	draw_string(font, Vector2(340, 120), "FARM SUMMARY", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color("#ffe9b8"))
	var y = 200
	for line in result_lines:
		draw_string(font, Vector2(340, y), line, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color("#c9e0a0"))
		y += 50
	var btn = Rect2(490, 500, 300, 70)
	draw_rect(btn, Color("#8a6a3a"))
	draw_rect(btn, Color("#c9a35e"), false, 4)
	draw_string(font, Vector2(490, 548), "BACK TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color("#fff3c4"))