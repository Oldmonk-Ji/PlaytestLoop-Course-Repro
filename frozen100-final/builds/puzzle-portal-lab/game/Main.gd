extends Node2D

const PORTAL_RING = preload("res://assets/authored/portal_ring.svg")
const CUBE_PROP = preload("res://assets/authored/cube_prop.svg")
const LASER_EMITTER = preload("res://assets/authored/laser_emitter.svg")
const EXIT_DOOR = preload("res://assets/authored/exit_door.svg")
const LAB_BACKDROP = preload("res://assets/authored/lab_backdrop.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const PLAY_TOP = 96.0
const PLAY_BOTTOM = 634.0
const PLAY_LEFT = 40.0
const PLAY_RIGHT = 1240.0

const COL_BG = Color("#0d1b2a")
const COL_PANEL = Color("#1b2a3a")
const COL_PANEL_HI = Color("#2a3f55")
const COL_ACCENT = Color("#4fd1c5")
const COL_ACCENT2 = Color("#f6ad55")
const COL_LASER = Color("#ff6b6b")
const COL_TEXT = Color("#e6f0f7")
const COL_DIM = Color("#7a8fa6")
const COL_GOOD = Color("#68d391")
const COL_BAD = Color("#fc8181")

const GRAVITY = 1400.0
const PLAYER_SPEED = 320.0
const PLAYER_JUMP = 620.0
const PLAYER_W = 34.0
const PLAYER_H = 52.0
const CUBE_SIZE = 48.0
const PORTAL_RADIUS = 34.0

var state = "title"
var font: Font
var t = 0.0
var frame = 0

var chamber_index = 0
var chambers = []
var walls = []
var emitters = []
var targets = []
var cubes = []
var buttons = []
var exit_rect = Rect2()
var exit_unlocked = false
var player = {}
var portal_a = null
var portal_b = null
var placing = "a"
var laser_paths = []
var particles = []
var message = ""
var message_timer = 0.0
var completed = false
var complete_timer = 0.0
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_build_chambers()
	if scenario == "chamber2":
		_start_chamber(1)
	elif scenario == "chamber3":
		_start_chamber(2)
	elif scenario == "chamber4":
		_start_chamber(3)
	elif scenario == "chamber1":
		_start_chamber(0)
	else:
		state = "title"

func _build_chambers():
	chambers = []
	# Chamber 1: walk through wall
	chambers.append({
		"name": "CHAMBER 01 - FIRST CONTACT",
		"hint": "Place portals on the two highlighted walls to cross.",
		"walls": [
			Rect2(40, 96, 40, 538),
			Rect2(1200, 96, 40, 538),
			Rect2(40, 96, 1200, 40),
			Rect2(40, 594, 1200, 40),
			Rect2(560, 96, 40, 300),
			Rect2(560, 500, 40, 134),
		],
		"portal_surfaces": [
			Rect2(560, 96, 40, 300),
			Rect2(560, 500, 40, 134),
		],
		"emitters": [],
		"targets": [],
		"cubes": [],
		"buttons": [],
		"exit": Rect2(1120, 500, 60, 94),
		"player_start": Vector2(200, 500),
	})
	# Chamber 2: laser redirect
	chambers.append({
		"name": "CHAMBER 02 - LIGHT BENDER",
		"hint": "Redirect the laser through portals to hit the sensor.",
		"walls": [
			Rect2(40, 96, 40, 538),
			Rect2(1200, 96, 40, 538),
			Rect2(40, 96, 1200, 40),
			Rect2(40, 594, 1200, 40),
			Rect2(400, 96, 40, 200),
			Rect2(400, 400, 40, 234),
			Rect2(800, 96, 40, 300),
			Rect2(800, 500, 40, 134),
		],
		"portal_surfaces": [
			Rect2(400, 96, 40, 200),
			Rect2(400, 400, 40, 234),
			Rect2(800, 96, 40, 300),
			Rect2(800, 500, 40, 134),
		],
		"emitters": [{"pos": Vector2(120, 300), "dir": Vector2(1, 0)}],
		"targets": [{"pos": Vector2(1120, 300), "r": 30, "hit": false}],
		"cubes": [],
		"buttons": [],
		"exit": Rect2(1120, 500, 60, 94),
		"player_start": Vector2(200, 500),
	})
	# Chamber 3: momentum launch
	chambers.append({
		"name": "CHAMBER 03 - MOMENTUM",
		"hint": "Fall through the floor portal to launch across the gap.",
		"walls": [
			Rect2(40, 96, 40, 538),
			Rect2(1200, 96, 40, 538),
			Rect2(40, 96, 1200, 40),
			Rect2(40, 594, 1200, 40),
			Rect2(40, 400, 400, 40),
			Rect2(560, 96, 40, 300),
			Rect2(560, 500, 40, 134),
		],
		"portal_surfaces": [
			Rect2(40, 400, 400, 40),
			Rect2(560, 96, 40, 300),
			Rect2(560, 500, 40, 134),
		],
		"emitters": [],
		"targets": [],
		"cubes": [],
		"buttons": [],
		"exit": Rect2(1120, 500, 60, 94),
		"player_start": Vector2(200, 340),
	})
	# Chamber 4: cube + button
	chambers.append({
		"name": "CHAMBER 04 - WEIGHTED LOGIC",
		"hint": "Portal the cube onto the pressure plate to unlock the exit.",
		"walls": [
			Rect2(40, 96, 40, 538),
			Rect2(1200, 96, 40, 538),
			Rect2(40, 96, 1200, 40),
			Rect2(40, 594, 1200, 40),
			Rect2(400, 96, 40, 300),
			Rect2(400, 500, 40, 134),
			Rect2(800, 96, 40, 200),
			Rect2(800, 400, 40, 234),
		],
		"portal_surfaces": [
			Rect2(400, 96, 40, 300),
			Rect2(400, 500, 40, 134),
			Rect2(800, 96, 40, 200),
			Rect2(800, 400, 40, 234),
		],
		"emitters": [],
		"targets": [],
		"cubes": [{"pos": Vector2(200, 500), "vel": Vector2.ZERO}],
		"buttons": [{"pos": Vector2(1120, 570), "w": 80, "pressed": false}],
		"exit": Rect2(1120, 400, 60, 94),
		"player_start": Vector2(200, 340),
	})

func _start_chamber(idx):
	chamber_index = idx
	var c = chambers[idx]
	walls = c["walls"].duplicate()
	emitters = []
	for e in c["emitters"]:
		emitters.append({"pos": e["pos"], "dir": e["dir"]})
	targets = []
	for tg in c["targets"]:
		targets.append({"pos": tg["pos"], "r": tg["r"], "hit": false})
	cubes = []
	for cb in c["cubes"]:
		cubes.append({"pos": cb["pos"], "vel": cb["vel"], "size": CUBE_SIZE})
	buttons = []
	for b in c["buttons"]:
		buttons.append({"pos": b["pos"], "w": b["w"], "pressed": false})
	exit_rect = c["exit"]
	exit_unlocked = false
	player = {
		"pos": c["player_start"],
		"vel": Vector2.ZERO,
		"on_ground": false,
		"trail": [],
	}
	portal_a = null
	portal_b = null
	placing = "a"
	laser_paths = []
	particles = []
	message = c["hint"]
	message_timer = 4.0
	completed = false
	complete_timer = 0.0
	state = "play"

func _input(event):
	if state == "title":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_start_chamber(0)
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			_start_chamber(0)
		return
	if state == "complete":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if complete_timer > 0.6:
				_next_chamber()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			if complete_timer > 0.6:
				_next_chamber()
		return
	if state == "play":
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_try_place_portal(event.position)
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			placing = "b" if placing == "a" else "a"
			message = "Placing portal " + placing.to_upper()
			message_timer = 1.5
		elif event is InputEventKey and event.pressed:
			if event.keycode == KEY_ESCAPE:
				state = "title"
			elif event.keycode == KEY_R:
				_start_chamber(chamber_index)

func _try_place_portal(pos):
	var c = chambers[chamber_index]
	var best = null
	var best_dist = 80.0
	for surf in c["portal_surfaces"]:
		var cx = clamp(pos.x, surf.position.x, surf.position.x + surf.size.x)
		var cy = clamp(pos.y, surf.position.y, surf.position.y + surf.size.y)
		var d = Vector2(cx, cy).distance_to(pos)
		if d < best_dist:
			best_dist = d
			best = {"pos": Vector2(cx, cy), "surf": surf}
	if best == null:
		message = "No valid surface here."
		message_timer = 1.2
		return
	var p = {"pos": best["pos"], "surf": best["surf"]}
	if placing == "a":
		portal_a = p
		placing = "b"
		message = "Entry portal placed. Now place exit."
	else:
		portal_b = p
		placing = "a"
		message = "Exit portal placed. Portals linked!"
	message_timer = 1.5
	_spawn_particles(best["pos"], COL_ACCENT if placing == "b" else COL_ACCENT2)

func _spawn_particles(pos, col):
	for i in range(10):
		var ang = randf() * TAU
		var spd = 80.0 + randf() * 120.0
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.6, "col": col})

func _next_chamber():
	if chamber_index + 1 < chambers.size():
		_start_chamber(chamber_index + 1)
	else:
		state = "title"

func _process(delta):
	t += delta
	frame += 1
	if message_timer > 0:
		message_timer -= delta
	if state == "play":
		_update_play(delta)
	elif state == "complete":
		complete_timer += delta
	_update_particles(delta)
	queue_redraw()

func _update_particles(delta):
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.94
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)

func _update_play(delta):
	# Player input
	var move = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move += 1.0
	player["vel"].x = move * PLAYER_SPEED
	if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) and player["on_ground"]:
		player["vel"].y = -PLAYER_JUMP
		player["on_ground"] = false
	player["vel"].y += GRAVITY * delta
	_move_entity(player, delta, true)
	# Cubes
	for cb in cubes:
		cb["vel"].y += GRAVITY * delta
		_move_entity(cb, delta, false)
	# Buttons
	for b in buttons:
		var was = b["pressed"]
		b["pressed"] = false
		for cb in cubes:
			var cr = Rect2(cb["pos"].x - cb["size"] * 0.5, cb["pos"].y - cb["size"] * 0.5, cb["size"], cb["size"])
			var br = Rect2(b["pos"].x - b["w"] * 0.5, b["pos"].y - 8, b["w"], 16)
			if cr.intersects(br):
				b["pressed"] = true
		if b["pressed"] and not was:
			_spawn_particles(b["pos"], COL_GOOD)
	# Lasers
	_compute_lasers()
	# Check targets
	var all_hit = true
	for tg in targets:
		if not tg["hit"]:
			all_hit = false
	if targets.size() > 0 and all_hit:
		exit_unlocked = true
	if buttons.size() > 0:
		var all_pressed = true
		for b in buttons:
			if not b["pressed"]:
				all_pressed = false
		if all_pressed:
			exit_unlocked = true
	if targets.size() == 0 and buttons.size() == 0:
		exit_unlocked = true
	# Check exit
	var pr = Rect2(player["pos"].x - PLAYER_W * 0.5, player["pos"].y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H)
	if exit_unlocked and pr.intersects(exit_rect):
		state = "complete"
		complete_timer = 0.0
		_spawn_particles(exit_rect.get_center(), COL_GOOD)
	# Trail
	player["trail"].append(player["pos"])
	if player["trail"].size() > 20:
		player["trail"].pop_front()

func _move_entity(ent, delta, is_player):
	var size = Vector2(PLAYER_W, PLAYER_H) if is_player else Vector2(ent["size"], ent["size"])
	var half = size * 0.5
	# Horizontal
	ent["pos"].x += ent["vel"].x * delta
	var er = Rect2(ent["pos"].x - half.x, ent["pos"].y - half.y, size.x, size.y)
	for w in walls:
		if er.intersects(w):
			if ent["vel"].x > 0:
				ent["pos"].x = w.position.x - half.x
			elif ent["vel"].x < 0:
				ent["pos"].x = w.position.x + w.size.x + half.x
			ent["vel"].x = 0
			er = Rect2(ent["pos"].x - half.x, ent["pos"].y - half.y, size.x, size.y)
	# Vertical
	ent["pos"].y += ent["vel"].y * delta
	er = Rect2(ent["pos"].x - half.x, ent["pos"].y - half.y, size.x, size.y)
	var grounded = false
	for w in walls:
		if er.intersects(w):
			if ent["vel"].y > 0:
				ent["pos"].y = w.position.y - half.y
				grounded = true
			elif ent["vel"].y < 0:
				ent["pos"].y = w.position.y + w.size.y + half.y
			ent["vel"].y = 0
			er = Rect2(ent["pos"].x - half.x, ent["pos"].y - half.y, size.x, size.y)
	if is_player:
		ent["on_ground"] = grounded
	# Portal teleport
	if portal_a != null and portal_b != null:
		var pa = portal_a["pos"]
		var pb = portal_b["pos"]
		if ent["pos"].distance_to(pa) < PORTAL_RADIUS:
			_teleport(ent, pa, pb)
		elif ent["pos"].distance_to(pb) < PORTAL_RADIUS:
			_teleport(ent, pb, pa)

func _teleport(ent, from_p, to_p):
	ent["pos"] = to_p + (ent["pos"] - from_p) * 0.5
	_spawn_particles(to_p, COL_ACCENT)
	if ent == player:
		message = "Teleported!"
		message_timer = 1.0

func _compute_lasers():
	laser_paths = []
	for e in emitters:
		var path = [e["pos"]]
		var pos = e["pos"]
		var dir = e["dir"]
		var steps = 0
		while steps < 8:
			steps += 1
			var hit = false
			# Check portal
			if portal_a != null and portal_b != null:
				var pa = portal_a["pos"]
				var pb = portal_b["pos"]
				var da = _ray_to_point(pos, dir, pa)
				var db = _ray_to_point(pos, dir, pb)
				if da > 0 and da < 2000 and (db < 0 or da < db):
					path.append(pos + dir * da)
					pos = pb
					path.append(pos)
					hit = true
				elif db > 0 and db < 2000:
					path.append(pos + dir * db)
					pos = pa
					path.append(pos)
					hit = true
			if hit:
				continue
			# Check walls
			var best_t = 2000.0
			var best_n = Vector2.ZERO
			for w in walls:
				var t_hit = _ray_rect(pos, dir, w)
				if t_hit > 0 and t_hit < best_t:
					best_t = t_hit
					best_n = _rect_normal(pos + dir * t_hit, w)
			# Check targets
			for tg in targets:
				var dt = _ray_to_point(pos, dir, tg["pos"])
				if dt > 0 and dt < best_t:
					best_t = dt
					best_n = Vector2.ZERO
					tg["hit"] = true
			if best_t < 2000:
				path.append(pos + dir * best_t)
				if best_n != Vector2.ZERO:
					dir = dir.bounce(best_n)
					pos = pos + dir * 0.1
				else:
					break
			else:
				path.append(pos + dir * 2000)
				break
		laser_paths.append(path)

func _ray_to_point(origin, dir, point):
	var to_p = point - origin
	var proj = to_p.dot(dir)
	if proj < 0:
		return -1.0
	var perp = (to_p - dir * proj).length()
	if perp < PORTAL_RADIUS:
		return proj
	return -1.0

func _ray_rect(origin, dir, rect):
	var tmin = -INF
	var tmax = INF
	for i in range(2):
		var o = origin[i]
		var d = dir[i]
		var lo = rect.position[i]
		var hi = rect.position[i] + rect.size[i]
		if abs(d) < 0.0001:
			if o < lo or o > hi:
				return -1.0
		else:
			var t1 = (lo - o) / d
			var t2 = (hi - o) / d
			if t1 > t2:
				var tmp = t1
				t1 = t2
				t2 = tmp
			tmin = max(tmin, t1)
			tmax = min(tmax, t2)
			if tmin > tmax:
				return -1.0
	if tmin < 0:
		return -1.0
	return tmin

func _rect_normal(point, rect):
	var cx = rect.position.x + rect.size.x * 0.5
	var cy = rect.position.y + rect.size.y * 0.5
	var dx = (point.x - cx) / rect.size.x
	var dy = (point.y - cy) / rect.size.y
	if abs(dx) > abs(dy):
		return Vector2(sign(dx), 0)
	return Vector2(0, sign(dy))

func _draw():
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "complete":
		_draw_complete()

func _draw_title():
	draw_texture_rect(LAB_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Portal rings
	var pulse = 1.0 + sin(t * 2.0) * 0.08
	draw_set_transform(Vector2(400, 360), 0, Vector2(pulse, pulse))
	draw_texture_rect(PORTAL_RING, Rect2(-80, -80, 160, 160), false)
	draw_set_transform(Vector2(880, 360), 0, Vector2(pulse, pulse))
	draw_texture_rect(PORTAL_RING, Rect2(-80, -80, 160, 160), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Title
	draw_string(font, Vector2(0, 200), "PORTAL LAB", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 96, COL_ACCENT)
	draw_string(font, Vector2(0, 260), "A SPATIAL PUZZLE EXPERIMENT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_DIM)
	# Start button
	var btn = Rect2(490, 440, 300, 80)
	draw_rect(btn, COL_PANEL_HI)
	draw_rect(btn, COL_ACCENT, false, 4)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 52), "BEGIN TESTING", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 32, COL_TEXT)
	draw_string(font, Vector2(0, 620), "Click or press ENTER to start", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)
	draw_string(font, Vector2(0, 680), "LMB: place portal   RMB: switch portal   A/D: move   SPACE: jump   R: reset   ESC: menu", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, COL_DIM)

func _draw_play():
	draw_texture_rect(LAB_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Walls
	for w in walls:
		draw_rect(w, COL_PANEL_HI)
		draw_rect(w, COL_ACCENT, false, 3)
	# Portal surfaces highlight
	var c = chambers[chamber_index]
	for surf in c["portal_surfaces"]:
		draw_rect(surf, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.15))
		draw_rect(surf, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, 0.5), false, 2)
	# Exit
	var exit_col = COL_GOOD if exit_unlocked else COL_BAD
	draw_texture_rect(EXIT_DOOR, exit_rect, false, exit_col)
	# Emitters
	for e in emitters:
		draw_texture_rect(LASER_EMITTER, Rect2(e["pos"].x - 40, e["pos"].y - 40, 80, 80), false)
	# Targets
	for tg in targets:
		var col = COL_GOOD if tg["hit"] else COL_LASER
		draw_circle(tg["pos"], tg["r"], col)
		draw_circle(tg["pos"], tg["r"] * 0.6, COL_BG)
		draw_circle(tg["pos"], tg["r"] * 0.3, col)
	# Buttons
	for b in buttons:
		var col = COL_GOOD if b["pressed"] else COL_ACCENT2
		draw_rect(Rect2(b["pos"].x - b["w"] * 0.5, b["pos"].y - 8, b["w"], 16), col)
		draw_rect(Rect2(b["pos"].x - b["w"] * 0.5, b["pos"].y - 8, b["w"], 16), COL_BG, false, 2)
	# Lasers
	for path in laser_paths:
		for i in range(path.size() - 1):
			draw_line(path[i], path[i + 1], COL_LASER, 4)
			draw_line(path[i], path[i + 1], Color(1, 0.8, 0.8, 0.5), 2)
	# Cubes
	for cb in cubes:
		draw_texture_rect(CUBE_PROP, Rect2(cb["pos"].x - cb["size"] * 0.5, cb["pos"].y - cb["size"] * 0.5, cb["size"], cb["size"]), false)
	# Portals
	if portal_a != null:
		_draw_portal(portal_a["pos"], COL_ACCENT)
	if portal_b != null:
		_draw_portal(portal_b["pos"], COL_ACCENT2)
	# Player trail
	for i in range(player["trail"].size()):
		var p = player["trail"][i]
		var a = float(i) / player["trail"].size()
		draw_circle(p, 6, Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, a * 0.4))
	# Player
	var pp = player["pos"]
	draw_rect(Rect2(pp.x - PLAYER_W * 0.5, pp.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H), COL_ACCENT)
	draw_rect(Rect2(pp.x - PLAYER_W * 0.5, pp.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H), COL_BG, false, 3)
	draw_circle(Vector2(pp.x, pp.y - 10), 6, COL_BG)
	# Particles
	for p in particles:
		var a = p["life"] / 0.6
		draw_circle(p["pos"], 5, Color(p["col"].r, p["col"].g, p["col"].b, a))
	# HUD
	_draw_hud()

func _draw_portal(pos, col):
	var pulse = 1.0 + sin(t * 6.0) * 0.1
	draw_set_transform(pos, 0, Vector2(pulse, pulse))
	draw_texture_rect(PORTAL_RING, Rect2(-40, -40, 80, 80), false, col)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_hud():
	draw_rect(Rect2(0, 0, VIEW_W, 90), COL_PANEL)
	draw_rect(Rect2(0, 90, VIEW_W, 6), COL_ACCENT)
	var c = chambers[chamber_index]
	draw_string(font, Vector2(40, 50), c["name"], HORIZONTAL_ALIGNMENT_LEFT, 800, 28, COL_TEXT)
	draw_string(font, Vector2(40, 78), "Placing: " + placing.to_upper() + " portal", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, COL_ACCENT)
	# Status
	var status = "EXIT LOCKED"
	var scol = COL_BAD
	if exit_unlocked:
		status = "EXIT UNLOCKED"
		scol = COL_GOOD
	draw_string(font, Vector2(900, 50), status, HORIZONTAL_ALIGNMENT_RIGHT, 340, 24, scol)
	# Message
	if message_timer > 0:
		var a = min(1.0, message_timer)
		draw_rect(Rect2(340, 640, 600, 60), Color(COL_PANEL.r, COL_PANEL.g, COL_PANEL.b, 0.9 * a))
		draw_rect(Rect2(340, 640, 600, 60), Color(COL_ACCENT.r, COL_ACCENT.g, COL_ACCENT.b, a), false, 3)
		draw_string(font, Vector2(340, 678), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, a))

func _draw_complete():
	draw_texture_rect(LAB_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.5))
	var c = chambers[chamber_index]
	draw_string(font, Vector2(0, 240), "CHAMBER COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_GOOD)
	draw_string(font, Vector2(0, 320), c["name"], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_TEXT)
	var btn = Rect2(490, 420, 300, 80)
	draw_rect(btn, COL_PANEL_HI)
	draw_rect(btn, COL_ACCENT, false, 4)
	var label = "NEXT CHAMBER" if chamber_index + 1 < chambers.size() else "RETURN TO MENU"
	draw_string(font, Vector2(btn.position.x, btn.position.y + 52), label, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 28, COL_TEXT)
	draw_string(font, Vector2(0, 600), "Click or press ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)
	for p in particles:
		var a = p["life"] / 0.6
		draw_circle(p["pos"], 6, Color(p["col"].r, p["col"].g, p["col"].b, a))