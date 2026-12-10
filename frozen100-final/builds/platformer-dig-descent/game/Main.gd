extends Node2D

const DIVER_TEX = preload("res://assets/authored/diver.svg")
const GUN_TEX = preload("res://assets/authored/gun.svg")
const GEM_TEX = preload("res://assets/authored/gem.svg")
const SPIKE_TEX = preload("res://assets/authored/spike.svg")
const ENEMY_TEX = preload("res://assets/authored/enemy.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const SHAFT_LEFT = 200.0
const SHAFT_RIGHT = 1080.0
const SHAFT_W = SHAFT_RIGHT - SHAFT_LEFT

const GRAVITY = 900.0
const MAX_FALL = 620.0
const MOVE_SPEED = 420.0
const RECOIL = 260.0
const FIRE_COOLDOWN = 0.22
const BULLET_SPEED = 900.0
const PLAYER_W = 44.0
const PLAYER_H = 60.0

const STATE_TITLE = 0
const STATE_PLAY = 1
const STATE_SHOP = 2
const STATE_OVER = 3

var state = STATE_TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()
var scenario = ""

var player_pos = Vector2(640, 200)
var player_vel = Vector2.ZERO
var player_hp = 5
var player_max_hp = 5
var fire_timer = 0.0
var fire_rate = FIRE_COOLDOWN
var spread = 1
var shield = 0
var invuln = 0.0

var bullets = []
var enemies = []
var blocks = []
var gems = []
var spikes = []
var particles = []
var floaters = []

var camera_y = 0.0
var scroll_speed = 90.0
var depth = 0.0
var gems_collected = 0
var combo = 0
var max_combo = 0
var combo_timer = 0.0
var high_score = 0
var score = 0

var next_spawn_y = 0.0
var next_shop_y = 0.0
var shop_active = false
var shop_items = []
var shop_rects = []
var shop_msg = ""
var shop_msg_timer = 0.0

var title_btn = Rect2(520, 440, 240, 70)
var retry_btn = Rect2(520, 520, 240, 70)
var start_btn = Rect2(520, 440, 240, 70)

var font = null

func _ready():
	font = ThemeDB.fallback_font
	rng.randomize()
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "combat":
		start_game(true)
		player_pos = Vector2(640, 300)
		player_hp = 5
		gems_collected = 40
		combo = 3
		max_combo = 3
		spawn_combat_setup()
	elif scenario == "shop":
		start_game(true)
		gems_collected = 120
		open_shop()
	elif scenario == "gameover":
		start_game(true)
		depth = 850.0
		gems_collected = 88
		max_combo = 9
		player_hp = 0
		state = STATE_OVER
	elif scenario == "title_flow":
		pass

func start_game(skip_title):
	rng.seed = 12345
	state = STATE_PLAY
	player_pos = Vector2(640, 200)
	player_vel = Vector2.ZERO
	player_hp = 5
	player_max_hp = 5
	fire_rate = FIRE_COOLDOWN
	spread = 1
	shield = 0
	invuln = 0.0
	bullets.clear()
	enemies.clear()
	blocks.clear()
	gems.clear()
	spikes.clear()
	particles.clear()
	floaters.clear()
	camera_y = 0.0
	depth = 0.0
	gems_collected = 0
	combo = 0
	max_combo = 0
	combo_timer = 0.0
	score = 0
	next_spawn_y = 400.0
	next_shop_y = 2400.0
	shop_active = false
	scroll_speed = 90.0
	generate_until(1400.0)

func spawn_combat_setup():
	enemies.clear()
	blocks.clear()
	spikes.clear()
	for i in range(3):
		enemies.append({"pos": Vector2(400 + i * 200, 500 + i * 60), "vel": Vector2(60 if i % 2 == 0 else -60, 0), "hp": 1, "t": 0.0})
	for i in range(4):
		blocks.append({"pos": Vector2(300 + i * 180, 620), "hp": 2, "gem": true})
	spikes.append({"pos": Vector2(640, 700), "w": 200})

func generate_until(target_y):
	while next_spawn_y < target_y:
		spawn_row(next_spawn_y)
		next_spawn_y += rng.randf_range(140.0, 220.0)

func spawn_row(y):
	var r = rng.randf()
	if r < 0.35:
		var n = rng.randi_range(1, 3)
		for i in range(n):
			var bx = rng.randf_range(SHAFT_LEFT + 60, SHAFT_RIGHT - 60)
			blocks.append({"pos": Vector2(bx, y), "hp": 2, "gem": rng.randf() < 0.6})
	elif r < 0.6:
		var ex = rng.randf_range(SHAFT_LEFT + 80, SHAFT_RIGHT - 80)
		enemies.append({"pos": Vector2(ex, y), "vel": Vector2(rng.randf_range(-80, 80), 0), "hp": 1, "t": 0.0})
	elif r < 0.8:
		var sx = rng.randf_range(SHAFT_LEFT + 100, SHAFT_RIGHT - 100)
		spikes.append({"pos": Vector2(sx, y), "w": rng.randf_range(120, 200)})
	else:
		var n2 = rng.randi_range(2, 4)
		for i in range(n2):
			var bx2 = SHAFT_LEFT + 80 + i * (SHAFT_W - 160) / max(1, n2 - 1)
			blocks.append({"pos": Vector2(bx2, y), "hp": 2, "gem": true})

func open_shop():
	state = STATE_SHOP
	shop_items = [
		{"name": "Spread Shot", "desc": "+1 bullet", "cost": 30, "kind": "spread"},
		{"name": "Rapid Fire", "desc": "Faster shots", "cost": 25, "kind": "rate"},
		{"name": "Repair", "desc": "+2 HP", "cost": 20, "kind": "heal"},
		{"name": "Shield", "desc": "Absorb 1 hit", "cost": 35, "kind": "shield"},
	]
	shop_rects.clear()
	for i in range(shop_items.size()):
		shop_rects.append(Rect2(180 + i * 240, 340, 200, 220))
	shop_msg = ""
	shop_msg_timer = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == STATE_PLAY or state == STATE_SHOP:
				state = STATE_TITLE
			return
		if state == STATE_TITLE and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			start_game(false)
		elif state == STATE_OVER and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			state = STATE_TITLE
		elif state == STATE_SHOP and event.keycode == KEY_ENTER:
			state = STATE_PLAY
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp = event.position
		if state == STATE_TITLE and title_btn.has_point(mp):
			start_game(false)
		elif state == STATE_OVER and retry_btn.has_point(mp):
			state = STATE_TITLE
		elif state == STATE_SHOP:
			for i in range(shop_rects.size()):
				if shop_rects[i].has_point(mp):
					buy_item(i)

func buy_item(i):
	if i >= shop_items.size():
		return
	var it = shop_items[i]
	if gems_collected < it.cost:
		shop_msg = "Not enough gems!"
		shop_msg_timer = 1.5
		return
	gems_collected -= it.cost
	if it.kind == "spread":
		spread = min(3, spread + 1)
	elif it.kind == "rate":
		fire_rate = max(0.08, fire_rate - 0.05)
	elif it.kind == "heal":
		player_hp = min(player_max_hp, player_hp + 2)
	elif it.kind == "shield":
		shield += 1
	shop_msg = "Purchased " + it.name
	shop_msg_timer = 1.5

func _process(delta):
	t += delta
	if state == STATE_PLAY:
		update_play(delta)
	elif state == STATE_SHOP:
		if shop_msg_timer > 0:
			shop_msg_timer -= delta
	update_particles(delta)

func update_play(delta):
	scroll_speed = 90.0 + depth * 0.05
	camera_y += scroll_speed * delta
	depth = camera_y

	var move = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	player_vel.x = move * MOVE_SPEED
	player_vel.y += GRAVITY * delta
	if player_vel.y > MAX_FALL:
		player_vel.y = MAX_FALL
	player_pos += player_vel * delta
	if player_pos.x < SHAFT_LEFT + PLAYER_W * 0.5:
		player_pos.x = SHAFT_LEFT + PLAYER_W * 0.5
	if player_pos.x > SHAFT_RIGHT - PLAYER_W * 0.5:
		player_pos.x = SHAFT_RIGHT - PLAYER_W * 0.5

	fire_timer -= delta
	if (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_Z)) and fire_timer <= 0:
		fire()
		fire_timer = fire_rate

	if invuln > 0:
		invuln -= delta
	if combo_timer > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			combo = 0

	# top of screen damage
	if player_pos.y < camera_y + 40:
		damage(1)
		player_pos.y = camera_y + 60
		player_vel.y = 100

	# bullets
	for b in bullets:
		b.pos.y += BULLET_SPEED * delta
	bullets = bullets.filter(func(b): return b.pos.y < camera_y + VIEW_H + 40)

	# enemies
	for e in enemies:
		e.t += delta
		e.pos.x += e.vel.x * delta
		if e.pos.x < SHAFT_LEFT + 40 or e.pos.x > SHAFT_RIGHT - 40:
			e.vel.x = -e.vel.x
		e.pos.y += scroll_speed * delta * 0.3

	# blocks scroll
	for bl in blocks:
		bl.pos.y += scroll_speed * delta * 0.3
	for sp in spikes:
		sp.pos.y += scroll_speed * delta * 0.3

	# bullet vs blocks
	for b in bullets:
		for bl in blocks:
			if bl.hp > 0 and abs(b.pos.x - bl.pos.x) < 40 and abs(b.pos.y - bl.pos.y) < 30:
				bl.hp -= 1
				b.pos.y = -9999
				spawn_particles(bl.pos, Color(0.4, 0.9, 0.8))
				if bl.hp <= 0 and bl.gem:
					gems.append({"pos": bl.pos, "t": 0.0})
				break
	bullets = bullets.filter(func(b): return b.pos.y > -1000)
	blocks = blocks.filter(func(bl): return bl.hp > 0 and bl.pos.y < camera_y + VIEW_H + 100)

	# bullet vs enemies
	for b in bullets:
		for e in enemies:
			if e.hp > 0 and b.pos.distance_to(e.pos) < 44:
				e.hp -= 1
				b.pos.y = -9999
				spawn_particles(e.pos, Color(1.0, 0.5, 0.7))
				if e.hp <= 0:
					combo += 1
					max_combo = max(max_combo, combo)
					combo_timer = 2.5
					var val = 5 * combo
					gems_collected += val
					score += val
					floaters.append({"pos": e.pos, "text": "+" + str(val), "t": 0.0, "color": Color(0.4, 1.0, 0.7)})
				break
	bullets = bullets.filter(func(b): return b.pos.y > -1000)
	enemies = enemies.filter(func(e): return e.hp > 0 and e.pos.y < camera_y + VIEW_H + 100)

	# player vs enemies
	for e in enemies:
		if e.hp > 0 and abs(e.pos.x - player_pos.x) < 40 and abs(e.pos.y - player_pos.y) < 50:
			damage(1)
			e.hp = 0
			spawn_particles(e.pos, Color(1.0, 0.4, 0.4))

	# player vs spikes
	for sp in spikes:
		if abs(sp.pos.x - player_pos.x) < sp.w * 0.5 and abs(sp.pos.y - player_pos.y) < 40:
			damage(1)
			player_vel.y = -200

	# player vs blocks (landing)
	for bl in blocks:
		if bl.hp > 0 and abs(bl.pos.x - player_pos.x) < 40 and abs(bl.pos.y - player_pos.y) < 40 and player_vel.y > 0:
			player_pos.y = bl.pos.y - 40
			player_vel.y = 0
			if combo > 0:
				combo = 0
				combo_timer = 0

	# gems pickup
	for g in gems:
		g.t += delta
		g.pos.y += scroll_speed * delta * 0.3
		if g.pos.distance_to(player_pos) < 60:
			gems_collected += 3
			score += 3
			g.t = 999
			spawn_particles(g.pos, Color(0.3, 1.0, 0.7))
	gems = gems.filter(func(g): return g.t < 900 and g.pos.y < camera_y + VIEW_H + 100)

	# generate more
	generate_until(camera_y + 1600.0)

	# shop trigger
	if not shop_active and depth > next_shop_y:
		shop_active = true
		open_shop()

	# cleanup
	spikes = spikes.filter(func(sp): return sp.pos.y < camera_y + VIEW_H + 100)

func fire():
	var offsets = []
	if spread == 1:
		offsets = [0.0]
	elif spread == 2:
		offsets = [-0.15, 0.15]
	else:
		offsets = [-0.25, 0.0, 0.25]
	for o in offsets:
		bullets.append({"pos": player_pos + Vector2(o * 60, 40)})
	player_vel.y -= RECOIL
	if player_vel.y < -RECOIL:
		player_vel.y = -RECOIL
	spawn_particles(player_pos + Vector2(0, 40), Color(1.0, 0.85, 0.4))

func damage(amount):
	if invuln > 0:
		return
	if shield > 0:
		shield -= 1
		invuln = 0.8
		spawn_particles(player_pos, Color(0.4, 0.7, 1.0))
		return
	player_hp -= amount
	invuln = 1.0
	spawn_particles(player_pos, Color(1.0, 0.3, 0.3))
	if player_hp <= 0:
		player_hp = 0
		high_score = max(high_score, score)
		state = STATE_OVER

func spawn_particles(pos, color):
	for i in range(8):
		var a = rng.randf() * TAU
		var s = rng.randf_range(80, 260)
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s, "t": 0.0, "color": color})

func update_particles(delta):
	for p in particles:
		p.t += delta
		p.pos += p.vel * delta
		p.vel *= 0.92
	particles = particles.filter(func(p): return p.t < 0.6)
	for f in floaters:
		f.t += delta
		f.pos.y -= 40 * delta
	floaters = floaters.filter(func(f): return f.t < 1.2)

func _draw():
	if state == STATE_TITLE:
		draw_title()
	elif state == STATE_PLAY:
		draw_play()
	elif state == STATE_SHOP:
		draw_play()
		draw_shop()
	elif state == STATE_OVER:
		draw_over()

func draw_title():
	# background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.14))
	# shaft
	draw_rect(Rect2(SHAFT_LEFT, 0, SHAFT_W, VIEW_H), Color(0.08, 0.13, 0.2))
	for i in range(20):
		var y = fmod(t * 40 + i * 60, VIEW_H)
		draw_rect(Rect2(SHAFT_LEFT, y, SHAFT_W, 2), Color(0.12, 0.2, 0.3))
	# side walls
	draw_rect(Rect2(0, 0, SHAFT_LEFT, VIEW_H), Color(0.03, 0.05, 0.09))
	draw_rect(Rect2(SHAFT_RIGHT, 0, VIEW_W - SHAFT_RIGHT, VIEW_H), Color(0.03, 0.05, 0.09))
	for i in range(12):
		var y2 = fmod(t * 30 + i * 80, VIEW_H)
		draw_rect(Rect2(20, y2, 160, 30), Color(0.1, 0.15, 0.22))
		draw_rect(Rect2(1100, y2 + 40, 160, 30), Color(0.1, 0.15, 0.22))
	# floating diver
	var bob = sin(t * 2) * 12
	draw_texture_rect(DIVER_TEX, Rect2(600, 180 + bob, 80, 106), false)
	# title text
	draw_string(font, Vector2(0, 130), "DIG DESCENT", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 84, Color(0.4, 0.95, 0.9))
	draw_string(font, Vector2(0, 180), "Plunge. Shoot. Survive.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 28, Color(0.7, 0.85, 0.9))
	# high score
	draw_string(font, Vector2(0, 340), "HIGH SCORE: " + str(high_score), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, Color(1.0, 0.85, 0.4))
	# start button
	draw_rect(title_btn, Color(0.15, 0.5, 0.55))
	draw_rect(title_btn, Color(0.4, 0.95, 0.9), false, 4)
	draw_string(font, Vector2(title_btn.position.x, title_btn.position.y + 48), "START", HORIZONTAL_ALIGNMENT_CENTER, title_btn.size.x, 36, Color.WHITE)
	# controls
	draw_string(font, Vector2(0, 600), "SPACE / Z: Fire Downward    LEFT / RIGHT: Steer    ESC: Pause", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, Color(0.6, 0.75, 0.85))
	draw_string(font, Vector2(0, 640), "Shoot blocks & enemies. Chain kills for combo. Collect gems. Shop deeper.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.5, 0.65, 0.75))

func draw_play():
	# background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.05, 0.08, 0.14))
	draw_rect(Rect2(SHAFT_LEFT, 0, SHAFT_W, VIEW_H), Color(0.08, 0.13, 0.2))
	# scrolling shaft lines
	var off = fmod(camera_y, 60)
	for i in range(14):
		var y = i * 60 - off
		draw_rect(Rect2(SHAFT_LEFT, y, SHAFT_W, 2), Color(0.12, 0.2, 0.3))
	# walls
	draw_rect(Rect2(0, 0, SHAFT_LEFT, VIEW_H), Color(0.03, 0.05, 0.09))
	draw_rect(Rect2(SHAFT_RIGHT, 0, VIEW_W - SHAFT_RIGHT, VIEW_H), Color(0.03, 0.05, 0.09))
	var off2 = fmod(camera_y * 0.5, 80)
	for i in range(10):
		var y2 = i * 80 - off2
		draw_rect(Rect2(20, y2, 160, 30), Color(0.1, 0.15, 0.22))
		draw_rect(Rect2(1100, y2 + 40, 160, 30), Color(0.1, 0.15, 0.22))

	# blocks
	for bl in blocks:
		var sy = bl.pos.y - camera_y
		if sy < -60 or sy > VIEW_H + 60:
			continue
		var col = Color(0.35, 0.55, 0.65) if bl.hp > 1 else Color(0.5, 0.7, 0.8)
		draw_rect(Rect2(bl.pos.x - 36, sy - 24, 72, 48), col)
		draw_rect(Rect2(bl.pos.x - 36, sy - 24, 72, 48), Color(0.15, 0.25, 0.35), false, 3)
		if bl.gem:
			draw_texture_rect(GEM_TEX, Rect2(bl.pos.x - 14, sy - 14, 28, 28), false)

	# spikes
	for sp in spikes:
		var sy2 = sp.pos.y - camera_y
		if sy2 < -60 or sy2 > VIEW_H + 60:
			continue
		draw_texture_rect(SPIKE_TEX, Rect2(sp.pos.x - sp.w * 0.5, sy2 - 30, sp.w, 60), false)

	# gems
	for g in gems:
		var sy3 = g.pos.y - camera_y
		if sy3 < -40 or sy3 > VIEW_H + 40:
			continue
		var bob2 = sin(g.t * 6) * 4
		draw_texture_rect(GEM_TEX, Rect2(g.pos.x - 18, sy3 - 18 + bob2, 36, 36), false)

	# enemies
	for e in enemies:
		var sy4 = e.pos.y - camera_y
		if sy4 < -60 or sy4 > VIEW_H + 60:
			continue
		draw_texture_rect(ENEMY_TEX, Rect2(e.pos.x - 36, sy4 - 36, 72, 72), false)

	# bullets
	for b in bullets:
		var sy5 = b.pos.y - camera_y
		draw_rect(Rect2(b.pos.x - 5, sy5 - 14, 10, 28), Color(1.0, 0.85, 0.3))
		draw_rect(Rect2(b.pos.x - 3, sy5 - 10, 6, 20), Color(1.0, 1.0, 0.8))

	# particles
	for p in particles:
		var sy6 = p.pos.y - camera_y
		var a = 1.0 - p.t / 0.6
		draw_circle(Vector2(p.pos.x, sy6), 6 * a + 2, Color(p.color.r, p.color.g, p.color.b, a))

	# player
	var py = player_pos.y - camera_y
	if invuln > 0 and int(t * 20) % 2 == 0:
		pass
	else:
		draw_texture_rect(DIVER_TEX, Rect2(player_pos.x - 30, py - 40, 60, 80), false)
		draw_texture_rect(GUN_TEX, Rect2(player_pos.x - 16, py + 30, 32, 48), false)
	if shield > 0:
		draw_arc(Vector2(player_pos.x, py), 50, 0, TAU, 32, Color(0.4, 0.7, 1.0, 0.7), 4)

	# floaters
	for f in floaters:
		var fy = f.pos.y - camera_y
		var a2 = 1.0 - f.t / 1.2
		draw_string(font, Vector2(f.pos.x - 40, fy), f.text, HORIZONTAL_ALIGNMENT_CENTER, 80, 26, Color(f.color.r, f.color.g, f.color.b, a2))

	# HUD
	draw_hud()

func draw_hud():
	# top bar
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.03, 0.06, 0.1, 0.9))
	draw_rect(Rect2(0, 68, VIEW_W, 3), Color(0.3, 0.7, 0.75))
	# HP hearts
	for i in range(player_max_hp):
		var hx = 30 + i * 44
		var filled = i < player_hp
		var col = Color(1.0, 0.3, 0.4) if filled else Color(0.25, 0.15, 0.2)
		draw_circle(Vector2(hx, 35), 16, col)
		draw_circle(Vector2(hx, 35), 16, Color(0.1, 0.05, 0.1), false, 3)
	# depth
	draw_string(font, Vector2(300, 46), "DEPTH " + str(int(depth)) + "m", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.7, 0.9, 0.95))
	# gems
	draw_texture_rect(GEM_TEX, Rect2(620, 12, 40, 40), false)
	draw_string(font, Vector2(670, 46), str(gems_collected), HORIZONTAL_ALIGNMENT_LEFT, 200, 30, Color(0.4, 1.0, 0.7))
	# combo
	if combo > 0:
		var cc = Color(1.0, 0.85, 0.3) if combo < 5 else Color(1.0, 0.5, 0.2)
		draw_string(font, Vector2(880, 46), "COMBO x" + str(combo), HORIZONTAL_ALIGNMENT_LEFT, 300, 30, cc)
	# shield
	if shield > 0:
		draw_string(font, Vector2(1080, 46), "SHLD " + str(shield), HORIZONTAL_ALIGNMENT_LEFT, 180, 26, Color(0.4, 0.7, 1.0))

func draw_shop():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.02, 0.04, 0.08, 0.85))
	draw_rect(Rect2(140, 120, 1000, 520), Color(0.06, 0.12, 0.18))
	draw_rect(Rect2(140, 120, 1000, 520), Color(0.3, 0.7, 0.75), false, 4)
	draw_string(font, Vector2(0, 200), "SUPPLY CACHE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, Color(0.4, 0.95, 0.9))
	draw_string(font, Vector2(0, 250), "Gems: " + str(gems_collected), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, Color(0.4, 1.0, 0.7))
	for i in range(shop_items.size()):
		var r = shop_rects[i]
		var it = shop_items[i]
		var can = gems_collected >= it.cost
		draw_rect(r, Color(0.1, 0.2, 0.28) if can else Color(0.08, 0.1, 0.14))
		draw_rect(r, Color(0.4, 0.9, 0.85) if can else Color(0.3, 0.35, 0.4), false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 50), it.name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color.WHITE)
		draw_string(font, Vector2(r.position.x, r.position.y + 100), it.desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, Color(0.7, 0.85, 0.9))
		draw_string(font, Vector2(r.position.x, r.position.y + 160), str(it.cost) + " gems", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color(1.0, 0.85, 0.4))
	draw_string(font, Vector2(0, 600), "Click to buy. ENTER to continue descent.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(0.7, 0.85, 0.9))
	if shop_msg_timer > 0:
		draw_string(font, Vector2(0, 640), shop_msg, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 26, Color(1.0, 0.6, 0.4))

func draw_over():
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.04, 0.02, 0.06))
	draw_rect(Rect2(240, 100, 800, 520), Color(0.1, 0.05, 0.12))
	draw_rect(Rect2(240, 100, 800, 520), Color(0.8, 0.3, 0.4), false, 4)
	draw_string(font, Vector2(0, 200), "RUN ENDED", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, Color(1.0, 0.4, 0.5))
	draw_string(font, Vector2(0, 280), "Depth: " + str(int(depth)) + "m", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 34, Color(0.8, 0.9, 0.95))
	draw_string(font, Vector2(0, 330), "Gems: " + str(gems_collected), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 34, Color(0.4, 1.0, 0.7))
	draw_string(font, Vector2(0, 380), "Max Combo: x" + str(max_combo), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 34, Color(1.0, 0.85, 0.4))
	draw_string(font, Vector2(0, 430), "Score: " + str(score), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 30, Color(0.7, 0.85, 0.9))
	draw_rect(retry_btn, Color(0.5, 0.2, 0.3))
	draw_rect(retry_btn, Color(1.0, 0.5, 0.6), false, 4)
	draw_string(font, Vector2(retry_btn.position.x, retry_btn.position.y + 48), "RETRY", HORIZONTAL_ALIGNMENT_CENTER, retry_btn.size.x, 36, Color.WHITE)