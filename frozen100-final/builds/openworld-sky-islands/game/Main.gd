extends Node2D

const HERO_TEX = preload("res://assets/authored/glider_hero.svg")
const CRYSTAL_TEX = preload("res://assets/authored/wind_crystal.svg")
const BOSS_TEX = preload("res://assets/authored/boss_guardian.svg")
const SKY_TEX = preload("res://assets/authored/sky_backdrop.svg")

const VIEW = Vector2(1280, 720)
const GRAVITY = 1400.0
const GLIDE_GRAVITY = 260.0
const MOVE_SPEED = 320.0
const JUMP_VEL = -560.0
const MAX_STAMINA = 100.0
const STAMINA_DRAIN = 22.0
const STAMINA_REGEN = 60.0

enum State { TITLE, HUB, DUNGEON, BOSS, RESULT }

var state: int = State.TITLE
var t: float = 0.0
var font: Font

# Player
var player_pos: Vector2 = Vector2(640, 400)
var player_vel: Vector2 = Vector2.ZERO
var on_ground: bool = false
var gliding: bool = false
var stamina: float = MAX_STAMINA
var facing: float = 1.0
var crystals: int = 0
var has_dash: bool = false
var has_double: bool = false
var has_updraft: bool = false
var dash_cd: float = 0.0
var jumps_left: int = 1
var invuln: float = 0.0

# World
var platforms: Array = []
var crystals_list: Array = []
var hazards: Array = []
var wind_currents: Array = []
var enemies: Array = []
var boss: Dictionary = {}
var boss_hp: float = 100.0
var boss_max_hp: float = 100.0
var boss_timer: float = 0.0
var boss_attack_cd: float = 0.0
var projectiles: Array = []
var particles: Array = []
var message: String = ""
var message_timer: float = 0.0
var result_win: bool = false
var result_text: String = ""
var camera_shake: float = 0.0
var scenario: String = ""

func _ready() -> void:
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "dungeon":
		start_dungeon()
	elif scenario == "boss":
		start_boss()
	elif scenario == "hub":
		start_hub()
	else:
		state = State.TITLE

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state != State.TITLE:
				state = State.TITLE
		elif event.keycode == KEY_ENTER:
			if state == State.TITLE:
				start_hub()
			elif state == State.RESULT:
				start_hub()

func _handle_click(pos: Vector2) -> void:
	if state == State.TITLE:
		if Rect2(540, 430, 200, 90).has_point(pos):
			start_hub()
	elif state == State.RESULT:
		if Rect2(540, 500, 200, 70).has_point(pos):
			start_hub()
	elif state == State.HUB:
		# Click islands to travel
		if Rect2(880, 380, 240, 160).has_point(pos):
			start_dungeon()
		elif Rect2(120, 440, 240, 160).has_point(pos):
			start_boss()

func start_hub() -> void:
	state = State.HUB
	player_pos = Vector2(640, 480)
	player_vel = Vector2.ZERO
	stamina = MAX_STAMINA
	on_ground = true
	gliding = false
	jumps_left = 1
	platforms = [
		Rect2(480, 560, 320, 40),
		Rect2(200, 620, 200, 30),
		Rect2(880, 620, 200, 30),
	]
	crystals_list = [
		{"pos": Vector2(300, 580), "got": false},
		{"pos": Vector2(980, 580), "got": false},
	]
	hazards = []
	wind_currents = [{"pos": Vector2(640, 300), "w": 120, "h": 200}]
	enemies = []
	message = "Glide to the islands! Click a distant isle to travel."
	message_timer = 4.0

func start_dungeon() -> void:
	state = State.DUNGEON
	player_pos = Vector2(120, 500)
	player_vel = Vector2.ZERO
	stamina = MAX_STAMINA
	on_ground = true
	gliding = false
	jumps_left = 1
	platforms = [
		Rect2(60, 560, 200, 40),
		Rect2(340, 480, 160, 30),
		Rect2(560, 400, 160, 30),
		Rect2(780, 320, 160, 30),
		Rect2(1000, 240, 220, 40),
	]
	crystals_list = [
		{"pos": Vector2(420, 440), "got": false},
		{"pos": Vector2(640, 360), "got": false},
		{"pos": Vector2(860, 280), "got": false},
		{"pos": Vector2(1100, 200), "got": false},
	]
	hazards = [
		{"pos": Vector2(500, 540), "w": 60, "h": 20, "type": "spike"},
		{"pos": Vector2(720, 460), "w": 60, "h": 20, "type": "spike"},
	]
	wind_currents = [{"pos": Vector2(280, 300), "w": 100, "h": 200}]
	enemies = [
		{"pos": Vector2(600, 360), "hp": 2, "alive": true, "timer": 0.0},
	]
	message = "Dungeon: collect all wind crystals!"
	message_timer = 4.0

func start_boss() -> void:
	state = State.BOSS
	player_pos = Vector2(200, 500)
	player_vel = Vector2.ZERO
	stamina = MAX_STAMINA
	on_ground = true
	gliding = false
	jumps_left = 1
	platforms = [
		Rect2(60, 560, 300, 40),
		Rect2(920, 560, 300, 40),
		Rect2(560, 400, 160, 30),
	]
	crystals_list = []
	hazards = []
	wind_currents = []
	enemies = []
	boss = {"pos": Vector2(640, 300), "phase": 0, "timer": 0.0}
	boss_hp = 100.0
	boss_max_hp = 100.0
	boss_attack_cd = 1.5
	projectiles = []
	message = "Boss Guardian! Dodge its blasts and strike back!"
	message_timer = 4.0

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if invuln > 0:
		invuln -= delta
	if dash_cd > 0:
		dash_cd -= delta
	if state == State.HUB or state == State.DUNGEON or state == State.BOSS:
		_update_play(delta)
	_update_particles(delta)
	queue_redraw()

func _update_play(delta: float) -> void:
	var move = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	if move != 0:
		facing = move
	player_vel.x = move * MOVE_SPEED

	var jump_pressed = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var jump_just = Input.is_action_just_pressed("ui_accept") or Input.is_key_pressed(KEY_SPACE)

	# Jump / glide
	if jump_pressed and on_ground:
		player_vel.y = JUMP_VEL
		on_ground = false
		jumps_left = 1 if has_double else 0
	elif jump_pressed and not on_ground and jumps_left > 0 and not gliding:
		player_vel.y = JUMP_VEL * 0.85
		jumps_left -= 1
		_spawn_particles(player_pos, Color(0.9, 0.95, 1.0), 8)

	# Glide
	if jump_pressed and not on_ground and player_vel.y > -100 and stamina > 0:
		gliding = true
	else:
		gliding = false

	if gliding:
		player_vel.y += GLIDE_GRAVITY * delta
		stamina -= STAMINA_DRAIN * delta
		if stamina <= 0:
			stamina = 0
			gliding = false
	else:
		player_vel.y += GRAVITY * delta

	# Dash
	if Input.is_key_pressed(KEY_SHIFT) and has_dash and dash_cd <= 0:
		player_vel.x = facing * 900.0
		dash_cd = 0.8
		_spawn_particles(player_pos, Color(1.0, 0.8, 0.4), 12)

	# Wind currents
	for wc in wind_currents:
		var r = Rect2(wc.pos.x - wc.w * 0.5, wc.pos.y - wc.h * 0.5, wc.w, wc.h)
		if r.has_point(player_pos):
			player_vel.y -= 900.0 * delta
			stamina = min(MAX_STAMINA, stamina + 30.0 * delta)

	player_pos += player_vel * delta

	# Platform collision
	on_ground = false
	for p in platforms:
		if player_pos.x > p.position.x - 20 and player_pos.x < p.position.x + p.size.x + 20:
			if player_vel.y >= 0 and player_pos.y >= p.position.y - 10 and player_pos.y <= p.position.y + 30:
				player_pos.y = p.position.y - 10
				player_vel.y = 0
				on_ground = true
				stamina = min(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
				jumps_left = 1 if has_double else 0

	# Bounds
	player_pos.x = clamp(player_pos.x, 30, VIEW.x - 30)
	if player_pos.y > VIEW.y + 100:
		_respawn()

	# Crystals
	for c in crystals_list:
		if not c.got and player_pos.distance_to(c.pos) < 40:
			c.got = true
			crystals += 1
			_spawn_particles(c.pos, Color(0.5, 0.95, 1.0), 16)
			message = "Wind Crystal collected! (%d)" % crystals
			message_timer = 2.0
			if state == State.DUNGEON:
				var all_got = true
				for cc in crystals_list:
					if not cc.got:
						all_got = false
				if all_got:
					_finish(true, "Dungeon Cleared! +5 Crystals")
					crystals += 5

	# Hazards
	for h in hazards:
		var hr = Rect2(h.pos.x - h.w * 0.5, h.pos.y - h.h * 0.5, h.w, h.h)
		if hr.has_point(player_pos) and invuln <= 0:
			_hurt()

	# Enemies
	for e in enemies:
		if not e.alive:
			continue
		e.timer += delta
		var ep = e.pos + Vector2(sin(e.timer * 2.0) * 60, 0)
		if player_pos.distance_to(ep) < 40 and invuln <= 0:
			_hurt()
		if player_pos.distance_to(ep) < 50 and player_vel.y > 200:
			e.hp -= 1
			player_vel.y = -400
			_spawn_particles(ep, Color(1.0, 0.5, 0.3), 10)
			if e.hp <= 0:
				e.alive = false
				crystals += 2
				message = "Enemy defeated! +2 Crystals"
				message_timer = 2.0

	# Boss
	if state == State.BOSS:
		_update_boss(delta)

	# Projectiles
	for pr in projectiles:
		pr.pos += pr.vel * delta
		if player_pos.distance_to(pr.pos) < 30 and invuln <= 0:
			_hurt()
			pr.dead = true
	projectiles = projectiles.filter(func(p): return not p.get("dead", false) and p.pos.x > -50 and p.pos.x < VIEW.x + 50 and p.pos.y > -50 and p.pos.y < VIEW.y + 50)

func _update_boss(delta: float) -> void:
	boss.timer += delta
	boss.pos.x = 640 + sin(boss.timer * 0.8) * 300
	boss.pos.y = 280 + sin(boss.timer * 1.3) * 60
	boss_attack_cd -= delta
	if boss_attack_cd <= 0:
		boss_attack_cd = 1.2
		var dir = (player_pos - boss.pos).normalized()
		projectiles.append({"pos": boss.pos, "vel": dir * 320.0})
		projectiles.append({"pos": boss.pos, "vel": dir.rotated(0.3) * 320.0})
		projectiles.append({"pos": boss.pos, "vel": dir.rotated(-0.3) * 320.0})
	# Player attacks boss by jumping on it
	if player_pos.distance_to(boss.pos) < 70 and player_vel.y > 100:
		boss_hp -= 12
		player_vel.y = -500
		_spawn_particles(boss.pos, Color(1.0, 0.6, 0.3), 20)
		camera_shake = 0.3
		if boss_hp <= 0:
			_finish(true, "Boss Defeated! New region unlocked!")

func _hurt() -> void:
	invuln = 1.2
	camera_shake = 0.4
	player_vel = Vector2(-facing * 300, -300)
	_spawn_particles(player_pos, Color(1.0, 0.3, 0.3), 12)
	if state == State.BOSS:
		_finish(false, "The Guardian overwhelmed you...")

func _respawn() -> void:
	player_pos = Vector2(640, 400)
	player_vel = Vector2.ZERO
	stamina = MAX_STAMINA
	message = "Fell into the void! Respawning..."
	message_timer = 2.0

func _finish(win: bool, text: String) -> void:
	state = State.RESULT
	result_win = win
	result_text = text

func _spawn_particles(pos: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		var ang = randf() * TAU
		var spd = 80.0 + randf() * 200.0
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.6, "col": col})

func _update_particles(delta: float) -> void:
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.94
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _draw() -> void:
	var shake = Vector2.ZERO
	if camera_shake > 0:
		shake = Vector2(randf_range(-6, 6), randf_range(-6, 6))
		camera_shake -= 0.016
	draw_set_transform(shake, 0, Vector2.ONE)
	draw_texture_rect(SKY_TEX, Rect2(0, 0, VIEW.x, VIEW.y), false)

	if state == State.TITLE:
		_draw_title()
	elif state == State.HUB or state == State.DUNGEON or state == State.BOSS:
		_draw_play()
	elif state == State.RESULT:
		_draw_result()

	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_title() -> void:
	# Floating islands decoration
	draw_circle(Vector2(640, 200), 180, Color(1, 1, 1, 0.15))
	var bob = sin(t * 1.5) * 8
	draw_texture_rect(CRYSTAL_TEX, Rect2(560, 120 + bob, 160, 160), false)
	draw_string(font, Vector2(0, 340), "SKYWARD ISLES", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 72, Color(0.15, 0.25, 0.35))
	draw_string(font, Vector2(0, 390), "Glide the endless sky. Gather the wind.", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 26, Color(0.25, 0.35, 0.45))
	# Play button (crystal shaped)
	var btn = Rect2(540, 430, 200, 90)
	draw_rect(btn, Color(0.2, 0.55, 0.65), true)
	draw_rect(btn, Color(0.1, 0.35, 0.45), false, 4)
	draw_string(font, Vector2(btn.position.x, btn.position.y + 58), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, btn.size.x, 40, Color(1, 1, 1))
	draw_string(font, Vector2(0, 620), "Arrows / WASD to move  •  SPACE to jump & glide  •  SHIFT to dash", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 22, Color(0.3, 0.4, 0.5))
	draw_string(font, Vector2(0, 660), "Click PLAY or press ENTER", HORIZONTAL_ALIGNMENT_CENTER, VIEW.x, 22, Color(0.3, 0.4, 0.5))

func _draw_play() -> void:
	# Platforms
	for p in platforms:
		draw_rect(p, Color(0.35, 0.55, 0.4), true)
		draw_rect(Rect2(p.position.x, p.position.y, p.size.x, 8), Color(0.55, 0.8, 0.55), true)
		draw_rect(p, Color(0.2, 0.35, 0.25), false, 3)
	# Wind currents
	for wc in wind_currents:
		var r = Rect2(wc.pos.x - wc.w * 0.5, wc.pos.y - wc.h * 0.5, wc.w, wc.h)
		draw_rect(r, Color(0.7, 0.9, 1.0, 0.15), true)
		for i in range(6):
			var yy = r.position.y + fmod(t * 120 + i * 40, r.size.y)
			draw_line(Vector2(r.position.x + 10, yy), Vector2(r.position.x + r.size.x - 10, yy - 20), Color(0.8, 0.95, 1.0, 0.6), 3)
	# Hazards
	for h in hazards:
		var hr = Rect2(h.pos.x - h.w * 0.5, h.pos.y - h.h * 0.5, h.w, h.h)
		draw_rect(hr, Color(0.8, 0.3, 0.2), true)
		for i in range(4):
			var sx = hr.position.x + i * (hr.size.x / 4) + 8
			draw_colored_polygon(PackedVector2Array([Vector2(sx, hr.position.y), Vector2(sx + 8, hr.position.y - 14), Vector2(sx + 16, hr.position.y)]), Color(0.9, 0.5, 0.3))
	# Crystals
	for c in crystals_list:
		if not c.got:
			var bob = sin(t * 3 + c.pos.x) * 6
			draw_texture_rect(CRYSTAL_TEX, Rect2(c.pos.x - 24, c.pos.y - 24 + bob, 48, 48), false)
	# Enemies
	for e in enemies:
		if not e.alive:
			continue
		var ep = e.pos + Vector2(sin(e.timer * 2.0) * 60, 0)
		draw_circle(ep, 26, Color(0.7, 0.3, 0.5))
		draw_circle(ep, 18, Color(0.9, 0.5, 0.7))
		draw_circle(ep + Vector2(-6, -4), 4, Color(1, 1, 1))
		draw_circle(ep + Vector2(6, -4), 4, Color(1, 1, 1))
	# Boss
	if state == State.BOSS:
		draw_texture_rect(BOSS_TEX, Rect2(boss.pos.x - 90, boss.pos.y - 90, 180, 180), false)
		# Boss HP bar
		var bw = 500.0
		var bx = 390.0
		draw_rect(Rect2(bx, 40, bw, 26), Color(0.15, 0.1, 0.2), true)
		draw_rect(Rect2(bx, 40, bw * (boss_hp / boss_max_hp), 26), Color(0.9, 0.4, 0.3), true)
		draw_rect(Rect2(bx, 40, bw, 26), Color(0.5, 0.3, 0.4), false, 3)
		draw_string(font, Vector2(bx, 34), "GUARDIAN", HORIZONTAL_ALIGNMENT_LEFT, bw, 22, Color(1, 0.9, 0.8))
	# Projectiles
	for pr in projectiles:
		draw_circle(pr.pos, 14, Color(1.0, 0.5, 0.2))
		draw_circle(pr.pos, 8, Color(1.0, 0.9, 0.5))
	# Particles
	for p in particles:
		var a = clamp(p.life / 0.6, 0, 1)
		draw_circle(p.pos, 6 * a, Color(p.col.r, p.col.g, p.col.b, a))
	# Player
	var pcol = Color(1, 1, 1)
	if invuln > 0 and int(t * 20) % 2 == 0:
		pcol = Color(1, 0.5, 0.5, 0.5)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_texture_rect(HERO_TEX, Rect2(player_pos.x - 40, player_pos.y - 60, 80, 80), false, pcol)
	# Glide wings effect
	if gliding:
		draw_circle(player_pos + Vector2(0, -20), 50, Color(1, 0.9, 0.6, 0.2))
	# HUD
	_draw_hud()

func _draw_hud() -> void:
	# Crystal counter
	draw_rect(Rect2(20, 20, 220, 60), Color(0.1, 0.2, 0.3, 0.85), true)
	draw_rect(Rect2(20, 20, 220, 60), Color(0.4, 0.7, 0.8), false, 3)
	draw_texture_rect(CRYSTAL_TEX, Rect2(30, 28, 44, 44), false)
	draw_string(font, Vector2(85, 60), "x %d" % crystals, HORIZONTAL_ALIGNMENT_LEFT, 150, 32, Color(0.8, 0.95, 1.0))
	# Stamina bar
	var sx = 20.0
	var sy = 95.0
	draw_rect(Rect2(sx, sy, 260, 26), Color(0.1, 0.2, 0.3, 0.85), true)
	var ratio = stamina / MAX_STAMINA
	var scol = Color(0.4, 0.9, 0.6) if ratio > 0.3 else Color(0.9, 0.4, 0.3)
	draw_rect(Rect2(sx, sy, 260 * ratio, 26), scol, true)
	draw_rect(Rect2(sx, sy, 260, 26), Color(0.4, 0.7, 0.8), false, 3)
	draw_string(font, Vector2(sx + 8, sy + 20), "STAMINA", HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Color(1, 1, 1))
	# Message
	if message_timer > 0:
		draw_rect(Rect2(340, 640, 600, 50), Color(0.1, 0.2, 0.3, 0.85), true)
		draw_rect(Rect2(340, 640, 600, 50), Color(0.4, 0.7, 0.8), false, 3)
		draw_string(font, Vector2(340, 675), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.9, 0.95, 1.0))
	# Hub travel hints
	if state == State.HUB:
		draw_rect(Rect2(880, 380, 240, 160), Color(0.3, 0.6, 0.5, 0.4), true)
		draw_rect(Rect2(880, 380, 240, 160), Color(0.5, 0.9, 0.7), false, 3)
		draw_string(font, Vector2(880, 440), "CRYSTAL ISLE", HORIZONTAL_ALIGNMENT_CENTER, 240, 24, Color(1, 1, 1))
		draw_string(font, Vector2(880, 480), "Click to enter", HORIZONTAL_ALIGNMENT_CENTER, 240, 20, Color(0.9, 1, 0.9))
		draw_rect(Rect2(120, 440, 240, 160), Color(0.6, 0.3, 0.3, 0.4), true)
		draw_rect(Rect2(120, 440, 240, 160), Color(0.9, 0.5, 0.4), false, 3)
		draw_string(font, Vector2(120, 500), "GUARDIAN ISLE", HORIZONTAL_ALIGNMENT_CENTER, 240, 24, Color(1, 1, 1))
		draw_string(font, Vector2(120, 540), "Click to enter", HORIZONTAL_ALIGNMENT_CENTER, 240, 20, Color(1, 0.9, 0.9))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, VIEW.x, VIEW.y), Color(0.05, 0.1, 0.15, 0.7), true)
	var panel = Rect2(340, 180, 600, 380)
	draw_rect(panel, Color(0.12, 0.22, 0.32), true)
	draw_rect(panel, Color(0.5, 0.8, 0.9), false, 4)
	var title = "VICTORY" if result_win else "DEFEATED"
	var tcol = Color(0.6, 1.0, 0.7) if result_win else Color(1.0, 0.5, 0.4)
	draw_string(font, Vector2(340, 260), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 56, tcol)
	draw_string(font, Vector2(340, 330), result_text, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.9, 0.95, 1.0))
	draw_texture_rect(CRYSTAL_TEX, Rect2(590, 360, 100, 100), false)
	draw_string(font, Vector2(340, 500), "Crystals: %d" % crystals, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.8, 0.95, 1.0))
	var btn = Rect2(540, 500, 200, 60)
	draw_rect(btn, Color(0.2, 0.55, 0.65), true)
	draw_rect(btn, Color(0.1, 0.35, 0.45), false, 3)
	draw_string(font, Vector2(540, 540), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(1, 1, 1))