extends Node2D

const SKATER = preload("res://assets/authored/skater.svg")
const RAIL = preload("res://assets/authored/rail.svg")
const RAMP = preload("res://assets/authored/ramp.svg")
const BADGE = preload("res://assets/authored/title_badge.svg")

const W = 1280.0
const H = 720.0
const GROUND_Y = 560.0

const COL_BG = Color("#141a2b")
const COL_BG2 = Color("#1f2a44")
const COL_INK = Color("#0d1018")
const COL_PAPER = Color("#f4ecd8")
const COL_ORANGE = Color("#ff5a3c")
const COL_YELLOW = Color("#ffd23f")
const COL_TEAL = Color("#2ee6c8")
const COL_PURPLE = Color("#8a5cf6")
const COL_GREY = Color("#5c6875")

enum State { TITLE, PARK_SELECT, PLAY, RESULT, EDITOR }

var state = State.TITLE
var t = 0.0
var font: Font

# Skater physics
var sk_x = 200.0
var sk_vx = 0.0
var sk_y = GROUND_Y
var sk_vy = 0.0
var on_ground = true
var facing = 1.0
var roll_phase = 0.0

# Combo
var combo_tricks: Array = []
var combo_score = 0
var multiplier = 1
var combo_active = false
var combo_timer = 0.0
var last_trick_name = ""
var last_trick_timer = 0.0
var bail_timer = 0.0
var bail_flash = 0.0

# Grind
var grinding = false
var grind_rail = -1
var grind_timer = 0.0

# Air
var in_air = false
var air_time = 0.0
var grab_held = false
var air_trick_done = false

# Parks
var parks = [
	{"name": "Street Course", "desc": "Rails, ledges, stairs", "unlocked": true, "target": 8000},
	{"name": "Vert Ramp", "desc": "Half-pipes and bowls", "unlocked": false, "target": 12000},
	{"name": "Mega Park", "desc": "Everything combined", "unlocked": false, "target": 20000},
]
var current_park = 0
var park_rails: Array = []
var park_ramps: Array = []
var park_ledges: Array = []

# Career
var best_score = 0
var total_score = 0
var goals_done: Array = []
var goals = [
	{"text": "Score 3,000 in one combo", "done": false},
	{"text": "Land a kickflip", "done": false},
	{"text": "Grind a rail", "done": false},
]

# Editor
var editor_items: Array = []
var editor_sel = 0
var editor_grid = 40.0

# UI
var buttons: Array = []
var hover_btn = -1
var toast = ""
var toast_timer = 0.0
var particles: Array = []

func _ready():
	font = ThemeDB.fallback_font
	randomize()
	_setup_park(0)
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			_load_scenario(args[i + 1])

func _load_scenario(id):
	if id == "play_street":
		state = State.PLAY
		_setup_park(0)
	elif id == "play_vert":
		state = State.PLAY
		parks[1].unlocked = true
		_setup_park(1)
	elif id == "park_select":
		state = State.PARK_SELECT
	elif id == "editor":
		state = State.EDITOR
	elif id == "result":
		state = State.RESULT
		best_score = 12400
		total_score = 12400
	elif id == "combo":
		state = State.PLAY
		_setup_park(0)
		sk_x = 400.0
		sk_vx = 260.0
		combo_active = true
		combo_tricks = ["Ollie", "Kickflip"]
		combo_score = 1200
		multiplier = 3

func _setup_park(idx):
	current_park = idx
	park_rails.clear()
	park_ramps.clear()
	park_ledges.clear()
	sk_x = 200.0
	sk_vx = 0.0
	sk_y = GROUND_Y
	sk_vy = 0.0
	on_ground = true
	in_air = false
	grinding = false
	combo_active = false
	combo_tricks.clear()
	combo_score = 0
	multiplier = 1
	if idx == 0:
		park_rails = [Vector2(520, 470), Vector2(880, 470)]
		park_ramps = [Vector2(700, 560)]
		park_ledges = [Vector2(340, 520)]
	elif idx == 1:
		park_rails = [Vector2(640, 420)]
		park_ramps = [Vector2(400, 560), Vector2(900, 560)]
		park_ledges = []
	else:
		park_rails = [Vector2(480, 460), Vector2(820, 460), Vector2(1080, 460)]
		park_ramps = [Vector2(300, 560), Vector2(700, 560), Vector2(1000, 560)]
		park_ledges = [Vector2(600, 520)]

func _process(delta):
	t += delta
	if toast_timer > 0:
		toast_timer -= delta
	if last_trick_timer > 0:
		last_trick_timer -= delta
	if bail_flash > 0:
		bail_flash -= delta
	_update_particles(delta)
	if state == State.PLAY:
		_update_play(delta)
	queue_redraw()

func _update_particles(delta):
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.pos += p.vel * delta
		p.vel.y += 400 * delta
		p.life -= delta
		if p.life <= 0:
			particles.remove_at(i)

func _spawn_particles(pos, color, count):
	for i in range(count):
		var p = {"pos": pos, "vel": Vector2(randf_range(-160, 160), randf_range(-260, -60)), "life": randf_range(0.4, 0.9), "color": color}
		particles.append(p)

func _update_play(delta):
	# Horizontal movement
	var accel = 0.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		accel = 900.0
		facing = 1.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		accel = -900.0
		facing = -1.0
	sk_vx += accel * delta
	sk_vx *= 0.985
	sk_vx = clamp(sk_vx, -520.0, 520.0)
	sk_x += sk_vx * delta
	sk_x = clamp(sk_x, 60.0, W - 60.0)
	roll_phase += abs(sk_vx) * delta * 0.02

	# Vertical / air
	if in_air:
		air_time += delta
		sk_vy += 1400.0 * delta
		sk_y += sk_vy * delta
		if sk_y >= GROUND_Y:
			sk_y = GROUND_Y
			sk_vy = 0.0
			in_air = false
			_land()
	else:
		sk_y = GROUND_Y

	# Grind
	if grinding:
		grind_timer += delta
		sk_vx *= 0.99
		if grind_timer > 1.6 or not Input.is_key_pressed(KEY_DOWN) and not Input.is_key_pressed(KEY_S):
			_end_grind()

	# Combo timer
	if combo_active:
		combo_timer -= delta
		if combo_timer <= 0 and not in_air and not grinding:
			_bank_combo()

	# Check rail proximity for grind
	if not grinding and not in_air and on_ground:
		for i in range(park_rails.size()):
			var r = park_rails[i]
			if abs(sk_x - r.x) < 50 and abs(sk_y - r.y) < 60:
				if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
					_start_grind(i)

func _start_grind(idx):
	grinding = true
	grind_rail = idx
	grind_timer = 0.0
	sk_y = park_rails[idx].y - 20
	_add_trick("50-50 Grind")
	_spawn_particles(Vector2(sk_x, sk_y + 20), COL_YELLOW, 8)

func _end_grind():
	grinding = false
	sk_y = GROUND_Y
	combo_timer = 1.2

func _land():
	if in_air:
		if air_trick_done:
			combo_timer = 1.5
		else:
			# landed without trick - small combo
			combo_timer = 1.0
		air_trick_done = false
		grab_held = false
		_spawn_particles(Vector2(sk_x, GROUND_Y), COL_TEAL, 6)

func _add_trick(name):
	last_trick_name = name
	last_trick_timer = 1.4
	combo_active = true
	combo_timer = 1.6
	combo_tricks.append(name)
	multiplier = min(combo_tricks.size(), 8)
	var base = 200 + combo_tricks.size() * 150
	combo_score += base * multiplier
	_spawn_particles(Vector2(sk_x, sk_y - 40), COL_ORANGE, 10)

func _bank_combo():
	if combo_score > 0:
		total_score += combo_score
		if total_score > best_score:
			best_score = total_score
		toast = "BANKED +%d" % combo_score
		toast_timer = 1.5
		_check_goals()
	combo_active = false
	combo_tricks.clear()
	combo_score = 0
	multiplier = 1

func _bail():
	bail_flash = 0.6
	bail_timer = 0.8
	combo_active = false
	combo_tricks.clear()
	combo_score = 0
	multiplier = 1
	in_air = false
	grinding = false
	sk_y = GROUND_Y
	sk_vy = 0.0
	toast = "BAILED!"
	toast_timer = 1.2
	_spawn_particles(Vector2(sk_x, GROUND_Y), COL_ORANGE, 16)

func _check_goals():
	if not goals[0].done and combo_score >= 3000:
		goals[0].done = true
		toast = "GOAL: Big Combo!"
		toast_timer = 2.0
	if not goals[2].done and grinding:
		goals[2].done = true
	if total_score >= parks[current_park].target:
		if current_park + 1 < parks.size():
			parks[current_park + 1].unlocked = true

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		_handle_click(event.position, event.button_index)
	elif event is InputEventMouseMotion:
		_update_hover(event.position)

func _handle_key(k):
	if state == State.TITLE:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.PARK_SELECT
	elif state == State.PARK_SELECT:
		if k == KEY_ENTER or k == KEY_SPACE:
			_setup_park(current_park)
			state = State.PLAY
		elif k == KEY_LEFT or k == KEY_A:
			current_park = max(0, current_park - 1)
		elif k == KEY_RIGHT or k == KEY_D:
			current_park = min(parks.size() - 1, current_park + 1)
		elif k == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.PLAY:
		_handle_play_key(k)
	elif state == State.RESULT:
		if k == KEY_ENTER or k == KEY_SPACE:
			state = State.PARK_SELECT
		elif k == KEY_ESCAPE:
			state = State.TITLE
	elif state == State.EDITOR:
		if k == KEY_ESCAPE:
			state = State.TITLE
		elif k == KEY_1:
			editor_sel = 0
		elif k == KEY_2:
			editor_sel = 1
		elif k == KEY_3:
			editor_sel = 2
		elif k == KEY_ENTER:
			state = State.PLAY

func _handle_play_key(k):
	if k == KEY_ESCAPE:
		state = State.PARK_SELECT
		return
	if k == KEY_SPACE:
		# Ollie / jump
		if on_ground and not in_air and not grinding:
			in_air = true
			sk_vy = -620.0
			on_ground = false
			air_time = 0.0
			air_trick_done = false
			_add_trick("Ollie")
		return
	if k == KEY_J or k == KEY_1:
		# Kickflip
		if in_air and not air_trick_done:
			_add_trick("Kickflip")
			air_trick_done = true
			goals[1].done = true
		elif on_ground and not grinding:
			_add_trick("Kickflip")
		return
	if k == KEY_K or k == KEY_2:
		# Heelflip
		if in_air and not air_trick_done:
			_add_trick("Heelflip")
			air_trick_done = true
		elif on_ground and not grinding:
			_add_trick("Heelflip")
		return
	if k == KEY_L or k == KEY_3:
		# Shove-it
		if in_air and not air_trick_done:
			_add_trick("Pop Shove-it")
			air_trick_done = true
		elif on_ground and not grinding:
			_add_trick("Pop Shove-it")
		return
	if k == KEY_DOWN or k == KEY_S:
		# Manual / grind
		if on_ground and not grinding and not in_air:
			_add_trick("Manual")
		return

func _handle_click(pos, btn):
	if btn != MOUSE_BUTTON_LEFT:
		return
	for b in buttons:
		if b.rect.has_point(pos):
			_activate_button(b.id)
			return

func _activate_button(id):
	if id == "play":
		state = State.PARK_SELECT
	elif id == "editor":
		state = State.EDITOR
	elif id == "back":
		state = State.TITLE
	elif id.begins_with("park_"):
		var idx = int(id.substr(5))
		if parks[idx].unlocked:
			current_park = idx
			_setup_park(idx)
			state = State.PLAY
	elif id == "start":
		_setup_park(current_park)
		state = State.PLAY
	elif id == "result_ok":
		state = State.PARK_SELECT
	elif id == "editor_play":
		state = State.PLAY
	elif id.begins_with("edit_"):
		editor_sel = int(id.substr(5))

func _update_hover(pos):
	hover_btn = -1
	for i in range(buttons.size()):
		if buttons[i].rect.has_point(pos):
			hover_btn = i
			return

func _draw():
	buttons.clear()
	if state == State.TITLE:
		_draw_title()
	elif state == State.PARK_SELECT:
		_draw_park_select()
	elif state == State.PLAY:
		_draw_play()
	elif state == State.RESULT:
		_draw_result()
	elif state == State.EDITOR:
		_draw_editor()
	_draw_toast()
	_draw_particles()

func _draw_title():
	# Background gradient
	draw_rect(Rect2(0, 0, W, H), COL_BG)
	# Half-pipe silhouette
	var pipe_pts = PackedVector2Array()
	for i in range(41):
		var x = i / 40.0 * W
		var y = 380 + sin(i / 40.0 * PI) * -180
		pipe_pts.append(Vector2(x, y))
	draw_colored_polygon(pipe_pts, COL_BG2)
	# Graffiti splashes
	for i in range(6):
		var cx = 100 + i * 200
		var cy = 200 + sin(t * 0.5 + i) * 30
		draw_circle(Vector2(cx, cy), 60 + sin(t + i) * 10, Color(COL_PURPLE, 0.15))
	# Badge
	draw_texture_rect(BADGE, Rect2(W/2 - 180, 60, 360, 360), false)
	# Title text
	var title = "GRINDLINE"
	var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	draw_string(font, Vector2(W/2 - tw/2 + 4, 480), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, COL_INK)
	draw_string(font, Vector2(W/2 - tw/2, 476), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, COL_YELLOW)
	var sub = "SKATE PARK"
	var sw = font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	draw_string(font, Vector2(W/2 - sw/2, 530), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_TEAL)
	# Play button (wheel shaped)
	var btn_rect = Rect2(W/2 - 120, 570, 240, 80)
	draw_circle(Vector2(W/2, 610), 44, COL_ORANGE)
	draw_circle(Vector2(W/2, 610), 44, COL_INK, false, 4)
	draw_circle(Vector2(W/2, 610), 14, COL_INK)
	var pt = "PLAY"
	var pw = font.get_string_size(pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
	draw_string(font, Vector2(W/2 - pw/2, 622), pt, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_PAPER)
	buttons.append({"rect": btn_rect, "id": "play"})
	# Editor button
	var er = Rect2(W/2 - 100, 660, 200, 44)
	draw_rect(er, COL_BG2)
	draw_rect(er, COL_TEAL, false, 3)
	var et = "PARK EDITOR"
	var ew = font.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(W/2 - ew/2, 690), et, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEAL)
	buttons.append({"rect": er, "id": "editor"})
	# Hint
	draw_string(font, Vector2(40, 700), "ENTER to start", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_GREY)

func _draw_park_select():
	draw_rect(Rect2(0, 0, W, H), COL_BG)
	draw_rect(Rect2(0, 0, W, 90), COL_BG2)
	draw_string(font, Vector2(40, 60), "SELECT PARK", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, COL_YELLOW)
	draw_string(font, Vector2(W - 260, 60), "BEST: %d" % best_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_TEAL)
	for i in range(parks.size()):
		var p = parks[i]
		var x = 80 + i * 380
		var y = 160
		var r = Rect2(x, y, 340, 380)
		var sel = (i == current_park)
		draw_rect(r, COL_BG2 if not sel else Color("#2a3a5c"))
		draw_rect(r, COL_YELLOW if sel else COL_GREY, false, 4 if sel else 2)
		# Park illustration
		if i == 0:
			draw_texture_rect(RAIL, Rect2(x + 50, y + 60, 240, 120), false)
		elif i == 1:
			draw_texture_rect(RAMP, Rect2(x + 40, y + 50, 260, 160), false)
		else:
			draw_texture_rect(RAMP, Rect2(x + 20, y + 50, 160, 100), false)
			draw_texture_rect(RAIL, Rect2(x + 180, y + 80, 140, 70), false)
		draw_string(font, Vector2(x + 20, y + 240), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_PAPER)
		draw_string(font, Vector2(x + 20, y + 280), p.desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_GREY)
		draw_string(font, Vector2(x + 20, y + 320), "Target: %d" % p.target, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_TEAL)
		if not p.unlocked:
			draw_rect(r, Color(0, 0, 0, 0.6))
			draw_string(font, Vector2(x + 100, y + 200), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_ORANGE)
		buttons.append({"rect": r, "id": "park_%d" % i})
	# Start button
	var sr = Rect2(W/2 - 140, 580, 280, 70)
	draw_rect(sr, COL_ORANGE)
	draw_rect(sr, COL_INK, false, 4)
	var st = "SKATE!"
	var sw = font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
	draw_string(font, Vector2(W/2 - sw/2, 626), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, COL_PAPER)
	buttons.append({"rect": sr, "id": "start"})
	# Back
	var br = Rect2(40, 660, 160, 44)
	draw_rect(br, COL_BG2)
	draw_rect(br, COL_GREY, false, 2)
	draw_string(font, Vector2(70, 690), "BACK", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_PAPER)
	buttons.append({"rect": br, "id": "back"})
	# Goals panel
	draw_rect(Rect2(40, 100, 300, 40), COL_BG2)
	draw_string(font, Vector2(50, 128), "CAREER GOALS", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_YELLOW)
	for i in range(goals.size()):
		var g = goals[i]
		var gy = 150 + i * 30
		var mark = "[X]" if g.done else "[ ]"
		draw_string(font, Vector2(50, gy), mark + " " + g.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_TEAL if g.done else COL_GREY)

func _draw_play():
	# Sky gradient
	draw_rect(Rect2(0, 0, W, GROUND_Y), COL_BG)
	draw_rect(Rect2(0, GROUND_Y, W, H - GROUND_Y), Color("#2a2018"))
	# Sun
	draw_circle(Vector2(1100, 120), 70, Color(COL_YELLOW, 0.3))
	draw_circle(Vector2(1100, 120), 50, COL_YELLOW)
	# Distant buildings
	for i in range(8):
		var bx = i * 170
		var bh = 100 + (i * 37) % 120
		draw_rect(Rect2(bx, GROUND_Y - bh, 140, bh), COL_BG2)
	# Ground line
	draw_rect(Rect2(0, GROUND_Y, W, 6), COL_GREY)
	# Ledges
	for l in park_ledges:
		draw_rect(Rect2(l.x - 60, l.y, 120, 40), COL_GREY)
		draw_rect(Rect2(l.x - 60, l.y, 120, 8), COL_TEAL)
	# Ramps
	for r in park_ramps:
		draw_texture_rect(RAMP, Rect2(r.x - 130, r.y - 160, 260, 160), false)
	# Rails
	for r in park_rails:
		draw_texture_rect(RAIL, Rect2(r.x - 120, r.y - 60, 240, 120), false)
	# Skater
	var sk_pos = Vector2(sk_x, sk_y - 100)
	if bail_flash > 0:
		sk_pos += Vector2(randf_range(-6, 6), randf_range(-6, 6))
	var sk_rect = Rect2(sk_pos.x - 40, sk_pos.y, 80, 100)
	draw_set_transform(sk_pos + Vector2(0, 50), 0, Vector2(facing, 1))
	draw_texture_rect(SKATER, Rect2(-40, -50, 80, 100), false)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# HUD
	_draw_hud()
	# Combo display
	if combo_active:
		_draw_combo()
	# Trick popup
	if last_trick_timer > 0:
		var alpha = min(1.0, last_trick_timer * 2)
		var tw = font.get_string_size(last_trick_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string(font, Vector2(W/2 - tw/2, 200), last_trick_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(COL_YELLOW, alpha))
	# Controls hint
	draw_string(font, Vector2(40, H - 20), "A/D move  SPACE ollie  J/K/L tricks  S grind/manual  ESC back", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, COL_GREY)

func _draw_hud():
	# Top bar
	draw_rect(Rect2(0, 0, W, 70), Color(COL_INK, 0.85))
	draw_rect(Rect2(0, 70, W, 4), COL_ORANGE)
	draw_string(font, Vector2(30, 46), "SCORE: %d" % total_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, COL_YELLOW)
	draw_string(font, Vector2(400, 46), "BEST: %d" % best_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_TEAL)
	draw_string(font, Vector2(700, 46), parks[current_park].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, COL_PAPER)
	# Speed meter
	var spd = abs(sk_vx) / 520.0
	draw_rect(Rect2(1000, 20, 240, 30), COL_BG2)
	draw_rect(Rect2(1000, 20, 240 * spd, 30), COL_ORANGE)
	draw_rect(Rect2(1000, 20, 240, 30), COL_GREY, false, 2)
	draw_string(font, Vector2(1010, 42), "SPEED", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_PAPER)

func _draw_combo():
	var cx = W - 280
	var cy = 100
	draw_rect(Rect2(cx, cy, 250, 140), Color(COL_INK, 0.9))
	draw_rect(Rect2(cx, cy, 250, 140), COL_ORANGE, false, 3)
	draw_string(font, Vector2(cx + 15, cy + 35), "COMBO x%d" % multiplier, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_YELLOW)
	draw_string(font, Vector2(cx + 15, cy + 70), "%d pts" % combo_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_TEAL)
	# Timer bar
	var ratio = clamp(combo_timer / 1.6, 0, 1)
	draw_rect(Rect2(cx + 15, cy + 90, 220, 16), COL_BG2)
	draw_rect(Rect2(cx + 15, cy + 90, 220 * ratio, 16), COL_ORANGE if ratio > 0.3 else COL_ORANGE)
	# Trick list
	var ty = cy + 130
	for i in range(min(combo_tricks.size(), 3)):
		draw_string(font, Vector2(cx + 15, ty + i * 22), combo_tricks[combo_tricks.size() - 1 - i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, COL_PAPER)

func _draw_result():
	draw_rect(Rect2(0, 0, W, H), COL_BG)
	draw_rect(Rect2(0, 0, W, 120), COL_BG2)
	draw_string(font, Vector2(W/2 - 200, 80), "SESSION COMPLETE", HORIZONTAL_ALIGNMENT_LEFT, -1, 48, COL_YELLOW)
	draw_texture_rect(BADGE, Rect2(W/2 - 100, 140, 200, 200), false)
	draw_string(font, Vector2(W/2 - 150, 400), "SCORE: %d" % total_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_TEAL)
	draw_string(font, Vector2(W/2 - 150, 450), "BEST: %d" % best_score, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, COL_PAPER)
	var okr = Rect2(W/2 - 120, 520, 240, 70)
	draw_rect(okr, COL_ORANGE)
	draw_rect(okr, COL_INK, false, 4)
	draw_string(font, Vector2(W/2 - 60, 566), "CONTINUE", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, COL_PAPER)
	buttons.append({"rect": okr, "id": "result_ok"})

func _draw_editor():
	draw_rect(Rect2(0, 0, W, H), COL_BG)
	draw_rect(Rect2(0, 0, W, 80), COL_BG2)
	draw_string(font, Vector2(40, 54), "PARK EDITOR", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, COL_YELLOW)
	# Grid
	for gx in range(0, int(W), int(editor_grid)):
		draw_line(Vector2(gx, 80), Vector2(gx, H - 100), Color(COL_GREY, 0.2), 1)
	for gy in range(80, int(H - 100), int(editor_grid)):
		draw_line(Vector2(0, gy), Vector2(W, gy), Color(COL_GREY, 0.2), 1)
	# Placed items
	for item in editor_items:
		if item.type == 0:
			draw_texture_rect(RAIL, Rect2(item.pos.x - 60, item.pos.y - 30, 120, 60), false)
		elif item.type == 1:
			draw_texture_rect(RAMP, Rect2(item.pos.x - 65, item.pos.y - 80, 130, 80), false)
		else:
			draw_rect(Rect2(item.pos.x - 40, item.pos.y - 20, 80, 40), COL_GREY)
	# Palette
	var py = H - 90
	draw_rect(Rect2(0, py, W, 90), COL_BG2)
	var names = ["RAIL", "RAMP", "LEDGE"]
	for i in range(3):
		var pr = Rect2(40 + i * 200, py + 15, 180, 60)
		var sel = (i == editor_sel)
		draw_rect(pr, COL_ORANGE if sel else COL_BG)
		draw_rect(pr, COL_YELLOW if sel else COL_GREY, false, 3)
		draw_string(font, Vector2(pr.position.x + 20, pr.position.y + 40), names[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_PAPER)
		buttons.append({"rect": pr, "id": "edit_%d" % i})
	# Play button
	var plr = Rect2(W - 240, py + 15, 200, 60)
	draw_rect(plr, COL_TEAL)
	draw_string(font, Vector2(plr.position.x + 40, plr.position.y + 40), "SKATE IT", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, COL_INK)
	buttons.append({"rect": plr, "id": "editor_play"})
	draw_string(font, Vector2(40, 120), "Click grid to place. 1/2/3 select. ENTER to skate.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, COL_GREY)

func _draw_toast():
	if toast_timer > 0:
		var alpha = min(1.0, toast_timer * 2)
		var tw = font.get_string_size(toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_rect(Rect2(W/2 - tw/2 - 20, 280, tw + 40, 60), Color(COL_INK, alpha * 0.9))
		draw_string(font, Vector2(W/2 - tw/2, 322), toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(COL_YELLOW, alpha))

func _draw_particles():
	for p in particles:
		var a = clamp(p.life, 0, 1)
		draw_circle(p.pos, 6 * a, Color(p.color, a))
