extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const TITLE_ART = preload("res://assets/authored/title_highway.svg")
const COAST_ART = preload("res://assets/authored/biome_coast.svg")
const DESERT_ART = preload("res://assets/authored/biome_desert.svg")
const MOUNTAIN_ART = preload("res://assets/authored/biome_mountain.svg")
const MEDAL_ART = preload("res://assets/authored/medal_badge.svg")

const WORLD_W = 2400.0
const WORLD_H = 1600.0
const VIEW_W = 1280.0
const VIEW_H = 720.0

const STATE_TITLE = 0
const STATE_WORLD = 1
const STATE_RACE = 2
const STATE_RESULT = 3

const BIOME_COAST = 0
const BIOME_DESERT = 1
const BIOME_MOUNTAIN = 2

var state = STATE_TITLE
var t = 0.0
var font = null

var car_pos = Vector2(1200, 800)
var car_vel = Vector2.ZERO
var car_angle = 0.0
var car_tilt = 0.0
var drifting = false
var drift_charge = 0.0
var boost_timer = 0.0
var skid_marks = []
var cam_pos = Vector2(1200, 800)

var tracks = []
var current_track = -1
var race_time = 0.0
var race_started = false
var race_finished = false
var next_checkpoint = 0
var best_times = {}
var medals = {}
var unlocked = {}
var unlock_anim = 0.0
var unlock_name = ""
var result_medal = ""
var result_time = 0.0
var result_best = false

var keys = {}
var title_btn = Rect2(490, 470, 300, 80)
var restart_btn = Rect2(490, 560, 300, 70)
var continue_btn = Rect2(490, 470, 300, 70)

var speed_lines = []
var particles = []

func _ready():
	font = ThemeDB.fallback_font
	_setup_tracks()
	_setup_speed_lines()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "coast_race":
		state = STATE_WORLD
		car_pos = Vector2(600, 500)
		_start_race(0)
	elif scenario == "desert_race":
		state = STATE_WORLD
		car_pos = Vector2(1500, 500)
		_start_race(1)
	elif scenario == "mountain_race":
		state = STATE_WORLD
		car_pos = Vector2(1900, 1100)
		_start_race(2)
	elif scenario == "result":
		state = STATE_RESULT
		result_medal = "gold"
		result_time = 42.5
		result_best = true
		unlock_name = "Canyon Sprint"
		unlock_anim = 1.0
	elif scenario == "world":
		state = STATE_WORLD
		car_pos = Vector2(1200, 800)
	else:
		state = STATE_TITLE

func _setup_tracks():
	tracks = [
		{
			"name": "Coastal Loop",
			"biome": BIOME_COAST,
			"center": Vector2(600, 500),
			"color": Color(0.18, 0.77, 0.71),
			"checkpoints": [Vector2(600, 380), Vector2(760, 500), Vector2(600, 620), Vector2(440, 500)],
			"start": Vector2(600, 380),
			"gold": 30.0, "silver": 38.0, "bronze": 48.0,
			"unlock": 1
		},
		{
			"name": "Canyon Sprint",
			"biome": BIOME_DESERT,
			"center": Vector2(1500, 500),
			"color": Color(0.96, 0.64, 0.35),
			"checkpoints": [Vector2(1500, 340), Vector2(1720, 420), Vector2(1700, 620), Vector2(1300, 620), Vector2(1280, 420)],
			"start": Vector2(1500, 340),
			"gold": 34.0, "silver": 44.0, "bronze": 56.0,
			"unlock": 2
		},
		{
			"name": "Mountain Pass",
			"biome": BIOME_MOUNTAIN,
			"center": Vector2(1900, 1100),
			"color": Color(0.55, 0.65, 0.85),
			"checkpoints": [Vector2(1900, 940), Vector2(2100, 1000), Vector2(2120, 1200), Vector2(1900, 1280), Vector2(1700, 1200), Vector2(1680, 1000)],
			"start": Vector2(1900, 940),
			"gold": 40.0, "silver": 52.0, "bronze": 66.0,
			"unlock": -1
		}
	]
	unlocked[0] = true
	unlocked[1] = false
	unlocked[2] = false

func _setup_speed_lines():
	speed_lines = []
	for i in range(24):
		speed_lines.append({
			"x": randf() * VIEW_W,
			"y": randf() * VIEW_H,
			"len": 40.0 + randf() * 120.0,
			"speed": 400.0 + randf() * 600.0
		})

func _input(event):
	if event is InputEventKey:
		if event.pressed:
			keys[event.keycode] = true
			if event.keycode == KEY_ESCAPE:
				if state == STATE_RACE:
					state = STATE_WORLD
					race_started = false
				elif state == STATE_RESULT:
					state = STATE_WORLD
				elif state == STATE_WORLD:
					state = STATE_TITLE
			if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
				if state == STATE_TITLE:
					state = STATE_WORLD
					car_pos = Vector2(1200, 800)
					car_vel = Vector2.ZERO
				elif state == STATE_RESULT:
					state = STATE_WORLD
		else:
			keys[event.keycode] = false
	if event is InputEventMouseButton and event.pressed:
		if state == STATE_TITLE and title_btn.has_point(event.position):
			state = STATE_WORLD
			car_pos = Vector2(1200, 800)
			car_vel = Vector2.ZERO
		elif state == STATE_RESULT:
			if continue_btn.has_point(event.position):
				state = STATE_WORLD
			elif restart_btn.has_point(event.position):
				_start_race(current_track)

func _process(delta):
	t += delta
	if state == STATE_WORLD or state == STATE_RACE:
		_update_car(delta)
		_update_camera(delta)
		if state == STATE_RACE and race_started and not race_finished:
			race_time += delta
			_check_checkpoints()
	if unlock_anim > 0.0:
		unlock_anim = max(0.0, unlock_anim - delta * 0.5)
	_update_particles(delta)
	queue_redraw()

func _update_car(delta):
	var accel = 0.0
	var steer = 0.0
	if keys.has(KEY_UP) and keys[KEY_UP]:
		accel = 1.0
	if keys.has(KEY_DOWN) and keys[KEY_DOWN]:
		accel = -1.0
	if keys.has(KEY_LEFT) and keys[KEY_LEFT]:
		steer = -1.0
	if keys.has(KEY_RIGHT) and keys[KEY_RIGHT]:
		steer = 1.0
	if keys.has(KEY_W) and keys[KEY_W]:
		accel = 1.0
	if keys.has(KEY_S) and keys[KEY_S]:
		accel = -1.0
	if keys.has(KEY_A) and keys[KEY_A]:
		steer = -1.0
	if keys.has(KEY_D) and keys[KEY_D]:
		steer = 1.0

	var speed = car_vel.length()
	var max_speed = 520.0
	if boost_timer > 0.0:
		max_speed = 720.0
		boost_timer -= delta

	if accel > 0.0:
		car_vel += Vector2(cos(car_angle), sin(car_angle)) * 380.0 * delta
	elif accel < 0.0:
		car_vel -= Vector2(cos(car_angle), sin(car_angle)) * 300.0 * delta
	else:
		car_vel *= (1.0 - 1.2 * delta)

	if speed > 5.0:
		var turn_rate = 2.6 * clamp(speed / 200.0, 0.3, 1.0)
		car_angle += steer * turn_rate * delta
		car_tilt = lerp(car_tilt, steer * 0.35, delta * 8.0)
	else:
		car_tilt = lerp(car_tilt, 0.0, delta * 8.0)

	var drift_key = keys.has(KEY_SHIFT) and keys[KEY_SHIFT]
	if drift_key and speed > 150.0 and abs(steer) > 0.1:
		drifting = true
		drift_charge += delta
		car_vel = car_vel.rotated(steer * 0.6 * delta)
		if randf() < 0.5:
			skid_marks.append({"pos": car_pos, "life": 2.0, "angle": car_angle})
	else:
		if drifting and drift_charge > 0.4:
			boost_timer = min(1.5, drift_charge * 1.2)
			_spawn_boost_particles()
		drifting = false
		drift_charge = 0.0

	if car_vel.length() > max_speed:
		car_vel = car_vel.normalized() * max_speed

	car_pos += car_vel * delta
	car_pos.x = clamp(car_pos.x, 40.0, WORLD_W - 40.0)
	car_pos.y = clamp(car_pos.y, 40.0, WORLD_H - 40.0)

	for m in skid_marks:
		m["life"] -= delta
	skid_marks = skid_marks.filter(func(m): return m["life"] > 0.0)

func _spawn_boost_particles():
	for i in range(12):
		particles.append({
			"pos": car_pos + Vector2(randf_range(-20, 20), randf_range(-20, 20)),
			"vel": Vector2(randf_range(-100, 100), randf_range(-100, 100)),
			"life": 0.6,
			"color": Color(1.0, 0.85, 0.3)
		})

func _update_particles(delta):
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0.0)

func _update_camera(delta):
	var target = car_pos - Vector2(VIEW_W / 2, VIEW_H / 2)
	target.x = clamp(target.x, 0.0, WORLD_W - VIEW_W)
	target.y = clamp(target.y, 0.0, WORLD_H - VIEW_H)
	cam_pos = cam_pos.lerp(target, delta * 5.0)

func _start_race(idx):
	current_track = idx
	state = STATE_RACE
	race_time = 0.0
	race_started = false
	race_finished = false
	next_checkpoint = 0
	var tr = tracks[idx]
	car_pos = tr["start"]
	car_vel = Vector2.ZERO
	car_angle = PI / 2
	skid_marks.clear()

func _check_checkpoints():
	var tr = tracks[current_track]
	var cps = tr["checkpoints"]
	if next_checkpoint < cps.size():
		var target = cps[next_checkpoint]
		if car_pos.distance_to(target) < 70.0:
			next_checkpoint += 1
			if next_checkpoint >= cps.size():
				_finish_race()

func _finish_race():
	race_finished = true
	race_started = false
	result_time = race_time
	var tr = tracks[current_track]
	var medal = ""
	if race_time <= tr["gold"]:
		medal = "gold"
	elif race_time <= tr["silver"]:
		medal = "silver"
	elif race_time <= tr["bronze"]:
		medal = "bronze"
	result_medal = medal
	var key = current_track
	if not best_times.has(key) or race_time < best_times[key]:
		best_times[key] = race_time
		result_best = true
	else:
		result_best = false
	if medal != "":
		medals[key] = medal
		var unlock_idx = tr["unlock"]
		if unlock_idx >= 0 and not unlocked[unlock_idx]:
			unlocked[unlock_idx] = true
			unlock_name = tracks[unlock_idx]["name"]
			unlock_anim = 1.0
	state = STATE_RESULT

func _draw():
	if state == STATE_TITLE:
		_draw_title()
	elif state == STATE_WORLD or state == STATE_RACE:
		_draw_world()
		_draw_hud()
		if state == STATE_RACE:
			_draw_race_hud()
	elif state == STATE_RESULT:
		_draw_result()

func _draw_title():
	draw_texture_rect(TITLE_ART, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var f = font
	draw_string(f, Vector2(0, 180), "COAST & CANYON", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color(1, 0.95, 0.8))
	draw_string(f, Vector2(0, 240), "OPEN ROAD", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 40, Color(1, 0.6, 0.4))
	RenderKit.draw_button(self, title_btn, true)
	draw_string(f, Vector2(title_btn.position.x, title_btn.position.y + 52), "START ENGINE", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 32, Color(0.1, 0.05, 0.15))
	draw_string(f, Vector2(0, 640), "Arrow Keys / WASD to drive  •  SHIFT to drift  •  ENTER to start", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(1, 0.9, 0.7))

func _draw_world():
	var offset = -cam_pos
	_draw_biome_backgrounds(offset)
	_draw_tracks(offset)
	_draw_skid_marks(offset)
	_draw_particles(offset)
	_draw_car(offset)
	_draw_speed_effect()

func _draw_biome_backgrounds(offset):
	var f = font
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.12, 0.1, 0.18))
	var coast_rect = Rect2(offset.x, offset.y, 1200, 800)
	draw_texture_rect(COAST_ART, coast_rect, false)
	var desert_rect = Rect2(offset.x + 1200, offset.y, 1200, 800)
	draw_texture_rect(DESERT_ART, desert_rect, false)
	var mountain_rect = Rect2(offset.x, offset.y + 800, 1200, 800)
	draw_texture_rect(MOUNTAIN_ART, mountain_rect, false)
	draw_rect(Rect2(offset.x + 1200, offset.y + 800, 1200, 800), Color(0.2, 0.25, 0.35))
	draw_string(f, Vector2(offset.x + 40, offset.y + 60), "COASTAL ROAD", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))
	draw_string(f, Vector2(offset.x + 1240, offset.y + 60), "DESERT CANYON", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))
	draw_string(f, Vector2(offset.x + 40, offset.y + 860), "MOUNTAIN PASS", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))

func _draw_tracks(offset):
	var f = font
	for i in range(tracks.size()):
		var tr = tracks[i]
		var center = tr["center"] + offset
		var cps = tr["checkpoints"]
		var col = tr["color"]
		if not unlocked[i]:
			col = Color(0.4, 0.4, 0.4)
		for j in range(cps.size()):
			var a = cps[j] + offset
			var b = cps[(j + 1) % cps.size()] + offset
			draw_line(a, b, col, 18.0)
			draw_line(a, b, Color(1, 1, 1, 0.3), 4.0)
		for j in range(cps.size()):
			var cp = cps[j] + offset
			var is_next = (state == STATE_RACE and i == current_track and j == next_checkpoint)
			var r = 22.0 if is_next else 14.0
			var c = Color(1, 0.9, 0.3) if is_next else col
			draw_circle(cp, r, c)
			draw_circle(cp, r * 0.5, Color(1, 1, 1, 0.6))
		var start = tr["start"] + offset
		draw_rect(Rect2(start.x - 30, start.y - 8, 60, 16), Color(1, 1, 1))
		draw_rect(Rect2(start.x - 30, start.y - 8, 15, 16), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(start.x, start.y - 8, 15, 16), Color(0.1, 0.1, 0.1))
		var label = tr["name"]
		if not unlocked[i]:
			label += " [LOCKED]"
		draw_string(f, center + Vector2(-100, -120), label, HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(1, 1, 1))
		if medals.has(i):
			var mc = Color(1, 0.85, 0.3) if medals[i] == "gold" else (Color(0.8, 0.8, 0.9) if medals[i] == "silver" else Color(0.8, 0.5, 0.3))
			draw_circle(center + Vector2(0, -90), 12, mc)

func _draw_skid_marks(offset):
	for m in skid_marks:
		var p = m["pos"] + offset
		var alpha = clamp(m["life"] / 2.0, 0.0, 1.0)
		draw_circle(p, 6.0, Color(0.1, 0.1, 0.1, alpha * 0.6))

func _draw_particles(offset):
	for p in particles:
		var pos = p["pos"] + offset
		var alpha = clamp(p["life"] / 0.6, 0.0, 1.0)
		draw_circle(pos, 5.0, Color(p["color"].r, p["color"].g, p["color"].b, alpha))

func _draw_car(offset):
	var pos = car_pos + offset
	draw_set_transform(pos, car_angle + car_tilt, Vector2.ONE)
	draw_rect(Rect2(-28, -16, 56, 32), Color(1, 0.36, 0.56))
	draw_rect(Rect2(-18, -12, 36, 24), Color(1, 0.9, 0.7))
	draw_rect(Rect2(-28, -16, 56, 6), Color(0.8, 0.2, 0.4))
	draw_rect(Rect2(-28, 10, 56, 6), Color(0.8, 0.2, 0.4))
	draw_circle(Vector2(-18, -16), 6, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(18, -16), 6, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(-18, 16), 6, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(18, 16), 6, Color(0.1, 0.1, 0.1))
	if boost_timer > 0.0:
		draw_circle(Vector2(-32, 0), 10, Color(1, 0.8, 0.2, 0.8))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_speed_effect():
	var speed = car_vel.length()
	if speed > 350.0:
		var intensity = clamp((speed - 350.0) / 300.0, 0.0, 1.0)
		for sl in speed_lines:
			var x = fmod(sl["x"] + t * sl["speed"] * intensity, VIEW_W)
			var y = sl["y"]
			draw_line(Vector2(x, y), Vector2(x + sl["len"] * intensity, y), Color(1, 1, 1, 0.15 * intensity), 3.0)

func _draw_hud():
	RenderKit.draw_top_bar(self)
	var f = font
	var speed = car_vel.length()
	var speed_kmh = int(speed * 0.5)
	draw_string(f, Vector2(30, 50), "SPEED", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(30, 90), str(speed_kmh) + " km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(1, 0.9, 0.4))
	var meter_rect = Rect2(30, 100, 200, 16)
	RenderKit.draw_meter(self, meter_rect, clamp(speed / 720.0, 0.0, 1.0), speed > 600.0)
	if boost_timer > 0.0:
		draw_string(f, Vector2(30, 150), "BOOST!", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.6, 0.2))
	if drifting:
		draw_string(f, Vector2(30, 180), "DRIFTING", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.4, 0.6))
	if state == STATE_WORLD:
		draw_string(f, Vector2(VIEW_W - 400, 50), "Explore the world", HORIZONTAL_ALIGNMENT_RIGHT, 370, 24, Color(0.9, 0.9, 1.0))
		draw_string(f, Vector2(VIEW_W - 400, 80), "Drive to a track start line", HORIZONTAL_ALIGNMENT_RIGHT, 370, 22, Color(0.8, 0.8, 0.9))
		for i in range(tracks.size()):
			var tr = tracks[i]
			var y = 130 + i * 40
			var status = "LOCKED"
			var col = Color(0.5, 0.5, 0.5)
			if unlocked[i]:
				status = "OPEN"
				col = Color(0.4, 1.0, 0.6)
				if medals.has(i):
					status = medals[i].to_upper()
					col = Color(1, 0.85, 0.3)
			draw_string(f, Vector2(VIEW_W - 400, y), tr["name"] + ": " + status, HORIZONTAL_ALIGNMENT_RIGHT, 370, 22, col)
	if unlock_anim > 0.0:
		var alpha = clamp(unlock_anim, 0.0, 1.0)
		draw_rect(Rect2(VIEW_W / 2 - 250, 200, 500, 100), Color(0.1, 0.05, 0.15, alpha * 0.9))
		draw_rect(Rect2(VIEW_W / 2 - 250, 200, 500, 100), Color(1, 0.85, 0.3, alpha), false, 4.0)
		draw_string(f, Vector2(VIEW_W / 2 - 250, 250), "TRACK UNLOCKED!", HORIZONTAL_ALIGNMENT_CENTER, 500, 32, Color(1, 0.85, 0.3, alpha))
		draw_string(f, Vector2(VIEW_W / 2 - 250, 285), unlock_name, HORIZONTAL_ALIGNMENT_CENTER, 500, 24, Color(1, 1, 1, alpha))

func _draw_race_hud():
	var f = font
	var tr = tracks[current_track]
	RenderKit.draw_panel(self, Rect2(VIEW_W / 2 - 200, 20, 400, 100))
	draw_string(f, Vector2(VIEW_W / 2 - 200, 55), tr["name"], HORIZONTAL_ALIGNMENT_CENTER, 400, 26, Color(1, 0.9, 0.7))
	var time_str = _format_time(race_time)
	draw_string(f, Vector2(VIEW_W / 2 - 200, 95), time_str, HORIZONTAL_ALIGNMENT_CENTER, 400, 36, Color(1, 1, 1))
	var best_str = "--:--"
	if best_times.has(current_track):
		best_str = _format_time(best_times[current_track])
	draw_string(f, Vector2(VIEW_W / 2 - 200, 140), "BEST: " + best_str, HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(0.8, 0.9, 1.0))
	var cps = tr["checkpoints"]
	draw_string(f, Vector2(VIEW_W / 2 - 200, 170), "CP: " + str(next_checkpoint) + "/" + str(cps.size()), HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color(0.9, 0.9, 0.9))
	draw_string(f, Vector2(VIEW_W - 300, 50), "ESC to exit race", HORIZONTAL_ALIGNMENT_RIGHT, 270, 22, Color(0.8, 0.8, 0.9))

func _format_time(seconds):
	var mins = int(seconds / 60.0)
	var secs = int(seconds) % 60
	var ms = int((seconds - floor(seconds)) * 100.0)
	return "%02d:%02d.%02d" % [mins, secs, ms]

func _draw_result():
	RenderKit.draw_result_backdrop(self, t)
	var f = font
	RenderKit.draw_panel(self, Rect2(VIEW_W / 2 - 300, 100, 600, 500))
	draw_string(f, Vector2(VIEW_W / 2 - 300, 160), "RACE COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 600, 40, Color(1, 0.9, 0.7))
	var tr = tracks[current_track] if current_track >= 0 else tracks[0]
	draw_string(f, Vector2(VIEW_W / 2 - 300, 210), tr["name"], HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.9, 0.9, 1.0))
	draw_string(f, Vector2(VIEW_W / 2 - 300, 270), _format_time(result_time), HORIZONTAL_ALIGNMENT_CENTER, 600, 48, Color(1, 1, 1))
	if result_best:
		draw_string(f, Vector2(VIEW_W / 2 - 300, 310), "NEW BEST TIME!", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1, 0.85, 0.3))
	if result_medal != "":
		var medal_col = Color(1, 0.85, 0.3) if result_medal == "gold" else (Color(0.8, 0.8, 0.9) if result_medal == "silver" else Color(0.8, 0.5, 0.3))
		draw_texture_rect(MEDAL_ART, Rect2(VIEW_W / 2 - 50, 330, 100, 100), false)
		draw_string(f, Vector2(VIEW_W / 2 - 300, 460), result_medal.to_upper() + " MEDAL", HORIZONTAL_ALIGNMENT_CENTER, 600, 32, medal_col)
	else:
		draw_string(f, Vector2(VIEW_W / 2 - 300, 400), "No medal - try again!", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.9, 0.6, 0.6))
	if unlock_anim > 0.0:
		draw_string(f, Vector2(VIEW_W / 2 - 300, 500), "UNLOCKED: " + unlock_name, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.4, 1.0, 0.6))
	RenderKit.draw_button(self, continue_btn, true)
	draw_string(f, Vector2(continue_btn.position.x, continue_btn.position.y + 46), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, continue_btn.size.x, 28, Color(0.1, 0.05, 0.15))
	RenderKit.draw_button(self, restart_btn, true)
	draw_string(f, Vector2(restart_btn.position.x, restart_btn.position.y + 46), "RETRY", HORIZONTAL_ALIGNMENT_CENTER, restart_btn.size.x, 28, Color(0.1, 0.05, 0.15))