extends Node2D

const BIKE_SVG = preload("res://assets/authored/bike.svg")
const RIDER_SVG = preload("res://assets/authored/rider.svg")
const RAMP_SVG = preload("res://assets/authored/ramp.svg")
const BARREL_SVG = preload("res://assets/authored/barrel.svg")
const FLAG_SVG = preload("res://assets/authored/flag.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1400.0
const GROUND_Y = 600.0

enum Screen { TITLE, LEVEL_SELECT, PLAY, RESULT }

var screen: int = Screen.TITLE
var font: Font
var t: float = 0.0
var frame_count: int = 0

# Level data
var levels: Array = []
var current_level: int = 0
var unlocked: int = 1
var medals: Dictionary = {}
var best_times: Dictionary = {}
var flawless: Dictionary = {}

# Bike state
var bike_pos: Vector2 = Vector2(200, 500)
var bike_vel: Vector2 = Vector2.ZERO
var bike_angle: float = 0.0
var bike_angvel: float = 0.0
var wheel_rot: float = 0.0
var throttle: float = 0.0
var lean: float = 0.0
var on_ground: bool = false
var crashed: bool = false
var crash_timer: float = 0.0
var crash_vel: Vector2 = Vector2.ZERO
var crash_angle: float = 0.0
var crash_angvel: float = 0.0
var rider_offset: Vector2 = Vector2.ZERO

# Level runtime
var level_time: float = 0.0
var faults: int = 0
var checkpoint_x: float = 200.0
var finish_x: float = 3000.0
var obstacles: Array = []
var checkpoints: Array = []
var particles: Array = []
var camera_x: float = 0.0
var level_started: bool = false
var level_complete: bool = false
var result_timer: float = 0.0
var medal_earned: String = ""
var star_earned: bool = false

# Input
var keys: Dictionary = {}

# Buttons
var title_buttons: Array = []
var select_buttons: Array = []
var result_buttons: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_levels()
	_parse_scenario()
	title_buttons = [
		{"rect": Rect2(490, 420, 300, 64), "label": "PLAY", "action": "play"},
		{"rect": Rect2(490, 500, 300, 64), "label": "LEVEL SELECT", "action": "select"},
	]
	_build_select_buttons()
	result_buttons = [
		{"rect": Rect2(390, 560, 220, 64), "label": "RETRY", "action": "retry"},
		{"rect": Rect2(670, 560, 220, 64), "label": "MENU", "action": "menu"},
	]

func _build_levels() -> void:
	levels = [
		{"name": "First Kick", "tier": 0, "len": 2400, "gold": 8.0, "silver": 12.0, "bronze": 18.0, "obs": [
			{"type": "ramp", "x": 700, "w": 200, "h": 120},
			{"type": "ramp", "x": 1400, "w": 240, "h": 160},
		], "cps": [1200]},
		{"name": "Barrel Run", "tier": 0, "len": 2600, "gold": 10.0, "silver": 14.0, "bronze": 20.0, "obs": [
			{"type": "barrel", "x": 800, "y": 560},
			{"type": "barrel", "x": 1100, "y": 560},
			{"type": "ramp", "x": 1600, "w": 220, "h": 140},
		], "cps": [1300]},
		{"name": "Gap Jump", "tier": 0, "len": 2800, "gold": 11.0, "silver": 15.0, "bronze": 22.0, "obs": [
			{"type": "gap", "x": 900, "w": 200},
			{"type": "ramp", "x": 1500, "w": 260, "h": 180},
			{"type": "barrel", "x": 2100, "y": 560},
		], "cps": [1400]},
		{"name": "Steep Climb", "tier": 0, "len": 3000, "gold": 13.0, "silver": 18.0, "bronze": 25.0, "obs": [
			{"type": "ramp", "x": 800, "w": 300, "h": 220},
			{"type": "ramp", "x": 1700, "w": 280, "h": 200},
			{"type": "barrel", "x": 2300, "y": 560},
		], "cps": [1500]},
		{"name": "Double Trouble", "tier": 0, "len": 3200, "gold": 14.0, "silver": 20.0, "bronze": 28.0, "obs": [
			{"type": "ramp", "x": 700, "w": 200, "h": 140},
			{"type": "gap", "x": 1200, "w": 180},
			{"type": "ramp", "x": 1800, "w": 240, "h": 180},
			{"type": "barrel", "x": 2400, "y": 560},
		], "cps": [1600]},
		{"name": "Pendulum Alley", "tier": 1, "len": 3000, "gold": 15.0, "silver": 21.0, "bronze": 30.0, "obs": [
			{"type": "pendulum", "x": 900, "y": 300},
			{"type": "pendulum", "x": 1400, "y": 300},
			{"type": "ramp", "x": 2000, "w": 240, "h": 160},
		], "cps": [1500]},
		{"name": "Seesaw City", "tier": 1, "len": 3200, "gold": 16.0, "silver": 22.0, "bronze": 32.0, "obs": [
			{"type": "seesaw", "x": 900, "w": 300},
			{"type": "seesaw", "x": 1600, "w": 300},
			{"type": "barrel", "x": 2300, "y": 560},
		], "cps": [1600]},
		{"name": "Crumbling Path", "tier": 1, "len": 3400, "gold": 17.0, "silver": 24.0, "bronze": 34.0, "obs": [
			{"type": "crumble", "x": 900, "w": 200},
			{"type": "crumble", "x": 1300, "w": 200},
			{"type": "ramp", "x": 1900, "w": 260, "h": 180},
		], "cps": [1700]},
		{"name": "Moving Target", "tier": 1, "len": 3400, "gold": 18.0, "silver": 25.0, "bronze": 36.0, "obs": [
			{"type": "moving", "x": 900, "w": 200},
			{"type": "moving", "x": 1500, "w": 200},
			{"type": "barrel", "x": 2200, "y": 560},
		], "cps": [1700]},
		{"name": "Tier One Finale", "tier": 1, "len": 3600, "gold": 19.0, "silver": 27.0, "bronze": 38.0, "obs": [
			{"type": "ramp", "x": 700, "w": 240, "h": 180},
			{"type": "pendulum", "x": 1300, "y": 300},
			{"type": "gap", "x": 1800, "w": 200},
			{"type": "ramp", "x": 2400, "w": 280, "h": 200},
		], "cps": [1800]},
		{"name": "Loop Prep", "tier": 2, "len": 3400, "gold": 20.0, "silver": 28.0, "bronze": 40.0, "obs": [
			{"type": "ramp", "x": 800, "w": 300, "h": 240},
			{"type": "barrel", "x": 1500, "y": 560},
			{"type": "barrel", "x": 1700, "y": 560},
			{"type": "ramp", "x": 2300, "w": 280, "h": 220},
		], "cps": [1700]},
		{"name": "Pendulum Gauntlet", "tier": 2, "len": 3600, "gold": 21.0, "silver": 30.0, "bronze": 42.0, "obs": [
			{"type": "pendulum", "x": 800, "y": 280},
			{"type": "pendulum", "x": 1200, "y": 280},
			{"type": "pendulum", "x": 1600, "y": 280},
			{"type": "ramp", "x": 2300, "w": 260, "h": 200},
		], "cps": [1800]},
		{"name": "Seesaw Chaos", "tier": 2, "len": 3800, "gold": 22.0, "silver": 32.0, "bronze": 44.0, "obs": [
			{"type": "seesaw", "x": 800, "w": 320},
			{"type": "seesaw", "x": 1400, "w": 320},
			{"type": "seesaw", "x": 2000, "w": 320},
			{"type": "barrel", "x": 2700, "y": 560},
		], "cps": [1900]},
		{"name": "Crumbling Tower", "tier": 2, "len": 3800, "gold": 23.0, "silver": 34.0, "bronze": 46.0, "obs": [
			{"type": "crumble", "x": 800, "w": 220},
			{"type": "crumble", "x": 1200, "w": 220},
			{"type": "crumble", "x": 1600, "w": 220},
			{"type": "ramp", "x": 2300, "w": 280, "h": 220},
		], "cps": [1900]},
		{"name": "Tier Two Finale", "tier": 2, "len": 4000, "gold": 24.0, "silver": 36.0, "bronze": 48.0, "obs": [
			{"type": "ramp", "x": 700, "w": 280, "h": 220},
			{"type": "pendulum", "x": 1300, "y": 280},
			{"type": "gap", "x": 1800, "w": 220},
			{"type": "seesaw", "x": 2400, "w": 320},
			{"type": "ramp", "x": 3100, "w": 300, "h": 240},
		], "cps": [2000]},
		{"name": "Extreme Ascent", "tier": 3, "len": 3800, "gold": 25.0, "silver": 38.0, "bronze": 50.0, "obs": [
			{"type": "ramp", "x": 700, "w": 320, "h": 280},
			{"type": "ramp", "x": 1400, "w": 320, "h": 280},
			{"type": "barrel", "x": 2100, "y": 560},
			{"type": "ramp", "x": 2700, "w": 320, "h": 280},
		], "cps": [1900]},
		{"name": "Death Pendulums", "tier": 3, "len": 4000, "gold": 26.0, "silver": 40.0, "bronze": 52.0, "obs": [
			{"type": "pendulum", "x": 700, "y": 260},
			{"type": "pendulum", "x": 1100, "y": 260},
			{"type": "pendulum", "x": 1500, "y": 260},
			{"type": "pendulum", "x": 1900, "y": 260},
			{"type": "ramp", "x": 2700, "w": 300, "h": 240},
		], "cps": [2000]},
		{"name": "Gap Hell", "tier": 3, "len": 4200, "gold": 27.0, "silver": 42.0, "bronze": 54.0, "obs": [
			{"type": "gap", "x": 800, "w": 240},
			{"type": "gap", "x": 1300, "w": 240},
			{"type": "gap", "x": 1800, "w": 240},
			{"type": "ramp", "x": 2500, "w": 300, "h": 240},
		], "cps": [2100]},
		{"name": "Everything At Once", "tier": 3, "len": 4400, "gold": 28.0, "silver": 44.0, "bronze": 56.0, "obs": [
			{"type": "ramp", "x": 700, "w": 280, "h": 220},
			{"type": "pendulum", "x": 1300, "y": 280},
			{"type": "seesaw", "x": 1900, "w": 320},
			{"type": "crumble", "x": 2500, "w": 220},
			{"type": "barrel", "x": 3100, "y": 560},
			{"type": "ramp", "x": 3600, "w": 300, "h": 240},
		], "cps": [2200]},
		{"name": "The Final Trial", "tier": 3, "len": 4800, "gold": 30.0, "silver": 48.0, "bronze": 60.0, "obs": [
			{"type": "ramp", "x": 700, "w": 300, "h": 240},
			{"type": "pendulum", "x": 1300, "y": 260},
			{"type": "gap", "x": 1800, "w": 240},
			{"type": "seesaw", "x": 2400, "w": 320},
			{"type": "crumble", "x": 3000, "w": 220},
			{"type": "barrel", "x": 3600, "y": 560},
			{"type": "ramp", "x": 4100, "w": 320, "h": 260},
		], "cps": [2400]},
	]

func _parse_scenario() -> void:
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc == "play":
				_start_level(0)
			elif sc == "level_select":
				screen = Screen.LEVEL_SELECT
			elif sc == "result":
				_start_level(0)
				level_complete = true
				level_time = 9.5
				faults = 0
				medal_earned = "gold"
				star_earned = true
				screen = Screen.RESULT
			elif sc.begins_with("level_"):
				var n = int(sc.substr(6))
				_start_level(clampi(n, 0, levels.size() - 1))

func _build_select_buttons() -> void:
	select_buttons.clear()
	var cols = 5
	var start_x = 140.0
	var start_y = 180.0
	var bw = 190.0
	var bh = 90.0
	var gap = 20.0
	for i in range(levels.size()):
		var col = i % cols
		var row = i / cols
		var r = Rect2(start_x + col * (bw + gap), start_y + row * (bh + gap), bw, bh)
		select_buttons.append({"rect": r, "index": i})

func _start_level(idx: int) -> void:
	current_level = idx
	var lv = levels[idx]
	bike_pos = Vector2(200, GROUND_Y - 40)
	bike_vel = Vector2.ZERO
	bike_angle = 0.0
	bike_angvel = 0.0
	wheel_rot = 0.0
	throttle = 0.0
	lean = 0.0
	crashed = false
	crash_timer = 0.0
	level_time = 0.0
	faults = 0
	checkpoint_x = 200.0
	finish_x = lv["len"]
	level_complete = false
	result_timer = 0.0
	medal_earned = ""
	star_earned = false
	camera_x = 0.0
	particles.clear()
	obstacles.clear()
	for o in lv["obs"]:
		var ob = o.duplicate()
		ob["active"] = true
		ob["timer"] = 0.0
		ob["phase"] = 0.0
		obstacles.append(ob)
	checkpoints.clear()
	for cx in lv["cps"]:
		checkpoints.append({"x": cx, "reached": false})
	level_started = true
	screen = Screen.PLAY

func _process(delta: float) -> void:
	t += delta
	frame_count += 1
	if screen == Screen.PLAY:
		_update_play(delta)
	elif screen == Screen.RESULT:
		result_timer += delta
	_update_particles(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	if level_complete:
		return
	level_time += delta
	if crashed:
		crash_timer -= delta
		crash_vel.y += GRAVITY * delta
		bike_pos += crash_vel * delta
		crash_angle += crash_angvel * delta
		if bike_pos.y > GROUND_Y - 20:
			bike_pos.y = GROUND_Y - 20
			crash_vel.y *= -0.4
			crash_vel.x *= 0.7
			crash_angvel *= 0.6
		if crash_timer <= 0.0:
			_respawn()
		return

	# Physics
	var accel = 0.0
	if keys.get(KEY_RIGHT, false):
		accel = 900.0
		throttle = min(throttle + delta * 3.0, 1.0)
	elif keys.get(KEY_LEFT, false):
		accel = -600.0
		throttle = max(throttle - delta * 3.0, -1.0)
	else:
		throttle = move_toward(throttle, 0.0, delta * 2.0)

	if keys.get(KEY_UP, false):
		lean = move_toward(lean, -1.0, delta * 4.0)
	elif keys.get(KEY_DOWN, false):
		lean = move_toward(lean, 1.0, delta * 4.0)
	else:
		lean = move_toward(lean, 0.0, delta * 3.0)

	if on_ground:
		bike_vel.x += accel * delta
		bike_vel.x *= 0.995
		bike_angvel += lean * 3.0 * delta
		bike_angvel *= 0.9
	else:
		bike_vel.x += accel * 0.3 * delta
		bike_angvel += lean * 2.0 * delta

	bike_vel.y += GRAVITY * delta
	bike_pos += bike_vel * delta
	bike_angle += bike_angvel * delta
	wheel_rot += bike_vel.x * delta * 0.05

	# Ground collision
	on_ground = false
	var ground_level = GROUND_Y
	# Check obstacles for ground
	for ob in obstacles:
		if not ob["active"]:
			continue
		if ob["type"] == "ramp":
			var rx = ob["x"]
			var rw = ob["w"]
			var rh = ob["h"]
			if bike_pos.x > rx and bike_pos.x < rx + rw:
				var frac = (bike_pos.x - rx) / rw
				var ramp_y = GROUND_Y - rh * frac
				if bike_pos.y > ramp_y - 20:
					ground_level = min(ground_level, ramp_y)
		elif ob["type"] == "gap":
			var gx = ob["x"]
			var gw = ob["w"]
			if bike_pos.x > gx and bike_pos.x < gx + gw:
				ground_level = GROUND_Y + 200
		elif ob["type"] == "seesaw":
			var sx = ob["x"]
			var sw = ob["w"]
			if bike_pos.x > sx and bike_pos.x < sx + sw:
				var frac2 = (bike_pos.x - sx) / sw
				var tilt = sin(ob["phase"]) * 0.3
				var sy = GROUND_Y - 40 + (frac2 - 0.5) * sw * tilt
				ground_level = min(ground_level, sy)
		elif ob["type"] == "crumble":
			if ob["active"]:
				var cx2 = ob["x"]
				var cw = ob["w"]
				if bike_pos.x > cx2 and bike_pos.x < cx2 + cw:
					ground_level = min(ground_level, GROUND_Y - 30)
					ob["timer"] += delta
					if ob["timer"] > 0.8:
						ob["active"] = false
		elif ob["type"] == "moving":
			var mx = ob["x"] + sin(ob["phase"]) * 100
			var mw = ob["w"]
			if bike_pos.x > mx and bike_pos.x < mx + mw:
				ground_level = min(ground_level, GROUND_Y - 30)

	if bike_pos.y >= ground_level - 20:
		bike_pos.y = ground_level - 20
		if bike_vel.y > 200:
			# Hard landing
			if abs(bike_angle) > 0.8:
				_crash()
				return
		bike_vel.y = 0
		on_ground = true
		# Align angle to ground
		bike_angle = move_toward(bike_angle, 0.0, delta * 5.0)
		bike_angvel *= 0.8

	# Barrel collision
	for ob in obstacles:
		if ob["type"] == "barrel" and ob["active"]:
			var bx = ob["x"]
			var by = ob["y"]
			var d = bike_pos.distance_to(Vector2(bx, by))
			if d < 50:
				ob["active"] = false
				_spawn_particles(Vector2(bx, by), Color(1, 0.4, 0.2), 20)
				_crash()
				return

	# Pendulum collision
	for ob in obstacles:
		if ob["type"] == "pendulum":
			var px = ob["x"] + sin(ob["phase"]) * 120
			var py = ob["y"] + cos(ob["phase"]) * 120
			if bike_pos.distance_to(Vector2(px, py)) < 40:
				_crash()
				return

	# Checkpoints
	for cp in checkpoints:
		if not cp["reached"] and bike_pos.x > cp["x"]:
			cp["reached"] = true
			checkpoint_x = cp["x"]
			_spawn_particles(Vector2(cp["x"], GROUND_Y - 80), Color(0.3, 0.9, 0.6), 12)

	# Finish
	if bike_pos.x > finish_x:
		_complete_level()
		return

	# Fall off
	if bike_pos.y > VIEW_H + 200:
		_crash()
		return

	# Update obstacle phases
	for ob in obstacles:
		ob["phase"] += delta * 2.0

	# Camera
	camera_x = bike_pos.x - 400
	camera_x = max(camera_x, 0)

func _crash() -> void:
	if crashed:
		return
	crashed = true
	faults += 1
	crash_timer = 1.2
	crash_vel = bike_vel * 0.8 + Vector2(randf_range(-100, 100), -300)
	crash_angvel = randf_range(-8, 8)
	_spawn_particles(bike_pos, Color(1, 0.5, 0.2), 25)

func _respawn() -> void:
	crashed = false
	bike_pos = Vector2(checkpoint_x, GROUND_Y - 40)
	bike_vel = Vector2.ZERO
	bike_angle = 0.0
	bike_angvel = 0.0
	throttle = 0.0
	lean = 0.0
	crash_timer = 0.0

func _complete_level() -> void:
	level_complete = true
	var lv = levels[current_level]
	if level_time <= lv["gold"]:
		medal_earned = "gold"
	elif level_time <= lv["silver"]:
		medal_earned = "silver"
	elif level_time <= lv["bronze"]:
		medal_earned = "bronze"
	else:
		medal_earned = "none"
	star_earned = faults == 0
	var key = str(current_level)
	if not best_times.has(key) or level_time < best_times[key]:
		best_times[key] = level_time
	medals[key] = medal_earned
	flawless[key] = star_earned
	if current_level + 1 >= unlocked and current_level + 1 < levels.size():
		unlocked = current_level + 2
	result_timer = 0.0
	screen = Screen.RESULT

func _spawn_particles(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		particles.append({
			"pos": pos,
			"vel": Vector2(randf_range(-200, 200), randf_range(-300, 100)),
			"life": randf_range(0.4, 1.0),
			"max_life": 1.0,
			"color": col,
			"size": randf_range(3, 8),
		})

func _update_particles(delta: float) -> void:
	var i = particles.size() - 1
	while i >= 0:
		var p = particles[i]
		p["life"] -= delta
		p["vel"].y += GRAVITY * 0.5 * delta
		p["pos"] += p["vel"] * delta
		if p["life"] <= 0:
			particles.remove_at(i)
		i -= 1

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed:
			keys[k.keycode] = true
			if k.keycode == KEY_ESCAPE:
				if screen == Screen.PLAY:
					screen = Screen.TITLE
				elif screen == Screen.LEVEL_SELECT:
					screen = Screen.TITLE
				elif screen == Screen.RESULT:
					screen = Screen.TITLE
			if k.keycode == KEY_ENTER:
				if screen == Screen.TITLE:
					_start_level(0)
		else:
			keys[k.keycode] = false
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)

func _handle_click(pos: Vector2) -> void:
	if screen == Screen.TITLE:
		for b in title_buttons:
			if b["rect"].has_point(pos):
				if b["action"] == "play":
					_start_level(0)
				elif b["action"] == "select":
					screen = Screen.LEVEL_SELECT
	elif screen == Screen.LEVEL_SELECT:
		for b in select_buttons:
			if b["rect"].has_point(pos):
				var idx = b["index"]
				if idx < unlocked:
					_start_level(idx)
	elif screen == Screen.RESULT:
		for b in result_buttons:
			if b["rect"].has_point(pos):
				if b["action"] == "retry":
					_start_level(current_level)
				elif b["action"] == "menu":
					screen = Screen.TITLE

func _draw() -> void:
	if screen == Screen.TITLE:
		_draw_title()
	elif screen == Screen.LEVEL_SELECT:
		_draw_level_select()
	elif screen == Screen.PLAY:
		_draw_play()
	elif screen == Screen.RESULT:
		_draw_result()

func _draw_title() -> void:
	# Industrial backdrop
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.08, 0.09, 0.12))
	# Grid pattern
	for i in range(0, 1280, 80):
		draw_line(Vector2(i, 0), Vector2(i, 720), Color(0.12, 0.13, 0.17), 2)
	for j in range(0, 720, 80):
		draw_line(Vector2(0, j), Vector2(1280, j), Color(0.12, 0.13, 0.17), 2)
	# Glow
	draw_circle(Vector2(640, 300), 280, Color(0.9, 0.4, 0.1, 0.08))
	draw_circle(Vector2(640, 300), 180, Color(0.9, 0.4, 0.1, 0.06))
	# Title
	draw_string(font, Vector2(640, 180), "RACING", HORIZONTAL_ALIGNMENT_CENTER, 600, 72, Color(1, 0.55, 0.2))
	draw_string(font, Vector2(640, 260), "ROCKET TRIALS", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, Color(0.95, 0.95, 0.95))
	# Bike illustration
	draw_texture_rect(BIKE_SVG, Rect2(490, 280, 300, 190), false)
	# Buttons
	for b in title_buttons:
		var r = b["rect"]
		draw_rect(r, Color(0.15, 0.17, 0.22))
		draw_rect(r, Color(1, 0.55, 0.2), false, 3)
		draw_string(font, Vector2(r.position.x + r.size.x / 2, r.position.y + 42), b["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, Color(0.95, 0.95, 0.95))
	# Footer
	draw_string(font, Vector2(640, 680), "Arrow keys to ride  |  ESC to menu", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.5, 0.55, 0.6))

func _draw_level_select() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.08, 0.09, 0.12))
	for i in range(0, 1280, 80):
		draw_line(Vector2(i, 0), Vector2(i, 720), Color(0.12, 0.13, 0.17), 2)
	for j in range(0, 720, 80):
		draw_line(Vector2(0, j), Vector2(1280, j), Color(0.12, 0.13, 0.17), 2)
	draw_string(font, Vector2(640, 100), "SELECT TRIAL", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color(1, 0.55, 0.2))
	var tier_names = ["EASY", "MEDIUM", "HARD", "EXTREME"]
	var tier_colors = [Color(0.3, 0.9, 0.6), Color(0.4, 0.7, 1.0), Color(1.0, 0.7, 0.2), Color(1.0, 0.3, 0.3)]
	for b in select_buttons:
		var r = b["rect"]
		var idx = b["index"]
		var lv = levels[idx]
		var locked = idx >= unlocked
		var tier = lv["tier"]
		var bg = Color(0.15, 0.17, 0.22) if not locked else Color(0.1, 0.1, 0.12)
		draw_rect(r, bg)
		draw_rect(r, tier_colors[tier] if not locked else Color(0.25, 0.25, 0.3), false, 3)
		var name_col = Color(0.95, 0.95, 0.95) if not locked else Color(0.4, 0.4, 0.45)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 28), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 20, name_col)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 52), tier_names[tier], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20, 16, tier_colors[tier] if not locked else Color(0.3, 0.3, 0.35))
		if not locked:
			var key = str(idx)
			if medals.has(key):
				var m = medals[key]
				var mc = Color(1, 0.85, 0.2) if m == "gold" else (Color(0.8, 0.8, 0.85) if m == "silver" else Color(0.8, 0.5, 0.2))
				draw_circle(Vector2(r.position.x + 30, r.position.y + 72), 10, mc)
			if best_times.has(key):
				draw_string(font, Vector2(r.position.x + 50, r.position.y + 78), "%.1fs" % best_times[key], HORIZONTAL_ALIGNMENT_LEFT, 100, 16, Color(0.7, 0.75, 0.8))
			if flawless.get(key, false):
				draw_string(font, Vector2(r.position.x + r.size.x - 30, r.position.y + 78), "*", HORIZONTAL_ALIGNMENT_CENTER, 20, 24, Color(1, 0.85, 0.2))
		else:
			draw_string(font, Vector2(r.position.x + r.size.x / 2, r.position.y + 60), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(0.4, 0.4, 0.45))
	draw_string(font, Vector2(640, 700), "ESC to return", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.5, 0.55, 0.6))

func _draw_play() -> void:
	# Sky gradient
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.15, 0.18, 0.28))
	draw_rect(Rect2(0, 0, VIEW_W, 400), Color(0.2, 0.25, 0.38))
	# Distant mountains
	for i in range(5):
		var mx = i * 300 - camera_x * 0.2
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx, 400), Vector2(mx + 150, 200), Vector2(mx + 300, 400)
		]), Color(0.12, 0.15, 0.22))
	# Ground
	draw_rect(Rect2(0, GROUND_Y, VIEW_W, VIEW_H - GROUND_Y), Color(0.18, 0.2, 0.15))
	draw_rect(Rect2(0, GROUND_Y, VIEW_W, 8), Color(0.3, 0.35, 0.25))
	# Ground texture
	for i in range(0, 1280, 60):
		var gx = i - fmod(camera_x, 60)
		draw_line(Vector2(gx, GROUND_Y + 20), Vector2(gx + 30, GROUND_Y + 20), Color(0.22, 0.25, 0.18), 3)

	# Draw obstacles
	for ob in obstacles:
		_draw_obstacle(ob)

	# Draw checkpoints
	for cp in checkpoints:
		var sx = cp["x"] - camera_x
		if sx > -100 and sx < VIEW_W + 100:
			var col = Color(0.3, 0.9, 0.6) if cp["reached"] else Color(0.6, 0.6, 0.6)
			draw_texture_rect(FLAG_SVG, Rect2(sx - 25, GROUND_Y - 160, 50, 90), false, col)

	# Finish line
	var fx = finish_x - camera_x
	if fx > -100 and fx < VIEW_W + 100:
		for i in range(10):
			var c = Color(1, 1, 1) if i % 2 == 0 else Color(0.1, 0.1, 0.1)
			draw_rect(Rect2(fx - 20, GROUND_Y - 200 + i * 20, 40, 20), c)
		draw_string(font, Vector2(fx, GROUND_Y - 220), "FINISH", HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(1, 0.85, 0.2))

	# Draw bike
	var bx = bike_pos.x - camera_x
	var by = bike_pos.y
	if crashed:
		# Ragdoll
		draw_set_transform(Vector2(bx, by), crash_angle, Vector2.ONE)
		draw_texture_rect(RIDER_SVG, Rect2(-40, -60, 80, 100), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		draw_set_transform(Vector2(bx, by), bike_angle, Vector2.ONE)
		draw_texture_rect(BIKE_SVG, Rect2(-80, -50, 160, 100), false)
		# Rider
		var rider_lean = lean * 15.0
		draw_texture_rect(RIDER_SVG, Rect2(-30 + rider_lean, -90, 60, 75), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

	# Particles
	for p in particles:
		var px = p["pos"].x - camera_x
		var py = p["pos"].y
		var alpha = p["life"] / p["max_life"]
		var c = p["color"]
		c.a = alpha
		draw_circle(Vector2(px, py), p["size"], c)

	# HUD
	_draw_hud()

func _draw_obstacle(ob: Dictionary) -> void:
	var sx = ob["x"] - camera_x
	if sx < -400 or sx > VIEW_W + 400:
		return
	match ob["type"]:
		"ramp":
			var w = ob["w"]
			var h = ob["h"]
			draw_texture_rect(RAMP_SVG, Rect2(sx, GROUND_Y - h, w, h), false)
		"barrel":
			if ob["active"]:
				draw_texture_rect(BARREL_SVG, Rect2(sx - 30, ob["y"] - 60, 60, 70), false)
		"gap":
			var w2 = ob["w"]
			draw_rect(Rect2(sx, GROUND_Y, w2, 200), Color(0.05, 0.05, 0.08))
			draw_rect(Rect2(sx, GROUND_Y, w2, 8), Color(0.4, 0.1, 0.1))
		"pendulum":
			var px = sx + sin(ob["phase"]) * 120
			var py = ob["y"] + cos(ob["phase"]) * 120
			draw_line(Vector2(sx, ob["y"] - 120), Vector2(px, py), Color(0.6, 0.6, 0.65), 6)
			draw_circle(Vector2(px, py), 30, Color(0.8, 0.2, 0.2))
			draw_circle(Vector2(px, py), 20, Color(1, 0.4, 0.3))
		"seesaw":
			var w3 = ob["w"]
			var tilt = sin(ob["phase"]) * 0.3
			var cx = sx + w3 / 2
			var cy = GROUND_Y - 40
			draw_set_transform(Vector2(cx, cy), tilt, Vector2.ONE)
			draw_rect(Rect2(-w3 / 2, -10, w3, 20), Color(0.5, 0.4, 0.3))
			draw_rect(Rect2(-w3 / 2, -10, w3, 20), Color(0.7, 0.55, 0.35), false, 3)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			draw_circle(Vector2(cx, cy + 10), 15, Color(0.4, 0.35, 0.3))
		"crumble":
			if ob["active"]:
				var w4 = ob["w"]
				var shake = sin(ob["timer"] * 30) * 3 if ob["timer"] > 0.3 else 0
				draw_rect(Rect2(sx + shake, GROUND_Y - 30, w4, 30), Color(0.6, 0.5, 0.4))
				draw_rect(Rect2(sx + shake, GROUND_Y - 30, w4, 30), Color(0.8, 0.7, 0.5), false, 3)
				for i in range(3):
					draw_line(Vector2(sx + shake + 20 + i * 50, GROUND_Y - 25), Vector2(sx + shake + 40 + i * 50, GROUND_Y - 5), Color(0.4, 0.3, 0.2), 2)
		"moving":
			var mx = sx + sin(ob["phase"]) * 100
			var w5 = ob["w"]
			draw_rect(Rect2(mx, GROUND_Y - 30, w5, 30), Color(0.3, 0.5, 0.7))
			draw_rect(Rect2(mx, GROUND_Y - 30, w5, 30), Color(0.5, 0.7, 0.9), false, 3)
			draw_line(Vector2(mx + w5 / 2, GROUND_Y - 30), Vector2(mx + w5 / 2, GROUND_Y - 60), Color(0.5, 0.7, 0.9), 4)

func _draw_hud() -> void:
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.08, 0.09, 0.12, 0.9))
	draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), Color(1, 0.55, 0.2), 3)
	# Level name
	var lv = levels[current_level]
	draw_string(font, Vector2(30, 45), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(0.95, 0.95, 0.95))
	# Timer
	var time_col = Color(0.3, 0.9, 0.6)
	if level_time > lv["bronze"]:
		time_col = Color(1, 0.3, 0.3)
	elif level_time > lv["silver"]:
		time_col = Color(1, 0.7, 0.2)
	draw_string(font, Vector2(540, 45), "%.2f" % level_time, HORIZONTAL_ALIGNMENT_CENTER, 200, 32, time_col)
	# Faults
	draw_string(font, Vector2(900, 45), "FAULTS: %d" % faults, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(1, 0.5, 0.4) if faults > 0 else Color(0.6, 0.7, 0.8))
	# Progress bar
	var prog = clamp(bike_pos.x / finish_x, 0.0, 1.0)
	draw_rect(Rect2(30, 58, 1220, 6), Color(0.2, 0.22, 0.28))
	draw_rect(Rect2(30, 58, 1220 * prog, 6), Color(1, 0.55, 0.2))
	# Throttle indicator
	draw_rect(Rect2(1100, 20, 150, 30), Color(0.15, 0.17, 0.22))
	draw_rect(Rect2(1100, 20, 150 * max(throttle, 0), 30), Color(0.3, 0.9, 0.6))
	draw_string(font, Vector2(1100, 42), "THROTTLE", HORIZONTAL_ALIGNMENT_CENTER, 150, 16, Color(0.9, 0.9, 0.9))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.08, 0.09, 0.12))
	for i in range(0, 1280, 80):
		draw_line(Vector2(i, 0), Vector2(i, 720), Color(0.12, 0.13, 0.17), 2)
	for j in range(0, 720, 80):
		draw_line(Vector2(0, j), Vector2(1280, j), Color(0.12, 0.13, 0.17), 2)
	# Result panel
	draw_rect(Rect2(340, 100, 600, 420), Color(0.12, 0.14, 0.18))
	draw_rect(Rect2(340, 100, 600, 420), Color(1, 0.55, 0.2), false, 4)
	draw_string(font, Vector2(640, 160), "TRIAL COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color(1, 0.55, 0.2))
	var lv = levels[current_level]
	draw_string(font, Vector2(640, 210), lv["name"], HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.9, 0.9, 0.9))
	# Time
	draw_string(font, Vector2(640, 270), "TIME: %.2fs" % level_time, HORIZONTAL_ALIGNMENT_CENTER, 600, 32, Color(0.95, 0.95, 0.95))
	# Medal
	var medal_col = Color(0.5, 0.5, 0.5)
	var medal_text = "NO MEDAL"
	if medal_earned == "gold":
		medal_col = Color(1, 0.85, 0.2)
		medal_text = "GOLD"
	elif medal_earned == "silver":
		medal_col = Color(0.8, 0.8, 0.85)
		medal_text = "SILVER"
	elif medal_earned == "bronze":
		medal_col = Color(0.8, 0.5, 0.2)
		medal_text = "BRONZE"
	draw_circle(Vector2(640, 340), 40, medal_col)
	draw_string(font, Vector2(640, 350), medal_text, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.1, 0.1, 0.1))
	# Star
	if star_earned:
		draw_string(font, Vector2(640, 420), "FLAWLESS  *", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(1, 0.85, 0.2))
	else:
		draw_string(font, Vector2(640, 420), "FAULTS: %d" % faults, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1, 0.5, 0.4))
	# Buttons
	for b in result_buttons:
		var r = b["rect"]
		draw_rect(r, Color(0.15, 0.17, 0.22))
		draw_rect(r, Color(1, 0.55, 0.2), false, 3)
		draw_string(font, Vector2(r.position.x + r.size.x / 2, r.position.y + 42), b["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, Color(0.95, 0.95, 0.95))