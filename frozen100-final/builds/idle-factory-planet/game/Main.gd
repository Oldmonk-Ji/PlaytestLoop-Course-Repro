extends Node2D

const PlanetTex = preload("res://assets/authored/planet.svg")
const MinerTex = preload("res://assets/authored/miner.svg")
const SmelterTex = preload("res://assets/authored/smelter.svg")
const FabricatorTex = preload("res://assets/authored/fabricator.svg")
const SellerTex = preload("res://assets/authored/seller.svg")

const GRID_X = 60
const GRID_Y = 150
const CELL = 76
const GRID_W = 8
const GRID_H = 6

const MACHINES = [
	{"id": "miner", "name": "Miner", "cost": 0, "tex": MinerTex, "color": Color(0.55, 0.75, 0.9)},
	{"id": "smelter", "name": "Smelter", "cost": 25, "tex": SmelterTex, "color": Color(0.9, 0.55, 0.3)},
	{"id": "fabricator", "name": "Fabricator", "cost": 80, "tex": FabricatorTex, "color": Color(0.5, 0.65, 0.85)},
	{"id": "seller", "name": "Seller", "cost": 150, "tex": SellerTex, "color": Color(0.95, 0.8, 0.35)},
]

const TECHS = [
	{"id": "fast_miner", "name": "Turbo Drills", "cost": 60, "desc": "Miners +50% speed"},
	{"id": "fast_smelt", "name": "Hot Forges", "cost": 120, "desc": "Smelters +50% speed"},
	{"id": "buffer", "name": "Storage Buffers", "cost": 200, "desc": "Machines hold +2 output"},
	{"id": "multi", "name": "Multi-Fab", "cost": 350, "desc": "Fabricators +100% speed"},
]

var state = "title"
var credits = 0.0
var total_credits = 0.0
var ore_remaining = 500.0
var ore_max = 500.0
var planet = 1
var prestige_mult = 1.0
var research = {}
var grid = []
var selected_machine = 0
var dragging = false
var drag_pos = Vector2.ZERO
var time = 0.0
var message = ""
var message_timer = 0.0
var research_open = false
var particles = []
var flow_phase = 0.0
var last_ore = 0.0
var ore_rate = 0.0
var credit_rate = 0.0
var rate_sample_timer = 0.0
var rate_sample_credits = 0.0
var rate_sample_ore = 0.0
var font = null

func _ready():
	font = ThemeDB.fallback_font
	_init_grid()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "research":
		state = "play"
		credits = 500.0
		total_credits = 500.0
		_place(0, 2, 0)
		_place(1, 2, 1)
		_place(2, 2, 2)
		_place(3, 2, 3)
		research_open = true
	elif scenario == "depleted":
		state = "play"
		credits = 2000.0
		total_credits = 2000.0
		ore_remaining = 0.0
		_place(0, 2, 0)
		_place(1, 2, 1)
		_place(2, 2, 2)
		_place(3, 2, 3)
		state = "depleted"

func _init_grid():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append(null)
		grid.append(row)

func _place(gx, gy, mtype):
	if gx < 0 or gx >= GRID_W or gy < 0 or gy >= GRID_H:
		return false
	if grid[gy][gx] != null:
		return false
	grid[gy][gx] = {"type": mtype, "progress": 0.0, "buffer": 0.0, "out": 0.0, "anim": 0.0}
	return true

func _process(delta):
	time += delta
	flow_phase += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	if state == "play":
		_tick_production(delta)
		rate_sample_timer += delta
		if rate_sample_timer >= 1.0:
			credit_rate = (total_credits - rate_sample_credits) / rate_sample_timer
			ore_rate = (rate_sample_ore - ore_remaining) / rate_sample_timer
			rate_sample_credits = total_credits
			rate_sample_ore = ore_remaining
			rate_sample_timer = 0.0
		if ore_remaining <= 0:
			state = "depleted"
	_update_particles(delta)
	queue_redraw()

func _tick_production(delta):
	var miner_speed = 1.0
	var smelt_speed = 1.0
	var fab_speed = 1.0
	var buffer_cap = 1.0
	if research.has("fast_miner"):
		miner_speed = 1.5
	if research.has("fast_smelt"):
		smelt_speed = 1.5
	if research.has("multi"):
		fab_speed = 2.0
	if research.has("buffer"):
		buffer_cap = 3.0
	var depletion_factor = clamp(ore_remaining / ore_max, 0.15, 1.0)
	for y in range(GRID_H):
		for x in range(GRID_W):
			var m = grid[y][x]
			if m == null:
				continue
			m.anim += delta
			var t = m.type
			if t == 0:
				m.progress += delta * miner_speed * depletion_factor * prestige_mult
				if m.progress >= 1.0:
					m.progress -= 1.0
					if ore_remaining > 0:
						ore_remaining = max(0.0, ore_remaining - 1.0)
						m.out = min(m.out + 1.0, buffer_cap)
						_spawn_particle(x, y, Color(0.6, 0.85, 1.0))
			elif t == 1:
				if m.out < buffer_cap:
					var src = _find_input(x, y, 0)
					if src != null and src.out >= 1.0:
						src.out -= 1.0
						m.progress += delta * smelt_speed * prestige_mult
						if m.progress >= 1.0:
							m.progress -= 1.0
							m.out = min(m.out + 1.0, buffer_cap)
							_spawn_particle(x, y, Color(1.0, 0.6, 0.3))
			elif t == 2:
				if m.out < buffer_cap:
					var src = _find_input(x, y, 1)
					if src != null and src.out >= 1.0:
						src.out -= 1.0
						m.progress += delta * fab_speed * prestige_mult
						if m.progress >= 1.0:
							m.progress -= 1.0
							m.out = min(m.out + 1.0, buffer_cap)
							_spawn_particle(x, y, Color(0.5, 0.7, 1.0))
			elif t == 3:
				var src = _find_input(x, y, 2)
				if src != null and src.out >= 1.0:
					src.out -= 1.0
					var val = 10.0 * prestige_mult
					credits += val
					total_credits += val
					_spawn_particle(x, y, Color(1.0, 0.9, 0.4))

func _find_input(x, y, want_type):
	var dirs = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for d in dirs:
		var nx = x + d.x
		var ny = y + d.y
		if nx >= 0 and nx < GRID_W and ny >= 0 and ny < GRID_H:
			var m = grid[ny][nx]
			if m != null and m.type == want_type:
				return m
	return null

func _spawn_particle(gx, gy, col):
	particles.append({"pos": Vector2(GRID_X + gx * CELL + CELL * 0.5, GRID_Y + gy * CELL + CELL * 0.5), "vel": Vector2(randf_range(-30, 30), randf_range(-60, -20)), "life": 0.8, "color": col})

func _update_particles(delta):
	var keep = []
	for p in particles:
		p.life -= delta
		p.pos += p.vel * delta
		if p.life > 0:
			keep.append(p)
	particles = keep

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_handle_mouse_down(event.position)
			else:
				_handle_mouse_up(event.position)
	elif event is InputEventMouseMotion:
		if dragging:
			drag_pos = event.position

func _handle_key(kc):
	if kc == KEY_ESCAPE:
		if research_open:
			research_open = false
		elif state == "play":
			state = "title"
	elif kc == KEY_SPACE:
		if state == "title":
			_start_game()
		elif state == "depleted":
			_do_prestige()
		elif state == "play":
			research_open = not research_open
	elif kc == KEY_R:
		if state == "play":
			research_open = not research_open
	elif kc >= KEY_1 and kc <= KEY_4:
		selected_machine = kc - KEY_1

func _handle_mouse_down(pos):
	if state == "title":
		if Rect2(540, 430, 200, 80).has_point(pos):
			_start_game()
		return
	if state == "depleted":
		if Rect2(540, 430, 200, 80).has_point(pos):
			_do_prestige()
		return
	if state == "play":
		if research_open:
			_handle_research_click(pos)
			return
		if Rect2(1080, 20, 180, 50).has_point(pos):
			research_open = true
			return
		for i in range(MACHINES.size()):
			var r = Rect2(40, 280 + i * 90, 200, 80)
			if r.has_point(pos):
				selected_machine = i
				return
		var gx = int((pos.x - GRID_X) / CELL)
		var gy = int((pos.y - GRID_Y) / CELL)
		if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
			_try_place(gx, gy)

func _handle_mouse_up(pos):
	pass

func _handle_research_click(pos):
	for i in range(TECHS.size()):
		var r = Rect2(340, 180 + i * 100, 600, 80)
		if r.has_point(pos):
			_buy_tech(i)
			return
	if Rect2(540, 620, 200, 60).has_point(pos):
		research_open = false

func _buy_tech(i):
	var t = TECHS[i]
	if research.has(t.id):
		message = "Already researched"
		message_timer = 1.5
		return
	if credits >= t.cost:
		credits -= t.cost
		research[t.id] = true
		message = "Researched: " + t.name
		message_timer = 2.0
	else:
		message = "Not enough credits"
		message_timer = 1.5

func _try_place(gx, gy):
	var m = MACHINES[selected_machine]
	if m.cost > 0 and credits < m.cost:
		message = "Need " + str(m.cost) + " credits"
		message_timer = 1.5
		return
	if grid[gy][gx] != null:
		message = "Tile occupied"
		message_timer = 1.0
		return
	if _place(gx, gy, selected_machine):
		credits -= m.cost
		message = "Placed " + m.name
		message_timer = 1.0

func _start_game():
	state = "play"
	credits = 50.0
	total_credits = 50.0
	ore_remaining = ore_max
	rate_sample_credits = credits
	rate_sample_ore = ore_remaining
	rate_sample_timer = 0.0
	_init_grid()
	_place(0, 2, 0)
	message = "Place machines to build your factory!"
	message_timer = 3.0

func _do_prestige():
	planet += 1
	prestige_mult *= 1.5
	ore_max = 500.0 * planet
	ore_remaining = ore_max
	credits = 100.0 * planet
	total_credits = credits
	_init_grid()
	_place(0, 2, 0)
	state = "play"
	message = "Planet " + str(planet) + " — production x" + str(snapped(prestige_mult, 0.1))
	message_timer = 3.0

func _draw():
	if state == "title":
		_draw_title()
	elif state == "play":
		_draw_play()
	elif state == "depleted":
		_draw_depleted()

func _draw_title():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.1, 0.16))
	for i in range(60):
		var sx = fmod(i * 137.0, 1280.0)
		var sy = fmod(i * 89.0, 720.0)
		draw_circle(Vector2(sx, sy), 1.5, Color(0.8, 0.9, 1.0, 0.4))
	draw_texture_rect(PlanetTex, Rect2(440, 60, 400, 400), false)
	draw_string(font, Vector2(0, 540), "IDLE FACTORY PLANET", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(0.95, 0.85, 0.4))
	draw_string(font, Vector2(0, 590), "Build. Produce. Prestige.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.7, 0.8, 0.9))
	var btn = Rect2(540, 430, 200, 80)
	draw_rect(btn, Color(0.85, 0.65, 0.2))
	draw_rect(btn, Color(0.95, 0.85, 0.4), false, 4)
	draw_string(font, Vector2(540, 480), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, 200, 36, Color(0.1, 0.08, 0.05))
	draw_string(font, Vector2(0, 680), "Click PLAY or press SPACE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.6, 0.7, 0.8))

func _draw_play():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.08, 0.12, 0.18))
	_draw_hud()
	_draw_grid()
	_draw_machine_panel()
	_draw_particles()
	if research_open:
		_draw_research()
	if message != "":
		draw_rect(Rect2(340, 660, 600, 44), Color(0.1, 0.15, 0.22, 0.9))
		draw_string(font, Vector2(340, 690), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, Color(0.95, 0.85, 0.4))

func _draw_hud():
	draw_rect(Rect2(0, 0, 1280, 130), Color(0.12, 0.18, 0.26))
	draw_rect(Rect2(0, 128, 1280, 4), Color(0.85, 0.65, 0.2))
	draw_string(font, Vector2(30, 40), "PLANET " + str(planet), HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.95, 0.85, 0.4))
	draw_string(font, Vector2(30, 80), "Credits: " + _fmt(credits), HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(0.9, 0.95, 1.0))
	draw_string(font, Vector2(30, 115), "Rate: " + _fmt(credit_rate) + "/s", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.6, 0.85, 0.7))
	draw_string(font, Vector2(450, 40), "Ore: " + _fmt(ore_remaining) + " / " + _fmt(ore_max), HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(0.7, 0.85, 1.0))
	var bar = Rect2(450, 55, 400, 24)
	draw_rect(bar, Color(0.2, 0.25, 0.3))
	var ratio = clamp(ore_remaining / ore_max, 0.0, 1.0)
	var col = Color(0.4, 0.8, 0.5) if ratio > 0.3 else Color(0.9, 0.4, 0.3)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), col)
	draw_rect(bar, Color(0.5, 0.6, 0.7), false, 2)
	draw_string(font, Vector2(450, 115), "Mult: x" + str(snapped(prestige_mult, 0.1)), HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.95, 0.85, 0.4))
	var rbtn = Rect2(1080, 20, 180, 50)
	draw_rect(rbtn, Color(0.3, 0.5, 0.7))
	draw_rect(rbtn, Color(0.6, 0.8, 1.0), false, 3)
	draw_string(font, Vector2(1080, 55), "RESEARCH [R]", HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color(1, 1, 1))

func _draw_grid():
	for y in range(GRID_H):
		for x in range(GRID_W):
			var r = Rect2(GRID_X + x * CELL, GRID_Y + y * CELL, CELL - 2, CELL - 2)
			draw_rect(r, Color(0.14, 0.2, 0.28))
			draw_rect(r, Color(0.25, 0.35, 0.45), false, 2)
			var m = grid[y][x]
			if m != null:
				_draw_machine(r, m, x, y)

func _draw_machine(r, m, gx, gy):
	var tex = MACHINES[m.type].tex
	var pad = 6
	draw_texture_rect(tex, Rect2(r.position.x + pad, r.position.y + pad, r.size.x - pad * 2, r.size.y - pad * 2), false)
	if m.out > 0:
		draw_circle(Vector2(r.position.x + r.size.x - 14, r.position.y + 14), 10, Color(0.95, 0.85, 0.4))
		draw_string(font, Vector2(r.position.x + r.size.x - 22, r.position.y + 20), str(int(m.out)), HORIZONTAL_ALIGNMENT_LEFT, 20, 16, Color(0.1, 0.1, 0.1))
	if m.progress > 0:
		var pr = Rect2(r.position.x + 4, r.position.y + r.size.y - 10, (r.size.x - 8) * m.progress, 6)
		draw_rect(pr, Color(0.4, 0.9, 0.5))

func _draw_machine_panel():
	draw_rect(Rect2(20, 150, 240, 540), Color(0.1, 0.15, 0.22))
	draw_rect(Rect2(20, 150, 240, 540), Color(0.3, 0.4, 0.5), false, 3)
	draw_string(font, Vector2(20, 185), "MACHINES", HORIZONTAL_ALIGNMENT_CENTER, 240, 26, Color(0.95, 0.85, 0.4))
	for i in range(MACHINES.size()):
		var m = MACHINES[i]
		var r = Rect2(40, 280 + i * 90, 200, 80)
		var sel = (i == selected_machine)
		draw_rect(r, Color(0.2, 0.3, 0.4) if sel else Color(0.15, 0.2, 0.28))
		if sel:
			draw_rect(r, Color(0.95, 0.85, 0.4), false, 3)
		draw_texture_rect(m.tex, Rect2(r.position.x + 6, r.position.y + 6, 68, 68), false)
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 32), m.name, HORIZONTAL_ALIGNMENT_LEFT, 120, 22, Color(1, 1, 1))
		var cost_str = "FREE" if m.cost == 0 else str(m.cost) + "c"
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 60), cost_str, HORIZONTAL_ALIGNMENT_LEFT, 120, 20, Color(0.95, 0.85, 0.4))
		draw_string(font, Vector2(r.position.x + 6, r.position.y + 76), "[" + str(i + 1) + "]", HORIZONTAL_ALIGNMENT_LEFT, 40, 16, Color(0.6, 0.7, 0.8))

func _draw_particles():
	for p in particles:
		var a = clamp(p.life / 0.8, 0.0, 1.0)
		draw_circle(p.pos, 5, Color(p.color.r, p.color.g, p.color.b, a))

func _draw_research():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(300, 100, 680, 560), Color(0.12, 0.18, 0.26))
	draw_rect(Rect2(300, 100, 680, 560), Color(0.85, 0.65, 0.2), false, 4)
	draw_string(font, Vector2(300, 150), "RESEARCH LAB", HORIZONTAL_ALIGNMENT_CENTER, 680, 36, Color(0.95, 0.85, 0.4))
	draw_string(font, Vector2(300, 180), "Credits: " + _fmt(credits), HORIZONTAL_ALIGNMENT_CENTER, 680, 22, Color(0.8, 0.9, 1.0))
	for i in range(TECHS.size()):
		var t = TECHS[i]
		var r = Rect2(340, 180 + i * 100, 600, 80)
		var owned = research.has(t.id)
		draw_rect(r, Color(0.2, 0.35, 0.25) if owned else Color(0.18, 0.24, 0.32))
		draw_rect(r, Color(0.4, 0.9, 0.5) if owned else Color(0.4, 0.5, 0.6), false, 2)
		draw_string(font, Vector2(r.position.x + 16, r.position.y + 32), t.name, HORIZONTAL_ALIGNMENT_LEFT, 400, 26, Color(1, 1, 1))
		draw_string(font, Vector2(r.position.x + 16, r.position.y + 62), t.desc, HORIZONTAL_ALIGNMENT_LEFT, 400, 20, Color(0.7, 0.8, 0.9))
		var status = "OWNED" if owned else str(t.cost) + "c"
		draw_string(font, Vector2(r.position.x + 460, r.position.y + 48), status, HORIZONTAL_ALIGNMENT_LEFT, 130, 24, Color(0.4, 0.9, 0.5) if owned else Color(0.95, 0.85, 0.4))
	var close = Rect2(540, 620, 200, 60)
	draw_rect(close, Color(0.3, 0.5, 0.7))
	draw_rect(close, Color(0.6, 0.8, 1.0), false, 3)
	draw_string(font, Vector2(540, 658), "CLOSE [ESC]", HORIZONTAL_ALIGNMENT_CENTER, 200, 24, Color(1, 1, 1))

func _draw_depleted():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.06, 0.06))
	draw_texture_rect(PlanetTex, Rect2(440, 60, 400, 400), false, Color(0.6, 0.4, 0.3))
	draw_string(font, Vector2(0, 540), "PLANET DEPLETED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color(0.95, 0.5, 0.3))
	draw_string(font, Vector2(0, 590), "Total credits earned: " + _fmt(total_credits), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.9, 0.85, 0.7))
	var btn = Rect2(540, 430, 200, 80)
	draw_rect(btn, Color(0.85, 0.65, 0.2))
	draw_rect(btn, Color(0.95, 0.85, 0.4), false, 4)
	draw_string(font, Vector2(540, 480), "PRESTIGE", HORIZONTAL_ALIGNMENT_CENTER, 200, 32, Color(0.1, 0.08, 0.05))
	draw_string(font, Vector2(0, 680), "Click PRESTIGE or press SPACE to colonize a new planet", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.6, 0.5))

func _fmt(v):
	if v >= 1000000:
		return str(snapped(v / 1000000.0, 0.1)) + "M"
	elif v >= 1000:
		return str(snapped(v / 1000.0, 0.1)) + "K"
	return str(int(v))