extends Node2D

const TITLE_CLOCK = preload("res://assets/authored/title_clock.svg")
const GHOST_PLAYER = preload("res://assets/authored/ghost_player.svg")
const EXIT_CRYSTAL = preload("res://assets/authored/exit_crystal.svg")
const SWITCH_PLATE = preload("res://assets/authored/switch_plate.svg")
const DOOR_GATE = preload("res://assets/authored/door_gate.svg")

const VIEW_W = 1280.0
const VIEW_H = 720.0
const LOOP_SECONDS = 30.0
const GRAVITY = 1800.0
const MOVE_SPEED = 320.0
const JUMP_VEL = -720.0
const PLAYER_W = 34.0
const PLAYER_H = 54.0
const GROUND_Y = 600.0

const COL_BG = Color("#0d1526")
const COL_BG2 = Color("#1a2740")
const COL_PANEL = Color("#1e2c46")
const COL_PANEL_EDGE = Color("#3a4d70")
const COL_GOLD = Color("#f2d98a")
const COL_GOLD_DARK = Color("#b8862f")
const COL_TEXT = Color("#e8f0ff")
const COL_TEXT_DIM = Color("#8fa3c4")
const COL_GHOST = Color("#8fd0ff")
const COL_PLAYER = Color("#9fe8ff")
const COL_SWITCH_ON = Color("#8dffb0")
const COL_SWITCH_OFF = Color("#5a6a82")
const COL_DOOR = Color("#b07a3e")
const COL_CRYSTAL = Color("#ffd24a")
const COL_DANGER = Color("#ff6b6b")

# Level data: platforms (x,y,w,h), switches (x,y), doors (x,y,w,h), exit (x,y)
# Each level: name, spawn, platforms, switches, doors, exit, required_switches
var LEVELS = [
	{
		"name": "First Echo",
		"spawn": Vector2(120, 540),
		"platforms": [
			Rect2(0, GROUND_Y, 1280, 120),
			Rect2(400, 460, 200, 24),
			Rect2(760, 380, 200, 24),
		],
		"switches": [Vector2(500, 436)],
		"doors": [Rect2(1080, 480, 60, 120)],
		"exit": Vector2(1180, 540),
		"required": 1,
	},
	{
		"name": "Twin Latch",
		"spawn": Vector2(100, 540),
		"platforms": [
			Rect2(0, GROUND_Y, 1280, 120),
			Rect2(300, 470, 180, 24),
			Rect2(620, 400, 180, 24),
			Rect2(940, 330, 180, 24),
		],
		"switches": [Vector2(380, 446), Vector2(700, 376)],
		"doors": [Rect2(1120, 480, 60, 120)],
		"exit": Vector2(1200, 540),
		"required": 2,
	},
	{
		"name": "Threefold Gate",
		"spawn": Vector2(100, 540),
		"platforms": [
			Rect2(0, GROUND_Y, 1280, 120),
			Rect2(240, 480, 160, 24),
			Rect2(500, 410, 160, 24),
			Rect2(760, 340, 160, 24),
			Rect2(1020, 270, 160, 24),
		],
		"switches": [Vector2(310, 456), Vector2(570, 386), Vector2(830, 316)],
		"doors": [Rect2(1160, 480, 60, 120)],
		"exit": Vector2(1220, 540),
		"required": 3,
	},
	{
		"name": "Clockwork Vault",
		"spawn": Vector2(100, 540),
		"platforms": [
			Rect2(0, GROUND_Y, 1280, 120),
			Rect2(200, 490, 140, 24),
			Rect2(420, 420, 140, 24),
			Rect2(640, 350, 140, 24),
			Rect2(860, 280, 140, 24),
			Rect2(1080, 210, 140, 24),
		],
		"switches": [Vector2(260, 466), Vector2(480, 396), Vector2(700, 326), Vector2(920, 256)],
		"doors": [Rect2(1180, 480, 60, 120)],
		"exit": Vector2(1230, 540),
		"required": 4,
	},
]

var state = "title"  # title, chapter, play, complete
var chapter_index = 0
var level_index = 0
var loop_time = 0.0
var loop_count = 0
var max_loops = 4
var player_pos = Vector2.ZERO
var player_vel = Vector2.ZERO
var player_on_ground = false
var player_facing = 1.0
var ghosts = []  # array of {frames: Array of {pos, vel, on_ground}, playhead: float}
var current_recording = []
var recording_timer = 0.0
var switches_held = []
var doors_open = []
var flash_timer = 0.0
var rewind_timer = 0.0
var complete_timer = 0.0
var complete_loops = 0
var complete_time = 0.0
var anim_time = 0.0
var title_buttons = []
var chapter_buttons = []
var reset_button = Rect2(0, 0, 0, 0)
var back_button = Rect2(0, 0, 0, 0)
var next_button = Rect2(0, 0, 0, 0)
var menu_button = Rect2(0, 0, 0, 0)
var scenario = ""
var rng_seed = 12345

func _ready():
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scenario = args[i + 1]
	seed(rng_seed)
	_setup_buttons()
	if scenario != "":
		_apply_scenario(scenario)
	else:
		state = "title"

func _setup_buttons():
	title_buttons = [
		{"rect": Rect2(490, 480, 300, 64), "label": "BEGIN", "action": "begin"},
	]
	chapter_buttons = []
	for i in range(4):
		var col = i % 2
		var row = i / 2
		chapter_buttons.append({
			"rect": Rect2(200 + col * 460, 220 + row * 180, 400, 140),
			"label": "Chapter %d" % (i + 1),
			"action": "chapter_%d" % i,
		})
	reset_button = Rect2(20, 20, 140, 48)
	back_button = Rect2(20, 20, 140, 48)
	next_button = Rect2(490, 560, 300, 64)
	menu_button = Rect2(490, 640, 300, 56)

func _apply_scenario(id):
	if id == "level1":
		state = "play"
		chapter_index = 0
		level_index = 0
		_start_level()
	elif id == "level2":
		state = "play"
		chapter_index = 0
		level_index = 1
		_start_level()
	elif id == "level3":
		state = "play"
		chapter_index = 0
		level_index = 2
		_start_level()
	elif id == "level4":
		state = "play"
		chapter_index = 0
		level_index = 3
		_start_level()
	elif id == "chapter":
		state = "chapter"
	elif id == "complete":
		state = "play"
		chapter_index = 0
		level_index = 0
		_start_level()
		complete_loops = 2
		complete_time = 12.5
		state = "complete"
		complete_timer = 0.0
	else:
		state = "title"

func _start_level():
	var lvl = LEVELS[level_index]
	player_pos = lvl["spawn"]
	player_vel = Vector2.ZERO
	player_on_ground = false
	loop_time = 0.0
	loop_count = 0
	ghosts = []
	current_recording = []
	recording_timer = 0.0
	switches_held = []
	for i in range(lvl["switches"].size()):
		switches_held.append(false)
	doors_open = []
	for i in range(lvl["doors"].size()):
		doors_open.append(false)
	flash_timer = 0.0
	rewind_timer = 0.0
	complete_timer = 0.0

func _process(delta):
	anim_time += delta
	if flash_timer > 0:
		flash_timer -= delta
	if rewind_timer > 0:
		rewind_timer -= delta
	if state == "play":
		_update_play(delta)
	elif state == "complete":
		complete_timer += delta
	queue_redraw()

func _update_play(delta):
	loop_time += delta
	# Record current frame
	recording_timer += delta
	if recording_timer >= 1.0 / 30.0:
		recording_timer -= 1.0 / 30.0
		current_recording.append({
			"pos": player_pos,
			"vel": player_vel,
			"on_ground": player_on_ground,
		})
	# Update ghosts
	for g in ghosts:
		g["playhead"] += delta
	# Physics
	player_vel.y += GRAVITY * delta
	player_pos += player_vel * delta
	# Platform collision
	player_on_ground = false
	var lvl = LEVELS[level_index]
	for p in lvl["platforms"]:
		var pr = p
		if player_pos.x + PLAYER_W / 2 > pr.position.x and player_pos.x - PLAYER_W / 2 < pr.position.x + pr.size.x:
			if player_vel.y >= 0 and player_pos.y + PLAYER_H / 2 >= pr.position.y and player_pos.y + PLAYER_H / 2 <= pr.position.y + pr.size.y + 20:
				player_pos.y = pr.position.y - PLAYER_H / 2
				player_vel.y = 0
				player_on_ground = true
	# Bounds
	if player_pos.x < PLAYER_W / 2:
		player_pos.x = PLAYER_W / 2
	if player_pos.x > VIEW_W - PLAYER_W / 2:
		player_pos.x = VIEW_W - PLAYER_W / 2
	if player_pos.y > VIEW_H + 100:
		player_pos = lvl["spawn"]
		player_vel = Vector2.ZERO
	# Update switches based on player and ghosts
	_update_switches()
	# Check exit
	var exit_pos = lvl["exit"]
	var all_held = true
	for s in switches_held:
		if not s:
			all_held = false
			break
	if all_held and player_pos.distance_to(exit_pos) < 50:
		_complete_level()
	# Loop expiry
	if loop_time >= LOOP_SECONDS:
		_rewind()

func _update_switches():
	var lvl = LEVELS[level_index]
	for i in range(lvl["switches"].size()):
		var sw = lvl["switches"][i]
		var held = false
		# Player on switch
		if abs(player_pos.x - sw.x) < 40 and abs(player_pos.y - sw.y) < 50:
			held = true
		# Ghosts on switch
		for g in ghosts:
			var idx = int(g["playhead"] * 30.0)
			if idx >= 0 and idx < g["frames"].size():
				var gp = g["frames"][idx]["pos"]
				if abs(gp.x - sw.x) < 40 and abs(gp.y - sw.y) < 50:
					held = true
		switches_held[i] = held
	# Doors open when all switches held
	var all_held = true
	for s in switches_held:
		if not s:
			all_held = false
			break
	for i in range(doors_open.size()):
		doors_open[i] = all_held

func _rewind():
	# Save current recording as ghost
	if current_recording.size() > 0:
		ghosts.append({"frames": current_recording.duplicate(), "playhead": 0.0})
		if ghosts.size() > max_loops - 1:
			ghosts.pop_front()
	loop_count += 1
	loop_time = 0.0
	current_recording = []
	recording_timer = 0.0
	var lvl = LEVELS[level_index]
	player_pos = lvl["spawn"]
	player_vel = Vector2.ZERO
	flash_timer = 0.5
	rewind_timer = 0.6

func _complete_level():
	state = "complete"
	complete_loops = loop_count + 1
	complete_time = loop_time
	complete_timer = 0.0

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		var kc = event.keycode
		if kc == KEY_ESCAPE:
			if state == "play":
				state = "chapter"
			elif state == "chapter":
				state = "title"
			elif state == "complete":
				state = "chapter"
			return
		if state == "title":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				state = "chapter"
		elif state == "chapter":
			if kc >= KEY_1 and kc <= KEY_4:
				chapter_index = kc - KEY_1
				level_index = 0
				state = "play"
				_start_level()
			elif kc == KEY_ENTER:
				chapter_index = 0
				level_index = 0
				state = "play"
				_start_level()
		elif state == "play":
			if kc == KEY_R:
				_start_level()
			elif kc == KEY_SPACE or kc == KEY_UP or kc == KEY_W:
				if player_on_ground:
					player_vel.y = JUMP_VEL
					player_on_ground = false
		elif state == "complete":
			if kc == KEY_ENTER or kc == KEY_SPACE:
				_advance_level()
	if event is InputEventMouseButton and event.pressed:
		var mp = event.position
		if state == "title":
			for b in title_buttons:
				if b["rect"].has_point(mp):
					state = "chapter"
					return
		elif state == "chapter":
			for b in chapter_buttons:
				if b["rect"].has_point(mp):
					var idx = int(b["action"].split("_")[1])
					chapter_index = idx
					level_index = 0
					state = "play"
					_start_level()
					return
		elif state == "play":
			if reset_button.has_point(mp):
				_start_level()
				return
		elif state == "complete":
			if next_button.has_point(mp):
				_advance_level()
				return
			if menu_button.has_point(mp):
				state = "chapter"
				return

func _advance_level():
	level_index += 1
	if level_index >= LEVELS.size():
		level_index = 0
		chapter_index += 1
		if chapter_index >= 4:
			chapter_index = 0
	state = "play"
	_start_level()

func _physics_process(delta):
	if state != "play":
		return
	var dir = 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1.0
	if dir != 0:
		player_facing = dir
	player_vel.x = dir * MOVE_SPEED

func _draw():
	var font = ThemeDB.fallback_font
	if state == "title":
		_draw_title(font)
	elif state == "chapter":
		_draw_chapter(font)
	elif state == "play":
		_draw_play(font)
	elif state == "complete":
		_draw_complete(font)

func _draw_title(font):
	# Background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Clock illustration
	var clock_size = 420.0
	var clock_pos = Vector2(VIEW_W / 2 - clock_size / 2, 60)
	draw_texture_rect(TITLE_CLOCK, Rect2(clock_pos, Vector2(clock_size, clock_size)), false)
	# Ghost silhouettes
	for i in range(3):
		var gx = 200 + i * 440
		var gy = 380 + sin(anim_time * 1.5 + i) * 10
		draw_texture_rect(GHOST_PLAYER, Rect2(gx, gy, 80, 100), false, Color(1, 1, 1, 0.3 + i * 0.1))
	# Title text
	draw_string(font, Vector2(VIEW_W / 2 - 280, 540), "TIME LOOP", HORIZONTAL_ALIGNMENT_CENTER, 560, 72, COL_GOLD)
	draw_string(font, Vector2(VIEW_W / 2 - 280, 580), "Echoes of the Clockwork Vault", HORIZONTAL_ALIGNMENT_CENTER, 560, 28, COL_TEXT_DIM)
	# Begin button
	for b in title_buttons:
		var r = b["rect"]
		draw_rect(r, COL_PANEL)
		draw_rect(r, COL_GOLD, false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 44), b["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, COL_GOLD)
	# Hint
	draw_string(font, Vector2(0, 700), "Press ENTER or click BEGIN", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_TEXT_DIM)

func _draw_chapter(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	draw_string(font, Vector2(0, 100), "SELECT CHAPTER", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 48, COL_GOLD)
	draw_string(font, Vector2(0, 150), "Each chapter contains 6 levels of temporal puzzles", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_TEXT_DIM)
	for i in range(chapter_buttons.size()):
		var b = chapter_buttons[i]
		var r = b["rect"]
		draw_rect(r, COL_PANEL)
		draw_rect(r, COL_PANEL_EDGE, false, 3)
		draw_string(font, Vector2(r.position.x, r.position.y + 50), b["label"], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 36, COL_GOLD)
		var desc = ["Single Ghost Puzzles", "Twin Coordination", "Threefold Gates", "Four-Loop Orchestration"][i]
		draw_string(font, Vector2(r.position.x, r.position.y + 100), desc, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, COL_TEXT_DIM)
		draw_string(font, Vector2(r.position.x, r.position.y + 130), "Press %d" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 20, COL_TEXT_DIM)
	draw_string(font, Vector2(0, 700), "Press ESC to return to title", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_TEXT_DIM)

func _draw_play(font):
	var lvl = LEVELS[level_index]
	# Background
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Parallax background
	for i in range(8):
		var bx = (i * 180 + anim_time * 20) % (VIEW_W + 200) - 100
		draw_rect(Rect2(bx, 200 + i * 30, 120, 400), COL_BG2)
	# Platforms
	for p in lvl["platforms"]:
		draw_rect(p, COL_PANEL)
		draw_rect(Rect2(p.position.x, p.position.y, p.size.x, 6), COL_PANEL_EDGE)
	# Doors
	for i in range(lvl["doors"].size()):
		var d = lvl["doors"][i]
		if doors_open[i]:
			draw_texture_rect(DOOR_GATE, Rect2(d.position.x, d.position.y - 120, d.size.x, d.size.y + 120), false, Color(1, 1, 1, 0.3))
		else:
			draw_texture_rect(DOOR_GATE, Rect2(d.position.x, d.position.y - 120, d.size.x, d.size.y + 120), false)
	# Switches
	for i in range(lvl["switches"].size()):
		var sw = lvl["switches"][i]
		var tint = Color(1, 1, 1, 1) if switches_held[i] else Color(0.5, 0.5, 0.5, 1)
		draw_texture_rect(SWITCH_PLATE, Rect2(sw.x - 40, sw.y - 20, 80, 40), false, tint)
	# Exit crystal
	var exit_pos = lvl["exit"]
	var pulse = 1.0 + sin(anim_time * 4) * 0.1
	draw_texture_rect(EXIT_CRYSTAL, Rect2(exit_pos.x - 40 * pulse, exit_pos.y - 60 * pulse, 80 * pulse, 100 * pulse), false)
	# Ghosts
	for gi in range(ghosts.size()):
		var g = ghosts[gi]
		var idx = int(g["playhead"] * 30.0)
		if idx >= 0 and idx < g["frames"].size():
			var gp = g["frames"][idx]["pos"]
			var alpha = 0.4 + gi * 0.1
			draw_texture_rect(GHOST_PLAYER, Rect2(gp.x - 20, gp.y - 30, 40, 60), false, Color(0.6, 0.85, 1.0, alpha))
	# Player
	var pcol = COL_PLAYER
	if rewind_timer > 0:
		pcol = Color(1, 1, 1, 0.5)
	draw_rect(Rect2(player_pos.x - PLAYER_W / 2, player_pos.y - PLAYER_H / 2, PLAYER_W, PLAYER_H), pcol)
	draw_rect(Rect2(player_pos.x - PLAYER_W / 2, player_pos.y - PLAYER_H / 2, PLAYER_W, PLAYER_H), Color("#e8fbff"), false, 2)
	# Eyes
	draw_circle(Vector2(player_pos.x - 6 + player_facing * 4, player_pos.y - 10), 4, COL_BG)
	draw_circle(Vector2(player_pos.x + 6 + player_facing * 4, player_pos.y - 10), 4, COL_BG)
	# HUD
	_draw_hud(font, lvl)
	# Flash
	if flash_timer > 0:
		draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), Color(1, 1, 1, flash_timer * 0.8))
	# Rewind overlay
	if rewind_timer > 0:
		draw_string(font, Vector2(0, VIEW_H / 2), "REWINDING...", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color(1, 1, 1, rewind_timer * 1.5))

func _draw_hud(font, lvl):
	# Top bar
	draw_rect(Rect2(0, 0, VIEW_W, 80), Color(0.1, 0.15, 0.25, 0.9))
	draw_rect(Rect2(0, 78, VIEW_W, 2), COL_GOLD_DARK)
	# Timer
	var time_left = LOOP_SECONDS - loop_time
	var timer_col = COL_GOLD if time_left > 5 else COL_DANGER
	draw_string(font, Vector2(20, 50), "LOOP %d" % (loop_count + 1), HORIZONTAL_ALIGNMENT_LEFT, 200, 28, COL_TEXT)
	draw_string(font, Vector2(200, 50), "%.1fs" % time_left, HORIZONTAL_ALIGNMENT_LEFT, 200, 32, timer_col)
	# Timeline bar
	var bar_x = 420.0
	var bar_w = 500.0
	var bar_y = 30.0
	draw_rect(Rect2(bar_x, bar_y, bar_w, 20), COL_PANEL)
	draw_rect(Rect2(bar_x, bar_y, bar_w * (loop_time / LOOP_SECONDS), 20), COL_GOLD)
	# Ghost markers
	for gi in range(ghosts.size()):
		var g = ghosts[gi]
		var gx = bar_x + bar_w * (g["playhead"] / LOOP_SECONDS)
		draw_circle(Vector2(gx, bar_y + 10), 8, Color(0.6, 0.85, 1.0, 0.8))
	# Player marker
	var px = bar_x + bar_w * (loop_time / LOOP_SECONDS)
	draw_circle(Vector2(px, bar_y + 10), 10, COL_PLAYER)
	# Switch indicators
	var sx = 960.0
	for i in range(switches_held.size()):
		var col = COL_SWITCH_ON if switches_held[i] else COL_SWITCH_OFF
		draw_circle(Vector2(sx + i * 30, 40), 10, col)
	# Reset button
	draw_rect(reset_button, COL_PANEL)
	draw_rect(reset_button, COL_PANEL_EDGE, false, 2)
	draw_string(font, Vector2(reset_button.position.x, reset_button.position.y + 32), "RESET", HORIZONTAL_ALIGNMENT_CENTER, reset_button.size.x, 22, COL_TEXT)
	# Level name
	draw_string(font, Vector2(0, 110), lvl["name"], HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 24, COL_TEXT_DIM)
	# Controls hint
	draw_string(font, Vector2(0, 700), "A/D or Arrows to move  |  SPACE to jump  |  R to reset  |  ESC for menu", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, COL_TEXT_DIM)

func _draw_complete(font):
	draw_rect(Rect2(0, 0, VIEW_W, VIEW_H), COL_BG)
	# Celebration backdrop
	for i in range(20):
		var angle = i * TAU / 20 + anim_time * 0.5
		var dist = 200 + sin(anim_time * 2 + i) * 50
		var cx = VIEW_W / 2 + cos(angle) * dist
		var cy = 300 + sin(angle) * dist
		draw_circle(Vector2(cx, cy), 6, COL_GOLD)
	# Crystal
	draw_texture_rect(EXIT_CRYSTAL, Rect2(VIEW_W / 2 - 80, 100, 160, 200), false)
	draw_string(font, Vector2(0, 360), "LEVEL COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 56, COL_GOLD)
	draw_string(font, Vector2(0, 420), "Loops used: %d" % complete_loops, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_TEXT)
	draw_string(font, Vector2(0, 460), "Exit time: %.1fs" % complete_time, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 32, COL_TEXT)
	# Next button
	draw_rect(next_button, COL_PANEL)
	draw_rect(next_button, COL_GOLD, false, 3)
	draw_string(font, Vector2(next_button.position.x, next_button.position.y + 44), "NEXT LEVEL", HORIZONTAL_ALIGNMENT_CENTER, next_button.size.x, 28, COL_GOLD)
	# Menu button
	draw_rect(menu_button, COL_PANEL)
	draw_rect(menu_button, COL_PANEL_EDGE, false, 2)
	draw_string(font, Vector2(menu_button.position.x, menu_button.position.y + 38), "CHAPTER MENU", HORIZONTAL_ALIGNMENT_CENTER, menu_button.size.x, 24, COL_TEXT)
	draw_string(font, Vector2(0, 700), "Press ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, COL_TEXT_DIM)