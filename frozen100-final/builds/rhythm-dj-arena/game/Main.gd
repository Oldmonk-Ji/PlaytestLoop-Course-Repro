extends Node2D

const STAGE = preload("res://assets/authored/stage.svg")
const F_VOLT = preload("res://assets/authored/fighter_volt.svg")
const F_EMBER = preload("res://assets/authored/fighter_ember.svg")
const F_VELVET = preload("res://assets/authored/fighter_velvet.svg")
const F_RHYME = preload("res://assets/authored/fighter_rhyme.svg")

const LANE_KEYS = [KEY_A, KEY_S, KEY_D]
const LANE_NAMES = ["A", "S", "D"]
const LANE_COLORS = [Color("#25e6ff"), Color("#ff3df0"), Color("#ffd23d")]

const CHARS = [
	{"name": "VOLT", "theme": "ELECTRONIC", "tex": F_VOLT, "color": Color("#25e6ff"), "special": "BASS WAVE", "desc": "Surging synth pulses"},
	{"name": "EMBER", "theme": "ROCK", "tex": F_EMBER, "color": Color("#ff8a3d"), "special": "CHORD BLAST", "desc": "Crushing power chords"},
	{"name": "VELVET", "theme": "JAZZ", "tex": F_VELVET, "color": Color("#b23dff"), "special": "TREBLE SPIKE", "desc": "Silky sharp riffs"},
	{"name": "RHYME", "theme": "HIP-HOP", "tex": F_RHYME, "color": Color("#3dff8a"), "special": "BASS WAVE", "desc": "Heavy beat drops"},
]

var state = "title"
var t = 0.0
var font = null

var selected_char = 0
var mode = "versus"
var arcade_index = 0

var player_char = 0
var enemy_char = 1
var player_hp = 100.0
var enemy_hp = 100.0
var player_charge = 0.0
var enemy_charge = 0.0
var player_combo = 0
var enemy_combo = 0
var player_score = 0
var enemy_score = 0
var round_num = 1
var round_timer = 0.0
var interlude_timer = 0.0
var tempo = 1.0

var notes = []
var projectiles = []
var particles = []
var note_spawn_timer = 0.0
var note_spawn_interval = 0.9
var hit_flash = 0.0
var enemy_hit_flash = 0.0
var player_dodge_flash = 0.0
var enemy_dodge_flash = 0.0
var message = ""
var message_timer = 0.0
var rng = RandomNumberGenerator.new()

var enemy_attack_timer = 0.0
var enemy_attack_interval = 3.5

var title_buttons = []
var select_buttons = []
var result_buttons = []

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_setup_buttons()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		_start_battle(0, 1, "versus")
	elif scenario == "arcade":
		_start_battle(0, 1, "arcade")
	elif scenario == "near_victory":
		_start_battle(0, 1, "versus")
		enemy_hp = 15.0
		player_charge = 80.0
	elif scenario == "select":
		state = "select"

func _setup_buttons():
	title_buttons = [
		{"rect": Rect2(490, 400, 300, 64), "label": "VERSUS", "action": "versus"},
		{"rect": Rect2(490, 480, 300, 64), "label": "ARCADE", "action": "arcade"},
	]
	select_buttons = []
	for i in range(4):
		select_buttons.append({"rect": Rect2(80 + i * 290, 480, 260, 120), "index": i})
	result_buttons = [
		{"rect": Rect2(490, 520, 300, 64), "label": "CONTINUE", "action": "continue"},
	]

func _start_battle(pc, ec, m):
	player_char = pc
	enemy_char = ec
	mode = m
	player_hp = 100.0
	enemy_hp = 100.0
	player_charge = 0.0
	enemy_charge = 0.0
	player_combo = 0
	enemy_combo = 0
	player_score = 0
	enemy_score = 0
	round_num = 1
	tempo = 1.0
	notes.clear()
	projectiles.clear()
	particles.clear()
	note_spawn_timer = 0.0
	enemy_attack_timer = 2.0
	state = "battle"
	message = "ROUND 1"
	message_timer = 1.5

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "select"
			elif kc == KEY_1:
				_start_battle(0, 1, "versus")
			elif kc == KEY_2:
				_start_battle(0, 1, "arcade")
		elif state == "select":
			if kc >= KEY_1 and kc <= KEY_4:
				selected_char = kc - KEY_1
			elif kc == KEY_LEFT:
				selected_char = (selected_char + 3) % 4
			elif kc == KEY_RIGHT:
				selected_char = (selected_char + 1) % 4
			elif kc == KEY_ENTER or kc == KEY_SPACE:
				_start_battle(selected_char, (selected_char + 1) % 4, "versus")
			elif kc == KEY_ESCAPE:
				state = "title"
		elif state == "battle":
			_handle_battle_key(kc)
		elif state == "result":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "title"
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp = event.position
		if state == "title":
			for b in title_buttons:
				if b.rect.has_point(mp):
					if b.action == "versus":
						state = "select"
					else:
						_start_battle(0, 1, "arcade")
		elif state == "select":
			for b in select_buttons:
				if b.rect.has_point(mp):
					selected_char = b.index
			if Rect2(490, 620, 300, 64).has_point(mp):
				_start_battle(selected_char, (selected_char + 1) % 4, "versus")
		elif state == "result":
			for b in result_buttons:
				if b.rect.has_point(mp):
					state = "title"

func _handle_battle_key(kc):
	if state != "battle":
		return
	if kc == KEY_SPACE:
		_try_attack()
		return
	for i in range(3):
		if kc == LANE_KEYS[i]:
			_hit_lane(i)
			return

func _hit_lane(lane):
	var best = -1
	var best_dist = 999.0
	for i in range(notes.size()):
		var n = notes[i]
		if n.lane == lane and not n.hit and not n.missed:
			var d = abs(n.y - 560.0)
			if d < best_dist:
				best_dist = d
				best = i
	if best >= 0 and best_dist < 70.0:
		var n = notes[best]
		n.hit = true
		player_combo += 1
		player_charge = min(100.0, player_charge + 12.0)
		player_score += 10 + player_combo * 2
		_spawn_particles(n.x, n.y, LANE_COLORS[lane], 8)
		hit_flash = 0.15
		if player_combo >= 5 and player_combo % 5 == 0:
			message = "COMBO x%d!" % player_combo
			message_timer = 0.8
	else:
		player_combo = 0
		player_charge = max(0.0, player_charge - 5.0)
		_spawn_particles(640.0, 560.0, Color("#ff3d3d"), 4)

func _try_attack():
	if player_charge >= 30.0:
		var power = 1.0 + player_combo * 0.15
		var dmg = 8.0 * power
		player_charge -= 30.0
		projectiles.append({"x": 400.0, "y": 300.0, "vx": 420.0, "dmg": dmg, "owner": "player", "color": CHARS[player_char].color, "trail": []})
		message = "ATTACK!"
		message_timer = 0.6
		_spawn_particles(400.0, 300.0, CHARS[player_char].color, 12)

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if hit_flash > 0:
		hit_flash -= delta
	if enemy_hit_flash > 0:
		enemy_hit_flash -= delta
	if player_dodge_flash > 0:
		player_dodge_flash -= delta
	if enemy_dodge_flash > 0:
		enemy_dodge_flash -= delta
	if state == "battle":
		_update_battle(delta)
	elif state == "interlude":
		interlude_timer -= delta
		if interlude_timer <= 0:
			_next_round()
	_update_particles(delta)
	queue_redraw()

func _update_battle(delta):
	note_spawn_timer -= delta
	if note_spawn_timer <= 0:
		note_spawn_timer = note_spawn_interval / tempo
		var lane = rng.randi() % 3
		notes.append({"lane": lane, "y": -40.0, "x": 0.0, "hit": false, "missed": false, "speed": 280.0 * tempo})
	for n in notes:
		n.y += n.speed * delta
		if n.y > 640.0 and not n.hit and not n.missed:
			n.missed = true
			player_combo = 0
			player_charge = max(0.0, player_charge - 3.0)
	notes = notes.filter(func(n): return n.y < 700.0 and not (n.hit and n.y > 600.0))
	enemy_attack_timer -= delta
	if enemy_attack_timer <= 0:
		enemy_attack_timer = enemy_attack_interval / tempo
		if enemy_charge >= 30.0:
			enemy_charge -= 30.0
			projectiles.append({"x": 880.0, "y": 300.0, "vx": -380.0, "dmg": 7.0, "owner": "enemy", "color": CHARS[enemy_char].color, "trail": []})
		else:
			enemy_charge = min(100.0, enemy_charge + 25.0)
	for p in projectiles:
		p.x += p.vx * delta
		p.trail.append(Vector2(p.x, p.y))
		if p.trail.size() > 8:
			p.trail.pop_front()
		if p.owner == "player" and p.x > 820.0:
			enemy_hp -= p.dmg
			enemy_hit_flash = 0.3
			_spawn_particles(880.0, 300.0, p.color, 16)
			p.x = 9999.0
		elif p.owner == "enemy" and p.x < 460.0:
			player_hp -= p.dmg
			hit_flash = 0.3
			_spawn_particles(400.0, 300.0, p.color, 16)
			p.x = -9999.0
	projectiles = projectiles.filter(func(p): return p.x > -100.0 and p.x < 1400.0)
	if player_hp <= 0 or enemy_hp <= 0:
		_end_round()
	if player_charge < 100.0:
		player_charge = min(100.0, player_charge + 2.0 * delta)
	if enemy_charge < 100.0:
		enemy_charge = min(100.0, enemy_charge + 8.0 * delta)

func _end_round():
	if enemy_hp <= 0:
		player_score += 1
		message = "ROUND WON!"
	else:
		enemy_score += 1
		message = "ROUND LOST!"
	message_timer = 2.0
	if player_score >= 2 or enemy_score >= 2:
		state = "result"
	else:
		state = "interlude"
		interlude_timer = 2.5

func _next_round():
	round_num += 1
	tempo = 1.0 + (round_num - 1) * 0.25
	player_hp = 100.0
	enemy_hp = 100.0
	player_charge = 0.0
	enemy_charge = 0.0
	player_combo = 0
	enemy_combo = 0
	notes.clear()
	projectiles.clear()
	note_spawn_timer = 0.0
	enemy_attack_timer = 2.0
	state = "battle"
	message = "ROUND %d" % round_num
	message_timer = 1.5

func _spawn_particles(x, y, color, count):
	for i in range(count):
		var ang = rng.randf() * TAU
		var spd = 80.0 + rng.randf() * 200.0
		particles.append({"x": x, "y": y, "vx": cos(ang) * spd, "vy": sin(ang) * spd, "life": 0.6, "color": color, "size": 3.0 + rng.randf() * 5.0})

func _update_particles(delta):
	for p in particles:
		p.x += p.vx * delta
		p.y += p.vy * delta
		p.vy += 200.0 * delta
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	draw_texture_rect(STAGE, Rect2(0, 0, 1280, 720), false)
	if state == "title":
		_draw_title()
	elif state == "select":
		_draw_select()
	elif state == "battle" or state == "interlude":
		_draw_battle()
	elif state == "result":
		_draw_result()

func _draw_title():
	var pulse = 0.5 + 0.5 * sin(t * 3.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.0, 0.12, 0.55))
	for i in range(16):
		var h = 60.0 + 120.0 * abs(sin(t * 2.0 + i * 0.5))
		var x = 40.0 + i * 78.0
		var c = Color("#ff3df0") if i % 2 == 0 else Color("#25e6ff")
		c.a = 0.35
		draw_rect(Rect2(x, 720.0 - h, 50.0, h), c)
	draw_string(font, Vector2(0, 200), "NEON BEATDOWN", HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, Color("#ff3df0"))
	draw_string(font, Vector2(0, 260), "RHYTHM DJ ARENA", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color("#25e6ff"))
	draw_string(font, Vector2(0, 320), "Hit notes. Charge up. Drop the beat.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.9, 0.85, 1.0))
	for b in title_buttons:
		var active = b.rect.has_point(get_local_mouse_position())
		_draw_button(b.rect, b.label, active, Color("#ff3df0"))
	draw_string(font, Vector2(0, 600), "ENTER: Select  |  1: Versus  2: Arcade", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.7, 0.65, 0.85))
	draw_string(font, Vector2(0, 660), "A S D: Hit notes  |  SPACE: Attack", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.6, 0.55, 0.75))

func _draw_select():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.0, 0.12, 0.7))
	draw_string(font, Vector2(0, 70), "CHOOSE YOUR FIGHTER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 52, Color("#ff3df0"))
	for i in range(4):
		var b = select_buttons[i]
		var sel = i == selected_char
		var c = CHARS[i].color
		var border = c if sel else Color(0.3, 0.25, 0.4)
		draw_rect(b.rect, Color(0.08, 0.03, 0.15, 0.9))
		draw_rect(b.rect, border, false, 4.0 if sel else 2.0)
		draw_texture_rect(CHARS[i].tex, Rect2(b.rect.position.x + 70, b.rect.position.y - 180, 120, 164), false)
		draw_string(font, Vector2(b.rect.position.x, b.rect.position.y + 40), CHARS[i].name, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, 32, c)
		draw_string(font, Vector2(b.rect.position.x, b.rect.position.y + 72), CHARS[i].theme, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, 20, Color(0.8, 0.75, 0.9))
		draw_string(font, Vector2(b.rect.position.x, b.rect.position.y + 100), CHARS[i].special, HORIZONTAL_ALIGNMENT_CENTER, b.rect.size.x, 18, Color(0.6, 0.55, 0.75))
	var sc = CHARS[selected_char]
	draw_string(font, Vector2(0, 400), "%s - %s" % [sc.name, sc.desc], HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, sc.color)
	_draw_button(Rect2(490, 620, 300, 64), "FIGHT!", true, sc.color)
	draw_string(font, Vector2(0, 710), "LEFT/RIGHT or 1-4 to select  |  ENTER to fight  |  ESC to back", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(0.6, 0.55, 0.75))

func _draw_battle():
	var pc = CHARS[player_char]
	var ec = CHARS[enemy_char]
	# Health bars
	_draw_health_bar(Rect2(40, 30, 500, 36), player_hp / 100.0, pc.color, pc.name, false)
	_draw_health_bar(Rect2(740, 30, 500, 36), enemy_hp / 100.0, ec.color, ec.name, true)
	# Charge meters
	_draw_charge_meter(Rect2(40, 80, 500, 20), player_charge / 100.0, pc.color)
	_draw_charge_meter(Rect2(740, 80, 500, 20), enemy_charge / 100.0, ec.color)
	# Score
	draw_string(font, Vector2(0, 130), "%d - %d" % [player_score, enemy_score], HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color("#ffd23d"))
	draw_string(font, Vector2(0, 160), "ROUND %d" % round_num, HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.8, 0.75, 0.9))
	# Fighters
	var pflash = hit_flash > 0
	var eflash = enemy_hit_flash > 0
	var pcol = Color(1, 0.3, 0.3) if pflash else Color.WHITE
	var ecol = Color(1, 0.3, 0.3) if eflash else Color.WHITE
	draw_texture_rect(pc.tex, Rect2(280, 200, 180, 245), false, pcol)
	draw_texture_rect(ec.tex, Rect2(820, 200, 180, 245), false, ecol)
	# Note highways
	_draw_highway(40, 200, 500, 400, pc.color)
	_draw_highway(740, 200, 500, 400, ec.color)
	# Notes
	for n in notes:
		if n.hit or n.missed:
			continue
		var hx = 40.0 + n.lane * 166.0 + 83.0
		var c = LANE_COLORS[n.lane]
		draw_rect(Rect2(hx - 50, n.y - 14, 100, 28), c)
		draw_rect(Rect2(hx - 50, n.y - 14, 100, 28), Color.WHITE, false, 2.0)
	# Hit line
	draw_rect(Rect2(40, 548, 500, 6), Color("#ffd23d"))
	draw_rect(Rect2(740, 548, 500, 6), Color("#ffd23d"))
	# Lane labels
	for i in range(3):
		var lx = 40.0 + i * 166.0 + 83.0
		draw_string(font, Vector2(lx - 30, 590), LANE_NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 60, 28, LANE_COLORS[i])
	# Projectiles
	for p in projectiles:
		for j in range(p.trail.size()):
			var tp = p.trail[j]
			var a = float(j) / p.trail.size() * 0.5
			draw_circle(tp, 8.0 + j * 2.0, Color(p.color.r, p.color.g, p.color.b, a))
		draw_circle(Vector2(p.x, p.y), 22.0, p.color)
		draw_circle(Vector2(p.x, p.y), 14.0, Color.WHITE)
	# Particles
	for p in particles:
		var a = p.life / 0.6
		draw_circle(Vector2(p.x, p.y), p.size, Color(p.color.r, p.color.g, p.color.b, a))
	# Combo
	if player_combo > 0:
		draw_string(font, Vector2(40, 660), "COMBO x%d" % player_combo, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color("#ffd23d"))
	# Message
	if message_timer > 0:
		var a = min(1.0, message_timer * 2.0)
		draw_string(font, Vector2(0, 360), message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color(1, 1, 1, a))
	# Controls hint
	draw_string(font, Vector2(0, 700), "A S D: Hit notes  |  SPACE: Attack (30 charge)", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(0.6, 0.55, 0.75))
	if state == "interlude":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.0, 0.12, 0.6))
		draw_string(font, Vector2(0, 320), "ROUND %d" % (round_num + 1), HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color("#ff3df0"))
		draw_string(font, Vector2(0, 380), "TEMPO UP!", HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color("#25e6ff"))

func _draw_health_bar(rect, ratio, color, name, right):
	draw_rect(rect, Color(0.1, 0.05, 0.15))
	var fill_w = rect.size.x * clamp(ratio, 0.0, 1.0)
	if right:
		draw_rect(Rect2(rect.position.x + rect.size.x - fill_w, rect.position.y, fill_w, rect.size.y), color)
	else:
		draw_rect(Rect2(rect.position.x, rect.position.y, fill_w, rect.size.y), color)
	draw_rect(rect, Color(0.5, 0.4, 0.6), false, 3.0)
	var align = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, Vector2(rect.position.x, rect.position.y - 6), name, align, rect.size.x, 24, color)

func _draw_charge_meter(rect, ratio, color):
	draw_rect(rect, Color(0.1, 0.05, 0.15))
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x * clamp(ratio, 0.0, 1.0), rect.size.y), color)
	draw_rect(rect, Color(0.4, 0.35, 0.5), false, 2.0)
	if ratio >= 0.3:
		draw_rect(Rect2(rect.position.x + rect.size.x * 0.3, rect.position.y, 3, rect.size.y), Color.WHITE)

func _draw_highway(x, y, w, h, color):
	draw_rect(Rect2(x, y, w, h), Color(0.05, 0.02, 0.1, 0.7))
	draw_rect(Rect2(x, y, w, h), Color(color.r, color.g, color.b, 0.4), false, 3.0)
	for i in range(1, 3):
		draw_line(Vector2(x + i * w / 3.0, y), Vector2(x + i * w / 3.0, y + h), Color(color.r, color.g, color.b, 0.2), 2.0)

func _draw_button(rect, label, active, color):
	var bg = Color(0.1, 0.03, 0.18, 0.95)
	draw_rect(rect, bg)
	draw_rect(rect, color if active else Color(0.4, 0.35, 0.5), false, 4.0 if active else 2.0)
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 12), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 32, color if active else Color(0.6, 0.55, 0.7))

func _draw_result():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.0, 0.12, 0.75))
	var won = player_score >= 2
	var pc = CHARS[player_char]
	var title = "VICTORY!" if won else "DEFEAT"
	var col = Color("#ffd23d") if won else Color("#ff3d3d")
	draw_string(font, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, col)
	draw_texture_rect(pc.tex, Rect2(540, 240, 200, 272), false)
	draw_string(font, Vector2(0, 560), "%s - %s" % [pc.name, pc.theme], HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, pc.color)
	draw_string(font, Vector2(0, 600), "Final Score: %d - %d" % [player_score, enemy_score], HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.85, 1.0))
	_draw_button(Rect2(490, 640, 300, 56), "MAIN MENU", true, col)
	draw_string(font, Vector2(0, 715), "ENTER to return", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(0.6, 0.55, 0.75))