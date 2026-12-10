extends Node2D

const TITLE_FORMS = preload("res://assets/authored/title_forms.svg")
const GOAL_CRYSTAL = preload("res://assets/authored/goal_crystal.svg")
const STAR_PICKUP = preload("res://assets/authored/star_pickup.svg")
const WORLD_BANNER = preload("res://assets/authored/world_banner.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1800.0
const CUBE_GRAV = 1.6
const SPHERE_GRAV = 1.0
const TRI_GRAV = 0.45
const CUBE_SPEED = 260.0
const SPHERE_SPEED = 340.0
const TRI_SPEED = 300.0
const JUMP_V = -620.0
const SPHERE_BOUNCE = -720.0
const TRI_GLIDE = -120.0
const TILE = 40.0

const COL_BG = Color("#0d1424")
const COL_BG2 = Color("#1a2438")
const COL_PANEL = Color("#1e2a44")
const COL_PANEL_EDGE = Color("#5a6a8c")
const COL_TEXT = Color("#e8f0ff")
const COL_DIM = Color("#8a9ab8")
const COL_CUBE = Color("#ff9a5c")
const COL_SPHERE = Color("#8ef0ff")
const COL_TRI = Color("#c8ff7a")
const COL_GOAL = Color("#ffd23c")
const COL_SPIKE = Color("#ff4a6a")
const COL_PLATE = Color("#ffb020")
const COL_FRAGILE = Color("#a06a3a")
const COL_UPDRAFT = Color("#7ad0ff")

enum Form { CUBE, SPHERE, TRIANGLE }
enum State { TITLE, WORLDSELECT, LEVELSELECT, PLAY, COMPLETE }

var state: int = State.TITLE
var font: Font
var t: float = 0.0
var frame: int = 0

var current_world: int = 0
var current_level: int = 0
var unlocked_worlds: int = 1
var completed_levels: Dictionary = {}

var player_pos: Vector2 = Vector2(200, 400)
var player_vel: Vector2 = Vector2.ZERO
var player_form: int = Form.CUBE
var on_ground: bool = false
var switch_count: int = 0
var level_time: float = 0.0
var stars_collected: int = 0
var stars_total: int = 0
var morph_flash: float = 0.0
var morph_from: int = Form.CUBE
var level_complete_timer: float = 0.0
var last_result: Dictionary = {}

var solids: Array = []
var spikes: Array = []
var plates: Array = []
var fragiles: Array = []
var updrafts: Array = []
var stars: Array = []
var goal: Rect2 = Rect2()
var spawn: Vector2 = Vector2(200, 400)
var level_name: String = ""

var levels: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario != "":
		_apply_scenario(scenario)
	else:
		state = State.TITLE

func _apply_scenario(id: String) -> void:
	if id == "level_cube":
		current_world = 0
		current_level = 0
		_start_level()
	elif id == "level_sphere":
		current_world = 1
		current_level = 0
		_start_level()
	elif id == "level_triangle":
		current_world = 2
		current_level = 0
		_start_level()
	elif id == "level_combo":
		current_world = 3
		current_level = 0
		_start_level()
	elif id == "worldselect":
		state = State.WORLDSELECT
	elif id == "complete":
		current_world = 0
		current_level = 0
		_start_level()
		last_result = {"time": 12.4, "stars": 2, "switches": 5, "total_stars": 3}
		state = State.COMPLETE
	else:
		state = State.TITLE

func _build_levels() -> void:
	levels = []
	# World 1: Cube - 10 levels
	for i in range(10):
		levels.append(_make_cube_level(i))
	# World 2: Sphere
	for i in range(10):
		levels.append(_make_sphere_level(i))
	# World 3: Triangle
	for i in range(10):
		levels.append(_make_tri_level(i))
	# World 4: Combo
	for i in range(10):
		levels.append(_make_combo_level(i))

func _make_cube_level(i: int) -> Dictionary:
	var solids_l = []
	var spikes_l = []
	var plates_l = []
	var fragiles_l = []
	var stars_l = []
	var goal_r = Rect2(1120, 480, 60, 60)
	var spawn_p = Vector2(120, 560)
	solids_l.append(Rect2(0, 640, 1280, 80))
	solids_l.append(Rect2(0, 0, 40, 720))
	solids_l.append(Rect2(1240, 0, 40, 720))
	var gap = 200 + i * 20
	solids_l.append(Rect2(400, 640 - 80, gap, 80))
	solids_l.append(Rect2(400 + gap + 120, 640 - 80, 400, 80))
	if i >= 2:
		plates_l.append(Rect2(560, 540, 80, 20))
		solids_l.append(Rect2(560, 560, 80, 80))
	if i >= 4:
		fragiles_l.append(Rect2(800, 480, 120, 30))
	if i >= 6:
		spikes_l.append(Rect2(900, 620, 120, 20))
	if i >= 3:
		stars_l.append(Vector2(700, 400))
	if i >= 5:
		stars_l.append(Vector2(1000, 300))
	if i >= 7:
		stars_l.append(Vector2(300, 300))
	return {"solids": solids_l, "spikes": spikes_l, "plates": plates_l, "fragiles": fragiles_l, "stars": stars_l, "goal": goal_r, "spawn": spawn_p, "name": "Cube Chamber %d" % (i + 1)}

func _make_sphere_level(i: int) -> Dictionary:
	var solids_l = []
	var spikes_l = []
	var stars_l = []
	var goal_r = Rect2(1120, 400, 60, 60)
	var spawn_p = Vector2(120, 560)
	solids_l.append(Rect2(0, 640, 1280, 80))
	solids_l.append(Rect2(0, 0, 40, 720))
	solids_l.append(Rect2(1240, 0, 40, 720))
	solids_l.append(Rect2(300, 640 - 80, 200, 80))
	solids_l.append(Rect2(600, 640 - 160, 200, 80))
	solids_l.append(Rect2(900, 640 - 240, 200, 80))
	if i >= 3:
		spikes_l.append(Rect2(520, 620, 60, 20))
	if i >= 5:
		spikes_l.append(Rect2(820, 460, 60, 20))
	if i >= 2:
		stars_l.append(Vector2(700, 300))
	if i >= 4:
		stars_l.append(Vector2(1000, 200))
	if i >= 6:
		stars_l.append(Vector2(400, 200))
	return {"solids": solids_l, "spikes": spikes_l, "plates": [], "fragiles": [], "stars": stars_l, "goal": goal_r, "spawn": spawn_p, "name": "Sphere Sanctum %d" % (i + 1)}

func _make_tri_level(i: int) -> Dictionary:
	var solids_l = []
	var spikes_l = []
	var updrafts_l = []
	var stars_l = []
	var goal_r = Rect2(1120, 200, 60, 60)
	var spawn_p = Vector2(120, 560)
	solids_l.append(Rect2(0, 640, 1280, 80))
	solids_l.append(Rect2(0, 0, 40, 720))
	solids_l.append(Rect2(1240, 0, 40, 720))
	solids_l.append(Rect2(200, 640 - 80, 120, 80))
	solids_l.append(Rect2(500, 640 - 80, 120, 80))
	solids_l.append(Rect2(800, 640 - 80, 120, 80))
	solids_l.append(Rect2(1000, 400, 200, 40))
	if i >= 2:
		updrafts_l.append(Rect2(400, 300, 80, 340))
	if i >= 4:
		updrafts_l.append(Rect2(700, 200, 80, 440))
	if i >= 3:
		spikes_l.append(Rect2(340, 620, 140, 20))
	if i >= 5:
		spikes_l.append(Rect2(640, 620, 140, 20))
	if i >= 2:
		stars_l.append(Vector2(440, 200))
	if i >= 4:
		stars_l.append(Vector2(740, 120))
	if i >= 6:
		stars_l.append(Vector2(900, 300))
	return {"solids": solids_l, "spikes": spikes_l, "plates": [], "fragiles": [], "updrafts": updrafts_l, "stars": stars_l, "goal": goal_r, "spawn": spawn_p, "name": "Triangle Aerie %d" % (i + 1)}

func _make_combo_level(i: int) -> Dictionary:
	var solids_l = []
	var spikes_l = []
	var plates_l = []
	var fragiles_l = []
	var updrafts_l = []
	var stars_l = []
	var goal_r = Rect2(1120, 200, 60, 60)
	var spawn_p = Vector2(120, 560)
	solids_l.append(Rect2(0, 640, 1280, 80))
	solids_l.append(Rect2(0, 0, 40, 720))
	solids_l.append(Rect2(1240, 0, 40, 720))
	solids_l.append(Rect2(250, 640 - 80, 150, 80))
	solids_l.append(Rect2(550, 640 - 160, 150, 80))
	solids_l.append(Rect2(850, 640 - 240, 150, 80))
	solids_l.append(Rect2(1000, 400, 200, 40))
	plates_l.append(Rect2(300, 540, 80, 20))
	fragiles_l.append(Rect2(600, 460, 100, 30))
	updrafts_l.append(Rect2(750, 200, 80, 440))
	spikes_l.append(Rect2(450, 620, 100, 20))
	spikes_l.append(Rect2(700, 620, 100, 20))
	stars_l.append(Vector2(400, 300))
	stars_l.append(Vector2(800, 150))
	stars_l.append(Vector2(1100, 300))
	return {"solids": solids_l, "spikes": spikes_l, "plates": plates_l, "fragiles": fragiles_l, "updrafts": updrafts_l, "stars": stars_l, "goal": goal_r, "spawn": spawn_p, "name": "Fusion Trial %d" % (i + 1)}

func _start_level() -> void:
	var idx = current_world * 10 + current_level
	if idx >= levels.size():
		idx = 0
	var lv = levels[idx]
	solids = lv["solids"].duplicate()
	spikes = lv["spikes"].duplicate()
	plates = lv["plates"].duplicate()
	fragiles = lv["fragiles"].duplicate()
	updrafts = lv.get("updrafts", []).duplicate()
	stars = []
	for s in lv["stars"]:
		stars.append({"pos": s, "taken": false})
	goal = lv["goal"]
	spawn = lv["spawn"]
	level_name = lv["name"]
	player_pos = spawn
	player_vel = Vector2.ZERO
	player_form = Form.CUBE
	on_ground = false
	switch_count = 0
	level_time = 0.0
	stars_collected = 0
	stars_total = stars.size()
	morph_flash = 0.0
	level_complete_timer = 0.0
	state = State.PLAY

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if state == State.TITLE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = State.WORLDSELECT
			elif kc == KEY_ESCAPE:
				get_tree().quit()
		elif state == State.WORLDSELECT:
			if kc == KEY_1 or kc == KEY_2 or kc == KEY_3 or kc == KEY_4:
				var w = kc - KEY_1
				if w < unlocked_worlds:
					current_world = w
					state = State.LEVELSELECT
			elif kc == KEY_ESCAPE:
				state = State.TITLE
		elif state == State.LEVELSELECT:
			if kc >= KEY_1 and kc <= KEY_9:
				var l = kc - KEY_1
				if l < 10:
					current_level = l
					_start_level()
			elif kc == KEY_0:
				current_level = 9
				_start_level()
			elif kc == KEY_ESCAPE:
				state = State.WORLDSELECT
		elif state == State.PLAY:
			if kc == KEY_1:
				_switch_form(Form.CUBE)
			elif kc == KEY_2:
				_switch_form(Form.SPHERE)
			elif kc == KEY_3:
				_switch_form(Form.TRIANGLE)
			elif kc == KEY_TAB:
				_switch_form((player_form + 1) % 3)
			elif kc == KEY_ESCAPE:
				state = State.LEVELSELECT
		elif state == State.COMPLETE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = State.LEVELSELECT
			elif kc == KEY_ESCAPE:
				state = State.WORLDSELECT

func _switch_form(f: int) -> void:
	if f == player_form:
		return
	morph_from = player_form
	player_form = f
	switch_count += 1
	morph_flash = 0.35

func _physics_process(delta: float) -> void:
	t += delta
	frame += 1
	if morph_flash > 0:
		morph_flash -= delta
	if state == State.PLAY:
		level_time += delta
		_update_player(delta)
	elif state == State.COMPLETE:
		level_complete_timer += delta

func _update_player(delta: float) -> void:
	var speed = CUBE_SPEED
	var grav_mult = CUBE_GRAV
	if player_form == Form.SPHERE:
		speed = SPHERE_SPEED
		grav_mult = SPHERE_GRAV
	elif player_form == Form.TRIANGLE:
		speed = TRI_SPEED
		grav_mult = TRI_GRAV

	var move = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	player_vel.x = move * speed

	var jump_pressed = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	if jump_pressed and on_ground:
		if player_form == Form.SPHERE:
			player_vel.y = SPHERE_BOUNCE
		else:
			player_vel.y = JUMP_V
		on_ground = false

	if player_form == Form.TRIANGLE and jump_pressed and player_vel.y > 0:
		player_vel.y = TRI_GLIDE

	player_vel.y += GRAVITY * grav_mult * delta
	if player_vel.y > 1200:
		player_vel.y = 1200

	# updrafts
	for u in updrafts:
		if u.has_point(player_pos):
			player_vel.y -= 2400 * delta
			if player_vel.y < -400:
				player_vel.y = -400

	# horizontal move + collide
	player_pos.x += player_vel.x * delta
	_collide_axis(true)
	player_pos.y += player_vel.y * delta
	on_ground = false
	_collide_axis(false)

	# sphere wall bounce
	if player_form == Form.SPHERE:
		if player_pos.x <= 60 or player_pos.x >= 1220:
			player_vel.x = -player_vel.x * 0.9

	# spikes
	for s in spikes:
		if s.has_point(player_pos):
			_respawn()

	# plates
	for p in plates:
		if p.has_point(player_pos) and player_form == Form.CUBE:
			pass

	# fragiles
	for i in range(fragiles.size() - 1, -1, -1):
		var f = fragiles[i]
		if f.has_point(player_pos) and player_form == Form.CUBE and player_vel.y > 0:
			fragiles.remove_at(i)

	# stars
	for s in stars:
		if not s["taken"] and player_pos.distance_to(s["pos"]) < 40:
			s["taken"] = true
			stars_collected += 1

	# goal
	if goal.has_point(player_pos):
		_complete_level()

	if player_pos.y > 800:
		_respawn()

func _collide_axis(horizontal: bool) -> void:
	var half = 18.0
	for s in solids:
		var r = s
		if horizontal:
			if player_pos.x + half > r.position.x and player_pos.x - half < r.position.x + r.size.x:
				if player_pos.y + half > r.position.y and player_pos.y - half < r.position.y + r.size.y:
					if player_vel.x > 0:
						player_pos.x = r.position.x - half
					elif player_vel.x < 0:
						player_pos.x = r.position.x + r.size.x + half
					player_vel.x = 0
		else:
			if player_pos.x + half > r.position.x and player_pos.x - half < r.position.x + r.size.x:
				if player_pos.y + half > r.position.y and player_pos.y - half < r.position.y + r.size.y:
					if player_vel.y > 0:
						player_pos.y = r.position.y - half
						on_ground = true
						if player_form == Form.SPHERE:
							player_vel.y = SPHERE_BOUNCE * 0.85
						else:
							player_vel.y = 0
					elif player_vel.y < 0:
						player_pos.y = r.position.y + r.size.y + half
						player_vel.y = 0

func _respawn() -> void:
	player_pos = spawn
	player_vel = Vector2.ZERO

func _complete_level() -> void:
	last_result = {"time": level_time, "stars": stars_collected, "switches": switch_count, "total_stars": stars_total}
	var key = "%d_%d" % [current_world, current_level]
	completed_levels[key] = true
	if current_level == 9:
		if current_world + 1 >= unlocked_worlds and current_world + 1 < 4:
			unlocked_worlds = current_world + 2
	state = State.COMPLETE

func _draw() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	if state == State.TITLE:
		_draw_title()
	elif state == State.WORLDSELECT:
		_draw_worldselect()
	elif state == State.LEVELSELECT:
		_draw_levelselect()
	elif state == State.PLAY:
		_draw_play()
	elif state == State.COMPLETE:
		_draw_complete()

func _draw_title() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG2)
	draw_texture_rect(TITLE_FORMS, Rect2(320, 120, 640, 360), false)
	var f = font
	draw_string(f, Vector2(0, 90), "SHAPE SHIFT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_TEXT)
	draw_string(f, Vector2(0, 540), "A polymorphic puzzle-platformer", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_DIM)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(0, 620), "Press ENTER to begin", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(COL_GOAL.r, COL_GOAL.g, COL_GOAL.b, pulse))
	draw_string(f, Vector2(0, 680), "1/2/3 transform  |  Arrows move  |  Space jump", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_DIM)

func _draw_worldselect() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG2)
	var f = font
	draw_string(f, Vector2(0, 80), "SELECT WORLD", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_TEXT)
	var world_names = ["CUBE CHAMBERS", "SPHERE SANCTUM", "TRIANGLE AERIE", "FUSION TRIALS"]
	var world_cols = [COL_CUBE, COL_SPHERE, COL_TRI, COL_GOAL]
	for i in range(4):
		var x = 140 + i * 260
		var y = 200
		var locked = i >= unlocked_worlds
		var col = world_cols[i] if not locked else COL_DIM
		draw_rect(Rect2(x, y, 220, 320), COL_PANEL)
		draw_rect(Rect2(x, y, 220, 320), col, false, 4)
		draw_string(f, Vector2(x, y + 60), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 220, 64, col)
		draw_string(f, Vector2(x, y + 140), world_names[i], HORIZONTAL_ALIGNMENT_CENTER, 220, 22, COL_TEXT)
		if locked:
			draw_string(f, Vector2(x, y + 220), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, 220, 28, COL_DIM)
		else:
			draw_string(f, Vector2(x, y + 220), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 220, 28, col)
	draw_string(f, Vector2(0, 660), "ESC to return", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)

func _draw_levelselect() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG2)
	var f = font
	var world_names = ["CUBE CHAMBERS", "SPHERE SANCTUM", "TRIANGLE AERIE", "FUSION TRIALS"]
	draw_string(f, Vector2(0, 80), world_names[current_world], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_TEXT)
	for i in range(10):
		var x = 140 + (i % 5) * 200
		var y = 180 + (i / 5) * 200
		var key = "%d_%d" % [current_world, i]
		var done = completed_levels.has(key)
		var col = COL_GOAL if done else COL_PANEL_EDGE
		draw_rect(Rect2(x, y, 160, 160), COL_PANEL)
		draw_rect(Rect2(x, y, 160, 160), col, false, 4)
		draw_string(f, Vector2(x, y + 70), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 160, 56, COL_TEXT)
		if done:
			draw_string(f, Vector2(x, y + 130), "CLEAR", HORIZONTAL_ALIGNMENT_CENTER, 160, 22, COL_GOAL)
	draw_string(f, Vector2(0, 660), "Press 1-9,0 to play  |  ESC back", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)

func _draw_play() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# background grid
	for gx in range(0, 33):
		draw_line(Vector2(gx * 40, 0), Vector2(gx * 40, VIEW_H), Color(1, 1, 1, 0.03), 1)
	for gy in range(0, 19):
		draw_line(Vector2(0, gy * 40), Vector2(VIEW_W, gy * 40), Color(1, 1, 1, 0.03), 1)

	# solids
	for s in solids:
		draw_rect(s, COL_PANEL)
		draw_rect(s, COL_PANEL_EDGE, false, 3)
	# fragiles
	for fr in fragiles:
		draw_rect(fr, COL_FRAGILE)
		draw_rect(fr, Color("#d0a070"), false, 2)
		for k in range(3):
			draw_line(Vector2(fr.position.x + 10 + k * 35, fr.position.y + 5), Vector2(fr.position.x + 20 + k * 35, fr.position.y + fr.size.y - 5), Color("#5a3a1a"), 2)
	# spikes
	for sp in spikes:
		draw_rect(sp, Color(COL_SPIKE.r, COL_SPIKE.g, COL_SPIKE.b, 0.3))
		var n = int(sp.size.x / 20)
		for k in range(n):
			var bx = sp.position.x + k * 20
			draw_colored_polygon(PackedVector2Array([Vector2(bx, sp.position.y + sp.size.y), Vector2(bx + 10, sp.position.y), Vector2(bx + 20, sp.position.y + sp.size.y)]), COL_SPIKE)
	# plates
	for p in plates:
		var active = false
		for s in solids:
			pass
		draw_rect(p, COL_PLATE)
		draw_rect(p, Color("#ffe080"), false, 2)
	# updrafts
	for u in updrafts:
		draw_rect(u, Color(COL_UPDRAFT.r, COL_UPDRAFT.g, COL_UPDRAFT.b, 0.15))
		for k in range(4):
			var yy = u.position.y + fmod(t * 120 + k * 80, u.size.y)
			draw_line(Vector2(u.position.x + 20, yy), Vector2(u.position.x + u.size.x - 20, yy - 20), Color(COL_UPDRAFT.r, COL_UPDRAFT.g, COL_UPDRAFT.b, 0.6), 3)

	# stars
	for s in stars:
		if not s["taken"]:
			var sp = s["pos"]
			draw_texture_rect(STAR_PICKUP, Rect2(sp.x - 20, sp.y - 20, 40, 40), false)

	# goal
	draw_texture_rect(GOAL_CRYSTAL, Rect2(goal.position.x - 10, goal.position.y - 20, goal.size.x + 20, goal.size.y + 20), false)

	# player
	_draw_player()

	# HUD
	_draw_hud()

func _draw_player() -> void:
	var p = player_pos
	var col = COL_CUBE
	if player_form == Form.SPHERE:
		col = COL_SPHERE
	elif player_form == Form.TRIANGLE:
		col = COL_TRI
	if morph_flash > 0:
		var a = morph_flash / 0.35
		draw_circle(p, 40 + (1 - a) * 30, Color(col.r, col.g, col.b, a * 0.5))
	if player_form == Form.CUBE:
		draw_rect(Rect2(p.x - 18, p.y - 18, 36, 36), col)
		draw_rect(Rect2(p.x - 18, p.y - 18, 36, 36), Color("#ffd0a0"), false, 3)
		draw_rect(Rect2(p.x - 10, p.y - 10, 10, 10), Color("#ffd0a0"))
	elif player_form == Form.SPHERE:
		draw_circle(p, 20, col)
		draw_circle(p, 20, Color("#c8f8ff"), false, 3)
		draw_circle(Vector2(p.x - 6, p.y - 6), 5, Color(1, 1, 1, 0.6))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(p.x, p.y - 22), Vector2(p.x + 22, p.y + 16), Vector2(p.x - 22, p.y + 16)]), col)
		draw_polyline(PackedVector2Array([Vector2(p.x, p.y - 22), Vector2(p.x + 22, p.y + 16), Vector2(p.x - 22, p.y + 16), Vector2(p.x, p.y - 22)]), Color("#e0ffb0"), 3)

func _draw_hud() -> void:
	var f = font
	draw_rect(Rect2(0, 0, VIEW_W, 60), Color(0.05, 0.08, 0.14, 0.85))
	draw_line(Vector2(0, 60), Vector2(VIEW_W, 60), COL_PANEL_EDGE, 2)
	draw_string(f, Vector2(20, 40), level_name, HORIZONTAL_ALIGNMENT_LEFT, 400, 26, COL_TEXT)
	draw_string(f, Vector2(500, 40), "Time: %.1f" % level_time, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_DIM)
	draw_string(f, Vector2(720, 40), "Stars: %d/%d" % [stars_collected, stars_total], HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_GOAL)
	draw_string(f, Vector2(940, 40), "Switches: %d" % switch_count, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_DIM)
	# form indicator
	var forms = [["1 CUBE", COL_CUBE], ["2 SPHERE", COL_SPHERE], ["3 TRI", COL_TRI]]
	for i in range(3):
		var x = 20 + i * 140
		var y = 660
		var active = i == player_form
		var col = forms[i][1]
		draw_rect(Rect2(x, y, 130, 44), COL_PANEL if not active else Color(col.r, col.g, col.b, 0.3))
		draw_rect(Rect2(x, y, 130, 44), col, false, 3 if active else 1)
		draw_string(f, Vector2(x, y + 30), forms[i][0], HORIZONTAL_ALIGNMENT_CENTER, 130, 22, col if active else COL_DIM)

func _draw_complete() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG2)
	draw_texture_rect(WORLD_BANNER, Rect2(240, 60, 800, 200), false)
	var f = font
	draw_string(f, Vector2(0, 160), "LEVEL COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, COL_GOAL)
	var r = last_result
	draw_string(f, Vector2(0, 340), "Time: %.1f s" % r.get("time", 0.0), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_TEXT)
	draw_string(f, Vector2(0, 400), "Stars: %d / %d" % [r.get("stars", 0), r.get("total_stars", 0)], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_GOAL)
	draw_string(f, Vector2(0, 460), "Form Switches: %d" % r.get("switches", 0), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_SPHERE)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(0, 580), "Press ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, pulse))
	draw_string(f, Vector2(0, 660), "ESC for world select", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)