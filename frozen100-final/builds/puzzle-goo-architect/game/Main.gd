extends Node2D

const TITLE_SVG = preload("res://assets/authored/goo_title.svg")
const PIPE_SVG = preload("res://assets/authored/goo_pipe.svg")
const TERRAIN_SVG = preload("res://assets/authored/goo_terrain.svg")
const BLOB_SVG = preload("res://assets/authored/goo_blob.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 900.0
const BOND_STIFF = 55.0
const BOND_DAMP = 6.0
const BOND_REST = 70.0
const BLOB_RADIUS = 26.0
const SUPPLY_X = 150.0
const SUPPLY_Y = 600.0
const SUPPLY_SPACING = 90.0

const GOO_GREEN = 0
const GOO_GRAY = 1
const GOO_PINK = 2
const GOO_RED = 3

const GOO_COLORS = [
	Color(0.30, 0.85, 0.50),
	Color(0.65, 0.70, 0.75),
	Color(0.95, 0.55, 0.75),
	Color(0.90, 0.35, 0.30),
]
const GOO_NAMES = ["Green", "Rigid", "Balloon", "Flammable"]

var state = "title"
var font = null
var t = 0.0
var frame = 0

var blobs = []
var bonds = []
var supply = []
var level_index = 0
var level_data = []
var goal_pos = Vector2(900, 200)
var goal_radius = 40.0
var goal_anim = 0.0
var wind = 0.0
var wind_timer = 0.0
var wind_phase = 0.0
var dragging = false
var drag_index = -1
var drag_pos = Vector2.ZERO
var mouse_pos = Vector2.ZERO
var placed_count = 0
var quota = 3
var saved_count = 0
var result_timer = 0.0
var result_win = false
var particles = []
var toast_text = ""
var toast_timer = 0.0
var level_name = ""
var level_hint = ""
var spikes = []
var obstacles = []
var next_blob_id = 0
var suction_anim = 0.0
var suction_blob = -1
var title_btn = Rect2(490, 440, 300, 70)
var next_btn = Rect2(490, 520, 300, 70)
var retry_btn = Rect2(490, 520, 300, 70)
var menu_btn = Rect2(490, 600, 300, 60)

func _ready():
	font = ThemeDB.fallback_font
	randomize()
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "level2":
		_start_level(1)
	elif scenario == "level3":
		_start_level(2)
	elif scenario == "level4":
		_start_level(3)
	elif scenario == "result":
		_start_level(0)
		state = "result"
		result_win = true
		saved_count = 2
	elif scenario == "title":
		state = "title"
	else:
		state = "title"

func _build_levels():
	level_data = [
		{
			"name": "First Steps",
			"hint": "Drag blobs from supply. Stack them to reach the pipe.",
			"goal": Vector2(900, 220),
			"quota": 3,
			"supply": [GOO_GREEN, GOO_GREEN, GOO_GREEN, GOO_GREEN, GOO_GREEN],
			"wind": 0.0,
			"spikes": [],
			"obstacles": [],
			"start_blobs": [Vector2(420, 560)],
		},
		{
			"name": "The Gap",
			"hint": "Bridge the gap! Green goo stretches, rigid goo holds firm.",
			"goal": Vector2(1000, 300),
			"quota": 4,
			"supply": [GOO_GREEN, GOO_GREEN, GOO_GRAY, GOO_GREEN, GOO_GRAY, GOO_GREEN],
			"wind": 0.0,
			"spikes": [],
			"obstacles": [Rect2(560, 480, 160, 240)],
			"start_blobs": [Vector2(420, 560)],
		},
		{
			"name": "Windy Heights",
			"hint": "Wind pushes sideways. Use rigid goo for a stable base.",
			"goal": Vector2(950, 180),
			"quota": 4,
			"supply": [GOO_GRAY, GOO_GREEN, GOO_GRAY, GOO_GREEN, GOO_GREEN, GOO_GRAY],
			"wind": 120.0,
			"spikes": [],
			"obstacles": [],
			"start_blobs": [Vector2(420, 560)],
		},
		{
			"name": "Spike Alley",
			"hint": "Avoid the spikes! Balloon goo floats upward.",
			"goal": Vector2(1000, 160),
			"quota": 5,
			"supply": [GOO_PINK, GOO_GREEN, GOO_PINK, GOO_GREEN, GOO_GRAY, GOO_PINK, GOO_GREEN],
			"wind": 60.0,
			"spikes": [Vector2(640, 540), Vector2(720, 540), Vector2(800, 540)],
			"obstacles": [],
			"start_blobs": [Vector2(420, 560)],
		},
	]

func _start_level(idx):
	level_index = idx
	var ld = level_data[idx]
	level_name = ld["name"]
	level_hint = ld["hint"]
	goal_pos = ld["goal"]
	quota = ld["quota"]
	wind = ld["wind"]
	spikes = ld["spikes"].duplicate()
	obstacles = ld["obstacles"].duplicate()
	blobs.clear()
	bonds.clear()
	supply.clear()
	particles.clear()
	placed_count = 0
	saved_count = 0
	suction_anim = 0.0
	suction_blob = -1
	next_blob_id = 0
	for p in ld["start_blobs"]:
		_add_blob(p, GOO_GREEN, true)
	for g in ld["supply"]:
		supply.append(g)
	state = "play"
	toast_text = level_hint
	toast_timer = 3.0

func _add_blob(pos, goo_type, anchored):
	var b = {
		"pos": pos,
		"vel": Vector2.ZERO,
		"type": goo_type,
		"anchored": anchored,
		"id": next_blob_id,
		"wobble": 0.0,
		"alive": true,
	}
	next_blob_id += 1
	blobs.append(b)
	return b

func _process(delta):
	t += delta
	frame += 1
	if toast_timer > 0:
		toast_timer -= delta
	if state == "play":
		_physics(delta)
		_check_goal(delta)
	elif state == "result":
		result_timer += delta
		_update_particles(delta)
	queue_redraw()

func _physics(delta):
	wind_phase += delta
	var gust = wind * (0.7 + 0.3 * sin(wind_phase * 1.5))
	for b in blobs:
		if not b["alive"]:
			continue
		if b["anchored"]:
			continue
		var acc = Vector2(0, GRAVITY)
		if b["type"] == GOO_PINK:
			acc.y -= GRAVITY * 1.4
		acc.x += gust
		b["vel"] += acc * delta
		b["vel"] *= 0.985
		b["pos"] += b["vel"] * delta
		b["wobble"] += delta * 4.0
		if b["pos"].y > 680:
			b["pos"].y = 680
			b["vel"].y *= -0.3
			b["vel"].x *= 0.8
		if b["pos"].x < 30:
			b["pos"].x = 30
			b["vel"].x *= -0.3
		if b["pos"].x > 1250:
			b["pos"].x = 1250
			b["vel"].x *= -0.3
		for obs in obstacles:
			if obs.has_point(b["pos"]):
				b["pos"].y = obs.position.y - BLOB_RADIUS
				b["vel"].y *= -0.2
		for sp in spikes:
			if b["pos"].distance_to(sp) < BLOB_RADIUS + 14:
				b["alive"] = false
				_spawn_particles(b["pos"], Color(0.9, 0.3, 0.3), 12)
	# bonds
	for bond in bonds:
		var a = blobs[bond["a"]]
		var b = blobs[bond["b"]]
		if not a["alive"] or not b["alive"]:
			continue
		var diff = b["pos"] - a["pos"]
		var dist = diff.length()
		if dist < 0.01:
			continue
		var dir = diff / dist
		var rest = bond["rest"]
		var stiff = bond["stiff"]
		var force = (dist - rest) * stiff
		var rel_vel = (b["vel"] - a["vel"]).dot(dir)
		force += rel_vel * BOND_DAMP
		var f = dir * force
		if not a["anchored"]:
			a["vel"] += f * delta
		if not b["anchored"]:
			b["vel"] -= f * delta
	# collision between blobs
	for i in range(blobs.size()):
		for j in range(i + 1, blobs.size()):
			var a = blobs[i]
			var b = blobs[j]
			if not a["alive"] or not b["alive"]:
				continue
			var d = b["pos"] - a["pos"]
			var dl = d.length()
			var min_d = BLOB_RADIUS * 1.6
			if dl < min_d and dl > 0.01:
				var push = (min_d - dl) * 0.5
				var nd = d / dl
				if not a["anchored"]:
					a["pos"] -= nd * push
				if not b["anchored"]:
					b["pos"] += nd * push

func _check_goal(delta):
	if suction_anim > 0:
		suction_anim -= delta
		if suction_blob >= 0 and suction_blob < blobs.size():
			var b = blobs[suction_blob]
			b["pos"] = b["pos"].lerp(goal_pos, delta * 6.0)
		if suction_anim <= 0:
			_finish_level()
		return
	for i in range(blobs.size()):
		var b = blobs[i]
		if not b["alive"]:
			continue
		if b["pos"].distance_to(goal_pos) < goal_radius + BLOB_RADIUS * 0.5:
			suction_anim = 0.8
			suction_blob = i
			goal_anim = 1.0
			_spawn_particles(goal_pos, Color(0.5, 1.0, 0.7), 20)
			return

func _finish_level():
	state = "result"
	result_win = true
	saved_count = supply.size()
	result_timer = 0.0
	_spawn_particles(goal_pos, Color(0.5, 1.0, 0.7), 30)

func _spawn_particles(pos, color, count):
	for i in range(count):
		var ang = randf() * TAU
		var spd = randf_range(80, 300)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": randf_range(0.5, 1.2),
			"max_life": 1.2,
			"color": color,
			"size": randf_range(3, 8),
		})

func _update_particles(delta):
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"].y += 400 * delta
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)

func _input(event):
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		if dragging and drag_index >= 0:
			drag_pos = event.position
	elif event is InputEventMouseButton:
		mouse_pos = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_press(event.position)
			else:
				_on_release(event.position)
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			_on_key(event.keycode)

func _on_key(key):
	if key == KEY_ESCAPE:
		if state == "play" or state == "result":
			state = "title"
		elif state == "title":
			pass
	elif key == KEY_ENTER or key == KEY_SPACE:
		if state == "title":
			_start_level(0)
		elif state == "result":
			_advance_level()

func _on_press(pos):
	if state == "title":
		if title_btn.has_point(pos):
			_start_level(0)
		return
	if state == "result":
		if next_btn.has_point(pos):
			_advance_level()
		elif menu_btn.has_point(pos):
			state = "title"
		return
	if state == "play":
		# check supply
		for i in range(supply.size()):
			var sp = _supply_pos(i)
			if pos.distance_to(sp) < 40:
				dragging = true
				drag_index = i
				drag_pos = pos
				return
		# check existing blobs for drag
		for i in range(blobs.size()):
			var b = blobs[i]
			if b["alive"] and pos.distance_to(b["pos"]) < BLOB_RADIUS + 8:
				if not b["anchored"]:
					dragging = true
					drag_index = -1 - i
					drag_pos = pos
					return

func _on_release(pos):
	if not dragging:
		return
	dragging = false
	if drag_index >= 0 and drag_index < supply.size():
		# placing from supply
		var goo_type = supply[drag_index]
		var place_pos = pos
		if place_pos.y > 660:
			place_pos.y = 660
		if place_pos.x < 60:
			place_pos.x = 60
		if place_pos.x > 1220:
			place_pos.x = 1220
		var nb = _add_blob(place_pos, goo_type, false)
		supply.remove_at(drag_index)
		placed_count += 1
		_auto_bond(nb)
		_spawn_particles(place_pos, GOO_COLORS[goo_type], 8)
	elif drag_index < -1:
		var bi = -1 - drag_index
		if bi < blobs.size():
			var b = blobs[bi]
			b["pos"] = pos
			b["vel"] = Vector2.ZERO
	drag_index = -1

func _auto_bond(new_blob):
	var max_dist = 160.0
	var candidates = []
	for b in blobs:
		if b == new_blob or not b["alive"]:
			continue
		var d = b["pos"].distance_to(new_blob["pos"])
		if d < max_dist:
			candidates.append({"blob": b, "dist": d})
	candidates.sort_custom(func(a, b): return a["dist"] < b["dist"])
	var count = 0
	for c in candidates:
		if count >= 3:
			break
		var other = c["blob"]
		var stiff = BOND_STIFF
		var rest = BOND_REST
		if new_blob["type"] == GOO_GRAY or other["type"] == GOO_GRAY:
			stiff = BOND_STIFF * 2.5
			rest = BOND_REST * 0.85
		if new_blob["type"] == GOO_PINK or other["type"] == GOO_PINK:
			stiff = BOND_STIFF * 0.6
		bonds.append({
			"a": blobs.find(new_blob),
			"b": blobs.find(other),
			"rest": rest,
			"stiff": stiff,
		})
		count += 1

func _advance_level():
	if level_index + 1 < level_data.size():
		_start_level(level_index + 1)
	else:
		state = "title"

func _supply_pos(i):
	return Vector2(SUPPLY_X + i * SUPPLY_SPACING, SUPPLY_Y)

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()

func _draw_title():
	draw_texture_rect(TITLE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var bob = sin(t * 2.0) * 8.0
	draw_string(font, Vector2(0, 180 + bob), "GOO ARCHITECT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color(0.9, 1.0, 0.9))
	draw_string(font, Vector2(0, 240), "Build with living putty", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.7, 0.9, 0.8))
	# button
	var btn_col = Color(0.18, 0.7, 0.4) if title_btn.has_point(mouse_pos) else Color(0.15, 0.55, 0.32)
	draw_rect(title_btn, btn_col)
	draw_rect(title_btn, Color(0.5, 1.0, 0.7), false, 3.0)
	draw_string(font, Vector2(title_btn.position.x, title_btn.position.y + 48), "START BUILDING", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 30, Color.WHITE)
	draw_string(font, Vector2(0, 680), "Drag blobs from supply to build. Reach the pipe!", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.8, 0.7))

func _draw_play():
	# sky gradient
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.12, 0.18, 0.28))
	# stars
	for i in range(40):
		var sx = fmod(i * 137.0, VIEW_W)
		var sy = fmod(i * 89.0, 400.0)
		draw_circle(Vector2(sx, sy), 1.5, Color(1, 1, 1, 0.3))
	# terrain
	draw_texture_rect(TERRAIN_SVG, Rect2(0, 520, VIEW_W, 200), false)
	# obstacles
	for obs in obstacles:
		draw_rect(obs, Color(0.25, 0.2, 0.18))
		draw_rect(obs, Color(0.4, 0.32, 0.28), false, 3.0)
	# spikes
	for sp in spikes:
		var pts = PackedVector2Array([
			sp + Vector2(-14, 14),
			sp + Vector2(0, -18),
			sp + Vector2(14, 14),
		])
		draw_colored_polygon(pts, Color(0.8, 0.2, 0.2))
		draw_polyline(pts, Color(1.0, 0.4, 0.3), 2.0)
	# goal pipe
	var gp = goal_pos
	var pulse = 1.0 + sin(t * 3.0) * 0.08
	draw_circle(gp, goal_radius * 1.6 * pulse, Color(0.3, 1.0, 0.6, 0.15))
	draw_texture_rect(PIPE_SVG, Rect2(gp.x - 50, gp.y - 50, 100, 100), false)
	# bonds
	for bond in bonds:
		var a = blobs[bond["a"]]
		var b = blobs[bond["b"]]
		if not a["alive"] or not b["alive"]:
			continue
		var col = Color(0.4, 0.9, 0.6, 0.6)
		if a["type"] == GOO_GRAY or b["type"] == GOO_GRAY:
			col = Color(0.7, 0.75, 0.8, 0.7)
		elif a["type"] == GOO_PINK or b["type"] == GOO_PINK:
			col = Color(0.95, 0.6, 0.8, 0.6)
		draw_line(a["pos"], b["pos"], col, 6.0)
	# blobs
	for b in blobs:
		if not b["alive"]:
			continue
		_draw_blob(b["pos"], b["type"], b["wobble"])
	# supply area
	draw_rect(Rect2(20, 560, 500, 140), Color(0.1, 0.15, 0.2, 0.8))
	draw_rect(Rect2(20, 560, 500, 140), Color(0.3, 0.5, 0.4), false, 2.0)
	draw_string(font, Vector2(30, 585), "SUPPLY", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, Color(0.6, 0.9, 0.7))
	for i in range(supply.size()):
		var sp = _supply_pos(i)
		_draw_blob(sp, supply[i], t * 2.0 + i)
	# dragging ghost
	if dragging and drag_index >= 0 and drag_index < supply.size():
		_draw_blob(drag_pos, supply[drag_index], t * 4.0)
		# show bond preview
		for b in blobs:
			if b["alive"] and b["pos"].distance_to(drag_pos) < 160:
				draw_line(drag_pos, b["pos"], Color(0.5, 1.0, 0.7, 0.4), 3.0)
	# particles
	for p in particles:
		var alpha = p["life"] / p["max_life"]
		draw_circle(p["pos"], p["size"] * alpha, Color(p["color"], alpha))
	# HUD
	_draw_hud()
	# toast
	if toast_timer > 0:
		var alpha = min(1.0, toast_timer)
		draw_rect(Rect2(240, 80, 800, 50), Color(0.1, 0.2, 0.15, 0.85 * alpha))
		draw_rect(Rect2(240, 80, 800, 50), Color(0.4, 0.9, 0.6, alpha), false, 2.0)
		draw_string(font, Vector2(240, 114), toast_text, HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(0.9, 1.0, 0.9, alpha))

func _draw_blob(pos, goo_type, wobble):
	var r = BLOB_RADIUS
	var squash = 1.0 + sin(wobble) * 0.08
	var col = GOO_COLORS[goo_type]
	# shadow
	draw_circle(pos + Vector2(0, r * 0.8), r * 0.7, Color(0, 0, 0, 0.2))
	# body
	draw_circle(pos, r * squash, col)
	draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color(1, 1, 1, 0.25))
	# outline
	draw_arc(pos, r * squash, 0, TAU, 24, col.darkened(0.4), 3.0)
	# eyes
	var eye_off = r * 0.35
	draw_circle(pos + Vector2(-eye_off, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(pos + Vector2(eye_off, -r * 0.2), r * 0.22, Color.WHITE)
	draw_circle(pos + Vector2(-eye_off, -r * 0.2), r * 0.11, Color(0.1, 0.1, 0.15))
	draw_circle(pos + Vector2(eye_off, -r * 0.2), r * 0.11, Color(0.1, 0.1, 0.15))
	# mouth
	draw_arc(pos + Vector2(0, r * 0.15), r * 0.25, 0.2, PI - 0.2, 8, col.darkened(0.5), 2.5)

func _draw_hud():
	# top bar
	draw_rect(Rect2(0, 0, VIEW_W, 60), Color(0.08, 0.12, 0.16, 0.9))
	draw_rect(Rect2(0, 58, VIEW_W, 3), Color(0.3, 0.7, 0.5))
	draw_string(font, Vector2(20, 40), "Level %d: %s" % [level_index + 1, level_name], HORIZONTAL_ALIGNMENT_LEFT, 500, 26, Color(0.9, 1.0, 0.9))
	draw_string(font, Vector2(700, 40), "Blobs: %d" % supply.size(), HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.7, 0.9, 0.8))
	draw_string(font, Vector2(900, 40), "Quota: %d" % quota, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.7, 0.9, 0.8))
	if wind != 0:
		var wind_dir = ">>" if wind > 0 else "<<"
		draw_string(font, Vector2(1100, 40), "Wind %s" % wind_dir, HORIZONTAL_ALIGNMENT_LEFT, 160, 22, Color(0.6, 0.8, 1.0))
	# goo type legend
	var lx = 20
	var ly = 540
	for i in range(4):
		draw_circle(Vector2(lx + i * 120, ly), 10, GOO_COLORS[i])
		draw_string(font, Vector2(lx + i * 120 + 16, ly + 8), GOO_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, 100, 18, Color(0.7, 0.8, 0.75))

func _draw_result():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.08, 0.12, 0.18))
	# decorative
	for i in range(30):
		var sx = fmod(i * 173.0 + t * 20.0, VIEW_W)
		var sy = fmod(i * 97.0, VIEW_H)
		draw_circle(Vector2(sx, sy), 2, Color(0.5, 1.0, 0.7, 0.2))
	# particles
	for p in particles:
		var alpha = p["life"] / p["max_life"]
		draw_circle(p["pos"], p["size"] * alpha, Color(p["color"], alpha))
	# panel
	var panel = Rect2(340, 120, 600, 480)
	draw_rect(panel, Color(0.12, 0.2, 0.16))
	draw_rect(panel, Color(0.4, 0.9, 0.6), false, 3.0)
	# title
	draw_string(font, Vector2(340, 200), "LEVEL COMPLETE!", HORIZONTAL_ALIGNMENT_CENTER, 600, 44, Color(0.6, 1.0, 0.7))
	draw_string(font, Vector2(340, 260), level_name, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.8, 0.9, 0.85))
	# stats
	draw_string(font, Vector2(340, 330), "Blobs saved: %d" % saved_count, HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(0.9, 1.0, 0.9))
	var bonus = ""
	if saved_count >= quota:
		bonus = "PERFECT! Bonus recognition!"
	elif saved_count > 0:
		bonus = "Good efficiency!"
	else:
		bonus = "Level cleared!"
	draw_string(font, Vector2(340, 380), bonus, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1.0, 0.9, 0.5))
	# buttons
	var is_last = level_index + 1 >= level_data.size()
	var next_label = "BACK TO TITLE" if is_last else "NEXT LEVEL"
	var nb_col = Color(0.18, 0.7, 0.4) if next_btn.has_point(mouse_pos) else Color(0.15, 0.55, 0.32)
	draw_rect(next_btn, nb_col)
	draw_rect(next_btn, Color(0.5, 1.0, 0.7), false, 3.0)
	draw_string(font, Vector2(next_btn.position.x, next_btn.position.y + 46), next_label, HORIZONTAL_ALIGNMENT_CENTER, next_btn.size.x, 28, Color.WHITE)
	var mb_col = Color(0.3, 0.3, 0.35) if menu_btn.has_point(mouse_pos) else Color(0.2, 0.2, 0.25)
	draw_rect(menu_btn, mb_col)
	draw_rect(menu_btn, Color(0.6, 0.6, 0.7), false, 2.0)
	draw_string(font, Vector2(menu_btn.position.x, menu_btn.position.y + 40), "TITLE SCREEN", HORIZONTAL_ALIGNMENT_CENTER, menu_btn.size.x, 24, Color(0.8, 0.8, 0.9))