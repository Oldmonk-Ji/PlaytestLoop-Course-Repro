extends Node2D

const TITLE_ART = preload("res://assets/authored/title_art.svg")
const FLOOR_PLAN = preload("res://assets/authored/floor_plan.svg")
const GUARD_SPRITE = preload("res://assets/authored/guard_sprite.svg")
const PLAYER_SPRITE = preload("res://assets/authored/player_sprite.svg")
const WEAPON_ICONS = preload("res://assets/authored/weapon_icons.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

const COL_BG = Color("#120a1e")
const COL_PANEL = Color("#1a0f2e")
const COL_PANEL_LIGHT = Color("#2a1a3a")
const COL_ACCENT = Color("#ffd166")
const COL_ACCENT_DIM = Color("#8a6a2a")
const COL_DANGER = Color("#e63946")
const COL_PLAYER = Color("#06d6a0")
const COL_TEXT = Color("#f4e8d0")
const COL_TEXT_DIM = Color("#a89880")
const COL_WALL = Color("#3a2a5a")
const COL_FLOOR = Color("#241a38")
const COL_DOOR = Color("#c08a3a")

enum State { TITLE, FLOOR_SELECT, PLAYING, RESULT, DEAD }

var state = State.TITLE
var state_timer = 0.0
var anim_t = 0.0

var selected_floor = 0
var floor_list = []

var player_pos = Vector2(640, 360)
var player_aim = Vector2(1, 0)
var player_alive = true
var player_weapon = 0
var player_ammo = 0
var player_weapon_name = "Fists"

var rooms = []
var walls = []
var doors = []
var enemies = []
var pickups = []
var bullets = []
var particles = []
var floaters = []

var floor_time = 0.0
var combo = 0
var combo_timer = 0.0
var max_combo = 0
var kills = 0
var total_enemies = 0
var weapons_used = {}
var score = 0
var floor_name = ""

var mouse_pos = Vector2(640, 360)
var keys_down = {}
var shoot_cooldown = 0.0
var kick_cooldown = 0.0
var screen_shake = 0.0
var hit_flash = 0.0

var WEAPONS = [
	{"name": "Fists", "ammo": -1, "rate": 0.35, "spread": 0.0, "pellets": 1, "range": 60.0, "silent": true, "color": Color("#f4e8d0")},
	{"name": "Pistol", "ammo": 8, "rate": 0.22, "spread": 0.02, "pellets": 1, "range": 500.0, "silent": false, "color": Color("#ffd166")},
	{"name": "Shotgun", "ammo": 4, "rate": 0.55, "spread": 0.18, "pellets": 5, "range": 320.0, "silent": false, "color": Color("#ff8a3a")},
	{"name": "SMG", "ammo": 20, "rate": 0.08, "spread": 0.08, "pellets": 1, "range": 420.0, "silent": false, "color": Color("#06d6a0")},
	{"name": "Knife", "ammo": 1, "rate": 0.4, "spread": 0.0, "pellets": 1, "range": 260.0, "silent": true, "color": Color("#c0c0c0")},
]

var FLOORS = [
	{"name": "Lobby", "rooms": 4, "enemies": 4, "types": ["guard"], "layout": 0},
	{"name": "Offices", "rooms": 5, "enemies": 6, "types": ["guard", "guard"], "layout": 1},
	{"name": "Server Room", "rooms": 5, "enemies": 7, "types": ["guard", "gunner"], "layout": 2},
	{"name": "Armory", "rooms": 6, "enemies": 8, "types": ["guard", "gunner", "armored"], "layout": 3},
	{"name": "Kennels", "rooms": 6, "enemies": 9, "types": ["guard", "dog", "gunner"], "layout": 4},
	{"name": "Penthouse", "rooms": 7, "enemies": 10, "types": ["gunner", "armored", "dog"], "layout": 5},
	{"name": "Vault", "rooms": 7, "enemies": 11, "types": ["armored", "gunner", "dog"], "layout": 6},
	{"name": "Rooftop", "rooms": 8, "enemies": 12, "types": ["armored", "gunner", "dog", "guard"], "layout": 7},
]

func _ready():
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "floor1":
		start_floor(0)
	elif scenario == "floor3":
		start_floor(2)
	elif scenario == "title_flow":
		state = State.TITLE
	elif scenario == "combat":
		start_floor(0)
	elif scenario == "result":
		start_floor(0)
		for e in enemies:
			e["alive"] = false
		kills = total_enemies
		state = State.RESULT
		state_timer = 0.0
	else:
		state = State.TITLE

func _input(event):
	if event is InputEventKey:
		if event.pressed:
			keys_down[event.keycode] = true
			handle_key(event.keycode)
		else:
			keys_down[event.keycode] = false
	elif event is InputEventMouseMotion:
		mouse_pos = event.position
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handle_click(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			handle_right_click(event.position)

func handle_key(kc):
	if state == State.TITLE:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = State.FLOOR_SELECT
			state_timer = 0.0
	elif state == State.FLOOR_SELECT:
		if kc == KEY_UP:
			selected_floor = max(0, selected_floor - 1)
		elif kc == KEY_DOWN:
			selected_floor = min(FLOORS.size() - 1, selected_floor + 1)
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			start_floor(selected_floor)
		elif kc == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.PLAYING:
		if kc == KEY_SPACE:
			kick_door()
		elif kc == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.RESULT:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = State.FLOOR_SELECT
		elif kc == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.DEAD:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			start_floor(selected_floor)
		elif kc == KEY_ESCAPE:
			state = State.TITLE

func handle_click(pos):
	if state == State.TITLE:
		state = State.FLOOR_SELECT
		state_timer = 0.0
	elif state == State.FLOOR_SELECT:
		var idx = floor_at_pos(pos)
		if idx >= 0:
			selected_floor = idx
			start_floor(idx)
	elif state == State.PLAYING:
		shoot(pos)
	elif state == State.RESULT:
		state = State.FLOOR_SELECT
	elif state == State.DEAD:
		start_floor(selected_floor)

func handle_right_click(pos):
	if state == State.PLAYING:
		kick_door()

func floor_at_pos(pos):
	var start_y = 180.0
	var row_h = 62.0
	for i in range(FLOORS.size()):
		var r = Rect2(340, start_y + i * row_h, 600, 54)
		if r.has_point(pos):
			return i
	return -1

func start_floor(idx):
	selected_floor = idx
	var f = FLOORS[idx]
	floor_name = f["name"]
	rooms.clear()
	walls.clear()
	doors.clear()
	enemies.clear()
	pickups.clear()
	bullets.clear()
	particles.clear()
	floaters.clear()
	weapons_used.clear()
	combo = 0
	combo_timer = 0.0
	max_combo = 0
	kills = 0
	score = 0
	floor_time = 0.0
	player_alive = true
	player_weapon = 0
	player_ammo = -1
	player_weapon_name = "Fists"
	player_pos = Vector2(120, 640)
	player_aim = Vector2(1, 0)
	shoot_cooldown = 0.0
	kick_cooldown = 0.0
	screen_shake = 0.0
	hit_flash = 0.0
	build_floor(idx)
	total_enemies = enemies.size()
	state = State.PLAYING
	state_timer = 0.0

func build_floor(idx):
	var layout = FLOORS[idx]["layout"]
	var rng = RandomNumberGenerator.new()
	rng.seed = 12345 + idx * 777
	var room_defs = []
	if layout == 0:
		room_defs = [Rect2(80, 80, 320, 240), Rect2(440, 80, 360, 240), Rect2(840, 80, 360, 240), Rect2(80, 360, 320, 280)]
	elif layout == 1:
		room_defs = [Rect2(80, 80, 300, 220), Rect2(420, 80, 340, 220), Rect2(800, 80, 400, 220), Rect2(80, 340, 300, 300), Rect2(420, 340, 340, 300)]
	elif layout == 2:
		room_defs = [Rect2(80, 80, 280, 200), Rect2(400, 80, 360, 200), Rect2(800, 80, 400, 200), Rect2(80, 320, 280, 320), Rect2(400, 320, 360, 320)]
	elif layout == 3:
		room_defs = [Rect2(80, 80, 260, 200), Rect2(380, 80, 300, 200), Rect2(720, 80, 480, 200), Rect2(80, 320, 260, 320), Rect2(380, 320, 300, 320), Rect2(720, 320, 480, 320)]
	elif layout == 4:
		room_defs = [Rect2(80, 80, 280, 200), Rect2(400, 80, 340, 200), Rect2(780, 80, 420, 200), Rect2(80, 320, 280, 320), Rect2(400, 320, 340, 320), Rect2(780, 320, 420, 320)]
	elif layout == 5:
		room_defs = [Rect2(80, 80, 240, 180), Rect2(360, 80, 280, 180), Rect2(680, 80, 260, 180), Rect2(980, 80, 220, 180), Rect2(80, 300, 240, 340), Rect2(360, 300, 280, 340), Rect2(680, 300, 520, 340)]
	elif layout == 6:
		room_defs = [Rect2(80, 80, 240, 180), Rect2(360, 80, 280, 180), Rect2(680, 80, 260, 180), Rect2(980, 80, 220, 180), Rect2(80, 300, 240, 340), Rect2(360, 300, 280, 340), Rect2(680, 300, 520, 340)]
	else:
		room_defs = [Rect2(80, 80, 220, 160), Rect2(340, 80, 240, 160), Rect2(620, 80, 240, 160), Rect2(900, 80, 300, 160), Rect2(80, 280, 220, 360), Rect2(340, 280, 240, 360), Rect2(620, 280, 240, 360), Rect2(900, 280, 300, 360)]
	for r in room_defs:
		rooms.append(r)
		walls.append(r)
	var door_positions = []
	for i in range(rooms.size() - 1):
		var a = rooms[i]
		var b = rooms[i + 1]
		var mid = Vector2((a.position.x + a.size.x + b.position.x) * 0.5, (a.position.y + a.size.y * 0.5 + b.position.y + b.size.y * 0.5) * 0.5)
		if abs(a.position.y - b.position.y) < 50:
			mid = Vector2((a.position.x + a.size.x + b.position.x) * 0.5, a.position.y + a.size.y * 0.5)
		else:
			mid = Vector2(a.position.x + a.size.x * 0.5, (a.position.y + a.size.y + b.position.y) * 0.5)
		doors.append({"pos": mid, "open": false, "stun": 0.0})
	var types = FLOORS[idx]["types"]
	var count = FLOORS[idx]["enemies"]
	for i in range(count):
		var room = rooms[rng.randi() % rooms.size()]
		var epos = Vector2(room.position.x + 40 + rng.randf() * (room.size.x - 80), room.position.y + 40 + rng.randf() * (room.size.y - 80))
		var etype = types[rng.randi() % types.size()]
		var patrol = []
		if rng.randf() < 0.5:
			patrol.append(epos)
			patrol.append(epos + Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60)))
		enemies.append({"pos": epos, "home": epos, "type": etype, "alive": true, "patrol": patrol, "patrol_idx": 0, "patrol_t": 0.0, "alert": 0.0, "stun": 0.0, "angle": 0.0, "shoot_cd": 0.0})
	var weapon_types = [1, 2, 3, 4]
	for i in range(min(3, rooms.size())):
		var room = rooms[rng.randi() % rooms.size()]
		var wpos = Vector2(room.position.x + 30 + rng.randf() * (room.size.x - 60), room.position.y + 30 + rng.randf() * (room.size.y - 60))
		pickups.append({"pos": wpos, "weapon": weapon_types[rng.randi() % weapon_types.size()], "taken": false})

func _process(delta):
	anim_t += delta
	state_timer += delta
	if state == State.PLAYING:
		update_playing(delta)
	elif state == State.RESULT:
		pass
	elif state == State.DEAD:
		pass
	update_particles(delta)
	queue_redraw()

func update_playing(delta):
	floor_time += delta
	if combo_timer > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			combo = 0
	if shoot_cooldown > 0:
		shoot_cooldown -= delta
	if kick_cooldown > 0:
		kick_cooldown -= delta
	if screen_shake > 0:
		screen_shake -= delta * 30
	if hit_flash > 0:
		hit_flash -= delta * 3
	var move = Vector2.ZERO
	if keys_down.get(KEY_W, false) or keys_down.get(KEY_UP, false):
		move.y -= 1
	if keys_down.get(KEY_S, false) or keys_down.get(KEY_DOWN, false):
		move.y += 1
	if keys_down.get(KEY_A, false) or keys_down.get(KEY_LEFT, false):
		move.x -= 1
	if keys_down.get(KEY_D, false) or keys_down.get(KEY_RIGHT, false):
		move.x += 1
	if move.length() > 0:
		move = move.normalized()
		var new_pos = player_pos + move * 260.0 * delta
		if not collides_wall(new_pos):
			player_pos = new_pos
	player_aim = (mouse_pos - player_pos).normalized()
	if keys_down.get(KEY_1, false):
		pass
	for e in enemies:
		if not e["alive"]:
			continue
		if e["stun"] > 0:
			e["stun"] -= delta
			continue
		if e["alert"] > 0:
			e["alert"] -= delta
			var to_player = player_pos - e["pos"]
			var dist = to_player.length()
			e["angle"] = to_player.angle()
			if dist > 30:
				var spd = 90.0
				if e["type"] == "dog":
					spd = 160.0
				elif e["type"] == "armored":
					spd = 60.0
				var np = e["pos"] + to_player.normalized() * spd * delta
				if not collides_wall(np):
					e["pos"] = np
			if e["type"] == "gunner" or e["type"] == "armored":
				e["shoot_cd"] -= delta
				if e["shoot_cd"] <= 0 and dist < 400:
					e["shoot_cd"] = 1.2
					enemy_shoot(e)
			if dist < 24:
				player_die()
		else:
			if e["patrol"].size() > 1:
				e["patrol_t"] += delta
				var target = e["patrol"][e["patrol_idx"]]
				var to_t = target - e["pos"]
				if to_t.length() < 8:
					e["patrol_idx"] = (e["patrol_idx"] + 1) % e["patrol"].size()
				else:
					e["pos"] += to_t.normalized() * 50.0 * delta
			var to_p = player_pos - e["pos"]
			if to_p.length() < 180:
				e["alert"] = 3.0
	for p in pickups:
		if not p["taken"] and player_pos.distance_to(p["pos"]) < 28:
			p["taken"] = true
			player_weapon = p["weapon"]
			player_ammo = WEAPONS[p["weapon"]]["ammo"]
			player_weapon_name = WEAPONS[p["weapon"]]["name"]
			weapons_used[p["weapon"]] = true
			add_floater(p["pos"], "+" + player_weapon_name, COL_ACCENT)
	for b in bullets:
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
		if b["from_player"]:
			for e in enemies:
				if e["alive"] and b["pos"].distance_to(e["pos"]) < 20:
					kill_enemy(e)
					b["life"] = 0
					break
		else:
			if player_alive and b["pos"].distance_to(player_pos) < 16:
				player_die()
				b["life"] = 0
	bullets = bullets.filter(func(b): return b["life"] > 0)
	var alive_count = 0
	for e in enemies:
		if e["alive"]:
			alive_count += 1
	if alive_count == 0 and player_alive:
		state = State.RESULT
		state_timer = 0.0
		score = int(max(0, 10000 - floor_time * 100)) + kills * 200 + max_combo * 150 + weapons_used.size() * 300

func collides_wall(pos):
	for r in walls:
		if r.has_point(pos):
			return false
	return true

func shoot(target):
	if not player_alive or shoot_cooldown > 0:
		return
	var w = WEAPONS[player_weapon]
	if player_ammo == 0:
		player_weapon = 0
		player_ammo = -1
		player_weapon_name = "Fists"
		w = WEAPONS[0]
	shoot_cooldown = w["rate"]
	var dir = (target - player_pos).normalized()
	player_aim = dir
	for i in range(w["pellets"]):
		var spread = (randf() - 0.5) * w["spread"] * 2.0
		var d = dir.rotated(spread)
		bullets.append({"pos": player_pos + d * 20, "vel": d * 900.0, "life": w["range"] / 900.0, "from_player": true, "color": w["color"]})
	if player_ammo > 0:
		player_ammo -= 1
	if not w["silent"]:
		for e in enemies:
			if e["alive"] and e["pos"].distance_to(player_pos) < 350:
				e["alert"] = 3.0
	screen_shake = 4.0
	add_particles(player_pos + dir * 20, w["color"], 6)

func enemy_shoot(e):
	var dir = (player_pos - e["pos"]).normalized()
	bullets.append({"pos": e["pos"] + dir * 20, "vel": dir * 600.0, "life": 0.8, "from_player": false, "color": COL_DANGER})
	add_particles(e["pos"] + dir * 20, COL_DANGER, 4)

func kill_enemy(e):
	e["alive"] = false
	kills += 1
	combo += 1
	combo_timer = 2.5
	if combo > max_combo:
		max_combo = combo
	add_particles(e["pos"], COL_DANGER, 14)
	add_floater(e["pos"], "x" + str(combo), COL_ACCENT)
	screen_shake = 6.0

func player_die():
	if not player_alive:
		return
	player_alive = false
	state = State.DEAD
	state_timer = 0.0
	add_particles(player_pos, COL_PLAYER, 20)
	screen_shake = 12.0

func kick_door():
	if kick_cooldown > 0:
		return
	kick_cooldown = 0.6
	for d in doors:
		if player_pos.distance_to(d["pos"]) < 70:
			d["open"] = true
			d["stun"] = 1.5
			for e in enemies:
				if e["alive"] and e["pos"].distance_to(d["pos"]) < 120:
					e["stun"] = 1.5
					e["alert"] = 0.0
			add_floater(d["pos"], "KICK!", COL_ACCENT)
			screen_shake = 8.0

func add_particles(pos, color, count):
	for i in range(count):
		var a = randf() * TAU
		var spd = 60.0 + randf() * 180.0
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * spd, "life": 0.4 + randf() * 0.3, "max_life": 0.7, "color": color, "size": 3.0 + randf() * 4.0})

func add_floater(pos, text, color):
	floaters.append({"pos": pos, "text": text, "color": color, "life": 1.0})

func update_particles(delta):
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.92
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)
	for f in floaters:
		f["pos"].y -= 40.0 * delta
		f["life"] -= delta
	floaters = floaters.filter(func(f): return f["life"] > 0)

func _draw():
	var font = ThemeDB.fallback_font
	if state == State.TITLE:
		draw_title(font)
	elif state == State.FLOOR_SELECT:
		draw_floor_select(font)
	elif state == State.PLAYING:
		draw_playing(font)
	elif state == State.RESULT:
		draw_result(font)
	elif state == State.DEAD:
		draw_dead(font)

func draw_title(font):
	draw_texture_rect(TITLE_ART, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var pulse = 0.5 + 0.5 * sin(anim_t * 3.0)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.3))
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 200), "HOTLINE HEIST", HORIZONTAL_ALIGNMENT_CENTER, 600, 72, COL_ACCENT)
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 260), "One shot. One kill. No mercy.", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, COL_TEXT)
	var btn = Rect2(VIEW_W * 0.5 - 160, 420, 320, 70)
	draw_rect(btn, COL_PANEL)
	draw_rect(btn, COL_ACCENT, false, 3)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 46), "PRESS ENTER", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 32, COL_ACCENT)
	draw_string(font, Vector2(VIEW_W * 0.5 - 300, 620), "WASD move  |  Mouse aim  |  Click shoot  |  Space kick", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, COL_TEXT_DIM)

func draw_floor_select(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(FLOOR_PLAN, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.07, 0.04, 0.12, 0.75))
	draw_string(font, Vector2(0, 100), "SELECT FLOOR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_ACCENT)
	var start_y = 180.0
	var row_h = 62.0
	for i in range(FLOORS.size()):
		var r = Rect2(340, start_y + i * row_h, 600, 54)
		var sel = (i == selected_floor)
		draw_rect(r, COL_PANEL_LIGHT if sel else COL_PANEL)
		draw_rect(r, COL_ACCENT if sel else COL_ACCENT_DIM, false, 3 if sel else 2)
		var f = FLOORS[i]
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 36), "%d. %s" % [i + 1, f["name"]], HORIZONTAL_ALIGNMENT_LEFT, 300, 26, COL_TEXT if sel else COL_TEXT_DIM)
		draw_string(font, Vector2(r.position.x + 340, r.position.y + 36), "%d guards" % f["enemies"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_DANGER if sel else COL_TEXT_DIM)
	draw_string(font, Vector2(0, 700), "UP/DOWN select  |  ENTER start  |  ESC back", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_TEXT_DIM)

func draw_playing(font):
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(randf_range(-screen_shake, screen_shake), randf_range(-screen_shake, screen_shake))
	draw_set_transform(shake)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	for r in rooms:
		draw_rect(r, COL_FLOOR)
		draw_rect(r, COL_WALL, false, 4)
	for d in doors:
		var dc = COL_DOOR if not d["open"] else COL_ACCENT
		draw_rect(Rect2(d["pos"].x - 20, d["pos"].y - 8, 40, 16), dc)
		if d["stun"] > 0:
			draw_circle(d["pos"], 30, Color(1, 0.8, 0.3, 0.3))
	for p in pickups:
		if not p["taken"]:
			var bob = sin(anim_t * 4.0 + p["pos"].x) * 4.0
			draw_circle(p["pos"] + Vector2(0, bob), 16, Color(1, 0.8, 0.3, 0.3))
			draw_texture_rect_region(WEAPON_ICONS, Rect2(p["pos"].x - 16, p["pos"].y - 16 + bob, 32, 32), Rect2(p["weapon"] * 64, 0, 64, 64), Color.WHITE)
	for e in enemies:
		if not e["alive"]:
			continue
		var ec = COL_DANGER
		if e["type"] == "armored":
			ec = Color("#8a6a3a")
		elif e["type"] == "dog":
			ec = Color("#c08a3a")
		elif e["type"] == "gunner":
			ec = Color("#e63946")
		draw_circle(e["pos"], 22, ec)
		draw_circle(e["pos"], 22, Color(0, 0, 0, 0.3), false, 3)
		if e["alert"] > 0:
			draw_circle(e["pos"], 30, Color(1, 0.2, 0.2, 0.3))
		if e["stun"] > 0:
			draw_circle(e["pos"], 28, Color(1, 0.8, 0.3, 0.4))
		var eye_dir = Vector2(cos(e["angle"]), sin(e["angle"]))
		draw_circle(e["pos"] + eye_dir * 8, 5, Color.WHITE)
		draw_circle(e["pos"] + eye_dir * 8, 2, Color.BLACK)
	if player_alive:
		draw_circle(player_pos, 18, COL_PLAYER)
		draw_circle(player_pos, 18, Color(0, 0, 0, 0.3), false, 3)
		draw_line(player_pos, player_pos + player_aim * 30, COL_ACCENT, 4)
		draw_circle(player_pos + player_aim * 30, 4, COL_ACCENT)
	for b in bullets:
		draw_circle(b["pos"], 5, b["color"])
		draw_line(b["pos"], b["pos"] - b["vel"].normalized() * 14, b["color"], 3)
	for p in particles:
		var a = p["life"] / p["max_life"]
		draw_circle(p["pos"], p["size"] * a, Color(p["color"].r, p["color"].g, p["color"].b, a))
	for f in floaters:
		var a = min(1.0, f["life"])
		draw_string(font, f["pos"] - Vector2(30, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 60, 24, Color(f["color"].r, f["color"].g, f["color"].b, a))
	draw_set_transform(Vector2.ZERO)
	draw_hud(font)
	if hit_flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 0, 0, hit_flash * 0.3))

func draw_hud(font):
	draw_rect(Rect2(0, 0, VIEW_W, 60), Color(0.07, 0.04, 0.12, 0.9))
	draw_rect(Rect2(0, 58, VIEW_W, 3), COL_ACCENT)
	draw_string(font, Vector2(20, 40), floor_name, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_ACCENT)
	draw_string(font, Vector2(340, 40), "TIME %.1f" % floor_time, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_TEXT)
	draw_string(font, Vector2(560, 40), "KILLS %d/%d" % [kills, total_enemies], HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_TEXT)
	if combo > 1:
		var cc = COL_ACCENT if combo_timer > 1.0 else COL_DANGER
		draw_string(font, Vector2(800, 40), "COMBO x%d" % combo, HORIZONTAL_ALIGNMENT_LEFT, 200, 28, cc)
	draw_string(font, Vector2(1040, 40), player_weapon_name, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_PLAYER)
	if player_ammo >= 0:
		draw_string(font, Vector2(1040, 40), "%s %d" % [player_weapon_name, player_ammo], HORIZONTAL_ALIGNMENT_LEFT, 200, 24, COL_PLAYER)
	draw_rect(Rect2(0, VIEW_H - 40, VIEW_W, 40), Color(0.07, 0.04, 0.12, 0.9))
	draw_string(font, Vector2(20, VIEW_H - 12), "WASD move  |  Click shoot  |  SPACE kick door  |  ESC menu", HORIZONTAL_ALIGNMENT_LEFT, 800, 20, COL_TEXT_DIM)

func draw_result(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(FLOOR_PLAN, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.07, 0.04, 0.12, 0.85))
	var panel = Rect2(240, 100, 800, 520)
	draw_rect(panel, COL_PANEL)
	draw_rect(panel, COL_ACCENT, false, 4)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 60), "FLOOR CLEARED", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 48, COL_ACCENT)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 120), floor_name, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 28, COL_TEXT)
	var y = panel.position.y + 190
	draw_string(font, Vector2(panel.position.x + 80, y), "Time:", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT_DIM)
	draw_string(font, Vector2(panel.position.x + 400, y), "%.2f s" % floor_time, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT)
	y += 50
	draw_string(font, Vector2(panel.position.x + 80, y), "Kills:", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT_DIM)
	draw_string(font, Vector2(panel.position.x + 400, y), "%d" % kills, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT)
	y += 50
	draw_string(font, Vector2(panel.position.x + 80, y), "Max Combo:", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT_DIM)
	draw_string(font, Vector2(panel.position.x + 400, y), "x%d" % max_combo, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_ACCENT)
	y += 50
	draw_string(font, Vector2(panel.position.x + 80, y), "Weapons Used:", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_TEXT_DIM)
	draw_string(font, Vector2(panel.position.x + 400, y), "%d" % weapons_used.size(), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, COL_PLAYER)
	y += 60
	draw_string(font, Vector2(panel.position.x, y), "SCORE: %d" % score, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 40, COL_ACCENT)
	draw_string(font, Vector2(panel.position.x, panel.position.y + panel.size.y - 30), "ENTER continue  |  ESC menu", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 22, COL_TEXT_DIM)

func draw_dead(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.1, 0.02, 0.04, 0.9))
	draw_string(font, Vector2(0, 300), "YOU DIED", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, COL_DANGER)
	draw_string(font, Vector2(0, 380), "The guards got you.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_TEXT_DIM)
	draw_string(font, Vector2(0, 480), "ENTER retry  |  ESC menu", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, COL_ACCENT)