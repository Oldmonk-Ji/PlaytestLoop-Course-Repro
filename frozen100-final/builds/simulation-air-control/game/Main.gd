extends Node2D

const TOWER_SVG = preload("res://assets/authored/tower.svg")
const PLANE_SVG = preload("res://assets/authored/plane.svg")
const RADAR_SVG = preload("res://assets/authored/radar.svg")
const RUNWAY_SVG = preload("res://assets/authored/runway.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const RADAR_CENTER = Vector2(640, 400)
const RADAR_RADIUS = 300.0

const COL_BG = Color("#0a1420")
const COL_PANEL = Color("#122436")
const COL_PANEL_LIGHT = Color("#1c3a52")
const COL_BORDER = Color("#2f7a9e")
const COL_ACCENT = Color("#5dff9e")
const COL_WARN = Color("#ffb347")
const COL_DANGER = Color("#ff5a5a")
const COL_TEXT = Color("#e8f4ff")
const COL_DIM = Color("#7fa8c4")
const COL_GOLD = Color("#ffd166")

const AIRPORTS = [
	{"name": "Harbor Point", "code": "HPX", "levels": 4, "desc": "Coastal hub, calm winds"},
	{"name": "Ridge Valley", "code": "RVY", "levels": 4, "desc": "Mountain approach, gusty"},
	{"name": "Neon Spire", "code": "NSP", "levels": 4, "desc": "Dense metro, stormy"},
]

const PLANE_TYPES = ["A320", "B737", "E190", "CRJ9", "A220"]
const CALLSIGN_PREFIX = ["ALPHA", "BRAVO", "DELTA", "ECHO", "FOXTROT", "GOLF", "HOTEL", "KILO", "LIMA", "NOVEMBER"]

var state = "title"
var font: Font
var t = 0.0
var rng = RandomNumberGenerator.new()

var selected_airport = 0
var current_level = 0
var total_levels = 12
var score = 0
var lives = 3
var planes_landed = 0
var near_misses = 0
var level_planes_landed = 0
var level_near_misses = 0
var level_target = 4
var level_spawned = 0
var level_total = 6
var spawn_timer = 0.0
var spawn_interval = 3.0
var weather = "clear"
var weather_timer = 0.0
var weather_active = false
var no_fly_zones = []
var runway_closed = false
var message = ""
var message_timer = 0.0
var flash_timer = 0.0
var flash_color = COL_ACCENT

var planes = []
var runways = []
var dragging_plane = null
var drag_path = []
var hover_plane = null
var next_plane_id = 0

var upgrades = {"runway": 0, "radar": 0, "speed": 0, "airspace": 0}
var upgrade_points = 0

var title_buttons = []
var airport_buttons = []
var summary_button = Rect2(490, 540, 300, 64)
var upgrade_buttons = []

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_setup_buttons()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "busy":
		_start_level(2)
		state = "play"
		spawn_interval = 1.6
		level_total = 10
		level_target = 6
		weather = "storm"
		weather_active = true
		weather_timer = 30.0
		_add_no_fly_zone(Vector2(400, 300), 90)
		_add_no_fly_zone(Vector2(880, 480), 80)
		_spawn_plane()
		_spawn_plane()
		_spawn_plane()
	elif scenario == "summary":
		_start_level(1)
		state = "summary"
		level_planes_landed = 5
		level_near_misses = 2
		planes_landed = 5
		near_misses = 2
		score = 1250
		upgrade_points = 2
	elif scenario == "title_flow":
		state = "title"
	else:
		state = "title"

func _setup_buttons():
	title_buttons = [
		{"rect": Rect2(490, 440, 300, 64), "label": "START CAMPAIGN", "action": "campaign"},
		{"rect": Rect2(490, 520, 300, 64), "label": "QUICK FLIGHT", "action": "quick"},
	]
	airport_buttons = []
	for i in range(AIRPORTS.size()):
		airport_buttons.append({"rect": Rect2(140 + i * 340, 260, 300, 300), "index": i})
	upgrade_buttons = [
		{"rect": Rect2(140, 380, 240, 160), "key": "runway", "label": "NEW RUNWAY", "desc": "+1 runway"},
		{"rect": Rect2(400, 380, 240, 160), "key": "radar", "label": "WEATHER RADAR", "desc": "See storms early"},
		{"rect": Rect2(660, 380, 240, 160), "key": "speed", "label": "SPEED CONTROL", "desc": "Slow planes"},
		{"rect": Rect2(920, 380, 240, 160), "key": "airspace", "label": "EXPAND AIRSPACE", "desc": "+radius"},
	]

func _start_level(idx):
	current_level = idx
	selected_airport = int(idx / 4)
	planes.clear()
	runways.clear()
	no_fly_zones.clear()
	dragging_plane = null
	drag_path.clear()
	level_planes_landed = 0
	level_near_misses = 0
	level_spawned = 0
	spawn_timer = 1.0
	weather = "clear"
	weather_active = false
	weather_timer = 0.0
	runway_closed = false
	message = ""
	message_timer = 0.0
	var base_runways = 1 + upgrades["runway"]
	var rw_count = base_runways + (1 if idx >= 4 else 0)
	for i in range(rw_count):
		var ang = -PI * 0.5 + i * PI * 0.7
		var rpos = RADAR_CENTER + Vector2(cos(ang), sin(ang)) * 180
		runways.append({"pos": rpos, "angle": ang + PI * 0.5, "id": i, "closed": false})
	level_total = 5 + idx
	level_target = 3 + int(idx / 2)
	spawn_interval = max(1.4, 3.2 - idx * 0.15)
	if idx >= 6:
		weather = "storm"
		weather_active = true
		weather_timer = 20.0
		_add_no_fly_zone(RADAR_CENTER + Vector2(-120, -80), 70)
	elif idx >= 3:
		weather = "fog"
		weather_active = true
		weather_timer = 25.0

func _add_no_fly_zone(pos, radius):
	no_fly_zones.append({"pos": pos, "radius": radius, "life": 999.0})

func _spawn_plane():
	if level_spawned >= level_total:
		return
	level_spawned += 1
	var edge = rng.randi() % 4
	var pos = Vector2.ZERO
	var margin = 40.0
	match edge:
		0: pos = Vector2(rng.randf_range(200, 1080), margin)
		1: pos = Vector2(VIEW_W - margin, rng.randf_range(150, 650))
		2: pos = Vector2(rng.randf_range(200, 1080), VIEW_H - margin)
		3: pos = Vector2(margin, rng.randf_range(150, 650))
	var target_rw = rng.randi() % runways.size()
	var cs = CALLSIGN_PREFIX[rng.randi() % CALLSIGN_PREFIX.size()] + " " + str(rng.randi_range(100, 999))
	var ptype = PLANE_TYPES[rng.randi() % PLANE_TYPES.size()]
	var speed = rng.randf_range(38.0, 55.0) + current_level * 2.0
	if upgrades["speed"] > 0:
		speed *= 0.85
	planes.append({
		"id": next_plane_id,
		"pos": pos,
		"callsign": cs,
		"type": ptype,
		"target": target_rw,
		"speed": speed,
		"path": [],
		"path_idx": 0,
		"angle": 0.0,
		"warn": 0.0,
		"landed": false,
		"trail": [],
	})
	next_plane_id += 1

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if flash_timer > 0:
		flash_timer -= delta
	if state == "play":
		_update_play(delta)
	elif state == "summary":
		pass
	queue_redraw()

func _update_play(delta):
	spawn_timer -= delta
	if spawn_timer <= 0 and level_spawned < level_total:
		_spawn_plane()
		spawn_timer = spawn_interval
	if weather_active:
		weather_timer -= delta
		if weather_timer <= 0:
			weather_active = false
			weather = "clear"
			message = "Weather clearing"
			message_timer = 2.0
	for p in planes:
		if p["landed"]:
			continue
		if p["path"].size() > 0 and p["path_idx"] < p["path"].size():
			var target = p["path"][p["path_idx"]]
			var to = target - p["pos"]
			var dist = to.length()
			if dist < 6:
				p["path_idx"] += 1
				if p["path_idx"] >= p["path"].size():
					p["path"].clear()
					p["path_idx"] = 0
			else:
				var dir = to.normalized()
				p["angle"] = dir.angle()
				p["pos"] += dir * p["speed"] * delta
		else:
			var rw = runways[p["target"]]
			var to = rw["pos"] - p["pos"]
			var dist = to.length()
			if dist < 20:
				_land_plane(p)
			else:
				var dir = to.normalized()
				p["angle"] = dir.angle()
				p["pos"] += dir * p["speed"] * delta
		p["trail"].append(p["pos"])
		if p["trail"].size() > 20:
			p["trail"].pop_front()
		if p["warn"] > 0:
			p["warn"] -= delta
		if p["pos"].x < -60 or p["pos"].x > VIEW_W + 60 or p["pos"].y < -60 or p["pos"].y > VIEW_H + 60:
			_lose_plane(p, "left airspace")
	for i in range(planes.size()):
		for j in range(i + 1, planes.size()):
			var a = planes[i]
			var b = planes[j]
			if a["landed"] or b["landed"]:
				continue
			var d = a["pos"].distance_to(b["pos"])
			if d < 70:
				if a["warn"] <= 0 and b["warn"] <= 0:
					near_misses += 1
					level_near_misses += 1
					message = "NEAR MISS! " + a["callsign"] + " / " + b["callsign"]
					message_timer = 2.0
					flash_timer = 0.4
					flash_color = COL_WARN
				a["warn"] = 1.5
				b["warn"] = 1.5
			if d < 34:
				_collide(a, b)
				return
	var all_done = true
	for p in planes:
		if not p["landed"]:
			all_done = false
			break
	if all_done and level_spawned >= level_total:
		_end_level()

func _land_plane(p):
	p["landed"] = true
	planes_landed += 1
	level_planes_landed += 1
	score += 100
	message = p["callsign"] + " landed safely"
	message_timer = 1.5
	flash_timer = 0.3
	flash_color = COL_ACCENT

func _lose_plane(p, reason):
	p["landed"] = true
	lives -= 1
	message = p["callsign"] + " " + reason
	message_timer = 2.0
	flash_timer = 0.4
	flash_color = COL_DANGER
	if lives <= 0:
		state = "gameover"

func _collide(a, b):
	a["landed"] = true
	b["landed"] = true
	lives -= 1
	message = "COLLISION! " + a["callsign"] + " / " + b["callsign"]
	message_timer = 2.5
	flash_timer = 0.6
	flash_color = COL_DANGER
	if lives <= 0:
		state = "gameover"

func _end_level():
	state = "summary"
	upgrade_points = 1 + int(level_planes_landed / 3)
	if level_planes_landed >= level_target:
		score += 200

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "play":
				state = "title"
			elif state == "summary":
				state = "title"
			elif state == "airport_select":
				state = "title"
			elif state == "upgrade":
				state = "title"
			return
		if event.keycode == KEY_SPACE and state == "play":
			_trigger_weather()
			return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_mouse_down(event.position)
			else:
				_handle_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		_handle_mouse_move(event.position)

func _handle_mouse_down(pos):
	if state == "title":
		for b in title_buttons:
			if b["rect"].has_point(pos):
				if b["action"] == "campaign":
					state = "airport_select"
				elif b["action"] == "quick":
					_start_level(0)
					state = "play"
				return
	elif state == "airport_select":
		for b in airport_buttons:
			if b["rect"].has_point(pos):
				selected_airport = b["index"]
				_start_level(b["index"] * 4)
				state = "play"
				return
	elif state == "play":
		for p in planes:
			if p["landed"]:
				continue
			if p["pos"].distance_to(pos) < 40:
				dragging_plane = p
				drag_path = [pos]
				return
	elif state == "summary":
		if summary_button.has_point(pos):
			state = "upgrade"
			return
	elif state == "upgrade":
		for b in upgrade_buttons:
			if b["rect"].has_point(pos):
				if upgrade_points > 0:
					upgrades[b["key"]] += 1
					upgrade_points -= 1
					message = b["label"] + " installed"
					message_timer = 1.5
				return
		if Rect2(490, 600, 300, 64).has_point(pos):
			_advance_level()
			return
	elif state == "gameover":
		if Rect2(490, 480, 300, 64).has_point(pos):
			state = "title"
			score = 0
			lives = 3
			planes_landed = 0
			near_misses = 0
			upgrades = {"runway": 0, "radar": 0, "speed": 0, "airspace": 0}
			return

func _handle_mouse_up(pos):
	if state == "play" and dragging_plane != null:
		if drag_path.size() > 1:
			var p = dragging_plane
			p["path"] = drag_path.duplicate()
			p["path_idx"] = 0
			message = p["callsign"] + " rerouted"
			message_timer = 1.2
		dragging_plane = null
		drag_path.clear()

func _handle_mouse_move(pos):
	if state == "play":
		hover_plane = null
		for p in planes:
			if p["landed"]:
				continue
			if p["pos"].distance_to(pos) < 40:
				hover_plane = p
				break
		if dragging_plane != null:
			var last = drag_path[drag_path.size() - 1]
			if last.distance_to(pos) > 18:
				drag_path.append(pos)

func _advance_level():
	current_level += 1
	if current_level >= total_levels:
		state = "victory"
		return
	_start_level(current_level)
	state = "play"

func _trigger_weather():
	if weather_active:
		return
	weather_active = true
	weather_timer = 15.0
	var roll = rng.randi() % 3
	if roll == 0:
		weather = "fog"
		message = "FOG rolling in - visibility reduced"
	elif roll == 1:
		weather = "storm"
		message = "STORM cell detected - no-fly zone"
		_add_no_fly_zone(RADAR_CENTER + Vector2(rng.randf_range(-150, 150), rng.randf_range(-150, 150)), 80)
	else:
		weather = "crosswind"
		message = "CROSSWINDS - runway closed"
		runway_closed = true
	message_timer = 2.5
	flash_timer = 0.4
	flash_color = COL_WARN

func _draw():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	match state:
		"title": _draw_title()
		"airport_select": _draw_airport_select()
		"play": _draw_play()
		"summary": _draw_summary()
		"upgrade": _draw_upgrade()
		"gameover": _draw_gameover()
		"victory": _draw_victory()

func _draw_title():
	draw_texture_rect(TOWER_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false, Color(1, 1, 1, 0.35))
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.04, 0.08, 0.13, 0.55))
	draw_texture_rect(RADAR_SVG, Rect2(440, 60, 400, 400), false, Color(1, 1, 1, 0.9))
	var pulse = 0.5 + 0.5 * sin(t * 2.0)
	draw_circle(RADAR_CENTER + Vector2(0, -340), 6 + pulse * 4, Color(COL_ACCENT, 0.6))
	_draw_text_centered("AIR CONTROL", 200, 72, COL_TEXT)
	_draw_text_centered("VECTOR APPROACH", 260, 28, COL_ACCENT)
	_draw_text_centered("Direct aircraft to their runways. Avoid collisions.", 320, 22, COL_DIM)
	for b in title_buttons:
		_draw_button(b["rect"], b["label"], true)
	_draw_text_centered("ESC to quit  |  SPACE in-game to trigger weather", 660, 20, COL_DIM)

func _draw_airport_select():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(TOWER_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false, Color(1, 1, 1, 0.15))
	_draw_text_centered("SELECT AIRPORT", 120, 48, COL_TEXT)
	_draw_text_centered("Choose your control sector", 180, 22, COL_DIM)
	for b in airport_buttons:
		var ap = AIRPORTS[b["index"]]
		var r = b["rect"]
		_draw_panel(r)
		draw_texture_rect(RADAR_SVG, Rect2(r.position.x + 50, r.position.y + 20, 200, 200), false, Color(1, 1, 1, 0.8))
		_draw_text_centered(ap["name"], r.position.y + 240, 28, COL_TEXT, r.position.x + r.size.x * 0.5)
		_draw_text_centered(ap["code"] + "  |  " + str(ap["levels"]) + " levels", r.position.y + 272, 20, COL_ACCENT, r.position.x + r.size.x * 0.5)
	_draw_text_centered("ESC to return", 680, 20, COL_DIM)

func _draw_play():
	_draw_radar_scope()
	_draw_runways()
	_draw_no_fly_zones()
	_draw_planes()
	_draw_drag_path()
	_draw_hud()
	if message_timer > 0:
		_draw_message()
	if flash_timer > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(flash_color, flash_timer * 0.4))

func _draw_radar_scope():
	draw_texture_rect(RADAR_SVG, Rect2(RADAR_CENTER.x - RADAR_RADIUS, RADAR_CENTER.y - RADAR_RADIUS, RADAR_RADIUS * 2, RADAR_RADIUS * 2), false, Color(1, 1, 1, 0.85))
	var sweep_ang = t * 1.2
	var sweep_end = RADAR_CENTER + Vector2(cos(sweep_ang), sin(sweep_ang)) * RADAR_RADIUS
	draw_line(RADAR_CENTER, sweep_end, Color(COL_ACCENT, 0.5), 3)
	if weather == "fog":
		draw_circle(RADAR_CENTER, RADAR_RADIUS, Color(0.7, 0.75, 0.8, 0.15))

func _draw_runways():
	for rw in runways:
		var pos = rw["pos"]
		var ang = rw["angle"]
		var dir = Vector2(cos(ang), sin(ang))
		var perp = Vector2(-dir.y, dir.x)
		var closed = rw["closed"] or (runway_closed and rw["id"] == 0)
		var col = COL_DANGER if closed else COL_GOLD
		draw_set_transform(pos, ang, Vector2.ONE)
		draw_rect(Rect2(-50, -14, 100, 28), Color(0.15, 0.18, 0.22))
		draw_rect(Rect2(-50, -14, 100, 28), col, false, 3)
		for k in range(-3, 4):
			draw_rect(Rect2(k * 12 - 3, -2, 6, 4), col)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		var label = "RWY " + str(rw["id"] + 1)
		if closed:
			label += " X"
		_draw_text_centered(label, pos.y - 30, 18, col, pos.x)

func _draw_no_fly_zones():
	for z in no_fly_zones:
		var pulse = 0.5 + 0.5 * sin(t * 3.0)
		draw_circle(z["pos"], z["radius"], Color(COL_DANGER, 0.12 + pulse * 0.08))
		draw_arc(z["pos"], z["radius"], 0, TAU, 32, Color(COL_DANGER, 0.6), 3)
		_draw_text_centered("NO FLY", z["pos"].y - 4, 18, COL_DANGER, z["pos"].x)

func _draw_planes():
	for p in planes:
		if p["landed"]:
			continue
		var pos = p["pos"]
		var ang = p["angle"]
		var warn = p["warn"] > 0
		var col = COL_DANGER if warn else COL_ACCENT
		for k in range(p["trail"].size()):
			var tp = p["trail"][k]
			var a = float(k) / p["trail"].size() * 0.4
			draw_circle(tp, 3, Color(col, a))
		draw_set_transform(pos, ang + PI * 0.5, Vector2.ONE * 0.28)
		draw_texture_rect(PLANE_SVG, Rect2(-100, -100, 200, 200), false, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if warn:
			draw_arc(pos, 34, 0, TAU, 24, COL_DANGER, 3)
		var rw = runways[p["target"]]
		draw_line(pos, rw["pos"], Color(col, 0.25), 2)
		_draw_text_centered(p["callsign"], pos.y - 44, 18, col, pos.x)
		_draw_text_centered(p["type"] + " > RWY" + str(p["target"] + 1), pos.y + 52, 16, COL_DIM, pos.x)

func _draw_drag_path():
	if drag_path.size() > 1:
		for i in range(drag_path.size() - 1):
			draw_line(drag_path[i], drag_path[i + 1], Color(COL_GOLD, 0.8), 4)
		for pt in drag_path:
			draw_circle(pt, 5, COL_GOLD)
		var last = drag_path[drag_path.size() - 1]
		draw_circle(last, 10, Color(COL_GOLD, 0.4))

func _draw_hud():
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(COL_PANEL, 0.95))
	draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), COL_BORDER, 3)
	_draw_text("LEVEL " + str(current_level + 1) + "/" + str(total_levels), Vector2(30, 44), 26, COL_TEXT)
	_draw_text("SCORE " + str(score), Vector2(280, 44), 26, COL_GOLD)
	_draw_text("LANDED " + str(level_planes_landed) + "/" + str(level_target), Vector2(500, 44), 26, COL_ACCENT)
	_draw_text("NEAR MISS " + str(level_near_misses), Vector2(760, 44), 26, COL_WARN)
	for i in range(3):
		var col = COL_DANGER if i < lives else Color(COL_DANGER, 0.2)
		draw_circle(Vector2(1080 + i * 40, 35), 14, col)
	_draw_text("LIVES", Vector2(1060, 62), 14, COL_DIM)
	if weather_active:
		var wcol = COL_WARN if weather == "fog" else COL_DANGER
		draw_rect(Rect2(0, 70, VIEW_W, 36), Color(wcol, 0.25))
		_draw_text_centered("WEATHER: " + weather.to_upper() + "  (" + str(int(weather_timer)) + "s)", 96, 22, wcol)
	_draw_text("Drag from a plane to draw its flight path", Vector2(30, VIEW_H - 20), 20, COL_DIM)
	_draw_text("SPACE: trigger weather  |  ESC: menu", Vector2(VIEW_W - 420, VIEW_H - 20), 20, COL_DIM)

func _draw_message():
	var w = 600
	var x = (VIEW_W - w) * 0.5
	var y = 130
	draw_rect(Rect2(x, y, w, 50), Color(COL_PANEL_LIGHT, 0.95))
	draw_rect(Rect2(x, y, w, 50), flash_color, false, 3)
	_draw_text_centered(message, y + 34, 24, COL_TEXT)

func _draw_summary():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(TOWER_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false, Color(1, 1, 1, 0.2))
	_draw_text_centered("LEVEL COMPLETE", 120, 52, COL_ACCENT)
	_draw_text_centered("Sector " + str(current_level + 1) + " cleared", 180, 24, COL_DIM)
	var panel = Rect2(340, 220, 600, 280)
	_draw_panel(panel)
	var rating = "A"
	if level_near_misses > 3:
		rating = "C"
	elif level_near_misses > 1:
		rating = "B"
	_draw_text("Planes landed", Vector2(380, 280), 26, COL_TEXT)
	_draw_text(str(level_planes_landed), Vector2(860, 280), 26, COL_ACCENT)
	_draw_text("Near misses", Vector2(380, 330), 26, COL_TEXT)
	_draw_text(str(level_near_misses), Vector2(860, 330), 26, COL_WARN)
	_draw_text("Efficiency rating", Vector2(380, 380), 26, COL_TEXT)
	_draw_text(rating, Vector2(860, 380), 32, COL_GOLD)
	_draw_text("Total score", Vector2(380, 440), 26, COL_TEXT)
	_draw_text(str(score), Vector2(860, 440), 26, COL_GOLD)
	_draw_button(summary_button, "CONTINUE", true)

func _draw_upgrade():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(RADAR_SVG, Rect2(440, 40, 400, 400), false, Color(1, 1, 1, 0.15))
	_draw_text_centered("UPGRADE HANGAR", 100, 48, COL_TEXT)
	_draw_text_centered("Spend points: " + str(upgrade_points), 160, 26, COL_GOLD)
	for b in upgrade_buttons:
		var r = b["rect"]
		var owned = upgrades[b["key"]]
		_draw_panel(r)
		draw_texture_rect(TOWER_SVG, Rect2(r.position.x + 80, r.position.y + 10, 80, 80), false, Color(1, 1, 1, 0.7))
		_draw_text_centered(b["label"], r.position.y + 110, 20, COL_TEXT, r.position.x + r.size.x * 0.5)
		_draw_text_centered(b["desc"], r.position.y + 136, 16, COL_DIM, r.position.x + r.size.x * 0.5)
		_draw_text_centered("Lv " + str(owned), r.position.y + 156, 16, COL_ACCENT, r.position.x + r.size.x * 0.5)
	_draw_button(Rect2(490, 600, 300, 64), "NEXT SECTOR", true)

func _draw_gameover():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.1, 0.02, 0.02))
	draw_texture_rect(TOWER_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false, Color(1, 0.4, 0.4, 0.2))
	_draw_text_centered("AIRSPACE LOST", 200, 64, COL_DANGER)
	_draw_text_centered("Too many aircraft lost", 280, 26, COL_DIM)
	_draw_text_centered("Final score: " + str(score), 360, 32, COL_GOLD)
	_draw_button(Rect2(490, 480, 300, 64), "RETURN TO TOWER", true)

func _draw_victory():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.1, 0.06))
	draw_texture_rect(RADAR_SVG, Rect2(440, 60, 400, 400), false, Color(1, 1, 1, 0.3))
	_draw_text_centered("CAMPAIGN COMPLETE", 200, 56, COL_ACCENT)
	_draw_text_centered("All sectors cleared. You are a master controller.", 280, 24, COL_TEXT)
	_draw_text_centered("Final score: " + str(score), 360, 32, COL_GOLD)
	_draw_button(Rect2(490, 480, 300, 64), "RETURN TO TOWER", true)

func _draw_panel(r):
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_BORDER, false, 3)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 6), COL_BORDER)

func _draw_button(r, label, active):
	var col = COL_PANEL_LIGHT if active else COL_PANEL
	draw_rect(r, col)
	draw_rect(r, COL_BORDER, false, 3)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4), COL_ACCENT)
	_draw_text_centered(label, r.position.y + r.size.y * 0.5 + 10, 26, COL_TEXT, r.position.x + r.size.x * 0.5)

func _draw_text(text, pos, size, col):
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_text_centered(text, y, size, col, cx = VIEW_W * 0.5):
	var w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, Vector2(cx - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)