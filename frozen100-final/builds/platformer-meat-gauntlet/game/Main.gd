extends Node2D

const HERO_SVG = preload("res://assets/authored/meat_hero.svg")
const SAW_SVG = preload("res://assets/authored/saw_blade.svg")
const SPIKE_SVG = preload("res://assets/authored/spike_trap.svg")
const GHOST_SVG = preload("res://assets/authored/ghost_meat.svg")
const ARENA_SVG = preload("res://assets/authored/arena_frame.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const PLAY_LEFT = 60.0
const PLAY_RIGHT = 1220.0
const PLAY_TOP = 100.0
const PLAY_BOTTOM = 620.0
const GRAVITY = 2200.0
const MOVE_SPEED = 340.0
const JUMP_VEL = -720.0
const PLAYER_SIZE = 34.0
const MAX_DEATHS_SHOWN = 9999

const PAL_BG = Color(0.10, 0.08, 0.13)
const PAL_PANEL = Color(0.16, 0.12, 0.20)
const PAL_PANEL_LIGHT = Color(0.24, 0.18, 0.30)
const PAL_ACCENT = Color(1.0, 0.35, 0.23)
const PAL_ACCENT2 = Color(1.0, 0.78, 0.30)
const PAL_TEXT = Color(0.96, 0.94, 0.90)
const PAL_DIM = Color(0.62, 0.58, 0.66)
const PAL_GOOD = Color(0.42, 0.92, 0.55)
const PAL_GHOST = Color(0.55, 0.80, 1.0, 0.55)

var font: Font
var state: String = "title"
var t: float = 0.0
var deaths: int = 0
var current_level: int = 0
var unlocked_levels: int = 1
var level_times: Dictionary = {}
var level_ghosts: Dictionary = {}
var level_deaths: Dictionary = {}
var level_start_time: float = 0.0
var level_elapsed: float = 0.0
var flash_timer: float = 0.0
var respawn_timer: float = 0.0
var win_timer: float = 0.0
var ghost_playback: Array = []
var ghost_playback_idx: int = 0
var ghost_pos: Vector2 = Vector2.ZERO
var ghost_visible: bool = false
var recording: Array = []
var record_timer: float = 0.0
var title_sel: int = 0
var world_sel: int = 0
var result_timer: float = 0.0
var shake: float = 0.0
var particles: Array = []
var scenario: String = ""

var player_pos: Vector2 = Vector2.ZERO
var player_vel: Vector2 = Vector2.ZERO
var player_on_ground: bool = false
var player_alive: bool = true
var player_facing: float = 1.0
var jump_buffer: float = 0.0
var coyote: float = 0.0

var level_data: Dictionary = {}
var saws: Array = []
var spikes: Array = []
var crumbles: Array = []
var platforms: Array = []
var goal_rect: Rect2 = Rect2()
var spawn_pos: Vector2 = Vector2.ZERO

var keys_down: Dictionary = {}

func _ready() -> void:
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_build_levels()
	if scenario == "level_1":
		_start_level(0)
	elif scenario == "level_2":
		_start_level(1)
	elif scenario == "level_3":
		_start_level(2)
	elif scenario == "world_2":
		unlocked_levels = 11
		_start_level(10)
	elif scenario == "result":
		unlocked_levels = 10
		state = "world_result"
		world_sel = 0
		result_timer = 0.0
	else:
		state = "title"
	queue_redraw()

func _build_levels() -> void:
	# 50 levels across 5 worlds. Each level is a compact single-screen gauntlet.
	# Layout: platforms (Rect2), saws (pos, radius, patrol), spikes (rect, timer), crumbles (rect), goal rect.
	var all_levels: Array = []
	# World 1: simple jumps, one saw, one spike
	all_levels.append(_mk_level([
		Rect2(60, 560, 300, 60),
		Rect2(420, 480, 200, 40),
		Rect2(700, 400, 200, 40),
		Rect2(980, 320, 240, 60),
	], [{"pos": Vector2(560, 440), "r": 34.0, "patrol": 0.0, "speed": 0.0}], [], [], Rect2(1120, 260, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 260, 60),
		Rect2(380, 480, 180, 40),
		Rect2(620, 400, 180, 40),
		Rect2(860, 320, 180, 40),
		Rect2(1080, 240, 140, 60),
	], [{"pos": Vector2(500, 440), "r": 30.0, "patrol": 120.0, "speed": 1.6}], [{"rect": Rect2(300, 540, 60, 20), "period": 2.0, "phase": 0.0}], [], Rect2(1140, 180, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 220, 60),
		Rect2(340, 500, 160, 40),
		Rect2(560, 420, 160, 40),
		Rect2(780, 340, 160, 40),
		Rect2(1000, 260, 220, 60),
	], [{"pos": Vector2(460, 460), "r": 32.0, "patrol": 100.0, "speed": 2.0}, {"pos": Vector2(880, 300), "r": 28.0, "patrol": 0.0, "speed": 0.0}], [{"rect": Rect2(260, 540, 60, 20), "period": 1.8, "phase": 0.5}], [], Rect2(1120, 200, 60, 60)))
	# World 2: more saws, crumbles
	all_levels.append(_mk_level([
		Rect2(60, 560, 200, 60),
		Rect2(320, 480, 140, 40),
		Rect2(520, 400, 140, 40),
		Rect2(720, 320, 140, 40),
		Rect2(920, 240, 140, 40),
		Rect2(1120, 180, 100, 60),
	], [{"pos": Vector2(420, 440), "r": 30.0, "patrol": 80.0, "speed": 2.2}, {"pos": Vector2(820, 280), "r": 30.0, "patrol": 80.0, "speed": 2.2}], [{"rect": Rect2(240, 540, 60, 20), "period": 1.6, "phase": 0.0}], [Rect2(620, 380, 80, 20)], Rect2(1140, 120, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 180, 60),
		Rect2(300, 480, 120, 40),
		Rect2(480, 400, 120, 40),
		Rect2(660, 320, 120, 40),
		Rect2(840, 240, 120, 40),
		Rect2(1020, 160, 200, 60),
	], [{"pos": Vector2(400, 440), "r": 28.0, "patrol": 70.0, "speed": 2.4}, {"pos": Vector2(760, 280), "r": 28.0, "patrol": 70.0, "speed": 2.4}, {"pos": Vector2(1100, 120), "r": 26.0, "patrol": 0.0, "speed": 0.0}], [{"rect": Rect2(220, 540, 60, 20), "period": 1.5, "phase": 0.3}, {"rect": Rect2(580, 380, 60, 20), "period": 1.5, "phase": 0.8}], [Rect2(540, 380, 80, 20)], Rect2(1140, 100, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 160, 60),
		Rect2(280, 480, 100, 40),
		Rect2(440, 400, 100, 40),
		Rect2(600, 320, 100, 40),
		Rect2(760, 240, 100, 40),
		Rect2(920, 160, 100, 40),
		Rect2(1080, 100, 140, 60),
	], [{"pos": Vector2(380, 440), "r": 26.0, "patrol": 60.0, "speed": 2.6}, {"pos": Vector2(700, 280), "r": 26.0, "patrol": 60.0, "speed": 2.6}, {"pos": Vector2(1000, 140), "r": 26.0, "patrol": 60.0, "speed": 2.6}], [{"rect": Rect2(200, 540, 60, 20), "period": 1.4, "phase": 0.0}, {"rect": Rect2(520, 380, 60, 20), "period": 1.4, "phase": 0.7}], [Rect2(460, 380, 60, 20), Rect2(780, 220, 60, 20)], Rect2(1140, 40, 60, 60)))
	# World 3: tighter
	all_levels.append(_mk_level([
		Rect2(60, 560, 140, 60),
		Rect2(260, 480, 100, 40),
		Rect2(420, 400, 100, 40),
		Rect2(580, 320, 100, 40),
		Rect2(740, 240, 100, 40),
		Rect2(900, 160, 100, 40),
		Rect2(1060, 80, 160, 60),
	], [{"pos": Vector2(360, 440), "r": 26.0, "patrol": 50.0, "speed": 2.8}, {"pos": Vector2(680, 280), "r": 26.0, "patrol": 50.0, "speed": 2.8}, {"pos": Vector2(1000, 120), "r": 26.0, "patrol": 50.0, "speed": 2.8}], [{"rect": Rect2(180, 540, 60, 20), "period": 1.3, "phase": 0.0}, {"rect": Rect2(500, 380, 60, 20), "period": 1.3, "phase": 0.5}, {"rect": Rect2(820, 220, 60, 20), "period": 1.3, "phase": 0.9}], [Rect2(420, 380, 60, 20), Rect2(740, 220, 60, 20)], Rect2(1140, 20, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 120, 60),
		Rect2(240, 480, 80, 40),
		Rect2(380, 400, 80, 40),
		Rect2(520, 320, 80, 40),
		Rect2(660, 240, 80, 40),
		Rect2(800, 160, 80, 40),
		Rect2(940, 80, 80, 40),
		Rect2(1080, 20, 140, 60),
	], [{"pos": Vector2(340, 440), "r": 24.0, "patrol": 40.0, "speed": 3.0}, {"pos": Vector2(620, 280), "r": 24.0, "patrol": 40.0, "speed": 3.0}, {"pos": Vector2(900, 120), "r": 24.0, "patrol": 40.0, "speed": 3.0}], [{"rect": Rect2(160, 540, 60, 20), "period": 1.2, "phase": 0.0}, {"rect": Rect2(460, 380, 60, 20), "period": 1.2, "phase": 0.4}, {"rect": Rect2(760, 220, 60, 20), "period": 1.2, "phase": 0.8}], [Rect2(380, 380, 60, 20), Rect2(660, 220, 60, 20), Rect2(940, 60, 60, 20)], Rect2(1140, 0, 60, 60)))
	all_levels.append(_mk_level([
		Rect2(60, 560, 100, 60),
		Rect2(220, 480, 80, 40),
		Rect2(360, 400, 80, 40),
		Rect2(500, 320, 80, 40),
		Rect2(640, 240, 80, 40),
		Rect2(780, 160, 80, 40),
		Rect2(920, 80, 80, 40),
		Rect2(1060, 20, 160, 60),
	], [{"pos": Vector2(320, 440), "r": 24.0, "patrol": 30.0, "speed": 3.2}, {"pos": Vector2(600, 280), "r": 24.0, "patrol": 30.0, "speed": 3.2}, {"pos": Vector2(880, 120), "r": 24.0, "patrol": 30.0, "speed": 3.2}], [{"rect": Rect2(140, 540, 60, 20), "period": 1.1, "phase": 0.0}, {"rect": Rect2(440, 380, 60, 20), "period": 1.1, "phase": 0.3}, {"rect": Rect2(740, 220, 60, 20), "period": 1.1, "phase": 0.6}], [Rect2(360, 380, 60, 20), Rect2(640, 220, 60, 20), Rect2(920, 60, 60, 20)], Rect2(1140, 0, 60, 60)))
	# Worlds 4-5: fill remaining with escalating variants
	for i in range(9, 50):
		var w = i / 10
		var base_speed = 2.0 + w * 0.4
		var saw_count = 2 + (i % 3)
		var saws_arr: Array = []
		for s in range(saw_count):
			var sx = 300.0 + s * 220.0
			var sy = 480.0 - s * 60.0
			saws_arr.append({"pos": Vector2(sx, sy), "r": 24.0 + (i % 3) * 2.0, "patrol": 40.0 + (i % 4) * 10.0, "speed": base_speed})
		var spikes_arr: Array = []
		for sp in range(2 + (i % 2)):
			spikes_arr.append({"rect": Rect2(200.0 + sp * 260.0, 540.0 - sp * 80.0, 60, 20), "period": 1.4 - w * 0.1, "phase": sp * 0.3})
		var crumbles_arr: Array = []
		if i % 2 == 0:
			crumbles_arr.append(Rect2(500, 380, 60, 20))
		var plats: Array = []
		for p in range(6):
			plats.append(Rect2(60.0 + p * 180.0, 560.0 - p * 80.0, 140.0, 40.0))
		plats.append(Rect2(1140, 20, 60, 60))
		all_levels.append(_mk_level(plats, saws_arr, spikes_arr, crumbles_arr, Rect2(1140, 20, 60, 60)))
	level_data = {"levels": all_levels}

func _mk_level(plats: Array, saws_arr: Array, spikes_arr: Array, crumbles_arr: Array, goal: Rect2) -> Dictionary:
	return {"platforms": plats, "saws": saws_arr, "spikes": spikes_arr, "crumbles": crumbles_arr, "goal": goal}

func _start_level(idx: int) -> void:
	current_level = idx
	state = "play"
	level_elapsed = 0.0
	level_start_time = t
	flash_timer = 0.0
	respawn_timer = 0.0
	win_timer = 0.0
	shake = 0.0
	particles.clear()
	_load_level_geometry(idx)
	_reset_player()
	ghost_playback = level_ghosts.get(idx, [])
	ghost_playback_idx = 0
	ghost_visible = ghost_playback.size() > 0
	ghost_pos = spawn_pos
	recording.clear()
	record_timer = 0.0
	queue_redraw()

func _load_level_geometry(idx: int) -> void:
	var levels: Array = level_data["levels"]
	var lv: Dictionary = levels[idx]
	platforms = []
	for p in lv["platforms"]:
		platforms.append(p)
	saws = []
	for s in lv["saws"]:
		saws.append({"pos": s["pos"], "r": s["r"], "patrol": s["patrol"], "speed": s["speed"], "phase": randf() * TAU, "base": s["pos"]})
	spikes = []
	for s in lv["spikes"]:
		spikes.append({"rect": s["rect"], "period": s["period"], "phase": s["phase"], "extended": false})
	crumbles = []
	for c in lv["crumbles"]:
		crumbles.append({"rect": c, "timer": -1.0, "gone": false})
	goal_rect = lv["goal"]
	spawn_pos = Vector2(PLAY_LEFT + 40, PLAY_BOTTOM - PLAYER_SIZE - 4)

func _reset_player() -> void:
	player_pos = spawn_pos
	player_vel = Vector2.ZERO
	player_on_ground = false
	player_alive = true
	player_facing = 1.0
	jump_buffer = 0.0
	coyote = 0.0

func _process(delta: float) -> void:
	t += delta
	if flash_timer > 0:
		flash_timer -= delta
	if shake > 0:
		shake = max(0.0, shake - delta * 30.0)
	if state == "play":
		_update_play(delta)
	elif state == "world_result":
		result_timer += delta
	_update_particles(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	if not player_alive:
		respawn_timer -= delta
		if respawn_timer <= 0:
			_reset_player()
			level_start_time = t
			level_elapsed = 0.0
			recording.clear()
			record_timer = 0.0
			ghost_playback_idx = 0
			ghost_pos = spawn_pos
		return
	level_elapsed = t - level_start_time
	# Input
	var move = 0.0
	if keys_down.get(KEY_LEFT, false) or keys_down.get(KEY_A, false):
		move -= 1.0
	if keys_down.get(KEY_RIGHT, false) or keys_down.get(KEY_D, false):
		move += 1.0
	if move != 0:
		player_facing = move
	player_vel.x = move * MOVE_SPEED
	# Jump
	if jump_buffer > 0:
		jump_buffer -= delta
	if coyote > 0:
		coyote -= delta
	if jump_buffer > 0 and (player_on_ground or coyote > 0):
		player_vel.y = JUMP_VEL
		player_on_ground = false
		coyote = 0.0
		jump_buffer = 0.0
		_spawn_particles(player_pos + Vector2(0, PLAYER_SIZE * 0.5), Color(1, 0.6, 0.4), 6)
	# Gravity
	player_vel.y += GRAVITY * delta
	if player_vel.y > 1400:
		player_vel.y = 1400
	# Move X
	player_pos.x += player_vel.x * delta
	player_pos.x = clamp(player_pos.x, PLAY_LEFT + PLAYER_SIZE * 0.5, PLAY_RIGHT - PLAYER_SIZE * 0.5)
	# Move Y
	player_pos.y += player_vel.y * delta
	player_on_ground = false
	# Platform collision
	var pr = Rect2(player_pos.x - PLAYER_SIZE * 0.5, player_pos.y - PLAYER_SIZE * 0.5, PLAYER_SIZE, PLAYER_SIZE)
	for p in platforms:
		var plat: Rect2 = p
		if pr.intersects(plat):
			if player_vel.y > 0 and pr.position.y + pr.size.y - player_vel.y * delta <= plat.position.y + 4:
				player_pos.y = plat.position.y - PLAYER_SIZE * 0.5
				player_vel.y = 0
				player_on_ground = true
				coyote = 0.12
			elif player_vel.y < 0 and pr.position.y - player_vel.y * delta >= plat.position.y + plat.size.y - 4:
				player_pos.y = plat.position.y + plat.size.y + PLAYER_SIZE * 0.5
				player_vel.y = 0
	# Crumbles
	for c in crumbles:
		if c["gone"]:
			continue
		var cr: Rect2 = c["rect"]
		if pr.intersects(cr):
			if player_vel.y > 0 and pr.position.y + pr.size.y - player_vel.y * delta <= cr.position.y + 4:
				player_pos.y = cr.position.y - PLAYER_SIZE * 0.5
				player_vel.y = 0
				player_on_ground = true
				coyote = 0.12
				if c["timer"] < 0:
					c["timer"] = 0.5
		if c["timer"] >= 0:
			c["timer"] -= delta
			if c["timer"] <= 0:
				c["gone"] = true
				_spawn_particles(Vector2(cr.position.x + cr.size.x * 0.5, cr.position.y + cr.size.y * 0.5), Color(0.6, 0.5, 0.4), 10)
	# Floor
	if player_pos.y + PLAYER_SIZE * 0.5 > PLAY_BOTTOM:
		player_pos.y = PLAY_BOTTOM - PLAYER_SIZE * 0.5
		player_vel.y = 0
		player_on_ground = true
		coyote = 0.12
	# Ceiling
	if player_pos.y - PLAYER_SIZE * 0.5 < PLAY_TOP:
		player_pos.y = PLAY_TOP + PLAYER_SIZE * 0.5
		player_vel.y = 0
	# Update saws
	for s in saws:
		if s["patrol"] > 0:
			var base: Vector2 = s["base"]
			var off = sin(t * s["speed"] + s["phase"]) * s["patrol"]
			s["pos"] = base + Vector2(off, 0)
	# Update spikes
	for s in spikes:
		var ph = fmod(t + s["phase"], s["period"]) / s["period"]
		s["extended"] = ph < 0.5
	# Check hazards
	var hit = false
	for s in saws:
		var d = player_pos.distance_to(s["pos"])
		if d < s["r"] + PLAYER_SIZE * 0.4:
			hit = true
			break
	if not hit:
		for s in spikes:
			if s["extended"]:
				var sr: Rect2 = s["rect"]
				var ext_rect = Rect2(sr.position.x, sr.position.y - 40, sr.size.x, sr.size.y + 40)
				if pr.intersects(ext_rect):
					hit = true
					break
	if hit:
		_die()
		return
	# Goal
	if pr.intersects(goal_rect):
		_win_level()
		return
	# Ghost playback
	if ghost_visible and ghost_playback.size() > 0:
		ghost_playback_idx += 1
		if ghost_playback_idx >= ghost_playback.size():
			ghost_playback_idx = 0
		ghost_pos = ghost_playback[ghost_playback_idx]
	# Recording
	record_timer += delta
	if record_timer >= 1.0 / 30.0:
		record_timer = 0.0
		recording.append(player_pos)

func _die() -> void:
	player_alive = false
	deaths += 1
	level_deaths[current_level] = level_deaths.get(current_level, 0) + 1
	flash_timer = 0.35
	shake = 14.0
	respawn_timer = 0.35
	_spawn_particles(player_pos, Color(1, 0.3, 0.2), 18)

func _win_level() -> void:
	state = "level_win"
	win_timer = 0.0
	level_times[current_level] = level_elapsed
	if recording.size() > 0:
		level_ghosts[current_level] = recording.duplicate()
	if current_level + 1 >= unlocked_levels:
		unlocked_levels = min(50, current_level + 2)
	_spawn_particles(player_pos, Color(1, 0.9, 0.3), 24)

func _spawn_particles(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var ang = randf() * TAU
		var spd = 80.0 + randf() * 220.0
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.5 + randf() * 0.4, "max": 0.9, "col": col, "size": 3.0 + randf() * 4.0})

func _update_particles(delta: float) -> void:
	var i = particles.size() - 1
	while i >= 0:
		var p = particles[i]
		p["pos"] += p["vel"] * delta
		p["vel"].y += 600.0 * delta
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)
		i -= 1

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed and not k.echo:
			keys_down[k.keycode] = true
			_handle_key(k.keycode)
		elif not k.pressed:
			keys_down[k.keycode] = false
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)

func _handle_key(kc: int) -> void:
	if state == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = "level_select"
			title_sel = 0
		elif kc == KEY_1:
			_start_level(0)
	elif state == "level_select":
		if kc == KEY_ESCAPE:
			state = "title"
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			_start_level(title_sel)
		elif kc == KEY_RIGHT:
			title_sel = min(unlocked_levels - 1, title_sel + 1)
		elif kc == KEY_LEFT:
			title_sel = max(0, title_sel - 1)
		elif kc == KEY_DOWN:
			title_sel = min(unlocked_levels - 1, title_sel + 10)
		elif kc == KEY_UP:
			title_sel = max(0, title_sel - 10)
	elif state == "play":
		if kc == KEY_SPACE or kc == KEY_UP or kc == KEY_W or kc == KEY_Z:
			jump_buffer = 0.12
		elif kc == KEY_ESCAPE:
			state = "level_select"
			title_sel = current_level
		elif kc == KEY_R:
			_reset_player()
			level_start_time = t
			level_elapsed = 0.0
			recording.clear()
			ghost_playback_idx = 0
	elif state == "level_win":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			if current_level + 1 < 50:
				_start_level(current_level + 1)
			else:
				state = "world_result"
				world_sel = 0
				result_timer = 0.0
		elif kc == KEY_ESCAPE:
			state = "level_select"
			title_sel = current_level
	elif state == "world_result":
		if kc == KEY_ENTER or kc == KEY_SPACE or kc == KEY_ESCAPE:
			state = "title"

func _handle_click(pos: Vector2) -> void:
	if state == "title":
		if Rect2(490, 380, 300, 70).has_point(pos):
			state = "level_select"
			title_sel = 0
	elif state == "level_select":
		var grid_origin = Vector2(140, 180)
		var cell = 100.0
		var gap = 12.0
		for i in range(50):
			var col = i % 10
			var row = i / 10
			var r = Rect2(grid_origin.x + col * (cell + gap), grid_origin.y + row * (cell + gap), cell, cell)
			if r.has_point(pos):
				if i < unlocked_levels:
					_start_level(i)
				return
		if Rect2(40, 640, 200, 60).has_point(pos):
			state = "title"
	elif state == "level_win":
		if Rect2(490, 480, 300, 70).has_point(pos):
			if current_level + 1 < 50:
				_start_level(current_level + 1)
			else:
				state = "world_result"
				world_sel = 0
				result_timer = 0.0
	elif state == "world_result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "title"

func _draw() -> void:
	var f = font
	# Background
	draw_texture_rect(ARENA_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	if state == "title":
		_draw_title(f)
	elif state == "level_select":
		_draw_level_select(f)
	elif state == "play":
		_draw_play(f)
	elif state == "level_win":
		_draw_play(f)
		_draw_win_overlay(f)
	elif state == "world_result":
		_draw_world_result(f)
	# Particles
	for p in particles:
		var a = clamp(p["life"] / p["max"], 0.0, 1.0)
		var c: Color = p["col"]
		c.a = a
		draw_circle(p["pos"], p["size"], c)
	# Flash
	if flash_timer > 0:
		var a = flash_timer / 0.35
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 0.2, 0.15, a * 0.5))

func _draw_title(f: Font) -> void:
	# Big title
	var title_y = 200.0
	draw_string(f, Vector2(0, title_y), "MEAT GAUNTLET", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 96, PAL_ACCENT)
	draw_string(f, Vector2(0, title_y + 60), "die. learn. repeat.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, PAL_ACCENT2)
	# Hero illustration
	var hero_rect = Rect2(VIEW_W * 0.5 - 80, 280, 160, 160)
	draw_texture_rect(HERO_SVG, hero_rect, false)
	# Play button
	var btn = Rect2(490, 470, 300, 80)
	draw_rect(btn, PAL_PANEL_LIGHT)
	draw_rect(btn, PAL_ACCENT, false, 4.0)
	draw_string(f, Vector2(btn.position.x, btn.position.y + 52), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 44, PAL_TEXT)
	# Death counter
	draw_string(f, Vector2(0, 620), "DEATHS: %d" % deaths, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, PAL_DIM)
	draw_string(f, Vector2(0, 660), "Levels cleared: %d / 50" % level_times.size(), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, PAL_DIM)
	# Saw decorations
	draw_texture_rect(SAW_SVG, Rect2(80, 100, 100, 100), false)
	draw_texture_rect(SAW_SVG, Rect2(1100, 100, 100, 100), false)
	draw_texture_rect(SPIKE_SVG, Rect2(80, 560, 100, 100), false)
	draw_texture_rect(SPIKE_SVG, Rect2(1100, 560, 100, 100), false)

func _draw_level_select(f: Font) -> void:
	draw_string(f, Vector2(0, 100), "SELECT LEVEL", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, PAL_ACCENT)
	draw_string(f, Vector2(0, 150), "Deaths: %d   Cleared: %d/50" % [deaths, level_times.size()], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, PAL_DIM)
	var grid_origin = Vector2(140, 180)
	var cell = 100.0
	var gap = 12.0
	for i in range(50):
		var col = i % 10
		var row = i / 10
		var r = Rect2(grid_origin.x + col * (cell + gap), grid_origin.y + row * (cell + gap), cell, cell)
		var unlocked = i < unlocked_levels
		var cleared = level_times.has(i)
		var col_bg = PAL_PANEL
		if cleared:
			col_bg = Color(0.20, 0.40, 0.24)
		elif unlocked:
			col_bg = PAL_PANEL_LIGHT
		draw_rect(r, col_bg)
		var border = PAL_ACCENT if i == title_sel else (PAL_ACCENT2 if cleared else PAL_DIM)
		draw_rect(r, border, false, 3.0)
		var label = str(i + 1)
		var tc = PAL_TEXT if unlocked else PAL_DIM
		draw_string(f, Vector2(r.position.x, r.position.y + 62), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 36, tc)
		if cleared:
			draw_string(f, Vector2(r.position.x, r.position.y + 88), "%.2fs" % level_times[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, PAL_GOOD)
	# Back button
	var back = Rect2(40, 640, 200, 60)
	draw_rect(back, PAL_PANEL)
	draw_rect(back, PAL_DIM, false, 3.0)
	draw_string(f, Vector2(back.position.x, back.position.y + 40), "BACK", HORIZONTAL_ALIGNMENT_CENTER, back.size.x, 28, PAL_TEXT)

func _draw_play(f: Font) -> void:
	var shake_off = Vector2.ZERO
	if shake > 0:
		shake_off = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	# Platforms
	for p in platforms:
		var plat: Rect2 = p
		draw_rect(Rect2(plat.position + shake_off, plat.size), Color(0.30, 0.22, 0.36))
		draw_rect(Rect2(plat.position + shake_off, Vector2(plat.size.x, 6)), Color(0.55, 0.40, 0.62))
		draw_rect(Rect2(plat.position + shake_off, plat.size), Color(0.10, 0.06, 0.14), false, 3.0)
	# Crumbles
	for c in crumbles:
		if c["gone"]:
			continue
		var cr: Rect2 = c["rect"]
		var alpha = 1.0
		if c["timer"] >= 0:
			alpha = 0.4 + 0.6 * (c["timer"] / 0.5)
		draw_rect(Rect2(cr.position + shake_off, cr.size), Color(0.55, 0.42, 0.30, alpha))
		draw_rect(Rect2(cr.position + shake_off, cr.size), Color(0.30, 0.20, 0.12, alpha), false, 3.0)
	# Goal
	draw_rect(Rect2(goal_rect.position + shake_off, goal_rect.size), Color(0.30, 0.85, 0.40, 0.35))
	draw_rect(Rect2(goal_rect.position + shake_off, goal_rect.size), PAL_GOOD, false, 4.0)
	draw_string(f, Vector2(goal_rect.position.x + shake_off.x, goal_rect.position.y + goal_rect.size.y * 0.5 + 10 + shake_off.y), "GOAL", HORIZONTAL_ALIGNMENT_CENTER, goal_rect.size.x, 22, PAL_GOOD)
	# Spikes
	for s in spikes:
		var sr: Rect2 = s["rect"]
		var ext = s["extended"]
		var h = 40.0 if ext else 0.0
		if ext:
			draw_texture_rect(SPIKE_SVG, Rect2(sr.position.x + shake_off.x, sr.position.y - 40 + shake_off.y, sr.size.x, 60), false)
		else:
			draw_rect(Rect2(sr.position.x + shake_off.x, sr.position.y + shake_off.y, sr.size.x, 8), Color(0.4, 0.3, 0.2))
	# Saws
	for s in saws:
		var sp: Vector2 = s["pos"] + shake_off
		var r: float = s["r"]
		draw_texture_rect(SAW_SVG, Rect2(sp.x - r, sp.y - r, r * 2, r * 2), false)
	# Ghost
	if ghost_visible and player_alive:
		draw_texture_rect(GHOST_SVG, Rect2(ghost_pos.x - PLAYER_SIZE * 0.6, ghost_pos.y - PLAYER_SIZE * 0.6, PLAYER_SIZE * 1.2, PLAYER_SIZE * 1.2), false)
	# Player
	if player_alive:
		var ppos = player_pos + shake_off
		draw_texture_rect(HERO_SVG, Rect2(ppos.x - PLAYER_SIZE * 0.6, ppos.y - PLAYER_SIZE * 0.6, PLAYER_SIZE * 1.2, PLAYER_SIZE * 1.2), false)
	# HUD
	_draw_hud(f)

func _draw_hud(f: Font) -> void:
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 80), Color(0.10, 0.06, 0.14, 0.92))
	draw_rect(Rect2(0, 76, VIEW_W, 4), PAL_ACCENT)
	draw_string(f, Vector2(30, 52), "LEVEL %d" % (current_level + 1), HORIZONTAL_ALIGNMENT_LEFT, 300, 32, PAL_TEXT)
	draw_string(f, Vector2(VIEW_W * 0.5 - 150, 52), "TIME %.2fs" % level_elapsed, HORIZONTAL_ALIGNMENT_CENTER, 300, 32, PAL_ACCENT2)
	draw_string(f, Vector2(VIEW_W - 330, 52), "DEATHS %d" % deaths, HORIZONTAL_ALIGNMENT_RIGHT, 300, 32, PAL_DIM)
	# Bottom hint
	draw_string(f, Vector2(0, 700), "ARROWS move   SPACE jump   R restart   ESC menu", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, PAL_DIM)

func _draw_win_overlay(f: Font) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.55))
	var panel = Rect2(340, 200, 600, 360)
	draw_rect(panel, PAL_PANEL)
	draw_rect(panel, PAL_ACCENT, false, 5.0)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 80), "LEVEL CLEARED!", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 52, PAL_GOOD)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 150), "Time: %.2fs" % level_times.get(current_level, 0.0), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 36, PAL_ACCENT2)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 200), "Deaths this level: %d" % level_deaths.get(current_level, 0), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, PAL_DIM)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 240), "Ghost saved!", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24, PAL_GHOST)
	var btn = Rect2(490, 480, 300, 70)
	draw_rect(btn, PAL_PANEL_LIGHT)
	draw_rect(btn, PAL_ACCENT, false, 4.0)
	draw_string(f, Vector2(btn.position.x, btn.position.y + 46), "NEXT LEVEL", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 32, PAL_TEXT)

func _draw_world_result(f: Font) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.7))
	var panel = Rect2(240, 100, 800, 520)
	draw_rect(panel, PAL_PANEL)
	draw_rect(panel, PAL_ACCENT, false, 5.0)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 70), "WORLD COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 52, PAL_ACCENT)
	var total_time = 0.0
	var total_deaths = 0
	for i in range(10):
		var lv = world_sel * 10 + i
		if level_times.has(lv):
			total_time += level_times[lv]
		total_deaths += level_deaths.get(lv, 0)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 140), "Total time: %.2fs" % total_time, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 32, PAL_ACCENT2)
	draw_string(f, Vector2(panel.position.x, panel.position.y + 190), "Total deaths: %d" % total_deaths, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 32, PAL_DIM)
	for i in range(10):
		var lv = world_sel * 10 + i
		var y = panel.position.y + 240 + i * 26
		var tstr = "%.2fs" % level_times.get(lv, 0.0) if level_times.has(lv) else "--"
		draw_string(f, Vector2(panel.position.x + 100, y), "Level %d" % (lv + 1), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, PAL_TEXT)
		draw_string(f, Vector2(panel.position.x + 400, y), tstr, HORIZONTAL_ALIGNMENT_LEFT, 200, 22, PAL_ACCENT2)
		draw_string(f, Vector2(panel.position.x + 600, y), "%d deaths" % level_deaths.get(lv, 0), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, PAL_DIM)
	var btn = Rect2(490, 560, 300, 70)
	draw_rect(btn, PAL_PANEL_LIGHT)
	draw_rect(btn, PAL_ACCENT, false, 4.0)
	draw_string(f, Vector2(btn.position.x, btn.position.y + 46), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 32, PAL_TEXT)