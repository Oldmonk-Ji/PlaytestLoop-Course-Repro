extends Node2D

const W = 1280.0
const H = 720.0
const ARENA = Rect2(120, 120, 1040, 480)

const C_BG = Color("#0b0a1f")
const C_PANEL = Color("#1a1230")
const C_PANEL2 = Color("#241a38")
const C_BORDER = Color("#6a4fa0")
const C_ACCENT = Color("#c9b6ff")
const C_GOLD = Color("#ffb03a")
const C_PINK = Color("#ff5a8a")
const C_CYAN = Color("#7af0ff")
const C_TEXT = Color("#e8e0ff")
const C_DIM = Color("#8a7fb0")
const C_HP = Color("#ff4a6a")
const C_GOOD = Color("#7affa0")

const CathedralBackdrop = preload("res://assets/authored/cathedral_backdrop.svg")
const PlayerHero = preload("res://assets/authored/player_hero.svg")
const EnemyWraith = preload("res://assets/authored/enemy_wraith.svg")
const BossIcon = preload("res://assets/authored/boss_icon.svg")
const GunPedestal = preload("res://assets/authored/gun_pedestal.svg")

enum State { TITLE, PLAY, ROOM_CLEAR, INTERSTITIAL, VICTORY, DEATH }

var state: int = State.TITLE
var t: float = 0.0
var rng = RandomNumberGenerator.new()
var scenario: String = ""

# Player
var player_pos: Vector2 = Vector2(640, 360)
var player_vel: Vector2 = Vector2.ZERO
var player_hp: float = 100.0
var player_max_hp: float = 100.0
var player_radius: float = 16.0
var roll_timer: float = 0.0
var roll_cooldown: float = 0.0
var roll_dir: Vector2 = Vector2.RIGHT
var invuln: float = 0.0
var fire_cooldown: float = 0.0
var aim: Vector2 = Vector2.RIGHT

# Run stats
var floor_num: int = 1
var room_num: int = 1
var rooms_in_floor: int = 5
var rooms_cleared: int = 0
var enemies_defeated: int = 0
var run_time: float = 0.0

# Guns
var gun_index: int = 0
var gun_names: Array = ["Railgun", "Scatter", "Orbiter"]
var gun_colors: Array = [Color("#7af0ff"), Color("#ffb03a"), Color("#c9b6ff")]
var gun_ammo: Array = [0, 0, 0]
var gun_max_ammo: Array = [999, 999, 999]

# Enemies
var enemies: Array = []
var bullets: Array = []
var player_bullets: Array = []
var particles: Array = []
var pickups: Array = []
var pedestal: Dictionary = {}
var has_pedestal: bool = false
var room_cleared: bool = false
var exit_open: bool = false
var boss_active: bool = false
var boss_hp: float = 0.0
var boss_max_hp: float = 0.0
var boss_pos: Vector2 = Vector2(640, 240)
var boss_timer: float = 0.0
var boss_phase: int = 0
var interstitial_timer: float = 0.0
var screen_shake: float = 0.0
var flash: float = 0.0
var message: String = ""
var message_timer: float = 0.0

var mouse_pos: Vector2 = Vector2(640, 360)
var keys: Dictionary = {}

func _ready() -> void:
	rng.randomize()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_setup_scenario()

func _setup_scenario() -> void:
	if scenario == "combat":
		state = State.PLAY
		floor_num = 1
		room_num = 2
		rooms_in_floor = 5
		_start_room()
	elif scenario == "boss":
		state = State.PLAY
		floor_num = 1
		room_num = 5
		rooms_in_floor = 5
		_start_boss_room()
	elif scenario == "room_clear":
		state = State.PLAY
		floor_num = 1
		room_num = 3
		rooms_in_floor = 5
		_start_room()
		for e in enemies:
			e["hp"] = 0.0
		enemies.clear()
		room_cleared = true
		exit_open = true
		_spawn_pedestal()
	elif scenario == "victory":
		state = State.VICTORY
		rooms_cleared = 15
		enemies_defeated = 42
		run_time = 312.0
	elif scenario == "death":
		state = State.DEATH
		rooms_cleared = 7
		enemies_defeated = 23
		run_time = 148.0
	else:
		state = State.TITLE

func _start_run() -> void:
	floor_num = 1
	room_num = 1
	rooms_in_floor = 5
	rooms_cleared = 0
	enemies_defeated = 0
	run_time = 0.0
	player_hp = 100.0
	player_max_hp = 100.0
	gun_index = 0
	player_pos = Vector2(640, 360)
	state = State.PLAY
	_start_room()

func _start_room() -> void:
	enemies.clear()
	bullets.clear()
	player_bullets.clear()
	particles.clear()
	pickups.clear()
	has_pedestal = false
	pedestal = {}
	room_cleared = false
	exit_open = false
	boss_active = false
	player_pos = Vector2(640, 360)
	roll_timer = 0.0
	roll_cooldown = 0.0
	invuln = 0.0
	var count = 2 + floor_num + rng.randi_range(0, 2)
	for i in range(count):
		_spawn_enemy()
	message = "Room %d / %d" % [room_num, rooms_in_floor]
	message_timer = 1.5

func _start_boss_room() -> void:
	enemies.clear()
	bullets.clear()
	player_bullets.clear()
	particles.clear()
	pickups.clear()
	has_pedestal = false
	room_cleared = false
	exit_open = false
	boss_active = true
	boss_max_hp = 200.0 + floor_num * 100.0
	boss_hp = boss_max_hp
	boss_pos = Vector2(640, 240)
	boss_timer = 0.0
	boss_phase = 0
	player_pos = Vector2(640, 500)
	message = "BOSS: The Hollow Choir"
	message_timer = 2.0

func _spawn_enemy() -> void:
	var pos = Vector2.ZERO
	var tries = 0
	while tries < 20:
		pos = Vector2(rng.randf_range(ARENA.position.x + 60, ARENA.end.x - 60),
			rng.randf_range(ARENA.position.y + 60, ARENA.end.y - 60))
		if pos.distance_to(player_pos) > 180:
			break
		tries += 1
	var e = {
		"pos": pos,
		"hp": 20.0 + floor_num * 8.0,
		"max_hp": 20.0 + floor_num * 8.0,
		"radius": 18.0,
		"fire_timer": rng.randf_range(0.5, 1.5),
		"fire_rate": max(0.6, 1.6 - floor_num * 0.15),
		"move_timer": 0.0,
		"move_dir": Vector2.ZERO,
		"hit_flash": 0.0,
		"kind": rng.randi_range(0, 2)
	}
	enemies.append(e)

func _spawn_pedestal() -> void:
	has_pedestal = true
	var new_gun = rng.randi_range(0, 2)
	if new_gun == gun_index:
		new_gun = (new_gun + 1) % 3
	pedestal = {
		"pos": Vector2(640, 360),
		"gun": new_gun,
		"taken": false
	}

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if flash > 0:
		flash -= delta * 3.0
	if screen_shake > 0:
		screen_shake -= delta * 30.0
	match state:
		State.TITLE:
			pass
		State.PLAY:
			_update_play(delta)
		State.ROOM_CLEAR:
			_update_room_clear(delta)
		State.INTERSTITIAL:
			interstitial_timer -= delta
			if interstitial_timer <= 0:
				_next_floor()
		State.VICTORY, State.DEATH:
			pass
	queue_redraw()

func _update_play(delta: float) -> void:
	run_time += delta
	# Player movement
	var move = Vector2.ZERO
	if keys.get("W", false): move.y -= 1
	if keys.get("S", false): move.y += 1
	if keys.get("A", false): move.x -= 1
	if keys.get("D", false): move.x += 1
	if move.length() > 0:
		move = move.normalized()
	aim = (mouse_pos - player_pos).normalized()
	if aim.length() < 0.1:
		aim = Vector2.RIGHT

	if roll_timer > 0:
		roll_timer -= delta
		player_pos += roll_dir * 520.0 * delta
		invuln = max(invuln, 0.05)
	else:
		player_pos += move * 260.0 * delta
	if roll_cooldown > 0:
		roll_cooldown -= delta
	if invuln > 0:
		invuln -= delta
	player_pos.x = clamp(player_pos.x, ARENA.position.x + player_radius, ARENA.end.x - player_radius)
	player_pos.y = clamp(player_pos.y, ARENA.position.y + player_radius, ARENA.end.y - player_radius)

	# Fire
	if fire_cooldown > 0:
		fire_cooldown -= delta
	if keys.get("FIRE", false) and fire_cooldown <= 0:
		_fire_gun()

	# Enemies
	for e in enemies:
		e["fire_timer"] -= delta
		e["hit_flash"] = max(0.0, e["hit_flash"] - delta * 4.0)
		e["move_timer"] -= delta
		if e["move_timer"] <= 0:
			e["move_timer"] = rng.randf_range(0.8, 1.6)
			e["move_dir"] = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		e["pos"] += e["move_dir"] * 60.0 * delta
		e["pos"].x = clamp(e["pos"].x, ARENA.position.x + 30, ARENA.end.x - 30)
		e["pos"].y = clamp(e["pos"].y, ARENA.position.y + 30, ARENA.end.y - 30)
		if e["fire_timer"] <= 0:
			e["fire_timer"] = e["fire_rate"]
			_enemy_fire(e)

	# Boss
	if boss_active:
		_update_boss(delta)

	# Bullets
	for b in bullets:
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
	bullets = bullets.filter(func(b): return b["life"] > 0 and ARENA.grow(20).has_point(b["pos"]))

	for b in player_bullets:
		b["pos"] += b["vel"] * delta
		b["life"] -= delta
		if b.get("bounce", false):
			if b["pos"].x < ARENA.position.x or b["pos"].x > ARENA.end.x:
				b["vel"].x = -b["vel"].x
			if b["pos"].y < ARENA.position.y or b["pos"].y > ARENA.end.y:
				b["vel"].y = -b["vel"].y
	player_bullets = player_bullets.filter(func(b): return b["life"] > 0)

	# Player bullet hits
	for b in player_bullets:
		for e in enemies:
			if b["pos"].distance_to(e["pos"]) < e["radius"] + 6:
				e["hp"] -= b["damage"]
				e["hit_flash"] = 1.0
				b["life"] = 0
				_spawn_particles(b["pos"], C_CYAN, 4)
				break
		if boss_active and b["life"] > 0:
			if b["pos"].distance_to(boss_pos) < 50:
				boss_hp -= b["damage"]
				b["life"] = 0
				_spawn_particles(b["pos"], C_GOLD, 5)
				screen_shake = 4.0

	# Remove dead enemies
	var alive = []
	for e in enemies:
		if e["hp"] <= 0:
			enemies_defeated += 1
			_spawn_particles(e["pos"], C_PINK, 12)
			if rng.randf() < 0.3:
				pickups.append({"pos": e["pos"], "kind": "hp", "life": 8.0})
		else:
			alive.append(e)
	enemies = alive

	# Player bullet collision with player
	for b in bullets:
		if b["pos"].distance_to(player_pos) < player_radius + b["radius"]:
			if invuln <= 0:
				player_hp -= b["damage"]
				invuln = 0.8
				screen_shake = 8.0
				flash = 0.6
				_spawn_particles(player_pos, C_HP, 10)
				b["life"] = 0
			else:
				b["life"] = 0

	# Pickups
	for p in pickups:
		p["life"] -= delta
		if p["pos"].distance_to(player_pos) < 30:
			if p["kind"] == "hp":
				player_hp = min(player_max_hp, player_hp + 15)
				message = "+15 HP"
				message_timer = 0.8
			p["life"] = 0
	pickups = pickups.filter(func(p): return p["life"] > 0)

	# Pedestal
	if has_pedestal and not pedestal["taken"]:
		if pedestal["pos"].distance_to(player_pos) < 40:
			gun_index = pedestal["gun"]
			pedestal["taken"] = true
			message = "Picked up " + gun_names[gun_index]
			message_timer = 1.5
			_spawn_particles(pedestal["pos"], C_GOLD, 15)

	# Particles
	for p in particles:
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.94
		p["life"] -= delta
	particles = particles.filter(func(p): return p["life"] > 0)

	# Room clear check
	if enemies.is_empty() and not boss_active and not room_cleared:
		room_cleared = true
		exit_open = true
		rooms_cleared += 1
		_spawn_pedestal()
		message = "Room Cleared!"
		message_timer = 2.0

	if boss_active and boss_hp <= 0:
		boss_active = false
		rooms_cleared += 1
		enemies_defeated += 1
		_spawn_particles(boss_pos, C_GOLD, 40)
		screen_shake = 20.0
		message = "BOSS DEFEATED!"
		message_timer = 2.5
		if floor_num >= 3:
			state = State.VICTORY
		else:
			state = State.INTERSTITIAL
			interstitial_timer = 3.0

	if player_hp <= 0:
		state = State.DEATH

func _update_boss(delta: float) -> void:
	boss_timer -= delta
	var hp_ratio = boss_hp / boss_max_hp
	if hp_ratio < 0.5 and boss_phase == 0:
		boss_phase = 1
		message = "The Choir rises..."
		message_timer = 1.5
	if hp_ratio < 0.25 and boss_phase == 1:
		boss_phase = 2
		message = "Final Hymn!"
		message_timer = 1.5
	# Boss movement
	boss_pos.x = 640 + sin(t * 0.8) * 300
	boss_pos.y = 240 + sin(t * 1.3) * 60
	if boss_timer <= 0:
		boss_timer = max(0.5, 1.4 - boss_phase * 0.3)
		_boss_fire()

func _boss_fire() -> void:
	var count = 12 + boss_phase * 6
	var base_angle = t * 0.5
	for i in range(count):
		var a = base_angle + (TAU / count) * i
		var speed = 140.0 + boss_phase * 30.0
		bullets.append({
			"pos": boss_pos,
			"vel": Vector2(cos(a), sin(a)) * speed,
			"radius": 7.0,
			"damage": 12.0,
			"life": 6.0,
			"color": C_GOLD if boss_phase == 0 else (C_PINK if boss_phase == 1 else C_CYAN)
		})
	if boss_phase >= 1:
		var aim_a = (player_pos - boss_pos).angle()
		for i in range(3):
			var a = aim_a + (i - 1) * 0.2
			bullets.append({
				"pos": boss_pos,
				"vel": Vector2(cos(a), sin(a)) * 260.0,
				"radius": 6.0,
				"damage": 15.0,
				"life": 4.0,
				"color": C_PINK
			})

func _enemy_fire(e: Dictionary) -> void:
	var to_player = (player_pos - e["pos"]).angle()
	var kind = e["kind"]
	if kind == 0:
		for i in range(3):
			var a = to_player + (i - 1) * 0.25
			bullets.append({
				"pos": e["pos"],
				"vel": Vector2(cos(a), sin(a)) * 180.0,
				"radius": 6.0,
				"damage": 10.0,
				"life": 5.0,
				"color": C_PINK
			})
	elif kind == 1:
		for i in range(8):
			var a = (TAU / 8) * i + t
			bullets.append({
				"pos": e["pos"],
				"vel": Vector2(cos(a), sin(a)) * 130.0,
				"radius": 5.0,
				"damage": 8.0,
				"life": 5.0,
				"color": C_GOLD
			})
	else:
		bullets.append({
			"pos": e["pos"],
			"vel": Vector2(cos(to_player), sin(to_player)) * 240.0,
			"radius": 8.0,
			"damage": 14.0,
			"life": 4.0,
			"color": C_CYAN
		})

func _fire_gun() -> void:
	match gun_index:
		0: # Railgun
			fire_cooldown = 0.18
			player_bullets.append({
				"pos": player_pos + aim * 20,
				"vel": aim * 900.0,
				"damage": 12.0,
				"life": 1.5,
				"radius": 5.0,
				"color": C_CYAN
			})
			screen_shake = 2.0
		1: # Scatter
			fire_cooldown = 0.35
			for i in range(5):
				var a = aim.angle() + (i - 2) * 0.15
				player_bullets.append({
					"pos": player_pos + aim * 20,
					"vel": Vector2(cos(a), sin(a)) * 700.0,
					"damage": 6.0,
					"life": 0.8,
					"radius": 4.0,
					"color": C_GOLD
				})
			screen_shake = 3.0
		2: # Orbiter
			fire_cooldown = 0.25
			player_bullets.append({
				"pos": player_pos + aim * 20,
				"vel": aim * 500.0,
				"damage": 8.0,
				"life": 3.0,
				"radius": 8.0,
				"color": C_ACCENT,
				"bounce": true
			})

func _spawn_particles(pos: Vector2, color: Color, count: int) -> void:
	for i in range(count):
		var a = rng.randf() * TAU
		var s = rng.randf_range(80, 260)
		particles.append({
			"pos": pos,
			"vel": Vector2(cos(a), sin(a)) * s,
			"life": rng.randf_range(0.3, 0.7),
			"max_life": 0.7,
			"color": color,
			"size": rng.randf_range(3, 7)
		})

func _update_room_clear(delta: float) -> void:
	pass

func _next_floor() -> void:
	floor_num += 1
	room_num = 1
	rooms_in_floor = 5 + rng.randi_range(0, 2)
	player_hp = min(player_max_hp, player_hp + 30)
	state = State.PLAY
	_start_room()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		var key_name = ""
		match k.keycode:
			KEY_W: key_name = "W"
			KEY_A: key_name = "A"
			KEY_S: key_name = "S"
			KEY_D: key_name = "D"
			KEY_SPACE: key_name = "SPACE"
			KEY_ENTER: key_name = "ENTER"
			KEY_ESCAPE: key_name = "ESCAPE"
		if key_name != "":
			if k.pressed and not k.echo:
				keys[key_name] = true
				_on_key_press(key_name)
			elif not k.pressed:
				keys[key_name] = false
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		mouse_pos = mb.position
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				keys["FIRE"] = true
				_on_click(mb.position)
			else:
				keys["FIRE"] = false
	elif event is InputEventMouseMotion:
		mouse_pos = (event as InputEventMouseMotion).position

func _on_key_press(key_name: String) -> void:
	if state == State.TITLE:
		if key_name == "ENTER" or key_name == "SPACE":
			_start_run()
	elif state == State.PLAY:
		if key_name == "SPACE" and roll_cooldown <= 0 and roll_timer <= 0:
			var move = Vector2.ZERO
			if keys.get("W", false): move.y -= 1
			if keys.get("S", false): move.y += 1
			if keys.get("A", false): move.x -= 1
			if keys.get("D", false): move.x += 1
			if move.length() > 0:
				roll_dir = move.normalized()
			else:
				roll_dir = aim
			roll_timer = 0.22
			roll_cooldown = 0.7
			invuln = 0.3
			_spawn_particles(player_pos, C_CYAN, 8)
	elif state == State.VICTORY or state == State.DEATH:
		if key_name == "ENTER" or key_name == "SPACE":
			state = State.TITLE

func _on_click(pos: Vector2) -> void:
	if state == State.TITLE:
		if Rect2(490, 440, 300, 70).has_point(pos):
			_start_run()
	elif state == State.VICTORY or state == State.DEATH:
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = State.TITLE

func _draw() -> void:
	var font = ThemeDB.fallback_font
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-screen_shake, screen_shake), rng.randf_range(-screen_shake, screen_shake))
	draw_set_transform(shake, 0, Vector2.ONE)

	match state:
		State.TITLE:
			_draw_title(font)
		State.PLAY:
			_draw_play(font)
		State.INTERSTITIAL:
			_draw_play(font)
			_draw_interstitial(font)
		State.VICTORY:
			_draw_result(font, true)
		State.DEATH:
			_draw_result(font, false)

	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if flash > 0:
		draw_rect(Rect2(0, 0, W, H), Color(1, 0.2, 0.3, flash * 0.4))

func _draw_title(font: Font) -> void:
	draw_texture_rect(CathedralBackdrop, Rect2(0, 0, W, H), false)
	# Title panel
	draw_rect(Rect2(340, 120, 600, 280), Color(0.1, 0.06, 0.18, 0.85))
	draw_rect(Rect2(340, 120, 600, 280), C_BORDER, false, 4)
	draw_string(font, Vector2(640, 200), "BULLET", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, C_GOLD)
	draw_string(font, Vector2(640, 270), "CATHEDRAL", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, C_ACCENT)
	draw_string(font, Vector2(640, 330), "Descend. Dodge. Survive.", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_DIM)
	# Hero illustration
	draw_texture_rect(PlayerHero, Rect2(560, 360, 160, 160), false)
	# Start button
	var btn = Rect2(490, 540, 300, 70)
	draw_rect(btn, C_PANEL2)
	draw_rect(btn, C_GOLD, false, 4)
	draw_string(font, Vector2(640, 585), "BEGIN DESCENT", HORIZONTAL_ALIGNMENT_CENTER, 300, 30, C_GOLD)
	draw_string(font, Vector2(640, 660), "WASD move  •  Mouse aim  •  Click fire  •  Space roll", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, C_DIM)

func _draw_play(font: Font) -> void:
	draw_texture_rect(CathedralBackdrop, Rect2(0, 0, W, H), false)
	# Arena floor
	draw_rect(ARENA, Color(0.08, 0.05, 0.14, 0.9))
	draw_rect(ARENA, C_BORDER, false, 4)
	# Floor tiles
	for i in range(1, 8):
		var x = ARENA.position.x + (ARENA.size.x / 8) * i
		draw_line(Vector2(x, ARENA.position.y), Vector2(x, ARENA.end.y), Color(0.3, 0.2, 0.5, 0.15), 2)
	for i in range(1, 5):
		var y = ARENA.position.y + (ARENA.size.y / 5) * i
		draw_line(Vector2(ARENA.position.x, y), Vector2(ARENA.end.x, y), Color(0.3, 0.2, 0.5, 0.15), 2)

	# Pedestal
	if has_pedestal and not pedestal["taken"]:
		draw_texture_rect(GunPedestal, Rect2(pedestal["pos"] - Vector2(48, 48), Vector2(96, 96)), false)
		draw_string(font, pedestal["pos"] + Vector2(-80, -60), gun_names[pedestal["gun"]], HORIZONTAL_ALIGNMENT_CENTER, 160, 22, C_GOLD)

	# Pickups
	for p in pickups:
		var pulse = 1.0 + sin(t * 6) * 0.15
		draw_circle(p["pos"], 14 * pulse, C_GOOD)
		draw_circle(p["pos"], 8, Color.WHITE)
		draw_string(font, p["pos"] + Vector2(-10, 8), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, C_PANEL)

	# Enemies
	for e in enemies:
		var tint = Color.WHITE
		if e["hit_flash"] > 0:
			tint = Color(2, 2, 2)
		draw_texture_rect(EnemyWraith, Rect2(e["pos"] - Vector2(28, 28), Vector2(56, 56)), false, tint)
		# HP bar
		var hp_ratio = e["hp"] / e["max_hp"]
		draw_rect(Rect2(e["pos"].x - 20, e["pos"].y - 36, 40, 5), Color(0.2, 0.1, 0.2))
		draw_rect(Rect2(e["pos"].x - 20, e["pos"].y - 36, 40 * hp_ratio, 5), C_PINK)

	# Boss
	if boss_active:
		draw_texture_rect(BossIcon, Rect2(boss_pos - Vector2(70, 70), Vector2(140, 140)), false)
		# Boss HP bar
		var hp_ratio = boss_hp / boss_max_hp
		draw_rect(Rect2(240, 60, 800, 24), Color(0.1, 0.05, 0.15))
		draw_rect(Rect2(240, 60, 800 * hp_ratio, 24), C_GOLD)
		draw_rect(Rect2(240, 60, 800, 24), C_BORDER, false, 3)
		draw_string(font, Vector2(640, 52), "THE HOLLOW CHOIR", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, C_GOLD)

	# Bullets
	for b in bullets:
		draw_circle(b["pos"], b["radius"] + 3, Color(b["color"], 0.3))
		draw_circle(b["pos"], b["radius"], b["color"])
		draw_circle(b["pos"], b["radius"] * 0.5, Color.WHITE)

	# Player bullets
	for b in player_bullets:
		draw_circle(b["pos"], b["radius"] + 2, Color(b["color"], 0.4))
		draw_circle(b["pos"], b["radius"], b["color"])

	# Particles
	for p in particles:
		var alpha = p["life"] / p["max_life"]
		draw_circle(p["pos"], p["size"] * alpha, Color(p["color"], alpha))

	# Player
	var player_tint = Color.WHITE
	if invuln > 0 and int(t * 20) % 2 == 0:
		player_tint = Color(1, 1, 1, 0.4)
	draw_texture_rect(PlayerHero, Rect2(player_pos - Vector2(32, 32), Vector2(64, 64)), false, player_tint)
	# Aim indicator
	draw_line(player_pos, player_pos + aim * 40, Color(C_CYAN, 0.6), 3)

	# Exit indicator
	if exit_open:
		var pulse = 0.5 + sin(t * 4) * 0.3
		draw_rect(Rect2(ARENA.end.x - 60, ARENA.position.y + ARENA.size.y / 2 - 40, 50, 80), Color(C_GOLD, pulse))
		draw_rect(Rect2(ARENA.end.x - 60, ARENA.position.y + ARENA.size.y / 2 - 40, 50, 80), C_GOLD, false, 3)
		draw_string(font, Vector2(ARENA.end.x - 35, ARENA.position.y + ARENA.size.y / 2 + 8), ">", HORIZONTAL_ALIGNMENT_CENTER, 50, 32, C_PANEL)

	# HUD
	_draw_hud(font)

	# Message
	if message_timer > 0:
		var alpha = min(1.0, message_timer)
		draw_string(font, Vector2(640, 400), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 36, Color(C_GOLD, alpha))

func _draw_hud(font: Font) -> void:
	# Top bar
	draw_rect(Rect2(0, 0, W, 44), Color(0.08, 0.05, 0.14, 0.9))
	draw_line(Vector2(0, 44), Vector2(W, 44), C_BORDER, 3)
	# HP bar
	draw_rect(Rect2(20, 10, 240, 24), Color(0.15, 0.05, 0.1))
	var hp_ratio = player_hp / player_max_hp
	draw_rect(Rect2(20, 10, 240 * hp_ratio, 24), C_HP)
	draw_rect(Rect2(20, 10, 240, 24), C_BORDER, false, 2)
	draw_string(font, Vector2(140, 30), "%d / %d" % [int(player_hp), int(player_max_hp)], HORIZONTAL_ALIGNMENT_CENTER, 240, 20, C_TEXT)
	# Gun
	draw_string(font, Vector2(300, 30), "GUN: " + gun_names[gun_index], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, gun_colors[gun_index])
	# Floor/Room
	draw_string(font, Vector2(560, 30), "FLOOR %d  •  ROOM %d/%d" % [floor_num, room_num, rooms_in_floor], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_ACCENT)
	# Stats
	draw_string(font, Vector2(900, 30), "Kills: %d" % enemies_defeated, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, C_DIM)
	# Roll cooldown
	var roll_ratio = 1.0 - clamp(roll_cooldown / 0.7, 0.0, 1.0)
	draw_rect(Rect2(1080, 10, 180, 24), Color(0.1, 0.05, 0.15))
	draw_rect(Rect2(1080, 10, 180 * roll_ratio, 24), C_CYAN if roll_ratio >= 1.0 else C_DIM)
	draw_rect(Rect2(1080, 10, 180, 24), C_BORDER, false, 2)
	draw_string(font, Vector2(1170, 30), "ROLL", HORIZONTAL_ALIGNMENT_CENTER, 180, 18, C_TEXT)

func _draw_interstitial(font: Font) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.1, 0.85))
	draw_rect(Rect2(340, 200, 600, 320), C_PANEL)
	draw_rect(Rect2(340, 200, 600, 320), C_GOLD, false, 4)
	draw_string(font, Vector2(640, 270), "FLOOR %d CLEARED" % floor_num, HORIZONTAL_ALIGNMENT_CENTER, 600, 44, C_GOLD)
	draw_string(font, Vector2(640, 340), "Rooms: %d" % rooms_cleared, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, C_TEXT)
	draw_string(font, Vector2(640, 380), "Enemies: %d" % enemies_defeated, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, C_TEXT)
	draw_string(font, Vector2(640, 420), "Time: %.1fs" % run_time, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, C_TEXT)
	draw_string(font, Vector2(640, 490), "Descending...", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_DIM)

func _draw_result(font: Font, win: bool) -> void:
	draw_texture_rect(CathedralBackdrop, Rect2(0, 0, W, H), false)
	draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.1, 0.7))
	draw_rect(Rect2(340, 140, 600, 420), C_PANEL)
	draw_rect(Rect2(340, 140, 600, 420), C_GOLD if win else C_PINK, false, 4)
	if win:
		draw_texture_rect(BossIcon, Rect2(560, 160, 160, 160), false)
		draw_string(font, Vector2(640, 360), "VICTORY", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, C_GOLD)
		draw_string(font, Vector2(640, 400), "The cathedral falls silent.", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, C_ACCENT)
	else:
		draw_texture_rect(EnemyWraith, Rect2(560, 160, 160, 160), false)
		draw_string(font, Vector2(640, 360), "YOU FELL", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, C_PINK)
		draw_string(font, Vector2(640, 400), "The cathedral claims another.", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, C_DIM)
	draw_string(font, Vector2(640, 450), "Rooms Cleared: %d" % rooms_cleared, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_TEXT)
	draw_string(font, Vector2(640, 485), "Enemies Defeated: %d" % enemies_defeated, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_TEXT)
	draw_string(font, Vector2(640, 520), "Time: %.1fs" % run_time, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, C_TEXT)
	var btn = Rect2(490, 580, 300, 60)
	draw_rect(btn, C_PANEL2)
	draw_rect(btn, C_GOLD if win else C_PINK, false, 3)
	draw_string(font, Vector2(640, 618), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 26, C_GOLD if win else C_PINK)
