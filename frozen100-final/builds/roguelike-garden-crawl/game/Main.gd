extends Node2D

const GARDENER_TEX = preload("res://assets/authored/gardener.svg")
const TITLE_TEX = preload("res://assets/authored/garden_title.svg")
const CARDS_TEX = preload("res://assets/authored/seed_cards.svg")
const SLIME_TEX = preload("res://assets/authored/enemy_slime.svg")
const BANNER_TEX = preload("res://assets/authored/season_banner.svg")

const GRID_W = 7
const GRID_H = 5
const CELL = 96
const GRID_ORIGIN = Vector2(160, 200)

const SEED_DEFS = {
	"sun": {"name": "Sunflower", "cost": 1, "color": Color("#ffd23f"), "desc": "+2 energy/turn"},
	"thorn": {"name": "Thorn Bush", "cost": 2, "color": Color("#c62828"), "desc": "3 dmg adjacent"},
	"vine": {"name": "Vine Wall", "cost": 1, "color": Color("#2e7d32"), "desc": "Blocks path"},
	"bloom": {"name": "Healing Bloom", "cost": 2, "color": Color("#e91e63"), "desc": "+3 hp/turn"},
	"ember": {"name": "Ember Pod", "cost": 2, "color": Color("#ff6f00"), "desc": "5 dmg burst"},
	"frost": {"name": "Frost Fern", "cost": 2, "color": Color("#4fc3f7"), "desc": "Slow enemies"},
}

const SEASONS = ["Spring", "Summer", "Autumn", "Winter"]
const SEASON_COLORS = [Color("#7ed957"), Color("#ffb703"), Color("#e07a2f"), Color("#90caf9")]

var state = "title"
var rng = RandomNumberGenerator.new()
var scenario = ""

var floor_num = 1
var season_idx = 0
var player_hp = 20
var player_max_hp = 20
var energy = 3
var max_energy = 3
var turn = 0
var plants_grown = 0
var seeds_collected = 0
var floors_cleared = 0

var deck = []
var hand = []
var selected_seed = -1
var grid = []
var enemies = []
var particles = []
var floaters = []
var message = ""
var message_timer = 0.0
var time = 0.0
var draft_choices = []
var draft_selected = -1
var greenhouse_bonus = 0
var run_over = false
var won = false
var anim_t = 0.0

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	_init_deck()
	if scenario == "battle":
		_start_run()
		state = "play"
		_setup_floor()
	elif scenario == "draft":
		_start_run()
		floors_cleared = 1
		state = "draft"
		_make_draft()
	elif scenario == "boss":
		_start_run()
		floor_num = 6
		season_idx = 1
		state = "play"
		_setup_floor()
	elif scenario == "result":
		_start_run()
		floors_cleared = 5
		plants_grown = 12
		seeds_collected = 9
		won = true
		state = "result"
	elif scenario == "title_flow":
		state = "title"

func _init_deck():
	deck = ["sun", "sun", "thorn", "thorn", "vine", "vine", "bloom", "bloom"]

func _start_run():
	player_hp = 20 + greenhouse_bonus
	player_max_hp = player_hp
	energy = 3
	floor_num = 1
	season_idx = 0
	turn = 0
	plants_grown = 0
	seeds_collected = 0
	floors_cleared = 0
	run_over = false
	won = false
	_init_deck()

func _setup_floor():
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append({"plant": null, "growth": 0, "soil": true})
		grid.append(row)
	enemies = []
	var count = 2 + floor_num
	if floor_num >= 6:
		count = 5
	for i in range(count):
		var ex = GRID_W - 1 - (i % 2)
		var ey = 1 + (i % (GRID_H - 2))
		var hp = 4 + floor_num
		if floor_num >= 6 and i == 0:
			hp = 20
		enemies.append({"x": ex, "y": ey, "hp": hp, "max_hp": hp, "slow": 0, "boss": (floor_num >= 6 and i == 0)})
	energy = max_energy
	turn = 0
	_draw_hand()
	message = "Floor %d - %s" % [floor_num, SEASONS[season_idx]]
	message_timer = 2.0

func _draw_hand():
	hand = []
	var pool = deck.duplicate()
	pool.shuffle()
	for i in range(min(5, pool.size())):
		hand.append(pool[i])

func _process(delta):
	time += delta
	anim_t += delta
	if message_timer > 0:
		message_timer -= delta
	for p in particles:
		p.pos += p.vel * delta
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)
	for f in floaters:
		f.pos.y -= 40 * delta
		f.life -= delta
	floaters = floaters.filter(func(f): return f.life > 0)
	queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(k):
	if state == "title":
		if k == KEY_ENTER or k == KEY_SPACE:
			_start_run()
			state = "play"
			_setup_floor()
	elif state == "play":
		if k >= KEY_1 and k <= KEY_5:
			var idx = k - KEY_1
			if idx < hand.size():
				selected_seed = idx
		elif k == KEY_SPACE:
			_end_turn()
		elif k == KEY_ESCAPE:
			state = "title"
	elif state == "draft":
		if k >= KEY_1 and k <= KEY_3:
			draft_selected = k - KEY_1
			_confirm_draft()
		elif k == KEY_4:
			_compost()
	elif state == "result":
		if k == KEY_ENTER or k == KEY_SPACE:
			state = "title"

func _handle_click(pos):
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			_start_run()
			state = "play"
			_setup_floor()
	elif state == "play":
		# hand cards
		for i in range(hand.size()):
			var r = Rect2(160 + i * 150, 620, 130, 90)
			if r.has_point(pos):
				selected_seed = i
				return
		# grid
		var gx = int((pos.x - GRID_ORIGIN.x) / CELL)
		var gy = int((pos.y - GRID_ORIGIN.y) / CELL)
		if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
			_try_plant(gx, gy)
		# end turn button
		if Rect2(1080, 620, 180, 80).has_point(pos):
			_end_turn()
	elif state == "draft":
		for i in range(draft_choices.size()):
			var r = Rect2(200 + i * 300, 220, 260, 320)
			if r.has_point(pos):
				draft_selected = i
				_confirm_draft()
				return
		if Rect2(200, 580, 260, 70).has_point(pos):
			_compost()
	elif state == "result":
		if Rect2(490, 560, 300, 70).has_point(pos):
			state = "title"

func _try_plant(gx, gy):
	if selected_seed < 0 or selected_seed >= hand.size():
		message = "Select a seed first (1-5)"
		message_timer = 1.5
		return
	var cell = grid[gy][gx]
	if cell.plant != null:
		message = "Tile occupied"
		message_timer = 1.2
		return
	var seed_id = hand[selected_seed]
	var def = SEED_DEFS[seed_id]
	if energy < def.cost:
		message = "Not enough energy"
		message_timer = 1.2
		return
	energy -= def.cost
	cell.plant = seed_id
	cell.growth = 0
	hand.remove_at(selected_seed)
	selected_seed = -1
	_spawn_particles(Vector2(GRID_ORIGIN.x + gx * CELL + CELL/2, GRID_ORIGIN.y + gy * CELL + CELL/2), def.color)
	message = "Planted %s" % def.name
	message_timer = 1.2

func _end_turn():
	turn += 1
	# grow plants
	for y in range(GRID_H):
		for x in range(GRID_W):
			var cell = grid[y][x]
			if cell.plant != null:
				var grow_rate = 1
				if SEASONS[season_idx] == "Spring":
					grow_rate = 2
				elif SEASONS[season_idx] == "Winter":
					grow_rate = 0
				cell.growth += grow_rate
				if cell.growth == 2:
					plants_grown += 1
					_spawn_particles(Vector2(GRID_ORIGIN.x + x * CELL + CELL/2, GRID_ORIGIN.y + y * CELL + CELL/2), Color("#7ed957"))
	# plant effects
	for y in range(GRID_H):
		for x in range(GRID_W):
			var cell = grid[y][x]
			if cell.plant != null and cell.growth >= 2:
				_apply_plant_effect(x, y, cell.plant)
	# enemies move
	for e in enemies:
		if e.slow > 0:
			e.slow -= 1
			continue
		var nx = e.x - 1
		if nx >= 0:
			var blocked = false
			if grid[e.y][nx].plant == "vine" and grid[e.y][nx].growth >= 2:
				blocked = true
			if not blocked:
				e.x = nx
	# enemy attacks
	for e in enemies:
		if e.x <= 1:
			var dmg = 2
			if e.boss:
				dmg = 4
			player_hp -= dmg
			_add_floater(Vector2(GRID_ORIGIN.x + e.x * CELL + CELL/2, GRID_ORIGIN.y + e.y * CELL), "-%d" % dmg, Color("#ff5252"))
			if player_hp <= 0:
				player_hp = 0
				run_over = true
				won = false
				state = "result"
				return
	# energy regen
	energy = max_energy
	# check win
	if enemies.is_empty():
		floors_cleared += 1
		if floor_num >= 6:
			won = true
			state = "result"
			return
		floor_num += 1
		if floor_num % 3 == 0:
			season_idx = (season_idx + 1) % 4
		state = "draft"
		_make_draft()
		return
	_draw_hand()
	selected_seed = -1

func _apply_plant_effect(x, y, plant):
	if plant == "sun":
		energy += 2
		_add_floater(Vector2(GRID_ORIGIN.x + x * CELL + CELL/2, GRID_ORIGIN.y + y * CELL), "+2", Color("#ffd23f"))
	elif plant == "thorn":
		var dmg = 3
		if SEASONS[season_idx] == "Summer":
			dmg = 5
		for e in enemies.duplicate():
			if abs(e.x - x) + abs(e.y - y) == 1:
				e.hp -= dmg
				_add_floater(Vector2(GRID_ORIGIN.x + e.x * CELL + CELL/2, GRID_ORIGIN.y + e.y * CELL), "-%d" % dmg, Color("#ff5252"))
				if e.hp <= 0:
					enemies.erase(e)
					seeds_collected += 1
	elif plant == "bloom":
		player_hp = min(player_max_hp, player_hp + 3)
		_add_floater(Vector2(GRID_ORIGIN.x + x * CELL + CELL/2, GRID_ORIGIN.y + y * CELL), "+3", Color("#e91e63"))
	elif plant == "ember":
		for e in enemies.duplicate():
			if abs(e.x - x) + abs(e.y - y) <= 2:
				e.hp -= 5
				if e.hp <= 0:
					enemies.erase(e)
					seeds_collected += 1
	elif plant == "frost":
		for e in enemies:
			if abs(e.x - x) + abs(e.y - y) <= 2:
				e.slow = 2

func _make_draft():
	draft_choices = []
	var pool = ["sun", "thorn", "vine", "bloom", "ember", "frost"]
	pool.shuffle()
	for i in range(3):
		draft_choices.append(pool[i])
	draft_selected = -1

func _confirm_draft():
	if draft_selected < 0 or draft_selected >= draft_choices.size():
		return
	deck.append(draft_choices[draft_selected])
	seeds_collected += 1
	state = "play"
	_setup_floor()

func _compost():
	if deck.size() > 4:
		deck.pop_back()
		message = "Composted a seed"
		message_timer = 1.5
	state = "play"
	_setup_floor()

func _spawn_particles(pos, color):
	for i in range(8):
		var ang = rng.randf() * TAU
		var spd = 60 + rng.randf() * 80
		particles.append({"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd, "life": 0.6, "color": color})

func _add_floater(pos, text, color):
	floaters.append({"pos": pos, "text": text, "color": color, "life": 1.0})

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "play":
		_draw_play(font)
	elif state == "draft":
		_draw_draft(font)
	elif state == "result":
		_draw_result(font)

func _draw_title(font):
	draw_texture_rect(TITLE_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.35))
	draw_string(font, Vector2(640, 160), "GARDEN CRAWL", HORIZONTAL_ALIGNMENT_CENTER, 800, 72, Color("#ffe9a8"))
	draw_string(font, Vector2(640, 220), "A Garden-Dungeon Roguelike", HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color("#c8e6c9"))
	draw_texture_rect(GARDENER_TEX, Rect2(560, 260, 160, 200), false)
	var btn = Rect2(490, 480, 300, 70)
	draw_rect(btn, Color("#2e7d32"))
	draw_rect(btn, Color("#7ed957"), false, 4)
	draw_string(font, Vector2(640, 525), "START RUN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color.WHITE)
	draw_string(font, Vector2(640, 600), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color("#a5d6a7"))
	draw_string(font, Vector2(640, 660), "Plant seeds. Grow allies. Survive the dungeon.", HORIZONTAL_ALIGNMENT_CENTER, 800, 20, Color("#81c784"))

func _draw_play(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a2a1a"))
	# season banner
	draw_texture_rect(BANNER_TEX, Rect2(440, 10, 400, 120), false)
	draw_string(font, Vector2(640, 75), SEASONS[season_idx].to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 400, 36, Color("#1b5e20"))
	# HUD
	draw_rect(Rect2(20, 20, 380, 120), Color("#2e3d2e"))
	draw_rect(Rect2(20, 20, 380, 120), Color("#7ed957"), false, 3)
	draw_string(font, Vector2(40, 55), "HP: %d/%d" % [player_hp, player_max_hp], HORIZONTAL_ALIGNMENT_LEFT, 360, 26, Color("#ff8a80"))
	draw_rect(Rect2(40, 65, 340, 20), Color("#1a1a1a"))
	draw_rect(Rect2(40, 65, 340 * float(player_hp) / player_max_hp, 20), Color("#e53935"))
	draw_string(font, Vector2(40, 115), "Energy: %d/%d" % [energy, max_energy], HORIZONTAL_ALIGNMENT_LEFT, 360, 26, Color("#ffd23f"))
	draw_string(font, Vector2(880, 55), "Floor %d" % floor_num, HORIZONTAL_ALIGNMENT_LEFT, 380, 28, Color("#c8e6c9"))
	draw_string(font, Vector2(880, 90), "Turn %d" % turn, HORIZONTAL_ALIGNMENT_LEFT, 380, 24, Color("#a5d6a7"))
	draw_string(font, Vector2(880, 120), "Plants: %d" % plants_grown, HORIZONTAL_ALIGNMENT_LEFT, 380, 22, Color("#81c784"))
	# grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var r = Rect2(GRID_ORIGIN.x + x * CELL, GRID_ORIGIN.y + y * CELL, CELL - 4, CELL - 4)
			draw_rect(r, Color("#3e2723"))
			draw_rect(r, Color("#5d4037"), false, 2)
			var cell = grid[y][x]
			if cell.plant != null:
				_draw_plant(r, cell.plant, cell.growth)
	# enemies
	for e in enemies:
		var pos = Vector2(GRID_ORIGIN.x + e.x * CELL + CELL/2, GRID_ORIGIN.y + e.y * CELL + CELL/2)
		var sz = 80 if not e.boss else 100
		draw_texture_rect(SLIME_TEX, Rect2(pos.x - sz/2, pos.y - sz/2, sz, sz), false)
		draw_rect(Rect2(pos.x - 30, pos.y - 50, 60, 8), Color("#1a1a1a"))
		draw_rect(Rect2(pos.x - 30, pos.y - 50, 60 * float(e.hp) / e.max_hp, 8), Color("#e53935"))
		if e.slow > 0:
			draw_circle(pos + Vector2(0, -60), 8, Color("#4fc3f7"))
	# gardener
	draw_texture_rect(GARDENER_TEX, Rect2(GRID_ORIGIN.x - 140, GRID_ORIGIN.y + 100, 120, 150), false)
	# hand
	draw_string(font, Vector2(160, 610), "SEED HAND (1-5 to select, click tile to plant)", HORIZONTAL_ALIGNMENT_LEFT, 800, 20, Color("#a5d6a7"))
	for i in range(hand.size()):
		var r = Rect2(160 + i * 150, 620, 130, 90)
		var sel = (i == selected_seed)
		draw_rect(r, Color("#fdf3d0") if not sel else Color("#ffe082"))
		draw_rect(r, Color("#8a5a2a"), false, 3 if not sel else 5)
		var def = SEED_DEFS[hand[i]]
		draw_circle(Vector2(r.position.x + 65, r.position.y + 30), 20, def.color)
		draw_string(font, Vector2(r.position.x + 65, r.position.y + 70), def.name, HORIZONTAL_ALIGNMENT_CENTER, 130, 16, Color("#5a3a1a"))
		draw_string(font, Vector2(r.position.x + 65, r.position.y + 86), "%d E" % def.cost, HORIZONTAL_ALIGNMENT_CENTER, 130, 14, Color("#7a5a3a"))
	# end turn
	var et = Rect2(1080, 620, 180, 80)
	draw_rect(et, Color("#2e7d32"))
	draw_rect(et, Color("#7ed957"), false, 4)
	draw_string(font, Vector2(1170, 660), "END TURN", HORIZONTAL_ALIGNMENT_CENTER, 180, 24, Color.WHITE)
	draw_string(font, Vector2(1170, 685), "[SPACE]", HORIZONTAL_ALIGNMENT_CENTER, 180, 16, Color("#c8e6c9"))
	# particles
	for p in particles:
		draw_circle(p.pos, 6, Color(p.color.r, p.color.g, p.color.b, p.life / 0.6))
	for f in floaters:
		draw_string(font, f.pos, f.text, HORIZONTAL_ALIGNMENT_CENTER, 100, 24, Color(f.color.r, f.color.g, f.color.b, f.life))
	# message
	if message_timer > 0:
		draw_rect(Rect2(440, 150, 400, 40), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(640, 178), message, HORIZONTAL_ALIGNMENT_CENTER, 400, 22, Color.WHITE)

func _draw_plant(r, plant, growth):
	var def = SEED_DEFS[plant]
	var cx = r.position.x + r.size.x / 2
	var cy = r.position.y + r.size.y / 2
	if growth == 0:
		draw_circle(Vector2(cx, cy), 12, Color("#5d4037"))
		draw_circle(Vector2(cx, cy), 8, def.color)
	elif growth == 1:
		draw_line(Vector2(cx, cy + 20), Vector2(cx, cy - 10), Color("#4caf50"), 6)
		draw_circle(Vector2(cx, cy - 15), 14, def.color)
	else:
		draw_line(Vector2(cx, cy + 25), Vector2(cx, cy - 15), Color("#2e7d32"), 8)
		draw_circle(Vector2(cx, cy - 20), 22, def.color)
		draw_circle(Vector2(cx, cy - 20), 12, Color("#fff").lerp(def.color, 0.5))
		if plant == "sun":
			for i in range(8):
				var ang = i * TAU / 8
				draw_circle(Vector2(cx + cos(ang) * 28, cy - 20 + sin(ang) * 28), 6, Color("#ffd23f"))

func _draw_draft(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a2a1a"))
	draw_texture_rect(BANNER_TEX, Rect2(440, 20, 400, 120), false)
	draw_string(font, Vector2(640, 85), "SEED DRAFT", HORIZONTAL_ALIGNMENT_CENTER, 400, 36, Color("#1b5e20"))
	draw_string(font, Vector2(640, 180), "Choose a seed to add to your deck (1-3)", HORIZONTAL_ALIGNMENT_CENTER, 800, 26, Color("#c8e6c9"))
	for i in range(draft_choices.size()):
		var r = Rect2(200 + i * 300, 220, 260, 320)
		var sel = (i == draft_selected)
		draw_rect(r, Color("#fdf3d0") if not sel else Color("#ffe082"))
		draw_rect(r, Color("#8a5a2a"), false, 4 if not sel else 6)
		var def = SEED_DEFS[draft_choices[i]]
		draw_circle(Vector2(r.position.x + 130, r.position.y + 100), 50, def.color)
		draw_string(font, Vector2(r.position.x + 130, r.position.y + 200), def.name, HORIZONTAL_ALIGNMENT_CENTER, 260, 28, Color("#5a3a1a"))
		draw_string(font, Vector2(r.position.x + 130, r.position.y + 240), def.desc, HORIZONTAL_ALIGNMENT_CENTER, 260, 20, Color("#7a5a3a"))
		draw_string(font, Vector2(r.position.x + 130, r.position.y + 280), "Cost: %d" % def.cost, HORIZONTAL_ALIGNMENT_CENTER, 260, 20, Color("#7a5a3a"))
		draw_string(font, Vector2(r.position.x + 130, r.position.y + 310), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 260, 22, Color("#2e7d32"))
	var comp = Rect2(200, 580, 260, 70)
	draw_rect(comp, Color("#5d4037"))
	draw_rect(comp, Color("#8a5a2a"), false, 3)
	draw_string(font, Vector2(330, 625), "COMPOST [4]", HORIZONTAL_ALIGNMENT_CENTER, 260, 24, Color("#fdf3d0"))
	draw_string(font, Vector2(640, 690), "Deck size: %d" % deck.size(), HORIZONTAL_ALIGNMENT_CENTER, 800, 22, Color("#a5d6a7"))

func _draw_result(font):
	draw_rect(Rect2(0, 0, 1280, 720), Color("#1a2a1a"))
	draw_texture_rect(TITLE_TEX, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	var title = "VICTORY!" if won else "THE GARDEN FALLS"
	var col = Color("#ffd23f") if won else Color("#ff5252")
	draw_string(font, Vector2(640, 160), title, HORIZONTAL_ALIGNMENT_CENTER, 800, 64, col)
	draw_texture_rect(GARDENER_TEX, Rect2(560, 200, 160, 200), false)
	draw_string(font, Vector2(640, 440), "Floors Cleared: %d" % floors_cleared, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, Color("#c8e6c9"))
	draw_string(font, Vector2(640, 480), "Plants Grown: %d" % plants_grown, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, Color("#c8e6c9"))
	draw_string(font, Vector2(640, 520), "Seeds Collected: %d" % seeds_collected, HORIZONTAL_ALIGNMENT_CENTER, 800, 30, Color("#c8e6c9"))
	var btn = Rect2(490, 560, 300, 70)
	draw_rect(btn, Color("#2e7d32"))
	draw_rect(btn, Color("#7ed957"), false, 4)
	draw_string(font, Vector2(640, 605), "RETURN TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color.WHITE)