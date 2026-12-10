extends Node2D

const TITLE_BANNER = preload("res://assets/authored/title_banner.svg")
const KNIGHT_ART = preload("res://assets/authored/knight.svg")
const ARCHER_ART = preload("res://assets/authored/archer.svg")
const BRUTE_ART = preload("res://assets/authored/brute.svg")
const PANEL_FRAME = preload("res://assets/authored/panel_frame.svg")

const GRID_W = 10
const GRID_H = 8
const CELL = 64
const GRID_ORIGIN = Vector2(160, 150)

const COL_BG = Color("#0b0d14")
const COL_PANEL = Color("#1a100c")
const COL_GOLD = Color("#c8a860")
const COL_GOLD_DIM = Color("#8a6a3a")
const COL_TEXT = Color("#e8d9b0")
const COL_TEXT_DIM = Color("#a89878")
const COL_TILE_A = Color("#2a2028")
const COL_TILE_B = Color("#221a20")
const COL_TILE_HAZARD = Color("#3a1a1a")
const COL_TILE_OBST = Color("#3a2a24")
const COL_MOVE = Color("#3a6a8a")
const COL_ATTACK = Color("#a83a30")
const COL_ALLY = Color("#4a8a6a")
const COL_ENEMY = Color("#a83a30")
const COL_HP_BG = Color("#1a0a0a")
const COL_HP_FG = Color("#c84a3a")
const COL_HP_ALLY = Color("#4ac87a")

enum Phase { TITLE, BRIEFING, PLAYER, ENEMY, RESULT }

var phase: int = Phase.TITLE
var font: Font
var t: float = 0.0
var frame_count: int = 0

var units: Array = []
var selected_unit: int = -1
var hover_cell: Vector2i = Vector2i(-1, -1)
var move_cells: Array = []
var attack_cells: Array = []
var level_index: int = 0
var turn_count: int = 1
var log_lines: Array = []
var result_win: bool = false
var enemy_timer: float = 0.0
var enemy_step: int = 0
var flash_timer: float = 0.0
var flash_pos: Vector2 = Vector2.ZERO
var flash_color: Color = Color.WHITE
var shake: float = 0.0

var levels: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "":
		phase = Phase.TITLE
	elif scenario == "battle":
		_start_level(0)
	elif scenario == "battle2":
		_start_level(1)
	elif scenario == "near_victory":
		_start_level(0)
		# kill all but one enemy
		for u in units:
			if u["team"] == "enemy":
				u["hp"] = 0
		_cleanup_dead()
		phase = Phase.PLAYER
	elif scenario == "result_win":
		_start_level(0)
		result_win = true
		phase = Phase.RESULT
	elif scenario == "result_lose":
		_start_level(0)
		result_win = false
		phase = Phase.RESULT
	elif scenario == "briefing":
		level_index = 0
		phase = Phase.BRIEFING
	else:
		phase = Phase.TITLE

func _build_levels() -> void:
	levels = [
		{
			"name": "The Ashen Ford",
			"brief": "Hold the ford. The warband crosses at dawn.\nEliminate every raider before they break the line.",
			"obstacles": [Vector2i(3,2), Vector2i(3,3), Vector2i(6,5), Vector2i(6,4)],
			"hazards": [Vector2i(5,3), Vector2i(4,4)],
			"allies": [
				{"name": "Ser Aldric", "kind": "knight", "pos": Vector2i(1,6), "hp": 12, "maxhp": 12, "move": 3, "atk": 4, "range": 1},
				{"name": "Wren", "kind": "archer", "pos": Vector2i(2,7), "hp": 7, "maxhp": 7, "move": 3, "atk": 3, "range": 3},
			],
			"enemies": [
				{"name": "Brute", "kind": "brute", "pos": Vector2i(7,1), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
				{"name": "Brute", "kind": "brute", "pos": Vector2i(8,3), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
				{"name": "Brute", "kind": "brute", "pos": Vector2i(7,6), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
			],
		},
		{
			"name": "The Broken Chapel",
			"brief": "The chapel stones still burn. Cut through the\nraiders before reinforcements arrive.",
			"obstacles": [Vector2i(4,1), Vector2i(4,2), Vector2i(5,5), Vector2i(5,6), Vector2i(2,4)],
			"hazards": [Vector2i(7,3), Vector2i(3,5), Vector2i(6,2)],
			"allies": [
				{"name": "Ser Aldric", "kind": "knight", "pos": Vector2i(1,3), "hp": 12, "maxhp": 12, "move": 3, "atk": 4, "range": 1},
				{"name": "Wren", "kind": "archer", "pos": Vector2i(1,5), "hp": 7, "maxhp": 7, "move": 3, "atk": 3, "range": 3},
			],
			"enemies": [
				{"name": "Brute", "kind": "brute", "pos": Vector2i(8,1), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
				{"name": "Brute", "kind": "brute", "pos": Vector2i(8,4), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
				{"name": "Brute", "kind": "brute", "pos": Vector2i(7,7), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
				{"name": "Brute", "kind": "brute", "pos": Vector2i(9,5), "hp": 8, "maxhp": 8, "move": 2, "atk": 3, "range": 1},
			],
		},
	]

func _start_level(idx: int) -> void:
	level_index = idx
	var lv = levels[idx]
	units = []
	for a in lv["allies"]:
		var u = a.duplicate()
		u["team"] = "ally"
		u["acted"] = false
		u["moved"] = false
		units.append(u)
	for e in lv["enemies"]:
		var u = e.duplicate()
		u["team"] = "enemy"
		u["acted"] = false
		u["moved"] = false
		units.append(u)
	selected_unit = -1
	move_cells = []
	attack_cells = []
	turn_count = 1
	log_lines = ["Turn 1 — your move."]
	phase = Phase.PLAYER
	enemy_timer = 0.0
	enemy_step = 0

func _process(delta: float) -> void:
	t += delta
	frame_count += 1
	if flash_timer > 0:
		flash_timer -= delta
	if shake > 0:
		shake = max(0.0, shake - delta * 40.0)
	if phase == Phase.ENEMY:
		enemy_timer += delta
		if enemy_timer > 0.35:
			enemy_timer = 0.0
			_enemy_step()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if phase == Phase.PLAYER or phase == Phase.ENEMY:
				phase = Phase.TITLE
			elif phase == Phase.BRIEFING:
				phase = Phase.TITLE
			elif phase == Phase.RESULT:
				phase = Phase.TITLE
			return
		if phase == Phase.TITLE:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				phase = Phase.BRIEFING
				level_index = 0
			return
		if phase == Phase.BRIEFING:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_start_level(level_index)
			return
		if phase == Phase.RESULT:
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_start_level(level_index)
			return
		if phase == Phase.PLAYER:
			if kc == KEY_SPACE:
				_end_player_turn()
				return
			if kc == KEY_TAB:
				_cycle_unit()
				return
			if kc >= KEY_1 and kc <= KEY_9:
				var idx = kc - KEY_1
				_select_ally_by_index(idx)
				return
	if event is InputEventMouseMotion:
		hover_cell = _screen_to_cell(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_click(pos: Vector2) -> void:
	if phase == Phase.TITLE:
		phase = Phase.BRIEFING
		level_index = 0
		return
	if phase == Phase.BRIEFING:
		_start_level(level_index)
		return
	if phase == Phase.RESULT:
		_start_level(level_index)
		return
	if phase == Phase.PLAYER:
		# End turn button
		if Rect2(1080, 620, 180, 60).has_point(pos):
			_end_player_turn()
			return
		var cell = _screen_to_cell(pos)
		if cell.x < 0 or cell.x >= GRID_W or cell.y < 0 or cell.y >= GRID_H:
			return
		# Click on own unit?
		var clicked = _unit_at(cell)
		if clicked >= 0 and units[clicked]["team"] == "ally" and units[clicked]["hp"] > 0:
			selected_unit = clicked
			_compute_ranges()
			return
		if selected_unit >= 0:
			var u = units[selected_unit]
			if u["hp"] <= 0:
				return
			# Attack?
			if cell in attack_cells:
				var target = _unit_at(cell)
				if target >= 0 and units[target]["team"] == "enemy":
					_do_attack(selected_unit, target)
					return
			# Move?
			if cell in move_cells and not u["moved"]:
				u["pos"] = cell
				u["moved"] = true
				_compute_ranges()
				return

func _select_ally_by_index(idx: int) -> void:
	var count = 0
	for i in range(units.size()):
		if units[i]["team"] == "ally" and units[i]["hp"] > 0:
			if count == idx:
				selected_unit = i
				_compute_ranges()
				return
			count += 1

func _cycle_unit() -> void:
	var alive = []
	for i in range(units.size()):
		if units[i]["team"] == "ally" and units[i]["hp"] > 0:
			alive.append(i)
	if alive.is_empty():
		return
	var cur = alive.find(selected_unit)
	selected_unit = alive[(cur + 1) % alive.size()]
	_compute_ranges()

func _compute_ranges() -> void:
	move_cells = []
	attack_cells = []
	if selected_unit < 0:
		return
	var u = units[selected_unit]
	if u["hp"] <= 0:
		return
	var start = u["pos"]
	var mv = u["move"]
	var visited = {}
	var frontier = [start]
	visited[start] = 0
	while not frontier.is_empty():
		var cur = frontier.pop_front()
		var d = visited[cur]
		if d >= mv:
			continue
		for dir in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
			var nxt = cur + dir
			if nxt.x < 0 or nxt.x >= GRID_W or nxt.y < 0 or nxt.y >= GRID_H:
				continue
			if _is_obstacle(nxt):
				continue
			if _unit_at(nxt) >= 0:
				continue
			if visited.has(nxt) and visited[nxt] <= d + 1:
				continue
			visited[nxt] = d + 1
			frontier.append(nxt)
	for c in visited.keys():
		if c != start:
			move_cells.append(c)
	# attack range
	var rng = u["range"]
	for dx in range(-rng, rng + 1):
		for dy in range(-rng, rng + 1):
			if abs(dx) + abs(dy) > rng:
				continue
			if dx == 0 and dy == 0:
				continue
			var c = start + Vector2i(dx, dy)
			if c.x < 0 or c.x >= GRID_W or c.y < 0 or c.y >= GRID_H:
				continue
			var ti = _unit_at(c)
			if ti >= 0 and units[ti]["team"] == "enemy":
				attack_cells.append(c)

func _do_attack(attacker_idx: int, target_idx: int) -> void:
	var a = units[attacker_idx]
	var d = units[target_idx]
	d["hp"] -= a["atk"]
	a["acted"] = true
	a["moved"] = true
	flash_pos = _cell_center(d["pos"])
	flash_color = COL_ATTACK
	flash_timer = 0.4
	shake = 6.0
	log_lines.append("%s strikes %s for %d." % [a["name"], d["name"], a["atk"]])
	if d["hp"] <= 0:
		log_lines.append("%s falls." % d["name"])
	_cleanup_dead()
	_check_end()
	_compute_ranges()

func _cleanup_dead() -> void:
	var new_units = []
	for u in units:
		if u["hp"] > 0:
			new_units.append(u)
	units = new_units
	if selected_unit >= units.size():
		selected_unit = -1

func _check_end() -> void:
	var allies = 0
	var enemies = 0
	for u in units:
		if u["team"] == "ally":
			allies += 1
		else:
			enemies += 1
	if enemies == 0:
		result_win = true
		phase = Phase.RESULT
	elif allies == 0:
		result_win = false
		phase = Phase.RESULT

func _end_player_turn() -> void:
	selected_unit = -1
	move_cells = []
	attack_cells = []
	for u in units:
		u["acted"] = false
		u["moved"] = false
	phase = Phase.ENEMY
	enemy_timer = 0.0
	enemy_step = 0
	log_lines.append("Enemy turn.")

func _enemy_step() -> void:
	# Process one enemy per step
	var enemies = []
	for i in range(units.size()):
		if units[i]["team"] == "enemy" and units[i]["hp"] > 0:
			enemies.append(i)
	if enemy_step >= enemies.size():
		# end enemy turn
		turn_count += 1
		for u in units:
			u["acted"] = false
			u["moved"] = false
		phase = Phase.PLAYER
		log_lines.append("Turn %d — your move." % turn_count)
		return
	var ei = enemies[enemy_step]
	enemy_step += 1
	var e = units[ei]
	# Find nearest ally
	var best = -1
	var best_d = 999
	for i in range(units.size()):
		if units[i]["team"] == "ally" and units[i]["hp"] > 0:
			var d = abs(units[i]["pos"].x - e["pos"].x) + abs(units[i]["pos"].y - e["pos"].y)
			if d < best_d:
				best_d = d
				best = i
	if best < 0:
		return
	var target = units[best]
	# If in range, attack
	if best_d <= e["range"]:
		target["hp"] -= e["atk"]
		flash_pos = _cell_center(target["pos"])
		flash_color = COL_ENEMY
		flash_timer = 0.4
		shake = 6.0
		log_lines.append("%s hits %s for %d." % [e["name"], target["name"], e["atk"]])
		if target["hp"] <= 0:
			log_lines.append("%s falls." % target["name"])
		_cleanup_dead()
		_check_end()
		return
	# Move toward target
	var best_move = e["pos"]
	var best_move_d = best_d
	for dx in range(-e["move"], e["move"] + 1):
		for dy in range(-e["move"], e["move"] + 1):
			if abs(dx) + abs(dy) > e["move"]:
				continue
			var c = e["pos"] + Vector2i(dx, dy)
			if c.x < 0 or c.x >= GRID_W or c.y < 0 or c.y >= GRID_H:
				continue
			if _is_obstacle(c):
				continue
			if _unit_at(c) >= 0:
				continue
			var d = abs(target["pos"].x - c.x) + abs(target["pos"].y - c.y)
			if d < best_move_d:
				best_move_d = d
				best_move = c
	if best_move != e["pos"]:
		e["pos"] = best_move
		# check attack after move
		var nd = abs(target["pos"].x - e["pos"].x) + abs(target["pos"].y - e["pos"].y)
		if nd <= e["range"]:
			target["hp"] -= e["atk"]
			flash_pos = _cell_center(target["pos"])
			flash_color = COL_ENEMY
			flash_timer = 0.4
			shake = 6.0
			log_lines.append("%s hits %s for %d." % [e["name"], target["name"], e["atk"]])
			if target["hp"] <= 0:
				log_lines.append("%s falls." % target["name"])
			_cleanup_dead()
			_check_end()

func _is_obstacle(c: Vector2i) -> bool:
	var lv = levels[level_index]
	for o in lv["obstacles"]:
		if o == c:
			return true
	return false

func _is_hazard(c: Vector2i) -> bool:
	var lv = levels[level_index]
	for h in lv["hazards"]:
		if h == c:
			return true
	return false

func _unit_at(c: Vector2i) -> int:
	for i in range(units.size()):
		if units[i]["pos"] == c and units[i]["hp"] > 0:
			return i
	return -1

func _screen_to_cell(pos: Vector2) -> Vector2i:
	var local = pos - GRID_ORIGIN
	var cx = int(floor(local.x / CELL))
	var cy = int(floor(local.y / CELL))
	return Vector2i(cx, cy)

func _cell_center(c: Vector2i) -> Vector2:
	return GRID_ORIGIN + Vector2(c.x * CELL + CELL * 0.5, c.y * CELL + CELL * 0.5)

func _draw() -> void:
	var offset = Vector2.ZERO
	if shake > 0:
		offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	draw_set_transform(offset)
	if phase == Phase.TITLE:
		_draw_title()
	elif phase == Phase.BRIEFING:
		_draw_briefing()
	elif phase == Phase.RESULT:
		_draw_result()
	else:
		_draw_battle()
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, 1280, 720), false)
	# Title text
	var f = font
	draw_string(f, Vector2(640, 200), "ASH BANNER", HORIZONTAL_ALIGNMENT_CENTER, 600, 72, COL_GOLD)
	draw_string(f, Vector2(640, 250), "S K I R M I S H", HORIZONTAL_ALIGNMENT_CENTER, 600, 28, COL_TEXT_DIM)
	# Panel
	draw_texture_rect(PANEL_FRAME, Rect2(340, 380, 600, 200), false)
	draw_string(f, Vector2(640, 440), "A tactical skirmish in the ash.", HORIZONTAL_ALIGNMENT_CENTER, 560, 26, COL_TEXT)
	draw_string(f, Vector2(640, 490), "Command two survivors against the tide.", HORIZONTAL_ALIGNMENT_CENTER, 560, 22, COL_TEXT_DIM)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(640, 550), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 560, 24, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))

func _draw_briefing() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.25))
	var f = font
	var lv = levels[level_index]
	draw_texture_rect(PANEL_FRAME, Rect2(140, 100, 1000, 520), false)
	draw_string(f, Vector2(640, 180), "BRIEFING", HORIZONTAL_ALIGNMENT_CENTER, 900, 40, COL_GOLD)
	draw_string(f, Vector2(640, 240), lv["name"], HORIZONTAL_ALIGNMENT_CENTER, 900, 32, COL_TEXT)
	draw_multiline_string(f, Vector2(640, 300), lv["brief"], HORIZONTAL_ALIGNMENT_CENTER, 800, 24, 4, COL_TEXT_DIM)
	# Squad preview
	var y = 420
	draw_string(f, Vector2(640, y), "YOUR SQUAD", HORIZONTAL_ALIGNMENT_CENTER, 800, 22, COL_GOLD_DIM)
	y += 40
	var x = 340
	for a in lv["allies"]:
		var tex = KNIGHT_ART if a["kind"] == "knight" else ARCHER_ART
		draw_texture_rect(tex, Rect2(x, y, 80, 80), false)
		draw_string(f, Vector2(x + 90, y + 30), a["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_TEXT)
		draw_string(f, Vector2(x + 90, y + 58), "HP %d  ATK %d  RNG %d" % [a["hp"], a["atk"], a["range"]], HORIZONTAL_ALIGNMENT_LEFT, 200, 18, COL_TEXT_DIM)
		x += 320
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(640, 590), "Press ENTER to deploy", HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))

func _draw_battle() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# Grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = Vector2i(x, y)
			var r = Rect2(GRID_ORIGIN + Vector2(x * CELL, y * CELL), Vector2(CELL, CELL))
			var col = COL_TILE_A if (x + y) % 2 == 0 else COL_TILE_B
			if _is_hazard(c):
				col = COL_TILE_HAZARD
			draw_rect(r, col)
			draw_rect(r, Color(0, 0, 0, 0.3), false, 1.0)
			if _is_obstacle(c):
				draw_rect(r.grow(-6), COL_TILE_OBST)
				draw_rect(r.grow(-6), COL_GOLD_DIM, false, 2.0)
				# rubble
				draw_circle(r.position + Vector2(20, 24), 6, Color("#4a3a30"))
				draw_circle(r.position + Vector2(42, 40), 5, Color("#4a3a30"))
			if _is_hazard(c):
				# flame
				var cx = r.position.x + CELL * 0.5
				var cy = r.position.y + CELL * 0.5
				var fl = 0.7 + 0.3 * sin(t * 6.0 + x + y)
				draw_circle(Vector2(cx, cy), 14 * fl, Color("#c84a3a"))
				draw_circle(Vector2(cx, cy - 4), 8 * fl, Color("#e8a040"))
	# Move highlights
	for c in move_cells:
		var r = Rect2(GRID_ORIGIN + Vector2(c.x * CELL, c.y * CELL), Vector2(CELL, CELL))
		draw_rect(r.grow(-4), Color(COL_MOVE.r, COL_MOVE.g, COL_MOVE.b, 0.35))
		draw_rect(r.grow(-4), COL_MOVE, false, 2.0)
	# Attack highlights
	for c in attack_cells:
		var r = Rect2(GRID_ORIGIN + Vector2(c.x * CELL, c.y * CELL), Vector2(CELL, CELL))
		draw_rect(r.grow(-4), Color(COL_ATTACK.r, COL_ATTACK.g, COL_ATTACK.b, 0.35))
		draw_rect(r.grow(-4), COL_ATTACK, false, 3.0)
	# Hover
	if hover_cell.x >= 0 and hover_cell.x < GRID_W and hover_cell.y >= 0 and hover_cell.y < GRID_H:
		var r = Rect2(GRID_ORIGIN + Vector2(hover_cell.x * CELL, hover_cell.y * CELL), Vector2(CELL, CELL))
		draw_rect(r, Color(1, 1, 1, 0.15), false, 2.0)
	# Units
	for i in range(units.size()):
		var u = units[i]
		if u["hp"] <= 0:
			continue
		var center = _cell_center(u["pos"])
		var tex = KNIGHT_ART
		if u["kind"] == "archer":
			tex = ARCHER_ART
		elif u["kind"] == "brute":
			tex = BRUTE_ART
		var tint = Color.WHITE
		if u["team"] == "enemy":
			tint = Color(1, 0.7, 0.7)
		if i == selected_unit:
			draw_circle(center, 30, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.3))
			draw_arc(center, 30, 0, TAU, 24, COL_GOLD, 3.0)
		draw_texture_rect(tex, Rect2(center - Vector2(28, 28), Vector2(56, 56)), false, tint)
		# HP bar
		var hp_ratio = float(u["hp"]) / float(u["maxhp"])
		var bar = Rect2(center.x - 24, center.y + 26, 48, 6)
		draw_rect(bar, COL_HP_BG)
		var fg = COL_HP_ALLY if u["team"] == "ally" else COL_HP_FG
		draw_rect(Rect2(bar.position, Vector2(48 * hp_ratio, 6)), fg)
		draw_rect(bar, Color(0, 0, 0, 0.6), false, 1.0)
	# Flash
	if flash_timer > 0:
		var a = flash_timer / 0.4
		draw_circle(flash_pos, 40 * (1.0 - a) + 10, Color(flash_color.r, flash_color.g, flash_color.b, a * 0.6))
	# HUD
	_draw_hud()
	# Log
	_draw_log()

func _draw_hud() -> void:
	var f = font
	# Top bar
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.05, 0.03, 0.02, 0.9))
	draw_line(Vector2(0, 60), Vector2(1280, 60), COL_GOLD_DIM, 2.0)
	var lv = levels[level_index]
	draw_string(f, Vector2(20, 40), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 26, COL_GOLD)
	draw_string(f, Vector2(640, 40), "TURN %d" % turn_count, HORIZONTAL_ALIGNMENT_CENTER, 200, 26, COL_TEXT)
	var allies = 0
	var enemies = 0
	for u in units:
		if u["team"] == "ally":
			allies += 1
		else:
			enemies += 1
	draw_string(f, Vector2(1260, 40), "ALLIES %d   ENEMIES %d" % [allies, enemies], HORIZONTAL_ALIGNMENT_RIGHT, 400, 22, COL_TEXT_DIM)
	# End turn button
	var btn = Rect2(1080, 620, 180, 60)
	draw_texture_rect(PANEL_FRAME, btn, false)
	var pulse = 0.7 + 0.3 * sin(t * 4.0)
	draw_string(f, Vector2(1170, 658), "END TURN", HORIZONTAL_ALIGNMENT_CENTER, 160, 24, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))
	# Selected unit info
	if selected_unit >= 0 and selected_unit < units.size():
		var u = units[selected_unit]
		var info = Rect2(20, 620, 400, 80)
		draw_texture_rect(PANEL_FRAME, info, false)
		draw_string(f, Vector2(40, 650), u["name"], HORIZONTAL_ALIGNMENT_LEFT, 360, 22, COL_GOLD)
		draw_string(f, Vector2(40, 680), "HP %d/%d  ATK %d  RNG %d  MOV %d" % [u["hp"], u["maxhp"], u["atk"], u["range"], u["move"]], HORIZONTAL_ALIGNMENT_LEFT, 360, 18, COL_TEXT_DIM)

func _draw_log() -> void:
	var f = font
	var r = Rect2(820, 80, 440, 520)
	draw_texture_rect(PANEL_FRAME, r, false)
	draw_string(f, Vector2(840, 115), "CHRONICLE", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, COL_GOLD)
	var y = 150
	var start = max(0, log_lines.size() - 12)
	for i in range(start, log_lines.size()):
		draw_string(f, Vector2(840, y), log_lines[i], HORIZONTAL_ALIGNMENT_LEFT, 400, 18, COL_TEXT_DIM)
		y += 28

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, 1280, 720), false, Color(1, 1, 1, 0.3))
	var f = font
	draw_texture_rect(PANEL_FRAME, Rect2(240, 140, 800, 440), false)
	if result_win:
		draw_string(f, Vector2(640, 240), "VICTORY", HORIZONTAL_ALIGNMENT_CENTER, 700, 64, COL_GOLD)
		draw_string(f, Vector2(640, 300), "The line holds. The ash settles.", HORIZONTAL_ALIGNMENT_CENTER, 700, 26, COL_TEXT)
	else:
		draw_string(f, Vector2(640, 240), "DEFEAT", HORIZONTAL_ALIGNMENT_CENTER, 700, 64, COL_ATTACK)
		draw_string(f, Vector2(640, 300), "The banner falls. The dark advances.", HORIZONTAL_ALIGNMENT_CENTER, 700, 26, COL_TEXT)
	# Stats
	var allies = 0
	var enemies = 0
	for u in units:
		if u["team"] == "ally":
			allies += 1
		else:
			enemies += 1
	draw_string(f, Vector2(640, 380), "Survivors: %d    Foes remaining: %d" % [allies, enemies], HORIZONTAL_ALIGNMENT_CENTER, 700, 24, COL_TEXT_DIM)
	draw_string(f, Vector2(640, 420), "Turns: %d" % turn_count, HORIZONTAL_ALIGNMENT_CENTER, 700, 24, COL_TEXT_DIM)
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(640, 520), "Press ENTER to retry", HORIZONTAL_ALIGNMENT_CENTER, 700, 24, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, pulse))