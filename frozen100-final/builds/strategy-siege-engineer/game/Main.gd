extends Node2D

const W = 1280.0
const H = 720.0
const GRAVITY = 520.0
const GROUND_Y = 600.0

const SVG_TREBUCHET = preload("res://assets/authored/trebuchet.svg")
const SVG_CASTLE = preload("res://assets/authored/castle.svg")
const SVG_BANNER = preload("res://assets/authored/banner.svg")

var font: Font
var state: String = "title"
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var level_index: int = 0
var levels: Array = []
var blocks: Array = []
var projectiles: Array = []
var particles: Array = []
var shots_left: int = 0
var shots_used: int = 0
var total_blocks: int = 0
var destroyed_blocks: int = 0
var wind: float = 0.0
var stars: int = 0
var message: String = ""
var message_timer: float = 0.0

var weapon_index: int = 0
var weapons: Array = []
var angle: float = 45.0
var power: float = 0.7
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_cur: Vector2 = Vector2.ZERO
var launch_pos: Vector2 = Vector2(140, 520)

var result_timer: float = 0.0
var level_complete: bool = false
var level_failed: bool = false

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_setup_weapons()
	_setup_levels()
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
	elif scenario == "result":
		_start_level(0)
		shots_used = 2
		destroyed_blocks = total_blocks
		_finish_level(true)
	else:
		state = "title"

func _setup_weapons() -> void:
	weapons = [
		{"name": "Trebuchet", "speed": 620.0, "weight": 1.0, "blast": 70.0, "color": Color(0.85, 0.55, 0.25)},
		{"name": "Ballista", "speed": 900.0, "weight": 0.6, "blast": 40.0, "color": Color(0.55, 0.75, 0.95)},
		{"name": "Catapult", "speed": 720.0, "weight": 1.4, "blast": 95.0, "color": Color(0.75, 0.35, 0.35)},
	]

func _setup_levels() -> void:
	levels = [
		{
			"name": "Outer Wall",
			"shots": 4,
			"threshold": 0.6,
			"wind": 0.0,
			"blocks": _make_wall_layout(1),
		},
		{
			"name": "Twin Towers",
			"shots": 5,
			"threshold": 0.65,
			"wind": 40.0,
			"blocks": _make_wall_layout(2),
		},
		{
			"name": "Iron Keep",
			"shots": 6,
			"threshold": 0.7,
			"wind": -60.0,
			"blocks": _make_wall_layout(3),
		},
	]

func _make_wall_layout(kind: int) -> Array:
	var arr: Array = []
	var base_x = 820.0
	var base_y = GROUND_Y
	if kind == 1:
		for row in range(4):
			for col in range(6):
				arr.append({"x": base_x + col * 44, "y": base_y - 40 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
		for row in range(2):
			for col in range(2):
				arr.append({"x": base_x + 100 + col * 44, "y": base_y - 200 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
	elif kind == 2:
		for row in range(5):
			for col in range(3):
				arr.append({"x": base_x + col * 44, "y": base_y - 40 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
		for row in range(5):
			for col in range(3):
				arr.append({"x": base_x + 200 + col * 44, "y": base_y - 40 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
		for col in range(3):
			arr.append({"x": base_x + 88 + col * 44, "y": base_y - 240, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
	else:
		for row in range(6):
			for col in range(8):
				var armor = 0.5 if row >= 4 else 0.0
				arr.append({"x": base_x + col * 44, "y": base_y - 40 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": armor})
		for row in range(3):
			for col in range(2):
				arr.append({"x": base_x + 130 + col * 44, "y": base_y - 280 - row * 40, "w": 40, "h": 36, "hp": 100.0, "max": 100.0, "armor": 0.0})
	return arr

func _start_level(idx: int) -> void:
	level_index = idx
	var lv = levels[idx]
	blocks = []
	for b in lv["blocks"]:
		blocks.append(b.duplicate())
	total_blocks = blocks.size()
	destroyed_blocks = 0
	shots_left = lv["shots"]
	shots_used = 0
	wind = lv["wind"]
	projectiles = []
	particles = []
	level_complete = false
	level_failed = false
	result_timer = 0.0
	message = ""
	message_timer = 0.0
	angle = 45.0
	power = 0.7
	weapon_index = 0
	state = "play"

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0.0:
		message_timer -= delta
	if state == "play":
		_update_play(delta)
	elif state == "result":
		result_timer += delta
	_update_particles(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	for p in projectiles:
		if p["alive"]:
			p["vel"].y += GRAVITY * delta
			p["vel"].x += wind * delta
			p["pos"] += p["vel"] * delta
			if p["pos"].y >= GROUND_Y - 6:
				_impact(p)
			elif p["pos"].x > W + 40 or p["pos"].x < -40:
				p["alive"] = false
			else:
				_check_block_hit(p)
	var any_alive = false
	for p in projectiles:
		if p["alive"]:
			any_alive = true
	if not any_alive and projectiles.size() > 0:
		projectiles.clear()
		_after_shot()

func _check_block_hit(p: Dictionary) -> void:
	for b in blocks:
		if b["hp"] <= 0:
			continue
		var r = Rect2(b["x"], b["y"], b["w"], b["h"])
		if r.has_point(p["pos"]):
			_impact(p)
			return

func _impact(p: Dictionary) -> void:
	p["alive"] = false
	var blast = p["blast"]
	var dmg = 60.0 * p["weight"]
	var cx = p["pos"].x
	var cy = p["pos"].y
	for b in blocks:
		if b["hp"] <= 0:
			continue
		var bx = b["x"] + b["w"] * 0.5
		var by = b["y"] + b["h"] * 0.5
		var d = Vector2(bx - cx, by - cy).length()
		if d < blast:
			var falloff = 1.0 - d / blast
			var applied = dmg * falloff * (1.0 - b["armor"])
			b["hp"] -= applied
			if b["hp"] <= 0:
				destroyed_blocks += 1
				_spawn_debris(bx, by)
	_spawn_debris(cx, cy)
	_spawn_debris(cx, cy)
	_collapse_check()

func _collapse_check() -> void:
	var changed = true
	var guard = 0
	while changed and guard < 8:
		changed = false
		guard += 1
		for b in blocks:
			if b["hp"] <= 0:
				continue
			var supported = false
			if b["y"] + b["h"] >= GROUND_Y - 2:
				supported = true
			else:
				for o in blocks:
					if o == b or o["hp"] <= 0:
						continue
					if abs(o["x"] - b["x"]) < b["w"] * 0.9 and abs((o["y"] + o["h"]) - b["y"]) < 6:
						supported = true
						break
			if not supported:
				b["hp"] -= 40.0
				if b["hp"] <= 0:
					destroyed_blocks += 1
					_spawn_debris(b["x"] + b["w"] * 0.5, b["y"] + b["h"] * 0.5)
					changed = true

func _spawn_debris(x: float, y: float) -> void:
	for i in range(6):
		particles.append({
			"pos": Vector2(x + rng.randf_range(-10, 10), y + rng.randf_range(-10, 10)),
			"vel": Vector2(rng.randf_range(-120, 120), rng.randf_range(-200, -40)),
			"life": rng.randf_range(0.5, 1.2),
			"max": 1.2,
			"color": Color(0.7, 0.65, 0.55),
		})

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["vel"].y += 400.0 * delta
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)

func _after_shot() -> void:
	var ratio = float(destroyed_blocks) / float(max(1, total_blocks))
	var threshold = levels[level_index]["threshold"]
	if ratio >= threshold:
		_finish_level(true)
	elif shots_left <= 0:
		_finish_level(false)

func _finish_level(win: bool) -> void:
	state = "result"
	level_complete = win
	level_failed = not win
	result_timer = 0.0
	var ratio = float(destroyed_blocks) / float(max(1, total_blocks))
	if win:
		if shots_used <= 2:
			stars = 3
		elif shots_used <= 3:
			stars = 2
		else:
			stars = 1
	else:
		stars = 0

func _fire() -> void:
	if shots_left <= 0:
		return
	var w = weapons[weapon_index]
	var rad = deg_to_rad(angle)
	var speed = w["speed"] * power
	var vel = Vector2(cos(rad) * speed, -sin(rad) * speed)
	projectiles.append({
		"pos": launch_pos + Vector2(30, -20),
		"vel": vel,
		"alive": true,
		"blast": w["blast"],
		"weight": w["weight"],
		"color": w["color"],
	})
	shots_left -= 1
	shots_used += 1
	message = "FIRE!"
	message_timer = 0.8

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_mouse_down(event.position)
			else:
				_on_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		if dragging:
			drag_cur = event.position

func _handle_key(kc: int) -> void:
	if state == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			_start_level(0)
		return
	if state == "result":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			if level_complete and level_index + 1 < levels.size():
				_start_level(level_index + 1)
			else:
				state = "title"
		elif kc == KEY_ESCAPE:
			state = "title"
		return
	if state == "play":
		if kc == KEY_1:
			weapon_index = 0
		elif kc == KEY_2:
			weapon_index = 1
		elif kc == KEY_3:
			weapon_index = 2
		elif kc == KEY_UP:
			angle = min(85.0, angle + 3.0)
		elif kc == KEY_DOWN:
			angle = max(5.0, angle - 3.0)
		elif kc == KEY_RIGHT:
			power = min(1.0, power + 0.05)
		elif kc == KEY_LEFT:
			power = max(0.2, power - 0.05)
		elif kc == KEY_SPACE:
			_fire()
		elif kc == KEY_ESCAPE:
			state = "title"

func _on_mouse_down(pos: Vector2) -> void:
	if state == "title":
		_start_level(0)
		return
	if state == "result":
		if level_complete and level_index + 1 < levels.size():
			_start_level(level_index + 1)
		else:
			state = "title"
		return
	if state == "play":
		if pos.y > 620:
			if pos.x < 200:
				weapon_index = 0
			elif pos.x < 400:
				weapon_index = 1
			elif pos.x < 600:
				weapon_index = 2
			elif pos.x > 1100:
				_fire()
			return
		dragging = true
		drag_start = pos
		drag_cur = pos

func _on_mouse_up(pos: Vector2) -> void:
	if dragging:
		dragging = false
		var d = drag_start - pos
		if d.length() > 20:
			angle = clamp(rad_to_deg(atan2(d.y, d.x)), 5.0, 85.0)
			power = clamp(d.length() / 300.0, 0.2, 1.0)

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()

func _draw_title() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.12, 0.16, 0.22))
	for i in range(20):
		var y = i * 40.0
		draw_rect(Rect2(0, y, W, 20), Color(0.14, 0.18, 0.24))
	draw_rect(Rect2(0, 560, W, 160), Color(0.18, 0.22, 0.16))
	draw_rect(Rect2(0, 560, W, 8), Color(0.28, 0.32, 0.22))
	draw_texture_rect(SVG_CASTLE, Rect2(760, 260, 480, 320), false)
	draw_texture_rect(SVG_TREBUCHET, Rect2(120, 340, 320, 240), false)
	draw_texture_rect(SVG_BANNER, Rect2(560, 120, 200, 120), false)
	draw_string(font, Vector2(0, 200), "SIEGE ENGINEER", HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(0, 260), "Demolish the castle. Count every shot.", HORIZONTAL_ALIGNMENT_CENTER, W, 26, Color(0.8, 0.82, 0.85))
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(font, Vector2(0, 660), "PRESS ENTER OR CLICK TO BEGIN", HORIZONTAL_ALIGNMENT_CENTER, W, 30, Color(0.95, 0.85, 0.55, pulse))

func _draw_play() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.55, 0.68, 0.82))
	draw_rect(Rect2(0, 0, W, 300), Color(0.62, 0.74, 0.86))
	draw_rect(Rect2(0, GROUND_Y, W, H - GROUND_Y), Color(0.32, 0.42, 0.24))
	draw_rect(Rect2(0, GROUND_Y, W, 6), Color(0.22, 0.30, 0.16))
	for i in range(12):
		var gx = i * 110.0 + 20
		draw_rect(Rect2(gx, GROUND_Y + 20, 60, 4), Color(0.26, 0.36, 0.20))
	draw_texture_rect(SVG_CASTLE, Rect2(760, 280, 480, 320), false)
	draw_texture_rect(SVG_TREBUCHET, Rect2(20, 380, 240, 180), false)
	for b in blocks:
		if b["hp"] <= 0:
			continue
		var ratio = b["hp"] / b["max"]
		var col = Color(0.72, 0.68, 0.58)
		if b["armor"] > 0.0:
			col = Color(0.55, 0.58, 0.65)
		if ratio < 0.5:
			col = col.darkened(0.25)
		draw_rect(Rect2(b["x"], b["y"], b["w"], b["h"]), col)
		draw_rect(Rect2(b["x"], b["y"], b["w"], b["h"]), Color(0.25, 0.22, 0.18), false, 2.0)
		if ratio < 0.7:
			draw_line(Vector2(b["x"] + 6, b["y"] + 8), Vector2(b["x"] + b["w"] - 8, b["y"] + b["h"] - 6), Color(0.2, 0.18, 0.15), 2.0)
	for p in particles:
		var a = clamp(p["life"] / p["max"], 0.0, 1.0)
		draw_circle(p["pos"], 4.0, Color(p["color"].r, p["color"].g, p["color"].b, a))
	for p in projectiles:
		if p["alive"]:
			draw_circle(p["pos"], 8.0, p["color"])
			draw_circle(p["pos"], 4.0, Color(1, 1, 1, 0.6))
	_draw_trajectory()
	_draw_hud()
	if message_timer > 0.0:
		draw_string(font, Vector2(0, 340), message, HORIZONTAL_ALIGNMENT_CENTER, W, 48, Color(1, 0.9, 0.5, clamp(message_timer, 0.0, 1.0)))

func _draw_trajectory() -> void:
	var w = weapons[weapon_index]
	var rad = deg_to_rad(angle)
	var speed = w["speed"] * power
	var pos = launch_pos + Vector2(30, -20)
	var vel = Vector2(cos(rad) * speed, -sin(rad) * speed)
	var prev = pos
	for i in range(60):
		vel.y += GRAVITY * 0.03
		vel.x += wind * 0.03
		pos += vel * 0.03
		if pos.y > GROUND_Y:
			break
		draw_circle(pos, 3.0, Color(1, 1, 1, 0.5))
		prev = pos

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, W, 70), Color(0.12, 0.10, 0.08, 0.85))
	draw_rect(Rect2(0, 68, W, 4), Color(0.55, 0.42, 0.22))
	var lv = levels[level_index]
	draw_string(font, Vector2(24, 44), "LEVEL %d: %s" % [level_index + 1, lv["name"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(560, 44), "SHOTS: %d" % shots_left, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.95, 0.85, 0.55))
	var ratio = float(destroyed_blocks) / float(max(1, total_blocks))
	draw_string(font, Vector2(760, 44), "DESTRUCTION: %d%%" % int(ratio * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.95, 0.85, 0.55))
	draw_rect(Rect2(760, 52, 300, 10), Color(0.2, 0.2, 0.2))
	draw_rect(Rect2(760, 52, 300 * ratio, 10), Color(0.85, 0.55, 0.25))
	if abs(wind) > 1.0:
		var wdir = ">>" if wind > 0 else "<<"
		draw_string(font, Vector2(1080, 44), "WIND %s %d" % [wdir, int(abs(wind))], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.85, 0.95))
	draw_rect(Rect2(0, 620, W, 100), Color(0.12, 0.10, 0.08, 0.9))
	draw_rect(Rect2(0, 620, W, 4), Color(0.55, 0.42, 0.22))
	for i in range(weapons.size()):
		var r = Rect2(20 + i * 200, 636, 180, 68)
		var active = i == weapon_index
		draw_rect(r, Color(0.25, 0.20, 0.14) if active else Color(0.16, 0.14, 0.10))
		draw_rect(r, Color(0.85, 0.65, 0.30) if active else Color(0.35, 0.30, 0.22), false, 3.0)
		draw_string(font, Vector2(r.position.x + 12, r.position.y + 30), "%d. %s" % [i + 1, weapons[i]["name"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.85, 0.55) if active else Color(0.7, 0.65, 0.55))
		draw_string(font, Vector2(r.position.x + 12, r.position.y + 56), "Blast %d" % int(weapons[i]["blast"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 0.55, 0.45))
	draw_string(font, Vector2(640, 660), "ANGLE: %d" % int(angle), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.85, 0.55))
	draw_string(font, Vector2(640, 690), "POWER: %d%%" % int(power * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.95, 0.85, 0.55))
	var fire_r = Rect2(1100, 636, 160, 68)
	draw_rect(fire_r, Color(0.55, 0.20, 0.15))
	draw_rect(fire_r, Color(0.95, 0.65, 0.30), false, 3.0)
	draw_string(font, Vector2(fire_r.position.x, fire_r.position.y + 44), "FIRE!", HORIZONTAL_ALIGNMENT_CENTER, fire_r.size.x, 32, Color(1, 0.95, 0.8))
	if dragging:
		draw_line(drag_start, drag_cur, Color(1, 1, 1, 0.7), 3.0)
		draw_circle(drag_cur, 8.0, Color(1, 0.9, 0.5))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.10, 0.12, 0.16))
	draw_rect(Rect2(0, 0, W, 200), Color(0.14, 0.16, 0.20))
	draw_texture_rect(SVG_BANNER, Rect2(540, 40, 200, 120), false)
	var title = "VICTORY!" if level_complete else "DEFEAT"
	var col = Color(0.95, 0.85, 0.45) if level_complete else Color(0.85, 0.35, 0.30)
	draw_string(font, Vector2(0, 240), title, HORIZONTAL_ALIGNMENT_CENTER, W, 64, col)
	var ratio = float(destroyed_blocks) / float(max(1, total_blocks))
	draw_string(font, Vector2(0, 320), "Destruction: %d%%" % int(ratio * 100), HORIZONTAL_ALIGNMENT_CENTER, W, 32, Color(0.85, 0.85, 0.85))
	draw_string(font, Vector2(0, 370), "Shots Used: %d" % shots_used, HORIZONTAL_ALIGNMENT_CENTER, W, 32, Color(0.85, 0.85, 0.85))
	for i in range(3):
		var cx = W * 0.5 - 100 + i * 100
		var filled = i < stars
		var c = Color(0.95, 0.80, 0.30) if filled else Color(0.30, 0.30, 0.30)
		_draw_star(Vector2(cx, 460), 36, c)
	var prompt = "PRESS ENTER TO CONTINUE" if level_complete and level_index + 1 < levels.size() else "PRESS ENTER TO RETURN"
	draw_string(font, Vector2(0, 620), prompt, HORIZONTAL_ALIGNMENT_CENTER, W, 28, Color(0.95, 0.85, 0.55))

func _draw_star(c: Vector2, r: float, col: Color) -> void:
	var pts = PackedVector2Array()
	for i in range(10):
		var ang = -PI / 2 + i * PI / 5
		var rad = r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, col)