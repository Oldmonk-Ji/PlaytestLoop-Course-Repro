extends Node2D

const SKY_TEX = preload("res://assets/authored/sky_backdrop.svg")
const PLANE_TEX = preload("res://assets/authored/fighter_plane.svg")
const ACE_TEX = preload("res://assets/authored/enemy_ace.svg")
const BOSS_TEX = preload("res://assets/authored/boss_gunship.svg")

const VIEW = Vector2(1280, 720)
const GRAVITY = 260.0
const THRUST = 520.0
const TURN_RATE = 2.6
const DRAG = 0.55
const MAX_SPEED = 620.0
const BULLET_SPEED = 900.0
const FIRE_COOLDOWN = 0.16

enum State { TITLE, HANGAR, PLAY, RESULT }

var state: int = State.TITLE
var t: float = 0.0
var rng = RandomNumberGenerator.new()

# Player
var p_pos = Vector2(320, 360)
var p_vel = Vector2(200, 0)
var p_angle = 0.0
var p_hp = 100.0
var p_max_hp = 100.0
var p_fire_cd = 0.0
var p_alive = true
var p_invuln = 0.0

# Loadout
var parts = {
	"engine": 0,
	"wing": 0,
	"weapon": 0,
	"armor": 0,
}
var part_names = {
	"engine": ["Stock Engine", "Turbo Engine", "Afterburner"],
	"wing": ["Stock Wings", "Swept Wings", "Delta Wings"],
	"weapon": ["Single Gun", "Twin Pods", "Spread Pods"],
	"armor": ["Light Frame", "Plated Frame", "Heavy Frame"],
}
var part_costs = {
	"engine": [0, 400, 900],
	"wing": [0, 350, 800],
	"weapon": [0, 500, 1100],
	"armor": [0, 300, 700],
}
var part_keys = ["engine", "wing", "weapon", "armor"]
var hangar_sel = 0
var hangar_row = 0

# Score / progression
var score = 0
var total_score = 0
var sortie = 1
var sortie_kills = 0
var sortie_target = 6
var sortie_time = 0.0

# Entities
var bullets = []
var enemies = []
var particles = []
var enemy_bullets = []
var boss = null
var boss_phase = 0
var boss_timer = 0.0
var spawn_timer = 0.0
var wave = 0
var message = ""
var message_timer = 0.0
var screen_shake = 0.0
var flash = 0.0

var scenario = ""

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "hangar":
		state = State.HANGAR
		total_score = 1500
		score = 1500
	elif scenario == "boss":
		state = State.PLAY
		sortie = 6
		sortie_target = 1
		total_score = 3000
		score = 3000
		_spawn_boss()
	elif scenario == "battle":
		state = State.PLAY
		sortie = 2
		sortie_target = 6
		score = 200
		total_score = 200
		_spawn_wave()
	elif scenario == "result":
		state = State.RESULT
		score = 850
		total_score = 850
		sortie_kills = 6
	queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		if state == State.TITLE:
			if k == KEY_ENTER or k == KEY_SPACE:
				state = State.HANGAR
				queue_redraw()
		elif state == State.HANGAR:
			if k == KEY_LEFT:
				hangar_sel = (hangar_sel + 3) % 4
			elif k == KEY_RIGHT:
				hangar_sel = (hangar_sel + 1) % 4
			elif k == KEY_UP:
				hangar_row = max(0, hangar_row - 1)
			elif k == KEY_DOWN:
				hangar_row = min(2, hangar_row + 1)
			elif k == KEY_ENTER or k == KEY_SPACE:
				if hangar_row == 0:
					_try_buy()
				else:
					_launch_sortie()
			elif k == KEY_ESCAPE:
				state = State.TITLE
			queue_redraw()
		elif state == State.RESULT:
			if k == KEY_ENTER or k == KEY_SPACE:
				state = State.HANGAR
				queue_redraw()
		elif state == State.PLAY:
			if k == KEY_ESCAPE:
				state = State.TITLE
				queue_redraw()

func _try_buy():
	var key = part_keys[hangar_sel]
	var cur = parts[key]
	if cur < 2:
		var cost = part_costs[key][cur + 1]
		if total_score >= cost:
			total_score -= cost
			parts[key] = cur + 1
			message = "Equipped " + part_names[key][cur + 1]
			message_timer = 2.0
		else:
			message = "Need " + str(cost - total_score) + " more score"
			message_timer = 2.0
	else:
		message = "Already maxed"
		message_timer = 2.0

func _launch_sortie():
	state = State.PLAY
	p_pos = Vector2(320, 360)
	p_vel = Vector2(220, 0)
	p_angle = 0.0
	p_hp = p_max_hp
	p_alive = true
	p_invuln = 1.0
	bullets.clear()
	enemies.clear()
	enemy_bullets.clear()
	particles.clear()
	boss = null
	sortie_kills = 0
	sortie_time = 0.0
	spawn_timer = 0.5
	wave = 0
	message = "Sortie " + str(sortie) + " - Engage!"
	message_timer = 2.0
	if sortie >= 6:
		sortie_target = 1
		_spawn_boss()
	else:
		sortie_target = 4 + sortie
		_spawn_wave()
	queue_redraw()

func _spawn_wave():
	var count = 2 + sortie
	for i in range(count):
		var kind = "dive"
		if sortie >= 2 and i % 3 == 1:
			kind = "ace"
		if sortie >= 4 and i % 4 == 3:
			kind = "gunship"
		var e = {
			"pos": Vector2(1100 + i * 60, 120 + (i * 90) % 480),
			"vel": Vector2(-120, 0),
			"angle": PI,
			"hp": 30.0,
			"kind": kind,
			"fire_cd": 1.0 + rng.randf() * 1.5,
			"phase": rng.randf() * TAU,
			"alive": true,
		}
		if kind == "ace":
			e.hp = 45.0
		elif kind == "gunship":
			e.hp = 80.0
		enemies.append(e)

func _spawn_boss():
	boss = {
		"pos": Vector2(1000, 360),
		"vel": Vector2(-40, 0),
		"hp": 400.0,
		"max_hp": 400.0,
		"angle": PI,
		"fire_cd": 1.5,
		"phase": 0,
		"alive": true,
	}
	message = "WARNING: Heavy Gunship inbound!"
	message_timer = 3.0

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if screen_shake > 0:
		screen_shake = max(0, screen_shake - delta * 30)
	if flash > 0:
		flash = max(0, flash - delta * 3)
	if state == State.PLAY:
		_update_play(delta)
	queue_redraw()

func _update_play(delta):
	sortie_time += delta
	if p_alive:
		_update_player(delta)
	_update_bullets(delta)
	_update_enemies(delta)
	_update_enemy_bullets(delta)
	_update_particles(delta)
	if boss != null and boss.alive:
		_update_boss(delta)
	# spawn waves
	if boss == null:
		spawn_timer -= delta
		if spawn_timer <= 0 and enemies.size() < 6:
			spawn_timer = 3.0
			_spawn_wave()
	# win/lose
	if not p_alive:
		state = State.RESULT
		message = "Shot down!"
		message_timer = 3.0
		queue_redraw()
	elif boss != null and not boss.alive:
		state = State.RESULT
		score += 500
		total_score += 500
		message = "Gunship destroyed!"
		message_timer = 3.0
		queue_redraw()
	elif boss == null and sortie_kills >= sortie_target:
		state = State.RESULT
		score += 200
		total_score += 200
		message = "Sortie complete!"
		message_timer = 3.0
		queue_redraw()

func _update_player(delta):
	var thrust = THRUST + parts["engine"] * 120.0
	var turn = TURN_RATE + parts["wing"] * 0.5
	var max_hp = 100.0 + parts["armor"] * 40.0
	p_max_hp = max_hp
	if p_hp > p_max_hp:
		p_hp = p_max_hp
	if p_invuln > 0:
		p_invuln -= delta
	var turn_in = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		turn_in -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		turn_in += 1.0
	p_angle += turn_in * turn * delta
	var thrusting = Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var dir = Vector2(cos(p_angle), sin(p_angle))
	if thrusting:
		p_vel += dir * thrust * delta
	p_vel.y += GRAVITY * delta
	p_vel *= (1.0 - DRAG * delta)
	if p_vel.length() > MAX_SPEED:
		p_vel = p_vel.normalized() * MAX_SPEED
	p_pos += p_vel * delta
	# wrap
	if p_pos.x < -40: p_pos.x = VIEW.x + 40
	if p_pos.x > VIEW.x + 40: p_pos.x = -40
	if p_pos.y < -40: p_pos.y = VIEW.y + 40
	if p_pos.y > VIEW.y + 40: p_pos.y = -40
	# fire
	p_fire_cd -= delta
	if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_Z)) and p_fire_cd <= 0:
		p_fire_cd = FIRE_COOLDOWN
		_fire_player()

func _fire_player():
	var dir = Vector2(cos(p_angle), sin(p_angle))
	var spread = parts["weapon"]
	if spread == 0:
		_spawn_bullet(p_pos + dir * 30, dir * BULLET_SPEED, true)
	elif spread == 1:
		_spawn_bullet(p_pos + dir * 30 + Vector2(0, -8), dir * BULLET_SPEED, true)
		_spawn_bullet(p_pos + dir * 30 + Vector2(0, 8), dir * BULLET_SPEED, true)
	else:
		for a in [-0.18, 0.0, 0.18]:
			var d = dir.rotated(a)
			_spawn_bullet(p_pos + d * 30, d * BULLET_SPEED, true)

func _spawn_bullet(pos, vel, friendly):
	bullets.append({"pos": pos, "vel": vel, "life": 1.4, "friendly": friendly})

func _update_bullets(delta):
	for b in bullets:
		b.pos += b.vel * delta
		b.life -= delta
	bullets = bullets.filter(func(b): return b.life > 0 and b.pos.x > -50 and b.pos.x < VIEW.x + 50 and b.pos.y > -50 and b.pos.y < VIEW.y + 50)
	# collisions
	for b in bullets:
		if not b.friendly: continue
		for e in enemies:
			if not e.alive: continue
			if b.pos.distance_to(e.pos) < 34:
				e.hp -= 12
				b.life = 0
				_spawn_hit(e.pos)
				if e.hp <= 0:
					e.alive = false
					score += 100
					total_score += 100
					sortie_kills += 1
					_spawn_explosion(e.pos)
					screen_shake = 6
		if boss != null and boss.alive and b.life > 0:
			if b.pos.distance_to(boss.pos) < 90:
				boss.hp -= 10
				b.life = 0
				_spawn_hit(b.pos)
				if boss.hp <= 0:
					boss.alive = false
					_spawn_explosion(boss.pos)
					screen_shake = 14
					flash = 1.0
	enemies = enemies.filter(func(e): return e.alive)

func _update_enemies(delta):
	for e in enemies:
		if not e.alive: continue
		e.phase += delta
		var to_p = p_pos - e.pos
		var dist = to_p.length()
		if e.kind == "dive":
			e.vel = e.vel.lerp(to_p.normalized() * 220, delta * 1.5)
		elif e.kind == "ace":
			var perp = to_p.normalized().rotated(PI * 0.5)
			e.vel = e.vel.lerp((to_p.normalized() * 140 + perp * 120 * sin(e.phase * 2)), delta * 2.0)
		else:
			e.vel = e.vel.lerp(to_p.normalized() * 90, delta * 0.8)
		e.pos += e.vel * delta
		e.angle = e.vel.angle()
		e.fire_cd -= delta
		if e.fire_cd <= 0 and dist < 700:
			e.fire_cd = 1.6 + rng.randf() * 1.2
			var d = to_p.normalized()
			enemy_bullets.append({"pos": e.pos + d * 30, "vel": d * 380, "life": 2.5})
		if e.pos.distance_to(p_pos) < 40 and p_invuln <= 0:
			p_hp -= 20
			p_invuln = 0.8
			screen_shake = 8
			_spawn_hit(p_pos)
			if p_hp <= 0:
				p_alive = false
				_spawn_explosion(p_pos)

func _update_enemy_bullets(delta):
	for b in enemy_bullets:
		b.pos += b.vel * delta
		b.life -= delta
		if p_alive and p_invuln <= 0 and b.pos.distance_to(p_pos) < 26:
			b.life = 0
			p_hp -= 8
			p_invuln = 0.4
			screen_shake = 5
			_spawn_hit(p_pos)
			if p_hp <= 0:
				p_alive = false
				_spawn_explosion(p_pos)
	enemy_bullets = enemy_bullets.filter(func(b): return b.life > 0 and b.pos.x > -50 and b.pos.x < VIEW.x + 50 and b.pos.y > -50 and b.pos.y < VIEW.y + 50)

func _update_boss(delta):
	boss_timer += delta
	boss.phase = int(boss_timer / 4.0) % 3
	var target = Vector2(1000, 360 + sin(boss_timer * 0.8) * 180)
	boss.pos = boss.pos.lerp(target, delta * 1.2)
	boss.fire_cd -= delta
	if boss.fire_cd <= 0:
		boss.fire_cd = 0.9
		var to_p = (p_pos - boss.pos).normalized()
		if boss.phase == 0:
			for a in [-0.2, 0.0, 0.2]:
				enemy_bullets.append({"pos": boss.pos + to_p.rotated(a) * 60, "vel": to_p.rotated(a) * 420, "life": 3.0})
		elif boss.phase == 1:
			for i in range(8):
				var ang = TAU * i / 8.0 + boss_timer
				enemy_bullets.append({"pos": boss.pos, "vel": Vector2(cos(ang), sin(ang)) * 300, "life": 3.0})
		else:
			enemy_bullets.append({"pos": boss.pos + to_p * 60, "vel": to_p * 520, "life": 3.0})
	if boss.pos.distance_to(p_pos) < 100 and p_invuln <= 0:
		p_hp -= 25
		p_invuln = 1.0
		screen_shake = 10
		if p_hp <= 0:
			p_alive = false
			_spawn_explosion(p_pos)

func _spawn_hit(pos):
	for i in range(6):
		var a = rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(80, 200), "life": 0.4, "color": Color(1, 0.9, 0.4), "size": 4.0})

func _spawn_explosion(pos):
	for i in range(20):
		var a = rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(100, 400), "life": 0.8, "color": Color(1, 0.5, 0.1), "size": 6.0})

func _update_particles(delta):
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= (1.0 - 2.0 * delta)
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _draw():
	var font = ThemeDB.fallback_font
	# Sky backdrop
	draw_texture_rect(SKY_TEX, Rect2(0, 0, VIEW.x, VIEW.y), false)
	if state == State.TITLE:
		_draw_title(font)
	elif state == State.HANGAR:
		_draw_hangar(font)
	elif state == State.PLAY:
		_draw_play(font)
	elif state == State.RESULT:
		_draw_result(font)

func _draw_title(font):
	# Title panel
	var panel = Rect2(340, 180, 600, 360)
	draw_rect(panel, Color(0.1, 0.15, 0.25, 0.85))
	draw_rect(panel, Color(1, 0.72, 0.01), false, 4)
	draw_string(font, Vector2(400, 280), "SKY DUEL", HORIZONTAL_ALIGNMENT_CENTER, 480, 72, Color(1, 0.72, 0.01))
	draw_string(font, Vector2(400, 330), "Aerial Combat", HORIZONTAL_ALIGNMENT_CENTER, 480, 28, Color(0.88, 0.95, 0.98))
	# Plane illustration
	draw_texture_rect(PLANE_TEX, Rect2(560, 360, 160, 100), false)
	# Prompt
	var pulse = 0.6 + 0.4 * sin(t * 4)
	draw_string(font, Vector2(400, 500), "Press ENTER to enter Hangar", HORIZONTAL_ALIGNMENT_CENTER, 480, 26, Color(1, 1, 1, pulse))
	draw_string(font, Vector2(400, 540), "Total Score: " + str(total_score), HORIZONTAL_ALIGNMENT_CENTER, 480, 22, Color(0.7, 0.85, 0.95))

func _draw_hangar(font):
	# Hangar panel
	draw_rect(Rect2(60, 60, 1160, 600), Color(0.08, 0.12, 0.2, 0.9))
	draw_rect(Rect2(60, 60, 1160, 600), Color(1, 0.72, 0.01), false, 4)
	draw_string(font, Vector2(80, 120), "HANGAR", HORIZONTAL_ALIGNMENT_LEFT, 400, 44, Color(1, 0.72, 0.01))
	draw_string(font, Vector2(900, 120), "Score: " + str(total_score), HORIZONTAL_ALIGNMENT_RIGHT, 300, 28, Color(0.88, 0.95, 0.98))
	# Plane preview
	draw_texture_rect(PLANE_TEX, Rect2(120, 180, 260, 160), false)
	# Part slots
	for i in range(4):
		var key = part_keys[i]
		var x = 440 + i * 190
		var y = 200
		var sel = (i == hangar_sel)
		var col = Color(1, 0.72, 0.01) if sel else Color(0.3, 0.4, 0.5)
		draw_rect(Rect2(x, y, 170, 200), Color(0.15, 0.2, 0.3))
		draw_rect(Rect2(x, y, 170, 200), col, false, 3)
		draw_string(font, Vector2(x + 10, y + 30), key.capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 150, 22, Color(0.7, 0.85, 0.95))
		draw_string(font, Vector2(x + 10, y + 70), part_names[key][parts[key]], HORIZONTAL_ALIGNMENT_LEFT, 150, 18, Color(1, 1, 1))
		# Level pips
		for l in range(3):
			var pc = Color(1, 0.72, 0.01) if l <= parts[key] else Color(0.3, 0.35, 0.45)
			draw_circle(Vector2(x + 20 + l * 24, y + 110), 8, pc)
		if parts[key] < 2:
			draw_string(font, Vector2(x + 10, y + 160), "Cost: " + str(part_costs[key][parts[key] + 1]), HORIZONTAL_ALIGNMENT_LEFT, 150, 18, Color(0.9, 0.9, 0.5))
		else:
			draw_string(font, Vector2(x + 10, y + 160), "MAXED", HORIZONTAL_ALIGNMENT_LEFT, 150, 18, Color(0.5, 1, 0.5))
	# Buttons
	var buy_col = Color(1, 0.72, 0.01) if hangar_row == 0 else Color(0.3, 0.4, 0.5)
	draw_rect(Rect2(440, 440, 340, 60), Color(0.15, 0.2, 0.3))
	draw_rect(Rect2(440, 440, 340, 60), buy_col, false, 3)
	draw_string(font, Vector2(440, 480), "BUY / EQUIP", HORIZONTAL_ALIGNMENT_CENTER, 340, 26, Color(1, 1, 1))
	var launch_col = Color(1, 0.72, 0.01) if hangar_row == 1 else Color(0.3, 0.4, 0.5)
	draw_rect(Rect2(820, 440, 340, 60), Color(0.15, 0.2, 0.3))
	draw_rect(Rect2(820, 440, 340, 60), launch_col, false, 3)
	draw_string(font, Vector2(820, 480), "LAUNCH SORTIE " + str(sortie), HORIZONTAL_ALIGNMENT_CENTER, 340, 26, Color(1, 1, 1))
	# Controls
	draw_string(font, Vector2(80, 560), "LEFT/RIGHT: select part   UP/DOWN: select action   ENTER: confirm", HORIZONTAL_ALIGNMENT_LEFT, 1100, 20, Color(0.7, 0.85, 0.95))
	draw_string(font, Vector2(80, 600), "In flight: UP=thrust  LEFT/RIGHT=turn  SPACE=fire  ESC=abort", HORIZONTAL_ALIGNMENT_LEFT, 1100, 20, Color(0.7, 0.85, 0.95))
	if message_timer > 0:
		draw_string(font, Vector2(80, 640), message, HORIZONTAL_ALIGNMENT_LEFT, 1100, 22, Color(1, 0.9, 0.4))

func _draw_play(font):
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-screen_shake, screen_shake), rng.randf_range(-screen_shake, screen_shake))
	# Enemies
	for e in enemies:
		var tex = ACE_TEX if e.kind == "ace" else ACE_TEX
		var sz = Vector2(80, 52)
		if e.kind == "gunship":
			sz = Vector2(110, 72)
		draw_set_transform(e.pos + shake, e.angle, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-sz.x/2, -sz.y/2, sz.x, sz.y), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# hp bar
		var hp_ratio = e.hp / (45.0 if e.kind == "ace" else (80.0 if e.kind == "gunship" else 30.0))
		draw_rect(Rect2(e.pos.x - 30 + shake.x, e.pos.y - 40 + shake.y, 60, 6), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(e.pos.x - 30 + shake.x, e.pos.y - 40 + shake.y, 60 * hp_ratio, 6), Color(1, 0.3, 0.3))
	# Boss
	if boss != null and boss.alive:
		draw_set_transform(boss.pos + shake, boss.angle, Vector2.ONE)
		draw_texture_rect(BOSS_TEX, Rect2(-140, -90, 280, 180), false)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		# boss hp bar
		var br = boss.hp / boss.max_hp
		draw_rect(Rect2(340, 40, 600, 24), Color(0.1, 0.1, 0.15))
		draw_rect(Rect2(340, 40, 600 * br, 24), Color(0.9, 0.2, 0.2))
		draw_rect(Rect2(340, 40, 600, 24), Color(1, 0.72, 0.01), false, 3)
		draw_string(font, Vector2(340, 34), "HEAVY GUNSHIP", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(1, 0.72, 0.01))
	# Player
	if p_alive:
		var blink = p_invuln > 0 and int(t * 20) % 2 == 0
		if not blink:
			draw_set_transform(p_pos + shake, p_angle, Vector2.ONE)
			draw_texture_rect(PLANE_TEX, Rect2(-60, -38, 120, 76), false)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Bullets
	for b in bullets:
		draw_circle(b.pos + shake, 5, Color(1, 0.9, 0.3))
		draw_circle(b.pos + shake, 3, Color(1, 1, 1))
	for b in enemy_bullets:
		draw_circle(b.pos + shake, 6, Color(1, 0.3, 0.3))
		draw_circle(b.pos + shake, 3, Color(1, 0.8, 0.5))
	# Particles
	for p in particles:
		var a = clamp(p.life / 0.8, 0, 1)
		draw_circle(p.pos + shake, p.size * a, Color(p.color.r, p.color.g, p.color.b, a))
	# HUD
	draw_rect(Rect2(20, 20, 300, 100), Color(0.08, 0.12, 0.2, 0.85))
	draw_rect(Rect2(20, 20, 300, 100), Color(1, 0.72, 0.01), false, 3)
	draw_string(font, Vector2(35, 50), "SORTIE " + str(sortie), HORIZONTAL_ALIGNMENT_LEFT, 280, 24, Color(1, 0.72, 0.01))
	draw_string(font, Vector2(35, 80), "Score: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, 280, 22, Color(0.88, 0.95, 0.98))
	draw_string(font, Vector2(35, 108), "Kills: " + str(sortie_kills) + "/" + str(sortie_target), HORIZONTAL_ALIGNMENT_LEFT, 280, 20, Color(0.7, 0.85, 0.95))
	# HP bar
	draw_rect(Rect2(20, 140, 300, 30), Color(0.1, 0.1, 0.15))
	var hp_r = clamp(p_hp / p_max_hp, 0, 1)
	var hp_col = Color(0.3, 0.9, 0.4) if hp_r > 0.5 else (Color(1, 0.8, 0.2) if hp_r > 0.25 else Color(1, 0.3, 0.3))
	draw_rect(Rect2(20, 140, 300 * hp_r, 30), hp_col)
	draw_rect(Rect2(20, 140, 300, 30), Color(1, 0.72, 0.01), false, 3)
	draw_string(font, Vector2(30, 163), "HULL " + str(int(p_hp)), HORIZONTAL_ALIGNMENT_LEFT, 280, 20, Color(1, 1, 1))
	# Speed indicator
	var spd = p_vel.length()
	draw_rect(Rect2(20, 190, 300, 20), Color(0.1, 0.1, 0.15))
	draw_rect(Rect2(20, 190, 300 * clamp(spd / MAX_SPEED, 0, 1), 20), Color(0.4, 0.7, 1))
	draw_rect(Rect2(20, 190, 300, 20), Color(1, 0.72, 0.01), false, 2)
	draw_string(font, Vector2(30, 207), "SPEED " + str(int(spd)), HORIZONTAL_ALIGNMENT_LEFT, 280, 16, Color(1, 1, 1))
	# Message
	if message_timer > 0:
		draw_rect(Rect2(340, 620, 600, 60), Color(0.08, 0.12, 0.2, 0.9))
		draw_rect(Rect2(340, 620, 600, 60), Color(1, 0.72, 0.01), false, 3)
		draw_string(font, Vector2(340, 660), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 0.9, 0.4))
	# Flash
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW.x, VIEW.y), Color(1, 1, 1, flash * 0.5))

func _draw_result(font):
	draw_rect(Rect2(0, 0, VIEW.x, VIEW.y), Color(0, 0, 0, 0.5))
	var panel = Rect2(340, 160, 600, 400)
	draw_rect(panel, Color(0.08, 0.12, 0.2, 0.95))
	draw_rect(panel, Color(1, 0.72, 0.01), false, 4)
	var won = p_alive
	var title = "SORTIE COMPLETE" if won else "SHOT DOWN"
	var col = Color(0.4, 1, 0.5) if won else Color(1, 0.3, 0.3)
	draw_string(font, Vector2(340, 240), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 48, col)
	draw_texture_rect(PLANE_TEX if won else ACE_TEX, Rect2(560, 280, 160, 100), false)
	draw_string(font, Vector2(340, 420), "Score: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.88, 0.95, 0.98))
	draw_string(font, Vector2(340, 460), "Total: " + str(total_score), HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.7, 0.85, 0.95))
	draw_string(font, Vector2(340, 500), "Kills: " + str(sortie_kills), HORIZONTAL_ALIGNMENT_CENTER, 600, 22, Color(0.7, 0.85, 0.95))
	var pulse = 0.6 + 0.4 * sin(t * 4)
	draw_string(font, Vector2(340, 540), "Press ENTER to return to Hangar", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1, 1, 1, pulse))
