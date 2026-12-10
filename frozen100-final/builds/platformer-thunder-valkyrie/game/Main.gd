extends Node2D

const VALKYRIE_SVG = preload("res://assets/authored/valkyrie.svg")
const INTERCEPTOR_SVG = preload("res://assets/authored/interceptor.svg")
const BOSS_SVG = preload("res://assets/authored/boss.svg")
const CRYSTAL_SVG = preload("res://assets/authored/crystal.svg")
const NEBULA_SVG = preload("res://assets/authored/nebula.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0

enum State { TITLE, HANGAR, MAP, BATTLE, RESULT }

var state: int = State.TITLE
var t: float = 0.0
var rng = RandomNumberGenerator.new()

# Persistent progression
var gold: int = 0
var ship_level: int = 1
var shield_level: int = 1
var sub_level: int = 0
var wing_level: int = 0
var unlocked_stage: int = 0
var selected_stage: int = 0

# Battle state
var player_pos = Vector2(640, 600)
var player_vel = Vector2.ZERO
var player_hp: float = 3.0
var player_max_hp: float = 3.0
var fire_cd: float = 0.0
var frenzy: float = 0.0
var invuln: float = 0.0
var bullets: Array = []
var enemies: Array = []
var pickups: Array = []
var particles: Array = []
var player_bullets: Array = []
var wave_timer: float = 0.0
var wave_index: int = 0
var boss_active: bool = false
var boss_hp: float = 0.0
var boss_max_hp: float = 0.0
var boss_phase: int = 0
var boss_pos = Vector2(640, 160)
var boss_timer: float = 0.0
var scroll_y: float = 0.0
var stars: Array = []
var run_gold: int = 0
var waves_survived: int = 0
var result_win: bool = false
var result_timer: float = 0.0
var screen_shake: float = 0.0
var flash: float = 0.0
var keys: Dictionary = {}
var hangar_sel: int = 0
var map_sel: int = 0
var title_pulse: float = 0.0

const STAGE_NAMES = ["Cygnus Drift", "Orion Veil", "Lyra Abyss"]
const STAGE_COLORS = [Color(0.4, 0.7, 1.0), Color(1.0, 0.6, 0.4), Color(0.8, 0.4, 1.0)]

func _ready() -> void:
	rng.seed = 12345
	for i in range(120):
		stars.append({
			"x": rng.randf() * VIEW_W,
			"y": rng.randf() * VIEW_H,
			"z": rng.randf_range(0.3, 1.0),
			"b": rng.randf_range(0.4, 1.0)
		})
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		start_battle(0)
	elif scenario == "boss":
		start_battle(0)
		spawn_boss()
	elif scenario == "title_flow":
		state = State.TITLE
	elif scenario == "hangar":
		gold = 500
		state = State.HANGAR
	elif scenario == "map":
		unlocked_stage = 2
		state = State.MAP
	elif scenario == "result":
		start_battle(0)
		player_hp = 0.0
		end_battle(false)

func start_battle(stage: int) -> void:
	state = State.BATTLE
	selected_stage = stage
	player_pos = Vector2(640, 600)
	player_vel = Vector2.ZERO
	player_max_hp = 2.0 + shield_level
	player_hp = player_max_hp
	fire_cd = 0.0
	frenzy = 0.0
	invuln = 1.0
	bullets.clear()
	enemies.clear()
	pickups.clear()
	particles.clear()
	player_bullets.clear()
	wave_timer = 1.0
	wave_index = 0
	boss_active = false
	boss_hp = 0.0
	boss_phase = 0
	boss_timer = 0.0
	run_gold = 0
	waves_survived = 0
	result_win = false
	result_timer = 0.0
	screen_shake = 0.0
	flash = 0.0

func spawn_boss() -> void:
	boss_active = true
	boss_max_hp = 120.0 + selected_stage * 60.0
	boss_hp = boss_max_hp
	boss_phase = 0
	boss_pos = Vector2(640, 160)
	boss_timer = 0.0
	enemies.clear()

func end_battle(win: bool) -> void:
	state = State.RESULT
	result_win = win
	result_timer = 0.0
	gold += run_gold
	if win and selected_stage >= unlocked_stage:
		unlocked_stage = min(selected_stage + 1, 2)

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k = event as InputEventKey
		if k.pressed and not k.echo:
			keys[k.physical_keycode] = true
			_handle_key(k.physical_keycode)
		elif not k.pressed:
			keys[k.physical_keycode] = false
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_handle_click(mb.position)

func _handle_key(code: int) -> void:
	if state == State.TITLE:
		if code == KEY_ENTER or code == KEY_SPACE:
			state = State.HANGAR
			hangar_sel = 0
	elif state == State.HANGAR:
		if code == KEY_UP:
			hangar_sel = max(0, hangar_sel - 1)
		elif code == KEY_DOWN:
			hangar_sel = min(3, hangar_sel + 1)
		elif code == KEY_ENTER or code == KEY_SPACE:
			_buy_upgrade(hangar_sel)
		elif code == KEY_ESCAPE:
			state = State.MAP
			map_sel = 0
	elif state == State.MAP:
		if code == KEY_LEFT:
			map_sel = max(0, map_sel - 1)
		elif code == KEY_RIGHT:
			map_sel = min(2, map_sel + 1)
		elif code == KEY_ENTER or code == KEY_SPACE:
			if map_sel <= unlocked_stage:
				start_battle(map_sel)
		elif code == KEY_ESCAPE:
			state = State.HANGAR
	elif state == State.BATTLE:
		if code == KEY_SPACE:
			pass
	elif state == State.RESULT:
		if code == KEY_ENTER or code == KEY_SPACE:
			if result_timer > 0.5:
				state = State.MAP
				map_sel = selected_stage

func _buy_upgrade(slot: int) -> void:
	var costs = [100, 150, 200, 250]
	var cost = costs[slot]
	if gold < cost:
		return
	match slot:
		0:
			if ship_level < 5:
				gold -= cost
				ship_level += 1
		1:
			if shield_level < 5:
				gold -= cost
				shield_level += 1
		2:
			if sub_level < 3:
				gold -= cost
				sub_level += 1
		3:
			if wing_level < 3:
				gold -= cost
				wing_level += 1

func _handle_click(pos: Vector2) -> void:
	if state == State.TITLE:
		state = State.HANGAR
		hangar_sel = 0
	elif state == State.HANGAR:
		for i in range(4):
			var r = Rect2(340, 200 + i * 110, 600, 90)
			if r.has_point(pos):
				hangar_sel = i
				_buy_upgrade(i)
		if Rect2(500, 640, 280, 60).has_point(pos):
			state = State.MAP
			map_sel = 0
	elif state == State.MAP:
		for i in range(3):
			var r = Rect2(200 + i * 320, 280, 260, 200)
			if r.has_point(pos):
				map_sel = i
				if i <= unlocked_stage:
					start_battle(i)
	elif state == State.RESULT:
		if result_timer > 0.5:
			state = State.MAP
			map_sel = selected_stage

func _process(delta: float) -> void:
	t += delta
	title_pulse += delta
	if state == State.BATTLE:
		_update_battle(delta)
	elif state == State.RESULT:
		result_timer += delta
		_update_particles(delta)
	queue_redraw()

func _update_battle(delta: float) -> void:
	scroll_y += delta * 120.0
	# Player movement
	var mv = Vector2.ZERO
	if keys.get(KEY_LEFT, false) or keys.get(KEY_A, false):
		mv.x -= 1
	if keys.get(KEY_RIGHT, false) or keys.get(KEY_D, false):
		mv.x += 1
	if keys.get(KEY_UP, false) or keys.get(KEY_W, false):
		mv.y -= 1
	if keys.get(KEY_DOWN, false) or keys.get(KEY_S, false):
		mv.y += 1
	if mv.length() > 0:
		mv = mv.normalized()
	player_vel = player_vel.lerp(mv * 420.0, delta * 12.0)
	player_pos += player_vel * delta
	player_pos.x = clamp(player_pos.x, 30, VIEW_W - 30)
	player_pos.y = clamp(player_pos.y, 60, VIEW_H - 40)
	# Fire
	fire_cd -= delta
	var rate = 0.12
	if frenzy > 0:
		rate = 0.06
		frenzy -= delta
	if fire_cd <= 0:
		fire_cd = rate
		_fire_player()
	# Invuln
	if invuln > 0:
		invuln -= delta
	# Wave spawning
	if not boss_active:
		wave_timer -= delta
		if wave_timer <= 0:
			_spawn_wave()
			wave_index += 1
			waves_survived = wave_index
			if wave_index >= 6:
				spawn_boss()
			else:
				wave_timer = 3.5
	# Update bullets
	for b in bullets:
		b.pos += b.vel * delta
	bullets = bullets.filter(func(b): return b.pos.y > -40 and b.pos.y < VIEW_H + 40 and b.pos.x > -40 and b.pos.x < VIEW_W + 40)
	# Player bullets
	for b in player_bullets:
		b.pos += b.vel * delta
	player_bullets = player_bullets.filter(func(b): return b.pos.y > -40 and b.pos.y < VIEW_H + 40)
	# Enemies
	for e in enemies:
		e.pos += e.vel * delta
		e.timer += delta
		if e.timer > e.fire_rate and e.pos.y > 0 and e.pos.y < VIEW_H * 0.7:
			e.timer = 0
			_enemy_fire(e)
	enemies = enemies.filter(func(e): return e.pos.y < VIEW_H + 80 and e.hp > 0)
	# Boss
	if boss_active:
		_update_boss(delta)
	# Collisions: player bullets vs enemies
	for pb in player_bullets:
		for e in enemies:
			if e.hp > 0 and pb.pos.distance_to(e.pos) < e.radius + 6:
				e.hp -= pb.dmg
				pb.pos.y = -100
				_spawn_hit_particles(e.pos, Color(1, 0.8, 0.3))
				if e.hp <= 0:
					run_gold += e.gold
					_spawn_explosion(e.pos, Color(1, 0.5, 0.2))
					if e.elite:
						pickups.append({"pos": e.pos, "vel": Vector2(0, 60), "t": 0.0})
		if boss_active and pb.pos.distance_to(boss_pos) < 70:
			boss_hp -= pb.dmg
			pb.pos.y = -100
			_spawn_hit_particles(pb.pos, Color(1, 0.4, 0.8))
			if boss_hp <= 0:
				_spawn_explosion(boss_pos, Color(1, 0.3, 0.6))
				_spawn_explosion(boss_pos + Vector2(40, 20), Color(1, 0.6, 0.2))
				_spawn_explosion(boss_pos + Vector2(-40, -20), Color(1, 0.8, 0.4))
				run_gold += 500
				end_battle(true)
				return
	# Collisions: enemy bullets vs player
	if invuln <= 0:
		for b in bullets:
			if b.pos.distance_to(player_pos) < 8:
				player_hp -= 1.0
				invuln = 1.5
				screen_shake = 12.0
				flash = 0.4
				_spawn_explosion(player_pos, Color(1, 0.3, 0.3))
				if player_hp <= 0:
					end_battle(false)
					return
				break
	# Pickups
	for p in pickups:
		p.pos += p.vel * delta
		p.t += delta
		if frenzy > 0:
			var d = player_pos - p.pos
			if d.length() < 300:
				p.pos += d.normalized() * 400 * delta
		if p.pos.distance_to(player_pos) < 30:
			p.pos.y = -100
			frenzy = 5.0
			run_gold += 20
			_spawn_hit_particles(p.pos, Color(1, 0.3, 0.5))
	pickups = pickups.filter(func(p): return p.pos.y < VIEW_H + 40)
	_update_particles(delta)
	if screen_shake > 0:
		screen_shake -= delta * 40
	if flash > 0:
		flash -= delta

func _fire_player() -> void:
	var dmg = 1.0 + ship_level * 0.5
	player_bullets.append({"pos": player_pos + Vector2(-8, -20), "vel": Vector2(0, -900), "dmg": dmg})
	player_bullets.append({"pos": player_pos + Vector2(8, -20), "vel": Vector2(0, -900), "dmg": dmg})
	if sub_level >= 1:
		player_bullets.append({"pos": player_pos + Vector2(-20, -10), "vel": Vector2(-200, -800), "dmg": dmg * 0.6})
		player_bullets.append({"pos": player_pos + Vector2(20, -10), "vel": Vector2(200, -800), "dmg": dmg * 0.6})
	if sub_level >= 2:
		player_bullets.append({"pos": player_pos + Vector2(-30, 0), "vel": Vector2(-350, -700), "dmg": dmg * 0.5})
		player_bullets.append({"pos": player_pos + Vector2(30, 0), "vel": Vector2(350, -700), "dmg": dmg * 0.5})
	if wing_level >= 1:
		player_bullets.append({"pos": player_pos + Vector2(-50, 10), "vel": Vector2(0, -850), "dmg": dmg * 0.7})
		player_bullets.append({"pos": player_pos + Vector2(50, 10), "vel": Vector2(0, -850), "dmg": dmg * 0.7})
	if wing_level >= 2:
		player_bullets.append({"pos": player_pos + Vector2(-60, 20), "vel": Vector2(-100, -800), "dmg": dmg * 0.5})
		player_bullets.append({"pos": player_pos + Vector2(60, 20), "vel": Vector2(100, -800), "dmg": dmg * 0.5})

func _spawn_wave() -> void:
	var count = 3 + wave_index
	var pattern = wave_index % 3
	for i in range(count):
		var x = 200 + (VIEW_W - 400) * (float(i) / max(1, count - 1))
		var e = {
			"pos": Vector2(x, -40 - i * 30),
			"vel": Vector2(0, 80 + wave_index * 10),
			"hp": 3.0 + wave_index,
			"radius": 24.0,
			"timer": 0.0,
			"fire_rate": 1.2,
			"pattern": pattern,
			"gold": 10,
			"elite": (i == count / 2 and wave_index >= 2)
		}
		enemies.append(e)

func _enemy_fire(e: Dictionary) -> void:
	var base_angle = (player_pos - e.pos).angle()
	match e.pattern:
		0:
			for i in range(3):
				var a = base_angle + (i - 1) * 0.25
				bullets.append({"pos": e.pos, "vel": Vector2(cos(a), sin(a)) * 220, "color": Color(1, 0.4, 0.4)})
		1:
			for i in range(8):
				var a = TAU * i / 8.0 + e.timer
				bullets.append({"pos": e.pos, "vel": Vector2(cos(a), sin(a)) * 180, "color": Color(1, 0.6, 0.2)})
		2:
			for i in range(5):
				var a = base_angle + (i - 2) * 0.15
				bullets.append({"pos": e.pos, "vel": Vector2(cos(a), sin(a)) * 260, "color": Color(1, 0.3, 0.6)})

func _update_boss(delta: float) -> void:
	boss_timer += delta
	var hp_ratio = boss_hp / boss_max_hp
	if hp_ratio < 0.5 and boss_phase == 0:
		boss_phase = 1
		boss_timer = 0
	if hp_ratio < 0.25 and boss_phase == 1:
		boss_phase = 2
		boss_timer = 0
	boss_pos.x = 640 + sin(t * 0.8) * 300
	boss_pos.y = 160 + sin(t * 1.3) * 30
	var rate = 0.5 - boss_phase * 0.1
	if boss_timer > rate:
		boss_timer = 0
		var base = (player_pos - boss_pos).angle()
		if boss_phase == 0:
			for i in range(12):
				var a = TAU * i / 12.0 + t
				bullets.append({"pos": boss_pos, "vel": Vector2(cos(a), sin(a)) * 200, "color": Color(1, 0.3, 0.8)})
		elif boss_phase == 1:
			for i in range(5):
				var a = base + (i - 2) * 0.2
				bullets.append({"pos": boss_pos, "vel": Vector2(cos(a), sin(a)) * 280, "color": Color(1, 0.5, 0.3)})
			for i in range(8):
				var a2 = TAU * i / 8.0 - t
				bullets.append({"pos": boss_pos, "vel": Vector2(cos(a2), sin(a2)) * 160, "color": Color(1, 0.3, 0.8)})
		else:
			for i in range(16):
				var a = TAU * i / 16.0 + t * 1.5
				bullets.append({"pos": boss_pos, "vel": Vector2(cos(a), sin(a)) * 240, "color": Color(1, 0.2, 0.6)})
			for i in range(3):
				var a = base + (i - 1) * 0.3
				bullets.append({"pos": boss_pos, "vel": Vector2(cos(a), sin(a)) * 320, "color": Color(1, 0.8, 0.2)})

func _spawn_hit_particles(pos: Vector2, col: Color) -> void:
	for i in range(4):
		var a = rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(50, 150), "life": 0.3, "max": 0.3, "col": col, "size": 4.0})

func _spawn_explosion(pos: Vector2, col: Color) -> void:
	for i in range(16):
		var a = rng.randf() * TAU
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * rng.randf_range(80, 300), "life": 0.6, "max": 0.6, "col": col, "size": rng.randf_range(4, 10)})

func _update_particles(delta: float) -> void:
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.95
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _draw() -> void:
	var font = ThemeDB.fallback_font
	# Background
	draw_texture_rect(NEBULA_SVG, Rect2(0, 0, VIEW_W, VIEW_H), false)
	_draw_stars()
	match state:
		State.TITLE:
			_draw_title(font)
		State.HANGAR:
			_draw_hangar(font)
		State.MAP:
			_draw_map(font)
		State.BATTLE:
			_draw_battle(font)
		State.RESULT:
			_draw_battle(font)
			_draw_result(font)

func _draw_stars() -> void:
	for s in stars:
		var y = fmod(s.y + scroll_y * s.z, VIEW_H)
		var c = Color(1, 1, 1, s.b)
		draw_circle(Vector2(s.x, y), 1.5 + s.z * 1.5, c)

func _draw_title(font: Font) -> void:
	var cx = VIEW_W / 2
	# Ship illustration
	var ship_scale = 1.5 + sin(title_pulse * 2) * 0.05
	draw_set_transform(Vector2(cx, 280), 0, Vector2(ship_scale, ship_scale))
	draw_texture(VALKYRIE_SVG, Vector2(-64, -80))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Title text
	draw_string(font, Vector2(cx - 280, 460), "THUNDER VALKYRIE", HORIZONTAL_ALIGNMENT_CENTER, 560, 64, Color(0.6, 0.9, 1.0))
	draw_string(font, Vector2(cx - 280, 500), "THUNDER VALKYRIE", HORIZONTAL_ALIGNMENT_CENTER, 560, 64, Color(1, 1, 1))
	draw_string(font, Vector2(cx - 200, 550), "A bullet-hell starfighter", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(0.7, 0.8, 1.0))
	# Prompt
	var pulse = 0.6 + sin(title_pulse * 3) * 0.4
	draw_string(font, Vector2(cx - 200, 640), "PRESS ENTER TO LAUNCH", HORIZONTAL_ALIGNMENT_CENTER, 400, 32, Color(1, 0.9, 0.4, pulse))
	draw_string(font, Vector2(cx - 200, 690), "Arrow keys / WASD to move  •  Auto-fire", HORIZONTAL_ALIGNMENT_CENTER, 400, 20, Color(0.6, 0.7, 0.9))

func _draw_hangar(font: Font) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.02, 0.08, 0.7))
	draw_string(font, Vector2(340, 100), "HANGAR", HORIZONTAL_ALIGNMENT_LEFT, 600, 48, Color(0.6, 0.9, 1.0))
	draw_string(font, Vector2(340, 140), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 600, 28, Color(1, 0.9, 0.3))
	var labels = ["Starfighter Lv %d" % ship_level, "Shield Lv %d" % shield_level, "Sub-Weapon Lv %d" % sub_level, "Wingman Lv %d" % wing_level]
	var costs = [100, 150, 200, 250]
	for i in range(4):
		var r = Rect2(340, 200 + i * 110, 600, 90)
		var sel = i == hangar_sel
		draw_rect(r, Color(0.1, 0.15, 0.3, 0.9) if sel else Color(0.05, 0.08, 0.15, 0.8))
		draw_rect(r, Color(0.4, 0.8, 1.0) if sel else Color(0.2, 0.3, 0.5), false, 3)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 40), labels[i], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(1, 1, 1))
		var maxed = (i == 0 and ship_level >= 5) or (i == 1 and shield_level >= 5) or (i == 2 and sub_level >= 3) or (i == 3 and wing_level >= 3)
		if maxed:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 72), "MAXED", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.5, 1, 0.5))
		else:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 72), "Cost: %d gold" % costs[i], HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(1, 0.8, 0.3))
	# Deploy button
	var br = Rect2(500, 640, 280, 60)
	draw_rect(br, Color(0.2, 0.5, 0.3, 0.9))
	draw_rect(br, Color(0.5, 1, 0.6), false, 3)
	draw_string(font, Vector2(500, 680), "DEPLOY  [ENTER]", HORIZONTAL_ALIGNMENT_CENTER, 280, 28, Color(1, 1, 1))
	draw_string(font, Vector2(340, 180), "UP/DOWN select  •  ENTER buy  •  ESC to map", HORIZONTAL_ALIGNMENT_LEFT, 600, 20, Color(0.6, 0.7, 0.9))

func _draw_map(font: Font) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.02, 0.08, 0.7))
	draw_string(font, Vector2(200, 100), "SECTOR MAP", HORIZONTAL_ALIGNMENT_LEFT, 880, 48, Color(0.6, 0.9, 1.0))
	draw_string(font, Vector2(200, 150), "Gold: %d" % gold, HORIZONTAL_ALIGNMENT_LEFT, 880, 28, Color(1, 0.9, 0.3))
	for i in range(3):
		var r = Rect2(200 + i * 320, 280, 260, 200)
		var locked = i > unlocked_stage
		var sel = i == map_sel
		var col = STAGE_COLORS[i]
		draw_rect(r, Color(col.r * 0.2, col.g * 0.2, col.b * 0.3, 0.9) if not locked else Color(0.1, 0.1, 0.15, 0.8))
		draw_rect(r, col if sel else Color(col.r * 0.5, col.g * 0.5, col.b * 0.5), false, 4)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 50), STAGE_NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, 220, 28, Color(1, 1, 1) if not locked else Color(0.4, 0.4, 0.5))
		if locked:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 120), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, 220, 32, Color(0.6, 0.3, 0.3))
		else:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 120), "Stage %d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 220, 24, Color(0.8, 0.9, 1.0))
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 160), "ENTER to deploy", HORIZONTAL_ALIGNMENT_LEFT, 220, 20, Color(0.6, 0.8, 1.0))
	draw_string(font, Vector2(200, 560), "LEFT/RIGHT select  •  ENTER deploy  •  ESC hangar", HORIZONTAL_ALIGNMENT_LEFT, 880, 22, Color(0.6, 0.7, 0.9))

func _draw_battle(font: Font) -> void:
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-screen_shake, screen_shake), rng.randf_range(-screen_shake, screen_shake))
	draw_set_transform(shake, 0, Vector2.ONE)
	# Enemies
	for e in enemies:
		draw_set_transform(e.pos + shake, 0, Vector2(0.8, 0.8))
		draw_texture(INTERCEPTOR_SVG, Vector2(-48, -48))
		draw_set_transform(shake, 0, Vector2.ONE)
	# Boss
	if boss_active:
		draw_set_transform(boss_pos + shake, 0, Vector2(1.0, 1.0))
		draw_texture(BOSS_SVG, Vector2(-160, -100))
		draw_set_transform(shake, 0, Vector2.ONE)
	# Player bullets
	for b in player_bullets:
		draw_rect(Rect2(b.pos.x - 3, b.pos.y - 12, 6, 16), Color(0.5, 1, 1))
		draw_rect(Rect2(b.pos.x - 1, b.pos.y - 12, 2, 16), Color(1, 1, 1))
	# Enemy bullets
	for b in bullets:
		draw_circle(b.pos, 7, b.color)
		draw_circle(b.pos, 4, Color(1, 1, 1, 0.8))
	# Pickups
	for p in pickups:
		draw_set_transform(p.pos + shake, 0, Vector2(0.8, 0.8))
		draw_texture(CRYSTAL_SVG, Vector2(-24, -24))
		draw_set_transform(shake, 0, Vector2.ONE)
	# Particles
	for p in particles:
		var a = p.life / p.max
		draw_circle(p.pos, p.size * a, Color(p.col.r, p.col.g, p.col.b, a))
	# Player
	if invuln <= 0 or fmod(t, 0.15) < 0.08:
		draw_set_transform(player_pos + shake, 0, Vector2(0.7, 0.7))
		draw_texture(VALKYRIE_SVG, Vector2(-64, -80))
		draw_set_transform(shake, 0, Vector2.ONE)
	# Hitbox
	draw_circle(player_pos + shake, 5, Color(1, 1, 1, 0.9))
	draw_circle(player_pos + shake, 3, Color(0.5, 1, 1))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Flash
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 0.2, 0.2, flash * 0.5))
	# HUD
	_draw_hud(font)

func _draw_hud(font: Font) -> void:
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 50), Color(0.02, 0.02, 0.1, 0.85))
	draw_rect(Rect2(0, 48, VIEW_W, 3), Color(0.3, 0.6, 1.0))
	# HP
	draw_string(font, Vector2(20, 34), "HULL", HORIZONTAL_ALIGNMENT_LEFT, 100, 22, Color(0.7, 0.9, 1.0))
	for i in range(int(player_max_hp)):
		var c = Color(0.3, 1, 0.5) if i < player_hp else Color(0.3, 0.1, 0.1)
		draw_rect(Rect2(100 + i * 40, 14, 32, 22), c)
		draw_rect(Rect2(100 + i * 40, 14, 32, 22), Color(0.5, 0.8, 1.0), false, 2)
	# Gold
	draw_string(font, Vector2(VIEW_W - 300, 34), "GOLD %d" % run_gold, HORIZONTAL_ALIGNMENT_RIGHT, 280, 24, Color(1, 0.9, 0.3))
	# Frenzy
	if frenzy > 0:
		draw_string(font, Vector2(VIEW_W / 2 - 100, 34), "FRENZY!", HORIZONTAL_ALIGNMENT_CENTER, 200, 26, Color(1, 0.4, 0.8))
	# Boss HP
	if boss_active:
		var bw = 600.0
		var bx = (VIEW_W - bw) / 2
		draw_rect(Rect2(bx, 60, bw, 20), Color(0.1, 0.05, 0.15))
		draw_rect(Rect2(bx, 60, bw * (boss_hp / boss_max_hp), 20), Color(1, 0.3, 0.6))
		draw_rect(Rect2(bx, 60, bw, 20), Color(0.8, 0.5, 1.0), false, 2)
		draw_string(font, Vector2(bx, 100), "DREADNOUGHT", HORIZONTAL_ALIGNMENT_CENTER, bw, 20, Color(1, 0.7, 0.9))
	# Wave indicator
	if not boss_active:
		draw_string(font, Vector2(VIEW_W / 2 - 100, 34), "WAVE %d" % (wave_index + 1), HORIZONTAL_ALIGNMENT_CENTER, 200, 22, Color(0.7, 0.9, 1.0))

func _draw_result(font: Font) -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.6))
	var r = Rect2(340, 180, 600, 360)
	draw_rect(r, Color(0.05, 0.08, 0.2, 0.95))
	draw_rect(r, Color(0.4, 0.8, 1.0), false, 4)
	var title = "STAGE CLEAR" if result_win else "HULL BREACH"
	var col = Color(0.5, 1, 0.6) if result_win else Color(1, 0.4, 0.4)
	draw_string(font, Vector2(340, 250), title, HORIZONTAL_ALIGNMENT_CENTER, 600, 48, col)
	draw_string(font, Vector2(340, 320), "Gold earned: %d" % run_gold, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(340, 370), "Waves survived: %d" % waves_survived, HORIZONTAL_ALIGNMENT_CENTER, 600, 28, Color(0.8, 0.9, 1.0))
	if result_win:
		draw_string(font, Vector2(340, 420), "Next stage unlocked!", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.5, 1, 0.6))
	if result_timer > 0.5:
		var pulse = 0.6 + sin(t * 3) * 0.4
		draw_string(font, Vector2(340, 500), "PRESS ENTER TO CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(1, 1, 1, pulse))