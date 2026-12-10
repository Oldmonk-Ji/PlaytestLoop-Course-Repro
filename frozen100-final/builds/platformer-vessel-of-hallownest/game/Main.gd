extends Node2D

const KNIGHT_SVG = preload("res://assets/authored/knight.svg")
const HUSK_SVG = preload("res://assets/authored/husk.svg")
const CAVERN_SVG = preload("res://assets/authored/cavern.svg")
const MAP_SVG = preload("res://assets/authored/map.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1800.0
const MOVE_SPEED = 320.0
const JUMP_VEL = -640.0
const DASH_SPEED = 720.0
const DASH_TIME = 0.18
const DASH_COOLDOWN = 0.55
const WALL_SLIDE = 120.0
const ATTACK_TIME = 0.22
const ATTACK_COOLDOWN = 0.32
const ATTACK_RANGE = 78.0
const MAX_MASKS = 5
const MAX_SOUL = 100.0
const HEAL_COST = 33.0
const HEAL_TIME = 0.9

const STAGES = [
	{"name": "Forgotten Crossroads", "rooms": 3, "enemies": 3, "boss": false},
	{"name": "Greenpath Hollow", "rooms": 3, "enemies": 4, "boss": false},
	{"name": "Fungal Wastes", "rooms": 3, "enemies": 4, "boss": false},
	{"name": "City of Tears", "rooms": 3, "enemies": 5, "boss": false},
	{"name": "The Hollow Vault", "rooms": 1, "enemies": 1, "boss": true},
]

var font: Font
var state: String = "title"
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var unlocked_stage: int = 0
var selected_stage: int = 0
var current_stage: int = 0
var geo: int = 0
var masks: int = MAX_MASKS
var soul: float = 0.0
var has_dash: bool = false
var has_wallcling: bool = false
var boss_defeated: bool = false
var death_geo: int = 0
var death_pos: Vector2 = Vector2.ZERO
var has_shade: bool = false

var player_pos: Vector2 = Vector2(200, 400)
var player_vel: Vector2 = Vector2.ZERO
var facing: int = 1
var on_ground: bool = false
var on_wall: int = 0
var dash_timer: float = 0.0
var dash_cd: float = 0.0
var attack_timer: float = 0.0
var attack_cd: float = 0.0
var invuln: float = 0.0
var heal_timer: float = 0.0
var healing: bool = false
var hit_flash: float = 0.0

var platforms: Array = []
var thorns: Array = []
var enemies: Array = []
var particles: Array = []
var geo_pickups: Array = []
var room_index: int = 0
var room_count: int = 3
var barrier_active: bool = false
var barrier_x: float = 0.0
var camera_x: float = 0.0
var stage_complete: bool = false
var boss: Dictionary = {}
var boss_active: bool = false
var boss_timer: float = 0.0
var boss_attack_timer: float = 0.0
var boss_phase: int = 0
var message: String = ""
var message_timer: float = 0.0
var screen_shake: float = 0.0
var title_sel: int = 0
var map_sel: int = 0
var result_win: bool = false
var result_timer: float = 0.0
var scenario: String = ""

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_scenario()
	set_process(true)

func setup_scenario() -> void:
	if scenario == "":
		state = "title"
		return
	if scenario == "title_flow":
		state = "title"
	elif scenario == "map":
		state = "map"
		unlocked_stage = 2
		geo = 240
	elif scenario == "play":
		unlocked_stage = 1
		has_dash = true
		has_wallcling = true
		start_stage(0)
	elif scenario == "boss":
		unlocked_stage = 4
		has_dash = true
		has_wallcling = true
		masks = MAX_MASKS
		soul = 60.0
		start_stage(4)
	elif scenario == "victory":
		unlocked_stage = 4
		has_dash = true
		has_wallcling = true
		start_stage(4)
		masks = MAX_MASKS
		soul = 100.0
		# place near boss
		player_pos = Vector2(400, 400)
		enemies.clear()
		spawn_boss()
	elif scenario == "death":
		unlocked_stage = 1
		has_dash = true
		has_wallcling = true
		start_stage(0)
		masks = 1
		player_pos = Vector2(400, 400)
	else:
		state = "title"

func start_stage(idx: int) -> void:
	current_stage = idx
	room_index = 0
	room_count = STAGES[idx]["rooms"]
	stage_complete = false
	masks = MAX_MASKS
	soul = 0.0
	player_pos = Vector2(180, 400)
	player_vel = Vector2.ZERO
	invuln = 0.0
	healing = false
	heal_timer = 0.0
	build_room()
	state = "play"
	message = STAGES[idx]["name"]
	message_timer = 2.5

func build_room() -> void:
	platforms.clear()
	thorns.clear()
	enemies.clear()
	geo_pickups.clear()
	particles.clear()
	barrier_active = false
	boss_active = false
	boss = {}
	var stage = STAGES[current_stage]
	var is_boss = stage["boss"]
	if is_boss:
		platforms.append(Rect2(0, 620, 1280, 100))
		platforms.append(Rect2(0, 0, 40, 720))
		platforms.append(Rect2(1240, 0, 40, 720))
		platforms.append(Rect2(200, 480, 200, 24))
		platforms.append(Rect2(880, 480, 200, 24))
		spawn_boss()
		return
	# ground
	platforms.append(Rect2(0, 620, 1280, 100))
	platforms.append(Rect2(0, 0, 40, 720))
	platforms.append(Rect2(1240, 0, 40, 720))
	# platforms
	var n = 3 + room_index
	for i in range(n):
		var px = 200 + i * 260 + rng.randi_range(-40, 40)
		var py = 480 - (i % 2) * 120 + rng.randi_range(-20, 20)
		platforms.append(Rect2(px, py, 180, 24))
	# thorns
	for i in range(2 + room_index):
		var tx = 300 + i * 300 + rng.randi_range(-40, 40)
		thorns.append(Rect2(tx, 600, 80, 20))
	# enemies
	var ec = stage["enemies"]
	for i in range(ec):
		var ex = 400 + i * 220 + rng.randi_range(-30, 30)
		var ey = 560.0
		enemies.append({
			"pos": Vector2(ex, ey),
			"vel": Vector2.ZERO,
			"hp": 2,
			"max_hp": 2,
			"stagger": 0.0,
			"alive": true,
			"patrol_dir": 1 if i % 2 == 0 else -1,
			"home_x": ex,
			"hit_flash": 0.0,
		})
	barrier_active = true
	barrier_x = 1180.0

func spawn_boss() -> void:
	boss = {
		"pos": Vector2(900, 480),
		"vel": Vector2.ZERO,
		"hp": 12,
		"max_hp": 12,
		"stagger": 0.0,
		"alive": true,
		"hit_flash": 0.0,
		"attack_cd": 2.0,
		"phase": 0,
	}
	boss_active = true

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if screen_shake > 0:
		screen_shake -= delta * 40
	if state == "play":
		update_play(delta)
	elif state == "result":
		result_timer += delta
	update_particles(delta)
	queue_redraw()

func update_play(delta: float) -> void:
	if invuln > 0:
		invuln -= delta
	if hit_flash > 0:
		hit_flash -= delta
	if dash_cd > 0:
		dash_cd -= delta
	if attack_cd > 0:
		attack_cd -= delta
	if attack_timer > 0:
		attack_timer -= delta
	if healing:
		heal_timer -= delta
		if heal_timer <= 0:
			healing = false
			if soul >= HEAL_COST and masks < MAX_MASKS:
				soul -= HEAL_COST
				masks += 1
				spawn_particles(player_pos, Color(0.6, 1.0, 0.8), 12)
	# movement
	var move = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move += 1.0
	if move != 0:
		facing = 1 if move > 0 else -1
	if dash_timer > 0:
		dash_timer -= delta
		player_vel.x = facing * DASH_SPEED
		player_vel.y = 0
	else:
		player_vel.x = move * MOVE_SPEED
	# gravity
	player_vel.y += GRAVITY * delta
	if on_wall != 0 and player_vel.y > WALL_SLIDE and has_wallcling:
		player_vel.y = WALL_SLIDE
	# jump
	if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) and (on_ground or on_wall != 0):
		player_vel.y = JUMP_VEL
		if on_wall != 0:
			player_vel.x = -on_wall * MOVE_SPEED * 1.2
		on_ground = false
		on_wall = 0
	# dash
	if (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_X)) and dash_cd <= 0 and has_dash:
		dash_timer = DASH_TIME
		dash_cd = DASH_COOLDOWN
		spawn_particles(player_pos, Color(0.5, 0.9, 1.0), 8)
	# attack
	if (Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_Z)) and attack_cd <= 0:
		attack_timer = ATTACK_TIME
		attack_cd = ATTACK_COOLDOWN
		do_attack()
	# heal
	if (Input.is_key_pressed(KEY_K) or Input.is_key_pressed(KEY_C)) and not healing and soul >= HEAL_COST and masks < MAX_MASKS:
		healing = true
		heal_timer = HEAL_TIME
	# integrate
	player_pos += player_vel * delta
	# collision
	on_ground = false
	on_wall = 0
	var pr = Rect2(player_pos.x - 18, player_pos.y - 40, 36, 80)
	for p in platforms:
		if pr.intersects(p):
			# resolve
			var overlap_x = min(pr.end.x, p.end.x) - max(pr.position.x, p.position.x)
			var overlap_y = min(pr.end.y, p.end.y) - max(pr.position.y, p.position.y)
			if overlap_y < overlap_x:
				if player_pos.y < p.position.y + p.size.y * 0.5:
					player_pos.y = p.position.y - 40
					player_vel.y = 0
					on_ground = true
				else:
					player_pos.y = p.end.y + 40
					player_vel.y = 0
			else:
				if player_pos.x < p.position.x + p.size.x * 0.5:
					player_pos.x = p.position.x - 18
					on_wall = -1
				else:
					player_pos.x = p.end.x + 18
					on_wall = 1
			pr = Rect2(player_pos.x - 18, player_pos.y - 40, 36, 80)
	# thorns
	for th in thorns:
		if pr.intersects(th):
			take_damage(1)
			player_pos.y = th.position.y - 50
			player_vel.y = -300
	# enemies
	for e in enemies:
		if not e["alive"]:
			continue
		e["pos"].x += e["patrol_dir"] * 60 * delta
		if abs(e["pos"].x - e["home_x"]) > 120:
			e["patrol_dir"] *= -1
		if e["stagger"] > 0:
			e["stagger"] -= delta
		if e["hit_flash"] > 0:
			e["hit_flash"] -= delta
		var er = Rect2(e["pos"].x - 24, e["pos"].y - 40, 48, 80)
		if pr.intersects(er) and invuln <= 0:
			take_damage(1)
			player_vel.x = -facing * 300
			player_vel.y = -300
	# boss
	if boss_active and boss["alive"]:
		update_boss(delta)
	# geo pickups
	for g in geo_pickups:
		g["life"] -= delta
		g["pos"].y += 200 * delta
		if g["pos"].distance_to(player_pos) < 40:
			geo += g["value"]
			g["life"] = 0
			spawn_particles(g["pos"], Color(1.0, 0.9, 0.4), 6)
	geo_pickups = geo_pickups.filter(func(g): return g["life"] > 0)
	# barrier
	if barrier_active and enemies.all(func(e): return not e["alive"]):
		barrier_active = false
		message = "Soul barrier lifted"
		message_timer = 1.5
	# room transition
	if player_pos.x > 1200 and not barrier_active:
		if room_index < room_count - 1:
			room_index += 1
			player_pos = Vector2(100, 400)
			build_room()
			message = "Room %d" % (room_index + 1)
			message_timer = 1.5
		else:
			complete_stage()
	# death
	if masks <= 0:
		die()
	# camera
	camera_x = clamp(player_pos.x - VIEW_W * 0.5, 0, 0)

func update_boss(delta: float) -> void:
	boss["attack_cd"] -= delta
	if boss["stagger"] > 0:
		boss["stagger"] -= delta
		return
	if boss["hit_flash"] > 0:
		boss["hit_flash"] -= delta
	# move toward player
	var dir = sign(player_pos.x - boss["pos"].x)
	boss["pos"].x += dir * 80 * delta
	boss["pos"].x = clamp(boss["pos"].x, 100, 1180)
	if boss["attack_cd"] <= 0:
		boss["attack_cd"] = 2.5
		boss["phase"] = (boss["phase"] + 1) % 3
		# lunge
		boss["vel"].x = dir * 400
		boss["vel"].y = -200
		spawn_particles(boss["pos"], Color(1.0, 0.5, 0.2), 10)
	boss["pos"] += boss["vel"] * delta
	boss["vel"].y += GRAVITY * delta
	if boss["pos"].y > 560:
		boss["pos"].y = 560
		boss["vel"].y = 0
		boss["vel"].x *= 0.8
	var br = Rect2(boss["pos"].x - 50, boss["pos"].y - 60, 100, 120)
	var pr = Rect2(player_pos.x - 18, player_pos.y - 40, 36, 80)
	if br.intersects(pr) and invuln <= 0:
		take_damage(1)
		player_vel.x = -sign(player_pos.x - boss["pos"].x) * 400
		player_vel.y = -400

func do_attack() -> void:
	var hit_any = false
	var ax = player_pos.x + facing * 40
	var ar = Rect2(ax - ATTACK_RANGE * 0.5, player_pos.y - 50, ATTACK_RANGE, 100)
	for e in enemies:
		if not e["alive"]:
			continue
		var er = Rect2(e["pos"].x - 24, e["pos"].y - 40, 48, 80)
		if ar.intersects(er):
			e["hp"] -= 1
			e["stagger"] = 0.3
			e["hit_flash"] = 0.15
			hit_any = true
			soul = min(MAX_SOUL, soul + 18)
			spawn_particles(e["pos"], Color(1.0, 0.6, 0.3), 8)
			if e["hp"] <= 0:
				e["alive"] = false
				spawn_geo(e["pos"], 3)
				spawn_particles(e["pos"], Color(1.0, 0.9, 0.4), 14)
	if boss_active and boss["alive"]:
		var br = Rect2(boss["pos"].x - 50, boss["pos"].y - 60, 100, 120)
		if ar.intersects(br):
			boss["hp"] -= 1
			boss["stagger"] = 0.25
			boss["hit_flash"] = 0.15
			hit_any = true
			soul = min(MAX_SOUL, soul + 12)
			spawn_particles(boss["pos"], Color(1.0, 0.5, 0.2), 10)
			if boss["hp"] <= 0:
				boss["alive"] = false
				boss_active = false
				spawn_geo(boss["pos"], 20)
				spawn_particles(boss["pos"], Color(1.0, 0.9, 0.4), 30)
				message = "The Hollow Vault falls silent..."
				message_timer = 3.0
				complete_stage()
	if hit_any:
		screen_shake = 0.15

func take_damage(amt: int) -> void:
	if invuln > 0:
		return
	masks -= amt
	invuln = 1.2
	hit_flash = 0.3
	screen_shake = 0.3
	spawn_particles(player_pos, Color(1.0, 0.3, 0.3), 12)

func die() -> void:
	death_geo = geo
	death_pos = player_pos
	has_shade = true
	geo = 0
	state = "result"
	result_win = false
	result_timer = 0.0
	message = ""

func complete_stage() -> void:
	stage_complete = true
	if current_stage + 1 > unlocked_stage:
		unlocked_stage = current_stage + 1
	if current_stage == 4:
		boss_defeated = true
	state = "result"
	result_win = true
	result_timer = 0.0

func spawn_geo(pos: Vector2, count: int) -> void:
	for i in range(count):
		geo_pickups.append({
			"pos": pos + Vector2(rng.randf_range(-30, 30), rng.randf_range(-20, 20)),
			"vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-200, -50)),
			"life": 3.0,
			"value": 5,
		})

func spawn_particles(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		particles.append({
			"pos": pos,
			"vel": Vector2(rng.randf_range(-200, 200), rng.randf_range(-250, 50)),
			"life": rng.randf_range(0.3, 0.8),
			"max_life": 0.8,
			"color": col,
			"size": rng.randf_range(2, 5),
		})

func update_particles(delta: float) -> void:
	for p in particles:
		p["life"] -= delta
		p["pos"] += p["vel"] * delta
		p["vel"].y += 400 * delta
	particles = particles.filter(func(p): return p["life"] > 0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		handle_click(event.position)

func handle_key(kc: int) -> void:
	if state == "title":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = "map"
			map_sel = 0
		elif kc == KEY_DOWN:
			title_sel = (title_sel + 1) % 2
		elif kc == KEY_UP:
			title_sel = (title_sel + 1) % 2
	elif state == "map":
		if kc == KEY_UP:
			map_sel = max(0, map_sel - 1)
		elif kc == KEY_DOWN:
			map_sel = min(unlocked_stage, map_sel + 1)
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			if map_sel <= unlocked_stage:
				start_stage(map_sel)
		elif kc == KEY_ESCAPE:
			state = "title"
	elif state == "play":
		if kc == KEY_ESCAPE:
			state = "map"
	elif state == "result":
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = "map"
			map_sel = min(unlocked_stage, current_stage)

func handle_click(pos: Vector2) -> void:
	if state == "title":
		if pos.y > 380 and pos.y < 460:
			state = "map"
			map_sel = 0
	elif state == "map":
		for i in range(STAGES.size()):
			var ry = 160 + i * 100
			if pos.y > ry and pos.y < ry + 80 and pos.x > 340 and pos.x < 940:
				if i <= unlocked_stage:
					map_sel = i
					start_stage(i)
	elif state == "result":
		state = "map"
		map_sel = min(unlocked_stage, current_stage)

func _draw() -> void:
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
	if state == "title":
		draw_title()
	elif state == "map":
		draw_map()
	elif state == "play":
		draw_play(shake)
	elif state == "result":
		draw_result()

func draw_title() -> void:
	draw_texture_rect(CAVERN_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# dark overlay
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.04, 0.08, 0.55))
	# knight silhouette
	var kx = VIEW_W * 0.5
	var ky = 340 + sin(t * 1.5) * 8
	draw_texture_rect(KNIGHT_SVG, Rect2(kx - 80, ky - 100, 160, 200), false)
	# title text
	draw_string(font, Vector2(0, 180), "VESSEL OF HALLOWNEST", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color(0.85, 0.92, 1.0))
	draw_string(font, Vector2(0, 230), "a descent into the silent kingdom", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.55, 0.7, 0.85))
	# menu
	var opts = ["Begin Journey", "Continue"]
	for i in range(opts.size()):
		var oy = 420 + i * 60
		var col = Color(0.9, 0.95, 1.0) if title_sel == i else Color(0.5, 0.6, 0.75)
		if title_sel == i:
			draw_rect(Rect2(VIEW_W * 0.5 - 180, oy - 34, 360, 48), Color(0.15, 0.25, 0.4, 0.6))
			draw_rect(Rect2(VIEW_W * 0.5 - 180, oy - 34, 360, 48), Color(0.5, 0.8, 1.0, 0.8), false, 2.0)
		draw_string(font, Vector2(0, oy), opts[i], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, col)
	draw_string(font, Vector2(0, 680), "ENTER to select  •  Arrows to navigate", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.4, 0.5, 0.65))

func draw_map() -> void:
	draw_texture_rect(MAP_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.04, 0.08, 0.4))
	draw_string(font, Vector2(0, 80), "THE KINGDOM MAP", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 44, Color(0.85, 0.92, 1.0))
	draw_string(font, Vector2(0, 120), "Geo: %d" % geo, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(1.0, 0.9, 0.4))
	for i in range(STAGES.size()):
		var ry = 160 + i * 100
		var locked = i > unlocked_stage
		var sel = i == map_sel
		var bg = Color(0.1, 0.18, 0.3, 0.85) if not locked else Color(0.08, 0.1, 0.15, 0.85)
		if sel:
			bg = Color(0.18, 0.3, 0.5, 0.95)
		draw_rect(Rect2(340, ry, 600, 80), bg)
		var border = Color(0.5, 0.8, 1.0) if sel else Color(0.25, 0.35, 0.5)
		draw_rect(Rect2(340, ry, 600, 80), border, false, 3.0)
		var name_col = Color(0.9, 0.95, 1.0) if not locked else Color(0.4, 0.45, 0.55)
		draw_string(font, Vector2(370, ry + 50), STAGES[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, 500, 30, name_col)
		if locked:
			draw_string(font, Vector2(820, ry + 50), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, 120, 24, Color(0.5, 0.3, 0.3))
		elif i == 4:
			draw_string(font, Vector2(820, ry + 50), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, 120, 24, Color(1.0, 0.5, 0.3))
		else:
			draw_string(font, Vector2(820, ry + 50), "OPEN", HORIZONTAL_ALIGNMENT_LEFT, 120, 24, Color(0.4, 0.9, 0.6))
	draw_string(font, Vector2(0, 690), "UP/DOWN to select  •  ENTER to descend  •  ESC to title", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.5, 0.6, 0.75))

func draw_play(shake: Vector2) -> void:
	draw_set_transform(shake, 0, Vector2.ONE)
	draw_texture_rect(CAVERN_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# platforms
	for p in platforms:
		draw_rect(p, Color(0.18, 0.24, 0.34))
		draw_rect(Rect2(p.position.x, p.position.y, p.size.x, 6), Color(0.35, 0.45, 0.6))
	# thorns
	for th in thorns:
		draw_rect(th, Color(0.3, 0.1, 0.15))
		for i in range(4):
			var tx = th.position.x + 10 + i * 18
			draw_colored_polygon(PackedVector2Array([Vector2(tx, th.position.y), Vector2(tx + 8, th.position.y - 18), Vector2(tx + 16, th.position.y)]), Color(0.7, 0.25, 0.3))
	# barrier
	if barrier_active:
		var bx = barrier_x
		for i in range(20):
			var by = i * 36
			draw_rect(Rect2(bx - 6, by, 12, 30), Color(0.4, 0.7, 1.0, 0.5 + sin(t * 4 + i) * 0.2))
	# geo pickups
	for g in geo_pickups:
		draw_circle(g["pos"], 8, Color(1.0, 0.9, 0.4))
		draw_circle(g["pos"], 4, Color(1.0, 1.0, 0.8))
	# enemies
	for e in enemies:
		if not e["alive"]:
			continue
		var tint = Color(1, 1, 1) if e["hit_flash"] <= 0 else Color(1, 0.5, 0.5)
		draw_texture_rect(HUSK_SVG, Rect2(e["pos"].x - 40, e["pos"].y - 60, 80, 80), false, tint)
		# hp bar
		var hpw = 60.0 * (e["hp"] / float(e["max_hp"]))
		draw_rect(Rect2(e["pos"].x - 30, e["pos"].y - 70, 60, 6), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(e["pos"].x - 30, e["pos"].y - 70, hpw, 6), Color(1.0, 0.4, 0.3))
	# boss
	if boss_active and boss["alive"]:
		var btint = Color(1, 1, 1) if boss["hit_flash"] <= 0 else Color(1, 0.5, 0.5)
		draw_texture_rect(HUSK_SVG, Rect2(boss["pos"].x - 70, boss["pos"].y - 90, 140, 140), false, btint)
		draw_rect(Rect2(340, 40, 600, 20), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(340, 40, 600 * (boss["hp"] / float(boss["max_hp"])), 20), Color(1.0, 0.3, 0.2))
		draw_string(font, Vector2(0, 30), "THE HOLLOW SENTINEL", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(1.0, 0.7, 0.5))
	# particles
	for p in particles:
		var a = p["life"] / p["max_life"]
		draw_circle(p["pos"], p["size"] * a, Color(p["color"].r, p["color"].g, p["color"].b, a))
	# player
	var pcol = Color(1, 1, 1)
	if invuln > 0 and int(t * 20) % 2 == 0:
		pcol = Color(1, 0.5, 0.5, 0.5)
	if healing:
		pcol = Color(0.6, 1.0, 0.8)
	draw_texture_rect(KNIGHT_SVG, Rect2(player_pos.x - 40, player_pos.y - 80, 80, 100), false, pcol)
	# attack slash
	if attack_timer > 0:
		var ax = player_pos.x + facing * 50
		var alpha = attack_timer / ATTACK_TIME
		draw_arc(Vector2(ax, player_pos.y - 20), 50, -1.2, 1.2, 16, Color(0.7, 0.9, 1.0, alpha), 6.0)
	# heal aura
	if healing:
		draw_arc(player_pos, 60, 0, TAU, 32, Color(0.5, 1.0, 0.7, 0.6), 4.0)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# HUD
	draw_rect(Rect2(20, 20, 300, 90), Color(0.05, 0.1, 0.18, 0.85))
	draw_rect(Rect2(20, 20, 300, 90), Color(0.4, 0.6, 0.85), false, 2.0)
	# masks
	for i in range(MAX_MASKS):
		var mx = 40 + i * 40
		var filled = i < masks
		draw_circle(Vector2(mx, 50), 14, Color(0.9, 0.95, 1.0) if filled else Color(0.2, 0.25, 0.35))
		if filled:
			draw_circle(Vector2(mx, 50), 8, Color(0.5, 0.7, 0.9))
	# soul meter
	draw_rect(Rect2(40, 78, 260, 16), Color(0.1, 0.15, 0.25))
	draw_rect(Rect2(40, 78, 260 * (soul / MAX_SOUL), 16), Color(0.5, 0.85, 1.0))
	draw_string(font, Vector2(310, 92), "SOUL", HORIZONTAL_ALIGNMENT_LEFT, 80, 18, Color(0.6, 0.8, 1.0))
	# geo
	draw_string(font, Vector2(20, 140), "GEO: %d" % geo, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(1.0, 0.9, 0.4))
	# stage name
	draw_string(font, Vector2(0, 700), STAGES[current_stage]["name"] + "  •  Room %d/%d" % [room_index + 1, room_count], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.75, 0.9))
	# message
	if message_timer > 0:
		var a = min(1.0, message_timer)
		draw_rect(Rect2(VIEW_W * 0.5 - 300, 200, 600, 60), Color(0.05, 0.1, 0.18, 0.8 * a))
		draw_string(font, Vector2(0, 240), message, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.85, 0.95, 1.0, a))
	# controls hint
	draw_string(font, Vector2(0, 680), "A/D move  •  SPACE jump  •  J attack  •  SHIFT dash  •  K heal  •  ESC map", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 18, Color(0.4, 0.5, 0.65))

func draw_result() -> void:
	draw_texture_rect(CAVERN_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.04, 0.08, 0.7))
	if result_win:
		draw_string(font, Vector2(0, 200), "STAGE CLEARED", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(0.7, 1.0, 0.8))
		draw_string(font, Vector2(0, 270), STAGES[current_stage]["name"], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(0.85, 0.95, 1.0))
		if current_stage == 4:
			draw_string(font, Vector2(0, 340), "The kingdom rests. You have proven your worth.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.9, 0.85, 0.6))
		else:
			draw_string(font, Vector2(0, 340), "A new path opens on the map.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.7, 0.85, 1.0))
		draw_texture_rect(KNIGHT_SVG, Rect2(VIEW_W * 0.5 - 60, 380, 120, 150), false)
	else:
		draw_string(font, Vector2(0, 200), "YOU HAVE FALLEN", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(1.0, 0.4, 0.4))
		draw_string(font, Vector2(0, 270), "Your geo scatters in the dark...", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.8, 0.6, 0.6))
		draw_string(font, Vector2(0, 330), "Lost: %d geo" % death_geo, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(1.0, 0.8, 0.4))
		draw_texture_rect(HUSK_SVG, Rect2(VIEW_W * 0.5 - 60, 380, 120, 120), false)
	draw_string(font, Vector2(0, 600), "ENTER to return to the map", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.7, 0.85, 1.0))