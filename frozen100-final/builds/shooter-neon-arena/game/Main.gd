extends Node2D

const SHIP_TEX = preload("res://assets/authored/ship.svg")
const DART_TEX = preload("res://assets/authored/enemy_dart.svg")
const HEX_TEX = preload("res://assets/authored/enemy_hex.svg")
const FRAME_TEX = preload("res://assets/authored/arena_frame.svg")

const VIEW = Vector2(1280, 720)
const ARENA = Rect2(80, 80, 1120, 560)

enum State { TITLE, ARENA_SELECT, PLAY, UPGRADE, RESULT }

var state: int = State.TITLE
var font: Font
var t: float = 0.0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var arena_index: int = 0
var arena_names: Array = ["CIRCUIT", "PRISM", "VOID"]
var arena_colors: Array = [Color("#7df9ff"), Color("#ff3df0"), Color("#ffb347")]

var player_pos: Vector2 = Vector2(640, 360)
var player_vel: Vector2 = Vector2.ZERO
var aim_dir: Vector2 = Vector2.RIGHT
var fire_cd: float = 0.0
var lives: int = 3
var bombs: int = 2
var score: int = 0
var multiplier: int = 1
var mult_timer: float = 0.0
const MULT_WINDOW: float = 3.0
var highest_chain: int = 0
var graze: int = 0
var wave: int = 1
var wave_timer: float = 0.0
var spawn_timer: float = 0.0
var enemies: Array = []
var bullets: Array = []
var ebullets: Array = []
var particles: Array = []
var upgrades: Array = []
var upgrade_choices: Array = []
var upgrade_sel: int = 0
var spread: int = 1
var fire_rate: float = 0.16
var pierce: int = 0
var invuln: float = 0.0
var shake: float = 0.0
var flash: float = 0.0
var boss_active: bool = false
var boss_hp: int = 0
var boss_max: int = 0
var boss_pos: Vector2 = Vector2(640, 200)
var boss_timer: float = 0.0
var boss_phase: int = 0
var game_over_timer: float = 0.0
var title_pulse: float = 0.0
var select_sel: int = 0
var result_rank: int = 0
var result_breakdown: Array = []
var scenario: String = ""

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 1337
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		arena_index = 0
		state = State.PLAY
		_start_wave()
	elif scenario == "upgrade":
		arena_index = 0
		state = State.PLAY
		score = 4200
		multiplier = 4
		highest_chain = 12
		wave = 3
		_show_upgrade()
	elif scenario == "result":
		arena_index = 0
		score = 12800
		highest_chain = 24
		graze = 47
		wave = 7
		state = State.RESULT
		_build_result()
	else:
		state = State.TITLE

func _start_wave() -> void:
	enemies.clear()
	ebullets.clear()
	bullets.clear()
	spawn_timer = 0.0
	wave_timer = 0.0
	boss_active = false
	if wave % 4 == 0:
		boss_active = true
		boss_max = 20 + wave * 6
		boss_hp = boss_max
		boss_pos = Vector2(640, 200)
		boss_timer = 0.0
		boss_phase = 0

func _show_upgrade() -> void:
	state = State.UPGRADE
	upgrade_sel = 0
	var pool = ["SPREAD", "RAPID", "PIERCE", "BOMB"]
	pool.shuffle()
	upgrade_choices = pool.slice(0, 3)

func _build_result() -> void:
	result_breakdown = [
		["WAVE REACHED", str(wave)],
		["HIGHEST CHAIN", "x" + str(highest_chain)],
		["GRAZE BONUS", str(graze)],
		["FINAL SCORE", str(score)],
	]
	result_rank = 1 + (score / 5000)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if state == State.TITLE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = State.ARENA_SELECT
				select_sel = 0
		elif state == State.ARENA_SELECT:
			if kc == KEY_LEFT or kc == KEY_A:
				select_sel = (select_sel + 2) % 3
			elif kc == KEY_RIGHT or kc == KEY_D:
				select_sel = (select_sel + 1) % 3
			elif kc == KEY_1:
				arena_index = 0
				_begin_play()
			elif kc == KEY_2:
				arena_index = 1
				_begin_play()
			elif kc == KEY_3:
				arena_index = 2
				_begin_play()
			elif kc == KEY_ENTER or kc == KEY_SPACE:
				arena_index = select_sel
				_begin_play()
			elif kc == KEY_ESCAPE:
				state = State.TITLE
		elif state == State.PLAY:
			if kc == KEY_SPACE:
				_use_bomb()
			elif kc == KEY_ESCAPE:
				state = State.TITLE
		elif state == State.UPGRADE:
			if kc == KEY_1:
				_apply_upgrade(0)
			elif kc == KEY_2:
				_apply_upgrade(1)
			elif kc == KEY_3:
				_apply_upgrade(2)
			elif kc == KEY_LEFT or kc == KEY_A:
				upgrade_sel = (upgrade_sel + 2) % 3
			elif kc == KEY_RIGHT or kc == KEY_D:
				upgrade_sel = (upgrade_sel + 1) % 3
			elif kc == KEY_ENTER or kc == KEY_SPACE:
				_apply_upgrade(upgrade_sel)
		elif state == State.RESULT:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = State.TITLE
				score = 0
				multiplier = 1
				highest_chain = 0
				graze = 0
				wave = 1
				lives = 3
				bombs = 2
				spread = 1
				fire_rate = 0.16
				pierce = 0

func _begin_play() -> void:
	state = State.PLAY
	player_pos = Vector2(640, 360)
	player_vel = Vector2.ZERO
	lives = 3
	bombs = 2
	score = 0
	multiplier = 1
	mult_timer = 0.0
	highest_chain = 0
	graze = 0
	wave = 1
	spread = 1
	fire_rate = 0.16
	pierce = 0
	invuln = 0.0
	_start_wave()

func _apply_upgrade(idx: int) -> void:
	if idx < 0 or idx >= upgrade_choices.size():
		return
	var u = upgrade_choices[idx]
	if u == "SPREAD":
		spread = min(spread + 1, 5)
	elif u == "RAPID":
		fire_rate = max(fire_rate - 0.03, 0.06)
	elif u == "PIERCE":
		pierce += 1
	elif u == "BOMB":
		bombs += 1
	wave += 1
	_start_wave()
	state = State.PLAY

func _use_bomb() -> void:
	if bombs <= 0:
		return
	bombs -= 1
	flash = 0.4
	shake = 12.0
	for e in enemies:
		_spawn_particles(e.pos, Color("#ff3df0"), 8)
		score += 50
	enemies.clear()
	ebullets.clear()
	if boss_active:
		boss_hp -= 8
		if boss_hp <= 0:
			boss_active = false
			score += 500

func _process(delta: float) -> void:
	t += delta
	title_pulse += delta
	if shake > 0:
		shake = max(shake - delta * 40, 0)
	if flash > 0:
		flash = max(flash - delta * 2, 0)
	if state == State.PLAY:
		_update_play(delta)
	elif state == State.UPGRADE:
		pass
	queue_redraw()

func _update_play(delta: float) -> void:
	var move = Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move.y += 1
	if Input.is_key_pressed(KEY_A):
		move.x -= 1
	if Input.is_key_pressed(KEY_D):
		move.x += 1
	if move.length() > 0:
		move = move.normalized()
	player_vel = player_vel.lerp(move * 320.0, delta * 12.0)
	player_pos += player_vel * delta
	player_pos.x = clamp(player_pos.x, ARENA.position.x + 24, ARENA.end.x - 24)
	player_pos.y = clamp(player_pos.y, ARENA.position.y + 24, ARENA.end.y - 24)

	var aim = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT):
		aim.x -= 1
	if Input.is_key_pressed(KEY_RIGHT):
		aim.x += 1
	if Input.is_key_pressed(KEY_UP):
		aim.y -= 1
	if Input.is_key_pressed(KEY_DOWN):
		aim.y += 1
	if aim.length() > 0:
		aim_dir = aim.normalized()

	fire_cd -= delta
	if fire_cd <= 0:
		fire_cd = fire_rate
		_fire()

	if invuln > 0:
		invuln -= delta
	if mult_timer > 0:
		mult_timer -= delta
		if mult_timer <= 0:
			multiplier = 1

	wave_timer += delta
	spawn_timer -= delta
	if not boss_active and spawn_timer <= 0 and enemies.size() < 6 + wave:
		spawn_timer = max(0.9 - wave * 0.05, 0.3)
		_spawn_enemy()

	if boss_active:
		_update_boss(delta)

	for b in bullets:
		b.pos += b.vel * delta
		b.life -= delta
	bullets = bullets.filter(func(b): return b.life > 0 and ARENA.has_point(b.pos))

	for eb in ebullets:
		eb.pos += eb.vel * delta
		eb.life -= delta
		if eb.pos.distance_to(player_pos) < 14 and invuln <= 0:
			_hit_player()
			eb.life = 0
		elif eb.pos.distance_to(player_pos) < 40:
			graze += 1
			score += 2
	ebullets = ebullets.filter(func(b): return b.life > 0 and ARENA.has_point(b.pos))

	for e in enemies:
		var to_p = player_pos - e.pos
		var d = to_p.length()
		if d > 0:
			to_p = to_p / d
		if e.kind == "dart":
			e.pos += to_p * e.speed * delta
		elif e.kind == "hex":
			e.pos += to_p * e.speed * 0.6 * delta
		elif e.kind == "diamond":
			e.pos += to_p * e.speed * 1.2 * delta
		elif e.kind == "ring":
			e.pos += to_p * e.speed * 0.4 * delta
			e.fire_cd -= delta
			if e.fire_cd <= 0:
				e.fire_cd = 1.6
				for a in range(8):
					var ang = a * TAU / 8.0
					ebullets.append({"pos": e.pos, "vel": Vector2(cos(ang), sin(ang)) * 140.0, "life": 4.0})
		if e.pos.distance_to(player_pos) < 26 and invuln <= 0:
			_hit_player()
			e.hp = 0
		for b in bullets:
			if b.pos.distance_to(e.pos) < 22:
				e.hp -= 1
				b.life = 0
				_spawn_particles(e.pos, Color("#ffb347"), 4)
				if e.hp <= 0:
					_kill_enemy(e)
				break
	enemies = enemies.filter(func(e): return e.hp > 0)

	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.94
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

	if lives <= 0:
		game_over_timer += delta
		if game_over_timer > 1.2:
			state = State.RESULT
			_build_result()

func _fire() -> void:
	var base_ang = aim_dir.angle()
	for i in range(spread):
		var off = 0.0
		if spread > 1:
			off = (i - (spread - 1) / 2.0) * 0.18
		var ang = base_ang + off
		bullets.append({
			"pos": player_pos + Vector2(cos(ang), sin(ang)) * 20,
			"vel": Vector2(cos(ang), sin(ang)) * 720.0,
			"life": 1.2,
			"pierce": pierce,
		})

func _spawn_enemy() -> void:
	var side = rng.randi() % 4
	var pos = Vector2.ZERO
	if side == 0:
		pos = Vector2(rng.randf_range(ARENA.position.x, ARENA.end.x), ARENA.position.y + 10)
	elif side == 1:
		pos = Vector2(rng.randf_range(ARENA.position.x, ARENA.end.x), ARENA.end.y - 10)
	elif side == 2:
		pos = Vector2(ARENA.position.x + 10, rng.randf_range(ARENA.position.y, ARENA.end.y))
	else:
		pos = Vector2(ARENA.end.x - 10, rng.randf_range(ARENA.position.y, ARENA.end.y))
	var kinds = ["dart", "dart", "hex", "diamond", "ring"]
	var kind = kinds[rng.randi() % kinds.size()]
	var hp = 1
	var speed = 90.0
	if kind == "hex":
		hp = 3
		speed = 70.0
	elif kind == "diamond":
		hp = 2
		speed = 130.0
	elif kind == "ring":
		hp = 4
		speed = 50.0
	enemies.append({"pos": pos, "kind": kind, "hp": hp, "max_hp": hp, "speed": speed, "fire_cd": 1.0})

func _kill_enemy(e) -> void:
	score += 100 * multiplier
	multiplier = min(multiplier + 1, 9)
	highest_chain = max(highest_chain, multiplier)
	mult_timer = MULT_WINDOW
	_spawn_particles(e.pos, Color("#ff3df0"), 10)
	if e.kind == "hex":
		for i in range(2):
			var ang = i * PI
			enemies.append({"pos": e.pos, "kind": "dart", "hp": 1, "max_hp": 1, "speed": 110.0, "fire_cd": 1.0})

func _hit_player() -> void:
	lives -= 1
	invuln = 1.5
	multiplier = 1
	mult_timer = 0.0
	shake = 16.0
	flash = 0.3
	_spawn_particles(player_pos, Color("#ff2e63"), 16)

func _update_boss(delta: float) -> void:
	boss_timer += delta
	var target = Vector2(640 + sin(boss_timer * 0.8) * 300, 200 + cos(boss_timer * 0.6) * 60)
	boss_pos = boss_pos.lerp(target, delta * 2.0)
	boss_phase += delta
	if boss_phase > 1.2:
		boss_phase = 0
		var n = 12
		for i in range(n):
			var ang = i * TAU / n + boss_timer
			ebullets.append({"pos": boss_pos, "vel": Vector2(cos(ang), sin(ang)) * 160.0, "life": 5.0})
	for b in bullets:
		if b.pos.distance_to(boss_pos) < 50:
			boss_hp -= 1
			b.life = 0
			_spawn_particles(boss_pos, Color("#ffb347"), 3)
			if boss_hp <= 0:
				boss_active = false
				score += 1000 * multiplier
				_spawn_particles(boss_pos, Color("#ff3df0"), 30)
				shake = 20.0
				wave += 1
				_show_upgrade()
				return

func _spawn_particles(pos: Vector2, col: Color, n: int) -> void:
	for i in range(n):
		var ang = rng.randf() * TAU
		var sp = rng.randf_range(60, 260)
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * sp, "life": rng.randf_range(0.3, 0.7), "col": col})

func _draw() -> void:
	var shake_off = Vector2.ZERO
	if shake > 0:
		shake_off = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
	draw_set_transform(shake_off)
	draw_texture_rect(FRAME_TEX, Rect2(Vector2.ZERO, VIEW), false)
	if state == State.TITLE:
		_draw_title()
	elif state == State.ARENA_SELECT:
		_draw_select()
	elif state == State.PLAY:
		_draw_play()
	elif state == State.UPGRADE:
		_draw_play()
		_draw_upgrade()
	elif state == State.RESULT:
		_draw_result()
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1, 1, 1, flash * 0.5))
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	var pulse = 0.5 + 0.5 * sin(title_pulse * 3.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.55))
	var cx = 640
	draw_string(font, Vector2(cx - 340, 220), "NEON", HORIZONTAL_ALIGNMENT_CENTER, 680, 96, Color("#7df9ff"))
	draw_string(font, Vector2(cx - 340, 320), "ARENA", HORIZONTAL_ALIGNMENT_CENTER, 680, 96, Color("#ff3df0"))
	draw_string(font, Vector2(cx - 340, 380), "LAST PILOT STANDING", HORIZONTAL_ALIGNMENT_CENTER, 680, 28, Color(0.7, 0.9, 1.0, 0.8))
	var ship_scale = 1.0 + pulse * 0.08
	draw_set_transform(Vector2(cx, 500), 0, Vector2(ship_scale, ship_scale))
	draw_texture_rect(SHIP_TEX, Rect2(-64, -64, 128, 128), false)
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(cx - 340, 620), "PRESS ENTER TO LAUNCH", HORIZONTAL_ALIGNMENT_CENTER, 680, 32, Color(1, 1, 1, 0.6 + pulse * 0.4))
	draw_string(font, Vector2(cx - 340, 680), "WASD MOVE  /  ARROWS AIM  /  SPACE BOMB", HORIZONTAL_ALIGNMENT_CENTER, 680, 22, Color(0.6, 0.8, 1.0, 0.7))

func _draw_select() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.7))
	draw_string(font, Vector2(0, 140), "SELECT ARENA", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color("#7df9ff"))
	for i in range(3):
		var x = 200 + i * 320
		var y = 260
		var sel = i == select_sel
		var col = arena_colors[i]
		var rect = Rect2(x, y, 240, 280)
		draw_rect(rect, Color(0.05, 0.08, 0.15, 0.9))
		draw_rect(rect, col if sel else Color(col.r, col.g, col.b, 0.4), false, 4 if sel else 2)
		draw_string(font, Vector2(x, y + 60), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 240, 48, col)
		draw_string(font, Vector2(x, y + 130), arena_names[i], HORIZONTAL_ALIGNMENT_CENTER, 240, 32, Color.WHITE)
		var desc = ["OPEN FIELD", "TIGHT CORNERS", "HAZARD ZONES"][i]
		draw_string(font, Vector2(x, y + 190), desc, HORIZONTAL_ALIGNMENT_CENTER, 240, 22, Color(0.7, 0.8, 0.9))
		if sel:
			draw_string(font, Vector2(x, y + 250), "SELECTED", HORIZONTAL_ALIGNMENT_CENTER, 240, 24, col)
	draw_string(font, Vector2(0, 640), "ARROWS SELECT  /  ENTER CONFIRM  /  ESC BACK", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.6, 0.8, 1.0, 0.7))

func _draw_play() -> void:
	draw_rect(ARENA, Color(0.03, 0.05, 0.1, 0.4))
	var acol = arena_colors[arena_index]
	draw_rect(ARENA, Color(acol.r, acol.g, acol.b, 0.3), false, 3)
	if arena_index == 1:
		draw_rect(Rect2(400, 200, 80, 320), Color(0.1, 0.05, 0.2, 0.6))
		draw_rect(Rect2(800, 200, 80, 320), Color(0.1, 0.05, 0.2, 0.6))
	elif arena_index == 2:
		var hz = 0.3 + 0.2 * sin(t * 2.0)
		draw_circle(Vector2(300, 360), 80, Color(1, 0.2, 0.4, hz))
		draw_circle(Vector2(980, 360), 80, Color(1, 0.2, 0.4, hz))

	for p in particles:
		var a = p.life / 0.7
		draw_circle(p.pos, 4, Color(p.col.r, p.col.g, p.col.b, a))

	for b in bullets:
		draw_circle(b.pos, 5, Color("#7df9ff"))
		draw_circle(b.pos, 3, Color.WHITE)

	for eb in ebullets:
		draw_circle(eb.pos, 7, Color("#ff2e63"))
		draw_circle(eb.pos, 4, Color("#ffb347"))

	for e in enemies:
		var tex = DART_TEX
		if e.kind == "hex":
			tex = HEX_TEX
		elif e.kind == "diamond":
			tex = DART_TEX
		elif e.kind == "ring":
			tex = HEX_TEX
		var sz = 48
		if e.kind == "hex":
			sz = 56
		elif e.kind == "ring":
			sz = 60
		draw_texture_rect(tex, Rect2(e.pos - Vector2(sz, sz) / 2, Vector2(sz, sz)), false)
		if e.max_hp > 1:
			var hpw = 40.0 * e.hp / e.max_hp
			draw_rect(Rect2(e.pos.x - 20, e.pos.y - sz / 2 - 10, 40, 5), Color(0.2, 0.2, 0.2))
			draw_rect(Rect2(e.pos.x - 20, e.pos.y - sz / 2 - 10, hpw, 5), Color("#ffb347"))

	if boss_active:
		draw_circle(boss_pos, 60, Color(0.5, 0.1, 0.6, 0.4))
		draw_circle(boss_pos, 50, Color("#b06bff"))
		draw_circle(boss_pos, 30, Color("#1a0a2a"))
		draw_circle(boss_pos, 12, Color("#ff3df0"))
		var bw = 400.0 * boss_hp / boss_max
		draw_rect(Rect2(440, 100, 400, 16), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(440, 100, bw, 16), Color("#ff3df0"))
		draw_string(font, Vector2(440, 92), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color("#ff3df0"))

	if invuln <= 0 or int(invuln * 10) % 2 == 0:
		draw_texture_rect(SHIP_TEX, Rect2(player_pos - Vector2(32, 32), Vector2(64, 64)), false)
		var aim_end = player_pos + aim_dir * 40
		draw_line(player_pos, aim_end, Color(0.5, 1, 1, 0.5), 3)

	_draw_hud()

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 1280, 70), Color(0.02, 0.04, 0.08, 0.85))
	draw_line(Vector2(0, 70), Vector2(1280, 70), Color("#7df9ff"), 2)
	draw_string(font, Vector2(30, 46), "SCORE " + str(score), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color("#7df9ff"))
	draw_string(font, Vector2(400, 46), "WAVE " + str(wave), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color.WHITE)
	var mcol = Color("#ff3df0") if multiplier > 1 else Color(0.5, 0.5, 0.5)
	draw_string(font, Vector2(600, 46), "x" + str(multiplier), HORIZONTAL_ALIGNMENT_LEFT, 100, 32, mcol)
	if mult_timer > 0:
		var mw = 120.0 * mult_timer / MULT_WINDOW
		draw_rect(Rect2(600, 54, 120, 6), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(600, 54, mw, 6), Color("#ff3df0"))
	draw_string(font, Vector2(800, 46), "LIVES " + str(lives), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color("#ff2e63"))
	draw_string(font, Vector2(1000, 46), "BOMBS " + str(bombs), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, Color("#ffb347"))
	draw_string(font, Vector2(30, 690), "GRAZE " + str(graze), HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.6, 0.8, 1.0, 0.7))
	draw_string(font, Vector2(950, 690), "CHAIN " + str(highest_chain), HORIZONTAL_ALIGNMENT_LEFT, 300, 22, Color(0.6, 0.8, 1.0, 0.7))

func _draw_upgrade() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.75))
	draw_string(font, Vector2(0, 160), "WAVE " + str(wave) + " CLEARED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color("#7df9ff"))
	draw_string(font, Vector2(0, 210), "CHOOSE UPGRADE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.7, 0.9, 1.0, 0.8))
	for i in range(upgrade_choices.size()):
		var x = 240 + i * 280
		var y = 280
		var sel = i == upgrade_sel
		var rect = Rect2(x, y, 240, 200)
		draw_rect(rect, Color(0.05, 0.08, 0.15, 0.95))
		draw_rect(rect, Color("#ff3df0") if sel else Color(0.3, 0.5, 0.7), false, 4 if sel else 2)
		draw_string(font, Vector2(x, y + 50), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 240, 40, Color("#ffb347"))
		draw_string(font, Vector2(x, y + 120), upgrade_choices[i], HORIZONTAL_ALIGNMENT_CENTER, 240, 32, Color.WHITE)
		var desc = {"SPREAD": "WIDER SHOTS", "RAPID": "FASTER FIRE", "PIERCE": "SHOTS PIERCE", "BOMB": "+1 BOMB"}[upgrade_choices[i]]
		draw_string(font, Vector2(x, y + 170), desc, HORIZONTAL_ALIGNMENT_CENTER, 240, 22, Color(0.7, 0.8, 0.9))
	draw_string(font, Vector2(0, 560), "PRESS 1-3 OR ENTER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.6, 0.8, 1.0, 0.7))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.85))
	draw_string(font, Vector2(0, 120), "RUN COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color("#ff3df0"))
	draw_string(font, Vector2(0, 180), "ARENA: " + arena_names[arena_index], HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color("#7df9ff"))
	for i in range(result_breakdown.size()):
		var y = 260 + i * 60
		draw_string(font, Vector2(340, y), result_breakdown[i][0], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(0.7, 0.9, 1.0))
		draw_string(font, Vector2(740, y), result_breakdown[i][1], HORIZONTAL_ALIGNMENT_RIGHT, 200, 28, Color.WHITE)
	draw_string(font, Vector2(0, 560), "LEADERBOARD RANK #" + str(result_rank), HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color("#ffb347"))
	draw_string(font, Vector2(0, 640), "PRESS ENTER TO RETURN", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.6, 0.8, 1.0, 0.7))