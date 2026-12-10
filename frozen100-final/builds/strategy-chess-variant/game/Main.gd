extends Node2D

const BOARD_FRAME = preload("res://assets/authored/board_frame.svg")
const KNIGHT_HERO = preload("res://assets/authored/knight_hero.svg")
const EMBER_KING = preload("res://assets/authored/ember_king.svg")
const RUNE_BANNER = preload("res://assets/authored/rune_banner.svg")
const TERRAIN_TILES = preload("res://assets/authored/terrain_tiles.svg")

const BOARD_ORIGIN = Vector2(190, 90)
const CELL = 84
const BOARD_N = 8

const PAL_BG = Color(0.07, 0.08, 0.12)
const PAL_PANEL = Color(0.13, 0.15, 0.22)
const PAL_PANEL_HI = Color(0.20, 0.24, 0.34)
const PAL_GOLD = Color(0.95, 0.82, 0.48)
const PAL_GOLD_DK = Color(0.62, 0.48, 0.20)
const PAL_LIGHT = Color(0.86, 0.82, 0.72)
const PAL_DARK = Color(0.30, 0.32, 0.42)
const PAL_HEAL = Color(0.35, 0.85, 0.60)
const PAL_HURT = Color(0.90, 0.35, 0.30)
const PAL_WALL = Color(0.55, 0.55, 0.62)
const PAL_TEXT = Color(0.94, 0.92, 0.86)
const PAL_DIM = Color(0.62, 0.64, 0.72)
const PAL_BLUE = Color(0.35, 0.62, 0.95)
const PAL_RED = Color(0.92, 0.42, 0.32)
const PAL_SEL = Color(0.95, 0.82, 0.48, 0.55)
const PAL_MOVE = Color(0.55, 0.85, 0.95, 0.55)
const PAL_ATK = Color(0.95, 0.45, 0.40, 0.65)

enum Screen { TITLE, MAP, PLAY, RESULT }

var screen: int = Screen.TITLE
var t: float = 0.0
var font: Font

# Campaign
var unlocked_level: int = 0
var current_level: int = 0
var levels: Array = []

# Board state
var board: Array = []  # 8x8 of dict or null
var turn: int = 1  # 1 = player, 2 = enemy
var selected: Vector2i = Vector2i(-1, -1)
var legal_moves: Array = []
var ability_mode: bool = false
var ability_targets: Array = []
var message: String = ""
var message_timer: float = 0.0
var game_over: bool = false
var victory: bool = false
var ai_timer: float = 0.0
var ai_pending: bool = false
var hover_cell: Vector2i = Vector2i(-1, -1)
var last_ability_used: String = ""
var flash_cells: Array = []  # [{pos, color, timer}]

# Buttons
var btn_retry = Rect2(0, 0, 0, 0)
var btn_next = Rect2(0, 0, 0, 0)
var btn_map = Rect2(0, 0, 0, 0)
var btn_ability = Rect2(0, 0, 0, 0)
var btn_endturn = Rect2(0, 0, 0, 0)
var btn_start = Rect2(0, 0, 0, 0)
var level_buttons: Array = []

func _ready() -> void:
	font = ThemeDB.fallback_font
	_build_levels()
	var args = OS.get_cmdline_user_args()
	var scenario = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	if scenario == "level1":
		unlocked_level = 0
		_start_level(0)
	elif scenario == "level2":
		unlocked_level = 1
		_start_level(1)
	elif scenario == "level3":
		unlocked_level = 2
		_start_level(2)
	elif scenario == "map":
		screen = Screen.MAP
	elif scenario == "victory":
		unlocked_level = 1
		_start_level(0)
		_force_victory()
	elif scenario == "defeat":
		_start_level(0)
		_force_defeat()
	else:
		screen = Screen.TITLE

func _force_victory() -> void:
	game_over = true
	victory = true
	screen = Screen.RESULT

func _force_defeat() -> void:
	game_over = true
	victory = false
	screen = Screen.RESULT

func _build_levels() -> void:
	levels = [
		{
			"name": "The Broken Gate",
			"subtitle": "Learn the Knight's Charge",
			"terrain": {Vector2i(3, 3): "heal", Vector2i(4, 4): "wall"},
			"player": [
				{"type": "king", "pos": Vector2i(4, 7)},
				{"type": "knight", "pos": Vector2i(2, 6)},
				{"type": "rook", "pos": Vector2i(0, 7)},
			],
			"enemy": [
				{"type": "king", "pos": Vector2i(4, 0)},
				{"type": "pawn", "pos": Vector2i(3, 1)},
				{"type": "pawn", "pos": Vector2i(5, 1)},
			],
		},
		{
			"name": "Fountain of Embers",
			"subtitle": "The Bishop teleports. The fountain heals.",
			"terrain": {Vector2i(3, 3): "heal", Vector2i(4, 4): "heal", Vector2i(2, 5): "hurt", Vector2i(5, 2): "hurt"},
			"player": [
				{"type": "king", "pos": Vector2i(4, 7)},
				{"type": "bishop", "pos": Vector2i(2, 7)},
				{"type": "knight", "pos": Vector2i(5, 6)},
				{"type": "rook", "pos": Vector2i(0, 7)},
			],
			"enemy": [
				{"type": "king", "pos": Vector2i(4, 0)},
				{"type": "bishop", "pos": Vector2i(3, 1)},
				{"type": "knight", "pos": Vector2i(5, 1)},
				{"type": "pawn", "pos": Vector2i(2, 2)},
			],
		},
		{
			"name": "The Ember Court",
			"subtitle": "Final siege. Break the Ember King.",
			"terrain": {Vector2i(3, 3): "heal", Vector2i(4, 4): "heal", Vector2i(2, 2): "hurt", Vector2i(5, 5): "hurt", Vector2i(3, 4): "wall", Vector2i(4, 3): "wall"},
			"player": [
				{"type": "king", "pos": Vector2i(4, 7)},
				{"type": "queen", "pos": Vector2i(3, 7)},
				{"type": "bishop", "pos": Vector2i(2, 7)},
				{"type": "knight", "pos": Vector2i(5, 6)},
				{"type": "rook", "pos": Vector2i(0, 7)},
			],
			"enemy": [
				{"type": "king", "pos": Vector2i(4, 0)},
				{"type": "queen", "pos": Vector2i(3, 0)},
				{"type": "bishop", "pos": Vector2i(5, 1)},
				{"type": "knight", "pos": Vector2i(2, 1)},
				{"type": "rook", "pos": Vector2i(0, 0)},
			],
		},
	]

func _start_level(idx: int) -> void:
	current_level = idx
	screen = Screen.PLAY
	game_over = false
	victory = false
	turn = 1
	selected = Vector2i(-1, -1)
	legal_moves = []
	ability_mode = false
	ability_targets = []
	message = ""
	message_timer = 0.0
	ai_pending = false
	ai_timer = 0.0
	flash_cells = []
	board = []
	for y in range(BOARD_N):
		var row = []
		for x in range(BOARD_N):
			row.append(null)
		board.append(row)
	var lv = levels[idx]
	for p in lv["player"]:
		board[p["pos"].y][p["pos"].x] = _make_piece(p["type"], 1, p["pos"])
	for p in lv["enemy"]:
		board[p["pos"].y][p["pos"].x] = _make_piece(p["type"], 2, p["pos"])

func _make_piece(type: String, side: int, pos: Vector2i) -> Dictionary:
	var cd = 0
	var maxcd = 3
	match type:
		"knight": maxcd = 3
		"bishop": maxcd = 4
		"rook": maxcd = 3
		"queen": maxcd = 4
		"king": maxcd = 5
		"pawn": maxcd = 3
	return {"type": type, "side": side, "pos": pos, "cd": cd, "maxcd": maxcd, "hp": 2}

func _terrain_at(pos: Vector2i) -> String:
	if current_level < 0 or current_level >= levels.size():
		return ""
	var terr = levels[current_level]["terrain"]
	if terr.has(pos):
		return terr[pos]
	return ""

func _cell_rect(pos: Vector2i) -> Rect2:
	return Rect2(BOARD_ORIGIN + Vector2(pos.x * CELL, pos.y * CELL), Vector2(CELL, CELL))

func _cell_center(pos: Vector2i) -> Vector2:
	return BOARD_ORIGIN + Vector2(pos.x * CELL + CELL * 0.5, pos.y * CELL + CELL * 0.5)

func _pos_from_mouse(m: Vector2) -> Vector2i:
	var rel = m - BOARD_ORIGIN
	if rel.x < 0 or rel.y < 0:
		return Vector2i(-1, -1)
	var cx = int(rel.x / CELL)
	var cy = int(rel.y / CELL)
	if cx < 0 or cx >= BOARD_N or cy < 0 or cy >= BOARD_N:
		return Vector2i(-1, -1)
	return Vector2i(cx, cy)

func _piece_at(pos: Vector2i) -> Dictionary:
	if pos.x < 0 or pos.x >= BOARD_N or pos.y < 0 or pos.y >= BOARD_N:
		return {}
	var p = board[pos.y][pos.x]
	if p == null:
		return {}
	return p

func _set_piece(pos: Vector2i, p) -> void:
	board[pos.y][pos.x] = p

func _process(delta: float) -> void:
	t += delta
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0:
			message = ""
	for f in flash_cells:
		f["timer"] -= delta
	flash_cells = flash_cells.filter(func(f): return f["timer"] > 0)
	if screen == Screen.PLAY and not game_over and turn == 2:
		ai_timer -= delta
		if ai_timer <= 0 and not ai_pending:
			ai_pending = true
			_ai_turn()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_cell = _pos_from_mouse(event.position)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)

func _handle_key(event: InputEventKey) -> void:
	if event.keycode == KEY_ESCAPE:
		if screen == Screen.PLAY:
			screen = Screen.MAP
		elif screen == Screen.MAP:
			screen = Screen.TITLE
		elif screen == Screen.RESULT:
			screen = Screen.MAP
		return
	if screen == Screen.TITLE and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
		screen = Screen.MAP
		return
	if screen == Screen.PLAY and not game_over:
		if event.keycode == KEY_SPACE:
			_end_turn()
		elif event.keycode == KEY_1:
			_toggle_ability()
		elif event.keycode == KEY_ESCAPE:
			selected = Vector2i(-1, -1)
			legal_moves = []
			ability_mode = false
			ability_targets = []

func _handle_click(m: Vector2) -> void:
	if screen == Screen.TITLE:
		if btn_start.has_point(m):
			screen = Screen.MAP
		return
	if screen == Screen.MAP:
		for i in range(level_buttons.size()):
			if level_buttons[i].has_point(m) and i <= unlocked_level:
				_start_level(i)
				return
		return
	if screen == Screen.RESULT:
		if btn_retry.has_point(m):
			_start_level(current_level)
		elif btn_next.has_point(m) and victory and current_level + 1 < levels.size():
			unlocked_level = max(unlocked_level, current_level + 1)
			_start_level(current_level + 1)
		elif btn_map.has_point(m):
			screen = Screen.MAP
		return
	if screen == Screen.PLAY and not game_over:
		if btn_ability.has_point(m):
			_toggle_ability()
			return
		if btn_endturn.has_point(m):
			_end_turn()
			return
		var pos = _pos_from_mouse(m)
		if pos.x < 0:
			return
		_click_cell(pos)

func _click_cell(pos: Vector2i) -> void:
	if turn != 1:
		return
	if ability_mode:
		if pos in ability_targets:
			_use_ability(pos)
		else:
			ability_mode = false
			ability_targets = []
		return
	var p = _piece_at(pos)
	if p.size() > 0 and p["side"] == 1:
		selected = pos
		legal_moves = _compute_moves(p)
		return
	if selected.x >= 0 and pos in legal_moves:
		_do_move(selected, pos)
		return
	selected = Vector2i(-1, -1)
	legal_moves = []

func _compute_moves(p: Dictionary) -> Array:
	var moves = []
	var pos = p["pos"]
	var side = p["side"]
	var type = p["type"]
	var dirs = []
	match type:
		"pawn":
			var fwd = -1 if side == 1 else 1
			dirs = [Vector2i(0, fwd)]
		"knight":
			dirs = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]
		"king":
			dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
		"rook":
			dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		"bishop":
			dirs = [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
		"queen":
			dirs = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	if type == "knight" or type == "king" or type == "pawn":
		for d in dirs:
			var np = pos + d
			if np.x < 0 or np.x >= BOARD_N or np.y < 0 or np.y >= BOARD_N:
				continue
			if _terrain_at(np) == "wall":
				continue
			var tp = _piece_at(np)
			if tp.size() > 0 and tp["side"] == side:
				continue
			moves.append(np)
	else:
		for d in dirs:
			var np = pos + d
			while np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
				if _terrain_at(np) == "wall":
					break
				var tp = _piece_at(np)
				if tp.size() > 0:
					if tp["side"] != side:
						moves.append(np)
					break
				moves.append(np)
				np += d
	return moves

func _do_move(from: Vector2i, to: Vector2i) -> void:
	var p = _piece_at(from)
	if p.size() == 0:
		return
	var target = _piece_at(to)
	_set_piece(from, null)
	p["pos"] = to
	_set_piece(to, p)
	selected = Vector2i(-1, -1)
	legal_moves = []
	ability_mode = false
	ability_targets = []
	if target.size() > 0:
		_flash(to, PAL_ATK)
		if target["type"] == "king":
			game_over = true
			victory = target["side"] == 2
			screen = Screen.RESULT
			if victory:
				unlocked_level = max(unlocked_level, current_level + 1)
			return
		message = "%s captured!" % target["type"].capitalize()
		message_timer = 1.5
	_apply_terrain(p)
	_end_turn()

func _apply_terrain(p: Dictionary) -> void:
	var terr = _terrain_at(p["pos"])
	if terr == "heal":
		p["hp"] = min(p["hp"] + 1, 3)
		_flash(p["pos"], PAL_HEAL)
		message = "Fountain heals %s" % p["type"].capitalize()
		message_timer = 1.2
	elif terr == "hurt":
		p["hp"] -= 1
		_flash(p["pos"], PAL_HURT)
		message = "Ember burns %s" % p["type"].capitalize()
		message_timer = 1.2
		if p["hp"] <= 0:
			_set_piece(p["pos"], null)
			if p["type"] == "king":
				game_over = true
				victory = p["side"] == 2
				screen = Screen.RESULT

func _flash(pos: Vector2i, color: Color) -> void:
	flash_cells.append({"pos": pos, "color": color, "timer": 0.6})

func _toggle_ability() -> void:
	if turn != 1 or game_over:
		return
	if selected.x < 0:
		message = "Select a piece first"
		message_timer = 1.2
		return
	var p = _piece_at(selected)
	if p.size() == 0:
		return
	if p["cd"] > 0:
		message = "Ability on cooldown (%d)" % p["cd"]
		message_timer = 1.2
		return
	ability_mode = not ability_mode
	if ability_mode:
		ability_targets = _compute_ability_targets(p)
		if ability_targets.size() == 0:
			ability_mode = false
			message = "No valid targets"
			message_timer = 1.2
	else:
		ability_targets = []

func _compute_ability_targets(p: Dictionary) -> Array:
	var targets = []
	var pos = p["pos"]
	var type = p["type"]
	match type:
		"knight":
			for d in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, -1), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(-1, 2)]:
				var np = pos + d
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					if _terrain_at(np) != "wall":
						targets.append(np)
		"bishop":
			for d in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var np = pos + d * 2
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					if _terrain_at(np) != "wall":
						targets.append(np)
		"rook":
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var np = pos + d * 2
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					if _terrain_at(np) != "wall":
						targets.append(np)
		"queen":
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var np = pos + d * 2
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					if _terrain_at(np) != "wall":
						targets.append(np)
		"king":
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var np = pos + d * 2
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					if _terrain_at(np) != "wall":
						targets.append(np)
		"pawn":
			var fwd = -2 if p["side"] == 1 else 2
			var np = pos + Vector2i(0, fwd)
			if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
				if _terrain_at(np) != "wall":
					targets.append(np)
	return targets

func _use_ability(target: Vector2i) -> void:
	var p = _piece_at(selected)
	if p.size() == 0:
		return
	var type = p["type"]
	ability_mode = false
	ability_targets = []
	last_ability_used = type
	match type:
		"knight":
			# Charge: move to target, capture if enemy
			var tp = _piece_at(target)
			_set_piece(selected, null)
			p["pos"] = target
			_set_piece(target, p)
			if tp.size() > 0:
				_flash(target, PAL_ATK)
				if tp["type"] == "king":
					game_over = true
					victory = tp["side"] == 2
					screen = Screen.RESULT
					if victory:
						unlocked_level = max(unlocked_level, current_level + 1)
					return
			message = "Knight charges!"
		"bishop":
			# Teleport
			var tp = _piece_at(target)
			if tp.size() > 0 and tp["side"] == 1:
				message = "Cannot teleport onto ally"
				message_timer = 1.2
				return
			_set_piece(selected, null)
			p["pos"] = target
			_set_piece(target, p)
			if tp.size() > 0:
				_flash(target, PAL_ATK)
				if tp["type"] == "king":
					game_over = true
					victory = tp["side"] == 2
					screen = Screen.RESULT
					if victory:
						unlocked_level = max(unlocked_level, current_level + 1)
					return
			message = "Bishop teleports!"
		"rook":
			# Shield: heal self
			p["hp"] = min(p["hp"] + 2, 4)
			_flash(selected, PAL_HEAL)
			message = "Rook shields!"
		"queen":
			# Area attack: damage all adjacent enemies
			var hit = false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
				var np = selected + d
				if np.x >= 0 and np.x < BOARD_N and np.y >= 0 and np.y < BOARD_N:
					var tp = _piece_at(np)
					if tp.size() > 0 and tp["side"] == 2:
						_flash(np, PAL_ATK)
						tp["hp"] -= 1
						hit = true
						if tp["hp"] <= 0:
							_set_piece(np, null)
							if tp["type"] == "king":
								game_over = true
								victory = true
								screen = Screen.RESULT
								unlocked_level = max(unlocked_level, current_level + 1)
								return
			message = "Queen's nova!" if hit else "Queen channels..."
		"king":
			# Rally: heal all allies
			for y in range(BOARD_N):
				for x in range(BOARD_N):
					var tp = board[y][x]
					if tp != null and tp["side"] == 1:
						tp["hp"] = min(tp["hp"] + 1, 4)
						_flash(Vector2i(x, y), PAL_HEAL)
			message = "King rallies the court!"
		"pawn":
			# Dash
			var tp = _piece_at(target)
			if tp.size() > 0 and tp["side"] == 1:
				return
			_set_piece(selected, null)
			p["pos"] = target
			_set_piece(target, p)
			if tp.size() > 0:
				_flash(target, PAL_ATK)
				if tp["type"] == "king":
					game_over = true
					victory = tp["side"] == 2
					screen = Screen.RESULT
					if victory:
						unlocked_level = max(unlocked_level, current_level + 1)
					return
			message = "Pawn dashes!"
	p["cd"] = p["maxcd"]
	message_timer = 1.5
	selected = Vector2i(-1, -1)
	legal_moves = []
	_apply_terrain(p)
	_end_turn()

func _end_turn() -> void:
	selected = Vector2i(-1, -1)
	legal_moves = []
	ability_mode = false
	ability_targets = []
	# Tick cooldowns for the side that just acted
	for y in range(BOARD_N):
		for x in range(BOARD_N):
			var p = board[y][x]
			if p != null and p["side"] == turn:
				if p["cd"] > 0:
					p["cd"] -= 1
	turn = 2 if turn == 1 else 1
	if turn == 2:
		ai_timer = 0.6
		ai_pending = false

func _ai_turn() -> void:
	if game_over:
		return
	# Find all enemy pieces
	var pieces = []
	for y in range(BOARD_N):
		for x in range(BOARD_N):
			var p = board[y][x]
			if p != null and p["side"] == 2:
				pieces.append(p)
	if pieces.size() == 0:
		return
	# Try to capture player king first
	for p in pieces:
		var moves = _compute_moves(p)
		for m in moves:
			var tp = _piece_at(m)
			if tp.size() > 0 and tp["type"] == "king" and tp["side"] == 1:
				_ai_move(p, m)
				return
	# Try to capture any player piece
	for p in pieces:
		var moves = _compute_moves(p)
		for m in moves:
			var tp = _piece_at(m)
			if tp.size() > 0 and tp["side"] == 1:
				_ai_move(p, m)
				return
	# Try ability if available
	for p in pieces:
		if p["cd"] == 0 and p["type"] == "knight":
			var targets = _compute_ability_targets(p)
			for tg in targets:
				var tp = _piece_at(tg)
				if tp.size() > 0 and tp["side"] == 1:
					_ai_ability(p, tg)
					return
	# Otherwise move toward player king
	var king_pos = Vector2i(4, 7)
	for y in range(BOARD_N):
		for x in range(BOARD_N):
			var p = board[y][x]
			if p != null and p["type"] == "king" and p["side"] == 1:
				king_pos = Vector2i(x, y)
	var best_piece = null
	var best_move = Vector2i(-1, -1)
	var best_dist = 999
	for p in pieces:
		var moves = _compute_moves(p)
		for m in moves:
			var d = abs(m.x - king_pos.x) + abs(m.y - king_pos.y)
			if d < best_dist:
				best_dist = d
				best_piece = p
				best_move = m
	if best_piece != null and best_move.x >= 0:
		_ai_move(best_piece, best_move)
	else:
		_end_turn()

func _ai_move(p: Dictionary, to: Vector2i) -> void:
	var from = p["pos"]
	var target = _piece_at(to)
	_set_piece(from, null)
	p["pos"] = to
	_set_piece(to, p)
	if target.size() > 0:
		_flash(to, PAL_ATK)
		if target["type"] == "king":
			game_over = true
			victory = false
			screen = Screen.RESULT
			return
	_apply_terrain(p)
	_end_turn()

func _ai_ability(p: Dictionary, target: Vector2i) -> void:
	var from = p["pos"]
	var tp = _piece_at(target)
	_set_piece(from, null)
	p["pos"] = target
	_set_piece(target, p)
	if tp.size() > 0:
		_flash(target, PAL_ATK)
		if tp["type"] == "king":
			game_over = true
			victory = false
			screen = Screen.RESULT
			return
	p["cd"] = p["maxcd"]
	_apply_terrain(p)
	_end_turn()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	match screen:
		Screen.TITLE:
			_draw_title()
		Screen.MAP:
			_draw_map()
		Screen.PLAY:
			_draw_play()
		Screen.RESULT:
			_draw_result()

func _draw_title() -> void:
	# Background banner
	draw_texture_rect(RUNE_BANNER, Rect2(320, 60, 640, 160), false)
	# Title text
	draw_string(font, Vector2(0, 300), "RUNECHESS", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72, PAL_GOLD)
	draw_string(font, Vector2(0, 360), "Siege of the Ember Court", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, PAL_TEXT)
	# Hero pieces
	draw_texture_rect(KNIGHT_HERO, Rect2(380, 400, 160, 192), false)
	draw_texture_rect(EMBER_KING, Rect2(740, 400, 160, 192), false)
	# VS
	draw_string(font, Vector2(0, 510), "VS", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, PAL_GOLD)
	# Start button
	btn_start = Rect2(490, 610, 300, 70)
	_draw_button(btn_start, "ENTER THE CAMPAIGN", true)
	draw_string(font, Vector2(0, 700), "Press ENTER or click to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, PAL_DIM)

func _draw_map() -> void:
	draw_texture_rect(RUNE_BANNER, Rect2(320, 30, 640, 120), false)
	draw_string(font, Vector2(0, 130), "CAMPAIGN MAP", HORIZONTAL_ALIGNMENT_CENTER, 1280, 40, PAL_GOLD)
	level_buttons = []
	for i in range(levels.size()):
		var lv = levels[i]
		var y = 200 + i * 150
		var rect = Rect2(240, y, 800, 120)
		level_buttons.append(rect)
		var unlocked = i <= unlocked_level
		var bg = PAL_PANEL_HI if unlocked else PAL_PANEL
		draw_rect(rect, bg)
		draw_rect(rect, PAL_GOLD if unlocked else PAL_DIM, false, 3)
		# Level number badge
		draw_circle(Vector2(rect.position.x + 60, rect.position.y + 60), 36, PAL_GOLD if unlocked else PAL_DIM)
		draw_string(font, Vector2(rect.position.x + 40, rect.position.y + 72), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 40, 36, PAL_BG)
		# Name
		draw_string(font, Vector2(rect.position.x + 120, rect.position.y + 50), lv["name"], HORIZONTAL_ALIGNMENT_LEFT, 600, 32, PAL_TEXT if unlocked else PAL_DIM)
		draw_string(font, Vector2(rect.position.x + 120, rect.position.y + 90), lv["subtitle"], HORIZONTAL_ALIGNMENT_LEFT, 600, 22, PAL_DIM)
		if not unlocked:
			draw_string(font, Vector2(rect.position.x + 700, rect.position.y + 70), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, 100, 24, PAL_DIM)
	draw_string(font, Vector2(0, 700), "Click a level to begin  •  ESC to return", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, PAL_DIM)

func _draw_play() -> void:
	# Board frame
	draw_texture_rect(BOARD_FRAME, Rect2(BOARD_ORIGIN - Vector2(20, 20), Vector2(CELL * BOARD_N + 40, CELL * BOARD_N + 40)), false)
	# Cells
	for y in range(BOARD_N):
		for x in range(BOARD_N):
			var pos = Vector2i(x, y)
			var rect = _cell_rect(pos)
			var base = PAL_LIGHT if (x + y) % 2 == 0 else PAL_DARK
			draw_rect(rect, base)
			var terr = _terrain_at(pos)
			if terr == "heal":
				draw_rect(rect, Color(PAL_HEAL.r, PAL_HEAL.g, PAL_HEAL.b, 0.45))
				draw_circle(rect.get_center(), 18, PAL_HEAL)
			elif terr == "hurt":
				draw_rect(rect, Color(PAL_HURT.r, PAL_HURT.g, PAL_HURT.b, 0.45))
				draw_line(rect.position + Vector2(20, 20), rect.position + Vector2(CELL - 20, CELL - 20), PAL_HURT, 6)
				draw_line(rect.position + Vector2(CELL - 20, 20), rect.position + Vector2(20, CELL - 20), PAL_HURT, 6)
			elif terr == "wall":
				draw_rect(rect, PAL_WALL)
				draw_line(rect.position + Vector2(10, 30), rect.position + Vector2(CELL - 10, 30), PAL_BG, 4)
				draw_line(rect.position + Vector2(10, 54), rect.position + Vector2(CELL - 10, 54), PAL_BG, 4)
	# Highlights
	if selected.x >= 0:
		draw_rect(_cell_rect(selected), PAL_SEL, false, 5)
	for m in legal_moves:
		draw_circle(_cell_center(m), 14, PAL_MOVE)
	for m in ability_targets:
		draw_rect(_cell_rect(m), PAL_ATK, false, 5)
		draw_circle(_cell_center(m), 10, PAL_ATK)
	# Hover
	if hover_cell.x >= 0 and hover_cell != selected:
		draw_rect(_cell_rect(hover_cell), Color(1, 1, 1, 0.15), false, 3)
	# Pieces
	for y in range(BOARD_N):
		for x in range(BOARD_N):
			var p = board[y][x]
			if p == null:
				continue
			_draw_piece(p, Vector2i(x, y))
	# Flash effects
	for f in flash_cells:
		var c = f["color"]
		var a = clamp(f["timer"] / 0.6, 0.0, 1.0)
		draw_rect(_cell_rect(f["pos"]), Color(c.r, c.g, c.b, a * 0.6))
	# Side panel
	_draw_side_panel()
	# Message
	if message != "":
		draw_rect(Rect2(190, 780, 672, 50), PAL_PANEL)
		draw_rect(Rect2(190, 780, 672, 50), PAL_GOLD, false, 2)
		draw_string(font, Vector2(200, 815), message, HORIZONTAL_ALIGNMENT_CENTER, 652, 26, PAL_GOLD)

func _draw_piece(p: Dictionary, pos: Vector2i) -> void:
	var c = _cell_center(pos)
	var side = p["side"]
	var type = p["type"]
	var col = PAL_BLUE if side == 1 else PAL_RED
	# Base
	draw_circle(c, 32, Color(0, 0, 0, 0.35))
	draw_circle(c, 30, col)
	draw_circle(c, 30, PAL_GOLD if side == 1 else Color(0.4, 0.1, 0.1), false, 3)
	# Icon
	var icon = ""
	match type:
		"king": icon = "K"
		"queen": icon = "Q"
		"rook": icon = "R"
		"bishop": icon = "B"
		"knight": icon = "N"
		"pawn": icon = "P"
	draw_string(font, c + Vector2(-20, 12), icon, HORIZONTAL_ALIGNMENT_CENTER, 40, 32, PAL_TEXT)
	# HP pips
	for i in range(p["hp"]):
		draw_circle(c + Vector2(-18 + i * 12, 26), 4, PAL_HEAL)
	# Cooldown
	if p["cd"] > 0:
		draw_circle(c + Vector2(22, -22), 12, PAL_BG)
		draw_string(font, c + Vector2(14, -14), str(p["cd"]), HORIZONTAL_ALIGNMENT_CENTER, 16, 18, PAL_GOLD)

func _draw_side_panel() -> void:
	var px = 900
	draw_rect(Rect2(px, 90, 360, 690), PAL_PANEL)
	draw_rect(Rect2(px, 90, 360, 690), PAL_GOLD, false, 3)
	# Turn indicator
	var turn_text = "YOUR TURN" if turn == 1 else "ENEMY TURN"
	var turn_col = PAL_BLUE if turn == 1 else PAL_RED
	draw_rect(Rect2(px + 20, 110, 320, 60), turn_col)
	draw_string(font, Vector2(px + 20, 152), turn_text, HORIZONTAL_ALIGNMENT_CENTER, 320, 32, PAL_TEXT)
	# Selected piece info
	var y = 200
	if selected.x >= 0:
		var p = _piece_at(selected)
		if p.size() > 0:
			draw_string(font, Vector2(px + 20, y), p["type"].capitalize(), HORIZONTAL_ALIGNMENT_LEFT, 320, 30, PAL_GOLD)
			y += 40
			draw_string(font, Vector2(px + 20, y), "HP: %d / 4" % p["hp"], HORIZONTAL_ALIGNMENT_LEFT, 320, 24, PAL_TEXT)
			y += 34
			draw_string(font, Vector2(px + 20, y), "Ability CD: %d / %d" % [p["cd"], p["maxcd"]], HORIZONTAL_ALIGNMENT_LEFT, 320, 24, PAL_TEXT)
			y += 40
			# Ability button
			btn_ability = Rect2(px + 20, y, 320, 60)
			var ready = p["cd"] == 0
			_draw_button(btn_ability, "ABILITY [1]", ready)
			y += 70
			draw_string(font, Vector2(px + 20, y), _ability_desc(p["type"]), HORIZONTAL_ALIGNMENT_LEFT, 320, 20, PAL_DIM)
			y += 40
	else:
		draw_string(font, Vector2(px + 20, y), "Select a piece", HORIZONTAL_ALIGNMENT_LEFT, 320, 26, PAL_DIM)
		y += 50
	# End turn button
	btn_endturn = Rect2(px + 20, 620, 320, 60)
	_draw_button(btn_endturn, "END TURN [SPACE]", turn == 1)
	# Terrain legend
	draw_string(font, Vector2(px + 20, 720), "Terrain:", HORIZONTAL_ALIGNMENT_LEFT, 320, 22, PAL_DIM)
	draw_circle(Vector2(px + 40, 745), 10, PAL_HEAL)
	draw_string(font, Vector2(px + 60, 752), "Heal", HORIZONTAL_ALIGNMENT_LEFT, 80, 20, PAL_TEXT)
	draw_circle(Vector2(px + 140, 745), 10, PAL_HURT)
	draw_string(font, Vector2(px + 160, 752), "Hurt", HORIZONTAL_ALIGNMENT_LEFT, 80, 20, PAL_TEXT)
	draw_circle(Vector2(px + 240, 745), 10, PAL_WALL)
	draw_string(font, Vector2(px + 260, 752), "Wall", HORIZONTAL_ALIGNMENT_LEFT, 80, 20, PAL_TEXT)

func _ability_desc(type: String) -> String:
	match type:
		"knight": return "Charge: leap to any knight-move tile"
		"bishop": return "Teleport: blink 2 tiles diagonally"
		"rook": return "Shield: heal 2 HP"
		"queen": return "Nova: damage all adjacent enemies"
		"king": return "Rally: heal all allies 1 HP"
		"pawn": return "Dash: advance 2 tiles"
	return ""

func _draw_button(rect: Rect2, label: String, active: bool) -> void:
	var bg = PAL_PANEL_HI if active else PAL_PANEL
	draw_rect(rect, bg)
	draw_rect(rect, PAL_GOLD if active else PAL_DIM, false, 3)
	var col = PAL_TEXT if active else PAL_DIM
	draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + 10), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 26, col)

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	var title = "VICTORY" if victory else "DEFEAT"
	var col = PAL_GOLD if victory else PAL_RED
	draw_string(font, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, col)
	var sub = ""
	if victory:
		sub = "The Ember Court falls. The realm is safe."
	else:
		sub = "Your king has fallen. The embers spread."
	draw_string(font, Vector2(0, 280), sub, HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, PAL_TEXT)
	# Hero art
	if victory:
		draw_texture_rect(KNIGHT_HERO, Rect2(560, 320, 160, 192), false)
	else:
		draw_texture_rect(EMBER_KING, Rect2(560, 320, 160, 192), false)
	# Buttons
	btn_retry = Rect2(340, 560, 260, 70)
	_draw_button(btn_retry, "RETRY", true)
	if victory and current_level + 1 < levels.size():
		btn_next = Rect2(680, 560, 260, 70)
		_draw_button(btn_next, "NEXT LEVEL", true)
	else:
		btn_next = Rect2(0, 0, 0, 0)
	btn_map = Rect2(510, 650, 260, 50)
	_draw_button(btn_map, "CAMPAIGN MAP", true)
