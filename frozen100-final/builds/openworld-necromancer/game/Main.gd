extends Node2D

const FONT_SIZE = 24
const TITLE_FONT_SIZE = 64
const HUD_FONT_SIZE = 22

const GRAVEYARD_TEX = preload("res://assets/authored/graveyard_title.svg")
const NECROMANCER_TEX = preload("res://assets/authored/necromancer.svg")
const SKELETON_TEX = preload("res://assets/authored/skeleton.svg")
const ZOMBIE_TEX = preload("res://assets/authored/zombie.svg")
const PALADIN_TEX = preload("res://assets/authored/paladin.svg")

const WORLD_W = 2400.0
const WORLD_H = 1600.0
const VIEW_W = 1280.0
const VIEW_H = 720.0

const STATE_TITLE = 0
const STATE_PLAY = 1
const STATE_RESULT = 2

const PALETTE_BG = Color(0.04, 0.03, 0.08)
const PALETTE_GROUND = Color(0.10, 0.08, 0.14)
const PALETTE_GROUND2 = Color(0.14, 0.11, 0.18)
const PALETTE_PANEL = Color(0.12, 0.09, 0.18, 0.92)
const PALETTE_BORDER = Color(0.55, 0.42, 0.75)
const PALETTE_TEXT = Color(0.92, 0.88, 0.78)
const PALETTE_DIM = Color(0.62, 0.58, 0.52)
const PALETTE_ACCENT = Color(0.55, 1.0, 0.68)
const PALETTE_DANGER = Color(1.0, 0.42, 0.42)
const PALETTE_GOLD = Color(0.95, 0.82, 0.42)
const PALETTE_SOUL = Color(0.62, 0.85, 1.0)

var state = STATE_TITLE
var t = 0.0
var rng = RandomNumberGenerator.new()

var player_pos = Vector2(1200, 800)
var player_hp = 100.0
var player_max_hp = 100.0
var player_power = 1
var soul_energy = 0.0
var infamy = 0.0
var army = []
var corpses = []
var enemies = []
var territories = []
var hunters = []
var projectiles = []
var particles = []
var floaters = []
var messages = []
var keys_down = {}
var mouse_pos = Vector2.ZERO
var mouse_clicked = false
var mouse_click_pos = Vector2.ZERO
var raise_target = null
var raise_progress = 0.0
var attack_cooldown = 0.0
var raise_cooldown = 0.0
var command_cooldown = 0.0
var game_time = 0.0
var hunter_spawn_timer = 0.0
var result_win = false
var result_text = ""
var scenario = ""
var camera_pos = Vector2(1200, 800)
var shake = 0.0
var title_pulse = 0.0
var play_button_rect = Rect2(540, 520, 200, 64)
var restart_button_rect = Rect2(540, 480, 200, 64)
var dismiss_button_rect = Rect2(1080, 640, 180, 44)
var raise_button_rect = Rect2(1080, 580, 180, 44)
var command_button_rect = Rect2(1080, 520, 180, 44)
var attack_button_rect = Rect2(1080, 460, 180, 44)

var font = null

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_setup_world()
	if scenario == "battle":
		state = STATE_PLAY
		player_pos = Vector2(1200, 800)
		_spawn_enemy(Vector2(1350, 800), "guard")
		_spawn_enemy(Vector2(1100, 850), "militia")
		_spawn_enemy(Vector2(1250, 700), "wolf")
		army.append(_make_minion("skeleton", Vector2(1150, 780)))
		army.append(_make_minion("skeleton", Vector2(1250, 820)))
		soul_energy = 30.0
	elif scenario == "army":
		state = STATE_PLAY
		player_pos = Vector2(1200, 800)
		player_power = 3
		army.append(_make_minion("skeleton", Vector2(1150, 780)))
		army.append(_make_minion("skeleton", Vector2(1250, 820)))
		army.append(_make_minion("zombie", Vector2(1180, 850)))
		army.append(_make_minion("zombie", Vector2(1220, 750)))
		corpses.append(_make_corpse(Vector2(1300, 800), "guard"))
		corpses.append(_make_corpse(Vector2(1100, 800), "militia"))
		soul_energy = 50.0
		infamy = 20.0
	elif scenario == "hunter":
		state = STATE_PLAY
		player_pos = Vector2(1200, 800)
		player_power = 4
		infamy = 60.0
		army.append(_make_minion("skeleton", Vector2(1150, 780)))
		army.append(_make_minion("zombie", Vector2(1250, 820)))
		army.append(_make_minion("skeleton", Vector2(1180, 850)))
		_spawn_hunter(Vector2(1500, 800))
		soul_energy = 80.0
	elif scenario == "conquest":
		state = STATE_PLAY
		player_pos = Vector2(1200, 800)
		player_power = 3
		infamy = 40.0
		army.append(_make_minion("skeleton", Vector2(1150, 780)))
		army.append(_make_minion("zombie", Vector2(1250, 820)))
		soul_energy = 60.0
		for terr in territories:
			if terr.pos.distance_to(Vector2(1200, 800)) < 400:
				terr.owner = "player"
				terr.garrison = 2
	elif scenario == "result":
		state = STATE_RESULT
		result_win = true
		result_text = "The land is yours. Your undead legions march unchallenged."
		infamy = 100.0
		soul_energy = 250.0

func _setup_world():
	territories.clear()
	territories.append({"pos": Vector2(600, 500), "name": "Mournhold Village", "owner": "neutral", "garrison": 0, "type": "village", "radius": 120.0})
	territories.append({"pos": Vector2(1800, 500), "name": "Ashen Keep", "owner": "neutral", "garrison": 0, "type": "keep", "radius": 140.0})
	territories.append({"pos": Vector2(600, 1200), "name": "Bonefield Graveyard", "owner": "neutral", "garrison": 0, "type": "graveyard", "radius": 130.0})
	territories.append({"pos": Vector2(1800, 1200), "name": "Thornwood Grove", "owner": "neutral", "garrison": 0, "type": "forest", "radius": 120.0})
	territories.append({"pos": Vector2(1200, 400), "name": "Ruined Abbey", "owner": "neutral", "garrison": 0, "type": "ruin", "radius": 110.0})
	enemies.clear()
	corpses.clear()
	army.clear()
	hunters.clear()
	projectiles.clear()
	particles.clear()
	floaters.clear()
	messages.clear()
	_spawn_enemy(Vector2(700, 600), "guard")
	_spawn_enemy(Vector2(750, 650), "militia")
	_spawn_enemy(Vector2(1700, 550), "guard")
	_spawn_enemy(Vector2(1750, 600), "militia")
	_spawn_enemy(Vector2(650, 1150), "wolf")
	_spawn_enemy(Vector2(700, 1200), "wolf")
	_spawn_enemy(Vector2(1750, 1150), "guard")
	_spawn_enemy(Vector2(1800, 1200), "militia")
	_spawn_enemy(Vector2(1200, 450), "guard")
	_spawn_enemy(Vector2(1250, 500), "militia")

func _spawn_enemy(pos, kind):
	var hp = 30.0
	var dmg = 8.0
	var speed = 60.0
	var color = Color(0.8, 0.3, 0.3)
	if kind == "guard":
		hp = 40.0
		dmg = 10.0
		speed = 55.0
		color = Color(0.7, 0.3, 0.3)
	elif kind == "militia":
		hp = 25.0
		dmg = 6.0
		speed = 70.0
		color = Color(0.8, 0.5, 0.3)
	elif kind == "wolf":
		hp = 20.0
		dmg = 12.0
		speed = 110.0
		color = Color(0.5, 0.4, 0.3)
	enemies.append({"pos": pos, "hp": hp, "max_hp": hp, "dmg": dmg, "speed": speed, "kind": kind, "color": color, "attack_cd": 0.0, "alive": true, "hit_flash": 0.0})

func _spawn_hunter(pos):
	hunters.append({"pos": pos, "hp": 150.0, "max_hp": 150.0, "dmg": 18.0, "speed": 75.0, "kind": "paladin", "attack_cd": 0.0, "alive": true, "hit_flash": 0.0, "ability_cd": 3.0})

func _make_minion(kind, pos):
	var hp = 30.0
	var dmg = 8.0
	var speed = 80.0
	if kind == "skeleton":
		hp = 30.0
		dmg = 8.0
		speed = 90.0
	elif kind == "zombie":
		hp = 60.0
		dmg = 12.0
		speed = 55.0
	return {"pos": pos, "hp": hp, "max_hp": hp, "dmg": dmg, "speed": speed, "kind": kind, "attack_cd": 0.0, "alive": true, "target": null, "hit_flash": 0.0}

func _make_corpse(pos, kind):
	var quality = 1
	if kind == "guard":
		quality = 2
	elif kind == "militia":
		quality = 1
	elif kind == "wolf":
		quality = 1
	elif kind == "paladin":
		quality = 3
	return {"pos": pos, "kind": kind, "quality": quality, "raise_time": 1.5, "progress": 0.0, "being_raised": false}

func _input(event):
	if event is InputEventKey:
		if event.pressed:
			keys_down[event.keycode] = true
			if event.keycode == KEY_ESCAPE:
				if state == STATE_PLAY:
					state = STATE_TITLE
				elif state == STATE_RESULT:
					state = STATE_TITLE
			if state == STATE_TITLE and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
				_start_game()
			if state == STATE_RESULT and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
				_start_game()
			if state == STATE_PLAY:
				if event.keycode == KEY_1:
					_do_attack()
				elif event.keycode == KEY_2:
					_do_raise()
				elif event.keycode == KEY_3:
					_do_command()
				elif event.keycode == KEY_4:
					_do_dismiss()
		else:
			keys_down[event.keycode] = false
	elif event is InputEventMouseButton:
		if event.pressed:
			mouse_clicked = true
			mouse_click_pos = event.position
			if state == STATE_TITLE and play_button_rect.has_point(event.position):
				_start_game()
			elif state == STATE_RESULT and restart_button_rect.has_point(event.position):
				_start_game()
			elif state == STATE_PLAY:
				if attack_button_rect.has_point(event.position):
					_do_attack()
				elif raise_button_rect.has_point(event.position):
					_do_raise()
				elif command_button_rect.has_point(event.position):
					_do_command()
				elif dismiss_button_rect.has_point(event.position):
					_do_dismiss()
				else:
					_do_attack()
	elif event is InputEventMouseMotion:
		mouse_pos = event.position

func _start_game():
	state = STATE_PLAY
	player_pos = Vector2(1200, 800)
	player_hp = 100.0
	player_max_hp = 100.0
	player_power = 1
	soul_energy = 0.0
	infamy = 0.0
	game_time = 0.0
	hunter_spawn_timer = 0.0
	army.clear()
	corpses.clear()
	enemies.clear()
	hunters.clear()
	projectiles.clear()
	particles.clear()
	floaters.clear()
	messages.clear()
	_setup_world()
	camera_pos = player_pos
	_add_message("You awaken in the graveyard. Raise the dead.")

func _add_message(text):
	messages.append({"text": text, "time": 3.0})

func _add_floater(pos, text, color):
	floaters.append({"pos": pos, "text": text, "color": color, "time": 1.2, "vy": -40.0})

func _add_particles(pos, color, count):
	for i in range(count):
		var angle = rng.randf() * TAU
		var speed = rng.randf_range(40.0, 120.0)
		particles.append({"pos": pos, "vel": Vector2(cos(angle), sin(angle)) * speed, "color": color, "life": 0.6, "max_life": 0.6})

func _do_attack():
	if attack_cooldown > 0:
		return
	attack_cooldown = 0.5
	var target = _find_nearest_enemy(player_pos, 350.0)
	if target != null:
		var dir = (target.pos - player_pos).normalized()
		projectiles.append({"pos": player_pos + dir * 30.0, "vel": dir * 500.0, "dmg": 15.0 + player_power * 3.0, "life": 1.0, "color": PALETTE_ACCENT})
		_add_particles(player_pos + dir * 30.0, PALETTE_ACCENT, 5)
	else:
		var dir = (mouse_pos + camera_pos - Vector2(VIEW_W/2, VIEW_H/2) - player_pos)
		if dir.length() > 1:
			dir = dir.normalized()
			projectiles.append({"pos": player_pos + dir * 30.0, "vel": dir * 500.0, "dmg": 15.0 + player_power * 3.0, "life": 1.0, "color": PALETTE_ACCENT})
			_add_particles(player_pos + dir * 30.0, PALETTE_ACCENT, 5)

func _do_raise():
	if raise_cooldown > 0:
		return
	raise_cooldown = 0.3
	var nearest = null
	var nearest_dist = 200.0
	for c in corpses:
		var d = c.pos.distance_to(player_pos)
		if d < nearest_dist:
			nearest_dist = d
			nearest = c
	if nearest != null:
		if army.size() >= player_power * 3:
			_add_message("Army at capacity! Dismiss a minion first.")
			return
		nearest.being_raised = true
		raise_target = nearest
		raise_progress = 0.0
		_add_message("Channeling raise spell...")
	else:
		_add_message("No corpses nearby.")

func _do_command():
	if command_cooldown > 0:
		return
	command_cooldown = 1.0
	var target = _find_nearest_enemy(player_pos, 500.0)
	if target != null:
		for m in army:
			m.target = target
		_add_message("Minions attack!")
	else:
		_add_message("No enemies to command against.")

func _do_dismiss():
	if army.size() > 0:
		var weakest = army[0]
		for m in army:
			if m.hp < weakest.hp:
				weakest = m
		army.erase(weakest)
		_add_particles(weakest.pos, Color(0.5, 0.5, 0.5), 8)
		_add_message("Dismissed a " + weakest.kind + ".")
	else:
		_add_message("No minions to dismiss.")

func _find_nearest_enemy(pos, max_dist):
	var nearest = null
	var nearest_dist = max_dist
	for e in enemies:
		if e.alive:
			var d = e.pos.distance_to(pos)
			if d < nearest_dist:
				nearest_dist = d
				nearest = e
	for h in hunters:
		if h.alive:
			var d = h.pos.distance_to(pos)
			if d < nearest_dist:
				nearest_dist = d
				nearest = h
	return nearest

func _process(delta):
	t += delta
	title_pulse += delta
	if state == STATE_TITLE:
		return
	if state == STATE_RESULT:
		return
	game_time += delta
	attack_cooldown = max(0.0, attack_cooldown - delta)
	raise_cooldown = max(0.0, raise_cooldown - delta)
	command_cooldown = max(0.0, command_cooldown - delta)
	shake = max(0.0, shake - delta * 3.0)
	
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
		player_pos += move * 220.0 * delta
		player_pos.x = clamp(player_pos.x, 50.0, WORLD_W - 50.0)
		player_pos.y = clamp(player_pos.y, 50.0, WORLD_H - 50.0)
	
	camera_pos = camera_pos.lerp(player_pos, delta * 5.0)
	
	_update_raise(delta)
	_update_enemies(delta)
	_update_army(delta)
	_update_hunters(delta)
	_update_projectiles(delta)
	_update_particles(delta)
	_update_floaters(delta)
	_update_messages(delta)
	_update_territories(delta)
	
	hunter_spawn_timer += delta
	if infamy >= 30.0 and hunter_spawn_timer > 15.0 and hunters.size() < 2:
		hunter_spawn_timer = 0.0
		var angle = rng.randf() * TAU
		var spawn_pos = player_pos + Vector2(cos(angle), sin(angle)) * 600.0
		spawn_pos.x = clamp(spawn_pos.x, 100.0, WORLD_W - 100.0)
		spawn_pos.y = clamp(spawn_pos.y, 100.0, WORLD_H - 100.0)
		_spawn_hunter(spawn_pos)
		_add_message("A hero hunter approaches!")
	
	if player_hp <= 0:
		state = STATE_RESULT
		result_win = false
		result_text = "Your body crumbles to dust. The hunt is over."
	
	if infamy >= 100.0 and _all_territories_owned():
		state = STATE_RESULT
		result_win = true
		result_text = "The land is yours. Your undead legions march unchallenged."

func _all_territories_owned():
	for terr in territories:
		if terr.owner != "player":
			return false
	return true

func _update_raise(delta):
	if raise_target != null:
		if not raise_target.being_raised:
			raise_target = null
			return
		raise_progress += delta
		raise_target.progress = raise_progress / raise_target.raise_time
		if raise_progress >= raise_target.raise_time:
			var kind = "skeleton"
			if raise_target.kind == "guard":
				kind = "skeleton"
			elif raise_target.kind == "militia":
				kind = "skeleton"
			elif raise_target.kind == "wolf":
				kind = "zombie"
			elif raise_target.kind == "paladin":
				kind = "zombie"
			var minion = _make_minion(kind, raise_target.pos)
			army.append(minion)
			_add_particles(raise_target.pos, PALETTE_ACCENT, 15)
			_add_floater(raise_target.pos, "Raised!", PALETTE_ACCENT)
			corpses.erase(raise_target)
			raise_target = null
			raise_progress = 0.0
			infamy += 2.0
			_add_message("A " + kind + " joins your army!")

func _update_enemies(delta):
	for e in enemies:
		if not e.alive:
			continue
		e.attack_cd = max(0.0, e.attack_cd - delta)
		e.hit_flash = max(0.0, e.hit_flash - delta)
		var dist = e.pos.distance_to(player_pos)
		if dist < 300.0:
			var dir = (player_pos - e.pos).normalized()
			if dist > 40.0:
				e.pos += dir * e.speed * delta
			elif e.attack_cd <= 0:
				e.attack_cd = 1.2
				player_hp -= e.dmg
				shake = 0.5
				_add_floater(player_pos, "-" + str(int(e.dmg)), PALETTE_DANGER)
				_add_particles(player_pos, PALETTE_DANGER, 6)
		for m in army:
			if m.alive:
				var md = e.pos.distance_to(m.pos)
				if md < 40.0 and e.attack_cd <= 0:
					e.attack_cd = 1.2
					m.hp -= e.dmg
					m.hit_flash = 0.2
					if m.hp <= 0:
						m.alive = false
						_add_particles(m.pos, Color(0.5, 0.5, 0.5), 10)
						_add_floater(m.pos, "Fallen", PALETTE_DANGER)
		if e.hp <= 0:
			e.alive = false
			corpses.append(_make_corpse(e.pos, e.kind))
			_add_particles(e.pos, e.color, 12)
			_add_floater(e.pos, "Slain", PALETTE_GOLD)
			soul_energy += 5.0
			infamy += 1.0
	army = army.filter(func(m): return m.alive)
	enemies = enemies.filter(func(e): return e.alive or e.hp > 0)

func _update_army(delta):
	for m in army:
		if not m.alive:
			continue
		m.attack_cd = max(0.0, m.attack_cd - delta)
		m.hit_flash = max(0.0, m.hit_flash - delta)
		var target = m.target
		if target == null or not target.alive:
			target = _find_nearest_enemy(m.pos, 400.0)
			m.target = target
		if target != null and target.alive:
			var dist = m.pos.distance_to(target.pos)
			if dist > 35.0:
				var dir = (target.pos - m.pos).normalized()
				m.pos += dir * m.speed * delta
			elif m.attack_cd <= 0:
				m.attack_cd = 0.8
				target.hp -= m.dmg
				target.hit_flash = 0.2
				_add_particles(target.pos, PALETTE_ACCENT, 4)
		else:
			var follow_target = player_pos + Vector2(cos(army.find(m) * 1.5) * 60.0, sin(army.find(m) * 1.5) * 60.0)
			var dist = m.pos.distance_to(follow_target)
			if dist > 20.0:
				var dir = (follow_target - m.pos).normalized()
				m.pos += dir * m.speed * 0.7 * delta

func _update_hunters(delta):
	for h in hunters:
		if not h.alive:
			continue
		h.attack_cd = max(0.0, h.attack_cd - delta)
		h.hit_flash = max(0.0, h.hit_flash - delta)
		h.ability_cd = max(0.0, h.ability_cd - delta)
		var dist = h.pos.distance_to(player_pos)
		if dist < 500.0:
			var dir = (player_pos - h.pos).normalized()
			if dist > 50.0:
				h.pos += dir * h.speed * delta
			elif h.attack_cd <= 0:
				h.attack_cd = 1.0
				player_hp -= h.dmg
				shake = 0.8
				_add_floater(player_pos, "-" + str(int(h.dmg)), PALETTE_DANGER)
				_add_particles(player_pos, PALETTE_DANGER, 8)
			if h.ability_cd <= 0 and dist < 200.0:
				h.ability_cd = 5.0
				_add_message("The paladin smites with holy light!")
				player_hp -= 10.0
				shake = 1.0
				_add_particles(player_pos, PALETTE_GOLD, 15)
		for m in army:
			if m.alive:
				var md = h.pos.distance_to(m.pos)
				if md < 45.0 and h.attack_cd <= 0:
					h.attack_cd = 1.0
					m.hp -= h.dmg * 0.7
					m.hit_flash = 0.2
					if m.hp <= 0:
						m.alive = false
						_add_particles(m.pos, Color(0.5, 0.5, 0.5), 10)
		if h.hp <= 0:
			h.alive = false
			corpses.append(_make_corpse(h.pos, "paladin"))
			_add_particles(h.pos, PALETTE_GOLD, 20)
			_add_floater(h.pos, "Hero Slain!", PALETTE_GOLD)
			soul_energy += 30.0
			infamy += 15.0
			_add_message("You have slain a hero hunter!")
	hunters = hunters.filter(func(h): return h.alive)

func _update_projectiles(delta):
	for p in projectiles:
		p.pos += p.vel * delta
		p.life -= delta
		for e in enemies:
			if e.alive and p.pos.distance_to(e.pos) < 30.0:
				e.hp -= p.dmg
				e.hit_flash = 0.2
				_add_particles(p.pos, p.color, 6)
				p.life = 0.0
				break
		for h in hunters:
			if h.alive and p.pos.distance_to(h.pos) < 35.0:
				h.hp -= p.dmg
				h.hit_flash = 0.2
				_add_particles(p.pos, p.color, 6)
				p.life = 0.0
				break
	projectiles = projectiles.filter(func(p): return p.life > 0.0)

func _update_particles(delta):
	for p in particles:
		p.pos += p.vel * delta
		p.vel *= 0.95
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0.0)

func _update_floaters(delta):
	for f in floaters:
		f.pos.y += f.vy * delta
		f.time -= delta
	floaters = floaters.filter(func(f): return f.time > 0.0)

func _update_messages(delta):
	for m in messages:
		m.time -= delta
	messages = messages.filter(func(m): return m.time > 0.0)

func _update_territories(delta):
	for terr in territories:
		if terr.owner == "player":
			soul_energy += 2.0 * delta
			if terr.garrison > 0:
				terr.garrison = min(terr.garrison, 5)
		var dist = player_pos.distance_to(terr.pos)
		if dist < terr.radius and terr.owner == "neutral":
			var enemies_near = 0
			for e in enemies:
				if e.alive and e.pos.distance_to(terr.pos) < terr.radius:
					enemies_near += 1
			if enemies_near == 0 and army.size() >= 2:
				terr.owner = "player"
				terr.garrison = min(army.size(), 3)
				infamy += 10.0
				soul_energy += 20.0
				_add_message("Captured " + terr.name + "!")
				_add_particles(terr.pos, PALETTE_ACCENT, 25)
				_add_floater(terr.pos, "Captured!", PALETTE_ACCENT)
				if player_power < 5:
					player_power += 1
					_add_message("Necromantic power increased to " + str(player_power) + "!")

func _draw():
	if state == STATE_TITLE:
		_draw_title()
	elif state == STATE_PLAY:
		_draw_play()
	elif state == STATE_RESULT:
		_draw_result()

func _draw_title():
	draw_texture_rect(GRAVEYARD_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	var pulse = 0.5 + 0.5 * sin(title_pulse * 2.0)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.3))
	var title_text = "NECROMANCER'S COVENANT"
	var tw = font.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE).x
	draw_string(font, Vector2((VIEW_W - tw) / 2 + 3, 203), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2((VIEW_W - tw) / 2, 200), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_FONT_SIZE, Color(0.85, 0.75, 0.95))
	var sub = "Raise the dead. Conquer the living."
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2((VIEW_W - sw) / 2, 260), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PALETTE_DIM)
	
	draw_texture_rect(NECROMANCER_TEX, Rect2(580, 300, 120, 160), false)
	
	var btn_color = Color(0.2, 0.15, 0.3, 0.9).lerp(Color(0.35, 0.25, 0.5, 0.95), pulse)
	draw_rect(play_button_rect, btn_color)
	draw_rect(play_button_rect, PALETTE_BORDER, false, 3.0)
	var btn_text = "BEGIN"
	var bw = font.get_string_size(btn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(play_button_rect.position.x + (play_button_rect.size.x - bw) / 2, play_button_rect.position.y + 44), btn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, PALETTE_TEXT)
	
	var controls = "WASD / Arrows: Move    |    1: Dark Bolt    |    2: Raise Dead    |    3: Command    |    4: Dismiss"
	var cw = font.get_string_size(controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2((VIEW_W - cw) / 2, 660), controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PALETTE_DIM)
	var hint = "Press ENTER or click BEGIN"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((VIEW_W - hw) / 2, 620), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(PALETTE_ACCENT, 0.6 + 0.4 * pulse))

func _draw_play():
	var cam_offset = Vector2(VIEW_W / 2, VIEW_H / 2) - camera_pos
	if shake > 0:
		cam_offset += Vector2(rng.randf_range(-shake * 8, shake * 8), rng.randf_range(-shake * 8, shake * 8))
	
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), PALETTE_BG)
	
	_draw_ground(cam_offset)
	_draw_territories(cam_offset)
	_draw_corpses(cam_offset)
	_draw_enemies(cam_offset)
	_draw_hunters(cam_offset)
	_draw_army(cam_offset)
	_draw_player(cam_offset)
	_draw_projectiles(cam_offset)
	_draw_particles(cam_offset)
	_draw_floaters(cam_offset)
	_draw_hud()
	_draw_messages()

func _draw_ground(cam_offset):
	var tile = 200.0
	var start_x = int((-cam_offset.x) / tile) - 1
	var start_y = int((-cam_offset.y) / tile) - 1
	var end_x = start_x + int(VIEW_W / tile) + 3
	var end_y = start_y + int(VIEW_H / tile) + 3
	for gx in range(start_x, end_x):
		for gy in range(start_y, end_y):
			var wx = gx * tile
			var wy = gy * tile
			var sx = wx + cam_offset.x
			var sy = wy + cam_offset.y
			var c = PALETTE_GROUND if (gx + gy) % 2 == 0 else PALETTE_GROUND2
			draw_rect(Rect2(sx, sy, tile, tile), c)
			if (gx * 7 + gy * 13) % 5 == 0:
				draw_circle(Vector2(sx + tile * 0.3, sy + tile * 0.6), 3, Color(0.2, 0.18, 0.25))
			if (gx * 3 + gy * 11) % 7 == 0:
				draw_circle(Vector2(sx + tile * 0.7, sy + tile * 0.3), 2, Color(0.18, 0.15, 0.22))
	
	var border = 20.0
	draw_rect(Rect2(cam_offset.x - border, cam_offset.y - border, WORLD_W + border * 2, border), Color(0.02, 0.01, 0.04))
	draw_rect(Rect2(cam_offset.x - border, cam_offset.y + WORLD_H, WORLD_W + border * 2, border), Color(0.02, 0.01, 0.04))
	draw_rect(Rect2(cam_offset.x - border, cam_offset.y, border, WORLD_H), Color(0.02, 0.01, 0.04))
	draw_rect(Rect2(cam_offset.x + WORLD_W, cam_offset.y, border, WORLD_H), Color(0.02, 0.01, 0.04))

func _draw_territories(cam_offset):
	for terr in territories:
		var sp = terr.pos + cam_offset
		if sp.x < -200 or sp.x > VIEW_W + 200 or sp.y < -200 or sp.y > VIEW_H + 200:
			continue
		var col = Color(0.3, 0.3, 0.35, 0.3)
		if terr.owner == "player":
			col = Color(0.3, 0.8, 0.4, 0.25)
		draw_circle(sp, terr.radius, col)
		draw_arc(sp, terr.radius, 0, TAU, 32, Color(col.r, col.g, col.b, 0.6), 3.0)
		
		if terr.type == "village":
			_draw_village(sp, terr)
		elif terr.type == "keep":
			_draw_keep(sp, terr)
		elif terr.type == "graveyard":
			_draw_graveyard(sp, terr)
		elif terr.type == "forest":
			_draw_forest(sp, terr)
		elif terr.type == "ruin":
			_draw_ruin(sp, terr)
		
		var name_col = PALETTE_ACCENT if terr.owner == "player" else PALETTE_DIM
		var nw = font.get_string_size(terr.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(font, Vector2(sp.x - nw / 2, sp.y - terr.radius - 10), terr.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, name_col)
		if terr.owner == "player":
			var gtxt = "Garrison: " + str(terr.garrison)
			var gw = font.get_string_size(gtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(font, Vector2(sp.x - gw / 2, sp.y - terr.radius + 8), gtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PALETTE_ACCENT)

func _draw_village(sp, terr):
	draw_rect(Rect2(sp.x - 40, sp.y - 20, 30, 40), Color(0.4, 0.3, 0.25))
	draw_rect(Rect2(sp.x - 40, sp.y - 20, 30, 40), Color(0.2, 0.15, 0.12), false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(sp.x - 45, sp.y - 20), Vector2(sp.x - 25, sp.y - 40), Vector2(sp.x - 5, sp.y - 20)]), Color(0.5, 0.2, 0.15))
	draw_rect(Rect2(sp.x + 10, sp.y - 10, 25, 30), Color(0.4, 0.3, 0.25))
	draw_rect(Rect2(sp.x + 10, sp.y - 10, 25, 30), Color(0.2, 0.15, 0.12), false, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(sp.x + 5, sp.y - 10), Vector2(sp.x + 22, sp.y - 28), Vector2(sp.x + 40, sp.y - 10)]), Color(0.5, 0.2, 0.15))
	draw_rect(Rect2(sp.x - 5, sp.y + 5, 10, 15), Color(0.15, 0.1, 0.08))

func _draw_keep(sp, terr):
	draw_rect(Rect2(sp.x - 50, sp.y - 40, 100, 80), Color(0.35, 0.32, 0.38))
	draw_rect(Rect2(sp.x - 50, sp.y - 40, 100, 80), Color(0.2, 0.18, 0.22), false, 3.0)
	for i in range(5):
		draw_rect(Rect2(sp.x - 50 + i * 22, sp.y - 50, 14, 12), Color(0.35, 0.32, 0.38))
	draw_rect(Rect2(sp.x - 15, sp.y + 10, 30, 30), Color(0.15, 0.12, 0.18))
	draw_rect(Rect2(sp.x - 15, sp.y + 10, 30, 30), Color(0.25, 0.22, 0.28), false, 2.0)

func _draw_graveyard(sp, terr):
	for i in range(5):
		var gx = sp.x - 40 + i * 20
		var gy = sp.y - 10 + (i % 2) * 15
		draw_rect(Rect2(gx, gy, 12, 25), Color(0.5, 0.5, 0.55))
		draw_rect(Rect2(gx, gy, 12, 25), Color(0.3, 0.3, 0.35), false, 1.5)
		draw_circle(Vector2(gx + 6, gy), 6, Color(0.5, 0.5, 0.55))
	draw_rect(Rect2(sp.x - 5, sp.y - 40, 10, 30), Color(0.4, 0.35, 0.3))
	draw_rect(Rect2(sp.x - 20, sp.y - 30, 40, 8), Color(0.4, 0.35, 0.3))

func _draw_forest(sp, terr):
	for i in range(6):
		var angle = i * TAU / 6.0
		var tx = sp.x + cos(angle) * 50
		var ty = sp.y + sin(angle) * 40
		draw_rect(Rect2(tx - 4, ty, 8, 20), Color(0.3, 0.2, 0.15))
		draw_circle(Vector2(tx, ty - 5), 18, Color(0.15, 0.35, 0.2))
		draw_circle(Vector2(tx, ty - 5), 18, Color(0.1, 0.25, 0.15), false, 2.0)

func _draw_ruin(sp, terr):
	draw_rect(Rect2(sp.x - 40, sp.y - 30, 15, 60), Color(0.4, 0.38, 0.42))
	draw_rect(Rect2(sp.x + 25, sp.y - 20, 15, 50), Color(0.4, 0.38, 0.42))
	draw_rect(Rect2(sp.x - 40, sp.y - 30, 80, 10), Color(0.35, 0.33, 0.38))
	draw_rect(Rect2(sp.x - 10, sp.y + 10, 20, 20), Color(0.3, 0.28, 0.32))

func _draw_corpses(cam_offset):
	for c in corpses:
		var sp = c.pos + cam_offset
		if sp.x < -50 or sp.x > VIEW_W + 50 or sp.y < -50 or sp.y > VIEW_H + 50:
			continue
		var col = Color(0.5, 0.45, 0.4)
		if c.kind == "guard":
			col = Color(0.6, 0.3, 0.3)
		elif c.kind == "militia":
			col = Color(0.6, 0.5, 0.3)
		elif c.kind == "wolf":
			col = Color(0.4, 0.35, 0.3)
		elif c.kind == "paladin":
			col = Color(0.8, 0.7, 0.3)
		draw_circle(sp, 14, Color(col.r, col.g, col.b, 0.6))
		draw_circle(sp, 14, col, false, 2.0)
		draw_line(sp + Vector2(-8, -8), sp + Vector2(8, 8), col, 2.0)
		draw_line(sp + Vector2(8, -8), sp + Vector2(-8, 8), col, 2.0)
		if c.being_raised:
			draw_arc(sp, 20, 0, TAU * c.progress, 24, PALETTE_ACCENT, 3.0)
			draw_circle(sp, 6, Color(PALETTE_ACCENT, 0.5 + 0.5 * sin(t * 10)))
		else:
			var qtxt = "Q" + str(c.quality)
			draw_string(font, sp + Vector2(-10, -20), qtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

func _draw_enemies(cam_offset):
	for e in enemies:
		if not e.alive:
			continue
		var sp = e.pos + cam_offset
		if sp.x < -50 or sp.x > VIEW_W + 50 or sp.y < -50 or sp.y > VIEW_H + 50:
			continue
		var col = e.color
		if e.hit_flash > 0:
			col = Color(1, 1, 1)
		draw_circle(sp + Vector2(0, 10), 16, Color(0, 0, 0, 0.3))
		draw_circle(sp, 16, col)
		draw_circle(sp, 16, Color(col.r * 0.6, col.g * 0.6, col.b * 0.6), false, 2.0)
		draw_circle(sp + Vector2(-5, -4), 3, Color(1, 0.9, 0.3))
		draw_circle(sp + Vector2(5, -4), 3, Color(1, 0.9, 0.3))
		var hp_ratio = e.hp / e.max_hp
		draw_rect(Rect2(sp.x - 18, sp.y - 28, 36, 5), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(sp.x - 18, sp.y - 28, 36 * hp_ratio, 5), PALETTE_DANGER)
		var kind_txt = e.kind.capitalize()
		var kw = font.get_string_size(kind_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(sp.x - kw / 2, sp.y - 32), kind_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, PALETTE_DIM)

func _draw_hunters(cam_offset):
	for h in hunters:
		if not h.alive:
			continue
		var sp = h.pos + cam_offset
		if sp.x < -80 or sp.x > VIEW_W + 80 or sp.y < -80 or sp.y > VIEW_H + 80:
			continue
		draw_circle(sp + Vector2(0, 15), 22, Color(0, 0, 0, 0.4))
		draw_texture_rect(PALADIN_TEX, Rect2(sp.x - 30, sp.y - 45, 60, 90), false)
		if h.hit_flash > 0:
			draw_circle(sp, 30, Color(1, 1, 1, 0.4))
		var hp_ratio = h.hp / h.max_hp
		draw_rect(Rect2(sp.x - 30, sp.y - 55, 60, 7), Color(0.2, 0.1, 0.1))
		draw_rect(Rect2(sp.x - 30, sp.y - 55, 60 * hp_ratio, 7), PALETTE_GOLD)
		var htxt = "PALADIN HUNTER"
		var hw = font.get_string_size(htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, Vector2(sp.x - hw / 2, sp.y - 62), htxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, PALETTE_GOLD)

func _draw_army(cam_offset):
	for m in army:
		if not m.alive:
			continue
		var sp = m.pos + cam_offset
		if sp.x < -50 or sp.x > VIEW_W + 50 or sp.y < -50 or sp.y > VIEW_H + 50:
			continue
		draw_circle(sp + Vector2(0, 12), 14, Color(0, 0, 0, 0.3))
		if m.kind == "skeleton":
			draw_texture_rect(SKELETON_TEX, Rect2(sp.x - 20, sp.y - 30, 40, 60), false)
		else:
			draw_texture_rect(ZOMBIE_TEX, Rect2(sp.x - 22, sp.y - 32, 44, 64), false)
		if m.hit_flash > 0:
			draw_circle(sp, 22, Color(1, 1, 1, 0.4))
		var hp_ratio = m.hp / m.max_hp
		draw_rect(Rect2(sp.x - 16, sp.y - 38, 32, 4), Color(0.1, 0.2, 0.1))
		draw_rect(Rect2(sp.x - 16, sp.y - 38, 32 * hp_ratio, 4), PALETTE_ACCENT)

func _draw_player(cam_offset):
	var sp = player_pos + cam_offset
	draw_circle(sp + Vector2(0, 20), 20, Color(0, 0, 0, 0.4))
	draw_texture_rect(NECROMANCER_TEX, Rect2(sp.x - 30, sp.y - 40, 60, 80), false)
	var aura = 0.3 + 0.2 * sin(t * 3.0)
	draw_circle(sp, 35, Color(PALETTE_ACCENT, aura * 0.3))
	draw_arc(sp, 35, 0, TAU, 32, Color(PALETTE_ACCENT, aura), 2.0)
	if attack_cooldown > 0:
		draw_arc(sp, 40, -PI/2, -PI/2 + TAU * (1.0 - attack_cooldown / 0.5), 24, PALETTE_ACCENT, 3.0)

func _draw_projectiles(cam_offset):
	for p in projectiles:
		var sp = p.pos + cam_offset
		draw_circle(sp, 8, p.color)
		draw_circle(sp, 12, Color(p.color.r, p.color.g, p.color.b, 0.3))
		draw_line(sp, sp - p.vel.normalized() * 20, Color(p.color.r, p.color.g, p.color.b, 0.5), 3.0)

func _draw_particles(cam_offset):
	for p in particles:
		var sp = p.pos + cam_offset
		var alpha = p.life / p.max_life
		draw_circle(sp, 4 * alpha, Color(p.color.r, p.color.g, p.color.b, alpha))

func _draw_floaters(cam_offset):
	for f in floaters:
		var sp = f.pos + cam_offset
		var alpha = min(1.0, f.time / 0.5)
		var tw = font.get_string_size(f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2(sp.x - tw / 2, sp.y), f.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(f.color.r, f.color.g, f.color.b, alpha))

func _draw_hud():
	draw_rect(Rect2(0, 0, VIEW_W, 70), Color(0.06, 0.04, 0.1, 0.9))
	draw_line(Vector2(0, 70), Vector2(VIEW_W, 70), PALETTE_BORDER, 2.0)
	
	draw_string(font, Vector2(20, 30), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_TEXT)
	draw_rect(Rect2(60, 12, 200, 22), Color(0.2, 0.05, 0.05))
	draw_rect(Rect2(60, 12, 200 * (player_hp / player_max_hp), 22), PALETTE_DANGER)
	draw_rect(Rect2(60, 12, 200, 22), PALETTE_BORDER, false, 2.0)
	draw_string(font, Vector2(270, 30), str(int(player_hp)) + "/" + str(int(player_max_hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PALETTE_TEXT)
	
	draw_string(font, Vector2(400, 30), "SOULS", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_SOUL)
	draw_string(font, Vector2(490, 30), str(int(soul_energy)), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_SOUL)
	
	draw_string(font, Vector2(620, 30), "INFAMY", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_GOLD)
	draw_rect(Rect2(720, 12, 150, 22), Color(0.15, 0.12, 0.05))
	draw_rect(Rect2(720, 12, 150 * min(1.0, infamy / 100.0), 22), PALETTE_GOLD)
	draw_rect(Rect2(720, 12, 150, 22), PALETTE_BORDER, false, 2.0)
	
	draw_string(font, Vector2(900, 30), "POWER", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_ACCENT)
	draw_string(font, Vector2(1000, 30), str(player_power), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_ACCENT)
	
	draw_string(font, Vector2(1080, 30), "ARMY", HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_TEXT)
	draw_string(font, Vector2(1160, 30), str(army.size()) + "/" + str(player_power * 3), HORIZONTAL_ALIGNMENT_LEFT, -1, HUD_FONT_SIZE, PALETTE_TEXT)
	
	draw_rect(Rect2(0, VIEW_H - 60, VIEW_W, 60), Color(0.06, 0.04, 0.1, 0.9))
	draw_line(Vector2(0, VIEW_H - 60), Vector2(VIEW_W, VIEW_H - 60), PALETTE_BORDER, 2.0)
	
	_draw_action_button(attack_button_rect, "1: Dark Bolt", attack_cooldown <= 0)
	_draw_action_button(raise_button_rect, "2: Raise Dead", raise_cooldown <= 0)
	_draw_action_button(command_button_rect, "3: Command", command_cooldown <= 0)
	_draw_action_button(dismiss_button_rect, "4: Dismiss", army.size() > 0)
	
	var army_text = "Army: "
	if army.size() == 0:
		army_text += "empty"
	else:
		var counts = {}
		for m in army:
			counts[m.kind] = counts.get(m.kind, 0) + 1
		var parts = []
		for k in counts:
			parts.append(str(counts[k]) + "x " + k)
		army_text += ", ".join(parts)
	draw_string(font, Vector2(20, VIEW_H - 22), army_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PALETTE_TEXT)
	
	var terr_text = "Territories: " + str(_count_owned()) + "/" + str(territories.size())
	draw_string(font, Vector2(500, VIEW_H - 22), terr_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PALETTE_TEXT)

func _draw_action_button(rect, text, active):
	var col = Color(0.15, 0.12, 0.22, 0.9) if active else Color(0.08, 0.06, 0.12, 0.9)
	draw_rect(rect, col)
	draw_rect(rect, PALETTE_BORDER if active else Color(0.3, 0.25, 0.35), false, 2.0)
	var tw = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_string(font, Vector2(rect.position.x + (rect.size.x - tw) / 2, rect.position.y + 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PALETTE_TEXT if active else PALETTE_DIM)

func _count_owned():
	var c = 0
	for terr in territories:
		if terr.owner == "player":
			c += 1
	return c

func _draw_messages():
	var y = 90
	for m in messages:
		var alpha = min(1.0, m.time / 0.5)
		var tw = font.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2((VIEW_W - tw) / 2 - 15, y - 22, tw + 30, 32), Color(0.1, 0.08, 0.15, 0.85 * alpha))
		draw_rect(Rect2((VIEW_W - tw) / 2 - 15, y - 22, tw + 30, 32), Color(PALETTE_BORDER.r, PALETTE_BORDER.g, PALETTE_BORDER.b, alpha), false, 2.0)
		draw_string(font, Vector2((VIEW_W - tw) / 2, y), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(PALETTE_TEXT.r, PALETTE_TEXT.g, PALETTE_TEXT.b, alpha))
		y += 40

func _draw_result():
	draw_texture_rect(GRAVEYARD_TEX, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, 0.6))
	
	var panel = Rect2(340, 180, 600, 360)
	draw_rect(panel, PALETTE_PANEL)
	draw_rect(panel, PALETTE_BORDER, false, 3.0)
	
	var title = "VICTORY" if result_win else "DEFEAT"
	var title_col = PALETTE_ACCENT if result_win else PALETTE_DANGER
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x
	draw_string(font, Vector2((VIEW_W - tw) / 2, 260), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, title_col)
	
	var lines = result_text.split(". ")
	var y = 320
	for line in lines:
		var lw = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(font, Vector2((VIEW_W - lw) / 2, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PALETTE_TEXT)
		y += 36
	
	var stats = "Infamy: " + str(int(infamy)) + "   Souls: " + str(int(soul_energy)) + "   Army: " + str(army.size())
	var sw = font.get_string_size(stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2((VIEW_W - sw) / 2, 440), stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PALETTE_GOLD)
	
	draw_rect(restart_button_rect, Color(0.2, 0.15, 0.3, 0.9))
	draw_rect(restart_button_rect, PALETTE_BORDER, false, 3.0)
	var btn_text = "PLAY AGAIN"
	var bw = font.get_string_size(btn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(font, Vector2(restart_button_rect.position.x + (restart_button_rect.size.x - bw) / 2, restart_button_rect.position.y + 42), btn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PALETTE_TEXT)
	
	var hint = "Press ENTER or click to restart"
	var hw = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(font, Vector2((VIEW_W - hw) / 2, 580), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PALETTE_DIM)