extends Node2D

const MECH_SVG = preload("res://assets/authored/mech_squad.svg")
const CITY_SVG = preload("res://assets/authored/city_grid.svg")
const ALIEN_SVG = preload("res://assets/authored/alien_invader.svg")
const CORE_SVG = preload("res://assets/authored/reactor_core.svg")

const GRID_W = 8
const GRID_H = 8
const CELL = 64
const GRID_ORIGIN = Vector2(80, 140)

const PAL_BG = Color("#0e1420")
const PAL_PANEL = Color("#1a2438")
const PAL_PANEL_LIGHT = Color("#243450")
const PAL_BORDER = Color("#3a5a8a")
const PAL_ACCENT = Color("#40e0c0")
const PAL_ACCENT_DIM = Color("#208070")
const PAL_WARN = Color("#ff8040")
const PAL_DANGER = Color("#ff4060")
const PAL_TEXT = Color("#e0f0ff")
const PAL_TEXT_DIM = Color("#8090a8")
const PAL_MECH1 = Color("#7fd4e8")
const PAL_MECH2 = Color("#e8a87f")
const PAL_MECH3 = Color("#b8e87f")
const PAL_ALIEN = Color("#c040a0")
const PAL_BUILDING = Color("#5a6a7a")
const PAL_GOLD = Color("#f0d060")

enum Screen { TITLE, ISLAND, BATTLE, UPGRADE, RESULT, VICTORY }

var screen = Screen.TITLE
var t = 0.0
var font = null

var selected_mech = 0
var mechs = []
var enemies = []
var buildings = []
var grid_occupied = {}
var turn = 0
var integrity = 100
var max_integrity = 100
var resets_left = 2
var turn_snapshot = null
var mission_index = 0
var island_index = 0
var cores = 0
var missions_completed = 0
var buildings_saved = 0
var resets_used = 0
var battle_over = false
var battle_won = false
var message = ""
var message_timer = 0.0
var selected_ability = 0
var ability_mode = false
var cursor_pos = Vector2i(4, 4)
var upgrade_options = []
var upgrade_selected = 0
var rng = RandomNumberGenerator.new()
var scenario = ""
var anim_t = 0.0
var flash_t = 0.0
var flash_color = Color.WHITE

const ABILITIES = ["Move", "Push", "Shoot", "Shield", "Repair"]
const ABILITY_KEYS = ["M", "P", "S", "H", "R"]

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	setup_scenario()

func setup_scenario():
	if scenario == "battle":
		start_battle(0, 0)
	elif scenario == "upgrade":
		cores = 5
		missions_completed = 2
		buildings_saved = 6
		open_upgrade()
	elif scenario == "victory":
		missions_completed = 12
		buildings_saved = 24
		resets_used = 3
		screen = Screen.VICTORY
	elif scenario == "island":
		screen = Screen.ISLAND
	else:
		screen = Screen.TITLE

func start_battle(isl, mis):
	island_index = isl
	mission_index = mis
	screen = Screen.BATTLE
	turn = 0
	integrity = 100
	max_integrity = 100
	resets_left = 2
	battle_over = false
	battle_won = false
	selected_mech = 0
	selected_ability = 0
	ability_mode = false
	message = ""
	message_timer = 0.0
	build_grid()
	spawn_mechs()
	spawn_enemies()
	spawn_buildings()
	save_snapshot()

func build_grid():
	grid_occupied.clear()

func spawn_mechs():
	mechs = [
		{"name": "Vanguard", "pos": Vector2i(1, 6), "hp": 10, "max_hp": 10, "color": PAL_MECH1, "acted": false, "shield": 0, "alive": true},
		{"name": "Lancer", "pos": Vector2i(3, 6), "hp": 8, "max_hp": 8, "color": PAL_MECH2, "acted": false, "shield": 0, "alive": true},
		{"name": "Warden", "pos": Vector2i(5, 6), "hp": 12, "max_hp": 12, "color": PAL_MECH3, "acted": false, "shield": 0, "alive": true},
	]
	for m in mechs:
		grid_occupied[m.pos] = "mech"

func spawn_enemies():
	enemies = []
	var count = 3 + island_index + mission_index
	var positions = [Vector2i(2, 1), Vector2i(5, 1), Vector2i(1, 2), Vector2i(6, 2), Vector2i(3, 0), Vector2i(4, 0)]
	for i in range(min(count, positions.size())):
		var e = {
			"pos": positions[i],
			"hp": 3 + island_index,
			"max_hp": 3 + island_index,
			"intent": "",
			"intent_target": Vector2i(-1, -1),
			"alive": true,
			"type": "grunt" if i % 3 != 2 else "brute"
		}
		if e.type == "brute":
			e.hp += 2
			e.max_hp += 2
		enemies.append(e)
		grid_occupied[e.pos] = "enemy"
	roll_intents()

func spawn_buildings():
	buildings = []
	var bpos = [Vector2i(0, 3), Vector2i(7, 3), Vector2i(3, 3), Vector2i(4, 4), Vector2i(0, 0), Vector2i(7, 7)]
	for i in range(min(4 + island_index, bpos.size())):
		var b = {"pos": bpos[i], "hp": 3, "max_hp": 3, "alive": true}
		buildings.append(b)
		grid_occupied[b.pos] = "building"

func roll_intents():
	for e in enemies:
		if not e.alive:
			continue
		var r = rng.randi() % 3
		if r == 0:
			e.intent = "attack"
			var dirs = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
			var d = dirs[rng.randi() % 4]
			e.intent_target = e.pos + d
		elif r == 1:
			e.intent = "move"
			var dirs = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
			var d = dirs[rng.randi() % 4]
			var target = e.pos + d
			if target.x >= 0 and target.x < GRID_W and target.y >= 0 and target.y < GRID_H and not grid_occupied.has(target):
				e.intent_target = target
			else:
				e.intent_target = e.pos
		else:
			e.intent = "spawn"
			e.intent_target = e.pos

func save_snapshot():
	turn_snapshot = {
		"mechs": mechs.duplicate(true),
		"enemies": enemies.duplicate(true),
		"buildings": buildings.duplicate(true),
		"integrity": integrity,
		"turn": turn,
		"grid": grid_occupied.duplicate()
	}

func restore_snapshot():
	if turn_snapshot == null:
		return
	mechs = turn_snapshot.mechs.duplicate(true)
	enemies = turn_snapshot.enemies.duplicate(true)
	buildings = turn_snapshot.buildings.duplicate(true)
	integrity = turn_snapshot.integrity
	turn = turn_snapshot.turn
	grid_occupied = turn_snapshot.grid.duplicate()
	selected_mech = 0
	selected_ability = 0
	ability_mode = false
	message = "Timeline rewound!"
	message_timer = 1.5
	resets_used += 1

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_click(event.position)

func handle_key(key):
	if screen == Screen.TITLE:
		if key == KEY_ENTER or key == KEY_SPACE:
			screen = Screen.ISLAND
	elif screen == Screen.ISLAND:
		if key == KEY_ENTER or key == KEY_SPACE:
			start_battle(0, 0)
		elif key == KEY_ESCAPE:
			screen = Screen.TITLE
	elif screen == Screen.BATTLE:
		handle_battle_key(key)
	elif screen == Screen.UPGRADE:
		handle_upgrade_key(key)
	elif screen == Screen.RESULT:
		if key == KEY_ENTER or key == KEY_SPACE:
			if battle_won:
				open_upgrade()
			else:
				screen = Screen.ISLAND
	elif screen == Screen.VICTORY:
		if key == KEY_ENTER or key == KEY_SPACE:
			screen = Screen.TITLE

func handle_battle_key(key):
	if battle_over:
		if key == KEY_ENTER or key == KEY_SPACE:
			screen = Screen.RESULT
		return
	if key >= KEY_1 and key <= KEY_3:
		selected_mech = key - KEY_1
		ability_mode = false
		return
	if key == KEY_LEFT:
		cursor_pos.x = max(0, cursor_pos.x - 1)
	elif key == KEY_RIGHT:
		cursor_pos.x = min(GRID_W - 1, cursor_pos.x + 1)
	elif key == KEY_UP:
		cursor_pos.y = max(0, cursor_pos.y - 1)
	elif key == KEY_DOWN:
		cursor_pos.y = min(GRID_H - 1, cursor_pos.y + 1)
	elif key == KEY_SPACE:
		execute_action()
	elif key == KEY_ENTER:
		end_turn()
	elif key == KEY_R:
		if resets_left > 0:
			resets_left -= 1
			restore_snapshot()
	elif key == KEY_TAB:
		selected_ability = (selected_ability + 1) % ABILITIES.size()
		ability_mode = true
	elif key == KEY_ESCAPE:
		ability_mode = false

func handle_upgrade_key(key):
	if key >= KEY_1 and key <= KEY_3:
		upgrade_selected = key - KEY_1
	elif key == KEY_ENTER or key == KEY_SPACE:
		apply_upgrade(upgrade_selected)
	elif key == KEY_ESCAPE:
		screen = Screen.ISLAND

func handle_click(pos):
	if screen == Screen.TITLE:
		screen = Screen.ISLAND
	elif screen == Screen.ISLAND:
		start_battle(0, 0)
	elif screen == Screen.BATTLE:
		var gx = int((pos.x - GRID_ORIGIN.x) / CELL)
		var gy = int((pos.y - GRID_ORIGIN.y) / CELL)
		if gx >= 0 and gx < GRID_W and gy >= 0 and gy < GRID_H:
			cursor_pos = Vector2i(gx, gy)
			execute_action()
	elif screen == Screen.UPGRADE:
		apply_upgrade(upgrade_selected)
	elif screen == Screen.RESULT:
		if battle_won:
			open_upgrade()
		else:
			screen = Screen.ISLAND

func execute_action():
	if selected_mech >= mechs.size():
		return
	var m = mechs[selected_mech]
	if not m.alive or m.acted:
		message = "Mech already acted"
		message_timer = 1.0
		return
	var target = cursor_pos
	if target == m.pos:
		message = "Select a different tile"
		message_timer = 1.0
		return
	if ability_mode:
		use_ability(m, target)
	else:
		move_mech(m, target)

func move_mech(m, target):
	var dist = abs(target.x - m.pos.x) + abs(target.y - m.pos.y)
	if dist > 2:
		message = "Too far (max 2)"
		message_timer = 1.0
		return
	if grid_occupied.has(target):
		message = "Tile occupied"
		message_timer = 1.0
		return
	grid_occupied.erase(m.pos)
	m.pos = target
	grid_occupied[target] = "mech"
	m.acted = true
	message = m.name + " moved"
	message_timer = 1.0
	check_all_acted()

func use_ability(m, target):
	match selected_ability:
		1:
			var dist = abs(target.x - m.pos.x) + abs(target.y - m.pos.y)
			if dist > 1:
				message = "Push: adjacent only"
				message_timer = 1.0
				return
			for e in enemies:
				if e.alive and e.pos == target:
					var push_dir = target - m.pos
					var new_pos = target + push_dir
					if new_pos.x >= 0 and new_pos.x < GRID_W and new_pos.y >= 0 and new_pos.y < GRID_H and not grid_occupied.has(new_pos):
						grid_occupied.erase(e.pos)
						e.pos = new_pos
						grid_occupied[new_pos] = "enemy"
					e.hp -= 1
					if e.hp <= 0:
						e.alive = false
						grid_occupied.erase(e.pos)
					m.acted = true
					message = "Pushed!"
					message_timer = 1.0
					check_all_acted()
					return
			message = "No enemy there"
			message_timer = 1.0
		2:
			var dist = abs(target.x - m.pos.x) + abs(target.y - m.pos.y)
			if dist > 3:
				message = "Shoot: max range 3"
				message_timer = 1.0
				return
			for e in enemies:
				if e.alive and e.pos == target:
					e.hp -= 2
					if e.hp <= 0:
						e.alive = false
						grid_occupied.erase(e.pos)
					m.acted = true
					message = "Shot fired!"
					message_timer = 1.0
					check_all_acted()
					return
			message = "No enemy there"
			message_timer = 1.0
		3:
			m.shield = 2
			m.acted = true
			message = m.name + " shielded"
			message_timer = 1.0
			check_all_acted()
		4:
			for other in mechs:
				if other.alive and other.pos == target:
					other.hp = min(other.max_hp, other.hp + 3)
					m.acted = true
					message = "Repaired " + other.name
					message_timer = 1.0
					check_all_acted()
					return
			message = "No ally there"
			message_timer = 1.0

func check_all_acted():
	var all_done = true
	for m in mechs:
		if m.alive and not m.acted:
			all_done = false
			break
	if all_done:
		message = "All acted - press ENTER"
		message_timer = 2.0

func end_turn():
	if battle_over:
		return
	for m in mechs:
		if m.alive and not m.acted:
			message = "Mechs still have actions"
			message_timer = 1.0
			return
	execute_enemy_turn()

func execute_enemy_turn():
	turn += 1
	for e in enemies:
		if not e.alive:
			continue
		if e.intent == "attack":
			var tgt = e.intent_target
			for m in mechs:
				if m.alive and m.pos == tgt:
					var dmg = 2
					if m.shield > 0:
						dmg = max(0, dmg - m.shield)
						m.shield -= 1
					m.hp -= dmg
					if m.hp <= 0:
						m.alive = false
						grid_occupied.erase(m.pos)
					flash_t = 0.3
					flash_color = PAL_DANGER
			for b in buildings:
				if b.alive and b.pos == tgt:
					b.hp -= 1
					if b.hp <= 0:
						b.alive = false
						grid_occupied.erase(b.pos)
						integrity -= 25
						flash_t = 0.4
						flash_color = PAL_WARN
		elif e.intent == "move":
			if e.intent_target != e.pos and not grid_occupied.has(e.intent_target):
				grid_occupied.erase(e.pos)
				e.pos = e.intent_target
				grid_occupied[e.pos] = "enemy"
	for m in mechs:
		m.acted = false
		m.shield = 0
	roll_intents()
	save_snapshot()
	check_battle_end()

func check_battle_end():
	if integrity <= 0:
		battle_over = true
		battle_won = false
		message = "INTEGRITY LOST"
		return
	var all_dead = true
	for e in enemies:
		if e.alive:
			all_dead = false
			break
	if all_dead:
		battle_over = true
		battle_won = true
		message = "MISSION COMPLETE"
		missions_completed += 1
		buildings_saved += count_alive_buildings()
		cores += 2

func count_alive_buildings():
	var c = 0
	for b in buildings:
		if b.alive:
			c += 1
	return c

func open_upgrade():
	screen = Screen.UPGRADE
	upgrade_selected = 0
	upgrade_options = [
		{"name": "Overcharge", "desc": "+1 Shoot damage", "cost": 2},
		{"name": "Reinforce", "desc": "+20 max integrity", "cost": 2},
		{"name": "Time Anchor", "desc": "+1 timeline reset", "cost": 3},
	]

func apply_upgrade(idx):
	if idx < 0 or idx >= upgrade_options.size():
		return
	var opt = upgrade_options[idx]
	if cores >= opt.cost:
		cores -= opt.cost
		if idx == 0:
			pass
		elif idx == 1:
			max_integrity += 20
		elif idx == 2:
			resets_left += 1
		message = "Upgraded: " + opt.name
		message_timer = 1.5
	screen = Screen.ISLAND

func _process(delta):
	t += delta
	anim_t += delta
	if message_timer > 0:
		message_timer -= delta
	if flash_t > 0:
		flash_t -= delta

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	match screen:
		Screen.TITLE:
			draw_title()
		Screen.ISLAND:
			draw_island()
		Screen.BATTLE:
			draw_battle()
		Screen.UPGRADE:
			draw_upgrade()
		Screen.RESULT:
			draw_result()
		Screen.VICTORY:
			draw_victory()

func draw_title():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	var pulse = 0.5 + 0.5 * sin(t * 2.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.15, 0.25, 0.5))
	draw_texture_rect(MECH_SVG, Rect2(340, 80, 600, 450), false)
	draw_string(font, Vector2(640, 200), "BREACH TACTICS", HORIZONTAL_ALIGNMENT_CENTER, 600, 64, PAL_ACCENT)
	draw_string(font, Vector2(640, 260), "Defend the city. Read the intents. Rewind time.", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_TEXT_DIM)
	var btn_rect = Rect2(490, 560, 300, 70)
	draw_panel(btn_rect)
	draw_rect(btn_rect, Color(PAL_ACCENT.r, PAL_ACCENT.g, PAL_ACCENT.b, 0.2 + pulse * 0.2))
	draw_string(font, Vector2(640, 605), "PRESS ENTER", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, PAL_ACCENT)
	draw_string(font, Vector2(640, 690), "A tactics roguelike of displacement and sacrifice", HORIZONTAL_ALIGNMENT_CENTER, 600, 20, PAL_TEXT_DIM)

func draw_island():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	draw_texture_rect(CITY_SVG, Rect2(40, 100, 400, 400), false)
	draw_string(font, Vector2(640, 80), "ISLAND MAP", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, PAL_ACCENT)
	var islands = ["Ashfall", "Cinder", "Vortex", "Citadel"]
	for i in range(4):
		var r = Rect2(500, 140 + i * 120, 700, 100)
		draw_panel(r)
		var unlocked = i <= island_index
		var col = PAL_ACCENT if unlocked else PAL_TEXT_DIM
		draw_string(font, Vector2(540, 185 + i * 120), "ISLAND " + str(i + 1) + ": " + islands[i], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, col)
		draw_string(font, Vector2(540, 215 + i * 120), "3 missions - Boss: " + ["Hive Mind", "Crimson Maw", "Void Spire", "Overlord"][i], HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL_TEXT_DIM)
		if unlocked:
			draw_rect(Rect2(1100, 160 + i * 120, 80, 60), PAL_ACCENT_DIM)
			draw_string(font, Vector2(1140, 198 + i * 120), "GO", HORIZONTAL_ALIGNMENT_CENTER, 80, 24, PAL_TEXT)
	draw_string(font, Vector2(640, 680), "ENTER to deploy - ESC to return", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, PAL_TEXT_DIM)

func draw_battle():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	draw_texture_rect(CITY_SVG, Rect2(GRID_ORIGIN.x, GRID_ORIGIN.y, GRID_W * CELL, GRID_H * CELL), false)
	draw_rect(Rect2(GRID_ORIGIN.x, GRID_ORIGIN.y, GRID_W * CELL, GRID_H * CELL), Color(0, 0, 0, 0.3))
	for x in range(GRID_W + 1):
		draw_line(Vector2(GRID_ORIGIN.x + x * CELL, GRID_ORIGIN.y), Vector2(GRID_ORIGIN.x + x * CELL, GRID_ORIGIN.y + GRID_H * CELL), Color(0.3, 0.5, 0.7, 0.3), 1.0)
	for y in range(GRID_H + 1):
		draw_line(Vector2(GRID_ORIGIN.x, GRID_ORIGIN.y + y * CELL), Vector2(GRID_ORIGIN.x + GRID_W * CELL, GRID_ORIGIN.y + y * CELL), Color(0.3, 0.5, 0.7, 0.3), 1.0)
	for b in buildings:
		if b.alive:
			var bp = GRID_ORIGIN + Vector2(b.pos.x * CELL, b.pos.y * CELL)
			draw_rect(Rect2(bp.x + 6, bp.y + 6, CELL - 12, CELL - 12), PAL_BUILDING)
			draw_rect(Rect2(bp.x + 10, bp.y + 10, CELL - 20, CELL - 20), Color(0.4, 0.5, 0.6))
			for i in range(b.hp):
				draw_rect(Rect2(bp.x + 8 + i * 16, bp.y + CELL - 14, 12, 6), PAL_ACCENT)
	for e in enemies:
		if e.alive:
			var ep = GRID_ORIGIN + Vector2(e.pos.x * CELL, e.pos.y * CELL)
			draw_texture_rect(ALIEN_SVG, Rect2(ep.x + 4, ep.y + 4, CELL - 8, CELL - 8), false)
			if e.intent == "attack":
				var tp = GRID_ORIGIN + Vector2(e.intent_target.x * CELL, e.intent_target.y * CELL)
				draw_rect(Rect2(tp.x + 4, tp.y + 4, CELL - 8, CELL - 8), Color(1, 0.2, 0.3, 0.3))
				draw_line(ep + Vector2(CELL/2, CELL/2), tp + Vector2(CELL/2, CELL/2), Color(1, 0.3, 0.4, 0.6), 3.0)
			elif e.intent == "move":
				var tp = GRID_ORIGIN + Vector2(e.intent_target.x * CELL, e.intent_target.y * CELL)
				draw_rect(Rect2(tp.x + 8, tp.y + 8, CELL - 16, CELL - 16), Color(0.8, 0.4, 0.8, 0.25))
			draw_rect(Rect2(ep.x + 4, ep.y + CELL - 10, CELL - 8, 6), Color(0.3, 0.1, 0.2))
			draw_rect(Rect2(ep.x + 4, ep.y + CELL - 10, (CELL - 8) * float(e.hp) / float(e.max_hp), 6), PAL_ALIEN)
	for i in range(mechs.size()):
		var m = mechs[i]
		if m.alive:
			var mp = GRID_ORIGIN + Vector2(m.pos.x * CELL, m.pos.y * CELL)
			var col = m.color
			if i == selected_mech:
				draw_rect(Rect2(mp.x + 2, mp.y + 2, CELL - 4, CELL - 4), Color(col.r, col.g, col.b, 0.3))
				draw_rect(Rect2(mp.x + 2, mp.y + 2, CELL - 4, CELL - 4), col, false, 3.0)
			draw_rect(Rect2(mp.x + 10, mp.y + 10, CELL - 20, CELL - 20), col)
			draw_rect(Rect2(mp.x + 16, mp.y + 16, CELL - 32, CELL - 32), Color(col.r * 0.6, col.g * 0.6, col.b * 0.6))
			if m.shield > 0:
				draw_arc(mp + Vector2(CELL/2, CELL/2), CELL/2 - 4, 0, TAU, 16, PAL_ACCENT, 3.0)
			draw_rect(Rect2(mp.x + 4, mp.y + CELL - 10, CELL - 8, 6), Color(0.1, 0.2, 0.3))
			draw_rect(Rect2(mp.x + 4, mp.y + CELL - 10, (CELL - 8) * float(m.hp) / float(m.max_hp), 6), col)
			if m.acted:
				draw_rect(Rect2(mp.x + 4, mp.y + 4, CELL - 8, CELL - 8), Color(0, 0, 0, 0.4))
	var cp = GRID_ORIGIN + Vector2(cursor_pos.x * CELL, cursor_pos.y * CELL)
	draw_rect(Rect2(cp.x, cp.y, CELL, CELL), PAL_ACCENT, false, 3.0)
	draw_hud()
	if flash_t > 0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(flash_color.r, flash_color.g, flash_color.b, flash_t * 0.3))
	if message_timer > 0:
		draw_rect(Rect2(340, 620, 600, 50), Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(640, 652), message, HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_ACCENT)

func draw_hud():
	draw_rect(Rect2(0, 0, 1280, 120), PAL_PANEL)
	draw_line(Vector2(0, 120), Vector2(1280, 120), PAL_BORDER, 2.0)
	draw_string(font, Vector2(20, 40), "BREACH TACTICS", HORIZONTAL_ALIGNMENT_LEFT, 300, 28, PAL_ACCENT)
	draw_string(font, Vector2(20, 70), "Turn " + str(turn) + "  |  Island " + str(island_index + 1) + " Mission " + str(mission_index + 1), HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL_TEXT_DIM)
	var bar_x = 20
	var bar_y = 85
	draw_string(font, Vector2(bar_x, bar_y + 16), "INTEGRITY", HORIZONTAL_ALIGNMENT_LEFT, 100, 18, PAL_TEXT_DIM)
	draw_rect(Rect2(bar_x + 100, bar_y, 200, 20), Color(0.1, 0.15, 0.2))
	var ratio = float(integrity) / float(max_integrity)
	var bar_col = PAL_ACCENT if ratio > 0.5 else (PAL_WARN if ratio > 0.25 else PAL_DANGER)
	draw_rect(Rect2(bar_x + 100, bar_y, 200 * ratio, 20), bar_col)
	draw_string(font, Vector2(bar_x + 310, bar_y + 16), str(integrity) + "/" + str(max_integrity), HORIZONTAL_ALIGNMENT_LEFT, 100, 18, PAL_TEXT)
	draw_string(font, Vector2(500, 40), "RESETS: " + str(resets_left), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, PAL_GOLD)
	draw_string(font, Vector2(500, 70), "CORES: " + str(cores), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, PAL_ACCENT)
	draw_string(font, Vector2(500, 100), "ENEMIES: " + str(count_alive_enemies()), HORIZONTAL_ALIGNMENT_LEFT, 200, 20, PAL_ALIEN)
	for i in range(mechs.size()):
		var m = mechs[i]
		var mx = 720 + i * 180
		var mr = Rect2(mx, 10, 170, 100)
		draw_rect(mr, PAL_PANEL_LIGHT if i == selected_mech else PAL_PANEL)
		draw_rect(mr, m.color if m.alive else PAL_TEXT_DIM, false, 2.0)
		draw_string(font, Vector2(mx + 10, 35), str(i + 1) + ". " + m.name, HORIZONTAL_ALIGNMENT_LEFT, 160, 20, m.color if m.alive else PAL_TEXT_DIM)
		draw_string(font, Vector2(mx + 10, 60), "HP " + str(m.hp) + "/" + str(m.max_hp), HORIZONTAL_ALIGNMENT_LEFT, 160, 18, PAL_TEXT)
		if m.acted:
			draw_string(font, Vector2(mx + 10, 85), "ACTED", HORIZONTAL_ALIGNMENT_LEFT, 160, 18, PAL_TEXT_DIM)
		elif m.alive:
			draw_string(font, Vector2(mx + 10, 85), "READY", HORIZONTAL_ALIGNMENT_LEFT, 160, 18, PAL_ACCENT)
	draw_string(font, Vector2(20, 700), "1-3 select mech | Arrows move cursor | SPACE act | TAB ability | ENTER end turn | R rewind", HORIZONTAL_ALIGNMENT_LEFT, 900, 18, PAL_TEXT_DIM)
	draw_string(font, Vector2(20, 720), "Ability: " + ABILITIES[selected_ability] + " (TAB to cycle)", HORIZONTAL_ALIGNMENT_LEFT, 400, 18, PAL_ACCENT)

func count_alive_enemies():
	var c = 0
	for e in enemies:
		if e.alive:
			c += 1
	return c

func draw_upgrade():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	draw_texture_rect(CORE_SVG, Rect2(540, 40, 200, 200), false)
	draw_string(font, Vector2(640, 280), "REACTOR UPGRADES", HORIZONTAL_ALIGNMENT_CENTER, 600, 48, PAL_ACCENT)
	draw_string(font, Vector2(640, 320), "Cores available: " + str(cores), HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_GOLD)
	for i in range(upgrade_options.size()):
		var opt = upgrade_options[i]
		var r = Rect2(240, 360 + i * 100, 800, 80)
		draw_panel(r)
		if i == upgrade_selected:
			draw_rect(r, PAL_ACCENT, false, 3.0)
		draw_string(font, Vector2(280, 395 + i * 100), str(i + 1) + ". " + opt.name, HORIZONTAL_ALIGNMENT_LEFT, 400, 28, PAL_TEXT)
		draw_string(font, Vector2(280, 425 + i * 100), opt.desc, HORIZONTAL_ALIGNMENT_LEFT, 400, 20, PAL_TEXT_DIM)
		draw_string(font, Vector2(900, 405 + i * 100), str(opt.cost) + " cores", HORIZONTAL_ALIGNMENT_RIGHT, 120, 24, PAL_GOLD if cores >= opt.cost else PAL_DANGER)
	draw_string(font, Vector2(640, 690), "1-3 select | ENTER confirm | ESC skip", HORIZONTAL_ALIGNMENT_CENTER, 600, 22, PAL_TEXT_DIM)

func draw_result():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	var col = PAL_ACCENT if battle_won else PAL_DANGER
	draw_string(font, Vector2(640, 200), "MISSION COMPLETE" if battle_won else "MISSION FAILED", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, col)
	draw_texture_rect(MECH_SVG if battle_won else ALIEN_SVG, Rect2(490, 260, 300, 225), false)
	draw_string(font, Vector2(640, 540), "Buildings saved: " + str(count_alive_buildings()), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, PAL_TEXT)
	draw_string(font, Vector2(640, 580), "Resets used: " + str(resets_used), HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_TEXT_DIM)
	draw_string(font, Vector2(640, 660), "ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_ACCENT)

func draw_victory():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	draw_texture_rect(CORE_SVG, Rect2(490, 60, 300, 300), false)
	draw_string(font, Vector2(640, 420), "TIMELINE SECURED", HORIZONTAL_ALIGNMENT_CENTER, 600, 56, PAL_GOLD)
	draw_string(font, Vector2(640, 480), "Missions: " + str(missions_completed), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, PAL_TEXT)
	draw_string(font, Vector2(640, 520), "Buildings saved: " + str(buildings_saved), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, PAL_TEXT)
	draw_string(font, Vector2(640, 560), "Resets used: " + str(resets_used), HORIZONTAL_ALIGNMENT_CENTER, 600, 28, PAL_TEXT)
	draw_string(font, Vector2(640, 660), "ENTER to return to title", HORIZONTAL_ALIGNMENT_CENTER, 600, 24, PAL_ACCENT)

func draw_panel(r):
	draw_rect(r, PAL_PANEL)
	draw_rect(r, PAL_BORDER, false, 2.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 4), PAL_ACCENT_DIM)