extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_CAVE = preload("res://assets/authored/cave_entrance.svg")
const SVG_EXPLORER = preload("res://assets/authored/explorer.svg")
const SVG_GEM = preload("res://assets/authored/gem.svg")
const SVG_SHOPKEEPER = preload("res://assets/authored/shopkeeper.svg")
const SVG_GHOST = preload("res://assets/authored/ghost.svg")

const TILE = 40
const GRAVITY = 1400.0
const MOVE_SPEED = 260.0
const JUMP_VEL = -520.0
const MAX_FALL = 900.0
const GHOST_TIME = 180.0
const FLOOR_W = 32
const FLOOR_H = 18

enum State { TITLE, PLAY, SHOP, DEAD, WIN }

var state = State.TITLE
var font = null
var t = 0.0
var rng = RandomNumberGenerator.new()
var seed_val = 12345

var player = {}
var tiles = []
var enemies = []
var items = []
var pots = []
var traps = []
var exit_pos = Vector2.ZERO
var shop_active = false
var shop_items = []
var shopkeeper = {}
var ghost = {}
var ghost_timer = 0.0
var ghost_active = false
var shopkeeper_hostile = false

var floor_num = 1
var gold = 0
var enemies_killed = 0
var ropes = 4
var bombs = 4
var max_hp = 5
var hp = 5
var depth_reached = 1
var total_gold = 0
var total_kills = 0
var message = ""
var message_timer = 0.0
var camera_y = 0.0
var particles = []
var bombs_active = []
var ropes_active = []
var screen_shake = 0.0
var death_cause = ""
var shortcuts_unlocked = 0
var run_time = 0.0

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = seed_val
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "play":
		start_run()
	elif scenario == "shop":
		start_run()
		floor_num = 3
		generate_floor()
		shop_active = true
		state = State.SHOP
	elif scenario == "ghost":
		start_run()
		ghost_timer = GHOST_TIME - 2.0
	elif scenario == "deep":
		start_run()
		floor_num = 6
		gold = 120
		generate_floor()
	elif scenario == "dead":
		start_run()
		floor_num = 4
		depth_reached = 4
		total_gold = 85
		total_kills = 7
		state = State.DEAD
	elif scenario == "title_flow":
		pass

func start_run():
	floor_num = 1
	gold = 0
	enemies_killed = 0
	ropes = 4
	bombs = 4
	hp = max_hp
	depth_reached = 1
	total_gold = 0
	total_kills = 0
	shopkeeper_hostile = false
	ghost_active = false
	ghost_timer = 0.0
	run_time = 0.0
	generate_floor()
	state = State.PLAY

func generate_floor():
	rng.seed = seed_val + floor_num * 7919
	tiles = []
	enemies = []
	items = []
	pots = []
	traps = []
	bombs_active = []
	ropes_active = []
	particles = []
	ghost_active = false
	ghost_timer = 0.0
	shop_active = false
	shop_items = []
	shopkeeper = {}
	ghost = {}
	camera_y = 0.0
	for y in range(FLOOR_H):
		var row = []
		for x in range(FLOOR_W):
			row.append(0)
		tiles.append(row)
	for x in range(FLOOR_W):
		tiles[0][x] = 1
		tiles[FLOOR_H - 1][x] = 1
	for y in range(FLOOR_H):
		tiles[y][0] = 1
		tiles[y][FLOOR_W - 1] = 1
	for i in range(6):
		var px = rng.randi_range(3, FLOOR_W - 4)
		var py = rng.randi_range(3, FLOOR_H - 4)
		var w = rng.randi_range(2, 5)
		for dx in range(w):
			if px + dx < FLOOR_W - 1:
				tiles[py][px + dx] = 1
	for i in range(4):
		var px = rng.randi_range(3, FLOOR_W - 4)
		var py = rng.randi_range(3, FLOOR_H - 4)
		var h = rng.randi_range(2, 4)
		for dy in range(h):
			if py + dy < FLOOR_H - 1:
				tiles[py + dy][px] = 1
	var spawn_x = 2
	var spawn_y = 1
	while spawn_y < FLOOR_H - 2 and tiles[spawn_y + 1][spawn_x] == 0:
		spawn_y += 1
	player = {
		"pos": Vector2(spawn_x * TILE + TILE / 2, spawn_y * TILE),
		"vel": Vector2.ZERO,
		"on_ground": false,
		"facing": 1,
		"whip_timer": 0.0,
		"invuln": 0.0,
		"carried": null,
		"anim": 0.0
	}
	exit_pos = Vector2((FLOOR_W - 3) * TILE, (FLOOR_H - 2) * TILE)
	for i in range(rng.randi_range(2, 4)):
		var ex = rng.randi_range(5, FLOOR_W - 4)
		var ey = rng.randi_range(2, FLOOR_H - 3)
		if tiles[ey][ex] == 0 and tiles[ey + 1][ex] == 1:
			enemies.append({
				"pos": Vector2(ex * TILE + TILE / 2, ey * TILE),
				"vel": Vector2.ZERO,
				"hp": 2,
				"dir": 1,
				"timer": 0.0,
				"type": rng.randi_range(0, 1),
				"alive": true,
				"hit_flash": 0.0
			})
	for i in range(rng.randi_range(3, 6)):
		var gx = rng.randi_range(3, FLOOR_W - 4)
		var gy = rng.randi_range(2, FLOOR_H - 3)
		if tiles[gy][gx] == 0:
			items.append({"pos": Vector2(gx * TILE + TILE / 2, gy * TILE + TILE / 2), "type": "gem", "value": 5, "collected": false})
	for i in range(rng.randi_range(2, 4)):
		var px = rng.randi_range(3, FLOOR_W - 4)
		var py = rng.randi_range(2, FLOOR_H - 3)
		if tiles[py][px] == 0 and tiles[py + 1][px] == 1:
			pots.append({"pos": Vector2(px * TILE + TILE / 2, py * TILE + TILE / 2), "vel": Vector2.ZERO, "on_ground": false, "broken": false, "value": rng.randi_range(3, 8)})
	for i in range(rng.randi_range(1, 3)):
		var tx = rng.randi_range(4, FLOOR_W - 4)
		var ty = rng.randi_range(2, FLOOR_H - 3)
		if tiles[ty][tx] == 0:
			traps.append({"pos": Vector2(tx * TILE + TILE / 2, ty * TILE + TILE / 2), "type": rng.randi_range(0, 1), "timer": 0.0, "active": true})
	if floor_num % 3 == 0:
		shop_active = true
		shopkeeper = {"pos": Vector2((FLOOR_W - 5) * TILE, (FLOOR_H - 2) * TILE), "hostile": false, "hp": 10}
		shop_items = [
			{"name": "Rope Bundle", "price": 15, "type": "ropes", "bought": false},
			{"name": "Bomb Pack", "price": 20, "type": "bombs", "bought": false},
			{"name": "Health Potion", "price": 25, "type": "heal", "bought": false}
		]
	depth_reached = max(depth_reached, floor_num)

func _input(event):
	if state == State.TITLE:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			start_run()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			start_run()
	elif state == State.DEAD or state == State.WIN:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			state = State.TITLE
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			state = State.TITLE
	elif state == State.SHOP:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_1:
				buy_item(0)
			elif event.keycode == KEY_2:
				buy_item(1)
			elif event.keycode == KEY_3:
				buy_item(2)
			elif event.keycode == KEY_ESCAPE:
				state = State.PLAY
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var mx = event.position.x
			var my = event.position.y
			for i in range(shop_items.size()):
				var rect = Rect2(340, 200 + i * 110, 600, 90)
				if rect.has_point(Vector2(mx, my)):
					buy_item(i)
			if Rect2(540, 560, 200, 60).has_point(Vector2(mx, my)):
				state = State.PLAY
	elif state == State.PLAY:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_SPACE:
				if player.on_ground:
					player.vel.y = JUMP_VEL
			elif event.keycode == KEY_Z:
				player.whip_timer = 0.25
			elif event.keycode == KEY_X:
				place_bomb()
			elif event.keycode == KEY_C:
				throw_rope()
			elif event.keycode == KEY_E:
				interact()
			elif event.keycode == KEY_ESCAPE:
				state = State.TITLE

func buy_item(idx):
	if idx < 0 or idx >= shop_items.size():
		return
	var item = shop_items[idx]
	if item.bought:
		return
	if gold >= item.price:
		gold -= item.price
		item.bought = true
		if item.type == "ropes":
			ropes += 3
		elif item.type == "bombs":
			bombs += 3
		elif item.type == "heal":
			hp = min(hp + 2, max_hp)
		message = "Bought " + item.name
		message_timer = 2.0
	else:
		message = "Not enough gold!"
		message_timer = 1.5
		if shopkeeper.has("hostile"):
			shopkeeper.hostile = true
			shopkeeper_hostile = true

func place_bomb():
	if bombs <= 0:
		return
	bombs -= 1
	bombs_active.append({"pos": player.pos + Vector2(0, 10), "timer": 1.5, "radius": 0.0})

func throw_rope():
	if ropes <= 0:
		return
	ropes -= 1
	ropes_active.append({"pos": player.pos + Vector2(0, -20), "length": 0.0, "max_len": 200.0})

func interact():
	if player.carried != null:
		var c = player.carried
		player.carried = null
		c.vel = Vector2(player.facing * 400, -200)
		c.thrown = true
		return
	for p in pots:
		if not p.broken and p.pos.distance_to(player.pos) < 50:
			player.carried = p
			return

func _process(delta):
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if screen_shake > 0:
		screen_shake -= delta * 20
	if state == State.PLAY:
		update_play(delta)
	elif state == State.SHOP:
		pass
	queue_redraw()

func update_play(delta):
	run_time += delta
	ghost_timer += delta
	if ghost_timer >= GHOST_TIME and not ghost_active:
		ghost_active = true
		ghost = {"pos": Vector2(FLOOR_W * TILE / 2, 0), "speed": 120.0}
		message = "A ghost appears!"
		message_timer = 2.0
	if ghost_active:
		var dir = (player.pos - ghost.pos).normalized()
		ghost.pos += dir * ghost.speed * delta
		if ghost.pos.distance_to(player.pos) < 30:
			hp = 0
			death_cause = "The ghost caught you"
			die()
			return
	var move = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1
	if move != 0:
		player.facing = int(sign(move))
	player.vel.x = move * MOVE_SPEED
	player.vel.y += GRAVITY * delta
	if player.vel.y > MAX_FALL:
		player.vel.y = MAX_FALL
	player.pos += player.vel * delta
	player.on_ground = false
	collide_player()
	if player.whip_timer > 0:
		player.whip_timer -= delta
		do_whip()
	if player.invuln > 0:
		player.invuln -= delta
	player.anim += delta * abs(player.vel.x) * 0.01
	for e in enemies:
		if not e.alive:
			continue
		e.timer += delta
		e.vel.y += GRAVITY * delta
		e.pos += e.vel * delta
		e.vel.x = e.dir * 60
		var tx = int(e.pos.x / TILE)
		var ty = int((e.pos.y + TILE) / TILE)
		if tx >= 0 and tx < FLOOR_W and ty >= 0 and ty < FLOOR_H:
			if tiles[ty][tx] == 1:
				e.dir *= -1
		if e.pos.x < TILE * 2 or e.pos.x > (FLOOR_W - 2) * TILE:
			e.dir *= -1
		e.pos.x = clamp(e.pos.x, TILE, (FLOOR_W - 1) * TILE)
		if e.hit_flash > 0:
			e.hit_flash -= delta
		if e.pos.distance_to(player.pos) < 30 and player.invuln <= 0:
			hp -= 1
			player.invuln = 1.0
			player.vel = Vector2(-player.facing * 300, -300)
			screen_shake = 5
			if hp <= 0:
				death_cause = "Slain by a cave creature"
				die()
				return
	for p in pots:
		if p.broken:
			continue
		if player.carried == p:
			p.pos = player.pos + Vector2(player.facing * 20, -10)
			continue
		p.vel.y += GRAVITY * delta
		p.pos += p.vel * delta
		var ptx = int(p.pos.x / TILE)
		var pty = int((p.pos.y + 15) / TILE)
		if ptx >= 0 and ptx < FLOOR_W and pty >= 0 and pty < FLOOR_H:
			if tiles[pty][ptx] == 1:
				p.pos.y = pty * TILE - 15
				p.vel.y = 0
				p.vel.x *= 0.8
		if p.get("thrown", false):
			for e in enemies:
				if e.alive and p.pos.distance_to(e.pos) < 30:
					e.hp -= 2
					e.hit_flash = 0.3
					p.broken = true
					gold += p.value
					if e.hp <= 0:
						e.alive = false
						enemies_killed += 1
						total_kills += 1
					break
	for b in bombs_active:
		b.timer -= delta
		if b.timer <= 0:
			explode(b.pos)
			b.radius = -1
	bombs_active = bombs_active.filter(func(b): return b.radius >= 0)
	for r in ropes_active:
		r.length = min(r.length + 400 * delta, r.max_len)
	for it in items:
		if not it.collected and it.pos.distance_to(player.pos) < 30:
			it.collected = true
			gold += it.value
			total_gold += it.value
			message = "+" + str(it.value) + " gold"
			message_timer = 1.0
			for i in range(6):
				particles.append({"pos": it.pos, "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-150, -50)), "life": 0.6, "color": Color(0.5, 0.9, 1.0)})
	for tr in traps:
		if tr.type == 0 and tr.active:
			tr.timer += delta
			if tr.timer > 2.0:
				tr.timer = 0
				if abs(player.pos.x - tr.pos.x) < 200 and abs(player.pos.y - tr.pos.y) < 40:
					if player.invuln <= 0:
						hp -= 1
						player.invuln = 1.0
						screen_shake = 4
						if hp <= 0:
							death_cause = "Impaled by an arrow trap"
							die()
							return
		elif tr.type == 1:
			if player.pos.distance_to(tr.pos) < 25 and player.invuln <= 0:
				hp -= 1
				player.invuln = 1.0
				player.vel.y = -400
				screen_shake = 4
				if hp <= 0:
					death_cause = "Fell into a spike pit"
					die()
					return
	for p in particles:
		p.life -= delta
		p.pos += p.vel * delta
		p.vel.y += 400 * delta
	particles = particles.filter(func(p): return p.life > 0)
	if shopkeeper.has("hostile") and shopkeeper.hostile:
		var sdir = (player.pos - shopkeeper.pos).normalized()
		shopkeeper.pos += sdir * 80 * delta
		if shopkeeper.pos.distance_to(player.pos) < 30 and player.invuln <= 0:
			hp -= 1
			player.invuln = 1.0
			if hp <= 0:
				death_cause = "Killed by an angry shopkeeper"
				die()
				return
	if player.pos.distance_to(exit_pos) < 40:
		next_floor()
	if player.pos.y > FLOOR_H * TILE + 100:
		hp = 0
		death_cause = "Fell into the abyss"
		die()

func collide_player():
	var px = int(player.pos.x / TILE)
	var py = int(player.pos.y / TILE)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var tx = px + dx
			var ty = py + dy
			if tx < 0 or tx >= FLOOR_W or ty < 0 or ty >= FLOOR_H:
				continue
			if tiles[ty][tx] == 1:
				var tile_rect = Rect2(tx * TILE, ty * TILE, TILE, TILE)
				var pr = Rect2(player.pos.x - 12, player.pos.y - 30, 24, 40)
				if pr.intersects(tile_rect):
					var overlap_x = min(pr.end.x, tile_rect.end.x) - max(pr.position.x, tile_rect.position.x)
					var overlap_y = min(pr.end.y, tile_rect.end.y) - max(pr.position.y, tile_rect.position.y)
					if overlap_x < overlap_y:
						if player.pos.x < tile_rect.get_center().x:
							player.pos.x -= overlap_x
						else:
							player.pos.x += overlap_x
						player.vel.x = 0
					else:
						if player.pos.y < tile_rect.get_center().y:
							player.pos.y -= overlap_y
							player.vel.y = 0
							player.on_ground = true
						else:
							player.pos.y += overlap_y
							player.vel.y = 0

func do_whip():
	var whip_rect = Rect2(player.pos.x + player.facing * 10 - 20, player.pos.y - 20, 50, 30)
	for e in enemies:
		if e.alive and whip_rect.has_point(e.pos):
			e.hp -= 1
			e.hit_flash = 0.3
			e.vel.x = player.facing * 200
			if e.hp <= 0:
				e.alive = false
				enemies_killed += 1
				total_kills += 1
				gold += 3
				total_gold += 3
				for i in range(8):
					particles.append({"pos": e.pos, "vel": Vector2(rng.randf_range(-150, 150), rng.randf_range(-200, -50)), "life": 0.5, "color": Color(1, 0.4, 0.3)})
	for p in pots:
		if not p.broken and whip_rect.has_point(p.pos):
			p.broken = true
			gold += p.value
			total_gold += p.value
			for i in range(6):
				particles.append({"pos": p.pos, "vel": Vector2(rng.randf_range(-100, 100), rng.randf_range(-150, -50)), "life": 0.5, "color": Color(0.8, 0.6, 0.4)})

func explode(pos):
	screen_shake = 8
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var tx = int(pos.x / TILE) + dx
			var ty = int(pos.y / TILE) + dy
			if tx > 0 and tx < FLOOR_W - 1 and ty > 0 and ty < FLOOR_H - 1:
				if Vector2(dx, dy).length() < 2.5:
					tiles[ty][tx] = 0
	for e in enemies:
		if e.alive and e.pos.distance_to(pos) < 100:
			e.hp -= 3
			e.hit_flash = 0.3
			if e.hp <= 0:
				e.alive = false
				enemies_killed += 1
				total_kills += 1
				gold += 5
				total_gold += 5
	for p in pots:
		if not p.broken and p.pos.distance_to(pos) < 100:
			p.broken = true
			gold += p.value
			total_gold += p.value
	for i in range(20):
		particles.append({"pos": pos, "vel": Vector2(rng.randf_range(-300, 300), rng.randf_range(-300, 100)), "life": 0.8, "color": Color(1, 0.6, 0.2)})

func next_floor():
	floor_num += 1
	depth_reached = max(depth_reached, floor_num)
	if floor_num > 10:
		state = State.WIN
		return
	generate_floor()
	message = "Floor " + str(floor_num)
	message_timer = 2.0

func die():
	state = State.DEAD
	total_gold = gold
	total_kills = enemies_killed

func _draw():
	if state == State.TITLE:
		draw_title()
	elif state == State.PLAY:
		draw_play()
	elif state == State.SHOP:
		draw_shop()
	elif state == State.DEAD:
		draw_dead()
	elif state == State.WIN:
		draw_win()

func draw_title():
	draw_texture_rect(SVG_CAVE, Rect2(0, 0, 1280, 720), false)
	var pulse = 0.7 + 0.3 * sin(t * 2)
	draw_rect(Rect2(440, 480, 400, 70), Color(0.1, 0.05, 0.15, 0.9))
	draw_rect(Rect2(440, 480, 400, 70), Color(1, 0.7, 0.3, pulse), false, 3)
	draw_string(font, Vector2(640, 525), "PRESS ENTER TO DESCEND", HORIZONTAL_ALIGNMENT_CENTER, 400, 28, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(640, 600), "Arrows: Move  SPACE: Jump  Z: Whip", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.6, 0.8))
	draw_string(font, Vector2(640, 630), "X: Bomb  C: Rope  E: Grab/Throw", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.6, 0.8))
	draw_string(font, Vector2(640, 680), "Depth markers: 1  5  10  15  20", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color(0.5, 0.4, 0.6))

func draw_play():
	var shake = Vector2.ZERO
	if screen_shake > 0:
		shake = Vector2(rng.randf_range(-screen_shake, screen_shake), rng.randf_range(-screen_shake, screen_shake))
	draw_set_transform(shake)
	RenderKit.draw_facility(self, t, false)
	var cam_x = clamp(player.pos.x - 640, 0, FLOOR_W * TILE - 1280)
	var cam_y = clamp(player.pos.y - 360, 0, FLOOR_H * TILE - 720)
	if FLOOR_W * TILE < 1280:
		cam_x = (FLOOR_W * TILE - 1280) / 2
	if FLOOR_H * TILE < 720:
		cam_y = (FLOOR_H * TILE - 720) / 2
	draw_set_transform(shake - Vector2(cam_x, cam_y))
	for y in range(FLOOR_H):
		for x in range(FLOOR_W):
			if tiles[y][x] == 1:
				var r = Rect2(x * TILE, y * TILE, TILE, TILE)
				draw_rect(r, Color(0.25, 0.18, 0.3))
				draw_rect(r, Color(0.4, 0.3, 0.45), false, 2)
				draw_rect(Rect2(x * TILE + 4, y * TILE + 4, TILE - 8, 6), Color(0.35, 0.25, 0.4))
	for r in ropes_active:
		draw_line(r.pos, r.pos + Vector2(0, r.length), Color(0.8, 0.7, 0.5), 4)
		draw_circle(r.pos, 6, Color(0.9, 0.8, 0.6))
	for tr in traps:
		if tr.type == 0:
			draw_rect(Rect2(tr.pos.x - 15, tr.pos.y - 15, 30, 30), Color(0.5, 0.2, 0.2))
			draw_circle(tr.pos, 8, Color(0.8, 0.3, 0.2))
		else:
			for i in range(3):
				draw_colored_polygon(PackedVector2Array([tr.pos + Vector2(-15 + i * 10, 10), tr.pos + Vector2(-10 + i * 10, -10), tr.pos + Vector2(-5 + i * 10, 10)]), Color(0.7, 0.7, 0.8))
	for it in items:
		if not it.collected:
			draw_texture_rect(SVG_GEM, Rect2(it.pos.x - 16, it.pos.y - 16, 32, 32), false)
	for p in pots:
		if not p.broken:
			draw_circle(p.pos, 14, Color(0.7, 0.5, 0.3))
			draw_circle(p.pos, 14, Color(0.5, 0.35, 0.2), false, 2)
			draw_rect(Rect2(p.pos.x - 8, p.pos.y - 18, 16, 6), Color(0.6, 0.4, 0.25))
	for e in enemies:
		if not e.alive:
			continue
		var col = Color(0.9, 0.3, 0.3) if e.hit_flash > 0 else Color(0.6, 0.2, 0.2)
		if e.type == 0:
			draw_circle(e.pos, 16, col)
			draw_circle(e.pos + Vector2(-5, -4), 4, Color(1, 1, 0.8))
			draw_circle(e.pos + Vector2(5, -4), 4, Color(1, 1, 0.8))
		else:
			draw_rect(Rect2(e.pos.x - 16, e.pos.y - 16, 32, 32), col)
			draw_rect(Rect2(e.pos.x - 10, e.pos.y - 10, 8, 8), Color(1, 1, 0.8))
			draw_rect(Rect2(e.pos.x + 2, e.pos.y - 10, 8, 8), Color(1, 1, 0.8))
	if shopkeeper.has("pos"):
		draw_texture_rect(SVG_SHOPKEEPER, Rect2(shopkeeper.pos.x - 24, shopkeeper.pos.y - 50, 48, 60), false)
		if shopkeeper.hostile:
			draw_circle(shopkeeper.pos + Vector2(0, -60), 8, Color(1, 0.2, 0.2))
	if ghost_active:
		draw_texture_rect(SVG_GHOST, Rect2(ghost.pos.x - 24, ghost.pos.y - 40, 48, 60), false)
	for b in bombs_active:
		var flash = 1.0 if int(b.timer * 10) % 2 == 0 else 0.5
		draw_circle(b.pos, 12, Color(0.2, 0.2, 0.2))
		draw_circle(b.pos + Vector2(0, -12), 4, Color(1, 0.5, 0.1, flash))
	for p in particles:
		draw_circle(p.pos, 4, Color(p.color.r, p.color.g, p.color.b, p.life))
	draw_rect(Rect2(exit_pos.x - 20, exit_pos.y - 40, 40, 40), Color(0.2, 0.8, 0.3, 0.7))
	draw_rect(Rect2(exit_pos.x - 20, exit_pos.y - 40, 40, 40), Color(0.4, 1, 0.5), false, 3)
	draw_string(font, Vector2(exit_pos.x - 30, exit_pos.y - 50), "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.5, 1, 0.6))
	if player.invuln > 0 and int(player.invuln * 10) % 2 == 0:
		pass
	else:
		draw_texture_rect(SVG_EXPLORER, Rect2(player.pos.x - 20, player.pos.y - 50, 40, 50), false)
	if player.whip_timer > 0:
		draw_line(player.pos + Vector2(player.facing * 15, -15), player.pos + Vector2(player.facing * 55, -15), Color(1, 0.9, 0.5), 4)
	draw_set_transform(Vector2.ZERO)
	draw_hud()

func draw_hud():
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(20, 40), "FLOOR " + str(floor_num), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(200, 40), "GOLD: " + str(gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(400, 40), "HP:", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.5, 0.5))
	for i in range(max_hp):
		var col = Color(1, 0.3, 0.3) if i < hp else Color(0.3, 0.15, 0.15)
		draw_circle(Vector2(460 + i * 28, 32), 10, col)
	draw_string(font, Vector2(640, 40), "ROPES: " + str(ropes), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.8, 0.7, 0.5))
	draw_string(font, Vector2(800, 40), "BOMBS: " + str(bombs), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.9, 0.6, 0.3))
	if ghost_active:
		var gt = 1.0 - clamp((ghost.pos.distance_to(player.pos) - 30) / 400.0, 0, 1)
		RenderKit.draw_meter(self, Rect2(1000, 20, 200, 24), gt, true)
		draw_string(font, Vector2(1000, 60), "GHOST", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.3, 0.3))
	else:
		var ratio = clamp(ghost_timer / GHOST_TIME, 0, 1)
		RenderKit.draw_meter(self, Rect2(1000, 20, 200, 24), ratio, ratio > 0.7)
		draw_string(font, Vector2(1000, 60), "GHOST TIMER", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.6, 0.8))
	if message_timer > 0:
		draw_rect(Rect2(440, 80, 400, 40), Color(0.1, 0.05, 0.15, 0.85))
		draw_string(font, Vector2(640, 108), message, HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 0.9, 0.5))
	if player.carried != null:
		draw_string(font, Vector2(20, 700), "Carrying pot - E to throw", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.8, 0.7, 0.5))

func draw_shop():
	RenderKit.draw_facility(self, t, true)
	RenderKit.draw_modal(self, Rect2(300, 120, 680, 520))
	draw_string(font, Vector2(640, 170), "SHOPKEEPER", HORIZONTAL_ALIGNMENT_CENTER, 680, 36, Color(1, 0.85, 0.4))
	draw_string(font, Vector2(640, 210), "Gold: " + str(gold), HORIZONTAL_ALIGNMENT_CENTER, 680, 24, Color(1, 0.9, 0.3))
	for i in range(shop_items.size()):
		var item = shop_items[i]
		var rect = Rect2(340, 240 + i * 100, 600, 80)
		RenderKit.draw_button(self, rect, not item.bought)
		var label = str(i + 1) + ". " + item.name + " - " + str(item.price) + "g"
		if item.bought:
			label += " [SOLD]"
		draw_string(font, Vector2(360, 285 + i * 100), label, HORIZONTAL_ALIGNMENT_LEFT, 560, 26, Color(1, 1, 1) if not item.bought else Color(0.5, 0.5, 0.5))
	RenderKit.draw_button(self, Rect2(540, 560, 200, 60), true)
	draw_string(font, Vector2(640, 598), "LEAVE (ESC)", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(1, 1, 1))
	if message_timer > 0:
		draw_string(font, Vector2(640, 650), message, HORIZONTAL_ALIGNMENT_CENTER, 680, 22, Color(1, 0.8, 0.3))

func draw_dead():
	RenderKit.draw_result_backdrop(self, t)
	draw_string(font, Vector2(640, 180), "YOU DIED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(0.9, 0.2, 0.2))
	draw_string(font, Vector2(640, 240), death_cause, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.8, 0.6, 0.6))
	RenderKit.draw_panel(self, Rect2(340, 280, 600, 260))
	draw_string(font, Vector2(640, 330), "Depth Reached: " + str(depth_reached), HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(1, 0.85, 0.5))
	draw_string(font, Vector2(640, 380), "Gold Collected: " + str(total_gold), HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(640, 430), "Enemies Defeated: " + str(total_kills), HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(0.9, 0.5, 0.4))
	draw_string(font, Vector2(640, 500), "Floors Cleared: " + str(floor_num - 1), HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.7, 0.6, 0.8))
	draw_string(font, Vector2(640, 600), "Press ENTER to return to surface", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.7, 0.6, 0.8))

func draw_win():
	RenderKit.draw_result_backdrop(self, t)
	draw_string(font, Vector2(640, 180), "YOU ESCAPED!", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(0.3, 1, 0.5))
	draw_string(font, Vector2(640, 240), "You conquered all 10 floors!", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.8, 1, 0.8))
	RenderKit.draw_panel(self, Rect2(340, 280, 600, 260))
	draw_string(font, Vector2(640, 330), "Total Gold: " + str(total_gold), HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(1, 0.9, 0.3))
	draw_string(font, Vector2(640, 380), "Enemies Defeated: " + str(total_kills), HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(0.9, 0.5, 0.4))
	draw_string(font, Vector2(640, 430), "Time: " + str(int(run_time)) + "s", HORIZONTAL_ALIGNMENT_CENTER, 600, 30, Color(0.7, 0.8, 1))
	draw_string(font, Vector2(640, 600), "Press ENTER to return to surface", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.7, 0.6, 0.8))