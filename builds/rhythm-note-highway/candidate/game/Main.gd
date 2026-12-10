extends Node2D

const STAGE_SVG = preload("res://assets/authored/stage.svg")
const GEM_SVG = preload("res://assets/authored/gem.svg")
const JUDGE_SVG = preload("res://assets/authored/judge_bar.svg")
const PANEL_SVG = preload("res://assets/authored/panel.svg")

const LANE_KEYS = [KEY_D, KEY_F, KEY_J, KEY_K]
const LANE_KEYS_ALT = [KEY_LEFT, KEY_DOWN, KEY_UP, KEY_RIGHT]
const LANE_COLORS = [Color("#ff2a8a"), Color("#2af0ff"), Color("#ffe02a"), Color("#a06aff")]
const LANE_NAMES = ["D", "F", "J", "K"]

const HIGHWAY_LEFT = 340.0
const HIGHWAY_RIGHT = 940.0
const LANE_W = 150.0
const JUDGE_Y = 620.0
const SPAWN_Y = -40.0
const NOTE_SPEED = 420.0

const WINDOW_PERFECT = 0.045
const WINDOW_GREAT = 0.09
const WINDOW_GOOD = 0.14

const STATE_TITLE = 0
const STATE_SELECT = 1
const STATE_PLAY = 2
const STATE_RESULTS = 3
const STATE_GAMEOVER = 4

var state = STATE_TITLE
var t = 0.0
var font = null

var songs = []
var selected_song = 0
var unlocked_count = 1
var best_scores = {}
var best_grades = {}

var notes = []
var song_time = 0.0
var song_length = 30.0
var score = 0
var combo = 0
var max_combo = 0
var health = 100.0
var counts = {"perfect": 0, "great": 0, "good": 0, "miss": 0}
var total_notes = 0
var hit_flash = [0.0, 0.0, 0.0, 0.0]
var lane_press = [0.0, 0.0, 0.0, 0.0]
var judge_text = ""
var judge_timer = 0.0
var judge_color = Color.WHITE
var shake = 0.0
var combo_shatter = 0.0
var new_high = false
var celebration = 0.0
var rng = RandomNumberGenerator.new()
var current_song = null
var hold_active = [false, false, false, false]
var hold_note = [null, null, null, null]

func _ready():
	font = ThemeDB.fallback_font
	rng.seed = 12345
	_build_songs()
	_parse_scenario()

func _build_songs():
	songs = [
		{"name": "Neon Dawn", "diff": "Easy", "bpm": 90, "len": 24.0, "density": 0.9},
		{"name": "Pulse Drive", "diff": "Easy", "bpm": 100, "len": 26.0, "density": 1.0},
		{"name": "Chrome Heart", "diff": "Medium", "bpm": 110, "len": 28.0, "density": 1.2},
		{"name": "Static Bloom", "diff": "Medium", "bpm": 120, "len": 30.0, "density": 1.3},
		{"name": "Violet Circuit", "diff": "Medium", "bpm": 125, "len": 30.0, "density": 1.4},
		{"name": "Midnight Run", "diff": "Hard", "bpm": 135, "len": 32.0, "density": 1.6},
		{"name": "Glass Horizon", "diff": "Hard", "bpm": 140, "len": 32.0, "density": 1.7},
		{"name": "Crimson Signal", "diff": "Hard", "bpm": 145, "len": 34.0, "density": 1.8},
		{"name": "Aurora Fall", "diff": "Hard", "bpm": 150, "len": 34.0, "density": 1.9},
		{"name": "Final Cascade", "diff": "Hard", "bpm": 160, "len": 36.0, "density": 2.0},
	]

func _parse_scenario():
	var args = OS.get_cmdline_user_args()
	var scen = ""
	for i in range(args.size()):
		if args[i] == "--scenario" and i + 1 < args.size():
			scen = args[i + 1]
	if scen == "results":
		selected_song = 0
		_start_song()
		# simulate a finished song
		counts = {"perfect": 42, "great": 18, "good": 6, "miss": 3}
		total_notes = 69
		score = 128450
		max_combo = 38
		combo = 0
		health = 62.0
		song_time = song_length
		state = STATE_RESULTS
		new_high = true
		celebration = 0.0
	elif scen == "play":
		selected_song = 0
		_start_song()
	elif scen == "select":
		state = STATE_SELECT
	elif scen == "gameover":
		selected_song = 0
		_start_song()
		counts = {"perfect": 5, "great": 3, "good": 2, "miss": 20}
		total_notes = 30
		score = 4200
		max_combo = 6
		health = 0.0
		state = STATE_GAMEOVER

func _start_song():
	current_song = songs[selected_song]
	song_length = current_song["len"]
	song_time = 0.0
	score = 0
	combo = 0
	max_combo = 0
	health = 100.0
	counts = {"perfect": 0, "great": 0, "good": 0, "miss": 0}
	notes = []
	hit_flash = [0.0, 0.0, 0.0, 0.0]
	lane_press = [0.0, 0.0, 0.0, 0.0]
	judge_text = ""
	judge_timer = 0.0
	shake = 0.0
	combo_shatter = 0.0
	new_high = false
	celebration = 0.0
	hold_active = [false, false, false, false]
	hold_note = [null, null, null, null]
	_generate_notes()
	state = STATE_PLAY

func _generate_notes():
	rng.seed = 1000 + selected_song * 37
	var bpm = current_song["bpm"]
	var beat = 60.0 / bpm
	var density = current_song["density"]
	var time = 2.0
	var idx = 0
	while time < song_length - 1.0:
		var lane = rng.randi() % 4
		var kind = "tap"
		var r = rng.randf()
		if r < 0.12 and density > 1.1:
			kind = "hold"
		elif r < 0.18 and density > 1.3:
			kind = "slide"
		var dur = 0.0
		if kind == "hold":
			dur = beat * 2.0
		var n = {"lane": lane, "time": time, "kind": kind, "dur": dur, "hit": false, "missed": false, "slide_to": lane}
		if kind == "slide":
			n["slide_to"] = (lane + 1 + rng.randi() % 2) % 4
		notes.append(n)
		idx += 1
		if rng.randf() < 0.3 * density:
			var lane2 = (lane + 2) % 4
			notes.append({"lane": lane2, "time": time, "kind": "tap", "dur": 0.0, "hit": false, "missed": false, "slide_to": lane2})
		time += beat * (1.0 / density) * (1.0 + rng.randf() * 0.4)
	total_notes = notes.size()

func _process(delta):
	t += delta
	for i in range(4):
		if hit_flash[i] > 0:
			hit_flash[i] = max(0.0, hit_flash[i] - delta * 3.0)
		if lane_press[i] > 0:
			lane_press[i] = max(0.0, lane_press[i] - delta * 4.0)
	if judge_timer > 0:
		judge_timer -= delta
	if shake > 0:
		shake = max(0.0, shake - delta * 8.0)
	if combo_shatter > 0:
		combo_shatter = max(0.0, combo_shatter - delta * 2.0)
	if celebration > 0:
		celebration += delta
	if state == STATE_PLAY:
		_update_play(delta)
	queue_redraw()

func _update_play(delta):
	song_time += delta
	for n in notes:
		if n["hit"] or n["missed"]:
			continue
		var dt = n["time"] - song_time
		if dt < -WINDOW_GOOD:
			n["missed"] = true
			_register_miss()
	# hold tracking
	for i in range(4):
		if hold_active[i] and hold_note[i] != null:
			var hn = hold_note[i]
			if song_time > hn["time"] + hn["dur"]:
				hold_active[i] = false
				hold_note[i] = null
	if song_time >= song_length:
		_finish_song()

func _register_miss():
	counts["miss"] += 1
	combo = 0
	combo_shatter = 1.0
	health -= 6.0
	shake = 1.0
	judge_text = "MISS"
	judge_color = Color("#ff3050")
	judge_timer = 0.5
	if health <= 0:
		health = 0
		state = STATE_GAMEOVER

func _finish_song():
	state = STATE_RESULTS
	var acc = _accuracy()
	var grade = _grade(acc)
	var key = selected_song
	if not best_scores.has(key) or score > best_scores[key]:
		best_scores[key] = score
		best_grades[key] = grade
		new_high = true
		celebration = 0.01
	else:
		new_high = false
	if selected_song + 1 >= unlocked_count and selected_song + 1 < songs.size():
		unlocked_count = selected_song + 2

func _accuracy():
	var total = counts["perfect"] + counts["great"] + counts["good"] + counts["miss"]
	if total == 0:
		return 0.0
	var weighted = counts["perfect"] * 1.0 + counts["great"] * 0.7 + counts["good"] * 0.4
	return weighted / float(total) * 100.0

func _grade(acc):
	if acc >= 95.0:
		return "S"
	elif acc >= 85.0:
		return "A"
	elif acc >= 70.0:
		return "B"
	elif acc >= 50.0:
		return "C"
	return "F"

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_click(event.position)

func _handle_key(kc):
	if state == STATE_TITLE:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = STATE_SELECT
		return
	if state == STATE_SELECT:
		if kc == KEY_UP:
			selected_song = max(0, selected_song - 1)
		elif kc == KEY_DOWN:
			selected_song = min(unlocked_count - 1, selected_song + 1)
		elif kc == KEY_ENTER or kc == KEY_SPACE:
			_start_song()
		elif kc == KEY_ESCAPE:
			state = STATE_TITLE
		return
	if state == STATE_PLAY:
		for i in range(4):
			if kc == LANE_KEYS[i] or kc == LANE_KEYS_ALT[i]:
				_press_lane(i)
		if kc == KEY_ESCAPE:
			state = STATE_TITLE
		return
	if state == STATE_RESULTS or state == STATE_GAMEOVER:
		if kc == KEY_ENTER or kc == KEY_SPACE:
			state = STATE_SELECT
		elif kc == KEY_ESCAPE:
			state = STATE_TITLE
		return

func _press_lane(i):
	lane_press[i] = 1.0
	var best = null
	var best_dt = 999.0
	for n in notes:
		if n["hit"] or n["missed"]:
			continue
		if n["lane"] != i:
			continue
		var dt = abs(n["time"] - song_time)
		if dt < best_dt:
			best_dt = dt
			best = n
	if best == null or best_dt > WINDOW_GOOD:
		return
	best["hit"] = true
	var grade = "good"
	if best_dt <= WINDOW_PERFECT:
		grade = "perfect"
	elif best_dt <= WINDOW_GREAT:
		grade = "great"
	counts[grade] += 1
	combo += 1
	if combo > max_combo:
		max_combo = combo
	var mult = _multiplier()
	var base = 100
	if grade == "perfect":
		base = 300
		health = min(100.0, health + 1.5)
	elif grade == "great":
		base = 200
	elif grade == "good":
		base = 100
	score += base * mult
	hit_flash[i] = 1.0
	judge_text = grade.to_upper()
	judge_color = LANE_COLORS[i]
	judge_timer = 0.4
	if best["kind"] == "hold":
		hold_active[i] = true
		hold_note[i] = best

func _multiplier():
	if combo >= 50:
		return 8
	elif combo >= 25:
		return 4
	elif combo >= 10:
		return 2
	return 1

func _handle_click(pos):
	if state == STATE_TITLE:
		if Rect2(490, 400, 300, 70).has_point(pos):
			state = STATE_SELECT
		elif Rect2(490, 490, 300, 70).has_point(pos):
			selected_song = 0
			_start_song()
		return
	if state == STATE_SELECT:
		var y0 = 180
		for i in range(songs.size()):
			var r = Rect2(240, y0 + i * 46, 800, 42)
			if r.has_point(pos) and i < unlocked_count:
				selected_song = i
				_start_song()
				return
		if Rect2(540, 660, 200, 50).has_point(pos):
			_start_song()
		return
	if state == STATE_RESULTS or state == STATE_GAMEOVER:
		if Rect2(490, 600, 300, 70).has_point(pos):
			state = STATE_SELECT
		return

func _draw():
	var f = font
	if state == STATE_TITLE:
		_draw_title(f)
	elif state == STATE_SELECT:
		_draw_select(f)
	elif state == STATE_PLAY:
		_draw_play(f)
	elif state == STATE_RESULTS:
		_draw_results(f)
	elif state == STATE_GAMEOVER:
		_draw_gameover(f)

func _draw_title(f):
	draw_texture_rect(STAGE_SVG, Rect2(0, 0, 1280, 720), false)
	var pulse = 0.5 + 0.5 * sin(t * 3.0)
	draw_string(f, Vector2(0, 200), "NEON CASCADE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 96, Color(1, 0.2, 0.6, 0.9))
	draw_string(f, Vector2(0, 260), "A RHYTHM HIGHWAY EXPERIENCE", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28, Color(0.2, 0.9, 1.0, 0.8))
	draw_texture_rect(PANEL_SVG, Rect2(490, 400, 300, 70), false)
	draw_string(f, Vector2(490, 448), "CAMPAIGN", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(1, 0.9, 0.3))
	draw_texture_rect(PANEL_SVG, Rect2(490, 490, 300, 70), false)
	draw_string(f, Vector2(490, 538), "FREE PLAY", HORIZONTAL_ALIGNMENT_CENTER, 300, 32, Color(0.2, 0.9, 1.0))
	draw_string(f, Vector2(0, 680), "ENTER to start  |  D F J K to play", HORIZONTAL_ALIGNMENT_CENTER, 1280, 24, Color(0.8, 0.8, 1.0, 0.7))

func _draw_select(f):
	draw_texture_rect(STAGE_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.01, 0.08, 0.7))
	draw_string(f, Vector2(0, 80), "SONG SELECT", HORIZONTAL_ALIGNMENT_CENTER, 1280, 56, Color(1, 0.2, 0.6))
	draw_string(f, Vector2(0, 130), "UP/DOWN to browse  |  ENTER to play  |  ESC to back", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22, Color(0.7, 0.8, 1.0))
	var y0 = 180
	for i in range(songs.size()):
		var s = songs[i]
		var r = Rect2(240, y0 + i * 46, 800, 42)
		var locked = i >= unlocked_count
		var sel = i == selected_song
		var bg = Color(0.1, 0.05, 0.2, 0.9)
		if sel:
			bg = Color(0.3, 0.1, 0.4, 0.95)
		if locked:
			bg = Color(0.05, 0.05, 0.1, 0.8)
		draw_rect(r, bg)
		if sel:
			draw_rect(Rect2(r.position.x - 6, r.position.y, 6, r.size.y), Color(1, 0.9, 0.3))
		draw_rect(r, LANE_COLORS[i % 4] if not locked else Color(0.3, 0.3, 0.4), false, 2.0)
		var name_col = Color(1, 1, 1) if not locked else Color(0.4, 0.4, 0.5)
		draw_string(f, Vector2(260, y0 + i * 46 + 30), "%d. %s" % [i + 1, s["name"]], HORIZONTAL_ALIGNMENT_LEFT, 400, 24, name_col)
		var diff_col = Color(0.3, 1.0, 0.4) if s["diff"] == "Easy" else (Color(1.0, 0.9, 0.2) if s["diff"] == "Medium" else Color(1.0, 0.3, 0.4))
		draw_string(f, Vector2(700, y0 + i * 46 + 30), s["diff"], HORIZONTAL_ALIGNMENT_LEFT, 120, 22, diff_col)
		if best_scores.has(i):
			draw_string(f, Vector2(830, y0 + i * 46 + 30), "%d" % best_scores[i], HORIZONTAL_ALIGNMENT_LEFT, 120, 22, Color(0.9, 0.9, 1.0))
			draw_string(f, Vector2(960, y0 + i * 46 + 30), best_grades.get(i, "-"), HORIZONTAL_ALIGNMENT_LEFT, 60, 24, Color(1, 0.9, 0.3))
		elif locked:
			draw_string(f, Vector2(830, y0 + i * 46 + 30), "LOCKED", HORIZONTAL_ALIGNMENT_LEFT, 120, 22, Color(0.5, 0.5, 0.6))
	draw_texture_rect(PANEL_SVG, Rect2(540, 660, 200, 50), false)
	draw_string(f, Vector2(540, 695), "PLAY", HORIZONTAL_ALIGNMENT_CENTER, 200, 28, Color(1, 0.9, 0.3))

func _draw_play(f):
	var sx = 0.0
	var sy = 0.0
	if shake > 0:
		sx = sin(t * 60.0) * shake * 8.0
		sy = cos(t * 70.0) * shake * 8.0
	draw_set_transform(Vector2(sx, sy), 0, Vector2.ONE)
	draw_texture_rect(STAGE_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.01, 0.08, 0.55))
	# highway lanes
	for i in range(4):
		var lx = HIGHWAY_LEFT + i * LANE_W
		var lane_col = LANE_COLORS[i]
		var glow = lane_press[i] * 0.4 + hit_flash[i] * 0.3
		draw_rect(Rect2(lx, 0, LANE_W, 720), Color(lane_col.r, lane_col.g, lane_col.b, 0.06 + glow))
		draw_line(Vector2(lx, 0), Vector2(lx, 720), Color(lane_col.r, lane_col.g, lane_col.b, 0.3), 2.0)
	draw_line(Vector2(HIGHWAY_RIGHT, 0), Vector2(HIGHWAY_RIGHT, 720), Color(1, 1, 1, 0.3), 2.0)
	# notes
	for n in notes:
		if n["hit"] or n["missed"]:
			continue
		var dt = n["time"] - song_time
		var y = JUDGE_Y - dt * NOTE_SPEED
		if y < -60 or y > 760:
			continue
		var lx = HIGHWAY_LEFT + n["lane"] * LANE_W + LANE_W * 0.5
		var col = LANE_COLORS[n["lane"]]
		if n["kind"] == "hold":
			var tail_y = y - n["dur"] * NOTE_SPEED
			draw_rect(Rect2(lx - 20, tail_y, 40, y - tail_y), Color(col.r, col.g, col.b, 0.4))
		if n["kind"] == "slide":
			var to_x = HIGHWAY_LEFT + n["slide_to"] * LANE_W + LANE_W * 0.5
			draw_line(Vector2(lx, y), Vector2(to_x, y - 40), Color(col.r, col.g, col.b, 0.6), 6.0)
		draw_texture_rect(GEM_SVG, Rect2(lx - 30, y - 30, 60, 60), false, col)
	# judge bar
	draw_texture_rect(JUDGE_SVG, Rect2(HIGHWAY_LEFT, JUDGE_Y - 20, HIGHWAY_RIGHT - HIGHWAY_LEFT, 40), false)
	# lane keys
	for i in range(4):
		var lx = HIGHWAY_LEFT + i * LANE_W + LANE_W * 0.5
		var col = LANE_COLORS[i]
		var press = lane_press[i]
		var r = Rect2(lx - 40, JUDGE_Y + 30, 80, 60)
		draw_rect(r, Color(col.r, col.g, col.b, 0.3 + press * 0.5))
		draw_rect(r, col, false, 3.0)
		draw_string(f, Vector2(lx - 40, JUDGE_Y + 72), LANE_NAMES[i], HORIZONTAL_ALIGNMENT_CENTER, 80, 32, Color(1, 1, 1))
	# HUD
	draw_rect(Rect2(0, 0, 1280, 70), Color(0.02, 0.01, 0.08, 0.85))
	draw_line(Vector2(0, 70), Vector2(1280, 70), Color(1, 0.2, 0.6, 0.6), 2.0)
	draw_string(f, Vector2(20, 45), current_song["name"], HORIZONTAL_ALIGNMENT_LEFT, 400, 28, Color(1, 0.9, 0.3))
	draw_string(f, Vector2(500, 45), "SCORE %d" % score, HORIZONTAL_ALIGNMENT_LEFT, 300, 28, Color(1, 1, 1))
	# health bar
	draw_rect(Rect2(820, 20, 300, 30), Color(0.1, 0.05, 0.15))
	var hcol = Color(0.3, 1.0, 0.4) if health > 50 else (Color(1.0, 0.9, 0.2) if health > 25 else Color(1.0, 0.3, 0.3))
	draw_rect(Rect2(820, 20, 300 * health / 100.0, 30), hcol)
	draw_rect(Rect2(820, 20, 300, 30), Color(1, 1, 1, 0.5), false, 2.0)
	draw_string(f, Vector2(820, 45), "LIFE", HORIZONTAL_ALIGNMENT_CENTER, 300, 20, Color(0, 0, 0, 0.8))
	# combo
	if combo > 0:
		var mult = _multiplier()
		var ccol = Color(1, 0.9, 0.3) if mult >= 4 else Color(1, 1, 1)
		draw_string(f, Vector2(0, 160), "%d COMBO" % combo, HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, ccol)
		if mult > 1:
			draw_string(f, Vector2(0, 210), "x%d" % mult, HORIZONTAL_ALIGNMENT_CENTER, 1280, 36, Color(1, 0.3, 0.6))
	if combo_shatter > 0:
		draw_string(f, Vector2(0, 160), "COMBO BREAK", HORIZONTAL_ALIGNMENT_CENTER, 1280, 48, Color(1, 0.2, 0.3, combo_shatter))
	# judge text
	if judge_timer > 0:
		var alpha = min(1.0, judge_timer * 3.0)
		draw_string(f, Vector2(0, 400), judge_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 64, Color(judge_color.r, judge_color.g, judge_color.b, alpha))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_results(f):
	draw_texture_rect(STAGE_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.01, 0.08, 0.75))
	draw_texture_rect(PANEL_SVG, Rect2(240, 60, 800, 580), false)
	draw_string(f, Vector2(240, 130), "RESULTS", HORIZONTAL_ALIGNMENT_CENTER, 800, 56, Color(1, 0.2, 0.6))
	draw_string(f, Vector2(240, 180), current_song["name"], HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.2, 0.9, 1.0))
	var acc = _accuracy()
	var grade = _grade(acc)
	draw_string(f, Vector2(240, 280), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(0.7, 0.8, 1.0))
	draw_string(f, Vector2(240, 340), "%d" % score, HORIZONTAL_ALIGNMENT_CENTER, 800, 64, Color(1, 0.9, 0.3))
	draw_string(f, Vector2(240, 400), "ACCURACY %.1f%%" % acc, HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(1, 1, 1))
	draw_string(f, Vector2(240, 440), "MAX COMBO %d" % max_combo, HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(1, 1, 1))
	draw_string(f, Vector2(240, 500), "PERFECT %d   GREAT %d   GOOD %d   MISS %d" % [counts["perfect"], counts["great"], counts["good"], counts["miss"]], HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(0.8, 0.9, 1.0))
	var gcol = Color(1, 0.9, 0.3) if grade == "S" else (Color(0.3, 1.0, 0.4) if grade == "A" else (Color(0.2, 0.9, 1.0) if grade == "B" else Color(1, 0.5, 0.3)))
	draw_string(f, Vector2(240, 580), "GRADE %s" % grade, HORIZONTAL_ALIGNMENT_CENTER, 800, 48, gcol)
	if new_high:
		var pulse = 0.5 + 0.5 * sin(celebration * 6.0)
		draw_string(f, Vector2(240, 240), "NEW HIGH SCORE!", HORIZONTAL_ALIGNMENT_CENTER, 800, 32, Color(1, 0.9, 0.3, pulse))
	draw_texture_rect(PANEL_SVG, Rect2(490, 660, 300, 50), false)
	draw_string(f, Vector2(490, 695), "CONTINUE", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1, 0.9, 0.3))

func _draw_gameover(f):
	draw_texture_rect(STAGE_SVG, Rect2(0, 0, 1280, 720), false)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.15, 0.01, 0.05, 0.8))
	draw_texture_rect(PANEL_SVG, Rect2(240, 100, 800, 500), false)
	draw_string(f, Vector2(240, 200), "SONG FAILED", HORIZONTAL_ALIGNMENT_CENTER, 800, 64, Color(1, 0.2, 0.3))
	draw_string(f, Vector2(240, 280), current_song["name"], HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(0.8, 0.8, 1.0))
	draw_string(f, Vector2(240, 360), "SCORE %d" % score, HORIZONTAL_ALIGNMENT_CENTER, 800, 32, Color(1, 1, 1))
	draw_string(f, Vector2(240, 410), "MAX COMBO %d" % max_combo, HORIZONTAL_ALIGNMENT_CENTER, 800, 28, Color(1, 1, 1))
	draw_string(f, Vector2(240, 460), "PERFECT %d   GREAT %d   GOOD %d   MISS %d" % [counts["perfect"], counts["great"], counts["good"], counts["miss"]], HORIZONTAL_ALIGNMENT_CENTER, 800, 24, Color(0.8, 0.9, 1.0))
	draw_texture_rect(PANEL_SVG, Rect2(490, 620, 300, 50), false)
	draw_string(f, Vector2(490, 655), "RETRY", HORIZONTAL_ALIGNMENT_CENTER, 300, 28, Color(1, 0.9, 0.3))