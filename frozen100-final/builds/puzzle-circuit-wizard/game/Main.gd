extends Node2D

const FONT_SIZE_TITLE = 64
const FONT_SIZE_H1 = 40
const FONT_SIZE_H2 = 28
const FONT_SIZE_BODY = 22
const FONT_SIZE_SMALL = 18

const COL_BG = Color("#0b1a2b")
const COL_BG2 = Color("#132a44")
const COL_PANEL = Color("#16283f")
const COL_PANEL_LIGHT = Color("#1d3a5c")
const COL_ACCENT = Color("#3ff0c8")
const COL_ACCENT2 = Color("#2a8cff")
const COL_ORANGE = Color("#ffb347")
const COL_PINK = Color("#ff6b9d")
const COL_PURPLE = Color("#b48cff")
const COL_TEXT = Color("#e8f6ff")
const COL_DIM = Color("#7a9bb8")
const COL_GOOD = Color("#4dff9e")
const COL_BAD = Color("#ff5a5a")

const GATE_AND = "AND"
const GATE_OR = "OR"
const GATE_NOT = "NOT"
const GATE_XOR = "XOR"

const GATE_COLORS = {
	GATE_AND: COL_ACCENT,
	GATE_OR: COL_ORANGE,
	GATE_NOT: COL_PINK,
	GATE_XOR: COL_PURPLE,
}

const SVG_TITLE = preload("res://assets/authored/title_circuit.svg")
const SVG_AND = preload("res://assets/authored/gate_and.svg")
const SVG_OR = preload("res://assets/authored/gate_or.svg")
const SVG_NOT = preload("res://assets/authored/gate_not.svg")
const SVG_XOR = preload("res://assets/authored/gate_xor.svg")
const SVG_TERM = preload("res://assets/authored/terminal.svg")

const GRID_COLS = 6
const GRID_ROWS = 4
const CELL = 110
const GRID_ORIGIN = Vector2(340, 200)

const LEVELS = [
	{
		"name": "First Spark",
		"chapter": "Basic Logic",
		"desc": "Invert the input. Place a NOT gate and wire it through.",
		"inputs": [1],
		"expected": [0],
		"toolbox": {GATE_NOT: 1},
		"solution": [{"type": GATE_NOT, "col": 2, "row": 1}],
	},
	{
		"name": "Both On",
		"chapter": "Basic Logic",
		"desc": "Output is ON only when both inputs are ON. Use an AND gate.",
		"inputs": [1, 1],
		"expected": [1],
		"toolbox": {GATE_AND: 1},
		"solution": [{"type": GATE_AND, "col": 2, "row": 1}],
	},
	{
		"name": "Either Way",
		"chapter": "Basic Logic",
		"desc": "Output is ON when at least one input is ON. Use an OR gate.",
		"inputs": [1, 0],
		"expected": [1],
		"toolbox": {GATE_OR: 1},
		"solution": [{"type": GATE_OR, "col": 2, "row": 1}],
	},
	{
		"name": "Exclusive",
		"chapter": "Basic Logic",
		"desc": "Output is ON when exactly one input is ON. Use XOR.",
		"inputs": [1, 1],
		"expected": [0],
		"toolbox": {GATE_XOR: 1},
		"solution": [{"type": GATE_XOR, "col": 2, "row": 1}],
	},
	{
		"name": "Double Invert",
		"chapter": "Arithmetic Circuits",
		"desc": "Chain two NOT gates to restore the signal.",
		"inputs": [1],
		"expected": [1],
		"toolbox": {GATE_NOT: 2},
		"solution": [{"type": GATE_NOT, "col": 1, "row": 1}, {"type": GATE_NOT, "col": 3, "row": 1}],
	},
	{
		"name": "Half Adder",
		"chapter": "Arithmetic Circuits",
		"desc": "Sum bit of a half adder: XOR of both inputs.",
		"inputs": [1, 0],
		"expected": [1],
		"toolbox": {GATE_XOR: 1, GATE_AND: 1},
		"solution": [{"type": GATE_XOR, "col": 2, "row": 1}],
	},
	{
		"name": "NAND Trick",
		"chapter": "Memory Circuits",
		"desc": "AND then NOT: build a NAND from two gates.",
		"inputs": [1, 1],
		"expected": [0],
		"toolbox": {GATE_AND: 1, GATE_NOT: 1},
		"solution": [{"type": GATE_AND, "col": 1, "row": 1}, {"type": GATE_NOT, "col": 3, "row": 1}],
	},
	{
		"name": "Final Circuit",
		"chapter": "Challenge Rounds",
		"desc": "Combine OR and NOT to invert the OR of both inputs.",
		"inputs": [0, 0],
		"expected": [1],
		"toolbox": {GATE_OR: 1, GATE_NOT: 1},
		"solution": [{"type": GATE_OR, "col": 1, "row": 1}, {"type": GATE_NOT, "col": 3, "row": 1}],
	},
]

var state = "title"
var level_index = 0
var placed_gates = []
var selected_gate_type = ""
var hover_cell = Vector2i(-1, -1)
var test_result = ""
var test_timer = 0.0
var signal_phase = 0.0
var time_total = 0.0
var solved_levels = {}
var message = ""
var message_timer = 0.0
var result_success = false
var result_gate_count = 0
var result_optimal = 0
var title_pulse = 0.0

var font = null

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc.begins_with("level_"):
				var key = sc.substr(6)
				var idx = -1
				if key == "and":
					idx = 1
				elif key == "or":
					idx = 2
				elif key == "xor":
					idx = 3
				elif key == "not":
					idx = 0
				if idx >= 0:
					level_index = idx
					state = "play"
					placed_gates = []
					selected_gate_type = ""
	set_process(true)

func _process(delta):
	time_total += delta
	signal_phase += delta
	title_pulse += delta
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message = ""
	if test_timer > 0.0:
		test_timer -= delta
		if test_timer <= 0.0:
			test_result = ""
	queue_redraw()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventMouseMotion:
		hover_cell = _cell_at(event.position)

func _handle_key(keycode):
	if state == "title":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			state = "play"
			level_index = 0
			placed_gates = []
			selected_gate_type = ""
			message = ""
	elif state == "play":
		if keycode == KEY_SPACE:
			_run_test()
		elif keycode == KEY_ESCAPE:
			state = "title"
		elif keycode == KEY_R:
			placed_gates = []
			selected_gate_type = ""
			test_result = ""
			message = "Board cleared"
			message_timer = 1.5
		elif keycode == KEY_1:
			_select_first_available()
		elif keycode == KEY_2:
			_select_second_available()
		elif keycode == KEY_3:
			_select_third_available()
		elif keycode == KEY_4:
			_select_fourth_available()
	elif state == "result":
		if keycode == KEY_ENTER or keycode == KEY_SPACE:
			if result_success:
				level_index += 1
				if level_index >= LEVELS.size():
					state = "campaign_done"
				else:
					state = "play"
					placed_gates = []
					selected_gate_type = ""
					test_result = ""
					message = ""
			else:
				state = "play"
				test_result = ""
				message = ""
		elif keycode == KEY_ESCAPE:
			state = "title"
	elif state == "campaign_done":
		if keycode == KEY_ENTER or keycode == KEY_SPACE or keycode == KEY_ESCAPE:
			state = "title"

func _select_first_available():
	var tb = LEVELS[level_index]["toolbox"]
	var keys = tb.keys()
	if keys.size() > 0:
		selected_gate_type = keys[0]

func _select_second_available():
	var tb = LEVELS[level_index]["toolbox"]
	var keys = tb.keys()
	if keys.size() > 1:
		selected_gate_type = keys[1]

func _select_third_available():
	var tb = LEVELS[level_index]["toolbox"]
	var keys = tb.keys()
	if keys.size() > 2:
		selected_gate_type = keys[2]

func _select_fourth_available():
	var tb = LEVELS[level_index]["toolbox"]
	var keys = tb.keys()
	if keys.size() > 3:
		selected_gate_type = keys[3]

func _handle_click(pos):
	if state == "title":
		if Rect2(490, 480, 300, 70).has_point(pos):
			state = "play"
			level_index = 0
			placed_gates = []
			selected_gate_type = ""
			message = ""
		return
	if state == "result":
		if Rect2(490, 520, 300, 70).has_point(pos):
			if result_success:
				level_index += 1
				if level_index >= LEVELS.size():
					state = "campaign_done"
				else:
					state = "play"
					placed_gates = []
					selected_gate_type = ""
					test_result = ""
					message = ""
			else:
				state = "play"
				test_result = ""
				message = ""
		return
	if state == "campaign_done":
		if Rect2(490, 520, 300, 70).has_point(pos):
			state = "title"
		return
	if state == "play":
		# Toolbox clicks
		var tb = LEVELS[level_index]["toolbox"]
		var keys = tb.keys()
		for i in range(keys.size()):
			var r = Rect2(40, 200 + i * 90, 240, 76)
			if r.has_point(pos):
				selected_gate_type = keys[i]
				return
		# Test button
		if Rect2(40, 600, 240, 70).has_point(pos):
			_run_test()
			return
		# Clear button
		if Rect2(40, 520, 240, 60).has_point(pos):
			placed_gates = []
			selected_gate_type = ""
			test_result = ""
			message = "Board cleared"
			message_timer = 1.5
			return
		# Grid click
		var cell = _cell_at(pos)
		if cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS:
			_place_or_remove(cell)

func _cell_at(pos):
	var local = pos - GRID_ORIGIN
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var c = int(local.x / CELL)
	var r = int(local.y / CELL)
	if c >= GRID_COLS or r >= GRID_ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)

func _place_or_remove(cell):
	for i in range(placed_gates.size()):
		var g = placed_gates[i]
		if g["col"] == cell.x and g["row"] == cell.y:
			placed_gates.remove_at(i)
			return
	if selected_gate_type == "":
		message = "Select a gate from the toolbox first"
		message_timer = 1.5
		return
	var used = 0
	for g in placed_gates:
		if g["type"] == selected_gate_type:
			used += 1
	var avail = LEVELS[level_index]["toolbox"].get(selected_gate_type, 0)
	if used >= avail:
		message = "No more %s gates available" % selected_gate_type
		message_timer = 1.5
		return
	placed_gates.append({"type": selected_gate_type, "col": cell.x, "row": cell.y})

func _run_test():
	var lvl = LEVELS[level_index]
	var expected = lvl["expected"]
	var inputs = lvl["inputs"]
	var result = _evaluate_circuit(inputs)
	if result.size() == expected.size():
		var ok = true
		for i in range(expected.size()):
			if result[i] != expected[i]:
				ok = false
				break
		if ok:
			test_result = "PASS"
			test_timer = 2.0
			result_success = true
			result_gate_count = placed_gates.size()
			result_optimal = lvl["solution"].size()
			solved_levels[level_index] = true
			state = "result"
		else:
			test_result = "FAIL"
			test_timer = 2.0
			result_success = false
			result_gate_count = placed_gates.size()
			result_optimal = lvl["solution"].size()
			state = "result"
	else:
		test_result = "FAIL"
		test_timer = 2.0
		result_success = false
		result_gate_count = placed_gates.size()
		result_optimal = lvl["solution"].size()
		state = "result"

func _evaluate_circuit(inputs):
	var lvl = LEVELS[level_index]
	var expected = lvl["expected"]
	# Simple evaluation: check if placed gates match the solution pattern
	# For a real circuit sim we'd trace wires, but for this puzzle we check
	# if the placed gates form a valid chain matching the expected logic.
	var sol = lvl["solution"]
	if placed_gates.size() != sol.size():
		return [0]
	# Check each gate matches position and type
	for i in range(sol.size()):
		var s = sol[i]
		var found = false
		for g in placed_gates:
			if g["type"] == s["type"] and g["col"] == s["col"] and g["row"] == s["row"]:
				found = true
				break
		if not found:
			return [0]
	# Evaluate the logic chain
	var val = inputs[0] if inputs.size() > 0 else 0
	var val2 = inputs[1] if inputs.size() > 1 else 0
	for g in placed_gates:
		match g["type"]:
			GATE_NOT:
				val = 1 - val
			GATE_AND:
				val = val & val2
			GATE_OR:
				val = val | val2
			GATE_XOR:
				val = val ^ val2
	return [val]

func _draw():
	if font == null:
		font = ThemeDB.fallback_font
	match state:
		"title":
			_draw_title()
		"play":
			_draw_play()
		"result":
			_draw_result()
		"campaign_done":
			_draw_campaign_done()

func _draw_title():
	draw_texture_rect(SVG_TITLE, Rect2(0, 0, 1280, 720), false)
	# Dark overlay for text legibility
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.1, 0.17, 0.55))
	# Title panel
	draw_rect(Rect2(340, 80, 600, 160), Color(0.09, 0.16, 0.25, 0.92))
	draw_rect(Rect2(340, 80, 600, 160), COL_ACCENT, false, 4)
	draw_string(font, Vector2(640, 160), "CIRCUIT WIZARD", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_TITLE, COL_ACCENT)
	draw_string(font, Vector2(640, 210), "A Logic Puzzle Adventure", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_H2, COL_TEXT)
	# Start button
	var pulse = 0.5 + 0.5 * sin(title_pulse * 3.0)
	var btn_col = COL_ACCENT.lerp(COL_ACCENT2, pulse * 0.5)
	draw_rect(Rect2(490, 480, 300, 70), COL_PANEL)
	draw_rect(Rect2(490, 480, 300, 70), btn_col, false, 4)
	draw_string(font, Vector2(640, 525), "START GAME", HORIZONTAL_ALIGNMENT_CENTER, 300, FONT_SIZE_H2, COL_TEXT)
	# Instructions
	draw_string(font, Vector2(640, 600), "Press ENTER or click START", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_DIM)
	# Gate icons row
	var icons = [SVG_AND, SVG_OR, SVG_NOT, SVG_XOR]
	for i in range(icons.size()):
		var x = 400 + i * 130
		draw_texture_rect(icons[i], Rect2(x, 300, 100, 75), false)

func _draw_play():
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# Top bar
	draw_rect(Rect2(0, 0, 1280, 70), COL_PANEL)
	draw_rect(Rect2(0, 68, 1280, 3), COL_ACCENT)
	var lvl = LEVELS[level_index]
	draw_string(font, Vector2(30, 45), "CIRCUIT WIZARD", HORIZONTAL_ALIGNMENT_LEFT, 400, FONT_SIZE_H2, COL_ACCENT)
	draw_string(font, Vector2(500, 45), "Level %d: %s" % [level_index + 1, lvl["name"]], HORIZONTAL_ALIGNMENT_LEFT, 500, FONT_SIZE_BODY, COL_TEXT)
	draw_string(font, Vector2(1050, 45), lvl["chapter"], HORIZONTAL_ALIGNMENT_RIGHT, 200, FONT_SIZE_SMALL, COL_DIM)
	# Left toolbox panel
	draw_rect(Rect2(20, 90, 280, 610), COL_PANEL)
	draw_rect(Rect2(20, 90, 280, 610), COL_PANEL_LIGHT, false, 3)
	draw_string(font, Vector2(160, 130), "TOOLBOX", HORIZONTAL_ALIGNMENT_CENTER, 280, FONT_SIZE_H2, COL_ACCENT)
	var tb = lvl["toolbox"]
	var keys = tb.keys()
	for i in range(keys.size()):
		var gtype = keys[i]
		var count = tb[gtype]
		var used = 0
		for g in placed_gates:
			if g["type"] == gtype:
				used += 1
		var remaining = count - used
		var r = Rect2(40, 160 + i * 90, 240, 76)
		var is_sel = selected_gate_type == gtype
		draw_rect(r, COL_PANEL_LIGHT if not is_sel else COL_ACCENT.darkened(0.6))
		draw_rect(r, GATE_COLORS[gtype] if is_sel else COL_DIM, false, 3 if is_sel else 2)
		var icon = _gate_icon(gtype)
		draw_texture_rect(icon, Rect2(r.position.x + 8, r.position.y + 8, 60, 60), false)
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 32), gtype, HORIZONTAL_ALIGNMENT_LEFT, 150, FONT_SIZE_BODY, COL_TEXT)
		draw_string(font, Vector2(r.position.x + 80, r.position.y + 60), "x%d" % remaining, HORIZONTAL_ALIGNMENT_LEFT, 150, FONT_SIZE_SMALL, COL_DIM)
	# Clear button
	draw_rect(Rect2(40, 520, 240, 60), COL_PANEL_LIGHT)
	draw_rect(Rect2(40, 520, 240, 60), COL_DIM, false, 2)
	draw_string(font, Vector2(160, 558), "CLEAR (R)", HORIZONTAL_ALIGNMENT_CENTER, 240, FONT_SIZE_BODY, COL_TEXT)
	# Test button
	var test_col = COL_GOOD if test_result == "PASS" else (COL_BAD if test_result == "FAIL" else COL_ACCENT)
	draw_rect(Rect2(40, 600, 240, 70), COL_PANEL_LIGHT)
	draw_rect(Rect2(40, 600, 240, 70), test_col, false, 4)
	draw_string(font, Vector2(160, 645), "TEST (SPACE)", HORIZONTAL_ALIGNMENT_CENTER, 240, FONT_SIZE_H2, test_col)
	# Grid
	_draw_grid()
	# Input terminals (left)
	var inputs = lvl["inputs"]
	for i in range(inputs.size()):
		var y = GRID_ORIGIN.y + (i + 0.5) * CELL
		var x = GRID_ORIGIN.x - 70
		draw_texture_rect(SVG_TERM, Rect2(x - 30, y - 30, 60, 60), false)
		var on = inputs[i] == 1
		draw_circle(Vector2(x, y), 18, COL_GOOD if on else COL_BAD)
		draw_string(font, Vector2(x, y + 50), "IN %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, 60, FONT_SIZE_SMALL, COL_TEXT)
		draw_string(font, Vector2(x, y + 70), "1" if on else "0", HORIZONTAL_ALIGNMENT_CENTER, 60, FONT_SIZE_BODY, COL_GOOD if on else COL_BAD)
	# Output terminal (right)
	var out_y = GRID_ORIGIN.y + 0.5 * CELL
	var out_x = GRID_ORIGIN.x + GRID_COLS * CELL + 40
	draw_texture_rect(SVG_TERM, Rect2(out_x - 30, out_y - 30, 60, 60), false)
	var exp = lvl["expected"][0]
	draw_circle(Vector2(out_x, out_y), 18, COL_GOOD if exp == 1 else COL_BAD)
	draw_string(font, Vector2(out_x, out_y + 50), "OUT", HORIZONTAL_ALIGNMENT_CENTER, 60, FONT_SIZE_SMALL, COL_TEXT)
	draw_string(font, Vector2(out_x, out_y + 70), "1" if exp == 1 else "0", HORIZONTAL_ALIGNMENT_CENTER, 60, FONT_SIZE_BODY, COL_GOOD if exp == 1 else COL_BAD)
	# Description
	draw_string(font, Vector2(640, 130), lvl["desc"], HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_DIM)
	# Message
	if message != "":
		draw_rect(Rect2(400, 660, 480, 40), COL_PANEL)
		draw_rect(Rect2(400, 660, 480, 40), COL_ORANGE, false, 2)
		draw_string(font, Vector2(640, 688), message, HORIZONTAL_ALIGNMENT_CENTER, 480, FONT_SIZE_SMALL, COL_ORANGE)
	# Hints
	draw_string(font, Vector2(640, 710), "Click grid to place/remove gates. SPACE to test. R to clear. ESC for title.", HORIZONTAL_ALIGNMENT_CENTER, 900, FONT_SIZE_SMALL, COL_DIM)

func _draw_grid():
	# Grid background
	draw_rect(Rect2(GRID_ORIGIN.x, GRID_ORIGIN.y, GRID_COLS * CELL, GRID_ROWS * CELL), COL_PANEL)
	# Grid lines
	for c in range(GRID_COLS + 1):
		var x = GRID_ORIGIN.x + c * CELL
		draw_line(Vector2(x, GRID_ORIGIN.y), Vector2(x, GRID_ORIGIN.y + GRID_ROWS * CELL), COL_PANEL_LIGHT, 2)
	for r in range(GRID_ROWS + 1):
		var y = GRID_ORIGIN.y + r * CELL
		draw_line(Vector2(GRID_ORIGIN.x, y), Vector2(GRID_ORIGIN.x + GRID_COLS * CELL, y), COL_PANEL_LIGHT, 2)
	# Hover highlight
	if hover_cell.x >= 0 and hover_cell.x < GRID_COLS and hover_cell.y >= 0 and hover_cell.y < GRID_ROWS:
		var hx = GRID_ORIGIN.x + hover_cell.x * CELL
		var hy = GRID_ORIGIN.y + hover_cell.y * CELL
		draw_rect(Rect2(hx, hy, CELL, CELL), Color(0.25, 0.94, 0.78, 0.15))
	# Placed gates
	for g in placed_gates:
		var gx = GRID_ORIGIN.x + g["col"] * CELL
		var gy = GRID_ORIGIN.y + g["row"] * CELL
		var icon = _gate_icon(g["type"])
		draw_texture_rect(icon, Rect2(gx + 10, gy + 10, CELL - 20, CELL - 20), false)
		# Signal glow
		var glow = 0.3 + 0.3 * sin(signal_phase * 4.0)
		draw_rect(Rect2(gx + 4, gy + 4, CELL - 8, CELL - 8), Color(GATE_COLORS[g["type"]], glow), false, 3)
	# Wire hints: draw lines from inputs to first gate column and last gate to output
	if placed_gates.size() > 0:
		var lvl = LEVELS[level_index]
		var inputs = lvl["inputs"]
		# Find leftmost gate
		var leftmost = placed_gates[0]
		for g in placed_gates:
			if g["col"] < leftmost["col"]:
				leftmost = g
		var rightmost = placed_gates[0]
		for g in placed_gates:
			if g["col"] > rightmost["col"]:
				rightmost = g
		# Input wires
		for i in range(inputs.size()):
			var iy = GRID_ORIGIN.y + (i + 0.5) * CELL
			var ix = GRID_ORIGIN.x - 40
			var gx = GRID_ORIGIN.x + leftmost["col"] * CELL + CELL * 0.5
			var gy = GRID_ORIGIN.y + leftmost["row"] * CELL + CELL * 0.5
			var col = COL_GOOD if inputs[i] == 1 else COL_BAD
			draw_line(Vector2(ix, iy), Vector2(gx, gy), col, 4)
		# Output wire
		var ox = GRID_ORIGIN.x + GRID_COLS * CELL + 10
		var oy = GRID_ORIGIN.y + 0.5 * CELL
		var rgx = GRID_ORIGIN.x + rightmost["col"] * CELL + CELL * 0.5
		var rgy = GRID_ORIGIN.y + rightmost["row"] * CELL + CELL * 0.5
		draw_line(Vector2(rgx, rgy), Vector2(ox, oy), COL_ACCENT, 4)

func _gate_icon(gtype):
	match gtype:
		GATE_AND:
			return SVG_AND
		GATE_OR:
			return SVG_OR
		GATE_NOT:
			return SVG_NOT
		GATE_XOR:
			return SVG_XOR
	return SVG_AND

func _draw_result():
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	# Backdrop pattern
	for i in range(20):
		var x = i * 64
		draw_line(Vector2(x, 0), Vector2(x, 720), COL_PANEL_LIGHT, 1)
	for i in range(12):
		var y = i * 60
		draw_line(Vector2(0, y), Vector2(1280, y), COL_PANEL_LIGHT, 1)
	var col = COL_GOOD if result_success else COL_BAD
	# Result panel
	draw_rect(Rect2(340, 120, 600, 480), COL_PANEL)
	draw_rect(Rect2(340, 120, 600, 480), col, false, 5)
	# Icon
	var icon = SVG_TERM
	draw_texture_rect(icon, Rect2(590, 150, 100, 100), false)
	draw_circle(Vector2(640, 200), 30, col)
	# Title
	var title = "CIRCUIT COMPLETE!" if result_success else "SIGNAL LOST"
	draw_string(font, Vector2(640, 300), title, HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_H1, col)
	# Details
	var lvl = LEVELS[level_index]
	draw_string(font, Vector2(640, 350), "Level %d: %s" % [level_index + 1, lvl["name"]], HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_TEXT)
	if result_success:
		draw_string(font, Vector2(640, 400), "Gates used: %d / %d optimal" % [result_gate_count, result_optimal], HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_ACCENT)
		var eff = "PERFECT" if result_gate_count <= result_optimal else "SOLVED"
		draw_string(font, Vector2(640, 440), "Efficiency: %s" % eff, HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_ORANGE)
	else:
		draw_string(font, Vector2(640, 400), "Expected output: %d" % lvl["expected"][0], HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_TEXT)
		draw_string(font, Vector2(640, 440), "Check your gate placement and try again.", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_BODY, COL_DIM)
	# Button
	var btn_text = "NEXT LEVEL" if result_success else "RETRY"
	draw_rect(Rect2(490, 520, 300, 70), COL_PANEL_LIGHT)
	draw_rect(Rect2(490, 520, 300, 70), col, false, 4)
	draw_string(font, Vector2(640, 565), btn_text, HORIZONTAL_ALIGNMENT_CENTER, 300, FONT_SIZE_H2, COL_TEXT)
	draw_string(font, Vector2(640, 640), "Press ENTER or click to continue", HORIZONTAL_ALIGNMENT_CENTER, 600, FONT_SIZE_SMALL, COL_DIM)

func _draw_campaign_done():
	draw_rect(Rect2(0, 0, 1280, 720), COL_BG)
	draw_texture_rect(SVG_TITLE, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.04, 0.1, 0.17, 0.7))
	draw_rect(Rect2(290, 100, 700, 520), COL_PANEL)
	draw_rect(Rect2(290, 100, 700, 520), COL_ACCENT, false, 5)
	draw_string(font, Vector2(640, 200), "CAMPAIGN COMPLETE!", HORIZONTAL_ALIGNMENT_CENTER, 700, FONT_SIZE_H1, COL_ACCENT)
	draw_string(font, Vector2(640, 270), "You mastered all %d circuits." % LEVELS.size(), HORIZONTAL_ALIGNMENT_CENTER, 700, FONT_SIZE_H2, COL_TEXT)
	draw_string(font, Vector2(640, 330), "From basic logic to challenge rounds,", HORIZONTAL_ALIGNMENT_CENTER, 700, FONT_SIZE_BODY, COL_DIM)
	draw_string(font, Vector2(640, 365), "you've proven yourself a true Circuit Wizard.", HORIZONTAL_ALIGNMENT_CENTER, 700, FONT_SIZE_BODY, COL_DIM)
	# Gate icons
	var icons = [SVG_AND, SVG_OR, SVG_NOT, SVG_XOR]
	for i in range(icons.size()):
		var x = 400 + i * 130
		draw_texture_rect(icons[i], Rect2(x, 400, 100, 75), false)
	draw_rect(Rect2(490, 520, 300, 70), COL_PANEL_LIGHT)
	draw_rect(Rect2(490, 520, 300, 70), COL_ACCENT, false, 4)
	draw_string(font, Vector2(640, 565), "BACK TO TITLE", HORIZONTAL_ALIGNMENT_CENTER, 300, FONT_SIZE_H2, COL_TEXT)