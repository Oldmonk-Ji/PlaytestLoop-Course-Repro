extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const SVG_BACKDROP = preload("res://assets/authored/arena_backdrop.svg")
const SVG_EMBER = preload("res://assets/authored/wizard_ember.svg")
const SVG_FROST = preload("res://assets/authored/wizard_frost.svg")
const SVG_CARD = preload("res://assets/authored/spell_card_frame.svg")
const SVG_SEAL = preload("res://assets/authored/rune_seal.svg")

const GRID_W = 9
const GRID_H = 7
const CELL = 74
const GRID_ORIGIN = Vector2(300, 150)

const T_STONE = 0
const T_FOREST = 1
const T_WATER = 2
const T_METAL = 3
const T_PIT = 4

const SPELLS = [
	{"id": "fireball", "name": "Fireball", "cost": 3, "shape": "line", "dmg": 3, "desc": "3-tile line. Burns forest."},
	{"id": "frostbolt", "name": "Frostbolt", "cost": 2, "shape": "line", "dmg": 2, "desc": "3-tile line. Freezes water."},
	{"id": "chain", "name": "Chain Lightning", "cost": 4, "shape": "chain", "dmg": 3, "desc": "Chains through metal."},
	{"id": "quake", "name": "Quake", "cost": 3, "shape": "area", "dmg": 2, "desc": "3x3 area. Shatters stone."},
	{"id": "icewall", "name": "Ice Wall", "cost": 2, "shape": "wall", "dmg": 0, "desc": "Creates blocking ice."},
	{"id": "nova", "name": "Arcane Nova", "cost": 5, "shape": "cross", "dmg": 4, "desc": "Cross blast. Big damage."},
]

var state = "title"
var grid = []
var player_pos = Vector2i(1, 3)
var enemy_pos = Vector2i(7, 3)
var player_hp = 20
var enemy_hp = 20
var player_mana = 6
var enemy_mana = 6
var player_max_mana = 10
var turn = 0
var moves_left = 2
var cast_done = false
var hand = []
var selected_card = 0
var hover_cell = Vector2i(-1, -1)
var log_lines = []
var rng = RandomNumberGenerator.new()
var anim_t = 0.0
var flash = 0.0
var flash_color = Color.WHITE
var particles = []
var winner = ""
var stats = {"player_dmg": 0, "enemy_dmg": 0, "player_spells": 0, "enemy_spells": 0}
var unlocked = ["fireball", "frostbolt", "chain", "quake", "icewall", "nova"]
var deck = ["fireball", "frostbolt", "chain", "quake", "icewall", "nova"]
var ai_timer = 0.0
var ai_phase = 0
var buttons = []
var scenario = ""
var title_t = 0.0
var result_t = 0.0
var hover_button = -1
var last_cast_cells = []
var last_cast_t = 0.0

func _ready():
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "battle":
		start_duel()
	elif scenario == "near_victory":
		start_duel()
		enemy_hp = 3
		player_mana = 10
		log_lines.append("Enemy is nearly defeated!")
	elif scenario == "result":
		start_duel()
		enemy_hp = 0
		winner = "player"
		state = "result"
		stats.player_dmg = 20
		stats.player_spells = 6
	elif scenario == "title_flow":
		pass
	queue_redraw()

func start_duel():
	state = "play"
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			var t = T_STONE
			if (x == 2 or x == 6) and (y == 1 or y == 5):
				t = T_FOREST
			elif (x == 4) and (y == 2 or y == 4):
				t = T_WATER
			elif (x == 3 or x == 5) and y == 3:
				t = T_METAL
			elif (x == 4 and y == 3):
				t = T_PIT
			row.append(t)
		grid.append(row)
	player_pos = Vector2i(1, 3)
	enemy_pos = Vector2i(7, 3)
	player_hp = 20
	enemy_hp = 20
	player_mana = 6
	enemy_mana = 6
	turn = 0
	moves_left = 2
	cast_done = false
	hand = []
	draw_hand()
	log_lines = ["Duel begins! Ember vs Frost."]
	stats = {"player_dmg": 0, "enemy_dmg": 0, "player_spells": 0, "enemy_spells": 0}
	winner = ""
	particles = []
	last_cast_cells = []

func draw_hand():
	hand = []
	var pool = deck.duplicate()
	for i in range(3):
		if pool.size() > 0:
			var idx = rng.randi() % pool.size()
			hand.append(pool[idx])
			pool.remove_at(idx)
	if hand.size() == 0:
		hand.append("fireball")

func spell_by_id(id):
	for s in SPELLS:
		if s.id == id:
			return s
	return SPELLS[0]

func _process(delta):
	anim_t += delta
	title_t += delta
	result_t += delta
	flash = max(0.0, flash - delta * 2.5)
	last_cast_t = max(0.0, last_cast_t - delta)
	for p in particles:
		p.pos += p.vel * delta
		p.vel.y += 200 * delta
		p.life -= delta
	particles = particles.filter(func(p): return p.life > 0)
	if state == "play" and turn == 1:
		ai_timer += delta
		if ai_timer > 0.6:
			ai_timer = 0.0
			ai_step()
	queue_redraw()

func ai_step():
	if ai_phase == 0:
		var dx = player_pos.x - enemy_pos.x
		var dy = player_pos.y - enemy_pos.y
		var best = enemy_pos
		var bestd = abs(dx) + abs(dy)
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var np = enemy_pos + d
			if np.x >= 0 and np.x < GRID_W and np.y >= 0 and np.y < GRID_H:
				if grid[np.y][np.x] != T_PIT:
					var nd = abs(player_pos.x - np.x) + abs(player_pos.y - np.y)
					if nd < bestd:
						bestd = nd
						best = np
		enemy_pos = best
		ai_phase = 1
	elif ai_phase == 1:
		var spell = SPELLS[rng.randi() % SPELLS.size()]
		if enemy_mana >= spell.cost:
			enemy_mana -= spell.cost
			cast_spell(spell, enemy_pos, player_pos, false)
			stats.enemy_spells += 1
		ai_phase = 2
	elif ai_phase == 2:
		ai_phase = 0
		end_turn()

func end_turn():
	if turn == 0:
		turn = 1
		enemy_mana = min(enemy_mana + 3, player_max_mana)
		ai_timer = 0.0
		ai_phase = 0
	else:
		turn = 0
		player_mana = min(player_mana + 3, player_max_mana)
		moves_left = 2
		cast_done = false
		draw_hand()
		selected_card = 0
		log_lines.append("Your turn. Mana: %d" % player_mana)

func cast_spell(spell, from_pos, target_pos, is_player):
	var cells = []
	var dx = target_pos.x - from_pos.x
	var dy = target_pos.y - from_pos.y
	if spell.shape == "line":
		var dir = Vector2i(sign(dx), 0) if abs(dx) >= abs(dy) else Vector2i(0, sign(dy))
		if dir == Vector2i.ZERO:
			dir = Vector2i(1, 0)
		for i in range(1, 4):
			var c = from_pos + dir * i
			if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
				cells.append(c)
	elif spell.shape == "area":
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				var c = target_pos + Vector2i(xx, yy)
				if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
					cells.append(c)
	elif spell.shape == "cross":
		cells.append(target_pos)
		for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var c = target_pos + d
			if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
				cells.append(c)
	elif spell.shape == "chain":
		cells.append(target_pos)
		for yy in range(GRID_H):
			for xx in range(GRID_W):
				if grid[yy][xx] == T_METAL:
					cells.append(Vector2i(xx, yy))
	elif spell.shape == "wall":
		for yy in range(-1, 2):
			var c = target_pos + Vector2i(0, yy)
			if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
				cells.append(c)
	last_cast_cells = cells.duplicate()
	last_cast_t = 0.6
	for c in cells:
		var t = grid[c.y][c.x]
		if spell.id == "fireball" and t == T_FOREST:
			grid[c.y][c.x] = T_STONE
			spawn_particles(c, Color.ORANGE)
		elif spell.id == "frostbolt" and t == T_WATER:
			grid[c.y][c.x] = T_STONE
			spawn_particles(c, Color.CYAN)
		elif spell.id == "quake" and t == T_STONE:
			grid[c.y][c.x] = T_PIT
			spawn_particles(c, Color.GRAY)
		elif spell.id == "icewall":
			if t != T_PIT:
				grid[c.y][c.x] = T_STONE
		if c == (player_pos if not is_player else enemy_pos):
			if is_player:
				enemy_hp -= spell.dmg
				stats.player_dmg += spell.dmg
			else:
				player_hp -= spell.dmg
				stats.enemy_dmg += spell.dmg
			flash = 1.0
			flash_color = Color.RED if not is_player else Color.ORANGE
			spawn_particles(c, Color.RED)
	if is_player:
		log_lines.append("You cast %s!" % spell.name)
	else:
		log_lines.append("Frost casts %s!" % spell.name)
	if len(log_lines) > 4:
		log_lines.pop_front()
	check_end()

func spawn_particles(cell, col):
	for i in range(8):
		var p = {"pos": GRID_ORIGIN + Vector2(cell.x * CELL + CELL/2, cell.y * CELL + CELL/2), "vel": Vector2(rng.randf_range(-120, 120), rng.randf_range(-200, -40)), "life": 0.6, "color": col}
		particles.append(p)

func check_end():
	if enemy_hp <= 0:
		winner = "player"
		state = "result"
		result_t = 0.0
	elif player_hp <= 0:
		winner = "enemy"
		state = "result"
		result_t = 0.0

func _input(event):
	if state == "title":
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			start_duel()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			start_duel()
	elif state == "result":
		if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
			start_duel()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			state = "title"
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if event.position.y > 500:
				start_duel()
			else:
				state = "title"
	elif state == "play":
		if turn != 0:
			return
		if event is InputEventMouseMotion:
			var c = screen_to_cell(event.position)
			hover_cell = c
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var c = screen_to_cell(event.position)
			if c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_H:
				handle_cell_click(c)
			else:
				handle_card_click(event.position)
		elif event is InputEventKey and event.pressed:
			if event.keycode >= KEY_1 and event.keycode <= KEY_3:
				selected_card = event.keycode - KEY_1
			elif event.keycode == KEY_SPACE:
				if not cast_done and hand.size() > 0:
					var spell = spell_by_id(hand[selected_card])
					if player_mana >= spell.cost:
						player_mana -= spell.cost
						cast_done = true
						stats.player_spells += 1
						cast_spell(spell, player_pos, enemy_pos, true)
						end_turn()
			elif event.keycode == KEY_ESCAPE:
				state = "title"

func handle_card_click(pos):
	for i in range(hand.size()):
		var r = Rect2(40 + i * 210, 560, 190, 140)
		if r.has_point(pos):
			selected_card = i

func handle_cell_click(c):
	if cast_done:
		return
	var spell = spell_by_id(hand[selected_card])
	if player_mana < spell.cost:
		log_lines.append("Not enough mana!")
		return
	if c == player_pos:
		return
	player_mana -= spell.cost
	cast_done = true
	stats.player_spells += 1
	cast_spell(spell, player_pos, c, true)
	end_turn()

func screen_to_cell(pos):
	var local = pos - GRID_ORIGIN
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx >= 0 and cx < GRID_W and cy >= 0 and cy < GRID_H:
		return Vector2i(cx, cy)
	return Vector2i(-1, -1)

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		draw_title(font)
	elif state == "play":
		draw_play(font)
	elif state == "result":
		draw_result(font)

func draw_title(font):
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_title(self, title_t)
	var cx = 640
	draw_string(font, Vector2(cx - 260, 200), "SPELL TACTICS", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color("#ffd166"))
	draw_string(font, Vector2(cx - 200, 260), "A Grid Wizard Duel", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color("#c9b6ff"))
	draw_texture_rect(SVG_EMBER, Rect2(340, 320, 160, 200), false)
	draw_texture_rect(SVG_FROST, Rect2(780, 320, 160, 200), false)
	draw_texture_rect(SVG_SEAL, Rect2(560, 340, 160, 160), false)
	var pulse = 0.5 + 0.5 * sin(title_t * 3.0)
	RenderKit.draw_button(self, Rect2(490, 540, 300, 70), true)
	draw_string(font, Vector2(560, 585), "ENTER DUEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1, 0.7 + 0.3 * pulse))
	draw_string(font, Vector2(440, 660), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#9a8ac0"))

func draw_play(font):
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_facility(self, anim_t, true)
	RenderKit.draw_grid_panel(self, GRID_ORIGIN, CELL, GRID_W, GRID_H)
	for y in range(GRID_H):
		for x in range(GRID_W):
			draw_tile(x, y)
	if last_cast_t > 0:
		for c in last_cast_cells:
			var r = Rect2(GRID_ORIGIN + Vector2(c.x * CELL, c.y * CELL), Vector2(CELL, CELL))
			draw_rect(r, Color(1, 1, 1, last_cast_t * 0.5), false, 4)
	draw_wizard(player_pos, SVG_EMBER, Color("#ff8a3d"))
	draw_wizard(enemy_pos, SVG_FROST, Color("#7fd8ff"))
	for p in particles:
		draw_circle(p.pos, 6, Color(p.color.r, p.color.g, p.color.b, p.life))
	draw_hud(font)
	draw_hand_ui(font)
	if flash > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, flash * 0.25))

func draw_tile(x, y):
	var t = grid[y][x]
	var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
	var r = Rect2(pos, Vector2(CELL - 2, CELL - 2))
	var col = Color("#3a3050")
	if t == T_STONE:
		col = Color("#4a4060")
	elif t == T_FOREST:
		col = Color("#2a5a2a")
	elif t == T_WATER:
		col = Color("#1a4a7a")
	elif t == T_METAL:
		col = Color("#6a6a7a")
	elif t == T_PIT:
		col = Color("#0a0810")
	draw_rect(r, col)
	draw_rect(r, Color("#1a1430"), false, 2)
	if t == T_FOREST:
		draw_circle(pos + Vector2(CELL/2, CELL/2), 22, Color("#3a8a3a"))
		draw_circle(pos + Vector2(CELL/2, CELL/2 - 8), 14, Color("#4aaa4a"))
	elif t == T_WATER:
		var w = sin(anim_t * 2 + x + y) * 4
		draw_line(pos + Vector2(10, CELL/2 + w), pos + Vector2(CELL - 10, CELL/2 + w), Color("#4a9adf"), 3)
	elif t == T_METAL:
		draw_rect(Rect2(pos + Vector2(12, 12), Vector2(CELL - 24, CELL - 24)), Color("#8a8a9a"))
		draw_circle(pos + Vector2(CELL/2, CELL/2), 8, Color("#c0c0d0"))
	elif t == T_PIT:
		draw_circle(pos + Vector2(CELL/2, CELL/2), 20, Color("#000000"))
	if hover_cell == Vector2i(x, y) and turn == 0 and not cast_done:
		draw_rect(r, Color(1, 1, 1, 0.2))

func draw_wizard(pos, tex, tint):
	var p = GRID_ORIGIN + Vector2(pos.x * CELL + CELL/2, pos.y * CELL + CELL/2)
	var bob = sin(anim_t * 4) * 4
	draw_texture_rect(tex, Rect2(p.x - 30, p.y - 50 + bob, 60, 75), false)

func draw_hud(font):
	RenderKit.draw_top_bar(self)
	draw_string(font, Vector2(30, 50), "EMBER", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#ff8a3d"))
	draw_string(font, Vector2(30, 90), "HP %d/20" % max(0, player_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	RenderKit.draw_meter(self, Rect2(30, 100, 200, 20), max(0, player_hp) / 20.0, player_hp < 6)
	draw_string(font, Vector2(30, 150), "Mana %d" % player_mana, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#7fd8ff"))
	draw_string(font, Vector2(1000, 50), "FROST", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("#7fd8ff"))
	draw_string(font, Vector2(1000, 90), "HP %d/20" % max(0, enemy_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	RenderKit.draw_meter(self, Rect2(1000, 100, 200, 20), max(0, enemy_hp) / 20.0, enemy_hp < 6)
	draw_string(font, Vector2(1000, 150), "Mana %d" % enemy_mana, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#7fd8ff"))
	var turn_text = "YOUR TURN" if turn == 0 else "ENEMY TURN"
	var tc = Color("#ffd166") if turn == 0 else Color("#ff6a6a")
	draw_string(font, Vector2(540, 50), turn_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, tc)
	draw_string(font, Vector2(540, 90), "Moves: %d" % moves_left, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#c9b6ff"))
	for i in range(len(log_lines)):
		draw_string(font, Vector2(30, 620 + i * 24), log_lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#c9b6ff"))

func draw_hand_ui(font):
	for i in range(hand.size()):
		var spell = spell_by_id(hand[i])
		var r = Rect2(40 + i * 210, 560, 190, 140)
		var active = i == selected_card
		RenderKit.draw_upgrade_card(self, r, "boat", active)
		draw_texture_rect(SVG_CARD, Rect2(r.position.x + 10, r.position.y + 5, 60, 78), false)
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 40), spell.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("#ffd166"))
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 70), "Cost %d" % spell.cost, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#7fd8ff"))
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 110), spell.desc, HORIZONTAL_ALIGNMENT_LEFT, 170, 16, Color("#c9b6ff"))
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 20), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#ffffff"))

func draw_result(font):
	draw_texture_rect(SVG_BACKDROP, Rect2(0, 0, 1280, 720), false)
	RenderKit.draw_result_backdrop(self, result_t)
	var win = winner == "player"
	var title = "VICTORY!" if win else "DEFEAT"
	var col = Color("#ffd166") if win else Color("#ff6a6a")
	draw_string(font, Vector2(440, 180), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, col)
	draw_texture_rect(SVG_SEAL, Rect2(560, 220, 160, 160), false)
	RenderKit.draw_panel(self, Rect2(340, 400, 600, 200))
	draw_string(font, Vector2(380, 450), "Damage Dealt: %d" % stats.player_dmg, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	draw_string(font, Vector2(380, 490), "Spells Cast: %d" % stats.player_spells, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	draw_string(font, Vector2(380, 530), "Enemy Damage: %d" % stats.enemy_dmg, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	RenderKit.draw_button(self, Rect2(400, 620, 220, 60), true)
	draw_string(font, Vector2(440, 660), "REMATCH", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	RenderKit.draw_button(self, Rect2(660, 620, 220, 60), true)
	draw_string(font, Vector2(700, 660), "MENU", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
