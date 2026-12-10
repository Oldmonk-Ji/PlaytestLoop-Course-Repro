extends Node2D

const TITLE_SVG = preload("res://assets/authored/title_scene.svg")
const JEEP_SVG = preload("res://assets/authored/jeep.svg")
const MOTO_SVG = preload("res://assets/authored/motorcycle.svg")
const MONSTER_SVG = preload("res://assets/authored/monstertruck.svg")
const GARAGE_SVG = preload("res://assets/authored/garage_panel.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 900.0
const TERRAIN_STEP = 24.0
const TERRAIN_POINTS = 260

const STAGES = [
	{"name": "Countryside Hills", "gravity": 900.0, "friction": 1.0, "unlock": 0, "sky1": Color(0.55, 0.75, 0.95), "sky2": Color(0.95, 0.85, 0.65), "ground": Color(0.32, 0.5, 0.28), "ground2": Color(0.18, 0.3, 0.16), "rough": 1.0},
	{"name": "Moon Surface", "gravity": 380.0, "friction": 0.55, "unlock": 400, "sky1": Color(0.05, 0.05, 0.12), "sky2": Color(0.15, 0.12, 0.25), "ground": Color(0.55, 0.55, 0.6), "ground2": Color(0.3, 0.3, 0.35), "rough": 1.4},
	{"name": "Arctic Ice", "gravity": 900.0, "friction": 0.25, "unlock": 900, "sky1": Color(0.6, 0.8, 0.95), "sky2": Color(0.9, 0.95, 1.0), "ground": Color(0.75, 0.88, 0.95), "ground2": Color(0.45, 0.6, 0.75), "rough": 0.8},
	{"name": "Desert Dunes", "gravity": 950.0, "friction": 0.85, "unlock": 1500, "sky1": Color(0.95, 0.7, 0.4), "sky2": Color(1.0, 0.9, 0.6), "ground": Color(0.85, 0.65, 0.35), "ground2": Color(0.6, 0.42, 0.2), "rough": 1.2},
]

const VEHICLES = [
	{"name": "Jeep", "power": 1.0, "grip": 1.0, "susp": 1.0, "fuel": 1.0, "svg": 0},
	{"name": "Motorcycle", "power": 1.35, "grip": 0.8, "susp": 0.7, "fuel": 0.8, "svg": 1},
	{"name": "Monster Truck", "power": 0.85, "grip": 1.3, "susp": 1.4, "fuel": 1.25, "svg": 2},
]

const UPGRADE_COST = [80, 160, 280, 440, 640]
const UPGRADE_NAMES = ["Engine", "Fuel Tank", "Suspension", "Tyre Grip"]

var state = "title"
var font = null
var t = 0.0
var coins = 0
var upgrades = [0, 0, 0, 0]
var vehicle_idx = 0
var stage_idx = 0
var best_dist = [0, 0, 0, 0]
var unlocked = [true, false, false, false]

var terrain = []
var terrain_heights = []
var cam_x = 0.0
var car_pos = Vector2.ZERO
var car_vel = Vector2.ZERO
var car_angle = 0.0
var car_angvel = 0.0
var car_on_ground = false
var fuel = 1.0
var max_fuel = 1.0
var distance = 0.0
var run_coins = 0
var run_active = false
var run_over = false
var run_over_reason = ""
var new_record = false
var celebration = 0.0
var pickups = []
var particles = []
var throttle = 0.0
var brake = 0.0
var tilt_input = 0.0
var rng = RandomNumberGenerator.new()
var garage_tab = 0
var garage_msg = ""
var garage_msg_t = 0.0
var title_btn_rects = []
var stage_btn_rects = []
var garage_btn_rects = []
var result_btn_rects = []
var scenario = ""

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_load_persist()
	if scenario != "":
		_apply_scenario(scenario)
	queue_redraw()

func _load_persist():
	# deterministic defaults; no file IO
	pass

func _apply_scenario(s):
	if s == "title_flow":
		state = "title"
	elif s == "garage":
		coins = 500
		state = "garage"
	elif s == "stage_select":
		coins = 300
		best_dist = [520, 0, 0, 0]
		unlocked = [true, true, false, false]
		state = "stage_select"
	elif s == "play_countryside":
		coins = 200
		stage_idx = 0
		_start_run()
	elif s == "play_moon":
		coins = 200
		best_dist = [500, 0, 0, 0]
		unlocked = [true, true, false, false]
		stage_idx = 1
		_start_run()
	elif s == "result":
		coins = 200
		stage_idx = 0
		_start_run()
		distance = 640.0
		run_coins = 45
		_end_run("Out of fuel")
	elif s == "garage_upgrade":
		coins = 400
		state = "garage"

func _start_run():
	state = "play"
	run_active = true
	run_over = false
	run_over_reason = ""
	new_record = false
	celebration = 0.0
	distance = 0.0
	run_coins = 0
	cam_x = 0.0
	car_pos = Vector2(200, 0)
	car_vel = Vector2.ZERO
	car_angle = 0.0
	car_angvel = 0.0
	throttle = 0.0
	brake = 0.0
	tilt_input = 0.0
	var v = VEHICLES[vehicle_idx]
	max_fuel = 100.0 * v.fuel * (1.0 + upgrades[1] * 0.25)
	fuel = max_fuel
	_generate_terrain()
	car_pos.y = _terrain_y(200) - 40
	_spawn_pickups()

func _generate_terrain():
	terrain_heights.clear()
	var stage = STAGES[stage_idx]
	var rough = stage.rough
	var base = 480.0
	var seed_val = 1000 + stage_idx * 77
	rng.seed = seed_val
	var h = base
	for i in range(TERRAIN_POINTS):
		var x = i * TERRAIN_STEP
		var wave = sin(i * 0.18) * 60.0 * rough + sin(i * 0.07 + 1.3) * 90.0 * rough + sin(i * 0.42) * 22.0 * rough
		var noise = rng.randf_range(-14.0, 14.0) * rough
		h = base + wave + noise
		terrain_heights.append(h)

func _terrain_y(world_x):
	var idx = world_x / TERRAIN_STEP
	var i0 = int(floor(idx))
	var frac = idx - i0
	if i0 < 0:
		return terrain_heights[0]
	if i0 >= TERRAIN_POINTS - 1:
		return terrain_heights[TERRAIN_POINTS - 1]
	return lerp(terrain_heights[i0], terrain_heights[i0 + 1], frac)

func _terrain_slope(world_x):
	var y1 = _terrain_y(world_x - 8)
	var y2 = _terrain_y(world_x + 8)
	return atan2(y2 - y1, 16.0)

func _spawn_pickups():
	pickups.clear()
	rng.seed = 555 + stage_idx
	var x = 400.0
	while x < TERRAIN_POINTS * TERRAIN_STEP - 400:
		var kind = "coin"
		if rng.randf() < 0.18:
			kind = "fuel"
		var y = _terrain_y(x) - 40
		pickups.append({"pos": Vector2(x, y), "kind": kind, "taken": false, "bob": rng.randf() * 6.28})
		x += rng.randf_range(180, 320)

func _end_run(reason):
	run_active = false
	run_over = true
	run_over_reason = reason
	state = "result"
	var d = int(distance)
	if d > best_dist[stage_idx]:
		best_dist[stage_idx] = d
		new_record = true
		celebration = 1.0
	coins += run_coins
	# unlock stages
	for i in range(STAGES.size()):
		if not unlocked[i] and best_dist[0] >= STAGES[i].unlock:
			unlocked[i] = true

func _process(delta):
	t += delta
	if garage_msg_t > 0:
		garage_msg_t -= delta
	if celebration > 0:
		celebration -= delta * 0.5
	if state == "play" and run_active:
		_update_play(delta)
	_update_particles(delta)
	queue_redraw()

func _update_play(delta):
	var stage = STAGES[stage_idx]
	var v = VEHICLES[vehicle_idx]
	var grav = stage.gravity
	var power = 520.0 * v.power * (1.0 + upgrades[0] * 0.2)
	var grip = v.grip * (1.0 + upgrades[3] * 0.15)
	var susp = v.susp * (1.0 + upgrades[2] * 0.15)

	var ground_y = _terrain_y(car_pos.x)
	var slope = _terrain_slope(car_pos.x)
	var on_ground = car_pos.y >= ground_y - 42

	# horizontal accel
	var accel = 0.0
	if throttle > 0 and fuel > 0:
		accel += power * throttle
		fuel -= delta * 6.0 * throttle
	if brake > 0:
		accel -= power * 0.7 * brake
	if on_ground:
		accel *= grip
		# slope resistance
		accel -= sin(slope) * grav * 0.6
	car_vel.x += accel * delta
	car_vel.x *= (1.0 - delta * (0.6 / grip))

	# gravity
	car_vel.y += grav * delta

	# tilt control in air
	if not on_ground:
		car_angvel += tilt_input * 6.0 * delta
		car_angvel *= (1.0 - delta * 1.5)
	else:
		# align to slope
		var target = slope
		car_angle = lerp(car_angle, target, delta * 8.0 * susp)
		car_angvel *= (1.0 - delta * 6.0)

	car_angle += car_angvel * delta

	car_pos += car_vel * delta

	# ground collision
	ground_y = _terrain_y(car_pos.x)
	if car_pos.y > ground_y - 42:
		car_pos.y = ground_y - 42
		if car_vel.y > 0:
			# landing
			var impact = car_vel.y
			car_vel.y = -car_vel.y * 0.15
			if impact > 400:
				_spawn_dust(car_pos, 8)
			# check flip
			var norm_angle = fmod(car_angle, TAU)
			if norm_angle < 0:
				norm_angle += TAU
			if norm_angle > PI * 0.6 and norm_angle < PI * 1.4:
				_end_run("Crashed!")
				return
		car_on_ground = true
	else:
		car_on_ground = false

	# clamp
	if car_pos.x < 100:
		car_pos.x = 100
		car_vel.x = max(car_vel.x, 0)

	distance = max(distance, car_pos.x - 200)
	cam_x = car_pos.x - 400
	if cam_x < 0:
		cam_x = 0

	# pickups
	for p in pickups:
		if p.taken:
			continue
		if car_pos.distance_to(p.pos) < 50:
			p.taken = true
			if p.kind == "coin":
				run_coins += 5
				_spawn_sparkle(p.pos, Color(1, 0.85, 0.3))
			else:
				fuel = min(max_fuel, fuel + max_fuel * 0.35)
				_spawn_sparkle(p.pos, Color(0.4, 1, 0.5))

	# fuel out
	if fuel <= 0:
		fuel = 0
		if abs(car_vel.x) < 20 and car_on_ground:
			_end_run("Out of fuel")
			return

	# fell off
	if car_pos.y > 900:
		_end_run("Fell off")
		return

func _spawn_dust(pos, n):
	for i in range(n):
		particles.append({"pos": pos + Vector2(rng.randf_range(-20, 20), rng.randf_range(-10, 10)), "vel": Vector2(rng.randf_range(-80, 80), rng.randf_range(-120, -20)), "life": 0.6, "max": 0.6, "color": Color(0.7, 0.6, 0.5), "size": rng.randf_range(4, 9)})

func _spawn_sparkle(pos, col):
	for i in range(10):
		var a = rng.randf() * TAU
		var sp = rng.randf_range(60, 180)
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * sp, "life": 0.5, "max": 0.5, "color": col, "size": rng.randf_range(3, 7)})

func _update_particles(delta):
	var i = particles.size() - 1
	while i >= 0:
		var p = particles[i]
		p.life -= delta
		p.pos += p.vel * delta
		p.vel.y += 300 * delta
		if p.life <= 0:
			particles.remove_at(i)
		i -= 1

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventKey and not event.pressed:
		_handle_key_up(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(k):
	if state == "play" and run_active:
		if k == KEY_RIGHT or k == KEY_D:
			throttle = 1.0
		elif k == KEY_LEFT or k == KEY_A:
			brake = 1.0
		elif k == KEY_UP or k == KEY_W:
			tilt_input = -1.0
		elif k == KEY_DOWN or k == KEY_S:
			tilt_input = 1.0
		elif k == KEY_ESCAPE:
			_end_run("Retired")
	elif state == "title":
		if k == KEY_ENTER or k == KEY_SPACE:
			state = "stage_select"
		elif k == KEY_G:
			state = "garage"
	elif state == "stage_select":
		if k == KEY_1:
			_try_stage(0)
		elif k == KEY_2:
			_try_stage(1)
		elif k == KEY_3:
			_try_stage(2)
		elif k == KEY_4:
			_try_stage(3)
		elif k == KEY_ESCAPE:
			state = "title"
	elif state == "garage":
		if k == KEY_ESCAPE:
			state = "title"
		elif k == KEY_1:
			_buy_upgrade(0)
		elif k == KEY_2:
			_buy_upgrade(1)
		elif k == KEY_3:
			_buy_upgrade(2)
		elif k == KEY_4:
			_buy_upgrade(3)
		elif k == KEY_TAB:
			vehicle_idx = (vehicle_idx + 1) % VEHICLES.size()
	elif state == "result":
		if k == KEY_ENTER or k == KEY_SPACE:
			state = "stage_select"
		elif k == KEY_ESCAPE:
			state = "title"

func _handle_key_up(k):
	if state == "play" and run_active:
		if k == KEY_RIGHT or k == KEY_D:
			throttle = 0.0
		elif k == KEY_LEFT or k == KEY_A:
			brake = 0.0
		elif k == KEY_UP or k == KEY_W or k == KEY_DOWN or k == KEY_S:
			tilt_input = 0.0

func _handle_click(pos):
	if state == "title":
		for r in title_btn_rects:
			if r[0].has_point(pos):
				if r[1] == "play":
					state = "stage_select"
				elif r[1] == "garage":
					state = "garage"
	elif state == "stage_select":
		for r in stage_btn_rects:
			if r[0].has_point(pos):
				_try_stage(r[1])
		for r in title_btn_rects:
			if r[0].has_point(pos) and r[1] == "back":
				state = "title"
	elif state == "garage":
		for r in garage_btn_rects:
			if r[0].has_point(pos):
				if r[1] == "back":
					state = "title"
				elif r[1] == "vehicle":
					vehicle_idx = (vehicle_idx + 1) % VEHICLES.size()
				elif r[1].begins_with("upg"):
					_buy_upgrade(int(r[1].substr(3)))
	elif state == "result":
		for r in result_btn_rects:
			if r[0].has_point(pos):
				if r[1] == "retry":
					_start_run()
				elif r[1] == "menu":
					state = "stage_select"

func _try_stage(i):
	if i < STAGES.size() and unlocked[i]:
		stage_idx = i
		_start_run()

func _buy_upgrade(i):
	if i < 0 or i >= 4:
		return
	var lvl = upgrades[i]
	if lvl >= UPGRADE_COST.size():
		garage_msg = "Maxed out!"
		garage_msg_t = 2.0
		return
	var cost = UPGRADE_COST[lvl]
	if coins >= cost:
		coins -= cost
		upgrades[i] += 1
		garage_msg = "%s upgraded!" % UPGRADE_NAMES[i]
		garage_msg_t = 2.0
	else:
		garage_msg = "Need %d coins" % cost
		garage_msg_t = 2.0

func _draw():
	if state == "title":
		_draw_title()
	elif state == "stage_select":
		_draw_stage_select()
	elif state == "garage":
		_draw_garage()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()

func _draw_title():
	draw_texture_rect(TITLE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# title text
	var f = font
	draw_string(f, Vector2(80, 160), "RIDGE RUNNER", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(1, 0.95, 0.85))
	draw_string(f, Vector2(84, 164), "RIDGE RUNNER", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(0.15, 0.08, 0.2))
	draw_string(f, Vector2(84, 220), "TERRAIN CLIMB", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.85, 0.5))
	# buttons
	title_btn_rects.clear()
	var b1 = Rect2(120, 480, 280, 80)
	var b2 = Rect2(120, 580, 280, 80)
	_draw_button(b1, "PLAY", Color(0.9, 0.4, 0.2))
	_draw_button(b2, "GARAGE", Color(0.3, 0.5, 0.7))
	title_btn_rects.append([b1, "play"])
	title_btn_rects.append([b2, "garage"])
	draw_string(f, Vector2(120, 700), "ENTER to play  |  G for garage", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.9, 0.7))
	# coins
	draw_string(f, Vector2(1000, 80), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.3))

func _draw_stage_select():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.1, 0.08, 0.15))
	draw_string(font, Vector2(80, 90), "SELECT STAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(1000, 80), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.3))
	stage_btn_rects.clear()
	for i in range(STAGES.size()):
		var s = STAGES[i]
		var r = Rect2(80 + (i % 2) * 580, 160 + (i / 2) * 240, 540, 200)
		var locked = not unlocked[i]
		var col = Color(0.2, 0.18, 0.28) if locked else Color(0.25, 0.3, 0.4)
		draw_rect(r, col)
		draw_rect(r, Color(1, 0.85, 0.5) if not locked else Color(0.4, 0.4, 0.5), false, 4)
		# mini terrain preview
		var prev = Rect2(r.position.x + 20, r.position.y + 100, r.size.x - 40, 80)
		draw_rect(prev, s.sky1)
		var pts = PackedVector2Array()
		for k in range(20):
			var px = prev.position.x + k * (prev.size.x / 19.0)
			var py = prev.position.y + 40 + sin(k * 0.6 + i) * 20
			pts.append(Vector2(px, py))
		pts.append(Vector2(prev.end.x, prev.end.y))
		pts.append(Vector2(prev.position.x, prev.end.y))
		draw_colored_polygon(pts, s.ground)
		draw_string(font, r.position + Vector2(20, 50), s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1) if not locked else Color(0.5, 0.5, 0.5))
		draw_string(font, r.position + Vector2(20, 88), "Best: %d m" % best_dist[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.9, 0.7))
		if locked:
			draw_string(font, r.position + Vector2(20, 130), "Unlock at %d m" % s.unlock, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.6, 0.4))
		else:
			draw_string(font, r.position + Vector2(20, 130), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.6, 1, 0.6))
		stage_btn_rects.append([r, i])
	var back = Rect2(80, 640, 200, 60)
	_draw_button(back, "BACK", Color(0.4, 0.3, 0.3))
	title_btn_rects.clear()
	title_btn_rects.append([back, "back"])

func _draw_garage():
	draw_texture_rect(GARAGE_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_string(font, Vector2(80, 110), "GARAGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(1000, 100), "Coins: %d" % coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.85, 0.3))
	# vehicle display
	var v = VEHICLES[vehicle_idx]
	var svg = [JEEP_SVG, MOTO_SVG, MONSTER_SVG][v.svg]
	draw_texture_rect(svg, Rect2(120, 160, 440, 280), false)
	draw_string(font, Vector2(140, 480), v.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1))
	draw_string(font, Vector2(140, 520), "Power %.2f  Grip %.2f" % [v.power, v.grip], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.9, 1))
	garage_btn_rects.clear()
	var vb = Rect2(140, 540, 260, 60)
	_draw_button(vb, "SWITCH VEHICLE", Color(0.3, 0.5, 0.7))
	garage_btn_rects.append([vb, "vehicle"])
	# upgrades
	for i in range(4):
		var r = Rect2(640, 160 + i * 110, 540, 90)
		draw_rect(r, Color(0.15, 0.12, 0.2))
		draw_rect(r, Color(1, 0.85, 0.5), false, 3)
		var lvl = upgrades[i]
		draw_string(font, r.position + Vector2(20, 40), UPGRADE_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
		draw_string(font, r.position + Vector2(20, 72), "Lv %d / %d" % [lvl, UPGRADE_COST.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 0.9))
		# level pips
		for k in range(UPGRADE_COST.size()):
			var pc = Color(1, 0.85, 0.3) if k < lvl else Color(0.3, 0.3, 0.4)
			draw_circle(r.position + Vector2(300 + k * 30, 45), 10, pc)
		if lvl < UPGRADE_COST.size():
			var cost = UPGRADE_COST[lvl]
			var can = coins >= cost
			draw_string(font, r.position + Vector2(400, 45), "%d c" % cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.85, 0.3) if can else Color(0.6, 0.4, 0.4))
			draw_string(font, r.position + Vector2(400, 72), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.7, 0.7, 0.8))
		else:
			draw_string(font, r.position + Vector2(400, 55), "MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.5, 1, 0.5))
		garage_btn_rects.append([r, "upg%d" % i])
	var back = Rect2(80, 640, 200, 60)
	_draw_button(back, "BACK", Color(0.4, 0.3, 0.3))
	garage_btn_rects.append([back, "back"])
	if garage_msg_t > 0:
		draw_string(font, Vector2(640, 640), garage_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.9, 0.5))

func _draw_play():
	var stage = STAGES[stage_idx]
	# sky gradient
	var steps = 12
	for i in range(steps):
		var c = stage.sky1.lerp(stage.sky2, float(i) / steps)
		draw_rect(Rect2(0, i * (VIEW_H / steps), VIEW_W, VIEW_H / steps + 1), c)
	# sun/moon
	if stage_idx == 1:
		draw_circle(Vector2(1000, 140), 60, Color(0.9, 0.9, 0.85))
		draw_circle(Vector2(1020, 130), 55, stage.sky1)
	else:
		draw_circle(Vector2(1000, 160), 70, Color(1, 0.9, 0.6))
	# terrain
	var pts = PackedVector2Array()
	var start_i = int(cam_x / TERRAIN_STEP) - 2
	var end_i = start_i + int(VIEW_W / TERRAIN_STEP) + 4
	if start_i < 0:
		start_i = 0
	if end_i > TERRAIN_POINTS - 1:
		end_i = TERRAIN_POINTS - 1
	for i in range(start_i, end_i + 1):
		var wx = i * TERRAIN_STEP
		var sx = wx - cam_x
		pts.append(Vector2(sx, terrain_heights[i]))
	if pts.size() >= 2:
		var poly = pts.duplicate()
		poly.append(Vector2(pts[pts.size() - 1].x, VIEW_H))
		poly.append(Vector2(pts[0].x, VIEW_H))
		draw_colored_polygon(poly, stage.ground2)
		# top layer
		var top = PackedVector2Array()
		for p in pts:
			top.append(p)
		for i in range(top.size() - 1, -1, -1):
			top.append(Vector2(top[i].x, top[i].y + 18))
		draw_colored_polygon(top, stage.ground)
		# line
		for i in range(pts.size() - 1):
			draw_line(pts[i], pts[i + 1], stage.ground.lightened(0.3), 4)
	# pickups
	for p in pickups:
		if p.taken:
			continue
		var sx = p.pos.x - cam_x
		if sx < -50 or sx > VIEW_W + 50:
			continue
		var bob = sin(t * 3 + p.bob) * 6
		var py = p.pos.y + bob
		if p.kind == "coin":
			draw_circle(Vector2(sx, py), 16, Color(1, 0.85, 0.2))
			draw_circle(Vector2(sx, py), 10, Color(1, 0.95, 0.5))
			draw_string(font, Vector2(sx - 6, py + 8), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.6, 0.4, 0.1))
		else:
			draw_rect(Rect2(sx - 14, py - 18, 28, 36), Color(0.3, 0.8, 0.4))
			draw_rect(Rect2(sx - 14, py - 18, 28, 36), Color(0.1, 0.4, 0.2), false, 3)
			draw_string(font, Vector2(sx - 8, py + 8), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))
	# car
	var car_screen = Vector2(car_pos.x - cam_x, car_pos.y)
	var svg = [JEEP_SVG, MOTO_SVG, MONSTER_SVG][VEHICLES[vehicle_idx].svg]
	draw_set_transform(car_screen, car_angle, Vector2.ONE)
	draw_texture_rect(svg, Rect2(-70, -50, 140, 90), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# particles
	for p in particles:
		var a = p.life / p.max
		var c = p.color
		c.a = a
		draw_circle(Vector2(p.pos.x - cam_x, p.pos.y), p.size * a, c)
	# HUD
	_draw_hud()

func _draw_hud():
	# top bar
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.08, 0.06, 0.12, 0.85))
	draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), Color(1, 0.85, 0.5), 3)
	# distance
	draw_string(font, Vector2(30, 46), "DIST %d m" % int(distance), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	# coins
	draw_circle(Vector2(340, 36), 14, Color(1, 0.85, 0.2))
	draw_string(font, Vector2(362, 46), "%d" % run_coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.9, 0.4))
	# fuel gauge
	var fr = Rect2(560, 22, 400, 30)
	draw_rect(fr, Color(0.15, 0.12, 0.2))
	var ratio = fuel / max_fuel
	var fcol = Color(0.3, 0.9, 0.4)
	if ratio < 0.3:
		fcol = Color(1, 0.3, 0.2)
	elif ratio < 0.55:
		fcol = Color(1, 0.8, 0.2)
	draw_rect(Rect2(fr.position.x, fr.position.y, fr.size.x * ratio, fr.size.y), fcol)
	draw_rect(fr, Color(1, 0.85, 0.5), false, 3)
	draw_string(font, Vector2(580, 46), "FUEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.1, 0.1, 0.1))
	# stage name
	draw_string(font, Vector2(1000, 46), STAGES[stage_idx].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 0.8))
	# controls hint
	draw_string(font, Vector2(30, 700), "RIGHT gas  LEFT brake  UP/DOWN tilt  ESC retire", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.7))

func _draw_result():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.08, 0.06, 0.12))
	# celebration
	if celebration > 0:
		for i in range(30):
			var a = t * 2 + i * 0.4
			var r = 200 + sin(t * 3 + i) * 100
			var px = 640 + cos(a) * r
			var py = 300 + sin(a) * r
			draw_circle(Vector2(px, py), 6, Color(1, 0.85, 0.3, celebration))
	draw_string(font, Vector2(340, 140), "RUN COMPLETE", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color(1, 0.9, 0.7))
	draw_string(font, Vector2(440, 200), run_over_reason, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.6, 0.4))
	# stats panel
	var pr = Rect2(340, 240, 600, 260)
	draw_rect(pr, Color(0.15, 0.12, 0.2))
	draw_rect(pr, Color(1, 0.85, 0.5), false, 4)
	draw_string(font, Vector2(380, 300), "Distance: %d m" % int(distance), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1))
	draw_string(font, Vector2(380, 350), "Coins earned: %d" % run_coins, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.85, 0.3))
	draw_string(font, Vector2(380, 400), "Best: %d m" % best_dist[stage_idx], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.8, 0.9, 1))
	if new_record:
		draw_string(font, Vector2(380, 460), "NEW RECORD!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 0.85, 0.2))
	result_btn_rects.clear()
	var b1 = Rect2(340, 540, 260, 70)
	var b2 = Rect2(640, 540, 260, 70)
	_draw_button(b1, "RETRY", Color(0.9, 0.4, 0.2))
	_draw_button(b2, "MENU", Color(0.3, 0.5, 0.7))
	result_btn_rects.append([b1, "retry"])
	result_btn_rects.append([b2, "menu"])
	draw_string(font, Vector2(340, 680), "ENTER retry  |  ESC menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.8, 0.8))

func _draw_button(r, label, col):
	draw_rect(r, col.darkened(0.3))
	draw_rect(r, col)
	draw_rect(r, Color(1, 1, 1, 0.3), false, 3)
	draw_string(font, r.position + Vector2(30, r.size.y * 0.65), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 1, 1))