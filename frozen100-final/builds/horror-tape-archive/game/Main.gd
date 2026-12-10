extends Node2D

const RenderKit = preload("res://RenderKit.gd")
const KIT = true
const CRT = preload("res://assets/authored/crt_monitor.svg")
const SHELF = preload("res://assets/authored/tape_shelf.svg")
const LAMP = preload("res://assets/authored/desk_lamp.svg")
const CLIP = preload("res://assets/authored/clipboard.svg")
const ROOM = preload("res://assets/authored/archive_room.svg")

const W = 1280
const H = 720
const GREEN = Color(0.49, 1.0, 0.69)
const GREEN_DIM = Color(0.49, 1.0, 0.69, 0.35)
const AMBER = Color(1.0, 0.85, 0.54)
const RED = Color(1.0, 0.3, 0.3)
const INK = Color(0.86, 0.84, 0.76)
const PANEL = Color(0.09, 0.10, 0.09)
const PANEL_EDGE = Color(0.28, 0.30, 0.26)

var font: Font
var state: String = "title"
var t: float = 0.0
var sanity: float = 100.0
var score: int = 0
var false_marks: int = 0
var selected_tape: int = 0
var tape_time: float = 0.0
var tape_playing: bool = false
var tape_speed: float = 1.0
var marked_this_tape: Dictionary = {}
var unlocked: int = 1
var message: String = ""
var message_timer: float = 0.0
var glitch: float = 0.0
var flash: float = 0.0
var flash_color: Color = GREEN
var hover_tape: int = -1
var hover_button: String = ""
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var tapes: Array = []
var case_links: int = 0
var ending: String = ""
var title_pulse: float = 0.0
var phantom_timer: float = 0.0
var phantom_active: bool = false
var phantom_pos: Vector2 = Vector2.ZERO
var phantom_life: float = 0.0
var last_mark_time: float = -10.0

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 1337
	_build_tapes()
	var args = OS.get_cmdline_user_args()
	for a in args:
		if a == "--scenario":
			pass
		if a.begins_with("scenario="):
			_apply_scenario(a.substr(9))
	if args.size() >= 2 and args[0] == "--scenario":
		_apply_scenario(args[1])

func _apply_scenario(id: String) -> void:
	if id == "review":
		state = "review"
		selected_tape = 0
		tape_time = 0.0
		tape_playing = true
	elif id == "low_sanity":
		state = "review"
		selected_tape = 1
		sanity = 28.0
		tape_time = 4.0
		tape_playing = true
	elif id == "archive":
		state = "archive"
	elif id == "result":
		state = "result"
		ending = "lost"
		sanity = 0.0
	elif id == "victory":
		state = "result"
		ending = "won"
		score = 6
		case_links = 6

func _build_tapes() -> void:
	tapes = [
		{"name": "HALLWAY B", "loc": "Sub-level corridor", "len": 22.0, "anoms": [6.5, 14.2], "color": Color(0.4, 0.55, 0.45)},
		{"name": "LAB 3", "loc": "Cold storage", "len": 26.0, "anoms": [4.0, 11.5, 19.8], "color": Color(0.35, 0.45, 0.55)},
		{"name": "STORAGE C", "loc": "Records vault", "len": 30.0, "anoms": [8.0, 17.0, 24.5], "color": Color(0.5, 0.42, 0.32)},
		{"name": "COURTYARD", "loc": "Exterior, night", "len": 34.0, "anoms": [5.5, 13.0, 21.0, 29.0], "color": Color(0.4, 0.35, 0.5)},
	]

func _process(delta: float) -> void:
	t += delta
	title_pulse += delta
	if message_timer > 0.0:
		message_timer -= delta
		if message_timer <= 0.0:
			message = ""
	if flash > 0.0:
		flash -= delta * 2.0
	if glitch > 0.0:
		glitch -= delta * 1.5
	if state == "review":
		if tape_playing:
			tape_time += delta * tape_speed
			var tape = tapes[selected_tape]
			if tape_time >= tape.len:
				tape_time = tape.len
				tape_playing = false
		if sanity < 40.0:
			phantom_timer -= delta
			if phantom_timer <= 0.0 and not phantom_active:
				phantom_active = true
				phantom_life = 1.2
				phantom_pos = Vector2(rng.randf_range(200, 900), rng.randf_range(200, 500))
				phantom_timer = rng.randf_range(3.0, 6.0)
			if phantom_active:
				phantom_life -= delta
				if phantom_life <= 0.0:
					phantom_active = false
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_update_hover(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)

func _update_hover(p: Vector2) -> void:
	hover_tape = -1
	hover_button = ""
	if state == "title":
		if Rect2(490, 470, 300, 70).has_point(p):
			hover_button = "play"
	elif state == "archive":
		for i in range(tapes.size()):
			var r = _tape_rect(i)
			if r.has_point(p):
				hover_tape = i
		if Rect2(1000, 620, 220, 60).has_point(p):
			hover_button = "begin"
	elif state == "review":
		if Rect2(120, 600, 140, 60).has_point(p):
			hover_button = "play"
		if Rect2(280, 600, 140, 60).has_point(p):
			hover_button = "rew"
		if Rect2(440, 600, 140, 60).has_point(p):
			hover_button = "ff"
		if Rect2(600, 600, 220, 60).has_point(p):
			hover_button = "mark"
		if Rect2(840, 600, 180, 60).has_point(p):
			hover_button = "back"
	elif state == "result":
		if Rect2(490, 560, 300, 70).has_point(p):
			hover_button = "again"

func _handle_click(p: Vector2) -> void:
	if state == "title":
		if Rect2(490, 470, 300, 70).has_point(p):
			state = "archive"
			message = "Select a tape from the shelf."
			message_timer = 3.0
	elif state == "archive":
		for i in range(tapes.size()):
			if _tape_rect(i).has_point(p):
				if i < unlocked:
					selected_tape = i
					tape_time = 0.0
					tape_playing = false
					tape_speed = 1.0
					marked_this_tape.clear()
					state = "review"
					message = "Tape loaded: " + tapes[i].name
					message_timer = 2.5
				else:
					message = "Tape locked. Mark anomalies to unlock."
					message_timer = 2.5
		if Rect2(1000, 620, 220, 60).has_point(p):
			state = "title"
	elif state == "review":
		if Rect2(120, 600, 140, 60).has_point(p):
			tape_playing = not tape_playing
		elif Rect2(280, 600, 140, 60).has_point(p):
			tape_time = max(0.0, tape_time - 3.0)
			tape_playing = false
		elif Rect2(440, 600, 140, 60).has_point(p):
			tape_time = min(tapes[selected_tape].len, tape_time + 3.0)
			tape_playing = false
		elif Rect2(600, 600, 220, 60).has_point(p):
			_mark_anomaly()
		elif Rect2(840, 600, 180, 60).has_point(p):
			state = "archive"
			tape_playing = false
	elif state == "result":
		if Rect2(490, 560, 300, 70).has_point(p):
			_reset_game()

func _handle_key(k: int) -> void:
	if k == KEY_ESCAPE:
		if state == "review":
			state = "archive"
			tape_playing = false
		elif state == "archive":
			state = "title"
		elif state == "result":
			_reset_game()
	elif k == KEY_SPACE:
		if state == "title":
			state = "archive"
		elif state == "review":
			tape_playing = not tape_playing
	elif k == KEY_ENTER:
		if state == "title":
			state = "archive"
		elif state == "review":
			_mark_anomaly()
	elif k == KEY_LEFT and state == "review":
		tape_time = max(0.0, tape_time - 2.0)
		tape_playing = false
	elif k == KEY_RIGHT and state == "review":
		tape_time = min(tapes[selected_tape].len, tape_time + 2.0)
		tape_playing = false
	elif k >= KEY_1 and k <= KEY_4 and state == "archive":
		var idx = k - KEY_1
		if idx < unlocked:
			selected_tape = idx
			tape_time = 0.0
			tape_playing = false
			marked_this_tape.clear()
			state = "review"

func _mark_anomaly() -> void:
	var tape = tapes[selected_tape]
	var found = false
	for i in range(tape.anoms.size()):
		var at = tape.anoms[i]
		if abs(tape_time - at) < 1.6 and not marked_this_tape.has(i):
			marked_this_tape[i] = true
			score += 1
			case_links += 1
			sanity = max(0.0, sanity - 8.0)
			flash = 1.0
			flash_color = GREEN
			message = "ANOMALY CONFIRMED @ " + _fmt_time(tape_time)
			message_timer = 2.5
			found = true
			if score >= 3 and unlocked < 2:
				unlocked = 2
			if score >= 5 and unlocked < 3:
				unlocked = 3
			if score >= 8 and unlocked < 4:
				unlocked = 4
			if score >= 10:
				state = "result"
				ending = "won"
			break
	if not found:
		false_marks += 1
		sanity = max(0.0, sanity - 12.0)
		flash = 1.0
		flash_color = RED
		glitch = 1.0
		message = "FALSE MARK. Sanity lost."
		message_timer = 2.5
		if sanity <= 0.0:
			state = "result"
			ending = "lost"

func _reset_game() -> void:
	state = "title"
	sanity = 100.0
	score = 0
	false_marks = 0
	selected_tape = 0
	tape_time = 0.0
	tape_playing = false
	marked_this_tape.clear()
	unlocked = 1
	case_links = 0
	ending = ""
	message = ""
	message_timer = 0.0

func _draw_sanity_bar(rect: Rect2, ratio: float, danger: bool) -> void:
	draw_rect(rect, Color(0.06, 0.07, 0.06))
	draw_rect(rect, PANEL_EDGE, false, 2)
	var fill = rect.size.x * clamp(ratio, 0.0, 1.0)
	var col = RED if danger else GREEN
	draw_rect(Rect2(rect.position.x, rect.position.y, fill, rect.size.y), col)

func _fmt_time(s: float) -> String:
	var m = int(s) / 60
	var sec = int(s) % 60
	var fr = int((s - floor(s)) * 30.0)
	return "%02d:%02d:%02d" % [m, sec, fr]

func _tape_rect(i: int) -> Rect2:
	return Rect2(120 + i * 260, 200, 220, 300)

func _draw() -> void:
	if state == "title":
		_draw_title()
	elif state == "archive":
		_draw_archive()
	elif state == "review":
		_draw_review()
	elif state == "result":
		_draw_result()

func _draw_title() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.04, 0.03))
	RenderKit.draw_title_backdrop(self, t)
	# tracking lines
	for i in range(6):
		var y = fmod(t * 40.0 + i * 120.0, H)
		draw_rect(Rect2(0, y, W, 3), Color(0.49, 1.0, 0.69, 0.06))
	# CRT frame
	draw_texture_rect(CRT, Rect2(440, 60, 400, 320), false)
	var pulse = 0.7 + 0.3 * sin(title_pulse * 2.0)
	draw_string(font, Vector2(0, 440), "DEAD AIR", HORIZONTAL_ALIGNMENT_CENTER, W, 72, Color(0.49, 1.0, 0.69, pulse))
	draw_string(font, Vector2(0, 490), "THE ASHGROVE TAPES", HORIZONTAL_ALIGNMENT_CENTER, W, 28, AMBER)
	# play button
	var pr = Rect2(490, 470, 300, 70)
	RenderKit.draw_button(self, pr, hover_button == "play")
	draw_string(font, Vector2(pr.position.x, pr.position.y + 46), "▶  INSERT TAPE", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 30, INK)
	draw_string(font, Vector2(0, 680), "SPACE / ENTER to begin   •   ESC to quit", HORIZONTAL_ALIGNMENT_CENTER, W, 22, GREEN_DIM)

func _draw_archive() -> void:
	draw_texture_rect(ROOM, Rect2(0, 0, W, H), false)
	draw_texture_rect(LAMP, Rect2(60, 60, 260, 300), false)
	draw_texture_rect(SHELF, Rect2(60, 120, 300, 380), false)
	draw_texture_rect(CRT, Rect2(820, 120, 420, 340), false)
	draw_texture_rect(CLIP, Rect2(420, 380, 200, 250), false)
	# tape cards
	for i in range(tapes.size()):
		var r = _tape_rect(i)
		var tape = tapes[i]
		var locked = i >= unlocked
		var col = tape.color if not locked else Color(0.2, 0.2, 0.2)
		RenderKit.draw_card(self, r, hover_tape == i and not locked)
		draw_rect(Rect2(r.position.x + 20, r.position.y + 20, r.size.x - 40, 120), col)
		draw_rect(Rect2(r.position.x + 20, r.position.y + 20, r.size.x - 40, 120), Color(0, 0, 0, 0.4), false, 3)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 180), tape.name, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 26, INK if not locked else Color(0.4, 0.4, 0.4))
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 215), tape.loc, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 20, GREEN_DIM)
		draw_string(font, Vector2(r.position.x + 20, r.position.y + 255), "LEN " + _fmt_time(tape.len), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 20, AMBER)
		if locked:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 290), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 22, RED)
		else:
			draw_string(font, Vector2(r.position.x + 20, r.position.y + 290), "PRESS " + str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 22, GREEN)
	# HUD
	RenderKit.draw_top_bar(self, "ARCHIVE ROOM")
	_draw_sanity_bar(Rect2(40, 40, 300, 30), sanity / 100.0, sanity < 40.0)
	draw_string(font, Vector2(40, 100), "SANITY", HORIZONTAL_ALIGNMENT_LEFT, 200, 22, INK)
	draw_string(font, Vector2(900, 60), "CASE LINKS: " + str(case_links), HORIZONTAL_ALIGNMENT_LEFT, 340, 26, AMBER)
	draw_string(font, Vector2(900, 100), "SCORE: " + str(score), HORIZONTAL_ALIGNMENT_LEFT, 340, 26, GREEN)
	var br = Rect2(1000, 620, 220, 60)
	RenderKit.draw_button(self, br, hover_button == "begin")
	draw_string(font, Vector2(br.position.x, br.position.y + 40), "BACK", HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 26, INK)
	if message != "":
		draw_string(font, Vector2(0, 700), message, HORIZONTAL_ALIGNMENT_CENTER, W, 24, AMBER)

func _draw_review() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.03, 0.02))
	var tape = tapes[selected_tape]
	# monitor frame
	RenderKit.draw_panel(self, Rect2(80, 60, 1120, 500))
	# footage area
	var fr = Rect2(120, 100, 1040, 420)
	draw_rect(fr, Color(0.05, 0.08, 0.06))
	_draw_footage(fr, tape)
	# scanlines
	for i in range(0, 420, 6):
		draw_rect(Rect2(120, 100 + i, 1040, 2), Color(0, 0, 0, 0.25))
	# timestamp
	draw_string(font, Vector2(140, 140), _fmt_time(tape_time), HORIZONTAL_ALIGNMENT_LEFT, 300, 30, GREEN)
	draw_string(font, Vector2(900, 140), "REC ●", HORIZONTAL_ALIGNMENT_LEFT, 200, 26, RED if tape_playing else Color(0.4, 0.1, 0.1))
	draw_string(font, Vector2(140, 500), tape.name + "  /  " + tape.loc, HORIZONTAL_ALIGNMENT_LEFT, 600, 22, GREEN_DIM)
	# timeline
	var tl = Rect2(120, 540, 1040, 20)
	draw_rect(tl, Color(0.1, 0.12, 0.1))
	var prog = tape_time / tape.len
	draw_rect(Rect2(tl.position.x, tl.position.y, tl.size.x * prog, tl.size.y), GREEN_DIM)
	for i in range(tape.anoms.size()):
		var ax = tl.position.x + tl.size.x * (tape.anoms[i] / tape.len)
		var marked = marked_this_tape.has(i)
		draw_rect(Rect2(ax - 3, tl.position.y - 6, 6, 32), GREEN if marked else AMBER)
	# controls
	var btns = [
		{"id": "play", "r": Rect2(120, 600, 140, 60), "label": "PAUSE" if tape_playing else "PLAY"},
		{"id": "rew", "r": Rect2(280, 600, 140, 60), "label": "◀◀ REW"},
		{"id": "ff", "r": Rect2(440, 600, 140, 60), "label": "FF ▶▶"},
		{"id": "mark", "r": Rect2(600, 600, 220, 60), "label": "MARK ANOMALY"},
		{"id": "back", "r": Rect2(840, 600, 180, 60), "label": "EJECT"},
	]
	for b in btns:
		RenderKit.draw_button(self, b.r, hover_button == b.id)
		draw_string(font, Vector2(b.r.position.x, b.r.position.y + 40), b.label, HORIZONTAL_ALIGNMENT_CENTER, b.r.size.x, 24, INK)
	# sanity
	_draw_sanity_bar(Rect2(1040, 600, 200, 30), sanity / 100.0, sanity < 40.0)
	draw_string(font, Vector2(1040, 660), "SANITY", HORIZONTAL_ALIGNMENT_LEFT, 200, 20, INK)
	if message != "":
		draw_string(font, Vector2(0, 700), message, HORIZONTAL_ALIGNMENT_CENTER, W, 24, AMBER)
	if flash > 0.0:
		draw_rect(Rect2(0, 0, W, H), Color(flash_color.r, flash_color.g, flash_color.b, flash * 0.15))

func _draw_footage(fr: Rect2, tape: Dictionary) -> void:
	var base = tape.color
	# room perspective
	draw_rect(fr, base.darkened(0.6))
	# floor
	draw_rect(Rect2(fr.position.x, fr.position.y + 260, fr.size.x, 160), base.darkened(0.75))
	# walls
	draw_rect(Rect2(fr.position.x, fr.position.y, fr.size.x, 260), base.darkened(0.5))
	# door
	draw_rect(Rect2(fr.position.x + 460, fr.position.y + 120, 120, 200), base.darkened(0.85))
	draw_rect(Rect2(fr.position.x + 460, fr.position.y + 120, 120, 200), Color(0, 0, 0, 0.5), false, 4)
	# light
	draw_circle(Vector2(fr.position.x + 520, fr.position.y + 60), 40, Color(1, 0.9, 0.6, 0.15))
	# normal activity: a chair, a crate
	draw_rect(Rect2(fr.position.x + 200, fr.position.y + 300, 80, 80), base.darkened(0.4))
	draw_rect(Rect2(fr.position.x + 800, fr.position.y + 280, 100, 100), base.darkened(0.35))
	# anomalies
	for i in range(tape.anoms.size()):
		var at = tape.anoms[i]
		var dt = tape_time - at
		if dt > -1.0 and dt < 2.5:
			var alpha = clamp(1.0 - abs(dt) / 2.5, 0.0, 1.0)
			var px = fr.position.x + 300 + i * 180
			var py = fr.position.y + 200
			# shadow figure
			draw_circle(Vector2(px, py), 30, Color(0, 0, 0, alpha * 0.8))
			draw_rect(Rect2(px - 20, py + 20, 40, 90), Color(0, 0, 0, alpha * 0.8))
			draw_circle(Vector2(px - 8, py - 4), 4, Color(1, 0.2, 0.2, alpha))
			draw_circle(Vector2(px + 8, py - 4), 4, Color(1, 0.2, 0.2, alpha))
	# phantom at low sanity
	if phantom_active:
		draw_circle(phantom_pos, 40, Color(0.8, 0.1, 0.1, 0.3 * phantom_life))
	# grain
	for i in range(60):
		var gx = fr.position.x + rng.randf() * fr.size.x
		var gy = fr.position.y + rng.randf() * fr.size.y
		draw_rect(Rect2(gx, gy, 3, 3), Color(1, 1, 1, 0.08))
	# glitch
	if glitch > 0.0:
		for i in range(8):
			var gy2 = fr.position.y + rng.randf() * fr.size.y
			draw_rect(Rect2(fr.position.x, gy2, fr.size.x, 4), Color(1, 0.2, 0.2, glitch * 0.3))

func _draw_result() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.03, 0.02))
	RenderKit.draw_result_backdrop(self, t)
	var won = ending == "won"
	var title = "CASE CLOSED" if won else "SIGNAL LOST"
	var col = GREEN if won else RED
	draw_string(font, Vector2(0, 200), title, HORIZONTAL_ALIGNMENT_CENTER, W, 64, col)
	var body = ""
	if won:
		body = "You marked every anomaly across the Ashgrove tapes.\nThe final footage showed the previous archivist\nwalking into the corridor. She never came back.\nYou close the case. The tapes go quiet."
	else:
		body = "Your sanity gave out. The footage kept rolling.\nSomewhere in the static, a figure turned to face\nthe camera. It had your face."
	draw_multiline_string(font, Vector2(0, 280), body, HORIZONTAL_ALIGNMENT_CENTER, W, 26, 6, INK)
	draw_string(font, Vector2(0, 460), "ANOMALIES: " + str(score) + "   FALSE MARKS: " + str(false_marks), HORIZONTAL_ALIGNMENT_CENTER, W, 28, AMBER)
	var br = Rect2(490, 560, 300, 70)
	RenderKit.draw_button(self, br, hover_button == "again")
	draw_string(font, Vector2(br.position.x, br.position.y + 46), "REWIND TAPE", HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 28, INK)