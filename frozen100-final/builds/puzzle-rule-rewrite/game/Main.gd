extends Node2D

const TITLE_BANNER = preload("res://assets/authored/title_banner.svg")
const HERO_BLOCK = preload("res://assets/authored/hero_block.svg")
const FLAG_GOAL = preload("res://assets/authored/flag_goal.svg")
const WALL_BLOCK = preload("res://assets/authored/wall_block.svg")
const SKULL_HAZARD = preload("res://assets/authored/skull_hazard.svg")

const CELL = 64
const GRID_ORIGIN = Vector2(320, 96)
const GRID_W = 10
const GRID_H = 8

const PAL_BG = Color("#1b1030")
const PAL_BG2 = Color("#2a1a48")
const PAL_PANEL = Color("#3a2560")
const PAL_PANEL_EDGE = Color("#8a6ac8")
const PAL_TEXT = Color("#f6e7c1")
const PAL_TEXT_DIM = Color("#b8a8d8")
const PAL_ACCENT = Color("#ffcf5a")
const PAL_ACCENT2 = Color("#7be0ff")
const PAL_DANGER = Color("#ff5a7a")
const PAL_WIN = Color("#8affa0")

const NOUN_COLORS = {
	"WALL": Color("#8a8fa8"),
	"FLAG": Color("#ff6b8a"),
	"SKULL": Color("#ff5a7a"),
	"KEY": Color("#ffcf5a"),
	"ROCK": Color("#a89070"),
	"DOOR": Color("#c88a4a"),
	"GEM": Color("#7be0ff"),
	"STAR": Color("#ffe9a8"),
}
const VERB_COLORS = {
	"IS": Color("#c8a8ff"),
	"HAS": Color("#c8a8ff"),
	"MAKE": Color("#c8a8ff"),
}
const PROP_COLORS = {
	"STOP": Color("#a8b8d8"),
	"WIN": Color("#8affa0"),
	"PUSH": Color("#ffcf5a"),
	"DEFEAT": Color("#ff5a7a"),
	"YOU": Color("#7be0ff"),
	"SINK": Color("#5a8aff"),
	"OPEN": Color("#ffb060"),
}

var state = "title"
var level_index = 0
var grid = []
var undo_stack = []
var move_count = 0
var anim_t = 0.0
var flash_t = 0.0
var flash_msg = ""
var flash_color = PAL_ACCENT
var win_t = 0.0
var level_name = ""
var level_hint = ""
var rules = []
var you_cells = []
var win_cells = []
var defeat_cells = []
var stop_cells = []
var push_cells = []
var last_move_dir = Vector2.ZERO
var move_anim = 0.0
var move_from = {}
var move_to = {}
var font = null

const LEVELS = [
	{
		"name": "First Words",
		"hint": "Push FLAG IS WIN together, then walk into the flag.",
		"grid": [
			"..........",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..........",
			"..YOU.....",
			"..........",
			"..........",
		],
		"hero": Vector2i(2, 5),
	},
	{
		"name": "Break the Wall",
		"hint": "WALL IS STOP blocks you. Push a word away to break the rule.",
		"grid": [
			"..........",
			"..WALL.IS.",
			"..STOP....",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Two Rules",
		"hint": "Two sentences can be true at once. Plan your pushes.",
		"grid": [
			"..........",
			"..WALL.IS.",
			"..STOP....",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Skull Danger",
		"hint": "SKULL IS DEFEAT. Avoid it, or rewrite the rule.",
		"grid": [
			"..........",
			"..SKULL.IS.",
			"..DEFEAT..",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Become the Flag",
		"hint": "FLAG IS YOU. Control the flag instead of yourself.",
		"grid": [
			"..........",
			"..FLAG.IS.",
			"..YOU.....",
			"..........",
			"..WALL.IS.",
			"..STOP....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Push the Rock",
		"hint": "ROCK IS PUSH. Rocks can be moved like words.",
		"grid": [
			"..........",
			"..ROCK.IS.",
			"..PUSH....",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Open the Door",
		"hint": "DOOR IS STOP. Break the rule to pass through.",
		"grid": [
			"..........",
			"..DOOR.IS.",
			"..STOP....",
			"..........",
			"..FLAG.IS.",
			"..WIN.....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Gem Collector",
		"hint": "GEM IS WIN. Collect the gem to win.",
		"grid": [
			"..........",
			"..GEM.IS..",
			"..WIN.....",
			"..........",
			"..WALL.IS.",
			"..STOP....",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Star Light",
		"hint": "STAR IS WIN. Reach the star.",
		"grid": [
			"..........",
			"..STAR.IS.",
			"..WIN.....",
			"..........",
			"..SKULL.IS.",
			"..DEFEAT..",
			"..YOU.....",
			"..........",
		],
		"hero": Vector2i(2, 6),
	},
	{
		"name": "Final Rewrite",
		"hint": "Everything is a rule. Rewrite the world.",
		"grid": [
			"..........",
			"..WALL.IS.",
			"..STOP....",
			"..FLAG.IS.",
			"..WIN.....",
			"..SKULL.IS.",
			"..DEFEAT..",
			"..YOU.....",
		],
		"hero": Vector2i(2, 7),
	},
]

func _ready():
	font = ThemeDB.fallback_font
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc.begins_with("level"):
				var n = int(sc.substr(5))
				level_index = clampi(n - 1, 0, LEVELS.size() - 1)
				start_level(level_index)
			elif sc == "title":
				state = "title"
			elif sc == "win":
				level_index = 0
				start_level(0)
				state = "win"
			break
	set_process(true)

func start_level(idx):
	level_index = idx
	var lv = LEVELS[idx]
	level_name = lv["name"]
	level_hint = lv["hint"]
	grid = []
	for y in range(GRID_H):
		var row = []
		for x in range(GRID_W):
			row.append("")
		grid.append(row)
	var rows = lv["grid"]
	for y in range(min(rows.size(), GRID_H)):
		var line = rows[y]
		var x = 0
		var i = 0
		while i < line.length() and x < GRID_W:
			var ch = line[i]
			if ch == ".":
				x += 1
				i += 1
			else:
				var word = ""
				while i < line.length() and line[i] != ".":
					word += line[i]
					i += 1
				grid[y][x] = word
				x += 1
	undo_stack = []
	move_count = 0
	state = "play"
	win_t = 0.0
	flash_t = 0.0
	recompute_rules()

func recompute_rules():
	rules = []
	you_cells = []
	win_cells = []
	defeat_cells = []
	stop_cells = []
	push_cells = []
	for y in range(GRID_H):
		for x in range(GRID_W):
			var w = grid[y][x]
			if w == "":
				continue
			if w == "YOU":
				you_cells.append(Vector2i(x, y))
			elif w == "WIN":
				win_cells.append(Vector2i(x, y))
			elif w == "DEFEAT":
				defeat_cells.append(Vector2i(x, y))
			elif w == "STOP":
				stop_cells.append(Vector2i(x, y))
			elif w == "PUSH":
				push_cells.append(Vector2i(x, y))
	# horizontal sentences: NOUN VERB PROP
	for y in range(GRID_H):
		for x in range(GRID_W - 2):
			var a = grid[y][x]
			var b = grid[y][x + 1]
			var c = grid[y][x + 2]
			if is_noun(a) and is_verb(b) and is_prop(c):
				rules.append({"noun": a, "verb": b, "prop": c, "cells": [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 2, y)]})
	# vertical sentences
	for x in range(GRID_W):
		for y in range(GRID_H - 2):
			var a = grid[y][x]
			var b = grid[y + 1][x]
			var c = grid[y + 2][x]
			if is_noun(a) and is_verb(b) and is_prop(c):
				rules.append({"noun": a, "verb": b, "prop": c, "cells": [Vector2i(x, y), Vector2i(x, y + 1), Vector2i(x, y + 2)]})

func is_noun(w):
	return NOUN_COLORS.has(w)
func is_verb(w):
	return VERB_COLORS.has(w)
func is_prop(w):
	return PROP_COLORS.has(w)

func get_you_positions():
	var out = []
	for r in rules:
		if r["prop"] == "YOU":
			for y in range(GRID_H):
				for x in range(GRID_W):
					if grid[y][x] == r["noun"]:
						out.append(Vector2i(x, y))
	return out

func is_win_at(pos):
	for r in rules:
		if r["prop"] == "WIN":
			if grid[pos.y][pos.x] == r["noun"]:
				return true
	return false

func is_defeat_at(pos):
	for r in rules:
		if r["prop"] == "DEFEAT":
			if grid[pos.y][pos.x] == r["noun"]:
				return true
	return false

func is_stop_at(pos):
	for r in rules:
		if r["prop"] == "STOP":
			if grid[pos.y][pos.x] == r["noun"]:
				return true
	return false

func is_push_at(pos):
	for r in rules:
		if r["prop"] == "PUSH":
			if grid[pos.y][pos.x] == r["noun"]:
				return true
	return false

func is_word_at(pos):
	var w = grid[pos.y][pos.x]
	return is_noun(w) or is_verb(w) or is_prop(w)

func snapshot():
	var copy = []
	for y in range(GRID_H):
		copy.append(grid[y].duplicate())
	undo_stack.append({"grid": copy, "moves": move_count})
	if undo_stack.size() > 100:
		undo_stack.pop_front()

func undo():
	if undo_stack.size() == 0:
		return
	var s = undo_stack.pop_back()
	grid = s["grid"]
	move_count = s["moves"]
	recompute_rules()
	flash("Undone", PAL_ACCENT2)

func flash(msg, col):
	flash_msg = msg
	flash_color = col
	flash_t = 1.2

func try_move(dir):
	if state != "play":
		return
	var yous = get_you_positions()
	if yous.size() == 0:
		return
	snapshot()
	var moved = false
	var new_grid = []
	for y in range(GRID_H):
		new_grid.append(grid[y].duplicate())
	var processed = {}
	for yp in yous:
		if processed.has(yp):
			continue
		var target = yp + dir
		if target.x < 0 or target.x >= GRID_W or target.y < 0 or target.y >= GRID_H:
			continue
		var tw = grid[target.y][target.x]
		if tw != "":
			if is_word_at(target) or is_push_at(target):
				var beyond = target + dir
				if beyond.x < 0 or beyond.x >= GRID_W or beyond.y < 0 or beyond.y >= GRID_H:
					continue
				if grid[beyond.y][beyond.x] != "":
					continue
				new_grid[beyond.y][beyond.x] = tw
				new_grid[target.y][target.x] = grid[yp.y][yp.x]
				new_grid[yp.y][yp.x] = ""
				processed[target] = true
				moved = true
			elif is_stop_at(target):
				continue
			else:
				continue
		else:
			new_grid[target.y][target.x] = grid[yp.y][yp.x]
			new_grid[yp.y][yp.x] = ""
			moved = true
	if moved:
		grid = new_grid
		move_count += 1
		last_move_dir = dir
		move_anim = 0.15
		recompute_rules()
		check_end()

func check_end():
	var yous = get_you_positions()
	for yp in yous:
		if is_defeat_at(yp):
			flash("Defeated! Press Z to undo.", PAL_DANGER)
			state = "defeat"
			win_t = 0.0
			return
		if is_win_at(yp):
			state = "win"
			win_t = 0.0
			return

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var k = event.keycode
		if state == "title":
			if k == KEY_ENTER or k == KEY_SPACE:
				start_level(0)
			return
		if state == "win":
			if k == KEY_ENTER or k == KEY_SPACE:
				if level_index + 1 < LEVELS.size():
					start_level(level_index + 1)
				else:
					state = "title"
			return
		if state == "defeat":
			if k == KEY_Z or k == KEY_ENTER:
				undo()
				state = "play"
			return
		if state == "play":
			if k == KEY_UP:
				try_move(Vector2i(0, -1))
			elif k == KEY_DOWN:
				try_move(Vector2i(0, 1))
			elif k == KEY_LEFT:
				try_move(Vector2i(-1, 0))
			elif k == KEY_RIGHT:
				try_move(Vector2i(1, 0))
			elif k == KEY_Z:
				undo()
			elif k == KEY_R:
				start_level(level_index)
			elif k == KEY_ESCAPE:
				state = "title"

func _process(delta):
	anim_t += delta
	if flash_t > 0:
		flash_t -= delta
	if move_anim > 0:
		move_anim -= delta
	if state == "win":
		win_t += delta
	queue_redraw()

func _draw():
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG2, false, 0)
	if state == "title":
		draw_title()
	elif state == "play" or state == "win" or state == "defeat":
		draw_play()
		if state == "win":
			draw_win_overlay()
		elif state == "defeat":
			draw_defeat_overlay()

func draw_title():
	var t = anim_t
	draw_rect(Rect2(0, 0, 1280, 720), PAL_BG)
	for i in range(20):
		var x = (i * 137 + int(t * 20)) % 1280
		var y = (i * 89) % 720
		draw_circle(Vector2(x, y), 3, Color(0.5, 0.4, 0.8, 0.3))
	draw_texture_rect(TITLE_BANNER, Rect2(190, 60, 900, 260), false)
	draw_texture_rect(HERO_BLOCK, Rect2(560, 340, 160, 160), false)
	var f = font
	draw_string(f, Vector2(0, 560), "Press ENTER to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, PAL_ACCENT)
	draw_string(f, Vector2(0, 610), "Arrow keys to move  |  Z to undo  |  R to restart", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, PAL_TEXT_DIM)
	draw_string(f, Vector2(0, 660), "Push word-blocks to form sentences that rewrite the rules.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, PAL_TEXT_DIM)

func draw_play():
	var f = font
	# HUD top bar
	draw_rect(Rect2(0, 0, 1280, 80), PAL_PANEL)
	draw_rect(Rect2(0, 78, 1280, 4), PAL_PANEL_EDGE)
	draw_string(f, Vector2(30, 50), "RULE REWRITE", HORIZONTAL_ALIGNMENT_LEFT, 400, 32, PAL_ACCENT)
	draw_string(f, Vector2(400, 50), "Level %d/%d: %s" % [level_index + 1, LEVELS.size(), level_name], HORIZONTAL_ALIGNMENT_LEFT, 500, 26, PAL_TEXT)
	draw_string(f, Vector2(1000, 50), "Moves: %d" % move_count, HORIZONTAL_ALIGNMENT_LEFT, 250, 26, PAL_TEXT_DIM)
	# Grid background
	var grid_rect = Rect2(GRID_ORIGIN.x - 8, GRID_ORIGIN.y - 8, GRID_W * CELL + 16, GRID_H * CELL + 16)
	draw_rect(grid_rect, PAL_PANEL)
	draw_rect(grid_rect, PAL_PANEL_EDGE, false, 4)
	for y in range(GRID_H):
		for x in range(GRID_W):
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			var col = Color(0.15, 0.1, 0.25) if (x + y) % 2 == 0 else Color(0.18, 0.12, 0.3)
			draw_rect(Rect2(pos, Vector2(CELL, CELL)), col)
	# Draw cells
	for y in range(GRID_H):
		for x in range(GRID_W):
			var w = grid[y][x]
			if w == "":
				continue
			var pos = GRID_ORIGIN + Vector2(x * CELL, y * CELL)
			draw_cell(pos, w, Vector2i(x, y))
	# Side panel
	var side = Rect2(1000, 96, 260, 520)
	draw_rect(side, PAL_PANEL)
	draw_rect(side, PAL_PANEL_EDGE, false, 4)
	draw_string(f, Vector2(1020, 140), "HINT", HORIZONTAL_ALIGNMENT_LEFT, 220, 24, PAL_ACCENT)
	draw_multiline_string(f, Vector2(1020, 180), level_hint, HORIZONTAL_ALIGNMENT_LEFT, 220, 20, 6, PAL_TEXT)
	draw_string(f, Vector2(1020, 340), "ACTIVE RULES", HORIZONTAL_ALIGNMENT_LEFT, 220, 24, PAL_ACCENT)
	var ry = 380
	for r in rules:
		var txt = "%s %s %s" % [r["noun"], r["verb"], r["prop"]]
		draw_string(f, Vector2(1020, ry), txt, HORIZONTAL_ALIGNMENT_LEFT, 220, 20, PAL_TEXT)
		ry += 28
		if ry > 580:
			break
	draw_string(f, Vector2(1020, 620), "Z: undo  R: restart", HORIZONTAL_ALIGNMENT_LEFT, 220, 18, PAL_TEXT_DIM)
	# Flash message
	if flash_t > 0:
		var alpha = clamp(flash_t, 0.0, 1.0)
		var col = flash_color
		col.a = alpha
		draw_string(f, Vector2(0, 700), flash_msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, col)

func draw_cell(pos, w, cell_pos):
	var f = font
	var rect = Rect2(pos + Vector2(4, 4), Vector2(CELL - 8, CELL - 8))
	if is_noun(w):
		var col = NOUN_COLORS[w]
		draw_rect(rect, col.darkened(0.3))
		draw_rect(rect, col, false, 3)
		draw_string(f, pos + Vector2(CELL / 2, CELL / 2 + 8), w, HORIZONTAL_ALIGNMENT_CENTER, CELL, 18, Color.WHITE)
		# Draw icon
		if w == "FLAG":
			draw_texture_rect(FLAG_GOAL, Rect2(pos + Vector2(8, 8), Vector2(CELL - 16, CELL - 16)), false)
		elif w == "WALL":
			draw_texture_rect(WALL_BLOCK, Rect2(pos + Vector2(8, 8), Vector2(CELL - 16, CELL - 16)), false)
		elif w == "SKULL":
			draw_texture_rect(SKULL_HAZARD, Rect2(pos + Vector2(8, 8), Vector2(CELL - 16, CELL - 16)), false)
	elif is_verb(w):
		var col = VERB_COLORS[w]
		draw_rect(rect, col.darkened(0.3))
		draw_rect(rect, col, false, 3)
		draw_string(f, pos + Vector2(CELL / 2, CELL / 2 + 8), w, HORIZONTAL_ALIGNMENT_CENTER, CELL, 18, Color.WHITE)
	elif is_prop(w):
		var col = PROP_COLORS[w]
		draw_rect(rect, col.darkened(0.3))
		draw_rect(rect, col, false, 3)
		draw_string(f, pos + Vector2(CELL / 2, CELL / 2 + 8), w, HORIZONTAL_ALIGNMENT_CENTER, CELL, 16, Color.WHITE)
	# Highlight YOU
	for yp in get_you_positions():
		if yp == cell_pos:
			draw_rect(rect, PAL_ACCENT2, false, 4)
			draw_texture_rect(HERO_BLOCK, Rect2(pos + Vector2(12, 12), Vector2(CELL - 24, CELL - 24)), false)

func draw_win_overlay():
	var f = font
	var alpha = clamp(win_t * 2.0, 0.0, 0.85)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.1, 0.05, 0.2, alpha))
	var panel = Rect2(340, 200, 600, 320)
	draw_rect(panel, PAL_PANEL)
	draw_rect(panel, PAL_WIN, false, 6)
	draw_string(f, Vector2(0, 290), "LEVEL COMPLETE!", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, PAL_WIN)
	draw_string(f, Vector2(0, 360), "%s" % level_name, HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, PAL_TEXT)
	draw_string(f, Vector2(0, 410), "Moves: %d" % move_count, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, PAL_TEXT_DIM)
	if level_index + 1 < LEVELS.size():
		draw_string(f, Vector2(0, 480), "Press ENTER for next level", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, PAL_ACCENT)
	else:
		draw_string(f, Vector2(0, 480), "All levels complete! Press ENTER for title", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, PAL_ACCENT)

func draw_defeat_overlay():
	var f = font
	var alpha = clamp(win_t * 2.0, 0.0, 0.85)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.2, 0.02, 0.05, alpha))
	var panel = Rect2(340, 220, 600, 280)
	draw_rect(panel, PAL_PANEL)
	draw_rect(panel, PAL_DANGER, false, 6)
	draw_string(f, Vector2(0, 310), "DEFEATED", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, PAL_DANGER)
	draw_string(f, Vector2(0, 380), "Press Z to undo your last move", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, PAL_TEXT)
	draw_string(f, Vector2(0, 430), "or ENTER to undo and continue", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, PAL_TEXT_DIM)