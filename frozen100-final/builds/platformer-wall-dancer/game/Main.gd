extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const ClimberTex = preload("res://assets/authored/climber.svg")
const CrystalTex = preload("res://assets/authored/crystal.svg")
const SpikeTex = preload("res://assets/authored/spike.svg")
const PortalTex = preload("res://assets/authored/portal.svg")
const CavernTex = preload("res://assets/authored/cavern_bg.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const GRAVITY = 1400.0
const MOVE_SPEED = 260.0
const JUMP_VEL = -520.0
const WALL_JUMP_VEL = -480.0
const WALL_JUMP_PUSH = 380.0
const CLIMB_SLIDE = 90.0
const DASH_SPEED = 900.0
const DASH_TIME = 0.16
const PLAYER_W = 34.0
const PLAYER_H = 46.0

var state = "title"
var chapter = 1
var room_index = 0
var deaths = 0
var chapter_deaths = 0
var chapter_time = 0.0
var best_times = {}
var unlocked_chapters = 1
var t = 0.0
var font = null

var player_pos = Vector2(120, 500)
var player_vel = Vector2.ZERO
var on_ground = false
var on_wall = 0
var dash_charge = 1
var dashing = false
var dash_timer = 0.0
var dash_dir = Vector2.ZERO
var facing = 1
var respawn_timer = 0.0
var room_clear_timer = 0.0
var room_transition = 0.0
var transition_dir = 1

var rooms = []
var current_room = null
var particles = []
var shake = 0.0
var flash = 0.0

var menu_sel = 0
var chapter_sel = 0

func _ready():
	font = ThemeDB.fallback_font
	_build_rooms()
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--scenario"):
			pass
	var scen = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scen = args[i + 1]
	if scen == "chapter1":
		state = "play"
		chapter = 1
		room_index = 0
		_load_room()
	elif scen == "chapter2":
		state = "play"
		chapter = 2
		room_index = 0
		_load_room()
	elif scen == "chapter3":
		state = "play"
		chapter = 3
		room_index = 0
		_load_room()
	elif scen == "chapter4":
		state = "play"
		chapter = 4
		room_index = 0
		_load_room()
	elif scen == "chapter5":
		state = "play"
		chapter = 5
		room_index = 0
		_load_room()
	elif scen == "hub":
		state = "hub"
		unlocked_chapters = 5
	elif scen == "victory":
		state = "victory"
		unlocked_chapters = 5

func _build_rooms():
	rooms = []
	# Chapter 1: basic platforms
	var c1 = []
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":300,"y":520,"w":200,"h":24},
		{"type":"plat","x":700,"y":420,"w":200,"h":24},
		{"type":"plat","x":1000,"y":300,"w":200,"h":24},
		{"type":"spike","x":600,"y":636,"w":80,"h":24},
		{"type":"portal","x":1150,"y":220,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":200,"y":500,"w":180,"h":24},
		{"type":"plat","x":500,"y":380,"w":180,"h":24},
		{"type":"plat","x":800,"y":500,"w":180,"h":24},
		{"type":"plat","x":1050,"y":340,"w":180,"h":24},
		{"type":"spike","x":400,"y":636,"w":100,"h":24},
		{"type":"spike","x":700,"y":636,"w":100,"h":24},
		{"type":"portal","x":1150,"y":260,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":150,"y":480,"w":160,"h":24},
		{"type":"plat","x":450,"y":360,"w":160,"h":24},
		{"type":"plat","x":750,"y":480,"w":160,"h":24},
		{"type":"plat","x":1050,"y":360,"w":160,"h":24},
		{"type":"spike","x":350,"y":636,"w":80,"h":24},
		{"type":"spike","x":650,"y":636,"w":80,"h":24},
		{"type":"spike","x":950,"y":636,"w":80,"h":24},
		{"type":"portal","x":1150,"y":280,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":300,"y":500,"w":120,"h":24},
		{"type":"plat","x":600,"y":380,"w":120,"h":24},
		{"type":"plat","x":900,"y":500,"w":120,"h":24},
		{"type":"spike","x":500,"y":636,"w":120,"h":24},
		{"type":"spike","x":800,"y":636,"w":120,"h":24},
		{"type":"portal","x":1150,"y":260,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":200,"y":520,"w":140,"h":24},
		{"type":"plat","x":500,"y":400,"w":140,"h":24},
		{"type":"plat","x":800,"y":520,"w":140,"h":24},
		{"type":"plat","x":1050,"y":380,"w":140,"h":24},
		{"type":"spike","x":400,"y":636,"w":100,"h":24},
		{"type":"spike","x":700,"y":636,"w":100,"h":24},
		{"type":"portal","x":1150,"y":300,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":250,"y":480,"w":160,"h":24},
		{"type":"plat","x":600,"y":360,"w":160,"h":24},
		{"type":"plat","x":950,"y":480,"w":160,"h":24},
		{"type":"spike","x":450,"y":636,"w":120,"h":24},
		{"type":"spike","x":800,"y":636,"w":120,"h":24},
		{"type":"portal","x":1150,"y":260,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":200,"y":500,"w":120,"h":24},
		{"type":"plat","x":450,"y":380,"w":120,"h":24},
		{"type":"plat","x":700,"y":500,"w":120,"h":24},
		{"type":"plat","x":950,"y":380,"w":120,"h":24},
		{"type":"spike","x":350,"y":636,"w":80,"h":24},
		{"type":"spike","x":600,"y":636,"w":80,"h":24},
		{"type":"spike","x":850,"y":636,"w":80,"h":24},
		{"type":"portal","x":1150,"y":280,"w":60,"h":80}
	], Vector2(120, 580)))
	c1.append(_room([
		{"type":"plat","x":0,"y":660,"w":1280,"h":60},
		{"type":"plat","x":0,"y":0,"w":40,"h":720},
		{"type":"plat","x":1240,"y":0,"w":40,"h":720},
		{"type":"plat","x":150,"y":520,"w":140,"h":24},
		{"type":"plat","x":400,"y":400,"w":140,"h":24},
		{"type":"plat","x":650,"y":520,"w":140,"h":24},
		{"type":"plat","x":900,"y":400,"w":140,"h":24},
		{"type":"plat","x":1100,"y":280,"w":140,"h":24},
		{"type":"spike","x":300,"y":636,"w":100,"h":24},
		{"type":"spike","x":550,"y":636,"w":100,"h":24},
		{"type":"spike","x":800,"y":636,"w":100,"h":24},
		{"type":"portal","x":1150,"y":180,"w":60,"h":80}
	], Vector2(120, 580)))
	rooms.append(c1)
	# Chapter 2: wind currents
	var c2 = []
	for i in range(8):
		var r = _room([
			{"type":"plat","x":0,"y":660,"w":1280,"h":60},
			{"type":"plat","x":0,"y":0,"w":40,"h":720},
			{"type":"plat","x":1240,"y":0,"w":40,"h":720},
			{"type":"plat","x":200 + i*40,"y":500,"w":140,"h":24},
			{"type":"plat","x":500 + i*30,"y":380,"w":140,"h":24},
			{"type":"plat","x":800 + i*20,"y":500,"w":140,"h":24},
			{"type":"plat","x":1050,"y":360,"w":140,"h":24},
			{"type":"wind","x":400,"y":200,"w":200,"h":300,"dir":-1},
			{"type":"spike","x":600,"y":636,"w":100,"h":24},
			{"type":"portal","x":1150,"y":260,"w":60,"h":80}
		], Vector2(120, 580))
		c2.append(r)
	rooms.append(c2)
	# Chapter 3: crumbling walls
	var c3 = []
	for i in range(8):
		var r = _room([
			{"type":"plat","x":0,"y":660,"w":1280,"h":60},
			{"type":"plat","x":0,"y":0,"w":40,"h":720},
			{"type":"plat","x":1240,"y":0,"w":40,"h":720},
			{"type":"plat","x":250,"y":500,"w":140,"h":24},
			{"type":"crumble","x":550,"y":400,"w":140,"h":24},
			{"type":"crumble","x":850,"y":500,"w":140,"h":24},
			{"type":"plat","x":1050,"y":360,"w":140,"h":24},
			{"type":"spike","x":450,"y":636,"w":100,"h":24},
			{"type":"spike","x":750,"y":636,"w":100,"h":24},
			{"type":"portal","x":1150,"y":260,"w":60,"h":80}
		], Vector2(120, 580))
		c3.append(r)
	rooms.append(c3)
	# Chapter 4: moving spikes
	var c4 = []
	for i in range(8):
		var r = _room([
			{"type":"plat","x":0,"y":660,"w":1280,"h":60},
			{"type":"plat","x":0,"y":0,"w":40,"h":720},
			{"type":"plat","x":1240,"y":0,"w":40,"h":720},
			{"type":"plat","x":200,"y":500,"w":140,"h":24},
			{"type":"plat","x":500,"y":380,"w":140,"h":24},
			{"type":"plat","x":800,"y":500,"w":140,"h":24},
			{"type":"plat","x":1050,"y":360,"w":140,"h":24},
			{"type":"mspike","x":400,"y":300,"w":60,"h":60,"range":200,"speed":1.5},
			{"type":"mspike","x":700,"y":200,"w":60,"h":60,"range":150,"speed":2.0},
			{"type":"portal","x":1150,"y":260,"w":60,"h":80}
		], Vector2(120, 580))
		c4.append(r)
	rooms.append(c4)
	# Chapter 5: gravity flips + gates
	var c5 = []
	for i in range(8):
		var r = _room([
			{"type":"plat","x":0,"y":660,"w":1280,"h":60},
			{"type":"plat","x":0,"y":0,"w":40,"h":720},
			{"type":"plat","x":1240,"y":0,"w":40,"h":720},
			{"type":"plat","x":200,"y":500,"w":140,"h":24},
			{"type":"plat","x":500,"y":380,"w":140,"h":24},
			{"type":"plat","x":800,"y":500,"w":140,"h":24},
			{"type":"plat","x":1050,"y":360,"w":140,"h":24},
			{"type":"gate","x":600,"y":200,"w":40,"h":200,"period":2.0},
			{"type":"spike","x":400,"y":636,"w":100,"h":24},
			{"type":"spike","x":800,"y":636,"w":100,"h":24},
			{"type":"portal","x":1150,"y":260,"w":60,"h":80}
		], Vector2(120, 580))
		c5.append(r)
	rooms.append(c5)

func _room(objs, spawn):
	return {"objs": objs, "spawn": spawn}

func _load_room():
	if chapter < 1 or chapter > rooms.size():
		return
	var ch = rooms[chapter - 1]
	if room_index >= ch.size():
		room_index = 0
	current_room = ch[room_index]
	player_pos = current_room["spawn"]
	player_vel = Vector2.ZERO
	on_ground = false
	on_wall = 0
	dash_charge = 1
	dashing = false
	dash_timer = 0.0
	respawn_timer = 0.0
	room_clear_timer = 0.0
	room_transition = 0.0
	for o in current_room["objs"]:
		if o["type"] == "crumble":
			o["timer"] = 0.0
			o["broken"] = false
		if o["type"] == "mspike":
			o["phase"] = 0.0
		if o["type"] == "gate":
			o["phase"] = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		if state == "title":
			if k == KEY_ENTER or k == KEY_SPACE:
				state = "hub"
				menu_sel = 0
			elif k == KEY_ESCAPE:
				get_tree().quit()
		elif state == "hub":
			if k == KEY_UP or k == KEY_W:
				menu_sel = max(0, menu_sel - 1)
			elif k == KEY_DOWN or k == KEY_S:
				menu_sel = min(unlocked_chapters - 1, menu_sel + 1)
			elif k == KEY_ENTER or k == KEY_SPACE:
				if menu_sel < unlocked_chapters:
					chapter = menu_sel + 1
					room_index = 0
					chapter_deaths = 0
					chapter_time = 0.0
					state = "play"
					_load_room()
			elif k == KEY_ESCAPE:
				state = "title"
		elif state == "play":
			if k == KEY_ESCAPE:
				state = "hub"
			elif k == KEY_SPACE or k == KEY_Z:
				_do_jump()
			elif k == KEY_SHIFT or k == KEY_X:
				_do_dash()
		elif state == "victory":
			if k == KEY_ENTER or k == KEY_SPACE:
				state = "hub"
				menu_sel = 0
			elif k == KEY_ESCAPE:
				state = "title"

func _do_jump():
	if on_ground:
		player_vel.y = JUMP_VEL
		on_ground = false
		_spawn_particles(player_pos + Vector2(0, PLAYER_H/2), Color(0.5, 0.9, 1.0), 6)
	elif on_wall != 0:
		player_vel.y = WALL_JUMP_VEL
		player_vel.x = -on_wall * WALL_JUMP_PUSH
		on_wall = 0
		dash_charge = 1
		_spawn_particles(player_pos + Vector2(on_wall * PLAYER_W/2, 0), Color(1.0, 0.8, 0.4), 8)

func _do_dash():
	if dash_charge > 0 and not dashing:
		var dir = Vector2.ZERO
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir.x = -1
		elif Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir.x = 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			dir.y = -1
		elif Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			dir.y = 1
		if dir == Vector2.ZERO:
			dir = Vector2(facing, 0)
		dir = dir.normalized()
		dash_dir = dir
		dashing = true
		dash_timer = DASH_TIME
		dash_charge = 0
		player_vel = dir * DASH_SPEED
		_spawn_particles(player_pos, Color(1.0, 0.7, 0.3), 10)

func _process(delta):
	t += delta
	if state == "play":
		chapter_time += delta
		_update_play(delta)
	elif state == "title":
		pass
	_update_particles(delta)
	shake = max(0.0, shake - delta * 8.0)
	flash = max(0.0, flash - delta * 3.0)
	queue_redraw()

func _update_play(delta):
	if respawn_timer > 0:
		respawn_timer -= delta
		if respawn_timer <= 0:
			_load_room()
		return
	if room_clear_timer > 0:
		room_clear_timer -= delta
		room_transition += delta * 3.0
		if room_clear_timer <= 0:
			room_index += 1
			if room_index >= rooms[chapter - 1].size():
				_complete_chapter()
			else:
				_load_room()
		return
	if current_room == null:
		return
	# Update hazards
	for o in current_room["objs"]:
		if o["type"] == "crumble":
			if o.get("broken", false):
				o["timer"] -= delta
				if o["timer"] <= 0:
					o["broken"] = false
					o["timer"] = 0.0
		if o["type"] == "mspike":
			o["phase"] += delta * o["speed"]
		if o["type"] == "gate":
			o["phase"] += delta
	# Input
	var move = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	if move != 0:
		facing = int(sign(move))
	if dashing:
		dash_timer -= delta
		if dash_timer <= 0:
			dashing = false
			player_vel *= 0.3
	else:
		player_vel.x = move * MOVE_SPEED
		# Gravity
		var grav = GRAVITY
		if on_wall != 0 and player_vel.y > 0:
			player_vel.y = CLIMB_SLIDE
		else:
			player_vel.y += grav * delta
		# Wind
		for o in current_room["objs"]:
			if o["type"] == "wind":
				var wr = Rect2(o["x"], o["y"], o["w"], o["h"])
				if wr.has_point(player_pos):
					player_vel.x += o["dir"] * 400.0 * delta
	# Move X
	player_pos.x += player_vel.x * delta
	_resolve_collisions(true)
	# Move Y
	player_pos.y += player_vel.y * delta
	_resolve_collisions(false)
	# Check hazards
	_check_hazards()
	# Check portal
	for o in current_room["objs"]:
		if o["type"] == "portal":
			var pr = Rect2(o["x"], o["y"], o["w"], o["h"])
			if pr.intersects(Rect2(player_pos.x - PLAYER_W/2, player_pos.y - PLAYER_H/2, PLAYER_W, PLAYER_H)):
				room_clear_timer = 0.5
				room_transition = 0.0
				_spawn_particles(player_pos, Color(1.0, 0.9, 0.4), 20)
				flash = 1.0
	# Fall off
	if player_pos.y > VIEW_H + 100:
		_die()

func _resolve_collisions(horizontal):
	on_ground = false
	on_wall = 0
	var pr = Rect2(player_pos.x - PLAYER_W/2, player_pos.y - PLAYER_H/2, PLAYER_W, PLAYER_H)
	for o in current_room["objs"]:
		if o["type"] != "plat" and o["type"] != "crumble":
			continue
		if o["type"] == "crumble" and o.get("broken", false):
			continue
		var r = Rect2(o["x"], o["y"], o["w"], o["h"])
		if not pr.intersects(r):
			continue
		if horizontal:
			if player_vel.x > 0:
				player_pos.x = r.position.x - PLAYER_W/2
				on_wall = 1
			elif player_vel.x < 0:
				player_pos.x = r.position.x + r.size.x + PLAYER_W/2
				on_wall = -1
			player_vel.x = 0
			dash_charge = 1
			if dashing:
				dashing = false
		else:
			if player_vel.y > 0:
				player_pos.y = r.position.y - PLAYER_H/2
				on_ground = true
				dash_charge = 1
				if dashing:
					dashing = false
			elif player_vel.y < 0:
				player_pos.y = r.position.y + r.size.y + PLAYER_H/2
			player_vel.y = 0
		pr = Rect2(player_pos.x - PLAYER_W/2, player_pos.y - PLAYER_H/2, PLAYER_W, PLAYER_H)
	# Crumble trigger
	if on_ground:
		for o in current_room["objs"]:
			if o["type"] == "crumble" and not o.get("broken", false):
				var r = Rect2(o["x"], o["y"], o["w"], o["h"])
				if r.intersects(Rect2(player_pos.x - PLAYER_W/2, player_pos.y - PLAYER_H/2 + PLAYER_H, PLAYER_W, 4)):
					o["timer"] += 0.016
					if o["timer"] > 0.5:
						o["broken"] = true
						o["timer"] = 2.0
						_spawn_particles(Vector2(o["x"] + o["w"]/2, o["y"] + o["h"]/2), Color(0.6, 0.5, 0.4), 8)

func _check_hazards():
	var pr = Rect2(player_pos.x - PLAYER_W/2 + 4, player_pos.y - PLAYER_H/2 + 4, PLAYER_W - 8, PLAYER_H - 8)
	for o in current_room["objs"]:
		if o["type"] == "spike":
			var r = Rect2(o["x"], o["y"], o["w"], o["h"])
			if pr.intersects(r):
				_die()
				return
		elif o["type"] == "mspike":
			var off = sin(o["phase"]) * o["range"]
			var r = Rect2(o["x"] + off, o["y"], o["w"], o["h"])
			if pr.intersects(r):
				_die()
				return
		elif o["type"] == "gate":
			var open = fmod(o["phase"], o["period"]) < o["period"] * 0.5
			if not open:
				var r = Rect2(o["x"], o["y"], o["w"], o["h"])
				if pr.intersects(r):
					_die()
					return

func _die():
	deaths += 1
	chapter_deaths += 1
	respawn_timer = 0.4
	shake = 1.0
	flash = 0.8
	_spawn_particles(player_pos, Color(1.0, 0.3, 0.4), 16)

func _complete_chapter():
	var key = "ch" + str(chapter)
	if not best_times.has(key) or chapter_time < best_times[key]:
		best_times[key] = chapter_time
	if chapter >= unlocked_chapters:
		unlocked_chapters = min(5, chapter + 1)
	if chapter >= 5:
		state = "victory"
	else:
		state = "hub"
		menu_sel = min(unlocked_chapters - 1, chapter)

func _spawn_particles(pos, col, count):
	for i in range(count):
		var a = randf() * TAU
		var s = randf_range(80, 300)
		particles.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * s, "life": 0.5, "max": 0.5, "col": col, "size": randf_range(3, 7)})

func _update_particles(delta):
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.94
		p["life"] -= delta
		if p["life"] <= 0:
			particles.remove_at(i)

func _draw():
	var f = font
	if state == "title":
		_draw_title(f)
	elif state == "hub":
		_draw_hub(f)
	elif state == "play":
		_draw_play(f)
	elif state == "victory":
		_draw_victory(f)

func _draw_title(f):
	draw_texture_rect(CavernTex, Rect2(0, 0, VIEW_W, VIEW_H), false)
	# Floating crystals
	for i in range(5):
		var cx = 150 + i * 250
		var cy = 200 + sin(t * 0.8 + i) * 20
		draw_texture_rect(CrystalTex, Rect2(cx - 40, cy - 60, 80, 120), false, Color(1, 1, 1, 0.4))
	# Title panel
	var panel = Rect2(340, 180, 600, 360)
	RenderKit.draw_panel(self, panel)
	draw_string(f, Vector2(400, 280), "WALL DANCER", HORIZONTAL_ALIGNMENT_CENTER, 480, 64, Color(0.5, 0.95, 1.0))
	draw_string(f, Vector2(400, 330), "Cling. Dash. Ascend.", HORIZONTAL_ALIGNMENT_CENTER, 480, 26, Color(0.7, 0.85, 0.95))
	# Climber illustration
	draw_texture_rect(ClimberTex, Rect2(600, 360, 80, 100), false)
	# Start button
	var btn = Rect2(490, 470, 300, 60)
	RenderKit.draw_button(self, btn, true)
	draw_string(f, Vector2(490, 508), "PRESS ENTER TO START", HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(1, 1, 1))
	draw_string(f, Vector2(0, 700), "Arrows: Move  |  Space: Jump  |  Shift: Dash  |  Esc: Quit", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.75, 0.85))

func _draw_hub(f):
	draw_texture_rect(CavernTex, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_panel(self, Rect2(240, 60, 800, 600))
	draw_string(f, Vector2(240, 130), "CHAPTER SELECT", HORIZONTAL_ALIGNMENT_CENTER, 800, 44, Color(0.5, 0.95, 1.0))
	var names = ["Crystal Halls", "Wind Tunnels", "Crumbling Depths", "Spike Gauntlet", "Gravity Vault"]
	for i in range(5):
		var y = 180 + i * 90
		var locked = i >= unlocked_chapters
		var sel = i == menu_sel
		var r = Rect2(320, y, 640, 70)
		RenderKit.draw_button(self, r, not locked)
		if sel:
			draw_rect(r, Color(0.5, 0.95, 1.0, 0.3), false, 4)
		var col = Color(0.4, 0.5, 0.6) if locked else Color(1, 1, 1)
		var label = "Chapter " + str(i + 1) + ": " + names[i]
		if locked:
			label += "  [LOCKED]"
		draw_string(f, Vector2(340, y + 44), label, HORIZONTAL_ALIGNMENT_LEFT, 600, 26, col)
		var key = "ch" + str(i + 1)
		if best_times.has(key):
			draw_string(f, Vector2(800, y + 44), "Best: %.1fs" % best_times[key], HORIZONTAL_ALIGNMENT_RIGHT, 140, 22, Color(1.0, 0.85, 0.4))
	draw_string(f, Vector2(0, 700), "Up/Down: Select  |  Enter: Play  |  Esc: Back", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color(0.6, 0.75, 0.85))

func _draw_play(f):
	var ox = 0.0
	var oy = 0.0
	if shake > 0:
		ox = randf_range(-8, 8) * shake
		oy = randf_range(-8, 8) * shake
	draw_set_transform(Vector2(ox, oy))
	draw_texture_rect(CavernTex, Rect2(0, 0, VIEW_W, VIEW_H), false)
	if current_room == null:
		return
	# Draw objects
	for o in current_room["objs"]:
		if o["type"] == "plat":
			draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), Color(0.15, 0.3, 0.45))
			draw_rect(Rect2(o["x"], o["y"], o["w"], 6), Color(0.4, 0.8, 1.0))
			draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), Color(0.3, 0.6, 0.8), false, 2)
		elif o["type"] == "crumble":
			if o.get("broken", false):
				draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), Color(0.3, 0.2, 0.15, 0.3))
			else:
				var c = Color(0.6, 0.45, 0.3)
				if o.get("timer", 0) > 0:
					c = Color(1.0, 0.5, 0.3)
				draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), c)
				draw_rect(Rect2(o["x"], o["y"], o["w"], 6), Color(0.9, 0.7, 0.4))
				draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), Color(0.3, 0.2, 0.1), false, 2)
		elif o["type"] == "spike":
			for sx in range(int(o["x"]), int(o["x"] + o["w"]), 24):
				draw_texture_rect(SpikeTex, Rect2(sx, o["y"] - 8, 24, 32), false)
		elif o["type"] == "mspike":
			var off = sin(o["phase"]) * o["range"]
			draw_texture_rect(SpikeTex, Rect2(o["x"] + off, o["y"], o["w"], o["h"]), false)
		elif o["type"] == "wind":
			var wr = Rect2(o["x"], o["y"], o["w"], o["h"])
			draw_rect(wr, Color(0.5, 0.8, 1.0, 0.12))
			for i in range(6):
				var wy = o["y"] + fmod(t * 200 + i * 50, o["h"])
				var wx = o["x"] + o["w"]/2 + sin(t * 3 + i) * 40
				draw_line(Vector2(wx, wy), Vector2(wx + o["dir"] * 60, wy), Color(0.6, 0.9, 1.0, 0.5), 3)
		elif o["type"] == "gate":
			var open = fmod(o["phase"], o["period"]) < o["period"] * 0.5
			var gc = Color(0.3, 0.9, 0.5, 0.7) if open else Color(1.0, 0.3, 0.3, 0.9)
			draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), gc)
			draw_rect(Rect2(o["x"], o["y"], o["w"], o["h"]), Color(0.1, 0.1, 0.1), false, 3)
		elif o["type"] == "portal":
			draw_texture_rect(PortalTex, Rect2(o["x"], o["y"], o["w"], o["h"]), false)
	# Particles
	for p in particles:
		var a = p["life"] / p["max"]
		draw_circle(p["pos"], p["size"] * a, Color(p["col"].r, p["col"].g, p["col"].b, a))
	# Player
	if respawn_timer <= 0:
		var pcol = Color(1, 1, 1)
		if dashing:
			pcol = Color(1.0, 0.8, 0.4)
		elif on_wall != 0:
			pcol = Color(0.7, 1.0, 0.9)
		draw_texture_rect(ClimberTex, Rect2(player_pos.x - PLAYER_W/2, player_pos.y - PLAYER_H/2, PLAYER_W, PLAYER_H), false, pcol)
		# Dash charge indicator
		if dash_charge > 0:
			draw_circle(player_pos + Vector2(0, -PLAYER_H/2 - 12), 6, Color(1.0, 0.8, 0.3))
	draw_set_transform(Vector2.ZERO)
	# HUD
	RenderKit.draw_top_bar(self)
	draw_string(f, Vector2(20, 40), "Chapter %d  Room %d/%d" % [chapter, room_index + 1, rooms[chapter - 1].size()], HORIZONTAL_ALIGNMENT_LEFT, 400, 24, Color(0.8, 0.95, 1.0))
	draw_string(f, Vector2(500, 40), "Deaths: %d" % chapter_deaths, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(1.0, 0.6, 0.6))
	draw_string(f, Vector2(750, 40), "Time: %.1fs" % chapter_time, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 1.0, 0.8))
	# Dash meter
	var meter = Rect2(1000, 20, 200, 24)
	RenderKit.draw_meter(self, meter, float(dash_charge), dash_charge == 0)
	# Flash
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 1, 1, flash * 0.3))
	# Room clear overlay
	if room_clear_timer > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0, 0, 0, room_transition * 0.5))

func _draw_victory(f):
	draw_texture_rect(CavernTex, Rect2(0, 0, VIEW_W, VIEW_H), false)
	RenderKit.draw_result_backdrop(self, t)
	RenderKit.draw_panel(self, Rect2(340, 160, 600, 400))
	draw_string(f, Vector2(340, 250), "ASCENDED!", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, Color(1.0, 0.9, 0.4))
	draw_string(f, Vector2(340, 310), "You conquered all five chapters.", HORIZONTAL_ALIGNMENT_CENTER, 600, 26, Color(0.8, 0.95, 1.0))
	draw_string(f, Vector2(340, 360), "Total Deaths: %d" % deaths, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(1.0, 0.6, 0.6))
	draw_texture_rect(ClimberTex, Rect2(600, 380, 80, 100), false)
	RenderKit.draw_button(self, Rect2(490, 490, 300, 60), true)
	draw_string(f, Vector2(490, 528), "PRESS ENTER", HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color(1, 1, 1))