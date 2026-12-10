extends Node2D

const TITLE_BANNER = preload("res://assets/authored/title_banner.svg")
const COMMANDER = preload("res://assets/authored/commander.svg")
const TURRET = preload("res://assets/authored/defender_turret.svg")
const BRUTE = preload("res://assets/authored/brute_enemy.svg")
const BASE_CORE = preload("res://assets/authored/base_core.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const CELL = 64.0
const GRID_ORIGIN = Vector2(96, 168)
const GRID_W = 12
const GRID_H = 7

const COL_BG = Color("#0b1220")
const COL_PANEL = Color("#16233a")
const COL_PANEL_LIGHT = Color("#22334e")
const COL_BORDER = Color("#c96a2b")
const COL_STEEL = Color("#5b6b80")
const COL_TEXT = Color("#e8eef6")
const COL_DIM = Color("#9fb4cc")
const COL_GOLD = Color("#ffcf7a")
const COL_DANGER = Color("#e0503a")
const COL_GOOD = Color("#5fbf6a")
const COL_PATH = Color("#3a2a1c")
const COL_BUILD = Color("#1f3a2a")
const COL_BLOCK = Color("#2a1c14")

const UNIT_DEFS = {
	"turret": {"name": "Turret", "cost": 30, "range": 2.6, "dmg": 9.0, "rate": 0.55, "hp": 60.0, "color": Color("#6f8aa8")},
	"mortar": {"name": "Mortar", "cost": 55, "range": 3.6, "dmg": 22.0, "rate": 1.4, "hp": 45.0, "color": Color("#c96a2b")},
	"wall": {"name": "Bulwark", "cost": 20, "range": 0.0, "dmg": 0.0, "rate": 1.0, "hp": 220.0, "color": Color("#8a9bb0")},
}

const ENEMY_DEFS = {
	"scout": {"name": "Scout", "hp": 34.0, "speed": 78.0, "dmg": 6.0, "color": Color("#e0a03a"), "reward": 4},
	"brute": {"name": "Brute", "hp": 130.0, "speed": 42.0, "dmg": 18.0, "color": Color("#a83a3a"), "reward": 9},
	"flyer": {"name": "Flyer", "hp": 46.0, "speed": 96.0, "dmg": 8.0, "color": Color("#7a5ac8"), "reward": 6},
}

const STAGES = [
	{
		"id": "ridge",
		"name": "Ashfall Ridge",
		"desc": "Scouts probe the eastern corridor. Hold the line.",
		"difficulty": 1,
		"start_dp": 90,
		"base_hp": 20,
		"path": [Vector2i(0, 3), Vector2i(3, 3), Vector2i(3, 1), Vector2i(7, 1), Vector2i(7, 5), Vector2i(11, 5)],
		"waves": [
			[{"type": "scout", "count": 4, "gap": 0.9}],
			[{"type": "scout", "count": 6, "gap": 0.7}],
			[{"type": "scout", "count": 4, "gap": 0.6}, {"type": "brute", "count": 1, "gap": 1.5}],
		],
	},
	{
		"id": "foundry",
		"name": "Rusted Foundry",
		"desc": "Armored brutes and fast scouts. Split your fire.",
		"difficulty": 2,
		"start_dp": 110,
		"base_hp": 18,
		"path": [Vector2i(0, 1), Vector2i(2, 1), Vector2i(2, 5), Vector2i(6, 5), Vector2i(6, 2), Vector2i(9, 2), Vector2i(9, 5), Vector2i(11, 5)],
		"waves": [
			[{"type": "scout", "count": 5, "gap": 0.7}],
			[{"type": "brute", "count": 2, "gap": 1.6}, {"type": "scout", "count": 3, "gap": 0.6}],
			[{"type": "brute", "count": 3, "gap": 1.4}, {"type": "scout", "count": 5, "gap": 0.5}],
		],
	},
	{
		"id": "spire",
		"name": "Meridian Spire",
		"desc": "Flyers bypass blockers. The final stand.",
		"difficulty": 3,
		"start_dp": 130,
		"base_hp": 16,
		"path": [Vector2i(0, 5), Vector2i(4, 5), Vector2i(4, 2), Vector2i(8, 2), Vector2i(8, 4), Vector2i(11, 4)],
		"waves": [
			[{"type": "scout", "count": 6, "gap": 0.6}],
			[{"type": "flyer", "count": 3, "gap": 1.0}, {"type": "scout", "count": 4, "gap": 0.5}],
			[{"type": "brute", "count": 2, "gap": 1.4}, {"type": "flyer", "count": 4, "gap": 0.8}],
			[{"type": "brute", "count": 3, "gap": 1.2}, {"type": "flyer", "count": 5, "gap": 0.7}, {"type": "scout", "count": 4, "gap": 0.4}],
		],
	},
]

enum Screen { TITLE, STAGE_SELECT, PLAY, RESULT }

var screen: int = Screen.TITLE
var t: float = 0.0
var rng = RandomNumberGenerator.new()

var stage_index: int = 0
var stage: Dictionary = {}
var path_cells: Array = []
var path_points: Array = []
var path_length: float = 0.0
var buildable: Dictionary = {}
var units: Array = []
var enemies: Array = []
var projectiles: Array = []
var floaters: Array = []

var dp: float = 0.0
var dp_rate: float = 6.0
var base_hp: int = 20
var base_max_hp: int = 20
var wave_index: int = 0
var wave_timer: float = 0.0
var wave_active: bool = false
var spawn_queue: Array = []
var spawn_timer: float = 0.0
var game_over: bool = false
var victory: bool = false
var result_timer: float = 0.0
var unlocked: int = 1
var selected_unit: String = "turret"
var hover_cell: Vector2i = Vector2i(-1, -1)
var message: String = ""
var message_timer: float = 0.0
var shake: float = 0.0
var flash: float = 0.0
var total_kills: int = 0
var total_leaks: int = 0
var wave_banner_timer: float = 0.0

var font: Font

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 1337
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "":
		screen = Screen.TITLE
	elif scenario == "stage_select":
		screen = Screen.STAGE_SELECT
	elif scenario == "battle":
		start_stage(0)
	elif scenario == "battle_foundry":
		start_stage(1)
	elif scenario == "battle_spire":
		start_stage(2)
	elif scenario == "near_victory":
		start_stage(0)
		wave_index = 2
		wave_timer = 0.5
		dp = 200.0
		_place_unit(Vector2i(4, 2), "turret")
		_place_unit(Vector2i(5, 2), "turret")
		_place_unit(Vector2i(4, 4), "mortar")
	elif scenario == "defeat":
		start_stage(0)
		base_hp = 2
		wave_index = 1
		wave_timer = 0.5
	elif scenario == "result_win":
		start_stage(0)
		victory = true
		game_over = true
		screen = Screen.RESULT
	elif scenario == "result_lose":
		start_stage(0)
		victory = false
		game_over = true
		screen = Screen.RESULT
	queue_redraw()

func start_stage(idx: int) -> void:
	stage_index = idx
	stage = STAGES[idx]
	path_cells = stage["path"]
	_build_path()
	_build_buildable()
	units.clear()
	enemies.clear()
	projectiles.clear()
	floaters.clear()
	dp = float(stage["start_dp"])
	base_max_hp = int(stage["base_hp"])
	base_hp = base_max_hp
	wave_index = 0
	wave_timer = 3.0
	wave_active = false
	spawn_queue.clear()
	spawn_timer = 0.0
	game_over = false
	victory = false
	result_timer = 0.0
	total_kills = 0
	total_leaks = 0
	selected_unit = "turret"
	message = "Deploy defenders. Wave 1 incoming."
	message_timer = 3.0
	wave_banner_timer = 0.0
	screen = Screen.PLAY

func _build_path() -> void:
	path_points.clear()
	path_length = 0.0
	for i in range(path_cells.size()):
		var c = path_cells[i]
		var p = GRID_ORIGIN + Vector2(c.x + 0.5, c.y + 0.5) * CELL
		path_points.append(p)
		if i > 0:
			path_length += path_points[i].distance_to(path_points[i - 1])

func _build_buildable() -> void:
	buildable.clear()
	var path_set = {}
	for c in path_cells:
		path_set[c] = true
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = Vector2i(x, y)
			if path_set.has(c):
				continue
			buildable[c] = true

func _path_pos(dist: float) -> Vector2:
	if path_points.size() < 2:
		return path_points[0] if path_points.size() > 0 else Vector2.ZERO
	var d = clamp(dist, 0.0, path_length)
	for i in range(1, path_points.size()):
		var seg = path_points[i].distance_to(path_points[i - 1])
		if d <= seg:
			var f = d / seg if seg > 0 else 0.0
			return path_points[i - 1].lerp(path_points[i], f)
		d -= seg
	return path_points[path_points.size() - 1]

func _cell_center(c: Vector2i) -> Vector2:
	return GRID_ORIGIN + Vector2(c.x + 0.5, c.y + 0.5) * CELL

func _cell_at(pos: Vector2) -> Vector2i:
	var local = pos - GRID_ORIGIN
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var cx = int(local.x / CELL)
	var cy = int(local.y / CELL)
	if cx < 0 or cy < 0 or cx >= GRID_W or cy >= GRID_H:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)

func _unit_at(c: Vector2i) -> Dictionary:
	for u in units:
		if u["cell"] == c:
			return u
	return {}

func _place_unit(c: Vector2i, kind: String) -> bool:
	if not buildable.has(c):
		return false
	if not _unit_at(c).is_empty():
		return false
	var def = UNIT_DEFS[kind]
	if dp < def["cost"]:
		return false
	dp -= def["cost"]
	var u = {
		"cell": c,
		"kind": kind,
		"hp": def["hp"],
		"max_hp": def["hp"],
		"cooldown": 0.0,
		"flash": 0.0,
	}
	units.append(u)
	return true

func _spawn_enemy(kind: String) -> void:
	var def = ENEMY_DEFS[kind]
	var e = {
		"kind": kind,
		"hp": def["hp"],
		"max_hp": def["hp"],
		"dist": 0.0,
		"speed": def["speed"],
		"dmg": def["dmg"],
		"reward": def["reward"],
		"flash": 0.0,
		"flying": kind == "flyer",
	}
	enemies.append(e)

func _start_wave() -> void:
	if wave_index >= stage["waves"].size():
		return
	wave_active = true
	spawn_queue.clear()
	var wave = stage["waves"][wave_index]
	for group in wave:
		for i in range(group["count"]):
			spawn_queue.append({"type": group["type"], "delay": group["gap"]})
	spawn_timer = 0.0
	wave_banner_timer = 2.0
	message = "Wave %d incoming!" % (wave_index + 1)
	message_timer = 2.0

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
	if wave_banner_timer > 0:
		wave_banner_timer -= delta
	if shake > 0:
		shake = max(0.0, shake - delta * 30.0)
	if flash > 0:
		flash = max(0.0, flash - delta * 3.0)
	if screen == Screen.PLAY and not game_over:
		_update_play(delta)
	elif screen == Screen.RESULT:
		result_timer += delta
	queue_redraw()

func _update_play(delta: float) -> void:
	dp = min(dp + dp_rate * delta, 999.0)
	if not wave_active:
		wave_timer -= delta
		if wave_timer <= 0:
			_start_wave()
	else:
		if spawn_queue.size() > 0:
			spawn_timer -= delta
			if spawn_timer <= 0:
				var item = spawn_queue.pop_front()
				_spawn_enemy(item["type"])
				spawn_timer = item["delay"]
		elif enemies.is_empty():
			wave_active = false
			wave_index += 1
			if wave_index >= stage["waves"].size():
				_win()
				return
			wave_timer = 4.0
			message = "Wave cleared! Next in 4s."
			message_timer = 3.0
			dp += 25.0
	_update_enemies(delta)
	_update_units(delta)
	_update_projectiles(delta)
	_update_floaters(delta)

func _update_enemies(delta: float) -> void:
	var i = enemies.size() - 1
	while i >= 0:
		var e = enemies[i]
		e["dist"] += e["speed"] * delta
		if e["flash"] > 0:
			e["flash"] -= delta
		if e["dist"] >= path_length:
			base_hp -= int(e["dmg"])
			total_leaks += 1
			shake = 8.0
			flash = 0.6
			_add_floater(_path_pos(path_length), "-%d" % int(e["dmg"]), COL_DANGER)
			enemies.remove_at(i)
			if base_hp <= 0:
				base_hp = 0
				_lose()
				return
		i -= 1

func _update_units(delta: float) -> void:
	for u in units:
		if u["flash"] > 0:
			u["flash"] -= delta
		u["cooldown"] -= delta
		var def = UNIT_DEFS[u["kind"]]
		if def["range"] <= 0:
			continue
		if u["cooldown"] > 0:
			continue
		var upos = _cell_center(u["cell"])
		var best = null
		var best_dist = 99999.0
		for e in enemies:
			if e["flying"] and u["kind"] == "wall":
				continue
			var epos = _path_pos(e["dist"])
			var d = upos.distance_to(epos)
			if d <= def["range"] * CELL and d < best_dist:
				best = e
				best_dist = d
		if best != null:
			u["cooldown"] = def["rate"]
			var target_pos = _path_pos(best["dist"])
			projectiles.append({
				"from": upos,
				"to": target_pos,
				"target": best,
				"dmg": def["dmg"],
				"life": 0.18,
				"max_life": 0.18,
				"color": def["color"],
			})

func _update_projectiles(delta: float) -> void:
	var i = projectiles.size() - 1
	while i >= 0:
		var p = projectiles[i]
		p["life"] -= delta
		if p["life"] <= 0:
			var target = p["target"]
			if target != null and enemies.has(target):
				target["hp"] -= p["dmg"]
				target["flash"] = 0.15
				if target["hp"] <= 0:
					_kill_enemy(target)
			projectiles.remove_at(i)
		i -= 1

func _kill_enemy(e: Dictionary) -> void:
	var idx = enemies.find(e)
	if idx < 0:
		return
	enemies.remove_at(idx)
	dp += float(e["reward"])
	total_kills += 1
	_add_floater(_path_pos(e["dist"]), "+%d" % int(e["reward"]), COL_GOLD)

func _update_floaters(delta: float) -> void:
	var i = floaters.size() - 1
	while i >= 0:
		var f = floaters[i]
		f["life"] -= delta
		f["pos"] += Vector2(0, -30 * delta)
		if f["life"] <= 0:
			floaters.remove_at(i)
		i -= 1

func _add_floater(pos: Vector2, text: String, color: Color) -> void:
	floaters.append({"pos": pos, "text": text, "color": color, "life": 0.9})

func _win() -> void:
	game_over = true
	victory = true
	screen = Screen.RESULT
	result_timer = 0.0
	if stage_index + 1 > unlocked:
		unlocked = min(stage_index + 2, STAGES.size())

func _lose() -> void:
	game_over = true
	victory = false
	screen = Screen.RESULT
	result_timer = 0.0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseMotion:
		if screen == Screen.PLAY:
			hover_cell = _cell_at(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(kc: int) -> void:
	if screen == Screen.TITLE:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			screen = Screen.STAGE_SELECT
		elif kc == KEY_ESCAPE:
			get_tree().quit()
	elif screen == Screen.STAGE_SELECT:
		if kc == KEY_1:
			start_stage(0)
		elif kc == KEY_2 and unlocked >= 2:
			start_stage(1)
		elif kc == KEY_3 and unlocked >= 3:
			start_stage(2)
		elif kc == KEY_ESCAPE:
			screen = Screen.TITLE
	elif screen == Screen.PLAY:
		if kc == KEY_1:
			selected_unit = "turret"
		elif kc == KEY_2:
			selected_unit = "mortar"
		elif kc == KEY_3:
			selected_unit = "wall"
		elif kc == KEY_ESCAPE:
			screen = Screen.STAGE_SELECT
	elif screen == Screen.RESULT:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			if victory and stage_index + 1 < STAGES.size():
				start_stage(stage_index + 1)
			else:
				start_stage(stage_index)
		elif kc == KEY_ESCAPE:
			screen = Screen.STAGE_SELECT

func _handle_click(pos: Vector2) -> void:
	if screen == Screen.TITLE:
		if Rect2(490, 470, 300, 70).has_point(pos):
			screen = Screen.STAGE_SELECT
		elif Rect2(490, 560, 300, 60).has_point(pos):
			get_tree().quit()
	elif screen == Screen.STAGE_SELECT:
		for i in range(STAGES.size()):
			var r = Rect2(140 + i * 340, 220, 300, 340)
			if r.has_point(pos):
				if i < unlocked:
					start_stage(i)
				else:
					message = "Stage locked. Clear previous stage."
					message_timer = 2.0
		if Rect2(40, 640, 200, 56).has_point(pos):
			screen = Screen.TITLE
	elif screen == Screen.PLAY:
		# unit card clicks
		var cards = _card_rects()
		for k in cards.keys():
			if cards[k].has_point(pos):
				selected_unit = k
				return
		var c = _cell_at(pos)
		if c.x >= 0:
			if not _place_unit(c, selected_unit):
				if not buildable.has(c):
					message = "Cannot build on the path."
				elif not _unit_at(c).is_empty():
					message = "Tile occupied."
				else:
					message = "Not enough DP."
				message_timer = 1.5
	elif screen == Screen.RESULT:
		if Rect2(400, 560, 220, 64).has_point(pos):
			if victory and stage_index + 1 < STAGES.size():
				start_stage(stage_index + 1)
			else:
				start_stage(stage_index)
		elif Rect2(660, 560, 220, 64).has_point(pos):
			screen = Screen.STAGE_SELECT

func _card_rects() -> Dictionary:
	return {
		"turret": Rect2(96, 620, 200, 84),
		"mortar": Rect2(312, 620, 200, 84),
		"wall": Rect2(528, 620, 200, 84),
	}

func _draw() -> void:
	var offset = Vector2.ZERO
	if shake > 0:
		offset = Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake))
	draw_set_transform(offset)
	match screen:
		Screen.TITLE:
			_draw_title()
		Screen.STAGE_SELECT:
			_draw_stage_select()
		Screen.PLAY:
			_draw_play()
		Screen.RESULT:
			_draw_result()
	draw_set_transform(Vector2.ZERO)

func _draw_title() -> void:
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_texture_rect(COMMANDER, Rect2(120, 380, 220, 260), false)
	draw_texture_rect(BASE_CORE, Rect2(940, 380, 200, 200), false)
	# buttons
	_draw_button(Rect2(490, 470, 300, 70), "DEPLOY", true)
	_draw_button(Rect2(490, 560, 300, 60), "QUIT", false)
	var f = font
	draw_string(f, Vector2(0, 690), "ENTER / SPACE to begin   •   ESC to quit", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_DIM)

func _draw_stage_select() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# backdrop stripes
	for i in range(0, 12):
		draw_rect(Rect2(0, i * 60, VIEW_W, 30), Color(0.09, 0.13, 0.22, 0.5))
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, VIEW_W, 200), false)
	draw_rect(Rect2(0, 0, VIEW_W, 200), Color(0.04, 0.07, 0.12, 0.55))
	var f = font
	draw_string(f, Vector2(0, 110), "SELECT OPERATION", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 52, COL_GOLD)
	draw_string(f, Vector2(0, 160), "Choose your battlefield, Commander.", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DIM)
	for i in range(STAGES.size()):
		var s = STAGES[i]
		var r = Rect2(140 + i * 340, 220, 300, 340)
		var locked = i >= unlocked
		_draw_panel(r)
		var accent = COL_BORDER if not locked else COL_STEEL
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 8), accent)
		draw_string(f, Vector2(r.position.x + 20, r.position.y + 60), s["name"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 30, COL_TEXT if not locked else COL_DIM)
		draw_multiline_string(f, Vector2(r.position.x + 20, r.position.y + 110), s["desc"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 20, 4, COL_DIM)
		# difficulty pips
		for d in range(3):
			var col = COL_DANGER if d < s["difficulty"] else COL_STEEL
			draw_circle(Vector2(r.position.x + 30 + d * 30, r.position.y + 220), 10, col)
		draw_string(f, Vector2(r.position.x + 20, r.position.y + 270), "Waves: %d" % s["waves"].size(), HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_DIM)
		draw_string(f, Vector2(r.position.x + 20, r.position.y + 300), "Base HP: %d" % s["base_hp"], HORIZONTAL_ALIGNMENT_LEFT, 200, 22, COL_DIM)
		if locked:
			draw_rect(r, Color(0, 0, 0, 0.55))
			draw_string(f, Vector2(r.position.x, r.position.y + 180), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 36, COL_DANGER)
		else:
			_draw_button(Rect2(r.position.x + 40, r.position.y + 320, r.size.x - 80, 0), "", false)
			draw_string(f, Vector2(r.position.x, r.position.y + 340), "PRESS %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, COL_GOLD)
	_draw_button(Rect2(40, 640, 200, 56), "BACK", false)
	if message_timer > 0:
		draw_string(f, Vector2(0, 620), message, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_DANGER)

func _draw_play() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# battlefield backdrop
	draw_rect(Rect2(0, 0, VIEW_W, 140), COL_PANEL)
	draw_rect(Rect2(0, 140, VIEW_W, 4), COL_BORDER)
	# grid
	for y in range(GRID_H):
		for x in range(GRID_W):
			var c = Vector2i(x, y)
			var r = Rect2(GRID_ORIGIN + Vector2(x, y) * CELL, Vector2(CELL, CELL))
			if _is_path_cell(c):
				draw_rect(r, COL_PATH)
				draw_rect(r.grow(-2), Color(0.28, 0.2, 0.12))
			else:
				draw_rect(r, COL_BUILD)
				draw_rect(r.grow(-2), Color(0.12, 0.22, 0.16))
			draw_rect(r, Color(0.05, 0.08, 0.12), false, 2)
	# path center line
	for i in range(path_points.size() - 1):
		draw_line(path_points[i], path_points[i + 1], Color(0.55, 0.4, 0.22, 0.6), 6)
	# base
	var base_pos = path_points[path_points.size() - 1]
	draw_texture_rect(BASE_CORE, Rect2(base_pos - Vector2(50, 50), Vector2(100, 100)), false)
	# spawn marker
	var spawn_pos = path_points[0]
	draw_circle(spawn_pos, 26, Color(0.6, 0.2, 0.2, 0.7))
	draw_circle(spawn_pos, 14, COL_DANGER)
	# hover
	if hover_cell.x >= 0 and buildable.has(hover_cell):
		var hr = Rect2(GRID_ORIGIN + Vector2(hover_cell) * CELL, Vector2(CELL, CELL))
		var can = _unit_at(hover_cell).is_empty() and dp >= UNIT_DEFS[selected_unit]["cost"]
		draw_rect(hr, Color(0.4, 0.9, 0.5, 0.25) if can else Color(0.9, 0.3, 0.3, 0.25))
		draw_rect(hr, COL_GOOD if can else COL_DANGER, false, 3)
	# units
	for u in units:
		_draw_unit(u)
	# enemies
	for e in enemies:
		_draw_enemy(e)
	# projectiles
	for p in projectiles:
		var f = 1.0 - p["life"] / p["max_life"]
		var pos = p["from"].lerp(p["to"], f)
		draw_circle(pos, 6, p["color"])
		draw_circle(pos, 3, Color.WHITE)
	# floaters
	for fl in floaters:
		var a = clamp(fl["life"] / 0.9, 0.0, 1.0)
		var col = fl["color"]
		col.a = a
		draw_string(font, fl["pos"] + Vector2(-20, 0), fl["text"], HORIZONTAL_ALIGNMENT_LEFT, 60, 22, col)
	# HUD
	_draw_hud()
	# cards
	_draw_cards()
	# message
	if message_timer > 0:
		var mr = Rect2(340, 150, 600, 44)
		draw_rect(mr, Color(0.05, 0.08, 0.12, 0.85))
		draw_rect(mr, COL_BORDER, false, 2)
		draw_string(font, Vector2(mr.position.x, mr.position.y + 30), message, HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 22, COL_GOLD)
	if wave_banner_timer > 0:
		var a = clamp(wave_banner_timer / 2.0, 0.0, 1.0)
		var col = COL_GOLD
		col.a = a
		draw_string(font, Vector2(0, 340), "WAVE %d" % (wave_index + 1), HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, col)
	if flash > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.9, 0.2, 0.2, flash * 0.4))

func _is_path_cell(c: Vector2i) -> bool:
	for pc in path_cells:
		if pc == c:
			return true
	return false

func _draw_unit(u: Dictionary) -> void:
	var pos = _cell_center(u["cell"])
	var def = UNIT_DEFS[u["kind"]]
	var r = Rect2(pos - Vector2(28, 28), Vector2(56, 56))
	if u["kind"] == "turret":
		draw_texture_rect(TURRET, r, false)
	elif u["kind"] == "mortar":
		draw_circle(pos, 26, def["color"])
		draw_circle(pos, 18, Color(0.2, 0.15, 0.1))
		draw_rect(Rect2(pos.x - 6, pos.y - 34, 12, 24), COL_BORDER)
	else:
		draw_rect(r, def["color"])
		draw_rect(r.grow(-6), Color(0.35, 0.42, 0.5))
		draw_rect(Rect2(pos.x - 20, pos.y - 6, 40, 12), COL_BORDER)
	if u["flash"] > 0:
		draw_rect(r, Color(1, 1, 1, 0.5))
	# hp bar
	var hp_ratio = u["hp"] / u["max_hp"]
	draw_rect(Rect2(pos.x - 26, pos.y + 30, 52, 6), Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(pos.x - 26, pos.y + 30, 52 * hp_ratio, 6), COL_GOOD)

func _draw_enemy(e: Dictionary) -> void:
	var pos = _path_pos(e["dist"])
	var def = ENEMY_DEFS[e["kind"]]
	if e["kind"] == "brute":
		draw_texture_rect(BRUTE, Rect2(pos - Vector2(28, 28), Vector2(56, 56)), false)
	elif e["kind"] == "flyer":
		draw_circle(pos, 20, def["color"])
		draw_circle(pos, 12, Color(0.9, 0.85, 1.0))
		draw_line(pos + Vector2(-24, -8), pos + Vector2(-8, 0), def["color"], 4)
		draw_line(pos + Vector2(24, -8), pos + Vector2(8, 0), def["color"], 4)
	else:
		draw_circle(pos, 18, def["color"])
		draw_circle(pos, 10, Color(0.9, 0.7, 0.3))
	if e["flash"] > 0:
		draw_circle(pos, 26, Color(1, 1, 1, 0.6))
	var hp_ratio = e["hp"] / e["max_hp"]
	draw_rect(Rect2(pos.x - 22, pos.y - 32, 44, 5), Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(pos.x - 22, pos.y - 32, 44 * hp_ratio, 5), COL_DANGER)

func _draw_hud() -> void:
	# top bar
	draw_rect(Rect2(0, 0, VIEW_W, 140), COL_PANEL)
	draw_rect(Rect2(0, 136, VIEW_W, 4), COL_BORDER)
	# DP
	draw_string(font, Vector2(40, 50), "DEPLOYMENT POINTS", HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_DIM)
	draw_string(font, Vector2(40, 100), "%d" % int(dp), HORIZONTAL_ALIGNMENT_LEFT, 200, 48, COL_GOLD)
	# base hp
	draw_string(font, Vector2(340, 50), "BASE INTEGRITY", HORIZONTAL_ALIGNMENT_LEFT, 300, 20, COL_DIM)
	var hp_ratio = float(base_hp) / float(base_max_hp)
	var bar = Rect2(340, 66, 300, 30)
	draw_rect(bar, Color(0.1, 0.1, 0.1))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp_ratio, bar.size.y)), COL_DANGER if hp_ratio < 0.4 else COL_GOOD)
	draw_rect(bar, COL_BORDER, false, 2)
	draw_string(font, Vector2(650, 90), "%d / %d" % [base_hp, base_max_hp], HORIZONTAL_ALIGNMENT_LEFT, 120, 24, COL_TEXT)
	# wave
	draw_string(font, Vector2(800, 50), "WAVE", HORIZONTAL_ALIGNMENT_LEFT, 100, 20, COL_DIM)
	draw_string(font, Vector2(800, 100), "%d / %d" % [min(wave_index + 1, stage["waves"].size()), stage["waves"].size()], HORIZONTAL_ALIGNMENT_LEFT, 150, 40, COL_TEXT)
	# stage name
	draw_string(font, Vector2(1000, 50), stage["name"], HORIZONTAL_ALIGNMENT_RIGHT, 240, 22, COL_GOLD)
	draw_string(font, Vector2(1000, 90), "Kills: %d  Leaks: %d" % [total_kills, total_leaks], HORIZONTAL_ALIGNMENT_RIGHT, 240, 20, COL_DIM)
	# next wave timer
	if not wave_active and wave_timer > 0:
		draw_string(font, Vector2(0, 160), "Next wave in %.1fs" % wave_timer, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_GOLD)

func _draw_cards() -> void:
	var cards = _card_rects()
	var keys = ["turret", "mortar", "wall"]
	for i in range(keys.size()):
		var k = keys[i]
		var r = cards[k]
		var def = UNIT_DEFS[k]
		var sel = selected_unit == k
		var affordable = dp >= def["cost"]
		draw_rect(r, COL_PANEL_LIGHT if sel else COL_PANEL)
		draw_rect(r, COL_GOLD if sel else COL_BORDER, false, 4 if sel else 2)
		# icon
		var icon_r = Rect2(r.position + Vector2(10, 10), Vector2(64, 64))
		if k == "turret":
			draw_texture_rect(TURRET, icon_r, false)
		elif k == "mortar":
			draw_circle(icon_r.get_center(), 28, def["color"])
			draw_circle(icon_r.get_center(), 18, Color(0.2, 0.15, 0.1))
		else:
			draw_rect(icon_r, def["color"])
			draw_rect(icon_r.grow(-8), Color(0.35, 0.42, 0.5))
		draw_string(font, Vector2(r.position.x + 84, r.position.y + 32), def["name"], HORIZONTAL_ALIGNMENT_LEFT, 120, 22, COL_TEXT)
		draw_string(font, Vector2(r.position.x + 84, r.position.y + 60), "%d DP" % def["cost"], HORIZONTAL_ALIGNMENT_LEFT, 120, 20, COL_GOLD if affordable else COL_DANGER)
		draw_string(font, Vector2(r.position.x + 10, r.position.y + 78), "[%d]" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, 40, 16, COL_DIM)

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_texture_rect(TITLE_BANNER, Rect2(0, 0, VIEW_W, VIEW_H), false)
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(0.04, 0.07, 0.12, 0.7))
	var panel = Rect2(340, 140, 600, 460)
	_draw_panel(panel)
	var title = "VICTORY" if victory else "DEFEAT"
	var col = COL_GOLD if victory else COL_DANGER
	draw_string(font, Vector2(panel.position.x, panel.position.y + 90), title, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 64, col)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 150), stage["name"], HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 28, COL_TEXT)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 220), "Kills: %d" % total_kills, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, COL_DIM)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 260), "Leaks: %d" % total_leaks, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, COL_DIM)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 300), "Base: %d / %d" % [base_hp, base_max_hp], HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 26, COL_DIM)
	if victory:
		draw_texture_rect(BASE_CORE, Rect2(panel.position.x + 250, panel.position.y + 320, 100, 100), false)
	_draw_button(Rect2(400, 560, 220, 64), "RETRY" if not victory else "NEXT", true)
	_draw_button(Rect2(660, 560, 220, 64), "STAGES", false)

func _draw_panel(r: Rect2) -> void:
	draw_rect(r, COL_PANEL)
	draw_rect(r, COL_BORDER, false, 3)
	draw_rect(Rect2(r.position.x + 6, r.position.y + 6, r.size.x - 12, r.size.y - 12), Color(0.1, 0.15, 0.24), false, 1)

func _draw_button(r: Rect2, label: String, active: bool) -> void:
	var col = COL_BORDER if active else COL_STEEL
	draw_rect(r, COL_PANEL_LIGHT if active else COL_PANEL)
	draw_rect(r, col, false, 3)
	if label != "":
		draw_string(font, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 10), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, COL_GOLD if active else COL_DIM)