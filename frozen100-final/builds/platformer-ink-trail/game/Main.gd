extends Node2D

const FONT_SIZE = 24
const TITLE_SIZE = 64
const GRAVITY = 1800.0
const MOVE_SPEED = 320.0
const JUMP_VEL = -680.0
const INK_DELAY = 1.0
const INK_MAX = 100.0
const INK_DRAIN = 14.0
const TRAIL_LIFE = 6.0
const PLAYER_W = 34.0
const PLAYER_H = 44.0

var font: Font
var state = "title"
var t = 0.0
var world_index = 0
var level_index = 0
var selected_world = 0
var selected_level = 0
var stars = {}
var player_pos = Vector2(200, 400)
var player_vel = Vector2.ZERO
var on_ground = false
var ink = INK_MAX
var ink_used = 0.0
var level_time = 0.0
var trail = []
var platforms = []
var wells = []
var exit_pos = Vector2(1100, 400)
var level_w = 1280
var level_h = 720
var keys = {}
var jump_pressed = false
var level_complete = false
var complete_timer = 0.0
var earned_stars = 0
var wind = 0.0
var erasers = []
var timed_ink = false
var color_ink = ""
var color_surfaces = []
var title_drops = []
var rng = RandomNumberGenerator.new()

var spirit_tex: Texture2D
var well_tex: Texture2D
var exit_tex: Texture2D
var drop_tex: Texture2D

func _ready():
	font = ThemeDB.fallback_font
	spirit_tex = preload("res://assets/authored/ink_spirit.svg")
	well_tex = preload("res://assets/authored/ink_well.svg")
	exit_tex = preload("res://assets/authored/exit_gate.svg")
	drop_tex = preload("res://assets/authored/ink_drop.svg")
	rng.seed = 12345
	for i in range(12):
		title_drops.append({"x": rng.randf_range(100, 1180), "y": rng.randf_range(-200, 0), "v": rng.randf_range(80, 200), "s": rng.randf_range(0.3, 0.8)})
	var args = OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			var sc = args[i + 1]
			if sc == "level1":
				state = "play"
				world_index = 0
				level_index = 0
				load_level()
			elif sc == "world_select":
				state = "world_select"
			elif sc == "level_complete":
				state = "play"
				world_index = 0
				level_index = 0
				load_level()
				level_complete = true
				earned_stars = 3
				complete_timer = 0.0

func _input(event):
	if event is InputEventKey:
		if event.pressed:
			keys[event.keycode] = true
			if event.keycode == KEY_SPACE or event.keycode == KEY_UP or event.keycode == KEY_W:
				jump_pressed = true
			if event.keycode == KEY_ENTER:
				handle_enter()
			if event.keycode == KEY_ESCAPE:
				if state == "play":
					state = "world_select"
				elif state == "world_select":
					state = "title"
			if state == "world_select":
				if event.keycode == KEY_RIGHT:
					selected_world = min(5, selected_world + 1)
				elif event.keycode == KEY_LEFT:
					selected_world = max(0, selected_world - 1)
				elif event.keycode == KEY_DOWN:
					selected_level = min(5, selected_level + 1)
				elif event.keycode == KEY_UP:
					selected_level = max(0, selected_level - 1)
		else:
			keys[event.keycode] = false

func handle_enter():
	if state == "title":
		state = "world_select"
	elif state == "world_select":
		world_index = selected_world
		level_index = selected_level
		state = "play"
		load_level()
	elif state == "play" and level_complete:
		state = "world_select"

func load_level():
	player_pos = Vector2(120, 500)
	player_vel = Vector2.ZERO
	ink = INK_MAX
	ink_used = 0.0
	level_time = 0.0
	trail.clear()
	platforms.clear()
	wells.clear()
	erasers.clear()
	level_complete = false
	complete_timer = 0.0
	earned_stars = 0
	wind = 0.0
	timed_ink = false
	color_ink = ""
	color_surfaces.clear()
	var w = world_index
	var l = level_index
	# Base ground
	platforms.append({"rect": Rect2(0, 620, 300, 100), "solid": true, "color": Color(0.25, 0.3, 0.4)})
	platforms.append({"rect": Rect2(980, 620, 300, 100), "solid": true, "color": Color(0.25, 0.3, 0.4)})
	exit_pos = Vector2(1120, 560)
	if w == 0:
		if l == 0:
			platforms.append({"rect": Rect2(400, 500, 120, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
			wells.append({"pos": Vector2(200, 580), "used": false})
		elif l == 1:
			platforms.append({"rect": Rect2(500, 450, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
			wells.append({"pos": Vector2(200, 580), "used": false})
			wells.append({"pos": Vector2(700, 580), "used": false})
		else:
			platforms.append({"rect": Rect2(450, 480, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
			platforms.append({"rect": Rect2(700, 400, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
			wells.append({"pos": Vector2(200, 580), "used": false})
	elif w == 1:
		wind = 120.0
		platforms.append({"rect": Rect2(450, 480, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
		wells.append({"pos": Vector2(200, 580), "used": false})
	elif w == 2:
		erasers.append({"rect": Rect2(500, 300, 80, 80), "phase": 0.0})
		platforms.append({"rect": Rect2(450, 480, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
		wells.append({"pos": Vector2(200, 580), "used": false})
	elif w == 3:
		color_ink = "red"
		color_surfaces.append(Rect2(400, 400, 200, 20))
		platforms.append({"rect": Rect2(400, 400, 200, 20), "solid": true, "color": Color(0.7, 0.2, 0.2)})
		wells.append({"pos": Vector2(200, 580), "used": false})
	elif w == 4:
		timed_ink = true
		platforms.append({"rect": Rect2(450, 480, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
		wells.append({"pos": Vector2(200, 580), "used": false})
	else:
		wind = 80.0
		timed_ink = true
		erasers.append({"rect": Rect2(600, 300, 80, 80), "phase": 0.0})
		platforms.append({"rect": Rect2(450, 480, 100, 20), "solid": true, "color": Color(0.3, 0.35, 0.45)})
		wells.append({"pos": Vector2(200, 580), "used": false})

func _process(delta):
	t += delta
	if state == "title":
		for d in title_drops:
			d.y += d.v * delta
			if d.y > 720:
				d.y = -50
				d.x = rng.randf_range(100, 1180)
	elif state == "play":
		if level_complete:
			complete_timer += delta
		else:
			update_play(delta)
	queue_redraw()

func update_play(delta):
	level_time += delta
	var move = 0.0
	if keys.get(KEY_RIGHT, false) or keys.get(KEY_D, false):
		move += 1.0
	if keys.get(KEY_LEFT, false) or keys.get(KEY_A, false):
		move -= 1.0
	player_vel.x = move * MOVE_SPEED
	if jump_pressed and on_ground:
		player_vel.y = JUMP_VEL
		on_ground = false
	jump_pressed = false
	player_vel.y += GRAVITY * delta
	player_pos.x += player_vel.x * delta
	player_pos.y += player_vel.y * delta
	player_pos.x = clamp(player_pos.x, PLAYER_W / 2, level_w - PLAYER_W / 2)
	on_ground = false
	var pr = Rect2(player_pos.x - PLAYER_W / 2, player_pos.y - PLAYER_H / 2, PLAYER_W, PLAYER_H)
	for p in platforms:
		var r = p.rect
		if pr.intersects(r):
			if player_vel.y > 0 and pr.position.y + pr.size.y - player_vel.y * delta <= r.position.y + 4:
				player_pos.y = r.position.y - PLAYER_H / 2
				player_vel.y = 0
				on_ground = true
			elif player_vel.y < 0 and pr.position.y - player_vel.y * delta >= r.position.y + r.size.y - 4:
				player_pos.y = r.position.y + r.size.y + PLAYER_H / 2
				player_vel.y = 0
	for tr in trail:
		if tr.state == "solid":
			var r = tr.rect
			if pr.intersects(r):
				if player_vel.y > 0 and pr.position.y + pr.size.y - player_vel.y * delta <= r.position.y + 4:
					player_pos.y = r.position.y - PLAYER_H / 2
					player_vel.y = 0
					on_ground = true
				elif player_vel.y < 0 and pr.position.y - player_vel.y * delta >= r.position.y + r.size.y - 4:
					player_pos.y = r.position.y + r.size.y + PLAYER_H / 2
					player_vel.y = 0
	# Ink trail creation
	if ink > 0 and (abs(player_vel.x) > 10 or not on_ground):
		var drain = INK_DRAIN * delta
		ink = max(0, ink - drain)
		ink_used += drain
		var tr = {"pos": player_pos + Vector2(0, PLAYER_H / 2), "age": 0.0, "state": "wet", "rect": Rect2(player_pos.x - 20, player_pos.y + PLAYER_H / 2 - 6, 40, 12), "color": color_ink}
		trail.append(tr)
	# Update trail
	var to_remove = []
	for i in range(trail.size()):
		var tr = trail[i]
		tr.age += delta
		if tr.state == "wet":
			if wind != 0:
				tr.pos.x += wind * delta
				tr.rect.position.x += wind * delta
			if tr.age >= INK_DELAY:
				tr.state = "solid"
				if timed_ink:
					tr.state = "timed"
					tr.timer = TRAIL_LIFE
		elif tr.state == "timed":
			tr.timer -= delta
			if tr.timer <= 0:
				to_remove.append(i)
	# Erasers
	for e in erasers:
		e.phase += delta
		var er = e.rect
		for i in range(trail.size()):
			if trail[i].state != "wet" and er.intersects(trail[i].rect):
				to_remove.append(i)
	to_remove.sort()
	to_remove.reverse()
	for i in to_remove:
		if i < trail.size():
			trail.remove_at(i)
	# Wells
	for w in wells:
		if not w.used:
			var wr = Rect2(w.pos.x - 30, w.pos.y - 30, 60, 60)
			if pr.intersects(wr):
				ink = INK_MAX
				w.used = true
	# Exit
	var exr = Rect2(exit_pos.x - 40, exit_pos.y - 60, 80, 120)
	if pr.intersects(exr):
		level_complete = true
		complete_timer = 0.0
		var eff = ink_used / INK_MAX
		if eff < 0.4:
			earned_stars = 3
		elif eff < 0.7:
			earned_stars = 2
		else:
			earned_stars = 1
		var key = "%d_%d" % [world_index, level_index]
		stars[key] = max(stars.get(key, 0), earned_stars)

func _draw():
	if state == "title":
		draw_title()
	elif state == "world_select":
		draw_world_select()
	elif state == "play":
		draw_play()

func draw_title():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.08, 0.14))
	for i in range(20):
		var y = i * 40
		draw_rect(Rect2(0, y, 1280, 2), Color(0.08, 0.12, 0.2, 0.5))
	for d in title_drops:
		draw_texture_rect(drop_tex, Rect2(d.x, d.y, 40 * d.s, 54 * d.s), false)
	draw_texture_rect(spirit_tex, Rect2(560, 180, 160, 190), false)
	var f = font
	draw_string(f, Vector2(0, 130), "INK TRAIL", HORIZONTAL_ALIGNMENT_CENTER, 1280, TITLE_SIZE, Color(0.65, 0.85, 1.0))
	draw_string(f, Vector2(0, 170), "Draw your path through the void", HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.5, 0.65, 0.8))
	var pulse = 0.6 + 0.4 * sin(t * 3.0)
	draw_string(f, Vector2(0, 480), "Press ENTER to begin", HORIZONTAL_ALIGNMENT_CENTER, 1280, 32, Color(1, 1, 1, pulse))
	draw_string(f, Vector2(0, 540), "Move: A/D or Arrows   Jump: SPACE/W/UP", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.5, 0.6, 0.7))
	draw_string(f, Vector2(0, 580), "Leave ink trails that solidify into platforms", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.5, 0.6, 0.7))

func draw_world_select():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.08, 0.14))
	var f = font
	draw_string(f, Vector2(0, 70), "SELECT WORLD", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color(0.65, 0.85, 1.0))
	var world_names = ["Dawn Springs", "Windy Hollow", "Eraser Depths", "Crimson Vault", "Fading Falls", "Storm Spire"]
	for i in range(6):
		var x = 80 + (i % 3) * 380
		var y = 140 + (i / 3) * 260
		var r = Rect2(x, y, 340, 220)
		var sel = (i == selected_world)
		draw_rect(r, Color(0.1, 0.15, 0.25) if not sel else Color(0.15, 0.25, 0.4))
		draw_rect(r, Color(0.4, 0.6, 0.9) if sel else Color(0.2, 0.3, 0.45), false, 4)
		draw_string(f, Vector2(x + 20, y + 50), world_names[i], HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(0.8, 0.9, 1.0))
		for j in range(6):
			var lx = x + 20 + (j % 3) * 100
			var ly = y + 90 + (j / 3) * 60
			var lr = Rect2(lx, ly, 80, 44)
			var lsel = sel and j == selected_level
			draw_rect(lr, Color(0.2, 0.35, 0.55) if lsel else Color(0.12, 0.2, 0.32))
			draw_rect(lr, Color(0.6, 0.8, 1.0) if lsel else Color(0.25, 0.35, 0.5), false, 2)
			var key = "%d_%d" % [i, j]
			var st = stars.get(key, 0)
			draw_string(f, Vector2(lx + 8, ly + 30), str(j + 1), HORIZONTAL_ALIGNMENT_LEFT, 40, 22, Color(0.9, 0.95, 1.0))
			for k in range(st):
				draw_circle(Vector2(lx + 50 + k * 12, ly + 22), 5, Color(1, 0.85, 0.3))
	draw_string(f, Vector2(0, 690), "Arrows to select   ENTER to play   ESC to go back", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.5, 0.6, 0.7))

func draw_play():
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.09, 0.15))
	for i in range(18):
		var y = i * 40
		draw_rect(Rect2(0, y, 1280, 2), Color(0.08, 0.12, 0.2, 0.4))
	for p in platforms:
		var r = p.rect
		draw_rect(r, p.color)
		draw_rect(r, Color(0.4, 0.5, 0.65), false, 3)
	for cs in color_surfaces:
		draw_rect(cs, Color(0.7, 0.2, 0.2, 0.3))
	for tr in trail:
		var c = Color(0.3, 0.6, 0.9, 0.7)
		if tr.state == "solid":
			c = Color(0.4, 0.75, 1.0, 1.0)
		elif tr.state == "timed":
			c = Color(0.6, 0.4, 0.9, 0.8)
		if tr.color == "red":
			c = Color(0.9, 0.3, 0.3, 0.9) if tr.state != "wet" else Color(0.9, 0.3, 0.3, 0.5)
		draw_rect(tr.rect, c)
		if tr.state == "solid":
			draw_rect(tr.rect, Color(0.7, 0.9, 1.0), false, 2)
	for w in wells:
		if not w.used:
			draw_texture_rect(well_tex, Rect2(w.pos.x - 30, w.pos.y - 30, 60, 60), false)
	for e in erasers:
		var er = e.rect
		draw_rect(er, Color(0.9, 0.4, 0.4, 0.6))
		draw_rect(er, Color(1, 0.6, 0.6), false, 3)
		draw_string(font, Vector2(er.position.x + 10, er.position.y + 50), "X", HORIZONTAL_ALIGNMENT_LEFT, 60, 40, Color(1, 1, 1))
	draw_texture_rect(exit_tex, Rect2(exit_pos.x - 40, exit_pos.y - 60, 80, 120), false)
	draw_texture_rect(spirit_tex, Rect2(player_pos.x - 30, player_pos.y - 40, 60, 70), false)
	# HUD
	draw_rect(Rect2(0, 0, 1280, 60), Color(0.05, 0.08, 0.14, 0.9))
	draw_rect(Rect2(0, 58, 1280, 3), Color(0.3, 0.5, 0.8))
	draw_string(font, Vector2(20, 40), "INK", HORIZONTAL_ALIGNMENT_LEFT, 60, 24, Color(0.7, 0.85, 1.0))
	draw_rect(Rect2(80, 18, 300, 26), Color(0.1, 0.15, 0.25))
	var ratio = ink / INK_MAX
	var ink_col = Color(0.3, 0.7, 1.0) if ratio > 0.3 else Color(1.0, 0.4, 0.3)
	draw_rect(Rect2(80, 18, 300 * ratio, 26), ink_col)
	draw_rect(Rect2(80, 18, 300, 26), Color(0.4, 0.6, 0.9), false, 2)
	draw_string(font, Vector2(400, 40), "World %d-%d" % [world_index + 1, level_index + 1], HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 0.9, 1.0))
	draw_string(font, Vector2(600, 40), "Time: %.1f" % level_time, HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.8, 0.9, 1.0))
	if wind != 0:
		draw_string(font, Vector2(820, 40), "WIND >>", HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.6, 0.9, 1.0))
	if timed_ink:
		draw_string(font, Vector2(980, 40), "TIMED", HORIZONTAL_ALIGNMENT_LEFT, 150, 24, Color(0.8, 0.6, 1.0))
	if level_complete:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		var pr = Rect2(340, 180, 600, 360)
		draw_rect(pr, Color(0.1, 0.15, 0.25))
		draw_rect(pr, Color(0.4, 0.6, 0.9), false, 4)
		draw_string(font, Vector2(0, 260), "LEVEL COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 44, Color(0.7, 0.9, 1.0))
		for i in range(3):
			var col = Color(1, 0.85, 0.3) if i < earned_stars else Color(0.3, 0.35, 0.45)
			draw_circle(Vector2(560 + i * 80, 340), 24, col)
		draw_string(font, Vector2(0, 420), "Ink used: %.0f" % ink_used, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.8, 0.9, 1.0))
		draw_string(font, Vector2(0, 460), "Time: %.1fs" % level_time, HORIZONTAL_ALIGNMENT_CENTER, 1280, 26, Color(0.8, 0.9, 1.0))
		draw_string(font, Vector2(0, 510), "Press ENTER to continue", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(1, 1, 1, 0.6 + 0.4 * sin(t * 3)))
