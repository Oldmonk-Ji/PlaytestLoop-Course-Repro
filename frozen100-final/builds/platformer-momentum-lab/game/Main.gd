extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_BACKDROP = preload("res://assets/authored/lab_backdrop.svg")
const SVG_RUNNER = preload("res://assets/authored/runner_capsule.svg")
const SVG_KEY = preload("res://assets/authored/gold_key.svg")
const SVG_DOOR = preload("res://assets/authored/exit_door.svg")
const SVG_COIN = preload("res://assets/authored/gold_coin.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1500.0
const MOVE_ACCEL = 1400.0
const MAX_RUN = 420.0
const FRICTION = 900.0
const JUMP_VEL = -560.0
const WALL_JUMP_VX = 380.0
const WALL_JUMP_VY = -520.0
const PLAYER_W = 34.0
const PLAYER_H = 46.0
const LEVEL_TIME = 30.0

var font: Font
var state: String = "title"
var t: float = 0.0
var frame: int = 0

var player_pos: Vector2 = Vector2(200, 400)
var player_vel: Vector2 = Vector2.ZERO
var on_ground: bool = false
var on_wall: int = 0
var facing: int = 1
var coyote: float = 0.0
var jump_buffer: float = 0.0

var platforms: Array = []
var coins: Array = []
var key_pos: Vector2 = Vector2.ZERO
var key_taken: bool = false
var door_rect: Rect2 = Rect2(0, 0, 0, 0)
var door_open: bool = false

var timer: float = LEVEL_TIME
var gold_collected: int = 0
var gold_total: int = 0
var level_index: int = 0
var lab_index: int = 0
var best_times: Dictionary = {}
var best_gold: Dictionary = {}
var completed: Dictionary = {}
var result_rating: String = ""
var result_time: float = 0.0
var result_gold: int = 0
var result_win: bool = false
var flash: float = 0.0
var shake: float = 0.0
var particles: Array = []

var level_select_lab: int = 0
var level_select_cursor: int = 0

var levels: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "level_2":
		_start_level(1)
	elif scenario == "level_5":
		_start_level(4)
	elif scenario == "level_10":
		_start_level(9)
	elif scenario == "result":
		_start_level(0)
		_win_level()
	elif scenario == "title_flow":
		state = "title"
	else:
		state = "title"

func _build_levels() -> void:
	levels = [
		{"name": "Lab 01 - First Steps", "lab": 0,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(300, 500, 200, 24), Rect2(620, 420, 200, 24), Rect2(940, 340, 240, 24)],
		 "coins": [Vector2(360, 460), Vector2(400, 460), Vector2(680, 380), Vector2(720, 380), Vector2(1000, 300), Vector2(1040, 300)],
		 "key": Vector2(1080, 280), "door": Rect2(1180, 240, 80, 100)},
		{"name": "Lab 01 - Wall Bounce", "lab": 0,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(0, 300, 40, 320), Rect2(1240, 300, 40, 320), Rect2(560, 460, 160, 24)],
		 "coins": [Vector2(200, 400), Vector2(240, 360), Vector2(280, 320), Vector2(600, 420), Vector2(640, 380), Vector2(680, 340)],
		 "key": Vector2(640, 280), "door": Rect2(1180, 200, 80, 100)},
		{"name": "Lab 01 - Ascent", "lab": 0,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(200, 520, 160, 24), Rect2(440, 420, 160, 24), Rect2(680, 320, 160, 24), Rect2(920, 220, 200, 24)],
		 "coins": [Vector2(240, 480), Vector2(280, 480), Vector2(480, 380), Vector2(520, 380), Vector2(720, 280), Vector2(760, 280), Vector2(960, 180), Vector2(1000, 180)],
		 "key": Vector2(1060, 160), "door": Rect2(1180, 120, 80, 100)},
		{"name": "Lab 02 - Ice Slide", "lab": 1,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(300, 480, 300, 24), Rect2(700, 380, 300, 24)],
		 "coins": [Vector2(360, 440), Vector2(420, 440), Vector2(480, 440), Vector2(760, 340), Vector2(820, 340), Vector2(880, 340)],
		 "key": Vector2(940, 320), "door": Rect2(1180, 280, 80, 100)},
		{"name": "Lab 02 - Bounce Pad", "lab": 1,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(400, 500, 120, 24), Rect2(700, 380, 120, 24), Rect2(1000, 260, 120, 24)],
		 "coins": [Vector2(440, 460), Vector2(740, 340), Vector2(1040, 220), Vector2(1080, 220)],
		 "key": Vector2(1060, 200), "door": Rect2(1180, 160, 80, 100)},
		{"name": "Lab 02 - Conveyor", "lab": 1,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(200, 500, 400, 24), Rect2(700, 400, 400, 24)],
		 "coins": [Vector2(300, 460), Vector2(400, 460), Vector2(500, 460), Vector2(800, 360), Vector2(900, 360), Vector2(1000, 360)],
		 "key": Vector2(1040, 340), "door": Rect2(1180, 300, 80, 100)},
		{"name": "Lab 03 - Gravity Zone", "lab": 2,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(300, 400, 200, 24), Rect2(700, 300, 200, 24)],
		 "coins": [Vector2(360, 360), Vector2(420, 360), Vector2(760, 260), Vector2(820, 260)],
		 "key": Vector2(860, 240), "door": Rect2(1180, 200, 80, 100)},
		{"name": "Lab 03 - Laser Gate", "lab": 2,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(400, 500, 200, 24), Rect2(800, 400, 200, 24)],
		 "coins": [Vector2(460, 460), Vector2(520, 460), Vector2(860, 360), Vector2(920, 360)],
		 "key": Vector2(960, 340), "door": Rect2(1180, 300, 80, 100)},
		{"name": "Lab 03 - Wind Tunnel", "lab": 2,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(200, 450, 160, 24), Rect2(500, 350, 160, 24), Rect2(800, 250, 160, 24)],
		 "coins": [Vector2(240, 410), Vector2(540, 310), Vector2(840, 210), Vector2(880, 210)],
		 "key": Vector2(920, 190), "door": Rect2(1180, 140, 80, 100)},
		{"name": "Lab 04 - Gauntlet", "lab": 3,
		 "platforms": [Rect2(0, 620, 1280, 100), Rect2(0, 300, 40, 320), Rect2(1240, 300, 40, 320), Rect2(300, 480, 120, 24), Rect2(600, 380, 120, 24), Rect2(900, 280, 120, 24)],
		 "coins": [Vector2(340, 440), Vector2(640, 340), Vector2(940, 240), Vector2(980, 240), Vector2(200, 400), Vector2(240, 360)],
		 "key": Vector2(1000, 220), "door": Rect2(1180, 160, 80, 100)},
	]

func _start_level(idx: int) -> void:
	level_index = idx
	var lv = levels[idx]
	lab_index = lv["lab"]
	platforms = lv["platforms"].duplicate()
	coins = []
	for c in lv["coins"]:
		coins.append({"pos": c, "taken": false})
	gold_total = coins.size()
	gold_collected = 0
	key_pos = lv["key"]
	key_taken = false
	door_rect = lv["door"]
	door_open = false
	player_pos = Vector2(120, 560)
	player_vel = Vector2.ZERO
	timer = LEVEL_TIME
	on_ground = false
	on_wall = 0
	particles.clear()
	flash = 0.0
	shake = 0.0
	state = "play"

func _win_level() -> void:
	result_win = true
	result_time = LEVEL_TIME - timer
	result_gold = gold_collected
	var key = str(level_index)
	if not best_times.has(key) or result_time < best_times[key]:
		best_times[key] = result_time
	if not best_gold.has(key) or result_gold > best_gold[key]:
		best_gold[key] = result_gold
	completed[key] = true
	var ratio = result_time / LEVEL_TIME
	if result_gold == gold_total and ratio < 0.5:
		result_rating = "S"
	elif ratio < 0.6:
		result_rating = "A"
	elif ratio < 0.8:
		result_rating = "B"
	else:
		result_rating = "C"
	state = "result"

func _lose_level() -> void:
	result_win = false
	result_time = LEVEL_TIME - timer
	result_gold = gold_collected
	result_rating = "F"
	state = "result"

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "select"
				level_select_lab = 0
				level_select_cursor = 0
		elif state == "select":
			if kc == KEY_LEFT:
				level_select_cursor = max(0, level_select_cursor - 1)
			elif kc == KEY_RIGHT:
				level_select_cursor = min(19, level_select_cursor + 1)
			elif kc == KEY_UP:
				level_select_lab = max(0, level_select_lab - 1)
				level_select_cursor = 0
			elif kc == KEY_DOWN:
				level_select_lab = min(9, level_select_lab + 1)
				level_select_cursor = 0
			elif kc == KEY_ENTER or kc == KEY_SPACE:
				var idx = level_select_lab * 20 + level_select_cursor
				if idx < levels.size():
					_start_level(idx)
			elif kc == KEY_ESCAPE:
				state = "title"
		elif state == "play":
			if kc == KEY_SPACE or kc == KEY_UP or kc == KEY_W:
				jump_buffer = 0.12
			elif kc == KEY_ESCAPE:
				state = "title"
		elif state == "result":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_start_level(level_index)
			elif kc == KEY_ESCAPE:
				state = "select"

func _process(delta: float) -> void:
	t += delta
	frame += 1
	flash = max(0.0, flash - delta * 3.0)
	shake = max(0.0, shake - delta * 4.0)
	if state == "play":
		_update_play(delta)
	_update_particles(delta)

func _update_play(delta: float) -> void:
	timer -= delta
	if timer <= 0:
		timer = 0
		_lose_level()
		return
	var left = Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	var right = Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var dir = 0
	if left: dir -= 1
	if right: dir += 1
	if dir != 0:
		facing = dir
		player_vel.x += dir * MOVE_ACCEL * delta
		player_vel.x = clamp(player_vel.x, -MAX_RUN, MAX_RUN)
	else:
		if on_ground:
			if abs(player_vel.x) < FRICTION * delta:
				player_vel.x = 0
			else:
				player_vel.x -= sign(player_vel.x) * FRICTION * delta
	player_vel.y += GRAVITY * delta
	if player_vel.y > 1200:
		player_vel.y = 1200
	coyote = max(0.0, coyote - delta)
	jump_buffer = max(0.0, jump_buffer - delta)
	if jump_buffer > 0:
		if on_ground or coyote > 0:
			player_vel.y = JUMP_VEL
			jump_buffer = 0
			coyote = 0
			on_ground = false
			_spawn_particles(player_pos + Vector2(0, PLAYER_H * 0.5), Color(0.5, 0.9, 0.85), 6)
		elif on_wall != 0:
			player_vel.x = -on_wall * WALL_JUMP_VX
			player_vel.y = WALL_JUMP_VY
			jump_buffer = 0
			on_wall = 0
			_spawn_particles(player_pos, Color(1.0, 0.7, 0.2), 8)
			shake = 0.3
	var new_pos = player_pos + player_vel * delta
	on_ground = false
	on_wall = 0
	var rect = Rect2(new_pos.x - PLAYER_W * 0.5, new_pos.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H)
	for p in platforms:
		if rect.intersects(p):
			var overlap_x = min(rect.end.x, p.end.x) - max(rect.position.x, p.position.x)
			var overlap_y = min(rect.end.y, p.end.y) - max(rect.position.y, p.position.y)
			if overlap_y < overlap_x:
				if player_vel.y > 0 and rect.position.y < p.position.y:
					new_pos.y = p.position.y - PLAYER_H * 0.5
					player_vel.y = 0
					on_ground = true
					coyote = 0.1
				elif player_vel.y < 0:
					new_pos.y = p.end.y + PLAYER_H * 0.5
					player_vel.y = 0
			else:
				if player_vel.x > 0:
					new_pos.x = p.position.x - PLAYER_W * 0.5
					on_wall = 1
				elif player_vel.x < 0:
					new_pos.x = p.end.x + PLAYER_W * 0.5
					on_wall = -1
				player_vel.x = 0
			rect = Rect2(new_pos.x - PLAYER_W * 0.5, new_pos.y - PLAYER_H * 0.5, PLAYER_W, PLAYER_H)
	player_pos = new_pos
	if player_pos.y > VIEW_H + 100:
		_lose_level()
		return
	for c in coins:
		if not c["taken"]:
			if player_pos.distance_to(c["pos"]) < 32:
				c["taken"] = true
				gold_collected += 1
				_spawn_particles(c["pos"], Color(1.0, 0.75, 0.2), 10)
				flash = 0.4
	if not key_taken and player_pos.distance_to(key_pos) < 40:
		key_taken = true
		door_open = true
		_spawn_particles(key_pos, Color(1.0, 0.85, 0.3), 14)
		flash = 0.6
	if door_open and door_rect.has_point(player_pos):
		_win_level()

func _spawn_particles(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang = randf() * TAU
		var spd = 80.0 + randf() * 160.0
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.5, "col": col})

func _update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["pos"] += p["vel"] * delta
		p["vel"].y += 400 * delta
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)

func _draw() -> void:
	var offset = Vector2.ZERO
	if shake > 0:
		offset = Vector2(randf_range(-4, 4), randf_range(-4, 4)) * shake
	draw_set_transform(offset)
	if state == "title":
		_draw_title()
	elif state == "select":
		_draw_select()
	elif state == "play":
		_draw_play()
	elif state == "result":
		_draw_result()
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_title(self, t)
	var f = font
	draw_string(f, Vector2(0, 200), "MOMENTUM LAB", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 84, Color(0.5, 0.95, 0.9))
	draw_string(f, Vector2(0, 260), "A momentum physics platformer", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.7, 0.85, 0.9))
	draw_texture_rect(SVG_RUNNER, Rect2(VIEW_W * 0.5 - 60, 320, 120, 120), false)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(0, 520), "PRESS ENTER TO BEGIN", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 36, Color(1, 0.85, 0.3, pulse))
	draw_string(f, Vector2(0, 600), "Arrow Keys / WASD to move   SPACE to jump & wall-jump", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(0.6, 0.75, 0.8))
	draw_string(f, Vector2(0, 640), "Collect gold, grab the key, reach the door before time runs out", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.5, 0.65, 0.7))

func _draw_select() -> void:
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_top_bar(self)
	var f = font
	draw_string(f, Vector2(0, 70), "SELECT LEVEL", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 44, Color(0.5, 0.95, 0.9))
	var lab_names = ["First Steps", "Ice Slide", "Gravity Zone", "Gauntlet", "Lab 05", "Lab 06", "Lab 07", "Lab 08", "Lab 09", "Lab 10"]
	for i in range(10):
		var y = 120 + i * 52
		var active = i == level_select_lab
		var col = Color(0.5, 0.95, 0.9) if active else Color(0.4, 0.55, 0.65)
		var bg = Color(0.1, 0.25, 0.35, 0.8) if active else Color(0.06, 0.15, 0.22, 0.6)
		draw_rect(Rect2(60, y, 300, 44), bg)
		if active:
			draw_rect(Rect2(60, y, 6, 44), Color(0.5, 0.95, 0.9))
		draw_string(f, Vector2(80, y + 30), "LAB %02d  %s" % [i + 1, lab_names[i]], HORIZONTAL_ALIGNMENT_LEFT, 280, 22, col)
	var grid_x = 420
	var grid_y = 120
	for i in range(20):
		var col_i = i % 5
		var row_i = i / 5
		var x = grid_x + col_i * 160
		var y = grid_y + row_i * 110
		var idx = level_select_lab * 20 + i
		var is_sel = i == level_select_cursor
		var done = completed.has(str(idx))
		var bg2 = Color(0.15, 0.35, 0.45) if is_sel else Color(0.08, 0.18, 0.26)
		draw_rect(Rect2(x, y, 140, 90), bg2)
		draw_rect(Rect2(x, y, 140, 90), Color(0.5, 0.95, 0.9) if is_sel else Color(0.2, 0.4, 0.5), false, 3)
		draw_string(f, Vector2(x + 10, y + 30), "%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 120, 24, Color(0.9, 0.95, 1.0))
		if done:
			draw_string(f, Vector2(x + 10, y + 60), "BEST %.1fs" % best_times.get(str(idx), 0.0), HORIZONTAL_ALIGNMENT_LEFT, 120, 18, Color(1, 0.85, 0.3))
			draw_string(f, Vector2(x + 10, y + 80), "GOLD %d" % best_gold.get(str(idx), 0), HORIZONTAL_ALIGNMENT_LEFT, 120, 18, Color(1, 0.85, 0.3))
		else:
			draw_string(f, Vector2(x + 10, y + 60), "LOCKED" if idx >= levels.size() else "READY", HORIZONTAL_ALIGNMENT_LEFT, 120, 18, Color(0.5, 0.6, 0.7))
	draw_string(f, Vector2(0, 680), "ARROWS to navigate   ENTER to play   ESC to return", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.75, 0.8))

func _draw_play() -> void:
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_facility(self, t, false)
	for p in platforms:
		RenderKit.draw_grid_panel(self, p.position, 24, int(p.size.x / 24), int(p.size.y / 24))
		draw_rect(p, Color(0.2, 0.5, 0.6, 0.9), false, 3)
		draw_rect(Rect2(p.position.x, p.position.y, p.size.x, 4), Color(0.5, 0.95, 0.9))
	for c in coins:
		if not c["taken"]:
			var bob = sin(t * 4.0 + c["pos"].x * 0.01) * 4.0
			draw_texture_rect(SVG_COIN, Rect2(c["pos"].x - 16, c["pos"].y - 16 + bob, 32, 32), false)
	if not key_taken:
		var kb = sin(t * 3.0) * 5.0
		draw_texture_rect(SVG_KEY, Rect2(key_pos.x - 24, key_pos.y - 24 + kb, 48, 48), false)
	var door_col = Color(0.5, 0.95, 0.9) if door_open else Color(0.4, 0.5, 0.6)
	draw_texture_rect(SVG_DOOR, door_rect, false, door_col)
	if door_open:
		var glow = 0.3 + 0.3 * sin(t * 5.0)
		draw_rect(door_rect.grow(6), Color(0.5, 0.95, 0.9, glow), false, 4)
	var pcol = Color(0.5, 0.95, 0.9)
	if on_wall != 0:
		pcol = Color(1.0, 0.75, 0.2)
	draw_texture_rect(SVG_RUNNER, Rect2(player_pos.x - 30, player_pos.y - 30, 60, 60), false, pcol)
	for p in particles:
		var a = p["life"] / 0.5
		draw_circle(p["pos"], 5 * a, Color(p["col"].r, p["col"].g, p["col"].b, a))
	_draw_hud()

func _draw_hud() -> void:
	RenderKit.draw_hud(self, level_index + 1, gold_collected, timer, LEVEL_TIME, door_open)
	var f = font
	draw_string(f, Vector2(30, 50), "LAB %02d  LEVEL %02d" % [lab_index + 1, level_index + 1], HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(0.5, 0.95, 0.9))
	draw_string(f, Vector2(30, 90), "GOLD %d / %d" % [gold_collected, gold_total], HORIZONTAL_ALIGNMENT_LEFT, 300, 24, Color(1, 0.85, 0.3))
	var tcol = Color(1, 0.3, 0.3) if timer < 8 else Color(0.9, 0.95, 1.0)
	draw_string(f, Vector2(VIEW_W - 330, 50), "TIME %.1f" % timer, HORIZONTAL_ALIGNMENT_RIGHT, 300, 30, tcol)
	if key_taken:
		draw_string(f, Vector2(VIEW_W - 330, 90), "KEY ACQUIRED", HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Color(1, 0.85, 0.3))
	else:
		draw_string(f, Vector2(VIEW_W - 330, 90), "FIND THE KEY", HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Color(0.6, 0.75, 0.8))
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 0.85, 0.3, flash * 0.15))

func _draw_result() -> void:
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_result_backdrop(self, t)
	var f = font
	var title = "LEVEL COMPLETE" if result_win else "TIME'S UP"
	var tcol = Color(0.5, 0.95, 0.9) if result_win else Color(1, 0.4, 0.4)
	draw_string(f, Vector2(0, 180), title, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, tcol)
	if result_win:
		draw_string(f, Vector2(0, 280), "RATING: %s" % result_rating, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, Color(1, 0.85, 0.3))
		draw_string(f, Vector2(0, 350), "TIME: %.2fs" % result_time, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.9, 0.95, 1.0))
		draw_string(f, Vector2(0, 400), "GOLD: %d / %d" % [result_gold, gold_total], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1, 0.85, 0.3))
	else:
		draw_string(f, Vector2(0, 300), "GOLD COLLECTED: %d / %d" % [result_gold, gold_total], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1, 0.85, 0.3))
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(0, 520), "ENTER to retry   ESC for level select", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.7, 0.85, 0.9, pulse))